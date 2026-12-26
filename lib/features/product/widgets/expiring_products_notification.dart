import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/product.dart';
import '../../../core/services/coin_service.dart';
import '../../../core/services/enhanced_auth_service.dart';
import '../../../core/services/product_cleanup_service.dart';
import '../../../core/services/product_service.dart';

class _ExtensionOption {
  final int days;
  final int coinCost;

  const _ExtensionOption({required this.days, required this.coinCost});
}

// The displayed choices match the server's fixed renewal price schedule.
const _extensionOptions = [
  _ExtensionOption(days: 7, coinCost: 30),
  _ExtensionOption(days: 30, coinCost: 100),
];

List<Product> productsNeedingRenewal(Iterable<Product> products, DateTime now) {
  final deadline = now.add(const Duration(days: 7));
  return products
      .where((product) =>
          product.expiresAt != null && !product.expiresAt!.isAfter(deadline))
      .toList()
    ..sort((a, b) => a.expiresAt!.compareTo(b.expiresAt!));
}

/// A truthful owner-only expiry notice. The parent supplies its authenticated
/// seller's records and the action, so this UI is independently testable.
class ProductExpiryNotice extends StatelessWidget {
  const ProductExpiryNotice({
    super.key,
    required this.products,
    required this.now,
    required this.onRenew,
    this.busyProductId,
  });

  final List<Product> products;
  final DateTime now;
  final ValueChanged<Product> onRenew;
  final String? busyProductId;

  @override
  Widget build(BuildContext context) {
    final expiring = productsNeedingRenewal(products, now);
    if (expiring.isEmpty) return const SizedBox.shrink();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String arabic, String english) => ar ? arabic : english;
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('product-expiry-notice'),
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(children: [
              Icon(Icons.timer_outlined, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(tr('تجديد مدة الإعلانات', 'Renew listings'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
                tr('الإعلانات المنتهية مخفية عن اكتشف وتبقى محفوظة هنا.',
                    'Expired listings are hidden from Discover and kept here.'),
                style: Theme.of(context).textTheme.bodySmall),
          ),
          for (final product in expiring) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: product.imageUrl.startsWith('http')
                        ? Image.network(product.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.image_not_supported_outlined))
                        : const Icon(Icons.image_outlined),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      product.isExpiredAt(now)
                          ? tr('منتهي • مخفي عن اكتشف',
                              'Expired • hidden from Discover')
                          : tr('ينتهي في ${_date(product.expiresAt!)}',
                              'Expires ${_date(product.expiresAt!)}'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: product.isExpiredAt(now)
                              ? colors.error
                              : colors.onSurfaceVariant),
                    ),
                  ],
                )),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: ValueKey('renew-product-${product.id}'),
                  onPressed:
                      busyProductId == null ? () => onRenew(product) : null,
                  child: busyProductId == product.id
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(product.isExpiredAt(now)
                          ? tr('تجديد', 'Renew')
                          : tr('تمديد', 'Extend')),
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  String _date(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Keeps the existing paid renewal flow, with expired products still
/// manageable from Account → My Products. No records are deleted.
class ExpiringProductsNotification extends StatefulWidget {
  final String sellerId;
  final List<Product>? products;

  const ExpiringProductsNotification({
    super.key,
    required this.sellerId,
    this.products,
  });

  @override
  State<ExpiringProductsNotification> createState() =>
      _ExpiringProductsNotificationState();
}

class _ExpiringProductsNotificationState
    extends State<ExpiringProductsNotification> {
  String? _busyId;

  String _tr(String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  @override
  void initState() {
    super.initState();
    if (widget.products == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context
              .read<ProductCleanupService>()
              .checkExpiringProducts(widget.sellerId);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products ??
        context.watch<ProductCleanupService>().expiringProducts;
    return ProductExpiryNotice(
      products: products.where((p) => p.sellerId == widget.sellerId).toList(),
      now: DateTime.now(),
      busyProductId: _busyId,
      onRenew: _showExtensionOptions,
    );
  }

  Future<void> _showExtensionOptions(Product product) async {
    if (_busyId != null) return;
    final auth = context.read<EnhancedAuthService>();
    final sellerId = auth.user?.uid;
    if (sellerId == null ||
        auth.isGuest ||
        sellerId != widget.sellerId ||
        product.sellerId != sellerId) {
      _showMessage(
          _tr('سجّل الدخول بحساب مالك الإعلان', 'Sign in as the listing owner'),
          isError: true);
      return;
    }
    final selected = await showModalBottomSheet<_ExtensionOption>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_tr('اختر مدة التجديد', 'Choose renewal duration'),
                  style: Theme.of(sheetContext).textTheme.titleMedium),
              for (final option in _extensionOptions)
                ListTile(
                  leading: const Icon(Icons.toll),
                  title: Text(_tr('${option.days} يوم', '${option.days} days')),
                  subtitle: Text(_tr(
                      '${option.coinCost} كوين', '${option.coinCost} coins')),
                  onTap: () => Navigator.pop(sheetContext, option),
                ),
              TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(_tr('إلغاء', 'Cancel'))),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null || _busyId != null) return;
    if (context.read<EnhancedAuthService>().user?.uid != sellerId) return;
    setState(() => _busyId = product.id);
    try {
      final result =
          await context.read<ProductCleanupService>().extendProductLifetime(
                productId: product.id,
                sellerId: sellerId,
                extensionDays: selected.days,
                coinCost: selected.coinCost,
              );
      if (!mounted) return;
      if (result.success) {
        _showMessage(_tr(
            'تم تجديد الإعلان ${selected.days} يوم مقابل ${selected.coinCost} كوين',
            'Listing renewed for ${selected.days} days for ${selected.coinCost} coins'));
        // Refresh the cached Discover list and wallet after the confirmed
        // server transaction. A refresh error never reports a failed renewal.
        final coins = context.read<CoinService>();
        final products = context.read<ProductService>();
        try {
          await Future.wait(
              [coins.loadUserCoins(sellerId), products.fetchProducts()]);
        } catch (_) {}
      } else if (result.insufficientCoins) {
        _showMessage(_tr('رصيدك غير كافٍ', 'Insufficient balance'),
            isError: true);
      } else if (result.unauthorized) {
        _showMessage(
            _tr('يمكنك تجديد منتجاتك فقط',
                'You can only renew your own listings'),
            isError: true);
      } else {
        _showMessage(
            _tr('تعذر تجديد الإعلان. حاول مرة أخرى.',
                'Could not renew listing. Try again.'),
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : Colors.green,
    ));
  }
}

/// Optional notice for owner navigation; do not present expired records as
/// though they had not yet reached their deadline.
class ExpiringProductsBanner extends StatelessWidget {
  final String sellerId;
  final VoidCallback? onTap;

  const ExpiringProductsBanner({super.key, required this.sellerId, this.onTap});

  @override
  Widget build(BuildContext context) {
    final count = context
        .watch<ProductCleanupService>()
        .expiringProducts
        .where((p) => p.sellerId == sellerId)
        .length;
    if (count == 0) return const SizedBox.shrink();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return ListTile(
      leading: const Icon(Icons.timer_outlined),
      title: Text(ar
          ? 'إعلانات منتهية أو تنتهي قريباً: $count'
          : 'Expired or soon-expiring listings: $count'),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
