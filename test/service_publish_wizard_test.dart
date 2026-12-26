import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/service.dart';
import 'package:nba_markt/features/services/presentation/widgets/simple_service_form.dart';

final next = find.byKey(const ValueKey('publish-wizard-next'));
final back = find.byKey(const ValueKey('publish-wizard-back'));
Finder field(String name) => find.byKey(ValueKey('service_$name'));

Service existingService() => Service(
  id: 'existing-id', ownerId: 'owner-fixture', categoryId: 'legacy-category',
  images: const [], title: 'Repair', description: 'Repair home appliances',
  name: 'Technician', city: 'Baghdad', age: 30, experienceYears: 8,
  contact: '07000000000', hasTeam: true, hasCar: false, salary: 'حسب الاتفاق',
  locationSource: 'home1', locationLat: 33.3152, locationLng: 44.3661,
  postedAt: DateTime.utc(2026, 12, 1), likeCount: 12, viewCount: 20,
);

Future<void> mountWizard(WidgetTester tester, {
  Service? initial, required Future<bool> Function(Service) submit,
  Future<({double? lat, double? lng})> Function(String source)? resolver,
  bool arabic = false, bool dark = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(320, 660));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    locale: Locale(arabic ? 'ar' : 'en'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: dark ? ThemeData.dark() : ThemeData.light(),
    home: Builder(builder: (context) => Scaffold(
      body: Center(child: TextButton(
        child: const Text('Open wizard'),
        onPressed: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => SimpleServiceForm(
            initialService: initial, onSubmit: submit, locationResolver: resolver,
          ),
        )),
      )),
    )),
  ));
  await tester.tap(find.text('Open wizard'));
  await tester.pumpAndSettle();
}

Future<void> advance(WidgetTester tester) async {
  await tester.tap(next);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String name, String value) async {
  await tester.ensureVisible(field(name));
  await tester.pumpAndSettle();
  await tester.enterText(field(name), value);
  await tester.pump();
}

void main() {
  testWidgets('service create: optional photos, mandatory data and location, four steps; submit once',
      (tester) async {
    final calls = <Service>[];
    final result = Completer<bool>();
    await mountWizard(tester, submit: (service) {
      calls.add(service);
      return result.future;
    }, resolver: (source) async => (lat: 33.3152, lng: 44.3661));

    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(find.text('0/3'), findsOneWidget);
    await advance(tester);
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await advance(tester);
    expect(find.text('Title is required'), findsOneWidget);
    expect(calls, isEmpty);
    await enter(tester, 'title', 'Fixture repair');
    await enter(tester, 'description', 'Appliance repair');
    await enter(tester, 'name', 'Fixture name');
    await enter(tester, 'age', '35');
    await enter(tester, 'experience', '0');
    await enter(tester, 'contact', '07000000000');
    await advance(tester);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    await advance(tester);
    expect(find.text('City is required'), findsOneWidget);
    await tester.ensureVisible(field('city'));
    await tester.pumpAndSettle();
    await tester.tap(field('city'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baghdad').last);
    await tester.pumpAndSettle();
    await advance(tester);
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(calls, isEmpty);
    // Review is read-only until the user presses the final action.
    await tester.tap(next);
    await tester.pump();
    expect(calls, hasLength(1));
    expect(calls.single.images, isEmpty);
    expect(calls.single.title, 'Fixture repair');
    expect(calls.single.age, 35);
    expect(calls.single.experienceYears, 0);
    expect(calls.single.locationLat, 33.3);
    expect(calls.single.locationLng, 44.35);
    expect(calls.single.city, 'Baghdad');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await tester.tap(next, warnIfMissed: false);
    await tester.pump();
    expect(calls, hasLength(1));
    result.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Open wizard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed save preserves edit draft, back retains values, successful retry closes one route',
      (tester) async {
    var count = 0;
    final calls = <Service>[];
    await mountWizard(tester, initial: existingService(), submit: (service) async {
      calls.add(service);
      return ++count > 1;
    }, arabic: true, dark: true);
    expect(find.text('الخطوة 1 من 4'), findsOneWidget);
    await advance(tester);
    expect(find.text('الخطوة 2 من 4'), findsOneWidget);
    await enter(tester, 'title', 'Edited title');
    await advance(tester);
    expect(find.text('الخطوة 3 من 4'), findsOneWidget);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.descendant(of: field('title'), matching: find.byType(TextField)).first).controller!.text, 'Edited title');
    await advance(tester);
    await advance(tester);
    expect(find.text('الخطوة 4 من 4'), findsOneWidget);
    final editDetails = find.widgetWithText(TextButton, 'تعديل').at(1);
    await tester.ensureVisible(editDetails);
    await tester.pumpAndSettle();
    await tester.tap(editDetails);
    await tester.pumpAndSettle();
    expect(find.text('الخطوة 2 من 4'), findsOneWidget);
    expect(tester.widget<TextField>(find.descendant(of: field('title'), matching: find.byType(TextField)).first).controller!.text, 'Edited title');
    await advance(tester);
    await advance(tester);
    await advance(tester);
    expect(count, 1);
    expect(find.text('الخطوة 4 من 4'), findsOneWidget);
    expect(calls.first.id, 'existing-id');
    expect(calls.first.categoryId, 'legacy-category');
    expect(calls.first.ownerId, 'owner-fixture');
    expect(calls.first.title, 'Edited title');
    expect(calls.first.salary, 'حسب الاتفاق');
    expect(calls.first.likeCount, 12);
    expect(calls.first.viewCount, 20);
    expect(calls.first.hasTeam, isTrue);
    expect(calls.first.hasCar, isFalse);
    await advance(tester);
    expect(count, 2);
    expect(find.text('Open wizard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing location invalidates old coordinates; denied/missing location cannot submit',
      (tester) async {
    var submissions = 0;
    await mountWizard(tester, initial: existingService(),
      submit: (_) async { submissions++; return true; },
      resolver: (_) async => (lat: null, lng: null));
    await advance(tester);
    await advance(tester);
    await tester.ensureVisible(field('location'));
    await tester.pumpAndSettle();
    await tester.tap(field('location'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work').last);
    await tester.pumpAndSettle();
    expect(find.text('Location not confirmed yet'), findsOneWidget);
    // No old home location is silently reused after selecting Work.
    await advance(tester);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    expect(submissions, 0);
    expect(tester.takeException(), isNull);
  });
}
