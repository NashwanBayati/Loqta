import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../data/admin_overview_repository.dart';

const _teal = Color(0xFF0C6476);
const _ink = Color(0xFF12313D);
const _orange = Color(0xFFF97316);
const _muted = Color(0xFF627C87);
const _border = Color(0xFFDCE7E9);
const _surface = Color(0xFFF4F8F8);

class AdminOverviewPanel extends StatefulWidget {
  const AdminOverviewPanel({
    super.key,
    required this.load,
    required this.onManage,
    required this.onAds,
    required this.onSupport,
    required this.onOpenListing,
    required this.editorialAction,
  });

  final Future<AdminOverviewData> Function() load;
  final void Function(AdminMetric) onManage;
  final VoidCallback onAds, onSupport;
  final void Function(AdminRecentListing) onOpenListing;
  final Widget Function(AdminRecentListing) editorialAction;

  @override
  State<AdminOverviewPanel> createState() => AdminOverviewPanelState();
}

class AdminOverviewPanelState extends State<AdminOverviewPanel>
    with AutomaticKeepAliveClientMixin {
  late Future<AdminOverviewData> _data;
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
                    const Expanded(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('نظرة عامة',
                            style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 24,
                                color: _ink)),
                        Text('مؤشرات التسجيل والنشر',
                            style: TextStyle(color: _muted)),
                      ],
                    )),
                    OutlinedButton.icon(
                      key: const ValueKey('admin-overview-refresh'),
                      onPressed: loading ? null : refresh,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('آخر ٧ أيام'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: _teal,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: _border)),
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
                      const Text(
                          'تعذر تحميل الإحصائيات من Firebase. تحقق من الاتصال والصلاحيات.',
                          textAlign: TextAlign.center),
                      TextButton(
                          onPressed: refresh,
                          child: const Text('أعد المحاولة')),
                    ]),
                  )),
                if (data != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '${AdminWeek.dateLabel(data.week.starts.first)} – ${AdminWeek.dateLabel(data.week.asOf)} • توقيت بغداد',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 6),
                LayoutBuilder(builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 720
                      ? 4
                      : constraints.maxWidth < 300
                          ? 1
                          : 2;
                  final width =
                      (constraints.maxWidth - 10 * (columns - 1)) / columns;
                  return Wrap(spacing: 10, runSpacing: 10, children: [
                    _metric(width, 'حسابات جديدة', data?.users,
                        Icons.people_outline, _teal, 'تشمل حسابات الضيوف'),
                    _metric(
                        width,
                        'منشورات جديدة',
                        data?.posts,
                        Icons.article_outlined,
                        _orange,
                        data == null
                            ? 'منتجات وخدمات'
                            : '${data.products} منتج · ${data.services} خدمة'),
                    _metric(width, 'منتجات جديدة', data?.products,
                        Icons.inventory_2_outlined, _teal, 'حسب تاريخ النشر'),
                    _metric(width, 'خدمات جديدة', data?.services,
                        Icons.work_outline, _orange, 'حسب تاريخ النشر'),
                  ]);
                }),
                const SizedBox(height: 12),
                if (data != null) _activityChart(data),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                      'الأرقام للسجلات الموجودة ذات تاريخ موثّق في Firebase، ولا تشمل المحذوفة أو تقيس المستخدمين النشطين حالياً.',
                      style: TextStyle(fontSize: 12, color: _muted)),
                ),
                const _Heading('آخر المنشورات'),
                const SizedBox(height: 8),
                if (data == null)
                  _card(Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                          loading ? 'جاري التحميل...' : 'البيانات غير متاحة',
                          style: const TextStyle(color: _muted))))
                else if (data.recent.isEmpty)
                  _card(const Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('لا توجد منشورات مؤرخة في هذه الفترة.')))
                else
                  _card(Column(children: [
                    for (int i = 0; i < data.recent.length; i++) ...[
                      if (i > 0) const Divider(height: 1, color: _border),
                      _listing(data.recent[i]),
                    ],
                  ])),
                const SizedBox(height: 18),
                const _Heading('إدارة سريعة'),
                const SizedBox(height: 8),
                _quick(
                    'المستخدمون',
                    'بحث وتعديل وإدارة الحسابات',
                    Icons.people_outline,
                    () => widget.onManage(AdminMetric.users)),
                _quick(
                    'المنتجات',
                    'عرض المنتجات وإدارتها',
                    Icons.inventory_2_outlined,
                    () => widget.onManage(AdminMetric.products)),
                _quick('الخدمات', 'عرض الخدمات وإدارتها', Icons.work_outline,
                    () => widget.onManage(AdminMetric.services)),
                _quick('الإعلانات', 'إضافة وترتيب وتفعيل الإعلانات',
                    Icons.campaign_outlined, widget.onAds),
                _quick('استقبال طلبات الدعم', 'إعداد وصول الطلبات إلى الرسائل',
                    Icons.support_agent, widget.onSupport),
                const SizedBox(height: 10),
                const Text(
                    'للترشيحات: افتح المنشور أو استخدم زر النجوم بجانب أحدث المنشورات لتحديد مدّة عرضه.',
                    style: TextStyle(color: _muted, fontSize: 12)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _card(Widget child) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _border),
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
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _muted,
                            fontSize: 12))),
              ]),
              const SizedBox(height: 6),
              Text(number?.toString() ?? '—',
                  key: ValueKey('admin-metric-$title'),
                  style: const TextStyle(
                      fontSize: 30, fontWeight: FontWeight.w900, color: _ink)),
              Text(caption,
                  style: const TextStyle(fontSize: 11, color: _muted)),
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
        const _Heading('النشاط خلال الأسبوع'),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final day in data.days)
            Expanded(
                child: Tooltip(
              message:
                  '${AdminWeek.dateLabel(day.startsAt)}: ${day.users} حساب · ${day.posts} منشور',
              child: Semantics(
                label:
                    '${AdminWeek.dateLabel(day.startsAt)}: ${day.users} حساب، ${day.posts} منشور',
                child: Column(children: [
                  SizedBox(
                      height: 98,
                      child: Row(children: [
                        bar(day.users, _teal),
                        bar(day.posts, _orange)
                      ])),
                  const Divider(height: 1, color: _border),
                  const SizedBox(height: 5),
                  Text(AdminWeek.dateLabel(day.startsAt),
                      style: const TextStyle(color: _muted, fontSize: 10)),
                ]),
              ),
            )),
        ]),
        const SizedBox(height: 10),
        const Wrap(spacing: 16, runSpacing: 8, children: [
          _Legend(_teal, 'حسابات جديدة'),
          _Legend(_orange, 'منشورات جديدة'),
        ]),
      ]),
    ));
  }

  Widget _listing(AdminRecentListing item) {
    final product = item.kind == AdminMetric.products;
    final fallback = Container(
        color: _teal.withOpacity(.10),
        child: Icon(product ? Icons.inventory_2_outlined : Icons.work_outline,
            color: _teal));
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
          style: const TextStyle(fontWeight: FontWeight.w700, color: _ink)),
      subtitle: Text(
          '${product ? 'منتج' : 'خدمة'} · ${AdminWeek.dateLabel(item.date)}${item.city.isEmpty ? '' : ' · ${item.city}'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _muted, fontSize: 12)),
      trailing: widget.editorialAction(item),
      onTap: () => widget.onOpenListing(item),
    );
  }

  Widget _quick(
          String title, String subtitle, IconData icon, VoidCallback action) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _card(ListTile(
          leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: _teal.withOpacity(.10),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: _teal)),
          title: Text(title,
              style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
          subtitle: Text(subtitle,
              style: const TextStyle(color: _muted, fontSize: 12)),
          trailing: const Icon(Icons.chevron_left, color: _muted),
          onTap: action,
        )),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Text(title,
      style: const TextStyle(
          fontWeight: FontWeight.w900, fontSize: 18, color: _ink));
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
        Text(label, style: const TextStyle(fontSize: 11, color: _muted)),
      ]);
}
