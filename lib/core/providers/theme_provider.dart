import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CustomThemeMode { system, light, dark, auto }

class ThemeProvider extends ChangeNotifier {
  static const String _themeKey = 'theme_mode';

  CustomThemeMode _customThemeMode = CustomThemeMode.system;
  ThemeMode _themeMode = ThemeMode.system;
  bool _isDarkMode = false;

  CustomThemeMode get customThemeMode => _customThemeMode;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _isDarkMode;

  ThemeProvider() {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt(_themeKey) ?? 0;
    _customThemeMode = CustomThemeMode.values[themeIndex];
    _updateThemeMode();
    notifyListeners();
  }

  Future<void> setCustomThemeMode(CustomThemeMode mode) async {
    _customThemeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeKey, mode.index);
    _updateThemeMode();
    notifyListeners();
  }

  void _updateThemeMode() {
    if (_customThemeMode == CustomThemeMode.auto) {
      final now = DateTime.now();
      final hour = now.hour;
      if (hour >= 6 && hour < 20) {
        _themeMode = ThemeMode.light;
        _isDarkMode = false;
      } else {
        _themeMode = ThemeMode.dark;
        _isDarkMode = true;
      }
    } else if (_customThemeMode == CustomThemeMode.light) {
      _themeMode = ThemeMode.light;
      _isDarkMode = false;
    } else if (_customThemeMode == CustomThemeMode.dark) {
      _themeMode = ThemeMode.dark;
      _isDarkMode = true;
    } else {
      _themeMode = ThemeMode.system;
      // System mode: let Flutter decide
      _isDarkMode = false;
    }
  }

  Future<void> toggleTheme() async {
    // Cycle: Light -> Dark -> Auto -> System -> Light
    switch (_customThemeMode) {
      case CustomThemeMode.light:
        await setCustomThemeMode(CustomThemeMode.dark);
        break;
      case CustomThemeMode.dark:
        await setCustomThemeMode(CustomThemeMode.auto);
        break;
      case CustomThemeMode.auto:
        await setCustomThemeMode(CustomThemeMode.system);
        break;
      case CustomThemeMode.system:
        await setCustomThemeMode(CustomThemeMode.light);
        break;
    }
  }

  String get themeModeName {
    switch (_customThemeMode) {
      case CustomThemeMode.light:
        return 'Light';
      case CustomThemeMode.dark:
        return 'Dark';
      case CustomThemeMode.auto:
        return 'Auto';
      case CustomThemeMode.system:
        return 'System';
    }
  }
}
