@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/indexeddb_learning_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

var _databaseNumber = 0;
final _now = DateTime.utc(2026, 1, 1, 12);
const _profile = {
  'schemaVersion': 1,
  'id': 'learnerA',
  'ageBand': 'preschool',
  'position': 0,
};
final _mastery = {
  'schemaVersion': 1,
  'profileId': 'learnerA',
  'glyph': 'ሀ',
  'attempts': 1,
  'correct': 1,
  'streak': 1,
  'dueMs': _now.add(const Duration(days: 1)).millisecondsSinceEpoch,
};
const _appPreferences = {
  'schemaVersion': 1,
  'id': 'app',
  'activeProfileId': null,
  'language': 'en',
  'soundEnabled': true,
  'reduceMotion': false,
  'setupComplete': true,
};
const _learnerPreferences = {
  'schemaVersion': 1,
  'profileId': 'learnerA',
  'companion': 'buna',
};

void main() {
  late String name;
  late List<IndexedDbLearningRepository> connections;

  Future<IndexedDbLearningRepository> open() async {
    final repository =
        await IndexedDbLearningRepository.open(databaseName: name);
    connections.add(repository);
    return repository;
  }

  Future<void> seed() async {
    final repository = await open();
    await repository.replaceAll([
      ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool),
    ]);
    await repository.recordAttempt('learnerA', 'ሀ',
        correctAnswer: true, assisted: false, now: _now);
    repository.close();
  }

  setUp(() {
    name =
        'fidel_idb_test_${DateTime.now().microsecondsSinceEpoch}_${_databaseNumber++}';
    connections = [];
  });
  tearDown(() async {
    for (final repository in connections) {
      repository.close();
    }
    if (!RegExp(r'^fidel_idb_test_\d+_\d+$').hasMatch(name)) {
      throw StateError('Refusing to delete a non-fixture database');
    }
    await _deleteRaw(name).timeout(const Duration(seconds: 5));
  });

  test('schema 1 migrates without rewriting profiles or mastery record 1',
      () async {
    final other = {..._profile, 'id': 'learnerB', 'position': 1};
    await _seedLegacy(name, profiles: [_profile, other]);
    final repository = await open();
    final journey = await repository.loadJourney();
    expect(journey.profiles.map((profile) => profile.id),
        ['learnerA', 'learnerB']);
    expect(journey.preferences.setupComplete, isTrue);
    expect(journey.preferences.activeProfileId, isNull);
    expect(
        journey.learnerPreferences.values
            .every((value) => value.companion == JourneyCompanion.buna),
        isTrue);
    expect(await _rawRead(name, 'profiles', 'learnerA'), _profile);
    expect(await _rawRead(name, 'profiles', 'learnerB'), other);
    expect(await _rawRead(name, 'mastery', ['learnerA', 'ሀ']), _mastery);
    expect(await _schema(name), {
      'version': 2,
      'stores': [
        'app_preferences',
        'learner_preferences',
        'mastery',
        'profiles'
      ],
    });
    repository.close();
    final reopened = await open();
    expect((await reopened.loadMastery('learnerA', 'ሀ')).attempts, 1);
    expect((await reopened.loadJourney()).preferences.activeProfileId, isNull);
  });

  test('an empty schema 1 store needs first setup after migration', () async {
    await _seedLegacy(name, profiles: [], mastery: []);
    final journey = await (await open()).loadJourney();
    expect(journey.profiles, isEmpty);
    expect(journey.learnerPreferences, isEmpty);
    expect(journey.preferences.setupComplete, isFalse);
    expect(journey.preferences.activeProfileId, isNull);
  });

  for (final invalid in [
    _InvalidRecord(
        'future legacy profile', 'profiles', {..._profile, 'schemaVersion': 2}),
    _InvalidRecord(
        'future legacy mastery', 'mastery', {..._mastery, 'schemaVersion': 2}),
    _InvalidRecord(
        'corrupt legacy counter', 'mastery', {..._mastery, 'correct': 2}),
    _InvalidRecord('orphaned legacy mastery', 'mastery',
        {..._mastery, 'profileId': 'missing'}),
  ]) {
    test('${invalid.description} aborts the entire schema migration', () async {
      await _seedLegacy(name,
          profiles: [invalid.store == 'profiles' ? invalid.record : _profile],
          mastery: [invalid.store == 'mastery' ? invalid.record : _mastery]);
      await expectLater(open(), throwsFormatException);
      expect(await _schema(name), {
        'version': 1,
        'stores': ['mastery', 'profiles'],
      });
      final key = invalid.store == 'profiles'
          ? invalid.record['id']
          : [invalid.record['profileId'], invalid.record['glyph']];
      expect(await _rawRead(name, invalid.store, key), invalid.record);
    });
  }

  test('a blocked migration aborts when released and leaks no connection',
      () async {
    await _seedLegacy(name);
    final held = await _openRaw(name);
    try {
      await expectLater(
          open(),
          throwsA(isA<StateError>().having(
              (error) => error.message, 'message', contains('blocked'))));
    } finally {
      held.close();
    }
    expect(await _schema(name), {
      'version': 1,
      'stores': ['mastery', 'profiles'],
    });
    expect(await _rawRead(name, 'profiles', 'learnerA'), _profile);
    expect(
        (await (await open()).loadJourney()).preferences.setupComplete, isTrue);
  });

  test('two tabs patch independent fields without replacing other choices',
      () async {
    final first = await open();
    await first.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool)));
    final second = await open();
    await Future.wait([
      first.patchAppPreferences(
          const AppPreferencesPatch(language: AppLanguage.am)),
      second
          .patchAppPreferences(const AppPreferencesPatch(soundEnabled: false)),
      first.patchAppPreferences(const AppPreferencesPatch(reduceMotion: true)),
      second.recordAttempt('learnerA', 'ሀ',
          correctAnswer: true, assisted: false, now: _now),
    ]);
    for (final repository in [first, second]) {
      final journey = await repository.loadJourney();
      expect(journey.preferences.language, AppLanguage.am);
      expect(journey.preferences.soundEnabled, isFalse);
      expect(journey.preferences.reduceMotion, isTrue);
      expect(journey.preferences.activeProfileId, 'learnerA');
      expect((await repository.loadMastery('learnerA', 'ሀ')).attempts, 1);
    }
  });

  test('concurrent first setups create exactly one consistent learner',
      () async {
    final first = await open();
    final second = await open();
    Future<Object> settled(Future<JourneySnapshot> action) =>
        action.then<Object>((value) => value, onError: (Object error) => error);
    final results = await Future.wait([
      settled(first.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler),
        language: AppLanguage.am,
        companion: JourneyCompanion.tera,
        soundEnabled: false,
        reduceMotion: true,
      ))),
      settled(second.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool),
        companion: JourneyCompanion.anbessa,
      ))),
    ]);
    expect(results.whereType<JourneySnapshot>(), hasLength(1));
    expect(results.whereType<StateError>(), hasLength(1));
    final winner = results.whereType<JourneySnapshot>().single;
    final saved = await first.loadJourney();
    expect(saved.profiles.single.id, winner.profiles.single.id);
    expect(saved.preferences.toJson(), winner.preferences.toJson());
    expect(saved.learnerPreferences[saved.activeProfile!.id]?.toJson(),
        winner.activeLearnerPreferences?.toJson());
  });

  test('concurrent selection and deletion leave no active deleted learner',
      () async {
    final first = await open();
    final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler);
    final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool);
    await first.replaceAll([a, b]);
    final second = await open();
    await Future.wait([
      first.selectActiveProfile(a.id),
      second.replaceAll([b]),
    ]);
    final journey = await first.loadJourney();
    expect(journey.profiles.single.id, b.id);
    expect(journey.preferences.activeProfileId, isNull);
    expect(journey.learnerPreferences.keys, [b.id]);
  });

  test('a syntactically valid missing active learner is cleared durably',
      () async {
    await seed();
    await _rawReplace(name, 'app_preferences',
        {..._appPreferences, 'activeProfileId': 'missing'});
    final journey = await (await open()).loadJourney();
    expect(journey.preferences.activeProfileId, isNull);
    expect(journey.activeProfile, isNull);
    expect(
        (await _rawRead(name, 'app_preferences', 'app')
            as Map)['activeProfileId'],
        isNull);
    expect(await _rawRead(name, 'mastery', ['learnerA', 'ሀ']), _mastery);
  });

  test('invalid companion coverage rolls back a missing-active repair',
      () async {
    await seed();
    final stale = {..._appPreferences, 'activeProfileId': 'missing'};
    await _rawReplace(name, 'app_preferences', stale);
    final database = await _openRaw(name);
    try {
      final transaction =
          database.transaction('learner_preferences'.toJS, 'readwrite');
      final completed = _completed(transaction);
      await _request(transaction.objectStore('learner_preferences').clear());
      await completed;
    } finally {
      database.close();
    }
    await expectLater(open(), throwsFormatException);
    expect(await _rawRead(name, 'app_preferences', 'app'), stale);
    expect(await _rawRead(name, 'mastery', ['learnerA', 'ሀ']), _mastery);
  });

  test('two connections atomically increment the same learner and glyph',
      () async {
    final first = await open();
    await first.replaceAll([
      ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool),
    ]);
    final second = await open();
    await Future.wait(List.generate(40, (index) {
      final repository = index.isEven ? first : second;
      return repository.recordAttempt('learnerA', 'ሀ',
          correctAnswer: index.isEven, assisted: false, now: _now);
    }));
    for (final repository in [first, second]) {
      final mastery = await repository.loadMastery('learnerA', 'ሀ');
      expect(mastery.attempts, 40);
      expect(mastery.correct, 20);
      final report = await repository.learningReport('learnerA', _now);
      expect(report.attempts, 40);
      expect(report.correct, 20);
    }
    first.close();
    second.close();
    final reopened = await open();
    expect((await reopened.loadMastery('learnerA', 'ሀ')).attempts, 40);
  });

  test('close is idempotent and a closed connection cannot accept work',
      () async {
    final repository = await open();
    repository.close();
    repository.close();
    await expectLater(repository.load(), throwsStateError);
    await expectLater(repository.replaceAll([]), throwsStateError);
    await expectLater(
        repository.loadMastery('learnerA', 'ሀ'), throwsStateError);
    expect(await (await open()).load(), isEmpty);
  });

  test('stale profile edits reject without deleting another tab learner',
      () async {
    final first = await open();
    final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool);
    final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.toddler);
    final c = ChildProfile(id: 'learnerC', ageBand: AgeBand.earlyReader);
    await first.replaceAll([a]);
    final second = await open();
    final stale = await second.load();
    await first.replaceAll([a, b]);
    await first.recordAttempt('learnerB', 'ሀ',
        correctAnswer: true, assisted: false, now: _now);

    await expectLater(
        second.replaceAll([...stale, c]),
        throwsA(isA<StateError>().having(
            (error) => error.message, 'message', contains('reload profiles'))));
    expect((await first.load()).map((profile) => profile.id),
        ['learnerA', 'learnerB']);
    expect((await first.loadMastery('learnerB', 'ሀ')).attempts, 1);

    final refreshed = await second.load();
    await second.replaceAll([...refreshed, c]);
    expect((await second.load()).map((profile) => profile.id),
        ['learnerA', 'learnerB', 'learnerC']);
    expect((await second.loadMastery('learnerB', 'ሀ')).attempts, 1);
  });

  test('version changes close the old connection and future versions survive',
      () async {
    final repository = await open();
    await repository.replaceAll([
      ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool),
    ]);
    final upgraded = await _openRaw(name, version: 3);
    upgraded.close();
    await expectLater(repository.load(), throwsStateError);
    await expectLater(
        open(),
        throwsA(isA<StateError>().having(
            (error) => error.message, 'message', contains('VersionError'))));
    final retained = await _openRaw(name);
    try {
      expect(retained.version, 3);
    } finally {
      retained.close();
    }
    expect(await _rawRead(name, 'profiles', 'learnerA'), _profile);
  });

  test('unknown schema stores are rejected without recreating the database',
      () async {
    final database = await _openRaw(name, version: 1, upgrade: (database) {
      database.createObjectStore(
          'profiles', web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
      database
          .createObjectStore(
              'mastery',
              web.IDBObjectStoreParameters(
                  keyPath: ['profileId', 'glyph'].jsify()))
          .createIndex('profileId', 'profileId'.toJS,
              web.IDBIndexParameters(unique: false));
      database.createObjectStore('futureData');
    });
    final transaction = database.transaction('futureData'.toJS, 'readwrite');
    final completed = _completed(transaction);
    await _request(transaction
        .objectStore('futureData')
        .put('preserve me'.toJS, 'sentinel'.toJS));
    await completed;
    database.close();

    await expectLater(open(), throwsStateError);
    expect(await _rawRead(name, 'futureData', 'sentinel'), 'preserve me');
  });

  for (final invalid in [
    _InvalidRecord('future app preference record', 'app_preferences',
        {..._appPreferences, 'schemaVersion': 2}),
    _InvalidRecord('unknown app preference field', 'app_preferences',
        {..._appPreferences, 'futureField': true}),
    _InvalidRecord('unknown preference language', 'app_preferences',
        {..._appPreferences, 'language': 'other'}),
    _InvalidRecord('invalid sound preference', 'app_preferences',
        {..._appPreferences, 'soundEnabled': 1}),
    _InvalidRecord('invalid motion preference', 'app_preferences',
        {..._appPreferences, 'reduceMotion': 'false'}),
    _InvalidRecord('malformed active learner', 'app_preferences',
        {..._appPreferences, 'activeProfileId': '../learner'}),
    _InvalidRecord('future learner preference record', 'learner_preferences',
        {..._learnerPreferences, 'schemaVersion': 2}),
    _InvalidRecord('unknown companion', 'learner_preferences',
        {..._learnerPreferences, 'companion': 'other'}),
    _InvalidRecord('orphaned learner preference', 'learner_preferences',
        {..._learnerPreferences, 'profileId': 'missing'}),
  ]) {
    test('${invalid.description} fails without resetting learner data',
        () async {
      await seed();
      await _rawReplace(name, invalid.store, invalid.record);
      await expectLater(open(), throwsFormatException);
      final key = invalid.store == 'app_preferences'
          ? invalid.record['id']
          : invalid.record['profileId'];
      expect(await _rawRead(name, invalid.store, key), invalid.record);
      expect(await _rawRead(name, 'profiles', 'learnerA'), _profile);
      expect(await _rawRead(name, 'mastery', ['learnerA', 'ሀ']), _mastery);
      expect((await _schema(name))['version'], 2);
    });
  }

  final invalidRecords = <_InvalidRecord>[
    _InvalidRecord(
        'future profile record', 'profiles', {..._profile, 'schemaVersion': 2}),
    _InvalidRecord('unknown profile field', 'profiles',
        {..._profile, 'futureField': true}),
    _InvalidRecord(
        'unknown age band', 'profiles', {..._profile, 'ageBand': 'unknown'}),
    _InvalidRecord(
        'invalid identifier', 'profiles', {..._profile, 'id': '../learner'}),
    _InvalidRecord(
        'noncontiguous ordering', 'profiles', {..._profile, 'position': 1}),
    _InvalidRecord(
        'future mastery record', 'mastery', {..._mastery, 'schemaVersion': 2}),
    _InvalidRecord('unknown glyph', 'mastery', {..._mastery, 'glyph': 'x'}),
    _InvalidRecord(
        'orphaned mastery', 'mastery', {..._mastery, 'profileId': 'missing'}),
    _InvalidRecord(
        'negative attempts', 'mastery', {..._mastery, 'attempts': -1}),
    _InvalidRecord(
        'fractional counter', 'mastery', {..._mastery, 'attempts': 1.5}),
    _InvalidRecord(
        'correct exceeds attempts', 'mastery', {..._mastery, 'correct': 2}),
    _InvalidRecord(
        'streak exceeds correct', 'mastery', {..._mastery, 'streak': 2}),
    _InvalidRecord('missing due date', 'mastery', {..._mastery, 'dueMs': null}),
    _InvalidRecord('invalid due date', 'mastery',
        {..._mastery, 'dueMs': 8640000000000001}),
  ];
  for (final invalid in invalidRecords) {
    test('${invalid.description} fails without resetting stored data',
        () async {
      await seed();
      await _rawReplace(name, invalid.store, invalid.record);
      await expectLater(open(), throwsFormatException);
      final key = invalid.store == 'profiles'
          ? invalid.record['id']
          : [invalid.record['profileId'], invalid.record['glyph']];
      expect(await _rawRead(name, invalid.store, key), invalid.record);
    });
  }

  test('counter overflow rejects the attempt and preserves previous evidence',
      () async {
    await seed();
    final previous = {..._mastery, 'attempts': 9007199254740991};
    await _rawReplace(name, 'mastery', previous);
    final repository = await open();
    await expectLater(
        repository.recordAttempt('learnerA', 'ሀ',
            correctAnswer: false, assisted: false, now: _now),
        throwsFormatException);
    expect(await _rawRead(name, 'mastery', ['learnerA', 'ሀ']), previous);
  });

  test('an abandoned queued open cannot leak a later database connection',
      () async {
    await seed();
    final held = await _openRaw(name);
    final blocked = Completer<void>();
    final deletion = _deleteRaw(name, onBlocked: () {
      if (!blocked.isCompleted) blocked.complete();
    });
    try {
      await blocked.future.timeout(const Duration(seconds: 3));
      // This open is queued behind the deletion. A failed open request cannot
      // be cancelled by the browser API, so it must clean up when released.
      await expectLater(
          open(),
          throwsA(isA<StateError>().having(
              (error) => error.message, 'message', contains('did not open'))));
    } finally {
      held.close();
      await deletion;
    }
    await _deleteRaw(name).timeout(const Duration(seconds: 3));
  });
}

