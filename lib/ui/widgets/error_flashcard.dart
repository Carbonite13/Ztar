import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Vertical screen anchor for [ErrorFlashcardHost].
enum ErrorFlashcardAlignment { top, bottom }

/// Built-in semantic preset keys matching `flashcard_presets` in `config.json`.
enum FlashcardPreset { error, success, warning, info }

/// Visual configuration for [ErrorFlashcard].
/// Any omitted property falls back to the active preset or [ThemeSlots].
class ErrorFlashcardStyle {
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderWidth;
  final double? borderRadius;
  final Color? titleColor;
  final Color? textColor;
  final Color? closeIconColor;
  final IconData closeIcon;
  final double closeIconSize;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final List<BoxShadow>? boxShadow;
  final ErrorFlashcardAlignment alignment;

  const ErrorFlashcardStyle({
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.titleColor,
    this.textColor,
    this.closeIconColor,
    this.closeIcon = Icons.close,
    this.closeIconSize = 16.0,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 10, 12),
    this.margin = const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    this.boxShadow,
    this.alignment = ErrorFlashcardAlignment.top,
  });

  /// Builds a style directly from a parsed [FlashcardPresetConfig].
  factory ErrorFlashcardStyle.fromPresetConfig(
    FlashcardPresetConfig config, {
    ErrorFlashcardAlignment alignment = ErrorFlashcardAlignment.top,
  }) {
    return ErrorFlashcardStyle(
      backgroundColor: config.backgroundColor,
      borderColor: config.borderColor,
      borderWidth: config.borderWidth,
      borderRadius: config.borderRadius,
      titleColor: config.titleColor,
      textColor: config.textColor,
      closeIconColor: config.closeIconColor,
      alignment: alignment,
    );
  }

  /// Overlays non-null fields from [override] on top of this style.
  ErrorFlashcardStyle mergeWith(ErrorFlashcardStyle? override) {
    if (override == null) return this;
    return ErrorFlashcardStyle(
      backgroundColor: override.backgroundColor ?? backgroundColor,
      borderColor: override.borderColor ?? borderColor,
      borderWidth: override.borderWidth ?? borderWidth,
      borderRadius: override.borderRadius ?? borderRadius,
      titleColor: override.titleColor ?? titleColor,
      textColor: override.textColor ?? textColor,
      closeIconColor: override.closeIconColor ?? closeIconColor,
      closeIcon: override.closeIcon,
      closeIconSize: override.closeIconSize,
      padding: override.padding,
      margin: override.margin,
      boxShadow: override.boxShadow ?? boxShadow,
      alignment: override.alignment,
    );
  }
}

/// Data model for a single queued flashcard entry.
class ErrorFlashcardEntry {
  final String id;
  final String? presetKey;
  final String? title;
  final String message;
  final Duration? duration;
  final ErrorFlashcardStyle? styleOverride;
  final Widget? leading;
  final VoidCallback? onDismissed;

  const ErrorFlashcardEntry({
    required this.id,
    required this.message,
    this.presetKey,
    this.title,
    this.duration,
    this.styleOverride,
    this.leading,
    this.onDismissed,
  });
}

/// Application-wide controller for showing and dismissing flashcards
/// using JSON-configured presets or custom overrides.
class ErrorFlashcardController extends ChangeNotifier {
  ErrorFlashcardController._();

  static final ErrorFlashcardController instance = ErrorFlashcardController._();

  final List<ErrorFlashcardEntry> _entries = <ErrorFlashcardEntry>[];
  int _seed = 0;

  /// Maximum simultaneous flashcards stacked before evicting the oldest.
  int maxVisible = 3;

  List<ErrorFlashcardEntry> get entries => List.unmodifiable(_entries);

  /// Displays a flashcard configured by a named preset in `config.json`.
  String showPreset(
    String presetKey, {
    required String message,
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    Widget? leading,
    VoidCallback? onDismissed,
  }) {
    final id = 'ztar_flashcard_${++_seed}';
    if (_entries.length >= maxVisible) {
      final evicted = _entries.removeAt(0);
      evicted.onDismissed?.call();
    }

    _entries.add(
      ErrorFlashcardEntry(
        id: id,
        presetKey: presetKey.trim().toLowerCase(),
        title: title,
        message: message,
        duration: duration,
        styleOverride: styleOverride,
        leading: leading,
        onDismissed: onDismissed,
      ),
    );
    notifyListeners();
    return id;
  }

