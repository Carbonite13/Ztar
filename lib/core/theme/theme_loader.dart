import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Builds Flutter [ThemeData] from externalized [ThemeSlots] with strict
/// monochrome styling, border-only inputs, and zero platform splash/ripples.
class ThemeLoader {
  ThemeLoader._();

  static ThemeData buildThemeData(ThemeSlots slots) {
    final sansFallback = slots.sansFontFamilyFallback;

    final baseTextTheme = TextTheme(
      displayLarge: TextStyle(
        color: slots.textPrimary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      titleLarge: TextStyle(
        color: slots.textPrimary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      titleMedium: TextStyle(
        color: slots.textPrimary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      bodyLarge: TextStyle(
        color: slots.textPrimary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      bodyMedium: TextStyle(
        color: slots.textPrimary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      bodySmall: TextStyle(
        color: slots.textSecondary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      labelLarge: TextStyle(
        color: slots.textPrimary,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
      labelSmall: TextStyle(
        color: slots.textMuted,
        fontFamily: slots.fontFamily,
        fontFamilyFallback: sansFallback,
      ),
    );

    final inputRadius = BorderRadius.circular(14.0);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: slots.fontFamily,
      fontFamilyFallback: sansFallback,
      scaffoldBackgroundColor: slots.canvasBase,
      canvasColor: slots.surfacePrimary,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      splashColor: Colors.transparent,
      textTheme: baseTextTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: slots.textPrimary,
        selectionColor: slots.textPrimary.withAlpha(45),
        selectionHandleColor: slots.textPrimary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(
          color: slots.textMuted,
          fontFamily: slots.fontFamily,
          fontFamilyFallback: sansFallback,
          fontSize: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: slots.textSecondary, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: slots.textSecondary, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: slots.textPrimary, width: 1.8),
        ),
      ),
    );
  }
}
