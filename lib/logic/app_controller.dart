import 'package:flutter/foundation.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/data/cache/credential_store.dart';
import 'package:ztar/data/cache/local_cache.dart';
import 'package:ztar/data/models/ledger_entry.dart';
import 'package:ztar/data/models/note_entry.dart';
import 'package:ztar/data/network/api_client.dart';
import 'package:ztar/ui/widgets/error_flashcard.dart';

class AppController extends ChangeNotifier {
  final ApiClient api;
  final CredentialStore credentials;
  final LocalCache cache;

  AppController({
    required this.api,
    required this.credentials,
    required this.cache,
  });

  bool isBootstrapping = true;
  bool isSyncing = false;
  UserSession? session;

  List<LedgerEntry> transactions = <LedgerEntry>[];
  List<NoteEntry> notes = <NoteEntry>[];

  bool get isAuthenticated => session != null;

  double get totalIncome => transactions
      .where((e) => e.isIncome)
      .fold<double>(0.0, (sum, e) => sum + e.amount);

  double get totalExpense => transactions
      .where((e) => e.isExpense)
      .fold<double>(0.0, (sum, e) => sum + e.amount);

  double get netBalance => totalIncome - totalExpense;

  Future<void> initialize() async {
    isBootstrapping = true;
    notifyListeners();

    try {
      final restored = await credentials.restoreSession();
      if (restored != null) {
        session = restored;
        api.setUserToken(restored.apiToken);
        await _hydrateFromCache(restored.userId);
        isBootstrapping = false;
        notifyListeners();
        await syncDashboard(silent: true);
        return;
      }
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.storage,
        genericMessage: 'Could not restore previous session.',
      );
    } finally {
      if (isBootstrapping) {
        isBootstrapping = false;
        notifyListeners();
      }
    }
  }

  /// Authenticates user credentials, displays login OK or domain error
  /// flashcard, and returns `true` when sign-in succeeds.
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

      final nextSession = UserSession(
        userId: userId,
        username: resolvedName,
        apiToken: apiToken,
      );

      await credentials.saveSession(nextSession);
      session = nextSession;
      api.setUserToken(apiToken);

      await _hydrateFromCache(userId);
      notifyListeners();

      ErrorFlashcard.success(
        'Signed in as ${nextSession.username}.',
        title: 'LOGIN OK',
      );

      await syncDashboard(silent: true);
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

  Future<void> syncDashboard({bool silent = false}) async {
    final activeSession = session;
    if (activeSession == null) return;

    isSyncing = true;
    notifyListeners();

    try {
      final data = await api.fetchDashboard();
      final rawTx = data['transactions'];
      final rawNotes = data['notes'];

      transactions = rawTx is List
          ? rawTx.whereType<JsonMap>().map(LedgerEntry.fromJson).toList()
          : <LedgerEntry>[];
      notes = rawNotes is List
          ? rawNotes.whereType<JsonMap>().map(NoteEntry.fromJson).toList()
          : <NoteEntry>[];

      await _persistCurrentSnapshot(activeSession.userId);
    } on DomainException catch (e) {
      if (e.domain == ErrorDomain.auth) {
        await _forceSignOutExpiredSession();
        presentDomainError(e);
      } else if (!silent) {
        if (transactions.isNotEmpty || notes.isNotEmpty) {
          ErrorFlashcard.warning(
            'Offline — displaying cached records.',
            title: 'SYNC PAUSED',
          );
        } else {
          presentDomainError(e);
        }
      }
    } catch (e) {
      if (!silent) {
        presentDomainError(
          e,
          fallbackDomain: ErrorDomain.network,
          genericMessage: 'Failed to sync dashboard.',
        );
      }
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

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

    isSyncing = true;
    notifyListeners();

    try {
      final createdMap = await api.createTransaction({
        'type': type,
        'amount': amount,
        'category': category.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      });

      final created = LedgerEntry.fromJson(createdMap);
      transactions = <LedgerEntry>[created, ...transactions];
      await _persistCurrentSnapshot(activeSession.userId);
      ErrorFlashcard.success('Transaction added.', title: 'LEDGER');
      return true;
    } on DomainException catch (e) {
      if (e.domain == ErrorDomain.auth) {
        await _forceSignOutExpiredSession();
      }
      presentDomainError(e);
      return false;
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.ledger,
        genericMessage: 'Could not save ledger entry.',
      );
      return false;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> removeTransaction(String id) async {
    final activeSession = session;
    if (activeSession == null) return;

    final previous = List<LedgerEntry>.from(transactions);
    transactions = transactions.where((e) => e.id != id).toList();
    notifyListeners();

    try {
      await api.deleteTransaction(id);
      await _persistCurrentSnapshot(activeSession.userId);
      ErrorFlashcard.info('Entry deleted.', title: 'LEDGER');
    } on DomainException catch (e) {
      transactions = previous;
      notifyListeners();
      if (e.domain == ErrorDomain.auth) {
        await _forceSignOutExpiredSession();
      }
      presentDomainError(e);
    } catch (e) {
      transactions = previous;
      notifyListeners();
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.ledger,
        genericMessage: 'Could not delete ledger entry.',
      );
    }
  }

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

    isSyncing = true;
    notifyListeners();

    try {
      final createdMap = await api.createNote({
        'title': title.trim(),
        'content': content.trim(),
      });

      final created = NoteEntry.fromJson(createdMap);
      notes = <NoteEntry>[created, ...notes];
      await _persistCurrentSnapshot(activeSession.userId);
      ErrorFlashcard.success('Note saved.', title: 'NOTES');
      return true;
    } on DomainException catch (e) {
      if (e.domain == ErrorDomain.auth) {
        await _forceSignOutExpiredSession();
      }
      presentDomainError(e);
      return false;
    } catch (e) {
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Could not save note.',
      );
      return false;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> togglePinNote(String id, bool pinned) async {
    final activeSession = session;
    if (activeSession == null) return;

    final previous = List<NoteEntry>.from(notes);
    notes =
        notes.map((n) => n.id == id ? n.copyWith(pinned: pinned) : n).toList();
    notifyListeners();

    try {
      await api.updateNotePin(id, pinned);
      await _persistCurrentSnapshot(activeSession.userId);
    } on DomainException catch (e) {
      notes = previous;
      notifyListeners();
      if (e.domain == ErrorDomain.auth) {
        await _forceSignOutExpiredSession();
      }
      presentDomainError(e);
    } catch (e) {
      notes = previous;
      notifyListeners();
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

    final previous = List<NoteEntry>.from(notes);
    notes = notes.where((n) => n.id != id).toList();
    notifyListeners();

    try {
      await api.deleteNote(id);
      await _persistCurrentSnapshot(activeSession.userId);
      ErrorFlashcard.info('Note deleted.', title: 'NOTES');
    } on DomainException catch (e) {
      notes = previous;
      notifyListeners();
      if (e.domain == ErrorDomain.auth) {
        await _forceSignOutExpiredSession();
      }
      presentDomainError(e);
    } catch (e) {
      notes = previous;
      notifyListeners();
      presentDomainError(
        e,
        fallbackDomain: ErrorDomain.notes,
        genericMessage: 'Could not delete note.',
      );
    }
  }

  Future<void> _hydrateFromCache(String userId) async {
    try {
      final snapshot = await cache.readDashboardSnapshot(userId);
      if (snapshot == null) return;

      final cachedTx = snapshot['transactions'];
      final cachedNotes = snapshot['notes'];
      transactions = cachedTx is List
          ? cachedTx.whereType<JsonMap>().map(LedgerEntry.fromJson).toList()
          : <LedgerEntry>[];
      notes = cachedNotes is List
          ? cachedNotes.whereType<JsonMap>().map(NoteEntry.fromJson).toList()
          : <NoteEntry>[];
    } catch (_) {
      transactions = <LedgerEntry>[];
      notes = <NoteEntry>[];
    }
  }

  Future<void> _persistCurrentSnapshot(String userId) async {
    try {
      await cache.writeDashboardSnapshot(userId, <String, dynamic>{
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'notes': notes.map((e) => e.toJson()).toList(),
      });
    } catch (_) {
      // Non-fatal cache write failure; memory state remains consistent
    }
  }

  Future<void> _forceSignOutExpiredSession() async {
    await credentials.clearSession();
    api.setUserToken(null);
    session = null;
    transactions = <LedgerEntry>[];
    notes = <NoteEntry>[];
    notifyListeners();
  }
}
