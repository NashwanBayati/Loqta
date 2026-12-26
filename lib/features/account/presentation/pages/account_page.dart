import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/language_switcher.dart';
import '../../../../core/widgets/theme_switcher.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../help/presentation/pages/help_center_page.dart';
import 'edit_profile_page.dart';
import 'edit_home_addresses_page.dart';
import 'my_products_page.dart';

import 'my_services_page.dart';
import '../../../admin/presentation/pages/admin_dashboard_page.dart';
import '../../../admin/presentation/pages/admin_ad_manager_page.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/theme/loqta_colors.dart';
import '../../../coins/pages/coin_wallet_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({Key? key}) : super(key: key);

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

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
    final auth = context.watch<EnhancedAuthService>();
    if (auth.user == null || auth.user!.isAnonymous || auth.isGuest) {
      final ar = Localizations.localeOf(context).languageCode == 'ar';
      return Scaffold(
        appBar: CustomAppBar(
          title: l10n.account,
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ar ? 'أهلاً بك في لقطة' : 'Welcome to Loqta',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ar
                        ? 'تصفّح الإعلانات بحرية. سجّل الدخول للنشر والحفظ والمراسلة.'
                        : 'Browse freely. Sign in to publish, save and message.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.pushNamed(context, '/auth'),
                    child: Text(ar ? 'تسجيل الدخول' : 'Sign in'),
                  ),
                  const SizedBox(height: 20),
                  const LanguageSwitcher(),
                  const SizedBox(height: 10),
                  const ThemeSwitcher(),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HelpCenterPage()),
                    ),
                    child: Text(ar ? 'المساعدة والأمان' : 'Help and safety'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: l10n.account,
        actions: [
          IconButton(
            icon: Icon(Icons.settings_outlined, color: LoqtaColors.orange),
            onPressed: () {
              _showSettingsModal(context, l10n);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Profile Section
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildProfileSection(context, l10n),
          ),
          // Tabs
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Container(
              decoration: BoxDecoration(
                color: LoqtaColors.orange.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: LoqtaColors.orange,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.14),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelColor: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black
                    : Colors.white,
                unselectedLabelColor: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.color,
                labelStyle: AppTextStyles.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                unselectedLabelStyle: AppTextStyles.titleSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                tabs: [
                  Tab(text: l10n.myProducts),
                  Tab(text: l10n.myServices),
                ],
              ),
            ),
          ),
          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [const MyProductsPage(), const MyServicesPage()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(height: 1, color: AppColors.border, indent: 56);
  }

  Widget _buildStatBadge({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.08)
            : AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            '$value $label',
            style: AppTextStyles.labelSmall.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context, AppLocalizations l10n) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: () {
          _showLogoutDialog(context, l10n);
        },
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.error),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        child: Text(
          l10n.logout,
          style: AppTextStyles.bodyLarge.copyWith(
            color: AppColors.error,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildProfileSection(BuildContext context, AppLocalizations l10n) {
    return Consumer<FirebaseProvider>(
      builder: (context, firebaseProvider, child) {
        final user = firebaseProvider.user;
        final currentUserId =
            user?.uid ?? context.read<EnhancedAuthService>().user?.uid;
        final displayName = user?.displayName ?? 'User';
        final email = user?.email ?? 'No email';
        final isArabic = Localizations.localeOf(context).languageCode == 'ar';

        Widget buildCard({
          required int followerCount,
          required double ratingAvg,
          required int ratingCount,
        }) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
            child: Column(
              children: [
                // Profile Picture
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).colorScheme.primary
                        .withOpacity(0.1),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.primary,
                      width: 2,
                    ),
                  ),
                  child: user?.photoURL != null
                      ? ClipOval(
                          child:
                              (user!.photoURL!.startsWith('http://') ||
                                  user.photoURL!.startsWith('https://'))
                              ? Image.network(
                                  user.photoURL!,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                  alignment: Alignment.topCenter,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      Icons.person,
                                      size: 40,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    );
                                  },
                                )
                              : user.photoURL!.startsWith('assets/')
                              ? Image.asset(
                                  user.photoURL!,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                  alignment: Alignment.topCenter,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      Icons.person,
                                      size: 40,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    );
                                  },
                                )
                              : Icon(
                                  Icons.person,
                                  size: 40,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                        )
                      : Icon(
                          Icons.person,
                          size: 40,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                ),

                const SizedBox(height: 16),

                // User Name
                Text(
                  displayName,
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),

                const SizedBox(height: 4),

                // User Email
                Text(
                  email,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),

                const SizedBox(height: 10),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildStatBadge(
                      context: context,
                      icon: Icons.groups_2_outlined,
                      label: isArabic ? 'متابع' : 'followers',
                      value: '$followerCount',
                    ),
                    _buildStatBadge(
                      context: context,
                      icon: Icons.star,
                      label: isArabic ? 'تقييم' : 'rating',
                      value: ratingCount > 0
                          ? '${ratingAvg.toStringAsFixed(1)} ($ratingCount)'
                          : (isArabic ? 'جديد' : 'new'),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Edit Profile Button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const EditProfilePage(),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      l10n.editProfile,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        if (currentUserId == null) {
          return buildCard(followerCount: 0, ratingAvg: 0, ratingCount: 0);
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(currentUserId)
              .snapshots(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data() ?? const <String, dynamic>{};
            final followerCount = (data['followerCount'] as num?)?.toInt() ?? 0;
            final ratingAvg =
                (data['sellerRatingAvg'] as num?)?.toDouble() ?? 0;
            final ratingCount =
                (data['sellerRatingCount'] as num?)?.toInt() ?? 0;

            return buildCard(
              followerCount: followerCount,
              ratingAvg: ratingAvg,
              ratingCount: ratingCount,
            );
          },
        );
      },
    );
  }

  void _showSettingsModal(BuildContext context, AppLocalizations l10n) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.settings,
                        style: AppTextStyles.titleLarge.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                // Content
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: Column(
                      children: [
                        // Language Switcher
                        Container(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Icon(
                                Icons.language_outlined,
                                color: Theme.of(context).colorScheme.primary,
                                size: 24,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.language,
                                      style: AppTextStyles.titleMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l10n.changeAppLanguage,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              const LanguageSwitcher(),
                            ],
                          ),
                        ),
                        _buildDivider(),
                        // Theme Switcher
                        Container(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Icon(
                                Icons.dark_mode_outlined,
                                color: Theme.of(context).colorScheme.primary,
                                size: 24,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.theme,
                                      style: AppTextStyles.titleMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l10n.changeAppTheme,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              const ThemeSwitcher(),
                            ],
                          ),
                        ),
                        _buildDivider(),
                        _buildDivider(),
                        // Coin Wallet
                        Consumer<CoinService>(
                          builder: (context, coinSvc, _) => ListTile(
                            leading: const Icon(
                              Icons.toll,
                              color: Color(0xFFF97316),
                            ),
                            title: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'محفظة العملات'
                                  : 'Coin Wallet',
                              style: AppTextStyles.bodyLarge.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Row(
                              children: [
                                const Icon(
                                  Icons.toll,
                                  size: 13,
                                  color: Color(0xFFF97316),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  Localizations.localeOf(context)
                                              .languageCode ==
                                          'ar'
                                      ? 'عرض الرصيد (قراءة فقط)'
                                      : 'View balance (read only)',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: const Color(0xFFEA580C),
                                  ),
                                ),
                              ],
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const CoinWalletPage(),
                                ),
                              );
                            },
                          ),
                        ),
                        // Addresses
                        ListTile(
                          leading: Icon(
                            Icons.home_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            'عناوين المنزل',
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.color,
                            ),
                          ),
                          subtitle: Text(
                            'إدارة عناوين المنزل',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.color,
                            ),
                          ),
                          trailing: Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const EditHomeAddressesPage(),
                              ),
                            );
                          },
                        ),
                        Consumer<EnhancedAuthService>(
                          builder: (context, authService, _) {
                            final userId = authService.user?.uid;
                            if (userId == null) {
                              return const SizedBox.shrink();
                            }

                            return StreamBuilder<
                              DocumentSnapshot<Map<String, dynamic>>
                            >(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .snapshots(),
                              builder: (context, snapshot) {
                                final data =
                                    snapshot.data?.data() ??
                                    const <String, dynamic>{};
                                final isAdmin = data['isAdmin'] == true;
                                if (!isAdmin) {
                                  return const SizedBox.shrink();
                                }

                                return ListTile(
                                  leading: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                    color: Colors.deepOrange,
                                  ),
                                  title: Text(
                                    'Admin Dashboard',
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Users, Produkte, Services verwalten',
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                  ),
                                  onTap: () {
                                    Navigator.pop(context);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const AdminDashboardPage(),
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                        // Admin Ads Manager
                        Consumer<EnhancedAuthService>(
                          builder: (context, authService, _) {
                            final userId = authService.user?.uid;
                            if (userId == null) return const SizedBox.shrink();
                            return StreamBuilder<
                              DocumentSnapshot<Map<String, dynamic>>
                            >(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .snapshots(),
                              builder: (context, snapshot) {
                                final data =
                                    snapshot.data?.data() ??
                                    const <String, dynamic>{};
                                final isAdmin = data['isAdmin'] == true;
                                if (!isAdmin) return const SizedBox.shrink();
                                return ListTile(
                                  leading: const Icon(
                                    Icons.campaign_outlined,
                                    color: Colors.deepOrange,
                                  ),
                                  title: Text(
                                    'Werbung verwalten / إدارة الإعلانات',
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Werbebanner in Discover',
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                  ),
                                  onTap: () {
                                    Navigator.pop(context);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const AdminAdManagerPage(),
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                        Consumer<EnhancedAuthService>(
                          builder: (context, authService, _) {
                            final userId = authService.user?.uid;
                            if (userId == null) {
                              return const SizedBox.shrink();
                            }

                            return StreamBuilder<
                              DocumentSnapshot<Map<String, dynamic>>
                            >(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .snapshots(),
                              builder: (context, snapshot) {
                                final data =
                                    snapshot.data?.data() ??
                                    const <String, dynamic>{};
                                final pending =
                                    data['accountDeletionPending'] == true;
                                final deleteAfterRaw =
                                    data['accountDeleteAfter'];
                                final deleteAfterText =
                                    deleteAfterRaw is Timestamp
                                    ? deleteAfterRaw
                                          .toDate()
                                          .toLocal()
                                          .toString()
                                          .split('.')
                                          .first
                                    : null;

                                if (data['accountDeletionProcessing'] == true) {
                                  return const ListTile(
                                    leading: Icon(Icons.hourglass_top),
                                    title: Text('طلب حذف الحساب قيد التنفيذ'),
                                    subtitle: Text(
                                      'لا يمكن إلغاء الطلب بعد بدء التنفيذ.',
                                    ),
                                  );
                                }
                                if (pending) {
                                  return ListTile(
                                    leading: const Icon(
                                      Icons.restore_from_trash_outlined,
                                      color: Colors.orange,
                                    ),
                                    title: Text(
                                      'إلغاء حذف الحساب',
                                      style: AppTextStyles.bodyLarge.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Colors.orange,
                                      ),
                                    ),
                                    subtitle: Text(
                                      deleteAfterText == null
                                          ? 'تم تسجيل طلب الحذف. يمكنك الإلغاء قبل التنفيذ.'
                                          : 'الموعد الذي يصبح بعده الحذف قابلاً للتنفيذ: $deleteAfterText',
                                      style: AppTextStyles.bodyMedium,
                                    ),
                                    trailing: const Icon(
                                      Icons.arrow_forward_ios,
                                      size: 16,
                                    ),
                                    onTap: () {
                                      Navigator.pop(context);
                                      _confirmCancelScheduledAccountDeletion(
                                        context,
                                      );
                                    },
                                  );
                                }

                                return ListTile(
                                  leading: const Icon(
                                    Icons.delete_forever_outlined,
                                    color: Colors.red,
                                  ),
                                  title: Text(
                                    'حذف الحساب',
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.red,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'سيتم حذف الحساب نهائياً بعد شهر مع حذف المنتجات والخدمات',
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                  ),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _confirmScheduleAccountDeletion(context);
                                  },
                                );
                              },
                            );
                          },
                        ),
                        // Removed Payment Methods, Help Center, and Orders
                        const SizedBox(height: 20),
                        // Logout Button
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _showLogoutDialog(context, l10n);
                              },
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.error),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                              child: Text(
                                l10n.logout,
                                style: AppTextStyles.bodyLarge.copyWith(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showLogoutDialog(BuildContext context, AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.logout),
        content: Text(l10n.logoutConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);

              try {
                final firebaseProvider = Provider.of<FirebaseProvider>(
                  context,
                  listen: false,
                );
                await firebaseProvider.signOut();

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Successfully logged out'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Logout failed: $e'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            },
            child: Text(
              l10n.logout,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmScheduleAccountDeletion(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد طلب حذف الحساب'),
        content: const Text(
          'هل تريد جدولة حذف الحساب؟\n\nسيتم حذف الحساب نهائياً بعد 30 يوماً، مع حذف كل المنتجات والخدمات والبيانات المرتبطة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'requestAccountDeletion',
      );
      final result = await callable.call();
      final deleteAfter =
          (result.data is Map && result.data['deleteAfter'] != null)
          ? result.data['deleteAfter'].toString()
          : null;

      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleteAfter == null
                ? 'تم تسجيل طلب حذف الحساب. سيتم الحذف الكامل بعد 30 يوماً.'
                : 'تم تسجيل طلب حذف الحساب. موعد الحذف: $deleteAfter',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تسجيل طلب حذف الحساب: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _confirmCancelScheduledAccountDeletion(
    BuildContext context,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إلغاء طلب حذف الحساب'),
        content: const Text(
          'هل تريد إلغاء طلب حذف الحساب؟\n\nسيبقى الحساب والمنتجات والخدمات بدون حذف.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('رجوع'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'إلغاء الحذف',
              style: TextStyle(color: Colors.orange),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'cancelAccountDeletionRequest',
      );
      await callable.call();

      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إلغاء طلب حذف الحساب بنجاح'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر إلغاء طلب حذف الحساب: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}
