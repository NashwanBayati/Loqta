import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_message.dart';
import '../constants/chat_constants.dart';
import 'chat_performance.dart';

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
  final _targets = ChatSendTargetCache();

  void _rememberVerifiedChat(String senderId, String chatId, Map<String, dynamic> data) {
    final auth = FirebaseAuth.instance.currentUser;
    _targets.useAccount(auth?.uid);
    if (auth == null || auth.isAnonymous || auth.uid != senderId) return;
    final target = ChatSendTarget.fromData(data, senderId);
    if (target != null) _targets.remember(senderId, chatId, target);
  }

  Future<ChatSendTarget> _resolveSendTarget(String chatId, String senderId) async {
    final auth = FirebaseAuth.instance.currentUser;
    _targets.useAccount(auth?.uid);
    if (auth == null || auth.isAnonymous || auth.uid != senderId) {
      throw StateError('Sign in before sending');
    }
    final cached = _targets.get(senderId, chatId);
    if (cached != null) return cached;
    final chatData = (await _firestore.collection(ChatConstants.chatsCollection).doc(chatId).get()).data();
    if (chatData == null) throw StateError('Chat not found');
    final target = ChatSendTarget.fromData(chatData, senderId);
    if (target == null) throw StateError('Invalid chat participants');
    if (target.needsBackfill) await _ensureChatFields(chatId, chatData);
    final current = FirebaseAuth.instance.currentUser;
    if (current == null || current.isAnonymous || current.uid != senderId) {
      throw StateError('Account changed while preparing message');
    }
    _targets.remember(senderId, chatId, target.ready);
    return target.ready;
  }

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
      final newChatData = <String, dynamic>{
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
      };
      await chatDoc.set(newChatData);
      final sender = FirebaseAuth.instance.currentUser?.uid;
      if (sender != null) _rememberVerifiedChat(sender, chatId, newChatData);
    } else {
      // Backfill newer fields for existing chats created before this schema update.
      final data = docSnapshot.data() ?? <String, dynamic>{};
      final updates = <String, dynamic>{};
      if (data[ChatConstants.participantIds] == null) {
        updates[ChatConstants.participantIds] = [data[ChatConstants.participantId1], data[ChatConstants.participantId2]];
      }
      if (data[ChatConstants.unreadCount] == null) {
        updates[ChatConstants.unreadCount] = {userId1: 0, userId2: 0};
      }
      if (updates.isNotEmpty) {
        await chatDoc.update(updates);
      }
      final sender = FirebaseAuth.instance.currentUser?.uid;
      if (sender != null) _rememberVerifiedChat(sender, chatId, {...data, ...updates});
    }

    return chatId;
  }

  /// Get all chats for a user
  ///
  /// Returns a stream of chats where the user is a participant.
  Stream<List<Chat>> getUserChats(String userId) {
    // Listen to both modern and legacy participant indexes. Reading history is
    // side-effect free even when the owner has blocked the other participant.
    final collection = _firestore.collection(ChatConstants.chatsCollection);
    final queries = [
      collection.where(ChatConstants.participantIds, arrayContains: userId),
      collection.where(ChatConstants.participantId1, isEqualTo: userId),
      collection.where(ChatConstants.participantId2, isEqualTo: userId),
    ];
    final sources = <int, List<Chat>>{};
    final subscriptions = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    late StreamController<List<Chat>> controller;
    controller = StreamController<List<Chat>>(onListen: () {
      for (var index = 0; index < queries.length; index++) {
        final source = index;
        subscriptions.add(queries[index].snapshots().listen((snap) {
          if (controller.isClosed) return;
          try {
            // Reinsert the updated source last so equal timestamps use the
            // most recently received unread count/metadata.
            sources.remove(source);
            sources[source] = snap.docs.map((doc) {
              _rememberVerifiedChat(userId, doc.id, doc.data());
              return Chat.fromJson(doc.id, doc.data());
            }).toList();
            final chats = mergeAvailableChats(sources, queries.length);
            if (chats != null) controller.add(chats);
          } catch (e, stack) {
            controller.addError(e, stack);
          }
        }, onError: (Object error, StackTrace stack) {
          if (!controller.isClosed) controller.addError(error, stack);
        }));
      }
    }, onCancel: () async {
      await Future.wait(subscriptions.map((sub) => sub.cancel()));
    });
    return controller.stream;
  }

  /// Get messages for a specific chat
  ///
  /// Returns a stream of messages ordered by timestamp (newest first)
  Stream<List<ChatMessage>> getChatMessages(String chatId, {int limit = ChatHistoryWindow.pageSize}) {
    if (limit < 1) throw ArgumentError.value(limit, 'limit');
    return _firestore
        .collection(ChatConstants.chatsCollection)
        .doc(chatId)
        .collection(ChatConstants.messagesCollection)
        .orderBy(ChatConstants.timestamp, descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ChatMessage.fromJson(doc.id, doc.data()))
          .toList();
    });
  }

  /// Keep the optional previously shared WhatsApp number available even when
  /// its message is beyond the latest history window. Only search this chat's
  /// WhatsApp links when requested, and only return the caller's own message.
  Future<String?> findPreviousOwnWhatsAppLink(String chatId, String userId) async {
    final auth = FirebaseAuth.instance.currentUser;
    if (auth == null || auth.isAnonymous || auth.uid != userId) return null;
    final result = await _firestore.collection(ChatConstants.chatsCollection)
        .doc(chatId).collection(ChatConstants.messagesCollection)
        .where(ChatConstants.text, isGreaterThanOrEqualTo: 'https://wa.me/')
        .where(ChatConstants.text, isLessThan: 'https://wa.me0').get();
    if (FirebaseAuth.instance.currentUser?.uid != userId) return null;
    final matching = result.docs.map((d) => ChatMessage.fromJson(d.id,d.data()))
        .where((m) => m.senderId == userId &&
          RegExp(r'^https://wa\.me/\+?[1-9][0-9]{6,14}$').hasMatch(m.text.trim()))
        .toList()..sort((a,b) => b.timestamp.compareTo(a.timestamp));
    return matching.isEmpty ? null : matching.first.text.trim();
  }

  /// Backfill missing fields in old chat documents
  ///
  /// Ensures that all chats have participant_ids and unread_count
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

      final target = await _resolveSendTarget(chatId, senderId);
      final receiverId = target.receiverId;
      final chatRef = _firestore.collection(ChatConstants.chatsCollection).doc(chatId);
      final batch = _firestore.batch();
      batch.set(chatRef.collection(ChatConstants.messagesCollection).doc(), {
        ChatConstants.chatId: chatId,
        ChatConstants.senderId: senderId,
        ChatConstants.senderName: senderName,
        ChatConstants.senderAvatar: senderAvatar,
        ChatConstants.text: text,
        ChatConstants.timestamp: timestamp,
        ChatConstants.isLocation: false,
        ChatConstants.isImage: false,
        ChatConstants.imagePaths: const <String>[],
        if (!target.isSupport) 'receiverId': receiverId,
      });

      // Update last message in chat and increment unread count for receiver
      final updates = {
        ChatConstants.lastMessage: target.isSupport ? 'رسالة دعم جديدة' : text,
        ChatConstants.lastMessageTime: timestamp,
        ChatConstants.isLocationMessage: false,
      };

      // Increment unread count for receiver
      updates['${ChatConstants.unreadCount}.$receiverId'] = FieldValue.increment(1);

      batch.update(chatRef, updates);
      await batch.commit();
    } catch (e) {
      throw Exception('${ChatConstants.sendMessageError}: $e');
    }
  }

  /// Share a resolved, user-confirmed location. Coordinates never go into
  /// chat summaries or push previews. A single atomic batch prevents a
  /// successful message write followed by a failed unread/summary update.
  Future<void> sendLocationMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String? senderAvatar,
    required String locationName,
    required double latitude,
    required double longitude,
  }) async {
    if (!latitude.isFinite || !longitude.isFinite ||
        latitude.abs() > 90 || longitude.abs() > 180) {
      throw ArgumentError('Invalid location');
    }
    await _sendPrivateShare(
      chatId: chatId, senderId: senderId, senderName: senderName,
      senderAvatar: senderAvatar,
      text: _buildMapsUrl(latitude, longitude),
      summary: '📍 موقع مشترك',
      location: {ChatConstants.latitude: latitude,
        ChatConstants.longitude: longitude, ChatConstants.locationName: locationName},
    );
  }

  /// Send a digits-only WhatsApp action to the chat participant. The legacy
  /// push trigger copies raw text; omit receiverId for sensitive shares so
  /// a phone number never appears on a lock screen.
  Future<void> sendWhatsAppMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String? senderAvatar,
    required String link,
  }) async {
    if (!RegExp(r'^https://wa\.me/[1-9][0-9]{6,14}$').hasMatch(link)) {
      throw ArgumentError('Invalid WhatsApp link');
    }
    await _sendPrivateShare(
      chatId: chatId, senderId: senderId, senderName: senderName,
      senderAvatar: senderAvatar, text: link, summary: 'واتساب',
    );
  }

  Future<void> _sendPrivateShare({
    required String chatId,
    required String senderId,
    required String senderName,
    required String? senderAvatar,
    required String text,
    required String summary,
    Map<String, dynamic>? location,
  }) async {
    final chatRef = _firestore.collection(ChatConstants.chatsCollection).doc(chatId);
    final target = await _resolveSendTarget(chatId, senderId);
    final receiver = target.receiverId;
    final timestamp = DateTime.now();
    final batch = _firestore.batch();
    batch.set(chatRef.collection(ChatConstants.messagesCollection).doc(), {
      ChatConstants.chatId: chatId,
      ChatConstants.senderId: senderId,
      ChatConstants.senderName: senderName,
      ChatConstants.senderAvatar: senderAvatar,
      ChatConstants.text: text,
      ChatConstants.timestamp: timestamp,
      ChatConstants.isLocation: location != null,
      ChatConstants.isImage: false,
      ChatConstants.imagePaths: const <String>[],
      if (location != null) ...location,
    });
    batch.update(chatRef, {
      ChatConstants.lastMessage: target.isSupport ? 'رسالة دعم جديدة' : summary,
      ChatConstants.lastMessageTime: timestamp,
      ChatConstants.isLocationMessage: location != null,
      '${ChatConstants.unreadCount}.$receiver': FieldValue.increment(1),
    });
    await batch.commit();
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
      final target = await _resolveSendTarget(chatId, senderId);
      final receiverId = target.receiverId;
      final chatRef = _firestore.collection(ChatConstants.chatsCollection).doc(chatId);
      final batch = _firestore.batch();
      batch.set(chatRef.collection(ChatConstants.messagesCollection).doc(), {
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
        ChatConstants.lastMessage: target.isSupport ? 'رسالة دعم جديدة' : lastMessage,
        ChatConstants.lastMessageTime: timestamp,
        ChatConstants.isLocationMessage: false,
      };

      // Increment unread count for receiver
      updates['${ChatConstants.unreadCount}.$receiverId'] = FieldValue.increment(1);

      batch.update(chatRef, updates);
      await batch.commit();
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

  /// Personal archive never deletes the conversation or another user's messages.
  Stream<Set<String>> watchArchivedChats(String uid) => _firestore
      .collection('users').doc(uid).collection('archived_chats')
      .snapshots().map((snap) => snap.docs.map((d) => d.id).toSet());

  Future<void> setChatArchived(String chatId, bool archived) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) throw StateError('Sign in first');
    final ref = _firestore.collection('users').doc(user.uid)
        .collection('archived_chats').doc(chatId);
    if (archived) {
      await ref.set({'archivedAt': FieldValue.serverTimestamp()});
    } else {
      await ref.delete();
    }
  }

  /// Legacy callers now archive for the current participant only.
  Future<void> deleteChat(String chatId) => setChatArchived(chatId, true);

  /// Compatibility entry point: deleting a listing never erases shared chat history.
  @Deprecated('Listing deletion no longer deletes conversations')
  Future<void> deleteChatsForProduct(String productId) async {}

  /// Compatibility entry point for older listing deletion callers.
  /// Availability is derived from the listing itself, not a deletion schedule.
  Future<void> scheduleChatsDeletionForProduct(
    String productId, {
    Duration delay = const Duration(days: 7),
  }) async {}
}
