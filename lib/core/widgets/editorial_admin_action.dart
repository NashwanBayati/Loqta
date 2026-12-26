import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/editorial_picks_service.dart';

class EditorialAdminAction extends StatefulWidget {
  final EditorialListingKind kind;
  final String listingId;
  final String title;
  final bool Function() stillAuthorized;
  const EditorialAdminAction({super.key, required this.kind,
    required this.listingId, required this.title, required this.stillAuthorized});
  @override
  State<EditorialAdminAction> createState() => _EditorialAdminActionState();
}
class _EditorialAdminActionState extends State<EditorialAdminAction> {
  late final _service = EditorialPicksService();
  bool _busy = false;
  String _tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _tr('اختيار الإدارة', 'Admin pick'),
    onPressed: _busy || !EditorialPick.validId(widget.listingId) ? null : _open,
    icon: const Icon(Icons.auto_awesome_outlined),
  );

  Future<void> _open() async {
    if (_busy || !widget.stillAuthorized()) return;
    setState(() => _busy = true);
    try {
      final result = await showDialog<_EditorialDecision>(
        context: context,
        builder: (_) => _EditorialEditor(service: _service,
          kind: widget.kind, id: widget.listingId, title: widget.title),
      );
      if (!mounted || result == null || !widget.stillAuthorized()) return;
      if (result.remove) {
        await _service.remove(result.expected!);
      } else {
        await _service.put(result.pick!, expected: result.expected);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        result.remove
          ? _tr('تمت إزالة الاختيار', 'Editorial pick removed')
          : _tr('تم حفظ الاختيار التحريري', 'Editorial pick saved'),
      )));
    } catch (error) {
      if (!mounted) return;
      final message = error is EditorialSourceException
          ? switch (error.issue) {
              EditorialSourceIssue.expired => _tr('انتهت مدة الإعلان. يجب تجديده أولاً.', 'This listing has expired. Renew it first.'),
              EditorialSourceIssue.oldDateFormat => _tr('تاريخ انتهاء الإعلان بصيغة قديمة ويحتاج تحديثاً.', 'The expiry uses a legacy date format and needs to be updated.'),
              EditorialSourceIssue.missing => _tr('الإعلان غير موجود.', 'Listing not found.'),
              EditorialSourceIssue.unavailable => _tr('الإعلان غير متاح للترشيح.', 'This listing is not available for a recommendation.'),
            }
          : _tr('تعذر الحفظ. تحقق من الصلاحية والمنشور وأعد المحاولة.',
            'Could not save. Check permission and listing, then try again.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally { if (mounted) setState(() => _busy = false); }
  }
}

class _EditorialDecision {
  final EditorialPick? expected;
  final EditorialPick? pick;
  final bool remove;
  const _EditorialDecision.save(this.expected, this.pick) : remove = false;
  const _EditorialDecision.remove(this.expected) : pick = null, remove = true;
}

class _EditorialEditor extends StatefulWidget {
  final EditorialPicksService service;
  final EditorialListingKind kind;
  final String id, title;
  const _EditorialEditor({required this.service, required this.kind,
    required this.id, required this.title});
  @override
  State<_EditorialEditor> createState() => _EditorialEditorState();
}
class _EditorialEditorState extends State<_EditorialEditor> {
  late final Stream<EditorialPick?> _stream =
      widget.service.watchOne(widget.kind, widget.id);
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String a, String e) => ar ? a : e;
    return StreamBuilder<EditorialPick?>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return AlertDialog(
          title: Text(tr('تعذر تحميل الاختيار', 'Unable to load editorial pick')),
          actions: [TextButton(onPressed: () => Navigator.pop(context),
              child: Text(tr('إغلاق', 'Close')))],
        );
        if (snap.connectionState == ConnectionState.waiting) return AlertDialog(
          content: const LinearProgressIndicator(),
          actions: [TextButton(onPressed: () => Navigator.pop(context),
            child: Text(tr('إلغاء', 'Cancel')))],
        );
        final current = snap.data;
        return _EditorialForm(
          key: ValueKey('${current?.startsAt.millisecondsSinceEpoch}_${current?.expiresAt.millisecondsSinceEpoch}'),
          current: current, kind: widget.kind, id: widget.id, title: widget.title,
        );
      },
    );
  }
}
class _EditorialForm extends StatefulWidget {
  final EditorialPick? current;
  final EditorialListingKind kind;
  final String id, title;
  const _EditorialForm({super.key, required this.current, required this.kind,
    required this.id, required this.title});
  @override
  State<_EditorialForm> createState() => _EditorialFormState();
}
class _EditorialFormState extends State<_EditorialForm> {
  late DateTime _start = DateTime.now();
  final _duration = TextEditingController(text: '24');
  bool _days = false;
  bool _extend = false;
  bool get _hasCurrent => widget.current?.expiresAt.isAfter(DateTime.now()) == true;
  String _tr(String a, String e) =>
      Localizations.localeOf(context).languageCode == 'ar' ? a : e;
  @override
  void dispose() { _duration.dispose(); super.dispose(); }

