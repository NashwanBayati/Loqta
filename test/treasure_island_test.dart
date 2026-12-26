import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/services/coin_service.dart';
import 'package:nba_markt/features/coins/widgets/treasure_island_widgets.dart';

const _plan = WeeklyStayPlanState(completedDays: 2, claimedToday: false, completionBonusAwarded: false);
const _claimedPlan = WeeklyStayPlanState(completedDays: 3, claimedToday: true, completionBonusAwarded: false);
const _completedPlan = WeeklyStayPlanState(completedDays: 7, claimedToday: true, completionBonusAwarded: true);

Widget frame(Widget body, {bool dark = false, double scale = 1}) =>
  MaterialApp(theme: dark ? ThemeData.dark() : ThemeData.light(),
    home: Scaffold(body: MediaQuery(data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Directionality(textDirection: TextDirection.rtl, child: SingleChildScrollView(child: body)))));

void main() {
  testWidgets('all ten illustrated island stations remain individually selectable, including out-of-order ready', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final stations = List.generate(10, (i) => IslandStationView(
      id: 's$i', title: 'المحطة $i', task: 'مهمة $i', coins: i == 9 ? 500 : 20,
      icon: Icons.flag, status: i < 3 ? IslandStationStatus.claimed :
        i == 6 ? IslandStationStatus.ready : IslandStationStatus.incomplete,
    ));
    final tapped = <String>[];
    await tester.pumpWidget(frame(TreasureIslandMap(stations: stations,
      selectedId: 's6', onSelect: (s) => tapped.add(s.id), arabic: true)));
    await tester.pumpAndSettle();
    expect(find.text('جزيرة الكنز'), findsOneWidget);
    for (final s in stations) {
      expect(find.byKey(ValueKey('island-station-${s.id}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('island-station-s6')));
    await tester.pumpAndSettle();
    expect(tapped, ['s6']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekly challenge blocks incomplete time and unavailable user, allows one explicit claim', (tester) async {
    int calls = 0;
    Widget subject(Duration elapsed, {bool enabled = true, bool busy = false, WeeklyStayPlanState plan = _plan}) =>
      frame(WeeklyIslandChallenge(plan: plan, elapsed: elapsed, target: const Duration(minutes: 5),
        isClaiming: busy, canClaim: enabled, arabic: true, onClaim: () => calls++));
    final key = find.byKey(const ValueKey('weekly-island-claim'));
    await tester.pumpWidget(subject(const Duration(minutes: 2, seconds: 35)));
    expect(find.text('2:35 / 5:00'), findsOneWidget);
    expect(tester.widget<FilledButton>(key).onPressed, isNull);
    await tester.pumpWidget(subject(const Duration(minutes: 5), enabled: false));
    expect(tester.widget<FilledButton>(key).onPressed, isNull);
    await tester.pumpWidget(subject(const Duration(minutes: 5), busy: true));
    expect(tester.widget<FilledButton>(key).onPressed, isNull);
    await tester.pumpWidget(subject(const Duration(minutes: 5)));
    await tester.tap(key);
    expect(calls, 1);
    expect(find.text('استلم ${CoinRewards.weeklyStayDaily} كوين'), findsOneWidget);
    await tester.pumpWidget(subject(const Duration(minutes: 5), plan: _claimedPlan));
    expect(key, findsNothing);
    expect(find.textContaining('استلمت مكافأة اليوم'), findsOneWidget);
    await tester.pumpWidget(subject(const Duration(minutes: 5), plan: _completedPlan));
    expect(key, findsNothing);
    expect(find.textContaining('أكملت الخطة'), findsOneWidget);
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow dark rewards and large text do not overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(frame(WeeklyIslandChallenge(plan: _plan,
      elapsed: const Duration(seconds: 45), target: const Duration(minutes: 5),
      isClaiming: false, arabic: true, onClaim: () {}), dark: true, scale: 1.5));
    await tester.pumpAndSettle();
    expect(find.textContaining('تحدّي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
