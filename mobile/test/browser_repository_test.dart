// Flutter 3.27's Windows web-test generator does not escape nested test paths.
// Keep this browser suite entry at test/ while its cases stay under browser/.
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';

import 'browser/indexeddb_learning_repository_test.dart' as indexeddb;
import 'browser/learning_repository_contract_test.dart' as contract;
import 'curriculum_reference_test.dart' as curriculum_reference;
import 'versioned_fidel_catalog_test.dart' as versioned_catalog;

void main() {
  group('IndexedDB backend', indexeddb.main);
  group('Shared browser repository contract', contract.main);
  group('Curriculum reference wire contract', curriculum_reference.main);
  group('Versioned curriculum validation', versioned_catalog.main);
}
