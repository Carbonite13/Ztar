import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Represents a parsed chunk of note content produced by a [NoteEditorPlugin].
class NoteParsedSegment {
  final String pluginId;
  final String rawContent;
  final Map<String, Object?> metadata;

  const NoteParsedSegment({
    required this.pluginId,
    required this.rawContent,
    this.metadata = const <String, Object?>{},
  });
}

/// Defines a toolbar snippet/formatting action contributed by a plugin.
class NoteToolbarAction {
  final String id;
  final String label;
  final IconData? icon;
  final void Function(TextEditingController controller) onApply;

  const NoteToolbarAction({
    required this.id,
    required this.label,
    this.icon,
    required this.onApply,
  });

  /// Inserts [prefix] + [suffix] at the cursor or wraps active selection.
  static void insertOrWrap(
    TextEditingController controller, {
    required String prefix,
    String suffix = '',
    String placeholder = '',
  }) {
    final value = controller.value;
    final text = value.text;
    final selection = value.selection;

    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final selected = start != end ? text.substring(start, end) : placeholder;

    final replacement = '$prefix$selected$suffix';
    final nextText = text.replaceRange(start, end, replacement);
    final cursorStart = start + prefix.length;
    final cursorEnd = cursorStart + selected.length;

    controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection(
        baseOffset: cursorStart,
        extentOffset: cursorEnd,
      ),
    );
  }
}

/// Base contract for modular text parsers, syntax helpers, and block renderers
/// plugged into [NoteEditorScreen].
abstract class NoteEditorPlugin {
  String get id;
  String get displayName;

  /// Toolbar shortcuts contributed by this plugin.
  List<NoteToolbarAction> get toolbarActions => const <NoteToolbarAction>[];

  /// Optional fenced-block language tags claimed by this plugin (e.g. `['mermaid']`).
  List<String> get fencedLanguages => const <String>[];

  /// Detects whether raw note text contains syntax handled by this plugin.
  bool matchesContent(String rawText) => false;

  /// Renders a parsed [segment] inside the editor's preview canvas.
  Widget buildPreviewWidget(
    BuildContext context,
    NoteParsedSegment segment,
    ThemeSlots theme,
  );
}

/// Central registry orchestrating block segmentation and plugin dispatch.
class NotePluginRegistry {
  final List<NoteEditorPlugin> _plugins;

  NotePluginRegistry({List<NoteEditorPlugin>? plugins})
      : _plugins = List<NoteEditorPlugin>.of(
          plugins ??
              <NoteEditorPlugin>[
                MermaidNotePlugin(),
                CodeBlockNotePlugin(),
                MarkdownNotePlugin(),
              ],
        );

  static final NotePluginRegistry defaultRegistry = NotePluginRegistry();

  List<NoteEditorPlugin> get plugins => List.unmodifiable(_plugins);

  void register(NoteEditorPlugin plugin) {
    _plugins.removeWhere((p) => p.id == plugin.id);
    _plugins.add(plugin);
  }

  List<NoteToolbarAction> get allToolbarActions => _plugins
      .expand((plugin) => plugin.toolbarActions)
      .toList(growable: false);

  /// Returns active plugin badges for gallery cards (e.g. `MERMAID`, `MD`).
  List<String> detectBadges(String rawText) {
    if (rawText.trim().isEmpty) return const <String>[];
    return _plugins
        .where((p) => p.matchesContent(rawText))
        .map((p) => p.displayName)
        .toList(growable: false);
  }

