// Browser-only cleanup uses the typed IndexedDB API in the pinned Dart SDK.
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

@TestOn('browser')
library;

import 'dart:html' as html;
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/storage/indexeddb_learning_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/learning_repository_contract.dart';
import '../support/journey_preferences_contract.dart';

var _fixtureNumber = 0;

void main() {
  registerLearningRepositoryContract(
    backend: 'IndexedDB',
    supportsReopen: true,
    createFixture: _createFixture,
  );
  registerLifePlayRewardsContract(
    backend: 'IndexedDB',
    createFixture: _createFixture,
  );
  registerJourneyPreferencesContract(
    backend: 'IndexedDB',
    supportsReopen: true,
    createFixture: _createFixture,
  );
}

Future<LearningRepositoryFixture> _createFixture() async {
  final databaseName =
      'fidel_contract_${DateTime.now().microsecondsSinceEpoch}_${_fixtureNumber++}';
  Future<LearningRepository> open() =>
      IndexedDbLearningRepository.open(databaseName: databaseName);
  return LearningRepositoryFixture(
    repository: await open(),
    reopen: open,
    cleanup: () async {
      if (!RegExp(r'^fidel_contract_\d+_\d+$').hasMatch(databaseName)) {
        throw StateError('Refusing to delete a non-fixture database.');
      }
      await html.window.indexedDB!.deleteDatabase(databaseName);
    },
  );
}
