import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';

enum AccountSettingsAction {
  savedLocations,
  administration,
  deleteAccount,
  cancelDeletion
}

/// Resolve labels using the sheet's own context so a language change while
/// the sheet is open rebuilds every entry in the new locale.
class AccountSettingsActionTile extends StatelessWidget {
  const AccountSettingsActionTile({
    super.key,
    required this.action,
    required this.onTap,
    this.deleteAfterText,
  });

  final AccountSettingsAction action;
  final VoidCallback onTap;
  final String? deleteAfterText;

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String arabic, String english) => ar ? arabic : english;
    final theme = Theme.of(context);
    final (icon, accent, titleColor, title, subtitle) = switch (action) {
      AccountSettingsAction.savedLocations => (
          Icons.home_outlined,
          theme.colorScheme.primary,
          theme.textTheme.bodyMedium?.color,
          tr('المواقع المحفوظة', 'Saved locations'),
          tr('إدارة موقع المنزل والعمل', 'Manage your home and work locations'),
        ),
      AccountSettingsAction.administration => (
          Icons.admin_panel_settings_outlined,
          Colors.deepOrange,
          null,
          tr('لوحة الأدمن', 'Admin dashboard'),
          tr('إحصائيات الأسبوع وإدارة الحسابات والمنشورات',
              'Weekly statistics and account and listing management'),
        ),
      AccountSettingsAction.deleteAccount => (
          Icons.delete_forever_outlined,
          Colors.red,
          Colors.red,
          tr('حذف الحساب', 'Delete account'),
          tr('سيتم حذف الحساب نهائياً بعد 30 يوماً مع حذف المنتجات والخدمات',
              'Your account, products and services will be permanently deleted after 30 days'),
        ),
      AccountSettingsAction.cancelDeletion => (
          Icons.restore_from_trash_outlined,
          Colors.orange,
          Colors.orange,
          tr('إلغاء حذف الحساب', 'Cancel account deletion'),
          deleteAfterText == null
              ? tr('تم تسجيل طلب الحذف. يمكنك الإلغاء قبل التنفيذ.',
                  'Deletion requested. You can cancel before it takes effect.')
              : tr('الحذف النهائي سيكون في: $deleteAfterText',
                  'Permanent deletion is scheduled for: $deleteAfterText'),
        ),
    };
    return ListTile(
      leading: Icon(icon, color: accent),
      title: Text(title,
          style: AppTextStyles.bodyLarge.copyWith(
            fontWeight: action == AccountSettingsAction.savedLocations
                ? FontWeight.w500
                : FontWeight.w600,
            color: titleColor,
          )),
      subtitle: Text(subtitle,
          style: AppTextStyles.bodyMedium.copyWith(
            color: action == AccountSettingsAction.savedLocations
                ? theme.textTheme.bodySmall?.color
                : null,
          )),
      trailing: Icon(Icons.arrow_forward_ios,
          size: 16,
          color: action == AccountSettingsAction.savedLocations
              ? theme.textTheme.bodySmall?.color
              : null),
      onTap: onTap,
    );
  }
}
