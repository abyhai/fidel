import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../curriculum/fidel_catalog.dart';
import '../journey/journey_preferences.dart';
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

  static const _databaseVersion = 2;
  // Database upgrades do not rewrite the established learning record formats.
  static const _learningRecordVersion = 1;
  static const _preferencesRecordVersion = 1;
  static const _profiles = 'profiles';
  static const _mastery = 'mastery';
  static const _appPreferences = 'app_preferences';
  static const _learnerPreferences = 'learner_preferences';
  static const _profileIndex = 'profileId';
  static const _maximumInteger = 9007199254740991;
  static const _maximumTimestamp = 8640000000000000;
  static final _glyphs = FidelCatalog.families.expand((f) => f.orders).toSet();
  static final _identifier = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  final web.IDBDatabase _database;
  bool _closed = false;
  StateError? _closedReason;
  List<ChildProfile> _lastProfiles = const [];

  /// Opens schema 2, additively migrating schema 1 without resetting learners.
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
      request = factory.open(databaseName, _databaseVersion);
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
      if (abandoned) {
        request.transaction?.abort();
        return;
      }
      unawaited(
          _upgrade(request, event).catchError((Object error, StackTrace stack) {
        try {
          request.transaction?.abort();
        } catch (_) {
          // A failed request may already have settled the upgrade transaction.
        }
        fail(error, stack);
      }));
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
          await repository._transaction('readwrite', (transaction) async {
        _validateSchema(database, transaction);
        return _journeySnapshot(transaction);
      });
      repository._ensureOpen();
      repository._lastProfiles = List.unmodifiable(snapshot.profiles);
      return repository;
    } catch (_) {
      repository.close();
      rethrow;
    }
  }

  static Future<void> _upgrade(
      web.IDBOpenDBRequest request, web.IDBVersionChangeEvent event) async {
    if ((event.oldVersion != 0 && event.oldVersion != 1) ||
        event.newVersion != _databaseVersion) {
      throw StateError('Unsupported browser storage schema');
    }
    final database = request.result as web.IDBDatabase;
    final transaction = request.transaction!;
    if (event.oldVersion == 0) {
      database.createObjectStore(
          _profiles, web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
      database
          .createObjectStore(
              _mastery,
              web.IDBObjectStoreParameters(
                  keyPath: ['profileId', 'glyph'].jsify()))
          .createIndex(_profileIndex, 'profileId'.toJS,
              web.IDBIndexParameters(unique: false));
    }
    // Store creation and validation share the versionchange transaction. Any
    // exception rolls back the new stores, preserving schema 1 and its records.
    _validateSchema(database, transaction, legacy: true);
    final appStore = database.createObjectStore(
        _appPreferences, web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
    final learnerStore = database.createObjectStore(_learnerPreferences,
        web.IDBObjectStoreParameters(keyPath: 'profileId'.toJS));
    final existing = await _snapshot(transaction);
    await _request(appStore.put({
      'schemaVersion': _preferencesRecordVersion,
      'id': 'app',
      'activeProfileId': null,
      'language': 'en',
      'soundEnabled': true,
      'reduceMotion': false,
      'setupComplete': existing.profiles.isNotEmpty,
    }.jsify()));
    for (final profile in existing.profiles) {
      await _request(learnerStore.put({
        'schemaVersion': _preferencesRecordVersion,
        'profileId': profile.id,
        'companion': 'buna',
      }.jsify()));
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

  /// Every mutation covers all stores, so tabs cannot lose increments or race
  /// a profile deletion. Only requests in this transaction are awaited inside.
  Future<T> _transaction<T>(
    String mode,
    Future<T> Function(web.IDBTransaction transaction) action,
  ) async {
    _ensureOpen();
    final transaction = _database.transaction(
        [_profiles, _mastery, _appPreferences, _learnerPreferences].jsify()!,
        mode);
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

  static void _validateSchema(
      web.IDBDatabase database, web.IDBTransaction transaction,
      {bool legacy = false}) {
    final stores = database.objectStoreNames;
    if (database.version != _databaseVersion ||
        stores.length != (legacy ? 2 : 4) ||
        !stores.contains(_profiles) ||
        !stores.contains(_mastery) ||
        (!legacy &&
            (!stores.contains(_appPreferences) ||
                !stores.contains(_learnerPreferences)))) {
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
    if (!legacy) {
      for (final entry in [
        (_appPreferences, 'id'),
        (_learnerPreferences, 'profileId')
      ]) {
        final store = transaction.objectStore(entry.$1);
        if (store.keyPath.dartify() != entry.$2 ||
            store.autoIncrement != false ||
            store.indexNames.length != 0) {
          throw StateError('Unsupported browser preferences schema');
        }
      }
    }
  }

  static Map<Object?, Object?> _record(Object? value, Set<String> keys,
      {int version = _learningRecordVersion}) {
    if (value is! Map ||
        value.length != keys.length ||
        !value.keys.every(keys.contains) ||
        value['schemaVersion'] != version) {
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

  static AppPreferences _decodeAppPreferences(Object? value) {
    final record = _record(
        value,
        {
          'schemaVersion',
          'id',
          'activeProfileId',
          'language',
          'soundEnabled',
          'reduceMotion',
          'setupComplete',
        },
        version: _preferencesRecordVersion);
    if (record['id'] != 'app') {
      throw const FormatException('Invalid app preferences key');
    }
    record.remove('schemaVersion');
    record.remove('id');
    return AppPreferences.fromJson(record);
  }

  static LearnerPreferences _decodeLearnerPreferences(Object? value) {
    final record = _record(
        value,
        {
          'schemaVersion',
          'profileId',
          'companion',
        },
        version: _preferencesRecordVersion);
    record.remove('schemaVersion');
    return LearnerPreferences.fromJson(record);
  }

  static Future<void> _writeAppPreferences(
      web.IDBTransaction transaction, AppPreferences preferences) async {
    await _request(transaction.objectStore(_appPreferences).put({
          'schemaVersion': _preferencesRecordVersion,
          'id': 'app',
          ...preferences.toJson(),
        }.jsify()));
  }

  static Future<void> _writeLearnerPreferences(
      web.IDBTransaction transaction, LearnerPreferences preferences) async {
    await _request(transaction.objectStore(_learnerPreferences).put({
          'schemaVersion': _preferencesRecordVersion,
          ...preferences.toJson(),
        }.jsify()));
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

  static Future<_Snapshot> _snapshot(web.IDBTransaction transaction) async {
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

  static Future<JourneySnapshot> _journeySnapshot(
      web.IDBTransaction transaction,
      {_Snapshot? learning}) async {
    final existing = learning ?? await _snapshot(transaction);
    final rows = await Future.wait([
      _rows(transaction.objectStore(_appPreferences).getAll()),
      _rows(transaction.objectStore(_learnerPreferences).getAll()),
    ]);
    if (rows[0].length != 1) {
      throw const FormatException('Missing or invalid app preferences');
    }
    var preferences = _decodeAppPreferences(rows[0].single);
    final learnerPreferences = rows[1].map(_decodeLearnerPreferences).toList();
    final ids = existing.profiles.map((profile) => profile.id).toSet();
    if (preferences.activeProfileId != null &&
        !ids.contains(preferences.activeProfileId)) {
      // A valid but removed learner must not be replaced by a sibling. This
      // repair shares the transaction with complete record validation below.
      preferences = preferences.withActiveProfile(null);
      await _writeAppPreferences(transaction, preferences);
    }
    return JourneySnapshot(
      profiles: existing.profiles,
      preferences: preferences,
      learnerPreferences: {
        for (final learner in learnerPreferences) learner.profileId: learner,
      },
    );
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
  Future<JourneySnapshot> loadJourney() async {
    final journey = await _transaction('readwrite', (t) => _journeySnapshot(t));
    _lastProfiles = journey.profiles;
    return journey;
  }

  @override
  Future<List<ChildProfile>> load() async => (await loadJourney()).profiles;

  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) async {
    final journey = await _transaction('readwrite', (t) async {
      final existing = await _journeySnapshot(t);
      if (existing.preferences.setupComplete || existing.profiles.isNotEmpty) {
        throw StateError('Initial setup has already been completed');
      }
      await _request(t.objectStore(_profiles).put({
            'schemaVersion': _learningRecordVersion,
            'id': setup.profile.id,
            'ageBand': setup.profile.ageBand.name,
            'position': 0,
          }.jsify()));
      await _writeLearnerPreferences(
          t,
          LearnerPreferences(
            profileId: setup.profile.id,
            companion: setup.companion,
          ));
      await _writeAppPreferences(
          t,
          AppPreferences(
            activeProfileId: setup.profile.id,
            language: setup.language,
            soundEnabled: setup.soundEnabled,
            reduceMotion: setup.reduceMotion,
            setupComplete: true,
          ));
      return _journeySnapshot(t);
    });
    _lastProfiles = journey.profiles;
    return journey;
  }

  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) =>
      _transaction('readwrite', (t) async {
        final current = await _journeySnapshot(t);
        final next = current.preferences.apply(patch);
        await _writeAppPreferences(t, next);
        return next;
      });

  @override
  Future<AppPreferences> selectActiveProfile(String? profileId) =>
      _transaction('readwrite', (t) async {
        final current = await _journeySnapshot(t);
        if (profileId != null &&
            !current.profiles.any((profile) => profile.id == profileId)) {
          throw const FormatException('Unknown profile');
        }
        final next = current.preferences.withActiveProfile(profileId);
        await _writeAppPreferences(t, next);
        return next;
      });

  @override
  Future<LearnerPreferences> setCompanion(
          String profileId, JourneyCompanion companion) =>
      _transaction('readwrite', (t) async {
        final current = await _journeySnapshot(t);
        if (!current.profiles.any((profile) => profile.id == profileId)) {
          throw const FormatException('Unknown profile');
        }
        final next = LearnerPreferences(
          profileId: profileId,
          companion: companion,
        );
        await _writeLearnerPreferences(t, next);
        return next;
      });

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
      final journey = await _journeySnapshot(t, learning: existing);
      if (!_sameProfiles(existing.profiles, expectedProfiles)) {
        throw StateError(
            'Profiles changed in another tab; reload profiles before saving');
      }
      final retained = replacement.map((p) => p.id).toSet();
      final profileStore = t.objectStore(_profiles);
      final masteryStore = t.objectStore(_mastery);
      final learnerStore = t.objectStore(_learnerPreferences);
      for (final profile in existing.profiles) {
        if (!retained.contains(profile.id)) {
          await _request(profileStore.delete(profile.id.toJS));
          await _request(learnerStore.delete(profile.id.toJS));
        }
      }
      for (final record in existing.mastery) {
        if (!retained.contains(record.profileId)) {
          await _request(
              masteryStore.delete([record.profileId, record.glyph].jsify()));
        }
      }
      var preferences = journey.preferences;
      if (preferences.activeProfileId != null &&
          !retained.contains(preferences.activeProfileId)) {
        preferences = preferences.withActiveProfile(null);
      }
      if (replacement.isNotEmpty && !preferences.setupComplete) {
        preferences = AppPreferences.fromJson({
          ...preferences.toJson(),
          'setupComplete': true,
        });
      }
      if (!identical(preferences, journey.preferences)) {
        await _writeAppPreferences(t, preferences);
      }
      final existingIds =
          existing.profiles.map((profile) => profile.id).toSet();
      for (var position = 0; position < replacement.length; position++) {
        final profile = replacement[position];
        await _request(profileStore.put({
          'schemaVersion': _learningRecordVersion,
          'id': profile.id,
          'ageBand': profile.ageBand.name,
          'position': position,
        }.jsify()));
        if (!existingIds.contains(profile.id)) {
          await _writeLearnerPreferences(
              t, LearnerPreferences(profileId: profile.id));
        }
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
        'schemaVersion': _learningRecordVersion,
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
