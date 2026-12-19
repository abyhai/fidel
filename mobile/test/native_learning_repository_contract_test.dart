@TestOn('vm')
library;

import 'dart:io';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'support/learning_repository_contract.dart';
import 'support/journey_preferences_contract.dart';

void main() {
  Future<LearningRepositoryFixture> createFixture() async {
    final directory =
        Directory.systemTemp.createTempSync('fidel_repository_contract_');
    final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
    final databasePath = p.join(directory.path, 'learning.sqlite');
    Future<LearningRepository> open() async =>
        SqliteProfileRepository(sqlite3.open(databasePath));
    return LearningRepositoryFixture(
      repository: await open(),
      reopen: open,
      cleanup: () {
        if (!directory.existsSync()) {
          return;
        }
        final resolved = directory.resolveSymbolicLinksSync();
        if (p.dirname(resolved) != temporaryRoot ||
            !p.basename(resolved).startsWith('fidel_repository_contract_')) {
          throw StateError(
              'Refusing to remove a path outside the test fixture.');
        }
        directory.deleteSync(recursive: true);
      },
    );
  }

  registerLearningRepositoryContract(
    backend: 'SQLite file',
    supportsReopen: true,
    createFixture: createFixture,
  );
  registerLifePlayRewardsContract(
    backend: 'SQLite file',
    createFixture: createFixture,
  );
  registerJourneyPreferencesContract(
    backend: 'SQLite file',
    supportsReopen: true,
    createFixture: createFixture,
  );
}
