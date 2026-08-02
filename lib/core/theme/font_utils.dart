import 'package:flutter/material.dart';

class FontUtils {
  // Font families - Using system fonts as fallbacks
  static const String cairoFont = 'Cairo'; // Für alle Sprachen

  /// Get the appropriate font family based on the current locale
  static String getFontFamily(BuildContext context) {
    return cairoFont;
  }

  /// Get font family for a specific locale
  static String getFontFamilyForLocale(Locale locale) {
    return cairoFont;
  }

  /// Check if current locale is Arabic
  static bool isArabic(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return locale.languageCode == 'ar';
  }

  /// Check if current locale is English
  static bool isEnglish(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return locale.languageCode == 'en';
  }
}
