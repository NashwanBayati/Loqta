import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geolocator/geolocator.dart';
import '../models/chat_message.dart';
import '../constants/chat_constants.dart';

/// Service for managing chat functionality
/// Implements Singleton pattern to ensure single instance across the app
class ChatService {
  /// Set unreadCount to 0 for a user in a chat
  Future<void> markChatAsRead(
      {required String chatId, required String userId}) async {
    await _firestore
        .collection(ChatConstants.chatsCollection)
        .doc(chatId)
        .update({'${ChatConstants.unreadCount}.$userId': 0});
  }

  final FirebaseStorage _storage = FirebaseStorage.instance;
  Reference get storageRef => _storage.ref();
  // Singleton instance
  static final ChatService _instance = ChatService._internal();

  // Factory constructor returns the singleton instance
  factory ChatService() => _instance;

  // Private constructor
  ChatService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get or create a chat between two users
  ///
  /// Creates a deterministic chat ID from sorted user IDs to ensure
  /// the same chat is retrieved regardless of who initiates it.
  ///
  /// Returns the chat ID
  Future<String> getOrCreateChat({
    required String userId1,
    required String userName1,
    required String? userAvatar1,
    required String userId2,
    required String userName2,
    required String? userAvatar2,
    String? productId,
    String? productTitle,
    String? productImageUrl,
  }) async {
    // Create a deterministic chat ID from sorted user IDs and optional product ID.
    final ids = [userId1, userId2]..sort();
    final chatId = (productId != null && productId.isNotEmpty)
        ? '${ids[0]}_${ids[1]}_$productId'
        : '${ids[0]}_${ids[1]}';

    final chatDoc =
        _firestore.collection(ChatConstants.chatsCollection).doc(chatId);
    final docSnapshot = await chatDoc.get();

    if (!docSnapshot.exists) {
      final now = DateTime.now();
      await chatDoc.set({
        ChatConstants.participantId1: userId1,
        ChatConstants.participantName1: userName1,
        ChatConstants.participantAvatar1: userAvatar1,
        ChatConstants.participantId2: userId2,
        ChatConstants.participantName2: userName2,
        ChatConstants.participantAvatar2: userAvatar2,
        ChatConstants.participantIds: [userId1, userId2],
        ChatConstants.lastMessage: '',
        ChatConstants.lastMessageTime: now,
        ChatConstants.isLocationMessage: false,
        ChatConstants.productId: productId,
        ChatConstants.productTitle: productTitle,
        ChatConstants.productImageUrl: productImageUrl,
        ChatConstants.createdAt: now,
        ChatConstants.unreadCount: {userId1: 0, userId2: 0},
      });
    } else {
      // Backfill newer fields for existing chats created before this schema update.
      final data = docSnapshot.data() ?? <String, dynamic>{};
      final updates = <String, dynamic>{};
      if (data[ChatConstants.participantIds] == null) {
        updates[ChatConstants.participantIds] = [userId1, userId2];
      }
      if (data[ChatConstants.unreadCount] == null) {
        updates[ChatConstants.unreadCount] = {userId1: 0, userId2: 0};
      }
      if (productId != null && productId.isNotEmpty) {
        if (data[ChatConstants.productId] == null) {
          updates[ChatConstants.productId] = productId;
        }
        if (data[ChatConstants.productTitle] == null && productTitle != null) {
          updates[ChatConstants.productTitle] = productTitle;
        }
        if (data[ChatConstants.productImageUrl] == null &&
            productImageUrl != null) {
          updates[ChatConstants.productImageUrl] = productImageUrl;
        }
      }
      if (updates.isNotEmpty) {
        await chatDoc.update(updates);
      }
    }

    return chatId;
  }

  /// Get all chats for a user
  ///
  /// Returns a stream of chats where the user is a participant.
  Stream<List<Chat>> getUserChats(String userId) async* {
    if (userId.isEmpty || userId == 'guest_user') { yield []; return; }

    yield* _firestore
        .collection(ChatConstants.chatsCollection)
        .where(ChatConstants.participantIds, arrayContains: userId)
        .snapshots()
        .asyncMap((snapshot) async {
      final chats = <Chat>[];
      for (var doc in snapshot.docs) {
        final hidden = doc.data()['hidden_by'] as List? ?? const [];
        if (hidden.contains(userId)) continue;
        final chat = Chat.fromJson(doc.id, doc.data());
        chats.add(chat);
      }
      chats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      return chats;
    });
  }

