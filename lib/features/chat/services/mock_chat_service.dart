import 'dart:async';
import '../models/chat_message.dart';

/// Mock Chat Service für lokales Testen ohne Firebase
/// Speichert alle Daten nur im RAM (gehen bei App-Neustart verloren)
class MockChatService {
  // Singleton instance
  static final MockChatService _instance = MockChatService._internal();
  factory MockChatService() => _instance;
  MockChatService._internal();

  // In-Memory Speicher
  final Map<String, Chat> _chats = {};
  final Map<String, List<ChatMessage>> _messages = {};

  // StreamController für Echtzeit-Updates
  final _chatsController = StreamController<List<Chat>>.broadcast();
  final Map<String, StreamController<List<ChatMessage>>> _messageControllers =
      {};

  /// Get or create a chat between two users for a specific product
  Future<String> getOrCreateChat({
    required String userId1,
    required String userName1,
    required String? userAvatar1,
    required String userId2,
    required String userName2,
    required String? userAvatar2,
    required String productId,
    String? productTitle,
    String? productImageUrl,
  }) async {
    // Create deterministic chat ID including product
    final ids = [userId1, userId2]..sort();
    final chatId = '${ids[0]}_${ids[1]}_$productId';

    if (!_chats.containsKey(chatId)) {
      // Create new chat
      final chat = Chat(
        id: chatId,
        participantId1: userId1,
        participantName1: userName1,
        participantAvatar1: userAvatar1,
        participantId2: userId2,
        participantName2: userName2,
        participantAvatar2: userAvatar2,
        lastMessage: '',
        lastMessageTime: DateTime.now(),
        isLocationMessage: false,
        productTitle: productTitle,
        productImageUrl: productImageUrl,
      );
      _chats[chatId] = chat;
      _messages[chatId] = [];

      // Notify listeners
      _notifyChatsChanged();
    }

    return chatId;
  }

  /// Get all chats for a user
  Stream<List<Chat>> getUserChats(String userId) {
    // Emit current chats after stream subscription is ready
    Future.microtask(() {
      final chatList = _chats.values.toList()
        ..sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      _chatsController.add(chatList);
    });
    return _chatsController.stream;
  }

  /// Get messages for a chat
  Stream<List<ChatMessage>> getChatMessages(String chatId) {
    if (!_messageControllers.containsKey(chatId)) {
      _messageControllers[chatId] =
          StreamController<List<ChatMessage>>.broadcast();

      // Emit current messages after stream subscription is ready
      Future.microtask(() {
        if (_messages.containsKey(chatId) &&
            _messageControllers.containsKey(chatId)) {
          final messages = List<ChatMessage>.from(_messages[chatId]!)
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
          _messageControllers[chatId]!.add(messages);
        }
      });
    } else {
      // Already exists, emit current messages
      Future.microtask(() => _notifyMessagesChanged(chatId));
    }

    return _messageControllers[chatId]!.stream;
  }

