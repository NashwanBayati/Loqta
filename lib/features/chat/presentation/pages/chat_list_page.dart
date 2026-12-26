import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../constants/chat_constants.dart';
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

  @override
  void initState() {
    super.initState();
    _chatService = ChatService();
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<EnhancedAuthService>(context);
    final userId = authService.user?.uid ?? 'guest_user';

    return Scaffold(
      appBar: AppBar(
        title: const Text('الدردشة 💬'),
        centerTitle: true,
        elevation: 0,
      ),
      body: StreamBuilder<List<Chat>>(
        stream: _chatService.getUserChats(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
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
                    ChatConstants.noChatsYet,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ابدأ محادثة جديدة مع صديق',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }

          final chats = snapshot.data!;
          return ListView.builder(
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
                  color: Colors.red,
                  child: const Icon(Icons.delete_outline, color: Colors.white),
                ),
                confirmDismiss: (_) async {
                  if (await _confirmDeleteChat(context) != true) return false;
                  try {
                    await _chatService.hideChat(chat.id, userId);
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إخفاء المحادثة لديك فقط')));
                  } catch (_) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر إخفاء المحادثة')));
                  }
                  return false; // stream removes only when the server has committed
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
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<bool?> _confirmDeleteChat(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إخفاء المحادثة'),
        content: const Text('هل تريد إخفاء هذه المحادثة من قائمتك فقط؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'إخفاء',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}