  Future<void> _ensureChatProductImage(
    String chatId,
    Map<String, dynamic> chatData,
  ) async {
    final existingImage = chatData[ChatConstants.productImageUrl] as String?;
    final existingResolved = await _toDisplayableImageUrl(existingImage);
    if (existingResolved != null && existingResolved.isNotEmpty) {
      // Keep already valid remote image URL.
      return;
    }

    final linkedProductId = chatData[ChatConstants.productId] as String?;
    if (linkedProductId == null || linkedProductId.isEmpty) {
      return;
    }

    String? resolvedImageUrl;

    final productsDoc =
        await _firestore.collection('products').doc(linkedProductId).get();
    if (productsDoc.exists) {
      final data = productsDoc.data() ?? <String, dynamic>{};
      resolvedImageUrl =
          await _toDisplayableImageUrl(data['imageUrl'] as String?);

      final images = (data['images'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .where((url) => url.isNotEmpty)
          .toList();
      if ((resolvedImageUrl == null || resolvedImageUrl.isEmpty) &&
          images != null &&
          images.isNotEmpty) {
        for (final candidate in images) {
          final resolved = await _toDisplayableImageUrl(candidate);
          if (resolved != null && resolved.isNotEmpty) {
            resolvedImageUrl = resolved;
            break;
          }
        }
      }
    }

    if (resolvedImageUrl == null || resolvedImageUrl.isEmpty) {
      final publicDoc = await _firestore
          .collection('public_products')
          .doc(linkedProductId)
          .get();
      if (publicDoc.exists) {
        final data = publicDoc.data() ?? <String, dynamic>{};

        resolvedImageUrl =
            await _toDisplayableImageUrl(data['imageUrl'] as String?);

        final imagePaths = (data['imagePaths'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((url) => url.isNotEmpty)
            .toList();
        if ((resolvedImageUrl == null || resolvedImageUrl.isEmpty) &&
            imagePaths != null &&
            imagePaths.isNotEmpty) {
          for (final candidate in imagePaths) {
            final resolved = await _toDisplayableImageUrl(candidate);
            if (resolved != null && resolved.isNotEmpty) {
              resolvedImageUrl = resolved;
              break;
            }
          }
        }
      }
    }

    if (resolvedImageUrl != null && resolvedImageUrl.isNotEmpty) {
      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .update({ChatConstants.productImageUrl: resolvedImageUrl});
    }
  }

  Future<String?> _toDisplayableImageUrl(String? rawUrl) async {
    final value = rawUrl?.trim();
    if (value == null || value.isEmpty) {
      return null;
    }

    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }

    if (value.startsWith('gs://')) {
      try {
        return await FirebaseStorage.instance
            .refFromURL(value)
            .getDownloadURL();
      } catch (_) {
        return null;
      }
    }

    // Local file paths are not shareable across devices.
    return null;
  }

  /// Backfill old chats that only have participant_id_1 / participant_id_2.
  Future<void> _backfillLegacyChatsForUser(String userId) async {
    final chatsRef = _firestore.collection(ChatConstants.chatsCollection);

    final legacyAsP1 = await chatsRef
        .where(ChatConstants.participantId1, isEqualTo: userId)
        .get();
    final legacyAsP2 = await chatsRef
        .where(ChatConstants.participantId2, isEqualTo: userId)
        .get();

    final docsById = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final doc in legacyAsP1.docs) {
      docsById[doc.id] = doc;
    }
    for (final doc in legacyAsP2.docs) {
      docsById[doc.id] = doc;
    }

    for (final doc in docsById.values) {
      await _ensureChatFields(doc.id, doc.data());
    }
  }

  /// Get messages for a specific chat
  ///
  /// Returns a stream of messages ordered by timestamp (newest first)
  Stream<List<ChatMessage>> getChatMessages(String chatId) {
    return _firestore
        .collection(ChatConstants.chatsCollection)
        .doc(chatId)
        .collection(ChatConstants.messagesCollection)
        .orderBy(ChatConstants.timestamp, descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ChatMessage.fromJson(doc.id, doc.data()))
          .toList();
    });
  }

