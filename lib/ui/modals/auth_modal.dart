import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/ui/widgets/pill_button.dart';
import 'package:ztar/core/debug/debug_config.dart';

/// Minimalist authentication overlay wired to native OS Credential Manager.
class AuthModal extends StatefulWidget {
  final ThemeSlots theme;
  final Future<void> Function(String username, String passcode) onSubmit;

  const AuthModal({
    super.key,
    required this.theme,
    required this.onSubmit,
  });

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
    final username = _usernameController.text.trim();
    final passcode = _passcodeController.text.trim();
    if (username.isEmpty || passcode.isEmpty || _submitting) return;

    setState(() => _submitting = true);
    try {
      await widget.onSubmit(username, passcode);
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

    return Container(
      color: t.canvasBase,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          // AutofillGroup bridges Flutter inputs to iOS Keychain & Android Password Manager
          child: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ztar',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 3.0,
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _usernameController,
                  autofillHints: const [AutofillHints.username],
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Username',
                    hintStyle: TextStyle(color: t.textMuted),
                    filled: true,
                    fillColor: t.surfacePrimary,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: t.borderHairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: t.borderHairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: t.textSecondary),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passcodeController,
                  autofillHints: const [AutofillHints.password],
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _handleEnter(),
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Passcode',
                    hintStyle: TextStyle(color: t.textMuted),
                    filled: true,
                    fillColor: t.surfacePrimary,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: t.borderHairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: t.borderHairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: t.textSecondary),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                PillButton(
                  label: _submitting ? 'VERIFYING...' : 'LOGIN',
                  isPrimaryCta: true,
                  theme: t,
                  onTap: _handleEnter,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
