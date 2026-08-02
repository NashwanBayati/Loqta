import 'package:flutter/material.dart';
import 'loqta_colors.dart';

ThemeData loqtaLightTheme = ThemeData(
  brightness: Brightness.light,
  scaffoldBackgroundColor: LoqtaColors.lightBackground,
  cardColor: LoqtaColors.lightCard,
  primaryColor: LoqtaColors.orange,
  colorScheme: ColorScheme.light(
    primary: LoqtaColors.orange,
    secondary: LoqtaColors.blue,
    background: LoqtaColors.lightBackground,
    surface: LoqtaColors.lightCard,
    onPrimary: LoqtaColors.lightText,
    onSecondary: LoqtaColors.lightText,
    onBackground: LoqtaColors.lightText,
    onSurface: LoqtaColors.lightText,
  ),
  textTheme: const TextTheme(
    bodyLarge: TextStyle(color: LoqtaColors.lightText),
    bodyMedium: TextStyle(color: LoqtaColors.lightText),
    bodySmall: TextStyle(color: LoqtaColors.lightText),
  ),
  iconTheme: const IconThemeData(color: LoqtaColors.blue),
);

ThemeData loqtaDarkTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: LoqtaColors.darkBackground,
  cardColor: LoqtaColors.darkCard,
  primaryColor: LoqtaColors.orange,
  colorScheme: ColorScheme.dark(
    primary: LoqtaColors.orange,
    secondary: LoqtaColors.blue,
    background: LoqtaColors.darkBackground,
    surface: LoqtaColors.darkCard,
    onPrimary: LoqtaColors.darkText,
    onSecondary: LoqtaColors.darkText,
    onBackground: LoqtaColors.darkText,
    onSurface: LoqtaColors.darkText,
  ),
  textTheme: const TextTheme(
    bodyLarge: TextStyle(color: LoqtaColors.darkText),
    bodyMedium: TextStyle(color: LoqtaColors.darkText),
    bodySmall: TextStyle(color: LoqtaColors.darkText),
  ),
  iconTheme: const IconThemeData(color: LoqtaColors.blue),
);
