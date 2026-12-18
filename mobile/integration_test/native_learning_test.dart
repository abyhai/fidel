import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/content/content_providers.dart';
import 'package:fidel_kids/core/content/content_storage_native.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/entitlements/lifetime_entitlement.dart';
import 'package:fidel_kids/core/entitlements/lifetime_purchase_controller.dart';
import 'package:fidel_kids/core/entitlements/purchase_gateway.dart';
import 'package:fidel_kids/core/entitlements/purchase_journal.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/matching_framework_providers.dart';
import '../test/support/learning_repository_contract.dart';
import '../test/support/durable_evidence_repository_contract.dart';
import '../test/support/content_repository_contract.dart';
import '../test/support/sqlite_safety_contract.dart';

// Synthetic store only; native tests exercise real marker IO, never store billing.
final class _RecoveryStore implements PurchaseGateway {
  int purchases = 0;
  VerificationResult verified = VerificationResult.unavailable;
  @override
  Future<LifetimeOffer?> loadOffer() async => const LifetimeOffer(
      productId: 'test.recovery', localizedPrice: 'SYNTHETIC TEST');
  @override
  Future<PurchaseOutcome> purchase(LifetimeOffer offer) async {
    purchases++;
    return PurchaseOutcome.pending;
  }

  @override
  Future<VerificationResult> restoreAndVerify() async => verified;
}

const _prefix = 'fidel-native-integration-';

Future<Directory> _directory() async =>
    (await getTemporaryDirectory()).createTemp(_prefix);
Future<void> _removeFixture(Directory directory) async {
  if (!await directory.exists()) return;
  final parent = await (await getTemporaryDirectory()).resolveSymbolicLinks();
  final actual = await directory.resolveSymbolicLinks();
  if (p.dirname(actual) != parent || !p.basename(actual).startsWith(_prefix)) {
    throw StateError('Refusing to remove a non-fixture directory');
  }
  await Directory(actual).delete(recursive: true);
}

Future<LearningRepositoryFixture> _fixture(DateTime Function() clock) async {
  final directory = await _directory();
  Future<SqliteProfileRepository> open() async {
    final db = sqlite3.open(p.join(directory.path, 'learning.sqlite'));
    try {
      return SqliteProfileRepository(db, clock: clock);
    } catch (_) {
      db.dispose();
      rethrow;
    }
  }

  try {
    return LearningRepositoryFixture(
        repository: await open(),
        reopen: open,
        cleanup: () => _removeFixture(directory));
  } catch (_) {
    await _removeFixture(directory);
    rethrow;
  }
}

void _nativeCase(String description, FutureOr<void> Function() body,
        {bool? skip}) =>
    testWidgets(description, (_) async {
      await body();
    }, skip: skip);

