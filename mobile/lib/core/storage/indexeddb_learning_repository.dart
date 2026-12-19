import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import 'package:web/web.dart' as web;

import '../curriculum/fidel_catalog.dart';
import '../games/life_play.dart';
import '../games/life_play_rewards.dart';
import '../journey/journey_preferences.dart';
import '../learning/durable_evidence.dart';
import '../learning/evidence_commit_contract.dart';
import '../learning/learning_evidence.dart';
import '../learning/learning_evidence_repository.dart';
import '../profiles/child_profile.dart';
import '../profiles/learning_repository.dart';
import '../profiles/learning_archive.dart';
import '../progress/learning_report.dart';
import '../progress/mastery.dart';

/// Durable browser storage for the same provisional aggregates as native SQLite.
///
/// The old preview's localStorage is deliberately neither read nor modified.
/// Unknown schemas and invalid records fail visibly, without clearing data or
/// falling back to an ephemeral repository.
final class IndexedDbLearningRepository
    implements
        LearningRepository,
        LearningEvidenceRepository,
        LearningArchiveRepository,
        LifePlayRewardRepository {
  IndexedDbLearningRepository._(this._database, this._clock) {
    _database.onversionchange = ((web.Event _) {
      _invalidate(
          StateError('Browser storage changed; reopen the application'));
    }).toJS;
    _database.onclose = ((web.Event _) {
      _invalidate(StateError('Browser storage connection was closed'));
    }).toJS;
  }

  static const _databaseVersion = 3;
  // Database upgrades do not rewrite the established learning record formats.
  static const _learningRecordVersion = 1;
  static const _preferencesRecordVersion = 1;
  static const _profiles = 'profiles';
  static const _mastery = 'mastery';
  static const _appPreferences = 'app_preferences';
  static const _learnerPreferences = 'learner_preferences';
  static const _evidenceMeta = 'evidence_meta';
  static const _learnerIncarnations = 'learner_incarnations';
  static const _learningSessions = 'learning_sessions';
  static const _learningSummaries = 'learning_summaries';
  static const _expiryIndex = 'expiresAtMs';
  static const _profileIndex = 'profileId';
  static const _maximumInteger = 9007199254740991;
  static const _maximumTimestamp = 8640000000000000;
  static final _glyphs = FidelCatalog.families.expand((f) => f.orders).toSet();
  static final _identifier = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  final web.IDBDatabase _database;
  final DateTime Function() _clock;
  bool _closed = false;
  StateError? _closedReason;
  List<ChildProfile> _lastProfiles = const [];

  /// Opens schema 3, additively migrating old schemas without resetting learners.
  static Future<IndexedDbLearningRepository> open({
    String databaseName = 'fidel_kids_learning_v1',
    DateTime Function()? clock,
  }) async {
    if (databaseName.isEmpty) {
      throw ArgumentError.value(
          databaseName, 'databaseName', 'Must not be empty');
    }
    final factory = web.window.indexedDB;
    final evidenceClock = clock ?? DateTime.now;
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
      unawaited(_upgrade(request, event, evidenceClock)
          .catchError((Object error, StackTrace stack) {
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
    final repository = IndexedDbLearningRepository._(database, evidenceClock);
    try {
      final snapshot =
          await repository._transaction('readwrite', (transaction) async {
        _validateSchema(database, transaction);
        final journey = await _journeySnapshot(transaction);
        await repository._validateEvidence(transaction, journey.profiles);
        return journey;
      }, maintainEvidence: false);
      // Restored history is pruned before this connection is exposed. Each
      // batch commits independently, so a later rejected command cannot undo it.
      while (await repository._maintainEvidence() != 0) {}
      repository._ensureOpen();
      repository._lastProfiles = List.unmodifiable(snapshot.profiles);
      return repository;
    } catch (_) {
      repository.close();
      rethrow;
    }
  }

  static Future<void> _upgrade(web.IDBOpenDBRequest request,
      web.IDBVersionChangeEvent event, DateTime Function() clock) async {
    if ((event.oldVersion != 0 &&
            event.oldVersion != 1 &&
            event.oldVersion != 2) ||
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
    // Validate every inherited record before adding evidence. Any exception
    // aborts this versionchange transaction, preserving the old schema and rows.
    if (event.oldVersion < 2) {
      _validateSchema(database, transaction, legacy: true);
      final existing = await _snapshot(transaction);
      final appStore = database.createObjectStore(
          _appPreferences, web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
      final learnerStore = database.createObjectStore(_learnerPreferences,
          web.IDBObjectStoreParameters(keyPath: 'profileId'.toJS));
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
    } else {
      _validateSchema(database, transaction, beforeEvidence: true);
    }
    final journey = await _journeySnapshot(transaction);
    database.createObjectStore(
        _evidenceMeta, web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
    database.createObjectStore(_learnerIncarnations,
        web.IDBObjectStoreParameters(keyPath: 'profileId'.toJS));
    database
        .createObjectStore(
            _learningSessions, web.IDBObjectStoreParameters(keyPath: 'id'.toJS))
        .createIndex(_profileIndex, 'profileId'.toJS,
            web.IDBIndexParameters(unique: false));
    transaction.objectStore(_learningSessions).createIndex(
        _expiryIndex, _expiryIndex.toJS, web.IDBIndexParameters(unique: false));
    database.createObjectStore(_learningSummaries,
        web.IDBObjectStoreParameters(keyPath: 'profileId'.toJS));
    await _initializeEvidence(transaction, journey.profiles, clock());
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
    Future<T> Function(web.IDBTransaction transaction) action, {
    bool maintainEvidence = true,
  }) async {
    _ensureOpen();
    if (maintainEvidence) await _maintainEvidence();
    final transaction = _database.transaction(
        [
          _profiles,
          _mastery,
          _appPreferences,
          _learnerPreferences,
          _evidenceMeta,
          _learnerIncarnations,
          _learningSessions,
          _learningSummaries,
        ].jsify()!,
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
      {bool legacy = false, bool beforeEvidence = false}) {
    final stores = database.objectStoreNames;
    if (database.version != _databaseVersion ||
        stores.length != (legacy ? 2 : (beforeEvidence ? 4 : 8)) ||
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
    if (!legacy && !beforeEvidence) {
      for (final entry in [
        (_evidenceMeta, 'id'),
        (_learnerIncarnations, 'profileId'),
        (_learningSessions, 'id'),
        (_learningSummaries, 'profileId'),
      ]) {
        if (!stores.contains(entry.$1)) {
          throw StateError('Missing browser evidence store');
        }
        final store = transaction.objectStore(entry.$1);
        if (store.keyPath.dartify() != entry.$2 ||
            store.autoIncrement != false ||
            store.indexNames.length !=
                (entry.$1 == _learningSessions ? 2 : 0)) {
          throw StateError('Unsupported browser evidence schema');
        }
      }
      final sessions = transaction.objectStore(_learningSessions);
      for (final name in [_profileIndex, _expiryIndex]) {
        if (!sessions.indexNames.contains(name)) {
          throw StateError('Missing browser evidence index');
        }
        final index = sessions.index(name);
        if (index.keyPath.dartify() != name ||
            index.unique != false ||
            index.multiEntry != false) {
          throw StateError('Unsupported browser evidence index');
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

  static List<ChildProfile> _profileCollection(List<Object?> rows) {
    final profiles = rows.map(_decodeProfile).toList()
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
    return profiles.map((p) => p.profile).toList();
  }

  static Future<_Snapshot> _snapshot(web.IDBTransaction transaction) async {
    final rows = await Future.wait([
      _rows(transaction.objectStore(_profiles).getAll()),
      _rows(transaction.objectStore(_mastery).getAll()),
    ]);
    final profiles = _profileCollection(rows[0]);
    final ids = profiles.map((p) => p.id).toSet();
    final mastery = rows[1].map(_decodeMastery).toList();
    if (mastery.any((m) => !ids.contains(m.profileId))) {
      throw const FormatException('Orphaned browser mastery record');
    }
    return _Snapshot(profiles, mastery);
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

  static Map<String, Object?> _evidenceObject(Object? value) {
    if (value is! Map || !value.keys.every((key) => key is String)) {
      throw const FormatException('Invalid browser evidence object');
    }
    return Map<String, Object?>.from(value);
  }

  static Map<String, Object?> _evidenceRecord(Object? value, Set<String> keys) {
    final record = _evidenceObject(value);
    if (record.length != keys.length ||
        !record.keys.every(keys.contains) ||
        record['schemaVersion'] is! String ||
        record['schemaVersion'] != '1') {
      throw const FormatException(
          'Invalid or unsupported browser evidence row');
    }
    return record;
  }

  static Future<EvidenceMetadata> _readEvidenceMetadata(
      web.IDBTransaction transaction) async {
    final rows = await _rows(transaction.objectStore(_evidenceMeta).getAll());
    if (rows.length != 1) {
      throw const FormatException(
          'Missing or invalid browser evidence metadata');
    }
    return EvidenceMetadata.fromJson(_evidenceObject(rows.single));
  }

  static Future<void> _writeEvidenceMetadata(
      web.IDBTransaction transaction, EvidenceMetadata metadata) async {
    await _request(
        transaction.objectStore(_evidenceMeta).put(metadata.toJson().jsify()));
  }

  static Future<void> _initializeEvidence(web.IDBTransaction transaction,
      List<ChildProfile> profiles, DateTime now) async {
    final random = Random.secure();
    var metadata = EvidenceMetadata(
        databaseNonce: List.generate(16,
                (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
            .join(),
        observedNow: now.toUtc());
    for (final profile in profiles) {
      metadata = metadata.allocateLearner();
      final incarnation = EvidenceLearnerIncarnation(
          profileId: profile.id, generation: metadata.lastLearnerGeneration);
      await _request(transaction
          .objectStore(_learnerIncarnations)
          .put(incarnation.toJson().jsify()));
    }
    await _writeEvidenceMetadata(transaction, metadata);
  }

  static Future<EvidenceLearnerIncarnation> _requireEvidenceLearner(
      web.IDBTransaction transaction, String profileId) async {
    if (!_identifier.hasMatch(profileId)) {
      throw const FormatException('Invalid evidence learner identifier');
    }
    final raw = (await _request(
            transaction.objectStore(_learnerIncarnations).get(profileId.toJS)))
        .dartify();
    if (raw == null) throw EvidenceLearnerMissing();
    final incarnation =
        EvidenceLearnerIncarnation.fromJson(_evidenceObject(raw));
    final profile =
        (await _request(transaction.objectStore(_profiles).get(profileId.toJS)))
            .dartify();
    if (profile == null) throw EvidenceLearnerMissing();
    if (_decodeProfile(profile).profile.id != profileId ||
        incarnation.profileId != profileId) {
      throw const FormatException('Invalid evidence learner binding');
    }
    return incarnation;
  }

  static Future<void> _synchronizeEvidenceLearners(
      web.IDBTransaction transaction, List<ChildProfile> profiles) async {
    var metadata = await _readEvidenceMetadata(transaction);
    final rows =
        await _rows(transaction.objectStore(_learnerIncarnations).getAll());
    final existing = rows
        .map((row) => EvidenceLearnerIncarnation.fromJson(_evidenceObject(row)))
        .toList();
    final retained = profiles.map((profile) => profile.id).toSet();
    for (final incarnation in existing) {
      if (!retained.contains(incarnation.profileId)) {
        final sessions = await _rows(transaction
            .objectStore(_learningSessions)
            .index(_profileIndex)
            .getAll(incarnation.profileId.toJS));
        for (final row in sessions) {
          final stored = _StoredEvidence.fromRecord(row);
          if (stored.profileId != incarnation.profileId) {
            throw const FormatException('Invalid evidence cascade index');
          }
          await _request(transaction
              .objectStore(_learningSessions)
              .delete(stored.id.toJS));
        }
        await _request(transaction
            .objectStore(_learningSummaries)
            .delete(incarnation.profileId.toJS));
        await _request(transaction
            .objectStore(_learnerIncarnations)
            .delete(incarnation.profileId.toJS));
      }
    }
    final existingIds = existing.map((row) => row.profileId).toSet();
    for (final profile in profiles) {
      if (!existingIds.contains(profile.id)) {
        metadata = metadata.allocateLearner();
        final incarnation = EvidenceLearnerIncarnation(
            profileId: profile.id, generation: metadata.lastLearnerGeneration);
        await _request(transaction
            .objectStore(_learnerIncarnations)
            .put(incarnation.toJson().jsify()));
      }
    }
    await _writeEvidenceMetadata(transaction, metadata);
  }

  static LearnerEvidenceSummary _decodeEvidenceSummary(Object? value) {
    final row =
        _evidenceRecord(value, {'schemaVersion', 'profileId', 'payload'});
    final summary =
        LearnerEvidenceSummary.fromJson(_evidenceObject(row['payload']));
    if (summary.learnerId != row['profileId']) {
      throw const FormatException('Invalid browser summary learner key');
    }
    return summary;
  }

  static Future<LearnerEvidenceSummary> _readEvidenceSummary(
      web.IDBTransaction transaction, String profileId) async {
    final raw = (await _request(
            transaction.objectStore(_learningSummaries).get(profileId.toJS)))
        .dartify();
    return raw == null
        ? LearnerEvidenceSummary(learnerId: profileId)
        : _decodeEvidenceSummary(raw);
  }

  static Future<void> _writeEvidenceSummary(
      web.IDBTransaction transaction, LearnerEvidenceSummary summary) async {
    await _request(transaction.objectStore(_learningSummaries).put({
          'schemaVersion': '1',
          'profileId': summary.learnerId,
          'payload': summary.toJson(),
        }.jsify()));
  }

  Future<void> _validateEvidence(
      web.IDBTransaction transaction, List<ChildProfile> profiles) async {
    final rows = await Future.wait([
      _rows(transaction.objectStore(_evidenceMeta).getAll()),
      _rows(transaction.objectStore(_learnerIncarnations).getAll()),
      _rows(transaction.objectStore(_learningSessions).getAll()),
      _rows(transaction.objectStore(_learningSummaries).getAll()),
    ]);
    if (rows[0].length != 1) {
      throw const FormatException(
          'Missing or invalid browser evidence metadata');
    }
    final metadata = EvidenceMetadata.fromJson(_evidenceObject(rows[0].single));
    final incarnations = _incarnationCollection(rows[1], profiles, metadata);
    final ids = profiles.map((profile) => profile.id).toSet();
    for (final row in rows[2]) {
      final stored = _StoredEvidence.fromRecord(row);
      _validateEvidenceBinding(
          stored, metadata, incarnations[stored.profileId]);
    }
    for (final row in rows[3]) {
      final summary = _decodeEvidenceSummary(row);
      if (!ids.contains(summary.learnerId)) {
        throw const FormatException('Orphaned browser evidence summary');
      }
    }
  }

  static Map<String, EvidenceLearnerIncarnation> _incarnationCollection(
      List<Object?> rows,
      List<ChildProfile> profiles,
      EvidenceMetadata metadata) {
    final incarnations = <String, EvidenceLearnerIncarnation>{};
    for (final row in rows) {
      final value = EvidenceLearnerIncarnation.fromJson(_evidenceObject(row));
      if (incarnations.containsKey(value.profileId)) {
        throw const FormatException('Duplicate browser learner incarnation');
      }
      incarnations[value.profileId] = value;
    }
    final ids = profiles.map((profile) => profile.id).toSet();
    if (incarnations.length != ids.length ||
        !incarnations.keys.toSet().containsAll(ids) ||
        incarnations.values.map((row) => row.generation).toSet().length !=
            incarnations.length ||
        incarnations.values
            .any((row) => row.generation > metadata.lastLearnerGeneration)) {
      throw const FormatException(
          'Invalid browser learner incarnation coverage');
    }
    return incarnations;
  }

  static void _validateEvidenceBinding(_StoredEvidence stored,
      EvidenceMetadata metadata, EvidenceLearnerIncarnation? incarnation) {
    if (incarnation == null ||
        stored.ticket.databaseNonce != metadata.databaseNonce ||
        stored.ticket.nextOrdinal > metadata.lastSessionOrdinal ||
        stored.startedAt.isAfter(metadata.observedNow) ||
        stored.ticket.learnerGeneration != incarnation.generation ||
        stored.profileId != incarnation.profileId) {
      throw const FormatException('Invalid browser evidence session binding');
    }
  }

  Future<int> _maintainEvidence() =>
      _transaction('readwrite', (transaction) async {
        final metadata = (await _readEvidenceMetadata(transaction))
            .observe(_clock().toUtc());
        final learnerRows = await Future.wait([
          _rows(transaction.objectStore(_profiles).getAll()),
          _rows(transaction.objectStore(_learnerIncarnations).getAll()),
        ]);
        final incarnations = _incarnationCollection(
            learnerRows[1], _profileCollection(learnerRows[0]), metadata);
        final rows = await _rows(transaction
            .objectStore(_learningSessions)
            .index(_expiryIndex)
            .getAll(
                web.IDBKeyRange.upperBound(metadata.observedNowMs.toJS), 64));
        for (final row in rows) {
          final stored = _StoredEvidence.fromRecord(row);
          _validateEvidenceBinding(
              stored, metadata, incarnations[stored.profileId]);
          if (stored.expiresAtMs > metadata.observedNowMs) {
            throw const FormatException('Invalid browser session expiry index');
          }
          await _request(transaction
              .objectStore(_learningSessions)
              .delete(stored.id.toJS));
        }
        await _writeEvidenceMetadata(transaction, metadata);
        final summaries =
            await _rows(transaction.objectStore(_learningSummaries).getAll());
        for (final row in summaries) {
          final current = _decodeEvidenceSummary(row);
          final pruned = current.expireDaily(metadata.observedNow);
          if (!identical(current, pruned)) {
            await _writeEvidenceSummary(transaction, pruned);
          }
        }
        return rows.length;
      }, maintainEvidence: false);

  static Future<_StoredEvidence> _readStoredEvidence(
      web.IDBTransaction transaction, String sessionId) async {
    validateLearningEvidenceId(sessionId);
    final raw = (await _request(
            transaction.objectStore(_learningSessions).get(sessionId.toJS)))
        .dartify();
    if (raw == null) throw EvidenceExpired();
    final stored = _StoredEvidence.fromRecord(raw);
    if (stored.id != sessionId) {
      throw const FormatException('Invalid browser evidence session key');
    }
    return stored;
  }

  static Future<void> _writeStoredEvidence(
      web.IDBTransaction transaction, _StoredEvidence stored) async {
    await _request(transaction
        .objectStore(_learningSessions)
        .put(stored.toRecord().jsify()));
  }

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId) =>
      _transaction('readwrite', (transaction) async {
        final learner = await _requireEvidenceLearner(transaction, learnerId);
        final metadata = (await _readEvidenceMetadata(transaction)).issueNext();
        final ticket = SessionIssueTicket(
          databaseNonce: metadata.databaseNonce,
          nextOrdinal: metadata.lastSessionOrdinal,
          learnerId: learnerId,
          learnerGeneration: learner.generation,
        );
        final reservation = EvidenceSessionReservation(
            ticket: ticket, reservedAt: metadata.observedNow);
        await _writeEvidenceMetadata(transaction, metadata);
        await _writeStoredEvidence(
            transaction, _StoredEvidence.forReservation(reservation));
        return ticket;
      });

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
          SessionIssueCommand command) =>
      _transaction('readwrite', (transaction) async {
        final metadata = await _readEvidenceMetadata(transaction);
        if (command.ticket.databaseNonce != metadata.databaseNonce) {
          throw EvidenceConflict('Session ticket belongs to another database');
        }
        final learner = await _requireEvidenceLearner(
            transaction, command.ticket.learnerId);
        if (command.ticket.learnerGeneration != learner.generation) {
          throw EvidenceConflict('Session ticket learner incarnation changed');
        }
        final stored =
            await _readStoredEvidence(transaction, command.sessionId);
        _validateEvidenceBinding(stored, metadata,
            await _requireEvidenceLearner(transaction, stored.profileId));
        stored.requireLive(metadata.observedNow);
        final retained = stored.session;
        if (retained != null) {
          if (!retained.matchesIssue(command)) {
            throw EvidenceConflict(
                'Session ticket was reused with another issue');
          }
          return retained;
        }
        final reservation = stored.reservation!;
        if (!reservation.ticket.matches(command.ticket)) {
          throw EvidenceConflict('Session ticket differs from its reservation');
        }
        final session = createEvidenceSession(command, reservation.reservedAt);
        await _writeStoredEvidence(
            transaction, _StoredEvidence.forSession(session));
        return session;
      });

  @override
  Future<DurableEvidenceSession> loadEvidenceSession(String sessionId) =>
      _transaction('readonly', (transaction) async {
        final stored = await _readStoredEvidence(transaction, sessionId);
        final metadata = await _readEvidenceMetadata(transaction);
        final learner =
            await _requireEvidenceLearner(transaction, stored.profileId);
        _validateEvidenceBinding(stored, metadata, learner);
        stored.requireLive(metadata.observedNow);
        final session = stored.session;
        if (session == null) {
          throw EvidenceConflict('Session has not been issued');
        }
        return session;
      });

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
          DurableEvidenceCommand command) =>
      _transaction('readwrite', (transaction) async {
        final stored =
            await _readStoredEvidence(transaction, command.sessionId);
        final metadata = await _readEvidenceMetadata(transaction);
        final learner =
            await _requireEvidenceLearner(transaction, stored.profileId);
        _validateEvidenceBinding(stored, metadata, learner);
        stored.requireLive(metadata.observedNow);
        final current = stored.session;
        if (current == null) {
          throw EvidenceConflict('Session has not been issued');
        }
        final reduction = reduceEvidenceCommand(current, command);
        if (!reduction.replayed) {
          await _writeStoredEvidence(
              transaction, _StoredEvidence.forSession(reduction.next));
          if (reduction.attempt != null || reduction.completion != null) {
            final summary =
                await _readEvidenceSummary(transaction, stored.profileId);
            await _writeEvidenceSummary(transaction,
                summary.record(reduction).expireDaily(metadata.observedNow));
          }
          final glyph = reduction.legacyMasteryGlyph;
          if (glyph != null) {
            final attempt = reduction.attempt!;
            final currentMastery =
                await _readMastery(transaction, stored.profileId, glyph);
            final next = currentMastery.record(
                correctAnswer: attempt.result.correct,
                assisted: !attempt.result.independentlyCorrect,
                now: attempt.occurredAt);
            final record = {
              'schemaVersion': _learningRecordVersion,
              'profileId': stored.profileId,
              'glyph': glyph,
              'attempts': next.attempts,
              'correct': next.correct,
              'streak': next.streak,
              'dueMs': next.dueAt!.millisecondsSinceEpoch,
            };
            _decodeMastery(record);
            await _request(
                transaction.objectStore(_mastery).put(record.jsify()));
          }
        }
        return reduction;
      });

  static Future<LifePlayRewardBinding> _lifePlayBinding(
      web.IDBTransaction transaction, String learnerId) async {
    final profile = (await _journeySnapshot(transaction)).activeProfile;
    if (profile == null || profile.id != learnerId) {
      throw EvidenceConflict('Life play learner is no longer active');
    }
    final metadata = await _readEvidenceMetadata(transaction);
    final incarnation = await _requireEvidenceLearner(transaction, learnerId);
    return (
      learnerId: learnerId,
      databaseNonce: metadata.databaseNonce,
      generation: incarnation.generation,
      ageBand: profile.ageBand,
    );
  }

  @override
  Future<LifePlayRewardSnapshot> loadLifePlayRewards(String learnerId) =>
      _transaction('readonly', (transaction) async {
        final binding = await _lifePlayBinding(transaction, learnerId);
        final summary = await _readEvidenceSummary(transaction, learnerId);
        return summary.lifePlaySnapshot(binding);
      });

  @override
  Future<LifePlayRewardSnapshot> completeLifePlayMission(
          LifePlayRewardBinding binding, LifeMissionId missionId) =>
      _transaction('readwrite', (transaction) async {
        if (await _lifePlayBinding(transaction, binding.learnerId) != binding) {
          throw EvidenceConflict('Life play learner incarnation changed');
        }
        final before =
            await _readEvidenceSummary(transaction, binding.learnerId);
        final after = before.recordLifePlayMission(missionId);
        if (!identical(before, after)) {
          await _writeEvidenceSummary(transaction, after);
        }
        return after.lifePlaySnapshot(binding);
      });

  @override
  Future<LearnerEvidenceSummary> evidenceSummary(String learnerId) =>
      _transaction('readonly', (transaction) async {
        await _requireEvidenceLearner(transaction, learnerId);
        return _readEvidenceSummary(transaction, learnerId);
      });

  @override
  Future<int> pruneEvidence() => _maintainEvidence();

  @override
  Future<List<DurableEvidenceSession>> retainedSessions(String learnerId) =>
      _transaction('readonly', (t) async {
        await _requireEvidenceLearner(t, learnerId);
        final metadata = await _readEvidenceMetadata(t);
        final result = <DurableEvidenceSession>[];
        for (final raw
            in await _rows(t.objectStore(_learningSessions).getAll())) {
          final row = _StoredEvidence.fromRecord(raw);
          if (row.profileId == learnerId && row.session != null) {
            _validateEvidenceBinding(
                row, metadata, await _requireEvidenceLearner(t, learnerId));
            result.add(row.session!);
          }
        }
        return List.unmodifiable(result);
      });

  @override
  Future<LearningArchive> exportArchive() =>
      _transaction('readonly', (t) async {
        final snapshot = await _snapshot(t);
        final journey = await _journeySnapshot(t, learning: snapshot);
        final mastery = <String, Map<String, Mastery>>{};
        for (final record in snapshot.mastery) {
          mastery.putIfAbsent(record.profileId, () => {})[record.glyph] =
              record.mastery;
        }
        final summaries = <String, LearnerEvidenceSummary>{};
        for (final p in journey.profiles) {
          summaries[p.id] = await _readEvidenceSummary(t, p.id);
        }
        return LearningArchive.create(journey, mastery, summaries);
      });

  @override
  Future<void> restoreArchive(LearningArchive archive) async {
    final backup = LearningArchive.decode(archive.encode());
    await _transaction<void>('readwrite', (t) async {
      await _journeySnapshot(t);
      // Keep the destination metadata high-water counters, but regenerate every
      // learner generation so old same-ID tickets cannot submit after restore.
      for (final store in [
        _profiles,
        _mastery,
        _learnerPreferences,
        _learnerIncarnations,
        _learningSessions,
        _learningSummaries
      ]) {
        await _request(t.objectStore(store).clear());
      }
      for (var i = 0; i < backup.journey.profiles.length; i++) {
        final p = backup.journey.profiles[i];
        await _request(t.objectStore(_profiles).put({
              'schemaVersion': _learningRecordVersion,
              'id': p.id,
              'ageBand': p.ageBand.name,
              'position': i,
            }.jsify()));
        await _writeLearnerPreferences(
            t, backup.journey.learnerPreferences[p.id]!);
        for (final entry in backup.mastery[p.id]!.entries) {
          final m = entry.value;
          await _request(t.objectStore(_mastery).put({
                'schemaVersion': _learningRecordVersion,
                'profileId': p.id,
                'glyph': entry.key,
                'attempts': m.attempts,
                'correct': m.correct,
                'streak': m.streak,
                'dueMs': m.dueAt!.millisecondsSinceEpoch,
              }.jsify()));
        }
        await _writeEvidenceSummary(
            t,
            backup.summaries[p.id]!
                .expireDaily((await _readEvidenceMetadata(t)).observedNow));
      }
      await _writeAppPreferences(t, backup.journey.preferences);
      await _synchronizeEvidenceLearners(t, backup.journey.profiles);
      await _journeySnapshot(t);
    });
    _lastProfiles = backup.journey.profiles;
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
      await _synchronizeEvidenceLearners(t, [setup.profile]);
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
      await _synchronizeEvidenceLearners(t, replacement);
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

/// The indexed wrapper is checked against its shared payload; it is never an
/// alternate source of learner, expiry, incarnation, or session identity.
final class _StoredEvidence {
  const _StoredEvidence.forReservation(this.reservation) : session = null;
  const _StoredEvidence.forSession(this.session) : reservation = null;

  final EvidenceSessionReservation? reservation;
  final DurableEvidenceSession? session;

  SessionIssueTicket get ticket => reservation?.ticket ?? session!.issue.ticket;
  String get id => ticket.sessionId;
  String get profileId => ticket.learnerId;
  int get expiresAtMs => reservation?.expiresAtMs ?? session!.expiresAtMs;
  DateTime get startedAt =>
      reservation?.reservedAt ?? session!.session.startedAt;
  void requireLive(DateTime now) => reservation != null
      ? reservation!.requireLive(now)
      : session!.requireLive(now);

  Map<String, Object> toRecord() => {
        'schemaVersion': '1',
        'id': id,
        'profileId': profileId,
        'expiresAtMs': expiresAtMs,
        'recordType': reservation != null ? 'reservation' : 'session',
        'payload': reservation?.toJson() ?? session!.toJson(),
      };

  factory _StoredEvidence.fromRecord(Object? value) {
    final row = IndexedDbLearningRepository._evidenceRecord(value, {
      'schemaVersion',
      'id',
      'profileId',
      'expiresAtMs',
      'recordType',
      'payload',
    });
    final payload = IndexedDbLearningRepository._evidenceObject(row['payload']);
    final stored = switch (row['recordType']) {
      'reservation' => _StoredEvidence.forReservation(
          EvidenceSessionReservation.fromJson(payload)),
      'session' =>
        _StoredEvidence.forSession(DurableEvidenceSession.fromJson(payload)),
      _ => throw const FormatException('Unsupported browser evidence row type'),
    };
    if (row['id'] != stored.id ||
        row['profileId'] != stored.profileId ||
        row['expiresAtMs'] != stored.expiresAtMs) {
      throw const FormatException(
          'Browser session index differs from its payload');
    }
    return stored;
  }
}
