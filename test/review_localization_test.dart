import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/review.dart';
import 'package:nba_markt/core/widgets/review_card.dart';
import 'package:nba_markt/core/widgets/review_form.dart';
import 'package:nba_markt/l10n/app_localizations.dart';

void main() {
  testWidgets('review form and card use the selected language', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final review = Review(id: 'test', productId: 'item', userId: 'user',
        userName: 'Fixture', rating: 5, title: 'Fixture title',
        comment: 'Fixture comment', createdAt: DateTime(2026, 12, 26),
        isVerified: true);
    Future<void> render(String language) => tester.pumpWidget(MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: Column(children: [
        ReviewCard(review: review),
        ReviewForm(productId: 'item', productName: 'Fixture',
            onSubmit: (_) {}, onCancel: () {}),
      ]))),
    ));
    await render('ar');
    await tester.pumpAndSettle();
    expect(find.text('موثّق'), findsOneWidget);
    expect(find.text('عنوان التقييم *', findRichText: true), findsOneWidget);
    expect(find.text('إرسال التقييم'), findsOneWidget);
    expect(find.text('Verified'), findsNothing);
    await render('en');
    await tester.pumpAndSettle();
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Review title *', findRichText: true), findsOneWidget);
    expect(find.text('Submit Review'), findsOneWidget);
    expect(find.text('موثّق'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
