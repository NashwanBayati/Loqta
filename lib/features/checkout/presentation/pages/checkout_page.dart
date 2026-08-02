import 'package:nba_markt/core/services/cart_service.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'address_selection_page.dart';
import 'payment_selection_page.dart';

// Data Models
// class CartItem {
//   final Product product;
//   final String selectedSize;
//   final String selectedColor;
//   int quantity;

//   CartItem({
//     required this.product,
//     required this.selectedSize,
//     required this.selectedColor,
//     required this.quantity,
//   });

//   double get totalPrice => product.price * quantity;
// }

class Address {
  final String id;
  final String name;
  final String address;
  final String phone;
  final bool isDefault;

  Address({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.isDefault,
  });
}

class CheckoutPage extends StatefulWidget {
  final List<CartItem> cartItems;
  final double subtotal;
  final double shippingFee;
  final double total;

  const CheckoutPage({
    Key? key,
    required this.cartItems,
    required this.subtotal,
    required this.shippingFee,
    required this.total,
  }) : super(key: key);

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class PaymentMethod {
  final String id;
  final PaymentType type;
  final String displayName;
  final String details;
  final bool isDefault;

  PaymentMethod({
    required this.id,
    required this.type,
    required this.displayName,
    required this.details,
    required this.isDefault,
  });
}

enum PaymentType { card, wallet, cash }

class _CheckoutPageState extends State<CheckoutPage> {
  Address? _selectedAddress;
  PaymentMethod? _selectedPaymentMethod;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(title: l10n.checkout),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Delivery Address Section
                  _buildSection(
                    title: l10n.deliveryAddress,
                    child: _buildAddressSection(l10n),
                  ),

                  const SizedBox(height: 24),

                  // Payment Method Section
                  _buildSection(
                    title: l10n.paymentMethod,
                    child: _buildPaymentSection(l10n),
                  ),

                  const SizedBox(height: 24),

                  // Order Summary Section
                  _buildSection(
                    title: l10n.orderSummary,
                    child: _buildOrderSummary(l10n),
                  ),
                ],
              ),
            ),
          ),

          // Place Order Button
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: const Border(top: BorderSide(color: AppColors.border)),
            ),
            child: CustomButton(
              text: l10n.placeOrder,
              onPressed: _canPlaceOrder() ? _placeOrder : null,
              width: double.infinity,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressSection(AppLocalizations l10n) {
    return GestureDetector(
      onTap: _selectAddress,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: _selectedAddress == null
            ? Row(
                children: [
                  Icon(
                    Icons.add_location_alt_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.addDeliveryAddress,
                          style: AppTextStyles.bodyLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.color,
                          ),
                        ),
                        Text(
                          l10n.selectDeliveryAddress,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ],
              )
            : Row(
                children: [
                  Icon(Icons.location_on, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedAddress!.name,
                          style: AppTextStyles.bodyLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.color,
                          ),
                        ),
                        Text(
                          _selectedAddress!.address,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                        Text(
                          _selectedAddress!.phone,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _selectAddress,
                    icon: const Icon(
                      Icons.edit,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildOrderItem(CartItem item, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${l10n.size}: ${item.selectedSize} | ${l10n.color}: ${item.selectedColor}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                Text(
                  'Qty: ${item.quantity}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '\$${item.totalPrice.toStringAsFixed(0)}',
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummary(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Order Items
          ...widget.cartItems.map((item) => _buildOrderItem(item, l10n)),

          const Divider(),

          // Price Breakdown
          _buildPriceRow(
            l10n.subtotal,
            '\$${widget.subtotal.toStringAsFixed(0)}',
          ),
          _buildPriceRow(
            l10n.shipping,
            '\$${widget.shippingFee.toStringAsFixed(0)}',
          ),
          const Divider(),
          _buildPriceRow(
            l10n.total,
            '\$${widget.total.toStringAsFixed(0)}',
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentSection(AppLocalizations l10n) {
    return GestureDetector(
      onTap: _selectPaymentMethod,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: _selectedPaymentMethod == null
            ? Row(
                children: [
                  Icon(Icons.payment_outlined, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.addPaymentMethod,
                          style: AppTextStyles.bodyLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.color,
                          ),
                        ),
                        Text(
                          l10n.selectPaymentMethod,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ],
              )
            : Row(
                children: [
                  Icon(
                    _selectedPaymentMethod!.type == PaymentType.card
                        ? Icons.credit_card
                        : Icons.account_balance_wallet,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedPaymentMethod!.displayName,
                          style: AppTextStyles.bodyLarge.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _selectedPaymentMethod!.details,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _selectPaymentMethod,
                    icon: const Icon(
                      Icons.edit,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPriceRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: isTotal
                ? AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  )
                : AppTextStyles.bodyMedium.copyWith(
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
          ),
          Text(
            value,
            style: isTotal
                ? AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  )
                : AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).textTheme.bodyMedium?.color,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }

  bool _canPlaceOrder() {
    return _selectedAddress != null && _selectedPaymentMethod != null;
  }

  void _placeOrder() {
    // TODO: Implement place order functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.orderPlacedSuccessfully),
        backgroundColor: AppColors.success,
      ),
    );

    // Navigate back to home or orders page
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  void _selectAddress() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddressSelectionPage()),
    );

    if (result != null) {
      setState(() {
        _selectedAddress = result as Address;
      });
    }
  }

  void _selectPaymentMethod() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PaymentSelectionPage()),
    );

    if (result != null) {
      setState(() {
        _selectedPaymentMethod = result as PaymentMethod;
      });
    }
  }
}
