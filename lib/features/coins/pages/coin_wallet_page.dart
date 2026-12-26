import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/coin_package.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/models/coin_transaction.dart';
import 'buy_coins_page.dart';

class CoinWalletPage extends StatelessWidget {
  const CoinWalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<EnhancedAuthService>().user?.uid;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: CustomAppBar(title: isArabic ? 'محفظة العملات' : 'Coin Wallet'),
      body: Column(
        children: [
          // ── Balance Card ─────────────────────────────────
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.toll, color: Color(0xFFFFD700), size: 36),
                    const SizedBox(width: 10),
                    if (userId == null)
                      const Text(
                        '—',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    else
                      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        key: ValueKey(userId),
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(userId)
                            .snapshots(),
                        builder: (context, snapshot) {
                          final data = snapshot.data?.data();
                          final value = data?['coins'];
                          final label =
                              snapshot.hasError ||
                                  snapshot.connectionState ==
                                      ConnectionState.waiting ||
                                  data == null
                              ? '—'
                              : value == null
                              ? '0'
                              : value is num && value.isFinite && value >= 0
                              ? value.toStringAsFixed(0)
                              : '—';
                          return Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 40,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isArabic ? 'رصيد عملاتك' : 'Your Coin Balance',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: CoinService.mutationsEnabled
                      ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BuyCoinsPage(),
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                  label: Text(isArabic ? 'اشتر عملات' : 'Buy Coins'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD700),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (!CoinService.mutationsEnabled)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                isArabic
                    ? 'المكافآت والشراء والصرف متوقفة مؤقتاً؛ الرصيد محفوظ.'
                    : 'Rewards, purchases and spending are temporarily paused. Your balance is preserved.',
              ),
            ),
          if (CoinService.mutationsEnabled) ...[
            // ── How to Earn ──────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.emoji_events,
                    color: Color(0xFFFFD700),
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isArabic ? 'كيف تكسب عملات؟' : 'How to Earn Coins?',
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _buildEarnItem(
              Icons.shopping_bag_outlined,
              isArabic ? 'نشر منتج' : 'Post a product',
              '+${CoinRewards.postProduct}',
              context,
            ),
            _buildEarnItem(
              Icons.build_outlined,
              isArabic ? 'نشر خدمة' : 'Post a service',
              '+${CoinRewards.postService}',
              context,
            ),
            _buildEarnItem(
              Icons.share_outlined,
              isArabic
                  ? 'مشاركة منتج عبر واتساب'
                  : 'Share product via WhatsApp',
              '+${CoinRewards.shareProduct}',
              context,
            ),
            _buildEarnItem(
              Icons.person_add_outlined,
              isArabic ? 'دعوة صديق' : 'Invite a friend',
              '+${CoinRewards.referralInviter}',
              context,
            ),
            _buildEarnItem(
              Icons.today_outlined,
              isArabic ? 'تسجيل الدخول اليومي' : 'Daily login',
              '+${CoinRewards.dailyLogin}',
              context,
            ),
          ],
          const Divider(height: 24),

          // ── Transaction History ──────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.history, color: AppColors.primary, size: 20),
                const SizedBox(width: 6),
                Text(
                  isArabic ? 'سجل المعاملات' : 'Transaction History',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          if (userId == null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                isArabic
                    ? 'سجّل الدخول لرؤية سجلك'
                    : 'Sign in to see your history',
              ),
            )
          else
            Expanded(
              child: StreamBuilder<List<CoinTransaction>>(
                stream: context.read<CoinService>().transactionsStream(userId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final txns = snapshot.data ?? [];
                  if (txns.isEmpty) {
                    return Center(
                      child: Text(
                        isArabic
                            ? 'لا توجد معاملات بعد'
                            : 'No transactions yet',
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: txns.length,
                    itemBuilder: (ctx, i) =>
                        _buildTransactionTile(txns[i], isArabic),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEarnItem(
    IconData icon,
    String label,
    String reward,
    BuildContext context,
  ) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: AppColors.primary, size: 22),
      title: Text(label, style: AppTextStyles.bodyMedium),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFD700).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.toll, size: 14, color: Color(0xFFB8860B)),
            const SizedBox(width: 4),
            Text(
              reward,
              style: const TextStyle(
                color: Color(0xFFB8860B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionTile(CoinTransaction txn, bool isArabic) {
    final isPositive = txn.amount >= 0;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: (isPositive ? Colors.green : Colors.red).withValues(
          alpha: 0.1,
        ),
        child: Icon(
          isPositive ? Icons.add : Icons.remove,
          color: isPositive ? Colors.green : Colors.red,
          size: 18,
        ),
      ),
      title: Text(txn.reason, style: AppTextStyles.bodyMedium),
      subtitle: Text(
        _formatDate(txn.createdAt, isArabic),
        style: AppTextStyles.bodySmall.copyWith(color: Colors.grey),
      ),
      trailing: Text(
        '${isPositive ? '+' : ''}${txn.amount}',
        style: TextStyle(
          color: isPositive ? Colors.green : Colors.red,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  String _formatDate(DateTime dt, bool isArabic) {
    final d =
        '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
    return d;
  }
}
