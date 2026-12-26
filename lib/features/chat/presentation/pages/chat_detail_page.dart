import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../constants/chat_constants.dart';
import '../../services/chat_service.dart';
import '../widgets/message_bubble.dart';
import '../../models/chat_message.dart';

import 'package:provider/provider.dart';

import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/chat_presence_service.dart';
import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/secure_interactions.dart';
import '../../../../core/services/image_compression_service.dart';
import '../../../../core/widgets/moderation_dialog.dart';
import '../../../../l10n/app_localizations.dart';

import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class ChatDetailPage extends StatefulWidget {
  final String chatId;
  final String? otherUserId;
  final String otherUserName;
  final String? otherUserAvatar;
  final String currentUserId;
  final String currentUserName;
  final String? currentUserAvatar;
  final String? productId;
  final String? productTitle;
  final String? productImageUrl;

  const ChatDetailPage({
    required this.chatId,
    this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatar,
    required this.currentUserId,
    required this.currentUserName,
    this.currentUserAvatar,
    this.productId,
    this.productTitle,
    this.productImageUrl,
    Key? key,
  }) : super(key: key);

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  String get _chatHeaderTitle {
    final rawTitle = widget.productTitle?.trim();
    if (rawTitle == null || rawTitle.isEmpty) {
      return widget.otherUserName;
    }

    final words = rawTitle
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length <= 2) {
      return rawTitle;
    }
    return '${words.take(2).join(' ')}...';
  }

  Future<void> _openLinkedListing() async {
    final linkedId = widget.productId?.trim();
    if (linkedId == null || linkedId.isEmpty) {
      return;
    }

    try {
      final productDoc = await FirebaseFirestore.instance
          .collection('products')
          .doc(linkedId)
          .get();

      if (productDoc.exists) {
        final productData = productDoc.data() ?? <String, dynamic>{};
        final product = Product.fromJson({...productData, 'id': productDoc.id});
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProductDetailsPage(product: product),
          ),
        );
        return;
      }

      final serviceDoc = await FirebaseFirestore.instance
          .collection('services')
          .doc(linkedId)
          .get();

      if (serviceDoc.exists) {
        final serviceData = serviceDoc.data() ?? <String, dynamic>{};
        final service = Service.fromJson({...serviceData, 'id': serviceDoc.id});
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ServiceDetailsPage(service: service),
          ),
        );
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('المنشور غير موجود حالياً')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح المنشور. حاول مجدداً.')),
      );
    }
  }

  String _formatDeletionNotice(Timestamp? deleteAfter) =>
      'تم حذف الإعلان. تبقى المحادثة منفصلة عن الإعلان.';

  Widget _buildDeletedListingBanner(Timestamp? deleteAfter) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.info_outline, color: Colors.orange),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _formatDeletionNotice(deleteAfter),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  String? _verifiedPeer;
  bool? _blocked;
  bool _moderationBusy = false;
  bool get _sameMember => SecureInteractions.memberUid == widget.currentUserId;
  bool get _canSend =>
      _sameMember &&
      _verifiedPeer != null &&
      _blocked == false &&
      !_moderationBusy;

  void _notice(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _refreshSafety() async {
    try {
      if (!_sameMember) throw StateError('Session changed');
      final snap = await FirebaseFirestore.instance
          .collection(ChatConstants.chatsCollection)
          .doc(widget.chatId)
          .get(const GetOptions(source: Source.server));
      final raw = snap.data()?[ChatConstants.participantIds];
      if (raw is! List ||
          raw.length != 2 ||
          raw.any((v) => v is! String) ||
          raw.toSet().length != 2 ||
          !raw.contains(widget.currentUserId))
        throw StateError('Membership unavailable');
      final peer = raw.firstWhere((v) => v != widget.currentUserId) as String;
      final blocked = await SecureInteractions.isBlocked(peer);
      if (!_sameMember || !mounted) return false;
      setState(() {
        _verifiedPeer = peer;
        _blocked = blocked;
      });
      return !blocked;
    } catch (_) {
      if (mounted)
        setState(() {
          _verifiedPeer = null;
          _blocked = null;
        });
      return false;
    }
  }

  Future<void> _moderate(String action) async {
    if (!_sameMember || _moderationBusy || _sending) return;
    if (action == 'refresh') {
      await _refreshSafety();
      return;
    }
    final peer = _verifiedPeer;
    if (peer == null) return;
    setState(() => _moderationBusy = true);
    try {
      if (action == 'report') {
        final draft = await showModerationReportDialog(context);
        if (draft == null || !mounted || !_sameMember) return;
        final result = await SecureInteractions.reportChat(
          widget.chatId,
          draft.reason,
          note: draft.note,
        );
        _notice(
          result['duplicate'] == true
              ? 'سبق أن أرسلت بلاغاً عن هذه المحادثة.'
              : 'تم إرسال البلاغ للمراجعة.',
        );
      } else {
        final active = action == 'block';
        if (!await confirmMarketplaceBlock(context, active: active) ||
            !mounted ||
            !_sameMember)
          return;
        await SecureInteractions.blockUser(peer, active);
        await _refreshSafety();
        if (_blocked == active)
          _notice(active ? 'تم حظر الحساب.' : 'تم إلغاء الحظر.');
        else
          _notice('تعذر التحقق من حالة الحظر. حاول مجدداً.');
      }
    } catch (_) {
      _notice('تعذر إكمال الإجراء. حاول مجدداً.');
      await _refreshSafety();
    } finally {
      if (mounted) setState(() => _moderationBusy = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    if (!_canSend || _sending) return;
    setState(() => _sending = true);
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted || !_sameMember) return;
      final prepared = await ImageCompressionService.prepareForUpload(
        picked.path,
      );
      if (!mounted || !_sameMember) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('إرسال هذه الصورة؟'),
          content: SizedBox(
            width: 280,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.memory(prepared.bytes, height: 190, fit: BoxFit.contain),
                const SizedBox(height: 8),
                const Text('تأكد من عدم ظهور عنوان منزلك أو معلوماتك الخاصة.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إرسال'),
            ),
          ],
        ),
      );
      if (confirmed != true || !await _refreshSafety() || !_sameMember) return;
      final id = FirebaseFirestore.instance.collection('chats').doc().id;
      final ref = FirebaseStorage.instance.ref().child(
        'chat_images/${widget.chatId}/${widget.currentUserId}/$id',
      );
      await ref.putData(
        prepared.bytes,
        SettableMetadata(contentType: prepared.contentType),
      );
      if (!_sameMember) return;
      await _chatService.sendImageMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderAvatar: widget.currentUserAvatar,
        imagePaths: [ref.fullPath],
      );
      _notice('تم إرسال الصورة.');
    } catch (_) {
      _notice('تعذر إرسال الصورة. حاول مجدداً.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _chatService = ChatService();
    _messagesStream = _chatService.getChatMessages(widget.chatId);
    _refreshSafety().then((_) {
      if (mounted && _sameMember && _verifiedPeer != null) {
        ChatPresenceService.setActiveChat(widget.chatId);
        _markMessagesAsRead();
      }
    });
  }

  Future<void> _markMessagesAsRead() async {
    try {
      final chatId = widget.chatId;
      final userId = widget.currentUserId;
      await _chatService.markChatAsRead(chatId: chatId, userId: userId);
    } catch (_) {}
  }

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final ChatService _chatService;
  late final Stream<List<ChatMessage>> _messagesStream;
  bool _sending = false;

  @override
  void dispose() {
    if (ChatPresenceService.activeChatId == widget.chatId) {
      ChatPresenceService.setActiveChat(null);
    }
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || text.length > 4000 || _sending || !_canSend) return;
    setState(() => _sending = true);
    try {
      if (!await _refreshSafety() || !_sameMember) return;
      await _chatService.sendMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderAvatar: widget.currentUserAvatar,
        text: text,
      );
      if (!mounted) return;
      if (_messageController.text.trim() == text) _messageController.clear();
      // Nach unten scrollen
      await Future.delayed(const Duration(milliseconds: 100));
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      _notice('تعذر إرسال الرسالة. حاول مجدداً.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    if (!_sameMember || auth.appUser?.userId != widget.currentUserId) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('يرجى تسجيل الدخول لفتح المحادثة.')),
      );
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(ChatConstants.chatsCollection)
          .doc(widget.chatId)
          .snapshots(),
      builder: (context, chatSnapshot) {
        final chatData = chatSnapshot.data?.data() ?? <String, dynamic>{};
        final linkedListingDeleted =
            chatData[ChatConstants.linkedListingDeleted] as bool? ?? false;
        final deleteAfter = chatData[ChatConstants.chatDeleteAfter] is Timestamp
            ? chatData[ChatConstants.chatDeleteAfter] as Timestamp
            : null;

        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: Text(
              _chatHeaderTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              PopupMenuButton<String>(
                enabled: !_moderationBusy && !_sending,
                tooltip: 'خيارات المحادثة',
                onSelected: _moderate,
                itemBuilder: (_) => [
                  if (_verifiedPeer == null || _blocked == null)
                    const PopupMenuItem(
                      value: 'refresh',
                      child: Text('إعادة التحقق'),
                    ),
                  if (_verifiedPeer != null)
                    const PopupMenuItem(
                      value: 'report',
                      child: Text('الإبلاغ عن المحادثة'),
                    ),
                  if (_blocked == false)
                    const PopupMenuItem(
                      value: 'block',
                      child: Text('حظر الحساب'),
                    ),
                  if (_blocked == true)
                    const PopupMenuItem(
                      value: 'unblock',
                      child: Text('إلغاء الحظر'),
                    ),
                ],
              ),
              if (widget.productImageUrl != null &&
                  widget.productImageUrl!.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: InkWell(
                    onTap: linkedListingDeleted ? null : _openLinkedListing,
                    borderRadius: BorderRadius.circular(22),
                    child: Opacity(
                      opacity: linkedListingDeleted ? 0.55 : 1,
                      child: CircleAvatar(
                        radius: 18,
                        backgroundImage: NetworkImage(widget.productImageUrl!),
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              if (linkedListingDeleted) _buildDeletedListingBanner(deleteAfter),
              if (_blocked != false)
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(
                    _blocked == true
                        ? 'لقد حظرت هذا الحساب. يمكنك قراءة الرسائل السابقة.'
                        : 'بانتظار التحقق من المحادثة. الإرسال متوقف.',
                  ),
                  trailing: TextButton(
                    onPressed: _moderationBusy
                        ? null
                        : () => _moderate(
                            _blocked == true ? 'unblock' : 'refresh',
                          ),
                    child: Text(
                      _blocked == true ? 'إلغاء الحظر' : 'إعادة المحاولة',
                    ),
                  ),
                ),
              Expanded(
                child: StreamBuilder<List<ChatMessage>>(
                  stream: _messagesStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      final isArabic =
                          Localizations.localeOf(context).languageCode == 'ar';
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isArabic
                                ? 'تعذر تحميل الرسائل. حاول مرة أخرى.'
                                : 'Could not load messages. Please try again.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final messages = snapshot.data ?? [];
                    if (messages.isEmpty) {
                      final l10n = AppLocalizations.of(context);
                      final isArabic =
                          Localizations.localeOf(context).languageCode == 'ar';
                      return Center(
                        child: Text(
                          l10n?.noMessagesYet ??
                              (isArabic
                                  ? 'هنا ستظهر الرسائل.'
                                  : 'Hier erscheinen die Nachrichten.'),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      );
                    }
                    return ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 8,
                      ),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isCurrentUser =
                            msg.senderId == widget.currentUserId;
                        return MessageBubble(
                          message: msg,
                          isCurrentUser: isCurrentUser,
                          currentUserAvatar: widget.currentUserAvatar ?? '',
                          otherUserAvatar: widget.otherUserAvatar ?? '',
                          showAvatar:
                              index == messages.length - 1 ||
                              messages[index + 1].senderId != msg.senderId,
                        );
                      },
                    );
                  },
                ),
              ),
              if (_canSend)
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.photo_outlined,
                          color: Colors.blue,
                        ),
                        tooltip: 'إرسال صورة',
                        onPressed: _sending ? null : _pickAndSendImage,
                      ),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          maxLength: 4000,
                          enabled: !_sending,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: AppLocalizations.of(context)!
                                .enterMessage,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: _sending
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send),
                        onPressed: _sending ? null : _sendMessage,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
