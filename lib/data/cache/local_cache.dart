import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Alias for JSON key-value maps to keep generic signatures flat and readable.
typedef JsonMap = Map<String, dynamic>;

/// Persists the last known dashboard payload locally for instant startup rendering.
class LocalCache {
  static const String _dashboardSnapshotKey = 'ledger_dashboard_snapshot_v1';
  final FlutterSecureStorage _storage;

  LocalCache({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              webOptions: WebOptions(
                dbName: 'ledger_secure_vault',
                publicKey: 'ledger_webcrypto_key',
              ),
            );

  /// Saves raw dashboard JSON map for the active user.
  Future<void> saveDashboardSnapshot(
    String userId,
    JsonMap payload,
  ) async {
    final scopedKey = '${_dashboardSnapshotKey}_$userId';
    await _storage.write(key: scopedKey, value: jsonEncode(payload));
  }

  /// Reads cached dashboard JSON map if available.
  Future<JsonMap?> readDashboardSnapshot(String userId) async {
    final scopedKey = '${_dashboardSnapshotKey}_$userId';
    final raw = await _storage.read(key: scopedKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is JsonMap) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Removes cached snapshot on explicit logout.
  Future<void> clearSnapshot(String userId) async {
    await _storage.delete(key: '${_dashboardSnapshotKey}_$userId');
  }
}
