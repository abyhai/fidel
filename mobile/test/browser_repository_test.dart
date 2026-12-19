// Flutter 3.27's Windows web-test generator does not escape nested test paths.
// Keep this browser suite entry at test/ while its cases stay under browser/.
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'adaptive_learning_test.dart' as adaptive_learning;
import 'retained_progress_test.dart' as retained_progress;
import 'adventure_progress_test.dart' as adventure_progress;
import 'ui_refinement_test.dart' as ui_refinement;
import 'weekly_learning_test.dart' as weekly;
import 'grown_up_challenge_test.dart' as grownups;
import 'localization_test.dart' as localization;
import 'content_package_test.dart' as content_package;
import 'lesson_matching_test.dart' as lesson_matching;
import 'lifetime_purchase_test.dart' as lifetime_purchase;
import 'browser/content_repository_test.dart' as content_repository;
import 'reading_catalog_test.dart' as reading_catalog;
import 'story_forest_test.dart' as story_forest;

import 'browser/indexeddb_learning_repository_test.dart' as indexeddb;
import 'browser/learning_repository_contract_test.dart' as contract;
import 'curriculum_reference_test.dart' as curriculum_reference;
import 'versioned_fidel_catalog_test.dart' as versioned_catalog;
import 'learning_evidence_test.dart' as learning_evidence;
import 'learning_lifecycle_test.dart' as learning_lifecycle;
import 'evidence_commit_contract_test.dart' as evidence_commit;
import 'browser/durable_evidence_repository_test.dart' as durable_evidence;
import 'durable_evidence_test.dart' as durable_models;
import 'balloon_visual_plan_test.dart' as balloon_visual;
import 'game_configuration_test.dart' as game_configuration;
import 'seeded_game_random_test.dart' as game_random;
import 'game_registry_test.dart' as game_registry;
import 'game_round_test.dart' as game_round;
import 'audio_manifest_test.dart' as audio_manifest;
import 'audio_asset_validation_test.dart' as audio_assets;
import 'offline_audio_service_test.dart' as audio_service;
import 'just_audio_transport_test.dart' as audio_transport;
import 'audio_widget_test.dart' as audio_widgets;
import 'pronunciation_catalog_test.dart' as pronunciation;
import 'game_presentation_catalog_test.dart' as game_presentation;
import 'game_adventure_grid_test.dart' as game_grid;

void main() {
  group('Adaptive skill mastery and planning', adaptive_learning.main);
  group('Retained adaptive progress and review policy', retained_progress.main);
  group('Completion-based adventure rewards', adventure_progress.main);
  group('Accessible status and selection controls', ui_refinement.main);
  group('Weekly retained observations', weekly.main);
  group('Varied grown-up controls', grownups.main);
  group('Bilingual catalog and plural messages', localization.main);
  group('Data-only content authoring and review', content_package.main);
  group('Reviewed lesson matching configuration', lesson_matching.main);
  group('Trusted lifetime purchase orchestration', lifetime_purchase.main);
  group('Offline content installation', content_repository.main);
  group('Reading package review gates', reading_catalog.main);
  group('Offline story reader', story_forest.main);
  group('Balloon visual plan', balloon_visual.main);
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
  group('Audio manifest wire and review gate', audio_manifest.main);
  group('Audio generated bundle and byte validation', audio_assets.main);
  group('Offline audio ownership and lifecycle', audio_service.main);
  group('Audio transport ordering', audio_transport.main);
  group('Audio widget owner and context gates', audio_widgets.main);
  group('Compiled pronunciation availability', pronunciation.main);
  group('Game presentation catalog', game_presentation.main);
  group('Accessible game adventure grid', game_grid.main);
}
