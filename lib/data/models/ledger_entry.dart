/// Typed ledger transaction model used across [AppController] and [LedgerPanel].
class LedgerEntry {
  final String id;
  final String type; // 'income' | 'expense'
  final double amount;
  final String category;
  final String? description;
  final DateTime createdAt;

  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.description,
    required this.createdAt,
  });

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';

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
}
