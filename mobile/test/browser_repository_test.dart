// Flutter 3.27's Windows web-test generator does not escape nested test paths.
// Keep this browser suite entry at test/ while its cases stay under browser/.
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';

import 'browser/indexeddb_learning_repository_test.dart' as indexeddb;
import 'browser/learning_repository_contract_test.dart' as contract;

void main() {
  group('IndexedDB backend', indexeddb.main);
  group('Shared browser repository contract', contract.main);
}
