import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';
import 'package:nba_markt/core/models/service.dart';
import 'package:nba_markt/core/models/user.dart';
import 'package:nba_markt/core/services/enhanced_auth_service.dart';
import 'package:nba_markt/core/services/post_engagement_service.dart';
import 'package:nba_markt/features/home/presentation/widgets/discover_post_card.dart';
import 'package:nba_markt/features/moderation/data/moderation_service.dart';
import 'package:nba_markt/features/product/presentation/pages/product_details_page.dart';
import 'package:nba_markt/features/services/presentation/pages/service_details_page.dart';
import 'package:provider/provider.dart';

class _User implements User {
  @override
  String get uid => 'buyer';
  @override
  bool get isAnonymous => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends ChangeNotifier implements EnhancedAuthService {
  _Auth(this.guest);
  final bool guest;
  @override
  User? get user => guest ? null : _User();
  @override
  AppUser? get appUser => null;
  @override
  bool get isGuest => guest;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Engagement extends PostEngagementService {
  final List<String> calls = [];
  bool liked = false;
  bool saved = false;
  int likeCount = 3;
  int views = 12;
  bool fail = false;

  PostEngagementResult get response => PostEngagementResult(
        changed: true,
        liked: liked,
        saved: saved,
        likeCount: likeCount,
        viewCount: views,
      );

  @override
  Future<PostEngagementResult> recordView(
      EngagementListingKind kind, String id) async {
    calls.add('${kind.name}:$id:view');
    views++;
    return response;
  }

  @override
  Future<PostEngagementResult> setLiked(
      EngagementListingKind kind, String id, bool desired) async {
    calls.add('${kind.name}:$id:like:$desired');
    if (fail) throw StateError('Offline');
    liked = desired;
    likeCount += desired ? 1 : -1;
    return response;
  }

  @override
  Future<PostEngagementResult> setSaved(
      EngagementListingKind kind, String id, bool desired) async {
    calls.add('${kind.name}:$id:save:$desired');
    if (fail) throw StateError('Offline');
    saved = desired;
    return response;
  }
}

Product _product() => Product(
      id: 'p', name: 'Product', description: 'Fixture', price: 30000,
      imageUrl: '',
      images: const [], category: 'other', brand: 'Fixture', city: 'Baghdad',
      sizes: const [], colors: const [], rating: 0, reviewCount: 0,
      isInStock: true,
      isFavorite: false, tags: const [], likeCount: 3, viewCount: 12,
      // No seller summary to fetch in this isolated UI test. A fake server above
      // represents the authoritative result, separately exercised in the emulator.
      sellerId: null, currency: 'IQD',
    );

Service _service() => Service(
      id: 's',
      ownerId: 'seller',
      images: const [],
      title: 'Service',
      description: 'Fixture',
      name: 'Provider',
      city: 'Baghdad',
      age: 0,
      experienceYears: 1,
      contact: '',
      hasTeam: false,
      hasCar: false,
      salary: '50000 IQD',
      postedAt: DateTime(2026, 12, 26),
      likeCount: 3,
      viewCount: 12,
    );

class _Moderation implements ModerationService {
  @override
  Stream<bool> watchOwnBlock(String uid, String otherUid) => Stream.value(false);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Widget _app(_Auth auth, Widget page) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<EnhancedAuthService>.value(value: auth),
        Provider<ModerationService>.value(value: _Moderation()),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: page,
      ),
    );

void main() {
  test(
      'result parser accepts integer counters and rejects malformed/negative payloads',
      () {
    final valid = {
      'changed': true,
      'liked': true,
      'saved': false,
      'likeCount': 4,
      'viewCount': 13
    };
    expect(PostEngagementResult.fromJson(valid).likeCount, 4);
    expect(() => PostEngagementResult.fromJson({...valid, 'viewCount': -1}),
        throwsFormatException);
    expect(() => PostEngagementResult.fromJson({...valid, 'likeCount': 3.5}),
        throwsFormatException);
    expect(() => PostEngagementResult.fromJson({...valid, 'liked': 'yes'}),
        throwsFormatException);
  });

  testWidgets(
      'actual product detail requests view, explicit favorite and like and reverts failure',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _Auth(false);
    addTearDown(auth.dispose);
    final engagement = _Engagement();
    await tester.pumpWidget(_app(
        auth,
        ProductDetailsPage(
            product: _product(), engagementService: engagement)));
    await tester.pumpAndSettle();
    expect(engagement.calls, ['product:p:view']);
    expect(find.text('13 views'), findsOneWidget);
    await tester.tap(find.byTooltip('Like'));
    await tester.pumpAndSettle();
    expect(find.text('4 likes'), findsOneWidget);
    await tester.tap(find.byTooltip('Favorite'));
    await tester.pumpAndSettle();
    expect(engagement.calls,
        ['product:p:view', 'product:p:like:true', 'product:p:save:true']);
    engagement.fail = true;
    await tester.tap(find.byTooltip('Like'));
    await tester.pumpAndSettle();
    expect(find.text('4 likes'), findsOneWidget);
    expect(find.text('Failed to save like'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'actual service detail records and persists view/like/favorite through server adapter',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _Auth(false);
    addTearDown(auth.dispose);
    final engagement = _Engagement();
    await tester.pumpWidget(_app(
        auth,
        ServiceDetailsPage(
            service: _service(), engagementService: engagement)));
    await tester.pumpAndSettle();
    expect(engagement.calls, ['service:s:view']);
    expect(find.text('13 views'), findsOneWidget);
    await tester.tap(find.byTooltip('Favorite'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Like'));
    await tester.pumpAndSettle();
    expect(engagement.calls,
        ['service:s:view', 'service:s:save:true', 'service:s:like:true']);
    expect(find.text('4 likes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'guest details browse without server writes and prompt sign-in on tap',
      (tester) async {
    final auth = _Auth(true);
    addTearDown(auth.dispose);
    final engagement = _Engagement();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(
        auth,
        ServiceDetailsPage(
            service: _service(), engagementService: engagement)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Like'));
    await tester.pumpAndSettle();
    expect(find.text('Please sign in first'), findsOneWidget);
    expect(engagement.calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Discover card only sends one explicit desired state while saving and reverts failed request',
      (tester) async {
    final product = _product();
    final pending = Completer<bool>();
    final sent = <bool>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: SizedBox(
      width: 175,
      height: 245,
      child: DiscoverPostCard(
        product: product,
        onTap: () {},
        onFavoriteTap: (desired) {
          sent.add(desired);
          return pending.future;
        },
        onLikeTap: (_) async => false,
      ),
    )))));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pump();
    expect(sent, [true]);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(product.isFavorite, false);
    await tester.tap(find.byIcon(Icons.thumb_up));
    await tester.pumpAndSettle();
    expect(product.isLiked, false);
    expect(tester.takeException(), isNull);
  });
}
