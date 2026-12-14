import 'package:flutter/foundation.dart';
import 'package:ztar/data/cache/credential_store.dart';
import 'package:ztar/data/cache/local_cache.dart';
import 'package:ztar/data/network/api_client.dart';

/// Domain models for transactions and notes.
class LedgerEntry {
  final String id;
  final String type; // 'income' or 'expense'
  final double amount;
  final String category;
  final String description;

  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.description,
  });

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    return LedgerEntry(
      id: json['id'].toString(),
      type: json['type'].toString(),
      amount: double.tryParse(json['amount'].toString()) ?? 0.0,
      category: json['category']?.toString() ?? 'General',
      description: json['description']?.toString() ?? '',
    );
  }
}

class NoteEntry {
  final String id;
  final String title;
  final String content;
  final bool isPinned;

  const NoteEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.isPinned,
  });

  factory NoteEntry.fromJson(Map<String, dynamic> json) {
    return NoteEntry(
      id: json['id'].toString(),
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      isPinned: json['is_pinned'] == true,
    );
  }
}

/// Central workflow coordinator decoupling UI from network and storage layers.
class AppController extends ChangeNotifier {
  final ApiClient api;
  final CredentialStore credentials;
  final LocalCache cache;

  UserSession? _session;
  bool _bootstrapping = true;
  bool _syncing = false;
  String? _statusMessage;

  List<LedgerEntry> _transactions = const [];
  List<NoteEntry> _notes = const [];

  AppController({
    required this.api,
    required this.credentials,
    required this.cache,
  });

  UserSession? get session => _session;
  bool get isAuthenticated => _session != null;
  bool get isBootstrapping => _bootstrapping;
  bool get isSyncing => _syncing;
  String? get statusMessage => _statusMessage;

  List<LedgerEntry> get transactions => _transactions;
  List<NoteEntry> get notes => _notes;

  double get totalIncome => _transactions
      .where((e) => e.type == 'income')
      .fold(0.0, (sum, e) => sum + e.amount);

  double get totalExpense => _transactions
      .where((e) => e.type == 'expense')
      .fold(0.0, (sum, e) => sum + e.amount);

  double get netBalance => totalIncome - totalExpense;

  /// Restores saved session on app launch and hydrates from cache before network sync.
  Future<void> initialize() async {
    _bootstrapping = true;
    notifyListeners();

    final restored = await credentials.restoreSession();
    if (restored != null) {
      _session = restored;
      api.setUserToken(restored.apiToken);

      final cached = await cache.readDashboardSnapshot(restored.userId);
      if (cached != null) {
        _applyDashboardPayload(cached);
      }
      _bootstrapping = false;
      notifyListeners();

      await refreshDashboard();
    } else {
      _bootstrapping = false;
      notifyListeners();
    }
  }

  /// Authenticates or registers a user and stores credentials in the OS manager.
  Future<void> authenticate(String username, String passcode) async {
    _statusMessage = null;
    notifyListeners();

    try {
      final res = await api.enterAuth(username: username, passcode: passcode);
      final session = UserSession(
        userId: res['user_id'].toString(),
        username: res['username'].toString(),
        apiToken: res['api_token'].toString(),
      );

      _session = session;
      api.setUserToken(session.apiToken);
      await credentials.saveSession(session, commitToDeviceManager: true);
      notifyListeners();

      await refreshDashboard();
    } on ApiException catch (e) {
      _statusMessage =
          e.statusCode == 401 ? 'Invalid passcode' : 'Connection error';
      notifyListeners();
    } catch (_) {
      _statusMessage = 'Server unreachable';
      notifyListeners();
    }
  }

  /// Pulls latest transactions and notes from the backend.
  Future<void> refreshDashboard() async {
    if (_session == null) return;
    _syncing = true;
    _statusMessage = null;
    notifyListeners();

    try {
      final payload = await api.fetchDashboard();
      _applyDashboardPayload(payload);
      await cache.saveDashboardSnapshot(_session!.userId, payload);
    } catch (_) {
      _statusMessage = 'Offline mode';
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  void _applyDashboardPayload(Map<String, dynamic> payload) {
    final rawTx = (payload['transactions'] as List<dynamic>?) ?? const [];
    final rawNotes = (payload['notes'] as List<dynamic>?) ?? const [];

    _transactions = rawTx
        .map((e) => LedgerEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    _notes = rawNotes
        .map((e) => NoteEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addTransaction({
    required String type,
    required double amount,
    required String category,
    String? description,
  }) async {
    await api.createTransaction(
      type: type,
      amount: amount,
      category: category,
      description: description,
    );
    await refreshDashboard();
  }

  Future<void> removeTransaction(String id) async {
    _transactions = _transactions.where((e) => e.id != id).toList();
    notifyListeners();
    await api.deleteTransaction(id);
    await refreshDashboard();
  }

  Future<void> addNote({
    required String title,
    required String content,
  }) async {
    await api.createNote(title: title, content: content);
    await refreshDashboard();
  }

  Future<void> togglePinNote(NoteEntry note) async {
    await api.patchNote(note.id, {'is_pinned': !note.isPinned});
    await refreshDashboard();
  }

  Future<void> removeNote(String id) async {
    _notes = _notes.where((n) => n.id != id).toList();
    notifyListeners();
    await api.deleteNote(id);
    await refreshDashboard();
  }

  /// Logs out the current user so another user can sign in on the same device.
  Future<void> switchUser() async {
    final currentId = _session?.userId;
    await credentials.clearSession();
    if (currentId != null) {
      await cache.clearSnapshot(currentId);
    }
    api.setUserToken(null);
    _session = null;
    _transactions = const [];
    _notes = const [];
    _statusMessage = null;
    notifyListeners();
  }
}
