import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';
import 'package:nba_markt/core/services/listing_links.dart';
import 'package:nba_markt/core/services/listing_link_router.dart';
import 'package:nba_markt/core/widgets/external_listing_page.dart';
import 'package:nba_markt/core/widgets/listing_share_sheet.dart';

final now = DateTime.utc(2026, 12, 26);

Map<String, dynamic> productRaw(String id) => Product(
      id: id,
      name: 'A camera',
      description: 'Camera',
      price: 25000.5,
      imageUrl: '',
      images: const [],
      category: 'other',
      brand: 'Camera',
      city: 'Baghdad',
      sizes: const [],
      colors: const [],
      rating: 0,
      reviewCount: 0,
      isInStock: true,
      isFavorite: false,
      tags: const [],
      currency: 'IQD',
      expiresAt: now.add(const Duration(days: 8)),
    ).toJson();

void main() {
  test(
      'canonical links, exact collections, legacy fallback and Facebook tracking',
      () {
    for (final (url, kind, id) in [
      ('https://loqta-site.pages.dev/p/ABC_123-xy', 'products', 'ABC_123-xy'),
      (
        'https://loqta-site.pages.dev/s/service123?fbclid=track',
        'services',
        'service123'
      ),
      ('nbamarkt://product/product1', 'products', 'product1'),
      ('nbamarkt://service/service2', 'services', 'service2'),
    ]) {
      final link = ListingLink.parse(Uri.parse(url))!;
      expect(link.collection, kind);
      expect(link.id, id);
      expect(link.uri.toString(),
          'https://loqta-site.pages.dev/${kind == 'products' ? 'p' : 's'}/$id');
    }
    for (final url in [
      'http://loqta-site.pages.dev/p/abc',
      'https://loqta-site.pages.dev.evil.invalid/p/abc',
      'https://evil@loqta-site.pages.dev/p/abc',
      'https://loqta-site.pages.dev:9090/p/abc',
      'https://loqta-site.pages.dev/p/',
      'https://loqta-site.pages.dev/p/abc/extra',
      'https://loqta-site.pages.dev/p/ab%2Fcd',
      'https://loqta-site.pages.dev/s/..',
      'https://loqta-site.pages.dev/p/a%00',
      'https://loqta-site.pages.dev/p/a#section',
      'https://loqta-site.pages.dev/other/abc',
      'https://iq.lakta.app/p/abc',
      'nbamarkt://other/abc',
      'nbamarkt://product/a/b',
    ]) {
      expect(ListingLink.parse(Uri.parse(url)), isNull, reason: url);
    }
    expect(ListingLink.fromCollection('private_users', 'id'), isNull);
    expect(ListingLink.fromCollection('products', List.filled(129, 'a').join()),
        isNull);
  });

  test(
      'original schema: valid active public listings, legacy timestamps and expiry',
      () {
    final link = ListingLink.fromCollection('products', 'p1')!;
    final p = productRaw('p1');
    expect(isPublicListing(link, p, now: now), isTrue);
    expect(isPublicListing(link, {...p, 'id': 'wrong'}, now: now), isFalse);
    expect(
        isPublicListing(link, {...p, 'expiresAt': Timestamp.fromDate(now)},
            now: now),
        isFalse);
    expect(isPublicListing(link, {...p, 'expiresAt': 'invalid'}, now: now),
        isFalse);
    expect(
        isPublicListing(link, {...p, 'expiresAt': '2026-05-31T13:05:30.532023'},
            now: now),
        isFalse);
    expect(isPublicListing(link, {...p, 'expiresAt': null}, now: now), isTrue);
    expect(
        isPublicListing(link, {...p, 'isInStock': false}, now: now), isFalse);
    final s = ListingLink.fromCollection('services', 's1')!;
    expect(
        isPublicListing(s, {'title': 'Plumber', 'expiresAt': null}, now: now),
        isTrue);
  });

  test(
      'share prices use real currency, decimal amount and original service IQD',
      () {
    expect(productSharePrice(10.5, 'IQD', arabic: false), '10.5 IQD');
    expect(productSharePrice(1500.25, 'USD', arabic: false), '1,500.25 USD');
    expect(serviceSharePrice('٢٥٬٠٠٠', arabic: false), '25,000 IQD');
    expect(serviceSharePrice('١٥٠ USD', arabic: false), '150 USD');
    expect(serviceSharePrice('USD 150.25', arabic: false), '150.25 USD');
    expect(serviceSharePrice('حسب الاتفاق', arabic: false), 'By agreement');
    expect(serviceSharePrice('user@example.invalid', arabic: false),
        'Not specified');
  });

  testWidgets(
      'cold and warm URL events preserve root, deduplicate and show deleted listing fallback',
      (tester) async {
    final key = GlobalKey<NavigatorState>();
    final router = ListingLinkRouter(key);
    final events = StreamController<Uri>.broadcast();
    final initial = Completer<Uri?>();
    addTearDown(() async {
      router.dispose();
      await events.close();
    });
    router.start(initial: () => initial.future, events: events.stream);
    final product = Uri.parse('https://loqta-site.pages.dev/p/product1');
    initial.complete(product);
    Widget route(BuildContext c, String collection) {
      final id = ModalRoute.of(c)!.settings.arguments as String;
      return ExternalListingPage(
        link: ListingLink.fromCollection(collection, id)!,
        fetch: (_) async => id == 'deleted-service'
            ? null
            : collection == 'products'
                ? productRaw(id)
                : {'id': id, 'title': 'Plumber'},
        clock: () => now,
        productBuilder: (p) => Scaffold(body: Text('Product ${p.id}')),
        serviceBuilder: (s) => Scaffold(body: Text('Service ${s.id}')),
      );
    }

    await tester.pumpWidget(MaterialApp(
      navigatorKey: key,
      navigatorObservers: [router],
      home: const Scaffold(body: Text('Original home/login navigation')),
      routes: {
        '/product': (c) => route(c, 'products'),
        '/service': (c) => route(c, 'services'),
      },
    ));
    await tester.pumpAndSettle();
    expect(find.text('Product product1'), findsOneWidget);
    events.add(product);
    await tester.pumpAndSettle();
    events.add(Uri.parse('https://loqta-site.pages.dev/s/service1'));
    await tester.pumpAndSettle();
    expect(find.text('Service service1'), findsOneWidget);
    events.add(Uri.parse('https://loqta-site.pages.dev/s/deleted-service'));
    await tester.pumpAndSettle();
    expect(find.textContaining('deleted or expired'), findsOneWidget);
    await tester.tap(find.text('Back to home'));
    await tester.pumpAndSettle();
    expect(find.text('Original home/login navigation'), findsOneWidget);
    expect(key.currentState!.canPop(), isFalse);
    events.add(Uri.parse('https://evil.invalid/p/private'));
    await tester.pumpAndSettle();
    expect(key.currentState!.canPop(), isFalse);
    events.add(product);
    await tester.pumpAndSettle();
    expect(find.text('Product product1'), findsOneWidget);
    key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(key.currentState!.canPop(), isFalse);
  });

  testWidgets(
      'expired original record is never rendered; transient reads can retry',
      (tester) async {
    final link = ListingLink.fromCollection('products', 'p1')!;
    int calls = 0;
    await tester.pumpWidget(MaterialApp(
        home: ExternalListingPage(
      link: link,
      fetch: (_) async {
        if (calls++ == 0) throw StateError('offline');
        return {...productRaw('p1'), 'expiresAt': '2026-05-31T13:05:30.532023'};
      },
      clock: () => now,
      productBuilder: (p) => Scaffold(body: Text(p.name)),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('deleted or expired'), findsOneWidget);
    expect(find.text('A camera'), findsNothing);
    expect(calls, 2);
  });

  testWidgets(
      'share sheet opens Facebook, WhatsApp and copies canonical link/details',
      (tester) async {
    final link = ListingLink.fromCollection('products', 'product1')!;
    final urls = <Uri>[];
    final copied = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          builder: (_) => ListingShareSheet(
                                linksEnabled: true,
                                link: link,
                                title: 'Safe title',
                                price: '35,000 IQD',
                                city: 'Baghdad',
                                launch: (uri) async {
                                  urls.add(uri);
                                  return true;
                                },
                                copy: (v) async {
                                  copied.add(v);
                                },
                              )),
                      child: const Text('OPEN'),
                    )))));
    for (final action in [
      'facebook',
      'whatsapp',
      'copy-link',
      'copy-details'
    ]) {
      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('listing-share-$action')));
      await tester.pumpAndSettle();
    }
    final expected = link.uri.toString();
    expect(urls[0].host, 'www.facebook.com');
    expect(urls[0].queryParameters['u'], expected);
    expect(urls[1].host, 'wa.me');
    expect(urls[1].queryParameters['text'],
        'Safe title\nPrice: 35,000 IQD\nGovernorate: Baghdad\n$expected');
    expect(copied, [
      expected,
      'Safe title\nPrice: 35,000 IQD\nGovernorate: Baghdad\n$expected'
    ]);
    expect(copied.join(), isNot(contains('play.google.com')));
  });
  testWidgets(
      'release flag off exposes honest details-only copy, no unavailable destination',
      (tester) async {
    final link = ListingLink.fromCollection('services', 's1')!;
    final copied = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          builder: (_) => ListingShareSheet(
                                link: link,
                                title: 'Plumber',
                                price: '25,000 IQD',
                                city: 'Baghdad',
                                linksEnabled: false,
                                launch: (_) async =>
                                    throw StateError('must not launch'),
                                copy: (v) async {
                                  copied.add(v);
                                },
                              )),
                      child: const Text('OPEN'),
                    )))));
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Direct listing links are being prepared'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('listing-share-copy-link')), findsNothing);
    expect(find.byKey(const ValueKey('listing-share-facebook')), findsNothing);
    expect(find.byKey(const ValueKey('listing-share-whatsapp')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('listing-share-copy-details')));
    await tester.pumpAndSettle();
    expect(copied, ['Plumber\nPrice: 25,000 IQD\nGovernorate: Baghdad']);
  });
  testWidgets('unreadable server record never exposes its existence',
      (tester) async {
    final link = ListingLink.fromCollection('products', 'p1')!;
    await tester.pumpWidget(MaterialApp(
        home: ExternalListingPage(
      link: link,
      fetch: (_) async => throw FirebaseException(
          plugin: 'cloud_firestore', code: 'permission-denied'),
      productBuilder: (_) => const Text('Should never render'),
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('deleted or expired'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Should never render'), findsNothing);
  });
}
