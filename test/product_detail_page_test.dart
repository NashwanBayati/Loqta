import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';
import 'package:nba_markt/core/services/listing_links.dart';
import 'package:nba_markt/core/models/user.dart';
import 'package:nba_markt/core/services/enhanced_auth_service.dart';
import 'package:nba_markt/features/product/presentation/pages/product_details_page.dart';
import 'package:provider/provider.dart';

// A read-only guest double: the real details entry point can render the listing
// without initializing Firebase or accessing a production record.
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

void main() {
  testWidgets('actual guest details page keeps data, no-photo fallback, and existing share sheet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _GuestAuth();
    addTearDown(auth.dispose);
    final product = Product(id:'sample', name:'منتج للتجربة', description:'وصف المنتج', price:35000,
      imageUrl:'', images:const [], category:'cars', brand:'Sony', city:'Baghdad', sizes:const [],
      colors:const [], rating:0, reviewCount:0, isInStock:true, isFavorite:false, tags:const [],
      sellerId:'sample-seller', sellerName:'بائع تجريبي', currency:'IQD', condition:'used',
      attributes:const {'listingMode':'sell','deliveryMode':'delivery_available','deliveryPriceByAgreement':true,
        'km':'12345','compatibleCars':'sample model'}, viewCount:12, likeCount:3);
    await tester.pumpWidget(ChangeNotifierProvider<EnhancedAuthService>.value(value: auth,
      child: MaterialApp(locale: const Locale('ar'), supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ProductDetailsPage(product: product))));
    await tester.pumpAndSettle();
    expect(find.text('منتج للتجربة'), findsOneWidget);
    expect(find.text('35,000 د.ع'), findsOneWidget);
    expect(find.text('لا توجد صور'), findsOneWidget);
    expect(find.text('بائع تجريبي'), findsOneWidget);
    expect(find.text('مراسلة البائع'), findsOneWidget);
    expect(find.byTooltip('المفضلة'), findsOneWidget);
    expect(find.byTooltip('إعجاب'), findsOneWidget);
    expect(find.text('ترويج مدفوع (30 عملة)'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('product-detail-share')));
    await tester.pumpAndSettle();
    if (publicListingLinksEnabled) {
      expect(find.text('نسخ الرابط'), findsOneWidget);
      expect(find.text('مشاركة على WhatsApp'), findsOneWidget);
      expect(find.text('مشاركة على Facebook'), findsOneWidget);
      // Close only; never invoke OS clipboard or external callbacks.
      Navigator.of(tester.element(find.text('نسخ الرابط'))).pop();
    } else {
      expect(find.text('نسخ تفاصيل الإعلان'), findsOneWidget);
      expect(find.text('مشاركة على WhatsApp'), findsNothing);
      expect(find.textContaining('قيد التجهيز'), findsOneWidget);
      Navigator.of(tester.element(find.text('نسخ تفاصيل الإعلان'))).pop();
    }
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('product-detail-scroll')), const Offset(0,-700));
    await tester.pumpAndSettle();
    expect(find.text('معلومات المنتج'), findsOneWidget);
    expect(find.text('12345'), findsOneWidget);
    expect(find.text('sample model'), findsOneWidget);
    expect(find.text('بعد الاتفاق'), findsOneWidget);
    expect(find.text('مراسلة البائع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
