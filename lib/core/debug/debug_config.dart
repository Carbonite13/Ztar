import 'package:flutter/foundation.dart';
import 'package:ztar/data/cache/credential_store.dart';

/// Central consolidation point for all development and debugging overrides.
/// Automatically inert in release builds via [kDebugMode].
class DebugConfig {
  DebugConfig._();

  /// Master gate: true only when running in debug/development mode.
  static const bool isDebugActive = kDebugMode;

  /// When true in debug mode, skips the `/auth/enter` network call and
  /// populates a dummy [UserSession] so downstream workflows run normally.
  static const bool _bypassAuthFlag = true;

  /// When true alongside [shouldBypassAuth], automatically authenticates on
  /// app startup without requiring manual submission on the auth modal.
  static const bool _autoLoginOnBootFlag = false;

  /// Default development credentials pre-filled into the auth modal.
  static const String devUsername = 'dev_user';
  static const String devPasscode = '0000';

  /// Effective runtime switches evaluated against [isDebugActive].
  static bool get shouldBypassAuth => isDebugActive && _bypassAuthFlag;
  static bool get shouldAutoLoginOnBoot =>
      shouldBypassAuth && _autoLoginOnBootFlag;

  /// Generates a valid [UserSession] populated with dummy values matching
  /// every field returned by a real `/auth/enter` backend response.
  static UserSession createDummySession({String? usernameOverride}) {
    final resolvedUsername =
        (usernameOverride != null && usernameOverride.trim().isNotEmpty)
            ? usernameOverride.trim()
            : devUsername;

    return UserSession(
      userId: '00000000-0000-4000-8000-000000000001',
      username: resolvedUsername,
      apiToken: 'dev-token-00000000-0000-4000-8000-000000000001',
    );
  }
}
