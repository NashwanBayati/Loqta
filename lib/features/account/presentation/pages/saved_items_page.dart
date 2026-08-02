import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../home/presentation/widgets/discover_post_card.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class SavedItemsPage extends StatefulWidget {
  const SavedItemsPage({Key? key}) : super(key: key);

  @override
  State<SavedItemsPage> createState() => _SavedItemsPageState();
}

class _SavedItemsPageState extends State<SavedItemsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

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
    final l10n = AppLocalizations.of(context)!;
    final firebaseProvider = context.read<FirebaseProvider>();
    final userId = firebaseProvider.user?.uid;

    if (userId == null) {
      return Center(
        child: Text(l10n.loginRequired),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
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
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              labelColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black
                  : Colors.white,
              unselectedLabelColor:
                  Theme.of(context).textTheme.bodyMedium?.color,
              labelStyle: AppTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
              unselectedLabelStyle: AppTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              tabs: [
                Tab(text: l10n.products),
                Tab(text: l10n.services),
              ],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Saved Products Tab
              _buildSavedProductsTab(userId, l10n),
              // Saved Services Tab
              _buildSavedServicesTab(userId, l10n),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSavedProductsTab(String userId, AppLocalizations l10n) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('products')
          .where('savedBy', arrayContains: userId)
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
                  Icons.favorite_outline,
                  size: 64,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(height: 16),
                Text(
                  _tr('لا توجد منتجات محفوظة', 'No saved products'),
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _tr('لم تقم بحفظ أي منتجات بعد',
                      'You have not saved products yet'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/home'),
                  icon: const Icon(Icons.travel_explore),
                  label: Text(_tr('اكتشف الآن', 'Discover now')),
                ),
              ],
            ),
          );
        }

        final products = snapshot.data!.docs.map((doc) {
          final data = {...doc.data(), 'id': doc.id};
          final product = Product.fromJson(data);
          // Mark as favorite since it's in the liked list
          product.isFavorite = true;
          return product;
        }).toList();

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
            return DiscoverPostCard(
              product: products[index],
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ProductDetailsPage(product: products[index]),
                  ),
                );
              },
              onFavoriteTap: (isFavorite) async {
                return _toggleProductSaved(products[index], isFavorite);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSavedServicesTab(String userId, AppLocalizations l10n) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('services')
          .where('savedBy', arrayContains: userId)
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
                  Icons.favorite_outline,
                  size: 64,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(height: 16),
                Text(
                  _tr('لا توجد خدمات محفوظة', 'No saved services'),
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _tr('لم تقم بحفظ أي خدمات بعد',
                      'You have not saved services yet'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/home'),
                  icon: const Icon(Icons.travel_explore),
                  label: Text(_tr('اكتشف الآن', 'Discover now')),
                ),
              ],
            ),
          );
        }

        final services = snapshot.data!.docs.map((doc) {
          final data = {...doc.data(), 'id': doc.id};
          final service = Service.fromJson(data);
          // Mark as favorite since it's in the liked list
          service.isFavorite = true;
          return service;
        }).toList();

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
            return DiscoverPostCard(
              service: services[index],
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ServiceDetailsPage(service: services[index]),
                  ),
                );
              },
              onFavoriteTap: (isFavorite) async {
                return _toggleServiceSaved(services[index], isFavorite);
              },
            );
          },
        );
      },
    );
  }

  Future<bool> _toggleProductSaved(Product product, bool isFavorite) async {
    final auth = context.read<EnhancedAuthService>();
    final userId = auth.user?.uid;
    if (userId == null) return false;

    try {
      final docRef =
          FirebaseFirestore.instance.collection('products').doc(product.id);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) return;

        final savedBy = List<String>.from(snapshot.data()?['savedBy'] ?? []);

        if (isFavorite) {
          savedBy.remove(userId);
        } else {
          if (!savedBy.contains(userId)) {
            savedBy.add(userId);
          }
        }

        transaction.update(docRef, {'savedBy': savedBy});
      });

      return true;
    } catch (e) {
      print('Error toggling product saved: $e');
      return false;
    }
  }

  Future<bool> _toggleServiceSaved(Service service, bool isFavorite) async {
    final auth = context.read<EnhancedAuthService>();
    final userId = auth.user?.uid;
    if (userId == null) return false;

    try {
      final docRef =
          FirebaseFirestore.instance.collection('services').doc(service.id);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) return;

        final savedBy = List<String>.from(snapshot.data()?['savedBy'] ?? []);

        if (isFavorite) {
          savedBy.remove(userId);
        } else {
          if (!savedBy.contains(userId)) {
            savedBy.add(userId);
          }
        }

        transaction.update(docRef, {'savedBy': savedBy});
      });

      return true;
    } catch (e) {
      print('Error toggling service saved: $e');
      return false;
    }
  }
}
