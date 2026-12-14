import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/models/note_entry.dart';
import 'package:ztar/ui/notes/note_editor_plugins.dart';

/// Full-screen pure-black (`#000000`) light-monospace note editor with automatic
/// save on back, top-right RAW/PREVIEW switch, and modular parser plugins.
class NoteEditorScreen extends StatefulWidget {
  final ThemeSlots theme;
  final NoteEntry? existingNote;
  final NotePluginRegistry pluginRegistry;
  final Future<bool> Function({
    required String title,
    required String content,
  }) onCreateNote;
  final Future<bool> Function({
    required String id,
    required String title,
    required String content,
  })? onUpdateNote;

  const NoteEditorScreen({
    super.key,
    required this.theme,
    required this.onCreateNote,
    this.existingNote,
    this.onUpdateNote,
    NotePluginRegistry? pluginRegistry,
  }) : pluginRegistry = pluginRegistry ?? const _DefaultRegistryProxy();

  /// Opens the full-screen note editor route for creating or editing a note.
  static Future<void> open(
    BuildContext context, {
    required ThemeSlots theme,
    NoteEntry? existingNote,
    NotePluginRegistry? pluginRegistry,
    required Future<bool> Function({
      required String title,
      required String content,
    }) onCreateNote,
    Future<bool> Function({
      required String id,
      required String title,
      required String content,
    })? onUpdateNote,
  }) {
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 200),
        reverseTransitionDuration: const Duration(milliseconds: 170),
        pageBuilder: (_, __, ___) => NoteEditorScreen(
          theme: theme,
          existingNote: existingNote,
          pluginRegistry: pluginRegistry ?? NotePluginRegistry.defaultRegistry,
          onCreateNote: onCreateNote,
          onUpdateNote: onUpdateNote,
        ),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

/// Internal proxy allowing a `const` default parameter on [NoteEditorScreen].
class _DefaultRegistryProxy implements NotePluginRegistry {
  const _DefaultRegistryProxy();

  @override
  List<NoteEditorPlugin> get plugins =>
      NotePluginRegistry.defaultRegistry.plugins;

  @override
  void register(NoteEditorPlugin plugin) =>
      NotePluginRegistry.defaultRegistry.register(plugin);

  @override
  List<NoteToolbarAction> get allToolbarActions =>
      NotePluginRegistry.defaultRegistry.allToolbarActions;

  @override
  List<String> detectBadges(String rawText) =>
      NotePluginRegistry.defaultRegistry.detectBadges(rawText);

  @override
  List<NoteParsedSegment> parse(String rawText) =>
      NotePluginRegistry.defaultRegistry.parse(rawText);

  @override
  Widget buildSegment(
    BuildContext context,
    NoteParsedSegment segment,
    ThemeSlots theme,
  ) =>
      NotePluginRegistry.defaultRegistry.buildSegment(context, segment, theme);
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  static const Color _pureBlack = Color(0xFF000000);
  static const String _monoFallback = 'monospace';

  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late final FocusNode _contentFocus;

  late final String _initialTitle;
  late final String _initialContent;

  bool _isPreviewMode = false;
  bool _isSavingAndExiting = false;

  @override
  void initState() {
    super.initState();
    _initialTitle = widget.existingNote?.title ?? '';
    _initialContent = widget.existingNote?.content ?? '';

    _titleCtrl = TextEditingController(text: _initialTitle);
    _contentCtrl = TextEditingController(text: _initialContent);
    _contentFocus = FocusNode();
  }

  String _resolveMonoFont(ThemeSlots t) {
    final configured = t.monoFontFamily.trim();
    return configured.isEmpty ? 'Inconsolata' : configured;
  }

  bool get _hasChanges {
    return _titleCtrl.text.trim() != _initialTitle.trim() ||
        _contentCtrl.text.trim() != _initialContent.trim();
  }

  bool get _isEmpty {
    return _titleCtrl.text.trim().isEmpty && _contentCtrl.text.trim().isEmpty;
  }

  void _setPreviewMode(bool preview) {
    if (_isPreviewMode == preview) return;
    setState(() => _isPreviewMode = preview);
    if (!preview) {
      _contentFocus.requestFocus();
    }
  }

