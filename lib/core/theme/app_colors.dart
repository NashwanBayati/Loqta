import 'package:flutter/material.dart';

/// Centralized color definitions for LOQTA
/// All colors are defined here and must be used via Theme.of(context)
///
/// Color System:
/// - Light Theme: Luxury / Youth (Day Mode) 06:00 → 19:59
/// - Dark Theme: Luxury Night (Night Mode) 20:00 → 05:59
///
/// DO NOT hard-code colors inside widgets.
/// Always use Theme.of(context) to access colors for proper theme switching.
class AppColors {
  AppColors._(); // Private constructor to prevent instantiation

  // ============================================================================
  // LIGHT THEME COLORS (Luxury / Youth - Day Mode)
  // ============================================================================

  // Light - Backgrounds
  static const Color lightBackground = Color(0xFFFAFAFA);
  static const Color lightScaffoldBackground = Color(0xFFFAFAFA);
  static const Color lightSurface = Color(0xFFFFFFFF);

  // Light - Primary & Actions
  static const Color lightPrimary = Color(0xFF1F2933);
  static const Color lightSecondary = Color(0xFF374151);
  static const Color lightButton = Color(0xFF1F2933);
  static const Color lightIconActive = Color(0xFF1F2933);

  // Light - Accent (Premium Highlight) - Use ONLY for prices, CTAs, badges
  static const Color lightAccent = Color(0xFFC8A24D);
  static const Color lightHighlight = Color(0xFFC8A24D);

  // Light - Text
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF6B7280);
  static const Color lightTextDisabled = Color(0xFF9CA3AF);
  static const Color lightTextHint = Color(0xFF9CA3AF);

  // Light - AppBar
  static const Color lightAppBarBackground = Color(0xFFFFFFFF);
  static const Color lightAppBarText = Color(0xFF1F2933);
  static const Color lightAppBarIcon = Color(0xFF1F2933);

  // Light - Additional
  static const Color lightBorder = Color(0xFFE5E7EB);
  static const Color lightDivider = Color(0xFFF3F4F6);
  static const Color lightError = Color(0xFFDC2626);
  static const Color lightSuccess = Color(0xFF10B981);
  static const Color lightWarning = Color(0xFFF59E0B);
  static const Color lightInfo = Color(0xFF3B82F6);

  // ============================================================================
  // DARK THEME COLORS (Luxury Night)
  // ============================================================================

  // Dark - Backgrounds
  static const Color darkBackground = Color(0xFF0B0B0B); // Pure black
  static const Color darkScaffoldBackground = Color(0xFF0B0B0B); // Pure black
  static const Color darkSurface =
      Color(0xFF1A1A1A); // Slightly lighter for cards

  // Dark - Primary & Actions (LOQTA Orange)
  static const Color darkPrimary = Color(0xFFF97316); // Orange
  static const Color darkButton = Color(0xFFF97316); // Orange
  static const Color darkIconActive = Color(0xFFF97316); // Orange

  // Dark - Accent / Error (LOQTA Orange)
  static const Color darkAccent = Color(0xFFF97316); // Orange
  static const Color darkHighlight = Color(0xFFF97316); // Orange
  static const Color darkError = Color(0xFFFF6B6B); // Bright red for errors
  static const Color darkWarning = Color(0xFFFFA500); // Orange for warnings

  // Dark - Text (White)
  static const Color darkTextPrimary = Color(0xFFFFFFFF); // White
  static const Color darkTextSecondary = Color(0xFFFFFFFF); // White
  static const Color darkTextDisabled = Color(0xFF0B0B0B); // Pure black
  static const Color darkTextHint = Color(0xFF0B0B0B); // Pure black

  // Dark - AppBar (Orange titles)
  static const Color darkAppBarBackground = Color(0xFF0B0B0B); // Pure black
  static const Color darkAppBarText = Color(0xFFF97316); // Orange for titles
  static const Color darkAppBarIcon = Color(0xFFF97316); // Orange for icons

  // Dark - Additional
  static const Color darkBorder = Color(0xFF2C2C2C); // Subtle border
  static const Color darkDivider = Color(0xFF1F1F1F); // Subtle divider
  static const Color darkSuccess = Color(0xFF10B981); // Green for success
  static const Color darkInfo = Color(0xFFF97316); // Orange for info

  // Dark - Gold glint effects
  static const List<Shadow> darkGoldTextGlow = [
    Shadow(
      color: Color(0x66F97316),
      blurRadius: 8,
      offset: Offset(0, 0),
    ),
    Shadow(
      color: Color(0x33FFBA74),
      blurRadius: 14,
      offset: Offset(0, 0),
    ),
  ];

  static const List<BoxShadow> darkGoldBoxGlow = [
    BoxShadow(
      color: Color(0x55F97316),
      blurRadius: 14,
      spreadRadius: 0,
      offset: Offset(0, 3),
    ),
    BoxShadow(
      color: Color(0x22FFBA74),
      blurRadius: 20,
      spreadRadius: -2,
      offset: Offset(0, 0),
    ),
  ];

  // ============================================================================
  // UTILITY COLORS (used in both themes)
  // ============================================================================

  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color transparent = Color(0x00000000);

  // Shadows
  static const Color lightShadow = Color(0x0A000000);
  static const Color darkShadow = Color(0x1A000000);

  // ============================================================================
  // LEGACY COLOR ALIASES (for backward compatibility)
  // These point to light theme colors by default.
  // NOTE: Prefer using Theme.of(context) in widgets for proper theme switching
  // ============================================================================

  static const Color primary = lightPrimary;
  static const Color secondary = lightSecondary;
  static const Color accent = lightAccent;
  static const Color warning = lightWarning;
  static const Color success = lightSuccess;
  static const Color error = lightError;
  static const Color border = lightBorder;
  static const Color background = lightBackground;
  static const Color textPrimary = lightTextPrimary;
  static const Color textSecondary = lightTextSecondary;
  static const Color textHint = lightTextHint;
  static const Color shadow = lightShadow;
}
