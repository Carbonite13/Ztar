import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/models/note_entry.dart';
import 'package:ztar/ui/notes/note_editor_plugins.dart';
import 'package:ztar/ui/notes/note_editor_screen.dart';

/// Displays pinned and unpinned notes in a 2-column (`2 x n`) gallery grid.
class NotesPanel extends StatelessWidget {
  final ThemeSlots theme;
  final List<NoteEntry> notes;
  final Future<bool> Function({
    required String title,
    required String content,
  }) onCreateNote;
  final Future<bool> Function({
    required String id,
    required String title,
    required String content,
  }) onUpdateNote;
  final Future<void> Function(String id, bool pinned) onTogglePin;
  final Future<void> Function(String id) onDelete;

  const NotesPanel({
    super.key,
    required this.theme,
    required this.notes,
    required this.onCreateNote,
    required this.onUpdateNote,
    required this.onTogglePin,
    required this.onDelete,
  });

  String _formatDate(DateTime dt) {
    const months = <String>[
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) {
      return Center(
        child: Text(
          'NO NOTES YET',
          style: TextStyle(
            color: theme.textMuted,
            fontSize: 11,
            letterSpacing: 1.8,
          ),
        ),
      );
    }

    final sortedNotes = List<NoteEntry>.of(notes)
      ..sort((a, b) {
        if (a.isPinned == b.isPinned) return 0;
        return a.isPinned ? -1 : 1;
      });

    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      itemCount: sortedNotes.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.86,
      ),
      itemBuilder: (context, index) {
        final note = sortedNotes[index];
        final badges =
            NotePluginRegistry.defaultRegistry.detectBadges(note.content);

        return GestureDetector(
          onTap: () => unawaited(
            NoteEditorScreen.open(
              context,
              theme: theme,
              existingNote: note,
              onCreateNote: onCreateNote,
              onUpdateNote: onUpdateNote,
            ),
          ),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.surfacePrimary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    note.isPinned ? theme.textSecondary : theme.borderHairline,
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Card Header: Title + Pin & Delete Actions
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        note.title.isEmpty ? 'UNTITLED' : note.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () =>
                          unawaited(onTogglePin(note.id, !note.isPinned)),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          note.isPinned
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                          size: 14,
                          color: note.isPinned
                              ? theme.textPrimary
                              : theme.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => unawaited(onDelete(note.id)),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: theme.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),

                // Card Body Preview
                if (note.content.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Expanded(
                    child: Text(
                      note.content,
                      maxLines: 6,
                      overflow: TextOverflow.fade,
                      style: TextStyle(
                        color: theme.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),

                // Card Footer: Date + Parser Badges / Sync Dot
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDate(note.updatedAt),
                      style: TextStyle(
                        color: theme.textMuted,
                        fontSize: 9,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (badges.isNotEmpty)
                          Text(
                            badges.first,
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.1,
                            ),
                          ),
                        if (!note.isSynced) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: theme.textSecondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