  /// Backfill missing fields in old chat documents
  ///
  /// Ensures that all chats have participant_ids, unread_count, and product_id
  Future<void> _ensureChatFields(
      String chatId, Map<String, dynamic> chatData) async {
    final updates = <String, dynamic>{};

    // Add participant_ids if missing
    if (chatData[ChatConstants.participantIds] == null) {
      final participant1 = chatData[ChatConstants.participantId1];
      final participant2 = chatData[ChatConstants.participantId2];
      if (participant1 != null && participant2 != null) {
        updates[ChatConstants.participantIds] = [participant1, participant2];
        print('[CHAT] Backfilling participant_ids for chat: $chatId');
      }
    }

    // Add unread_count if missing
    if (chatData[ChatConstants.unreadCount] == null) {
      final participant1 = chatData[ChatConstants.participantId1];
      final participant2 = chatData[ChatConstants.participantId2];
      if (participant1 != null && participant2 != null) {
        updates[ChatConstants.unreadCount] = {
          participant1: 0,
          participant2: 0,
        };
        print('[CHAT] Backfilling unread_count for chat: $chatId');
      }
    }

    // Try to extract product_id from chatId if missing
    if (chatData[ChatConstants.productId] == null) {
      final parts = chatId.split('_');
      if (parts.length > 2) {
        final potentialProductId = parts.sublist(2).join('_');
        if (potentialProductId.length > 10) {
          updates[ChatConstants.productId] = potentialProductId;
          print('[CHAT] Backfilling product_id for chat: $chatId');
        }
      }
    }

    // Apply updates if any
    if (updates.isNotEmpty) {
      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .update(updates);
      print('[CHAT] ✓ Backfilled ${updates.length} fields for chat: $chatId');
    }
  }

