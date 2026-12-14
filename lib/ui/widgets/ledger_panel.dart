import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Monotonic list of income and expense entries.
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
          'NO ENTRIES RECORDED',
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
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = entries[index];
        final isIncome = item.type == 'income';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: theme.surfacePrimary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.borderHairline),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isIncome
                      ? theme.indicatorPositive
                      : theme.indicatorNegative,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.category,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.description,
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${isIncome ? '+' : '-'}${item.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  color:
                      isIncome ? theme.indicatorPositive : theme.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () => onDelete(item.id),
                child: Icon(
                  Icons.close,
                  size: 16,
                  color: theme.textMuted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Modal bottom sheet for adding a transaction.
class AddTransactionSheet extends StatefulWidget {
  final ThemeSlots theme;
  final Future<void> Function({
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
  String _type = 'expense';
  final _amountCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _saving = false;

  Future<void> _submit() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    final category = _categoryCtrl.text.trim();
    if (amount == null || amount <= 0 || category.isEmpty || _saving) return;

    setState(() => _saving = true);
    await widget.onSave(
      type: _type,
      amount: amount,
      category: category,
      description: _descCtrl.text.trim(),
    );
    if (mounted) Navigator.of(context).pop();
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
            style: TextStyle(color: t.textPrimary, fontSize: 18),
            decoration: InputDecoration(
              hintText: 'Amount',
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
            controller: _categoryCtrl,
            style: TextStyle(color: t.textPrimary),
            decoration: InputDecoration(
              hintText: 'Category',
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
            controller: _descCtrl,
            style: TextStyle(color: t.textPrimary),
            decoration: InputDecoration(
              hintText: 'Note (optional)',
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
            label: _saving ? 'SAVING...' : 'RECORD ENTRY',
            isPrimaryCta: true,
            theme: t,
            onTap: _submit,
          ),
        ],
      ),
    );
  }
}
