@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/life_play_screen.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
    expect(find.text('Play stars this visit: 1'), findsOneWidget);
    expect((await repository.evidenceSummary('test-explorer')).activities,
        isEmpty);
    await tapLife(tester, find.widgetWithText(FilledButton, 'Back to worlds'));
    final lunch = find.byKey(const ValueKey('life-mission-lunch'));
    if (lunch.evaluate().isEmpty) {
      await tester.scrollUntilVisible(lunch, 180,
          scrollable: find.byType(Scrollable).last);
    }
    await tester.ensureVisible(lunch);
    expect(tester.widget<ListTile>(lunch).enabled, isFalse);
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
