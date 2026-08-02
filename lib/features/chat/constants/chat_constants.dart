/// Constants for Chat feature
class ChatConstants {
  // Firestore collection names
  static const String chatsCollection = 'chats';
  static const String messagesCollection = 'messages';

  // Field names in Firestore documents
  static const String participantId1 = 'participant_id_1';
  static const String participantId2 = 'participant_id_2';
  static const String participantName1 = 'participant_name_1';
  static const String participantName2 = 'participant_name_2';
  static const String participantAvatar1 = 'participant_avatar_1';
  static const String participantAvatar2 = 'participant_avatar_2';
  static const String participantIds = 'participant_ids';
  static const String lastMessage = 'last_message';
  static const String lastMessageTime = 'last_message_time';
  static const String isLocationMessage = 'is_location_message';
  static const String productId = 'product_id';
  static const String productTitle = 'product_title';
  static const String productImageUrl = 'product_image_url';
  static const String createdAt = 'created_at';
  static const String unreadCount = 'unread_count';
  static const String chatDeleteScheduledAt = 'chat_delete_scheduled_at';
  static const String chatDeleteAfter = 'chat_delete_after';
  static const String linkedListingDeleted = 'linked_listing_deleted';

  // Message field names
  static const String chatId = 'chat_id';
  static const String senderId = 'sender_id';
  static const String senderName = 'sender_name';
  static const String senderAvatar = 'sender_avatar';
  static const String text = 'text';
  static const String timestamp = 'timestamp';
  static const String isLocation = 'is_location';
  static const String isImage = 'is_image';
  static const String imagePaths = 'image_paths';
  static const String latitude = 'latitude';
  static const String longitude = 'longitude';
  static const String locationName = 'location_name';

  // Error messages
  static const String locationPermissionDenied = 'تم رفض إذن الموقع';
  static const String locationPermissionDeniedForever =
      'تم رفض إذن الموقع بشكل دائم. يرجى تفعيله من الإعدادات';
  static const String locationError = 'خطأ في الحصول على الموقع';
  static const String sendMessageError = 'خطأ في إرسال الرسالة';
  static const String sendLocationError = 'خطأ في إرسال الموقع';

  // UI labels
  static const String locationMessagePrefix = '📍 ';
  static const String typeMessageHint = 'اكتب رسالة...';
  static const String sendLocationTooltip = 'إرسال الموقع';
  static const String noChatsYet = 'لا توجد محادثات بعد';
  static const String loginToChat = 'يرجى تسجيل الدخول للدردشة';
  static const String noMessagesYet = 'لا توجد رسائل بعد';
  static const String activeNow = 'نشط الآن';
  static const String sharedLocation = 'الموقع المشاركة';
}
