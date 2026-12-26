import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/user.dart';
import 'package:nba_markt/core/services/coin_service.dart';
import 'package:nba_markt/core/services/enhanced_auth_service.dart';
import 'package:nba_markt/features/coins/pages/buy_coins_page.dart';
import 'package:nba_markt/features/coins/pages/coin_wallet_page.dart';
import 'package:nba_markt/features/support/presentation/pages/contact_admin_page.dart';
import 'package:provider/provider.dart';

class _GuestAuth extends ChangeNotifier implements EnhancedAuthService {
  @override
  User? get user => null;
  @override
  AppUser? get appUser => null;
  @override
  bool get isGuest => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WalletCoins extends ChangeNotifier implements CoinService {
  @override
  int get coins => 123;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Mock only native Firebase initialization. Guest support does not read or
  // write Firebase; no real project or payment service is contacted.
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });

  testWidgets('wallet purchase opens unavailable page and real support route',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _GuestAuth();
    final coins = _WalletCoins();
    addTearDown(auth.dispose);
    addTearDown(coins.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<EnhancedAuthService>.value(value: auth),
        ChangeNotifierProvider<CoinService>.value(value: coins),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoinWalletPage(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('123'), findsOneWidget);
    expect(find.text('كيف تكسب عملات؟'), findsOneWidget);
    await tester.tap(find.text('اشتر عملات'));
    await tester.pumpAndSettle();
    expect(find.byType(BuyCoinsPage), findsOneWidget);
    expect(find.text('شراء التوكينز غير متاح حالياً'), findsOneWidget);
    expect(find.text('تواصل مع الدعم الفني'), findsOneWidget);
    expect(find.text('الباقات (للاطلاع فقط)'), findsOneWidget);

    // Price and quantities remain exactly as previously configured.
    expect(find.text(r'$0.99'), findsOneWidget);
    expect(find.text(r'$4.99'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(r'$9.99'), 150);
    expect(find.text('1500 عملة'), findsOneWidget);
    await tester.tap(find.text(r'$9.99'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BuyCoinsPage), findsOneWidget);

    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('coin-purchase-support')), -150);
    await tester.tap(find.byKey(const ValueKey('coin-purchase-support')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactAdminPage), findsOneWidget);
    expect(find.text('تواصل مع الإدارة'), findsOneWidget);
    expect(find.text('سجّل دخولك أولاً لتتابع طلبك والردود داخل خانة الرسائل.'),
        findsOneWidget);

    Navigator.of(tester.element(find.byType(ContactAdminPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(BuyCoinsPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(BuyCoinsPage))).pop();
    await tester.pumpAndSettle();
    expect(find.text('123'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('English purchase status remains readable on a small screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      supportedLocales: [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: BuyCoinsPage(),
    ));
    await tester.pumpAndSettle();
    expect(
        find.text('Coin purchases are currently unavailable'), findsOneWidget);
    expect(find.text('Contact technical support'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
