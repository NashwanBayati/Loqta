import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/services/listing_links.dart';
import 'package:nba_markt/core/services/listing_link_router.dart';
import 'package:nba_markt/core/widgets/listing_detail_widgets.dart';

void main() {
  test('canonical links, exact collections, legacy fallback and Facebook tracking', () {
    for (final (url, kind, id) in [
      ('https://lakta-site.pages.dev/p/ABC_123-xy', 'products', 'ABC_123-xy'),
      ('https://lakta-site.pages.dev/s/service123?fbclid=track', 'services', 'service123'),
      ('nbamarkt://product/product1', 'products', 'product1'),
      ('nbamarkt://service/service2', 'services', 'service2'),
    ]) {
      final link = ListingLink.parse(Uri.parse(url))!;
      expect(link.collection, kind);
      expect(link.id, id);
      expect(link.uri.toString(), 'https://lakta-site.pages.dev/${kind == 'products' ? 'p' : 's'}/$id');
    }
    for (final url in [
      'http://lakta-site.pages.dev/p/abc',
      'https://lakta-site.pages.dev.evil.invalid/p/abc',
      'https://evil@lakta-site.pages.dev/p/abc',
      'https://lakta-site.pages.dev:9090/p/abc',
      'https://lakta-site.pages.dev/p/',
      'https://lakta-site.pages.dev/p/abc/extra',
      'https://lakta-site.pages.dev/p/ab%2Fcd',
      'https://lakta-site.pages.dev/s/..',
      'https://lakta-site.pages.dev/p/a%00',
      'https://lakta-site.pages.dev/p/a#section',
      'https://lakta-site.pages.dev/other/abc',
      'https://iq.lakta.app/p/abc',
      'nbamarkt://other/abc',
      'nbamarkt://product/a/b',
    ]) {
      expect(ListingLink.parse(Uri.parse(url)), isNull, reason: url);
    }
    expect(ListingLink.fromCollection('private_users', 'id'), isNull);
    expect(ListingLink.fromCollection('products', List.filled(151, 'a').join()), isNull);
  });

  test('only public v2 listings, strict expiry; unavailable stock remains an ad', () {
    final now = DateTime.utc(2026, 12, 26);
    expect(isPublicListing({'interactionVersion': 1}, now: now), isFalse);
    expect(isPublicListing({}, now: now), isFalse);
    expect(isPublicListing({'interactionVersion': 2, 'expiresAt': Timestamp.fromDate(now)}, now: now), isFalse);
    expect(isPublicListing({'interactionVersion': 2, 'expiresAt': 'invalid'}, now: now), isFalse);
    expect(isPublicListing({'interactionVersion': 2, 'expiresAt': Timestamp.fromDate(now.add(const Duration(seconds: 1))), 'isInStock': false}, now: now), isFalse);
    expect(isPublicListing({'interactionVersion': 2, 'salary': 'By agreement'}, now: now), isTrue);
  });

  testWidgets('cold and warm URL events preserve root, deduplicate and show deleted listing fallback', (tester) async {
    final key = GlobalKey<NavigatorState>();
    final router = ListingLinkRouter(key);
    final events = StreamController<Uri>.broadcast();
    final initial = Completer<Uri?>();
    addTearDown(() async { router.dispose(); await events.close(); });
    router.start(initial: () => initial.future, events: events.stream);
    // Plugin delivers initial before the MaterialApp's navigator mounts.
    final product = Uri.parse('https://lakta-site.pages.dev/p/product1');
    initial.complete(product);
    await tester.pumpWidget(MaterialApp(
      navigatorKey: key,
      navigatorObservers: [router],
      home: const Scaffold(body: Text('Original home/login navigation')),
      routes: {
        '/product': (c) => Scaffold(body: Text('Product ${ModalRoute.of(c)!.settings.arguments}')),
        '/service': (_) => const UnavailableListingPage(),
      },
    ));
    await tester.pumpAndSettle();
    expect(find.text('Product product1'), findsOneWidget);
    events.add(product);
    await tester.pumpAndSettle();
    events.add(Uri.parse('https://lakta-site.pages.dev/s/deleted-service'));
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

  testWidgets('share payload uses canonical per-listing URL and native chooser channel', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodCall? sent;
    messenger.setMockMethodCallHandler(ListingShare.channel, (call) async { sent = call; return null; });
    addTearDown(() => messenger.setMockMethodCallHandler(ListingShare.channel, null));
    final link = ListingLink.fromCollection('products', 'product1')!;
    final content = listingShareText(link: link, title: 'هاتف', price: '385,000 د.ع', city: 'بغداد', arabic: true);
    expect(await ListingShare.share(content), isFalse);
    expect(sent?.method, 'share');
    expect(sent?.arguments, {'text': 'هاتف\nالسعر: 385,000 د.ع\nالمحافظة: بغداد\nhttps://lakta-site.pages.dev/p/product1'});
    final service = ListingLink.fromCollection('services', 'service1')!;
    expect(listingShareText(link: service, title: 'Painter', price: '125 USD', city: 'Basra', arabic: false), 'Painter\nPrice: 125 USD\nGovernorate: Basra\nhttps://lakta-site.pages.dev/s/service1');
  });
}
