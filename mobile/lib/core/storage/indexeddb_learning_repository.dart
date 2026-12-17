import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../curriculum/fidel_catalog.dart';
import '../profiles/child_profile.dart';
import '../profiles/learning_repository.dart';
import '../progress/learning_report.dart';
import '../progress/mastery.dart';

/// Durable browser storage for the same provisional aggregates as native SQLite.
///
/// The old preview's localStorage is deliberately neither read nor modified.
/// Unknown schemas and invalid records fail visibly, without clearing data or
/// falling back to an ephemeral repository.
final class IndexedDbLearningRepository implements LearningRepository {
  IndexedDbLearningRepository._(this._database) {
    _database.onversionchange = ((web.Event _) {
      _invalidate(
          StateError('Browser storage changed; reopen the application'));
    }).toJS;
    _database.onclose = ((web.Event _) {
      _invalidate(StateError('Browser storage connection was closed'));
    }).toJS;
  }

  static const _schemaVersion = 1;
  static const _profiles = 'profiles';
  static const _mastery = 'mastery';
  static const _profileIndex = 'profileId';
  static const _maximumInteger = 9007199254740991;
  static const _maximumTimestamp = 8640000000000000;
  static final _glyphs = FidelCatalog.families.expand((f) => f.orders).toSet();
  static final _identifier = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  final web.IDBDatabase _database;
  bool _closed = false;
  StateError? _closedReason;
  List<ChildProfile> _lastProfiles = const [];

