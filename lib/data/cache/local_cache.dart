import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ztar/data/network/api_client.dart';

/// Encrypted browser storage wrapper for offline dashboard snapshots.
class LocalCache {
  static const String _dashboardSnapshotKey = 'ztar_dashboard_snapshot';

  final FlutterSecureStorage _storage;

  LocalCache({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              webOptions: WebOptions(
                dbName: 'ledger_secure_vault',
                publicKey: 'ledger_vault_key',
              ),
            );

  String _scopedKey(String userId) => '${_dashboardSnapshotKey}_$userId';

  /// Persists the latest transactions and notes snapshot for [userId].
  Future<void> writeDashboardSnapshot(String userId, JsonMap snapshot) async {
    final encoded = jsonEncode(snapshot);
    await _storage.write(
      key: _scopedKey(userId),
      value: encoded,
    );
  }

  /// Reads the cached dashboard snapshot for [userId], self-healing by
  /// clearing corrupted WebCrypto entries if decryption fails.
  Future<JsonMap?> readDashboardSnapshot(String userId) async {
    try {
      final raw = await _storage.read(key: _scopedKey(userId));
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      return decoded is JsonMap ? decoded : null;
    } catch (_) {
      await clearSnapshot(userId);
      return null;
    }
  }

  /// Removes the cached dashboard snapshot for [userId].
  Future<void> clearSnapshot(String userId) async {
    try {
      await _storage.delete(key: _scopedKey(userId));
    } catch (_) {
      // Ignore storage cleanup errors
    }
  }
}
