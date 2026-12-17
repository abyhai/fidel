// Test-only entry point. Build into build/web-smoke, never build/web.
// Its synthetic database and JS bridge are not part of the production main.
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/indexeddb_learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

SemanticsHandle? _semantics;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final databaseName = Uri.base.queryParameters['smokeDatabase'] ?? '';
  if (!RegExp(r'^fidel_smoke_[a-z0-9_-]{1,80}$').hasMatch(databaseName)) {
    throw StateError(
        'This test entry requires an isolated synthetic database.');
  }
  final repository = await IndexedDbLearningRepository.open(
    databaseName: databaseName,
  );
  _semantics = SemanticsBinding.instance.ensureSemantics();
  final now = DateTime.utc(2026, 1, 1);

  Future<Map<String, Object?>> inspect() async {
    final profiles = await repository.load();
    final result = <String, Object?>{
      'databaseName': databaseName,
      'profiles': profiles.map((profile) => profile.toJson()).toList(),
    };
    if (profiles.any((profile) => profile.id == 'smoke-a')) {
      final a = await repository.loadMastery('smoke-a', 'ሀ');
      final b = await repository.loadMastery('smoke-b', 'ሀ');
      final report = await repository.learningReport('smoke-a', now);
      result.addAll({
        'attemptsA': a.attempts,
        'correctA': a.correct,
        'streakA': a.streak,
        'masteredA': a.mastered,
        'dueA': a.dueAt?.millisecondsSinceEpoch,
        'attemptsB': b.attempts,
        'streakB': b.streak,
        'reportAttemptsA': report.attempts,
        'reportPracticedA': report.practiced,
      });
    }
    return result;
  }

  Future<Map<String, Object?>> seed() async {
    if ((await repository.load()).isNotEmpty) {
      throw StateError('The synthetic smoke database must start empty.');
    }
    await repository.replaceAll([
      ChildProfile(id: 'smoke-a', ageBand: AgeBand.preschool),
      ChildProfile(id: 'smoke-b', ageBand: AgeBand.toddler),
    ]);
    for (var index = 0; index < 3; index++) {
      await repository.recordAttempt('smoke-a', 'ሀ',
          correctAnswer: true, assisted: false, now: now);
    }
    await repository.recordAttempt('smoke-b', 'ሀ',
        correctAnswer: true, assisted: true, now: now);
    return inspect();
  }

  runApp(ProviderScope(
    overrides: [
      learningRepositoryOpenerProvider
          .overrideWithValue(() async => repository),
    ],
    child: const FidelKidsApp(),
  ));
  await binding.endOfFrame;

  final api = JSObject();
  api.setProperty(
      'bootId'.toJS, DateTime.now().microsecondsSinceEpoch.toString().toJS);
  api.setProperty('databaseName'.toJS, databaseName.toJS);
  api.setProperty('inspect'.toJS,
      (() => inspect().then((value) => jsonEncode(value).toJS).toJS).toJS);
  api.setProperty('seed'.toJS,
      (() => seed().then((value) => jsonEncode(value).toJS).toJS).toJS);
  api.setProperty(
      'close'.toJS,
      (() {
        repository.close();
        _semantics?.dispose();
        _semantics = null;
        return true.toJS;
      }).toJS);
  api.setProperty('ready'.toJS, true.toJS);
  globalContext.setProperty('fidelSmoke'.toJS, api);
}