Future<void> _tap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 160,
        scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(target.last);
  await tester.pumpAndSettle();
  await tester.tap(target.last);
  await tester.pumpAndSettle();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    binding.reportData = {
      'nativeSqliteVersion': sqlite3.version.toString(),
      'syntheticFixturesOnly': true
    };
    debugPrint('FIDEL_NATIVE_SQLITE_VERSION=${sqlite3.version}');
    expect(sqlite3.version.versionNumber, greaterThanOrEqualTo(3051001),
        reason: 'The updated native library must be linked, not an older copy');
  });
  registerSqliteSafetyContract(testRegistrar: _nativeCase);
  testWidgets(
      'native purchase marker persists across controller recreation without granting access',
      (_) async {
    const journal = NativePurchaseJournal();
    // Run only on dedicated test installs. Never clear a pre-existing marker.
    expect(await journal.hasPendingPurchase(), isFalse);
    addTearDown(journal.clearPending);
    final store = _RecoveryStore();
    LifetimePurchaseController open() => LifetimePurchaseController(store,
        productId: 'test.recovery', journal: const NativePurchaseJournal());
    final first = open();
    await first.loadOffer();
    await first.purchase();
    expect(store.purchases, 1);
    expect(await journal.hasPendingPurchase(), isTrue);
    first.dispose();
    final restarted = open();
    addTearDown(restarted.dispose);
    await restarted.loadOffer();
    await restarted.purchase();
    expect(store.purchases, 1);
    expect(restarted.state.entitlement.status, EntitlementStatus.unknown);
    await restarted.restore();
    expect(await journal.hasPendingPurchase(), isTrue);
    store.verified = VerificationResult.verifiedNoPurchase;
    await restarted.restore();
    expect(await journal.hasPendingPurchase(), isFalse);
    expect(restarted.state.canPurchase, isTrue);
  });
  // Same assertions as VM/browser tests, registered as widget tests so native
  // integration reporting observes failures. No assertion or reopen case skips.
  registerLearningRepositoryContract(
      backend: 'Native file SQLite',
      createFixture: () => _fixture(() => DateTime.utc(2026, 1, 1, 12)),
      supportsReopen: true,
      testRegistrar: _nativeCase);
  registerDurableEvidenceRepositoryContract(
      backend: 'Native file SQLite',
      createFixture: (clock) => _fixture(clock.call),
      testRegistrar: _nativeCase);
  group('Native file content packages', () {
    final directories = <Directory>[];
    // Contract's inner teardown closes its native connection before this parent
    // teardown removes only verified, uniquely named temporary fixture folders.
    tearDown(() async {
      for (final directory in directories) {
        await _removeFixture(directory);
      }
      directories.clear();
    });
    contentRepositoryContract(() async {
      final directory = await _directory();
      directories.add(directory);
      return SqliteContentStorage(
          sqlite3.open(p.join(directory.path, 'content.sqlite')));
    }, testRegistrar: _nativeCase);
  });

  testWidgets(
      'actual assessed UI preserves assistance, isolation and file restart',
      (tester) async {
    final directory = await _directory();
    final file = p.join(directory.path, 'ui-learning.sqlite');
    final now = DateTime.utc(2026, 1, 1, 12);
    SqliteProfileRepository open() =>
        SqliteProfileRepository(sqlite3.open(file), clock: () => now);
    var repository = open();
    ProviderContainer? container;
    addTearDown(() async {
      container?.dispose();
      repository.close();
      await _removeFixture(directory);
    });
    await repository.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'native-a', ageBand: AgeBand.toddler),
        soundEnabled: false,
        reduceMotion: true));
    await repository.replaceAll([
      ChildProfile(id: 'native-a', ageBand: AgeBand.toddler),
      ChildProfile(id: 'native-b', ageBand: AgeBand.preschool)
    ]);
    ProviderContainer host() => ProviderContainer(overrides: [
          learningRepositoryOpenerProvider
              .overrideWithValue(() async => repository),
          journeyClockProvider.overrideWithValue(() => now),
          matchingRandomFactoryProvider.overrideWithValue(() => Random(71)),
          contentStorageOpenerProvider.overrideWithValue(() async =>
              SqliteContentStorage(
                  sqlite3.open(p.join(directory.path, 'ui-content.sqlite')))),
        ]);
    container = host();
    await container.read(journeyProvider.notifier).ready;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Play'));
    await _tap(tester, find.text('Let’s play'));
    for (var ordinal = 0; ordinal < 3; ordinal++) {
      final labels = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .map((w) => w.properties.label)
          .whereType<String>();
      final label =
          labels.singleWhere((label) => label.startsWith('Target letter: '));
      final target = label.substring('Target letter: '.length);
      if (ordinal == 0) await _tap(tester, find.text('Hint'));
      if (ordinal == 1) {
        final wrong = tester
            .widgetList<Text>(find.descendant(
                of: find.byType(OutlinedButton), matching: find.byType(Text)))
            .map((text) => text.data ?? '')
            .firstWhere((glyph) =>
                glyph != target &&
                RegExp(r'^[\u1200-\u137f]$').hasMatch(glyph));
        await _tap(tester, find.widgetWithText(OutlinedButton, wrong));
      }
      await _tap(tester, find.widgetWithText(OutlinedButton, target));
      if (ordinal < 2) await _tap(tester, find.text('Next'));
    }
    final summary = (await repository.evidenceSummary('native-a'))
        .activities[LearningActivityKind.detective]!;
    expect(summary.completedSessions, 1);
    expect(summary.independentCorrect, 1);
    expect(summary.assistedCorrect, 2);
    expect(summary.incorrect, 1);
    expect((await repository.evidenceSummary('native-b')).activities, isEmpty);
    final archive = (await repository.exportArchive()).encode();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    container.dispose();
    container = null;
    repository.close();
    repository = open();
    expect((await repository.exportArchive()).encode(), archive);
    expect(
        (await repository.retainedSessions('native-a')).single.session.status,
        LearningSessionStatus.completed);
    expect(await repository.retainedSessions('native-b'), isEmpty);
    container = host();
    await container.read(journeyProvider.notifier).ready;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    // A new app instance starts on Home; reopen the lazily constructed Play tab.
    await _tap(tester, find.text('Play'));
    expect(find.text('Let’s play'), findsWidgets);
    expect((await repository.exportArchive()).encode(), archive);
    expect(tester.takeException(), isNull);
  });
}
