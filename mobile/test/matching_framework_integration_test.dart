@TestOn('vm')
library;

import 'dart:io';

import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/matching_framework_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

class _Launch {
  _Launch(this.id, this.configuration, this.round);
  final String id;
  final MatchingConfiguration configuration;
  final GameRound round;
}

/// A deliberately broken extension tests the consumer's acknowledgement error
/// boundary after an actual database commit. It supplies no storage fallback.
class _RejectingRound extends GameRound {
  _RejectingRound(this.delegate, DateTime Function() clock)
      : super(
            activity: delegate.activity,
            plannedItemCount: delegate.plannedItemCount,
            clock: clock);
  final GameRound delegate;
  @override
  int get engineCompletedItemCount => delegate.engineCompletedItemCount;
  @override
  bool get engineFinished => delegate.engineFinished;
  @override
  bool get engineAwaitingAdvance => delegate.engineAwaitingAdvance;
  @override
  bool get supportsHint => delegate.supportsHint;
  @override
  GamePrompt buildPrompt() => delegate.buildPrompt();
  @override
  bool applyAcknowledgedAnswer(
          GameAnswerEvaluation answer, AssessmentResult result) =>
      throw StateError('Synthetic extension acknowledgement mismatch');
  @override
  void applyAcknowledgedHint() => delegate.applyAcknowledgedHint();
  @override
  bool advanceEngine() => delegate.advanceEngine();
  @override
  void releaseEngine() => delegate.invalidate();
}

class _Fixture {
  _Fixture(this.directory, this.temporaryRoot)
      : path = p.join(directory.path, 'matching.sqlite') {
    final registry = GameRegistry([
      for (final definition in GameRegistry.current.definitions.values)
        GameDefinition(
            id: definition.id,
            activity: definition.activity,
            createRound: (configuration, random, clock) {
              final original = definition.createRound(configuration,
                  random: random, clock: clock);
              final round = rejectAcknowledgement
                  ? _RejectingRound(original, clock)
                  : original;
              if (configuration is MatchingConfiguration) {
                launches.add(_Launch(definition.id, configuration, round));
              }
              return round;
            }),
    ]);
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        final connection = FaultLearningRepository(
            SqliteProfileRepository(sqlite3.open(path), clock: () => now));
        connections.add(connection);
        return connection;
      }),
      journeyClockProvider.overrideWithValue(() => now),
      gameRegistryProvider.overrideWithValue(registry),
      matchingRandomFactoryProvider
          .overrideWithValue(() => SeededGameRandom(42)),
    ]);
  }
  final Directory directory;
  final String temporaryRoot, path;
  DateTime now = DateTime.utc(2026, 12, 17);
  bool rejectAcknowledgement = false;
  final launches = <_Launch>[];
  final connections = <FaultLearningRepository>[];
  late final ProviderContainer container;
  FaultLearningRepository get repository => connections.last;

  static Future<_Fixture> create(AgeBand age) async {
    final root = Directory.systemTemp.resolveSymbolicLinksSync();
    final fixture = _Fixture(
        Directory.systemTemp.createTempSync('fidel_matching_framework_'), root);
    final seed = SqliteProfileRepository(sqlite3.open(fixture.path),
        clock: () => fixture.now);
    try {
      await seed.completeSetup(InitialJourneySetup(
          profile: ChildProfile(id: 'learnerA', ageBand: age)));
    } finally {
      seed.close();
    }
    await fixture.container.read(journeyProvider.notifier).ready;
    return fixture;
  }

  Future<void> pump(WidgetTester tester, {bool practice = false}) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            home: Scaffold(
                body: practice
                    ? const PersonalizedPractice()
                    : const GameScreen(amharic: false)))));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    for (final connection in connections) {
      connection.close();
    }
    final resolved = directory.resolveSymbolicLinksSync();
    if (p.dirname(resolved) != temporaryRoot ||
        !p.basename(resolved).startsWith('fidel_matching_framework_')) {
      throw StateError('Refusing cleanup outside the owned matching fixture');
    }
    directory.deleteSync(recursive: true);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 160,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _target(WidgetTester tester) => tester
    .widget<Text>(find.descendant(
        of: find.byType(AnimatedSwitcher), matching: find.byType(Text)))
    .data!;

