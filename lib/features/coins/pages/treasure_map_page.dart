import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/coin_service.dart';

/// ألوان اللوجو فقط
const Color _kOrange = Color(0xFFF97316);
const Color _kCyan = Color(0xFF6EC6D9);
const Color _kDark = Color(0xFF101418);
const Color _kDarkCard = Color(0xFF1B2129);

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
  const _Progress(this.coins, this.claimed, this.done, this.detail);
}

/// خانة «اربح»: خريطة كنز بمهام حقيقية من بيانات المستخدم في Firebase.
class TreasureMapPage extends StatefulWidget {
  final String userId;
  const TreasureMapPage({super.key, required this.userId});

  @override
  State<TreasureMapPage> createState() => _TreasureMapPageState();
}

class _TreasureMapPageState extends State<TreasureMapPage> {
  late Future<_Progress> _future;
  String? _claimingId;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Progress> _load() async {
    final db = FirebaseFirestore.instance;
    final uid = widget.userId;
    final userSnap = await db.collection('users').doc(uid).get();
    final user = userSnap.data() ?? <String, dynamic>{};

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
    final weeklyDays =
        (weeklyPlan['completedDayKeys'] as List? ?? const []).length;
    final treasure =
        Map<String, dynamic>.from(user['treasureMap'] as Map? ?? {});
    final claimed = (treasure['claimedStations'] as List? ?? const [])
        .map((e) => e.toString())
        .toSet();

    final done = <String, bool>{
      'name': name.isNotEmpty && name != 'User',
      'governorate':
          ((user['homeGovernorate1'] as String?)?.trim().isNotEmpty ?? false),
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
    );
  }

  _Progress? _progress;

