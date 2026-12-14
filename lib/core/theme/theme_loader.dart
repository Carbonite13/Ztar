import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Converts loaded [ThemeSlots] into a flat, outline-free Material [ThemeData].
class ThemeLoader {
  ThemeLoader._();

  static ThemeData buildThemeData(ThemeSlots slots) {
    final restingBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: slots.textSecondary, width: 1.2),
    );

    final focusedBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: slots.textPrimary, width: 1.8),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: slots.canvasBase,
      canvasColor: slots.canvasBase,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      focusColor: Colors.transparent,
      hoverColor: Colors.transparent,
      dividerColor: slots.borderHairline,
      fontFamily: slots.fontFamily,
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
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: slots.textPrimary,
        selectionColor: slots.pillActiveFill.withAlpha(64),
        selectionHandleColor: slots.textPrimary,
      ),
      // High-contrast monotonic inputs: transparent interior, sharp border, legible placeholder
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        hintStyle: TextStyle(
          color: slots.textSecondary,
          fontSize: 14,
          letterSpacing: 0.4,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: restingBorder,
        enabledBorder: restingBorder,
        focusedBorder: focusedBorder,
        disabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: slots.borderHairline, width: 1.0),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: slots.surfacePrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }
}
