/// Typed note model with SQLite3 sync state metadata.
class NoteEntry {
  final String id;
  final String title;
  final String content;
  final bool pinned;
  final DateTime updatedAt;
  final String syncStatus;

  const NoteEntry({
    required this.id,
    required this.title,
    required this.content,
    this.pinned = false,
    required this.updatedAt,
    this.syncStatus = 'synced',
  });

  bool get isPinned => pinned;
  bool get isSynced => syncStatus == 'synced';
  DateTime get createdAt => updatedAt;

  NoteEntry copyWith({
    String? id,
    String? title,
    String? content,
    bool? pinned,
    DateTime? updatedAt,
    String? syncStatus,
  }) {
    return NoteEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      pinned: pinned ?? this.pinned,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  factory NoteEntry.fromJson(Map<String, dynamic> json) {
    final rawPinned = json['pinned'] ?? json['is_pinned'];
    final isPinned = rawPinned is bool
        ? rawPinned
        : rawPinned?.toString().toLowerCase() == 'true' ||
            rawPinned?.toString() == '1';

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
      syncStatus: (json['sync_status'] ?? 'synced').toString(),
    );
  }

  factory NoteEntry.fromDbMap(Map<String, Object?> row) {
    final rawPinned = row['pinned'];
    final isPinned = rawPinned is int
        ? rawPinned == 1
        : rawPinned?.toString() == '1' ||
            rawPinned?.toString().toLowerCase() == 'true';

    final rawDate = row['updated_at']?.toString();
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;

    return NoteEntry(
      id: (row['id'] ?? '').toString(),
      title: (row['title'] ?? '').toString(),
      content: (row['content'] ?? '').toString(),
      pinned: isPinned,
      updatedAt: parsedDate ?? DateTime.now(),
      syncStatus: (row['sync_status'] ?? 'synced').toString(),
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
