import 'package:nba_markt/core/theme/app_theme.dart';

import 'fixture_capture.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/widgets/listing_detail_presentation.dart';

void main() {
  test(
    'public trust requires actual finite rating and positive review count',
    () {
      final missing = PublicSeller.fromData({
        'name': 'Seller',
        'phone': 'secret',
        'sellerRatingAvg': 5,
        'sellerRatingCount': 0,
      });
      expect(missing.rating, isNull);
      expect(missing.followers, isNull);
      final valid = PublicSeller.fromData({
        'name': 'Seller',
        'sellerRatingAvg': 4.5,
        'sellerRatingCount': 2,
        'followerCount': 3,
        'profileImageUrl': 'file:///private',
      });
      expect(valid.rating, 4.5);
      expect(valid.ratingCount, 2);
      expect(valid.followers, 3);
      expect(valid.photo, isNull);
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'safe listing summary at narrow width ${dark ? 'dark' : 'light'}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await loadFixtureFonts(tester);
        await tester.pumpWidget(
          captureRoot(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
              home: Scaffold(
                body: Builder(
                  builder: (c) {
                    final model = ListingPresentation.fromData(c, {
                      'title': 'Synthetic service',
                      'salary': '125 USD',
                      'city': 'Baghdad',
                      'contact': 'PRIVATE PHONE',
                      'age': 24,
                      'locationLat': 33.33,
                      'locationLng': 44.41,
                      'images': ['file:///private'],
                      'description': 'Fixture',
                    }, true);
                    return ListView(
                      children: [
                        ListingGallery(images: model.images),
                        ListingSummary(data: model),
                        const SellerIdentityCard(
                          seller: null,
                          onOpen: null,
                          status: 'Seller data unavailable',
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await captureFixture(
          tester,
          dark ? 'listing-narrow-dark' : 'listing-narrow-light',
        );
        expect(find.text('125 USD'), findsOneWidget);
        expect(find.textContaining('PRIVATE PHONE'), findsNothing);
        expect(find.textContaining('33.33'), findsNothing);
        expect(find.textContaining('24 years'), findsNothing);
        expect(find.text('Seller data unavailable'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('stock and negotiation badges require actual data', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => ListingSummary(
              data: ListingPresentation.fromData(c, {
                'name': 'Synthetic product',
                'price': 385000,
                'currency': 'IQD',
                'isInStock': false,
              }, false),
            ),
          ),
        ),
      ),
    );
    expect(find.text('385,000 IQD'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Sold'), findsNothing);
    expect(find.text('Negotiable'), findsNothing);
  });
}
