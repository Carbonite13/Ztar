import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/modals/auth_modal.dart';
import 'package:ztar/ui/widgets/canvas_header.dart';
import 'package:ztar/ui/widgets/dashboard_background.dart';
import 'package:ztar/ui/widgets/ledger_panel.dart';
import 'package:ztar/ui/widgets/notes_panel.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Root single-page container managing auth gating, layered background,
/// and grouped foreground dashboard components.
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
            body: AuthModal(
              theme: t,
              onSubmit: ctrl.authenticate,
            ),
          );
        }

        return Scaffold(
          backgroundColor: t.canvasBase,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Layer A: Full-screen 3-tier stacked background (Base -> Tiled SVG -> Gradient)
              DashboardBackground(theme: t),

              // Layer B: Grouped foreground dashboard container
              _DashboardComponentGroup(
                theme: t,
                controller: ctrl,
                activeSegment: _activeSegment,
                onSegmentChanged: (index) =>
                    setState(() => _activeSegment = index),
                onOpenComposer: _openComposer,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Enclosing container grouping all interactive dashboard sections on top
/// of [DashboardBackground].
class _DashboardComponentGroup extends StatelessWidget {
  final ThemeSlots theme;
  final AppController controller;
  final int activeSegment;
  final ValueChanged<int> onSegmentChanged;
  final VoidCallback onOpenComposer;

  const _DashboardComponentGroup({
    required this.theme,
    required this.controller,
    required this.activeSegment,
    required this.onSegmentChanged,
    required this.onOpenComposer,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Section 1: Summary & Account Header
                  CanvasHeader(
                    theme: theme,
                    username: controller.session!.username,
                    netBalance: controller.netBalance,
                    totalIncome: controller.totalIncome,
                    totalExpense: controller.totalExpense,
                    syncing: controller.isSyncing,
                    onSwitchUser: () => unawaited(
                      AuthModal.showBlurredOverlay(
                        context,
                        theme: theme,
                        controller: controller,
                      ),
                    ),
                  ),

                  // Section 2: Mode Selector Pills
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Row(
                      children: [
                        PillButton(
                          label: 'LEDGER',
                          theme: theme,
                          isActive: activeSegment == 0,
                          onTap: () => onSegmentChanged(0),
                        ),
                        const SizedBox(width: 10),
                        PillButton(
                          label: 'NOTES',
                          theme: theme,
                          isActive: activeSegment == 1,
                          onTap: () => onSegmentChanged(1),
                        ),
                      ],
                    ),
                  ),

                  // Section 3: Active Content Stream
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: activeSegment == 0
                          ? LedgerPanel(
                              key: const ValueKey('ledger_panel'),
                              theme: theme,
                              entries: controller.transactions,
                              onDelete: controller.removeTransaction,
                            )
                          : NotesPanel(
                              key: const ValueKey('notes_panel'),
                              theme: theme,
                              notes: controller.notes,
                              onTogglePin: controller.togglePinNote,
                              onDelete: controller.removeNote,
                            ),
                    ),
                  ),
                ],
              ),

              // Section 4: Floating Primary Focus CTA Pill
              Positioned(
                right: 20,
                bottom: 24,
                child: PillButton(
                  label: activeSegment == 0 ? 'NEW ENTRY' : 'NEW NOTE',
                  icon: Icons.add,
                  isPrimaryCta: true,
                  theme: theme,
                  onTap: onOpenComposer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
