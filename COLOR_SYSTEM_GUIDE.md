# Color System Guide - LOQTA

## Overview

The LOQTA application implements a centralized color system with support for both Light and Dark themes. All colors are defined in one place and must be used via Flutter's `Theme.of(context)` to ensure consistency and easy theme switching.

## Architecture

### Files

- **`app_colors.dart`**: Centralized color definitions for both light and dark themes
- **`app_theme.dart`**: Theme configuration with ColorScheme and component theming
- **`theme_extensions.dart`**: Helper extensions for easy color access in widgets
- **`theme_provider.dart`**: Provider for managing theme switching (manual and automatic)

## Color Values

### Light Theme (Day Mode: 06:00 - 19:59)

| Purpose | Color | Hex Code |
|---------|-------|----------|
| Background | #EFE6D8 | `AppColors.lightBackground` |
| Scaffold | #EFE6D8 | `AppColors.lightScaffoldBackground` |
| Surface/Card | #AFC6D8 | `AppColors.lightSurface` |
| Primary | #6B7D78 | `AppColors.lightPrimary` |
| Accent | #C9A23A | `AppColors.lightAccent` |
| Primary Text | #2E2E2E | `AppColors.lightTextPrimary` |
| Secondary Text | #5A5A5A | `AppColors.lightTextSecondary` |
| Disabled Text | #9E9E9E | `AppColors.lightTextDisabled` |
| AppBar Background | #6B7D78 | `AppColors.lightAppBarBackground` |
| AppBar Text/Icons | #FFFFFF | `AppColors.lightAppBarText/Icon` |

### Dark Theme (Night Mode: 20:00 - 05:59)

| Purpose | Color | Hex Code |
|---------|-------|----------|
| Background | #2E2E2E | `AppColors.darkBackground` |
| Scaffold | #2E2E2E | `AppColors.darkScaffoldBackground` |
| Surface/Card | #3A3A3A | `AppColors.darkSurface` |
| Primary | #6FBF8E | `AppColors.darkPrimary` |
| Accent/Error | #F07167 | `AppColors.darkAccent` |
| Primary Text | #E6E8D9 | `AppColors.darkTextPrimary` |
| Secondary Text | #BDBDBD | `AppColors.darkTextSecondary` |
| Disabled Text | #757575 | `AppColors.darkTextDisabled` |
| AppBar Background | #2E2E2E | `AppColors.darkAppBarBackground` |
| AppBar Text/Icons | #FFFFFF | `AppColors.darkAppBarText/Icon` |

## Usage Patterns

### ✅ Correct: Use Theme.of(context)

```dart
class MyWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Text(
        'Hello',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
```

### ✅ Correct: Use ColorScheme

```dart
class MyButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () {},
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
      ),
      child: Text('Click me'),
    );
  }
}
```

### ✅ Correct: Use Extension Helper

```dart
class MyCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      color: context.appColors.surface,
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Content',
          style: TextStyle(color: context.appColors.textPrimary),
        ),
      ),
    );
  }
}
```

### ❌ Incorrect: Hard-coded Colors

```dart
// DON'T DO THIS!
Container(
  color: Color(0xFFEFE6D8), // Hard-coded color
  child: Text('Hello'),
)
```

## Theme Switching

### Automatic Switching (Default)

The app automatically switches between light and dark themes based on time:
- **Light Theme**: 06:00 to 19:59
- **Dark Theme**: 20:00 to 05:59

### Manual Switching

Access the ThemeProvider to manually switch themes:

```dart
Consumer<ThemeProvider>(
  builder: (context, themeProvider, child) {
    return PopupMenuButton(
      itemBuilder: (context) => [
        PopupMenuItem(
          child: Text('Light'),
          onTap: () => themeProvider.setCustomThemeMode(CustomThemeMode.light),
        ),
        PopupMenuItem(
          child: Text('Dark'),
          onTap: () => themeProvider.setCustomThemeMode(CustomThemeMode.dark),
        ),
        PopupMenuItem(
          child: Text('Auto'),
          onTap: () => themeProvider.setCustomThemeMode(CustomThemeMode.auto),
        ),
      ],
    );
  },
)
```

### Theme Persistence

The selected theme mode is automatically saved to local storage using SharedPreferences and restored on app restart.

## Text Styles

All text styles are defined in `Theme.of(context).textTheme`:

```dart
// Headings
displayLarge, displayMedium, displaySmall
headlineLarge, headlineMedium, headlineSmall
titleLarge, titleMedium, titleSmall

// Body text
bodyLarge, bodyMedium, bodySmall

// Labels
labelLarge, labelMedium, labelSmall
```

Example usage:

```dart
Text(
  'Main Heading',
  style: Theme.of(context).textTheme.headlineLarge,
)
```

## Component Theming

All Material components are pre-configured with the app colors:

- **Button** (ElevatedButton, OutlinedButton, TextButton)
- **TextField** (InputDecoration)
- **Card**
- **AppBar**
- **BottomNavigationBar**
- **Chip**
- **Dialog**
- **FloatingActionButton**

No additional styling needed - just use the standard Flutter widgets!

## Best Practices

1. **Never hard-code colors** - Always use Theme.of(context)
2. **Use ColorScheme** for semantic colors (primary, error, etc.)
3. **Use TextTheme** for all text styling
4. **Use pre-configured components** - TextField, Button, Card, etc.
5. **Test both themes** when adding new features
6. **Keep color values in app_colors.dart only**

## Adding New Colors

To add a new color:

1. Add it to both Light and Dark sections in `app_colors.dart`
2. Use consistent naming: `lightNewColor` / `darkNewColor`
3. Update `AppColorsScheme` in `theme_extensions.dart` if needed
4. Reference it via `Theme.of(context).colorScheme.` or the extension helper

## Testing Themes

To test both light and dark themes:

```bash
# Run on specific device with dark mode
flutter run --dark-mode

# Or toggle manually using the ThemeProvider in the app
```

## Troubleshooting

### Colors not updating when theme changes?
- Make sure you're using `Theme.of(context)`, not static color imports
- Triggers rebuild when theme provider notifies listeners

### Need custom colors not in the standard palette?
- Use `AppColors.lightCustom` / `AppColors.darkCustom` following the naming convention
- This ties the color to a specific theme directly in the definition

---

**Last Updated**: 2026-03-01
**System**: LOQTA v1.0