void main() {
  for (final (age, choices, length) in [
    (AgeBand.toddler, 2, 3),
    (AgeBand.preschool, 3, 5),
    (AgeBand.earlyReader, 4, 7),
  ]) {
    testWidgets(
        'registry-created matching consumers use shared $age defaults and seeded input',
        (tester) async {
      final fixture = await _Fixture.create(age);
      try {
        await fixture.pump(tester);
        expect(
            tester
                .widget<ChoiceChip>(
                    find.widgetWithText(ChoiceChip, '$choices choices'))
                .selected,
            isTrue);
        await _tap(tester, find.text('Let’s play'));
        expect(find.byType(OutlinedButton), findsNWidgets(choices));
        expect(find.text('0 / $length'), findsOneWidget);
        expect(_target(tester), 'ሁ');
        expect(fixture.launches.single.id, 'detective');
        expect(fixture.launches.single.configuration.ageBand, age);
        expect(fixture.launches.single.round.session!.plannedItemCount, length);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(fixture.launches.single.round.invalidated, isTrue);
        await fixture.pump(tester, practice: true);
        await _tap(tester, find.text('Start personalized practice'));
        expect(fixture.launches.last.id, 'personalized-practice');
        expect([
          fixture.launches.last.configuration.choices,
          fixture.launches.last.configuration.length
        ], [
          choices,
          length
        ]);
        expect(find.byType(OutlinedButton), findsNWidgets(choices));
        expect(find.text('0 / $length'), findsOneWidget);
        // Daily adaptive targets replace random new targets; the injected day
        // selects this fixed glyph on all three age bands. Detective's original
        // seeded vector above remains unchanged.
        expect(_target(tester), 'ሑ');
        expect(
            fixture.connections
                .every((connection) => connection.legacyWriteCount == 0),
            isTrue);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'explicit Detective choice override survives replay without changing age length',
      (tester) async {
    final fixture = await _Fixture.create(AgeBand.earlyReader);
    try {
      await fixture.pump(tester);
      await _tap(tester, find.widgetWithText(ChoiceChip, '2 choices'));
      await _tap(tester, find.text('Let’s play'));
      for (var index = 0; index < 7; index++) {
        await _tap(
            tester, find.widgetWithText(OutlinedButton, _target(tester)));
        if (index < 6) await _tap(tester, find.text('Next'));
      }
      expect(find.text('Independent matches: 7'), findsOneWidget);
      await _tap(tester, find.text('Play again'));
      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '2 choices'))
              .selected,
          isTrue);
      await _tap(tester, find.text('Let’s play'));
      expect(fixture.launches, hasLength(2));
      expect([
        fixture.launches.last.configuration.choices,
        fixture.launches.last.configuration.length
      ], [
        2,
        7
      ]);
      expect(find.text('0 / 7'), findsOneWidget);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Practice keeps due ordering and only the answered view until Next',
      (tester) async {
    final fixture = await _Fixture.create(AgeBand.preschool);
    try {
      await fixture.repository.delegate.recordAttempt('learnerA', 'ለ',
          correctAnswer: false,
          assisted: false,
          now: fixture.now.subtract(const Duration(days: 3)));
      await fixture.repository.delegate.recordAttempt('learnerA', 'ሀ',
          correctAnswer: false,
          assisted: false,
          now: fixture.now.subtract(const Duration(days: 2)));
      await fixture.pump(tester, practice: true);
      await _tap(tester, find.text('Start personalized practice'));
      expect(
          fixture.launches.single.configuration.reviewTargets
              .map((ref) => resolveGameGlyph(ref).glyph),
          ['ለ', 'ሀ']);
      expect(_target(tester), 'ለ');
      final stale = tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ለ'))
          .onPressed!;
      await _tap(tester, find.widgetWithText(OutlinedButton, 'ለ'));
      expect(fixture.launches.single.round.currentPrompt, isNull);
      expect(fixture.launches.single.round.awaitingAdvance, isTrue);
      expect(_target(tester), 'ለ');
      expect(
          tester
              .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ለ'))
              .onPressed,
          isNull);
      await _tap(tester, find.text('Next'));
      expect(_target(tester), 'ሀ');
      final commands = fixture.repository.commands.length;
      stale();
      await tester.pumpAndSettle();
      expect(fixture.repository.commands, hasLength(commands));
      expect(
          (await fixture.repository.evidenceSummary('learnerA'))
              .activities[LearningActivityKind.personalizedPractice]!
              .attempts,
          1);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final practice in [false, true]) {
    testWidgets(
        'expiry clears the acknowledged matching view, practice $practice',
        (tester) async {
      final fixture = await _Fixture.create(AgeBand.preschool);
      try {
        await fixture.pump(tester, practice: practice);
        await _tap(tester,
            find.text(practice ? 'Start personalized practice' : 'Let’s play'));
        final glyph = _target(tester);
        await _tap(tester, find.widgetWithText(OutlinedButton, glyph));
        expect(find.text('1 / 5'), findsOneWidget);
        expect(fixture.launches.single.round.currentPrompt, isNull);
        fixture.now = fixture.now.add(evidenceDetailRetention);
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
        expect(fixture.launches.single.round.invalidated, isTrue);
        expect(fixture.launches.single.round.session, isNull);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(
            find.byWidgetPredicate((widget) =>
                widget is Text &&
                widget.data == glyph &&
                widget.style?.fontSize == 92),
            findsNothing);
        expect(
            find.byWidgetPredicate((widget) =>
                widget is Semantics &&
                (widget.properties.label?.startsWith('Target letter: ') ??
                    false)),
            findsNothing);
        expect(find.text('1 / 5'), findsNothing);
        expect(
            find.text('This round ended. Start a new round.'), findsOneWidget);
      } finally {
        await fixture.close(tester);
      }
    });

    testWidgets(
        'acknowledgement rejection keeps the actual commit without another write, practice $practice',
        (tester) async {
      final fixture = await _Fixture.create(AgeBand.preschool);
      fixture.rejectAcknowledgement = true;
      try {
        await fixture.pump(tester, practice: practice);
        await _tap(tester,
            find.text(practice ? 'Start personalized practice' : 'Let’s play'));
        await _tap(
            tester, find.widgetWithText(OutlinedButton, _target(tester)));
        expect(tester.takeException(), isNull);
        expect(fixture.launches.single.round.invalidated, isTrue);
        expect(
            find.text('This round ended. Start a new round.'), findsOneWidget);
        final activity = practice
            ? LearningActivityKind.personalizedPractice
            : LearningActivityKind.detective;
        final summary = (await fixture.repository.evidenceSummary('learnerA'))
            .activities[activity]!;
        expect([
          summary.attempts,
          summary.independentCorrect,
          summary.completedSessions
        ], [
          1,
          1,
          0
        ]);
        expect(fixture.repository.attemptedCommands, hasLength(1));
        expect(fixture.repository.legacyWriteCount, 0);
      } finally {
        await fixture.close(tester);
      }
    });
  }
}