  /// Automatically saves new or modified content before popping the route.
  Future<void> _handleBackAndAutoSave() async {
    if (_isSavingAndExiting) return;
    _isSavingAndExiting = true;

    try {
      final title = _titleCtrl.text.trim();
      final content = _contentCtrl.text.trim();

      if (!_isEmpty && _hasChanges) {
        final existing = widget.existingNote;
        if (existing != null && widget.onUpdateNote != null) {
          await widget.onUpdateNote!(
            id: existing.id,
            title: title,
            content: content,
          );
        } else {
          await widget.onCreateNote(
            title: title,
            content: content,
          );
        }
      }
    } finally {
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final mono = _resolveMonoFont(t);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_handleBackAndAutoSave());
      },
      child: Scaffold(
        backgroundColor: _pureBlack,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Bar: Top-Left Back Button + Top-Right RAW/PREVIEW Switch
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () => unawaited(_handleBackAndAutoSave()),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.arrow_back,
                                  size: 20,
                                  color: t.textPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'NOTES',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontFamily: mono,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isSavingAndExiting) ...[
                              Text(
                                'SAVING...',
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontFamily: mono,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w300,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            _ViewModeSwitch(
                              theme: t,
                              monoFont: mono,
                              isPreview: _isPreviewMode,
                              onChanged: _setPreviewMode,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Note Canvas: Light-Monospace Raw Editor or Modular Plugin Preview
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _isPreviewMode
                          ? _buildParsedPreview(t, mono)
                          : _buildEditorSurface(t, mono),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditorSurface(ThemeSlots t, String mono) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _titleCtrl,
          autofocus: widget.existingNote == null,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _contentFocus.requestFocus(),
          cursorColor: t.textPrimary,
          style: TextStyle(
            color: t.textPrimary,
            fontFamily: mono,
            fontSize: 20,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
          decoration: InputDecoration(
            hintText: 'Title',
            hintStyle: TextStyle(
              color: t.textMuted,
              fontFamily: mono,
              fontSize: 20,
              fontWeight: FontWeight.w300,
            ),
            contentPadding: const EdgeInsets.only(top: 8, bottom: 10),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
        Expanded(
          child: TextField(
            controller: _contentCtrl,
            focusNode: _contentFocus,
            expands: true,
            maxLines: null,
            minLines: null,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textAlignVertical: TextAlignVertical.top,
            cursorColor: t.textPrimary,
            style: TextStyle(
              color: t.textPrimary,
              fontFamily: mono,
              fontSize: 14,
              fontWeight: FontWeight.w300,
              height: 1.65,
            ),
            decoration: InputDecoration(
              hintText: 'Start writing...',
              hintStyle: TextStyle(
                color: t.textMuted,
                fontFamily: mono,
                fontSize: 14,
                fontWeight: FontWeight.w300,
              ),
              contentPadding: const EdgeInsets.only(top: 4, bottom: 32),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildParsedPreview(ThemeSlots t, String mono) {
    final title = _titleCtrl.text.trim();
    final segments = widget.pluginRegistry.parse(_contentCtrl.text);

    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 36),
      children: [
        if (title.isNotEmpty) ...[
          Text(
            title,
            style: TextStyle(
              color: t.textPrimary,
              fontFamily: mono,
              fontSize: 20,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (segments.isEmpty)
          Text(
            'NOTHING TO PREVIEW',
            style: TextStyle(
              color: t.textMuted,
              fontFamily: mono,
              fontSize: 11,
              fontWeight: FontWeight.w300,
              letterSpacing: 1.6,
            ),
          )
        else
          for (final segment in segments)
            widget.pluginRegistry.buildSegment(context, segment, t),
      ],
    );
  }
}

/// Monotonic two-state pill switch (`RAW` | `PREVIEW`) anchored at the top right.
class _ViewModeSwitch extends StatelessWidget {
  final ThemeSlots theme;
  final String monoFont;
  final bool isPreview;
  final ValueChanged<bool> onChanged;

  const _ViewModeSwitch({
    required this.theme,
    required this.monoFont,
    required this.isPreview,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0E0E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.borderHairline, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSegment(
            label: 'RAW',
            selected: !isPreview,
            onTap: () => onChanged(false),
          ),
          _buildSegment(
            label: 'PREVIEW',
            selected: isPreview,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? theme.pillActiveFill : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? theme.pillActiveText : theme.textSecondary,
            fontFamily: monoFont,
            fontSize: 10,
            fontWeight: FontWeight.w400,
            letterSpacing: 1.4,
          ),
        ),
      ),
    );
  }
}
