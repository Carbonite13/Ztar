import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ztar/core/config/app_config.dart';

/// Immutable representation of an authenticated user session.
class UserSession {
  final String userId;
  final String username;
  final String apiToken;

  const UserSession({
    required this.userId,
    required this.username,
    required this.apiToken,
  });
}

/// Manages encrypted session persistence via WebCrypto (IndexedDB)
/// and coordinates native OS Keychain / Google Password Manager autofill.
class CredentialStore {
  final FlutterSecureStorage _secureStorage;

  CredentialStore({FlutterSecureStorage? storage})
      : _secureStorage = storage ??
            const FlutterSecureStorage(
              webOptions: WebOptions(
                dbName: 'ledger_secure_vault',
                publicKey: 'ledger_webcrypto_key',
              ),
            );

  /// Persists the active session token in encrypted browser storage and
  /// notifies the OS Credential Manager to save the username/passcode pair.
  Future<void> saveSession(
    UserSession session, {
    bool commitToDeviceManager = true,
  }) async {
    await Future.wait([
      _secureStorage.write(key: AppConfig.keyUserId, value: session.userId),
      _secureStorage.write(key: AppConfig.keyUsername, value: session.username),
      _secureStorage.write(key: AppConfig.keyApiToken, value: session.apiToken),
    ]);

    if (commitToDeviceManager) {
      // Signals iOS Keychain / Google Password Manager to prompt "Save Password"
      TextInput.finishAutofillContext(shouldSave: true);
    }
  }

  /// Restores the active session on PWA startup, or returns null if logged out.
  Future<UserSession?> restoreSession() async {
    try {
      final values = await Future.wait([
        _secureStorage.read(key: AppConfig.keyUserId),
        _secureStorage.read(key: AppConfig.keyUsername),
        _secureStorage.read(key: AppConfig.keyApiToken),
      ]);

      final userId = values[0];
      final username = values[1];
      final apiToken = values[2];

      if (userId == null ||
          username == null ||
          apiToken == null ||
          apiToken.isEmpty) {
        return null;
      }

      return UserSession(
        userId: userId,
        username: username,
        apiToken: apiToken,
      );
    } catch (_) {
      // Wipe corrupted WebCrypto entries and fall back to login
      await clearSession();
      return null;
    }
  }

  /// Clears active session tokens when switching users without wiping
  /// saved credentials from the OS Password Manager.
  Future<void> clearSession() async {
    TextInput.finishAutofillContext(shouldSave: false);
    await Future.wait([
      _secureStorage.delete(key: AppConfig.keyUserId),
      _secureStorage.delete(key: AppConfig.keyUsername),
      _secureStorage.delete(key: AppConfig.keyApiToken),
    ]);
  }
}
