import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:ztar/data/models/ledger_entry.dart';
import 'package:ztar/data/models/note_entry.dart';

/// Sync states persisted per row in local SQLite3.
class SyncStatus {
  SyncStatus._();

  static const String synced = 'synced';
  static const String pendingCreate = 'pending_create';
  static const String pendingUpdate = 'pending_update';
  static const String pendingDelete = 'pending_delete';
}

/// Local SQLite3 persistence engine (IndexedDB-backed WASM SQLite on Web).
class LocalDatabase {
  static const String _dbName = 'ztar_local.db';
  static const int _dbVersion = 1;
  static const String offlineUserId = 'local_offline';

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    await init();
    return _db!;
  }

  /// Initializes the SQLite3 database factory and opens/creates tables.
  /// Initializes the SQLite3 database factory and opens/creates tables.
  Future<void> init() async {
    if (_db != null && _db!.isOpen) return;

    if (kIsWeb) {
      try {
        databaseFactory = databaseFactoryFfiWeb;
        _db = await _openAppDatabase();
        return;
      } catch (workerError) {
        debugPrint(
          'SQLite Web Worker failed ($workerError); falling back to main-thread WASM.',
        );
        databaseFactory = databaseFactoryFfiWebNoWebWorker;
      }
    }

    _db = await _openAppDatabase();
  }

  Future<Database> _openAppDatabase() {
    return openDatabase(
      _dbName,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE ledger_entries (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            description TEXT,
            created_at TEXT NOT NULL,
            sync_status TEXT NOT NULL DEFAULT 'synced'
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_ledger_user_status
          ON ledger_entries(user_id, sync_status)
        ''');

        await db.execute('''
          CREATE TABLE notes (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            title TEXT NOT NULL,
            content TEXT NOT NULL,
            pinned INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT NOT NULL,
            sync_status TEXT NOT NULL DEFAULT 'synced'
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_notes_user_status
          ON notes(user_id, sync_status)
        ''');
      },
    );
  }

  /// Returns all non-deleted ledger entries for [userId], newest first.
  Future<List<LedgerEntry>> getActiveTransactions(String userId) async {
    final db = await database;
    final rows = await db.query(
      'ledger_entries',
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object>[userId, SyncStatus.pendingDelete],
      orderBy: 'created_at DESC',
    );
    return rows.map(LedgerEntry.fromDbMap).toList();
  }

  /// Updates note title and content in SQLite3 while preserving `pending_create`
  /// if the note has not yet synced to the server.
  Future<void> updateNoteContentLocal({
    required String id,
    required String title,
    required String content,
  }) async {
    final db = await database;
    final existing = await db.query(
      'notes',
      columns: <String>['sync_status'],
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );

    if (existing.isEmpty) return;

    final currentStatus = existing.first['sync_status']?.toString();
    final nextStatus = currentStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    await db.update(
      'notes',
      <String, Object?>{
        'title': title,
        'content': content,
        'updated_at': DateTime.now().toIso8601String(),
        'sync_status': nextStatus,
      },
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Inserts or replaces a ledger entry in SQLite3 with [syncStatus].
  Future<void> upsertTransaction(
    LedgerEntry entry, {
    required String userId,
    required String syncStatus,
  }) async {
    final db = await database;
    await db.insert(
      'ledger_entries',
      <String, Object?>{
        'id': entry.id,
        'user_id': userId,
        'type': entry.type,
        'amount': entry.amount,
        'category': entry.category,
        'description': entry.description,
        'created_at': entry.createdAt.toIso8601String(),
        'sync_status': syncStatus,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes locally if never synced; otherwise queues `pending_delete` for server sync.
  Future<void> markTransactionDeleted(String id) async {
    final db = await database;
    final existing = await db.query(
      'ledger_entries',
      columns: <String>['sync_status'],
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );

    if (existing.isEmpty) return;

    final currentStatus = existing.first['sync_status']?.toString();
    if (currentStatus == SyncStatus.pendingCreate) {
      await db.delete(
        'ledger_entries',
        where: 'id = ?',
        whereArgs: <Object>[id],
      );
    } else {
      await db.update(
        'ledger_entries',
        <String, Object?>{'sync_status': SyncStatus.pendingDelete},
        where: 'id = ?',
        whereArgs: <Object>[id],
      );
    }
  }

  Future<List<LedgerEntry>> getPendingTransactions(String userId) async {
    final db = await database;
    final rows = await db.query(
      'ledger_entries',
      where: 'user_id = ? AND sync_status IN (?, ?, ?)',
      whereArgs: <Object>[
        userId,
        SyncStatus.pendingCreate,
        SyncStatus.pendingUpdate,
        SyncStatus.pendingDelete,
      ],
      orderBy: 'created_at ASC',
    );
    return rows
        .map((row) => LedgerEntry.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  /// Replaces a local temporary entry with the server-confirmed record.
  Future<void> markTransactionSynced({
    required String localId,
    required LedgerEntry serverEntry,
    required String userId,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      if (localId != serverEntry.id) {
        await txn.delete(
          'ledger_entries',
          where: 'id = ?',
          whereArgs: <Object>[localId],
        );
      }
      await txn.insert(
        'ledger_entries',
        <String, Object?>{
          'id': serverEntry.id,
          'user_id': userId,
          'type': serverEntry.type,
          'amount': serverEntry.amount,
          'category': serverEntry.category,
          'description': serverEntry.description,
          'created_at': serverEntry.createdAt.toIso8601String(),
          'sync_status': SyncStatus.synced,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> hardDeleteTransaction(String id) async {
    final db = await database;
    await db.delete(
      'ledger_entries',
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Returns all non-deleted notes for [userId], pinned first then newest.
  Future<List<NoteEntry>> getActiveNotes(String userId) async {
    final db = await database;
    final rows = await db.query(
      'notes',
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object>[userId, SyncStatus.pendingDelete],
      orderBy: 'pinned DESC, updated_at DESC',
    );
    return rows.map(NoteEntry.fromDbMap).toList();
  }

  /// Inserts or replaces a note in SQLite3 with [syncStatus].
  Future<void> upsertNote(
    NoteEntry note, {
    required String userId,
    required String syncStatus,
  }) async {
    final db = await database;
    await db.insert(
      'notes',
      <String, Object?>{
        'id': note.id,
        'user_id': userId,
        'title': note.title,
        'content': note.content,
        'pinned': note.isPinned ? 1 : 0,
        'updated_at': note.updatedAt.toIso8601String(),
        'sync_status': syncStatus,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Updates pin state locally while preserving `pending_create` if unsynced.
  Future<void> updateNotePinLocal(String id, bool pinned) async {
    final db = await database;
    final existing = await db.query(
      'notes',
      columns: <String>['sync_status'],
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );

    if (existing.isEmpty) return;

    final currentStatus = existing.first['sync_status']?.toString();
    final nextStatus = currentStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    await db.update(
      'notes',
      <String, Object?>{
        'pinned': pinned ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
        'sync_status': nextStatus,
      },
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Updates a ledger entry in SQLite3 while preserving `pending_create`
  /// if the record has not yet synced to the server.
  Future<void> updateTransactionLocal({
    required String id,
    required String type,
    required double amount,
    required String category,
    String? description,
  }) async {
    final db = await database;
    final existing = await db.query(
      'ledger_entries',
      columns: <String>['sync_status'],
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );

    if (existing.isEmpty) return;

    final currentStatus = existing.first['sync_status']?.toString();
    final nextStatus = currentStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    await db.update(
      'ledger_entries',
      <String, Object?>{
        'type': type,
        'amount': amount,
        'category': category,
        'description': description,
        'sync_status': nextStatus,
      },
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Deletes locally if never synced; otherwise queues `pending_delete` for server sync.
  Future<void> markNoteDeleted(String id) async {
    final db = await database;
    final existing = await db.query(
      'notes',
      columns: <String>['sync_status'],
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );

    if (existing.isEmpty) return;

    final currentStatus = existing.first['sync_status']?.toString();
    if (currentStatus == SyncStatus.pendingCreate) {
      await db.delete(
        'notes',
        where: 'id = ?',
        whereArgs: <Object>[id],
      );
    } else {
      await db.update(
        'notes',
        <String, Object?>{'sync_status': SyncStatus.pendingDelete},
        where: 'id = ?',
        whereArgs: <Object>[id],
      );
    }
  }

  Future<List<NoteEntry>> getPendingNotes(String userId) async {
    final db = await database;
    final rows = await db.query(
      'notes',
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object>[userId, SyncStatus.synced],
      orderBy: 'updated_at ASC',
    );
    return rows.map(NoteEntry.fromDbMap).toList();
  }

  Future<void> markNoteSynced({
    required String localId,
    required NoteEntry serverNote,
    required String userId,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      if (localId != serverNote.id) {
        await txn.delete(
          'notes',
          where: 'id = ?',
          whereArgs: <Object>[localId],
        );
      }
      await txn.insert(
        'notes',
        <String, Object?>{
          'id': serverNote.id,
          'user_id': userId,
          'title': serverNote.title,
          'content': serverNote.content,
          'pinned': serverNote.isPinned ? 1 : 0,
          'updated_at': serverNote.updatedAt.toIso8601String(),
          'sync_status': SyncStatus.synced,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> hardDeleteNote(String id) async {
    final db = await database;
    await db.delete(
      'notes',
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }

  /// Returns `true` if any local ledger or note rows have unsynced mutations.
  Future<bool> hasUnsyncedChanges(String userId) async {
    final db = await database;
    final txPending = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM ledger_entries WHERE user_id = ? AND sync_status != ?',
            <Object>[userId, SyncStatus.synced],
          ),
        ) ??
        0;
    if (txPending > 0) return true;

    final notePending = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM notes WHERE user_id = ? AND sync_status != ?',
            <Object>[userId, SyncStatus.synced],
          ),
        ) ??
        0;
    return notePending > 0;
  }

  /// Replaces only `synced` rows with fresh server state while preserving
  /// any local `pending_*` mutations that have not yet finished syncing.
  Future<void> replaceSyncedSnapshot({
    required String userId,
    required List<LedgerEntry> serverTransactions,
    required List<NoteEntry> serverNotes,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final pendingTxRows = await txn.query(
        'ledger_entries',
        columns: <String>['id'],
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object>[userId, SyncStatus.synced],
      );
      final pendingTxIds = pendingTxRows.map((r) => r['id'].toString()).toSet();

      await txn.delete(
        'ledger_entries',
        where: 'user_id = ? AND sync_status = ?',
        whereArgs: <Object>[userId, SyncStatus.synced],
      );

      for (final tx in serverTransactions) {
        if (pendingTxIds.contains(tx.id)) continue;
        await txn.insert(
          'ledger_entries',
          <String, Object?>{
            'id': tx.id,
            'user_id': userId,
            'type': tx.type,
            'amount': tx.amount,
            'category': tx.category,
            'description': tx.description,
            'created_at': tx.createdAt.toIso8601String(),
            'sync_status': SyncStatus.synced,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      final pendingNoteRows = await txn.query(
        'notes',
        columns: <String>['id'],
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object>[userId, SyncStatus.synced],
      );
      final pendingNoteIds =
          pendingNoteRows.map((r) => r['id'].toString()).toSet();

      await txn.delete(
        'notes',
        where: 'user_id = ? AND sync_status = ?',
        whereArgs: <Object>[userId, SyncStatus.synced],
      );

      for (final note in serverNotes) {
        if (pendingNoteIds.contains(note.id)) continue;
        await txn.insert(
          'notes',
          <String, Object?>{
            'id': note.id,
            'user_id': userId,
            'title': note.title,
            'content': note.content,
            'pinned': note.isPinned ? 1 : 0,
            'updated_at': note.updatedAt.toIso8601String(),
            'sync_status': SyncStatus.synced,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Reassigns all records created while in `Continue Offline` mode to
  /// [targetUserId] and queues them as `pending_create` for immediate upload.
  Future<int> claimOfflineRecords(String targetUserId) async {
    if (targetUserId == offlineUserId) return 0;
    final db = await database;
    var migratedCount = 0;

    await db.transaction((txn) async {
      migratedCount += await txn.update(
        'ledger_entries',
        <String, Object?>{
          'user_id': targetUserId,
          'sync_status': SyncStatus.pendingCreate,
        },
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object>[offlineUserId, SyncStatus.pendingDelete],
      );

      await txn.delete(
        'ledger_entries',
        where: 'user_id = ? AND sync_status = ?',
        whereArgs: <Object>[offlineUserId, SyncStatus.pendingDelete],
      );

      migratedCount += await txn.update(
        'notes',
        <String, Object?>{
          'user_id': targetUserId,
          'sync_status': SyncStatus.pendingCreate,
        },
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object>[offlineUserId, SyncStatus.pendingDelete],
      );

      await txn.delete(
        'notes',
        where: 'user_id = ? AND sync_status = ?',
        whereArgs: <Object>[offlineUserId, SyncStatus.pendingDelete],
      );
    });

    return migratedCount;
  }
}
