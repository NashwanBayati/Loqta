import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Extension on BuildContext to easily access theme colors
/// Usage: context.colorScheme.primary or context.appColors.lightPrimary
extension ThemeExtension on BuildContext {
  /// Returns the current color scheme
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  /// Returns app colors based on brightness
  AppColorsScheme get appColors {
    final isDark = Theme.of(this).brightness == Brightness.dark;
    return isDark ? darkAppColors : lightAppColors;
  }

  /// Light theme colors
  AppColorsScheme get lightAppColors => AppColorsScheme.light();

  /// Dark theme colors
  AppColorsScheme get darkAppColors => AppColorsScheme.dark();

  /// Get the current brightness
  Brightness get brightness => Theme.of(this).brightness;

  /// Check if dark mode is enabled
  bool get isDarkMode => brightness == Brightness.dark;
}

/// Convenient access to app-specific colors
class AppColorsScheme {
  final Color background;
  final Color scaffoldBackground;
  final Color surface;
  final Color primary;
  final Color button;
  final Color iconActive;
  final Color accent;
  final Color highlight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color textHint;
  final Color appBarBackground;
  final Color appBarText;
  final Color appBarIcon;
  final Color border;
  final Color divider;
  final Color error;
  final Color success;
  final Color warning;
  final Color info;

  const AppColorsScheme({
    required this.background,
    required this.scaffoldBackground,
    required this.surface,
    required this.primary,
    required this.button,
    required this.iconActive,
    required this.accent,
    required this.highlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.textHint,
    required this.appBarBackground,
    required this.appBarText,
    required this.appBarIcon,
    required this.border,
    required this.divider,
    required this.error,
    required this.success,
    required this.warning,
    required this.info,
  });

  /// Light theme colors
  factory AppColorsScheme.light() => const AppColorsScheme(
    background: AppColors.lightBackground,
    scaffoldBackground: AppColors.lightScaffoldBackground,
    surface: AppColors.lightSurface,
    primary: AppColors.lightPrimary,
    button: AppColors.lightButton,
    iconActive: AppColors.lightIconActive,
    accent: AppColors.lightAccent,
    highlight: AppColors.lightHighlight,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textDisabled: AppColors.lightTextDisabled,
    textHint: AppColors.lightTextHint,
    appBarBackground: AppColors.lightAppBarBackground,
    appBarText: AppColors.lightAppBarText,
    appBarIcon: AppColors.lightAppBarIcon,
    border: AppColors.lightBorder,
    divider: AppColors.lightDivider,
    error: AppColors.lightError,
    success: AppColors.lightSuccess,
    warning: AppColors.lightWarning,
    info: AppColors.lightInfo,
  );

  /// Dark theme colors
  factory AppColorsScheme.dark() => const AppColorsScheme(
    background: AppColors.darkBackground,
    scaffoldBackground: AppColors.darkScaffoldBackground,
    surface: AppColors.darkSurface,
    primary: AppColors.darkPrimary,
    button: AppColors.darkButton,
    iconActive: AppColors.darkIconActive,
    accent: AppColors.darkAccent,
    highlight: AppColors.darkAccent,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textDisabled: AppColors.darkTextDisabled,
    textHint: AppColors.darkTextHint,
    appBarBackground: AppColors.darkAppBarBackground,
    appBarText: AppColors.darkAppBarText,
    appBarIcon: AppColors.darkAppBarIcon,
    border: AppColors.darkBorder,
    divider: AppColors.darkDivider,
    error: AppColors.darkError,
    success: AppColors.darkSuccess,
    warning: AppColors.darkWarning,
    info: AppColors.darkInfo,
  );
}
