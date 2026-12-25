import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider extends ChangeNotifier {
  static const String _languageKey = 'language_code';
  static const String _countryKey = 'country_code';

  Locale _locale = const Locale('ar', 'IQ');

  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  bool get isIraq => _locale.countryCode == 'IQ';

  LanguageProvider() {
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final languageCode = prefs.getString(_languageKey) ?? 'ar';
    _locale = _normalize(languageCode);
    notifyListeners();
  }

  static Locale _normalize(String code) =>
      code == 'en' ? const Locale('en') : const Locale('ar', 'IQ');

  Future<void> setLanguage(Locale locale) async {
    _locale = _normalize(locale.languageCode);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, _locale.languageCode);
    await prefs.setString(_countryKey, _locale.countryCode ?? '');
  }

  Future<void> toggleLanguage() async {
    if (_locale.languageCode == 'ar') {
      await setLanguage(const Locale('en'));
    } else {
      await setLanguage(const Locale('ar', 'IQ'));
    }
  }

  String get languageName {
    switch (_locale.languageCode) {
      case 'ar':
        if (_locale.countryCode == 'IQ') {
          return '🇮🇶 العربية - العراق';
        }
        return '🌍 العربية';
      case 'en':
      default:
        return '🇬🇧 English';
    }
  }

  String get languageFlag {
    switch (_locale.languageCode) {
      case 'ar':
        return _locale.countryCode == 'IQ' ? '🇮🇶' : '🌍';
      case 'en':
      default:
        return '🇬🇧';
    }
  }

  String get languageCode => _locale.languageCode;
  String get countryCode => _locale.countryCode ?? '';
}
