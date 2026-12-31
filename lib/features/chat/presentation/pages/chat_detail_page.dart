import 'dart:math';
import 'dart:async';
import '../../../moderation/data/moderation_service.dart';
import '../../../moderation/presentation/moderation_actions.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/chat_service.dart';
import '../../services/chat_performance.dart';
import '../widgets/message_bubble.dart';
import '../../models/chat_message.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/chat_presence_service.dart';
import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart' show NumberFormat;
import '../../../../core/utils/whatsapp_number.dart';
import '../../../../core/services/whatsapp_contact_store.dart';
import '../../../../core/services/saved_location_store.dart';
import '../../../../core/widgets/whatsapp_contact_dialog.dart';
import '../widgets/chat_quick_actions.dart';
import '../widgets/chat_list_item.dart';
import '../../../../l10n/app_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../../../core/services/image_compression_service.dart';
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
  final String? supportCategory, supportSubject;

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
    this.supportCategory, this.supportSubject,
    Key? key,
  }) : super(key: key);

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _arabic ? ar : en;
  bool _sharing = false;
  StreamSubscription<bool>? _blockSubscription;
  bool _ownBlocked = false;
  bool _blockReady = false;
  bool get _chatAllowed => widget.supportCategory != null ||
      (widget.otherUserId != null && _blockReady && !_ownBlocked);
  SavedWhatsAppContact? _savedWhatsApp;
  WhatsAppNumber? _sessionWhatsApp;
  SavedLocations _savedLocations = const SavedLocations();
  late final Future<String?> _listingSubtitle;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _productListingStream, _serviceListingStream;

  bool get _isSameSignedInUser {
    final current = FirebaseAuth.instance.currentUser;
    return current != null && !current.isAnonymous && current.uid == widget.currentUserId;
  }

  void _notice(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadWhatsApp() async {
    if (!_isSameSignedInUser) return;
    try {
      final result = await WhatsAppContactStore(widget.currentUserId).load();
      if (mounted && _isSameSignedInUser) setState(() => _savedWhatsApp = result);
    } catch (_) {}
  }

  Future<void> _loadSavedLocations() async {
    if (!_isSameSignedInUser) return;
    try {
      final result = await SavedLocationStore(widget.currentUserId).load();
      if (mounted && _isSameSignedInUser) setState(() => _savedLocations = result);
    } catch (_) {}
  }

  Future<String?> _loadListingSubtitle() async {
    final id = widget.productId?.trim();
    if (id == null || id.isEmpty) return null;
    try {
      for (final collection in ['products', 'services']) {
        final data = (await FirebaseFirestore.instance.collection(collection).doc(id).get()).data();
        if (data == null) continue;
        final price = data['price'];
        final salary = data['salary'];
        final city = data['city']?.toString() ?? '';
        final currency = data['currency']?.toString() ?? '';
        final label = price is num ? '${NumberFormat.decimalPattern().format(price)} $currency'.trim()
            : salary?.toString() ?? '';
        return [label, city].where((a) => a.trim().isNotEmpty).join(' · ');
      }
    } catch (_) {}
    return null;
  }

  Widget _linkedListingCard(bool deleted) {
    if (widget.supportCategory != null) {
      return Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Card(child: ListTile(
          leading: const Icon(Icons.support_agent),
          title: Text(supportCategoryLabel(widget.supportCategory, _arabic)),
          subtitle: Text(widget.supportSubject ?? widget.productTitle ?? ''),
        )));
    }
    if (widget.productId?.trim().isNotEmpty != true) return const SizedBox.shrink();
    final title = widget.productTitle?.trim() ?? '';
    if (title.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Material(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('chat-linked-listing'),
          onTap: deleted ? null : _openLinkedListing,
          borderRadius: BorderRadius.circular(14),
          child: Padding(padding: const EdgeInsets.all(9),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10),
                child: SizedBox(width: 48, height: 48,
                  child: _listingImage(widget.productImageUrl))),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
                if (!deleted) FutureBuilder<String?>(future: _listingSubtitle,
                  builder: (_, snap) => Text(
                    snap.data?.isNotEmpty == true ? snap.data! : _tr('منشور مرتبط بالمحادثة', 'Linked listing'),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall)),
              ])),
              const SizedBox(width: 6),
              Text(deleted ? _tr('غير متاح', 'Unavailable') : _tr('عرض الإعلان', 'View listing'),
                style: TextStyle(color: colors.primary, fontSize: 11,
                  fontWeight: FontWeight.w700)),
              const Icon(Icons.chevron_right, size: 18),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _listingImage(String? url) {
    if (url != null && (url.startsWith('http://') || url.startsWith('https://'))) {
      return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined));
    }
    if (url?.startsWith('assets/') == true) {
      return Image.asset(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined));
    }
    return const Icon(Icons.image_outlined);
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
        SnackBar(content: Text(_tr('المنشور غير موجود حالياً', 'Listing is unavailable.'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('تعذر فتح المنشور.', 'Could not open listing.'))),
      );
    }
  }

  Widget _listingContext() {
    // Support and conversations without a listing never show a deletion notice.
    if (_productListingStream == null || _serviceListingStream == null) {
      return _linkedListingCard(false);
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _productListingStream,
      builder: (_, product) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _serviceListingStream,
        builder: (_, service) {
          // A cached miss or a network/permission error does not prove deletion.
          final p = product.data;
          final s = service.data;
          final unavailable = p != null && s != null &&
              !p.metadata.isFromCache && !s.metadata.isFromCache &&
              !p.exists && !s.exists;
          return Column(children: [
            _linkedListingCard(unavailable),
            if (unavailable) _buildDeletedListingBanner(),
          ]);
        },
      ),
    );
  }

  Widget _buildDeletedListingBanner() {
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
              _tr('هذا المنشور غير متاح حالياً. رسائلك تبقى محفوظة.',
                'This listing is no longer available. Your messages remain saved.'),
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
      if (!_isSameSignedInUser) return;
      final pickedFile =
          await picker.pickImage(source: ImageSource.gallery, imageQuality: 100,
              maxWidth: 1600, maxHeight: 1600);
      if (pickedFile != null && mounted && _isSameSignedInUser) {
        // A bearer download URL bypasses Storage access rules. Persist only
        // an immutable, authenticated chat-scoped reference.
        final random = Random.secure();
        final nonce = List.generate(16, (_) => random.nextInt(256)
            .toRadixString(16).padLeft(2, '0')).join();
        final prepared = await ImageCompressionService.preparePickedImage(pickedFile);
        if (prepared.bytes.length > ImageCompressionService.targetUploadBytes ||
            !mounted || !_isSameSignedInUser) {
          throw StateError('Image or session unavailable.');
        }
        final storagePath = 'chat_images/${widget.chatId}/${widget.currentUserId}/$nonce';
        final storageRef = FirebaseStorage.instance.ref().child(storagePath);
        await storageRef.putData(
          prepared.bytes, SettableMetadata(contentType: prepared.contentType));
        if (!mounted || !_isSameSignedInUser) return;
        await _chatService.sendImageMessage(
          chatId: widget.chatId,
          senderId: widget.currentUserId,
          senderName: widget.currentUserName,
          senderAvatar: widget.currentUserAvatar,
          imagePaths: [storagePath],
        );
        _notice(_tr('تم إرسال الصورة!', 'Photo sent.'));
      }
    } catch (e) {
      if (!mounted) return;
      _notice(e is ImagePreparationException
          ? e.message(arabic: Localizations.localeOf(context).languageCode == 'ar')
          : _tr('تعذر إرسال الصورة.', 'Could not send photo.'));
    }
  }

  Future<void> _shareWhatsApp() async {
    if (_sharing || !_isSameSignedInUser || !_chatAllowed) return;
    setState(() => _sharing = true);
    try {
      final store = WhatsAppContactStore(widget.currentUserId);
      SavedWhatsAppContact? saved;
      try { saved = await store.load(); } catch (_) {}
      if (!mounted || !_isSameSignedInUser) return;
      final user = context.read<EnhancedAuthService>().appUser;
      final oldContact = user?.hasWhatsApp == true
          ? WhatsAppNumber.parse(user?.phoneNumber ?? '') : null;
      if (saved == null && _sessionWhatsApp == null) {
        try {
          final previous = await _chatService.findPreviousOwnWhatsAppLink(widget.chatId, widget.currentUserId);
          if (!mounted || !_isSameSignedInUser) return;
          if (previous != null) {
            _sessionWhatsApp = WhatsAppNumber.parse('+${previous.split('/').last.replaceFirst('+', '')}');
          }
        } catch (_) { /* Recent messages and optional saved contact still work. */ }
      }
      if (!mounted || !_isSameSignedInUser) return;
      final initial = saved?.number ?? _sessionWhatsApp ?? oldContact;
      final choice = await showWhatsAppContactDialog(context,
        initial: initial, recipient: widget.otherUserName,
        localOnly: saved?.localOnly ?? false,
        legacySuggestion: saved == null && _sessionWhatsApp == null && oldContact != null);
      if (choice == null || !mounted || !_isSameSignedInUser) return;
      await _chatService.sendWhatsAppMessage(
        chatId: widget.chatId, senderId: widget.currentUserId,
        senderName: widget.currentUserName, senderAvatar: widget.currentUserAvatar,
        link: choice.number.link,
      );
      if (!mounted || !_isSameSignedInUser) return;
      setState(() => _sessionWhatsApp = choice.number);
      if (choice.saveToProfile) {
        try {
          final result = await store.save(choice.number);
          if (!mounted || !_isSameSignedInUser) return;
          setState(() => _savedWhatsApp = result);
          _notice(result.localOnly
            ? _tr('تم الإرسال وحفظ الرقم على هذا الجهاز فقط. المزامنة غير متاحة حالياً.',
                  'Sent and saved on this device only. Account sync is unavailable.')
            : _tr('تم إرسال الرقم وحفظه في حسابك.', 'Number sent and saved in your account.'));
        } catch (_) {
          _notice(_tr('تم إرسال الرقم، لكن تعذر حفظه في الحساب.',
              'Number sent, but could not save it to your account.'));
        }
      } else {
        _notice(_tr('تم إرسال رقم واتساب.', 'WhatsApp number sent.'));
      }
    } catch (_) {
      if (mounted) _notice(_tr('تعذر إرسال رقم واتساب، حاول مجدداً.',
          'Could not send WhatsApp number. Please try again.'));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _chatService = ChatService();
    final other = widget.otherUserId;
    if (widget.supportCategory != null) {
      _blockReady = true;
    } else if (other != null && _isSameSignedInUser && ModerationService.validId(other)) {
      _blockSubscription = ModerationService().watchOwnBlock(widget.currentUserId, other).listen(
        (blocked) {
          if (mounted) setState(() { _ownBlocked = blocked; _blockReady = true; });
        },
        onError: (_) {
          if (mounted) setState(() => _blockReady = false);
        });
    }
    _listingSubtitle = _loadListingSubtitle();
    final listingId = widget.productId?.trim();
    if (widget.supportCategory == null && listingId != null && listingId.isNotEmpty) {
      _productListingStream = FirebaseFirestore.instance.collection('products')
          .doc(listingId).snapshots(includeMetadataChanges: true);
      _serviceListingStream = FirebaseFirestore.instance.collection('services')
          .doc(listingId).snapshots(includeMetadataChanges: true);
    }
    _loadWhatsApp();
    _loadSavedLocations();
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
  late Stream<List<ChatMessage>> _messagesStream;
  final _historyWindow = ChatHistoryWindow();

  void _loadOlderMessages() {
    if (!_isSameSignedInUser) return;
    setState(() {
      _historyWindow.expand();
      _messagesStream = _chatService.getChatMessages(widget.chatId, limit: _historyWindow.limit);
    });
  }
  bool _sending = false;

  @override
  void dispose() {
    if (ChatPresenceService.activeChatId == widget.chatId) {
      ChatPresenceService.setActiveChat(null);
    }
    _blockSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final draft = _messageController.text;
    final text = draft.trim();
    if (text.isEmpty || _sending || !_isSameSignedInUser || !_chatAllowed) return;
    setState(() => _sending = true);
    try {
      await _chatService.sendMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderAvatar: widget.currentUserAvatar,
        text: text,
      );
      if (!mounted) return;
      // Do not erase a new draft typed while a previous send was pending.
      if (_messageController.text == draft) _messageController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(0,
              duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        }
      });
    } catch (e) {
      _notice(_tr('تعذر إرسال الرسالة.', 'Could not send message.'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendLocation(ChatShareLocation source) async {
    if (_sharing || !_isSameSignedInUser || !_chatAllowed) return;
    setState(() => _sharing = true);
    try {
      double? lat, lng;
      final name = switch (source) {
        ChatShareLocation.current => _tr('الموقع الحالي', 'Current location'),
        ChatShareLocation.home => _tr('موقع البيت', 'Home location'),
        ChatShareLocation.work => _tr('موقع العمل', 'Work location'),
      };
      if (source == ChatShareLocation.current) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          _notice(_tr('اسمح للتطبيق بالوصول إلى موقعك.', 'Allow location access to share your current location.'));
          return;
        }
        final point = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 18)));
        lat = point.latitude;
        lng = point.longitude;
      } else {
        final saved = await SavedLocationStore(widget.currentUserId).load();
        if (!mounted || !_isSameSignedInUser) return;
        setState(() => _savedLocations = saved);
        final point = source == ChatShareLocation.home ? saved.home : saved.work;
        lat = point?.latitude; lng = point?.longitude;
      }
      if (!mounted || !_isSameSignedInUser) return;
      if (!validChatCoordinates(lat, lng)) {
        _notice(_tr('الموقع غير محفوظ. حدده في حسابك أولاً.', 'Location is not saved. Select it in your account first.'));
        return;
      }
      // Snapshot the exact point once. The receiver only receives this snapshot
      // if the sharer explicitly confirms, even if they move in the meantime.
      final shareLat = lat!, shareLng = lng!;
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_tr('إرسال الموقع', 'Share location')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(source == ChatShareLocation.home ? Icons.home_outlined :
                    source == ChatShareLocation.work ? Icons.work_outline : Icons.my_location,
                    color: Theme.of(dialogContext).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 8),
              Text(_tr('سيُرسل الموقع الدقيق إلى ${widget.otherUserName} في هذه المحادثة.',
                'The exact location will be shared with ${widget.otherUserName} in this chat.')),
              const SizedBox(height: 8),
              Text('${shareLat.toStringAsFixed(5)}, ${shareLng.toStringAsFixed(5)}',
                textDirection: TextDirection.ltr),
            ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_tr('إلغاء', 'Cancel'))),
            FilledButton(key: const Key('chat-confirm-location'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(_tr('تأكيد وإرسال', 'Confirm and send'))),
          ],
        ),
      );
      if (approved != true || !mounted || !_isSameSignedInUser) return;
      await _chatService.sendLocationMessage(
        chatId: widget.chatId, senderId: widget.currentUserId,
        senderName: widget.currentUserName, senderAvatar: widget.currentUserAvatar,
        locationName: name, latitude: shareLat, longitude: shareLng,
      );
      _notice(_tr('تم إرسال الموقع.', 'Location sent.'));
    } catch (_) {
      if (mounted) _notice(_tr('تعذر تحديد أو إرسال الموقع. تحقق من الإذن والاتصال.',
        'Could not locate or send your position. Check permission and connection.'));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
          appBar: AppBar(
            centerTitle: false,
            actions: [
              if (widget.supportCategory == null && widget.otherUserId != null &&
                  ModerationService.validId(widget.otherUserId!))
                ModerationActionsButton(targetType: ReportTarget.user,
                  targetId: widget.otherUserId!, targetUserId: widget.otherUserId, targetUserName: widget.otherUserName),
            ],
            title: Row(children: [
              ClipOval(child: SizedBox(width: 36, height: 36,
                child: _listingImage(widget.otherUserAvatar))),
              const SizedBox(width: 8),
              Expanded(child: Text(widget.otherUserName, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
          ),
          body: Column(
            children: [
              _listingContext(),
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
                          child: FilledButton.icon(
                            onPressed: () => setState(() {
                              _messagesStream = _chatService.getChatMessages(widget.chatId, limit: _historyWindow.limit);
                            }),
                            icon: const Icon(Icons.refresh),
                            label: Text(isArabic
                              ? 'تعذر تحميل الرسائل. أعد المحاولة'
                              : 'Could not load messages. Retry'),
                          ),
                        ),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final messages = snapshot.data ?? [];
                    // Reuse a number voluntarily shared by this account in this
                    // same conversation. It is not saved to the profile unless
                    // the user separately checks the save option.
                    if (_sessionWhatsApp == null) {
                      for (final message in messages) {
                        if (message.senderId == widget.currentUserId &&
                            RegExp(r'^https://wa\.me/\+?[1-9][0-9]{6,14}$').hasMatch(message.text.trim())) {
                          final digits = message.text.trim().split('/').last.replaceFirst('+', '');
                          _sessionWhatsApp = WhatsAppNumber.parse('+$digits');
                          if (_sessionWhatsApp != null) break;
                        }
                      }
                    }

                    if (messages.isEmpty) {
                      final l10n = AppLocalizations.of(context);
                      final isArabic =
                          Localizations.localeOf(context).languageCode == 'ar';
                      return Center(
                        child: Text(
                          l10n?.noMessagesYet ??
                              (isArabic
                                  ? 'هنا ستظهر الرسائل.'
                                  : 'Messages will appear here.'),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      );
                    }
                    final loadingOlder = snapshot.connectionState == ConnectionState.waiting;
                    final showOlder = loadingOlder || _historyWindow.canLoadMore(messages.length);
                    return ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 8,
                      ),
                      itemCount: messages.length + (showOlder ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == messages.length) {
                          return Center(child: TextButton.icon(
                            key: const ValueKey('load-older-messages'),
                            onPressed: loadingOlder ? null : _loadOlderMessages,
                            icon: loadingOlder
                              ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2))
                              : const Icon(Icons.history),
                            label: Text(loadingOlder
                              ? _tr('جاري تحميل الرسائل القديمة…','Loading older messages…')
                              : _tr('عرض رسائل أقدم','Load older messages')),
                          ));
                        }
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
              if (!_chatAllowed)
                Padding(padding: const EdgeInsets.all(14), child: Text(
                  _ownBlocked
                    ? _tr('المستخدم محظور. يمكنك إلغاء الحظر من القائمة.', 'User blocked. You can unblock from the menu.')
                    : _tr('التحقق من إمكانية المراسلة…', 'Checking messaging availability…'),
                  textAlign: TextAlign.center)),
              if (_chatAllowed)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                child: Consumer<EnhancedAuthService>(builder: (_, auth, __) {
                  return ChatQuickActions(
                    homeAvailable: _savedLocations.home?.isValid == true,
                    workAvailable: _savedLocations.work?.isValid == true,
                    busy: _sharing || _sending || !_isSameSignedInUser,
                    whatsappSaved: _savedWhatsApp != null || _sessionWhatsApp != null,
                    onLocation: _sendLocation, onWhatsApp: _shareWhatsApp,
                    onImage: () async {
                      if (_sharing) return;
                      setState(() => _sharing = true);
                      try { await _pickAndSendImage(); }
                      finally { if (mounted) setState(() => _sharing = false); }
                    },
                  );
                }),
              ),
              if (_chatAllowed)
              SafeArea(top: false, child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Row(children: [
                  Expanded(child: TextField(
                    controller: _messageController, textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(), maxLines: 3, minLines: 1,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.enterMessage,
                      filled: true, isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  )),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: _tr('إرسال', 'Send'),
                    icon: _sending || _sharing ? const SizedBox(width: 22, height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
                    onPressed: _sending || _sharing || !_isSameSignedInUser ? null : _sendMessage,
                  ),
                ]),
              )),
            ],
          ),
        );
  }
}
