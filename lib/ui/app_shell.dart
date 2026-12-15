import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/modals/auth_modal.dart';
import 'package:ztar/ui/notes/note_editor_screen.dart';
import 'package:ztar/ui/widgets/canvas_header.dart';
import 'package:ztar/ui/widgets/dashboard_background.dart';
import 'package:ztar/ui/widgets/ledger_panel.dart';
import 'package:ztar/ui/widgets/notes_panel.dart';

/// Root single-page container managing auth gating, layered background,
/// swipeable hidden-tab sections, and tap / slide-up '+' entry creation.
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
  bool _isComposerOpen = false;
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

  Future<void> _openComposer() async {
    if (_isComposerOpen) return;
    _isComposerOpen = true;

    final t = widget.theme;
    final currentTab = _tabController.index;

    try {
      if (currentTab == 0) {
        await AddTransactionSheet.showBlurredModal(
          context,
          theme: t,
          onSave: widget.controller.addTransaction,
        );
      } else {
        await NoteEditorScreen.open(
          context,
          theme: t,
          onCreateNote: widget.controller.addNote,
          onUpdateNote: widget.controller.updateNote,
        );
      }
    } finally {
      _isComposerOpen = false;
    }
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
          resizeToAvoidBottomInset: false,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Layer A: Static pre-rasterized background
              DashboardBackground(theme: t),

              // Layer B: Grouped foreground dashboard container
              _DashboardComponentGroup(
                theme: t,
                controller: ctrl,
                tabController: _tabController,
                activeSegment: _activeSegment,
                showSectionHint: _showSectionHint,
                onOpenComposer: () => unawaited(_openComposer()),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Enclosing container grouping all interactive dashboard sections on top
/// of [DashboardBackground], supporting both tap on '+' and slide-up gestures.
class _DashboardComponentGroup extends StatefulWidget {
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
  State<_DashboardComponentGroup> createState() =>
      _DashboardComponentGroupState();
}

class _DashboardComponentGroupState extends State<_DashboardComponentGroup> {
  static const double _triggerDistance = 64.0;
  static const double _triggerVelocity = -550.0;

  double _directDragDistance = 0.0;
  double _overscrollDistance = 0.0;
  bool _triggeredDuringCurrentDrag = false;

  double get _pullProgress {
    final maxPull = _directDragDistance > _overscrollDistance
        ? _directDragDistance
        : _overscrollDistance;
    return (maxPull / _triggerDistance).clamp(0.0, 1.0);
  }

  void _resetPull() {
    _triggeredDuringCurrentDrag = false;
    if (_directDragDistance != 0.0 || _overscrollDistance != 0.0) {
      setState(() {
        _directDragDistance = 0.0;
        _overscrollDistance = 0.0;
      });
    }
  }

  void _fireComposerOnce() {
    if (_triggeredDuringCurrentDrag) return;
    _triggeredDuringCurrentDrag = true;
    widget.onOpenComposer();
    _resetPull();
  }

  void _handleDirectVerticalUpdate(DragUpdateDetails details) {
    final dy = details.delta.dy;
    if (dy < 0) {
      setState(() {
        _directDragDistance =
            (_directDragDistance + (-dy)).clamp(0.0, _triggerDistance * 1.4);
      });
    } else if (_directDragDistance > 0) {
      setState(() {
        _directDragDistance =
            (_directDragDistance - dy).clamp(0.0, _triggerDistance * 1.4);
      });
    }
  }

  void _handleDirectVerticalEnd(DragEndDetails details) {
    final velocityY = details.velocity.pixelsPerSecond.dy;
    if (_directDragDistance >= _triggerDistance ||
        (_directDragDistance > 16.0 && velocityY <= _triggerVelocity)) {
      _fireComposerOnce();
      return;
    }
    _resetPull();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollEndNotification) {
      if (_overscrollDistance >= _triggerDistance) {
        _fireComposerOnce();
      } else {
        _resetPull();
      }
      return false;
    }

    // Only track intentional active pointer drags at the bottom edge,
    // ignoring ballistic momentum flings (where dragDetails is null).
    if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails == null) return false;
      final excess =
          notification.metrics.pixels - notification.metrics.maxScrollExtent;
      if (excess > 0) {
        setState(() {
          _overscrollDistance = excess.clamp(0.0, _triggerDistance * 1.4);
        });
        if (_overscrollDistance >= _triggerDistance) {
          _fireComposerOnce();
        }
      } else if (_overscrollDistance > 0) {
        setState(() => _overscrollDistance = 0.0);
      }
    } else if (notification is OverscrollNotification) {
      if (notification.dragDetails == null) return false;
      if (notification.overscroll > 0) {
        setState(() {
          _overscrollDistance = (_overscrollDistance + notification.overscroll)
              .clamp(0.0, _triggerDistance * 1.4);
        });
        if (_overscrollDistance >= _triggerDistance) {
          _fireComposerOnce();
        }
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final progress = _pullProgress;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: NotificationListener<ScrollNotification>(
            onNotification: _handleScrollNotification,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragUpdate: _handleDirectVerticalUpdate,
              onVerticalDragEnd: _handleDirectVerticalEnd,
              onVerticalDragCancel: _resetPull,
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Section 1: Summary & Account Header
                      CanvasHeader(
                        theme: theme,
                        username: widget.controller.session!.username,
                        netBalance: widget.controller.netBalance,
                        totalIncome: widget.controller.totalIncome,
                        totalExpense: widget.controller.totalExpense,
                        syncing: widget.controller.isSyncing,
                        hasPendingSync: widget.controller.hasPendingSync,
                        onManualSync: () =>
                            unawaited(widget.controller.syncNow(manual: true)),
                        onSwitchUser: () => unawaited(
                          AuthModal.showBlurredOverlay(
                            context,
                            theme: theme,
                            controller: widget.controller,
                          ),
                        ),
                      ),

                      // Section 2: Swipeable Hidden-Tab Content Stream + Transient Section Hint
                      Expanded(
                        child: Stack(
                          children: [
                            ScrollConfiguration(
                              behavior:
                                  ScrollConfiguration.of(context).copyWith(
                                dragDevices: const <PointerDeviceKind>{
                                  PointerDeviceKind.touch,
                                  PointerDeviceKind.mouse,
                                  PointerDeviceKind.trackpad,
                                },
                              ),
                              child: TabBarView(
                                controller: widget.tabController,
                                children: <Widget>[
                                  LedgerPanel(
                                    key: const ValueKey<String>('ledger_panel'),
                                    theme: theme,
                                    entries: widget.controller.transactions,
                                    onUpdate:
                                        widget.controller.updateTransaction,
                                    onDelete:
                                        widget.controller.removeTransaction,
                                  ),
                                  NotesPanel(
                                    key: const ValueKey<String>('notes_panel'),
                                    theme: theme,
                                    notes: widget.controller.notes,
                                    onCreateNote: widget.controller.addNote,
                                    onUpdateNote: widget.controller.updateNote,
                                    onTogglePin:
                                        widget.controller.togglePinNote,
                                    onDelete: widget.controller.removeNote,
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
                                    opacity: widget.showSectionHint ? 1.0 : 0.0,
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    child: AnimatedSlide(
                                      offset: widget.showSectionHint
                                          ? Offset.zero
                                          : const Offset(0, -0.25),
                                      duration:
                                          const Duration(milliseconds: 200),
                                      curve: Curves.easeOutCubic,
                                      child: _SectionSwitchHint(
                                        theme: theme,
                                        activeIndex: widget.activeSegment,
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

                  // Slide-Up Pull Indicator Pill
                  if (progress > 0.12)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 32 + (progress * 18),
                      child: IgnorePointer(
                        child: Center(
                          child: Opacity(
                            opacity: progress,
                            child: _SlideUpActionHint(
                              theme: theme,
                              activeIndex: widget.activeSegment,
                              ready: progress >= 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Section 3: Context-Aware '+' Action Button (lifts slightly on slide-up)
                  Positioned(
                    right: 20,
                    bottom: 24 + (progress * 10),
                    child: _ContextAddButton(
                      theme: theme,
                      onTap: widget.onOpenComposer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Minimal monochrome pill indicating the slide-up addition action.
class _SlideUpActionHint extends StatelessWidget {
  final ThemeSlots theme;
  final int activeIndex;
  final bool ready;

  const _SlideUpActionHint({
    required this.theme,
    required this.activeIndex,
    required this.ready,
  });

  @override
  Widget build(BuildContext context) {
    final label = activeIndex == 0 ? 'NEW ENTRY' : 'NEW NOTE';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: ready ? theme.pillActiveFill : theme.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: ready ? theme.pillActiveFill : theme.borderHairline,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.keyboard_arrow_up,
            size: 14,
            color: ready ? theme.pillActiveText : theme.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: ready ? theme.pillActiveText : theme.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.6,
            ),
          ),
        ],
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
