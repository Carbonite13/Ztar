// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ztar/core/config/app_config.dart';
import 'package:ztar/data/db/local_database.dart';

class UserSession {
  final String userId;
  final String username;
  final String apiToken;
  final bool isOfflineOnly;

  const UserSession({
    required this.userId,
    required this.username,
    required this.apiToken,
    this.isOfflineOnly = false,
  });

  factory UserSession.offline() {
    return const UserSession(
      userId: LocalDatabase.offlineUserId,
      username: 'OFFLINE',
      apiToken: '',
      isOfflineOnly: true,
    );
  }
}

class CredentialStore {
  static const String _keyOfflineMode = 'ledger_auth_offline_mode';
  static const String _keyHasVaultSession = 'ledger_has_vault_session';

  final FlutterSecureStorage _storage;

  CredentialStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              webOptions: WebOptions(
                dbName: 'ledger_secure_vault',
                publicKey: 'ledger_vault_key',
              ),
            );

  Future<void> saveSession(UserSession session) async {
    if (session.isOfflineOnly) {
      await saveOfflineMode();
      return;
    }

    if (kIsWeb) {
      html.window.localStorage.remove(_keyOfflineMode);
      html.window.localStorage[_keyHasVaultSession] = 'true';
    }

    try {
      await _storage.delete(key: _keyOfflineMode);
      await Future.wait(<Future<void>>[
        _storage.write(key: AppConfig.keyApiToken, value: session.apiToken),
        _storage.write(key: AppConfig.keyUsername, value: session.username),
        _storage.write(key: AppConfig.keyUserId, value: session.userId),
      ]);
    } catch (_) {
      await clearSession();
      if (kIsWeb) {
        html.window.localStorage[_keyHasVaultSession] = 'true';
      }
      await Future.wait(<Future<void>>[
        _storage.write(key: AppConfig.keyApiToken, value: session.apiToken),
        _storage.write(key: AppConfig.keyUsername, value: session.username),
        _storage.write(key: AppConfig.keyUserId, value: session.userId),
      ]);
    }
  }

  Future<void> saveOfflineMode() async {
    if (kIsWeb) {
      html.window.localStorage[_keyOfflineMode] = 'true';
      html.window.localStorage.remove(_keyHasVaultSession);
    }
    try {
      await _storage.write(key: _keyOfflineMode, value: 'true');
    } catch (_) {
      // Non-fatal on non-HTTPS LAN contexts; localStorage already persisted flag
    }
  }

  Future<UserSession?> restoreSession() async {
    if (kIsWeb) {
      if (html.window.localStorage[_keyOfflineMode] == 'true') {
        return UserSession.offline();
      }
      // Fast 0ms exit when no WebCrypto vault session was ever stored
      if (html.window.localStorage[_keyHasVaultSession] == 'false') {
        return null;
      }
    }

    try {
      final results = await Future.wait(<Future<String?>>[
        _storage.read(key: AppConfig.keyApiToken),
        _storage.read(key: AppConfig.keyUsername),
        _storage.read(key: AppConfig.keyUserId),
        _storage.read(key: _keyOfflineMode),
      ]);

      final token = results[0];
      final username = results[1];
      final userId = results[2];
      final offlineFlag = results[3];

      if (token != null &&
          token.isNotEmpty &&
          username != null &&
          username.isNotEmpty &&
          userId != null &&
          userId.isNotEmpty) {
        if (kIsWeb) {
          html.window.localStorage[_keyHasVaultSession] = 'true';
        }
        return UserSession(
          userId: userId,
          username: username,
          apiToken: token,
        );
      }

      if (offlineFlag == 'true') {
        if (kIsWeb) {
          html.window.localStorage[_keyOfflineMode] = 'true';
        }
        return UserSession.offline();
      }

      if (kIsWeb) {
        html.window.localStorage[_keyHasVaultSession] = 'false';
      }
      return null;
    } catch (_) {
      await clearSession();
      return null;
    }
  }

  Future<void> clearSession() async {
    if (kIsWeb) {
      html.window.localStorage.remove(_keyOfflineMode);
      html.window.localStorage[_keyHasVaultSession] = 'false';
    }
    try {
      await Future.wait(<Future<void>>[
        _storage.delete(key: AppConfig.keyApiToken),
        _storage.delete(key: AppConfig.keyUsername),
        _storage.delete(key: AppConfig.keyUserId),
        _storage.delete(key: _keyOfflineMode),
      ]);
    } catch (_) {
      // Ignore WebCrypto cleanup errors
    }
  }
}
