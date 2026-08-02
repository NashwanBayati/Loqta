import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/models/product.dart';
import '../../../core/services/coin_service.dart';
import '../../../core/services/enhanced_auth_service.dart';
import '../../../core/services/product_cleanup_service.dart';

class _ExtensionOption {
  final int days;
  final int coinCost;

  const _ExtensionOption({
    required this.days,
    required this.coinCost,
  });
}

/// Widget that displays expiring products and allows user to extend them
/// Shows products that will expire in the next 7 days
class ExpiringProductsNotification extends StatefulWidget {
  final String sellerId;

  const ExpiringProductsNotification({
    Key? key,
    required this.sellerId,
  }) : super(key: key);

  @override
  State<ExpiringProductsNotification> createState() =>
      _ExpiringProductsNotificationState();
}

class _ExpiringProductsNotificationState
    extends State<ExpiringProductsNotification> {
  static const List<_ExtensionOption> _extensionOptions = [
    _ExtensionOption(days: 7, coinCost: 30),
    _ExtensionOption(days: 30, coinCost: 100),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadExpiringProducts();
    });
  }

  Future<void> _loadExpiringProducts() async {
    final cleanupService =
        Provider.of<ProductCleanupService>(context, listen: false);
    await cleanupService.checkExpiringProducts(widget.sellerId);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProductCleanupService>(
      builder: (context, cleanupService, child) {
        final expiringProducts = cleanupService.expiringProducts;

        if (expiringProducts.isEmpty) {
          return SizedBox.shrink();
        }

        return Container(
          margin: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Colors.orange.shade900),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'منتجاتك ستنتهي قريباً!',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Product list
              ListView.builder(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                itemCount: expiringProducts.length,
                itemBuilder: (context, index) {
                  final product = expiringProducts[index];
                  final daysRemaining =
                      cleanupService.getDaysUntilExpiry(product);

                  return _buildProductItem(
                      context, product, daysRemaining, cleanupService);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProductItem(
    BuildContext context,
    Product product,
    int daysRemaining,
    ProductCleanupService cleanupService,
  ) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.orange.shade200),
        ),
      ),
      child: Row(
        children: [
          // Product image
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              product.imageUrl,
              width: 60,
              height: 60,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 60,
                  height: 60,
                  color: Colors.grey.shade300,
                  child: Icon(Icons.image, color: Colors.grey),
                );
              },
            ),
          ),
          SizedBox(width: 12),

          // Product info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.timer_outlined,
                        size: 16, color: Colors.orange.shade700),
                    SizedBox(width: 4),
                    Text(
                      daysRemaining == 0
                          ? 'ينتهي اليوم!'
                          : daysRemaining == 1
                              ? 'ينتهي غداً'
                              : 'ينتهي خلال $daysRemaining أيام',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.orange.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Extend button
          ElevatedButton(
            onPressed: () => _showExtensionOptions(
              context,
              product,
              cleanupService,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: Text(
              'تمديد',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showExtensionOptions(
    BuildContext context,
    Product product,
    ProductCleanupService cleanupService,
  ) async {
    final authService = context.read<EnhancedAuthService>();
    final sellerId = authService.appUser?.userId ?? authService.user?.uid;

    if (sellerId == null || sellerId.isEmpty) {
      _showMessage('يرجى تسجيل الدخول أولاً', isError: true);
      return;
    }

    final selectedOption = await showModalBottomSheet<_ExtensionOption>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text(
                'اختر مدة التمديد',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 8),
              for (final option in _extensionOptions)
                ListTile(
                  leading: const Icon(Icons.toll),
                  title: Text('${option.days} يوم'),
                  subtitle: Text('${option.coinCost} كوين'),
                  onTap: () => Navigator.pop(sheetContext, option),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (selectedOption == null) return;

    final result = await cleanupService.extendProductLifetime(
      productId: product.id,
      sellerId: sellerId,
      extensionDays: selectedOption.days,
      coinCost: selectedOption.coinCost,
    );

    if (!mounted) return;

    if (result.success) {
      await context.read<CoinService>().loadUserCoins(sellerId);
      _showMessage(
        'تم تمديد المنتج ${selectedOption.days} يوم مقابل ${selectedOption.coinCost} كوين',
      );
      return;
    }

    if (result.insufficientCoins) {
      _showMessage('رصيدك غير كافٍ', isError: true);
      return;
    }

    if (result.unauthorized) {
      _showMessage('يمكنك تمديد منتجاتك فقط', isError: true);
      return;
    }

    _showMessage('حدث خطأ أثناء تمديد المنتج', isError: true);
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }
}

/// Simple banner notification for expiring products
/// Can be placed at the top of any page
class ExpiringProductsBanner extends StatelessWidget {
  final String sellerId;
  final VoidCallback? onTap;

  const ExpiringProductsBanner({
    Key? key,
    required this.sellerId,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<ProductCleanupService>(
      builder: (context, cleanupService, child) {
        final count = cleanupService.expiringProducts.length;

        if (count == 0) return SizedBox.shrink();

        return GestureDetector(
          onTap: onTap,
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.shade300),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.orange.shade900),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'لديك $count منتج سينتهي خلال 7 أيام',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.orange.shade900,
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 16, color: Colors.orange.shade700),
              ],
            ),
          ),
        );
      },
    );
  }
}
