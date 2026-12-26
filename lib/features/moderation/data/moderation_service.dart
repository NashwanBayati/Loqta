import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum ReportTarget { product, service, user }
enum ReportReason { scam, prohibited, harassment, misleading, other }

/// Moderation metadata contains no listing screenshots, phone numbers, coordinates,
/// or chat history. Admins access it through a separately protected queue.
class ModerationService {
  ModerationService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static bool validId(String id) =>
      RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id);

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Sign in to continue');
    }
    return user;
  }

  String _reportId(String uid, ReportTarget type, String target) =>
      '${uid}_${type.name}_$target';

  Future<void> report(ReportTarget type, String target, ReportReason reason,
      String details) async {
    final uid = _requireUser().uid;
    final text = details.trim();
    if (!validId(target) || text.length > 1000 ||
        (type == ReportTarget.user && target == uid)) {
      throw ArgumentError('Invalid report');
    }
    await _db.collection('moderation_reports')
        .doc(_reportId(uid, type, target))
        .set({
      'reporterUid': uid,
      'targetType': type.name,
      'targetId': target,
      'reason': reason.name,
      'details': text,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  CollectionReference<Map<String, dynamic>> _blocked(String uid) =>
      _db.collection('users').doc(uid).collection('blocked_users');

  Stream<bool> watchOwnBlock(String uid, String target) {
    if (!validId(target) || uid == target) return Stream.value(false);
    return _blocked(uid).doc(target).snapshots().map((doc) => doc.exists);
  }

  Stream<List<BlockedUser>> watchBlockedUsers(String uid) =>
      _blocked(uid).snapshots().map((snap) => snap.docs.map((d) =>
        BlockedUser(d.id, d.data()['displayName'] as String?)).toList());

  Future<void> setBlocked(String target, bool blocked, {String? displayName}) async {
    final uid = _requireUser().uid;
    if (!validId(target) || uid == target) {
      throw ArgumentError('Invalid blocked user');
    }
    final doc = _blocked(uid).doc(target);
    if (blocked) {
      final label = displayName?.trim();
      await doc.set({
        'createdAt': FieldValue.serverTimestamp(),
        if (label != null && label.isNotEmpty)
          'displayName': label.length > 120 ? label.substring(0, 120) : label,
      });
    } else {
      await doc.delete();
    }
  }

  Stream<List<ModerationReport>> watchReports({required bool pending}) {
    return _db.collection('moderation_reports')
        .where('status', isEqualTo: pending ? 'pending' : 'reviewed')
        .limit(100).snapshots().map((snap) {
      final rows = snap.docs.map(ModerationReport.fromDoc).toList();
      rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return rows;
    });
  }

  Future<void> review(String id, String outcome) async {
    final uid = _requireUser().uid;
    if (!['resolved', 'dismissed'].contains(outcome)) {
      throw ArgumentError('Invalid outcome');
    }
    await _db.collection('moderation_reports').doc(id).update({
      'status': 'reviewed',
      'outcome': outcome,
      'reviewedBy': uid,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
  }
}

class BlockedUser {
  const BlockedUser(this.id, this.displayName);
  final String id;
  final String? displayName;
}

class ModerationReport {
  const ModerationReport({required this.id, required this.reporterUid,
    required this.targetType, required this.targetId, required this.reason,
    required this.details, required this.createdAt, this.outcome});
  final String id, reporterUid, targetId, details;
  final ReportTarget targetType;
  final ReportReason reason;
  final DateTime createdAt;
  final String? outcome;

  factory ModerationReport.fromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    return ModerationReport(
      id: doc.id, reporterUid: d['reporterUid'] as String,
      targetType: ReportTarget.values.byName(d['targetType'] as String),
      targetId: d['targetId'] as String,
      reason: ReportReason.values.byName(d['reason'] as String),
      details: d['details'] as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
      outcome: d['outcome'] as String?,
    );
  }
}
