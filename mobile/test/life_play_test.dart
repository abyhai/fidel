import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void complete(LifePlaySession play, LifeMission mission, {int saved = 0}) {
  expect(play.begin(mission, saved), isTrue);
  for (var index = 0; index < mission.steps.length; index++) {
    final step = mission.steps[index];
    expect(play.choose(mission.id, index, step.correct), isTrue);
    expect(play.choose(mission.id, index, step.correct), isFalse);
    play.next();
  }
  expect(play.finished, isTrue);
}

void main() {
  test('nine missions have bilingual content and unique achievable choices',
      () {
    expect(lifeMissions.map((m) => m.id).toSet(), LifeMissionId.values.toSet());
    for (final age in AgeBand.values) {
      final play = LifePlaySession(age);
      for (final mission in lifeMissions) {
        expect(mission.steps, hasLength(3));
        expect(play.begin(mission, 6), isTrue);
        for (final amharic in [false, true]) {
          final strings = FidelStrings(amharic);
          expect(strings.message(mission.titleKey), isNotEmpty);
          expect(strings.message(mission.resultKey), isNotEmpty);
          expect(
              strings.message('life.world.${mission.world.name}'), isNotEmpty);
          for (final step in mission.steps) {
            expect(strings.message(step.prompt), isNotEmpty);
            expect(step.options.toSet(), hasLength(4));
            for (final item in step.options) {
              expect(strings.message('life.item.${item.name}'), isNotEmpty);
            }
          }
        }
        for (var index = 0; index < mission.steps.length; index++) {
          expect(play.choices, hasLength(play.choiceCount));
          expect(play.choices, contains(play.step!.correct));
          expect(play.choose(mission.id, index, play.step!.correct), isTrue);
          play.next();
        }
        expect(play.finished, isTrue);
      }
      expect(play.stars, 9);
    }
  });

  test('stars unlock tiers, retries are gentle, and replays do not farm stars',
      () {
    final play = LifePlaySession(AgeBand.preschool);
    final breakfast = lifeMissions.first;
    final lunch = lifeMissions.firstWhere((m) => m.id == LifeMissionId.lunch);
    final dinner = lifeMissions.firstWhere((m) => m.id == LifeMissionId.dinner);
    expect(play.begin(lunch, 0), isFalse);
    expect(play.begin(dinner, 0), isFalse);
    expect(play.begin(breakfast, 0), isTrue);
    final wrong = play.choices.firstWhere((item) => item != play.step!.correct);
    expect(play.choose(breakfast.id, 0, wrong), isTrue);
    expect(play.feedback, LifeFeedback.retry);
    expect(play.stars, 0);
    play.next();
    expect(play.stepIndex, 0);
    play.backToMap();
    expect(play.stars, 0);
    for (final mission in lifeMissions.where((m) => m.level == 1)) {
      complete(play, mission);
    }
    expect(play.stars, 3);
    complete(play, breakfast);
    expect(play.stars, 3);
    expect(play.unlocked(lunch, 0), isTrue);
    expect(play.unlocked(dinner, 0), isFalse);
    for (final mission in lifeMissions.where((m) => m.level == 2)) {
      complete(play, mission);
    }
    expect(play.stars, 6);
    expect(play.unlocked(dinner, 0), isTrue);
    expect(LifePlaySession(AgeBand.preschool).stars, 0);
  });

  test('saved Fidel stars open tiers without becoming play stars', () {
    final play = LifePlaySession(AgeBand.toddler);
    expect(play.choiceCount, 2);
    final dinner = lifeMissions.firstWhere((m) => m.id == LifeMissionId.dinner);
    expect(play.begin(dinner, 5), isFalse);
    expect(play.begin(dinner, 6), isTrue);
    expect(play.stars, 0);
    expect(
        play.choose(LifeMissionId.breakfast, 0, play.step!.correct), isFalse);
    expect(play.choose(dinner.id, 1, play.step!.correct), isFalse);
    expect(play.stars, 0);
  });
}
