import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../../../../core/models/product.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/product_cleanup_service.dart';
import '../../../product/widgets/expiring_products_notification.dart';
import '../../../../core/theme/app_colors.dart';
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
          .where('sellerId', isEqualTo: userId).where('interactionVersion',isEqualTo:2).limit(50)
          .snapshots(includeMetadataChanges: true),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Error: ${snapshot.error}'),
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

        // Trigger check for expiring products
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.read<ProductCleanupService>().checkExpiringProducts(userId);
          }
        });

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: ExpiringProductsNotification(sellerId: userId),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final product = products[index];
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
                        onLikeTap: (isLiked) async => false,
                        onFavoriteTap: (isFavorite) async {
                          return false;
                        },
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
                title: Text(_tr('نسخ رابط المشاركة', 'Copy share link')),
                onTap: () async {
                  final link = 'nbamarkt://product/${product.id}';
                  await Clipboard.setData(ClipboardData(text: link));
                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                        content: Text(_tr('تم نسخ الرابط', 'Link copied'))),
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
