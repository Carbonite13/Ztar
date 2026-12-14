import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ztar/core/config/app_config.dart';

/// Alias for JSON key-value maps to keep generic signatures flat and readable.
typedef JsonMap = Map<String, dynamic>;

/// Typed exception surfaced to the workflow controller on HTTP or network failure.
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Central HTTP client communicating with the FastAPI Vercel backend.
class ApiClient {
  final http.Client _client;
  String? _userToken;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  /// Updates the active user token attached to all authenticated requests.
  void setUserToken(String? token) {
    _userToken = token;
  }

  Map<String, String> _headers({bool authenticated = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authenticated && _userToken != null && _userToken!.isNotEmpty) {
      headers['X-User-Token'] = _userToken!;
    }
    return headers;
  }

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  /// Combined login / auto-registration endpoint.
  Future<JsonMap> enterAuth({
    required String username,
    required String passcode,
  }) async {
    final res = await _client
        .post(
          _uri('/auth/enter'),
          headers: _headers(authenticated: false),
          body: jsonEncode(<String, dynamic>{
            'username': username,
            'passcode': passcode,
          }),
        )
        .timeout(AppConfig.connectTimeout);

    return _decodeMap(res);
  }

  /// Fetches consolidated financial summary, transactions, and notes.
  Future<JsonMap> fetchDashboard() async {
    final res = await _client
        .get(_uri('/dashboard'), headers: _headers())
        .timeout(AppConfig.connectTimeout);

    return _decodeMap(res);
  }

  /// Creates a new income or expense record.
  Future<JsonMap> createTransaction({
    required String type,
    required double amount,
    required String category,
    String? description,
  }) async {
    final res = await _client
        .post(
          _uri('/transactions'),
          headers: _headers(),
          body: jsonEncode(<String, dynamic>{
            'type': type,
            'amount': amount,
            'category': category,
            'description': description ?? '',
          }),
        )
        .timeout(AppConfig.connectTimeout);

    return _decodeMap(res);
  }

  /// Deletes a transaction owned by the current user.
  Future<void> deleteTransaction(String id) async {
    final res = await _client
        .delete(_uri('/transactions/$id'), headers: _headers())
        .timeout(AppConfig.connectTimeout);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, 'Failed to delete transaction');
    }
  }

  /// Creates a new note item.
  Future<JsonMap> createNote({
    required String title,
    required String content,
    bool isPinned = false,
  }) async {
    final res = await _client
        .post(
          _uri('/notes'),
          headers: _headers(),
          body: jsonEncode(<String, dynamic>{
            'title': title,
            'content': content,
            'is_pinned': isPinned,
          }),
        )
        .timeout(AppConfig.connectTimeout);

    return _decodeMap(res);
  }

  /// Toggles pin state or edits a note.
  Future<JsonMap> patchNote(
    String id,
    JsonMap updates,
  ) async {
    final res = await _client
        .patch(
          _uri('/notes/$id'),
          headers: _headers(),
          body: jsonEncode(updates),
        )
        .timeout(AppConfig.connectTimeout);

    return _decodeMap(res);
  }

  /// Deletes a note owned by the current user.
  Future<void> deleteNote(String id) async {
    final res = await _client
        .delete(_uri('/notes/$id'), headers: _headers())
        .timeout(AppConfig.connectTimeout);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, 'Failed to delete note');
    }
  }

  JsonMap _decodeMap(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(res.body);
      if (decoded is JsonMap) {
        return decoded;
      }
      throw const ApiException(500, 'Invalid JSON object response');
    }
    throw ApiException(res.statusCode, res.body);
  }
}
