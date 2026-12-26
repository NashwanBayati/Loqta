import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String? senderAvatar;
  final String text;
  final DateTime timestamp;
  final bool isLocation;
  final bool isImage;
  final List<String> imagePaths;
  final double? latitude;
  final double? longitude;
  final String? locationName;

  ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    this.senderAvatar,
    required this.text,
    required this.timestamp,
    this.isLocation = false,
    this.isImage = false,
    this.imagePaths = const [],
    this.latitude,
    this.longitude,
    this.locationName,
  });

  Map<String, dynamic> toJson() => {
        'chat_id': chatId,
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_avatar': senderAvatar,
        'text': text,
        'timestamp': timestamp,
        'is_location': isLocation,
        'is_image': isImage,
        'image_paths': imagePaths,
        'latitude': latitude,
        'longitude': longitude,
        'location_name': locationName,
      };

  factory ChatMessage.fromJson(String id, Map<String, dynamic> json) {
    return ChatMessage(
      id: id,
      chatId: json['chat_id'] ?? '',
      senderId: json['sender_id'] ?? '',
      senderName: json['sender_name'] ?? 'Unknown',
      senderAvatar: json['sender_avatar'],
      text: json['text'] ?? '',
      timestamp: (json['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isLocation: json['is_location'] ?? false,
      isImage: json['is_image'] ?? false,
      imagePaths: (json['image_paths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      locationName: json['location_name'],
    );
  }
}

class Chat {
  final String id;
  final String participantId1;
  final String participantName1;
  final String? participantAvatar1;
  final String participantId2;
  final String participantName2;
  final String? participantAvatar2;
  final String lastMessage;
  final DateTime lastMessageTime;
  final bool isLocationMessage;
  final String? productId;
  final String? productTitle;
  final String? productImageUrl;
  final Map<String, int> unreadCount;
  final String? supportCategory, supportSubject;
  bool get isSupport => supportCategory != null;

  Chat({
    required this.id,
    required this.participantId1,
    required this.participantName1,
    this.participantAvatar1,
    required this.participantId2,
    required this.participantName2,
    this.participantAvatar2,
    required this.lastMessage,
    required this.lastMessageTime,
    this.isLocationMessage = false,
    this.productId,
    this.productTitle,
    this.productImageUrl,
    this.unreadCount = const {},
    this.supportCategory, this.supportSubject,
  });

  Map<String, dynamic> toJson() => {
        'participant_id_1': participantId1,
        'participant_name_1': participantName1,
        'participant_avatar_1': participantAvatar1,
        'participant_id_2': participantId2,
        'participant_name_2': participantName2,
        'participant_avatar_2': participantAvatar2,
        'last_message': lastMessage,
        'last_message_time': lastMessageTime,
        'is_location_message': isLocationMessage,
        'product_id': productId,
        'product_title': productTitle,
        'product_image_url': productImageUrl,
        'unread_count': unreadCount,
        if (isSupport) 'chat_type': 'support',
        if (supportCategory != null) 'support_category': supportCategory,
        if (supportSubject != null) 'support_subject': supportSubject,
      };

  factory Chat.fromJson(String id, Map<String, dynamic> json) {
    // Parse unread_count map from Firestore
    final unreadCountData = json['unread_count'] as Map<String, dynamic>?;
    final unreadCount = <String, int>{};
    if (unreadCountData != null) {
      unreadCountData.forEach((key, value) {
        unreadCount[key] = (value as num?)?.toInt() ?? 0;
      });
    }

    return Chat(
      id: id,
      participantId1: json['participant_id_1'] ?? '',
      participantName1: json['participant_name_1'] ?? 'Unknown',
      participantAvatar1: json['participant_avatar_1'],
      participantId2: json['participant_id_2'] ?? '',
      participantName2: json['participant_name_2'] ?? 'Unknown',
      participantAvatar2: json['participant_avatar_2'],
      lastMessage: json['last_message'] ?? '',
      lastMessageTime:
          (json['last_message_time'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isLocationMessage: json['is_location_message'] ?? false,
      productId: json['product_id'],
      productTitle: json['product_title'],
      productImageUrl: json['product_image_url'],
      unreadCount: unreadCount,
      supportCategory: json['chat_type'] == 'support' ? json['support_category'] as String? : null,
      supportSubject: json['chat_type'] == 'support' ? json['support_subject'] as String? : null,
    );
  }
}
