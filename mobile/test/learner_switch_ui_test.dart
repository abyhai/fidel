@TestOn('vm')
library;

import 'dart:async';

import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/learner_switch_providers.dart';
import 'package:fidel_kids/features/journey/journey_landing.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_lifecycle_widget_fixture.dart';

/// Publishes a delayed hydration of an actual SQLite snapshot while a reply is
/// held. It fabricates no profile, preference, reservation or receipt.
class _HydratingJourneyController extends JourneyController {
  _HydratingJourneyController(super.ref);
  void publishCommitted(JourneySnapshot snapshot) {
    state = JourneyState(snapshot: snapshot);
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  final scrollable = find.byType(Scrollable).first;
  if (finder.evaluate().isEmpty) {
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(finder, 160, scrollable: scrollable);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

VoidCallback _callback(WidgetTester tester, Finder finder) =>
    tester.widget<ButtonStyleButton>(finder).onPressed!;

Future<void> _app(WidgetTester tester, LifecycleWidgetFixture fixture) async {
  await tester.pumpWidget(UncontrolledProviderScope(
      container: fixture.container,
      child: MediaQuery(
          data: MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(fixture.textScale)),
          child: const FidelKidsApp())));
  await tester.pumpAndSettle();
}

Future<void> _detective(
    WidgetTester tester, LifecycleWidgetFixture fixture) async {
  await _tap(tester, find.text(fixture.amharic ? 'ጨዋታ' : 'Play'));
  await _tap(tester, find.text(fixture.amharic ? 'እንጫወት' : 'Let’s play'));
}

Future<void> _answer(WidgetTester tester, GameRound round,
    {bool correct = true, bool word = false}) async {
  final prompt = round.currentPrompt!;
  final choice = prompt.choices.firstWhere(
      (c) => c.enabled && ((c.glyph == prompt.targetGlyph) == correct));
  await _tap(
      tester,
      word
          ? _key('word-${choice.id.replaceAll('.', '-')}')
          : find.widgetWithText(OutlinedButton, choice.glyph));
}

Future<void> _family(WidgetTester tester, {bool amharic = false}) =>
    _tap(tester, find.byTooltip(amharic ? 'የቤተሰብ መለያዎች' : 'Family profiles'));

Future<void> _owner(
    WidgetTester tester, LifecycleWidgetFixture fixture, String kind) async {
  await _ownerIntro(tester, kind);
  await _tap(tester, find.text(_startLabel(kind)));
}

String _startLabel(String kind) => switch (kind) {
      'detective' => 'Let’s play',
      'practice' => 'Start personalized practice',
      'train' => 'Start Family Train',
      _ => 'Build this word',
    };

Future<void> _ownerIntro(WidgetTester tester, String kind) async {
  if (kind == 'word') {
    await _tap(tester, find.text('Read'));
  } else {
    await _tap(tester, find.text('Play'));
    if (kind == 'practice') {
      await _tap(tester, find.text('My practice'));
    } else if (kind == 'train') {
      await _tap(tester, find.text('Family Train'));
    }
  }
}

Future<void> _ownerFamily(WidgetTester tester, String kind) async {
  if (kind != 'train') return _family(tester);
  // Train has no Family toolbar: compose the actual route above this owner.
  Navigator.of(tester.element(find.byType(Scaffold).last))
      .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, int ordinal,
        {bool chooser = false, bool amharic = false}) =>
    _tap(tester,
        find.text(chooser && amharic ? 'ተጫዋች $ordinal' : 'Explorer $ordinal'));

List<DurableEvidenceCommand> _commands(LifecycleWidgetFixture fixture,
        [DurableEvidenceCommandKind? kind]) =>
    fixture.connections
        .expand((c) => c.observed)
        .where((c) => kind == null || c.kind == kind)
        .toList();
String? _active(LifecycleWidgetFixture fixture) =>
    fixture.container.read(activeChildProvider);

void _checkRetired(DurableEvidenceSession session) {
  expect(session.session.status, LearningSessionStatus.abandoned);
  expect(session.completion, isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final entry in {
      'Nunito': [
        'Nunito.ttf',
        'Nunito-600.ttf',
        'Nunito-700.ttf',
        'Nunito-800.ttf',
        'Nunito-900.ttf'
      ],
      'NotoSansEthiopic': ['NotoSansEthiopic.ttf', 'NotoSansEthiopic-700.ttf'],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final file in entry.value) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });

  testWidgets('Family retries the original assisted answer before retirement',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
    try {
      await _app(tester, fixture);
      await _detective(tester, fixture);
      final round = fixture.round;
      final id = round.session!.id;
      await _tap(tester, find.text('Hint'));
      await _answer(tester, round, correct: false);
      fixture.repository.failKind = DurableEvidenceCommandKind.attempt;
      await _answer(tester, round);
      final original = _commands(fixture).last;
      expect(round.completedItemCount, 0);
      await _family(tester);
      await _choose(tester, 2);
      expect(_active(fixture), 'learnerA');
      expect(_key('learner-switch-retry'), findsOneWidget);
      await _tap(tester, _key('learner-switch-retry'));
      expect(fixture.round, same(round));
      expect(
          _commands(fixture).where((c) => c.id == original.id), hasLength(2));
      final saved = await fixture.repository.loadEvidenceSession(id);
      expect(saved.attempts, hasLength(2));
      expect(
          saved.attempts.last.result.assistance, AssistanceLevel.hintAndRetry);
      expect(round.completedItemCount, 1);
      expect(_active(fixture), 'learnerA');
      await _tap(tester, _key('learner-switch-confirm'));
      expect(_active(fixture), 'learnerB');
      _checkRetired(await fixture.repository.loadEvidenceSession(id));
      expect(
          _commands(fixture, DurableEvidenceCommandKind.abandon), hasLength(1));
      expect(fixture.sessionCount, 1);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.detective]!;
      expect([
        summary.attempts,
        summary.incorrect,
        summary.assistedCorrect,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        2,
        1,
        1,
        0,
        0
      ]);
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(round.invalidated, isTrue);
      expect(find.text('Let’s play'), findsOneWidget);
      await _tap(tester, find.text('Let’s play'));
      expect(fixture.round.session!.learnerId, 'learnerB');
      expect(fixture.round.currentPrompt!.choices, hasLength(4));
      expect(fixture.round.plannedItemCount, 7);
      expect(fixture.sessionCount, 2);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'post-switch toddler menu clears the previous manual choice count',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      expect(
          await fixture.container.read(journeyProvider.notifier).profiles(
              (profiles) => [
                    profiles.first,
                    ChildProfile(id: 'learnerB', ageBand: AgeBand.toddler)
                  ]),
          isTrue);
      await _app(tester, fixture);
      await _tap(tester, find.text('Play'));
      await _tap(tester, find.widgetWithText(ChoiceChip, '4 choices'));
      await _tap(tester, find.text('Let’s play'));
      expect(fixture.round.currentPrompt!.choices, hasLength(4));
      final id = fixture.round.session!.id;
      await _family(tester);
      await _choose(tester, 2);
      expect(_active(fixture), 'learnerA');
      expect(fixture.sessionCount, 1);
      await _tap(tester, _key('learner-switch-confirm'));
      expect(_active(fixture), 'learnerB');
      _checkRetired(await fixture.repository.loadEvidenceSession(id));
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final count in [2, 3, 4]) {
        final choice = find.widgetWithText(ChoiceChip, '$count choices');
        await _reveal(tester, choice);
        expect(tester.widget<ChoiceChip>(choice).selected, count == 2,
            reason:
                'The actual menu must clear A\'s manual4 override for toddlerB.');
      }
      await _reveal(tester, find.text('3 matches · take your time'));
      expect(find.text('3 matches · take your time'), findsOneWidget);
      expect(fixture.sessionCount, 1,
          reason: 'A reset introduction must not reserve a B round.');
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final lostReply in [false, true]) {
    testWidgets('Family keeps the pending Start ticket: lost=$lostReply',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await _app(tester, fixture);
        fixture.repository.failIssue = !lostReply;
        fixture.repository.loseIssueReply = lostReply;
        await _detective(tester, fixture);
        final candidate = fixture.round;
        final issue = fixture.connections.expand((c) => c.issues).single;
        expect(candidate.session, isNull);
        expect(fixture.sessionCount, 1);
        await _family(tester);
        await _choose(tester, 2);
        expect(_active(fixture), 'learnerA');
        await _tap(tester, _key('learner-switch-retry'));
        expect(fixture.round, same(candidate));
        expect(candidate.session!.learnerId, 'learnerA');
        final issues = fixture.connections.expand((c) => c.issues).toList();
        expect(issues, hasLength(2));
        expect(issues.every((c) => c.matches(issue)), isTrue);
        expect(fixture.connections.fold(0, (n, c) => n + c.prepares), 1);
        expect(_active(fixture), 'learnerA');
        await _tap(tester, _key('learner-switch-confirm'));
        expect(_active(fixture), 'learnerB');
        _checkRetired(await fixture.repository
            .loadEvidenceSession(issue.ticket.sessionId));
        expect(fixture.sessionCount, 1);
        expect(
            (await fixture.repository.evidenceSummary('learnerA')).activities,
            isEmpty);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets('pushed Practice confirms the exact lost finish before selection',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
    try {
      await _app(tester, fixture);
      await _tap(tester, find.text('Play'));
      await _tap(tester, find.text('My practice'));
      await _tap(tester, find.text('Start personalized practice'));
      final round = fixture.round;
      final id = round.session!.id;
      for (var i = 0; i < 2; i++) {
        await _answer(tester, round);
        await _tap(tester, find.widgetWithText(FilledButton, 'Next'));
      }
      fixture.repository.loseKind = DurableEvidenceCommandKind.finish;
      await _answer(tester, round);
      expect(round.finished, isFalse);
      final finish =
          _commands(fixture, DurableEvidenceCommandKind.finish).single;
      await _family(tester);
      await _choose(tester, 2);
      expect(_active(fixture), 'learnerA');
      await _tap(tester, _key('learner-switch-retry'));
      expect(_active(fixture), 'learnerB');
      expect(_commands(fixture, DurableEvidenceCommandKind.abandon), isEmpty);
      expect(
          _commands(fixture, DurableEvidenceCommandKind.finish)
              .every((c) => c.id == finish.id),
          isTrue);
      final saved = await fixture.repository.loadEvidenceSession(id);
      expect(saved.attempts, hasLength(3));
      expect(saved.completion, isNotNull);
      expect(
          (await fixture.repository.evidenceSummary('learnerA'))
              .activities[LearningActivityKind.personalizedPractice]!
              .completedSessions,
          1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Start personalized practice'), findsOneWidget);
      await _tap(tester, find.text('Start personalized practice'));
      expect(fixture.round.session!.learnerId, 'learnerB');
      expect(fixture.round.plannedItemCount, 7);
      expect(fixture.sessionCount, 2);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets('Train registration retires only its original hinted round',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await _app(tester, fixture);
      await _tap(tester, find.text('Play'));
      await _tap(tester, find.text('Family Train'));
      await _tap(tester, find.text('Start Family Train'));
      final round = fixture.round;
      final id = round.session!.id;
      await _tap(tester, find.text('Hint'));
      await _answer(tester, round, correct: false);
      // Compose the real Family route above Train; no covered root callback.
      final context = tester.element(find.byType(Scaffold).last);
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
      await tester.pumpAndSettle();
      await _choose(tester, 2);
      await _tap(tester, _key('learner-switch-confirm'));
      _checkRetired(await fixture.repository.loadEvidenceSession(id));
      expect(round.invalidated, isTrue);
      expect(_active(fixture), 'learnerB');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Start Family Train'), findsOneWidget);
      await _tap(tester, find.text('Start Family Train'));
      expect(fixture.round.session!.learnerId, 'learnerB');
      expect(fixture.round.plannedItemCount, 7);
      expect(fixture.sessionCount, 2);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.familyTrain]!;
      expect([summary.attempts, summary.incorrect, summary.completedSessions],
          [1, 1, 0]);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final completed in [false, true]) {
    testWidgets(
        'Word ${completed ? 'completed' : 'idle'} view resets without synthetic evidence',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await _app(tester, fixture);
        await _tap(tester, find.text('Read'));
        await _tap(tester, find.byTooltip(RegExp(r'^Word 2:')));
        GameRound? previous;
        if (completed) {
          await _tap(tester, find.text('Build this word'));
          previous = fixture.round;
          while (!previous.finished) {
            await _answer(tester, previous, word: true);
          }
          expect(previous.completedItemCount, 2);
        }
        final before = fixture.sessionCount;
        await _family(tester);
        await _choose(tester, 2);
        expect(_active(fixture), 'learnerB');
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon), isEmpty);
        expect(fixture.sessionCount, before);
        await tester.pageBack();
        await tester.pumpAndSettle();
        final first = tester.widget<Semantics>(find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                (widget.properties.label?.startsWith('Word 1:') ?? false)));
        expect(first.properties.selected, isTrue);
        expect(find.text('Well done!'), findsNothing);
        expect(find.text('Build this word'), findsOneWidget);
        await _tap(tester, find.text('Build this word'));
        expect(fixture.round.session!.learnerId, 'learnerB');
        expect(fixture.round.plannedItemCount, 2);
        expect(fixture.sessionCount, before + 1);
        if (previous != null) expect(previous.invalidated, isTrue);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'null-active chooser hides callbacks but keeps the pending original save',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
    try {
      await _app(tester, fixture);
      await _detective(tester, fixture);
      final round = fixture.round;
      final id = round.session!.id;
      final target = round.currentPrompt!.targetGlyph;
      await _reveal(tester, find.widgetWithText(OutlinedButton, target));
      final staleAnswer =
          _callback(tester, find.widgetWithText(OutlinedButton, target));
      fixture.repository.failKind = DurableEvidenceCommandKind.attempt;
      await _answer(tester, round);
      await _reveal(tester, find.widgetWithText(FilledButton, 'Retry save'));
      final staleRetry =
          _callback(tester, find.widgetWithText(FilledButton, 'Retry save'));
      final before = _commands(fixture).length;
      expect(
          await fixture.container
              .read(journeyProvider.notifier)
              .selectLearner(null),
          isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(LearnerChooser), findsOneWidget);
      expect(find.byType(GameScreen), findsNothing);
      expect(find.bySemanticsLabel('Target letter: $target'), findsNothing);
      staleAnswer();
      staleRetry();
      await tester.pumpAndSettle();
      expect(_commands(fixture), hasLength(before));
      expect(round.session!.learnerId, 'learnerA');
      await _choose(tester, 2, chooser: true);
      await _tap(tester, _key('learner-switch-retry'));
      expect(_active(fixture), isNull);
      await _tap(tester, _key('learner-switch-confirm'));
      expect(_active(fixture), 'learnerB');
      _checkRetired(await fixture.repository.loadEvidenceSession(id));
      expect(round.invalidated, isTrue);
      expect(fixture.sessionCount, 1);
      expect(find.text('Let’s play'), findsOneWidget);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final kind in ['detective', 'practice', 'train', 'word']) {
    testWidgets(
        '$kind cancel after lost abandon ACK permits one explicit fresh original-learner Start',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await _app(tester, fixture);
        await _owner(tester, fixture, kind);
        final round = fixture.round;
        final id = round.session!.id;
        fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
        await _ownerFamily(tester, kind);
        await _choose(tester, 2);
        await _tap(tester, _key('learner-switch-confirm'));
        _checkRetired(await fixture.repository.loadEvidenceSession(id));
        expect(_active(fixture), 'learnerA');
        await _tap(tester, _key('learner-switch-cancel'));
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tap(tester, find.widgetWithText(FilledButton, 'Retry save'));
        expect(round.invalidated, isTrue);
        expect(_active(fixture), 'learnerA');
        await _tap(
            tester,
            find.text(switch (kind) {
              'detective' => 'Let’s play',
              'practice' => 'Start personalized practice',
              'train' => 'Start Family Train',
              _ => 'Build this word',
            }));
        expect(fixture.round, isNot(same(round)));
        expect(fixture.round.session!.learnerId, 'learnerA');
        expect(fixture.sessionCount, 2);
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon),
            hasLength(2));
        expect(
            _commands(fixture, DurableEvidenceCommandKind.abandon)
                .map((c) => c.id)
                .toSet(),
            hasLength(1));
      } finally {
        await fixture.close(tester);
      }
    });
  }

  for (final read in [false, true]) {
    testWidgets(
        'passive root ${read ? 'Read' : 'Play'} hydration retains A until explicit B switch',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await _app(tester, fixture);
        if (read) {
          await _tap(tester, find.text('Read'));
          await _tap(tester, find.text('Build this word'));
        } else {
          await _detective(tester, fixture);
        }
        final round = fixture.round;
        final id = round.session!.id;
        final count = _commands(fixture).length;
        expect(
            await fixture.container
                .read(journeyProvider.notifier)
                .selectLearner('learnerB'),
            isTrue);
        await tester.pumpAndSettle();
        expect(fixture.round, same(round));
        expect(round.session!.learnerId, 'learnerA');
        expect(_commands(fixture), hasLength(count));
        expect(fixture.sessionCount, 1);
        await _family(tester);
        await _choose(tester, 2);
        expect(_key('learner-switch-confirm'), findsOneWidget);
        await _tap(tester, _key('learner-switch-confirm'));
        _checkRetired(await fixture.repository.loadEvidenceSession(id));
        expect(_active(fixture), 'learnerB');
        expect(round.invalidated, isTrue);
        expect(fixture.sessionCount, 1);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(
            find.text(read ? 'Build this word' : 'Let’s play'), findsOneWidget);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets('passive B hydration cannot relabel a pre-issue A launch',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await _app(tester, fixture);
      fixture.repository.failIssue = true;
      await _detective(tester, fixture);
      final candidate = fixture.round;
      final issue = fixture.connections.expand((c) => c.issues).single;
      expect(candidate.session, isNull);
      expect(
          await fixture.container
              .read(journeyProvider.notifier)
              .selectLearner('learnerB'),
          isTrue);
      await tester.pumpAndSettle();
      expect(fixture.connections.expand((c) => c.issues), hasLength(1));
      expect(fixture.sessionCount, 1);
      await _family(tester);
      await _choose(tester, 2);
      expect(_key('learner-switch-retry'), findsOneWidget,
          reason: 'The original launch ID prevents a same-active B shortcut.');
      await _tap(tester, _key('learner-switch-retry'));
      expect(candidate.session!.learnerId, 'learnerA');
      expect(candidate.session!.id, issue.ticket.sessionId);
      await _tap(tester, _key('learner-switch-confirm'));
      _checkRetired(
          await fixture.repository.loadEvidenceSession(issue.ticket.sessionId));
      expect(_active(fixture), 'learnerB');
      expect(fixture.sessionCount, 1);
      expect(fixture.connections.fold(0, (n, c) => n + c.prepares), 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'failed preference selection retries without repeating committed retirement',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await _app(tester, fixture);
      await _detective(tester, fixture);
      final round = fixture.round;
      final id = round.session!.id;
      await _answer(tester, round);
      fixture.repository.failSelect = true;
      await _family(tester);
      await _choose(tester, 2);
      await _tap(tester, _key('learner-switch-confirm'));
      _checkRetired(await fixture.repository.loadEvidenceSession(id));
      expect(_active(fixture), 'learnerA');
      expect(
          fixture.container.read(learnerSwitchStateProvider).selectionCommitted,
          isFalse);
      expect(
          find.text(
              'We could not confirm the switch. Saved answers stay. Try again.'),
          findsOneWidget);
      await _tap(tester, _key('learner-switch-retry'));
      expect(_active(fixture), 'learnerB');
      expect(
          _commands(fixture, DurableEvidenceCommandKind.abandon), hasLength(1));
      expect(fixture.sessionCount, 1);
      final saved = await fixture.repository.loadEvidenceSession(id);
      expect(saved.attempts, hasLength(1));
      expect(saved.attempts.single.result.independentlyCorrect, isTrue);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'deleting a waiting destination cancels its stale Family confirmation',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await _app(tester, fixture);
      await _detective(tester, fixture);
      final round = fixture.round;
      await _family(tester);
      await _choose(tester, 2);
      await _reveal(tester, _key('learner-switch-confirm'));
      final stale = _callback(tester, _key('learner-switch-confirm'));
      final count = _commands(fixture).length;
      expect(
          await fixture.container.read(journeyProvider.notifier).profiles(
              (profiles) => profiles.where((p) => p.id != 'learnerB').toList()),
          isTrue);
      await tester.pumpAndSettle();
      stale();
      await tester.pumpAndSettle();
      expect(_active(fixture), 'learnerA');
      expect(
          fixture.container.read(learnerSwitchStateProvider).request, isNull);
      expect(_commands(fixture), hasLength(count));
      expect(round.session!.status, LearningSessionStatus.active);
      expect(fixture.sessionCount, 1);
      expect(fixture.connections.expand((c) => c.selections), isEmpty);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final kind in ['detective', 'practice', 'train', 'word']) {
    for (final mode in ['beforeIssue', 'lostReply', 'delayedReply']) {
      testWidgets('$kind deleted launch cannot bind a re-added learner: $mode',
          (tester) async {
        final fixture = await LifecycleWidgetFixture.create(extraOverrides: [
          journeyProvider
              .overrideWith((ref) => _HydratingJourneyController(ref)),
        ]);
        final barrier = Completer<void>();
        try {
          await _app(tester, fixture);
          await _ownerIntro(tester, kind);
          final port = fixture.repository;
          port.failIssue = mode == 'beforeIssue';
          port.loseIssueReply = mode == 'lostReply';
          if (mode == 'delayedReply') {
            port.issueReplyEntered = Completer<void>();
            port.issueReplyBarrier = barrier;
            await _reveal(tester, find.text(_startLabel(kind)));
            await tester.tap(find.text(_startLabel(kind)));
            await tester.pump();
            await port.issueReplyEntered!.future;
          } else {
            await _tap(tester, find.text(_startLabel(kind)));
          }
          final candidate = fixture.round;
          final original = port.issues.single;
          expect(candidate.session, isNull);
          VoidCallback? staleRetry;
          if (mode != 'delayedReply') {
            await _reveal(
                tester, find.widgetWithText(FilledButton, 'Retry save'));
            staleRetry = _callback(
                tester, find.widgetWithText(FilledButton, 'Retry save'));
          }
          // A committed deletion is published before the old load replies.
          final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.earlyReader);
          await port.delegate.replaceAll([b]);
          final controller = fixture.container.read(journeyProvider.notifier)
              as _HydratingJourneyController;
          controller.publishCommitted(await port.delegate.loadJourney());
          await tester.pump();
          expect(fixture.sessionCount, 0);
          await port.delegate.replaceAll(
              [b, ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler)]);
          await port.delegate.selectActiveProfile('learnerA');
          controller.publishCommitted(await port.delegate.loadJourney());
          if (!barrier.isCompleted) barrier.complete();
          await tester.pumpAndSettle();
          staleRetry?.call();
          await tester.pumpAndSettle();
          expect(candidate.session, isNull,
              reason: 'A late old-incarnation ACK must never bind.');
          expect(fixture.sessionCount, 0);
          expect(fixture.connections.expand((c) => c.issues), hasLength(1));
          expect(_commands(fixture), isEmpty);
          port.failIssue = false;
          port.loseIssueReply = false;
          await _tap(tester, find.text(_startLabel(kind)));
          expect(fixture.round.session!.learnerId, 'learnerA');
          expect(fixture.sessionCount, 1);
          final fresh = fixture.connections.expand((c) => c.issues).last;
          expect(fresh.ticket.learnerGeneration,
              greaterThan(original.ticket.learnerGeneration));
          expect(fresh.ticket.sessionId, isNot(original.ticket.sessionId));
          expect(
              (await fixture.repository.evidenceSummary('learnerA')).activities,
              isEmpty);
        } finally {
          if (!barrier.isCompleted) barrier.complete();
          await fixture.close(tester);
        }
      });
    }
  }

  testWidgets(
      'deleted Practice preparation cannot publish an old delayed error',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(extraOverrides: [
      journeyProvider.overrideWith((ref) => _HydratingJourneyController(ref)),
    ]);
    final barrier = Completer<void>();
    try {
      await _app(tester, fixture);
      await _ownerIntro(tester, 'practice');
      final port = fixture.repository;
      port.profileLoadEntered = Completer<void>();
      port.profileLoadBarrier = barrier;
      port.failProfileLoad = true;
      await _reveal(tester, find.text('Start personalized practice'));
      await tester.tap(find.text('Start personalized practice'));
      await tester.pump();
      await port.profileLoadEntered!.future;
      final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.earlyReader);
      await port.delegate.replaceAll([b]);
      final controller = fixture.container.read(journeyProvider.notifier)
          as _HydratingJourneyController;
      controller.publishCommitted(await port.delegate.loadJourney());
      await tester.pump();
      await port.delegate.replaceAll(
          [b, ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler)]);
      await port.delegate.selectActiveProfile('learnerA');
      controller.publishCommitted(await port.delegate.loadJourney());
      barrier.complete();
      await tester.pumpAndSettle();
      expect(find.text('Unable to load practice. Please retry.'), findsNothing);
      expect(fixture.sessionCount, 0);
      expect(fixture.connections, hasLength(1));
      port.failProfileLoad = false;
      await _tap(tester, find.text('Start personalized practice'));
      expect(fixture.connections, hasLength(1),
          reason: 'A stale load error must not request a repository reopen.');
      expect(fixture.round.session!.learnerId, 'learnerA');
      expect(fixture.round.plannedItemCount, 3);
      expect(fixture.sessionCount, 1);
    } finally {
      if (!barrier.isCompleted) barrier.complete();
      await fixture.close(tester);
    }
  });

  for (final lifecycle in [false, true]) {
    testWidgets(
        'old Family confirmation never revives after ${lifecycle ? 'inactive/resume' : 'cover/pop'}',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await _app(tester, fixture);
        await _detective(tester, fixture);
        final round = fixture.round;
        await _family(tester);
        await _choose(tester, 2);
        await _reveal(tester, _key('learner-switch-confirm'));
        final stale = _callback(tester, _key('learner-switch-confirm'));
        final before = _commands(fixture).length;
        if (lifecycle) {
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          stale();
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          stale();
        } else {
          final navigator =
              Navigator.of(tester.element(_key('learner-switch-confirm')));
          navigator.push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Cover'))));
          stale();
          await tester.pumpAndSettle();
          navigator.pop();
          stale();
        }
        await tester.pumpAndSettle();
        stale();
        await tester.pumpAndSettle();
        expect(_commands(fixture), hasLength(before));
        expect(_active(fixture), 'learnerA');
        expect(round.session!.status, LearningSessionStatus.active);
        expect(
            fixture.container.read(learnerSwitchStateProvider).request, isNull);
        await _choose(tester, 2);
        await _tap(tester, _key('learner-switch-confirm'));
        expect(_active(fixture), 'learnerB');
      } finally {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'covered valid abandon ACK retires A without selecting or navigating',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    final barrier = Completer<void>();
    try {
      await _app(tester, fixture);
      await _detective(tester, fixture);
      final round = fixture.round;
      final id = round.session!.id;
      await _family(tester);
      await _choose(tester, 2);
      await _reveal(tester, _key('learner-switch-confirm'));
      final port = fixture.repository;
      port.barrierKind = DurableEvidenceCommandKind.abandon;
      port.commandEntered = Completer<void>();
      port.commandBarrier = barrier;
      final navigator =
          Navigator.of(tester.element(_key('learner-switch-confirm')));
      await tester.tap(_key('learner-switch-confirm'));
      await tester.pump();
      await port.commandEntered!.future;
      navigator.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Cover'))));
      await tester.pump();
      barrier.complete();
      await tester.pumpAndSettle();
      expect(find.text('Cover'), findsOneWidget);
      expect(_active(fixture), 'learnerA');
      expect(round.invalidated, isTrue);
      _checkRetired(await fixture.repository.loadEvidenceSession(id));
      expect(fixture.connections.expand((c) => c.selections), isEmpty);
      expect(fixture.sessionCount, 1);
    } finally {
      if (!barrier.isCompleted) barrier.complete();
      await fixture.close(tester);
    }
  });

  testWidgets(
      'covered selection ACK preserves saved choice and cleans the original safe view',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    final barrier = Completer<void>();
    try {
      await _app(tester, fixture);
      await _tap(tester, find.text('Read'));
      await _tap(tester, find.byTooltip(RegExp(r'^Word 2:')));
      await _family(tester);
      await _reveal(tester, find.text('Explorer 2'));
      final port = fixture.repository;
      port.selectEntered = Completer<void>();
      port.selectBarrier = barrier;
      final navigator = Navigator.of(tester.element(find.text('Explorer 2')));
      await tester.tap(find.text('Explorer 2'));
      await tester.pump();
      await port.selectEntered!.future;
      navigator.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Cover'))));
      await tester.pump();
      barrier.complete();
      await tester.pumpAndSettle();
      expect(_active(fixture), 'learnerB');
      expect(find.text('Cover'), findsOneWidget);
      expect(
          fixture.container.read(learnerSwitchStateProvider).selectionCommitted,
          isTrue);
      expect(fixture.sessionCount, 0);
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<Semantics>(find.byWidgetPredicate((widget) =>
                  widget is Semantics &&
                  (widget.properties.label?.startsWith('Word 1:') ?? false)))
              .properties
              .selected,
          isTrue);
    } finally {
      if (!barrier.isCompleted) barrier.complete();
      await fixture.close(tester);
    }
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'late eighth learner reveals inline confirmation at320px 2x: am=$amharic',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final fixture = await LifecycleWidgetFixture.create(amharic: amharic);
      fixture.textScale = 2;
      try {
        await fixture.container
            .read(journeyProvider.notifier)
            .profiles((profiles) => [
                  ...profiles,
                  for (var i = 3; i <= 8; i++)
                    ChildProfile(id: 'learner$i', ageBand: AgeBand.toddler),
                ]);
        await _app(tester, fixture);
        await _detective(tester, fixture);
        await _family(tester, amharic: amharic);
        await _tap(tester, find.text(amharic ? 'ተጫዋች 8' : 'Explorer 8'));
        expect(_active(fixture), 'learnerA');
        expect(_key('learner-switch-notice').hitTestable(), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(
            MediaQuery.textScalerOf(
                    tester.element(_key('learner-switch-notice')))
                .scale(10),
            20);
        await _reveal(tester, _key('learner-switch-confirm'));
        expect(_key('learner-switch-confirm').hitTestable(), findsOneWidget);
        expect(tester.getSize(_key('learner-switch-confirm')).height,
            greaterThanOrEqualTo(44));
        expect(tester.getSize(_key('learner-switch-cancel')).height,
            greaterThanOrEqualTo(44));
        final semanticNodes = tester.binding.renderViews.single.owner!
            .semanticsOwner!.rootSemanticsNode!
            .toStringDeep();
        expect(semanticNodes, contains('isLiveRegion'));
        await _tap(tester, _key('learner-switch-cancel'));
        expect(_active(fixture), 'learnerA');
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon), isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
        await fixture.close(tester);
      }
    });
  }
}
