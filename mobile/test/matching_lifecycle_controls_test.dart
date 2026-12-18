@TestOn('vm')
library;

import 'package:fidel_kids/core/audio/audio_preference_scope.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_lifecycle_widget_fixture.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    final scrollable = find.byType(Scrollable).first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(finder, 160, scrollable: scrollable);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _key(String value) => find.byKey(ValueKey(value));
VoidCallback _callback(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(_key(key)).onPressed!;

Future<void> _launch(WidgetTester tester, LifecycleWidgetFixture fixture,
    {bool practice = false}) async {
  await fixture.pump(
      tester,
      practice
          ? PersonalizedPractice(amharic: fixture.amharic)
          : GameScreen(amharic: fixture.amharic),
      pushed: practice);
  await _tap(
      tester,
      find.text(practice
          ? (fixture.amharic ? 'የእኔን ልምምድ ጀምር' : 'Start personalized practice')
          : (fixture.amharic ? 'እንጫወት' : 'Let’s play')));
}

Future<void> _answer(WidgetTester tester, LifecycleWidgetFixture fixture,
    {bool correct = true}) async {
  final prompt = fixture.round.currentPrompt!;
  final choice = prompt.choices.firstWhere(
      (c) => c.enabled && ((c.glyph == prompt.targetGlyph) == correct));
  await _tap(tester, find.widgetWithText(OutlinedButton, choice.glyph));
}

List<DurableEvidenceCommand> _commands(
        LifecycleWidgetFixture fixture, DurableEvidenceCommandKind kind) =>
    fixture.connections
        .expand((c) => c.observed)
        .where((c) => c.kind == kind)
        .toList();

void main() {
  testWidgets(
      'actual Amharic text-button labels inherit bundled Ethiopic fallback',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(amharic: true);
    try {
      await _launch(tester, fixture);
      void checkLabel(Finder button, String expected) {
        final label = find.descendant(of: button, matching: find.byType(Text));
        expect(tester.widget<Text>(label).data, expected);
        final inherited = DefaultTextStyle.of(tester.element(label)).style;
        expect(inherited.fontFamily, 'Nunito');
        expect(inherited.fontFamilyFallback, contains('NotoSansEthiopic'));
      }

      await tester.ensureVisible(_key('round-restart'));
      await tester.pumpAndSettle();
      checkLabel(_key('round-restart'), 'እንደገና ጀምር');
      checkLabel(_key('round-leave'), 'ወደ ጨዋታ');
      await _tap(tester, _key('round-restart'));
      checkLabel(_key('round-keep-playing'), 'መጫወት ቀጥል');
      await _tap(tester, _key('round-keep-playing'));
    } finally {
      await fixture.close(tester);
    }
  });

  for (final practice in [false, true]) {
    testWidgets(
        'matching pause/resume keeps support and fences old callbacks: $practice',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
      try {
        await _launch(tester, fixture, practice: practice);
        final round = fixture.round;
        final initial = round.session!;
        final expiresAt = initial.startedAt.add(evidenceDetailRetention);
        await _answer(tester, fixture, correct: false);
        await _tap(tester, find.text('Hint'));
        final prompt = round.currentPrompt!;
        final target = prompt.targetGlyph;
        final staleAnswer = tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, target))
            .onPressed!;
        await _tap(tester, _key('round-pause'));
        expect(_key('round-pause-panel'), findsOneWidget);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(round.currentPrompt, isNull);
        expect(round.session!.status, LearningSessionStatus.paused);
        staleAnswer();
        await tester.pumpAndSettle();
        expect(
            (await fixture.repository.loadEvidenceSession(initial.id)).attempts,
            hasLength(1));
        await _tap(tester, _key('round-resume'));
        expect(round.currentPrompt, isNot(same(prompt)));
        expect(round.currentPrompt!.targetGlyph, target);
        staleAnswer();
        await tester.pumpAndSettle();
        expect(
            (await fixture.repository.loadEvidenceSession(initial.id)).attempts,
            hasLength(1));
        await _answer(tester, fixture);
        final acknowledged =
            await fixture.repository.loadEvidenceSession(initial.id);
        expect(acknowledged.attempts, hasLength(2));
        expect(acknowledged.attempts.last.result.assistance,
            AssistanceLevel.hintAndRetry);
        expect(acknowledged.expiresAt, expiresAt);
        expect(acknowledged.session.learnerId, 'learnerA');
        final staleNext = tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed!;
        await _tap(tester, _key('round-pause'));
        expect(find.byType(OutlinedButton), findsNothing);
        await _tap(tester, _key('round-resume'));
        expect(round.awaitingAdvance, isTrue);
        expect(round.currentPrompt, isNull);
        expect(
            tester
                .widgetList<OutlinedButton>(find.byType(OutlinedButton))
                .every((button) => button.onPressed == null),
            isTrue);
        staleNext();
        await tester.pumpAndSettle();
        expect(round.awaitingAdvance, isTrue);
        expect(round.completedItemCount, 1);
        await _tap(tester, find.widgetWithText(FilledButton, 'Next'));
        expect(round.currentPrompt!.id, 'slot.2');
        final summary = (await fixture.repository.evidenceSummary('learnerA'))
            .activities[initial.activity.kind]!;
        expect(summary.attempts, 2);
        expect(summary.independentCorrect, 0);
        expect(summary.assistedCorrect, 1);
        expect(summary.completedSessions, 0);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  for (final lostReply in [false, true]) {
    testWidgets(
        'Detective restart waits for exact abandon ACK: lost=$lostReply',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
      try {
        await fixture.pump(tester, const GameScreen(amharic: false));
        await tester.ensureVisible(find.text('Let’s play'));
        final staleStart = tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Let’s play'))
            .onPressed!;
        await _tap(tester, find.text('Let’s play'));
        await _answer(tester, fixture, correct: false);
        final id = fixture.round.session!.id;
        final oldRound = fixture.round;
        final staleRestart = _callback(tester, 'round-restart');
        if (lostReply) {
          fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
        } else {
          fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
        }
        await _tap(tester, _key('round-restart'));
        await _tap(tester, _key('round-confirm-retirement'));
        final frozen =
            _commands(fixture, DurableEvidenceCommandKind.abandon).single;
        expect(fixture.round, same(oldRound));
        expect(fixture.sessionCount, 1);
        expect(_key('round-pause-panel'), findsOneWidget);
        expect(
            (await fixture.repository.loadEvidenceSession(id)).session.status,
            lostReply
                ? LearningSessionStatus.abandoned
                : LearningSessionStatus.active);
        staleRestart();
        await tester.pumpAndSettle();
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon),
            hasLength(1));
        await _tap(tester, find.text('Retry save'));
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon).last,
            same(frozen));
        expect(oldRound.invalidated, isTrue);
        expect(fixture.rounds, hasLength(1));
        expect(fixture.sessionCount, 1);
        expect(find.text('Let’s play'), findsOneWidget);
        staleStart();
        await tester.pumpAndSettle();
        expect(fixture.sessionCount, 1);
        final saved = await fixture.repository.loadEvidenceSession(id);
        expect(saved.session.status, LearningSessionStatus.abandoned);
        expect(saved.attempts, hasLength(1));
        expect(saved.completion, isNull);
        await _tap(tester, find.text('Let’s play'));
        expect(fixture.sessionCount, 2);
        expect(fixture.round.session!.learnerId, 'learnerA');
      } finally {
        await fixture.close(tester);
      }
    });

    testWidgets(
        'Practice system Back retries abandonment before popping: lost=$lostReply',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
      try {
        await _launch(tester, fixture, practice: true);
        final id = fixture.round.session!.id;
        final navigator =
            Navigator.of(tester.element(find.byType(PersonalizedPractice)));
        if (lostReply) {
          fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
        } else {
          fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
        }
        await navigator.maybePop();
        await tester.pumpAndSettle();
        await _tap(tester, _key('round-confirm-retirement'));
        final frozen =
            _commands(fixture, DurableEvidenceCommandKind.abandon).single;
        expect(find.byType(PersonalizedPractice), findsOneWidget);
        expect(find.text('Fixture home'), findsNothing);
        await navigator.maybePop();
        await tester.pumpAndSettle();
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon),
            hasLength(1));
        await _tap(tester, find.text('Retry save'));
        expect(find.byType(PersonalizedPractice), findsNothing);
        expect(find.text('Fixture home'), findsOneWidget);
        expect(_commands(fixture, DurableEvidenceCommandKind.abandon).last,
            same(frozen));
        final saved = await fixture.repository.loadEvidenceSession(id);
        expect(saved.session.status, LearningSessionStatus.abandoned);
        expect(saved.completion, isNull);
        expect(fixture.sessionCount, 1);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'pending final finish cannot be replaced by Pause, Restart or Back',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
    try {
      await _launch(tester, fixture, practice: true);
      for (var i = 0; i < 2; i++) {
        await _answer(tester, fixture);
        await _tap(tester, find.widgetWithText(FilledButton, 'Next'));
      }
      final staleRestart = _callback(tester, 'round-restart');
      fixture.repository.failFinish = true;
      final id = fixture.round.session!.id;
      await _answer(tester, fixture);
      final finish =
          _commands(fixture, DurableEvidenceCommandKind.finish).single;
      final navigator =
          Navigator.of(tester.element(find.byType(PersonalizedPractice)));
      staleRestart();
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(_commands(fixture, DurableEvidenceCommandKind.abandon), isEmpty);
      expect(_commands(fixture, DurableEvidenceCommandKind.pause), isEmpty);
      expect(find.byType(PersonalizedPractice), findsOneWidget);
      expect(fixture.round.finished, isFalse);
      expect((await fixture.repository.loadEvidenceSession(id)).attempts,
          hasLength(3));
      fixture.repository.failFinish = false;
      await _tap(tester, find.text('Retry save'));
      expect(_commands(fixture, DurableEvidenceCommandKind.finish).last,
          same(finish));
      expect(fixture.round.finished, isTrue);
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Fixture home'), findsOneWidget);
      expect(_commands(fixture, DurableEvidenceCommandKind.abandon), isEmpty);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.personalizedPractice]!;
      expect(summary.attempts, 3);
      expect(summary.completedSessions, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Practice keeps original learner and never auto-starts a changed destination',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
    try {
      await _launch(tester, fixture, practice: true);
      final id = fixture.round.session!.id;
      await _answer(tester, fixture);
      await _tap(tester, _key('round-pause'));
      expect(
          await fixture.container
              .read(journeyProvider.notifier)
              .selectLearner('learnerB'),
          isTrue);
      await tester.pumpAndSettle();
      await _tap(tester, _key('round-resume'));
      await _tap(tester, find.widgetWithText(FilledButton, 'Next'));
      await _answer(tester, fixture);
      expect(
          (await fixture.repository.loadEvidenceSession(id)).session.learnerId,
          'learnerA');
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
      fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
      await _tap(
          tester, find.text('Start a new round for the selected explorer'));
      await _tap(tester, _key('round-confirm-retirement'));
      expect(
          await fixture.container
              .read(journeyProvider.notifier)
              .selectLearner('learnerA'),
          isTrue);
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Retry save'));
      expect(fixture.sessionCount, 1);
      expect(find.text('Start personalized practice'), findsOneWidget);
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.abandoned);
      await _tap(tester, find.text('Start personalized practice'));
      expect(fixture.sessionCount, 2);
      expect(fixture.round.session!.learnerId, 'learnerA');
    } finally {
      await fixture.close(tester);
    }
  });

  for (final expired in [false, true]) {
    testWidgets(
        'invalidating a pending Practice leave clears navigation intent: expiry=$expired',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
      try {
        await _launch(tester, fixture, practice: true);
        fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
        await _tap(tester, _key('round-leave'));
        await _tap(tester, _key('round-confirm-retirement'));
        if (expired) {
          fixture.now = fixture.now.add(evidenceDetailRetention);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        } else {
          expect(
              await fixture.container.read(journeyProvider.notifier).profiles(
                  (profiles) =>
                      profiles.where((p) => p.id != 'learnerA').toList()),
              isTrue);
        }
        await tester.pumpAndSettle();
        expect(find.byType(PersonalizedPractice), findsOneWidget);
        expect(find.text('Fixture home'), findsNothing);
        expect(_key('round-pause-panel'), findsNothing);
        expect(find.text('Retry save'), findsNothing);
        expect(fixture.round.invalidated, isTrue);
        expect(fixture.sessionCount, 0);
        expect(fixture.rounds, hasLength(1));
      } finally {
        await fixture.close(tester);
      }
    });
  }

  for (final amharic in [false, true]) {
    testWidgets(
        'matching controls and confirmation fit320px2xtext: AM=$amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final practice in [false, true]) {
        final fixture = await LifecycleWidgetFixture.create(
            age: AgeBand.toddler, amharic: amharic);
        fixture.textScale = 2;
        try {
          await _launch(tester, fixture, practice: practice);
          await _tap(tester, _key('round-pause'));
          expect(_key('round-pause-panel'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await _tap(tester, _key('round-restart'));
          expect(_key('round-confirm-retirement'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await _tap(tester, _key('round-keep-playing'));
          await _tap(tester, _key('round-resume'));
          await _answer(tester, fixture);
          expect(fixture.round.completedItemCount, 1);
          expect(tester.takeException(), isNull);
        } finally {
          await fixture.close(tester);
        }
      }
    });
  }

  testWidgets('hidden retained root game never retires for another pop handler',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create(age: AgeBand.toddler);
    final visible = ValueNotifier(true);
    var otherBacks = 0;
    try {
      await fixture.pump(
          tester,
          ValueListenableBuilder<bool>(
              valueListenable: visible,
              builder: (context, selected, _) => Stack(children: [
                    Offstage(
                        offstage: !selected,
                        child: AudioVisibilityScope(
                            visible: selected,
                            child: const GameScreen(amharic: false))),
                    if (!selected)
                      PopScope<void>(
                          canPop: false,
                          onPopInvokedWithResult: (didPop, _) {
                            if (!didPop) otherBacks++;
                          },
                          child: const Text('Other tab')),
                  ])));
      await _tap(tester, find.text('Let’s play'));
      final round = fixture.round;
      final navigator = Navigator.of(tester.element(find.byType(GameScreen)));
      visible.value = false;
      await tester.pumpAndSettle();
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(otherBacks, 1);
      expect(_commands(fixture, DurableEvidenceCommandKind.abandon), isEmpty);
      expect(round.session!.status, LearningSessionStatus.active);
      expect(_key('round-confirm-retirement'), findsNothing);
      visible.value = true;
      await tester.pumpAndSettle();
      expect(fixture.round, same(round));
      expect(round.currentPrompt, isNotNull);
    } finally {
      await fixture.close(tester);
      visible.dispose();
    }
  });
}
