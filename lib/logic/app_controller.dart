// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/data/cache/credential_store.dart';
import 'package:ztar/data/db/local_database.dart';
import 'package:ztar/data/models/ledger_entry.dart';
import 'package:ztar/data/models/note_entry.dart';
import 'package:ztar/data/network/api_client.dart';
import 'package:ztar/logic/sync_engine.dart';
import 'package:ztar/ui/widgets/error_flashcard.dart';

class AppController extends ChangeNotifier with WidgetsBindingObserver {
  final ApiClient api;
  final CredentialStore credentials;
  final LocalDatabase db;
  late final SyncEngine _syncEngine;

  StreamSubscription<html.Event>? _onlineSub;
  final Random _rng = Random();

  AppController({
    required this.api,
    required this.credentials,
    required this.db,
  }) {
    _syncEngine = SyncEngine(db: db, api: api);
    WidgetsBinding.instance.addObserver(this);
    if (kIsWeb) {
      _onlineSub = html.window.onOnline.listen((_) {
        unawaited(syncIfNeeded(manual: false));
      });
    }
  }

  bool isBootstrapping = true;
  bool isSyncing = false;
  bool hasPendingSync = false;
  UserSession? session;

  List<LedgerEntry> transactions = <LedgerEntry>[];
  List<NoteEntry> notes = <NoteEntry>[];

  bool get isAuthenticated => session != null;
  bool get isOfflineGuest => session?.isOfflineOnly ?? false;
  bool get isNetworkAvailable => _syncEngine.isNetworkAvailable;

  double get totalIncome => transactions
      .where((e) => e.isIncome)
      .fold<double>(0.0, (sum, e) => sum + e.amount);

  double get totalExpense => transactions
      .where((e) => e.isExpense)
      .fold<double>(0.0, (sum, e) => sum + e.amount);

  double get netBalance => totalIncome - totalExpense;

