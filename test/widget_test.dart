import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/widgets/custom_button.dart';

void main() {
  testWidgets('CustomButton responds to an explicit press', (tester) async {
    var presses = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CustomButton(text:'اختبار', onPressed: () { presses++; }))));
    expect(find.text('اختبار'), findsOneWidget);
    await tester.tap(find.text('اختبار'));
    expect(presses, 1);
  });
}
