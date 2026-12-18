@TestOn('vm')
library;

import 'dart:io';

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/games/matching_framework_providers.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

class _Launch {
  _Launch(this.id, this.configuration, this.round);
  final String id;
  final GameConfiguration configuration;
  final GameRound round;
}

/// A broken test extension rejects the view acknowledgement after real SQL has
/// committed. It cannot invent evidence or replace the production repository.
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
      throw StateError('Synthetic acknowledgement failure');
  @override
  void applyAcknowledgedHint() => delegate.applyAcknowledgedHint();
  @override
  bool advanceEngine() => delegate.advanceEngine();
  @override
  void releaseEngine() => delegate.invalidate();
}

/// Test-only variant duplicates one visible tile of the unchanged Honey word.
/// This exercises control identity without adding a word or content to the app.
class _DuplicateTileRound extends GameRound {
  _DuplicateTileRound(
      WordBuilderConfiguration configuration, DateTime Function() clock)
      : _letters = configuration.word.letters,
        _tiles = [
          configuration.word.letters.first,
          ...configuration.word.letters
        ],
        super(
            activity: const LearningActivity(LearningActivityKind.wordBuilder),
            plannedItemCount: configuration.word.letters.length,
            clock: clock);
  List<String> _letters, _tiles;
  final _used = <String>{};
  int _position = 0;
  @override
  int get engineCompletedItemCount => _position;
  @override
  bool get engineFinished => _position == plannedItemCount;
  @override
  bool get engineAwaitingAdvance => false;
  @override
  bool get supportsHint => false;
  @override
  GamePrompt buildPrompt() => GamePrompt(
          ordinal: _position + 1,
          target: gameGlyphReference(_letters[_position]),
          choices: [
            for (var index = 0; index < _tiles.length; index++)
              GameChoice(
                  id: 'tile.$index',
                  glyph: _tiles[index],
                  enabled: !_used.contains('tile.$index')),
          ]);
  @override
  bool applyAcknowledgedAnswer(
      GameAnswerEvaluation answer, AssessmentResult result) {
    if (result.correct) {
      _used.add(answer.choice.id);
      _position++;
    }
    return result.correct;
  }

  @override
  void applyAcknowledgedHint() => throw StateError('No copying hint');
  @override
  bool advanceEngine() => false;
  @override
  void releaseEngine() {
    _letters = [];
    _tiles = [];
    _used.clear();
    _position = 0;
  }
}

