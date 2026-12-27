import '../constants/chat_constants.dart';
import '../models/chat_message.dart';

/// Only immutable participant/support metadata is cached, never message text
/// or private profile fields. Firebase rules still authorize every write.
class ChatSendTarget {
  const ChatSendTarget({
    required this.receiverId,
    required this.isSupport,
    required this.needsBackfill,
  });
  final String receiverId;
  final bool isSupport, needsBackfill;

  static ChatSendTarget? fromData(Map<String, dynamic> data, String sender) {
    final a = data[ChatConstants.participantId1];
    final b = data[ChatConstants.participantId2];
    if (a is! String ||
        b is! String ||
        a.isEmpty ||
        b.isEmpty ||
        a == b ||
        (sender != a && sender != b)) return null;
    final ids = data[ChatConstants.participantIds];
    if (ids != null &&
        (ids is! List ||
            ids.length != 2 ||
            !ids.contains(a) ||
            !ids.contains(b))) return null;
    final unread = data[ChatConstants.unreadCount];
    if (unread != null && unread is! Map) return null;
    return ChatSendTarget(
        receiverId: sender == a ? b : a,
        isSupport: data['chat_type'] == 'support',
        needsBackfill: ids == null || unread == null);
  }

  ChatSendTarget get ready => ChatSendTarget(
      receiverId: receiverId, isSupport: isSupport, needsBackfill: false);
}

class ChatSendTargetCache {
  String? _owner;
  final _targets = <String, ChatSendTarget>{};
  void useAccount(String? uid) {
    if (_owner != uid) {
      _owner = uid;
      _targets.clear();
    }
  }

  ChatSendTarget? get(String uid, String chatId) =>
      uid == _owner ? _targets[chatId] : null;
  void remember(String uid, String chatId, ChatSendTarget target) {
    if (uid != _owner || target.needsBackfill) return;
    if (_targets.length >= 100 && !_targets.containsKey(chatId)) {
      _targets.remove(_targets.keys.first);
    }
    _targets[chatId] = target;
  }
}

/// Modern/legacy list sources overlap. Show nonempty results as soon as the
/// first authorized source is ready; wait for all before declaring empty.
List<Chat>? mergeAvailableChats(Map<int, List<Chat>> sources, int expected) {
  final unique = <String, Chat>{};
  for (final chats in sources.values) {
    for (final chat in chats) {
      final old = unique[chat.id];
      if (old == null || !chat.lastMessageTime.isBefore(old.lastMessageTime)) {
        unique[chat.id] = chat;
      }
    }
  }
  if (unique.isEmpty && sources.length < expected) return null;
  return unique.values.toList()
    ..sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
}

/// Initial read is restricted to the latest messages. Users may enlarge the
/// live window repeatedly to access all earlier messages without deleting any.
class ChatHistoryWindow {
  static const int pageSize = 50;
  int _limit = pageSize;
  int get limit => _limit;
  bool canLoadMore(int loaded) => loaded >= _limit;
  void expand() => _limit += pageSize;
}
