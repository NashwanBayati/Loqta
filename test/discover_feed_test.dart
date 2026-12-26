import 'fixture_capture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nba_markt/core/models/discovery_filter.dart';
import 'package:nba_markt/core/services/discovery_repository.dart';
import 'package:nba_markt/features/home/presentation/pages/discover_feed_page.dart';

DiscoveryListing item(String id, String title,
        {DiscoveryKind kind = DiscoveryKind.products}) =>
    DiscoveryListing.decode(
        kind,
        id,
        kind == DiscoveryKind.products
            ? {
                'name': title,
                'city': 'Baghdad',
                'currency': 'IQD',
                'price': 50000,
                'category': 'electronics',
                'createdAt': '2026-01-01'
              }
            : {
                'title': title,
                'city': 'Najaf',
                'salary': 'حسب الاتفاق',
                'categoryId': 'الكهرباء',
                'postedAt': '2026-01-02'
              })!;

class FakeDiscovery implements DiscoverySource {
  int pages = 0, searches = 0, saves = 0, views = 0, reads = 0, markReads = 0;
  bool fail = false;
  DiscoveryFilter? lastFilter;
  @override
  Future<DiscoveryBatch> page(DiscoveryFilter filters, DiscoveryCursor cursor,
      {String? memberId}) async {
    pages++;
    lastFilter = filters;
    if (fail) throw StateError('offline');
    if (cursor.products != null)
      return DiscoveryBatch([item('later', 'Later listing')],
          const DiscoveryCursor(productsDone: true, servicesDone: true));
    return DiscoveryBatch([
      item('p', 'Phone'),
      item('s', 'Repair service', kind: DiscoveryKind.services)
    ], const DiscoveryCursor(products: 1, services: 1));
  }

  @override
  Future<List<DiscoveryListing>> searchTitles(DiscoveryFilter filters,
      {String? memberId}) async {
    searches++;
    return [item('match', 'Rare direct result')];
  }

  @override
  Future<void> setSaved(DiscoveryListing listing, bool active) async {
    saves++;
  }

  @override
  Future<void> recordView(DiscoveryListing listing) async {
    views++;
  }

  @override
  Future<DiscoveryListing?> getListing(DiscoveryListing listing,
          {String? memberId}) async =>
      listing;
  @override
  Future<List<DiscoveryNotification>> notifications(String memberId) async {
    reads++;
    return [
      const DiscoveryNotification(
          id: 'n', message: 'Real notice', isRead: false)
    ];
  }

  @override
  Future<void> markRead(String memberId, String id) async {
    markReads++;
  }
}

Widget app(FakeDiscovery source,
        {DiscoverySession session = const DiscoverySession(),
        Locale locale = const Locale('en'),
        bool dark = false,
        ValueNotifier<int>? refresh}) =>
    captureRoot(MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      home: Scaffold(
          body: DiscoverFeedPage(
              source: source,
              session: session,
              refreshSignal: refresh,
              onOpenListing: (_) async {})),
    ));
void main() {
  testWidgets(
      'guest sees mixed listings; favorite asks for login without private reads or writes',
      (tester) async {
    final source = FakeDiscovery();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app(source));
    await tester.pumpAndSettle();
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Repair service'), findsOneWidget);
    await captureFixture(tester, 'discover-mobile-light');
    final favorite = find.byKey(const ValueKey('save-products/p'));
    await tester.ensureVisible(favorite);
    await tester.tap(favorite);
    await tester.pumpAndSettle();
    expect(find.text('Sign in first'), findsOneWidget);
    expect(source.saves, 0);
    expect(source.reads, 0);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'explicit search lookup reaches other records and pagination/error/retry are truthful',
      (tester) async {
    final source = FakeDiscovery()..fail = true;
    await tester.pumpWidget(app(source));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('discover-retry')), findsOneWidget);
    source.fail = false;
    await tester.ensureVisible(find.byKey(const ValueKey('discover-retry')));
    await tester.tap(find.byKey(const ValueKey('discover-retry')));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('discover-search'));
    await tester.ensureVisible(input);
    await tester.enterText(input, 'Rare');
    await tester.pumpAndSettle();
    expect(source.searches, 0);
    final direct = find.byKey(const ValueKey('discover-direct-search'));
    await tester.ensureVisible(direct);
    await tester.tap(direct);
    await tester.pumpAndSettle();
    expect(source.searches, 1);
    expect(find.text('Rare direct result'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('member saves only on tap and read marking is explicit',
      (tester) async {
    final source = FakeDiscovery();
    await tester.pumpWidget(
        app(source, session: const DiscoverySession(memberId: 'member')));
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-products/p'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(source.saves, 1);
    expect(source.markReads, 0);
    final scrollable = find
        .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable))
        .first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    final notifications = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Notifications');
    expect(notifications.hitTestable(), findsOneWidget);
    await tester.tap(notifications);
    await tester.pumpAndSettle();
    expect(source.reads, 1);
    expect(source.markReads, 0);
    await tester.tap(find.byKey(const ValueKey('notification-read-n')));
    await tester.pumpAndSettle();
    expect(source.markReads, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'RTL dark rendering on narrow screen and refresh signal reloads bounded page',
      (tester) async {
    final source = FakeDiscovery(), refresh = ValueNotifier<int>(0);
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(refresh.dispose);
    await tester.pumpWidget(
        app(source, locale: const Locale('ar'), dark: true, refresh: refresh));
    await tester.pumpAndSettle();
    expect(find.text('لُقطة'), findsOneWidget);
    expect(source.pages, 1);
    expect(tester.takeException(), isNull);
    await captureFixture(tester, 'discover-rtl-dark');
    refresh.value++;
    await tester.pumpAndSettle();
    expect(source.pages, 2);
    expect(tester.takeException(), isNull);
  });
}
