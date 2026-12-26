import 'dart:async';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../services/editorial_picks_service.dart';

/// Place inside a SliverToBoxAdapter. Pass only already-filtered, real listings
/// and reuse the normal discovery card builder (navigation/likes/favorites).
class EditorialPicksSection extends StatefulWidget {
  final List<Object> items;
  final Widget Function(BuildContext, Object) itemBuilder;
  final Stream<List<EditorialPick>>? picks;
  final DateTime Function()? clock;
  final Stream<EditorialSourceStatus> Function(EditorialPick)? sourceStatus;

  const EditorialPicksSection({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.picks,
    this.clock,
    this.sourceStatus,
  });

  @override
  State<EditorialPicksSection> createState() => _EditorialPicksSectionState();
}
class _EditorialPicksSectionState extends State<EditorialPicksSection> {
  late Stream<List<EditorialPick>> _stream;
  late final _service = EditorialPicksService();
  final _sourceSubscriptions = <String, StreamSubscription<EditorialSourceStatus>>{};
  final _sources = <String, EditorialSourceStatus>{};
  List<EditorialPick> _picks = [];
  late Timer _timer;
  StreamSubscription<List<EditorialPick>>? _sub;
  String _visibleKeys = '';
  DateTime get _now => widget.clock?.call() ?? DateTime.now();
  List<Object> get _selected => EditorialPick.select(
      _picks.where((pick) => _sources[pick.key]?.visibleAt(_now) == true),
      widget.items, _now);
  String get _keys => _selected.map(EditorialPick.itemKey).join('|');

  @override
  void initState() {
    super.initState();
    _listen();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_keys != _visibleKeys && mounted) {
        setState(() => _visibleKeys = _keys);
        _syncSources();
      }
    });
  }
  void _listen() {
    _stream = widget.picks ?? _service.watchPicks();
    _sub = _stream.listen((picks) {
      if (!mounted) return;
      setState(() {
        _picks = picks;
        _visibleKeys = _keys;
      });
      _syncSources();
    }, onError: (Object _) {
      if (!mounted) return;
      setState(() { _picks = []; _visibleKeys = ''; });
      _syncSources();
    });
  }
  void _syncSources() {
    final itemKeys = widget.items.map(EditorialPick.itemKey).toSet();
    final wanted = {
      for (final pick in _picks)
        if (itemKeys.contains(pick.key) && pick.expiresAt.isAfter(_now))
          pick.key: pick,
    };
    for (final key in _sourceSubscriptions.keys.toList()) {
      if (!wanted.containsKey(key)) {
        _sourceSubscriptions.remove(key)?.cancel();
        _sources.remove(key);
      }
    }
    for (final entry in wanted.entries) {
      final key = entry.key;
      if (_sourceSubscriptions.containsKey(key)) continue;
      final stream = widget.sourceStatus?.call(entry.value) ??
          _service.watchSource(entry.value);
      _sourceSubscriptions[key] = stream.listen((status) {
        if (!mounted || !_sourceSubscriptions.containsKey(key)) return;
        setState(() {
          _sources[key] = status;
          _visibleKeys = _keys;
        });
      }, onError: (Object _) {
        if (!mounted || !_sourceSubscriptions.containsKey(key)) return;
        setState(() {
          _sources.remove(key);
          _visibleKeys = _keys;
        });
      });
    }
  }

  void _clearSources() {
    for (final subscription in _sourceSubscriptions.values) {
      subscription.cancel();
    }
    _sourceSubscriptions.clear();
    _sources.clear();
  }

  @override
  void didUpdateWidget(covariant EditorialPicksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceStatus != widget.sourceStatus) _clearSources();
    if (oldWidget.picks != widget.picks) {
      _sub?.cancel();
      _picks = [];
      _clearSources();
      _listen();
    }
    _syncSources();
    _visibleKeys = _keys;
  }
  @override
  void dispose() {
    _timer.cancel();
    _sub?.cancel();
    _clearSources();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _selected;
    if (items.isEmpty) return const SizedBox.shrink();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: ar ? 'منشورات تستحق المشاهدة' : 'Posts worth seeing',
      child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(
              ar ? 'منشورات تستحق المشاهدة' : 'Posts worth seeing',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            )),
          ]),
          const SizedBox(height: 4),
          Text(ar ? 'اختيارات فريق لگطة، وليست إعلانات مدفوعة'
              : 'Picked by the LOQTA team, not paid promotions',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          LayoutBuilder(builder: (context, constraints) {
            // A single selection spans the whole row. Larger collections
            // scroll horizontally using compact image-and-text cards.
            final width = items.length == 1
                ? constraints.maxWidth
                : math.min(constraints.maxWidth, 306.0);
            final cardHeight = 142.0 +
                100 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2).toDouble();
            return SizedBox(
              key: const ValueKey('editorial-compact-list'),
              height: cardHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) => SizedBox(
                  width: width,
                  child: KeyedSubtree(
                    key: ValueKey('editorial_${EditorialPick.itemKey(items[index])}'),
                    child: widget.itemBuilder(context, items[index]),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    ));
  }
}
