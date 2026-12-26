import '../../../moderation/data/moderation_service.dart';
import '../../../moderation/presentation/moderation_actions.dart';
import 'dart:io';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/post_engagement_service.dart';
import '../../../../core/services/product_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../home/presentation/widgets/discover_post_card.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class SellerProfilePage extends StatefulWidget {
  final String sellerId;
  final String? sellerName;
  final String? sellerAvatar;

  const SellerProfilePage({
    super.key,
    required this.sellerId,
    this.sellerName,
    this.sellerAvatar,
  });

  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _followBusy = false;
  bool _ratingBusy = false;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr('صفحة البائع', 'Seller Profile')),
        actions: [ModerationActionsButton(targetType: ReportTarget.user, targetId: widget.sellerId, targetUserId: widget.sellerId, targetUserName: widget.sellerName)],
      ),
      body: Column(
        children: [
          _buildHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFFD4AF37)
                      : Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                labelColor: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black
                    : Colors.white,
                unselectedLabelColor:
                    Theme.of(context).textTheme.bodyMedium?.color,
                tabs: [
                  Tab(text: _tr('منتجات', 'Products')),
                  Tab(text: _tr('خدمات', 'Services')),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildProducts(),
                _buildServices(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _firestore.collection('public_profiles').doc(widget.sellerId).snapshots(),
      builder: (context, snapshot) {
        final currentUserId =
            context.watch<EnhancedAuthService>().user?.uid ?? 'guest_user';
        final isOwnProfile = currentUserId == widget.sellerId;

        final data = snapshot.data?.data() ?? const <String, dynamic>{};
        final resolvedName =
            (data['name'] as String?)?.trim().isNotEmpty == true
                ? (data['name'] as String).trim()
                : (widget.sellerName?.trim().isNotEmpty == true
                    ? widget.sellerName!.trim()
                    : _tr('بائع', 'Seller'));
        final resolvedAvatar = _resolveSellerAvatar(data);

        final followerCount = (data['followerCount'] as num?)?.toInt() ?? 0;
        final ratingAvg = (data['sellerRatingAvg'] as num?)?.toDouble() ?? 0;
        final ratingCount = (data['sellerRatingCount'] as num?)?.toInt() ?? 0;

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                _buildAvatar(resolvedAvatar, resolvedName),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        resolvedName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _tr('حساب متجر', 'Store account'),
                        style: AppTextStyles.bodySmall.copyWith(
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _buildStatChip(
                            icon: Icons.groups_2_outlined,
                            label: _tr('متابع', 'followers'),
                            value: '$followerCount',
                          ),
                          _buildStatChip(
                            icon: Icons.star,
                            label: _tr('تقييم', 'rating'),
                            value: ratingCount > 0
                                ? '${ratingAvg.toStringAsFixed(1)} ($ratingCount)'
                                : _tr('جديد', 'new'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (!isOwnProfile)
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: _firestore
                        .collection('users')
                        .doc(widget.sellerId)
                        .collection('followers')
                        .doc(currentUserId)
                        .snapshots(),
                    builder: (context, followSnapshot) {
                      final isFollowing = followSnapshot.data?.exists ?? false;
                      return FilledButton.tonal(
                        onPressed: _followBusy ? null : () => _toggleFollow(
                          currentUserId: currentUserId,
                          isCurrentlyFollowing: isFollowing,
                        ),
                        child: Text(
                          isFollowing
                              ? _tr('إلغاء المتابعة', 'Following')
                              : _tr('متابعة', 'Follow'),
                        ),
                      );
                    },
                  ),
                if (!isOwnProfile) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: _tr('تقييم البائع', 'Rate seller'),
                    onPressed: _ratingBusy ? null : _openRateDialog,
                    icon: const Icon(Icons.star_rate_rounded),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.06)
            : AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            '$value $label',
            style: AppTextStyles.labelSmall.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String? _resolveSellerAvatar(Map<String, dynamic> data) {
    final fromUser = (data['profileImageUrl'] as String?)?.trim();
    final altPhoto = (data['photoURL'] as String?)?.trim();
    final altAvatar = (data['avatarUrl'] as String?)?.trim();
    final fromNav = widget.sellerAvatar?.trim();

    if (fromUser != null && fromUser.isNotEmpty) return fromUser;
    if (altPhoto != null && altPhoto.isNotEmpty) return altPhoto;
    if (altAvatar != null && altAvatar.isNotEmpty) return altAvatar;
    if (fromNav != null && fromNav.isNotEmpty) return fromNav;
    return null;
  }

  Widget _buildAvatar(String? avatar, String name) {
    final image = avatar?.trim();
    final isNetwork = image != null &&
        (image.startsWith('http://') || image.startsWith('https://'));
    final isFile = image != null &&
        (image.startsWith('/') ||
            image.startsWith('file://') ||
            image.contains('\\'));

    if (image == null || image.isEmpty) {
      return CircleAvatar(
        radius: 22,
        child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?'),
      );
    }

    if (isNetwork) {
      return CircleAvatar(
        radius: 22,
        backgroundImage: NetworkImage(image),
      );
    }

    if (isFile) {
      return CircleAvatar(
        radius: 22,
        backgroundImage: FileImage(File(image.replaceFirst('file://', ''))),
      );
    }

    return CircleAvatar(
      radius: 22,
      child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?'),
    );
  }

  Future<void> _toggleFollow({
    required String currentUserId,
    required bool isCurrentlyFollowing,
  }) async {
    final auth = context.read<EnhancedAuthService>();
    if (_followBusy) return;
    if (auth.user?.uid != currentUserId || auth.isGuest || auth.user?.isAnonymous == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('سجّل الدخول أولاً', 'Please sign in first'))));
      return;
    }
    setState(() => _followBusy = true);
    try {
      await PostEngagementService().setFollowing(widget.sellerId, !isCurrentlyFollowing);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('تعذر تحديث المتابعة', 'Failed to update following'))));
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _openRateDialog() async {
    final currentUserId =
        context.read<EnhancedAuthService>().user?.uid ?? 'guest_user';

    if (currentUserId == 'guest_user') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(_tr('سجل الدخول أولاً', 'Please sign in first'))),
      );
      return;
    }

    if (currentUserId == widget.sellerId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('لا يمكنك تقييم نفسك', 'You cannot rate yourself')),
        ),
      );
      return;
    }

    double selected = 5;
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('تقييم البائع', 'Rate seller')),
        content: StatefulBuilder(
          builder: (context, setStateDialog) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_tr('اختر من 1 إلى 5 نجوم', 'Choose 1 to 5 stars')),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return IconButton(
                      onPressed: () =>
                          setStateDialog(() => selected = star.toDouble()),
                      icon: Icon(
                        star <= selected ? Icons.star : Icons.star_border,
                        color: const Color(0xFFD4AF37),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, selected),
            child: Text(_tr('حفظ', 'Save')),
          ),
        ],
      ),
    );

    if (result == null) return;
    await _submitRating(rating: result);
  }

  Future<void> _submitRating({required double rating}) async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (_ratingBusy || uid == null || uid == widget.sellerId ||
        auth.isGuest || auth.user?.isAnonymous == true) return;
    setState(() => _ratingBusy = true);
    try {
      await PostEngagementService().setRating(widget.sellerId, rating.toInt());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('تم حفظ التقييم', 'Rating saved'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('تعذر حفظ التقييم', 'Failed to save rating'))));
    } finally {
      if (mounted) setState(() => _ratingBusy = false);
    }
  }

  Future<bool> _setListingEngagement(EngagementListingKind kind, String id,
      bool desired, bool like) async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest || auth.user?.isAnonymous == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _tr('سجّل الدخول أولاً', 'Please sign in first'))));
      return false;
    }
    try {
      final service = PostEngagementService();
      final result = like ? await service.setLiked(kind, id, desired)
          : await service.setSaved(kind, id, desired);
      if (!mounted || context.read<EnhancedAuthService>().user?.uid != uid) return false;
      if (kind == EngagementListingKind.product) {
        context.read<ProductService?>()?.applyEngagementResult(id, uid, result,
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

  Widget _buildProducts() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('products')
          .where('sellerId', isEqualTo: widget.sellerId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final viewerOwnsProfile = context.read<EnhancedAuthService>().user?.uid == widget.sellerId;
        final now = DateTime.now();
        final products = (snapshot.data?.docs ?? [])
            .map((doc) => Product.fromJson({...doc.data(), 'id': doc.id}))
            .where((product) => viewerOwnsProfile || !product.isExpiredAt(now))
            .toList();

        if (products.isEmpty) {
          return Center(
            child: Text(_tr('لا توجد منتجات بعد', 'No products yet')),
          );
        }

        final appUser = context.read<EnhancedAuthService>().appUser;
        final userLat = appUser?.homeAddress1Lat;
        final userLng = appUser?.homeAddress1Lng;

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.72,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            final viewer = context.read<EnhancedAuthService>().user?.uid;
            product.isFavorite = viewer != null && product.savedBy.contains(viewer);
            product.isLiked = viewer != null && product.likedBy.contains(viewer);
            final distance = _distanceKm(
                userLat, userLng, product.locationLat, product.locationLng);
            return DiscoverPostCard(
              product: product,
              distanceKm: distance,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductDetailsPage(product: product),
                  ),
                );
              },
              onFavoriteTap: (desired) => _setListingEngagement(
                EngagementListingKind.product, product.id, desired, false),
              onLikeTap: (desired) => _setListingEngagement(
                EngagementListingKind.product, product.id, desired, true),
            );
          },
        );
      },
    );
  }

  Widget _buildServices() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('services')
          .where('ownerId', isEqualTo: widget.sellerId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final services = (snapshot.data?.docs ?? [])
            .map((doc) => Service.fromJson({...doc.data(), 'id': doc.id}))
            .toList();

        if (services.isEmpty) {
          return Center(
            child: Text(_tr('لا توجد خدمات بعد', 'No services yet')),
          );
        }

        final appUser = context.read<EnhancedAuthService>().appUser;
        final userLat = appUser?.homeAddress1Lat;
        final userLng = appUser?.homeAddress1Lng;

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.72,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: services.length,
          itemBuilder: (context, index) {
            final service = services[index];
            final viewer = context.read<EnhancedAuthService>().user?.uid;
            service.isFavorite = viewer != null && service.savedBy.contains(viewer);
            service.isLiked = viewer != null && service.likedBy.contains(viewer);
            final distance = _distanceKm(
                userLat, userLng, service.locationLat, service.locationLng);
            return DiscoverPostCard(
              service: service,
              distanceKm: distance,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ServiceDetailsPage(service: service),
                  ),
                );
              },
              onFavoriteTap: (desired) => _setListingEngagement(
                EngagementListingKind.service, service.id, desired, false),
              onLikeTap: (desired) => _setListingEngagement(
                EngagementListingKind.service, service.id, desired, true),
            );
          },
        );
      },
    );
  }

  double? _distanceKm(double? lat1, double? lng1, double? lat2, double? lng2) {
    if (lat1 == null || lng1 == null || lat2 == null || lng2 == null)
      return null;
    const double R = 6371; // Erdradius in km
    final dLat = math.pi / 180 * (lat2 - lat1);
    final dLng = math.pi / 180 * (lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(math.pi / 180 * lat1) *
            math.cos(math.pi / 180 * lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return R * c;
  }
}
