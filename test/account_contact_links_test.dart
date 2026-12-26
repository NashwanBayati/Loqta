import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/account/presentation/widgets/account_contact_links.dart';

void main() {
  testWidgets(
      'official social and email icons open only the owner-supplied links',
      (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AccountContactLinks(launch: (uri) async {
        opened.add(uri);
        return true;
      })),
    ));
    for (final key in [
      'account-facebook',
      'account-instagram',
      'account-email'
    ]) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    expect(opened.map((uri) => uri.toString()).toList(), [
      'https://www.facebook.com/LOQTA.iq',
      'https://www.instagram.com/loqta_app',
      'mailto:viterp.iq@outlook.com',
    ]);
  });

  testWidgets('unavailable browser or email app displays a helpful message',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AccountContactLinks(launch: (_) async => false)),
    ));
    await tester.tap(find.byKey(const ValueKey('account-email')));
    await tester.pumpAndSettle();
    expect(find.text('Unable to open the link. Please try again.'),
        findsOneWidget);
  });
}
