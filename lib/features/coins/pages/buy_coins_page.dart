import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/loqta_colors.dart';
import '../../../core/widgets/custom_app_bar.dart';
import '../../support/presentation/pages/contact_admin_page.dart';

class BuyCoinsPage extends StatelessWidget {
  const BuyCoinsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: CustomAppBar(title: isArabic ? 'شراء التوكينز' : 'Buy Coins'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Purchasing is intentionally inactive. Show its status immediately
            // rather than offering package taps that lead to redundant dialogs.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: LoqtaColors.orange.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: LoqtaColors.orange,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'شراء التوكينز غير متاح حالياً'
                              : 'Coin purchases are currently unavailable',
                          key: const ValueKey('coin-purchase-unavailable'),
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('coin-purchase-support'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ContactAdminPage(),
                      ),
                    ),
                    icon: const Icon(Icons.support_agent),
                    label: Text(
                      isArabic
                          ? 'تواصل مع الدعم الفني'
                          : 'Contact technical support',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: LoqtaColors.orange,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF9E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD700), width: 1),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: Color(0xFFB8860B),
                    size: 20,
                  ),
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
          ],
        ),
      ),
    );
  }
}
