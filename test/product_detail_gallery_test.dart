import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/features/product/presentation/widgets/product_detail_gallery.dart';

Widget _photo(BuildContext context, String source, BoxFit fit, int cacheWidth) =>
    ColoredBox(color: Colors.blueGrey, child: Center(child: Text(source)));

Widget _fixture({required Widget child, bool dark = false, double scale = 1}) =>
    MaterialApp(theme: dark ? ThemeData.dark() : ThemeData.light(), home: Scaffold(
      body: MediaQuery(data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Directionality(textDirection: TextDirection.rtl, child: child)),
    ));

void main() {
  test('real images stay ordered, blank/duplicate sources removed, cover falls back or joins', () {
    expect(productDetailImageSources(['a', '', ' b ', 'a'], ' b '), ['a', 'b']);
    expect(productDetailImageSources(['a','b'], 'c'), ['a','b','c']);
    expect(productDetailImageSources([], 'cover'), ['cover']);
    expect(productDetailImageSources([' '], ' '), isEmpty);
  });

  testWidgets('thumbnail selects its photo, pager count and fullscreen match current index', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <int>[];
    await tester.pumpWidget(_fixture(child: ProductDetailGallery(
      sources: const ['a','b','c','d'], arabic: true,
      onOpen: opened.add, imageBuilder: _photo,
    )));
    expect(find.text('1/4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('product-photo-thumb-2')));
    await tester.pumpAndSettle();
    expect(find.text('3/4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('product-photo-zoom')));
    expect(opened, [2]);
    // RTL: moving right advances the page. A successful swipe changes the count.
    await tester.drag(find.byKey(const ValueKey('product-photo-pages')), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('4/4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('product-photo-zoom')));
    expect(opened, [2,3]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty and single-photo states keep truthful counts and no unused thumbnails', (tester) async {
    final opened = <int>[];
    await tester.pumpWidget(_fixture(child: ProductDetailGallery(
      sources: const [], arabic: true, onOpen: opened.add, imageBuilder: _photo,
    )));
    expect(find.text('لا توجد صور'), findsOneWidget);
    expect(find.byKey(const ValueKey('product-photo-zoom')), findsNothing);
    expect(find.byKey(const ValueKey('product-photo-thumbnails')), findsNothing);
    await tester.pumpWidget(_fixture(child: ProductDetailGallery(
      sources: const ['cover'], arabic: true, onOpen: opened.add, imageBuilder: _photo,
    )));
    await tester.pumpAndSettle();
    expect(find.text('1/1'), findsOneWidget);
    expect(find.byKey(const ValueKey('product-photo-thumbnails')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('product-photo-zoom')));
    expect(opened,[0]);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('narrow RTL gallery and action labels, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var primary = 0, share = 0;
      await tester.pumpWidget(_fixture(dark: dark, scale: 1.4, child: Column(children: [
        ProductDetailGallery(sources: const ['a','b','c','d','e','f'], arabic: true,
            onOpen: (_) {}, imageBuilder: _photo),
        const Spacer(),
        ProductDetailActions(arabic: true, isOwner: false,
            onPrimary: () => primary++, onShare: () => share++),
      ])));
      expect(find.text('مراسلة البائع'), findsOneWidget);
      expect(find.text('مشاركة'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('product-detail-primary')));
      await tester.tap(find.byKey(const ValueKey('product-detail-share')));
      expect([primary,share],[1,1]);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('owner gets Edit and Share exactly once, large text stays usable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(300, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var edited = false;
    await tester.pumpWidget(_fixture(scale: 2, child: ProductDetailActions(
      arabic: false, isOwner: true, onPrimary: () => edited = true, onShare: () {},
    )));
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Message seller'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('product-detail-primary')));
    expect(edited,isTrue);
    expect(tester.takeException(),isNull);
  });
}
