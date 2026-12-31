import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nba_markt/core/models/user.dart';
import 'package:nba_markt/core/services/coin_service.dart';
import 'package:nba_markt/core/services/enhanced_auth_service.dart';
import 'package:nba_markt/core/services/product_service.dart';
import 'package:nba_markt/core/services/image_compression_service.dart';
import 'package:nba_markt/core/widgets/publish_wizard.dart';
import 'package:nba_markt/features/product/presentation/pages/product_upload_page.dart';
import 'package:provider/provider.dart';

class _TestUser implements User {
  @override String get uid => 'synthetic-owner';
  @override dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
class _TestAuth extends ChangeNotifier implements EnhancedAuthService {
  _TestAuth({this.guest = false, this.withLocation = true});
  final bool guest, withLocation;
  @override User? get user => guest ? null : _TestUser();
  @override bool get isGuest => guest;
  @override AppUser get appUser => AppUser(userId: 'synthetic-owner', name: 'Synthetic owner',
    authProvider: 'test', createdAt: DateTime(2026), homeAddress1Lat: withLocation ? 33.3152 : null,
    homeAddress1Lng: withLocation ? 44.3661 : null);
  @override dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
class _TestProducts extends ChangeNotifier implements ProductService {
  final waiting = Completer<bool>();
  int uploads = 0, refreshes = 0;
  Map<String, Object?>? payload;
  @override bool get isLoading => false;
  @override String? get errorMessage => null;
  @override ImagePreparationException? get imagePreparationError => null;
  @override Future<void> fetchProducts({String? category,String? searchQuery}) async { refreshes++; }
  @override Future<bool> uploadProduct({required String name, required String description, required double price,
    required String imageUrl, required List<String> images, required String category, required String sellerId,
    required String sellerName, required String sellerAvatar, String? brand, String? city, String? locationSource,
    double? locationLat, double? locationLng, List<String>? sizes, List<String>? colors, String currency='USD',
    String condition='used', Map<String,dynamic>? attributes}) {
    uploads++;
    payload = {'name': name, 'description': description, 'price': price, 'images': images,
      'imageUrl':imageUrl,'category':category,'brand':brand,'sellerId':sellerId,'city':city,'source':locationSource,
      'lat':locationLat,'lng':locationLng,'currency':currency,'condition':condition,'colors':colors,'attributes':attributes};
    return waiting.future;
  }
  @override dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
class _TestCoins extends ChangeNotifier implements CoinService {
  int rewards = 0;
  @override Future<bool> awardPostProduct(String userId, String postId) async { rewards++; return true; }
  @override dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR1cAAAAASUVORK5CYII=');
XFile _photo(String name) => XFile.fromData(Uint8List.fromList(_png), name: name, path: name, mimeType: 'image/png');

Future<void> _open(WidgetTester tester, _TestAuth auth, _TestProducts products, _TestCoins coins,
    {bool arabic = false, bool dark = false}) async {
  await tester.binding.setSurfaceSize(const Size(390,844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  addTearDown(auth.dispose); addTearDown(products.dispose); addTearDown(coins.dispose);
  await tester.pumpWidget(MultiProvider(providers:[
    ChangeNotifierProvider<EnhancedAuthService>.value(value:auth),
    ChangeNotifierProvider<ProductService>.value(value:products),
    ChangeNotifierProvider<CoinService>.value(value:coins),
  ],child: MaterialApp(locale: Locale(arabic?'ar':'en'),
    supportedLocales: const [Locale('ar'),Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: dark ? ThemeData.dark() : ThemeData.light(),
    home: Builder(builder:(context)=>Scaffold(body:Center(child:TextButton(
      onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ProductUploadPage(
        pickGallery:() async=>[_photo('a.png'),_photo('b.png'),_photo('c.png'),_photo('d.png')],
      ))),child: const Text('OPEN TEST FORM'))))),
  )));
  await tester.tap(find.text('OPEN TEST FORM')); await tester.pumpAndSettle();
}
final _next = find.byKey(const ValueKey('publish-wizard-next'));
Future<void> _pressNext(WidgetTester tester) async { await tester.tap(_next); await tester.pumpAndSettle(); }
Future<void> _input(WidgetTester tester,String label,String value) async {
  final target=find.widgetWithText(TextFormField,label);
  await tester.ensureVisible(target); await tester.enterText(target,value); await tester.pumpAndSettle();
}

void main() {
  testWidgets('product route validates photos, preserves data on edit and back, submits only after review', (tester) async {
    final auth=_TestAuth(), products=_TestProducts(), coins=_TestCoins();
    await _open(tester,auth,products,coins);
    await _pressNext(tester);
    expect(find.text('Choose 1–3 photos'),findsOneWidget);
    expect(products.uploads,0);
    await tester.tap(find.text('Gallery')); await tester.pumpAndSettle();
    expect(find.text('3/3'),findsOneWidget);
    await tester.tap(find.byTooltip('Remove photo 3')); await tester.pumpAndSettle();
    expect(find.text('2/3'),findsOneWidget);
    await _pressNext(tester);
    expect(find.text('Step 2 of 4'),findsOneWidget);
    await _pressNext(tester);
    expect(find.text('This field is required'),findsWidgets);
    await _input(tester,'Title *','Synthetic product');
    await _input(tester,'Description *','Synthetic description');
    await _pressNext(tester);
    expect(find.text('Step 3 of 4'),findsOneWidget);
    await _input(tester,'Price * (USD)','35.50');
    await _pressNext(tester);
    expect(find.text('Step 4 of 4'),findsOneWidget);
    expect(find.text('Synthetic product'),findsOneWidget);
    expect(find.text('35.5 USD'),findsOneWidget);
    expect(products.uploads,0);
    // Review edit jumps to the correct step without forgetting other data.
    final details = find.ancestor(of: find.text('Details and specifications'), matching: find.byType(PublishReviewSection));
    final edit = find.descendant(of: details, matching: find.text('Edit'));
    await tester.ensureVisible(edit); await tester.tap(edit); await tester.pumpAndSettle();
    expect(find.text('Step 2 of 4'),findsOneWidget);
    expect(find.text('Synthetic description'),findsOneWidget);
    await _input(tester,'Title *','Edited synthetic product');
    await _pressNext(tester);
    expect(find.text('35.50'),findsOneWidget);
    await _pressNext(tester);
    expect(find.text('Edited synthetic product'),findsOneWidget);
    // Android/system back should keep the draft; then return to review.
    await tester.binding.handlePopRoute(); await tester.pumpAndSettle();
    expect(find.text('Step 3 of 4'),findsOneWidget);
    await _pressNext(tester);
    expect(find.text('Step 4 of 4'),findsOneWidget);
    await tester.tap(_next); await tester.pump(); await tester.pump(const Duration(milliseconds: 100));
    expect(products.uploads,1);
    await tester.tap(_next); await tester.pump(); expect(products.uploads,1);
    expect(products.payload?['price'],35.5);
    expect(products.payload?['name'],'Edited synthetic product');
    expect((products.payload?['images'] as List).length,2);
    expect(products.payload?['source'],'home1');
    expect(products.payload?['lat'],33.3);
    expect(products.payload?['lng'],44.35);
    expect(products.payload?['sellerId'],'synthetic-owner');
    products.waiting.complete(true); await tester.pumpAndSettle();
    // Server onCreate now grants the reward; uploading must never credit a client wallet.
    expect(products.refreshes,0); expect(coins.rewards,0);
    expect(find.text('OPEN TEST FORM'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

  testWidgets('missing home coordinates blocks review without publishing', (tester) async {
    final auth=_TestAuth(withLocation:false), products=_TestProducts(), coins=_TestCoins();
    await _open(tester,auth,products,coins);
    await tester.tap(find.text('Gallery')); await tester.pumpAndSettle();
    await _pressNext(tester);
    await _input(tester,'Title *','Synthetic product');
    await _input(tester,'Description *','Synthetic description');
    await _pressNext(tester);
    await _input(tester,'Price * (USD)','35.50');
    await _pressNext(tester);
    expect(find.text('Step 3 of 4'),findsOneWidget);
    expect(find.text('Select a valid home, work or current location'),findsOneWidget);
    expect(products.uploads,0);
    expect(tester.takeException(),isNull);
  });

  testWidgets('guest cannot progress towards product upload; RTL dark view remains usable', (tester) async {
    final auth=_TestAuth(guest:true), products=_TestProducts(), coins=_TestCoins();
    await _open(tester,auth,products,coins,arabic:true,dark:true);
    expect(find.text('الخطوة 1 من 4'),findsOneWidget);
    await _pressNext(tester);
    expect(find.text('سجل الدخول أولاً لإضافة منتج'),findsOneWidget);
    expect(products.uploads,0); expect(coins.rewards,0);
    expect(tester.takeException(),isNull);
  });
}
