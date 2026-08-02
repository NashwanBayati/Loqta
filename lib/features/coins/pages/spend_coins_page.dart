import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/coin_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/loqta_colors.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import 'coin_wallet_page.dart';

class SpendCoinsPage extends StatelessWidget {
  final String postId;
  final String postTitle;

  const SpendCoinsPage({
    super.key,
    required this.postId,
    required this.postTitle,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final coinService = context.watch<CoinService>();
    final userId = context.read<EnhancedAuthService>().user?.uid;
    return Scaffold(
      appBar: CustomAppBar(
        title: isArabic ? 'ترقية المنشور' : 'Post Upgrade',
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                postTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.toll, color: LoqtaColors.orange),
                  const SizedBox(width: 6),
                  Text(
                    isArabic
                        ? 'رصيدك: ${coinService.coins} عملة'
                        : 'Balance: ${coinService.coins} coins',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: LoqtaColors.orange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                isArabic ? 'اختر نوع الترقية' : 'Choose upgrade type',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _buildSpendOption(
                context: context,
                icon: Icons.rocket_launch,
                iconColor: Colors.deepPurple,
                title: isArabic ? 'تمييز المنشور' : 'Boost Post',
                subtitle: isArabic
                    ? 'يظهر في أعلى قائمة الاكتشاف'
                    : 'Appear at the top of Discover',
                cost: CoinRewards.boostPost,
                isArabic: isArabic,
                onTap: userId == null
                    ? null
                    : () => _spend(
                          context,
                          isArabic,
                          coinService.spendBoostPost(userId, postId),
                          CoinRewards.boostPost,
                        ),
              ),
              const SizedBox(height: 12),
              _buildSpendOption(
                context: context,
                icon: Icons.star_border_rounded,
                iconColor: Colors.orange,
                title: isArabic ? 'إبراز المنشور' : 'Highlight Post',
                subtitle: isArabic
                    ? 'إطار مميز وشارة خاصة'
                    : 'Special frame and badge on your post',
                cost: CoinRewards.highlightPost,
                isArabic: isArabic,
                onTap: userId == null
                    ? null
                    : () => _spend(
                          context,
                          isArabic,
                          coinService.spendHighlightPost(userId, postId),
                          CoinRewards.highlightPost,
                        ),
              ),
              const SizedBox(height: 12),
              _buildSpendOption(
                context: context,
                icon: Icons.workspace_premium,
                iconColor: const Color(0xFFF97316),
                title: isArabic ? 'قائمة مميزة' : 'Premium Listing',
                subtitle: isArabic
                    ? 'يظهر كإعلان مميز في التطبيق'
                    : 'Featured ad across the app',
                cost: CoinRewards.premiumListing,
                isArabic: isArabic,
                onTap: userId == null
                    ? null
                    : () => _spend(
                          context,
                          isArabic,
                          coinService.spendPremiumListing(userId, postId),
                          CoinRewards.premiumListing,
                        ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CoinWalletPage()),
                ),
                icon: const Icon(Icons.add_circle_outline),
                label: Text(isArabic ? 'احتاج عملات أكثر' : 'Need more coins?'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpendOption({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required int cost,
    required bool isArabic,
    required VoidCallback? onTap,
  }) {
    final coinService = context.watch<CoinService>();
    final canAfford = coinService.coins >= cost;

    return GestureDetector(
      onTap: canAfford ? onTap : null,
      child: AnimatedOpacity(
        opacity: canAfford ? 1 : 0.45,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppTextStyles.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600)),
                    Text(subtitle,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: Colors.grey)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: LoqtaColors.orange.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.toll, size: 14, color: LoqtaColors.orange),
                    const SizedBox(width: 4),
                    Text(
                      '$cost',
                      style: const TextStyle(
                          color: LoqtaColors.orange,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _spend(
    BuildContext context,
    bool isArabic,
    Future<bool> spendFuture,
    int cost,
  ) async {
    final coinService = context.read<CoinService>();
    if (coinService.coins < cost) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic ? 'رصيد غير كافٍ' : 'Not enough coins'),
        backgroundColor: Colors.red,
      ));
      return;
    }
    final ok = await spendFuture;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? (isArabic ? 'تم تطبيق الترقية بنجاح!' : 'Upgrade applied!')
          : (isArabic ? 'فشلت العملية' : 'Failed')),
      backgroundColor: ok ? Colors.green : Colors.red,
    ));
    if (ok) Navigator.pop(context);
  }
}
