import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/models/ledger_entry.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Displays the user's chronological income and expense entries.
class LedgerPanel extends StatelessWidget {
  final ThemeSlots theme;
  final List<LedgerEntry> entries;
  final Future<void> Function(String id) onDelete;

  const LedgerPanel({
    super.key,
    required this.theme,
    required this.entries,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(
        child: Text(
          'NO LEDGER ENTRIES',
          style: TextStyle(
            color: theme.textMuted,
            fontSize: 11,
            letterSpacing: 1.8,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final isIncome = entry.isIncome;
        final amountPrefix = isIncome ? '+' : '-';
        final amountColor =
            isIncome ? theme.indicatorPositive : theme.indicatorNegative;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: theme.surfacePrimary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.borderHairline, width: 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.category.toUpperCase(),
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.1,
                      ),
                    ),
                    if (entry.description != null &&
                        entry.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.description!,
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$amountPrefix${entry.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  color: amountColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => unawaited(onDelete(entry.id)),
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
        );
      },
    );
  }
}

/// Bottom sheet composer for adding a new income or expense entry.
class AddTransactionSheet extends StatefulWidget {
  final ThemeSlots theme;
  final Future<bool> Function({
    required String type,
    required double amount,
    required String category,
    String? description,
  }) onSave;

  const AddTransactionSheet({
    super.key,
    required this.theme,
    required this.onSave,
  });

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final _amountCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _type = 'expense';
  bool _saving = false;

  Future<void> _submit() async {
    if (_saving) return;

    final parsedAmount = double.tryParse(_amountCtrl.text.trim());
    if (parsedAmount == null || parsedAmount <= 0) {
      presentDomainError(
        DomainException.ledger('Enter a valid amount greater than 0.00.'),
      );
      return;
    }

    final category = _categoryCtrl.text.trim();
    if (category.isEmpty) {
      presentDomainError(
        DomainException.ledger('Category cannot be empty.'),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(
        type: _type,
        amount: parsedAmount,
        category: category,
        description: _descCtrl.text.trim(),
      );
      if (saved && mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.ledger,
        genericMessage: 'Failed to record entry.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _categoryCtrl.dispose();
    _descCtrl.dispose();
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
          Row(
            children: [
              PillButton(
                label: 'EXPENSE',
                theme: t,
                isActive: _type == 'expense',
                onTap: () => setState(() => _type = 'expense'),
              ),
              const SizedBox(width: 10),
              PillButton(
                label: 'INCOME',
                theme: t,
                isActive: _type == 'income',
                onTap: () => setState(() => _type = 'income'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            cursorColor: t.textPrimary,
            style: TextStyle(color: t.textPrimary, fontSize: 18),
            decoration: const InputDecoration(
              hintText: 'Amount',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _categoryCtrl,
            cursorColor: t.textPrimary,
            style: TextStyle(color: t.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Category',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            cursorColor: t.textPrimary,
            style: TextStyle(color: t.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Note (optional)',
            ),
          ),
          const SizedBox(height: 20),
          PillButton(
            label: _saving ? 'SAVING...' : 'SAVE ENTRY',
            isPrimaryCta: true,
            theme: t,
            onTap: _submit,
          ),
        ],
      ),
    );
  }
}
