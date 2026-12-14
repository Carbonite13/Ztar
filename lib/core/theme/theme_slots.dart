import 'dart:convert';
import 'package:flutter/services.dart';

/// Parsed visual preset for flashcards defined under `flashcard_presets` in JSON.
class FlashcardPresetConfig {
  final String? defaultTitle;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final double borderRadius;
  final Color titleColor;
  final Color textColor;
  final Color closeIconColor;
  final Duration duration;

  const FlashcardPresetConfig({
    this.defaultTitle,
    required this.backgroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.borderRadius,
    required this.titleColor,
    required this.textColor,
    required this.closeIconColor,
    required this.duration,
  });
}

/// Semantic color, typography, and background asset slots loaded from external JSON.
class ThemeSlots {
  final Color canvasBase;
  final Color surfacePrimary;
  final Color surfaceElevated;
  final Color borderHairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color ctaFill;
  final Color ctaText;
  final Color pillFill;
  final Color pillActiveFill;
  final Color pillActiveText;
  final Color canvasStroke;
  final Color indicatorPositive;
  final Color indicatorNegative;
  final String fontFamily;

  // Entry auth screen animated SVG controls
  final String authBackgroundSvgPath;
  final double authBackgroundOpacity;

  // External dashboard background SVG & gradient controls
  final String backgroundSvgPath;
  final double backgroundSvgOpacity;
  final Color backgroundSvgTint;
  final Color backgroundGradientBottom;
  final double backgroundGradientFadeEnd;

  // Named flashcard style presets (e.g. error, success, warning, info)
  final Map<String, FlashcardPresetConfig> flashcardPresets;

  const ThemeSlots({
    required this.canvasBase,
    required this.surfacePrimary,
    required this.surfaceElevated,
    required this.borderHairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.ctaFill,
    required this.ctaText,
    required this.pillFill,
    required this.pillActiveFill,
    required this.pillActiveText,
    required this.canvasStroke,
    required this.indicatorPositive,
    required this.indicatorNegative,
    required this.fontFamily,
    required this.authBackgroundSvgPath,
    required this.authBackgroundOpacity,
    required this.backgroundSvgPath,
    required this.backgroundSvgOpacity,
    required this.backgroundSvgTint,
    required this.backgroundGradientBottom,
    required this.backgroundGradientFadeEnd,
    this.flashcardPresets = const <String, FlashcardPresetConfig>{},
  });

  /// Resolves a named flashcard preset from JSON, falling back to safe
  /// monotonic defaults derived from active theme slots if missing.
  FlashcardPresetConfig resolveFlashcardPreset(String key) {
    final normalized = key.trim().toLowerCase();
    final configured = flashcardPresets[normalized];
    if (configured != null) return configured;

    return FlashcardPresetConfig(
      defaultTitle: normalized.isEmpty ? null : normalized.toUpperCase(),
      backgroundColor: surfaceElevated,
      borderColor: normalized == 'error' ? textPrimary : textSecondary,
      borderWidth: normalized == 'error' ? 1.6 : 1.2,
      borderRadius: 14.0,
      titleColor: textPrimary,
      textColor: textSecondary,
      closeIconColor: textSecondary,
      duration: const Duration(seconds: 4),
    );
  }

