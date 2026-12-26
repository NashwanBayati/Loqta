import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/saved_location_store.dart';
import '../../../../core/services/product_service.dart';
import '../../../../core/services/product_cleanup_service.dart';
import '../../../../core/services/discover_ranking_service.dart';
import '../../../../core/services/post_engagement_service.dart';
import '../../../../core/services/service_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/editorial_picks_section.dart';
import '../../../../core/widgets/publish_wizard.dart';
import '../../../../l10n/app_localizations.dart';
import '../widgets/discover_post_card.dart';
import '../widgets/discover_quick_controls.dart';
import '../../../../core/constants/iraq_governorates.dart';
import '../widgets/admin_ad_banner.dart';
import '../widgets/discover_price_filter.dart';
import '../../../account/presentation/pages/account_page.dart';
import '../../../chat/constants/chat_constants.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../product/widgets/expiring_products_notification.dart';
import '../../../services/presentation/pages/services_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';
import '../../../coins/pages/coin_wallet_page.dart';
import '../../../coins/pages/treasure_map_page.dart';
import '../../../coins/widgets/treasure_island_widgets.dart';
import '../../../../core/services/coin_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  /// Set this to switch the bottom-nav tab from outside (e.g. from a notification tap).
  /// Index 4 = Account/Profile tab.
  static final ValueNotifier<int?> switchTab = ValueNotifier<int?>(null);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late TextEditingController _searchController;
  final ServiceService _serviceService = ServiceService();
  late final Stream<List<Service>> _discoverServiceStream = _serviceService.streamServices();
  late ScrollController _scrollController;
  Timer? _weeklyStayTimer;
  Future<void> _weeklyPresenceQueue = Future<void>.value();
  CoinService? _weeklyPresenceService;
  bool _weeklyHeartbeatPending = false;
  Duration _weeklyStayElapsed = Duration.zero;
  String _weeklyStayElapsedDayKey = '';
  String? _weeklyStayUserId;
  bool _isWeeklyStayClaiming = false;
  AppLifecycleState _appLifecycleState = AppLifecycleState.resumed;
  DiscoverPriceRange? _priceFilter;
  Timer? _discoverExpiryTimer;
  DateTime? _nextDiscoverExpiry;
  String? _cityFilter;
  DiscoverShortcut _shortcut = DiscoverShortcut.all;
  bool _nearbySort = false;
  SavedLocation? _privateViewerPoint;
  String? _privateViewerUid;
  int _privateViewerRequest = 0;
  List<Service> _discoverServices = const [];
  bool _showDiscoverAdBanner = true;

  // Pagination state
  late ValueNotifier<int> _itemsToShow;
  static const int _itemsPerPage = 10;
  static const Duration _weeklyStayTarget = Duration(minutes: 5);

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentUserId = context.watch<EnhancedAuthService>().user?.uid;

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildDiscoverPage(context, l10n),
          _buildGewinnePage(context),
          const SizedBox.shrink(),
          const ChatListPage(),
          AccountPage(active: _currentIndex == 4),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 74,
        backgroundColor: Theme.of(context).colorScheme.surface,
        indicatorColor: Theme.of(context).colorScheme.primary.withValues(alpha: .14),
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          if (index == 2) {
            _showUploadDialog(context);
            return;
          }
          setState(() {
            _currentIndex = index;
          });
          if (index == 0) _refreshPrivateViewerPoint();
          _syncWeeklyStayTimer();
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.discover,
          ),
          NavigationDestination(
            icon: const Icon(Icons.card_giftcard_outlined),
            selectedIcon: const Icon(Icons.card_giftcard),
            label: _tr('اربح', 'Rewards'),
          ),
          NavigationDestination(
            icon: Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFF97316),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.add, size: 27, color: Color(0xFF14242A)),
            ),
            label: _tr('انشر', 'Publish'),
          ),
          NavigationDestination(
            icon: _buildMessagesTabIcon(currentUserId),
            label: _tr('الرسائل', 'Messages'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.account,
          ),
        ],
      ),
    );
  }

  Widget _buildGewinnePage(BuildContext context) {
    final auth = context.watch<EnhancedAuthService>();
    final uid = auth.user?.uid;
    return Scaffold(
      appBar: CustomAppBar(title: _tr('اربح', 'Rewards')),
      body: uid == null || auth.isGuest
          ? Center(child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 430),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(20),
                    child: SizedBox(height: 310, width: double.infinity,
                      child: Image.asset(treasureIslandAsset, fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(Icons.emoji_events, size: 72, color: Color(0xFFF97316)))))),
                  const SizedBox(height: 16),
                  Text(_tr('ابدأ مغامرة جزيرة الكنز', 'Start your Treasure Island adventure'),
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text(_tr('سجّل الدخول حتى تكمل المحطات وتتابع تقدمك ومكافآتك.',
                    'Sign in to complete tasks and track your rewards.'), textAlign: TextAlign.center),
                  const SizedBox(height: 15),
                  FilledButton.icon(onPressed: () => Navigator.pushNamed(context, '/auth'),
                    icon: const Icon(Icons.login), label: Text(_tr('تسجيل الدخول', 'Sign in'))),
                ]),
              ),
            ))
          : TreasureMapPage(
              key: ValueKey('treasure-island:$uid'), userId: uid,
              active: _currentIndex == 1, weeklyElapsed: _weeklyStayUserId == uid
                ? _weeklyStayElapsed : Duration.zero,
              weeklyTarget: _weeklyStayTarget, weeklyClaiming: _isWeeklyStayClaiming,
              weeklyTimerReady: _weeklyStayUserId == uid && _weeklyStayElapsedDayKey == _todayKey(DateTime.now()),
              onWeeklyClaim: (plan) => _claimWeeklyStayReward(context, uid, plan),
              onTaskNavigate: _navigateTreasureTask,
            ),
    );
  }

  void _navigateTreasureTask(String stationId) {
    if (const {'name', 'governorate', 'photo'}.contains(stationId)) {
      setState(() => _currentIndex = 4);
      _syncWeeklyStayTimer();
    } else if (const {'first_product', 'first_service', 'three_products'}.contains(stationId)) {
      _showUploadDialog(context);
    } else if (const {'first_favorite', 'five_favorites'}.contains(stationId)) {
      setState(() => _currentIndex = 0);
      _syncWeeklyStayTimer();
    }
  }

  Future<void> _showInviteFriendDialog(
      BuildContext context, String userId) async {
    final userDoc =
        await FirebaseFirestore.instance.collection('users').doc(userId).get();
    final referralCode = userDoc.data()?['referralCode'] as String?;
    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('ادعُ صديقاً'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('أرسل هذا الرمز لصديقك، وعند استخدامه تربح 50 عملة:'),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  referralCode ?? '-',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
            ElevatedButton(
              onPressed: referralCode == null
                  ? null
                  : () async {
                      await Clipboard.setData(
                          ClipboardData(text: referralCode));
                      if (!context.mounted) return;
                      Navigator.pop(dialogContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم نسخ رمز الدعوة'),
                        ),
                      );
                    },
              child: const Text('نسخ الرمز'),
            ),
          ],
        );
      },
    );
  }

  void _showGuestUploadBlockDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 60, color: AppColors.primary),
            const SizedBox(height: 14),
            Text(
              'تسجيل الدخول مطلوب',
              style: AppTextStyles.titleMedium
                  .copyWith(fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'يجب أن تسجّل الدخول أولاً لتتمكن من نشر منتج أو خدمة.',
              style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pushNamed(context, '/auth');
                },
                icon: const Icon(Icons.login),
                label: const Text('تسجيل الدخول / إنشاء حساب'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'ليس الآن',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWinInfoItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesTabIcon(String? currentUserId) {
    if (currentUserId == null) {
      return const Icon(Icons.chat_outlined);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(ChatConstants.chatsCollection)
          .where(ChatConstants.participantIds, arrayContains: currentUserId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Icon(Icons.chat_outlined);
        }

        final totalUnread = snapshot.data!.docs.fold<int>(0, (sum, doc) {
          final data = doc.data();
          final unreadMap =
              data[ChatConstants.unreadCount] as Map<String, dynamic>?;
          final count = (unreadMap?[currentUserId] as num?)?.toInt() ?? 0;
          return sum + count;
        });

        return Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.chat_outlined),
            if (totalUnread > 0)
              Positioned(
                right: -8,
                top: -6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  constraints:
                      const BoxConstraints(minWidth: 18, minHeight: 18),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    totalUnread > 99 ? '99+' : totalUnread.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _refreshPrivateViewerPoint() async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    final request = ++_privateViewerRequest;
    if (uid == null || auth.isGuest) return;
    try {
      final result = await SavedLocationStore(uid).load();
      if (!mounted || request != _privateViewerRequest ||
          context.read<EnhancedAuthService>().user?.uid != uid) return;
      setState(() {
        _privateViewerUid = uid;
        _privateViewerPoint = result.home ?? result.work;
      });
    } catch (_) {}
  }

  Widget _buildDiscoverPage(BuildContext context, AppLocalizations l10n) {
    final currentUserId = context.read<EnhancedAuthService>().user?.uid;
    final appUser = context.watch<EnhancedAuthService>().appUser;
    final ownPoint = _privateViewerUid == currentUserId ? _privateViewerPoint : null;
    final location = currentUserId == null || context.read<EnhancedAuthService>().isGuest ? null :
      (DiscoverLocation.valid(ownPoint?.latitude, ownPoint?.longitude) ??
      DiscoverLocation.valid(appUser?.homeAddress1Lat, appUser?.homeAddress1Lng) ??
      DiscoverLocation.valid(appUser?.homeAddress2Lat, appUser?.homeAddress2Lng));
    // A manually selected city takes precedence over a possibly distant saved address.
    // City-only mode intentionally does not invent a GPS position.
    final nearbyLocation = _nearbySort && _cityFilter == null ? location : null;
    // Keep existing saved-address distance badges in the default view; opting
    // into nearby changes ordering only. City-only mode has no GPS distance.
    final viewerLocation = _nearbySort ? nearbyLocation : location;

    return Scaffold(
      appBar: CustomAppBar(
        title: l10n.discover,
        leading: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: currentUserId == null
              ? const Stream.empty()
              : FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUserId)
                  .collection('notifications')
                  .where('isRead', isEqualTo: false)
                  .snapshots(),
          builder: (context, snapshot) {
            final hasNewFeedback = snapshot.hasData &&
                snapshot.data!.docs.any(
                  (d) {
                    final type = d.data()['type'] as String?;
                    return type == 'post_like' ||
                        type == 'seller_follow' ||
                        type == 'seller_rating' ||
                        type == 'coin_received';
                  },
                );
            return Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_outlined),
                  onPressed: () => _clearSellerLikeNotifications(),
                ),
                if (hasNewFeedback)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        actions: [
          Consumer<CoinService>(
            builder: (context, coinSvc, _) => GestureDetector(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const CoinWalletPage())),
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF97316).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF97316), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.toll, color: Color(0xFFF97316), size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '${coinSvc.coins}',
                      style: const TextStyle(
                        color: Color(0xFFEA580C),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildDiscoverFilterBar(location: location),
          // Products Grid
          Expanded(
            child: Consumer<ProductService>(
              builder: (context, productService, _) {
                final products = productService.products;

                return StreamBuilder<List<Service>>(
                  stream: _discoverServiceStream,
                  builder: (context, serviceSnapshot) {
                    final loading = productService.isLoading ||
                        (serviceSnapshot.connectionState == ConnectionState.waiting &&
                         !serviceSnapshot.hasData);
                    final serviceError = serviceSnapshot.hasError;
                    final services = serviceSnapshot.data ?? <Service>[];
                    _discoverServices = services;

                    // Combine services and products into a single list
                    final List<Object> combinedItems = [
                      ...services,
                      ...products,
                    ];

                    final filterNow = DateTime.now();
                    _scheduleDiscoverExpiry(products, filterNow);
                    final filteredItems = combinedItems.where((item) {
                      if (item is Product && item.isExpiredAt(filterNow)) return false;
                      if (!_matchesSearchFilter(item)) {
                        return false;
                      }
                      if (!_shortcut.matches(product: item is Product, category: item is Product ? item.category : null)) return false;
                      if (_priceFilter != null && !_priceFilter!.matches(item)) {
                        return false;
                      }
                      if (!_matchesCityFilter(item)) {
                        return false;
                      }
                      return true;
                    }).toList();

                    // Daily seed: changes per day and per user for variety
                    final daySeed =
                        DateTime.now().millisecondsSinceEpoch ~/ 86400000;
                    final userSeed =
                        (context.read<EnhancedAuthService>().user?.uid ?? '')
                            .hashCode;
                    final rng = math.Random(daySeed ^ userSeed);

                    // Pre-compute random offsets per item id
                    final idList = filteredItems.map((item) {
                      return item is Product ? item.id : (item as Service).id;
                    }).toList();
                    final randomOffsets = {
                      for (final id in idList)
                        id: rng.nextDouble() * 0.4 // up to 40% random boost
                    };

                    filteredItems.sort((a, b) {
                      final now = DateTime.now();
                      final boostA = a is Product
                          ? (a.boostUntil != null && a.boostUntil!.isAfter(now))
                          : ((a as Service).boostUntil != null &&
                              (a).boostUntil!.isAfter(now));
                      final boostB = b is Product
                          ? (b.boostUntil != null && b.boostUntil!.isAfter(now))
                          : ((b as Service).boostUntil != null &&
                              (b).boostUntil!.isAfter(now));


                      final idA = a is Product ? a.id : (a as Service).id;
                      final idB = b is Product ? b.id : (b as Service).id;

                      final baseA = a is Product
                          ? _productDiscoverScore(a)
                          : _serviceDiscoverScore(a as Service);
                      final baseB = b is Product
                          ? _productDiscoverScore(b)
                          : _serviceDiscoverScore(b as Service);

                      // Mix quality score (60%) with seeded random (40%)
                      final scoreA = baseA * 0.6 + (randomOffsets[idA] ?? 0.0);
                      final scoreB = baseB * 0.6 + (randomOffsets[idB] ?? 0.0);
                      double? distance(Object item) => item is Product
                          ? viewerLocation?.distanceTo(item.locationLat, item.locationLng)
                          : viewerLocation?.distanceTo((item as Service).locationLat, item.locationLng);
                      return compareDiscoverPriority(
                        boostedA: boostA, boostedB: boostB,
                        nearby: nearbyLocation != null,
                        distanceA: distance(a), distanceB: distance(b),
                        scoreA: scoreA, scoreB: scoreB,
                      );
                    });

                    final int itemCount = filteredItems.length;

                    return ValueListenableBuilder<int>(
                      valueListenable: _itemsToShow,
                      builder: (context, itemsToShow, _) {
                        final int showCount =
                            itemsToShow < itemCount ? itemsToShow : itemCount;
                        final bool canLoadMore = showCount < itemCount;

                        return CustomScrollView(
                          controller: _scrollController,
                          slivers: [
                            SliverToBoxAdapter(child: _discoverHeader()),
                            SliverToBoxAdapter(
                              key: const ValueKey('discover_editorial_picks'),
                              child: EditorialPicksSection(
                                items: filteredItems,
                                itemBuilder: (context, item) => _buildDiscoverPostCard(
                                  context, item, currentUserId: currentUserId,
                                  viewerLocation: viewerLocation, compact: true,
                                ),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: _discoverResultsHeading(loading ? null : itemCount),
                            ),
                            if (loading)
                              const SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Center(child: CircularProgressIndicator()),
                                ),
                              ),
                            if (serviceError)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text(_tr(
                                    'تعذر تحميل الخدمات حالياً. المنتجات المتاحة تظهر أدناه.',
                                    'Services could not load. Available products appear below.',
                                  )),
                                ),
                              ),
                            if (!loading && itemCount == 0)
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
                                sliver: SliverToBoxAdapter(
                                  child: Column(children: [
                                    Icon(Icons.shopping_bag_outlined, size: 56,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                                    const SizedBox(height: 12),
                                    Text(_tr('لا توجد منتجات أو خدمات بهذه التصفية', 'No matching products or services'),
                                      textAlign: TextAlign.center),
                                    TextButton(onPressed: _resetDiscoverFilters,
                                      child: Text(_tr('إعادة ضبط', 'Reset filters'))),
                                  ]),
                                ),
                              ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                              sliver: SliverGrid(
                                gridDelegate:
                                    SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 260,
                                  mainAxisExtent: (MediaQuery.sizeOf(context).width < 360 ? 218.0 : 245.0) +
                                      100 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2).toDouble(),
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    return _buildDiscoverPostCard(
                                      context, filteredItems[index],
                                      currentUserId: currentUserId,
                                      viewerLocation: viewerLocation,
                                    );
                                  },
                                  childCount: showCount,
                                ),
                              ),
                            ),
                            if (canLoadMore)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: ElevatedButton(
                                      onPressed: _loadMoreItems,
                                      child: Text(
                                        _tr('تحميل المزيد', 'Load More'),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoverPostCard(
    BuildContext context,
    Object item, {
    required String? currentUserId,
    required DiscoverLocation? viewerLocation,
    bool compact = false,
  }) {

    if (item is Service) {
      item.isFavorite = currentUserId != null &&
          item.savedBy.contains(currentUserId);
      item.isLiked = currentUserId != null &&
          item.likedBy.contains(currentUserId);
      return DiscoverPostCard(
        service: item,
        compact: compact,
        key: ValueKey('service:${item.id}'),
        distanceKm: viewerLocation?.distanceTo(item.locationLat, item.locationLng),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  ServiceDetailsPage(
                      service: item),
            ),
          );
        },
        onFavoriteTap: (isFavorite) async {
          return _toggleServiceSaved(
              item, isFavorite);
        },
        onLikeTap: (isLiked) async {
          return _toggleServiceLike(
              item, isLiked);
        },
      );
    }

    final product = item as Product;
    product.isFavorite =
        currentUserId != null &&
            product.savedBy
                .contains(currentUserId);
    product.isLiked = currentUserId != null &&
        product.likedBy.contains(currentUserId);
    return DiscoverPostCard(
      product: product,
      compact: compact,
      key: ValueKey('product:${product.id}'),
      distanceKm: viewerLocation?.distanceTo(product.locationLat, product.locationLng),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                ProductDetailsPage(
                    product: product),
          ),
        );
      },
      onFavoriteTap: (isFavorite) async {
        return _toggleProductSaved(
            product, isFavorite);
      },
      onLikeTap: (isLiked) async {
        return _toggleProductLike(
            product, isLiked);
      },
    );
  }

  Widget _discoverHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DiscoverQuickControls(
          selected: _shortcut,
          onCategory: _selectDiscoverShortcut,
        ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final offset = Tween<Offset>(
                begin: const Offset(0, -0.08),
                end: Offset.zero,
              ).animate(animation);
              return SizeTransition(
                sizeFactor: animation,
                axisAlignment: -1.0,
                child: SlideTransition(position: offset, child: child),
              );
            },
            child: _showDiscoverAdBanner
                ? AdminAdBanner(
                    key: const ValueKey('discover_ad_banner_visible'),
                    onCycleCompleted: _handleDiscoverAdCycleCompleted,
                  )
                : const SizedBox.shrink(
                    key: ValueKey('discover_ad_banner_hidden'),
                  ),
          ),

      ],
    );
  }

  Widget _discoverResultsHeading(int? count) {
    return Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
          child: Row(children: [
            Expanded(
              child: Text(
                _nearbySort
                    ? _tr('الأقرب إليك', 'Nearest to you')
                    : _tr('منتجات وخدمات جديدة', 'Products and services'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(count == null ? _tr('جارٍ التحميل', 'Loading') : _tr('$count نتيجة', '$count results'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          ]),
        );
  }

  void _selectDiscoverShortcut(DiscoverShortcut shortcut) {
    setState(() {
      _shortcut = shortcut;

    });
  }

  Widget _buildDiscoverFilterBar({required DiscoverLocation? location}) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: _tr('ابحث عن منتج أو خدمة', 'Search products or services'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.trim().isNotEmpty
                ? IconButton(
                    tooltip: _tr('مسح البحث', 'Clear search'),
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  )
                : null,
              filled: true,
              fillColor: colors.surface,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSmallFilterButton(label: _cityFilterLabel(), icon: Icons.location_city_outlined, onTap: _pickCityFilter),
                const SizedBox(width: 8),
                DiscoverPriceFilter(
                  value: _priceFilter,
                  onChanged: (value) => setState(() => _priceFilter = value),
                ),
                const SizedBox(width: 8),
                _buildSmallFilterButton(label: _tr('إعادة ضبط', 'Reset'), icon: Icons.restart_alt, onTap: _resetDiscoverFilters),
                const SizedBox(width: 8),
                DiscoverNearbyFilter(
                  selected: _nearbySort,
                  onPressed: () async {
                    if (_nearbySort) {
                      setState(() => _nearbySort = false);
                    } else if (location != null || _cityFilter != null) {
                      setState(() => _nearbySort = true);
                    } else {
                      await _pickCityFilter();
                      if (mounted && _cityFilter != null) setState(() => _nearbySort = true);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallFilterButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      icon: Icon(icon, size: 14),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  String _cityFilterLabel() {
    if (_cityFilter == null || _cityFilter!.isEmpty) {
      return _tr('المدينة', 'City');
    }
    final display = _cityDisplayName(_cityFilter!);
    return _tr('المدينة: $display', 'City: $display');
  }

  Future<void> _pickCityFilter() async {
    final productService = context.read<ProductService>();
    final services = _discoverServices;

    final citiesSet = <String>{for (final city in IraqGovernorates.all) city.nameEnglish};
    for (final p in productService.products) {
      final c = p.city.trim();
      if (c.isNotEmpty) citiesSet.add(c);
    }
    for (final s in services) {
      final c = s.city.trim();
      if (c.isNotEmpty) citiesSet.add(c);
    }
    final unique = <String, String>{};
    for (final city in citiesSet) {
      unique.putIfAbsent(canonicalDiscoverCity(city), () => city);
    }
    final cities = unique.values.toList()..sort();

    if (!mounted) return;

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.5,
          maxChildSize: 0.85,
          builder: (context, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _tr('اختر مدينة', 'Choose city'),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                if (_cityFilter != null)
                  ListTile(
                    leading: const Icon(Icons.clear, color: Colors.red),
                    title: Text(_tr('مسح التصفية', 'Clear filter'),
                        style: const TextStyle(color: Colors.red)),
                    onTap: () => Navigator.pop(context, '__clear__'),
                  ),
                if (cities.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                        _tr('لا توجد مدن متاحة', 'No cities available')),
                  ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: cities.length,
                    itemBuilder: (context, index) {
                      final city = cities[index];
                      final isSelected = _cityFilter != null && canonicalDiscoverCity(_cityFilter!) == canonicalDiscoverCity(city);
                      return ListTile(
                        title: Text(_cityDisplayName(city)),
                        trailing: isSelected
                            ? const Icon(Icons.check, color: Colors.green)
                            : null,
                        onTap: () => Navigator.pop(context, city),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    setState(() {
      if (result == '__clear__') {
        _cityFilter = null;
        _nearbySort = false;
      } else {
        _cityFilter = result;
      }
    });
  }

  bool _matchesSearchFilter(Object item) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return true;

    if (item is Product) {
      final fields = [item.name, item.city, item.description]
          .map((v) => v.toLowerCase())
          .toList();
      return fields.any((field) => field.contains(query));
    }

    if (item is Service) {
      final fields = [item.title, item.city, item.description]
          .map((v) => v.toLowerCase())
          .toList();
      return fields.any((field) => field.contains(query));
    }

    return true;
  }

  static const Map<String, String> _cityToArabic = {
    'anbar': 'الأنبار',
    'babylon': 'بابل',
    'baghdad': 'بغداد',
    'basra': 'البصرة',
    'dhi qar': 'ذي قار',
    'diyala': 'ديالى',
    'dohuk': 'دهوك',
    'erbil': 'أربيل',
    'irbil': 'أربيل',
    'karbala': 'كربلاء',
    'kirkuk': 'كركوك',
    'maysan': 'ميسان',
    'misan': 'ميسان',
    'mosul': 'الموصل',
    'nineveh': 'نينوى',
    'najaf': 'النجف',
    'al-najaf': 'النجف',
    'al najaf': 'النجف',
    'qadisiyyah': 'القادسية',
    'al-qadisiyyah': 'القادسية',
    'al qadisiyyah': 'القادسية',
    'saladin': 'صلاح الدين',
    'salah al-din': 'صلاح الدين',
    'sulaymaniyah': 'السليمانية',
    'sulaimani': 'السليمانية',
    'wasit': 'واسط',
  };

  String _cityDisplayName(String raw) {
    if (!_isArabic) return raw;
    final canonical = canonicalDiscoverCity(raw);
    for (final city in IraqGovernorates.all) {
      if (city.nameEnglish.toLowerCase() == canonical) return city.nameArabic;
    }
    return _cityToArabic[raw.trim().toLowerCase()] ?? raw;
  }

  String _normalizeCity(String raw) {
    return canonicalDiscoverCity(raw);
  }

  bool _matchesCityFilter(Object item) {
    if (_cityFilter == null || _cityFilter!.trim().isEmpty) {
      return true;
    }
    final city = item is Product ? item.city : (item as Service).city;
    final selected = _normalizeCity(_cityFilter!);
    return _normalizeCity(city) == selected;
  }

  void _scheduleDiscoverExpiry(List<Product> products, DateTime now) {
    DateTime? next;
    for (final product in products) {
      final expiry = product.expiresAt;
      if (expiry != null && expiry.isAfter(now) &&
          (next == null || expiry.isBefore(next))) {
        next = expiry;
      }
    }
    if (next == _nextDiscoverExpiry && (_discoverExpiryTimer?.isActive ?? false)) {
      return;
    }
    _discoverExpiryTimer?.cancel();
    _nextDiscoverExpiry = next;
    if (next != null) {
      _discoverExpiryTimer = Timer(next.difference(now), () {
        _nextDiscoverExpiry = null;
        if (mounted) setState(() {});
      });
    }
  }

  void _resetDiscoverFilters() {
    setState(() {
      _priceFilter = null;
      _cityFilter = null;
      _shortcut = DiscoverShortcut.all;
      _nearbySort = false;
      _searchController.clear();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController = TextEditingController();
    _scrollController = ScrollController();
    _itemsToShow = ValueNotifier(24);
    HomePage.switchTab.addListener(_onSwitchTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshPrivateViewerPoint();
    });
    // Load data after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
      _initCoins();
    });
  }

  void _onSwitchTab() {
    final idx = HomePage.switchTab.value;
    if (idx != null && mounted) {
      setState(() => _currentIndex = idx);
      HomePage.switchTab.value = null;
      _syncWeeklyStayTimer();
    }
  }

  @override
  void dispose() {
    HomePage.switchTab.removeListener(_onSwitchTab);
    WidgetsBinding.instance.removeObserver(this);
    _discoverExpiryTimer?.cancel();
    _stopWeeklyStayTimer(saveProgress: true);
    _searchController.dispose();
    _scrollController.dispose();
    _itemsToShow.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appLifecycleState = state;
    _syncWeeklyStayTimer();
  }

  void _loadMoreItems() {
    _itemsToShow.value += _itemsPerPage;
  }

  void _handleDiscoverAdCycleCompleted() {
    if (!_showDiscoverAdBanner || !mounted) return;
    setState(() {
      _showDiscoverAdBanner = false;
    });
  }

  void _loadData() async {
    final productService = context.read<ProductService>();
    final cleanupService = context.read<ProductCleanupService>();
    final authService = context.read<EnhancedAuthService>();

    // Fetch products from Firestore
    await productService.fetchProducts();

    // Check for expiring products for current seller
    if (authService.appUser?.userId != null) {
      await cleanupService.checkExpiringProducts(authService.appUser!.userId);
    }
  }

  Future<void> _initCoins() async {
    final userId = context.read<EnhancedAuthService>().user?.uid;
    final coinService = context.read<CoinService>();
    if (userId == null || context.read<EnhancedAuthService>().isGuest) {
      coinService.resetCoins();
      return;
    }
    await coinService.loadUserCoins(userId);
    await coinService.initReferral(userId: userId);
    await coinService.tryDailyLoginReward(userId);
    await _loadWeeklyStayElapsed(userId);
  }

  Future<void> _loadWeeklyStayElapsed(String userId) async {
    if (!mounted || context.read<EnhancedAuthService>().user?.uid != userId ||
        context.read<EnhancedAuthService>().isGuest) return;
    if (_weeklyStayUserId != userId) {
      _stopWeeklyStayTimer(saveProgress: true);
      setState(() {
        _weeklyStayUserId = userId;
        _weeklyStayElapsed = Duration.zero;
        _weeklyStayElapsedDayKey = '';
      });
    }
    _weeklyPresenceService = context.read<CoinService>();
    _syncWeeklyStayTimer();
  }

  /// Send only a presence signal. The server measures time between requests,
  /// caps long gaps, and returns the authoritative elapsed seconds.
  void _queueWeeklyPresence(bool active) {
    final uid = _weeklyStayUserId;
    final service = _weeklyPresenceService;
    if (uid == null || service == null) return;
    if (active && _weeklyHeartbeatPending) return;
    if (active) _weeklyHeartbeatPending = true;
    _weeklyPresenceQueue = _weeklyPresenceQueue.catchError((_) {}).then((_) async {
      try {
        final reply = await service.heartbeatWeeklyStay(uid, active: active);
        if (!mounted || reply == null || _weeklyStayUserId != uid ||
            context.read<EnhancedAuthService>().user?.uid != uid) return;
        setState(() {
          _weeklyStayElapsedDayKey = reply.dayKey;
          _weeklyStayElapsed = Duration(seconds: reply.seconds);
        });
        if (active && _weeklyStayElapsed >= _weeklyStayTarget) {
          _stopWeeklyStayTimer(saveProgress: true);
        }
      } finally {
        if (active) _weeklyHeartbeatPending = false;
      }
    });
  }

  void _syncWeeklyStayTimer() {
    if (!mounted) return;
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest) {
      _stopWeeklyStayTimer(saveProgress: true);
      return;
    }
    if (_weeklyStayUserId != uid) {
      _stopWeeklyStayTimer(saveProgress: true);
      if (_currentIndex == 1) _loadWeeklyStayElapsed(uid);
      return;
    }
    if (_refreshWeeklyStayForNewDay()) setState(() {});
    final shouldRun = _currentIndex == 1 &&
        _appLifecycleState == AppLifecycleState.resumed &&
        _weeklyStayElapsed < _weeklyStayTarget;
    if (shouldRun) {
      _startWeeklyStayTimer();
    } else {
      _stopWeeklyStayTimer(saveProgress: true);
    }
  }

  bool _refreshWeeklyStayForNewDay() {
    final todayKey = _todayKey(DateTime.now());
    if (_weeklyStayElapsedDayKey.isEmpty || _weeklyStayElapsedDayKey == todayKey) return false;
    _weeklyStayElapsedDayKey = '';
    _weeklyStayElapsed = Duration.zero;
    return true;
  }

  void _startWeeklyStayTimer() {
    if (_weeklyStayTimer != null) return;
    _queueWeeklyPresence(true);
    _weeklyStayTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      final auth = context.read<EnhancedAuthService>();
      if (_currentIndex != 1 || _appLifecycleState != AppLifecycleState.resumed ||
          auth.isGuest || auth.user?.uid != _weeklyStayUserId) {
        _stopWeeklyStayTimer(saveProgress: true);
        return;
      }
      if (_refreshWeeklyStayForNewDay()) setState(() {});
      _queueWeeklyPresence(true);
    });
  }

  void _stopWeeklyStayTimer({required bool saveProgress}) {
    final wasRunning = _weeklyStayTimer != null;
    _weeklyStayTimer?.cancel();
    _weeklyStayTimer = null;
    if (wasRunning && saveProgress) _queueWeeklyPresence(false);
  }

  WeeklyStayPlanState _weeklyStayPlanStateFromUserData(
      Map<String, dynamic>? userData) {
    final weeklyPlan =
        Map<String, dynamic>.from(userData?['weeklyStayPlan'] as Map? ?? {});
    final completedDayKeys =
        List<String>.from(weeklyPlan['completedDayKeys'] as List? ?? const []);
    final completedDays = math.min(7, completedDayKeys.length);
    return WeeklyStayPlanState(
      completedDays: completedDays,
      claimedToday: completedDayKeys.contains(_todayKey(DateTime.now())),
      completionBonusAwarded:
          weeklyPlan['completionBonusAwarded'] as bool? ?? false,
    );
  }

  Future<void> _claimWeeklyStayReward(
    BuildContext context,
    String userId,
    WeeklyStayPlanState planState,
  ) async {
    final auth = context.read<EnhancedAuthService>();
    if (_isWeeklyStayClaiming || _currentIndex != 1 || auth.isGuest ||
        auth.user?.uid != userId || _weeklyStayUserId != userId ||
        _weeklyStayElapsedDayKey != _todayKey(DateTime.now()) || planState.isCompleted) return;
    if (_weeklyStayElapsed < _weeklyStayTarget) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب أن تبقى داخل التطبيق 5 دقائق أولاً'),
        ),
      );
      return;
    }
    if (planState.claimedToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم استلام مكافأة اليوم بالفعل'),
        ),
      );
      return;
    }

    setState(() {
      _isWeeklyStayClaiming = true;
    });

    final result =
        await context.read<CoinService>().claimWeeklyStayReward(userId);

    if (!mounted) return;
    setState(() {
      _isWeeklyStayClaiming = false;
    });

    final message = result.success
        ? result.bonusGranted
            ? 'تم استلام ${result.awardedCoins} كوين. أنهيت الخطة الأسبوعية وربحت مكافأة 1000 كوين.'
            : 'تم استلام ${result.awardedCoins} كوين لليوم بنجاح.'
        : result.alreadyClaimedToday
            ? 'تم استلام مكافأة اليوم بالفعل.'
            : result.alreadyCompleted
                ? 'لقد أنهيت الخطة الأسبوعية بالفعل.'
                : 'تعذر استلام المكافأة حالياً.';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _buildWeeklyStatCard({required String title, required String value}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String _formatWeeklyDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }


  String _todayKey(DateTime value) => coinDayKey(value);

  Future<void> _clearSellerLikeNotifications() async {
    final currentUserId = context.read<EnhancedAuthService>().user?.uid;
    if (currentUserId == null) return;

    final query = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUserId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();

    final feedbackDocs = query.docs.where((d) {
      final type = d.data()['type'] as String?;
      return type == 'post_like' ||
          type == 'seller_follow' ||
          type == 'seller_rating' ||
          type == 'coin_received';
    }).toList()
      ..sort((a, b) {
        final aTs = a.data()['createdAt'];
        final bTs = b.data()['createdAt'];
        final aDate = aTs is Timestamp
            ? aTs.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = bTs is Timestamp
            ? bTs.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });

    if (feedbackDocs.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(_tr('لا توجد إشعارات جديدة', 'No new notifications'))),
      );
      return;
    }

    final batch = FirebaseFirestore.instance.batch();
    for (final doc in feedbackDocs) {
      final isRead = (doc.data()['isRead'] as bool?) ?? false;
      if (!isRead) {
        batch.update(doc.reference, {'isRead': true});
      }
    }
    await batch.commit();

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _tr('الإشعارات', 'Notifications'),
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  itemCount: feedbackDocs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final data = feedbackDocs[index].data();
                    final actor = data['actorName'] is String
                        ? data['actorName'] as String : _tr('مستخدم', 'User');
                    final message = switch (data['type']) {
                      'post_like' => _tr('$actor أعجب بمنشورك', '$actor liked your post'),
                      'seller_follow' => _tr('$actor بدأ بمتابعتك', '$actor started following you'),
                      'seller_rating' => _tr('$actor قيّمك ${data['rating']} من 5',
                          '$actor rated you ${data['rating']} out of 5'),
                      _ => (data['message'] as String?) ?? _tr('إشعار جديد', 'New notification'),
                    };
                    final rawTs = data['createdAt'];
                    final createdAt =
                        rawTs is Timestamp ? rawTs.toDate() : DateTime.now();

                    return ListTile(
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor:
                            Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(
                          _notificationIconForType(data['type'] as String?),
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      title: Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(_formatNotificationTime(createdAt)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _notificationIconForType(String? type) {
    switch (type) {
      case 'post_like':
        return Icons.thumb_up_alt_outlined;
      case 'seller_follow':
        return Icons.person_add_alt_1_outlined;
      case 'seller_rating':
        return Icons.star_outline;
      case 'coin_received':
        return Icons.toll_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  String _formatNotificationTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inMinutes < 1) {
      return _tr('الآن', 'now');
    }
    if (diff.inHours < 1) {
      return _tr('منذ ${diff.inMinutes} دقيقة', '${diff.inMinutes} min ago');
    }
    if (diff.inDays < 1) {
      return _tr('منذ ${diff.inHours} ساعة', '${diff.inHours} h ago');
    }
    return _tr('منذ ${diff.inDays} يوم', '${diff.inDays} d ago');
  }

  Future<bool> _setPostEngagement({
    required EngagementListingKind kind,
    required String id,
    required bool desired,
    required bool like,
  }) async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest || auth.user?.isAnonymous == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('سجّل الدخول أولاً', 'Please sign in first'))));
      return false;
    }
    try {
      final service = PostEngagementService();
      final result = like
          ? await service.setLiked(kind, id, desired)
          : await service.setSaved(kind, id, desired);
      if (!mounted || context.read<EnhancedAuthService>().user?.uid != uid) return false;
      if (kind == EngagementListingKind.product) {
        context.read<ProductService>().applyEngagementResult(id, uid, result,
          updateLike: like, updateSave: !like);
      }
      return (like ? result.liked : result.saved) == desired;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        like ? _tr('تعذر حفظ الإعجاب', 'Failed to save like')
             : _tr('تعذر حفظ المفضلة', 'Failed to save favorite'))));
      return false;
    }
  }

  Future<bool> _toggleProductSaved(Product product, bool desired) =>
      _setPostEngagement(kind: EngagementListingKind.product, id: product.id,
          desired: desired, like: false);

  Future<bool> _toggleProductLike(Product product, bool desired) =>
      _setPostEngagement(kind: EngagementListingKind.product, id: product.id,
          desired: desired, like: true);

  Future<bool> _toggleServiceSaved(Service service, bool desired) =>
      _setPostEngagement(kind: EngagementListingKind.service, id: service.id,
          desired: desired, like: false);

  Future<bool> _toggleServiceLike(Service service, bool desired) =>
      _setPostEngagement(kind: EngagementListingKind.service, id: service.id,
          desired: desired, like: true);

  Future<void> _showUploadDialog(BuildContext context) async {
    final authService = context.read<EnhancedAuthService>();
    if (authService.isGuest) {
      _showGuestUploadBlockDialog(context);
      return;
    }
    final isService = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => PublishTypePicker(
        arabic: _isArabic,
        onSelect: (service) => Navigator.pop(sheetContext, service),
      ),
    );
    if (!mounted || !context.mounted || isService == null) return;
    // Keep the existing authentication gate even if the session changed while
    // the type sheet was open.
    if (context.read<EnhancedAuthService>().isGuest) {
      _showGuestUploadBlockDialog(context);
      return;
    }
    if (isService) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ServicesPage()));
    } else {
      Navigator.of(context).pushNamed('/product-upload');
    }
  }

  double _productDiscoverScore(Product product) {
    final freshness = DiscoverRankingService.freshnessScore(
      product.createdAt ?? DateTime.now(),
    );
    final quality = DiscoverRankingService.qualityScore(
      imageCount: product.images.isNotEmpty
          ? product.images.length
          : (product.imageUrl.isNotEmpty ? 1 : 0),
      description: product.description,
      hasCity: product.city.trim().isNotEmpty,
      hasBrandOrName: product.brand.trim().isNotEmpty,
      filledAttributes:
          DiscoverRankingService.countFilledAttributes(product.attributes),
    );
    final engagement = DiscoverRankingService.engagementScore(
      viewCount: product.viewCount,
      likeCount: product.likeCount,
      savedCount: product.savedBy.length,
    );
    final rating = DiscoverRankingService.ratingScore(
      ratingAvg: product.rating,
      reviewCount: product.reviewCount,
    );

    return DiscoverRankingService.discoverScore(
      relevance: 50,
      freshness: freshness,
      quality: quality,
      engagement: engagement,
      rating: rating,
    );
  }

  double _serviceDiscoverScore(Service service) {
    final freshness = DiscoverRankingService.freshnessScore(service.postedAt);
    final quality = DiscoverRankingService.qualityScore(
      imageCount: service.images.length,
      description: service.description,
      hasCity: service.city.trim().isNotEmpty,
      hasBrandOrName: service.name.trim().isNotEmpty,
    );
    final engagement = DiscoverRankingService.engagementScore(
      viewCount: service.viewCount,
      likeCount: service.likeCount,
      savedCount: service.savedBy.length,
    );

    return DiscoverRankingService.discoverScore(
      relevance: 50,
      freshness: freshness,
      quality: quality,
      engagement: engagement,
      rating: DiscoverRankingService.ratingScore(ratingAvg: 0, reviewCount: 0),
    );
  }

}
