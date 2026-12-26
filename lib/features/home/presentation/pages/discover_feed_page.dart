import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/models/discovery_filter.dart';
import '../../../../core/services/discovery_repository.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';
import '../../../search/presentation/pages/filters_page.dart';
import '../widgets/discover_listing_tile.dart';

/// The default feed obtains its member identity from the existing auth provider.
/// Tests can inject a guest or member session and a fictional source (no Firebase).
class DiscoverySession {
  const DiscoverySession({this.memberId});
  final String? memberId;
}

class DiscoverFeedPage extends StatefulWidget {
  const DiscoverFeedPage({
    super.key,
    this.source,
    this.session,
    this.refreshSignal,
    this.searchOnly = false,
    this.initialQuery = '',
    this.onOpenListing,
  });
  final DiscoverySource? source;
  final DiscoverySession? session;
  final ValueListenable<int>? refreshSignal;
  final bool searchOnly;
  final String initialQuery;
  final Future<void> Function(DiscoveryListing)? onOpenListing;
  @override
  State<DiscoverFeedPage> createState() => _DiscoverFeedPageState();
}

class _DiscoverFeedPageState extends State<DiscoverFeedPage> {
  late final DiscoverySource _source;
  late final TextEditingController _search;
  final _resultsAnchor = GlobalKey();
  late DiscoveryFilter _filter;
  DiscoveryCursor _cursor = const DiscoveryCursor();
  List<DiscoveryListing> _rows = [];
  final Set<String> _saving = {};
  String? _memberId;
  bool _sessionKnown = false, _loading = true, _pageFailed = false;
  int _generation = 0;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String tr(String ar, String en) => _ar ? ar : en;
  Color _teal(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF7DD3DF)
      : const Color(0xFF0C6476);
  Color _surface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF1A2A30)
      : Colors.white;

  @override
  void initState() {
    super.initState();
    _source = widget.source ?? FirebaseDiscoverySource();
    _search = TextEditingController(text: widget.initialQuery);
    _filter = DiscoveryFilter(query: widget.initialQuery);
    widget.refreshSignal?.addListener(_refreshSignal);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String? member;
    if (widget.session != null) {
      member = widget.session!.memberId;
    } else {
      final auth = context.watch<EnhancedAuthService>();
      member = auth.isGuest ? null : auth.user?.uid;
    }
    if (!_sessionKnown || _memberId != member) {
      _sessionKnown = true;
      _memberId = member;
      _saving.clear();
      // Reset old account's saved state immediately, then fetch only the first
      // bounded page. The auth provider—not a caller-provided uid—gates writes.
      _rows = [];
      _cursor = const DiscoveryCursor();
      _loading = true;
      _generation += 1;
      final generation = _generation;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation) unawaited(_reset());
      });
    }
  }

  @override
  void didUpdateWidget(covariant DiscoverFeedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal) {
      oldWidget.refreshSignal?.removeListener(_refreshSignal);
      widget.refreshSignal?.addListener(_refreshSignal);
    }
    if (widget.session != oldWidget.session &&
        widget.session != null &&
        widget.session!.memberId != _memberId) {
      _memberId = widget.session!.memberId;
      _saving.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_reset());
      });
    }
  }

  void _refreshSignal() {
    if (mounted) unawaited(_reset());
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_refreshSignal);
    _search.dispose();
    _generation += 1;
    super.dispose();
  }

  Future<void> _reset({DiscoveryFilter? filters}) async {
    if (!mounted) return;
    final generation = ++_generation;
    setState(() {
      if (filters != null) _filter = filters;
      _rows = [];
      _cursor = const DiscoveryCursor();
      _pageFailed = false;
      _loading = true;
    });
    await _load(generation, initial: true);
  }

  Future<void> _load(int generation, {bool initial = false}) async {
    if (!mounted || generation != _generation || (!_cursor.hasMore && !initial))
      return;
    if (!initial) {
      if (_loading) return;
      setState(() {
        _loading = true;
        _pageFailed = false;
      });
    }
    try {
      final batch = await _source.page(_filter, _cursor, memberId: _memberId);
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = mergeDiscoveryListings(_rows, batch.records);
        _cursor = batch.next;
        _pageFailed = false;
      });
    } catch (_) {
      if (mounted && generation == _generation)
        setState(() => _pageFailed = true);
    } finally {
      if (mounted && generation == _generation)
        setState(() => _loading = false);
    }
  }

  void _onQuery(String query) {
    // Loaded-page matching needs no automatic read when typing. Search submit
    // explicitly requests one more bounded page of the SAME catalog filters.
    setState(() => _filter = _filter.withQuery(query));
  }

  Future<void> _searchNextPage() async {
    if (_filter.query.trim().isEmpty || _loading || !_cursor.hasMore) return;
    await _load(_generation);
  }

  Future<void> _filters() async {
    final result = await Navigator.push<DiscoveryFilter>(
      context,
      MaterialPageRoute(builder: (_) => FiltersPage(initial: _filter)),
    );
    if (mounted && result != null) await _reset(filters: result);
  }

  Future<void> _pickCity() async {
    final city = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .67,
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  tr('اختر المحافظة', 'Choose governorate'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              ListTile(
                title: Text(tr('كل العراق', 'All Iraq')),
                trailing: _filter.governorate.isEmpty
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, ''),
              ),
              for (final g in IraqGovernorates.all)
                ListTile(
                  title: Text(_ar ? g.nameArabic : g.nameEnglish),
                  trailing: _filter.governorate == g.nameEnglish
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(context, g.nameEnglish),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && city != null && city != _filter.governorate)
      await _reset(filters: _filter.withGovernorate(city));
  }

  Future<void> _requireLogin() async {
    final signIn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('سجّل الدخول أولاً', 'Sign in first')),
        content: Text(
          tr(
            'الحفظ والرسائل والإشعارات متاحة لأعضاء لقطة. يمكنك متابعة التصفح كضيف.',
            'Saved items, messages and notifications are available to Loqta members. You can keep browsing as a guest.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('ليس الآن', 'Not now')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('تسجيل الدخول', 'Sign in')),
          ),
        ],
      ),
    );
    if (mounted && signIn == true) await Navigator.pushNamed(context, '/auth');
  }

  Future<void> _save(DiscoveryListing listing) async {
    final member = _memberId;
    if (member == null) {
      await _requireLogin();
      return;
    }
    if (_saving.contains(listing.key)) return;
    final active = !listing.saved;
    setState(() => _saving.add(listing.key));
    try {
      await _source.setSaved(listing, active, memberId: member);
      if (!mounted || member != _memberId) return;
      setState(
        () => _rows = _rows
            .map(
              (row) =>
                  row.key == listing.key ? row.withSaved(active, member) : row,
            )
            .toList(),
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              active
                  ? tr('تم حفظ الإعلان', 'Listing saved')
                  : tr('أزيل من المحفوظات', 'Removed from saved'),
            ),
          ),
        );
    } catch (_) {
      if (mounted && member == _memberId)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'تعذر تغيير الحفظ. حاول مجدداً.',
                'Could not update saved items. Try again.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted && member == _memberId)
        setState(() => _saving.remove(listing.key));
    }
  }

  Future<void> _open(DiscoveryListing listing) async {
    final member = _memberId;
    if (member != null)
      unawaited(
        _source.recordView(listing, memberId: member).catchError((Object _) {}),
      );
    final callback = widget.onOpenListing;
    if (callback != null) {
      await callback(listing);
    } else if (listing.product != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProductDetailsPage(product: listing.product!),
        ),
      );
    } else if (listing.service != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ServiceDetailsPage(service: listing.service!),
        ),
      );
    }
    if (!mounted || member != _memberId) return;
    final generation = _generation;
    try {
      final updated = await _source.getListing(listing, memberId: member);
      if (!mounted || generation != _generation || member != _memberId) return;
      setState(
        () => _rows = updated == null
            ? _rows.where((row) => row.key != listing.key).toList()
            : mergeDiscoveryListings(_rows, [updated]),
      );
    } catch (_) {
      /* Existing listing remains visible; manual refresh is available. */
    }
  }

  Future<void> _notifications() async {
    final member = _memberId;
    if (member == null) {
      await _requireLogin();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _NotificationSheet(
        source: _source,
        memberId: member,
        verifyLiveSession: widget.session == null,
      ),
    );
  }

  void _scrollToResults() {
    final target = _resultsAnchor.currentContext;
    if (target != null)
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 220),
        ),
      );
  }

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.searchOnly)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('لُقطة', 'Loqta'),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: const Color(0xFFF97316),
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    Text(
                      tr(
                        'سوقك المحلي، أقرب إليك',
                        'Your local marketplace, closer to you',
                      ),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              _headerIcon(
                context,
                Icons.location_on_outlined,
                tr('اختيار المحافظة', 'Choose governorate'),
                _pickCity,
              ),
              const SizedBox(width: 8),
              _headerIcon(
                context,
                Icons.notifications_none,
                tr('الإشعارات', 'Notifications'),
                _notifications,
              ),
            ],
          ),
        if (!widget.searchOnly) const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: _surface(context),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('discover-search'),
                  controller: _search,
                  onChanged: _onQuery,
                  onSubmitted: (_) => unawaited(_searchNextPage()),
                  maxLength: 120,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: tr(
                      'ابحث عن منتج أو خدمة',
                      'Search a product or service',
                    ),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: tr('مسح البحث', 'Clear search'),
                            onPressed: () {
                              _search.clear();
                              _onQuery('');
                            },
                            icon: const Icon(Icons.close),
                          ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 5),
                child: IconButton(
                  key: const ValueKey('discover-filter'),
                  tooltip: tr('التصفية', 'Filters'),
                  style: IconButton.styleFrom(
                    backgroundColor: _teal(context).withValues(alpha: .12),
                    foregroundColor: _teal(context),
                  ),
                  onPressed: _filters,
                  icon: const Icon(Icons.tune),
                ),
              ),
            ],
          ),
        ),
        if (_filter.query.trim().isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  tr(
                    'البحث النصّي ضمن الإعلانات المحمّلة، وليس بحثاً كاملاً في السوق.',
                    'Text search matches loaded listings, not the entire marketplace.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (_cursor.hasMore)
                TextButton.icon(
                  key: const ValueKey('discover-direct-search'),
                  onPressed: _loading ? null : _searchNextPage,
                  icon: _loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: Text(
                    tr('تابع البحث في الصفحة التالية', 'Search next page'),
                  ),
                ),
            ],
          ),
        Row(
          children: [
            Icon(Icons.location_on_outlined, color: _teal(context), size: 21),
            const SizedBox(width: 5),
            Text(
              tr('الموقع:', 'Location:'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                _filter.governorate.isEmpty
                    ? tr('كل العراق', 'All Iraq')
                    : publicGovernorateLabel(_filter.governorate, _ar),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: _teal(context),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              key: const ValueKey('discover-city'),
              onPressed: _pickCity,
              child: Text(
                tr('تغيير', 'Change'),
                style: TextStyle(color: _teal(context)),
              ),
            ),
          ],
        ),
        Row(
          children: [
            for (final kind in DiscoveryKind.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: _kindButton(context, kind),
                ),
              ),
          ],
        ),
        if (_filter.category.isNotEmpty ||
            _filter.currency.isNotEmpty ||
            _filter.minPrice != null ||
            _filter.maxPrice != null)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (_filter.category.isNotEmpty)
                Chip(label: Text(categoryLabel(_filter.category, _ar))),
              if (_filter.currency.isNotEmpty)
                Chip(label: Text(_filter.currency)),
              if (_filter.minPrice != null || _filter.maxPrice != null)
                Chip(
                  label: Text(
                    '${_filter.minPrice ?? '—'} - ${_filter.maxPrice ?? '—'}',
                  ),
                ),
              TextButton(
                onPressed: () => unawaited(
                  _reset(
                    filters: DiscoveryFilter(
                      kind: _filter.kind,
                      governorate: _filter.governorate,
                      query: _filter.query,
                    ),
                  ),
                ),
                child: Text(tr('مسح التصفية', 'Clear filters')),
              ),
            ],
          ),
        if (!widget.searchOnly && _filter.query.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _banner(context),
          ),
      ],
    );
  }

  Widget _headerIcon(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback action,
  ) => Material(
    color: _surface(context),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: IconButton(tooltip: tooltip, icon: Icon(icon), onPressed: action),
  );
  Widget _kindButton(BuildContext context, DiscoveryKind kind) {
    final active = _filter.kind == kind;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final label = switch (kind) {
      DiscoveryKind.all => tr('الكل', 'All'),
      DiscoveryKind.products => tr('المنتجات', 'Products'),
      DiscoveryKind.services => tr('الخدمات', 'Services'),
    };
    return Semantics(
      selected: active,
      button: true,
      child: OutlinedButton(
        key: ValueKey('discover-kind-${kind.name}'),
        onPressed: active
            ? null
            : () => unawaited(_reset(filters: _filter.withKind(kind))),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          disabledForegroundColor: dark
              ? const Color(0xFFFFB77A)
              : const Color(0xFFB34300),
          backgroundColor: _surface(context),
          disabledBackgroundColor: dark
              ? const Color(0xFF483022)
              : const Color(0xFFFFEEDF),
          side: BorderSide(
            color: active
                ? Colors.transparent
                : Theme.of(context).colorScheme.outlineVariant,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Widget _banner(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF1B5662),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('لقطتك الجاية هنا', 'Your next find is here'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                tr(
                  'منتجات وخدمات في سوقك المحلي',
                  'Discover products and services locally',
                ),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: const Color(0xFFCCEFF0)),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: _scrollToResults,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD4F1F1),
                  foregroundColor: const Color(0xFF0C6476),
                ),
                child: Text(tr('شاهد الإعلانات', 'Browse listings')),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const Icon(
          Icons.shopping_bag_outlined,
          color: Color(0xFFFFB77A),
          size: 62,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final visible = _rows.where(_filter.matches).toList();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: dark ? const Color(0xFF121C21) : const Color(0xFFF4F7F8),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900
                    ? 4
                    : constraints.maxWidth >= 640
                    ? 3
                    : constraints.maxWidth >= 330
                    ? 2
                    : 1;
                final width =
                    (constraints.maxWidth - 24 - (columns - 1) * 10) / columns;
                final scale = MediaQuery.textScalerOf(context)
                    .scale(1)
                    .clamp(1.0, 2.5)
                    .toDouble();
                final extent = width * .62 + 135 * scale;
                return RefreshIndicator(
                  onRefresh: () => _reset(),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                          child: _header(context),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          key: _resultsAnchor,
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _filter.hasFilters
                                      ? tr(
                                          'الإعلانات المطابقة',
                                          'Matching listings',
                                        )
                                      : tr('أحدث الإعلانات', 'Latest listings'),
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              if (_filter.hasFilters)
                                TextButton(
                                  onPressed: () {
                                    _search.clear();
                                    unawaited(
                                      _reset(filters: const DiscoveryFilter()),
                                    );
                                  },
                                  child: Text(
                                    tr('عرض الكل', 'View all'),
                                    style: TextStyle(color: _teal(context)),
                                  ),
                                )
                              else if (_cursor.hasMore)
                                TextButton(
                                  onPressed: _loading
                                      ? null
                                      : () => unawaited(_load(_generation)),
                                  child: Text(
                                    tr('عرض المزيد', 'View more'),
                                    style: TextStyle(color: _teal(context)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          child: Text(
                            tr(
                              '${visible.length} نتيجة من ${_rows.length} إعلان محمّل${_cursor.hasMore ? " — توجد صفحات أخرى" : ""}',
                              '${visible.length} matches from ${_rows.length} loaded listings${_cursor.hasMore ? " — more pages available" : ""}',
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                      if (_loading && _rows.isEmpty)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        ),
                      if (_pageFailed)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Text(
                                  tr(
                                    'تعذر تحميل الإعلانات. تحقق من الاتصال وحاول مجدداً.',
                                    'Could not load listings. Check your connection and retry.',
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                OutlinedButton(
                                  key: const ValueKey('discover-retry'),
                                  onPressed: _loading
                                      ? null
                                      : () => unawaited(_load(_generation)),
                                  child: Text(tr('إعادة المحاولة', 'Retry')),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (visible.isEmpty && !_loading && !_pageFailed)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(26),
                            child: Column(
                              children: [
                                const Icon(Icons.search_off_outlined, size: 40),
                                const SizedBox(height: 8),
                                Text(
                                  _cursor.hasMore
                                      ? tr(
                                          'لا توجد نتائج مطابقة في الصفحات المحمّلة بعد.',
                                          'No matches in the loaded pages yet.',
                                        )
                                      : tr(
                                          'لا توجد إعلانات مطابقة في النتائج الحالية.',
                                          'No matching listings in the current results.',
                                        ),
                                  textAlign: TextAlign.center,
                                ),
                                if (_filter.hasFilters)
                                  TextButton(
                                    onPressed: () {
                                      _search.clear();
                                      unawaited(
                                        _reset(
                                          filters: const DiscoveryFilter(),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      tr(
                                        'مسح البحث والتصفية',
                                        'Clear search and filters',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (visible.isNotEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.all(12),
                          sliver: SliverGrid(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final row = visible[index];
                              return DiscoverListingTile(
                                key: ValueKey(row.key),
                                listing: row,
                                saving: _saving.contains(row.key),
                                onOpen: () => unawaited(_open(row)),
                                onSave: () => unawaited(_save(row)),
                              );
                            }, childCount: visible.length),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  mainAxisExtent: extent,
                                ),
                          ),
                        ),
                      if (_cursor.hasMore && !_pageFailed)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: OutlinedButton(
                              key: const ValueKey('discover-more'),
                              onPressed: _loading
                                  ? null
                                  : () => unawaited(_load(_generation)),
                              child: Text(
                                _loading
                                    ? tr('جارٍ تحميل المزيد…', 'Loading more…')
                                    : tr(
                                        'تحميل إعلانات إضافية',
                                        'Load more listings',
                                      ),
                              ),
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationSheet extends StatefulWidget {
  const _NotificationSheet({
    required this.source,
    required this.memberId,
    required this.verifyLiveSession,
  });
  final DiscoverySource source;
  final String memberId;
  final bool verifyLiveSession;
  @override
  State<_NotificationSheet> createState() => _NotificationSheetState();
}

class _NotificationSheetState extends State<_NotificationSheet> {
  List<DiscoveryNotification> _rows = [];
  final _busy = <String>{};
  bool _loading = true, _error = false;
  String tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final result = await widget.source.notifications(widget.memberId);
      if (mounted) setState(() => _rows = result);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _mark(DiscoveryNotification row) async {
    if (_busy.contains(row.id)) return;
    setState(() => _busy.add(row.id));
    try {
      await widget.source.markRead(widget.memberId, row.id);
      if (mounted)
        setState(
          () => _rows = _rows
              .map(
                (item) => item.id == row.id
                    ? DiscoveryNotification(
                        id: item.id,
                        message: item.message,
                        date: item.date,
                        isRead: true,
                      )
                    : item,
              )
              .toList(),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('تعذر تحديث الإشعار', 'Could not update notification'),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy.remove(row.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.verifyLiveSession) {
      final session = context.watch<EnhancedAuthService>();
      if (session.isGuest || session.user?.uid != widget.memberId) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr(
                'تغير الحساب. سجّل الدخول لعرض الإشعارات.',
                'Account changed. Sign in to view notifications.',
              ),
            ),
          ),
        );
      }
    }
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                tr('الإشعارات • آخر 25', 'Notifications • Latest 25'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            if (_error)
              TextButton(
                onPressed: _loading ? null : _load,
                child: Text(
                  tr('تعذر التحميل — أعد المحاولة', 'Could not load — retry'),
                ),
              ),
            if (!_loading && !_error && _rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(tr('لا توجد إشعارات', 'No notifications')),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: _rows.length,
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  return ListTile(
                    leading: Icon(
                      row.isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active_outlined,
                    ),
                    title: Text(
                      row.message.isEmpty
                          ? tr('إشعار', 'Notification')
                          : row.message,
                    ),
                    subtitle: row.date == null
                        ? null
                        : Text(
                            MaterialLocalizations.of(context)
                                .formatShortDate(row.date!.toLocal()),
                          ),
                    trailing: row.isRead
                        ? null
                        : IconButton(
                            key: ValueKey('notification-read-${row.id}'),
                            tooltip: tr('تحديد كمقروء', 'Mark read'),
                            onPressed: _busy.contains(row.id)
                                ? null
                                : () => unawaited(_mark(row)),
                            icon: const Icon(Icons.done),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
