import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/constants/iraq_governorates.dart';
import '../../../../core/services/listing_links.dart';
import '../../../../core/widgets/listing_share_sheet.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/post_engagement_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/product_service.dart';
import '../../../product/widgets/expiring_products_notification.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../home/presentation/widgets/discover_post_card.dart';
import '../../../product/presentation/pages/product_details_page.dart';

class MyProductsPage extends StatefulWidget {
  const MyProductsPage({Key? key}) : super(key: key);

  @override
  State<MyProductsPage> createState() => _MyProductsPageState();
}

class _MyProductsPageState extends State<MyProductsPage> {
  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _isArabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final firebaseProvider = context.read<FirebaseProvider>();
    final userId = firebaseProvider.user?.uid;

    if (userId == null) {
      return Center(
        child: Text(l10n.loginRequired),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('products')
          .where('sellerId', isEqualTo: userId)
          .snapshots(includeMetadataChanges: true),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(_tr('تعذر تحميل منتجاتك', 'Could not load your products')),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.shopping_bag_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.myProducts,
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _tr('لم تقم بنشر أي منتجات بعد',
                      'You have not posted any products yet'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/product-upload'),
                  icon: const Icon(Icons.add_box_outlined),
                  label: Text(_tr('إضافة منتج', 'Add Product')),
                ),
              ],
            ),
          );
        }

        final products = snapshot.data!.docs
            .map((doc) => Product.fromJson({...doc.data(), 'id': doc.id}))
            .toList();

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: ExpiringProductsNotification(sellerId: userId, products: products),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final product = products[index];
            product.isFavorite = product.savedBy.contains(userId);
            product.isLiked = product.likedBy.contains(userId);
                    return GestureDetector(
                      onLongPress: () => _showProductQuickActions(product),
                      child: DiscoverPostCard(
                        product: product,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ProductDetailsPage(product: product),
                            ),
                          );
                        },
                        onLikeTap: (desired) => _setEngagement(product.id, desired, true),
                        onFavoriteTap: (desired) => _setEngagement(product.id, desired, false),
                      ),
                    );
                  },
                  childCount: products.length,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.72,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<bool> _setEngagement(String id, bool desired, bool like) async {
    final auth = context.read<EnhancedAuthService>();
    final uid = auth.user?.uid;
    if (uid == null || auth.isGuest || auth.user?.isAnonymous == true) return false;
    try {
      final engagement = PostEngagementService();
      final result = like
          ? await engagement.setLiked(EngagementListingKind.product, id, desired)
          : await engagement.setSaved(EngagementListingKind.product, id, desired);
      if (!mounted || context.read<EnhancedAuthService>().user?.uid != uid) return false;
      context.read<ProductService?>()?.applyEngagementResult(id, uid, result, updateLike: like, updateSave: !like);
      return (like ? result.liked : result.saved) == desired;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        like ? _tr('تعذر حفظ الإعجاب', 'Failed to save like')
             : _tr('تعذر حفظ المفضلة', 'Failed to save favorite'))));
      return false;
    }
  }

  void _showProductQuickActions(Product product) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(_tr('تعديل / تعزيز', 'Edit / Boost')),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    this.context,
                    MaterialPageRoute(
                      builder: (context) =>
                          ProductDetailsPage(product: product),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: Text(_tr('مشاركة الإعلان', 'Share listing')),
                onTap: () {
                  Navigator.pop(context);
                  final link = product.isInStock &&
                      (product.expiresAt == null || product.expiresAt!.isAfter(DateTime.now()))
                      ? ListingLink.fromCollection('products', product.id) : null;
                  ListingShareSheet.show(
                    this.context, link: link, title: product.name,
                    price: productSharePrice(product.price, product.currency, arabic: _isArabic),
                    city: localizedIraqCity(product.city, arabic: _isArabic),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
