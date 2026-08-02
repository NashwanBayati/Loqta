import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class ThemeSwitcher extends StatefulWidget {
  const ThemeSwitcher({Key? key}) : super(key: key);

  @override
  State<ThemeSwitcher> createState() => _ThemeSwitcherState();
}

class _ThemeSwitcherState extends State<ThemeSwitcher>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final currentCustomThemeMode = themeProvider.customThemeMode;
    return _buildThemeButton(currentCustomThemeMode, themeProvider);
  }

  void _cycleTheme(ThemeProvider themeProvider) {
    _animationController.forward().then((_) {
      _animationController.reverse();
    });
    themeProvider.toggleTheme();
  }

  Widget _buildThemeButton(
    CustomThemeMode currentCustomThemeMode,
    ThemeProvider themeProvider,
  ) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: GestureDetector(
            onTap: () => _cycleTheme(themeProvider),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primary, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _getThemeIcon(currentCustomThemeMode),
                    size: 16,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _getThemeModeName(currentCustomThemeMode),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _getThemeIcon(CustomThemeMode mode) {
    switch (mode) {
      case CustomThemeMode.light:
        return Icons.light_mode;
      case CustomThemeMode.dark:
        return Icons.dark_mode;
      case CustomThemeMode.auto:
        return Icons.schedule;
      case CustomThemeMode.system:
        return Icons.settings_system_daydream;
    }
  }

  String _getThemeModeName(CustomThemeMode mode) {
    switch (mode) {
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
