import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/features/moderation/data/moderation_service.dart';
import 'package:nba_markt/features/moderation/presentation/moderation_actions.dart';
import 'package:nba_markt/features/moderation/presentation/moderation_queue_panel.dart';

void main() {
  testWidgets('report dialog submits reason and optional note once', (tester) async {
    ReportReason? reason;
    String? details;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () => showDialog<bool>(context: context,
        builder: (_) => ReportDialog(target: ReportTarget.product,
          submit: (r, d) async { reason = r; details = d; })),
        child: const Text('Open report')),
    ))));
    await tester.tap(find.text('Open report'));
    await tester.pumpAndSettle();
    expect(find.text('Only moderators can see your report.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('report-details')), 'Synthetic report');
    await tester.tap(find.byKey(const ValueKey('submit-report')));
    await tester.pumpAndSettle();
    expect(reason, ReportReason.scam);
    expect(details, 'Synthetic report');
    expect(find.byType(ReportDialog), findsNothing);
  });
  testWidgets('queue opens target and applies only explicit review', (tester) async {
    final report = ModerationReport(id: 'r1', reporterUid: 'a', targetType: ReportTarget.service,
      targetId: 'target', reason: ReportReason.harassment, details: 'details',
      createdAt: DateTime.utc(2026,1,1));
    String? opened, review;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ModerationQueuePanel(
      watch: ({required pending}) => Stream.value(pending ? [report] : []),
      review: (id, outcome) async { review = '$id:$outcome'; },
      onOpenTarget: (type, id) { opened = '${type.name}:$id'; },
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Pending'), findsOneWidget);
    await tester.tap(find.text('View target'));
    expect(opened, 'service:target');
    await tester.tap(find.text('Mark resolved'));
    await tester.pumpAndSettle();
    expect(review,'r1:resolved');
    await tester.tap(find.text('Reviewed'));
    await tester.pumpAndSettle();
    expect(find.text('No reports.'), findsOneWidget);
  });
}
