import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/models/note_entry.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Displays pinned and unpinned user notes in a monotonic card list.
class NotesPanel extends StatelessWidget {
  final ThemeSlots theme;
  final List<NoteEntry> notes;
  final Future<void> Function(String id, bool pinned) onTogglePin;
  final Future<void> Function(String id) onDelete;

  const NotesPanel({
    super.key,
    required this.theme,
    required this.notes,
    required this.onTogglePin,
    required this.onDelete,
  });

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

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      itemCount: sortedNotes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final note = sortedNotes[index];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.surfacePrimary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: note.isPinned ? theme.textSecondary : theme.borderHairline,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.title.isEmpty ? 'UNTITLED' : note.title,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () =>
                        unawaited(onTogglePin(note.id, !note.isPinned)),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        note.isPinned
                            ? Icons.push_pin
                            : Icons.push_pin_outlined,
                        size: 16,
                        color:
                            note.isPinned ? theme.textPrimary : theme.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => unawaited(onDelete(note.id)),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color: theme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              if (note.content.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  note.content,
                  style: TextStyle(
                    color: theme.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Bottom sheet composer for creating a new note.
class AddNoteSheet extends StatefulWidget {
  final ThemeSlots theme;
  final Future<bool> Function({
    required String title,
    required String content,
  }) onSave;

  const AddNoteSheet({
    super.key,
    required this.theme,
    required this.onSave,
  });

  @override
  State<AddNoteSheet> createState() => _AddNoteSheetState();
}

class _AddNoteSheetState extends State<AddNoteSheet> {
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  bool _saving = false;

  Future<void> _submit() async {
    if (_saving) return;

    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();

    if (title.isEmpty && content.isEmpty) {
      presentDomainError(
        DomainException.notes('Enter a title or note content before saving.'),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(
        title: title,
        content: content,
      );
      if (saved && mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Failed to save note.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleCtrl,
            cursorColor: t.textPrimary,
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(
              hintText: 'Title',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contentCtrl,
            maxLines: 4,
            cursorColor: t.textPrimary,
            style: TextStyle(color: t.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Write note...',
            ),
          ),
          const SizedBox(height: 20),
          PillButton(
            label: _saving ? 'SAVING...' : 'SAVE NOTE',
            isPrimaryCta: true,
            theme: t,
            onTap: _submit,
          ),
        ],
      ),
    );
  }
}
