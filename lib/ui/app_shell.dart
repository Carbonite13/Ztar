import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/modals/auth_modal.dart';
import 'package:ztar/ui/widgets/canvas_header.dart';
import 'package:ztar/ui/widgets/dashboard_background.dart';
import 'package:ztar/ui/widgets/ledger_panel.dart';
import 'package:ztar/ui/widgets/notes_panel.dart';
import 'package:ztar/ui/notes/note_editor_screen.dart';

/// Root single-page container managing auth gating, layered background,
/// swipeable hidden-tab sections, and context-aware `+` entry creation.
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

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _activeSegment = 0; // 0 = Ledger, 1 = Notes
  bool _showSectionHint = false;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChanged);
  }

  void _handleTabChanged() {
    final nextIndex = _tabController.index;
    if (nextIndex == _activeSegment) return;

    setState(() {
      _activeSegment = nextIndex;
      _showSectionHint = true;
    });

    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 1300), () {
      if (mounted) {
        setState(() => _showSectionHint = false);
      }
    });
  }

  void _openComposer() {
    final t = widget.theme;
    final currentTab = _tabController.index;

    if (currentTab == 0) {
      unawaited(
        AddTransactionSheet.showBlurredModal(
          context,
          theme: t,
          onSave: widget.controller.addTransaction,
        ),
      );
      return;
    }

    unawaited(
      NoteEditorScreen.open(
        context,
        theme: t,
        onCreateNote: widget.controller.addNote,
        onUpdateNote: widget.controller.updateNote,
      ),
    );
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    super.dispose();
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
              onContinueOffline: ctrl.continueOffline,
            ),
          );
        }

        return Scaffold(
          backgroundColor: t.canvasBase,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Layer A: Full-screen 3-tier stacked background
              DashboardBackground(theme: t),

              // Layer B: Grouped foreground dashboard container
              _DashboardComponentGroup(
                theme: t,
                controller: ctrl,
                tabController: _tabController,
                activeSegment: _activeSegment,
                showSectionHint: _showSectionHint,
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
  final TabController tabController;
  final int activeSegment;
  final bool showSectionHint;
  final VoidCallback onOpenComposer;

  const _DashboardComponentGroup({
    required this.theme,
    required this.controller,
    required this.tabController,
    required this.activeSegment,
    required this.showSectionHint,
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
                    hasPendingSync: controller.hasPendingSync,
                    onManualSync: () =>
                        unawaited(controller.syncNow(manual: true)),
                    onSwitchUser: () => unawaited(
                      AuthModal.showBlurredOverlay(
                        context,
                        theme: theme,
                        controller: controller,
                      ),
                    ),
                  ),

                  // Section 2: Swipeable Hidden-Tab Content Stream + Transient Section Hint
                  Expanded(
                    child: Stack(
                      children: [
                        ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: const <PointerDeviceKind>{
                              PointerDeviceKind.touch,
                              PointerDeviceKind.mouse,
                              PointerDeviceKind.trackpad,
                            },
                          ),
                          child: TabBarView(
                            controller: tabController,
                            children: <Widget>[
                              LedgerPanel(
                                key: const ValueKey<String>('ledger_panel'),
                                theme: theme,
                                entries: controller.transactions,
                                onDelete: controller.removeTransaction,
                              ),
                              NotesPanel(
                                key: const ValueKey<String>('notes_panel'),
                                theme: theme,
                                notes: controller.notes,
                                onCreateNote: controller.addNote,
                                onUpdateNote: controller.updateNote,
                                onTogglePin: controller.togglePinNote,
                                onDelete: controller.removeNote,
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          top: 12,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Center(
                              child: AnimatedOpacity(
                                opacity: showSectionHint ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutCubic,
                                child: AnimatedSlide(
                                  offset: showSectionHint
                                      ? Offset.zero
                                      : const Offset(0, -0.25),
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  child: _SectionSwitchHint(
                                    theme: theme,
                                    activeIndex: activeSegment,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Section 3: Context-Aware '+' Action Button
              Positioned(
                right: 20,
                bottom: 24,
                child: _ContextAddButton(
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

/// Minimal monochrome hint badge shown briefly when swiping between Ledger and Notes.
class _SectionSwitchHint extends StatelessWidget {
  final ThemeSlots theme;
  final int activeIndex;

  const _SectionSwitchHint({
    required this.theme,
    required this.activeIndex,
  });

  @override
  Widget build(BuildContext context) {
    final label = activeIndex == 0 ? 'LEDGER' : 'NOTES';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.borderHairline, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDot(isActive: activeIndex == 0),
          const SizedBox(width: 4),
          _buildDot(isActive: activeIndex == 1),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: theme.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot({required bool isActive}) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(
        color: isActive ? theme.textPrimary : theme.textMuted,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Compact circular '+' button that triggers the active tab's entry composer.
class _ContextAddButton extends StatefulWidget {
  final ThemeSlots theme;
  final VoidCallback onTap;

  const _ContextAddButton({
    required this.theme,
    required this.onTap,
  });

  @override
  State<_ContextAddButton> createState() => _ContextAddButtonState();
}

class _ContextAddButtonState extends State<_ContextAddButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: t.ctaFill,
            shape: BoxShape.circle,
            border: Border.all(color: t.borderHairline, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.add,
            size: 24,
            color: t.ctaText,
          ),
        ),
      ),
    );
  }
}
