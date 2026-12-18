import 'dart:io';
import 'dart:async';

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/matching_framework_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'fault_learning_repository.dart';

/// Failures surround actual SQLite work; neither branch fabricates a receipt.
class LifecycleFaultRepository extends FaultLearningRepository {
  LifecycleFaultRepository(super.delegate);
  DurableEvidenceCommandKind? failKind, loseKind;
  final observed = <DurableEvidenceCommand>[];
  bool failPrepare = false, failIssue = false, loseIssueReply = false;
  int prepares = 0;
  final issues = <SessionIssueCommand>[];
  Completer<void>? issueEntered, issueBarrier;
  Completer<void>? issueReplyEntered, issueReplyBarrier;
  Completer<void>? selectEntered, selectBarrier;
  final selections = <String?>[];
  Completer<void>? profileLoadEntered, profileLoadBarrier;
  bool failProfileLoad = false;

  @override
  Future<List<ChildProfile>> load() async {
    if (profileLoadEntered?.isCompleted == false) {
      profileLoadEntered!.complete();
    }
    if (profileLoadBarrier != null) await profileLoadBarrier!.future;
    if (failProfileLoad) {
      throw StateError('Synthetic delayed profile-load failure');
    }
    return super.load();
  }

  @override
  Future<AppPreferences> selectActiveProfile(String? profileId) async {
    selections.add(profileId);
    if (selectEntered?.isCompleted == false) selectEntered!.complete();
    if (selectBarrier != null) await selectBarrier!.future;
    return super.selectActiveProfile(profileId);
  }

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId) async {
    prepares++;
    if (failPrepare) {
      throw StateError('Synthetic preparation failure before commit');
    }
    return super.prepareEvidenceSession(learnerId);
  }

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
      SessionIssueCommand command) async {
    issues.add(command);
    if (issueEntered?.isCompleted == false) issueEntered!.complete();
    if (issueBarrier != null) await issueBarrier!.future;
    if (failIssue) throw StateError('Synthetic issue failure before commit');
    final saved = await super.issueEvidenceSession(command);
    if (issueReplyEntered?.isCompleted == false) issueReplyEntered!.complete();
    if (issueReplyBarrier != null) await issueReplyBarrier!.future;
    if (loseIssueReply) {
      throw StateError('Synthetic issue acknowledgement lost');
    }
    return saved;
  }

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
      DurableEvidenceCommand command) async {
    observed.add(command);
    if (command.kind == failKind) {
      throw StateError('Synthetic lifecycle failure before commit');
    }
    final result = await super.applyEvidenceCommand(command);
    if (command.kind == loseKind) {
      throw StateError('Synthetic lifecycle reply lost after commit');
    }
    return result;
  }
}

class LifecycleWidgetFixture {
  LifecycleWidgetFixture._(this.directory, this.temporaryRoot, this.amharic,
      {GameRegistry? registry, List<Override> extraOverrides = const []})
      : path = p.join(directory.path, 'lifecycle.sqlite') {
    final capturedRegistry = GameRegistry([
      for (final definition
          in (registry ?? GameRegistry.current).definitions.values)
        GameDefinition(
            id: definition.id,
            activity: definition.activity,
            createRound: (configuration, random, clock) {
              final round = definition.createRound(configuration,
                  random: random, clock: clock);
              rounds.add(round);
              return round;
            })
    ]);
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        final connection = LifecycleFaultRepository(
            SqliteProfileRepository(sqlite3.open(path), clock: () => now));
        connections.add(connection);
        return connection;
      }),
      journeyClockProvider.overrideWithValue(() => now),
      gameRegistryProvider.overrideWithValue(capturedRegistry),
      matchingRandomFactoryProvider
          .overrideWithValue(() => SeededGameRandom(42)),
      ...extraOverrides,
    ]);
  }
  final Directory directory;
  final String temporaryRoot, path;
  final bool amharic;
  DateTime now = DateTime.utc(2026, 12, 17);
  double textScale = 1;
  final connections = <LifecycleFaultRepository>[];
  final rounds = <GameRound>[];
  late final ProviderContainer container;
  LifecycleFaultRepository get repository => connections.last;
  GameRound get round => rounds.last;

  static Future<LifecycleWidgetFixture> create(
      {AgeBand age = AgeBand.preschool,
      bool amharic = false,
      GameRegistry? registry,
      List<Override> extraOverrides = const []}) async {
    final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
    final fixture = LifecycleWidgetFixture._(
        Directory.systemTemp.createTempSync('fidel_lifecycle_widget_'),
        temporaryRoot,
        amharic,
        registry: registry,
        extraOverrides: extraOverrides);
    final seed = SqliteProfileRepository(sqlite3.open(fixture.path),
        clock: () => fixture.now);
    try {
      final first = ChildProfile(id: 'learnerA', ageBand: age);
      await seed.completeSetup(InitialJourneySetup(
          profile: first, language: amharic ? AppLanguage.am : AppLanguage.en));
      await seed.replaceAll(
          [first, ChildProfile(id: 'learnerB', ageBand: AgeBand.earlyReader)]);
    } finally {
      seed.close();
    }
    await fixture.container.read(journeyProvider.notifier).ready;
    return fixture;
  }

  Future<void> pump(WidgetTester tester, Widget child,
      {bool pushed = false}) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: fidelTheme(),
            builder: (context, content) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    disableAnimations: true,
                    textScaler: TextScaler.linear(textScale)),
                child: content!),
            home: pushed
                ? Builder(
                    builder: (context) => Scaffold(
                        body: Center(
                            child: TextButton(
                                key: const ValueKey('lifecycle-launch'),
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                        builder: (_) => Scaffold(body: child))),
                                child: const Text('Fixture home')))))
                : Scaffold(body: child))));
    await tester.pumpAndSettle();
    if (pushed) {
      await tester.tap(find.byKey(const ValueKey('lifecycle-launch')));
      await tester.pumpAndSettle();
    }
  }

  int get sessionCount {
    final database = sqlite3.open(path);
    try {
      return database
          .select('SELECT count(*) AS n FROM learning_sessions')
          .single['n'] as int;
    } finally {
      database.dispose();
    }
  }

  Future<void> close(WidgetTester tester) async {
    for (final connection in connections) {
      final command = connection.commandBarrier;
      if (command != null && !command.isCompleted) command.complete();
      final patch = connection.patchBarrier;
      if (patch != null && !patch.isCompleted) patch.complete();
      final issue = connection.issueBarrier;
      if (issue != null && !issue.isCompleted) issue.complete();
      final reply = connection.issueReplyBarrier;
      if (reply != null && !reply.isCompleted) reply.complete();
      final profileLoad = connection.profileLoadBarrier;
      if (profileLoad != null && !profileLoad.isCompleted) {
        profileLoad.complete();
      }
      final select = connection.selectBarrier;
      if (select != null && !select.isCompleted) select.complete();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    for (final connection in connections) {
      connection.close();
    }
    final resolved = directory.resolveSymbolicLinksSync();
    if (p.dirname(resolved) != temporaryRoot ||
        !p.basename(resolved).startsWith('fidel_lifecycle_widget_')) {
      throw StateError('Unsafe lifecycle fixture cleanup');
    }
    directory.deleteSync(recursive: true);
  }
}
