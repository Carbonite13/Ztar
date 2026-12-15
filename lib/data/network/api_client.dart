import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ztar/core/config/app_config.dart';
import 'package:ztar/core/errors/domain_error.dart';

typedef JsonMap = Map<String, dynamic>;

class ApiClient {
  final http.Client _client;
  String? _userToken;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  void setUserToken(String? token) {
    _userToken = token;
  }

  Map<String, String> _headers({bool includeToken = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (includeToken && _userToken != null && _userToken!.isNotEmpty) {
      headers['X-User-Token'] = _userToken!;
    }
    return headers;
  }

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  Future<JsonMap> authenticate({
    required String username,
    required String passcode,
  }) async {
    return _send(
      domain: ErrorDomain.auth,
      isAuthEndpoint: true,
      request: () => _client.post(
        _uri('/auth/login'),
        headers: _headers(includeToken: false),
        body: jsonEncode(<String, dynamic>{
          'username': username,
          'passcode': passcode,
        }),
      ),
    );
  }

  Future<JsonMap> fetchDashboard() async {
    return _send(
      domain: ErrorDomain.network,
      request: () => _client.get(
        _uri('/dashboard'),
        headers: _headers(),
      ),
    );
  }

  Future<JsonMap> createTransaction(JsonMap payload) async {
    return _send(
      domain: ErrorDomain.ledger,
      request: () => _client.post(
        _uri('/ledger'),
        headers: _headers(),
        body: jsonEncode(payload),
      ),
    );
  }

  Future<JsonMap> updateTransaction(String id, JsonMap payload) async {
    return _send(
      domain: ErrorDomain.ledger,
      request: () => _client.patch(
        _uri('/ledger/$id'),
        headers: _headers(),
        body: jsonEncode(payload),
      ),
    );
  }

  Future<void> deleteTransaction(String id) async {
    await _send(
      domain: ErrorDomain.ledger,
      request: () => _client.delete(
        _uri('/ledger/$id'),
        headers: _headers(),
      ),
    );
  }

  Future<JsonMap> createNote(JsonMap payload) async {
    return _send(
      domain: ErrorDomain.notes,
      request: () => _client.post(
        _uri('/notes'),
        headers: _headers(),
        body: jsonEncode(payload),
      ),
    );
  }

  Future<JsonMap> updateNote(String id, JsonMap payload) async {
    return _send(
      domain: ErrorDomain.notes,
      request: () => _client.patch(
        _uri('/notes/$id'),
        headers: _headers(),
        body: jsonEncode(payload),
      ),
    );
  }

  Future<JsonMap> updateNotePin(String id, bool pinned) async {
    return updateNote(id, <String, dynamic>{'pinned': pinned});
  }

  Future<void> deleteNote(String id) async {
    await _send(
      domain: ErrorDomain.notes,
      request: () => _client.delete(
        _uri('/notes/$id'),
        headers: _headers(),
      ),
    );
  }

  Future<JsonMap> _send({
    required ErrorDomain domain,
    required Future<http.Response> Function() request,
    bool isAuthEndpoint = false,
  }) async {
    try {
      final response = await request().timeout(AppConfig.connectTimeout);
      final body = response.body.trim();
      final decoded = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
      final map = decoded is JsonMap ? decoded : <String, dynamic>{};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return map;
      }

      final serverDetail = _extractDetail(map);

      if (response.statusCode == 401 || response.statusCode == 403) {
        throw DomainException.auth(
          isAuthEndpoint
              ? (serverDetail ?? 'Invalid username or passcode.')
              : 'Session expired. Please sign in again.',
          title: isAuthEndpoint ? 'LOGIN FAILED' : 'SESSION EXPIRED',
        );
      }

      if (response.statusCode == 400 || response.statusCode == 422) {
        throw DomainException(
          domain: domain,
          title: 'INVALID INPUT',
          userMessage: serverDetail ?? 'Please check your input and try again.',
        );
      }

      if (response.statusCode == 404) {
        throw DomainException(
          domain: domain,
          title: 'NOT FOUND',
          userMessage: serverDetail ?? 'Requested record could not be found.',
        );
      }

      if (response.statusCode == 429) {
        throw DomainException.network(
          'Too many attempts. Wait a moment and retry.',
          title: 'RATE LIMITED',
        );
      }

      if (response.statusCode >= 500) {
        throw DomainException.network(
          'Server is temporarily unavailable. Try again shortly.',
          title: 'SERVER ERROR',
        );
      }

      throw DomainException.from(
        Exception('HTTP ${response.statusCode}'),
        fallbackDomain: domain,
      );
    } on DomainException {
      rethrow;
    } catch (e) {
      throw DomainException.from(e, fallbackDomain: domain);
    }
  }

  String? _extractDetail(JsonMap map) {
    final detail = map['detail'] ?? map['message'] ?? map['error'];
    if (detail is String && detail.trim().isNotEmpty) {
      return detail.trim();
    }
    return null;
  }
}
