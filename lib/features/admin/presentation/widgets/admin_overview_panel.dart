import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../data/admin_overview_repository.dart';
import '../../../moderation/presentation/moderation_actions.dart';

const _teal = Color(0xFF0C6476);
const _orange = Color(0xFFF97316);

class AdminOverviewPanel extends StatefulWidget {
  const AdminOverviewPanel({
    super.key,
    required this.load,
    required this.onOpenListing,
    required this.editorialAction,
  });

  final Future<AdminOverviewData> Function() load;
  final void Function(AdminRecentListing) onOpenListing;
  final Widget Function(AdminRecentListing) editorialAction;

  @override
  State<AdminOverviewPanel> createState() => AdminOverviewPanelState();
}

class AdminOverviewPanelState extends State<AdminOverviewPanel>
    with AutomaticKeepAliveClientMixin {
  late Future<AdminOverviewData> _data;
  String _tr(String ar, String en) => modTr(context, ar, en);
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _dark ? Theme.of(context).colorScheme.onSurface : const Color(0xFF12313D);
  Color get _muted => _dark ? Theme.of(context).colorScheme.onSurfaceVariant : const Color(0xFF627C87);
  Color get _border => _dark ? Theme.of(context).colorScheme.outlineVariant : const Color(0xFFDCE7E9);
  Color get _surface => _dark ? Theme.of(context).colorScheme.surface : const Color(0xFFF4F8F8);
  Color get _cardColor => Theme.of(context).colorScheme.surface;
  Color get _tealText => _dark ? const Color(0xFF75D9E7) : _teal;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<AdminOverviewData> _load() => widget.load();
  Future<void> refresh() async {
    if (!mounted) return;
    final next = _load();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder displays a clear error with retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ColoredBox(
      color: _surface,
      child: RefreshIndicator(
        onRefresh: refresh,
        child: FutureBuilder<AdminOverviewData>(
          future: _data,
          builder: (context, snap) {
            // Previous data must not be presented as current during refresh.
            final loading = snap.connectionState != ConnectionState.done;
            final data = loading || snap.hasError ? null : snap.data;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tr('نظرة عامة', 'Overview'),
                            style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 24,
                                color: _ink)),
                        Text(_tr('مؤشرات التسجيل والنشر', 'Registration and publishing activity'),
                            style: TextStyle(color: _muted)),
                      ],
                    )),
                    OutlinedButton.icon(
                      key: const ValueKey('admin-overview-refresh'),
                      onPressed: loading ? null : refresh,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(_tr('آخر ٧ أيام', 'Last 7 days')),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: _tealText,
                          backgroundColor: _cardColor,
                          side: BorderSide(color: _border)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (loading)
                  const LinearProgressIndicator(
                      key: ValueKey('admin-overview-loading'), color: _teal),
                if (snap.hasError && !loading)
                  _card(Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      const Icon(Icons.cloud_off_outlined, color: _orange),
                      const SizedBox(height: 6),
                      Text(
                          _tr('تعذر تحميل الإحصائيات من Firebase. تحقق من الاتصال والصلاحيات.', 'Could not load statistics. Check your connection and permissions.'),
                          textAlign: TextAlign.center),
                      TextButton(
                          onPressed: refresh,
                          child: Text(_tr('أعد المحاولة', 'Retry'))),
                    ]),
                  )),
                if (data != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '${AdminWeek.dateLabel(data.week.starts.first)} – ${AdminWeek.dateLabel(data.week.asOf)} • ${_tr('توقيت بغداد','Baghdad time')}',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 6),
                LayoutBuilder(builder: (context, constraints) {
                  final columns = constraints.maxWidth < 300 ? 1 : 2;
                  final width =
                      (constraints.maxWidth - 10 * (columns - 1)) / columns;
                  return Wrap(spacing: 10, runSpacing: 10, children: [
                    _metric(width, _tr('حسابات جديدة', 'New accounts'), data?.users,
                        Icons.people_outline, _tealText, _tr('تشمل حسابات الضيوف', 'Includes guest accounts')),
                    _metric(
                        width,
                        _tr('منشورات جديدة', 'New listings'),
                        data?.posts,
                        Icons.article_outlined,
                        _orange,
                        data == null
                            ? _tr('منتجات وخدمات', 'Products and services')
                            : _tr('${data.products} منتج · ${data.services} خدمة', '${data.products} products · ${data.services} services')),
                  ]);
                }),
                const SizedBox(height: 12),
                if (data != null) _activityChart(data),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                      _tr('الأرقام للسجلات الموجودة ذات تاريخ موثّق في Firebase، ولا تشمل المحذوفة أو تقيس المستخدمين النشطين حالياً.', 'Counts use dated Firebase records, excluding deleted records; this is not an active-user count.'),
                      style: TextStyle(fontSize: 12, color: _muted)),
                ),
                _Heading(_tr('آخر المنشورات', 'Recent listings')),
                const SizedBox(height: 8),
                if (data == null)
                  _card(Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                          loading ? _tr('جاري التحميل...', 'Loading...') : _tr('البيانات غير متاحة', 'Data unavailable'),
                          style: TextStyle(color: _muted))))
                else if (data.recent.isEmpty)
                  _card(Padding(
                      padding: EdgeInsets.all(18),
                      child: Text(_tr('لا توجد منشورات مؤرخة في هذه الفترة.', 'No dated listings during this period.'))))
                else
                  _card(Column(children: [
                    for (int i = 0; i < data.recent.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: _border),
                      _listing(data.recent[i]),
                    ],
                  ])),
                const SizedBox(height: 10),
                Text(
                    _tr('للترشيحات: افتح المنشور أو استخدم زر النجوم بجانب أحدث المنشورات لتحديد مدّة عرضه.', 'To feature a listing, open it or select the star next to a recent listing.'),
                    style: TextStyle(color: _muted, fontSize: 12)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _card(Widget child) => Material(
        color: _cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _metric(double width, String title, int? number, IconData icon,
          Color color, String caption) =>
      SizedBox(
          width: width,
          child: _card(Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: color.withOpacity(.10),
                        borderRadius: BorderRadius.circular(12)),
                    child: Icon(icon, size: 19, color: color)),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _muted,
                            fontSize: 12))),
              ]),
              const SizedBox(height: 6),
              Text(number?.toString() ?? '—',
                  key: ValueKey('admin-metric-$title'),
                  style: TextStyle(
                      fontSize: 30, fontWeight: FontWeight.w900, color: _ink)),
              Text(caption,
                  style: TextStyle(fontSize: 11, color: _muted)),
            ]),
          )));

  Widget _activityChart(AdminOverviewData data) {
    final maxValue = data.days
        .fold<int>(1, (m, d) => math.max(m, math.max(d.users, d.posts)));
    Widget bar(int count, Color color) => Expanded(
            child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
              height: 94 * count / maxValue,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                  color: color,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(4)))),
        ));
    return _card(Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Heading(_tr('النشاط خلال الأسبوع', 'Weekly activity')),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final day in data.days)
            Expanded(
                child: Tooltip(
              message:
                  _tr('${AdminWeek.dateLabel(day.startsAt)}: ${day.users} حساب · ${day.posts} منشور', '${AdminWeek.dateLabel(day.startsAt)}: ${day.users} accounts · ${day.posts} listings'),
              child: Semantics(
                label:
                    _tr('${AdminWeek.dateLabel(day.startsAt)}: ${day.users} حساب، ${day.posts} منشور', '${AdminWeek.dateLabel(day.startsAt)}: ${day.users} accounts, ${day.posts} listings'),
                child: Column(children: [
                  SizedBox(
                      height: 98,
                      child: Row(children: [
                        bar(day.users, _teal),
                        bar(day.posts, _orange)
                      ])),
                  Divider(height: 1, color: _border),
                  const SizedBox(height: 5),
                  Text(AdminWeek.dateLabel(day.startsAt),
                      style: TextStyle(color: _muted, fontSize: 10)),
                ]),
              ),
            )),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 16, runSpacing: 8, children: [
          _Legend(_teal, _tr('حسابات جديدة', 'New accounts')),
          _Legend(_orange, _tr('منشورات جديدة', 'New listings')),
        ]),
      ]),
    ));
  }

  Widget _listing(AdminRecentListing item) {
    final product = item.kind == AdminMetric.products;
    final fallback = Container(
        color: _teal.withOpacity(.10),
        child: Icon(product ? Icons.inventory_2_outlined : Icons.work_outline,
            color: _tealText));
    return ListTile(
      leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
              width: 46,
              height: 46,
              child: item.imageUrl.isEmpty
                  ? fallback
                  : Image.network(item.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => fallback))),
      title: Text(item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
      subtitle: Text(
          '${product ? _tr('منتج', 'Product') : _tr('خدمة', 'Service')} · ${AdminWeek.dateLabel(item.date)}${item.city.isEmpty ? '' : ' · ${item.city}'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: _muted, fontSize: 12)),
      trailing: widget.editorialAction(item),
      onTap: () => widget.onOpenListing(item),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Text(title,
      style: TextStyle(
          fontWeight: FontWeight.w900, fontSize: 18, color: Theme.of(context).colorScheme.onSurface));
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]);
}
