import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nba_markt/core/providers/language_provider.dart';
import 'package:nba_markt/core/widgets/language_switcher.dart';
import 'package:nba_markt/features/account/presentation/widgets/account_settings_action_tile.dart';
import 'package:nba_markt/l10n/app_localizations.dart';

void main() {
  testWidgets(
      'settings entries switch Arabic and English while the sheet stays open',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'language_code': 'ar', 'country_code': 'IQ'});
    final provider = LanguageProvider();
    addTearDown(provider.dispose);
    final taps = <AccountSettingsAction>[];
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: provider,
      child: Consumer<LanguageProvider>(
        builder: (_, language, __) => MaterialApp(
          locale: language.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData.dark(),
          home: Scaffold(
              body: Builder(
                  builder: (context) => TextButton(
                        onPressed: () => showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (context) => SingleChildScrollView(
                              child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(AppLocalizations.of(context)!.settings),
                              const LanguageSwitcher(),
                              for (final action in AccountSettingsAction.values)
                                AccountSettingsActionTile(
                                  action: action,
                                  deleteAfterText: action ==
                                          AccountSettingsAction.cancelDeletion
                                      ? '2027-01-25 12:00'
                                      : null,
                                  onTap: () => taps.add(action),
                                ),
                            ],
                          )),
                        ),
                        child: const Text('OPEN'),
                      ))),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    expect(find.text('المواقع المحفوظة'), findsOneWidget);
    expect(find.text('لوحة الأدمن'), findsOneWidget);
    expect(find.text('حذف الحساب'), findsOneWidget);
    expect(find.text('إلغاء حذف الحساب'), findsOneWidget);
    await tester.tap(find.byType(LanguageSwitcher));
    await tester.pumpAndSettle();
    for (final text in [
      'Settings',
      'Saved locations',
      'Manage your home and work locations',
      'Admin dashboard',
      'Weekly statistics and account and listing management',
      'Delete account',
      'Your account, products and services will be permanently deleted after 30 days',
      'Cancel account deletion',
      'Permanent deletion is scheduled for: 2027-01-25 12:00',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('المواقع المحفوظة'), findsNothing);
    expect(find.text('لوحة الأدمن'), findsNothing);
    expect(find.text('حذف الحساب'), findsNothing);
    await tester.tap(find.text('Saved locations'));
    expect(taps, [AccountSettingsAction.savedLocations]);
    await tester.tap(find.byType(LanguageSwitcher));
    await tester.pumpAndSettle();
    expect(find.text('المواقع المحفوظة'), findsOneWidget);
    expect(find.text('لوحة الأدمن'), findsOneWidget);
    expect(find.text('حذف الحساب'), findsOneWidget);
    expect(find.text('Saved locations'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
