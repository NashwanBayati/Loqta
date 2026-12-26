import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/l10n/app_localizations.dart';
import 'package:nba_markt/core/widgets/custom_app_bar.dart';

void main() {
  testWidgets('LOQTA app bar resolves Arabic and English direction and labels',
      (tester) async {
    Future<void> pump(Locale locale) => tester.pumpWidget(MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(builder: (context) => Scaffold(
        appBar: CustomAppBar(title: AppLocalizations.of(context)!.discover),
        body: const SizedBox(key: ValueKey('screen')),
      )),
    ));
    await pump(const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.text('اكتشف'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byKey(const ValueKey('screen')))),
        TextDirection.rtl);
    await pump(const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byKey(const ValueKey('screen')))),
        TextDirection.ltr);
  });
}
