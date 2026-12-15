// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:flutter/foundation.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/data/db/local_database.dart';
import 'package:ztar/data/models/ledger_entry.dart';
import 'package:ztar/data/models/note_entry.dart';
import 'package:ztar/data/network/api_client.dart';

enum SyncOutcome {
  synced,
  offlineSkipped,
  unauthenticatedSkipped,
  alreadyInFlight,
  authExpired,
  failed,
}

class SyncResult {
  final SyncOutcome outcome;
  final int pushedCount;
  final DomainException? error;

  const SyncResult({
    required this.outcome,
    this.pushedCount = 0,
    this.error,
  });
}

/// Coordinates two-way synchronization between local SQLite3 and FastAPI.
class SyncEngine {
  final LocalDatabase db;
  final ApiClient api;

  bool _inFlight = false;
  bool _rerunQueued = false;

  SyncEngine({
    required this.db,
    required this.api,
  });

  /// Checks browser network status on Web (defaults to `true` on native targets).
  bool get isNetworkAvailable {
    if (!kIsWeb) return true;
    return html.window.navigator.onLine ?? true;
  }

  /// Pushes pending SQLite3 mutations and pulls fresh server records.
  /// Serializes concurrent calls and queues one follow-up pass if new mutations
  /// arrive while a sync is already running.
  Future<SyncResult> sync({
    required String userId,
    required bool isAuthenticatedServerSession,
    bool pullRemote = true,
  }) async {
    if (!isAuthenticatedServerSession ||
        userId == LocalDatabase.offlineUserId) {
      return const SyncResult(outcome: SyncOutcome.unauthenticatedSkipped);
    }

    if (!isNetworkAvailable) {
      return const SyncResult(outcome: SyncOutcome.offlineSkipped);
    }

    if (_inFlight) {
      _rerunQueued = true;
      return const SyncResult(outcome: SyncOutcome.alreadyInFlight);
    }

    _inFlight = true;
    var totalPushed = 0;

    try {
      do {
        _rerunQueued = false;
        totalPushed += await _pushPendingTransactions(userId);
        totalPushed += await _pushPendingNotes(userId);

        if (pullRemote) {
          await _pullAndMergeDashboard(userId);
        }
      } while (_rerunQueued && isNetworkAvailable);

      return SyncResult(
        outcome: SyncOutcome.synced,
        pushedCount: totalPushed,
      );
    } on DomainException catch (e) {
      if (e.domain == ErrorDomain.auth) {
        return SyncResult(
          outcome: SyncOutcome.authExpired,
          pushedCount: totalPushed,
          error: e,
        );
      }
      return SyncResult(
        outcome: SyncOutcome.failed,
        pushedCount: totalPushed,
        error: e,
      );
    } catch (e) {
      return SyncResult(
        outcome: SyncOutcome.failed,
        pushedCount: totalPushed,
        error: DomainException.from(e, fallbackDomain: ErrorDomain.network),
      );
    } finally {
      _inFlight = false;
    }
  }

  Future<int> _pushPendingTransactions(String userId) async {
    final pending = await db.getPendingTransactions(userId);
    var pushed = 0;

    for (final tx in pending) {
      if (tx.syncStatus == SyncStatus.pendingCreate) {
        final createdMap = await api.createTransaction(<String, dynamic>{
          'type': tx.type,
          'amount': tx.amount,
          'category': tx.category,
          if (tx.description != null && tx.description!.trim().isNotEmpty)
            'description': tx.description!.trim(),
          'created_at': tx.createdAt.toIso8601String(),
        });
        final serverEntry = LedgerEntry.fromJson(createdMap);
        await db.markTransactionSynced(
          localId: tx.id,
          serverEntry: serverEntry,
          userId: userId,
        );
        pushed++;
      } else if (tx.syncStatus == SyncStatus.pendingUpdate) {
        final cleanDescription = tx.description?.trim();
        final updatedMap = await api.updateTransaction(tx.id, <String, dynamic>{
          'type': tx.type,
          'amount': tx.amount,
          'category': tx.category,
          'description':
              (cleanDescription != null && cleanDescription.isNotEmpty)
                  ? cleanDescription
                  : null,
        });
        final serverEntry = updatedMap.isNotEmpty
            ? LedgerEntry.fromJson(updatedMap)
            : LedgerEntry(
                id: tx.id,
                type: tx.type,
                amount: tx.amount,
                category: tx.category,
                description: tx.description,
                createdAt: tx.createdAt,
                syncStatus: SyncStatus.synced,
              );
        await db.markTransactionSynced(
          localId: tx.id,
          serverEntry: serverEntry,
          userId: userId,
        );
        pushed++;
      } else if (tx.syncStatus == SyncStatus.pendingDelete) {
        await api.deleteTransaction(tx.id);
        await db.hardDeleteTransaction(tx.id);
        pushed++;
      }
    }

    return pushed;
  }

  Future<int> _pushPendingNotes(String userId) async {
    final pending = await db.getPendingNotes(userId);
    var pushed = 0;

    for (final note in pending) {
      if (note.syncStatus == SyncStatus.pendingCreate) {
        final createdMap = await api.createNote(<String, dynamic>{
          'title': note.title,
          'content': note.content,
          'pinned': note.isPinned,
        });
        final serverNote = NoteEntry.fromJson(createdMap);
        await db.markNoteSynced(
          localId: note.id,
          serverNote: serverNote,
          userId: userId,
        );
        pushed++;
      } else if (note.syncStatus == SyncStatus.pendingUpdate) {
        final updatedMap = await api.updateNote(note.id, <String, dynamic>{
          'title': note.title,
          'content': note.content,
          'pinned': note.isPinned,
        });
        final serverNote = updatedMap.isNotEmpty
            ? NoteEntry.fromJson(updatedMap)
            : note.copyWith(syncStatus: SyncStatus.synced);
        await db.markNoteSynced(
          localId: note.id,
          serverNote: serverNote,
          userId: userId,
        );
        pushed++;
      }
    }

    return pushed;
  }

  Future<void> _pullAndMergeDashboard(String userId) async {
    final data = await api.fetchDashboard();
    final rawTx = data['transactions'];
    final rawNotes = data['notes'];

    final serverTransactions = rawTx is List
        ? rawTx.whereType<JsonMap>().map(LedgerEntry.fromJson).toList()
        : <LedgerEntry>[];
    final serverNotes = rawNotes is List
        ? rawNotes.whereType<JsonMap>().map(NoteEntry.fromJson).toList()
        : <NoteEntry>[];

    await db.replaceSyncedSnapshot(
      userId: userId,
      serverTransactions: serverTransactions,
      serverNotes: serverNotes,
    );
  }
}