  /// Splits [rawText] into typed [NoteParsedSegment]s by matching fenced code
  /// blocks (` ```lang ... ``` `) against registered plugins, falling back to
  /// Markdown/plain text for standard prose.
  List<NoteParsedSegment> parse(String rawText) {
    if (rawText.isEmpty) return const <NoteParsedSegment>[];

    final fencePattern = RegExp(
      r'```([a-zA-Z0-9_-]*)\s*\n([\s\S]*?)```',
      multiLine: true,
    );

    final segments = <NoteParsedSegment>[];
    var cursor = 0;

    for (final match in fencePattern.allMatches(rawText)) {
      if (match.start > cursor) {
        final prose = rawText.substring(cursor, match.start).trim();
        if (prose.isNotEmpty) {
          segments.add(
            NoteParsedSegment(
              pluginId: MarkdownNotePlugin.pluginId,
              rawContent: prose,
            ),
          );
        }
      }

      final lang = (match.group(1) ?? '').trim().toLowerCase();
      final body = (match.group(2) ?? '').trimRight();
      final owner = _plugins.cast<NoteEditorPlugin?>().firstWhere(
            (p) => p!.fencedLanguages.contains(lang),
            orElse: () => null,
          );

      if (owner != null) {
        segments.add(
          NoteParsedSegment(
            pluginId: owner.id,
            rawContent: body,
            metadata: <String, Object?>{'language': lang},
          ),
        );
      } else {
        segments.add(
          NoteParsedSegment(
            pluginId: CodeBlockNotePlugin.pluginId,
            rawContent: body,
            metadata: <String, Object?>{'language': lang},
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < rawText.length) {
      final tail = rawText.substring(cursor).trim();
      if (tail.isNotEmpty) {
        segments.add(
          NoteParsedSegment(
            pluginId: MarkdownNotePlugin.pluginId,
            rawContent: tail,
          ),
        );
      }
    }

    return segments;
  }

  Widget buildSegment(
    BuildContext context,
    NoteParsedSegment segment,
    ThemeSlots theme,
  ) {
    final plugin = _plugins.cast<NoteEditorPlugin?>().firstWhere(
          (p) => p!.id == segment.pluginId,
          orElse: () => null,
        );

    if (plugin != null) {
      return plugin.buildPreviewWidget(context, segment, theme);
    }

    // In NotePluginRegistry.buildSegment fallback:
    return Text(
      segment.rawContent,
      style: TextStyle(
        color: theme.textPrimary,
        fontFamily: theme.fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w300,
        height: 1.65,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Built-in Forward-Compatible Plugins (Markdown, Code Blocks, Mermaid)
// -----------------------------------------------------------------------------

/// Monospace Markdown parser/renderer supporting headings, checklists,
/// ordered/unordered lists, blockquotes, horizontal rules, bold, and inline code.
/// Monospace Markdown parser/renderer with standard editorial styling:
/// - H1 (with bottom hairline), H2, H3 hierarchy
/// - Nested bullet & numbered lists with hanging indents
/// - Interactive-style checkboxes (`- [ ]` / `- [x]`)
/// - Pipe tables (`| a | b |`)
/// - Blockquotes & horizontal rules (`---`)
/// - Inline **bold**, *italic*, ~~strikethrough~~, `code` pills, and [links](url)
class MarkdownNotePlugin extends NoteEditorPlugin {
  static const String pluginId = 'markdown';

  @override
  String get id => pluginId;

  @override
  String get displayName => 'MD';

  @override
  bool matchesContent(String rawText) {
    return RegExp(
      r'(^#{1,3}\s)|(^\s*[-*]\s)|(^\s*\d+\.\s)|(^\s*-\s\[[ xX]\])|(\*\*[^*]+\*\*)|(\*[^*]+\*)|(~~[^~]+~~)|(`[^`]+`)|(^\|.+\|$)',
      multiLine: true,
    ).hasMatch(rawText);
  }

  @override
  List<NoteToolbarAction> get toolbarActions => <NoteToolbarAction>[
        NoteToolbarAction(
          id: 'md_h1',
          label: 'H1',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '# ',
            placeholder: 'Heading',
          ),
        ),
        NoteToolbarAction(
          id: 'md_bold',
          label: 'B',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '**',
            suffix: '**',
            placeholder: 'bold',
          ),
        ),
        NoteToolbarAction(
          id: 'md_inline_code',
          label: '`CODE`',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '`',
            suffix: '`',
            placeholder: 'code',
          ),
        ),
        NoteToolbarAction(
          id: 'md_list',
          label: 'LIST',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '- ',
            placeholder: 'item',
          ),
        ),
        NoteToolbarAction(
          id: 'md_task',
          label: 'TASK',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '- [ ] ',
            placeholder: 'task',
          ),
        ),
        NoteToolbarAction(
          id: 'md_quote',
          label: 'QUOTE',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '> ',
            placeholder: 'quote',
          ),
        ),
      ];

  @override
  Widget buildPreviewWidget(
    BuildContext context,
    NoteParsedSegment segment,
    ThemeSlots theme,
  ) {
    final lines = segment.rawContent.split('\n');
    final widgets = <Widget>[];
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      // Detect contiguous Markdown pipe table block
      if (_isTableRow(trimmed) &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1].trim())) {
        final tableLines = <String>[trimmed];
        i += 2; // Skip header + separator row
        while (i < lines.length && _isTableRow(lines[i].trim())) {
          tableLines.add(lines[i].trim());
          i++;
        }
        widgets.add(_buildTable(tableLines, theme));
        continue;
      }