  /// Parses `#RRGGBB` (defaults to opaque FF alpha) or `#AARRGGBB` hex strings.
  static Color _parseHex(String hex) {
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      return Color(int.parse('FF$clean', radix: 16));
    }
    if (clean.length == 8) {
      return Color(int.parse(clean, radix: 16));
    }
    return const Color(0xFF000000);
  }

  static Map<String, FlashcardPresetConfig> _parseFlashcardPresets(
    Map<String, dynamic> rawPresets, {
    required Color fallbackBg,
    required Color fallbackBorder,
    required Color fallbackTitle,
    required Color fallbackText,
    required Color fallbackClose,
  }) {
    final result = <String, FlashcardPresetConfig>{};

    for (final entry in rawPresets.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;

      final key = entry.key.trim().toLowerCase();
      final durationMs =
          int.tryParse(value['duration_ms']?.toString() ?? '') ?? 4000;

      result[key] = FlashcardPresetConfig(
        defaultTitle: value['default_title']?.toString(),
        backgroundColor: value['background_color'] != null
            ? _parseHex(value['background_color'].toString())
            : fallbackBg,
        borderColor: value['border_color'] != null
            ? _parseHex(value['border_color'].toString())
            : fallbackBorder,
        borderWidth:
            double.tryParse(value['border_width']?.toString() ?? '') ?? 1.2,
        borderRadius:
            double.tryParse(value['border_radius']?.toString() ?? '') ?? 14.0,
        titleColor: value['title_color'] != null
            ? _parseHex(value['title_color'].toString())
            : fallbackTitle,
        textColor: value['text_color'] != null
            ? _parseHex(value['text_color'].toString())
            : fallbackText,
        closeIconColor: value['close_icon_color'] != null
            ? _parseHex(value['close_icon_color'].toString())
            : fallbackClose,
        duration: Duration(milliseconds: durationMs),
      );
    }

    return result;
  }

  /// Loads and parses the active theme asset before app bootstrap.
  static Future<ThemeSlots> loadFromAsset(String assetPath) async {
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final s = map['slots'] as Map<String, dynamic>;
    final typo =
        (map['typography'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final authBg = (map['auth_background'] as Map<String, dynamic>?) ??
        <String, dynamic>{};
    final bg =
        (map['background'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final rawPresets = (map['flashcard_presets'] as Map<String, dynamic>?) ??
        <String, dynamic>{};

    final resolvedFont =
        (typo['font_family'] ?? s['font_family'])?.toString() ?? 'sans-serif';

    final surfaceElevated = _parseHex(s['surface_elevated'].toString());
    final textPrimary = _parseHex(s['text_primary'].toString());
    final textSecondary = _parseHex(s['text_secondary'].toString());

    return ThemeSlots(
      canvasBase: _parseHex(s['canvas_base'].toString()),
      surfacePrimary: _parseHex(s['surface_primary'].toString()),
      surfaceElevated: surfaceElevated,
      borderHairline: _parseHex(s['border_hairline'].toString()),
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      textMuted: _parseHex(s['text_muted'].toString()),
      ctaFill: _parseHex(s['cta_fill'].toString()),
      ctaText: _parseHex(s['cta_text'].toString()),
      pillFill: _parseHex(s['pill_fill'].toString()),
      pillActiveFill: _parseHex(s['pill_active_fill'].toString()),
      pillActiveText: _parseHex(s['pill_active_text'].toString()),
      canvasStroke: _parseHex(s['canvas_stroke'].toString()),
      indicatorPositive: _parseHex(s['indicator_positive'].toString()),
      indicatorNegative: _parseHex(s['indicator_negative'].toString()),
      fontFamily: resolvedFont,
      authBackgroundSvgPath: authBg['svg_asset_path']?.toString() ?? '',
      authBackgroundOpacity:
          double.tryParse(authBg['svg_opacity']?.toString() ?? '') ?? 0.9,
      backgroundSvgPath: bg['svg_asset_path']?.toString() ??
          'assets/common/dashboard_grid.svg',
      backgroundSvgOpacity:
          double.tryParse(bg['svg_opacity']?.toString() ?? '') ?? 0.85,
      backgroundSvgTint: _parseHex(bg['svg_tint']?.toString() ?? '#FFFFFF'),
      backgroundGradientBottom:
          _parseHex(bg['gradient_bottom_color']?.toString() ?? '#FF000000'),
      backgroundGradientFadeEnd:
          double.tryParse(bg['gradient_fade_end']?.toString() ?? '') ?? 0.5,
      flashcardPresets: _parseFlashcardPresets(
        rawPresets,
        fallbackBg: surfaceElevated,
        fallbackBorder: textSecondary,
        fallbackTitle: textPrimary,
        fallbackText: textSecondary,
        fallbackClose: textSecondary,
      ),
    );
  }
}
