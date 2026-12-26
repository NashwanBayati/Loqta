import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/admin/data/admin_overview_repository.dart';
import '../lib/features/admin/presentation/widgets/admin_overview_panel.dart';

AdminOverviewData fixture() {
  final week = AdminWeek(DateTime.utc(2026, 12, 26, 19, 30));
  return AdminOverviewData(
    week: week,
    days: List.generate(7, (i) => AdminDay(week.starts[i], i + 1, i, 2)),
    recent: [
      AdminRecentListing(
          kind: AdminMetric.products,
          id: 'p1',
          title: 'منتج تجريبي',
          date: week.asOf.subtract(const Duration(hours: 1))),
      AdminRecentListing(
          kind: AdminMetric.services,
          id: 's1',
          title: 'خدمة تجريبية',
          date: week.asOf.subtract(const Duration(hours: 2))),
    ],
  );
}

Widget shell(
  Future<AdminOverviewData> Function() load, {
  void Function(AdminMetric)? onManage,
  void Function(AdminRecentListing)? onListing,
  VoidCallback? onAds,
}) =>
    MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: AdminOverviewPanel(
            load: load,
            onManage: onManage ?? (_) {},
            onAds: onAds ?? () {},
            onSupport: () {},
            onOpenListing: onListing ?? (_) {},
            editorialAction: (_) => const Icon(Icons.auto_awesome_outlined),
          ),
        ),
      ),
    );

void main() {
  test('last 7 Baghdad calendar dates use UTC boundaries independent of device',
      () {
    final week = AdminWeek(DateTime.utc(2026, 12, 31, 21, 15));
    expect(week.starts.length, 7);
    expect(week.starts.first, DateTime.utc(2026, 12, 25, 21));
    expect(week.starts.last, DateTime.utc(2026, 12, 31, 21));
    expect(week.end(0), week.starts[1]);
    expect(week.end(6), DateTime.utc(2026, 12, 31, 21, 15));
    expect(AdminWeek.dateLabel(week.starts.last), '1/1');
  });
  test('daily counts roll up without inventing users or posts', () {
    final data = fixture();
    expect(data.users, 28);
    expect(data.products, 21);
    expect(data.services, 14);
    expect(data.posts, 35);
    expect(data.days.last.posts, 8);
  });
  test(
      'latest merges both kinds in chronological order with stable ties and limit',
      () {
    final data = fixture();
    final list = AdminOverviewData.latest(data.recent.reversed, limit: 1);
    expect(list.single.id, 'p1');
    expect(
        AdminOverviewData.latest(data.recent).map((e) => e.id), ['p1', 's1']);
  });
  test('recent document parsing uses actual timestamp and safe image fallback',
      () {
    final record = AdminRecentListing.parse(AdminMetric.products, 'p1', {
      'name': 'عنوان',
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 26)),
      'discoverThumbUrl': 'file:///local',
      'imageUrl': 'https://example.com/image.jpg',
    });
    expect(record?.imageUrl, 'https://example.com/image.jpg');
    expect(record?.title, 'عنوان');
    expect(
        AdminRecentListing.parse(
            AdminMetric.services, 's', {'postedAt': '2026-12-26'}),
        isNull);
  });
  testWidgets(
      'dashboard renders genuine data on phone and opens recent listing and shortcuts',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AdminRecentListing? selected;
    AdminMetric? managed;
    bool ads = false;
    await tester.pumpWidget(shell(() async => fixture(),
        onListing: (item) => selected = item,
        onManage: (item) => managed = item,
        onAds: () => ads = true));
    await tester.pumpAndSettle();
    expect(find.text('28'), findsOneWidget);
    expect(find.text('35'), findsOneWidget);
    expect(find.text('تشمل حسابات الضيوف'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('منتج تجريبي'), 200);
    await tester.tap(find.text('منتج تجريبي'));
    expect(selected?.id, 'p1');
    await tester.scrollUntilVisible(find.text('المستخدمون'), 200);
    await tester.tap(find.text('المستخدمون'));
    expect(managed, AdminMetric.users);
    await tester.scrollUntilVisible(find.text('الإعلانات'), 180);
    await tester.tap(find.text('الإعلانات'));
    expect(ads, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'server failure shows unavailable not fake zero; refresh recovers',
      (tester) async {
    int calls = 0;
    await tester.pumpWidget(shell(() async {
      if (++calls == 1) throw StateError('permission-denied');
      return fixture();
    }));
    await tester.pumpAndSettle();
    expect(find.textContaining('تعذر تحميل الإحصائيات'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(find.text('—'), findsNWidgets(4));
    await tester.tap(find.text('أعد المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text('35'), findsOneWidget);
    expect(calls, 2);
  });
}
