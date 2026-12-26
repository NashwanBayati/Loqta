import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/saved_location_store.dart';
import '../../../../core/services/whatsapp_contact_store.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/language_switcher.dart';
import '../../../../core/widgets/theme_switcher.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../help/presentation/pages/help_center_page.dart';
import '../../../orders/presentation/pages/orders_page.dart';
import '../../../payment/presentation/pages/payment_methods_page.dart';
import '../../../test/presentation/pages/firebase_test_page.dart';
import '../../../chat/presentation/pages/chat_migration_page.dart';
import '../../../wishlist/presentation/pages/wishlist_page.dart';
import '../../../support/presentation/pages/contact_admin_page.dart';
import 'edit_profile_page.dart';
import 'edit_home_addresses_page.dart';
import 'my_products_page.dart';
import 'saved_items_page.dart';

import 'my_services_page.dart';
import '../../../admin/presentation/pages/admin_dashboard_page.dart';
import '../../../admin/presentation/pages/admin_ad_manager_page.dart';
import '../../../../core/services/coin_service.dart';
import '../../../../core/theme/loqta_colors.dart';
import '../../../coins/pages/coin_wallet_page.dart';

class AccountPage extends StatefulWidget {
  final bool active;
  const AccountPage({Key? key, this.active = true}) : super(key: key);

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  String? _privateUid;
  Future<SavedLocations>? _locationsFuture;
  Future<SavedWhatsAppContact?>? _whatsAppFuture;

  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;

  void _preparePrivateStatus(String? uid, {bool refresh = false}) {
    if (!refresh && _privateUid == uid) return;
    _privateUid = uid;
    // Keep the futures stable across rebuilds. Never display the points or
    // contact digits in the account overview, only their owner's saved state.
    _locationsFuture = uid == null ? null : SavedLocationStore(uid).load();
    _whatsAppFuture = uid == null ? null : WhatsAppContactStore(uid).load();
  }