  String _when(DateTime date) {
    final l10n = MaterialLocalizations.of(context);
    return '${l10n.formatFullDate(date.toLocal())} ${l10n.formatTimeOfDay(TimeOfDay.fromDateTime(date.toLocal()))}';
  }
  EditorialPick? get _candidate {
    final count = int.tryParse(_duration.text);
    if (count == null || count <= 0 || count > 720) return null;
    final duration = Duration(hours: _days ? count * 24 : count);
    final current = widget.current;
    final old = _extend && _hasCurrent && current != null;
    final start = old ? current!.startsAt : _start;
    final end = (old ? current!.expiresAt : start).add(duration);
    final now = DateTime.now();
    if (end.difference(start) > EditorialPick.maximumDuration ||
        !end.isAfter(now) || (!old && start.isBefore(now.subtract(const Duration(minutes: 4)))) ||
        start.isAfter(now.add(EditorialPick.maximumDuration))) return null;
    return EditorialPick(kind: widget.kind, listingId: widget.id,
      startsAt: start, expiresAt: end);
  }
  Future<void> _chooseStart() async {
    final now = DateTime.now();
    final selected = await showDatePicker(context: context, initialDate: _start,
      firstDate: DateTime(now.year,now.month,now.day),
      lastDate: now.add(EditorialPick.maximumDuration));
    if (selected == null || !mounted) return;
    final time = await showTimePicker(context: context,
        initialTime: TimeOfDay.fromDateTime(_start));
    if (time == null || !mounted) return;
    setState(() { _start = DateTime(selected.year,selected.month,selected.day,
      time.hour,time.minute); });
  }
  Future<void> _remove() async {
    final ok = await showDialog<bool>(context: context, builder: (context) =>
      AlertDialog(title: Text(_tr('إزالة الاختيار؟','Remove editorial pick?')),
        content: Text(_tr('يبقى المنشور العادي موجوداً.','The ordinary listing remains.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context,false),
            child: Text(_tr('إلغاء','Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context,true),
            child: Text(_tr('إزالة','Remove'))),
        ]));
    if (ok == true && mounted) Navigator.pop(context,
        _EditorialDecision.remove(widget.current));
  }

  @override
  Widget build(BuildContext context) {
    final candidate = _candidate;
    return AlertDialog(
      title: Text(_tr('منشورات تستحق المشاهدة','Posts worth seeing')),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:8),
          Text(_tr('اختيار تحريري مجاني، منفصل عن الترويج المدفوع.',
              'Free editorial pick, separate from paid promotion.')),
          if (widget.current case final current?) ...[
            const SizedBox(height:12),
            Text('${_tr('الجدول الحالي','Current schedule')}:\n${_when(current.startsAt)}\n${_when(current.expiresAt)}'),
            if (_hasCurrent) SwitchListTile(
              contentPadding: EdgeInsets.zero, value: _extend,
              title: Text(_tr('مدّد المدة الحالية','Extend existing schedule')),
              onChanged: (v) => setState(() => _extend=v),
            ),
          ],
          if (!_extend || !_hasCurrent) ...[
            TextButton.icon(onPressed: _chooseStart,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text('${_tr('بداية العرض','Starts')}: ${_when(_start)}')),
            TextButton(onPressed: () => setState(() => _start=DateTime.now()),
              child: Text(_tr('ابدأ الآن','Start now'))),
          ],
          Row(children: [
            Expanded(child: TextField(controller:_duration,
              keyboardType: TextInputType.number,
              inputFormatters:[FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: _tr('المدة','Duration')),
              onChanged: (_) => setState(() {}))),
            const SizedBox(width:8),
            DropdownButton<bool>(value:_days,items:[
              DropdownMenuItem(value:false, child:Text(_tr('ساعة','Hours'))),
              DropdownMenuItem(value:true, child:Text(_tr('يوم','Days'))),
            ],onChanged:(v)=>setState(()=>_days=v??false)),
          ]),
          const SizedBox(height:12),
          Text(candidate == null
            ? _tr('حدد بداية صالحة ومدة إجمالية لا تتجاوز 30 يوماً.',
                 'Choose a valid start and a total duration of at most 30 days.')
            : '${_tr('البداية','Start')}: ${_when(candidate.startsAt)}\n${_tr('النهاية','End')}: ${_when(candidate.expiresAt)}'),
        ],
      )),
      actions: [
        if (widget.current!=null) TextButton(onPressed:_remove,
            child: Text(_tr('إزالة','Remove'))),
        TextButton(onPressed: ()=>Navigator.pop(context),
            child: Text(_tr('إلغاء','Cancel'))),
        FilledButton(onPressed: candidate==null?null:()=>Navigator.pop(context,
          _EditorialDecision.save(widget.current,candidate)),
          child:Text(_tr('تأكيد الجدول','Confirm schedule'))),
      ],
    );
  }
}
