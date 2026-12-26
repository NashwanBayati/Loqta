import 'package:flutter/material.dart';
import '../data/moderation_service.dart';
import 'moderation_actions.dart';

class ModerationQueuePanel extends StatefulWidget {
  const ModerationQueuePanel({super.key, required this.watch,
    required this.review, required this.onOpenTarget});
  final Stream<List<ModerationReport>> Function({required bool pending}) watch;
  final Future<void> Function(String id, String outcome) review;
  final void Function(ReportTarget type, String id) onOpenTarget;
  @override
  State<ModerationQueuePanel> createState() => _ModerationQueuePanelState();
}
class _ModerationQueuePanelState extends State<ModerationQueuePanel> {
  bool _pending = true;
  late Stream<List<ModerationReport>> _reports;
  final _busy = <String>{};
  @override
  void initState() { super.initState(); _reports = widget.watch(pending: true); }

  Future<void> _review(ModerationReport report, String outcome) async {
    if (_busy.contains(report.id)) return;
    setState(() => _busy.add(report.id));
    try {
      await widget.review(report.id, outcome);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(modTr(context, 'تعذر تحديث البلاغ.', 'Could not update report.'))));
    } finally {
      if (mounted) setState(() => _busy.remove(report.id));
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.all(8), child: Wrap(spacing: 8, children: [
      ChoiceChip(label: Text(modTr(context, 'بانتظار المراجعة', 'Pending')),
        selected: _pending, onSelected: (_) => setState(() {
          _pending = true; _reports = widget.watch(pending: true);
        })),
      ChoiceChip(label: Text(modTr(context, 'تمت المراجعة', 'Reviewed')),
        selected: !_pending, onSelected: (_) => setState(() {
          _pending = false; _reports = widget.watch(pending: false);
        })),
    ])),
    Expanded(child: StreamBuilder<List<ModerationReport>>(
      key: ValueKey(_pending), stream: _reports, builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(modTr(context, 'تعذر تحميل البلاغات. تحقق من الصلاحيات.', 'Could not load reports. Check permissions.')));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final reports = snap.data!;
        if (reports.isEmpty) return Center(child: Text(modTr(context, 'لا توجد بلاغات.', 'No reports.')));
        return ListView.builder(itemCount: reports.length, itemBuilder: (context, index) {
          final r = reports[index];
          return Card(child: Padding(padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${reportTargetLabel(context, r.targetType)} • ${reportReasonLabel(context, r.reason)}',
                style: Theme.of(context).textTheme.titleMedium),
              Text(r.createdAt.toLocal().toString().split('.').first),
              Text('${modTr(context, 'المعرف', 'Target ID')}: ${r.targetId}'),
              Text('${modTr(context, 'المُبلّغ', 'Reporter')}: ${r.reporterUid}'),
              if (r.details.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(r.details)),
              Wrap(spacing: 8, children: [
                TextButton(onPressed: () => widget.onOpenTarget(r.targetType, r.targetId),
                  child: Text(modTr(context, 'عرض الهدف', 'View target'))),
                if (_pending)
                  FilledButton.tonal(onPressed: _busy.contains(r.id) ? null : () => _review(r, 'resolved'),
                    child: Text(modTr(context, 'تمت المعالجة', 'Mark resolved'))),
                if (_pending)
                  TextButton(onPressed: _busy.contains(r.id) ? null : () => _review(r, 'dismissed'),
                    child: Text(modTr(context, 'إغلاق دون إجراء', 'Dismiss'))),
                if (!_pending)
                  Chip(label: Text(r.outcome == 'resolved'
                    ? modTr(context, 'تمت المعالجة', 'Resolved')
                    : modTr(context, 'مغلق', 'Dismissed'))),
              ]),
            ]),
          ));
        });
      },
    )),
  ]);
}
