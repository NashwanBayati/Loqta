import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/widgets/publish_wizard.dart';

void main() {
  testWidgets('same four-step shell for product and service, step/back actions preserved', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    int step = 0;
    bool service = false;
    bool busy = false;
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final fieldKey = GlobalKey();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
      builder: (context, setState) => PublishWizardFrame(
        arabic: true, isService: service, step: step, busy: busy,
        onBack: () => setState(() => step = (step - 1).clamp(0, 3).toInt()),
        onNext: () => setState(() {
          if (step < 3) { step++; } else { busy = true; }
        }),
        body: PublishSection(title: 'بيانات الإعلان', child: Column(children: [
          TextField(key: fieldKey, controller: controller),
          TextButton(onPressed: () => setState(() => service = true), child: const Text('اختبار الخدمة')),
        ])),
      ),
    ))));
    await tester.enterText(find.byKey(fieldKey), 'إعلان تجريبي');
    final next = find.byKey(const ValueKey('publish-wizard-next'));
    final back = find.byKey(const ValueKey('publish-wizard-back'));
    await tester.tap(next); await tester.pumpAndSettle();
    expect(find.text('الخطوة 2 من 4'), findsOneWidget);
    await tester.tap(back); await tester.pumpAndSettle();
    expect(controller.text, 'إعلان تجريبي');
    await tester.tap(find.text('اختبار الخدمة')); await tester.pumpAndSettle();
    expect(find.text('خدمة'), findsOneWidget);
    for (int i=0;i<3;i++) {
      await tester.tap(next); await tester.pumpAndSettle();
    }
    expect(find.text('نشر الإعلان'), findsOneWidget);
    await tester.tap(next); await tester.pump();
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(back).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final dark in [false,true]) {
    testWidgets('narrow review in Arabic, edit action and accessible fields, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var edited = false;
      await tester.pumpWidget(MaterialApp(theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: Scaffold(body: MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
          child: PublishWizardFrame(arabic: true, isService: true, step: 3,
            onBack: () {}, onNext: () {}, body: PublishReviewSection(
              arabic: true, title: 'معلومات الخدمة', onEdit: () => edited = true,
              child: const Column(children: [
                PublishReviewRow(label: 'العنوان', value: 'تركيب وصيانة الأجهزة المنزلية في بغداد'),
                PublishReviewRow(label: 'السعر', value: 'حسب الاتفاق'),
              ]),
            )),
        ))));
      await tester.pumpAndSettle();
      expect(find.text('حسب الاتفاق'), findsOneWidget);
      await tester.tap(find.text('تعديل'));
      expect(edited, true);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('type picker routes only selected product or service', (tester) async {
    final results = <bool>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: PublishTypePicker(arabic: true,onSelect: results.add))));
    await tester.tap(find.byKey(const ValueKey('publish-type-product')));
    await tester.tap(find.byKey(const ValueKey('publish-type-service')));
    expect(results, [false,true]);
    expect(tester.takeException(), isNull);
  });
}