  /// Opens schema 1 without destructive recovery or legacy preview migration.
  static Future<IndexedDbLearningRepository> open({
    String databaseName = 'fidel_kids_learning_v1',
  }) async {
    if (databaseName.isEmpty) {
      throw ArgumentError.value(
          databaseName, 'databaseName', 'Must not be empty');
    }
    final factory = web.window.indexedDB;
    if (factory.isUndefinedOrNull) {
      throw StateError('IndexedDB is unavailable in this browser');
    }

    final opened = Completer<web.IDBDatabase>();
    var abandoned = false;
    void fail(Object error, [StackTrace? stack]) {
      abandoned = true;
      if (!opened.isCompleted) opened.completeError(error, stack);
    }

    // An open request cannot be cancelled. If it is blocked or times out, its
    // eventual connection must still be closed rather than pinning a schema.
    final timeout = Timer(const Duration(seconds: 10), () {
      fail(StateError('Browser storage did not open; close other Fidel tabs'));
    });
    late final web.IDBOpenDBRequest request;
    try {
      request = factory.open(databaseName, _schemaVersion);
    } catch (_) {
      timeout.cancel();
      rethrow;
    }
    void removeHandlers() {
      request.onsuccess = null;
      request.onerror = null;
      request.onupgradeneeded = null;
      request.onblocked = null;
    }

    request.onblocked = ((web.Event _) {
      fail(StateError('Browser storage is blocked; close other Fidel tabs'));
    }).toJS;
    request.onupgradeneeded = ((web.Event rawEvent) {
      final event = rawEvent as web.IDBVersionChangeEvent;
      try {
        if (abandoned) {
          request.transaction?.abort();
          return;
        }
        if (event.oldVersion != 0 || event.newVersion != _schemaVersion) {
          throw StateError('Unsupported browser storage schema');
        }
        final database = request.result as web.IDBDatabase;
        database.createObjectStore(
            _profiles, web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
        database
            .createObjectStore(
                _mastery,
                web.IDBObjectStoreParameters(
                    keyPath: ['profileId', 'glyph'].jsify()))
            .createIndex(_profileIndex, 'profileId'.toJS,
                web.IDBIndexParameters(unique: false));
      } catch (error, stack) {
        request.transaction?.abort();
        fail(error, stack);
      }
    }).toJS;
    request.onsuccess = ((web.Event _) {
      final database = request.result as web.IDBDatabase;
      removeHandlers();
      if (abandoned) {
        database.close();
      } else {
        opened.complete(database);
      }
    }).toJS;
    request.onerror = ((web.Event _) {
      final name = request.error?.name;
      removeHandlers();
      fail(StateError(
          'Browser storage could not open (${name ?? 'unavailable'})'));
    }).toJS;

    late final web.IDBDatabase database;
    try {
      database = await opened.future;
    } finally {
      timeout.cancel();
    }
    final repository = IndexedDbLearningRepository._(database);
    try {
      final snapshot =
          await repository._transaction('readonly', (transaction) async {
        repository._validateSchema(transaction);
        return repository._snapshot(transaction);
      });
      repository._ensureOpen();
      repository._lastProfiles = List.unmodifiable(snapshot.profiles);
      return repository;
    } catch (_) {
      repository.close();
      rethrow;
    }
  }

  void _ensureOpen() {
    if (_closed) {
      throw _closedReason ?? StateError('Browser storage connection is closed');
    }
  }

  void _invalidate(StateError reason) {
    _closedReason = reason;
    close();
  }

  /// Every mutation covers both stores, so tabs cannot lose increments or race
  /// a profile deletion. Only requests in this transaction are awaited inside.
  Future<T> _transaction<T>(
    String mode,
    Future<T> Function(web.IDBTransaction transaction) action,
  ) async {
    _ensureOpen();
    final transaction =
        _database.transaction([_profiles, _mastery].jsify()!, mode);
    final completed = Completer<void>();
    void finish([Object? error]) {
      if (completed.isCompleted) return;
      if (error == null) {
        completed.complete();
      } else {
        completed.completeError(error);
      }
      transaction.oncomplete = null;
      transaction.onabort = null;
    }

    transaction.oncomplete = ((web.Event _) => finish()).toJS;
    transaction.onabort = ((web.Event _) {
      finish(StateError('Browser storage transaction was aborted'));
    }).toJS;
    // Observe errors immediately, including when an individual request fails
    // before its awaited future resumes. Awaiting this value also waits rollback.
    final settled = completed.future.then<Object?>(
      (_) => null,
      onError: (Object error) => error,
    );
    try {
      final result = await action(transaction);
      final error = await settled;
      if (error != null) throw error;
      return result;
    } catch (_) {
      try {
        transaction.abort();
      } catch (_) {
        // A request error may already have aborted the transaction.
      }
      await settled;
      rethrow;
    }
  }

  void _validateSchema(web.IDBTransaction transaction) {
    final stores = _database.objectStoreNames;
    if (_database.version != _schemaVersion ||
        stores.length != 2 ||
        !stores.contains(_profiles) ||
        !stores.contains(_mastery)) {
      throw StateError('Unsupported browser storage schema');
    }
    final profiles = transaction.objectStore(_profiles);
    final mastery = transaction.objectStore(_mastery);
    final masteryKey = mastery.keyPath.dartify();
    if (profiles.keyPath.dartify() != 'id' ||
        profiles.autoIncrement != false ||
        profiles.indexNames.length != 0 ||
        masteryKey is! List ||
        masteryKey.length != 2 ||
        masteryKey[0] != 'profileId' ||
        masteryKey[1] != 'glyph' ||
        mastery.autoIncrement != false ||
        mastery.indexNames.length != 1 ||
        !mastery.indexNames.contains(_profileIndex)) {
      throw StateError('Unsupported browser storage schema');
    }
    final index = mastery.index(_profileIndex);
    if (index.keyPath.dartify() != 'profileId' ||
        index.unique != false ||
        index.multiEntry != false) {
      throw StateError('Unsupported browser storage schema');
    }
  }

  static Map<Object?, Object?> _record(Object? value, Set<String> keys) {
    if (value is! Map ||
        value.length != keys.length ||
        !value.keys.every(keys.contains) ||
        value['schemaVersion'] != _schemaVersion) {
      throw const FormatException('Invalid or unsupported browser record');
    }
    return Map<Object?, Object?>.from(value);
  }

  static int _integer(Object? value, {int minimum = 0}) {
    if (value is! int || value < minimum || value > _maximumInteger) {
      throw const FormatException('Invalid browser record integer');
    }
    return value;
  }

  static _StoredProfile _decodeProfile(Object? value) {
    final record = _record(value, {
      'schemaVersion',
      'id',
      'ageBand',
      'position',
    });
    final profile = ChildProfile.fromJson({
      'id': record['id'],
      'ageBand': record['ageBand'],
    });
    final position = _integer(record['position']);
    if (position >= 8) throw const FormatException('Invalid profile position');
    return _StoredProfile(profile, position);
  }

  static _StoredMastery _decodeMastery(Object? value) {
    final record = _record(value, {
      'schemaVersion',
      'profileId',
      'glyph',
      'attempts',
      'correct',
      'streak',
      'dueMs',
    });
    final profileId = record['profileId'];
    final glyph = record['glyph'];
    if (profileId is! String || !_identifier.hasMatch(profileId)) {
      throw const FormatException('Invalid profile identifier');
    }
    if (glyph is! String || !_glyphs.contains(glyph)) {
      throw const FormatException('Unknown glyph');
    }
    final attempts = _integer(record['attempts'], minimum: 1);
    final correct = _integer(record['correct']);
    final streak = _integer(record['streak']);
    final due = record['dueMs'];
    if (correct > attempts ||
        streak > correct ||
        due is! int ||
        due < -_maximumTimestamp ||
        due > _maximumTimestamp) {
      throw const FormatException('Invalid browser mastery record');
    }
    return _StoredMastery(
      profileId,
      glyph,
      Mastery(
        attempts: attempts,
        correct: correct,
        streak: streak,
        dueAt: DateTime.fromMillisecondsSinceEpoch(due, isUtc: true),
      ),
    );
  }

  /// Resume in the request event so subsequent requests remain in the active
  /// transaction. Errors still bubble to IndexedDB, which rolls back all writes.
  static Future<JSAny?> _request(web.IDBRequest request) {
    final result = Completer<JSAny?>.sync();
    void removeHandlers() {
      request.onsuccess = null;
      request.onerror = null;
    }

    request.onsuccess = ((web.Event _) {
      removeHandlers();
      result.complete(request.result);
    }).toJS;
    request.onerror = ((web.Event _) {
      final name = request.error?.name ?? 'unavailable';
      removeHandlers();
      result
          .completeError(StateError('Browser storage request failed ($name)'));
    }).toJS;
    return result.future;
  }

  static Future<List<Object?>> _rows(web.IDBRequest request) async {
    final rows = (await _request(request)).dartify();
    if (rows is! List) throw const FormatException('Invalid browser records');
    return List<Object?>.of(rows);
  }

  Future<_Snapshot> _snapshot(web.IDBTransaction transaction) async {
    final rows = await Future.wait([
      _rows(transaction.objectStore(_profiles).getAll()),
      _rows(transaction.objectStore(_mastery).getAll()),
    ]);
    final profiles = rows[0].map(_decodeProfile).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    if (profiles.length > 8 ||
        profiles.map((p) => p.profile.id).toSet().length != profiles.length) {
      throw const FormatException('Invalid profile collection');
    }
    for (var position = 0; position < profiles.length; position++) {
      if (profiles[position].position != position) {
        throw const FormatException('Invalid profile ordering');
      }
    }
    final ids = profiles.map((p) => p.profile.id).toSet();
    final mastery = rows[1].map(_decodeMastery).toList();
    if (mastery.any((m) => !ids.contains(m.profileId))) {
      throw const FormatException('Orphaned browser mastery record');
    }
    return _Snapshot(profiles.map((p) => p.profile).toList(), mastery);
  }

  Future<void> _requireProfile(
      web.IDBTransaction transaction, String id) async {
    if (!_identifier.hasMatch(id)) {
      throw const FormatException('Invalid profile identifier');
    }
    final record =
        (await _request(transaction.objectStore(_profiles).get(id.toJS)))
            .dartify();
    if (record == null) throw const FormatException('Unknown profile');
    if (_decodeProfile(record).profile.id != id) {
      throw const FormatException('Invalid profile record');
    }
  }

  static void _requireGlyph(String glyph) {
    if (!_glyphs.contains(glyph)) throw const FormatException('Unknown glyph');
  }

  Future<Mastery> _readMastery(
    web.IDBTransaction transaction,
    String profileId,
    String glyph,
  ) async {
    final record = (await _request(
            transaction.objectStore(_mastery).get([profileId, glyph].jsify())))
        .dartify();
    if (record == null) return const Mastery();
    final stored = _decodeMastery(record);
    if (stored.profileId != profileId || stored.glyph != glyph) {
      throw const FormatException('Invalid mastery key');
    }
    return stored.mastery;
  }

  @override
  Future<List<ChildProfile>> load() async {
    final profiles = await _transaction<List<ChildProfile>>('readonly',
        (web.IDBTransaction t) async {
      final snapshot = await _snapshot(t);
      return List.unmodifiable(snapshot.profiles);
    });
    _lastProfiles = profiles;
    return profiles;
  }

  static bool _sameProfiles(List<ChildProfile> a, List<ChildProfile> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index].id != b[index].id || a[index].ageBand != b[index].ageBand) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    final replacement = List<ChildProfile>.of(profiles);
    final expectedProfiles = _lastProfiles;
    if (replacement.length > 8 ||
        replacement.map((p) => p.id).toSet().length != replacement.length) {
      throw const FormatException('Invalid profile collection');
    }
    await _transaction<void>('readwrite', (web.IDBTransaction t) async {
      final existing = await _snapshot(t);
      if (!_sameProfiles(existing.profiles, expectedProfiles)) {
        throw StateError(
            'Profiles changed in another tab; reload profiles before saving');
      }
      final retained = replacement.map((p) => p.id).toSet();
      final profileStore = t.objectStore(_profiles);
      final masteryStore = t.objectStore(_mastery);
      for (final profile in existing.profiles) {
        if (!retained.contains(profile.id)) {
          await _request(profileStore.delete(profile.id.toJS));
        }
      }
      for (final record in existing.mastery) {
        if (!retained.contains(record.profileId)) {
          await _request(
              masteryStore.delete([record.profileId, record.glyph].jsify()));
        }
      }
      for (var position = 0; position < replacement.length; position++) {
        final profile = replacement[position];
        await _request(profileStore.put({
          'schemaVersion': _schemaVersion,
          'id': profile.id,
          'ageBand': profile.ageBand.name,
          'position': position,
        }.jsify()));
      }
    });
    _lastProfiles = List.unmodifiable(replacement);
  }

  @override
  Future<Mastery> loadMastery(String profileId, String glyph) async {
    _requireGlyph(glyph);
    return _transaction('readonly', (t) async {
      await _requireProfile(t, profileId);
      return _readMastery(t, profileId, glyph);
    });
  }

  @override
  Future<Mastery> recordAttempt(
    String profileId,
    String glyph, {
    required bool correctAnswer,
    required bool assisted,
    required DateTime now,
  }) async {
    _requireGlyph(glyph);
    return _transaction('readwrite', (web.IDBTransaction t) async {
      await _requireProfile(t, profileId);
      final current = await _readMastery(t, profileId, glyph);
      final next = current.record(
        correctAnswer: correctAnswer,
        assisted: assisted,
        now: now,
      );
      final record = {
        'schemaVersion': _schemaVersion,
        'profileId': profileId,
        'glyph': glyph,
        'attempts': next.attempts,
        'correct': next.correct,
        'streak': next.streak,
        'dueMs': next.dueAt!.millisecondsSinceEpoch,
      };
      _decodeMastery(record);
      await _request(t.objectStore(_mastery).put(record.jsify()));
      return next;
    });
  }

  Future<List<_StoredMastery>> _profileMastery(
    web.IDBTransaction transaction,
    String profileId,
  ) async {
    await _requireProfile(transaction, profileId);
    final rows = await _rows(transaction
        .objectStore(_mastery)
        .index(_profileIndex)
        .getAll(profileId.toJS));
    final records = rows.map(_decodeMastery).toList();
    if (records.any((r) => r.profileId != profileId)) {
      throw const FormatException('Invalid mastery key');
    }
    return records;
  }

  @override
  Future<List<String>> dueGlyphs(String profileId, DateTime now) =>
      _transaction('readonly', (t) async {
        final records = (await _profileMastery(t, profileId))
            .where((r) => !r.mastery.dueAt!.isAfter(now))
            .toList()
          ..sort((a, b) {
            final byDate = a.mastery.dueAt!.compareTo(b.mastery.dueAt!);
            return byDate == 0 ? a.glyph.compareTo(b.glyph) : byDate;
          });
        return List.unmodifiable(records.map((r) => r.glyph));
      });

  @override
  Future<LearningReport> learningReport(String profileId, DateTime now) =>
      _transaction('readonly', (t) async {
        final records = (await _profileMastery(t, profileId))
          ..sort((a, b) => a.glyph.compareTo(b.glyph));
        return LearningReport(
            {for (final r in records) r.glyph: r.mastery}, now);
      });

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _database.close();
    _database.onversionchange = null;
    _database.onclose = null;
  }
}

final class _StoredProfile {
  const _StoredProfile(this.profile, this.position);
  final ChildProfile profile;
  final int position;
}

final class _StoredMastery {
  const _StoredMastery(this.profileId, this.glyph, this.mastery);
  final String profileId;
  final String glyph;
  final Mastery mastery;
}

final class _Snapshot {
  const _Snapshot(this.profiles, this.mastery);
  final List<ChildProfile> profiles;
  final List<_StoredMastery> mastery;
}