  Future<void> _openPage(Widget page, {bool privateSetting = false}) async {
    if (privateSetting && _privateUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_tr('سجّل الدخول لإدارة بياناتك الخاصة.', 'Sign in to manage your private details.')),
      ));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() => _preparePrivateStatus(_privateUid, refresh: true));
  }

  Widget _subpage(String title, Widget page) =>
      Scaffold(appBar: CustomAppBar(title: title), body: page);

  Widget _sectionTitle(String title, {String? note}) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Row(children: [
      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
      if (note != null) Text(note, style: Theme.of(context).textTheme.bodySmall),
    ]),
  );

  Widget _shortcut({
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? accent,
  }) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      key: key,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      leading: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(
          color: (accent ?? colors.primary).withValues(alpha: .10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: accent ?? colors.primary, size: 22),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    );
  }

  Widget _actionCard({
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: key,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14), onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 38, height: 38,
              decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: colors.onPrimaryContainer, size: 22)),
            const SizedBox(height: 7),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text(subtitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }

  String _locationStatus(AsyncSnapshot<SavedLocations> snapshot, int slot) {
    if (_privateUid == null) return _tr('سجّل الدخول للحفظ', 'Sign in to save');
    if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
      return _tr('جاري التحميل…', 'Loading…');
    }
    if (!snapshot.hasData) return _tr('إدارة النقطة المحفوظة', 'Manage saved pin');
    final point = snapshot.data!.forSlot(slot);
    if (point == null) return _tr('تحديد نقطة على الخريطة', 'Set a pin on the map');
    return snapshot.data!.localOnly
      ? _tr('محفوظ على هذا الجهاز', 'Saved on this device')
      : _tr('نقطة محفوظة', 'Pin saved');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<EnhancedAuthService>();
    final uid = widget.active && auth.user != null && !auth.isGuest ? auth.user!.uid : null;
    _preparePrivateStatus(uid);
    final colors = Theme.of(context).colorScheme;
    final sectionShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.outlineVariant));

    return Scaffold(
      appBar: CustomAppBar(title: l10n.account, actions: [
        IconButton(
          key: const Key('account-settings'),
          tooltip: l10n.settings,
          icon: const Icon(Icons.settings_outlined, color: LoqtaColors.orange),
          onPressed: () => _showSettingsModal(context, l10n),
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        children: [
          _buildProfileSection(context, l10n),
          const SizedBox(height: 12),
          _sectionTitle(_tr('التواصل والمواقع', 'Contact and locations'),
            note: _tr('بيانات خاصة', 'Private details')),
          Card(
            elevation: 0, margin: EdgeInsets.zero, shape: sectionShape,
            child: Column(children: [
              FutureBuilder<SavedWhatsAppContact?>(
                future: _whatsAppFuture,
                builder: (context, snapshot) {
                  final contact = snapshot.data;
                  final subtitle = uid == null ? _tr('سجّل الدخول للحفظ', 'Sign in to save')
                    : snapshot.connectionState == ConnectionState.waiting ? _tr('جاري التحميل…', 'Loading…')
                    : contact != null ? contact.localOnly
                      ? _tr('محفوظ على هذا الجهاز', 'Saved on this device')
                      : _tr('محفوظ في حسابك', 'Saved to your account')
                    : snapshot.hasError ? _tr('إدارة رقمك الخاص', 'Manage private number')
                    : _tr('إضافة أو تحديث رقمك الخاص', 'Add or update your private number');
                  return _shortcut(
                    key: const Key('account-whatsapp'), icon: Icons.chat_outlined,
                    title: _tr('واتساب', 'WhatsApp'), subtitle: subtitle,
                    accent: Colors.green.shade600,
                    onTap: () => _openPage(const EditProfilePage(openWhatsApp: true), privateSetting: true),
                  );
                },
              ),
              const Divider(height: 1),
              FutureBuilder<SavedLocations>(
                future: _locationsFuture,
                builder: (context, snapshot) => Column(children: [
                  _shortcut(
                    key: const Key('account-home-location'), icon: Icons.home_outlined,
                    title: _tr('موقع البيت', 'Home location'), subtitle: _locationStatus(snapshot, 1),
                    onTap: () => _openPage(const EditHomeAddressesPage(initialSlot: 1), privateSetting: true),
                  ),
                  const Divider(height: 1),
                  _shortcut(
                    key: const Key('account-work-location'), icon: Icons.work_outline,
                    title: _tr('موقع العمل', 'Work location'), subtitle: _locationStatus(snapshot, 2),
                    onTap: () => _openPage(const EditHomeAddressesPage(initialSlot: 2), privateSetting: true),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _sectionTitle(_tr('نشاطي', 'My activity')),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _actionCard(key: const Key('account-my-products'),
              icon: Icons.shopping_bag_outlined, title: l10n.myProducts,
              subtitle: _tr('إدارة', 'Manage'),
              onTap: () => _openPage(_subpage(l10n.myProducts, const MyProductsPage())))),
            const SizedBox(width: 7),
            Expanded(child: _actionCard(key: const Key('account-my-services'),
              icon: Icons.handyman_outlined, title: l10n.myServices,
              subtitle: _tr('إدارة', 'Manage'),
              onTap: () => _openPage(_subpage(l10n.myServices, const MyServicesPage())))),
            const SizedBox(width: 7),
            Expanded(child: _actionCard(key: const Key('account-saved-items'),
              icon: Icons.favorite_border, title: l10n.savedItems,
              subtitle: _tr('عرض', 'View'),
              onTap: () => _openPage(_subpage(l10n.savedItems, const SavedItemsPage())))),
          ]),
          const SizedBox(height: 12),
          Card(
            elevation: 0, margin: EdgeInsets.zero, shape: sectionShape,
            child: Consumer<CoinService>(builder: (context, coinSvc, _) =>
              _shortcut(
                key: const Key('account-coin-wallet'),
                icon: Icons.toll, accent: LoqtaColors.orange,
                title: _tr('محفظة العملات', 'Coin wallet'),
                subtitle: '${coinSvc.coins} ${_tr('عملة', 'coins')}',
                onTap: () => _openPage(const CoinWalletPage()),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            elevation: 0, margin: EdgeInsets.zero, shape: sectionShape,
            child: _shortcut(
              key: const Key('account-contact-admin'),
              icon: Icons.support_agent,
              title: _tr('تواصل مع الإدارة', 'Contact administration'),
              subtitle: _tr('شكوى أو اقتراح أو طلب مساعدة', 'Complaint, suggestion or support'),
              onTap: () => _openPage(const ContactAdminPage(), privateSetting: true),
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => _showSettingsModal(context, l10n),
            icon: const Icon(Icons.settings_outlined),
            label: Text(l10n.settings),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Center(child: Text(
            _tr('تطوير لگطة بواسطة VIT للحلول الرقمية والبرمجية', 'LOQTA developed by VIT Digital and Software Solutions'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          )),
          const SizedBox(height: 4),
          Center(child: Text(
            '© ${DateTime.now().year} VIT · ${_tr('جميع الحقوق محفوظة', 'All rights reserved')}',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall,
          )),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(
      height: 1,
      color: AppColors.border,
      indent: 56,
    );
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
          Icon(
            icon,
            size: 14,
            color: Theme.of(context).colorScheme.primary,
          ),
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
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

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(
        title,
        style: AppTextStyles.bodyLarge.copyWith(
          fontWeight: FontWeight.w500,
          color: Theme.of(context).textTheme.bodyMedium?.color,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: AppTextStyles.bodyMedium.copyWith(
          color: Theme.of(context).textTheme.bodySmall?.color,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: Theme.of(context).textTheme.bodySmall?.color,
      ),
      onTap: onTap,
    );
  }

  Widget _buildMenuSection(BuildContext context, AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        children: [
          _buildMenuItem(
            context: context,
            icon: Icons.favorite_outline,
            title: l10n.savedItems,
            subtitle: l10n.yourSavedProducts,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const WishlistPage(),
                ),
              );
            },
          ),
          _buildDivider(),
          _buildMenuItem(
            context: context,
            icon: Icons.home_outlined,
            title: 'المواقع المحفوظة',
            subtitle: 'إدارة موقع المنزل والعمل للمشاركة في الدردشة',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EditHomeAddressesPage(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfileSection(BuildContext context, AppLocalizations l10n) {
    return Consumer<FirebaseProvider>(
      builder: (context, firebaseProvider, child) {
        final user = firebaseProvider.user;
        final auth = context.watch<EnhancedAuthService>();
        final appUser = auth.appUser;
        final uid = user?.uid ?? auth.user?.uid;
        final displayName = user?.displayName ?? appUser?.name ?? _tr('مستخدم لگطة', 'LOQTA user');
        final email = user?.email ?? appUser?.email ?? '';
        final photo = user?.photoURL ?? appUser?.profileImageUrl;
        final colors = Theme.of(context).colorScheme;

        Widget placeholder() => Icon(Icons.person_outline, size: 34, color: colors.primary);
        Widget photoWidget() {
          if (photo == null || photo.isEmpty) return placeholder();
          if (photo.startsWith('http://') || photo.startsWith('https://')) {
            return Image.network(photo, fit: BoxFit.cover, alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => placeholder());
          }
          if (photo.startsWith('assets/')) {
            return Image.asset(photo, fit: BoxFit.cover, alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => placeholder());
          }
          return placeholder();
        }

        Widget buildCard({required int followerCount, required double ratingAvg,
          required int ratingCount}) => Card(
          elevation: 0, margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: colors.outlineVariant)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Semantics(
                  button: true, label: _tr('تغيير الصورة الشخصية', 'Change profile picture'),
                  child: InkWell(
                    key: const Key('account-edit-avatar'),
                    borderRadius: BorderRadius.circular(50),
                    onTap: () => _openPage(const EditProfilePage(openAvatar: true), privateSetting: true),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 74, height: 74,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle, color: colors.primaryContainer,
                          border: Border.all(color: colors.outlineVariant, width: 2),
                        ),
                        child: ClipOval(child: photoWidget()),
                      ),
                      PositionedDirectional(
                        bottom: -1, end: -3,
                        child: Container(width: 25, height: 25,
                          decoration: BoxDecoration(shape: BoxShape.circle,
                            color: LoqtaColors.orange, border: Border.all(color: colors.surface, width: 2)),
                          child: const Icon(Icons.edit, size: 14, color: Colors.white)),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(displayName, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  if (email.isNotEmpty)
                    Text(email, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                  TextButton.icon(
                    key: const Key('account-edit-profile'),
                    onPressed: () => _openPage(const EditProfilePage(), privateSetting: true),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: Text(l10n.editProfile, maxLines: 1, overflow: TextOverflow.ellipsis),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 40), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  ),
                ])),
              ]),
              const Divider(height: 20),
              Wrap(alignment: WrapAlignment.center, spacing: 7, runSpacing: 7, children: [
                _buildStatBadge(context: context, icon: Icons.groups_2_outlined,
                  label: _tr('متابع', 'followers'), value: '$followerCount'),
                _buildStatBadge(context: context, icon: Icons.star_outline,
                  label: _tr('تقييم', 'rating'),
                  value: ratingCount > 0 ? '${ratingAvg.toStringAsFixed(1)} ($ratingCount)' : _tr('جديد', 'new')),
                Consumer<CoinService>(builder: (context, coinSvc, _) => _buildStatBadge(
                  context: context, icon: Icons.toll,
                  label: _tr('عملة', 'coins'), value: '${coinSvc.coins}')),
              ]),
            ]),
          ),
        );

        if (uid == null) return buildCard(followerCount: 0, ratingAvg: 0, ratingCount: 0);
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data() ?? const <String, dynamic>{};
            return buildCard(
              followerCount: (data['followerCount'] as num?)?.toInt() ?? 0,
              ratingAvg: (data['sellerRatingAvg'] as num?)?.toDouble() ?? 0,
              ratingCount: (data['sellerRatingCount'] as num?)?.toInt() ?? 0,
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
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(20)),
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
                            leading: const Icon(Icons.toll,
                                color: Color(0xFFF97316)),
                            title: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'محفظة العملات'
                                  : 'Coin Wallet',
                              style: AppTextStyles.bodyLarge
                                  .copyWith(fontWeight: FontWeight.w500),
                            ),
                            subtitle: Row(
                              children: [
                                const Icon(Icons.toll,
                                    size: 13, color: Color(0xFFF97316)),
                                const SizedBox(width: 4),
                                Text(
                                  '${coinSvc.coins} '
                                  '${Localizations.localeOf(context).languageCode == 'ar' ? 'عملة' : 'coins'}',
                                  style: AppTextStyles.bodySmall
                                      .copyWith(color: const Color(0xFFEA580C)),
                                ),
                              ],
                            ),
                            trailing:
                                const Icon(Icons.arrow_forward_ios, size: 16),
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const CoinWalletPage()),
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
                            'المواقع المحفوظة',
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontWeight: FontWeight.w500,
                              color:
                                  Theme.of(context).textTheme.bodyMedium?.color,
                            ),
                          ),
                          subtitle: Text(
                            'إدارة موقع المنزل والعمل',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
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
                                DocumentSnapshot<Map<String, dynamic>>>(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .snapshots(includeMetadataChanges: true),
                              builder: (context, snapshot) {
                                final data = snapshot.data?.data() ??
                                    const <String, dynamic>{};
                                final isAdmin = data['isAdmin'] == true &&
                                    !authService.isGuest && authService.user?.isAnonymous == false &&
                                    snapshot.data?.metadata.isFromCache == false &&
                                    snapshot.data?.metadata.hasPendingWrites == false &&
                                    snapshot.data?.id == userId;
                                if (!isAdmin) {
                                  return const SizedBox.shrink();
                                }

                                return ListTile(
                                  leading: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                    color: Colors.deepOrange,
                                  ),
                                  title: Text(
                                    'لوحة الأدمن',
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'إحصائيات الأسبوع وإدارة الحسابات والمنشورات',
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
                                DocumentSnapshot<Map<String, dynamic>>>(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .snapshots(includeMetadataChanges: true),
                              builder: (context, snapshot) {
                                final data = snapshot.data?.data() ??
                                    const <String, dynamic>{};
                                final isAdmin = data['isAdmin'] == true &&
                                    !authService.isGuest && authService.user?.isAnonymous == false &&
                                    snapshot.data?.metadata.isFromCache == false &&
                                    snapshot.data?.metadata.hasPendingWrites == false &&
                                    snapshot.data?.id == userId;
                                if (!isAdmin) return const SizedBox.shrink();
                                return ListTile(
                                  leading: const Icon(Icons.campaign_outlined,
                                      color: Colors.deepOrange),
                                  title: Text(
                                    'إدارة الإعلانات',
                                    style: AppTextStyles.bodyLarge
                                        .copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text('إعلانات صفحة اكتشف',
                                      style: AppTextStyles.bodyMedium),
                                  trailing: const Icon(Icons.arrow_forward_ios,
                                      size: 16),
                                  onTap: () {
                                    Navigator.pop(context);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const AdminAdManagerPage()),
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
                                DocumentSnapshot<Map<String, dynamic>>>(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .snapshots(),
                              builder: (context, snapshot) {
                                final data = snapshot.data?.data() ??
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
                                          : 'الحذف النهائي سيكون في: $deleteAfterText',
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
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
                final firebaseProvider =
                    Provider.of<FirebaseProvider>(context, listen: false);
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
            child: const Text(
              'تأكيد',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('requestAccountDeletion');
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
      BuildContext context) async {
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
      final callable = FirebaseFunctions.instance
          .httpsCallable('cancelAccountDeletionRequest');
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
