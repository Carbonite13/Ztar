import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/models/ledger_entry.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Displays the user's chronological income and expense entries.
/// Tapping an entry opens the blurred composer modal to edit it.
class LedgerPanel extends StatelessWidget {
  final ThemeSlots theme;
  final List<LedgerEntry> entries;
  final Future<bool> Function({
    required String id,
    required String type,
    required double amount,
    String category,
    String? description,
  }) onUpdate;
  final Future<void> Function(String id) onDelete;

  const LedgerPanel({
    super.key,
    required this.theme,
    required this.entries,
    required this.onUpdate,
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
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final isIncome = entry.isIncome;
        final amountPrefix = isIncome ? '+' : '-';
        final amountColor =
            isIncome ? theme.indicatorPositive : theme.indicatorNegative;

        return GestureDetector(
          onTap: () => unawaited(
            AddTransactionSheet.showBlurredModal(
              context,
              theme: theme,
              existingEntry: entry,
              onSave: ({
                required String type,
                required double amount,
                String category = 'General',
                String? description,
              }) =>
                  onUpdate(
                id: entry.id,
                type: type,
                amount: amount,
                category: category,
                description: description,
              ),
            ),
          ),
          behavior: HitTestBehavior.opaque,
          child: Container(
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
          ),
        );
      },
    );
  }
}

/// Bottom sheet composer for creating or editing an income/expense entry,
/// styled from [ThemeSlots.expenseModal].
class AddTransactionSheet extends StatefulWidget {
  final ThemeSlots theme;
  final LedgerEntry? existingEntry;
  final Future<bool> Function({
    required String type,
    required double amount,
    String category,
    String? description,
  }) onSave;

  const AddTransactionSheet({
    super.key,
    required this.theme,
    required this.onSave,
    this.existingEntry,
  });

  /// Presents the expense/income entry sheet over a dimmed dashboard backdrop.
  /// Tapping outside the modal container dismisses it cleanly.
  static Future<void> showBlurredModal(
    BuildContext context, {
    required ThemeSlots theme,
    LedgerEntry? existingEntry,
    required Future<bool> Function({
      required String type,
      required double amount,
      String category,
      String? description,
    }) onSave,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss expense entry modal',
      barrierColor: theme.canvasBase.withAlpha(220),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, __) {
        return SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Material(
                color: Colors.transparent,
                child: AddTransactionSheet(
                  theme: theme,
                  existingEntry: existingEntry,
                  onSave: onSave,
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final _amountCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _type = 'expense';
  bool _saving = false;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEntry;
    if (existing != null) {
      _type = existing.type;
      _amountCtrl.text = existing.amount.toStringAsFixed(2);
      _categoryCtrl.text = existing.category;
      _descCtrl.text = existing.description ?? '';
    }
  }

  Future<void> _submit() async {
    if (_saving) return;

    final parsedAmount = double.tryParse(_amountCtrl.text.trim());
    if (parsedAmount == null || parsedAmount <= 0) {
      presentDomainError(
        DomainException.ledger('Enter a valid amount greater than 0.00.'),
      );
      return;
    }

    final rawCategory = _categoryCtrl.text.trim();
    final category = rawCategory.isEmpty ? 'General' : rawCategory;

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
        genericMessage:
            _isEditing ? 'Failed to update entry.' : 'Failed to record entry.',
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

  InputDecoration _modalInputDecoration(
    ExpenseModalConfig cfg,
    String hintText,
  ) {
    final radius = BorderRadius.all(Radius.circular(cfg.inputBorderRadius));
    return InputDecoration(
      hintText: hintText,
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: cfg.inputBorderColor, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: cfg.inputBorderColor, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: cfg.inputFocusedBorderColor, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final cfg = t.expenseModal;
    final headerTitle = _isEditing ? 'EDIT ENTRY' : cfg.titleText.toUpperCase();
    final ctaLabel =
        _saving ? 'SAVING...' : (_isEditing ? 'UPDATE ENTRY' : 'SAVE ENTRY');

    return Container(
      decoration: BoxDecoration(
        color: cfg.backgroundColor,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(cfg.borderRadius),
        ),
        border: Border(
          top: BorderSide(color: cfg.borderColor, width: cfg.borderWidth),
          left: BorderSide(color: cfg.borderColor, width: cfg.borderWidth),
          right: BorderSide(color: cfg.borderColor, width: cfg.borderWidth),
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 3,
                decoration: BoxDecoration(
                  color: cfg.handleColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              headerTitle,
              style: TextStyle(
                color: cfg.titleColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 14),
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
              autofocus: !_isEditing,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              cursorColor: t.textPrimary,
              style: TextStyle(color: t.textPrimary, fontSize: 18),
              decoration: _modalInputDecoration(cfg, 'Amount'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _categoryCtrl,
              cursorColor: t.textPrimary,
              style: TextStyle(color: t.textPrimary),
              decoration: _modalInputDecoration(
                cfg,
                'Category (default: General)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              cursorColor: t.textPrimary,
              style: TextStyle(color: t.textPrimary),
              decoration: _modalInputDecoration(cfg, 'Note (optional)'),
            ),
            const SizedBox(height: 20),
            PillButton(
              label: ctaLabel,
              isPrimaryCta: true,
              theme: t,
              onTap: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