  /// Displays a custom flashcard without a preset key.
  String show({
    required String message,
    String? title,
    Duration? duration = const Duration(seconds: 4),
    ErrorFlashcardStyle style = const ErrorFlashcardStyle(),
    Widget? leading,
    VoidCallback? onDismissed,
  }) {
    final id = 'ztar_flashcard_${++_seed}';
    if (_entries.length >= maxVisible) {
      final evicted = _entries.removeAt(0);
      evicted.onDismissed?.call();
    }

    _entries.add(
      ErrorFlashcardEntry(
        id: id,
        title: title,
        message: message,
        duration: duration,
        styleOverride: style,
        leading: leading,
        onDismissed: onDismissed,
      ),
    );
    notifyListeners();
    return id;
  }

  /// Dismisses a specific flashcard by [id].
  void dismiss(String id) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index == -1) return;

    final removed = _entries.removeAt(index);
    notifyListeners();
    removed.onDismissed?.call();
  }

  /// Clears all active flashcards immediately.
  void clearAll() {
    if (_entries.isEmpty) return;
    final callbacks =
        _entries.map((e) => e.onDismissed).whereType<VoidCallback>().toList();
    _entries.clear();
    notifyListeners();
    for (final cb in callbacks) {
      cb();
    }
  }
}

/// Root overlay wrapper that resolves active theme presets and renders
/// flashcards above all pages, bottom sheets, and dialogs.
class ErrorFlashcardHost extends StatelessWidget {
  final ThemeSlots theme;
  final Widget child;
  final ErrorFlashcardController? controller;

  const ErrorFlashcardHost({
    super.key,
    required this.theme,
    required this.child,
    this.controller,
  });

