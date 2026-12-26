import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../chat/constants/chat_constants.dart';

import 'support_request.dart';
export 'support_request.dart';

class SupportUnavailable implements Exception {
  const SupportUnavailable();
}

class SupportChatResult {
  final String chatId;
  final String adminUid;
  final String senderUid;
  final String senderName;
  final String? senderAvatar;
  final String subject, category;
  final bool alreadySent;

  const SupportChatResult({
    required this.chatId,
    required this.adminUid,
    required this.senderUid,
    required this.senderName,
    this.senderAvatar,
    required this.subject,
    required this.category,
    this.alreadySent = false,
  });
}

/// Support uses the normal chat schema; the destination is derived exclusively
/// from the authenticated, server-verified administrator configuration.
class SupportChatService {
  SupportChatService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const adminName = 'إدارة لگطة';
  static const configCollection = 'support_config';
  static const configDocument = 'contact';
  static const chatTypeField = 'chat_type';
  static const supportType = 'support';
  static const categoryField = 'support_category';
  static const subjectField = 'support_subject';
  static const receiverField = 'support_receiver_uid';
  static const requesterField = 'support_requester_uid';

  DocumentReference<Map<String, dynamic>> get _config =>
      _firestore.collection(configCollection).doc(configDocument);

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Sign in before contacting support.');
    }
    return user;
  }

  /// The ID is retained by the form for retries. Each new form gets a new ID.
  String newRequestId() =>
      'support_${_firestore.collection(ChatConstants.chatsCollection).doc().id}';

  bool _isValidUid(Object? value) =>
      value is String &&
      value.isNotEmpty &&
      value.length <= 128 &&
      !value.contains('/');

  /// Used to display availability only. Submit independently verifies it again
  /// inside the Firestore transaction; an offline cached recipient is never used.
  Future<bool> isAvailable() async {
    final user = _requireUser();
    DocumentSnapshot<Map<String, dynamic>> config;
    try {
      config = await _config.get(const GetOptions(source: Source.server));
    } on FirebaseException catch (error) {
      // A stale/deactivated receiver is denied by the server configuration
      // read rule. Show support unavailable without reading another profile.
      if (error.code == 'permission-denied') return false;
      rethrow;
    }
    final value = config.data()?['admin_uid'];
    if (!_isValidUid(value) || value == user.uid) return false;
    // The configuration is admin-managed; the write rules re-check the
    // recipient role atomically when the support chat is created.
    return true;
  }

  Future<String?> configuredReceiver() async {
    _requireUser();
    final snapshot = await _config.get(const GetOptions(source: Source.server));
    final value = snapshot.data()?['admin_uid'];
    return _isValidUid(value) ? value as String : null;
  }

  /// This operation deliberately assigns only the currently authenticated admin,
  /// never a caller-provided UID. An existing different receiver is left intact.
  Future<void> enableForMyAccount() async {
    final user = _requireUser();
    final profile = _firestore.collection('users').doc(user.uid);
    await _firestore.runTransaction((transaction) async {
      final profileData = (await transaction.get(profile)).data();
      if (profileData?['isAdmin'] != true)
        throw StateError('Not an administrator.');
      final existing = (await transaction.get(_config)).data()?['admin_uid'];
      if (existing != null && existing != user.uid) {
        throw StateError(
          'Another administrator already receives support requests.',
        );
      }
      transaction.set(_config, {
        'admin_uid': user.uid,
        'updated_at': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> disableForMyAccount() async {
    final user = _requireUser();
    await _firestore.runTransaction((transaction) async {
      final profile = await transaction.get(
        _firestore.collection('users').doc(user.uid),
      );
      if (profile.data()?['isAdmin'] != true)
        throw StateError('Not an administrator.');
      final current = await transaction.get(_config);
      if (current.data()?['admin_uid'] != user.uid) {
        throw StateError('Only the configured receiver can disable requests.');
      }
      transaction.delete(_config);
    });
  }

  /// Creates the new thread and initial message atomically (or neither). The
  /// support-specific rules check the configured receiver and the initial message
  /// using getAfter. Transactions also make retries of one request ID idempotent.
  Future<SupportChatResult> submit({
    required String requestId,
    required SupportRequestDraft draft,
    String? displayName,
    String? avatar,
  }) async {
    final user = _requireUser();
    if (!RegExp(r'^support_[A-Za-z0-9]{20}$').hasMatch(requestId)) {
      throw ArgumentError('Invalid support request ID');
    }

    final preferredName = (displayName ?? user.displayName ?? '').trim();
    final senderName = preferredName.isEmpty
        ? 'مستخدم لگطة'
        : (preferredName.length > 120
              ? preferredName.substring(0, 120)
              : preferredName);
    // No email, recovery number, precise location, or other profile info is
    // copied into a support chat, unless the user writes it in the request.
    final photo = (avatar ?? user.photoURL)?.trim();
    final senderAvatar = (photo == null || photo.isEmpty || photo.length > 2048)
        ? null
        : photo;
    final chatRef = _firestore
        .collection(ChatConstants.chatsCollection)
        .doc(requestId);
    final firstRef = chatRef
        .collection(ChatConstants.messagesCollection)
        .doc('initial');

    return _firestore.runTransaction<SupportChatResult>((transaction) async {
      final current = _requireUser();
      if (current.uid != user.uid) throw StateError('Account changed.');

      // A retry after an uncertain network response uses the same ID. Return
      // the original successful request without overwriting it or resending.
      final existing = await transaction.get(chatRef);
      if (existing.exists) {
        final data = existing.data()!;
        final existingReceiver = data[receiverField];
        if (data[chatTypeField] != supportType ||
            data[requesterField] != user.uid ||
            !_isValidUid(existingReceiver)) {
          throw StateError('Request ID conflict.');
        }
        final first = await transaction.get(firstRef);
        if (!first.exists) throw StateError('Incomplete request.');
        return SupportChatResult(
          chatId: requestId,
          adminUid: existingReceiver as String,
          senderUid: user.uid,
          senderName:
              (data[ChatConstants.participantName1] as String?) ?? senderName,
          senderAvatar: data[ChatConstants.participantAvatar1] as String?,
          subject: (data[subjectField] as String?) ?? draft.subject,
          category: (data[categoryField] as String?) ?? draft.category.name,
          alreadySent: true,
        );
      }

      final config = await transaction.get(_config);
      final adminValue = config.data()?['admin_uid'];
      if (!_isValidUid(adminValue) || adminValue == user.uid) {
        throw const SupportUnavailable();
      }
      final adminUid = adminValue as String;
      // A regular requester must not read the recipient's private account.
      // Firestore's validSupportChat enforces the current admin role server-side.
      final senderProfile = await transaction.get(
        _firestore.collection('users').doc(user.uid),
      );
      if (!senderProfile.exists) throw StateError('Profile unavailable.');

      transaction.set(chatRef, {
        chatTypeField: supportType,
        categoryField: draft.category.name,
        subjectField: draft.subject,
        receiverField: adminUid,
        requesterField: user.uid,
        ChatConstants.participantId1: user.uid,
        ChatConstants.participantName1: senderName,
        ChatConstants.participantAvatar1: senderAvatar,
        ChatConstants.participantId2: adminUid,
        ChatConstants.participantName2: adminName,
        ChatConstants.participantAvatar2: null,
        ChatConstants.participantIds: [user.uid, adminUid],
        ChatConstants.lastMessage: 'طلب جديد للإدارة',
        ChatConstants.lastMessageTime: FieldValue.serverTimestamp(),
        ChatConstants.createdAt: FieldValue.serverTimestamp(),
        ChatConstants.isLocationMessage: false,
        ChatConstants.productId: '',
        ChatConstants.productTitle: draft.subject,
        ChatConstants.productImageUrl: null,
        ChatConstants.unreadCount: {user.uid: 0, adminUid: 1},
      });

      transaction.set(firstRef, {
        ChatConstants.chatId: requestId,
        ChatConstants.senderId: user.uid,
        ChatConstants.senderName: senderName,
        ChatConstants.senderAvatar: senderAvatar,
        ChatConstants.text: draft.details,
        ChatConstants.timestamp: FieldValue.serverTimestamp(),
        ChatConstants.isLocation: false,
        ChatConstants.isImage: false,
        ChatConstants.imagePaths: const <String>[],
        // Do not copy the sensitive complaint body to legacy push previews.
        // The atomic unread count still alerts in the normal Messages inbox.
      });

      return SupportChatResult(
        chatId: requestId,
        adminUid: adminUid,
        senderUid: user.uid,
        senderName: senderName,
        senderAvatar: senderAvatar,
        subject: draft.subject,
        category: draft.category.name,
      );
    });
  }
}