  Future<void> _claim(_Station station) async {
    if (_claimingId != null || _progress == null) return;
    final before = _progress!;
    if (before.claimed.contains(station.id)) return;
    // تحديث متفائل فوري: المحطة «مستلمة» والرصيد يزيد ورسالة النجاح
    // تظهر مباشرة، دون انتظار اكتمال الـtransaction على الويب.
    // منع التكرار يبقى خادمياً بـclaimedStations في CoinService.
    final optimistic = _Progress(
      before.coins + station.coins,
      {...before.claimed, station.id},
      before.done,
      before.detail,
    );
    setState(() {
      _claimingId = station.id;
      _progress = optimistic;
      _future = Future.value(optimistic);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'مبروك! +${station.coins} كوين من محطة «${station.title}» 🎉'),
        backgroundColor: _kOrange,
      ),
    );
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
          p.detail,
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
    // مزامنة صامتة بالخلفية دون حجب الواجهة أو إعادة تحميل الصفحة
    _load().then((fresh) {
      if (!mounted) return;
      setState(() {
        _progress = fresh;
        _future = Future.value(fresh);
      });
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kDark,
      child: FutureBuilder<_Progress>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: _kOrange));
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تعذر تحميل خريطة الكنز',
                      style: TextStyle(color: Colors.white)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() => _future = _load()),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _kOrange,
                        foregroundColor: Colors.white),
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            );
          }
          final progress = snapshot.data!;
          _progress = progress;
          final claimedCount = _kStations
              .where((s) => progress.claimed.contains(s.id))
              .length;
          final currentIndex = _kStations.indexWhere(
              (s) => !progress.claimed.contains(s.id));
          return RefreshIndicator(
            color: _kOrange,
            onRefresh: () async => setState(() => _future = _load()),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
              children: [
                _buildHeader(progress, claimedCount, currentIndex),
                const SizedBox(height: 24),
                _buildMap(progress, currentIndex),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(_Progress progress, int claimedCount, int currentIndex) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_kOrange, Color(0xFFC2410C)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _kOrange.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.map, color: Colors.white, size: 30),
              SizedBox(width: 10),
              Text('خريطة الكنز',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 6),
          const Text('أكمل المهام، تقدّم بالمحطات، وافتح صندوق الكنز',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 18),
          Row(
            children: [
              _headerChip(Icons.toll, '${progress.coins} كوين'),
              const SizedBox(width: 10),
              _headerChip(Icons.flag,
                  currentIndex == -1
                      ? 'أكملت الخريطة كلها 🏆'
                      : 'المحطة ${currentIndex + 1} من ${_kStations.length}'),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: claimedCount / _kStations.length,
              minHeight: 12,
              backgroundColor: Colors.black26,
              valueColor: const AlwaysStoppedAnimation<Color>(_kCyan),
            ),
          ),
          const SizedBox(height: 8),
          Text('استلمت $claimedCount من ${_kStations.length} محطات',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _headerChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _kCyan, size: 18),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _buildMap(_Progress progress, int currentIndex) {
    const rowHeight = 118.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final points = <Offset>[
          for (var i = 0; i < _kStations.length; i++)
            Offset(
              i.isEven ? width * 0.72 : width * 0.28,
              i * rowHeight + 46,
            ),
        ];
        return SizedBox(
          height: _kStations.length * rowHeight + 20,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TreasurePathPainter(
                    points: points,
                    claimedCount: _kStations
                        .where((s) => progress.claimed.contains(s.id))
                        .length,
                  ),
                ),
              ),
              for (var i = 0; i < _kStations.length; i++)
                _buildStation(progress, i, points[i], width, currentIndex),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStation(_Progress progress, int i, Offset point, double width,
      int currentIndex) {
    final station = _kStations[i];
    final claimed = progress.claimed.contains(station.id);
    final done = progress.done[station.id] ?? false;
    final isCurrent = i == currentIndex;
    final isTreasure = station.id == 'treasure';
    final nodeSize = isTreasure ? 84.0 : 68.0;
    final labelOnRight = point.dx > width / 2;

    final node = GestureDetector(
      onTap: done && !claimed && _claimingId == null
          ? () => _claim(station)
          : null,
      child: Container(
        width: nodeSize,
        height: nodeSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.5),
            radius: 1.1,
            colors: claimed
                ? const [_kCyan, Color(0xFF2E7D95)]
                : done
                    ? const [Color(0xFFFFB067), _kOrange, Color(0xFF9A3412)]
                    : const [Color(0xFF3A434F), Color(0xFF232A33)],
          ),
          border: Border.all(
            color: isCurrent ? Colors.white : Colors.white24,
            width: isCurrent ? 3 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (claimed ? _kCyan : _kOrange)
                  .withValues(alpha: done || claimed ? 0.55 : 0.15),
              blurRadius: isCurrent ? 26 : 14,
              offset: const Offset(0, 8),
            ),
            const BoxShadow(
              color: Colors.black54,
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: _claimingId == station.id
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3),
              )
            : Icon(
                claimed ? Icons.check : station.icon,
                color: Colors.white,
                size: isTreasure ? 42 : 32,
                shadows: const [
                  Shadow(color: Colors.black45, offset: Offset(0, 2), blurRadius: 4),
                ],
              ),
      ),
    );

    final detail = progress.detail[station.id];
    final card = Container(
      width: width * 0.42,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kDarkCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: claimed
              ? _kCyan.withValues(alpha: 0.7)
              : done
                  ? _kOrange
                  : Colors.white12,
          width: done && !claimed ? 2 : 1,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${i + 1}. ${station.title}',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15)),
          const SizedBox(height: 4),
          Text(
            detail == null ? station.task : '${station.task} ($detail)',
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          if (claimed)
            const Row(children: [
              Icon(Icons.check_circle, color: _kCyan, size: 16),
              SizedBox(width: 4),
              Text('مستلمة',
                  style: TextStyle(
                      color: _kCyan, fontWeight: FontWeight.w800)),
            ])
          else if (done)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _claimingId == null ? () => _claim(station) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('استلم ${station.coins} كوين',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            )
          else
            Row(children: [
              const Icon(Icons.toll, color: _kOrange, size: 16),
              const SizedBox(width: 4),
              Text('${station.coins} كوين',
                  style: const TextStyle(
                      color: _kOrange, fontWeight: FontWeight.w800)),
            ]),
        ],
      ),
    );

    return Positioned(
      top: point.dy - nodeSize / 2,
      left: 0,
      right: 0,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: point.dx - nodeSize / 2,
            child: node,
          ),
          Positioned(
            top: 2,
            left: labelOnRight ? 0 : null,
            right: labelOnRight ? null : 0,
            child: card,
          ),
        ],
      ),
    );
  }
}

/// مسار متعرج منقّط بعمق: ظل سفلي ثم خط سماوي للمستلم وبرتقالي للباقي.
class _TreasurePathPainter extends CustomPainter {
  final List<Offset> points;
  final int claimedCount;
  const _TreasurePathPainter({required this.points, required this.claimedCount});

  Path _pathThrough(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final cur = pts[i];
      final midY = (prev.dy + cur.dy) / 2;
      path.cubicTo(prev.dx, midY, cur.dx, midY, cur.dx, cur.dy);
    }
    return path;
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + 14, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += 24;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final full = _pathThrough(points);

    // ظل العمق
    canvas.save();
    canvas.translate(0, 6);
    _dashed(
        canvas,
        full,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round);
    canvas.restore();

    // المسار الباقي
    _dashed(
        canvas,
        full,
        Paint()
          ..color = _kOrange.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round);

    // الجزء المستلم بالسماوي
    if (claimedCount > 1) {
      final donePts = points.sublist(0, math.min(claimedCount, points.length));
      _dashed(
          canvas,
          _pathThrough(donePts),
          Paint()
            ..color = _kCyan
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_TreasurePathPainter old) =>
      old.claimedCount != claimedCount || old.points != points;
}
