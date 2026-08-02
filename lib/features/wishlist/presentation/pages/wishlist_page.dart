import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/product.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/cart_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  List<Product> _wishlistItems = [];
  bool _isLoading = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Consumer<FirebaseProvider>(
      builder: (context, firebaseProvider, child) {
        // If user is not authenticated, show empty state
        if (!firebaseProvider.isAuthenticated) {
          return Scaffold(
            appBar: CustomAppBar(title: l10n.savedItems),
            body: _buildEmptyState(l10n),
          );
        }

        return Scaffold(
          appBar: CustomAppBar(
            title: l10n.savedItems,
            actions: [
              if (_wishlistItems.isNotEmpty)
                TextButton(
                  onPressed: () => _clearAllItems(firebaseProvider),
                  child: Text(
                    l10n.clearAll,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _wishlistItems.isEmpty
                  ? _buildEmptyState(l10n)
                  : _buildWishlistContent(l10n, firebaseProvider),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    // Use post-frame callback to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadWishlistItems();
    });
  }

  void _addAllToCart(FirebaseProvider firebaseProvider) async {
    final inStockItems =
        _wishlistItems.where((product) => product.isInStock).toList();

    if (inStockItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.noInStockItems),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    try {
      for (final product in inStockItems) {
        await firebaseProvider.addToCart(product.id, 1);
      }

      // Also add to local cart service
      final cartService = Provider.of<CartService>(context, listen: false);
      for (final product in inStockItems) {
        cartService.addItem(product, size: 'M', color: 'Black');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.allItemsAddedToCart),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding items to cart: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _addToCart(Product product, FirebaseProvider firebaseProvider) async {
    try {
      await firebaseProvider.addToCart(product.id, 1);

      // Also add to local cart service
      final cartService = Provider.of<CartService>(context, listen: false);
      cartService.addItem(product, size: 'M', color: 'Black');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.addedToCart),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding item to cart: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.favorite_border,
            size: 80,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.noSavedItems,
            style: AppTextStyles.titleLarge.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.startSavingItems,
            style: AppTextStyles.bodyMedium.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: l10n.startShopping,
            onPressed: () {
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWishlistContent(
      AppLocalizations l10n, FirebaseProvider firebaseProvider) {
    return Column(
      children: [
        // Header with item count
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Text(
                '${_wishlistItems.length} ${l10n.items}',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
              const Spacer(),
              CustomButton(
                text: l10n.addAllToCart,
                onPressed: () => _addAllToCart(firebaseProvider),
                type: ButtonType.outline,
                width: 140,
              ),
            ],
          ),
        ),

        // Wishlist items grid
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.5,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _wishlistItems.length,
            itemBuilder: (context, index) {
              final product = _wishlistItems[index];
              return _buildWishlistItem(product, l10n, firebaseProvider);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWishlistItem(Product product, AppLocalizations l10n,
      FirebaseProvider firebaseProvider) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product Image with Remove Button
          Expanded(
            flex: 4,
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    image: DecorationImage(
                      image: NetworkImage(product.imageUrl),
                      fit: BoxFit.cover,
                      onError: (exception, stackTrace) {
                        // Handle image loading error
                      },
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.white.withOpacity(0.9),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.favorite,
                        color: AppColors.error,
                        size: 20,
                      ),
                      onPressed: () =>
                          _removeFromWishlist(product, firebaseProvider),
                    ),
                  ),
                ),
                if (!product.isInStock)
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        l10n.outOfStock,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Product Details
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.brand,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Theme.of(context).textTheme.bodySmall?.color,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Flexible(
                    child: Text(
                      product.name,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '\$${product.price.toStringAsFixed(0)}',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star,
                            color: AppColors.warning,
                            size: 12,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            product.rating.toString(),
                            style: AppTextStyles.bodySmall.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CustomButton(
                    text: l10n.addToCart,
                    onPressed: product.isInStock
                        ? () => _addToCart(product, firebaseProvider)
                        : null,
                    width: double.infinity,
                    height: 42,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _clearAllItems(FirebaseProvider firebaseProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.clearWishlist),
        content: Text(AppLocalizations.of(context)!.clearWishlistConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);

              try {
                // Remove all items from Firebase
                for (final product in _wishlistItems) {
                  await firebaseProvider.toggleFavorite(product.id, false);
                }

                setState(() {
                  _wishlistItems.clear();
                });
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error clearing wishlist: $e'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            },
            child: Text(
              AppLocalizations.of(context)!.clear,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  void _loadWishlistItems() async {
    final firebaseProvider =
        Provider.of<FirebaseProvider>(context, listen: false);

    setState(() {
      _isLoading = true;
    });

    // Only load wishlist items if user is authenticated
    if (firebaseProvider.isAuthenticated) {
      try {
        final favoriteProductIds = await firebaseProvider.getUserFavorites();
        final allProducts = await firebaseProvider.getProducts();

        setState(() {
          _wishlistItems = allProducts
              .where((product) => favoriteProductIds.contains(product.id))
              .toList();
          _isLoading = false;
        });
      } catch (e) {
        setState(() {
          _wishlistItems = [];
          _isLoading = false;
        });
        print('Error loading wishlist items: $e');
      }
    } else {
      setState(() {
        _wishlistItems = [];
        _isLoading = false;
      });
    }
  }

  void _removeFromWishlist(
      Product product, FirebaseProvider firebaseProvider) async {
    setState(() {
      _wishlistItems.remove(product);
    });

    try {
      // Remove from Firebase
      await firebaseProvider.toggleFavorite(product.id, false);
    } catch (e) {
      // If Firebase operation fails, add the item back
      setState(() {
        _wishlistItems.add(product);
      });
      print('Error removing from wishlist: $e');
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.removedFromWishlist),
          action: SnackBarAction(
            label: AppLocalizations.of(context)!.undo,
            onPressed: () async {
              setState(() {
                _wishlistItems.add(product);
              });

              try {
                // Add back to Firebase
                await firebaseProvider.toggleFavorite(product.id, true);
              } catch (e) {
                print('Error adding back to wishlist: $e');
              }
            },
          ),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }
}
