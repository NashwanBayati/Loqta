import 'package:flutter/material.dart';
import '../../../core/services/coin_service.dart';

const treasureIslandAsset = 'assets/images/rewards_treasure_island.jpg';
const _orange = Color(0xFFF97316);
const _teal = Color(0xFF0C6476);

enum IslandStationStatus { incomplete, ready, claimed }

class IslandStationView {
  final String id, title, task;
  final int coins;
  final IconData icon;
  final IslandStationStatus status;
  const IslandStationView({
    required this.id, required this.title, required this.task, required this.coins,
    required this.icon, required this.status,
  });
}

/// Display-only projection of the existing ten station IDs and completion
/// states. Tapping does not award coins; callers route to the existing claim.
class TreasureIslandMap extends StatelessWidget {
  const TreasureIslandMap({super.key, required this.stations, required this.selectedId,
    required this.onSelect, required this.arabic, this.isClaiming = false});
  final List<IslandStationView> stations;
  final String? selectedId;
  final ValueChanged<IslandStationView> onSelect;
  final bool arabic, isClaiming;

  // Travel from the beach, around the actual illustrated path, to the chest.
  static const _positions = <Offset>[
    Offset(.50, .88), Offset(.32, .83), Offset(.46, .74), Offset(.66, .66),
    Offset(.50, .57), Offset(.24, .49), Offset(.44, .41), Offset(.58, .34),
    Offset(.44, .27), Offset(.59, .18),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, box) {
      final height = (box.maxWidth * 1.65).clamp(470.0, 710.0).toDouble();
      final size = box.maxWidth < 335 ? 34.0 : 41.0;
      return ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          key: const ValueKey('treasure-island-map'), height: height,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(treasureIslandAsset, fit: BoxFit.fill,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => ColoredBox(
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF17414B) : const Color(0xFFDCF4EB))),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x99142A32), Colors.transparent, Colors.transparent, Color(0x33142A32)],
              stops: [0, .20, .83, 1],
            ))),
            Positioned(top: 14, left: 14, right: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(arabic ? 'جزيرة الكنز' : 'Treasure Island',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900, color: Colors.white,
                    shadows: const [Shadow(blurRadius: 6, color: Colors.black87)],
                  )),
                Text(arabic ? 'اضغط على أي محطة لمعرفة المهمة' : 'Tap a station to see your task',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700, color: Colors.white,
                    shadows: const [Shadow(blurRadius: 6, color: Colors.black87)],
                  )),
              ])),
            // A station may be completed out of order; status comes from actual
            // data, not its position on this decorative island.
            for (var i = 0; i < stations.length && i < _positions.length; i++)
              Positioned(
                left: box.maxWidth * _positions[i].dx - size / 2,
                top: height * _positions[i].dy - size / 2,
                child: _IslandNode(
                  key: ValueKey('island-station-${stations[i].id}'),
                  station: stations[i], number: i + 1, size: size,
                  selected: selectedId == stations[i].id,
                  isClaiming: isClaiming, arabic: arabic,
                  onTap: () => onSelect(stations[i]),
                ),
              ),
            Positioned(bottom: 9, left: 10, right: 10, child: Wrap(
              alignment: WrapAlignment.center, spacing: 6, runSpacing: 4,
              children: [
                _legend(Colors.teal.shade700, arabic ? 'مستلمة' : 'Claimed', Icons.check),
                _legend(_orange, arabic ? 'جاهزة' : 'Ready', Icons.stars_rounded),
                _legend(const Color(0xFF415965), arabic ? 'غير مكتملة' : 'Incomplete', Icons.flag_outlined),
              ],
            )),
          ]),
        ),
      );
    });
  }

  Widget _legend(Color c, String label, IconData icon) => DecoratedBox(
    decoration: BoxDecoration(color: const Color(0xE61B333D), borderRadius: BorderRadius.circular(12)),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: c == _orange ? const Color(0xFFFFB871) : Colors.white),
        const SizedBox(width: 3), Text(label, style: const TextStyle(fontSize: 10, color: Colors.white)),
      ])),
  );
}