class _Fixture {
  _Fixture(this.directory, this.temporaryRoot)
      : path = p.join(directory.path, 'sequencing.sqlite') {
    final registry = GameRegistry([
      for (final definition in GameRegistry.current.definitions.values)
        GameDefinition(
            id: definition.id,
            activity: definition.activity,
            createRound: (configuration, random, clock) {
              final original =
                  duplicateTileControls && definition.id == 'word-builder'
                      ? _DuplicateTileRound(
                          configuration as WordBuilderConfiguration, clock)
                      : definition.createRound(configuration,
                          random: random, clock: clock);
              final round = rejectAcknowledgement
                  ? _RejectingRound(original, clock)
                  : original;
              launches.add(_Launch(definition.id, configuration, round));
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
  bool duplicateTileControls = false;
  final launches = <_Launch>[];
  final connections = <FaultLearningRepository>[];
  late final ProviderContainer container;
  FaultLearningRepository get repository => connections.last;
  GameRound get round => launches.last.round;

  static Future<_Fixture> create({AgeBand age = AgeBand.preschool}) async {
    final root = Directory.systemTemp.resolveSymbolicLinksSync();
    final fixture = _Fixture(
        Directory.systemTemp.createTempSync('fidel_sequencing_framework_'),
        root);
    final seed = SqliteProfileRepository(sqlite3.open(fixture.path),
        clock: () => fixture.now);
    try {
      final first = ChildProfile(id: 'learnerA', ageBand: age);
      await seed.completeSetup(InitialJourneySetup(profile: first));
      await seed.replaceAll(
          [first, ChildProfile(id: 'learnerB', ageBand: AgeBand.earlyReader)]);
    } finally {
      seed.close();
    }
    await fixture.container.read(journeyProvider.notifier).ready;
    return fixture;
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: fidelTheme(), home: Scaffold(body: child))));
    await tester.pumpAndSettle();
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
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    for (final connection in connections) {
      connection.close();
    }
    final resolved = directory.resolveSymbolicLinksSync();
    if (p.dirname(resolved) != temporaryRoot ||
        !p.basename(resolved).startsWith('fidel_sequencing_framework_')) {
      throw StateError('Refusing cleanup outside the owned sequencing fixture');
    }
    directory.deleteSync(recursive: true);
  }
}

Future<void> _reveal(WidgetTester tester, Finder finder,
    {double delta = 150}) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, delta,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _tile(String id) =>
    find.byKey(ValueKey('word-${id.replaceAll('.', '-')}'));
Finder _wordTiles() => find.byWidgetPredicate((widget) =>
    widget is OutlinedButton &&
    widget.key is ValueKey<String> &&
    (widget.key! as ValueKey<String>).value.startsWith('word-tile-'));

Future<void> _correctWord(WidgetTester tester, _Fixture fixture) async {
  final prompt = fixture.round.currentPrompt!;
  final choice = prompt.choices.firstWhere(
      (choice) => choice.enabled && choice.glyph == prompt.targetGlyph);
  await _tap(tester, _tile(choice.id));
}

void main() {
  test(
      'generic composition preserves matching registry, clock and override seams',
      () {
    var now = DateTime.utc(2026, 12, 17);
    final container = ProviderContainer(overrides: [
      journeyClockProvider.overrideWithValue(() => now),
      matchingRandomFactoryProvider
          .overrideWithValue(() => SeededGameRandom(42)),
    ]);
    addTearDown(container.dispose);
    final configuration = MatchingConfiguration(ageBand: AgeBand.toddler);
    final matching = container.read(matchingRoundFactoryProvider)(
        'detective', configuration);
    final generic =
        container.read(gameRoundFactoryProvider)('detective', configuration);
    expect(matching.currentPrompt!.target, generic.currentPrompt!.target);
    expect(matching.currentPrompt!.choices.map((c) => c.glyph),
        generic.currentPrompt!.choices.map((c) => c.glyph));
    expect(matching.plannedItemCount, 3);
    final overridden = ProviderContainer(overrides: [
      matchingRoundFactoryProvider.overrideWithValue((_, __) => matching),
    ]);
    addTearDown(overridden.dispose);
    expect(
        overridden.read(matchingRoundFactoryProvider)(
            'detective', configuration),
        same(matching));
    for (final (ordinal, round) in [(1, matching), (2, generic)]) {
      // Pure binding fixture checks clock composition, not a storage commit.
      round.bind(createEvidenceSession(
          SessionIssueCommand(
              ticket: SessionIssueTicket(
                  databaseNonce: List.filled(32, 'a').join(),
                  nextOrdinal: ordinal,
                  learnerId: 'fixture',
                  learnerGeneration: 1),
              activity: round.activity,
              curriculumVersion: 'fidel-core-1',
              plannedItemCount: round.plannedItemCount),
          now));
    }
    now = now.add(evidenceDetailRetention);
    expect(matching.invalidated, isTrue);
    expect(generic.invalidated, isTrue);
  });

  testWidgets(
      'Train browses without a round and registry start always keeps seven slots',
      (tester) async {
    final fixture = await _Fixture.create(age: AgeBand.toddler);
    try {
      await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
      expect(fixture.launches, isEmpty);
      expect(fixture.sessionCount, 0);
      expect(find.text('0 / 7'), findsOneWidget);
      await _tap(tester, find.text('Start Family Train'));
      expect(fixture.launches.single.id, 'family-train');
      expect(fixture.launches.single.configuration,
          isA<FamilyTrainConfiguration>());
      expect(fixture.round.plannedItemCount, 7);
      expect(fixture.round.session!.plannedItemCount, 7);
      expect(fixture.round.currentPrompt!.targetGlyph, 'ሀ');
      await _reveal(tester, find.text('Which letter comes next?'));
      expect(find.byType(OutlinedButton), findsNWidgets(7));
      expect(fixture.sessionCount, 1);
      expect(fixture.repository.legacyWriteCount, 0);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Train refreshes same-target hint and wrong snapshots before further writes',
      (tester) async {
    final fixture = await _Fixture.create();
    try {
      await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
      await _tap(tester, find.text('Start Family Train'));
      final original = fixture.round.currentPrompt!;
      await _reveal(tester, find.text('Which letter comes next?'));
      final staleCorrect = tester
          .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, original.targetGlyph))
          .onPressed!;
      await _tap(tester, find.text('Hint'));
      expect(fixture.round.currentPrompt, isNot(same(original)));
      final commands = fixture.repository.commands.length;
      staleCorrect();
      await tester.pumpAndSettle();
      expect(fixture.repository.commands, hasLength(commands));
      final current = fixture.round.currentPrompt!;
      final wrong =
          current.choices.firstWhere((c) => c.glyph != current.targetGlyph);
      await _tap(tester, find.widgetWithText(OutlinedButton, wrong.glyph));
      expect(find.text('0 / 7'), findsOneWidget);
      await _tap(
          tester, find.widgetWithText(OutlinedButton, current.targetGlyph));
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.familyTrain]!;
      expect([summary.attempts, summary.incorrect, summary.assistedCorrect],
          [2, 1, 1]);
      expect(fixture.round.completedItemCount, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets('Train acknowledgement rejection preserves the one real commit',
      (tester) async {
    final fixture = await _Fixture.create();
    fixture.rejectAcknowledgement = true;
    try {
      await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
      await _tap(tester, find.text('Start Family Train'));
      await _tap(
          tester,
          find.widgetWithText(
              OutlinedButton, fixture.round.currentPrompt!.targetGlyph));
      expect(tester.takeException(), isNull);
      expect(fixture.round.invalidated, isTrue);
      expect(find.text('This round ended. Start a new round.'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(fixture.repository.attemptedCommands, hasLength(1));
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.familyTrain]!;
      expect([
        summary.attempts,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        1,
        1,
        0
      ]);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final deleted in [false, true]) {
    testWidgets(
        'Train clears selected family and placed glyph views, deleted $deleted',
        (tester) async {
      final fixture = await _Fixture.create();
      try {
        await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
        await _tap(tester, find.text('Start Family Train'));
        await _tap(
            tester,
            find.widgetWithText(
                OutlinedButton, fixture.round.currentPrompt!.targetGlyph));
        expect(find.text('1 / 7'), findsOneWidget);
        if (deleted) {
          await fixture.container.read(journeyProvider.notifier).profiles(
              (profiles) => profiles
                  .where((profile) => profile.id != 'learnerA')
                  .toList());
        } else {
          fixture.now = fixture.now.add(evidenceDetailRetention);
          await tester.pump(const Duration(minutes: 1));
        }
        await tester.pumpAndSettle();
        expect(fixture.round.invalidated, isTrue);
        expect(fixture.round.session, isNull);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.text('1 / 7'), findsNothing);
        final cars = tester
            .widgetList<Text>(find.byType(Text))
            .where((text) => text.style?.fontSize == 32)
            .toList();
        expect(cars, hasLength(7));
        expect(cars.every((text) => text.data == '·'), isTrue);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'Word browsing issues nothing and registry start keeps visible-copy configuration',
      (tester) async {
    final fixture = await _Fixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      expect(fixture.launches, isEmpty);
      expect(fixture.sessionCount, 0);
      expect(find.text(vocabulary.first.word), findsOneWidget);
      await _tap(tester, find.text('Build this word'));
      expect(fixture.launches.single.id, 'word-builder');
      final configuration =
          fixture.launches.single.configuration as WordBuilderConfiguration;
      expect(configuration.word, same(vocabulary.first));
      expect(fixture.round.plannedItemCount, vocabulary.first.letters.length);
      expect(fixture.round.session!.activity.skill,
          LearningSkill.wordTileSequencing);
      expect(fixture.round.supportsHint, isFalse);
      expect(find.text('Hint'), findsNothing);
      expect(_wordTiles(), findsNWidgets(2));
      expect(fixture.repository.legacyWriteCount, 0);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Word repeated visible glyph controls retain IDs and reject stale identical-tile input',
      (tester) async {
    final fixture = await _Fixture.create();
    fixture.duplicateTileControls = true;
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      expect(fixture.round.currentPrompt!.choices.map((choice) => choice.glyph),
          ['ማ', 'ማ', 'ር']);
      expect(_wordTiles(), findsNWidgets(3));
      final staleDuplicate =
          tester.widget<OutlinedButton>(_tile('tile.1')).onPressed!;
      await _tap(tester, _tile('tile.0'));
      expect(fixture.round.completedItemCount, 1);
      expect(tester.widget<OutlinedButton>(_tile('tile.0')).onPressed, isNull);
      expect(
          tester.widget<OutlinedButton>(_tile('tile.1')).onPressed, isNotNull);
      final commands = fixture.repository.commands.length;
      staleDuplicate();
      await tester.pumpAndSettle();
      expect(fixture.repository.commands, hasLength(commands));
      expect(fixture.round.completedItemCount, 1);
      await _tap(tester, _tile('tile.2'));
      expect(find.text('Word complete!'), findsOneWidget);
      expect(_wordTiles(), findsNWidgets(3));
      expect(
          tester
              .widgetList<OutlinedButton>(_wordTiles())
              .every((button) => button.onPressed == null),
          isTrue);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.wordBuilder]!;
      expect([
        summary.attempts,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        2,
        2,
        1
      ]);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Word lost final finish keeps navigation blocked until exact retry',
      (tester) async {
    final fixture = await _Fixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      final nextFinder = find.widgetWithText(TextButton, 'Next word');
      await tester.scrollUntilVisible(nextFinder, 150,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      final staleNext = tester.widget<TextButton>(nextFinder).onPressed!;
      await _tap(tester, find.text('Build this word'));
      await _correctWord(tester, fixture);
      fixture.repository.loseFinishReply = true;
      await _correctWord(tester, fixture);
      final finish = fixture.repository.commands.last;
      expect(finish.kind, DurableEvidenceCommandKind.finish);
      expect(fixture.round.finished, isFalse);
      expect(fixture.round.completedItemCount, 1);
      expect(find.text('Word complete!'), findsNothing);
      await _reveal(tester, nextFinder);
      expect(tester.widget<TextButton>(nextFinder).onPressed, isNull);
      staleNext();
      await tester.pumpAndSettle();
      expect(fixture.round.invalidated, isFalse);
      await _reveal(tester, find.text(vocabulary.first.word), delta: -150);
      expect(find.text(vocabulary.first.word), findsOneWidget);
      expect(fixture.sessionCount, 1);
      expect(fixture.launches, hasLength(1));
      await _tap(tester, find.text('Retry save'));
      expect(fixture.repository.commands.last.matches(finish), isTrue);
      expect(find.text('Word complete!'), findsOneWidget);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.wordBuilder]!;
      expect([
        summary.attempts,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        2,
        2,
        1
      ]);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Word acknowledgement rejection retains the one real outcome only',
      (tester) async {
    final fixture = await _Fixture.create();
    fixture.rejectAcknowledgement = true;
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      await _correctWord(tester, fixture);
      expect(tester.takeException(), isNull);
      expect(fixture.round.invalidated, isTrue);
      expect(_wordTiles(), findsNothing);
      expect(find.text('This round ended. Start a new round.'), findsOneWidget);
      expect(fixture.repository.attemptedCommands, hasLength(1));
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.wordBuilder]!;
      expect([
        summary.attempts,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        1,
        1,
        0
      ]);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final deleted in [false, true]) {
    testWidgets('Word clears completed tile layout, deleted $deleted',
        (tester) async {
      final fixture = await _Fixture.create();
      try {
        await fixture.pump(tester, const ReadingScreen(amharic: false));
        await _tap(tester, find.text('Build this word'));
        await _correctWord(tester, fixture);
        await _correctWord(tester, fixture);
        expect(find.text('Word complete!'), findsOneWidget);
        expect(_wordTiles(), findsNWidgets(2));
        if (deleted) {
          await fixture.container.read(journeyProvider.notifier).profiles(
              (profiles) => profiles
                  .where((profile) => profile.id != 'learnerA')
                  .toList());
        } else {
          fixture.now = fixture.now.add(evidenceDetailRetention);
          await tester.pump(const Duration(minutes: 1));
        }
        await tester.pumpAndSettle();
        expect(fixture.round.invalidated, isTrue);
        expect(fixture.round.session, isNull);
        expect(_wordTiles(), findsNothing);
        expect(find.text('Word complete!'), findsNothing);
        // The unchanged vocabulary card remains browsing content.
        expect(find.text(vocabulary.first.word), findsOneWidget);
        if (!deleted) {
          final summary = (await fixture.repository.evidenceSummary('learnerA'))
              .activities[LearningActivityKind.wordBuilder]!;
          expect([summary.attempts, summary.completedSessions], [2, 1]);
        }
      } finally {
        await fixture.close(tester);
      }
    });
  }
}