  String _generateLocalId(String prefix) {
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final salt = _rng.nextInt(1 << 24).toRadixString(36);
    return '${prefix}_${ts}_$salt';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(syncIfNeeded(manual: false));
    }
  }

  Future<void> initialize() async {
    isBootstrapping = true;
    notifyListeners();

    try {
      await db.init();
      final restored = await credentials.restoreSession();
      if (restored != null) {
        session = restored;
        api.setUserToken(restored.isOfflineOnly ? null : restored.apiToken);
        await _reloadFromSqlite(restored.userId);
        isBootstrapping = false;
        notifyListeners();

        // Automatically sync on app launch if authenticated and online
        if (!restored.isOfflineOnly) {
          unawaited(syncNow(manual: false));
        }
        return;
      }
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.storage,
        genericMessage: 'Could not initialize local database.',
      );
    } finally {
      if (isBootstrapping) {
        isBootstrapping = false;
        notifyListeners();
      }
    }
  }

  /// Skips authentication and opens the dashboard backed purely by local SQLite3.
  Future<void> continueOffline() async {
    try {
      await db.init();
      final offlineSession = UserSession.offline();
      await credentials.saveSession(offlineSession);
      api.setUserToken(null);
      session = offlineSession;

      await _reloadFromSqlite(offlineSession.userId);
      notifyListeners();

      ErrorFlashcard.info(
        'Using local SQLite storage. Sign in anytime to sync.',
        title: 'OFFLINE MODE',
      );
    } catch (e, st) {
      debugPrint('continueOffline failed: $e\n$st');
      presentDomainError(
        DomainException.storage('Offline DB error: $e'),
        fallbackDomain: ErrorDomain.storage,
      );
    }
  }

  /// Authenticates user credentials, migrates any local offline SQLite records
  /// to the account, and triggers an immediate sync.
  Future<bool> authenticate(String username, String passcode) async {
    final cleanUser = username.trim();
    final cleanPass = passcode.trim();

    if (cleanUser.isEmpty || cleanPass.isEmpty) {
      presentDomainError(
        DomainException.auth('Enter both username and passcode.'),
      );
      return false;
    }

    isSyncing = true;
    notifyListeners();

    try {
      final response = await api.authenticate(
        username: cleanUser,
        passcode: cleanPass,
      );

      final userId = (response['user_id'] ?? response['id'])?.toString() ?? '';
      final apiToken =
          (response['api_token'] ?? response['token'])?.toString() ?? '';
      final resolvedName = response['username']?.toString() ?? cleanUser;

      if (userId.isEmpty || apiToken.isEmpty) {
        throw DomainException.auth(
          'Authentication response was incomplete.',
          title: 'LOGIN FAILED',
        );
      }

      await db.init();
      final migratedCount = await db.claimOfflineRecords(userId);

      final nextSession = UserSession(
        userId: userId,
        username: resolvedName,
        apiToken: apiToken,
        isOfflineOnly: false,
      );

      await credentials.saveSession(nextSession);
      session = nextSession;
      api.setUserToken(apiToken);

      await _reloadFromSqlite(userId);
      notifyListeners();

      ErrorFlashcard.success(
        migratedCount > 0
            ? 'Signed in as ${nextSession.username}. Syncing $migratedCount offline item(s)...'
            : 'Signed in as ${nextSession.username}.',
        title: 'LOGIN OK',
      );

      unawaited(syncNow(manual: false));
      return true;
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.auth,
        genericMessage: 'Unable to sign in. Please try again.',
      );
      return false;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  /// Checks whether local SQLite has unsynced mutations and runs background sync
  /// if network is available.
  Future<void> syncIfNeeded({bool manual = false}) async {
    final activeSession = session;
    if (activeSession == null || activeSession.isOfflineOnly) return;

    final unsynced = await db.hasUnsyncedChanges(activeSession.userId);
    hasPendingSync = unsynced;
    notifyListeners();

    if (!unsynced && !manual) return;
    if (!_syncEngine.isNetworkAvailable) return;

    await syncNow(manual: manual);
  }

  /// Runs a full push + pull sync against the server when online.
  Future<void> syncNow({bool manual = true}) async {
    final activeSession = session;
    if (activeSession == null) return;

    if (activeSession.isOfflineOnly) {
      if (manual) {
        ErrorFlashcard.warning(
          'Sign in via the settings icon to sync local records.',
          title: 'OFFLINE ACCOUNT',
        );
      }
      return;
    }

    if (!_syncEngine.isNetworkAvailable) {
      hasPendingSync = await db.hasUnsyncedChanges(activeSession.userId);
      notifyListeners();
      if (manual) {
        ErrorFlashcard.warning(
          'No network connection. Changes remain queued in SQLite.',
          title: 'OFFLINE',
        );
      }
      return;
    }

    isSyncing = true;
    notifyListeners();

    try {
      final result = await _syncEngine.sync(
        userId: activeSession.userId,
        isAuthenticatedServerSession: true,
        pullRemote: true,
      );

      await _reloadFromSqlite(activeSession.userId);

      if (result.outcome == SyncOutcome.authExpired) {
        await _forceSignOutExpiredSession();
        if (result.error != null) {
          presentDomainError(result.error!);
        }
        return;
      }

      if (result.outcome == SyncOutcome.failed && result.error != null) {
        if (manual) {
          presentDomainError(result.error!);
        }
        return;
      }

      if (manual && result.outcome == SyncOutcome.synced) {
        ErrorFlashcard.success(
          result.pushedCount > 0
              ? 'Synced ${result.pushedCount} local change(s).'
              : 'All records up to date.',
          title: 'SYNCED',
        );
      }
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  // Local-First Ledger Mutations + Background Sync Trigger
  Future<bool> addTransaction({
    required String type,
    required double amount,
    required String category,
    String? description,
  }) async {
    final activeSession = session;
    if (activeSession == null) return false;

    if (amount <= 0 || amount.isNaN || amount.isInfinite) {
      presentDomainError(
        DomainException.ledger('Amount must be greater than 0.00.'),
      );
      return false;
    }
    if (category.trim().isEmpty) {
      presentDomainError(
        DomainException.ledger('Category is required.'),
      );
      return false;
    }

    try {
      final localEntry = LedgerEntry(
        id: _generateLocalId('tx'),
        type: type,
        amount: amount,
        category: category.trim(),
        description: (description != null && description.trim().isNotEmpty)
            ? description.trim()
            : null,
        createdAt: DateTime.now(),
        syncStatus: SyncStatus.pendingCreate,
      );

      await db.upsertTransaction(
        localEntry,
        userId: activeSession.userId,
        syncStatus: SyncStatus.pendingCreate,
      );

      await _reloadFromSqlite(activeSession.userId);
      notifyListeners();

      ErrorFlashcard.success('Transaction saved.', title: 'LEDGER');

      // Async background sync check
      unawaited(syncIfNeeded(manual: false));
      return true;
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.ledger,
        genericMessage: 'Could not save ledger entry to local database.',
      );
      return false;
    }
  }

  Future<void> removeTransaction(String id) async {
    final activeSession = session;
    if (activeSession == null) return;

    try {
      await db.markTransactionDeleted(id);
      await _reloadFromSqlite(activeSession.userId);
      notifyListeners();

      ErrorFlashcard.info('Entry deleted.', title: 'LEDGER');

      // Async background sync check
      unawaited(syncIfNeeded(manual: false));
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.ledger,
        genericMessage: 'Could not delete ledger entry.',
      );
    }
  }

  // Local-First Notes Mutations + Background Sync Trigger
  Future<bool> addNote({
    required String title,
    required String content,
  }) async {
    final activeSession = session;
    if (activeSession == null) return false;

    if (title.trim().isEmpty && content.trim().isEmpty) {
      presentDomainError(
        DomainException.notes('Note cannot be empty.'),
      );
      return false;
    }

    try {
      final localNote = NoteEntry(
        id: _generateLocalId('note'),
        title: title.trim(),
        content: content.trim(),
        pinned: false,
        updatedAt: DateTime.now(),
        syncStatus: SyncStatus.pendingCreate,
      );

      await db.upsertNote(
        localNote,
        userId: activeSession.userId,
        syncStatus: SyncStatus.pendingCreate,
      );

      await _reloadFromSqlite(activeSession.userId);
      notifyListeners();

      ErrorFlashcard.success('Note saved.', title: 'NOTES');

      // Async background sync check
      unawaited(syncIfNeeded(manual: false));
      return true;
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Could not save note to local database.',
      );
      return false;
    }
  }

  Future<bool> updateNote({
    required String id,
    required String title,
    required String content,
  }) async {
    final activeSession = session;
    if (activeSession == null) return false;

    final cleanTitle = title.trim();
    final cleanContent = content.trim();
    if (cleanTitle.isEmpty && cleanContent.isEmpty) {
      return false;
    }

    try {
      await db.updateNoteContentLocal(
        id: id,
        title: cleanTitle,
        content: cleanContent,
      );

      await _reloadFromSqlite(activeSession.userId);
      notifyListeners();

      unawaited(syncIfNeeded(manual: false));
      return true;
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Could not update note in local database.',
      );
      return false;
    }
  }

  Future<void> togglePinNote(String id, bool pinned) async {
    final activeSession = session;
    if (activeSession == null) return;

    try {
      await db.updateNotePinLocal(id, pinned);
      await _reloadFromSqlite(activeSession.userId);
      notifyListeners();

      // Async background sync check
      unawaited(syncIfNeeded(manual: false));
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Could not update note pin.',
      );
    }
  }

  Future<void> removeNote(String id) async {
    final activeSession = session;
    if (activeSession == null) return;

    try {
      await db.markNoteDeleted(id);
      await _reloadFromSqlite(activeSession.userId);
      notifyListeners();

      ErrorFlashcard.info('Note deleted.', title: 'NOTES');

      // Async background sync check
      unawaited(syncIfNeeded(manual: false));
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Could not delete note.',
      );
    }
  }

  Future<void> _reloadFromSqlite(String userId) async {
    transactions = await db.getActiveTransactions(userId);
    notes = await db.getActiveNotes(userId);
    hasPendingSync = await db.hasUnsyncedChanges(userId);
  }

  Future<void> _forceSignOutExpiredSession() async {
    await credentials.clearSession();
    api.setUserToken(null);
    session = null;
    transactions = <LedgerEntry>[];
    notes = <NoteEntry>[];
    hasPendingSync = false;
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_onlineSub?.cancel() ?? Future<void>.value());
    super.dispose();
  }
}
