@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/games/life_play_rewards.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/features/games/life_play_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'life_play_screen_test.dart' show tapLife;
import 'support/journey_app_fixture.dart';

void main() {
  for (final age in AgeBand.values) {
    for (final amharic in [false, true]) {
      testWidgets('word safari adapts to ${age.name}, amharic=$amharic',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = SqliteProfileRepository(sqlite3.openInMemory());
        addTearDown(repository.close);
        final profile = ChildProfile(id: 'word-explorer', ageBand: age);
        await repository.completeSetup(InitialJourneySetup(
            profile: profile,
            language: amharic ? AppLanguage.am : AppLanguage.en));
        final LifePlayRewardRepository rewards = repository;
        final strings = FidelStrings(amharic);
        await tester.pumpWidget(journeyApp(repository,
            child: MaterialApp(
                theme: fidelTheme(),
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: const TextScaler.linear(2)),
                    child: child!),
                home: LifePlayScreen(
                    profile: profile,
                    amharic: amharic,
                    initialWorld: LifeWorld.language))));
        await tester.pumpAndSettle();
        Future<void> tap(String key) =>
            tapLife(tester, find.byKey(ValueKey(key)));
        await tap('life-mission-wordhome');
        final prompt = switch (age) {
          AgeBand.toddler => 'life.words.match',
          AgeBand.preschool => 'life.words.find_picture',
          AgeBand.earlyReader => 'life.words.picture',
        };
        expect(find.text(strings.message(prompt)), findsOneWidget);
        final choices = find.byWidgetPredicate((widget) =>
            widget is OutlinedButton &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('life-choice-'));
        final mission = languageMissions.first;
        final play = LifePlaySession(age)..begin(mission, 0);
        final cup = find.byKey(const ValueKey('life-choice-cup'));
        if (cup.evaluate().isEmpty) {
          await tester.scrollUntilVisible(cup, 160,
              scrollable: find.byType(Scrollable).last);
        }
        expect(choices, findsNWidgets(play.choiceCount));
        expect(find.descendant(of: cup, matching: find.text('ኩባያ')),
            age == AgeBand.preschool ? findsNothing : findsOneWidget);
        expect(find.descendant(of: cup, matching: find.text('Cup')),
            age == AgeBand.toddler ? findsOneWidget : findsNothing);
        await tap('life-choice-bed');
        expect(find.text(strings.message('life.retry')), findsOneWidget);
        expect(
            (await rewards.loadLifePlayRewards(profile.id)).rewards.stars, 0);
        if (age != AgeBand.toddler) {
          await tapLife(tester, find.text(strings.message('life.hint')));
          expect(find.text('Cup'), findsOneWidget);
        }
        final steps = mission.stepsFor(age);
        for (var i = 0; i < steps.length; i++) {
          if (i != 0) await tap('life-next');
          await tap('life-choice-${steps[i].correct.name}');
        }
        expect(
            find.byKey(const ValueKey('life-word-collection')), findsOneWidget);
        final summary = await repository.evidenceSummary(profile.id);
        expect(summary.lifePlay.completed, {LifeMissionId.wordhome});
        expect(summary.lifePlay.toJson()['version'], '5');
        expect(summary.activities, isEmpty);
        await tap('life-map');
        expect(find.text(strings.message('life.words.collections', [1, 6])),
            findsOneWidget);
        await tap('life-mission-wordhome');
        for (var i = 0; i < steps.length; i++) {
          if (i != 0) await tap('life-next');
          await tap('life-choice-${steps[i].correct.name}');
        }
        expect(
            (await rewards.loadLifePlayRewards(profile.id)).rewards.stars, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }
  }

  testWidgets('older children fill a sentence without the answer in its cue',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repository.close);
    final profile =
        ChildProfile(id: 'word-reader', ageBand: AgeBand.earlyReader);
    await repository.completeSetup(InitialJourneySetup(profile: profile));
    final binding = (await repository.loadLifePlayRewards(profile.id)).binding;
    for (final id in [
      LifeMissionId.breakfast,
      LifeMissionId.yogurtbowl,
      LifeMissionId.avocadotoast,
      LifeMissionId.greetings,
      LifeMissionId.devices,
      LifeMissionId.feelings,
    ]) {
      await repository.completeLifePlayMission(binding, id);
    }
    await tester.pumpWidget(journeyApp(repository));
    await tester.pumpAndSettle();
    Future<void> tap(String key) => tapLife(tester, find.byKey(ValueKey(key)));
    await tap('life-shortcut-language');
    await tap('life-mission-wordsentences');
    final cue = find.byKey(const ValueKey('life-word-prompt'));
    expect(find.descendant(of: cue, matching: find.text('ሲጠማኝ ____ እጠጣለሁ።')),
        findsOneWidget);
    expect(find.descendant(of: cue, matching: find.text('ውሃ')), findsNothing);
    await tap('life-choice-book');
    expect((await repository.loadLifePlayRewards(profile.id)).rewards.stars, 6);
    for (final item in ['water', 'book', 'pencil', 'bed']) {
      if (item != 'water') await tap('life-next');
      await tap('life-choice-$item');
    }
    expect((await repository.loadLifePlayRewards(profile.id)).rewards.stars, 7);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
