@TestOn('vm')
library;

import 'dart:async';

import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_lifecycle_widget_fixture.dart';

Finder _key(String value) => find.byKey(ValueKey(value));
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(finder, 150,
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

Finder _trainChoice(String glyph) => find.widgetWithText(OutlinedButton, glyph);
Finder _wordTile(String id) => _key('word-${id.replaceAll('.', '-')}');
Finder _wordTiles() => find.byWidgetPredicate((widget) =>
    widget is OutlinedButton &&
    widget.key is ValueKey<String> &&
    (widget.key! as ValueKey<String>).value.startsWith('word-tile-'));
List<DurableEvidenceCommand> _commands(LifecycleWidgetFixture fixture) =>
    fixture.connections.expand((connection) => connection.observed).toList();
Future<void> _wordCorrect(
    WidgetTester tester, LifecycleWidgetFixture fixture) async {
  final prompt = fixture.round.currentPrompt!;
  final choice = prompt.choices.firstWhere(
      (choice) => choice.enabled && choice.glyph == prompt.targetGlyph);
  await _tap(tester, _wordTile(choice.id));
}

void main() {
  testWidgets(
      'completed Train keeps its board identity and every progress label',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
      await _tap(tester, find.text('Start Family Train'));
      final glyphs = <String>[];
      final board = find.byWidgetPredicate((widget) =>
          widget is Container && widget.clipBehavior == Clip.antiAlias);
      for (var index = 0; index < 6; index++) {
        final glyph = fixture.round.currentPrompt!.targetGlyph;
        glyphs.add(glyph);
        await _tap(tester, _trainChoice(glyph));
      }
      expect(board, findsOneWidget);
      final originalBoard = tester.renderObject(board);
      final last = fixture.round.currentPrompt!.targetGlyph;
      glyphs.add(last);
      await _tap(tester, _trainChoice(last));
      expect(fixture.round.finished, isTrue);
      expect(tester.renderObject(board), same(originalBoard),
          reason:
              'Removing lifecycle controls must not recreate the assessed board.');
      final labels = tester
          .binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!
          .toStringDeep();
      expect(labels, contains('7 of 7 letters placed'));
      for (var index = 0; index < 7; index++) {
        expect(labels, contains('Order ${index + 1}, ${glyphs[index]}'));
      }
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.familyTrain]!;
      expect([
        summary.attempts,
        summary.incorrect,
        summary.independentCorrect,
        summary.assistedCorrect,
        summary.completedSessions
      ], [
        7,
        0,
        7,
        0,
        1
      ]);
    } finally {
      semantics.dispose();
      await fixture.close(tester);
    }
  });

  testWidgets(
      'covered captured Retry cannot write; fresh visible Retry preserves exact intent',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      final id = fixture.round.session!.id;
      fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
      await _tap(tester, find.widgetWithText(TextButton, 'Next word'));
      final original = _commands(fixture).last;
      final retryFinder = find.widgetWithText(FilledButton, 'Retry save');
      await tester.ensureVisible(retryFinder);
      await tester.pumpAndSettle();
      final capturedRetry = tester.widget<FilledButton>(retryFinder).onPressed!;
      final calls = _commands(fixture).length;
      final connections = fixture.connections.length;
      final navigator =
          Navigator.of(tester.element(find.byType(ReadingScreen)));
      navigator.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covering retry route'))));
      await tester.pumpAndSettle();
      capturedRetry();
      await tester.pumpAndSettle();
      expect(_commands(fixture), hasLength(calls));
      expect(fixture.connections, hasLength(connections));
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.active);
      navigator.pop();
      await tester.pumpAndSettle();
      await _tap(tester, retryFinder);
      expect(identical(_commands(fixture).last, original), isTrue);
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.abandoned);
      expect(find.text(vocabulary[1].word), findsOneWidget);
      expect(fixture.sessionCount, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'covered Word retirement still acknowledges but does not change word',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      final original = fixture.round;
      final id = original.session!.id;
      final port = fixture.repository;
      port.barrierKind = DurableEvidenceCommandKind.abandon;
      port.commandEntered = Completer<void>();
      port.commandBarrier = Completer<void>();
      final next = find.widgetWithText(TextButton, 'Next word');
      await tester.scrollUntilVisible(next, 150,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pump();
      await port.commandEntered!.future;
      final navigator =
          Navigator.of(tester.element(find.byType(ReadingScreen)));
      navigator.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covering route'))));
      await tester.pumpAndSettle();
      port.commandBarrier!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Covering route'), findsOneWidget);
      expect(original.invalidated, isTrue);
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.abandoned);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text(vocabulary.first.word), findsOneWidget);
      expect(find.text(vocabulary[1].word), findsNothing);
      expect(find.text('Build this word'), findsOneWidget);
      expect(fixture.rounds, hasLength(1));
      expect(fixture.sessionCount, 1);
      expect((await fixture.repository.evidenceSummary('learnerA')).activities,
          isEmpty);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets('Train pause hides cars and keeps hint, retry and used controls',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
      await _tap(tester, find.text('Start Family Train'));
      final id = fixture.round.session!.id;
      final prompt = fixture.round.currentPrompt!;
      final wrong = prompt.choices
          .firstWhere((choice) => choice.glyph != prompt.targetGlyph);
      await _tap(tester, _trainChoice(wrong.glyph));
      await _tap(tester, find.text('Hint'));
      final stale = tester
          .widget<OutlinedButton>(_trainChoice(prompt.targetGlyph))
          .onPressed!;
      await _tap(tester, _key('round-pause'));
      expect(fixture.round.currentPrompt, isNull);
      expect(_key('round-pause-panel'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(
          find.byWidgetPredicate(
              (widget) => widget is Text && widget.style?.fontSize == 32),
          findsNothing);
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.paused);
      expect(
          (await fixture.repository.evidenceSummary('learnerA'))
              .activities[LearningActivityKind.familyTrain]!
              .attempts,
          1);
      await _tap(tester, _key('round-resume'));
      final calls = _commands(fixture).length;
      stale();
      await tester.pumpAndSettle();
      expect(_commands(fixture), hasLength(calls));
      await _tap(
          tester, _trainChoice(fixture.round.currentPrompt!.targetGlyph));
      expect(fixture.round.completedItemCount, 1);
      expect(
          tester
              .widget<OutlinedButton>(_trainChoice(prompt.targetGlyph))
              .onPressed,
          isNull);
      await _tap(tester, _key('round-pause'));
      await _tap(tester, _key('round-resume'));
      await _reveal(tester, _trainChoice(prompt.targetGlyph));
      expect(
          tester
              .widget<OutlinedButton>(_trainChoice(prompt.targetGlyph))
              .onPressed,
          isNull);
      await _tap(
          tester, _trainChoice(fixture.round.currentPrompt!.targetGlyph));
      final saved = await fixture.repository.loadEvidenceSession(id);
      expect(saved.attempts[1].result.assistance, AssistanceLevel.hintAndRetry);
      expect(saved.attempts.last.result.assistance, AssistanceLevel.none);
      expect(saved.completedItemCount, 2);
      expect(saved.completion, isNull);
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Word resume keeps used tile IDs and fences a captured word navigation',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      final first = fixture.round.currentPrompt!;
      final used = first.choices
          .singleWhere((choice) => choice.glyph == first.targetGlyph)
          .id;
      await _wordCorrect(tester, fixture);
      await tester.scrollUntilVisible(
          find.widgetWithText(TextButton, 'Next word'), 150,
          scrollable: find.byType(Scrollable).first);
      final oldNext = tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Next word'))
          .onPressed!;
      await _tap(tester, _key('round-pause'));
      expect(_wordTiles(), findsNothing);
      expect(fixture.round.currentPrompt, isNull);
      await _tap(tester, _key('round-resume'));
      final calls = _commands(fixture).length;
      oldNext();
      await tester.pumpAndSettle();
      expect(_commands(fixture), hasLength(calls));
      expect(find.text(vocabulary.first.word), findsOneWidget);
      expect(tester.widget<OutlinedButton>(_wordTile(used)).onPressed, isNull);
      await _wordCorrect(tester, fixture);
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

  for (final lost in [false, true]) {
    testWidgets('Word navigation waits for exact abandon ACK, lost $lost',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await fixture.pump(tester, const ReadingScreen(amharic: false));
        await _tap(tester, find.text('Build this word'));
        final original = fixture.round;
        final id = original.session!.id;
        if (lost) {
          fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
        } else {
          fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
        }
        await _tap(tester, find.widgetWithText(TextButton, 'Next word'));
        final command = _commands(fixture).last;
        expect(command.kind, DurableEvidenceCommandKind.abandon);
        expect(original.invalidated, isFalse);
        expect(find.text(vocabulary.first.word), findsOneWidget);
        expect(fixture.sessionCount, 1);
        expect(
            (await fixture.repository.loadEvidenceSession(id)).session.status,
            lost
                ? LearningSessionStatus.abandoned
                : LearningSessionStatus.active);
        await _tap(tester, find.text('Retry save'));
        expect(identical(_commands(fixture).last, command), isTrue);
        expect(original.invalidated, isTrue);
        expect(find.text(vocabulary[1].word), findsOneWidget);
        expect(fixture.sessionCount, 1);
        expect((await fixture.repository.loadEvidenceSession(id)).completion,
            isNull);
        expect(
            (await fixture.repository.evidenceSummary('learnerA')).activities,
            isEmpty);
        expect(
            fixture.connections
                .every((connection) => connection.legacyWriteCount == 0),
            isTrue);
      } finally {
        await fixture.close(tester);
      }
    });

    testWidgets(
        'Train restart ends old round before returning to intro, lost $lost',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
        await _tap(tester, find.text('Start Family Train'));
        final original = fixture.round;
        final id = original.session!.id;
        if (lost) {
          fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
        } else {
          fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
        }
        await _tap(tester, _key('round-restart'));
        await _tap(tester, _key('round-confirm-retirement'));
        final command = _commands(fixture).last;
        expect(original.invalidated, isFalse);
        expect(fixture.sessionCount, 1);
        await _tap(tester, find.text('Retry save'));
        expect(identical(_commands(fixture).last, command), isTrue);
        expect(original.invalidated, isTrue);
        expect(find.text('Start Family Train'), findsOneWidget);
        expect(fixture.sessionCount, 1,
            reason: 'Restart returns to intro without reserving a replacement');
        final saved = await fixture.repository.loadEvidenceSession(id);
        expect(saved.session.status, LearningSessionStatus.abandoned);
        expect(saved.completion, isNull);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'Train system Back remains on route until the lost abandon reply retries',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const FamilyTrainScreen(amharic: false),
          pushed: true);
      await _tap(tester, find.text('Start Family Train'));
      final id = fixture.round.session!.id;
      fixture.repository.loseKind = DurableEvidenceCommandKind.abandon;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _key('round-confirm-retirement'));
      expect(find.text('Fixture home'), findsNothing);
      final original = _commands(fixture).last;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_commands(fixture).last, same(original));
      await _tap(tester, find.text('Retry save'));
      await tester.pumpAndSettle();
      expect(find.text('Fixture home'), findsOneWidget);
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.abandoned);
      expect(fixture.sessionCount, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'Word pending finish cannot be replaced by captured navigation or restart',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      await tester.scrollUntilVisible(
          find.widgetWithText(TextButton, 'Next word'), 150,
          scrollable: find.byType(Scrollable).first);
      final next = tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Next word'))
          .onPressed!;
      await _wordCorrect(tester, fixture);
      fixture.repository.loseFinishReply = true;
      await _wordCorrect(tester, fixture);
      final finish = _commands(fixture).last;
      expect(finish.kind, DurableEvidenceCommandKind.finish);
      next();
      await tester.pumpAndSettle();
      expect(_commands(fixture).last, same(finish));
      await _tap(tester, _key('round-restart'));
      expect(_key('round-confirm-retirement'), findsNothing);
      expect(fixture.sessionCount, 1);
      await _tap(tester, find.text('Retry save'));
      expect(identical(_commands(fixture).last, finish), isTrue);
      expect(find.text('Word complete!'), findsOneWidget);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.wordBuilder]!;
      expect([summary.attempts, summary.completedSessions], [2, 1]);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'a global preference write prevents old Word pause and navigation callbacks',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const ReadingScreen(amharic: false));
      await _tap(tester, find.text('Build this word'));
      final pause =
          tester.widget<ButtonStyleButton>(_key('round-pause')).onPressed!;
      fixture.repository.patchEntered = Completer<void>();
      fixture.repository.patchBarrier = Completer<void>();
      final saving = fixture.container
          .read(journeyProvider.notifier)
          .preferences(const AppPreferencesPatch(soundEnabled: false));
      await fixture.repository.patchEntered!.future;
      pause();
      await tester.pump();
      expect(_commands(fixture), isEmpty);
      expect(fixture.connections, hasLength(1));
      expect(fixture.repository.closedWhilePreferenceInFlight, isFalse);
      fixture.repository.patchBarrier!.complete();
      expect(await saving, isTrue);
      await tester.pumpAndSettle();
      expect(fixture.round.session!.status, LearningSessionStatus.active);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'Train lifecycle controls support320px and2x text, Amharic $amharic',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = await LifecycleWidgetFixture.create(amharic: amharic);
      fixture.textScale = 2;
      try {
        await fixture.pump(tester, FamilyTrainScreen(amharic: amharic));
        await _tap(tester,
            find.text(amharic ? 'የፊደል ባቡርን ጀምር' : 'Start Family Train'));
        await _tap(tester, _key('round-pause'));
        await _tap(tester, _key('round-resume'));
        expect(fixture.round.session!.status, LearningSessionStatus.active);
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  for (final deleted in [false, true]) {
    testWidgets(
        'Word pending retirement clears on deletion or expiry, deleted $deleted',
        (tester) async {
      final fixture = await LifecycleWidgetFixture.create();
      try {
        await fixture.pump(tester, const ReadingScreen(amharic: false));
        await _tap(tester, find.text('Build this word'));
        final original = fixture.round;
        fixture.repository.failKind = DurableEvidenceCommandKind.abandon;
        await _tap(tester, find.widgetWithText(TextButton, 'Next word'));
        expect(_key('round-pause-panel'), findsOneWidget);
        if (deleted) {
          await fixture.container.read(journeyProvider.notifier).profiles(
              (profiles) => profiles.where((p) => p.id != 'learnerA').toList());
        } else {
          fixture.now = fixture.now.add(evidenceDetailRetention);
          await tester.pump(const Duration(minutes: 1));
        }
        await tester.pumpAndSettle();
        expect(original.invalidated, isTrue);
        expect(_key('round-pause-panel'), findsNothing);
        expect(_wordTiles(), findsNothing);
        expect(find.text(vocabulary.first.word), findsOneWidget);
        expect(fixture.rounds, hasLength(1));
        expect(fixture.sessionCount, 0);
        expect(
            (await fixture.repository.evidenceSummary('learnerB')).activities,
            isEmpty);
      } finally {
        await fixture.close(tester);
      }
    });
  }
}
