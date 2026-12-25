import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Real report/block actions backed by Firestore collections
/// `reports` and `users/{uid}/blocked_users` (see firestore.rules).
class ReportBlockMenu extends StatelessWidget {
  final String targetType; // product | service
  final String targetId;
  final String targetTitle;
  final String? ownerId;
  const ReportBlockMenu({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    this.ownerId,
  });

  bool get _isOwner =>
      ownerId != null && ownerId == FirebaseAuth.instance.currentUser?.uid;

  Future<void> _report(BuildContext context) async {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              ar ? 'سجّل الدخول أولاً للإبلاغ' : 'Sign in first to report')));
      return;
    }
    final reasons = ar
        ? ['محتوى مخالف', 'احتيال', 'إعلان مكرر', 'أخرى']
        : ['Inappropriate', 'Scam', 'Duplicate', 'Other'];
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(ar ? 'سبب الإبلاغ' : 'Report reason'),
        children: reasons
            .map((r) => SimpleDialogOption(
                onPressed: () => Navigator.pop(c, r), child: Text(r)))
            .toList(),
      ),
    );
    if (reason == null || !context.mounted) return;
    try {
      await FirebaseFirestore.instance.collection('reports').add({
        'reporterId': user.uid,
        'targetType': targetType,
        'targetId': targetId,
        'targetTitle': targetTitle,
        'ownerId': ownerId,
        'reason': reason,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(ar ? 'تم إرسال الإبلاغ' : 'Report sent')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(ar ? 'تعذر إرسال الإبلاغ' : 'Could not send report')));
      }
    }
  }

  Future<void> _block(BuildContext context) async {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || ownerId == null || ownerId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(ar ? 'سجّل الدخول أولاً للحظر' : 'Sign in first to block')));
      return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('blocked_users')
          .doc(ownerId)
          .set({
        'blockedUserId': ownerId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(ar ? 'تم حظر المستخدم' : 'User blocked')));
        Navigator.of(context).maybePop();
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(ar ? 'تعذر الحظر' : 'Could not block user')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isOwner) return const SizedBox.shrink();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (v) => v == 'report' ? _report(context) : _block(context),
      itemBuilder: (_) => [
        PopupMenuItem(
            value: 'report',
            child: Text(ar ? 'إبلاغ عن الإعلان' : 'Report listing')),
        if (ownerId != null && ownerId!.isNotEmpty)
          PopupMenuItem(
              value: 'block', child: Text(ar ? 'حظر المستخدم' : 'Block user')),
      ],
    );
  }
}
