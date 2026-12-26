import '../../../core/services/saved_location_store.dart';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/coin_service.dart';
import '../widgets/treasure_island_widgets.dart';

/// ألوان اللوجو فقط
const Color _kOrange = Color(0xFFF97316);
const Color _kTeal = Color(0xFF0C6476);

class _Station {
  final String id;
  final String title;
  final String task;
  final int coins;
  final IconData icon;
  const _Station(this.id, this.title, this.task, this.coins, this.icon);
}

const List<_Station> _kStations = [
  _Station('name', 'بداية الرحلة', 'أكمل اسمك في الملف الشخصي', 20,
      Icons.person),
  _Station('governorate', 'حدّد موقعك', 'اختر محافظتك من عناويني', 20,
      Icons.location_on),
  _Station('photo', 'وجهك بالخريطة', 'أضف صورة شخصية', 30,
      Icons.photo_camera),
  _Station('first_product', 'أول منتج', 'انشر أول منتج لك', 50,
      Icons.shopping_bag),
  _Station('first_service', 'أول خدمة', 'انشر أول خدمة لك', 50,
      Icons.handyman),
  _Station('first_favorite', 'أول مفضلة', 'احفظ منتجاً أو خدمة بالمفضلة', 30,
      Icons.favorite),
  _Station('three_products', 'تاجر نشط', 'انشر 3 منتجات', 80, Icons.storefront),
  _Station('five_favorites', 'جامع الكنوز', 'احفظ 5 عناصر بالمفضلة', 80,
      Icons.bookmark),
  _Station('weekly_three', 'زائر وفي', 'أكمل 3 أيام من خطة البقاء الأسبوعية',
      100, Icons.calendar_month),
  _Station('treasure', 'صندوق الكنز', 'أكمل كل المحطات السابقة', 500,
      Icons.emoji_events),
];

class _Progress {
  final int coins;
  final Set<String> claimed;
  final Map<String, bool> done;
  final Map<String, String> detail;
  final Set<String> completedDayKeys;
  final bool completionBonusAwarded;
  const _Progress(this.coins, this.claimed, this.done, this.detail,
      this.completedDayKeys, this.completionBonusAwarded);
  WeeklyStayPlanState get weeklyPlan {
    final today = DateTime.now();
    final key = '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return WeeklyStayPlanState(completedDays: math.min(7, completedDayKeys.length),
      claimedToday: completedDayKeys.contains(key), completionBonusAwarded: completionBonusAwarded);
  }
}

/// خانة «اربح»: خريطة كنز بمهام حقيقية من بيانات المستخدم في Firebase.
class TreasureMapPage extends StatefulWidget {
  final String userId;
  final bool active;
  final Duration weeklyElapsed, weeklyTarget;
  final bool weeklyClaiming, weeklyTimerReady;
  final Future<void> Function(WeeklyStayPlanState)? onWeeklyClaim;
  final ValueChanged<String>? onTaskNavigate;
  const TreasureMapPage({super.key, required this.userId,
    this.active = true, this.weeklyElapsed = Duration.zero,
    this.weeklyTarget = const Duration(minutes: 5),
    this.weeklyClaiming = false, this.weeklyTimerReady = false,
    this.onWeeklyClaim, this.onTaskNavigate});

  @override
  State<TreasureMapPage> createState() => _TreasureMapPageState();
}

