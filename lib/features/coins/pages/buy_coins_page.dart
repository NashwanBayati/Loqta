import 'package:flutter/material.dart';

import '../../../../core/models/coin_package.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';

class BuyCoinsPage extends StatelessWidget {
  const BuyCoinsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: CustomAppBar(
        title: isArabic ? 'شراء عملات' : 'Buy Coins',
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header notice
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF9E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD700), width: 1),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Color(0xFFB8860B), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'العملات تُستخدم داخل التطبيق فقط ولا يمكن تحويلها إلى نقود حقيقية.'
                          : 'Coins are for in-app use only and cannot be converted to real money.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: const Color(0xFF7A5C00),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              isArabic ? 'اختر الباقة المناسبة' : 'Choose a package',
              style: AppTextStyles.titleMedium
                  .copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: CoinPackage.defaultPackages
                    .map((pkg) => _buildPackageCard(context, pkg, isArabic))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPackageCard(
      BuildContext context, CoinPackage pkg, bool isArabic) {
    final isPopular = pkg.packageId == 'pkg_600';

    return Stack(
      children: [
        GestureDetector(
          onTap: () => _onBuyTap(context, pkg, isArabic),
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: isPopular
                  ? const LinearGradient(
                      colors: [Color(0xFF1A1A2E), Color(0xFF16213E)])
                  : null,
              color: isPopular ? null : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isPopular
                    ? const Color(0xFFFFD700)
                    : Theme.of(context).dividerColor,
                width: isPopular ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                // Coin stack icon
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.toll,
                      color: Color(0xFFFFD700), size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic
                            ? '${pkg.totalCoins} عملة'
                            : '${pkg.totalCoins} Coins',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isPopular ? Colors.white : null,
                        ),
                      ),
                      if (pkg.bonusCoins > 0)
                        Text(
                          isArabic
                              ? '+ ${pkg.bonusCoins} مجاناً'
                              : '+ ${pkg.bonusCoins} bonus',
                          style: const TextStyle(
                            color: Color(0xFF4CAF50),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '\$${pkg.price.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color:
                        isPopular ? const Color(0xFFFFD700) : AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isPopular)
          Positioned(
            top: 0,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD700),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(8),
                ),
              ),
              child: Text(
                isArabic ? 'الأكثر شعبية' : 'Most Popular',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _onBuyTap(BuildContext context, CoinPackage pkg, bool isArabic) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isArabic ? 'قريباً' : 'Coming Soon'),
        content: Text(
          isArabic
              ? 'شراء العملات غير متاح حالياً. سيتم تفعيل الدفع قريباً.'
              : 'Coin purchase is not available yet. Payments will be enabled soon.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isArabic ? 'حسناً' : 'OK'),
          ),
        ],
      ),
    );
  }
}