void _createLegacyStores(web.IDBDatabase database) {
  database.createObjectStore(
      'profiles', web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
  database
      .createObjectStore('mastery',
          web.IDBObjectStoreParameters(keyPath: ['profileId', 'glyph'].jsify()))
      .createIndex(
          'profileId', 'profileId'.toJS, web.IDBIndexParameters(unique: false));
}

Future<void> _seedLegacy(String name,
    {List<Map<String, Object?>> profiles = const [_profile],
    List<Map<String, Object?>>? mastery}) async {
  final database =
      await _openRaw(name, version: 1, upgrade: _createLegacyStores);
  try {
    final transaction =
        database.transaction(['profiles', 'mastery'].jsify()!, 'readwrite');
    final completed = _completed(transaction);
    for (final profile in profiles) {
      await _request(transaction.objectStore('profiles').put(profile.jsify()));
    }
    for (final record in mastery ?? [_mastery]) {
      await _request(transaction.objectStore('mastery').put(record.jsify()));
    }
    await completed;
  } finally {
    database.close();
  }
}

Future<Map<String, Object?>> _schema(String name) async {
  final database = await _openRaw(name);
  try {
    return {
      'version': database.version,
      'stores': List.generate(database.objectStoreNames.length,
          (index) => database.objectStoreNames.item(index)),
    };
  } finally {
    database.close();
  }
}

Future<void> _rawReplace(
    String name, String storeName, Map<String, Object?> value) async {
  final database = await _openRaw(name);
  try {
    final transaction = database.transaction(storeName.toJS, 'readwrite');
    final completed = _completed(transaction);
    final store = transaction.objectStore(storeName);
    await _request(store.clear());
    await _request(store.put(value.jsify()));
    await completed;
  } finally {
    database.close();
  }
}

Future<Object?> _rawRead(String name, String storeName, Object? key) async {
  final database = await _openRaw(name);
  try {
    final transaction = database.transaction(storeName.toJS, 'readonly');
    final completed = _completed(transaction);
    final value =
        (await _request(transaction.objectStore(storeName).get(key.jsify())))
            .dartify();
    await completed;
    return value;
  } finally {
    database.close();
  }
}

Future<web.IDBDatabase> _openRaw(String name,
    {int? version, void Function(web.IDBDatabase)? upgrade}) {
  final request = version == null
      ? web.window.indexedDB.open(name)
      : web.window.indexedDB.open(name, version);
  final opened = Completer<web.IDBDatabase>.sync();
  request.onupgradeneeded = ((web.Event _) {
    try {
      upgrade?.call(request.result as web.IDBDatabase);
    } catch (error, stack) {
      request.transaction?.abort();
      opened.completeError(error, stack);
    }
  }).toJS;
  request.onsuccess = ((web.Event _) {
    final database = request.result as web.IDBDatabase;
    request.onsuccess = null;
    request.onerror = null;
    request.onupgradeneeded = null;
    if (opened.isCompleted) {
      database.close();
    } else {
      opened.complete(database);
    }
  }).toJS;
  request.onerror = ((web.Event _) {
    final name = request.error?.name;
    request.onsuccess = null;
    request.onerror = null;
    request.onupgradeneeded = null;
    if (!opened.isCompleted) {
      opened.completeError(StateError('Raw IndexedDB open failed ($name)'));
    }
  }).toJS;
  return opened.future;
}

Future<void> _deleteRaw(String name, {void Function()? onBlocked}) async {
  final request = web.window.indexedDB.deleteDatabase(name);
  request.onblocked = ((web.Event _) => onBlocked?.call()).toJS;
  try {
    await _request(request);
  } finally {
    request.onblocked = null;
  }
}

Future<JSAny?> _request(web.IDBRequest request) {
  final completed = Completer<JSAny?>.sync();
  request.onsuccess = ((web.Event _) {
    request.onsuccess = null;
    request.onerror = null;
    completed.complete(request.result);
  }).toJS;
  request.onerror = ((web.Event _) {
    final name = request.error?.name;
    request.onsuccess = null;
    request.onerror = null;
    completed.completeError(StateError('Raw IndexedDB request failed ($name)'));
  }).toJS;
  return completed.future;
}

Future<void> _completed(web.IDBTransaction transaction) {
  final completed = Completer<void>();
  transaction.oncomplete = ((web.Event _) {
    transaction.oncomplete = null;
    transaction.onabort = null;
    completed.complete();
  }).toJS;
  transaction.onabort = ((web.Event _) {
    transaction.oncomplete = null;
    transaction.onabort = null;
    completed.completeError(StateError('Raw IndexedDB transaction aborted'));
  }).toJS;
  return completed.future;
}

final class _InvalidRecord {
  const _InvalidRecord(this.description, this.store, this.record);
  final String description;
  final String store;
  final Map<String, Object?> record;
}