  /// Send a text message in a chat
  ///
  /// Sends the message and updates the chat's last message timestamp
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String? senderAvatar,
    required String text,
  }) async {
    if (text.trim().isEmpty) {
      throw ArgumentError('Message cannot be empty');
    }

    try {
      final timestamp = DateTime.now();

      // Get chat document to find the receiver
      final chatDoc = await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .get();

      final chatData = chatDoc.data();
      if (chatData == null) {
        throw Exception('Chat not found');
      }

      // Ensure chat has all required fields (backfill old chats)
      // Legacy chat membership fields must be migrated by an administrator.

      // Find the receiver (the other participant)
      // After backfill, participant_ids should exist
      var participantIds =
          (chatData[ChatConstants.participantIds] as List<dynamic>?) ?? [];

      // If still empty, get from individual fields
      if (participantIds.isEmpty) {
        final p1 = chatData[ChatConstants.participantId1];
        final p2 = chatData[ChatConstants.participantId2];
        if (p1 != null && p2 != null) {
          participantIds = [p1, p2];
        }
      }

      final receiverId = participantIds.firstWhere(
        (id) => id != senderId,
        orElse: () => null,
      );

      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .collection(ChatConstants.messagesCollection)
          .add({
        ChatConstants.chatId: chatId,
        ChatConstants.senderId: senderId,
        ChatConstants.senderName: senderName,
        ChatConstants.senderAvatar: senderAvatar,
        ChatConstants.text: text,
        ChatConstants.timestamp: timestamp,
        ChatConstants.isLocation: false,
        ChatConstants.isImage: false,
        ChatConstants.imagePaths: const <String>[],
        'receiverId': receiverId, // Für Push Notification
      });

      // Update last message in chat and increment unread count for receiver
      final updates = {
        ChatConstants.lastMessage: text,
        ChatConstants.lastMessageTime: timestamp,
        ChatConstants.isLocationMessage: false,
      };

      // Increment unread count for receiver
      if (receiverId != null) {
        updates['${ChatConstants.unreadCount}.$receiverId'] =
            FieldValue.increment(1);
      }

      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .update(updates);
    } catch (e) {
      throw Exception('${ChatConstants.sendMessageError}: $e');
    }
  }

  /// Send location message with GPS coordinates
  ///
  /// Requests location permission if needed, gets current position,
  /// and sends it as a message with coordinates.
  Future<void> sendLocationMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String? senderAvatar,
    required String locationName,
    double? latitude,
    double? longitude,
  }) async {
    try {
      double resolvedLat;
      double resolvedLng;

      if (latitude != null && longitude != null) {
        resolvedLat = latitude;
        resolvedLng = longitude;
      } else {
        // Request location permission when no explicit coordinates are provided.
        LocationPermission permission = await Geolocator.checkPermission();

        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) {
            throw Exception(ChatConstants.locationPermissionDenied);
          }
        }

        if (permission == LocationPermission.deniedForever) {
          throw Exception(ChatConstants.locationPermissionDeniedForever);
        }

        // Aktuellen Standort holen, falls locationName == 'Aktueller Standort'
        if (locationName == 'Aktueller Standort') {
          final position = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.high);
          resolvedLat = position.latitude;
          resolvedLng = position.longitude;
        } else {
          throw Exception('Keine Standortdaten verfügbar');
        }
      }

      final timestamp = DateTime.now();

      // Get chat document to find the receiver
      final chatDoc = await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .get();

      final chatData = chatDoc.data();
      if (chatData == null) {
        throw Exception('Chat not found');
      }

      // Ensure chat has required fields (participant_ids, unread_count, product_id)
      // Legacy chat membership fields must be migrated by an administrator.

      // Find the receiver (the other participant)
      final participantIds =
          (chatData[ChatConstants.participantIds] as List<dynamic>?) ?? [];
      final receiverId = participantIds.firstWhere(
        (id) => id != senderId,
        orElse: () => null,
      );

      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .collection(ChatConstants.messagesCollection)
          .add({
        ChatConstants.chatId: chatId,
        ChatConstants.senderId: senderId,
        ChatConstants.senderName: senderName,
        ChatConstants.senderAvatar: senderAvatar,
        ChatConstants.text: _buildMapsUrl(resolvedLat, resolvedLng),
        ChatConstants.latitude: resolvedLat,
        ChatConstants.longitude: resolvedLng,
        ChatConstants.locationName: locationName,
        ChatConstants.timestamp: timestamp,
        ChatConstants.isLocation: true,
        ChatConstants.isImage: false,
        ChatConstants.imagePaths: const <String>[],
      });

      // Update last message in chat and increment unread count for receiver
      final updates = {
        ChatConstants.lastMessage:
            '${ChatConstants.locationMessagePrefix}$locationName',
        ChatConstants.lastMessageTime: timestamp,
        ChatConstants.isLocationMessage: true,
      };

      // Increment unread count for receiver
      if (receiverId != null) {
        updates['${ChatConstants.unreadCount}.$receiverId'] =
            FieldValue.increment(1);
      }

      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .update(updates);
    } catch (e) {
      throw Exception('${ChatConstants.sendLocationError}: $e');
    }
  }

  String _buildMapsUrl(double latitude, double longitude) {
    return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
  }

  /// Send an image message with optional caption (up to 5 image paths).
  Future<void> sendImageMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String? senderAvatar,
    required List<String> imagePaths,
    String? caption,
  }) async {
    if (imagePaths.isEmpty) {
      throw ArgumentError('At least one image is required');
    }

    final cappedPaths = imagePaths.take(5).toList();
    final timestamp = DateTime.now();
    final trimmedCaption = caption?.trim() ?? '';

    try {
      // Get chat document to find the receiver
      final chatDoc = await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .get();

      final chatData = chatDoc.data();
      if (chatData == null) {
        throw Exception('Chat not found');
      }

      // Ensure chat has required fields (participant_ids, unread_count, product_id)
      // Legacy chat membership fields must be migrated by an administrator.

      // Find the receiver (the other participant)
      final participantIds =
          (chatData[ChatConstants.participantIds] as List<dynamic>?) ?? [];
      final receiverId = participantIds.firstWhere(
        (id) => id != senderId,
        orElse: () => null,
      );

      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .collection(ChatConstants.messagesCollection)
          .add({
        ChatConstants.chatId: chatId,
        ChatConstants.senderId: senderId,
        ChatConstants.senderName: senderName,
        ChatConstants.senderAvatar: senderAvatar,
        ChatConstants.text: trimmedCaption,
        ChatConstants.timestamp: timestamp,
        ChatConstants.isLocation: false,
        ChatConstants.isImage: true,
        ChatConstants.imagePaths: cappedPaths,
      });

      final lastMessage =
          cappedPaths.length == 1 ? '📷 صورة' : '📷 ${cappedPaths.length} صور';

      final updates = {
        ChatConstants.lastMessage: lastMessage,
        ChatConstants.lastMessageTime: timestamp,
        ChatConstants.isLocationMessage: false,
      };

      // Increment unread count for receiver
      if (receiverId != null) {
        updates['${ChatConstants.unreadCount}.$receiverId'] =
            FieldValue.increment(1);
      }

      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .update(updates);
    } catch (e) {
      throw Exception('${ChatConstants.sendMessageError}: $e');
    }
  }

  /// Get current GPS location
  ///
  /// Requests permission if needed and returns the device's current position.
  /// Throws exception if permission is denied.
  Future<Position> getCurrentLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception(ChatConstants.locationPermissionDenied);
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(ChatConstants.locationPermissionDeniedForever);
    }

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 10),
      );
    } catch (e) {
      throw Exception('${ChatConstants.locationError}: $e');
    }
  }

  /// Mark all messages in a chat as read for the current user
  ///
  /// Resets the unread count for the specified user to 0
  Future<void> markAsRead(String chatId, String userId) async {
    try {
      await _firestore
          .collection(ChatConstants.chatsCollection)
          .doc(chatId)
          .update({
        '${ChatConstants.unreadCount}.$userId': 0,
      });
    } catch (e) {
      // Silently fail if chat doesn't exist or user has no unread messages
      print('markAsRead error: $e');
    }
  }

  /// Hide a chat for this participant; the other participant retains history.
  Future<void> hideChat(String chatId, String userId) async {
    await _firestore.collection(ChatConstants.chatsCollection).doc(chatId).update({'hidden_by': FieldValue.arrayUnion([userId])});
  }

  /// Delete all chats linked to a product and their message history.
  Future<void> deleteChatsForProduct(String productId) async {
    final linkedChats = await _firestore
        .collection(ChatConstants.chatsCollection)
        .where(ChatConstants.productId, isEqualTo: productId)
        .get();

    for (final chatDoc in linkedChats.docs) {
      await _deleteMessagesSubcollection(chatDoc.reference);
      await chatDoc.reference.delete();
    }
  }

  /// Mark chats linked to a listing for deletion after a grace period.
  Future<void> scheduleChatsDeletionForProduct(
    String productId, {
    Duration delay = const Duration(days: 7),
  }) async {
    final linkedChats = await _firestore
        .collection(ChatConstants.chatsCollection)
        .where(ChatConstants.productId, isEqualTo: productId)
        .get();

    if (linkedChats.docs.isEmpty) {
      return;
    }

    final deleteAfter = Timestamp.fromDate(DateTime.now().add(delay));
    final batch = _firestore.batch();

    for (final chatDoc in linkedChats.docs) {
      batch.update(chatDoc.reference, {
        ChatConstants.linkedListingDeleted: true,
        ChatConstants.chatDeleteScheduledAt: FieldValue.serverTimestamp(),
        ChatConstants.chatDeleteAfter: deleteAfter,
      });
    }

    await batch.commit();
  }

  Future<void> _deleteMessagesSubcollection(
    DocumentReference<Map<String, dynamic>> chatRef,
  ) async {
    while (true) {
      final messagesBatch = await chatRef
          .collection(ChatConstants.messagesCollection)
          .limit(400)
          .get();

      if (messagesBatch.docs.isEmpty) {
        break;
      }

      final batch = _firestore.batch();
      for (final messageDoc in messagesBatch.docs) {
        batch.delete(messageDoc.reference);
      }
      await batch.commit();
    }
  }
}
