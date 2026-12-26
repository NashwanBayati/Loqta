import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/enhanced_auth_service.dart';
import '../data/moderation_service.dart';

String modTr(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

String reportReasonLabel(BuildContext context, ReportReason reason) =>
    switch (reason) {
      ReportReason.scam => modTr(context, 'احتيال', 'Scam'),
      ReportReason.prohibited => modTr(context, 'محتوى ممنوع', 'Prohibited content'),
      ReportReason.harassment => modTr(context, 'مضايقة أو إساءة', 'Harassment'),
      ReportReason.misleading => modTr(context, 'معلومات مضللة', 'Misleading information'),
      ReportReason.other => modTr(context, 'سبب آخر', 'Other'),
    };

String reportTargetLabel(BuildContext context, ReportTarget type) =>
    switch (type) {
      ReportTarget.product => modTr(context, 'منتج', 'Product'),
      ReportTarget.service => modTr(context, 'خدمة', 'Service'),
      ReportTarget.user => modTr(context, 'مستخدم', 'User'),
    };

typedef ReportCallback = Future<void> Function(ReportReason reason, String details);

class ReportDialog extends StatefulWidget {
  const ReportDialog({super.key, required this.target, required this.submit});
  final ReportTarget target;
  final ReportCallback submit;
  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  final _details = TextEditingController();
  ReportReason _reason = ReportReason.scam;
  bool _sending = false;
  String? _error;
  @override
  void dispose() { _details.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_sending) return;
    setState(() { _sending = true; _error = null; });
    try {
      await widget.submit(_reason, _details.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = modTr(context, 'تعذر إرسال البلاغ، ربما أُرسل سابقاً. حاول مرة أخرى.',
            'Could not submit the report. It may already have been submitted.');
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: AlertDialog(
      title: Text(modTr(context, 'إبلاغ الإدارة', 'Report to moderation')),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(reportTargetLabel(context, widget.target)),
          const SizedBox(height: 12),
          DropdownButtonFormField<ReportReason>(
            key: const ValueKey('report-reason'),
            value: _reason,
            decoration: InputDecoration(labelText: modTr(context, 'السبب', 'Reason')),
            isExpanded: true,
            items: [for (final reason in ReportReason.values)
              DropdownMenuItem(value: reason, child: Text(reportReasonLabel(context, reason)))],
            onChanged: _sending ? null : (value) => setState(() => _reason = value!),
          ),
          const SizedBox(height: 12),
          TextField(key: const ValueKey('report-details'), controller: _details,
            maxLength: 1000, minLines: 2, maxLines: 4, enabled: !_sending,
            decoration: InputDecoration(
              labelText: modTr(context, 'تفاصيل اختيارية', 'Optional details'),
              helperText: modTr(context, 'لا تكتب معلومات خاصة.', 'Do not include private information.'),
            )),
          Text(modTr(context, 'البلاغ يصل للمشرفين فقط.', 'Only moderators can see your report.')),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      )),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context),
          child: Text(modTr(context, 'إلغاء', 'Cancel'))),
        FilledButton(key: const ValueKey('submit-report'),
          onPressed: _sending ? null : _submit,
          child: Text(modTr(context, 'إرسال البلاغ', 'Submit report'))),
      ],
    ),
  );
}

class ModerationActionsButton extends StatefulWidget {
  const ModerationActionsButton({super.key, required this.targetType,
    required this.targetId, this.targetUserId, this.targetUserName});
  final ReportTarget targetType;
  final String targetId;
  final String? targetUserId, targetUserName;

  @override
  State<ModerationActionsButton> createState() => _ModerationActionsButtonState();
}

class _ModerationActionsButtonState extends State<ModerationActionsButton> {
  late final _service = context.read<ModerationService?>() ?? ModerationService();
  String? _streamKey;
  Stream<bool>? _blockStream;

  Future<void> _report(ReportTarget kind, String id) async {
    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ReportDialog(target: kind,
        submit: (reason, details) => _service.report(kind, id, reason, details)),
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(modTr(context, 'وصل بلاغك إلى الإدارة.', 'Your report was sent to moderation.'))));
    }
  }

  Future<void> _block(String uid, bool block) async {
    final confirmed = await showDialog<bool>(context: context,
      builder: (ctx) => AlertDialog(
        title: Text(block ? modTr(ctx, 'حظر المستخدم؟', 'Block user?') : modTr(ctx, 'إلغاء الحظر؟', 'Unblock user?')),
        content: Text(block
          ? modTr(ctx, 'لن يتمكن أي منكما من إرسال رسائل جديدة للآخر. تبقى المحادثات السابقة محفوظة.', 'Neither of you can send new messages to the other. Existing messages remain available.')
          : modTr(ctx, 'يمكنكما مراسلة بعضكما مجدداً ما لم يحظرك المستخدم الآخر.', 'You can message each other again unless the other person has blocked you.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(modTr(ctx, 'إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
            child: Text(block ? modTr(ctx, 'حظر', 'Block') : modTr(ctx, 'إلغاء الحظر', 'Unblock'))),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await _service.setBlocked(uid, block, displayName: widget.targetUserName);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        modTr(context, 'تعذر تحديث الحظر. حاول مجدداً.', 'Could not update block. Try again.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.user?.uid;
    final user = widget.targetUserId;
    if (!ModerationService.validId(widget.targetId) ||
        (uid != null && uid == user)) return const SizedBox.shrink();
    final mayBlock = uid != null && !auth.isGuest && auth.user?.isAnonymous == false &&
        user != null && ModerationService.validId(user) && uid != user;
    final key = mayBlock ? '$uid/$user' : null;
    if (key != _streamKey) {
      _streamKey = key;
      _blockStream = mayBlock ? _service.watchOwnBlock(uid, user) : null;
    }
    return StreamBuilder<bool>(
      key: ValueKey(key), stream: _blockStream,
      builder: (context, snap) {
        final blocked = snap.data == true;
        return PopupMenuButton<String>(
          key: const ValueKey('moderation-menu'),
          tooltip: modTr(context, 'الإبلاغ والحظر', 'Report and block'),
          icon: const Icon(Icons.more_vert),
          onSelected: (action) {
            if (auth.isGuest || uid == null || auth.user?.isAnonymous != false) {
              Navigator.pushNamed(context, '/auth');
              return;
            }
            if (action == 'report') _report(widget.targetType, widget.targetId);
            if (action == 'user' && user != null) _report(ReportTarget.user, user);
            if (action == 'block' && user != null) _block(user, !blocked);
          },
          itemBuilder: (context) => [
            PopupMenuItem(value: 'report', child: Text(
              widget.targetType == ReportTarget.user
                ? modTr(context, 'إبلاغ عن المستخدم', 'Report user')
                : modTr(context, 'إبلاغ عن الإعلان', 'Report listing'))),
            if (widget.targetType != ReportTarget.user && user != null && ModerationService.validId(user))
              PopupMenuItem(value: 'user', child: Text(modTr(context, 'إبلاغ عن المستخدم', 'Report user'))),
            if (mayBlock && snap.hasData && !snap.hasError)
              PopupMenuItem(value: 'block', child: Text(blocked
                ? modTr(context, 'إلغاء الحظر', 'Unblock user')
                : modTr(context, 'حظر المستخدم', 'Block user'))),
          ],
        );
      },
    );
  }
}
