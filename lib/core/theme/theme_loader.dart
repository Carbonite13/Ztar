import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Converts loaded [ThemeSlots] into a flat, outline-free Material [ThemeData].
class ThemeLoader {
  ThemeLoader._();

  static ThemeData buildThemeData(ThemeSlots slots) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: slots.canvasBase,
      canvasColor: slots.canvasBase,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      focusColor: Colors.transparent,
      hoverColor: Colors.transparent,
      dividerColor: slots.borderHairline,
      colorScheme: ColorScheme.dark(
        surface: slots.surfacePrimary,
        primary: slots.ctaFill,
        onPrimary: slots.ctaText,
        onSurface: slots.textPrimary,
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: slots.textPrimary, fontSize: 15),
        bodyMedium: TextStyle(color: slots.textPrimary, fontSize: 14),
        bodySmall: TextStyle(color: slots.textSecondary, fontSize: 12),
      ),
    );
  }
}