  /// Send a text message
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    String? senderAvatar,
    required String text,
  }) async {
    if (text.trim().isEmpty) {
      throw Exception('النص فارغ');
    }

    final message = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      senderAvatar: senderAvatar,
      text: text.trim(),
      timestamp: DateTime.now(),
      isLocation: false,
    );

    // Add message
    if (!_messages.containsKey(chatId)) {
      _messages[chatId] = [];
    }
    _messages[chatId]!.add(message);

    // Update chat's last message
    if (_chats.containsKey(chatId)) {
      _chats[chatId] = Chat(
        id: _chats[chatId]!.id,
        participantId1: _chats[chatId]!.participantId1,
        participantName1: _chats[chatId]!.participantName1,
        participantAvatar1: _chats[chatId]!.participantAvatar1,
        participantId2: _chats[chatId]!.participantId2,
        participantName2: _chats[chatId]!.participantName2,
        participantAvatar2: _chats[chatId]!.participantAvatar2,
        lastMessage: text.trim(),
        lastMessageTime: DateTime.now(),
        isLocationMessage: false,
        productTitle: _chats[chatId]!.productTitle,
        productImageUrl: _chats[chatId]!.productImageUrl,
      );
    }

    // Notify listeners
    _notifyMessagesChanged(chatId);
    _notifyChatsChanged();

    _scheduleAutoReply(
      chatId: chatId,
      originalSenderId: senderId,
      replyText: 'تم الاستلام، شكراً لك 🙏',
    );
  }

  /// Send an image message (max 5 images)
  Future<void> sendImageMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    String? senderAvatar,
    required List<String> imagePaths,
    String? caption,
  }) async {
    if (imagePaths.isEmpty) {
      throw Exception('لا توجد صور');
    }

    final cappedPaths = imagePaths.take(5).toList();
    final message = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      senderAvatar: senderAvatar,
      text: caption?.trim() ?? '',
      timestamp: DateTime.now(),
      isImage: true,
      imagePaths: cappedPaths,
      isLocation: false,
    );

    if (!_messages.containsKey(chatId)) {
      _messages[chatId] = [];
    }
    _messages[chatId]!.add(message);

    if (_chats.containsKey(chatId)) {
      _chats[chatId] = Chat(
        id: _chats[chatId]!.id,
        participantId1: _chats[chatId]!.participantId1,
        participantName1: _chats[chatId]!.participantName1,
        participantAvatar1: _chats[chatId]!.participantAvatar1,
        participantId2: _chats[chatId]!.participantId2,
        participantName2: _chats[chatId]!.participantName2,
        participantAvatar2: _chats[chatId]!.participantAvatar2,
        lastMessage: cappedPaths.length == 1
            ? '📷 صورة'
            : '📷 ${cappedPaths.length} صور',
        lastMessageTime: DateTime.now(),
        isLocationMessage: false,
        productTitle: _chats[chatId]!.productTitle,
        productImageUrl: _chats[chatId]!.productImageUrl,
      );
    }

    _notifyMessagesChanged(chatId);
    _notifyChatsChanged();

    _scheduleAutoReply(
      chatId: chatId,
      originalSenderId: senderId,
      replyText: 'وصلتني الصور ✅',
    );
  }

  /// Send a location message
  Future<void> sendLocationMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    String? senderAvatar,
    required double latitude,
    required double longitude,
    String? locationName,
  }) async {
    final mapsUrl =
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    final message = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      senderAvatar: senderAvatar,
      text: mapsUrl,
      timestamp: DateTime.now(),
      isLocation: true,
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
    );

    // Add message
    if (!_messages.containsKey(chatId)) {
      _messages[chatId] = [];
    }
    _messages[chatId]!.add(message);

    // Update chat's last message
    if (_chats.containsKey(chatId)) {
      _chats[chatId] = Chat(
        id: _chats[chatId]!.id,
        participantId1: _chats[chatId]!.participantId1,
        participantName1: _chats[chatId]!.participantName1,
        participantAvatar1: _chats[chatId]!.participantAvatar1,
        participantId2: _chats[chatId]!.participantId2,
        participantName2: _chats[chatId]!.participantName2,
        participantAvatar2: _chats[chatId]!.participantAvatar2,
        lastMessage: locationName ?? 'موقع',
        lastMessageTime: DateTime.now(),
        isLocationMessage: true,
        productTitle: _chats[chatId]!.productTitle,
        productImageUrl: _chats[chatId]!.productImageUrl,
      );
    }

    // Notify listeners
    _notifyMessagesChanged(chatId);
    _notifyChatsChanged();

    _scheduleAutoReply(
      chatId: chatId,
      originalSenderId: senderId,
      replyText: 'شكراً، تم استلام الموقع 📍',
    );
  }

  void _scheduleAutoReply({
    required String chatId,
    required String originalSenderId,
    required String replyText,
  }) {
    Future.delayed(const Duration(milliseconds: 900), () {
      final chat = _chats[chatId];
      if (chat == null) return;

      final isSenderParticipant1 = chat.participantId1 == originalSenderId;
      final replySenderId =
          isSenderParticipant1 ? chat.participantId2 : chat.participantId1;
      final replySenderName =
          isSenderParticipant1 ? chat.participantName2 : chat.participantName1;
      final replySenderAvatar = isSenderParticipant1
          ? chat.participantAvatar2
          : chat.participantAvatar1;

      final replyMessage = ChatMessage(
        id: '${DateTime.now().millisecondsSinceEpoch}_auto',
        chatId: chatId,
        senderId: replySenderId,
        senderName: replySenderName,
        senderAvatar: replySenderAvatar,
        text: replyText,
        timestamp: DateTime.now(),
        isLocation: false,
      );

      _messages.putIfAbsent(chatId, () => []);
      _messages[chatId]!.add(replyMessage);

      _chats[chatId] = Chat(
        id: chat.id,
        participantId1: chat.participantId1,
        participantName1: chat.participantName1,
        participantAvatar1: chat.participantAvatar1,
        participantId2: chat.participantId2,
        participantName2: chat.participantName2,
        participantAvatar2: chat.participantAvatar2,
        lastMessage: replyText,
        lastMessageTime: DateTime.now(),
        isLocationMessage: false,
        productTitle: chat.productTitle,
        productImageUrl: chat.productImageUrl,
      );

      _notifyMessagesChanged(chatId);
      _notifyChatsChanged();
    });
  }

  /// Get current location (mock)
  Future<Map<String, double>> getCurrentLocation() async {
    // Return mock location (Baghdad coordinates)
    return {
      'latitude': 33.3152,
      'longitude': 44.3661,
    };
  }

  // Helper methods to notify listeners
  void _notifyChatsChanged() {
    final chatList = _chats.values.toList()
      ..sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
    _chatsController.add(chatList);
  }

  void _notifyMessagesChanged(String chatId) {
    if (_messages.containsKey(chatId) &&
        _messageControllers.containsKey(chatId)) {
      final messages = List<ChatMessage>.from(_messages[chatId]!)
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _messageControllers[chatId]!.add(messages);
    }
  }

  /// Dispose all controllers
  void dispose() {
    _chatsController.close();
    for (var controller in _messageControllers.values) {
      controller.close();
    }
  }
}
