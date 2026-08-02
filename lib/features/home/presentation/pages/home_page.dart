import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/product_service.dart';
import '../../../../core/services/product_cleanup_service.dart';
import '../../../../core/services/discover_ranking_service.dart';
import '../../../../core/services/service_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../l10n/app_localizations.dart';
import '../widgets/discover_post_card.dart';
import '../widgets/admin_ad_banner.dart';
import '../../../account/presentation/pages/account_page.dart';
import '../../../chat/constants/chat_constants.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../product/widgets/expiring_products_notification.dart';
import '../../../services/presentation/pages/services_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';
import '../../../coins/pages/coin_wallet_page.dart';
import '../../../../core/services/coin_service.dart';

enum _DiscoverPriceFilter {
  all,
  under50,
  between50And200,
  above200,
}

enum _DiscoverTypeFilter {
  both,
  products,
  services,
}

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
  late ScrollController _scrollController;
  Timer? _weeklyStayTimer;
  Duration _weeklyStayElapsed = Duration.zero;
  String _weeklyStayElapsedDayKey = '';
  bool _isWeeklyStayClaiming = false;
  AppLifecycleState _appLifecycleState = AppLifecycleState.resumed;
  _DiscoverTypeFilter _typeFilter = _DiscoverTypeFilter.both;
  _DiscoverPriceFilter _priceFilter = _DiscoverPriceFilter.all;
  String? _cityFilter;
  int _discoverResultCount = 0;
  bool _showDiscoverAdBanner = true;

  // ── Spin wheel state ──────────────────────────────────────────────────────
  late AnimationController _spinController;
  late Animation<double> _spinAnimation;
  double _wheelRotation = 0;
  bool _isSpinning = false;
  bool _hasSpunToday = false;
  int? _lastWonCoins;
  bool _isCheckingSpinStatus = true;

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
          const AccountPage(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index == 2) {
            // Show dialog for Product or Service upload
            _showUploadDialog(context);
          } else {
            setState(() {
              _currentIndex = index;
            });
            _syncWeeklyStayTimer();
            if (index == 1) {
              final uid = context.read<EnhancedAuthService>().user?.uid;
              if (uid != null) _checkSpinStatus(uid);
            }
          }
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home),
            label: l10n.discover,
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.card_giftcard),
            label: 'اربح',
          ),
          BottomNavigationBarItem(
            icon: Icon(
              Icons.add_circle,
              size: 36,
            ),
            label: '',
          ),
          BottomNavigationBarItem(
            icon: _buildMessagesTabIcon(currentUserId),
            label: _tr('الرسائل', 'Messages'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person),
            label: l10n.account,
          ),
        ],
      ),
    );
  }

  Widget _buildGewinnePage(BuildContext context) {
    final currentUserId = context.watch<EnhancedAuthService>().user?.uid;

    return Scaffold(
      appBar: CustomAppBar(title: 'اربح'),
      body: currentUserId == null
          ? Center(
              child: Text(
                'سجل الدخول لتدوير عجلة الحظ',
                style: AppTextStyles.bodyLarge,
              ),
            )
          : _isCheckingSpinStatus
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: Column(
                    children: [
                      // ── Header ──────────────────────────────────────────
                      Text(
                        'عجلة الحظ اليومية',
                        style: AppTextStyles.titleLarge.copyWith(
                          fontWeight: FontWeight.w900,
                          fontSize: 26,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'أدِر العجلة مرة واحدة كل يوم واربح كوينز',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: Colors.grey,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 36),

                      // ── Wheel + pointer ──────────────────────────────────
                      Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: AnimatedBuilder(
                              animation: _spinController,
                              builder: (_, __) => CustomPaint(
                                size: const Size(300, 300),
                                painter: _SpinWheelPainter(
                                  rotation: _wheelRotation,
                                  segments: _kWheelSegments,
                                ),
                              ),
                            ),
                          ),
                          // Pointer arrow at top centre
                          Container(
                            width: 28,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(6),
                                bottomRight: Radius.circular(6),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.arrow_drop_down,
                              color: Colors.red,
                              size: 34,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // ── Status / result banner ───────────────────────────
                      if (_hasSpunToday)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.toll,
                                  color: Color(0xFFF97316), size: 22),
                              const SizedBox(width: 8),
                              Text(
                                _lastWonCoins != null
                                    ? 'ربحت $_lastWonCoins كوين اليوم! 🎉'
                                    : 'لقد دورت العجلة اليوم. عد غداً!',
                                style: AppTextStyles.titleSmall.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),

                      // ── Spin button ──────────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _hasSpunToday || _isSpinning
                              ? null
                              : () => _doSpin(currentUserId),
                          icon: _isSpinning
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.casino),
                          label: Text(
                            _hasSpunToday
                                ? 'عد غداً للتدوير مجدداً'
                                : _isSpinning
                                    ? 'جاري التدوير...'
                                    : 'أدِر العجلة',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor:
                                AppColors.primary.withValues(alpha: 0.35),
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: AppTextStyles.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // ── Prize legend ─────────────────────────────────────
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.20),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الجوائز المتاحة',
                              style: AppTextStyles.titleSmall.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _kWheelSegments.map((s) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: s.color.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: s.color.withValues(alpha: 0.50)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        s.coins >= 500
                                            ? Icons.stars
                                            : Icons.toll,
                                        size: 14,
                                        color: s.color,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${s.coins} كوين',
                                        style: TextStyle(
                                          color: s.color,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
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

  Widget _buildDiscoverPage(BuildContext context, AppLocalizations l10n) {
    final currentUserId = context.read<EnhancedAuthService>().user?.uid;
    final appUser = context.watch<EnhancedAuthService>().appUser;
    final viewerLat = appUser?.homeAddress1Lat ?? appUser?.homeAddress2Lat;
    final viewerLng = appUser?.homeAddress1Lng ?? appUser?.homeAddress2Lng;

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
          _buildDiscoverFilterBar(),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _tr('عدد النتائج: $_discoverResultCount',
                    'Results: $_discoverResultCount'),
                style: AppTextStyles.bodySmall.copyWith(
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          // Products Grid
          Expanded(
            child: Consumer<ProductService>(
              builder: (context, productService, _) {
                if (productService.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                var products = productService.products;

                return StreamBuilder<List<Service>>(
                  stream: _serviceService.streamServices(),
                  builder: (context, serviceSnapshot) {
                    if (serviceSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final services = serviceSnapshot.data ?? <Service>[];

                    // Combine services and products into a single list
                    final List<Object> combinedItems = [
                      ...services,
                      ...products,
                    ];

                    final filteredItems = combinedItems.where((item) {
                      if (!_matchesSearchFilter(item)) {
                        return false;
                      }
                      if (!_matchesTypeFilter(item)) {
                        return false;
                      }
                      if (!_matchesPriceFilter(item)) {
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
                      if (boostA != boostB) {
                        return boostB ? 1 : -1;
                      }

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
                      return scoreB.compareTo(scoreA);
                    });

                    if (_discoverResultCount != filteredItems.length) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          setState(() {
                            _discoverResultCount = filteredItems.length;
                          });
                        }
                      });
                    }

                    if (filteredItems.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.shopping_bag_outlined,
                              size: 64,
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _tr('لا توجد منتجات أو خدمات بعد',
                                  'No products or services found'),
                              style: AppTextStyles.titleMedium.copyWith(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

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
                            SliverPadding(
                              padding: const EdgeInsets.all(16),
                              sliver: SliverGrid(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: 0.72,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final item = filteredItems[index];

                                    if (item is Service) {
                                      if (currentUserId != null) {
                                        item.isFavorite = item.savedBy
                                            .contains(currentUserId);
                                        item.isLiked = item.likedBy
                                            .contains(currentUserId);
                                      }
                                      return DiscoverPostCard(
                                        service: item,
                                        distanceKm: _distanceKm(
                                          fromLat: viewerLat,
                                          fromLng: viewerLng,
                                          toLat: item.locationLat,
                                          toLng: item.locationLng,
                                        ),
                                        onTap: () {
                                          _incrementServiceViewCount(item.id);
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
                                    if (currentUserId != null) {
                                      product.isFavorite = product.savedBy
                                          .contains(currentUserId);
                                      product.isLiked = product.likedBy
                                          .contains(currentUserId);
                                    }
                                    return DiscoverPostCard(
                                      product: product,
                                      distanceKm: _distanceKm(
                                        fromLat: viewerLat,
                                        fromLng: viewerLng,
                                        toLat: product.locationLat,
                                        toLng: product.locationLng,
                                      ),
                                      onTap: () {
                                        _incrementProductViewCount(product.id);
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

  Widget _buildDiscoverFilterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            SizedBox(
              width: 145,
              height: 32,
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: _tr('بحث', 'Suchen'),
                  hintStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context)
                        .colorScheme
                        .outline
                        .withValues(alpha: 0.85),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    size: 14,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  prefixIconConstraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  suffixIcon: _searchController.text.trim().isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            size: 14,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Theme.of(context)
                          .colorScheme
                          .outline
                          .withValues(alpha: 0.85),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
            const SizedBox(width: 6),
            _buildSmallFilterButton(
              label: _typeFilterLabel(),
              icon: Icons.widgets_outlined,
              onTap: _pickTypeFilter,
            ),
            const SizedBox(width: 6),
            _buildSmallFilterButton(
              label: _cityFilterLabel(),
              icon: Icons.location_city_outlined,
              onTap: _pickCityFilter,
            ),
            const SizedBox(width: 6),
            _buildSmallFilterButton(
              label: _priceFilterLabel(),
              icon: Icons.attach_money,
              onTap: _pickPriceFilter,
            ),
            const SizedBox(width: 6),
            _buildSmallFilterButton(
              label: _tr('إعادة ضبط', 'Reset'),
              icon: Icons.restart_alt,
              onTap: _resetDiscoverFilters,
            ),
          ],
        ),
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
        minimumSize: const Size(0, 32),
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

  String _typeFilterLabel() {
    switch (_typeFilter) {
      case _DiscoverTypeFilter.both:
        return _tr('منتجات أو خدمات', 'Produkte oder Dienste');
      case _DiscoverTypeFilter.products:
        return _tr('النوع: منتجات', 'Typ: Produkte');
      case _DiscoverTypeFilter.services:
        return _tr('النوع: خدمات', 'Typ: Dienste');
    }
  }

  String _cityFilterLabel() {
    if (_cityFilter == null || _cityFilter!.isEmpty) {
      return _tr('المدينة', 'Stadt');
    }
    final display = _cityDisplayName(_cityFilter!);
    return _tr('المدينة: $display', 'Stadt: $display');
  }

  String _priceFilterLabel() {
    switch (_priceFilter) {
      case _DiscoverPriceFilter.all:
        return _tr('السعر', 'Preis');
      case _DiscoverPriceFilter.under50:
        return _tr('السعر < 50', 'Preis < 50');
      case _DiscoverPriceFilter.between50And200:
        return _tr('السعر 50-200', 'Preis 50-200');
      case _DiscoverPriceFilter.above200:
        return _tr('السعر > 200', 'Preis > 200');
    }
  }

  Future<void> _pickTypeFilter() async {
    final selected = await showMenu<_DiscoverTypeFilter>(
      context: context,
      position: const RelativeRect.fromLTRB(100, 160, 16, 0),
      items: [
        PopupMenuItem(
          value: _DiscoverTypeFilter.both,
          child: Text(_tr('منتجات أو خدمات', 'Produkte oder Dienste')),
        ),
        PopupMenuItem(
          value: _DiscoverTypeFilter.products,
          child: Text(_tr('منتجات فقط', 'Nur Produkte')),
        ),
        PopupMenuItem(
          value: _DiscoverTypeFilter.services,
          child: Text(_tr('خدمات فقط', 'Nur Dienste')),
        ),
      ],
    );

    if (selected == null) return;
    setState(() {
      _typeFilter = selected;
    });
  }

  Future<void> _pickPriceFilter() async {
    final selected = await showMenu<_DiscoverPriceFilter>(
      context: context,
      position: const RelativeRect.fromLTRB(210, 160, 16, 0),
      items: [
        PopupMenuItem(
          value: _DiscoverPriceFilter.all,
          child: Text(_tr('بدون حد للسعر', 'Kein Preislimit')),
        ),
        PopupMenuItem(
          value: _DiscoverPriceFilter.under50,
          child: Text(_tr('أقل من 50', 'Unter 50')),
        ),
        PopupMenuItem(
          value: _DiscoverPriceFilter.between50And200,
          child: Text(_tr('من 50 إلى 200', '50 bis 200')),
        ),
        PopupMenuItem(
          value: _DiscoverPriceFilter.above200,
          child: Text(_tr('أكثر من 200', 'Mehr als 200')),
        ),
      ],
    );

    if (selected == null) return;
    setState(() {
      _priceFilter = selected;
    });
  }

  Future<void> _pickCityFilter() async {
    final productService = context.read<ProductService>();
    final services = await _serviceService.streamServices().first;

    final citiesSet = <String>{};
    for (final p in productService.products) {
      final c = p.city.trim();
      if (c.isNotEmpty) citiesSet.add(c);
    }
    for (final s in services) {
      final c = s.city.trim();
      if (c.isNotEmpty) citiesSet.add(c);
    }
    final cities = citiesSet.toList()..sort();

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
                    _tr('اختر مدينة', 'Stadt wählen'),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                if (_cityFilter != null)
                  ListTile(
                    leading: const Icon(Icons.clear, color: Colors.red),
                    title: Text(_tr('مسح التصفية', 'Filter löschen'),
                        style: const TextStyle(color: Colors.red)),
                    onTap: () => Navigator.pop(context, '__clear__'),
                  ),
                if (cities.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                        _tr('لا توجد مدن متاحة', 'Keine Städte verfügbar')),
                  ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: cities.length,
                    itemBuilder: (context, index) {
                      final city = cities[index];
                      final isSelected = _cityFilter == city;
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

    if (result == null) return;

    setState(() {
      if (result == '__clear__') {
        _cityFilter = null;
      } else {
        _cityFilter = result;
      }
    });
  }

  bool _matchesTypeFilter(Object item) {
    switch (_typeFilter) {
      case _DiscoverTypeFilter.both:
        return true;
      case _DiscoverTypeFilter.products:
        return item is Product;
      case _DiscoverTypeFilter.services:
        return item is Service;
    }
  }

  double? _itemPrice(Object item) {
    if (item is Product) {
      return item.price;
    }
    final salary = (item as Service).salary.trim();
    if (salary.isEmpty) {
      return null;
    }
    final numeric = salary.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(numeric);
  }

  bool _matchesPriceFilter(Object item) {
    if (_priceFilter == _DiscoverPriceFilter.all) {
      return true;
    }
    final value = _itemPrice(item);
    if (value == null) {
      return false;
    }
    switch (_priceFilter) {
      case _DiscoverPriceFilter.all:
        return true;
      case _DiscoverPriceFilter.under50:
        return value < 50;
      case _DiscoverPriceFilter.between50And200:
        return value >= 50 && value <= 200;
      case _DiscoverPriceFilter.above200:
        return value > 200;
    }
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
    return _cityToArabic[raw.trim().toLowerCase()] ?? raw;
  }

  String _normalizeCity(String raw) {
    return raw.trim().toLowerCase();
  }

  bool _matchesCityFilter(Object item) {
    if (_cityFilter == null || _cityFilter!.trim().isEmpty) {
      return true;
    }
    final city = item is Product ? item.city : (item as Service).city;
    final selected = _normalizeCity(_cityFilter!);
    return _normalizeCity(city) == selected;
  }

  void _resetDiscoverFilters() {
    setState(() {
      _typeFilter = _DiscoverTypeFilter.both;
      _priceFilter = _DiscoverPriceFilter.all;
      _cityFilter = null;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController = TextEditingController();
    _scrollController = ScrollController();
    _itemsToShow = ValueNotifier(24);
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _spinAnimation = const AlwaysStoppedAnimation(0.0);
    _spinController.addListener(() {
      if (mounted) setState(() => _wheelRotation = _spinAnimation.value);
    });
    HomePage.switchTab.addListener(_onSwitchTab);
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
    }
  }

  @override
  void dispose() {
    HomePage.switchTab.removeListener(_onSwitchTab);
    WidgetsBinding.instance.removeObserver(this);
    _stopWeeklyStayTimer(saveProgress: true);
    _searchController.dispose();
    _scrollController.dispose();
    _itemsToShow.dispose();
    _spinController.dispose();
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
    if (userId == null) return;
    final coinService = context.read<CoinService>();
    await coinService.initReferral(userId: userId);
    await coinService.loadUserCoins(userId);
    await coinService.tryDailyLoginReward(userId);
    await _loadWeeklyStayElapsed(userId);
    _checkSpinStatus(userId);
  }

  Future<void> _loadWeeklyStayElapsed(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final todayKey = _todayKey(DateTime.now());
    final storedDayKey = prefs.getString('weekly_stay_elapsed_day_$userId');
    final storedSeconds = storedDayKey == todayKey
        ? (prefs.getInt('weekly_stay_elapsed_seconds_$userId') ?? 0)
        : 0;
    if (!mounted) return;
    setState(() {
      _weeklyStayElapsedDayKey = todayKey;
      _weeklyStayElapsed = Duration(
          seconds: math.min(storedSeconds, _weeklyStayTarget.inSeconds));
    });
    _syncWeeklyStayTimer();
  }

  Future<void> _persistWeeklyStayElapsed() async {
    final userId = context.read<EnhancedAuthService>().user?.uid;
    if (userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'weekly_stay_elapsed_day_$userId',
      _weeklyStayElapsedDayKey.isEmpty
          ? _todayKey(DateTime.now())
          : _weeklyStayElapsedDayKey,
    );
    await prefs.setInt(
      'weekly_stay_elapsed_seconds_$userId',
      math.min(_weeklyStayElapsed.inSeconds, _weeklyStayTarget.inSeconds),
    );
  }

  void _syncWeeklyStayTimer() {
    if (!_refreshWeeklyStayForNewDay()) {
      final hasUser = context.read<EnhancedAuthService>().user?.uid != null;
      final isRewardsTabActive = _currentIndex == 1;
      final shouldRun = mounted &&
          hasUser &&
          isRewardsTabActive &&
          _appLifecycleState == AppLifecycleState.resumed &&
          _weeklyStayElapsed < _weeklyStayTarget;
      if (shouldRun) {
        _startWeeklyStayTimer();
      } else {
        _stopWeeklyStayTimer(saveProgress: true);
      }
      return;
    }

    if (mounted) {
      setState(() {});
    }
    _syncWeeklyStayTimer();
  }

  bool _refreshWeeklyStayForNewDay() {
    final todayKey = _todayKey(DateTime.now());
    if (_weeklyStayElapsedDayKey == todayKey) {
      return false;
    }
    _weeklyStayElapsedDayKey = todayKey;
    _weeklyStayElapsed = Duration.zero;
    _persistWeeklyStayElapsed();
    return true;
  }

  void _startWeeklyStayTimer() {
    if (_weeklyStayTimer != null) return;
    _weeklyStayTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_refreshWeeklyStayForNewDay()) {
        setState(() {});
      }

      final nextElapsed = _weeklyStayElapsed + const Duration(seconds: 1);
      if (nextElapsed >= _weeklyStayTarget) {
        setState(() {
          _weeklyStayElapsed = _weeklyStayTarget;
        });
        _persistWeeklyStayElapsed();
        _stopWeeklyStayTimer(saveProgress: false);
        return;
      }

      setState(() {
        _weeklyStayElapsed = nextElapsed;
      });
      if (_weeklyStayElapsed.inSeconds % 15 == 0) {
        _persistWeeklyStayElapsed();
      }
    });
  }

  void _stopWeeklyStayTimer({required bool saveProgress}) {
    _weeklyStayTimer?.cancel();
    _weeklyStayTimer = null;
    if (saveProgress) {
      _persistWeeklyStayElapsed();
    }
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

  // ── Spin-wheel helpers ────────────────────────────────────────────────

  Future<void> _checkSpinStatus(String userId) async {
    if (!mounted) return;
    setState(() => _isCheckingSpinStatus = true);
    final prefs = await SharedPreferences.getInstance();
    final key = 'daily_spin_$userId';
    final today = DateTime.now();
    final lastStr = prefs.getString(key);
    bool spunToday = false;
    if (lastStr != null) {
      final last = DateTime.parse(lastStr);
      spunToday = last.year == today.year &&
          last.month == today.month &&
          last.day == today.day;
    }
    if (mounted) {
      setState(() {
        _hasSpunToday = spunToday;
        if (!spunToday) _lastWonCoins = null;
        _isCheckingSpinStatus = false;
      });
    }
  }

  Future<void> _doSpin(String userId) async {
    if (_isSpinning || _hasSpunToday) return;

    const segments = CoinRewards.spinWheelSegments;
    final n = segments.length;
    final segmentAngle = 2 * math.pi / n;
    final rand = math.Random();
    final targetSegment = rand.nextInt(n);

    // Calculate landing angle so the target segment's centre sits under pointer
    double landingAngle = -(targetSegment + 0.5) * segmentAngle;
    landingAngle = landingAngle % (2 * math.pi);
    if (landingAngle < 0) landingAngle += 2 * math.pi;

    final currentMod = _wheelRotation % (2 * math.pi);
    double delta = landingAngle - currentMod;
    if (delta <= 0.001) delta += 2 * math.pi;

    final extraSpins = (5 + rand.nextInt(3)) * 2 * math.pi;
    final targetAngle = _wheelRotation + extraSpins + delta;

    setState(() => _isSpinning = true);

    _spinAnimation = Tween<double>(
      begin: _wheelRotation,
      end: targetAngle,
    ).animate(CurvedAnimation(
      parent: _spinController,
      curve: Curves.easeOut,
    ));

    _spinController.reset();
    await _spinController.forward();

    _wheelRotation = targetAngle;

    final coinsWon = segments[targetSegment];
    final result =
        await context.read<CoinService>().spinDailyWheel(userId, coinsWon);

    if (!mounted) return;
    setState(() {
      _isSpinning = false;
      _hasSpunToday = result.success || result.alreadySpunToday;
      if (result.success) _lastWonCoins = result.coinsWon;
    });

    if (result.success) {
      _showSpinWinDialog(result.coinsWon);
    }
  }

  void _showSpinWinDialog(int coins) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.monetization_on,
                color: Color(0xFFF97316), size: 72),
            const SizedBox(height: 12),
            Text(
              'مبروك! 🎉',
              style: AppTextStyles.titleLarge
                  .copyWith(fontWeight: FontWeight.w900),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'ربحت $coins كوين',
              style: AppTextStyles.titleMedium.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'عد غداً للحصول على فرصة جديدة!',
              style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('شكراً'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _todayKey(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  }

  Future<void> _clearSellerLikeNotifications() async {
    final currentUserId = context.read<EnhancedAuthService>().user?.uid;
    if (currentUserId == null) return;

    final query = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUserId)
        .collection('notifications')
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
                    final message = (data['message'] as String?) ??
                        _tr('إشعار جديد', 'New notification');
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

  Future<void> _incrementProductViewCount(String productId) async {
    try {
      final ref =
          FirebaseFirestore.instance.collection('products').doc(productId);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;

        final data = snap.data() ?? <String, dynamic>{};
        final nextViews = ((data['viewCount'] as num?)?.toInt() ?? 0) + 1;
        final likes = (data['likeCount'] as num?)?.toInt() ?? 0;
        final savedCount = (data['savedBy'] as List?)?.length ?? 0;
        final engagementScore = DiscoverRankingService.engagementScore(
          viewCount: nextViews,
          likeCount: likes,
          savedCount: savedCount,
        );
        final discoverScore = _discoverScoreFromProductMap(
          data,
          engagementOverride: engagementScore,
        );

        tx.update(ref, {
          'viewCount': nextViews,
          'engagementScore': engagementScore,
          'discoverScore': discoverScore,
        });
      });
    } catch (e) {
      print('Error incrementing product view count: $e');
    }
  }

  Future<void> _incrementServiceViewCount(String serviceId) async {
    try {
      final ref =
          FirebaseFirestore.instance.collection('services').doc(serviceId);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;

        final data = snap.data() ?? <String, dynamic>{};
        final nextViews = ((data['viewCount'] as num?)?.toInt() ?? 0) + 1;
        final likes = (data['likeCount'] as num?)?.toInt() ?? 0;
        final savedCount = (data['savedBy'] as List?)?.length ?? 0;
        final engagementScore = DiscoverRankingService.engagementScore(
          viewCount: nextViews,
          likeCount: likes,
          savedCount: savedCount,
        );
        final discoverScore = _discoverScoreFromServiceMap(
          data,
          engagementOverride: engagementScore,
        );

        tx.update(ref, {
          'viewCount': nextViews,
          'engagementScore': engagementScore,
          'discoverScore': discoverScore,
        });
      });
    } catch (e) {
      print('Error incrementing service view count: $e');
    }
  }

  Future<bool> _toggleProductSaved(Product product, bool isFavorite) async {
    final auth = context.read<EnhancedAuthService>();
    final userId = auth.user?.uid;
    if (userId == null) return false;

    try {
      final postRef =
          FirebaseFirestore.instance.collection('products').doc(product.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) {
          throw Exception('Post not found');
        }

        final data = snap.data() ?? <String, dynamic>{};
        final savedBy = List<String>.from(
            data['savedBy'] as List? ?? data['likedBy'] as List? ?? const []);

        var changed = false;
        if (isFavorite && !savedBy.contains(userId)) {
          savedBy.add(userId);
          changed = true;
        } else if (!isFavorite && savedBy.contains(userId)) {
          savedBy.remove(userId);
          changed = true;
        }

        if (changed) {
          tx.update(postRef, {
            'savedBy': savedBy,
          });
        }
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${_tr('تعذر حفظ الإعجاب', 'Failed to save like')}: $e')),
      );
      return false;
    }
  }

  Future<bool> _toggleProductLike(Product product, bool isLiked) async {
    final auth = context.read<EnhancedAuthService>();
    final likerId = auth.user?.uid;
    if (likerId == null) return false;

    try {
      final postRef =
          FirebaseFirestore.instance.collection('products').doc(product.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) {
          throw Exception('Post not found');
        }

        final data = snap.data() ?? <String, dynamic>{};
        final likedBy = List<String>.from(data['likedBy'] as List? ?? const []);
        final ownerId = (data['sellerId'] as String?) ?? product.sellerId ?? '';
        final likerName = auth.appUser?.name?.trim().isNotEmpty == true
            ? auth.appUser!.name!.trim()
            : (auth.user?.displayName?.trim().isNotEmpty == true
                ? auth.user!.displayName!.trim()
                : _tr('مستخدم', 'User'));

        var changed = false;
        if (isLiked && !likedBy.contains(likerId)) {
          likedBy.add(likerId);
          changed = true;
        } else if (!isLiked && likedBy.contains(likerId)) {
          likedBy.remove(likerId);
          changed = true;
        }

        if (changed) {
          tx.update(postRef, {
            'likedBy': likedBy,
            'likeCount': likedBy.length,
            'hasNewLikesForSeller': isLiked,
            'engagementScore': DiscoverRankingService.engagementScore(
              viewCount: (data['viewCount'] as num?)?.toInt() ?? 0,
              likeCount: likedBy.length,
              savedCount: (data['savedBy'] as List?)?.length ?? 0,
            ),
            'discoverScore': _discoverScoreFromProductMap(
              data,
              likeCountOverride: likedBy.length,
            ),
          });

          if (isLiked && ownerId.isNotEmpty && ownerId != likerId) {
            final notifRef = FirebaseFirestore.instance
                .collection('users')
                .doc(ownerId)
                .collection('notifications')
                .doc();

            tx.set(notifRef, {
              'type': 'post_like',
              'message':
                  '$likerName ${_tr('أعجب بمنشورك', 'hat dein Post gelikt')}',
              'actorId': likerId,
              'actorName': likerName,
              'postId': product.id,
              'postType': 'product',
              'postTitle': product.name,
              'isRead': false,
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        }
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${_tr('تعذر حفظ الإعجاب', 'Failed to save like')}: $e')),
      );
      return false;
    }
  }

  Future<bool> _toggleServiceSaved(Service service, bool isFavorite) async {
    final auth = context.read<EnhancedAuthService>();
    final userId = auth.user?.uid;
    if (userId == null) return false;

    try {
      final postRef =
          FirebaseFirestore.instance.collection('services').doc(service.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) {
          throw Exception('Service not found');
        }

        final data = snap.data() ?? <String, dynamic>{};
        final savedBy = List<String>.from(
            data['savedBy'] as List? ?? data['likedBy'] as List? ?? const []);

        var changed = false;
        if (isFavorite && !savedBy.contains(userId)) {
          savedBy.add(userId);
          changed = true;
        } else if (!isFavorite && savedBy.contains(userId)) {
          savedBy.remove(userId);
          changed = true;
        }

        if (changed) {
          tx.update(postRef, {
            'savedBy': savedBy,
          });
        }
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${_tr('تعذر حفظ العنصر', 'Failed to save item')}: $e')),
      );
      return false;
    }
  }

  Future<bool> _toggleServiceLike(Service service, bool isLiked) async {
    final auth = context.read<EnhancedAuthService>();
    final likerId = auth.user?.uid;
    if (likerId == null) return false;

    try {
      final postRef =
          FirebaseFirestore.instance.collection('services').doc(service.id);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(postRef);
        if (!snap.exists) {
          throw Exception('Service not found');
        }

        final data = snap.data() ?? <String, dynamic>{};
        final likedBy = List<String>.from(data['likedBy'] as List? ?? const []);
        final ownerId = (data['ownerId'] as String?) ?? service.ownerId;
        final likerName = auth.appUser?.name?.trim().isNotEmpty == true
            ? auth.appUser!.name!.trim()
            : (auth.user?.displayName?.trim().isNotEmpty == true
                ? auth.user!.displayName!.trim()
                : _tr('مستخدم', 'User'));

        var changed = false;
        if (isLiked && !likedBy.contains(likerId)) {
          likedBy.add(likerId);
          changed = true;
        } else if (!isLiked && likedBy.contains(likerId)) {
          likedBy.remove(likerId);
          changed = true;
        }

        if (changed) {
          tx.update(postRef, {
            'likedBy': likedBy,
            'likeCount': likedBy.length,
            'hasNewLikesForSeller': isLiked,
            'engagementScore': DiscoverRankingService.engagementScore(
              viewCount: (data['viewCount'] as num?)?.toInt() ?? 0,
              likeCount: likedBy.length,
              savedCount: (data['savedBy'] as List?)?.length ?? 0,
            ),
            'discoverScore': _discoverScoreFromServiceMap(
              data,
              likeCountOverride: likedBy.length,
            ),
          });

          if (isLiked && ownerId.isNotEmpty && ownerId != likerId) {
            final notifRef = FirebaseFirestore.instance
                .collection('users')
                .doc(ownerId)
                .collection('notifications')
                .doc();

            tx.set(notifRef, {
              'type': 'post_like',
              'message':
                  '$likerName ${_tr('أعجب بمنشورك', 'hat dein Post gelikt')}',
              'actorId': likerId,
              'actorName': likerName,
              'postId': service.id,
              'postType': 'service',
              'postTitle': service.title,
              'isRead': false,
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        }
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${_tr('تعذر حفظ الإعجاب', 'Failed to save like')}: $e')),
      );
      return false;
    }
  }

  void _showUploadDialog(BuildContext context) {
    final authService = context.read<EnhancedAuthService>();
    final isGuest = authService.isGuest;

    if (isGuest) {
      _showGuestUploadBlockDialog(context);
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _tr('ماذا تريد ان تضيف؟', 'What do you want to add?'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
            // Product Option
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/product-upload');
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.shopping_bag,
                          color: Colors.blue, size: 32),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tr('منتج', 'Product'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _tr('سيظهر في قسم اكتشف',
                                'Will appear in Discover'),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios,
                        size: 16, color: Colors.grey.shade600),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Service Option
            GestureDetector(
              onTap: () {
                Navigator.of(context, rootNavigator: true).pop();
                Future.microtask(() {
                  if (!mounted) return;
                  Navigator.of(this.context).push(
                    MaterialPageRoute(
                      builder: (context) => const ServicesPage(),
                    ),
                  );
                });
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.purple.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.build,
                          color: Colors.purple, size: 32),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tr('خدمة', 'Service'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _tr('سيظهر في قسم الخدمات',
                                'Will appear in Services'),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios,
                        size: 16, color: Colors.grey.shade600),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  double? _distanceKm({
    required double? fromLat,
    required double? fromLng,
    required double? toLat,
    required double? toLng,
  }) {
    if (fromLat == null || fromLng == null || toLat == null || toLng == null) {
      return null;
    }

    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(toLat - fromLat);
    final dLng = _degToRad(toLng - fromLng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(fromLat)) *
            math.cos(_degToRad(toLat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double deg) => deg * math.pi / 180;

  double _productDiscoverScore(Product product) {
    if (product.discoverScore > 0) return product.discoverScore;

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
      relevance: product.relevanceScore,
      freshness: freshness,
      quality: quality,
      engagement: engagement,
      rating: rating,
    );
  }

  double _serviceDiscoverScore(Service service) {
    if (service.discoverScore > 0) return service.discoverScore;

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
      relevance: service.relevanceScore,
      freshness: freshness,
      quality: quality,
      engagement: engagement,
      rating: service.ratingScore,
    );
  }

  double _discoverScoreFromProductMap(
    Map<String, dynamic> data, {
    int? likeCountOverride,
    double? engagementOverride,
  }) {
    final createdAtRaw = data['createdAt'];
    final createdAt = createdAtRaw is Timestamp
        ? createdAtRaw.toDate()
        : (createdAtRaw is String
            ? DateTime.tryParse(createdAtRaw) ?? DateTime.now()
            : DateTime.now());
    final description = (data['description'] as String?) ?? '';
    final images = (data['images'] as List?)?.length ?? 0;
    final imageUrl = (data['imageUrl'] as String?) ?? '';
    final city = (data['city'] as String?) ?? '';
    final brand = (data['brand'] as String?) ?? '';
    final attributes = data['attributes'] as Map<String, dynamic>?;
    final rating = (data['rating'] as num?)?.toDouble() ?? 0;
    final reviewCount = (data['reviewCount'] as num?)?.toInt() ?? 0;
    final viewCount = (data['viewCount'] as num?)?.toInt() ?? 0;
    final likeCount =
        likeCountOverride ?? (data['likeCount'] as num?)?.toInt() ?? 0;
    final savedCount = (data['savedBy'] as List?)?.length ?? 0;

    final freshness = DiscoverRankingService.freshnessScore(createdAt);
    final quality = DiscoverRankingService.qualityScore(
      imageCount: images > 0 ? images : (imageUrl.isNotEmpty ? 1 : 0),
      description: description,
      hasCity: city.trim().isNotEmpty,
      hasBrandOrName: brand.trim().isNotEmpty,
      filledAttributes:
          DiscoverRankingService.countFilledAttributes(attributes),
    );
    final engagement = engagementOverride ??
        DiscoverRankingService.engagementScore(
          viewCount: viewCount,
          likeCount: likeCount,
          savedCount: savedCount,
        );
    final ratingScore = DiscoverRankingService.ratingScore(
      ratingAvg: rating,
      reviewCount: reviewCount,
    );
    final relevance = (data['relevanceScore'] as num?)?.toDouble() ?? 50;

    return DiscoverRankingService.discoverScore(
      relevance: relevance,
      freshness: freshness,
      quality: quality,
      engagement: engagement,
      rating: ratingScore,
    );
  }

  double _discoverScoreFromServiceMap(
    Map<String, dynamic> data, {
    int? likeCountOverride,
    double? engagementOverride,
  }) {
    final postedAtRaw = data['postedAt'];
    final postedAt = postedAtRaw is Timestamp
        ? postedAtRaw.toDate()
        : (postedAtRaw is String
            ? DateTime.tryParse(postedAtRaw) ?? DateTime.now()
            : DateTime.now());
    final description = (data['description'] as String?) ?? '';
    final images = (data['images'] as List?)?.length ?? 0;
    final city = (data['city'] as String?) ?? '';
    final name = (data['name'] as String?) ?? '';
    final viewCount = (data['viewCount'] as num?)?.toInt() ?? 0;
    final likeCount =
        likeCountOverride ?? (data['likeCount'] as num?)?.toInt() ?? 0;
    final savedCount = (data['savedBy'] as List?)?.length ?? 0;
    final relevance = (data['relevanceScore'] as num?)?.toDouble() ?? 50;

    final freshness = DiscoverRankingService.freshnessScore(postedAt);
    final quality = DiscoverRankingService.qualityScore(
      imageCount: images,
      description: description,
      hasCity: city.trim().isNotEmpty,
      hasBrandOrName: name.trim().isNotEmpty,
    );
    final engagement = engagementOverride ??
        DiscoverRankingService.engagementScore(
          viewCount: viewCount,
          likeCount: likeCount,
          savedCount: savedCount,
        );
    final rating = (data['ratingScore'] as num?)?.toDouble() ?? 0;

    return DiscoverRankingService.discoverScore(
      relevance: relevance,
      freshness: freshness,
      quality: quality,
      engagement: engagement,
      rating: rating,
    );
  }
}

// ── Spin-wheel data & painter ─────────────────────────────────────────────────

class _WheelSegmentData {
  final int coins;
  final Color color;

  const _WheelSegmentData({required this.coins, required this.color});
}

const List<_WheelSegmentData> _kWheelSegments = [
  _WheelSegmentData(coins: 10, color: Color(0xFFF59E0B)),
  _WheelSegmentData(coins: 50, color: Color(0xFF3B82F6)),
  _WheelSegmentData(coins: 25, color: Color(0xFF10B981)),
  _WheelSegmentData(coins: 10, color: Color(0xFFEC4899)),
  _WheelSegmentData(coins: 100, color: Color(0xFF8B5CF6)),
  _WheelSegmentData(coins: 25, color: Color(0xFF06B6D4)),
  _WheelSegmentData(coins: 10, color: Color(0xFFEF4444)),
  _WheelSegmentData(coins: 500, color: Color(0xFFFFD700)),
];

class _SpinWheelPainter extends CustomPainter {
  final double rotation;
  final List<_WheelSegmentData> segments;

  const _SpinWheelPainter({required this.rotation, required this.segments});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final n = segments.length;
    final segAngle = 2 * math.pi / n;

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (int i = 0; i < n; i++) {
      final startAngle = rotation - math.pi / 2 + i * segAngle;

      // Fill segment
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        segAngle,
        true,
        Paint()..color = segments[i].color,
      );

      // Separator line
      final lineEnd = Offset(
        center.dx + radius * math.cos(startAngle),
        center.dy + radius * math.sin(startAngle),
      );
      canvas.drawLine(center, lineEnd, borderPaint);
    }

    // Outer border circle
    canvas.drawCircle(center, radius, borderPaint..strokeWidth = 3);

    // Labels
    for (int i = 0; i < n; i++) {
      final midAngle = rotation - math.pi / 2 + (i + 0.5) * segAngle;
      final textR = radius * 0.62;
      final tx = center.dx + textR * math.cos(midAngle);
      final ty = center.dy + textR * math.sin(midAngle);

      canvas.save();
      canvas.translate(tx, ty);
      canvas.rotate(midAngle + math.pi / 2);

      final tp = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: '${segments[i].coins}\n',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w900,
                height: 1.25,
              ),
            ),
            const TextSpan(
              text: 'كوين',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: 64);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));

      canvas.restore();
    }

    // Centre hub
    canvas.drawCircle(center, radius * 0.12, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      radius * 0.12,
      Paint()
        ..color = Colors.grey.shade300
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_SpinWheelPainter old) => old.rotation != rotation;
}