class _TreasureMapPageState extends State<TreasureMapPage> {
  late Future<_Progress> _future;
  String? _claimingId;
  String? _selectedId;
  final _weeklyKey = GlobalKey();
  bool _weeklyReloading = false;
  bool _isRefreshing = false;
  int _revision = 0;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String a, String e) => _ar ? a : e;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant TreasureMapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active && _claimingId == null) {
      _revision++;
      _future = _load();
    }
  }

  Future<void> _refresh() async {
    if (!mounted || _claimingId != null || _weeklyReloading) return;
    _revision++;
    final next = _load();
    setState(() => _future = next);
    try { await next; } catch (_) { /* FutureBuilder displays retry. */ }
  }

  Future<_Progress> _load() async {
    final db = FirebaseFirestore.instance;
    final uid = widget.userId;
    final userSnap = await db.collection('users').doc(uid).get();
    final user = userSnap.data() ?? <String, dynamic>{};
    bool hasPrivateLocation = false;
    try {
      final points = await SavedLocationStore(uid).load();
      hasPrivateLocation = points.home?.isValid == true || points.work?.isValid == true;
    } catch (_) {}

    Future<int> count(Query<Map<String, dynamic>> q) async {
      try {
        final snap = await q.count().get();
        return snap.count ?? 0;
      } catch (_) {
        final snap = await q.get();
        return snap.docs.length;
      }
    }

    final products = await count(
        db.collection('products').where('sellerId', isEqualTo: uid));
    final services = await count(
        db.collection('services').where('ownerId', isEqualTo: uid));
    final favProducts = await count(
        db.collection('products').where('savedBy', arrayContains: uid));
    final favServices = await count(
        db.collection('services').where('savedBy', arrayContains: uid));
    final favorites = favProducts + favServices;

    final name = (user['name'] as String?)?.trim() ?? '';
    final weeklyPlan =
        Map<String, dynamic>.from(user['weeklyStayPlan'] as Map? ?? {});
    final weeklyKeys = (weeklyPlan['completedDayKeys'] as List? ?? const [])
        .whereType<String>().toSet();
    final weeklyDays = weeklyKeys.length;
    final treasure =
        Map<String, dynamic>.from(user['treasureMap'] as Map? ?? {});
    final claimed = (treasure['claimedStations'] as List? ?? const [])
        .map((e) => e.toString())
        .toSet();

    final done = <String, bool>{
      'name': name.isNotEmpty && name != 'User',
      'governorate':
          hasPrivateLocation || ((user['homeGovernorate1'] as String?)?.trim().isNotEmpty ?? false),
      'photo':
          ((user['profileImageUrl'] as String?)?.trim().isNotEmpty ?? false),
      'first_product': products >= 1,
      'first_service': services >= 1,
      'first_favorite': favorites >= 1,
      'three_products': products >= 3,
      'five_favorites': favorites >= 5,
      'weekly_three': weeklyDays >= 3,
    };
    done['treasure'] = done.values.every((v) => v);

    return _Progress(
      (user['coins'] as num?)?.toInt() ?? 0,
      claimed,
      done,
      {
        'three_products': '$products/3',
        'five_favorites': '$favorites/5',
        'weekly_three': '$weeklyDays/3',
      },
      weeklyKeys, weeklyPlan['completionBonusAwarded'] == true,
    );
  }

  _Progress? _progress;

  Future<void> _claim(_Station station) async {
    if (_claimingId != null || widget.weeklyClaiming || _weeklyReloading || _isRefreshing || _progress == null) return;
    final before = _progress!;
    if (before.claimed.contains(station.id) || before.done[station.id] != true) return;
    // تحديث متفائل فوري مع تأكيد النجاح فقط بعد اكتمال المعاملة.
    // يمنع الزر إعادة الاستلام أثناء الطلب.
    // منع التكرار يبقى خادمياً بـclaimedStations في CoinService.
    final revision = ++_revision;
    final optimistic = _Progress(
      before.coins + station.coins,
      {...before.claimed, station.id},
      before.done,
      before.detail, before.completedDayKeys, before.completionBonusAwarded,
    );
    setState(() {
      _claimingId = station.id;
      _progress = optimistic;
      _future = Future.value(optimistic);
    });
    // الكتابة بالخلفية؛ الواجهة لا تنتظرها.
    var ok = false;
    try {
      ok = await context
          .read<CoinService>()
          .claimTreasureStation(widget.userId, station.id, station.coins);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _claimingId = null);
    if (!ok) {
      // فشلت الكتابة فعلياً: أرجع الحالة المتفائلة وأعلم المستخدم.
      // (إن كانت المحطة مستلمة خادمياً أصلاً ترجع الخدمة true، فلا إرجاع.)
      setState(() {
        final p = _progress ?? optimistic;
        _progress = _Progress(
          p.coins - station.coins,
          {...p.claimed}..remove(station.id),
          p.done,
          p.detail, p.completedDayKeys, p.completionBonusAwarded,
        );
        _future = Future.value(_progress);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('تعذر الاستلام الآن، تحقق من الاتصال وجرّب مجدداً'),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_tr('تم استلام مكافأة المحطة', 'Station reward claimed')),
      backgroundColor: _kTeal,
    ));
    // مزامنة صامتة بالخلفية دون حجب الواجهة أو إعادة تحميل الصفحة
    _load().then((fresh) {
      if (!mounted || _claimingId != null || _weeklyReloading || revision != _revision) return;
      setState(() {
        _progress = fresh;
        _future = Future.value(fresh);
      });
    }).catchError((_) {});
  }

  IslandStationView _view(_Station station, _Progress progress) =>
    IslandStationView(id: station.id, title: station.title, task: station.task,
      coins: station.coins, icon: station.icon,
      status: progress.claimed.contains(station.id) ? IslandStationStatus.claimed
        : progress.done[station.id] == true ? IslandStationStatus.ready : IslandStationStatus.incomplete);

  _Station _next(_Progress p) {
    // Surface any eligible reward first, then the first unfinished station.
    // The map never requires artificial sequential unlocking.
    return _kStations.firstWhere(
      (s) => !p.claimed.contains(s.id) && p.done[s.id] == true,
      orElse: () => _kStations.firstWhere((s) => !p.claimed.contains(s.id),
        orElse: () => _kStations.last),
    );
  }

  Future<void> _claimWeekly(_Progress p) async {
    final action = widget.onWeeklyClaim;
    if (action == null || widget.weeklyClaiming || _weeklyReloading || _isRefreshing ||
        _claimingId != null || !widget.weeklyTimerReady ||
        widget.weeklyElapsed < widget.weeklyTarget || p.weeklyPlan.claimedToday ||
        p.weeklyPlan.isCompleted) return;
    _revision++;
    setState(() => _weeklyReloading = true);
    try {
      await action(p.weeklyPlan);
      if (!mounted) return;
      final fresh = await _load();
      if (!mounted) return;
      setState(() {
        _progress = fresh;
        _future = Future.value(fresh);
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_tr('تعذر تحديث التقدم، اسحب للتحديث', 'Could not refresh progress, pull to retry'))));
    } finally { if (mounted) setState(() => _weeklyReloading = false); }
  }

  void _startTask(_Station station) {
    if (station.id == 'weekly_three') {
      final anchor = _weeklyKey.currentContext;
      if (anchor != null) Scrollable.ensureVisible(anchor,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    } else if (station.id == 'treasure') {
      // The quest list explains all the actual requirements.
      return;
    } else {
      widget.onTaskNavigate?.call(station.id);
    }
  }

  Future<void> _showStation(IslandStationView view, _Progress progress) async {
    final station = _kStations.firstWhere((s) => s.id == view.id);
    setState(() => _selectedId = station.id);
    final number = _kStations.indexOf(station) + 1;
    final detail = progress.detail[station.id];
    final result = await showModalBottomSheet<String>(
      context: context, showDragHandle: true, isScrollControlled: true,
      builder: (context) => SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Icon(station.icon, color: _kOrange, size: 48),
          const SizedBox(height: 8),
          Text('$number. ${station.title}', textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          Text(station.task, textAlign: TextAlign.center),
          if (detail != null) Text(detail, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text('${station.coins} ${_tr('كوين','coins')}', textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: _kOrange, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          if (view.status == IslandStationStatus.claimed)
            Text(_tr('مكافأة مستلمة، أحسنت!', 'Reward already claimed!'), textAlign: TextAlign.center)
          else if (view.status == IslandStationStatus.ready)
            FilledButton(onPressed: _claimingId != null || widget.weeklyClaiming || _weeklyReloading || _isRefreshing
              ? null : () => Navigator.pop(context, 'claim'),
              style: FilledButton.styleFrom(backgroundColor: _kOrange, foregroundColor: const Color(0xFF22160D)),
              child: Text(_tr('استلم ${station.coins} كوين', 'Claim ${station.coins} coins')))
          else if (station.id != 'treasure' &&
              (widget.onTaskNavigate != null || station.id == 'weekly_three'))
            FilledButton(onPressed: () => Navigator.pop(context, 'task'),
              child: Text(_tr('اذهب إلى المهمة', 'Go to task')))
          else
            Text(_tr('أكمل المهمات حتى تصبح هذه المحطة جاهزة', 'Complete the tasks to unlock the reward'),
                textAlign: TextAlign.center),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(_tr('إغلاق','Close'))),
        ]),
      )),
    );
    if (!mounted) return;
    if (result == 'claim') await _claim(station);
    if (result == 'task') _startTask(station);
  }

  Widget _progressHeader(_Progress p) {
    final colors = Theme.of(context).colorScheme;
    final claimed = _kStations.where((s) => p.claimed.contains(s.id)).length;
    return Container(padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_tr('رحلتك نحو الكنز','Your treasure journey'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
          DecoratedBox(decoration: BoxDecoration(color: const Color(0xFFFFF1D7),
            borderRadius: BorderRadius.circular(20)),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.toll, color: Color(0xFFB6600C), size: 18),
                const SizedBox(width: 4),
                Text('${p.coins}', style: const TextStyle(color: Color(0xFF9A4609), fontWeight: FontWeight.w900)),
              ]))),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(9),
          child: LinearProgressIndicator(value: claimed / _kStations.length,
            minHeight: 8, color: _kOrange, backgroundColor: colors.outlineVariant)),
        const SizedBox(height: 5),
        Text(_tr('استلمت $claimed من ${_kStations.length} محطات',
          'Claimed $claimed of ${_kStations.length} stations'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _quest(_Station station, _Progress progress) {
    final colors = Theme.of(context).colorScheme;
    final view = _view(station, progress);
    final ready = view.status == IslandStationStatus.ready;
    final claimed = view.status == IslandStationStatus.claimed;
    return Material(color: colors.surface, shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17), side: BorderSide(color: colors.outlineVariant)),
      child: InkWell(borderRadius: BorderRadius.circular(17),
        onTap: () => _showStation(view, progress),
        child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
          Container(width: 47, height: 47, decoration: BoxDecoration(
            color: const Color(0xFFFFF2DA), borderRadius: BorderRadius.circular(13)),
            child: Icon(claimed ? Icons.check_rounded : station.icon,
              color: const Color(0xFFAF4C08), size: 25)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(claimed ? _tr('أكملت الرحلة','Journey complete') :
                ready ? _tr('مكافأة جاهزة','Reward ready') : _tr('مهمتك التالية','Your next quest'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
            Text(station.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
            Text(station.task, style: Theme.of(context).textTheme.bodySmall),
            if (progress.detail[station.id] case final detail?) Text(detail,
              style: Theme.of(context).textTheme.labelSmall),
          ])),
          const SizedBox(width: 8),
          Text('+${station.coins}', textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: _kOrange, fontWeight: FontWeight.w900)),
        ]))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Progress>(future: _future, builder: (context, snapshot) {
      _isRefreshing = snapshot.connectionState == ConnectionState.waiting && _claimingId == null;
      if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
        return const Center(child: CircularProgressIndicator(color: _kOrange));
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_tr('تعذر تحميل جزيرة الكنز','Unable to load Treasure Island')),
          const SizedBox(height: 10),
          FilledButton(onPressed: _refresh, child: Text(_tr('إعادة المحاولة','Try again'))),
        ]));
      }
      final progress = snapshot.data!;
      _progress = progress;
      final next = _next(progress);
      final active = _selectedId ?? next.id;
      return RefreshIndicator(color: _kOrange, onRefresh: _refresh,
        child: ListView(padding: const EdgeInsets.all(12),
          physics: const AlwaysScrollableScrollPhysics(), children: [
            Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 430),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _progressHeader(progress),
                const SizedBox(height: 6),
                // The daily quest stays visible even when the island fills the viewport.
                TextButton.icon(
                  onPressed: () {
                    final anchor = _weeklyKey.currentContext;
                    if (anchor != null) Scrollable.ensureVisible(anchor,
                      duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(progress.weeklyPlan.isCompleted
                    ? _tr('تحدي ٧ أيام مكتمل', '7-day challenge completed')
                    : progress.weeklyPlan.claimedToday
                      ? _tr('مكافأة اليوم مستلمة', 'Today’s reward claimed')
                      : _tr('تحدي اليوم • تابع تقدمك', 'Daily challenge • View progress')),
                ),
                const SizedBox(height: 4),
                TreasureIslandMap(
                  stations: _kStations.map((s) => _view(s, progress)).toList(),
                  selectedId: active, arabic: _ar,
                  isClaiming: _claimingId != null,
                  onSelect: (s) => _showStation(s, progress),
                ),
                const SizedBox(height: 12),
                _quest(next, progress),
                const SizedBox(height: 10),
                KeyedSubtree(key: _weeklyKey, child: WeeklyIslandChallenge(
                  plan: progress.weeklyPlan, elapsed: widget.weeklyElapsed,
                  target: widget.weeklyTarget, isClaiming: widget.weeklyClaiming || _weeklyReloading,
                  canClaim: widget.weeklyTimerReady && widget.active && _claimingId == null && widget.onWeeklyClaim != null
                    && snapshot.connectionState != ConnectionState.waiting,
                  arabic: _ar, onClaim: () => _claimWeekly(progress),
                )),
                const SizedBox(height: 10),
                Text(_tr('مكافأة الدخول اليومية ${CoinRewards.dailyLogin} كوين • تُحتسب عند الدخول المؤهل',
                  'Daily login reward: ${CoinRewards.dailyLogin} coins on eligible sign-in'),
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                // An accessible list keeps every mission available without
                // needing to locate the small 3D map markers.
                ExpansionTile(title: Text(_tr('كل المحطات العشر','All ten stations')),
                  children: [
                    for (int i = 0; i < _kStations.length; i++)
                      ListTile(leading: Icon(_view(_kStations[i], progress).status == IslandStationStatus.claimed
                            ? Icons.check_circle : _kStations[i].icon, color: _kTeal),
                        title: Text('${i+1}. ${_kStations[i].title}'),
                        subtitle: Text(_kStations[i].task),
                        trailing: Text('${_kStations[i].coins}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () => _showStation(_view(_kStations[i], progress), progress)),
                  ]),
                const SizedBox(height: 20),
              ]),
            )),
          ]),
      );
    });
  }
}