      widgets.add(_buildMarkdownLine(line, theme));
      i++;
    }

    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widgets,
      ),
    );
  }

  bool _isTableRow(String line) =>
      line.startsWith('|') && line.endsWith('|') && line.length >= 3;

  bool _isTableSeparator(String line) {
    if (!_isTableRow(line)) return false;
    final cells = _splitTableCells(line);
    if (cells.isEmpty) return false;
    return cells.every((c) => RegExp(r'^:?-{2,}:?$').hasMatch(c));
  }

  List<String> _splitTableCells(String line) {
    final inner = line.substring(1, line.length - 1);
    return inner.split('|').map((c) => c.trim()).toList(growable: false);
  }

  Widget _buildTable(List<String> rows, ThemeSlots theme) {
    final mono = theme.fontFamily;
    final headerCells = _splitTableCells(rows.first);
    final bodyRows = rows.skip(1).map(_splitTableCells).toList(growable: false);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF080808),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderHairline, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: TableBorder(
              horizontalInside: BorderSide(
                color: theme.borderHairline,
                width: 1,
              ),
              verticalInside: BorderSide(
                color: theme.borderHairline,
                width: 1,
              ),
            ),
            children: <TableRow>[
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFF111111)),
                children: <Widget>[
                  for (final cell in headerCells)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Text(
                        cell,
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontFamily: mono,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                ],
              ),
              for (final row in bodyRows)
                TableRow(
                  children: <Widget>[
                    for (var c = 0; c < headerCells.length; c++)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: _buildRichInlineText(
                          c < row.length ? row[c] : '',
                          theme,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMarkdownLine(String line, ThemeSlots theme) {
    final leadingSpaces = line.length - line.trimLeft().length;
    final indentLevel = (leadingSpaces ~/ 2).clamp(0, 4);
    final trimmed = line.trimLeft();
    final mono = theme.fontFamily;

    // Horizontal Rule
    if (trimmed == '---' || trimmed == '***' || trimmed == '___') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Divider(color: theme.borderHairline, height: 1, thickness: 1),
      );
    }

    // H3
    if (trimmed.startsWith('### ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Text(
          trimmed.substring(4),
          style: TextStyle(
            color: theme.textPrimary,
            fontFamily: mono,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
          ),
        ),
      );
    }

    // H2
    if (trimmed.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Text(
          trimmed.substring(3),
          style: TextStyle(
            color: theme.textPrimary,
            fontFamily: mono,
            fontSize: 17,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.1,
          ),
        ),
      );
    }

    // H1 with subtle editorial underline
    if (trimmed.startsWith('# ')) {
      return Container(
        margin: const EdgeInsets.only(top: 20, bottom: 10),
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: theme.borderHairline, width: 1),
          ),
        ),
        child: Text(
          trimmed.substring(2),
          style: TextStyle(
            color: theme.textPrimary,
            fontFamily: mono,
            fontSize: 20,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.3,
          ),
        ),
      );
    }

    // Completed Task Item
    if (trimmed.startsWith('- [x] ') || trimmed.startsWith('- [X] ')) {
      return Padding(
        padding: EdgeInsets.fromLTRB(indentLevel * 18.0, 4, 0, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Icon(
                Icons.check_box_outlined,
                size: 15,
                color: theme.textMuted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                trimmed.substring(6),
                style: TextStyle(
                  color: theme.textMuted,
                  fontFamily: mono,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w300,
                  height: 1.6,
                  decoration: TextDecoration.lineThrough,
                  decorationColor: theme.textMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Unchecked Task Item
    if (trimmed.startsWith('- [ ] ')) {
      return Padding(
        padding: EdgeInsets.fromLTRB(indentLevel * 18.0, 4, 0, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Icon(
                Icons.check_box_outline_blank,
                size: 15,
                color: theme.textSecondary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildRichInlineText(
                trimmed.substring(6),
                theme,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      );
    }

    // Unordered Bullet List (supports nested indentation)
    if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
      final bulletChar = indentLevel == 0 ? '•' : '◦';
      return Padding(
        padding: EdgeInsets.fromLTRB(indentLevel * 18.0, 3, 0, 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 18,
              child: Text(
                bulletChar,
                style: TextStyle(
                  color: theme.textSecondary,
                  fontFamily: mono,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  height: 1.6,
                ),
              ),
            ),
            Expanded(
              child: _buildRichInlineText(trimmed.substring(2), theme),
            ),
          ],
        ),
      );
    }

    // Ordered Numbered List
    final numberedMatch = RegExp(r'^(\d+\.)\s+(.*)$').firstMatch(trimmed);
    if (numberedMatch != null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(indentLevel * 18.0, 3, 0, 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 26),
              child: Text(
                numberedMatch.group(1)!,
                style: TextStyle(
                  color: theme.textSecondary,
                  fontFamily: mono,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  height: 1.65,
                ),
              ),
            ),
            Expanded(
              child: _buildRichInlineText(numberedMatch.group(2) ?? '', theme),
            ),
          ],
        ),
      );
    }

    // Editorial Blockquote
    if (trimmed.startsWith('> ')) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF080808),
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(8),
          ),
          border: Border(
            left: BorderSide(color: theme.textSecondary, width: 2),
          ),
        ),
        child: _buildRichInlineText(
          trimmed.substring(2),
          theme,
          color: theme.textSecondary,
          italic: true,
        ),
      );
    }

    // Blank paragraph spacer
    if (trimmed.isEmpty) {
      return const SizedBox(height: 12);
    }

    // Standard Prose Paragraph
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: _buildRichInlineText(line, theme),
    );
  }

  /// Parses inline `***bold-italic***`, `**bold**`, `*italic*`,
  /// `~~strike~~`, `` `code` ``, and `[label](url)` spans in light monospace.
  Widget _buildRichInlineText(
    String text,
    ThemeSlots theme, {
    double fontSize = 14,
    Color? color,
    bool italic = false,
  }) {
    final mono = theme.fontFamily;
    final baseStyle = TextStyle(
      color: color ?? theme.textPrimary,
      fontFamily: mono,
      fontSize: fontSize,
      fontWeight: FontWeight.w300,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      height: 1.7,
    );

    final tokenPattern = RegExp(
      r'(\*\*\*[^*]+\*\*\*|\*\*[^*]+\*\*|\*[^*\n]+\*|~~[^~]+~~|`[^`]+`|\[[^\]]+\]\([^)]+\))',
    );
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in tokenPattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final token = match.group(0)!;

      if (token.startsWith('***') && token.endsWith('***')) {
        spans.add(
          TextSpan(
            text: token.substring(3, token.length - 3),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w500,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w500),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('~~') && token.endsWith('~~')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(
              color: theme.textMuted,
              decoration: TextDecoration.lineThrough,
              decorationColor: theme.textMuted,
            ),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF141414),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: theme.borderHairline, width: 0.8),
              ),
              child: Text(
                token.substring(1, token.length - 1),
                style: TextStyle(
                  color: theme.textPrimary,
                  fontFamily: mono,
                  fontSize: fontSize - 1,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ),
        );
      } else if (token.startsWith('[') && token.contains('](')) {
        final closeBracket = token.indexOf('](');
        final label = token.substring(1, closeBracket);
        spans.add(
          TextSpan(
            text: label,
            style: baseStyle.copyWith(
              color: theme.textPrimary,
              decoration: TextDecoration.underline,
              decorationColor: theme.textSecondary,
            ),
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }
}

/// Fenced code block (` ```lang ... ``` `) renderer with subtle header strip
/// and horizontal scroll support for long lines.
class CodeBlockNotePlugin extends NoteEditorPlugin {
  static const String pluginId = 'code_block';

  @override
  String get id => pluginId;

  @override
  String get displayName => 'CODE';

  @override
  List<NoteToolbarAction> get toolbarActions => <NoteToolbarAction>[
        NoteToolbarAction(
          id: 'fence_code',
          label: 'BLOCK',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '```\n',
            suffix: '\n```',
            placeholder: 'snippet',
          ),
        ),
      ];

  @override
  Widget buildPreviewWidget(
    BuildContext context,
    NoteParsedSegment segment,
    ThemeSlots theme,
  ) {
    final lang = (segment.metadata['language']?.toString() ?? '').toUpperCase();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF080808),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderHairline, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF0E0E0E),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(11),
              ),
              border: Border(
                bottom: BorderSide(color: theme.borderHairline, width: 1),
              ),
            ),
            child: Text(
              lang.isEmpty ? 'CODE' : lang,
              style: TextStyle(
                color: theme.textMuted,
                fontFamily: theme.fontFamily,
                fontSize: 9.5,
                fontWeight: FontWeight.w400,
                letterSpacing: 1.5,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              segment.rawContent,
              style: TextStyle(
                color: theme.textPrimary,
                fontFamily: theme.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w300,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mermaid fenced-block (` ```mermaid `) plugin scaffold ready for diagram rendering.
class MermaidNotePlugin extends NoteEditorPlugin {
  static const String pluginId = 'mermaid';

  @override
  String get id => pluginId;

  @override
  String get displayName => 'MERMAID';

  @override
  List<String> get fencedLanguages => const <String>['mermaid'];

  @override
  bool matchesContent(String rawText) => rawText.contains('```mermaid');

  @override
  List<NoteToolbarAction> get toolbarActions => <NoteToolbarAction>[
        NoteToolbarAction(
          id: 'mermaid_flow',
          label: 'MERMAID',
          onApply: (ctrl) => NoteToolbarAction.insertOrWrap(
            ctrl,
            prefix: '```mermaid\n',
            suffix: '\n```',
            placeholder: 'graph TD\n  A[Start] --> B[End]',
          ),
        ),
      ];

  @override
  Widget buildPreviewWidget(
    BuildContext context,
    NoteParsedSegment segment,
    ThemeSlots theme,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderHairline, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_tree_outlined,
                size: 14,
                color: theme.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'MERMAID DIAGRAM',
                style: TextStyle(
                  color: theme.textSecondary,
                  fontFamily: theme.fontFamily,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            segment.rawContent,
            style: TextStyle(
              color: theme.textPrimary,
              fontFamily: theme.fontFamily,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
