import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/modals/auth_modal.dart';
import 'package:ztar/ui/widgets/canvas_header.dart';
import 'package:ztar/ui/widgets/ledger_panel.dart';
import 'package:ztar/ui/widgets/notes_panel.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Root single-page container managing auth gating, mode switching, and focus CTA.
class AppShell extends StatefulWidget {
  final ThemeSlots theme;
  final AppController controller;

  const AppShell({
    super.key,
    required this.theme,
    required this.controller,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _activeSegment = 0; // 0 = Ledger, 1 = Notes

  void _openComposer() {
    final t = widget.theme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surfacePrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        if (_activeSegment == 0) {
          return AddTransactionSheet(
            theme: t,
            onSave: widget.controller.addTransaction,
          );
        }
        return AddNoteSheet(
          theme: t,
          onSave: widget.controller.addNote,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;

        if (ctrl.isBootstrapping) {
          return Scaffold(
            backgroundColor: t.canvasBase,
            body: Center(
              child: Text(
                'INITIALIZING',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 11,
                  letterSpacing: 2.0,
                ),
              ),
            ),
          );
        }

        if (!ctrl.isAuthenticated) {
          return Scaffold(
            backgroundColor: t.canvasBase,
            body: Stack(
              children: [
                AuthModal(
                  theme: t,
                  onSubmit: ctrl.authenticate,
                ),
                if (ctrl.statusMessage != null)
                  Positioned(
                    bottom: 32,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Text(
                        ctrl.statusMessage!.toUpperCase(),
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: 11,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: t.canvasBase,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CanvasHeader(
                          theme: t,
                          username: ctrl.session!.username,
                          netBalance: ctrl.netBalance,
                          totalIncome: ctrl.totalIncome,
                          totalExpense: ctrl.totalExpense,
                          syncing: ctrl.isSyncing,
                          onSwitchUser: ctrl.switchUser,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                          child: Row(
                            children: [
                              PillButton(
                                label: 'Ztar',
                                theme: t,
                                isActive: _activeSegment == 0,
                                onTap: () => setState(() => _activeSegment = 0),
                              ),
                              const SizedBox(width: 10),
                              PillButton(
                                label: 'NOTES',
                                theme: t,
                                isActive: _activeSegment == 1,
                                onTap: () => setState(() => _activeSegment = 1),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: _activeSegment == 0
                                ? LedgerPanel(
                                    key: const ValueKey('ledger_panel'),
                                    theme: t,
                                    entries: ctrl.transactions,
                                    onDelete: ctrl.removeTransaction,
                                  )
                                : NotesPanel(
                                    key: const ValueKey('notes_panel'),
                                    theme: t,
                                    notes: ctrl.notes,
                                    onTogglePin: ctrl.togglePinNote,
                                    onDelete: ctrl.removeNote,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    // Focus Primary CTA Pill
                    Positioned(
                      right: 20,
                      bottom: 24,
                      child: PillButton(
                        label: _activeSegment == 0 ? 'NEW ENTRY' : 'NEW NOTE',
                        icon: Icons.add,
                        isPrimaryCta: true,
                        theme: t,
                        onTap: _openComposer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
