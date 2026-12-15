/// Typed ledger transaction model with SQLite3 sync state metadata.
class LedgerEntry {
  final String id;
  final String type; // 'income' | 'expense'
  final double amount;
  final String category;
  final String? description;
  final DateTime createdAt;
  final String syncStatus;

  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.description,
    required this.createdAt,
    this.syncStatus = 'synced',
  });

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get isSynced => syncStatus == 'synced';

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;

    final rawDate = (json['created_at'] ?? json['createdAt'])?.toString();
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;

    return LedgerEntry(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'expense').toString().toLowerCase(),
      amount: parsedAmount,
      category: (json['category'] ?? 'General').toString(),
      description: json['description']?.toString(),
      createdAt: parsedDate ?? DateTime.now(),
      syncStatus: (json['sync_status'] ?? 'synced').toString(),
    );
  }

  factory LedgerEntry.fromDbMap(Map<String, Object?> row) {
    final rawAmount = row['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;

    final rawDate = row['created_at']?.toString();
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;

    return LedgerEntry(
      id: (row['id'] ?? '').toString(),
      type: (row['type'] ?? 'expense').toString().toLowerCase(),
      amount: parsedAmount,
      category: (row['category'] ?? 'General').toString(),
      description: row['description']?.toString(),
      createdAt: parsedDate ?? DateTime.now(),
      syncStatus: (row['sync_status'] ?? 'synced').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'type': type,
      'amount': amount,
      'category': category,
      if (description != null && description!.isNotEmpty)
        'description': description,
      'created_at': createdAt.toIso8601String(),
    };
  }

  LedgerEntry copyWith({
    String? id,
    String? type,
    double? amount,
    String? category,
    String? description,
    bool clearDescription = false,
    DateTime? createdAt,
    String? syncStatus,
  }) {
    return LedgerEntry(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      description: clearDescription ? null : (description ?? this.description),
      createdAt: createdAt ?? this.createdAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}