class _IslandNode extends StatelessWidget {
  const _IslandNode({super.key, required this.station, required this.number,
    required this.size, required this.selected, required this.isClaiming,
    required this.arabic, required this.onTap});
  final IslandStationView station;
  final int number;
  final double size;
  final bool selected, isClaiming, arabic;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final claimed = station.status == IslandStationStatus.claimed;
    final ready = station.status == IslandStationStatus.ready;
    final main = claimed ? const Color(0xFF12978D)
        : ready ? _orange : const Color(0xFF546E7A);
    final dark = claimed ? const Color(0xFF065D59)
        : ready ? const Color(0xFFAC460C) : const Color(0xFF233F49);
    final status = claimed ? (arabic ? 'مستلمة' : 'Claimed') :
        ready ? (arabic ? 'جاهزة للاستلام' : 'Ready to claim') :
        (arabic ? 'غير مكتملة' : 'Incomplete');
    return Semantics(button: true, selected: selected,
      label: '$number. ${station.title}، $status، ${station.coins}',
      child: Tooltip(message: '${station.title} • ${station.coins} ${arabic ? 'كوين' : 'coins'}',
        child: GestureDetector(behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedScale(scale: selected ? 1.15 : 1,
            duration: const Duration(milliseconds: 200),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(width: size, height: size, decoration: BoxDecoration(
                shape: BoxShape.circle, border: Border.all(
                  color: selected ? const Color(0xFFFFE6A1) : Colors.white70,
                  width: selected ? 3 : 1.5),
                gradient: RadialGradient(center: const Alignment(-.35, -.55),
                  radius: 1.0, colors: [Color.lerp(main, Colors.white, .34)!, main, dark]),
                boxShadow: [BoxShadow(color: dark, offset: const Offset(0, 4), blurRadius: 1),
                  BoxShadow(color: Colors.black.withValues(alpha: .42), blurRadius: 8, offset: const Offset(0, 5)),
                  if (selected) BoxShadow(color: _orange.withValues(alpha: .7), blurRadius: 15, spreadRadius: 3)],
              ), child: Center(child: isClaiming && selected
                  ? SizedBox(width: size * .45, height: size * .45, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(claimed ? Icons.check_rounded : station.icon, color: Colors.white, size: size * .53))),
              Positioned(top: -6, right: -5, child: Container(
                constraints: const BoxConstraints(minWidth: 18), padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFF15343D), borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: Colors.white70)),
                child: Text('$number', textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w800)))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Seven-day plan is already implemented in CoinService. No new amounts,
/// repeat cycle, automatic claims or new wallet writes are introduced here.
class WeeklyIslandChallenge extends StatelessWidget {
  const WeeklyIslandChallenge({super.key, required this.plan, required this.elapsed,
    required this.target, required this.isClaiming, required this.arabic,
    required this.onClaim, this.canClaim = true});
  final WeeklyStayPlanState plan;
  final Duration elapsed, target;
  final bool isClaiming, arabic, canClaim;
  final VoidCallback onClaim;
  String tr(String a, String e) => arabic ? a : e;
  String _duration(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final surface = dark ? const Color(0xFF173944) : const Color(0xFFE7F4F5);
    final foreground = dark ? const Color(0xFFDCF5F7) : const Color(0xFF124D59);
    final total = target.inSeconds.clamp(1, 3600).toInt();
    final seconds = elapsed.inSeconds.clamp(0, total).toInt();
    final completed = plan.completedDays.clamp(0, 7).toInt();
    final ready = canClaim && seconds >= total && !plan.claimedToday && !plan.isCompleted && !isClaiming;
    return Container(key: const ValueKey('weekly-island-challenge'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(18),
        border: Border.all(color: foreground.withValues(alpha: .16))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.calendar_month_rounded, color: foreground, size: 23),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('تحدّي ٧ أيام', '7-day challenge'),
            style: theme.textTheme.titleMedium?.copyWith(color: foreground, fontWeight: FontWeight.w900))),
          Text('+ ${CoinRewards.weeklyStayDaily}', textDirection: TextDirection.ltr,
            style: theme.textTheme.titleMedium?.copyWith(color: dark ? const Color(0xFFFFBA78) : const Color(0xFFB24A07), fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 4),
        Text(tr('٥ دقائق داخل اربح في كل يوم • مكافأة الإكمال ${CoinRewards.weeklyStayFinalBonus} كوين',
          '5 minutes in Rewards each day • Completion bonus ${CoinRewards.weeklyStayFinalBonus} coins'),
          style: theme.textTheme.bodySmall?.copyWith(color: foreground)),
        const SizedBox(height: 7),
        Row(children: [
          for (int i = 0; i < 7; i++)
            Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(children: [
                Container(height: 32, decoration: BoxDecoration(
                  color: i < completed ? _teal : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: i == completed && !plan.claimedToday ? _orange : foreground.withValues(alpha: .15),
                    width: i == completed && !plan.claimedToday ? 2 : 1)),
                  child: Center(child: i < completed
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                    : Text('${i + 1}', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)))),
                const SizedBox(height: 3),
              ]))),
        ]),
        Text(tr('أكملت $completed من ٧ أيام', 'Completed $completed of 7 days'),
          style: theme.textTheme.bodySmall?.copyWith(color: foreground, fontWeight: FontWeight.w700)),
        if (!plan.isCompleted && !plan.claimedToday) ...[
          const SizedBox(height: 7),
          Row(children: [
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(value: seconds / total, minHeight: 8,
                color: _teal, backgroundColor: foreground.withValues(alpha: .16)))),
            const SizedBox(width: 10),
            Text('${_duration(seconds)} / ${_duration(total)}', textDirection: TextDirection.ltr,
              style: theme.textTheme.labelSmall?.copyWith(color: foreground, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton(
            key: const ValueKey('weekly-island-claim'),
            onPressed: ready ? onClaim : null,
            style: FilledButton.styleFrom(backgroundColor: _orange, foregroundColor: const Color(0xFF23170D)),
            child: Text(isClaiming ? tr('جاري الاستلام…','Claiming…') : ready
              ? tr('استلم ${CoinRewards.weeklyStayDaily} كوين','Claim ${CoinRewards.weeklyStayDaily} coins')
              : tr('أكمل وقت التحدي اليوم','Complete today’s challenge')))),
        ] else
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(plan.isCompleted
            ? tr('أكملت الخطة! مبروك','You completed the plan!')
            : tr('استلمت مكافأة اليوم • ارجع غداً','Reward claimed today • come back tomorrow'),
            style: theme.textTheme.bodySmall?.copyWith(color: foreground, fontWeight: FontWeight.w800))),
      ]),
    );
  }
}
