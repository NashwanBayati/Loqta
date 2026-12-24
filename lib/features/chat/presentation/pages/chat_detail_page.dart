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
import 'package:flutter_localizations/flutter_localizations.dart';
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

    final words =
        rawTitle.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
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
        final product = Product.fromJson({
          ...productData,
          'id': productDoc.id,
        });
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
        final service = Service.fromJson({
          ...serviceData,
          'id': serviceDoc.id,
        });
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ServiceDetailsPage(service: service),
          ),
        );
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('المنشور غير موجود حالياً')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح المنشور: $e')),
      );
    }
  }

  String _formatDeletionNotice(Timestamp? deleteAfter) {
    if (deleteAfter == null) {
      return 'تم حذف هذا المنشور وسيتم حذف المحادثة قريباً.';
    }

    final remaining = deleteAfter.toDate().difference(DateTime.now());
    if (remaining.isNegative) {
      return 'تمت جدولة حذف هذه المحادثة وسيتم حذفها قريباً.';
    }

    final days = remaining.inDays;
    if (days <= 0) {
      return 'تم حذف هذا المنشور وسيتم حذف المحادثة خلال اليوم.';
    }

    return 'تم حذف هذا المنشور. سيتم حذف المحادثة خلال $days ${days == 1 ? 'يوم' : 'أيام'}.';
  }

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

  Future<void> _pickAndSendImage() async {
    final picker = ImagePicker();
    try {
      final pickedFile =
          await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
      if (pickedFile != null) {
        // Bild in Firebase Storage hochladen
        final fileName = DateTime.now().millisecondsSinceEpoch.toString() +
            '_' +
            pickedFile.name;
        final storageRef =
            FirebaseStorage.instance.ref().child('chat_images/$fileName');
        final uploadTask =
            await storageRef.putData(await pickedFile.readAsBytes());
        final downloadUrl = await storageRef.getDownloadURL();
        await _chatService.sendImageMessage(
          chatId: widget.chatId,
          senderId: widget.currentUserId,
          senderName: widget.currentUserName,
          senderAvatar: widget.currentUserAvatar,
          imagePaths: [downloadUrl],
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال الصورة!')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء إرسال الصورة: $e')),
      );
    }
  }

  void _showPlusMenu() {
    final l10n = AppLocalizations.of(context)!;
    final authService =
        Provider.of<EnhancedAuthService>(context, listen: false);
    final appUser = authService.appUser;
    String? whatsappNumber = appUser?.phoneNumber;
    TextEditingController _waController =
        TextEditingController(text: whatsappNumber ?? '');
    bool hasWhatsApp = whatsappNumber != null && whatsappNumber.isNotEmpty;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: MediaQuery.of(context).viewInsets,
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.home),
              title: Text(l10n.sendHomeLocation),
              onTap: () {
                Navigator.pop(context);
                _sendLocation(type: 'home');
              },
            ),
            ListTile(
              leading: const Icon(Icons.work),
              title: Text(l10n.sendWorkLocation),
              onTap: () {
                Navigator.pop(context);
                _sendLocation(type: 'work');
              },
            ),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(l10n.sendCurrentLocation),
              onTap: () {
                Navigator.pop(context);
                _sendLocation(type: 'current');
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.photo),
              title: const Text('إرسال صورة'),
              onTap: () async {
                Navigator.pop(context);
                await _pickAndSendImage();
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.chat, color: Colors.green),
              title: Text('إرسال رقم واتساب الخاص بي'),
              subtitle: hasWhatsApp
                  ? Text(whatsappNumber ?? '')
                  : Text('أدخل رقمك لإرسال رابط واتساب'),
              onTap: hasWhatsApp
                  ? () {
                      Navigator.pop(context);
                      _sendWhatsAppLink(whatsappNumber!);
                    }
                  : null,
            ),
            if (!hasWhatsApp)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _waController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'WhatsApp Nummer',
                          hintText: '+964...',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send, color: Colors.green),
                      onPressed: () {
                        final number = _waController.text.trim();
                        if (number.isNotEmpty) {
                          Navigator.pop(context);
                          _sendWhatsAppLink(number);
                        }
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _sendWhatsAppLink(String number) async {
    final waNumber = number.replaceAll(RegExp(r'[^\d+]'), '');
    final waUrl = 'https://wa.me/$waNumber';
    try {
      await _chatService.sendMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderAvatar: widget.currentUserAvatar,
        text: waUrl,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp-Link gesendet!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler beim Senden des WhatsApp-Links: $e')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _chatService = ChatService();
    _messagesStream = _chatService.getChatMessages(widget.chatId);
    ChatPresenceService.setActiveChat(widget.chatId);
    _markMessagesAsRead();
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
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _chatService.sendMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderAvatar: widget.currentUserAvatar,
        text: text,
      );
      _messageController.clear();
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler beim Senden: $e')),
      );
    } finally {
      setState(() => _sending = false);
    }
  }

  Future<void> _sendLocation({required String type}) async {
    final authService =
        Provider.of<EnhancedAuthService>(context, listen: false);
    final appUser = authService.appUser;
    String locationName = '';
    double? lat;
    double? lng;
    if (type == 'home') {
      locationName = 'Home';
      lat = appUser?.homeAddress1Lat;
      lng = appUser?.homeAddress1Lng;
    } else if (type == 'work') {
      locationName = 'Work';
      lat = appUser?.homeAddress2Lat;
      lng = appUser?.homeAddress2Lng;
    } else if (type == 'current') {
      locationName = 'Aktueller Standort';
    }
    if ((type == 'home' || type == 'work') && (lat == null || lng == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kein $locationName-Standort gespeichert!')),
      );
      return;
    }
    try {
      await _chatService.sendLocationMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderAvatar: widget.currentUserAvatar,
        locationName: locationName,
        latitude: lat,
        longitude: lng,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler beim Senden des Standorts: $e')),
      );
    }
  }

  void _showLocationMenu() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.home),
              title: Text(l10n.sendHomeLocation),
              onTap: () {
                Navigator.pop(context);
                _sendLocation(type: 'home');
              },
            ),
            ListTile(
              leading: const Icon(Icons.work),
              title: Text(l10n.sendWorkLocation),
              onTap: () {
                Navigator.pop(context);
                _sendLocation(type: 'work');
              },
            ),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(l10n.sendCurrentLocation),
              onTap: () {
                Navigator.pop(context);
                _sendLocation(type: 'current');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                          showAvatar: index == messages.length - 1 ||
                              messages[index + 1].senderId != msg.senderId,
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.add_circle_outline,
                        color: Colors.blue,
                      ),
                      tooltip: 'Mehr Optionen',
                      onPressed: _showPlusMenu,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(context)!.enterMessage,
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
