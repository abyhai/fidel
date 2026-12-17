@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:fidel_kids/core/storage/indexeddb_learning_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

import '../support/durable_evidence_repository_contract.dart';
import '../support/learning_repository_contract.dart';

var _fixtureNumber = 0;

void main() {
  registerDurableEvidenceRepositoryContract(
    backend: 'IndexedDB',
    createFixture: (clock) async {
      final name =
          'fidel_evidence_contract_${DateTime.now().microsecondsSinceEpoch}_${_fixtureNumber++}';
      Future<IndexedDbLearningRepository> open() =>
          IndexedDbLearningRepository.open(
              databaseName: name, clock: clock.call);
      return LearningRepositoryFixture(
        repository: await open(),
        reopen: open,
        cleanup: () async {
          if (!RegExp(r'^fidel_evidence_contract_\d+_\d+$').hasMatch(name)) {
            throw StateError('Refusing to delete a non-fixture database');
          }
          final request = web.window.indexedDB.deleteDatabase(name);
          final complete = Completer<void>();
          request.onsuccess = ((web.Event _) => complete.complete()).toJS;
          request.onerror = ((web.Event _) => complete.completeError(
              StateError('Synthetic evidence database cleanup failed'))).toJS;
          try {
            await complete.future.timeout(const Duration(seconds: 5));
          } finally {
            request.onsuccess = null;
            request.onerror = null;
          }
        },
      );
    },
  );
}
