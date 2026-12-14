/// Typed note model used across [AppController] and [NotesPanel].
class NoteEntry {
  final String id;
  final String title;
  final String content;
  final bool pinned;
  final DateTime updatedAt;

  const NoteEntry({
    required this.id,
    required this.title,
    required this.content,
    this.pinned = false,
    required this.updatedAt,
  });

  bool get isPinned => pinned;
  DateTime get createdAt => updatedAt;

  NoteEntry copyWith({
    String? id,
    String? title,
    String? content,
    bool? pinned,
    DateTime? updatedAt,
  }) {
    return NoteEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      pinned: pinned ?? this.pinned,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory NoteEntry.fromJson(Map<String, dynamic> json) {
    final rawPinned = json['pinned'] ?? json['is_pinned'];
    final isPinned = rawPinned is bool
        ? rawPinned
        : rawPinned?.toString().toLowerCase() == 'true';

    final rawDate = (json['updated_at'] ??
            json['updatedAt'] ??
            json['created_at'] ??
            json['createdAt'])
        ?.toString();
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;

    return NoteEntry(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? json['body'] ?? '').toString(),
      pinned: isPinned,
      updatedAt: parsedDate ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'content': content,
      'pinned': pinned,
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
