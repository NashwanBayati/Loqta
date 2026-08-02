import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/cart_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../checkout/presentation/pages/checkout_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Consumer2<CartService, FirebaseProvider>(
      builder: (context, cartService, firebaseProvider, child) {
        // If user is not authenticated, show empty cart
        if (!firebaseProvider.isAuthenticated) {
          return Scaffold(
            appBar: CustomAppBar(title: _cartTitle(context)),
            body: _buildEmptyCart(l10n),
          );
        }

        return Scaffold(
          appBar: CustomAppBar(
            title: _cartTitle(context),
            actions: [
              if (cartService.items.isNotEmpty)
                TextButton(
                  onPressed: () {
                    cartService.clearCart();
                    // Also clear from Firebase
                    _clearFirebaseCart(firebaseProvider);
                  },
                  child: Text(
                    l10n.clearAll,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
            ],
          ),
          body: cartService.items.isEmpty
              ? _buildEmptyCart(l10n)
              : Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: cartService.items.length,
                        itemBuilder: (context, index) {
                          final item = cartService.items[index];
                          return _buildCartItem(item, l10n, firebaseProvider);
                        },
                      ),
                    ),
                    _buildCheckoutSection(l10n, cartService),
                  ],
                ),
        );
      },
    );
  }

  String _cartTitle(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return isArabic ? 'سلة التسوق' : 'Cart';
  }

  @override
  void initState() {
    super.initState();
    // Use post-frame callback to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCartItems();
    });
  }

  Widget _buildCartItem(
      CartItem item, AppLocalizations l10n, FirebaseProvider firebaseProvider) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Product Image
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              image: DecorationImage(
                image: NetworkImage(item.product.imageUrl),
                fit: BoxFit.cover,
                onError: (exception, stackTrace) {
                  // Handle image loading error
                },
              ),
            ),
          ),

          const SizedBox(width: 10),

          // Product Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  item.product.brand,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${l10n.size}: ${item.selectedSize} | ${l10n.color}: ${item.selectedColor}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '\$${item.totalPrice.toStringAsFixed(0)}',
                        style: AppTextStyles.titleSmall.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _buildQuantitySelector(item, l10n, firebaseProvider),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Remove Button
          IconButton(
            onPressed: () => _removeItem(item, firebaseProvider),
            icon: const Icon(
              Icons.delete_outline,
              color: AppColors.error,
              size: 20,
            ),
            constraints: const BoxConstraints(
              minWidth: 32,
              minHeight: 32,
            ),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutSection(AppLocalizations l10n, CartService cartService) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: const Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: Column(
        children: [
          // Order Summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.subtotal,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
              Text(
                '\$${cartService.subtotal.toStringAsFixed(0)}',
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.shipping,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
              Text(
                '\$${cartService.shippingFee.toStringAsFixed(0)}',
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.total,
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
              Text(
                '\$${cartService.total.toStringAsFixed(0)}',
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          CustomButton(
            text: l10n.proceedToCheckout,
            onPressed: _proceedToCheckout,
            width: double.infinity,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCart(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 80,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.emptyCart,
            style: AppTextStyles.titleLarge.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.emptyCartMessage,
            style: AppTextStyles.bodyMedium.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: l10n.startShopping,
            onPressed: () {
              // Navigate back to home
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuantitySelector(
      CartItem item, AppLocalizations l10n, FirebaseProvider firebaseProvider) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () =>
              _updateQuantity(item, item.quantity - 1, firebaseProvider),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.remove,
              size: 16,
            ),
          ),
        ),
        Container(
          width: 32,
          height: 28,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: Center(
            child: Text(
              item.quantity.toString(),
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
          ),
        ),
        GestureDetector(
          onTap: () =>
              _updateQuantity(item, item.quantity + 1, firebaseProvider),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.add,
              size: 16,
            ),
          ),
        ),
      ],
    );
  }

  void _clearFirebaseCart(FirebaseProvider firebaseProvider) async {
    if (firebaseProvider.isAuthenticated) {
      try {
        final userCart = await firebaseProvider.getUserCart();
        for (final productId in userCart.keys) {
          await firebaseProvider.removeFromCart(productId);
        }
      } catch (e) {
        print('Error clearing Firebase cart: $e');
      }
    }
  }

  void _loadCartItems() async {
    final firebaseProvider =
        Provider.of<FirebaseProvider>(context, listen: false);

    // Only load cart items if user is authenticated
    if (firebaseProvider.isAuthenticated) {
      try {
        final userCart = await firebaseProvider.getUserCart();
        final cartService = Provider.of<CartService>(context, listen: false);

        // Clear existing cart items
        cartService.clearCart();

        // Load cart items from Firebase
        for (final entry in userCart.entries) {
          final productId = entry.key;

          // Get product details from Firebase
          final product = await firebaseProvider.getProductById(productId);
          if (product != null) {
            cartService.addItem(
              product,
              size: 'M', // Default size, could be stored in Firebase
              color: 'Black', // Default color, could be stored in Firebase
            );
          }
        }
      } catch (e) {
        // Handle error - could show a snackbar
        print('Error loading cart items: $e');
      }
    }
  }

  void _proceedToCheckout() {
    final cartService = Provider.of<CartService>(context, listen: false);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CheckoutPage(
          cartItems: cartService.items,
          subtotal: cartService.subtotal,
          shippingFee: cartService.shippingFee,
          total: cartService.total,
        ),
      ),
    );
  }

  void _removeItem(CartItem item, FirebaseProvider firebaseProvider) async {
    final cartService = Provider.of<CartService>(context, listen: false);
    cartService.removeItem(item);

    // Also remove from Firebase
    if (firebaseProvider.isAuthenticated) {
      try {
        await firebaseProvider.removeFromCart(item.product.id);
      } catch (e) {
        print('Error removing item from Firebase cart: $e');
      }
    }
  }

  void _updateQuantity(
      CartItem item, int newQuantity, FirebaseProvider firebaseProvider) async {
    final cartService = Provider.of<CartService>(context, listen: false);

    if (newQuantity <= 0) {
      // Remove item if quantity is 0 or less
      _removeItem(item, firebaseProvider);
      return;
    }

    cartService.updateQuantity(item, newQuantity);

    // Also update in Firebase
    if (firebaseProvider.isAuthenticated) {
      try {
        await firebaseProvider.addToCart(item.product.id, newQuantity);
      } catch (e) {
        print('Error updating quantity in Firebase cart: $e');
      }
    }
  }
}
