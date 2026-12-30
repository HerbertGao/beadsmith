import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

/// Pegboard workshop design tokens + light/dark [ThemeData] for the app.
///
/// Tokens are the source of truth (not a seed). Screens read roles off
/// `Theme.of(context).colorScheme` — accent→primary, secondary→secondary,
/// ground→surface, ink→onSurface, line→outline.
class BeadTokens {
  const BeadTokens._();

  // Shared brand accents (identical in light + dark).
  static const Color accent = Color(0xFF6C4BF4);
  static const Color secondary = Color(0xFF12A594);

  // Light neutrals.
  static const Color lightInk = Color(0xFF1C1830); // text/data on ground
  static const Color lightGround = Color(0xFFF4F3F7); // page background
  static const Color lightSurface = Color(0xFFFFFFFF); // cards, raised over ground
  static const Color lightLine = Color(0xFFE6E3EF); // borders/dividers

  // Light selection surfaces (segmented off-state, chips unselected).
  static const Color lightPrimaryContainer = Color(0xFFE8E2FF);
  static const Color lightOnPrimaryContainer = Color(0xFF2D1F66);
  static const Color lightSurfaceVariant = Color(0xFFE6E3EF);
  static const Color lightOnSurfaceVariant = Color(0xFF5C5670);
  static const Color lightSegmentTrack = Color(0xFFE6E3EF);

  // Dark neutrals (flipped; ink-on-ground ≥ 4.5:1).
  static const Color darkGround = Color(0xFF141019); // page background
  static const Color darkSurface = Color(0xFF1E1830); // cards, slightly raised
  static const Color darkInk = Color(0xFFECEAF2); // text/data on ground
  static const Color darkLine = Color(0xFF2A2436); // low-contrast borders

  // Dark selection — clearly brighter than [darkGround]/[darkSurface] so
  // segmented controls and chips read selected vs unselected at a glance.
  static const Color darkPrimaryContainer = Color(0xFF3D2F6E);
  static const Color darkOnPrimaryContainer = Color(0xFFE8E4FF);
  static const Color darkSurfaceVariant = Color(0xFF2A2438);
  static const Color darkOnSurfaceVariant = Color(0xFFB8B3C8);
  static const Color darkSegmentTrack = Color(0xFF252033);
  static const Color darkSegmentThumb = Color(0xFF4A3D78);
}

/// Monospace style for bead codes/counts. Platform monospace fallback chain —
/// no bundled font asset. Leaves color null so it inherits from context.
const TextStyle monoTextStyle = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: <String>['Menlo', 'Courier New', 'monospace'],
  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
);

// Bead-like rounded controls: one radius drives cards/inputs/buttons.
const double _beadRadius = 18.0;
final BorderRadius _beadBorderRadius = BorderRadius.circular(_beadRadius);
final RoundedRectangleBorder _beadShape =
    RoundedRectangleBorder(borderRadius: _beadBorderRadius);

ButtonStyle _segmentedButtonStyle(ColorScheme scheme) {
  return SegmentedButton.styleFrom(shape: _beadShape).merge(ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return scheme.primaryContainer;
      }
      if (states.contains(WidgetState.disabled)) {
        return scheme.surfaceContainerHighest.withValues(alpha: 0.5);
      }
      return scheme.surfaceContainerHigh;
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return scheme.onPrimaryContainer;
      }
      return scheme.onSurface;
    }),
    side: WidgetStateProperty.resolveWith((states) {
      final color = states.contains(WidgetState.selected)
          ? scheme.primary.withValues(alpha: 0.45)
          : scheme.outline;
      return BorderSide(color: color);
    }),
  ));
}

ThemeData _buildTheme(ColorScheme scheme) {
  final OutlineInputBorder inputBorder = OutlineInputBorder(
    borderRadius: _beadBorderRadius,
    borderSide: BorderSide(color: scheme.outline),
  );
  final isDark = scheme.brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    typography: Typography.material2021(platform: defaultTargetPlatform),
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      shape: _beadShape,
      color: scheme.surfaceContainerHighest,
    ),
    appBarTheme: AppBarTheme(
      scrolledUnderElevation: isDark ? 0 : 2,
      surfaceTintColor: Colors.transparent,
    ),
    listTileTheme: ListTileThemeData(
      selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.55),
      selectedColor: scheme.onPrimaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    chipTheme: ChipThemeData(
      shape: _beadShape,
      side: BorderSide(color: scheme.outline.withValues(alpha: 0.8)),
      backgroundColor:
          isDark ? scheme.surfaceContainerHigh : scheme.surfaceContainerHighest,
      selectedColor: scheme.primaryContainer,
      checkmarkColor: scheme.onPrimaryContainer,
      labelStyle: TextStyle(color: scheme.onSurface),
      secondaryLabelStyle: TextStyle(color: scheme.onPrimaryContainer),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: _beadBorderRadius,
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: _beadShape),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(shape: _beadShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: _beadShape),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: _segmentedButtonStyle(scheme),
    ),
  );
}

/// Light theme — pegboard tokens over a Material 3 scheme.
final ThemeData lightTheme = _buildTheme(
  ColorScheme.fromSeed(seedColor: BeadTokens.accent).copyWith(
    primary: BeadTokens.accent,
    onPrimary: Colors.white,
    secondary: BeadTokens.secondary,
    onSecondary: Colors.white,
    surface: BeadTokens.lightGround,
    onSurface: BeadTokens.lightInk,
    surfaceContainerHighest: BeadTokens.lightSurface,
    surfaceContainerHigh: BeadTokens.lightSurfaceVariant,
    primaryContainer: BeadTokens.lightPrimaryContainer,
    onPrimaryContainer: BeadTokens.lightOnPrimaryContainer,
    onSurfaceVariant: BeadTokens.lightOnSurfaceVariant,
    outline: BeadTokens.lightLine,
  ),
);

/// Dark theme — brand accents kept, neutrals flipped.
final ThemeData darkTheme = _buildTheme(
  ColorScheme.fromSeed(
    seedColor: BeadTokens.accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: BeadTokens.accent,
    onPrimary: Colors.white,
    secondary: BeadTokens.secondary,
    onSecondary: Colors.white,
    surface: BeadTokens.darkGround,
    onSurface: BeadTokens.darkInk,
    surfaceContainerHighest: BeadTokens.darkSurface,
    surfaceContainerHigh: BeadTokens.darkSurfaceVariant,
    primaryContainer: BeadTokens.darkPrimaryContainer,
    onPrimaryContainer: BeadTokens.darkOnPrimaryContainer,
    onSurfaceVariant: BeadTokens.darkOnSurfaceVariant,
    outline: BeadTokens.darkLine,
  ),
);