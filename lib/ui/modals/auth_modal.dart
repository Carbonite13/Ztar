import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:ztar/core/debug/debug_config.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/widgets/auth_animated_background.dart';
import 'package:ztar/ui/widgets/pill_button.dart';

/// Minimalist authentication view wired to native OS Credential Manager.
/// Renders full-screen with a bottom-aligned animated SVG background on initial
/// entry (with a `Continue Offline` skip option), or as a blurred overlay modal
/// when logging in or switching users from the dashboard.
class AuthModal extends StatefulWidget {
  final ThemeSlots theme;
  final Future<bool> Function(String username, String passcode) onSubmit;
  final Future<void> Function()? onContinueOffline;
  final bool isOverlay;

  const AuthModal({
    super.key,
    required this.theme,
    required this.onSubmit,
    this.onContinueOffline,
    this.isOverlay = false,
  });

  /// Presents the login/switch-user modal over a blurred dashboard backdrop.
  /// Clicking or tapping anywhere outside the card dismisses the modal cleanly.
  static Future<void> showBlurredOverlay(
    BuildContext context, {
    required ThemeSlots theme,
    required AppController controller,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss login modal',
      barrierColor: theme.canvasBase.withAlpha(150),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (dialogContext, _, __) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  MediaQuery.of(dialogContext).viewInsets.bottom + 24,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: AuthModal(
                    theme: theme,
                    isOverlay: true,
                    onSubmit: (username, passcode) async {
                      final ok =
                          await controller.authenticate(username, passcode);
                      if (ok && dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                      return ok;
                    },
                  ),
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
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<AuthModal> createState() => _AuthModalState();
}

class _AuthModalState extends State<AuthModal> {
  late final TextEditingController _usernameController;
  late final TextEditingController _passcodeController;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: DebugConfig.shouldBypassAuth ? DebugConfig.devUsername : '',
    );
    _passcodeController = TextEditingController(
      text: DebugConfig.shouldBypassAuth ? DebugConfig.devPasscode : '',
    );
  }

  Future<void> _handleEnter() async {
    if (_submitting) return;

    final username = _usernameController.text.trim();
    final passcode = _passcodeController.text.trim();

    if (username.isEmpty || passcode.isEmpty) {
      presentDomainError(
        DomainException.auth(
          'Enter both username and passcode.',
          title: 'MISSING FIELDS',
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.onSubmit(username, passcode);
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.auth,
        genericMessage: 'Authentication failed. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleContinueOffline() async {
    if (_submitting || widget.onContinueOffline == null) return;
    setState(() => _submitting = true);
    try {
      await widget.onContinueOffline!();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passcodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;

    final formCard = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Container(
        padding: widget.isOverlay ? const EdgeInsets.all(24) : EdgeInsets.zero,
        decoration: widget.isOverlay
            ? BoxDecoration(
                color: t.surfacePrimary,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: t.borderHairline, width: 1),
              )
            : null,
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.isOverlay ? 'SIGN IN / SYNC' : 'LEDGER',
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: widget.isOverlay ? 14 : 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: widget.isOverlay ? 2.2 : 3.0,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _usernameController,
                autofillHints: const [AutofillHints.username],
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                cursorColor: t.textPrimary,
                style: TextStyle(color: t.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Username',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passcodeController,
                autofillHints: const [AutofillHints.password],
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleEnter(),
                cursorColor: t.textPrimary,
                style: TextStyle(color: t.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Passcode',
                ),
              ),
              const SizedBox(height: 20),
              PillButton(
                label: _submitting ? 'VERIFYING...' : 'CONTINUE',
                isPrimaryCta: true,
                theme: t,
                onTap: _handleEnter,
              ),
              if (!widget.isOverlay && widget.onContinueOffline != null) ...[
                const SizedBox(height: 10),
                PillButton(
                  label: 'CONTINUE OFFLINE',
                  isPrimaryCta: false,
                  theme: t,
                  onTap: () => unawaited(_handleContinueOffline()),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (widget.isOverlay) {
      return formCard;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: t.canvasBase),
        AuthAnimatedBackground(theme: t),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Center(child: formCard),
        ),
      ],
    );
  }
}
