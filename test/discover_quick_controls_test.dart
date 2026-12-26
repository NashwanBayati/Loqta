import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';
import 'package:nba_markt/core/models/service.dart';
import 'package:nba_markt/features/home/presentation/widgets/discover_post_card.dart';
import 'package:nba_markt/features/home/presentation/widgets/discover_quick_controls.dart';

void main() {
  test('shortcuts use the current product form category keys, service type and all', () {
    expect(DiscoverShortcut.cars.matches(product: true, category: 'cars'), isTrue);
    expect(DiscoverShortcut.cars.matches(product: true, category: 'electronics'), isFalse);
    expect(DiscoverShortcut.cars.matches(product: false, category: 'cars'), isFalse);
    expect(DiscoverShortcut.services.matches(product: false), isTrue);
    expect(DiscoverShortcut.services.matches(product: true), isFalse);
    expect(DiscoverShortcut.all.matches(product: true), isTrue);
    expect(DiscoverShortcut.all.matches(product: false), isTrue);
    expect(DiscoverShortcut.products.matches(product: true, category: 'legacy'), isTrue);
    expect(DiscoverShortcut.products.matches(product: false), isFalse);
    expect(DiscoverShortcut.values.map((c) => c.productCategory).whereType<String>().toSet(),
      {'cars','houses','clothes','electronics','home','other'});
  });

  test('valid complete saved location only; distances are actual, unknown stays unknown', () {
    expect(DiscoverLocation.valid(null, 44), isNull);
    expect(DiscoverLocation.valid(33, null), isNull);
    expect(DiscoverLocation.valid(double.nan, 44), isNull);
    expect(DiscoverLocation.valid(95, 44), isNull);
    expect(DiscoverLocation.valid(0, 0), isNull);
    final location = DiscoverLocation.valid(33.3152, 44.3661)!;
    expect(location.distanceTo(null, 44), isNull);
    expect(location.distanceTo(33.3152, 44.3661), 0);
    expect(location.distanceTo(30.5085, 47.7835), closeTo(450, 25));
    expect(canonicalDiscoverCity('بغداد'), canonicalDiscoverCity('Baghdad'));
    expect(canonicalDiscoverCity('Anbar'), canonicalDiscoverCity('Al Anbar'));
  });

  test('boost precedence retained; nearby opt in, known distances before unknown', () {
    int compare(bool boostA, bool boostB, bool nearby, double? a, double? b) =>
      compareDiscoverPriority(boostedA: boostA, boostedB: boostB,
        nearby: nearby, distanceA: a, distanceB: b, scoreA: 90, scoreB: 20);
    expect(compare(false, true, true, 1, 200), greaterThan(0));
    expect(compare(true, false, true, null, 2), lessThan(0));
    expect(compare(false, false, true, 20, 1), greaterThan(0));
    expect(compare(false, false, true, null, 1), greaterThan(0));
    expect(compare(false, false, false, 20, 1), lessThan(0));
    expect(compare(false, false, true, null, null), lessThan(0));
  });

  for (final dark in [false, true]) {
    testWidgets('Arabic narrow mobile categories leave space for ads, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var category = DiscoverShortcut.all;
      var nearby = false;
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('ar'), supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: Scaffold(body: StatefulBuilder(builder: (_, setState) => Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                OutlinedButton(onPressed: () {}, child: const Text('المدينة')),
                DiscoverNearbyFilter(
                  selected: nearby,
                  onPressed: () => setState(() => nearby = !nearby),
                ),
              ]),
            ),
            DiscoverQuickControls(
              key: const ValueKey('discover_controls'),
              selected: category,
              onCategory: (value) => setState(() => category = value),
            ),
            const SizedBox(key: ValueKey('ad-slot'), height: 100),
          ],
        ))),
      ));
      await tester.pumpAndSettle();
      final controls = find.byKey(const ValueKey('discover_controls'));
      final adSlot = find.byKey(const ValueKey('ad-slot'));
      expect(tester.getSize(controls).height, 96);
      expect(tester.getRect(adSlot).top, tester.getRect(controls).bottom);
      expect(find.text('كل شي قريب عليك'), findsNothing);
      expect(find.text('اختر موقع العرض أو مدينتك'), findsNothing);
      expect(find.text('اختر المدينة'), findsNothing);
      await tester.tap(find.text('المنتجات'));
      await tester.pumpAndSettle();
      expect(category, DiscoverShortcut.products);
      await tester.tap(find.text('الخدمات'));
      await tester.pumpAndSettle();
      expect(category, DiscoverShortcut.services);
      await tester.drag(find.descendant(of: controls, matching: find.byType(ListView)), const Offset(250, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سيارات'));
      await tester.pumpAndSettle();
      expect(category, DiscoverShortcut.cars);
      expect(find.text('المدينة'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discover-nearby-filter')));
      await tester.pumpAndSettle();
      expect(nearby, isTrue);
      expect(find.text('الترتيب الافتراضي'), findsOneWidget);
      expect(tester.getSize(controls).height, 96);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('real Discover cards separate title and price from image at 320px, retain taps', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final product = Product(
      id:'test-product', name:'Headphones', description:'Fixture', price:45000,
      imageUrl:'', images:const [], category:'electronics', brand:'Fixture',
      city:'Baghdad', sizes:const [], colors:const [], rating:0, reviewCount:0,
      isInStock:true, isFavorite:false, tags:const [], currency:'IQD',
      boostUntil:DateTime.now().add(const Duration(hours:1)), viewCount:72,
      attributes:const {'listingMode':'sell','deliveryMode':'delivery_available'},
    );
    final service = Service(
      id:'test-service', ownerId:'fixture', images:const [], title:'Repair',
      description:'Fixture', name:'Fixture', city:'Baghdad', age:0,
      experienceYears:1, contact:'', hasTeam:false, hasCar:false, salary:'25,000 IQD',
      postedAt:DateTime.now(), viewCount:48,
    );
    var opened = 0, liked = 0, saved = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: GridView(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisExtent: 218, crossAxisSpacing: 12),
      padding: const EdgeInsets.all(12), children:[
        DiscoverPostCard(product:product, distanceKm:1.2, onTap:()=>opened++,
          onFavoriteTap:(_) async {saved++; return true;},
          onLikeTap:(_) async {liked++; return true;}),
        DiscoverPostCard(service:service, onTap:()=>opened++,
          onFavoriteTap:(_) async =>true),
      ],
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Headphones'), findsOneWidget);
    expect(find.text('45,000 IQD'), findsOneWidget);
    expect(find.text('BOOST'), findsOneWidget);
    expect(find.textContaining('1.2 km'), findsOneWidget);
    expect(find.text('Repair'), findsOneWidget);
    expect(find.text('25,000 IQD'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('48'), findsOneWidget);
    await tester.tap(find.text('Headphones'));
    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await tester.tap(find.byIcon(Icons.thumb_up).first);
    await tester.pumpAndSettle();
    expect(opened,1);
    expect(saved,1);
    expect(liked,1);
    expect(tester.takeException(),isNull);
  });
}
