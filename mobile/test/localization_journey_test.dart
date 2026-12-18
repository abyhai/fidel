@TestOn('vm')
library;

import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/journey_app_fixture.dart';

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 180,
        scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'language toggle retains actual reading evidence and translates existing feedback',
      (tester) async {
    final repo = await readyJourneyRepository();
    await tester.pumpWidget(journeyApp(repo));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Read').last);
    await tapVisible(tester, find.text('Build this word'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ር'));
    final before =
        (await repo.retainedSessions('test-explorer')).single.toJson();
    expect(find.text(const FidelStrings(false).message('s_673ab0b30a8f')),
        findsOneWidget);
    await tester.tap(find.text('አማርኛ'));
    await tester.pumpAndSettle();
    expect(
        (await repo.retainedSessions('test-explorer')).single.toJson(), before);
    expect(find.text(const FidelStrings(true).message('s_673ab0b30a8f')),
        findsOneWidget);
    expect((await repo.loadJourney()).preferences.language, AppLanguage.am);
    expect(find.byType(ReadingScreen), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ር'));
    final summary = (await repo.evidenceSummary('test-explorer'))
        .activities[LearningActivityKind.wordBuilder]!;
    expect(summary.attempts, 3);
    expect(summary.incorrect, 1);
    expect(summary.assistedCorrect, 1);
    expect(summary.independentCorrect, 1);
    expect(summary.completedSessions, 1);
  });
  testWidgets(
      'pushed practice inherits language changes without recreating its route or round',
      (tester) async {
    final repo = await readyJourneyRepository(amharic: true);
    await tester.pumpWidget(journeyApp(repo));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('ጨዋታ').last);
    await tapVisible(tester, find.text('የእኔ ልምምድ'));
    final screen = find.byType(PersonalizedPractice);
    final state = tester.state(screen);
    final container = ProviderScope.containerOf(tester.element(screen));
    final before = await repo.retainedSessions('test-explorer');
    expect(
        await container
            .read(journeyProvider.notifier)
            .preferences(const AppPreferencesPatch(language: AppLanguage.en)),
        isTrue);
    await tester.pumpAndSettle();
    expect(tester.state(screen), same(state));
    expect(find.text('My practice'), findsOneWidget);
    expect(
        (await repo.retainedSessions('test-explorer'))
            .map((s) => s.toJson())
            .toList(),
        before.map((s) => s.toJson()).toList());
  });
}
