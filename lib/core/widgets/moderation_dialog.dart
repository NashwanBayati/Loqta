import 'package:flutter/material.dart';

class ModerationReportDraft {
  const ModerationReportDraft(this.reason, this.note);
  final String reason;
  final String? note;
}

String _tr(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

/// The selected reason and optional note are local drafts until the explicit
/// Submit button. Dismiss/back/cancel never invokes a backend method.
Future<ModerationReportDraft?> showModerationReportDialog(
  BuildContext context,
) => showDialog<ModerationReportDraft>(
  context: context,
  builder: (_) => const _ModerationReportDialog(),
);

class _ModerationReportDialog extends StatefulWidget {
  const _ModerationReportDialog();
  @override
  State<_ModerationReportDialog> createState() =>
      _ModerationReportDialogState();
}

class _ModerationReportDialogState extends State<_ModerationReportDialog> {
  static const reasons = <String, List<String>>{
    'spam': ['محتوى مزعج أو متكرر', 'Spam'],
    'fraud': ['احتيال', 'Fraud'],
    'harassment': ['مضايقة', 'Harassment'],
    'unsafe': ['خطر على السلامة', 'Unsafe'],
    'inappropriate': ['محتوى غير مناسب', 'Inappropriate'],
    'other': ['سبب آخر', 'Other'],
  };
  String? selected;
  final note = TextEditingController();
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, 'إرسال بلاغ', 'Submit report')),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr(
              context,
              'اختر السبب. سيُرسل البلاغ إلى فريق المراجعة.',
              'Choose a reason. The report goes to the review team.',
            ),
          ),
          const SizedBox(height: 12),
          ...reasons.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton(
                onPressed: () => setState(() => selected = entry.key),
                style: selected == entry.key
                    ? OutlinedButton.styleFrom(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .secondaryContainer,
                      )
                    : null,
                child: Row(
                  children: [
                    Icon(
                      selected == entry.key
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_tr(context, entry.value[0], entry.value[1])),
                    ),
                  ],
                ),
              ),
            ),
          ),
          TextField(
            controller: note,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: _tr(context, 'ملاحظة اختيارية', 'Optional note'),
              hintText: _tr(
                context,
                'لا تضع معلومات شخصية حساسة',
                'Do not include sensitive personal information',
              ),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(_tr(context, 'إلغاء', 'Cancel')),
      ),
      FilledButton(
        onPressed: selected == null
            ? null
            : () => Navigator.pop(
                context,
                ModerationReportDraft(
                  selected!,
                  note.text.trim().isEmpty ? null : note.text.trim(),
                ),
              ),
        child: Text(_tr(context, 'إرسال البلاغ', 'Submit report')),
      ),
    ],
  );
}

Future<bool> confirmMarketplaceBlock(
  BuildContext context, {
  required bool active,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          active
              ? _tr(c, 'حظر المستخدم؟', 'Block user?')
              : _tr(c, 'إلغاء الحظر؟', 'Unblock user?'),
        ),
        content: Text(
          active
              ? _tr(
                  c,
                  'سيمنع الحظر المراسلات والتفاعلات الجديدة بين الحسابين. لا يحذف الرسائل السابقة.',
                  'Blocking prevents new messages and interactions between the accounts. Existing messages are not deleted.',
                )
              : _tr(
                  c,
                  'يمكن استئناف التواصل ما لم يكن هناك حظر آخر أو قيد من النظام.',
                  'Contact can resume unless another block or restriction applies.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(_tr(c, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              active
                  ? _tr(c, 'حظر', 'Block')
                  : _tr(c, 'إلغاء الحظر', 'Unblock'),
            ),
          ),
        ],
      ),
    ) ??
    false;
