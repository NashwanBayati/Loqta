import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';
import 'package:nba_markt/core/models/service.dart';
import 'package:nba_markt/core/services/editorial_picks_service.dart';
import 'package:nba_markt/core/widgets/editorial_picks_section.dart';
import 'package:nba_markt/features/home/presentation/widgets/discover_post_card.dart';
import 'package:nba_markt/features/home/presentation/widgets/discover_price_filter.dart';
import 'package:nba_markt/features/product/widgets/expiring_products_notification.dart';

final now = DateTime.utc(2026, 12, 26, 12);
Product product(String id,
        {String currency = 'IQD', double price = 50, DateTime? expiry}) =>
    Product(
        id: id,
        name: 'Listing $id',
        description: 'Synthetic',
        price: price,
        imageUrl: '',
        images: const [],
        category: 'other',
        brand: '',
        city: 'Baghdad',
        sizes: const [],
        colors: const [],
        rating: 0,
        reviewCount: 0,
        isInStock: true,
        isFavorite: false,
        tags: const [],
        expiresAt: expiry,
        currency: currency,
        sellerId: 'owner');
Service service(String salary) => Service(
    id: 's',
    ownerId: 'owner',
    images: const [],
    title: 'Service',
    description: 'Synthetic',
    name: 'Test',
    city: 'Baghdad',
    age: 0,
    experienceYears: 0,
    contact: '',
    hasTeam: false,
    hasCar: false,
    salary: salary,
    postedAt: now);

