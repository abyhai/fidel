@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/design/celebration_frame.dart';
import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'support/journey_app_fixture.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 180,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String targetGlyph(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
          of: find.byType(AnimatedSwitcher), matching: find.byType(Text)),
    )
    .data!;

Widget gameApp(SqliteProfileRepository repository,
        {bool amharic = false, double textScale = 1}) =>
    journeyApp(repository,
        child: MaterialApp(
          theme: fidelTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(body: GameScreen(amharic: amharic)),
        ));

void main() {
  testWidgets(
    'matching challenge supports retry, hint, completion and replay',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = await readyJourneyRepository();
      await tester.pumpWidget(gameApp(repository));
      await tester.pumpAndSettle();

      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '3 choices'))
              .selected,
          isTrue);
      await tapVisible(tester, find.widgetWithText(ChoiceChip, '2 choices'));
      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '2 choices'))
              .selected,
          isTrue);
      expect(find.text('Find this letter'), findsNothing);
      await tapVisible(tester, find.text('Let’s play'));

      expect(find.byType(OutlinedButton), findsNWidgets(2));
      expect(find.text('0 / 5'), findsOneWidget);
      final firstTarget = targetGlyph(tester);
      final wrong = tester
          .widgetList<Text>(find.descendant(
              of: find.byType(OutlinedButton), matching: find.byType(Text)))
          .firstWhere((text) => text.data != firstTarget)
          .data!;
      await tapVisible(tester, find.widgetWithText(OutlinedButton, wrong));
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(CelebrationFrame), findsNothing);
      expect(find.text('0 / 5'), findsOneWidget);
      expect(
          find.ancestor(
              of: find.text('Try again'),
              matching: find.byWidgetPredicate((widget) =>
                  widget is Semantics && widget.properties.liveRegion == true)),
          findsOneWidget);

      await tapVisible(
          tester, find.widgetWithText(OutlinedButton, firstTarget));
      expect(find.text('Well done!'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);
      expect(
          tester
              .widget<OutlinedButton>(
                  find.widgetWithText(OutlinedButton, firstTarget))
              .onPressed,
          isNull);
      await tapVisible(tester, find.text('Next'));

      await tapVisible(tester, find.text('Hint'));
      expect(find.text('Compare each shape carefully with the big letter.'),
          findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);
      await tapVisible(
          tester, find.widgetWithText(OutlinedButton, targetGlyph(tester)));
      await tapVisible(tester, find.text('Next'));

      for (var question = 2; question < 5; question++) {
        expect(find.text('$question / 5'), findsOneWidget);
        await tapVisible(
            tester, find.widgetWithText(OutlinedButton, targetGlyph(tester)));
        if (question < 4) await tapVisible(tester, find.text('Next'));
      }

      expect(find.text('Great work!'), findsOneWidget);
      expect(find.byType(CelebrationFrame), findsOneWidget);
      expect(tester.widget<MascotImage>(find.byType(MascotImage)).mascot,
          FidelMascot.anbessa);
      expect(find.text('5 / 5'), findsOneWidget);
      expect(find.text('Independent matches: 3'), findsOneWidget);
      final summary = (await repository.evidenceSummary('test-explorer'))
          .activities[LearningActivityKind.detective]!;
      expect([
        summary.attempts,
        summary.incorrect,
        summary.independentCorrect,
        summary.assistedCorrect,
        summary.completedSessions
      ], [
        6,
        1,
        3,
        2,
        1
      ]);
      expect(
          (await repository.learningReport('test-explorer', DateTime.now()))
              .attempts,
          0);
      await tapVisible(tester, find.text('Play again'));
      expect(find.byType(ChoiceChip), findsNWidgets(3));
      expect(find.text('Great work!'), findsNothing);
      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '2 choices'))
              .selected,
          isTrue);
      await tapVisible(tester, find.text('Let’s play'));
      expect(find.text('0 / 5'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Well done!'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final amharic in [false, true]) {
    testWidgets(
      'narrow game scales text and remains playable in ${amharic ? 'Amharic' : 'English'}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = await readyJourneyRepository(amharic: amharic);
        await tester
            .pumpWidget(gameApp(repository, amharic: amharic, textScale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tapVisible(tester,
            find.widgetWithText(ChoiceChip, amharic ? '4 ምርጫዎች' : '4 choices'));
        final start = find.descendant(
            of: find.byType(FilledButton),
            matching: find.text(amharic ? 'እንጫወት' : 'Let’s play'));
        await tapVisible(tester, start);
        expect(tester.takeException(), isNull);
        expect(find.byType(OutlinedButton), findsNWidgets(4));
        await tapVisible(
            tester, find.widgetWithText(OutlinedButton, targetGlyph(tester)));
        expect(find.text(amharic ? 'በጣም ጥሩ!' : 'Well done!'), findsOneWidget);
        expect(find.text('1 / 5'), findsOneWidget);
        await tapVisible(tester, find.text(amharic ? 'ቀጣይ' : 'Next'));
        expect(find.text(amharic ? 'ይህን ፊደል ፈልግ' : 'Find this letter'),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
