import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Monotonic note-keeping panel.
class NotesPanel extends StatelessWidget {
  final ThemeSlots theme;
  final List<NoteEntry> notes;
  final Future<void> Function(NoteEntry note) onTogglePin;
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
          'NO NOTES SAVED',
          style: TextStyle(
            color: theme.textMuted,
            fontSize: 12,
            letterSpacing: 1.5,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
      itemCount: notes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final note = notes[index];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: note.isPinned ? theme.surfaceElevated : theme.surfacePrimary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: note.isPinned ? theme.textSecondary : theme.borderHairline,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.title,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => onTogglePin(note),
                    child: Icon(
                      note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 16,
                      color:
                          note.isPinned ? theme.textPrimary : theme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 14),
                  GestureDetector(
                    onTap: () => onDelete(note.id),
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: theme.textMuted,
                    ),
                  ),
                ],
              ),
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
          ),
        );
      },
    );
  }
}

/// Modal bottom sheet for creating a note.
class AddNoteSheet extends StatefulWidget {
  final ThemeSlots theme;
  final Future<void> Function({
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
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    if (title.isEmpty || content.isEmpty || _saving) return;

    setState(() => _saving = true);
    await widget.onSave(title: title, content: content);
    if (mounted) Navigator.of(context).pop();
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
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'Title',
              hintStyle: TextStyle(color: t.textMuted),
              filled: true,
              fillColor: t.surfaceElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contentCtrl,
            maxLines: 4,
            style: TextStyle(color: t.textPrimary),
            decoration: InputDecoration(
              hintText: 'Write note...',
              hintStyle: TextStyle(color: t.textMuted),
              filled: true,
              fillColor: t.surfaceElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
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
