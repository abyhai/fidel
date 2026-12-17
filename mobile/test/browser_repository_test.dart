// Flutter 3.27's Windows web-test generator does not escape nested test paths.
// Keep this browser suite entry at test/ while its cases stay under browser/.
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';

import 'browser/indexeddb_learning_repository_test.dart' as indexeddb;
import 'browser/learning_repository_contract_test.dart' as contract;
import 'curriculum_reference_test.dart' as curriculum_reference;
import 'versioned_fidel_catalog_test.dart' as versioned_catalog;
import 'learning_evidence_test.dart' as learning_evidence;
import 'learning_lifecycle_test.dart' as learning_lifecycle;
import 'evidence_commit_contract_test.dart' as evidence_commit;
import 'browser/durable_evidence_repository_test.dart' as durable_evidence;
import 'durable_evidence_test.dart' as durable_models;
import 'game_configuration_test.dart' as game_configuration;
import 'seeded_game_random_test.dart' as game_random;
import 'game_registry_test.dart' as game_registry;
import 'game_round_test.dart' as game_round;

void main() {
  group('IndexedDB backend', indexeddb.main);
  group('Shared browser repository contract', contract.main);
  group('Curriculum reference wire contract', curriculum_reference.main);
  group('Versioned curriculum validation', versioned_catalog.main);
  group('Learning evidence models', learning_evidence.main);
  group('Learning session lifecycle', learning_lifecycle.main);
  group('Learning attempt replay contract', evidence_commit.main);
  group('Durable browser evidence contract', durable_evidence.main);
  group('Durable evidence models', durable_models.main);
  group('Game framework configuration', game_configuration.main);
  group('Game framework seeded randomness', game_random.main);
  group('Game framework registration', game_registry.main);
  group('Game framework receipt-gated rounds', game_round.main);
}
