import 'dart:convert';
import 'package:flutter/services.dart';

/// Parsed visual configuration for the expense/ledger entry modal.
class ExpenseModalConfig {
  final String titleText;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final double borderRadius;
  final Color handleColor;
  final Color titleColor;
  final Color backdropColor;
  final double backdropBlurSigma;
  final Color inputBorderColor;
  final Color inputFocusedBorderColor;
  final double inputBorderRadius;

  const ExpenseModalConfig({
    required this.titleText,
    required this.backgroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.borderRadius,
    required this.handleColor,
    required this.titleColor,
    required this.backdropColor,
    required this.backdropBlurSigma,
    required this.inputBorderColor,
    required this.inputFocusedBorderColor,
    required this.inputBorderRadius,
  });
}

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

  // Entry auth screen animated SVG controls
  final String authBackgroundSvgPath;
  final double authBackgroundOpacity;

  // External dashboard background SVG & gradient controls
  final String backgroundSvgPath;
  final double backgroundSvgOpacity;
  final Color backgroundSvgTint;
  final Color backgroundGradientBottom;
  final double backgroundGradientFadeEnd;

  // Expense/ledger entry modal styling
  final ExpenseModalConfig expenseModal;

  // Named flashcard style presets (e.g. error, success, warning, info)
  final Map<String, FlashcardPresetConfig> flashcardPresets;

  // font settings
  final String fontFamily;
  final String fallbackSansFontFamily;
  final String monoFontFamily;
  final String fallbackMonoFontFamily;

  List<String> get sansFontFamilyFallback => <String>[
        if (fontFamily.trim().isNotEmpty) fontFamily.trim(),
        if (fallbackSansFontFamily.trim().isNotEmpty)
          fallbackSansFontFamily.trim()
        else
          'sans-serif',
      ];

  List<String> get monoFontFamilyFallback => <String>[
        if (monoFontFamily.trim().isNotEmpty) monoFontFamily.trim(),
        if (fallbackMonoFontFamily.trim().isNotEmpty)
          fallbackMonoFontFamily.trim()
        else
          'monospace',
      ];

  /// Synchronous default matching `assets/theme/dark_monochrome.json` so
  /// `runApp()` renders frame 1 without waiting on an HTTP asset fetch.
  factory ThemeSlots.defaultDarkMonochrome() {
    const canvasBase = Color(0xFF0A0A0A);
    const surfacePrimary = Color(0xFF121212);
    const surfaceElevated = Color(0xFF1A1A1A);
    const borderHairline = Color(0xFF2A2A2A);
    const textPrimary = Color(0xFFF5F5F5);
    const textSecondary = Color(0xFF9E9E9E);

    return ThemeSlots(
      canvasBase: canvasBase,
      surfacePrimary: surfacePrimary,
      surfaceElevated: surfaceElevated,
      borderHairline: borderHairline,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      textMuted: const Color(0xFF616161),
      ctaFill: const Color(0xFFF5F5F5),
      ctaText: const Color(0xFF0A0A0A),
      pillFill: const Color(0xFF1E1E1E),
      pillActiveFill: const Color(0xFFE0E0E0),
      pillActiveText: const Color(0xFF0A0A0A),
      canvasStroke: const Color(0xFF222222),
      indicatorPositive: const Color(0xFFE0E0E0),
      indicatorNegative: const Color(0xFF757575),
      fontFamily: 'Nunito',
      fallbackSansFontFamily: 'sans-serif',
      monoFontFamily: 'Inconsolata',
      fallbackMonoFontFamily: 'monospace',
      authBackgroundSvgPath: 'assets/common/auth_bg.svg',
      authBackgroundOpacity: 0.9,
      backgroundSvgPath: 'assets/common/ztar-dashboard-bg-transparent.svg',
      backgroundSvgOpacity: 0.85,
      backgroundSvgTint: const Color(0xFFFFFFFF),
      backgroundGradientBottom: const Color(0xFF000000),
      backgroundGradientFadeEnd: 0.5,
      expenseModal: _parseExpenseModal(
        const <String, dynamic>{},
        fallbackCanvas: canvasBase,
        fallbackSurface: surfacePrimary,
        fallbackBorder: borderHairline,
        fallbackTextPrimary: textPrimary,
        fallbackTextSecondary: textSecondary,
      ),
    );
  }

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
    required this.expenseModal,
    required this.fallbackSansFontFamily,
    required this.monoFontFamily,
    required this.fallbackMonoFontFamily,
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

  static ExpenseModalConfig _parseExpenseModal(
    Map<String, dynamic> raw, {
    required Color fallbackCanvas,
    required Color fallbackSurface,
    required Color fallbackBorder,
    required Color fallbackTextPrimary,
    required Color fallbackTextSecondary,
  }) {
    return ExpenseModalConfig(
      titleText: raw['title_text']?.toString() ?? 'NEW ENTRY',
      backgroundColor: raw['background_color'] != null
          ? _parseHex(raw['background_color'].toString())
          : fallbackSurface,
      borderColor: raw['border_color'] != null
          ? _parseHex(raw['border_color'].toString())
          : fallbackBorder,
      borderWidth:
          double.tryParse(raw['border_width']?.toString() ?? '') ?? 1.2,
      borderRadius:
          double.tryParse(raw['border_radius']?.toString() ?? '') ?? 20.0,
      handleColor: raw['handle_color'] != null
          ? _parseHex(raw['handle_color'].toString())
          : fallbackBorder,
      titleColor: raw['title_color'] != null
          ? _parseHex(raw['title_color'].toString())
          : fallbackTextPrimary,
      backdropColor: raw['backdrop_color'] != null
          ? _parseHex(raw['backdrop_color'].toString())
          : fallbackCanvas.withAlpha(150),
      backdropBlurSigma:
          double.tryParse(raw['backdrop_blur_sigma']?.toString() ?? '') ?? 12.0,
      inputBorderColor: raw['input_border_color'] != null
          ? _parseHex(raw['input_border_color'].toString())
          : fallbackTextSecondary,
      inputFocusedBorderColor: raw['input_focused_border_color'] != null
          ? _parseHex(raw['input_focused_border_color'].toString())
          : fallbackTextPrimary,
      inputBorderRadius:
          double.tryParse(raw['input_border_radius']?.toString() ?? '') ?? 14.0,
    );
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
    final rawExpenseModal =
        (map['expense_modal'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final rawPresets = (map['flashcard_presets'] as Map<String, dynamic>?) ??
        <String, dynamic>{};
    final canvasBase = _parseHex(s['canvas_base'].toString());
    final surfacePrimary = _parseHex(s['surface_primary'].toString());
    final surfaceElevated = _parseHex(s['surface_elevated'].toString());
    final borderHairline = _parseHex(s['border_hairline'].toString());
    final textPrimary = _parseHex(s['text_primary'].toString());
    final textSecondary = _parseHex(s['text_secondary'].toString());

    final resolvedFont =
        (typo['font_family'] ?? s['font_family'])?.toString() ?? 'Nunito';
    final fallbackSansFont =
        typo['fallback_sans_font_family']?.toString() ?? 'sans-serif';
    final monoFont = typo['mono_font_family']?.toString() ?? 'Inconsolata';
    final fallbackMonoFont =
        typo['fallback_mono_font_family']?.toString() ?? 'monospace';

    return ThemeSlots(
      canvasBase: canvasBase,
      surfacePrimary: surfacePrimary,
      surfaceElevated: surfaceElevated,
      borderHairline: borderHairline,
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
      fontFamily: resolvedFont,
      fallbackSansFontFamily: fallbackSansFont,
      monoFontFamily: monoFont,
      fallbackMonoFontFamily: fallbackMonoFont,
      expenseModal: _parseExpenseModal(
        rawExpenseModal,
        fallbackCanvas: canvasBase,
        fallbackSurface: surfacePrimary,
        fallbackBorder: borderHairline,
        fallbackTextPrimary: textPrimary,
        fallbackTextSecondary: textSecondary,
      ),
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