  ({
    String? title,
    Duration duration,
    ErrorFlashcardStyle style,
  }) _resolveEntry(ErrorFlashcardEntry entry) {
    if (entry.presetKey != null) {
      final presetConfig = theme.resolveFlashcardPreset(entry.presetKey!);
      final baseStyle = ErrorFlashcardStyle.fromPresetConfig(presetConfig);
      return (
        title: entry.title ?? presetConfig.defaultTitle,
        duration: entry.duration ?? presetConfig.duration,
        style: baseStyle.mergeWith(entry.styleOverride),
      );
    }

    return (
      title: entry.title,
      duration: entry.duration ?? const Duration(seconds: 4),
      style: entry.styleOverride ?? const ErrorFlashcardStyle(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? ErrorFlashcardController.instance;

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        ListenableBuilder(
          listenable: ctrl,
          builder: (context, _) {
            final entries = ctrl.entries;
            if (entries.isEmpty) {
              return const SizedBox.shrink();
            }

            final resolved = entries
                .map((e) => (entry: e, config: _resolveEntry(e)))
                .toList();

            final topItems = resolved
                .where(
                  (item) =>
                      item.config.style.alignment ==
                      ErrorFlashcardAlignment.top,
                )
                .toList();
            final bottomItems = resolved
                .where(
                  (item) =>
                      item.config.style.alignment ==
                      ErrorFlashcardAlignment.bottom,
                )
                .toList();

            return SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (topItems.isNotEmpty)
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final item in topItems)
                                ErrorFlashcard(
                                  key: ValueKey<String>(item.entry.id),
                                  theme: theme,
                                  title: item.config.title,
                                  message: item.entry.message,
                                  duration: item.config.duration,
                                  style: item.config.style,
                                  leading: item.entry.leading,
                                  onDismissed: () =>
                                      ctrl.dismiss(item.entry.id),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (bottomItems.isNotEmpty)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final item in bottomItems)
                                ErrorFlashcard(
                                  key: ValueKey<String>(item.entry.id),
                                  theme: theme,
                                  title: item.config.title,
                                  message: item.entry.message,
                                  duration: item.config.duration,
                                  style: item.config.style,
                                  leading: item.entry.leading,
                                  onDismissed: () =>
                                      ctrl.dismiss(item.entry.id),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Interactive flashcard supporting JSON presets, custom style overrides,
/// right-aligned close button, timeout, and manual swipe-out dismissal.
class ErrorFlashcard extends StatefulWidget {
  final ThemeSlots theme;
  final String? title;
  final String message;
  final Duration? duration;
  final ErrorFlashcardStyle style;
  final Widget? leading;
  final VoidCallback onDismissed;

  const ErrorFlashcard({
    super.key,
    required this.theme,
    required this.message,
    required this.onDismissed,
    this.title,
    this.duration = const Duration(seconds: 4),
    this.style = const ErrorFlashcardStyle(),
    this.leading,
  });

  /// Invokes a named preset configured under `flashcard_presets` in `config.json`.
  static String showPreset(
    String presetName, {
    required String message,
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    Widget? leading,
    VoidCallback? onDismissed,
  }) {
    return ErrorFlashcardController.instance.showPreset(
      presetName,
      message: message,
      title: title,
      duration: duration,
      styleOverride: styleOverride,
      leading: leading,
      onDismissed: onDismissed,
    );
  }

  /// Invokes a built-in [FlashcardPreset] enum (`error`, `success`, `warning`, `info`).
  static String showFromEnum(
    FlashcardPreset preset, {
    required String message,
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    Widget? leading,
    VoidCallback? onDismissed,
  }) {
    return showPreset(
      preset.name,
      message: message,
      title: title,
      duration: duration,
      styleOverride: styleOverride,
      leading: leading,
      onDismissed: onDismissed,
    );
  }

  static String error(
    String message, {
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    VoidCallback? onDismissed,
  }) =>
      showPreset(
        'error',
        message: message,
        title: title,
        duration: duration,
        styleOverride: styleOverride,
        onDismissed: onDismissed,
      );

  static String success(
    String message, {
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    VoidCallback? onDismissed,
  }) =>
      showPreset(
        'success',
        message: message,
        title: title,
        duration: duration,
        styleOverride: styleOverride,
        onDismissed: onDismissed,
      );

  static String warning(
    String message, {
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    VoidCallback? onDismissed,
  }) =>
      showPreset(
        'warning',
        message: message,
        title: title,
        duration: duration,
        styleOverride: styleOverride,
        onDismissed: onDismissed,
      );

  static String info(
    String message, {
    String? title,
    Duration? duration,
    ErrorFlashcardStyle? styleOverride,
    VoidCallback? onDismissed,
  }) =>
      showPreset(
        'info',
        message: message,
        title: title,
        duration: duration,
        styleOverride: styleOverride,
        onDismissed: onDismissed,
      );

  /// Displays a standalone custom flashcard without a preset key.
  static String show({
    required String message,
    String? title,
    Duration? duration = const Duration(seconds: 4),
    ErrorFlashcardStyle style = const ErrorFlashcardStyle(),
    Widget? leading,
    VoidCallback? onDismissed,
  }) {
    return ErrorFlashcardController.instance.show(
      message: message,
      title: title,
      duration: duration,
      style: style,
      leading: leading,
      onDismissed: onDismissed,
    );
  }

  @override
  State<ErrorFlashcard> createState() => _ErrorFlashcardState();
}

class _ErrorFlashcardState extends State<ErrorFlashcard>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _entryOpacity;
  late final Animation<Offset> _entrySlide;

  late final AnimationController _snapBackController;
  Animation<Offset>? _snapBackAnimation;

  Timer? _dismissTimer;
  Offset _dragOffset = Offset.zero;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();

    final isTop = widget.style.alignment == ErrorFlashcardAlignment.top;
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );

    _entryOpacity = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _entrySlide = Tween<Offset>(
      begin: Offset(0, isTop ? -0.35 : 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _snapBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(() {
        if (_snapBackAnimation != null && mounted) {
          setState(() => _dragOffset = _snapBackAnimation!.value);
        }
      });

    unawaited(_entryController.forward());
    _startTimer();
  }

  void _startTimer() {
    _dismissTimer?.cancel();
    final timeout = widget.duration;
    if (timeout == null || timeout <= Duration.zero || _isDismissing) return;

    _dismissTimer = Timer(timeout, () {
      if (mounted) {
        unawaited(_animateOutAndDismiss());
      }
    });
  }

  void _pauseTimer() {
    _dismissTimer?.cancel();
  }

  Future<void> _animateOutAndDismiss({Offset? exitOffset}) async {
    if (_isDismissing) return;
    _isDismissing = true;
    _dismissTimer?.cancel();

    if (exitOffset != null && mounted) {
      _snapBackAnimation = Tween<Offset>(
        begin: _dragOffset,
        end: exitOffset,
      ).animate(
        CurvedAnimation(
          parent: _snapBackController,
          curve: Curves.easeOutCubic,
        ),
      );
      unawaited(_snapBackController.forward(from: 0));
    }

    await _entryController.reverse();
    if (mounted) {
      widget.onDismissed();
    }
  }

  void _springBack() {
    _snapBackAnimation = Tween<Offset>(
      begin: _dragOffset,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _snapBackController,
        curve: Curves.easeOutCubic,
      ),
    );
    unawaited(_snapBackController.forward(from: 0));
    _startTimer();
  }

  void _onHorizontalDragStart(DragStartDetails _) {
    if (_isDismissing) return;
    _snapBackController.stop();
    _pauseTimer();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_isDismissing) return;
    setState(() {
      _dragOffset = Offset(_dragOffset.dx + details.delta.dx, _dragOffset.dy);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_isDismissing) return;
    final width = context.size?.width ?? 320.0;
    final velocityX = details.primaryVelocity ?? 0.0;
    final shouldDismiss =
        _dragOffset.dx.abs() > width * 0.28 || velocityX.abs() > 450;

    if (shouldDismiss) {
      final direction = (_dragOffset.dx != 0 ? _dragOffset.dx : velocityX).sign;
      unawaited(
        _animateOutAndDismiss(
          exitOffset: Offset(direction * width * 0.85, _dragOffset.dy),
        ),
      );
    } else {
      _springBack();
    }
  }

  void _onVerticalDragStart(DragStartDetails _) {
    if (_isDismissing) return;
    _snapBackController.stop();
    _pauseTimer();
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_isDismissing) return;
    final isTop = widget.style.alignment == ErrorFlashcardAlignment.top;
    final nextY = _dragOffset.dy + details.delta.dy;

    final clampedY = isTop
        ? (nextY > 0 ? nextY * 0.25 : nextY)
        : (nextY < 0 ? nextY * 0.25 : nextY);

    setState(() {
      _dragOffset = Offset(_dragOffset.dx, clampedY);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_isDismissing) return;
    final isTop = widget.style.alignment == ErrorFlashcardAlignment.top;
    final velocityY = details.primaryVelocity ?? 0.0;

    final dismissedTowardEdge = isTop
        ? (_dragOffset.dy < -32 || velocityY < -350)
        : (_dragOffset.dy > 32 || velocityY > 350);

    if (dismissedTowardEdge) {
      unawaited(
        _animateOutAndDismiss(
          exitOffset: Offset(_dragOffset.dx, isTop ? -80 : 80),
        ),
      );
    } else {
      _springBack();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _entryController.dispose();
    _snapBackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final s = widget.style;

    final bgColor = s.backgroundColor ?? t.surfaceElevated;
    final outlineColor = s.borderColor ?? t.textSecondary;
    final titleColor = s.titleColor ?? t.textPrimary;
    final bodyColor = s.textColor ?? t.textPrimary;
    final closeColor = s.closeIconColor ?? t.textSecondary;

    final dragFade = (1.0 -
            (_dragOffset.dx.abs() / 220.0).clamp(0.0, 0.75) -
            (_dragOffset.dy.abs() / 120.0).clamp(0.0, 0.75))
        .clamp(0.15, 1.0);

    return FadeTransition(
      opacity: _entryOpacity,
      child: SlideTransition(
        position: _entrySlide,
        child: Transform.translate(
          offset: _dragOffset,
          child: Opacity(
            opacity: dragFade,
            child: GestureDetector(
              onHorizontalDragStart: _onHorizontalDragStart,
              onHorizontalDragUpdate: _onHorizontalDragUpdate,
              onHorizontalDragEnd: _onHorizontalDragEnd,
              onVerticalDragStart: _onVerticalDragStart,
              onVerticalDragUpdate: _onVerticalDragUpdate,
              onVerticalDragEnd: _onVerticalDragEnd,
              child: Padding(
                padding: s.margin,
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    padding: s.padding,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius:
                          BorderRadius.circular(s.borderRadius ?? 14.0),
                      border: Border.all(
                        color: outlineColor,
                        width: s.borderWidth ?? 1.2,
                      ),
                      boxShadow: s.boxShadow,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (widget.leading != null) ...[
                          widget.leading!,
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (widget.title != null &&
                                  widget.title!.trim().isNotEmpty) ...[
                                Text(
                                  widget.title!.toUpperCase(),
                                  style: TextStyle(
                                    color: titleColor,
                                    fontFamily: t.fontFamily,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 3),
                              ],
                              Text(
                                widget.message,
                                style: TextStyle(
                                  color: bodyColor,
                                  fontFamily: t.fontFamily,
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => unawaited(_animateOutAndDismiss()),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              s.closeIcon,
                              size: s.closeIconSize,
                              color: closeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
