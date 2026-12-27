import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../widgets/chat_list_item.dart';
import 'chat_detail_page.dart';
import '../../services/chat_service.dart';
import '../../models/chat_message.dart';

class ChatListPage extends StatefulWidget {
  const ChatListPage({Key? key}) : super(key: key);

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  late ChatService _chatService;
  final _search = TextEditingController();
  String _query = '';
  String _filter = 'all';
  String? _streamUid;
  Stream<List<Chat>>? _stream;
  Stream<Set<String>>? _archiveStream;

  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }


  @override
  void initState() {
    super.initState();
    _chatService = ChatService();
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<EnhancedAuthService>(context);
    final userId = authService.user?.uid;
    if (userId == null || authService.isGuest) return Scaffold(
      appBar: AppBar(title: Text(_tr('الرسائل', 'Messages'))),
      body: Center(child: FilledButton.icon(onPressed: () => Navigator.pushNamed(context, '/auth'),
        icon: const Icon(Icons.login), label: Text(_tr('سجّل الدخول للمحادثة', 'Sign in to chat')))),
    );
    if (_streamUid != userId) {
      _streamUid = userId;
      _query = ''; _filter = 'all'; _search.clear();
      _stream = _chatService.getUserChats(userId);
      _archiveStream = _chatService.watchArchivedChats(userId);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr('الرسائل', 'Messages'), style: const TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: false,
        elevation: 0,
      ),
      body: StreamBuilder<Set<String>>(
        key: ValueKey('archived:$userId'), stream: _archiveStream,
        builder: (context, archive) {
          // Always construct the chat stream while the archive stream loads.
          // Archive filtering still waits for its result, but both reads start together.
          return StreamBuilder<List<Chat>>(
        key: ValueKey(userId), stream: _stream,
        builder: (context, snapshot) {
          if (archive.connectionState == ConnectionState.waiting && !archive.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (archive.hasError) {
            return Center(child: FilledButton.icon(
              onPressed: () => setState(() { _archiveStream = _chatService.watchArchivedChats(userId); }),
              icon: const Icon(Icons.refresh), label: Text(_tr('تعذر التحميل، أعد المحاولة', 'Could not load messages. Retry'))));
          }
          final archived = archive.data ?? <String>{};
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: FilledButton.icon(
              onPressed: () => setState(() { _stream = _chatService.getUserChats(userId); }),
              icon: const Icon(Icons.refresh), label: Text(_tr('تعذر التحميل، أعد المحاولة', 'Could not load messages. Retry'))));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    size: 64,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _tr('لا توجد محادثات بعد', 'No chats yet'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _tr('ابدأ محادثة من إعلان أو تواصل مع الإدارة', 'Start a chat from a listing or contact support'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }

          final all = snapshot.data!;
          final unread = all.where((c) => !archived.contains(c.id) && (c.unreadCount[userId] ?? 0) > 0).length;
          final chats = all.where((c) {
            if ((_filter == 'archived') != archived.contains(c.id)) return false;
            final other = c.participantId1 == userId ? c.participantName2 : c.participantName1;
            if (_filter == 'unread' && (c.unreadCount[userId] ?? 0) == 0) return false;
            if (_filter == 'listing' && (c.isSupport || c.productId?.isNotEmpty != true)) return false;
            if (_filter == 'support' && !c.isSupport) return false;
            final q = _query.trim().toLowerCase();
            return q.isEmpty || [other, c.productTitle ?? '', c.supportSubject ?? '']
                .any((v) => v.toLowerCase().contains(q));
          }).toList();
          return Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(13, 5, 13, 4), child: TextField(
              key: const Key('chat-search'), controller: _search,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
                isDense: true, filled: true, hintText: _tr('ابحث عن محادثة أو إعلان', 'Search chats or listings'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)),
              onChanged: (v) => setState(() => _query = v),
            )),
            SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(children: [
                for (final entry in {
                  'all': _tr('الكل', 'All'), 'unread': _tr('غير المقروءة ($unread)', 'Unread ($unread)'),
                  'listing': _tr('الإعلانات', 'Listings'), 'support': _tr('الإدارة', 'Support'),
                  'archived': _tr('الأرشيف', 'Archived'),
                }.entries) Padding(padding: const EdgeInsetsDirectional.only(end: 7), child: ChoiceChip(
                  key: ValueKey('chat-filter:${entry.key}'),
                  label: Text(entry.value), selected: _filter == entry.key,
                  onSelected: (_) => setState(() => _filter = entry.key),
                )),
              ])),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              child: Text(_filter == 'archived'
                ? _tr('اسحب محادثة لإعادتها إلى الرسائل.', 'Swipe a chat to restore it to messages.')
                : _tr('اسحب محادثة لأرشفتها عندك فقط.', 'Swipe a chat to archive it for yourself only.'),
                style: Theme.of(context).textTheme.bodySmall)),
            Expanded(child: chats.isEmpty ? Center(child: Text(_tr('لا توجد محادثات مطابقة', 'No matching chats'))) :
            ListView.builder(
            itemCount: chats.length,
            itemBuilder: (context, index) {
              final chat = chats[index];
              // Determine which participant is the other user
              final isFirstParticipant = chat.participantId1 == userId;
              final otherUserName = isFirstParticipant
                  ? chat.participantName2
                  : chat.participantName1;
              final otherUserId = isFirstParticipant
                  ? chat.participantId2
                  : chat.participantId1;
              final otherUserAvatar = isFirstParticipant
                  ? chat.participantAvatar2
                  : chat.participantAvatar1;

              // Get unread count for current user
              final unreadCount = chat.unreadCount[userId] ?? 0;

              return Dismissible(
                key: ValueKey('chat_${chat.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  color: Theme.of(context).colorScheme.primary,
                  child: Icon(archived.contains(chat.id) ? Icons.unarchive_outlined : Icons.archive_outlined,
                    color: Theme.of(context).colorScheme.onPrimary),
                ),
                confirmDismiss: (_) async {
                  final restoring = archived.contains(chat.id);
                  try {
                    await _chatService.setChatArchived(chat.id, !restoring);
                  } catch (_) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(_tr('تعذر تحديث الأرشيف', 'Could not update archive'))));
                  }
                  // Wait for the personal archive stream to remove this row.
                  return false;
                },
                child: ChatListItem(
                  chatId: chat.id,
                  otherUserName: otherUserName,
                  otherUserAvatar: otherUserAvatar,
                  lastMessage: chat.lastMessage,
                  lastMessageTime: chat.lastMessageTime,
                  isLocationMessage: chat.isLocationMessage,
                  productTitle: chat.productTitle,
                  productImageUrl: chat.productImageUrl,
                  unreadCount: unreadCount,
                  supportCategory: chat.supportCategory,
                  supportSubject: chat.supportSubject,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatDetailPage(
                          chatId: chat.id,
                          otherUserId: otherUserId,
                          otherUserName: otherUserName,
                          otherUserAvatar: otherUserAvatar,
                          currentUserId: userId,
                          currentUserName: authService.user?.displayName ??
                              authService.user?.email ??
                              'زائر',
                          currentUserAvatar:
                              authService.appUser?.profileImageUrl ??
                                  authService.user?.photoURL,
                          productId: chat.productId,
                          productTitle: chat.productTitle,
                          productImageUrl: chat.productImageUrl,
                          supportCategory: chat.supportCategory,
                          supportSubject: chat.supportSubject,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            )),
          ]);
        },
      );
      },
      ),
    );
  }
}
