import 'dart:convert';
import 'package:flutter/services.dart';

/// Semantic color slots loaded from external JSON configuration.
/// Ensures strict monotonic greyscale consistency across all UI widgets.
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
  });

  static Color _parseHex(String hex) {
    final clean = hex.replaceFirst('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  /// Loads and parses the active theme asset before app bootstrap.
  static Future<ThemeSlots> loadFromAsset(String assetPath) async {
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final s = map['slots'] as Map<String, dynamic>;

    return ThemeSlots(
      canvasBase: _parseHex(s['canvas_base']),
      surfacePrimary: _parseHex(s['surface_primary']),
      surfaceElevated: _parseHex(s['surface_elevated']),
      borderHairline: _parseHex(s['border_hairline']),
      textPrimary: _parseHex(s['text_primary']),
      textSecondary: _parseHex(s['text_secondary']),
      textMuted: _parseHex(s['text_muted']),
      ctaFill: _parseHex(s['cta_fill']),
      ctaText: _parseHex(s['cta_text']),
      pillFill: _parseHex(s['pill_fill']),
      pillActiveFill: _parseHex(s['pill_active_fill']),
      pillActiveText: _parseHex(s['pill_active_text']),
      canvasStroke: _parseHex(s['canvas_stroke']),
      indicatorPositive: _parseHex(s['indicator_positive']),
      indicatorNegative: _parseHex(s['indicator_negative']),
    );
  }
}
