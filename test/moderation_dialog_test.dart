import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/widgets/moderation_dialog.dart';

void main() {
  testWidgets(
    'a report requires a reason and explicit submission; cancellation leaves no draft',
    (tester) async {
      ModerationReportDraft? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () async {
                  result = await showModerationReportDialog(c);
                },
                child: const Text('Open report'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open report'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Submit report'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Fraud'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Submit report'));
      await tester.pumpAndSettle();
      expect(result?.reason, 'fraud');
      expect(result?.note, isNull);
      result = null;
      await tester.tap(find.text('Open report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    },
  );
  testWidgets('block requires explicit confirmation', (tester) async {
    bool? accepted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                accepted = await confirmMarketplaceBlock(c, active: true);
              },
              child: const Text('Open block'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open block'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(accepted, false);
    await tester.tap(find.text('Open block'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Block'));
    await tester.pumpAndSettle();
    expect(accepted, true);
  });
}
