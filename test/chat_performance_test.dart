import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/features/chat/models/chat_message.dart';
import 'package:nba_markt/features/chat/services/chat_performance.dart';

Map<String, dynamic> pair({bool legacy = false, bool support = false}) => {
      'participant_id_1': 'alice',
      'participant_id_2': 'bob',
      if (!legacy) 'participant_ids': ['alice', 'bob'],
      if (!legacy) 'unread_count': {'alice': 0, 'bob': 0},
      if (support) 'chat_type': 'support',
    };
Chat row(String id, int seconds) => Chat(
    id: id,
    participantId1: 'alice',
    participantName1: 'Alice',
    participantId2: 'bob',
    participantName2: 'Bob',
    lastMessage: 'Fixture',
    lastMessageTime: DateTime.utc(2026, 1, 1, 0, 0, seconds));

void main() {
  test('new history starts at 50 and can reveal every earlier page', () {
    final w = ChatHistoryWindow();
    expect(w.limit, 50);
    expect(w.canLoadMore(49), false);
    expect(w.canLoadMore(50), true);
    w.expand();
    expect(w.limit, 100);
    expect(w.canLoadMore(95), false);
    for (var i = 0; i < 20; i++) w.expand();
    expect(w.limit, 1100);
  });
  test(
      'partial list emits immediately when populated, waits for all before declaring empty',
      () {
    expect(mergeAvailableChats({0: []}, 3), isNull);
    final partial = mergeAvailableChats({
      1: [row('a', 1)]
    }, 3);
    expect(partial!.map((c) => c.id), ['a']);
    final merged = mergeAvailableChats({
      0: [row('a', 1)],
      1: [row('a', 3), row('b', 2)],
      2: []
    }, 3);
    expect(merged!.map((c) => c.id), ['a', 'b']);
    expect(merged.first.lastMessageTime.second, 3);
    expect(mergeAvailableChats({0: [], 1: [], 2: []}, 3), isEmpty);
  });
  test(
      'only actual participant receives immutable peer metadata; reject malformed pair',
      () {
    expect(ChatSendTarget.fromData(pair(), 'alice')!.receiverId, 'bob');
    expect(
        ChatSendTarget.fromData(pair(support: true), 'bob')!.isSupport, true);
    expect(ChatSendTarget.fromData(pair(), 'stranger'), isNull);
    expect(
        ChatSendTarget.fromData({
          ...pair(),
          'participant_ids': ['alice', 'stranger']
        }, 'alice'),
        isNull);
    expect(ChatSendTarget.fromData(pair(legacy: true), 'alice')!.needsBackfill,
        true);
  });
  test(
      'cache is bounded, scoped to authenticated account, and skips unbackfilled legacy chat',
      () {
    final c = ChatSendTargetCache()..useAccount('alice');
    final modern = ChatSendTarget.fromData(pair(), 'alice')!;
    c.remember('alice', 'modern', modern);
    expect(c.get('alice', 'modern')!.receiverId, 'bob');
    expect(c.get('bob', 'modern'), isNull);
    c.remember(
        'alice', 'old', ChatSendTarget.fromData(pair(legacy: true), 'alice')!);
    expect(c.get('alice', 'old'), isNull);
    c.useAccount('bob');
    expect(c.get('alice', 'modern'), isNull);
    expect(c.get('bob', 'modern'), isNull);
    c.remember('alice', 'old', modern);
    expect(c.get('bob', 'old'), isNull);
    c.useAccount('alice');
    for (var i = 0; i < 101; i++) c.remember('alice', 'chat$i', modern);
    expect(c.get('alice', 'chat0'), isNull);
    expect(c.get('alice', 'chat100'), isNotNull);
  });
}
