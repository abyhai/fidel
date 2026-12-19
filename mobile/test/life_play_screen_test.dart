@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/life_play_screen.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/journey_app_fixture.dart';

Future<void> tapLife(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 180,
        scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Play opens a kitchen mission and does not write Fidel evidence',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = await readyJourneyRepository();
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
          theme: fidelTheme(),
          home: const Scaffold(body: GameScreen(amharic: false)),
        )));
    await tester.pumpAndSettle();
    await tapLife(tester, find.byKey(const ValueKey('open-life-play')));
    await tapLife(tester, find.byKey(const ValueKey('life-mission-breakfast')));
    for (final item in [LifeItem.oats, LifeItem.water, LifeItem.banana]) {
      await tapLife(tester, find.byKey(ValueKey('life-choice-${item.name}')));
      if (item != LifeItem.banana) {
        await tapLife(tester, find.text('Next step'));
      }
    }
    expect(find.text('Mission complete!'), findsOneWidget);
    expect(find.text('Saved play stars: 1'), findsOneWidget);
    final summary = await repository.evidenceSummary('test-explorer');
    expect(summary.activities, isEmpty);
    expect(summary.lifePlay.completed, {LifeMissionId.breakfast});
    await tapLife(tester, find.widgetWithText(FilledButton, 'Back to worlds'));
    final lunch = find.byKey(const ValueKey('life-mission-lunch'));
    if (lunch.evaluate().isEmpty) {
      await tester.scrollUntilVisible(lunch, 180,
          scrollable: find.byType(Scrollable).last);
    }
    await tester.ensureVisible(lunch);
    expect(tester.widget<ListTile>(lunch).enabled, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapLife(tester, find.byKey(const ValueKey('open-life-play')));
    expect(find.text('Saved play stars: 1'), findsOneWidget);
    await tapLife(tester, find.byKey(const ValueKey('life-mission-breakfast')));
    for (final item in [LifeItem.oats, LifeItem.water, LifeItem.banana]) {
      await tapLife(tester, find.byKey(ValueKey('life-choice-${item.name}')));
      if (item != LifeItem.banana) {
        await tapLife(tester, find.text('Next step'));
      }
    }
    expect(find.text('Saved play stars: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed star write is retryable and never celebrates early',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    final profile =
        ChildProfile(id: 'test-explorer', ageBand: AgeBand.preschool);
    await repository.completeSetup(
        InitialJourneySetup(profile: profile, language: AppLanguage.en));
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
          theme: fidelTheme(),
          home: LifePlayScreen(profile: profile, amharic: false),
        )));
    await tester.pumpAndSettle();
    await tapLife(tester, find.byKey(const ValueKey('life-mission-breakfast')));
    database
        .execute("CREATE TRIGGER fail_life BEFORE INSERT ON learning_summaries "
            "BEGIN SELECT RAISE(ABORT, 'synthetic write failure'); END");
    for (final item in [LifeItem.oats, LifeItem.water, LifeItem.banana]) {
      await tapLife(tester, find.byKey(ValueKey('life-choice-${item.name}')));
      if (item != LifeItem.banana) {
        await tapLife(tester, find.text('Next step'));
      }
    }
    expect(find.text('Mission complete!'), findsNothing);
    expect(find.text('Saved play stars: 0'), findsOneWidget);
    expect((await repository.evidenceSummary(profile.id)).lifePlay.stars, 0);
    database.execute('DROP TRIGGER fail_life');
    await tapLife(tester, find.widgetWithText(FilledButton, 'Try again'));
    expect(find.text('Mission complete!'), findsOneWidget);
    expect(find.text('Saved play stars: 1'), findsOneWidget);
    expect((await repository.evidenceSummary(profile.id)).lifePlay.stars, 1);
    expect(tester.takeException(), isNull);
  });

  for (final amharic in [false, true]) {
    testWidgets('narrow large-text life play is usable in both languages',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = await readyJourneyRepository(amharic: amharic);
      await tester.pumpWidget(journeyApp(repository,
          child: MaterialApp(
            theme: fidelTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: LifePlayScreen(
              profile:
                  ChildProfile(id: 'test-explorer', ageBand: AgeBand.preschool),
              amharic: amharic,
            ),
          )));
      await tester.pumpAndSettle();
      await tapLife(
          tester, find.byKey(const ValueKey('life-mission-breakfast')));
      await tapLife(tester, find.byKey(const ValueKey('life-choice-rice')));
      await tapLife(tester, find.byKey(const ValueKey('life-choice-oats')));
      expect(tester.takeException(), isNull);
    });
  }
}