void main() {
  test(
      'explicit currency bounds never compare IQD against USD and ignore ambiguous salaries',
      () {
    const iq = DiscoverPriceRange(
        currency: DiscoverCurrency.iqd, minimum: 10, maximum: 100);
    const us = DiscoverPriceRange(
        currency: DiscoverCurrency.usd, minimum: 10, maximum: 100);
    expect(iq.matches(product('iq')), isTrue);
    expect(iq.matches(product('usd', currency: 'USD')), isFalse);
    expect(us.matches(product('usd', currency: 'USD')), isTrue);
    expect(us.matches(product('iq')), isFalse);
    expect(iq.matches(service('٥٠ د.ع')), isTrue);
    expect(us.matches(service('50 USD')), isTrue);
    expect(iq.matches(service('50 USD')), isFalse);
    expect(iq.matches(service('حسب الاتفاق')), isFalse);
    expect(iq.matches(service('')), isFalse);
    expect(iq.matches(service('10-99')), isFalse);
    expect(discoverListingPrice(service('۲۵٬۰۰۰ IQD'))?.amount, 25000);
    expect(parseDiscoverAmount('١٠٫٥'), 10.5);
    expect(parseDiscoverAmount('12,34'), isNull);
    expect(parseDiscoverAmount('-12'), isNull);
    expect(parseDiscoverAmount('1e5'), isNull);
    expect(formatDiscoverAmount(10.5), '10.5');
  });

  test(
      'legacy ISO strings, Timestamp and exact deadline all filter expired listings; owner records retained',
      () {
    final original = product('old');
    final past = Product.fromJson({
      ...original.toJson(),
      'expiresAt': now.subtract(const Duration(days: 1)).toIso8601String()
    });
    final boundary = Product.fromJson(
        {...original.toJson(), 'expiresAt': Timestamp.fromDate(now)});
    final soon = product('soon', expiry: now.add(const Duration(days: 2)));
    final active = product('active', expiry: now.add(const Duration(days: 9)));
    expect(past.isExpiredAt(now), isTrue);
    expect(boundary.isExpiredAt(now), isTrue);
    expect(soon.isExpiredAt(now), isFalse);
    expect(original.isExpiredAt(now), isFalse);
    final ownerRecords = [past, boundary, soon, active, original];
    expect(ownerRecords.where((p) => !p.isExpiredAt(now)).length, 3);
    expect(productsNeedingRenewal(ownerRecords, now), [past, boundary, soon]);
    expect(ownerRecords.length, 5);
  });

  test('editorial rejection distinguishes expired legacy dates from unavailable or malformed source', () {
    final expired = {'name': 'Old', 'isInStock': true,
      'expiresAt': now.subtract(const Duration(days: 1)).toIso8601String()};
    expect(editorialSourceIssue(EditorialListingKind.product, expired, now), EditorialSourceIssue.expired);
    expect(editorialSourceIssue(EditorialListingKind.product,
      {...expired, 'expiresAt': now.add(const Duration(days: 1)).toIso8601String()}, now),
      EditorialSourceIssue.oldDateFormat);
    expect(editorialSourceIssue(EditorialListingKind.product,
      {...expired, 'expiresAt': Timestamp.fromDate(now.add(const Duration(days: 1)))}, now), isNull);
    expect(editorialSourceIssue(EditorialListingKind.product, null, now), EditorialSourceIssue.missing);
    expect(editorialSourceIssue(EditorialListingKind.product,
      {'name': 'Unavailable', 'isInStock': false}, now), EditorialSourceIssue.unavailable);
  });

  testWidgets(
      'actual price filter sheet applies explicit currency and validates inverted range',
      (tester) async {
    DiscoverPriceRange? range;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
      builder: (_, setState) => DiscoverPriceFilter(
          value: range, onChanged: (v) => setState(() => range = v)),
    ))));
    await tester.tap(find.byKey(const ValueKey('discover-price-filter')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('discover-price-min')), '50');
    await tester.enterText(
        find.byKey(const ValueKey('discover-price-max')), '10');
    await tester
        .ensureVisible(find.byKey(const ValueKey('discover-price-apply')));
    await tester.tap(find.byKey(const ValueKey('discover-price-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Maximum is less than minimum'), findsOneWidget);
    expect(range, isNull);
    await tester.enterText(
        find.byKey(const ValueKey('discover-price-max')), '100');
    await tester.tap(find.byKey(const ValueKey('discover-price-apply')));
    await tester.pumpAndSettle();
    expect(range?.currency, DiscoverCurrency.iqd);
    expect(range?.minimum, 50);
    expect(range?.maximum, 100);
    await tester.tap(find.byKey(const ValueKey('discover-price-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('discover-price-currency')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US dollar (USD)').last);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextFormField>(
                find.byKey(const ValueKey('discover-price-min')))
            .controller
            ?.text,
        '');
    await tester.tap(find.byKey(const ValueKey('discover-price-apply')));
    await tester.pumpAndSettle();
    expect(range?.currency, DiscoverCurrency.usd);
    expect(range?.minimum, isNull);
    expect(tester.takeException(), isNull);
  });

  for (final language in ['ar', 'en']) {
    testWidgets(
        'single editorial card fills narrow row and keeps actions ($language)',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final picks = StreamController<List<EditorialPick>>();
      final listing = product('one', price: 10.5);
      int opened = 0;
      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        supportedLocales: [Locale(language)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
            body: EditorialPicksSection(
          items: [listing],
          picks: picks.stream,
          clock: () => now,
          sourceStatus: (_) =>
              Stream.value(const EditorialSourceStatus(available: true)),
          itemBuilder: (_, item) => DiscoverPostCard(
            product: item as Product,
            compact: true,
            onTap: () => opened++,
            onFavoriteTap: (_) async => true,
          ),
        )),
      ));
      picks.add([
        EditorialPick(
            kind: EditorialListingKind.product,
            listingId: 'one',
            startsAt: now.subtract(const Duration(hours: 1)),
            expiresAt: now.add(const Duration(days: 1)))
      ]);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('editorial-compact-list'));
      expect(tester.getSize(row).height, lessThan(170));
      expect(tester.getSize(find.byType(DiscoverPostCard)).width,
          tester.getSize(row).width);
      expect(find.text('10.5 IQD'), findsOneWidget);
      await tester.tap(find.text('Listing one'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      unawaited(picks.close());
      await tester.pump();
    });
  }

  testWidgets(
      'owner sees expired listing with a renewal action, no accidental removal',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final past = product('old', expiry: now.subtract(const Duration(days: 1)));
    final future = product('new', expiry: now.add(const Duration(days: 8)));
    Product? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ProductExpiryNotice(
      products: [past, future],
      now: now,
      onRenew: (p) => selected = p,
    ))));
    expect(find.text('Expired • hidden from Discover'), findsOneWidget);
    expect(find.byKey(const ValueKey('renew-product-old')), findsOneWidget);
    expect(find.byKey(const ValueKey('renew-product-new')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('renew-product-old')));
    expect(selected, same(past));
    expect(tester.takeException(), isNull);
  });
}
