import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/games/life_play_rewards.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void complete(LifePlaySession play, LifeMission mission, {int saved = 0}) {
  expect(play.begin(mission, saved), isTrue);
  for (var index = 0; index < play.steps.length; index++) {
    final step = play.steps[index];
    expect(play.choose(mission.id, index, step.correct), isTrue);
    expect(play.choose(mission.id, index, step.correct), isFalse);
    play.next();
  }
  expect(play.finished, isTrue);
  play.acceptSavedCompletions({...play.completed, mission.id});
}

void main() {
  test('legacy summary remains readable; unique flags round trip', () {
    final empty = LearnerEvidenceSummary(learnerId: 'one');
    expect(empty.toJson()['schemaVersion'], '3');
    expect(LearnerEvidenceSummary.fromJson(empty.toJson()).lifePlay.stars, 0);
    final saved = empty.recordLifePlayMission(LifeMissionId.breakfast);
    expect(saved.toJson()['schemaVersion'], '4');
    final restored = LearnerEvidenceSummary.fromJson(saved.toJson());
    expect(restored.lifePlay.completed, {LifeMissionId.breakfast});
    expect(restored.activities, isEmpty);
    expect(restored.progress, isEmpty);
    expect(restored.fidelAdventureStars, 0);
    expect(restored.expireDaily(DateTime.utc(2027)).lifePlay.stars, 1);
    expect(restored.recordLifePlayMission(LifeMissionId.breakfast),
        same(restored));
    expect(() => restored.recordLifePlayMission(LifeMissionId.dinner),
        throwsStateError);
  });

  test('reward payload rejects duplicate, unknown and extra fields', () {
    for (final json in [
      {
        'version': '1',
        'completed': ['breakfast', 'breakfast']
      },
      {
        'version': '1',
        'completed': ['unknown']
      },
      {'version': '6', 'completed': []},
      {
        'version': '4',
        'completed': ['wordhome']
      },
      {
        'version': '5',
        'completed': ['wordhome', 'wordhome']
      },
      {
        'version': '3',
        'completed': ['computerbuilder']
      },
      {
        'version': '4',
        'completed': ['computerbuilder', 'computerbuilder']
      },
      {
        'version': '2',
        'completed': ['feelings']
      },
      {
        'version': '3',
        'completed': ['feelings', 'feelings']
      },
      {
        'version': '1',
        'completed': ['yogurtbowl']
      },
      {
        'version': '2',
        'completed': ['yogurtbowl', 'yogurtbowl']
      },
      {'version': '1', 'completed': [], 'answers': []},
    ]) {
      expect(() => LifePlayRewards.fromJson(json), throwsFormatException);
    }
  });

  test(
      'all thirty-three missions have bilingual content and achievable choices',
      () {
    expect(lifeMissions.map((m) => m.id).toSet(), LifeMissionId.values.toSet());
    for (final age in AgeBand.values) {
      final play = LifePlaySession(age);
      for (final mission in lifeMissions) {
        expect(mission.steps, hasLength(mission.isProgram ? 0 : 3));
        expect(play.begin(mission, 6), isTrue);
        expect(
          play.steps,
          hasLength(mission.garden != null ||
                  mission.technology != null ||
                  mission.language != null
              ? (age == AgeBand.toddler
                  ? 2
                  : age == AgeBand.preschool
                      ? 3
                      : 4)
              : mission.meal == null || age == AgeBand.toddler
                  ? 3
                  : age == AgeBand.preschool
                      ? 5
                      : 6),
        );
        for (final amharic in [false, true]) {
          final strings = FidelStrings(amharic);
          expect(strings.message(mission.titleKey), isNotEmpty);
          expect(strings.message(mission.resultKey), isNotEmpty);
          expect(
              strings.message('life.world.${mission.world.name}'), isNotEmpty);
          if (mission.meal != null) {
            expect(strings.message(mission.parentRecipeKey), isNotEmpty);
            expect(mission.quantity!.total, inInclusiveRange(2, 5));
          }
          for (final step in play.steps) {
            expect(
                strings.message(
                    step.prompt,
                    step.prompt == 'life.kitchen.count'
                        ? [mission.quantity!.first, mission.quantity!.more]
                        : const []),
                isNotEmpty);
            expect(step.options.toSet(), hasLength(4));
            void checkScene(LifeStep candidate) {
              expect(
                  strings.message(
                      candidate.prompt,
                      candidate.prompt == 'life.kitchen.count'
                          ? [mission.quantity!.first, mission.quantity!.more]
                          : const []),
                  isNotEmpty);
              expect(candidate.options.toSet(), hasLength(4));
              for (final item in candidate.options) {
                expect(strings.message('life.item.${item.name}'), isNotEmpty);
                if (candidate.scene != null) {
                  expect(strings.message(candidate.consequenceKey(item)),
                      isNotEmpty);
                }
              }
              if (candidate.alternative != null) {
                expect(candidate.options[2], candidate.alternative);
                expect(candidate.accepts(candidate.alternative!), isTrue);
                expect(candidate.accepts(candidate.options[1]), isFalse);
              }
            }

            checkScene(step);
            if (step.alternateNext != null) checkScene(step.alternateNext!);
          }
        }
        if (mission.isProgram) {
          final route = play.program!;
          route.clear();
          for (final command in route.plan.solution) {
            route.add(command);
          }
          expect(play.runProgram(mission.id), isTrue);
        } else {
          for (var index = 0; index < play.steps.length; index++) {
            expect(play.choices, hasLength(play.choiceCount));
            expect(play.choices, contains(play.step!.correct));
            expect(play.choose(mission.id, index, play.step!.correct), isTrue);
            play.next();
          }
        }
        expect(play.finished, isTrue);
        expect(play.completed, isNot(contains(mission.id)));
        play.acceptSavedCompletions({...play.completed, mission.id});
      }
      expect(play.stars, 33);
      expect(play.languageCollections, 6);
      expect(play.technologyProjects, 9);
      expect(play.gardenFlowers, 9);
      expect(play.kitchenRecipes, 9);
    }
  });

  test('programs are bounded, editable, and only successful runs finish', () {
    for (final age in AgeBand.values) {
      for (final id in [LifeMissionId.robotroute, LifeMissionId.debugrobot]) {
        final play = LifePlaySession(age);
        final mission = lifeMissions.firstWhere((m) => m.id == id);
        expect(play.begin(mission, 0), isFalse);
        expect(play.begin(mission, 6), isTrue);
        final route = play.program!;
        expect(route.commands.length,
            id == LifeMissionId.debugrobot ? route.plan.solution.length : 0);
        route.clear();
        route.add(LifeItem.screen);
        expect(route.commands, isEmpty);
        for (var i = 0; i < route.plan.solution.length + 2; i++) {
          route.add(LifeItem.up);
        }
        expect(route.commands.length, route.plan.solution.length);
        expect(play.choose(id, 0, LifeItem.up), isFalse);
        expect(play.runProgram(id), isFalse);
        expect(
            route.result,
            anyOf(TechRouteResult.blocked, TechRouteResult.outside,
                TechRouteResult.incomplete));
        expect(play.finished, isFalse);
        expect(play.stars, 0);
        route.undo();
        expect(route.position, route.plan.start);
        route.clear();
        for (final command in route.plan.solution) {
          route.add(command);
        }
        expect(play.runProgram(LifeMissionId.robot), isFalse);
        expect(play.runProgram(id), isTrue);
        expect(route.position, route.plan.goal);
        expect(play.finished, isTrue);
        expect(play.stars, 0);
        expect(play.runProgram(id), isFalse);
        play.acceptSavedCompletions({id});
        expect(play.stars, 1);
        play.backToMap();
        expect(play.program, isNull);
        expect(play.runProgram(id), isFalse);
        expect(play.begin(mission, 0), isTrue);
        expect(play.stars, 1);
      }
    }
  });

  test('tech v4 preserves frozen older mission sets', () {
    final old = LifePlayRewards.fromJson({
      'version': '3',
      'completed': ['breakfast', 'yogurtbowl', 'feelings'],
    });
    expect(old.toJson()['version'], '3');
    final expanded = old.complete(LifeMissionId.computerbuilder, 0);
    expect(expanded.toJson()['version'], '4');
    expect(LifePlayRewards.fromJson(expanded.toJson()).completed,
        {...old.completed, LifeMissionId.computerbuilder});
    expect(expanded.complete(LifeMissionId.computerbuilder, 0), same(expanded));
    expect(
        () => LifePlayRewards.fromJson({
              'version': '3',
              'completed': ['debugrobot']
            }),
        throwsFormatException);
  });

  test('language v5 preserves v4 flags and earns collections only on save', () {
    final legacy = LifePlayRewards.fromJson({
      'version': '4',
      'completed': ['breakfast', 'feelings', 'computerbuilder'],
    });
    expect(legacy.toJson()['version'], '4');
    final expanded = legacy.complete(LifeMissionId.wordhome, 0);
    expect(expanded.toJson()['version'], '5');
    expect(LifePlayRewards.fromJson(expanded.toJson()).completed,
        {...legacy.completed, LifeMissionId.wordhome});
    expect(expanded.complete(LifeMissionId.wordhome, 0), same(expanded));
    expect(() => expanded.complete(LifeMissionId.wordsentences, 0),
        throwsStateError);
    for (final age in AgeBand.values) {
      final play = LifePlaySession(age);
      final mission = languageMissions.first;
      expect(play.begin(mission, 0), isTrue);
      final wrong =
          play.choices.firstWhere((item) => item != play.step!.correct);
      expect(play.choose(mission.id, 0, wrong), isTrue);
      expect(play.feedback, LifeFeedback.retry);
      expect(play.languageCollections, 0);
      complete(play, mission);
      expect(play.languageCollections, 1);
      complete(play, mission);
      expect(play.languageCollections, 1);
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
    for (final mission in lifeMissions.where((m) => const {
          LifeMissionId.breakfast,
          LifeMissionId.greetings,
          LifeMissionId.devices
        }.contains(m.id))) {
      complete(play, mission);
    }
    expect(play.stars, 3);
    complete(play, breakfast);
    expect(play.stars, 3);
    expect(play.unlocked(lunch, 0), isTrue);
    expect(play.unlocked(dinner, 0), isFalse);
    for (final mission in lifeMissions.where((m) => const {
          LifeMissionId.lunch,
          LifeMissionId.sharing,
          LifeMissionId.robot
        }.contains(m.id))) {
      complete(play, mission);
    }
    expect(play.stars, 6);
    expect(play.unlocked(dinner, 0), isTrue);
    expect(LifePlaySession(AgeBand.preschool).stars, 0);
  });

  test('the new recipe pack preserves old summaries and uses version 2', () {
    final old = LifePlayRewards.fromJson({
      'version': '1',
      'completed': ['breakfast', 'greetings', 'devices'],
    });
    expect(old.stars, 3);
    expect(old.toJson()['version'], '1');
    final expanded = old.complete(LifeMissionId.pastalunch, 0);
    expect(expanded.stars, 4);
    expect(expanded.toJson()['version'], '2');
    expect(LifePlayRewards.fromJson(expanded.toJson()).completed, {
      LifeMissionId.breakfast,
      LifeMissionId.greetings,
      LifeMissionId.devices,
      LifeMissionId.pastalunch
    });
    expect(expanded.complete(LifeMissionId.pastalunch, 0), same(expanded));
    expect(
        () => expanded.complete(LifeMissionId.lentilrice, 0), throwsStateError);
  });

  test('kindness v3 retains old-only versions and rejects future IDs in v2',
      () {
    final original = LifePlayRewards.fromJson({
      'version': '2',
      'completed': ['breakfast', 'greetings', 'yogurtbowl'],
    });
    expect(original.toJson()['version'], '2');
    final expanded = original.complete(LifeMissionId.feelings, 0);
    expect(expanded.toJson()['version'], '3');
    expect(LifePlayRewards.fromJson(expanded.toJson()).completed,
        {...original.completed, LifeMissionId.feelings});
    expect(expanded.complete(LifeMissionId.feelings, 0), same(expanded));
    expect(
        () => LifePlayRewards.fromJson({
              'version': '2',
              'completed': ['breakfast', 'feelings'],
            }),
        throwsFormatException);
    expect(
        () => expanded.complete(LifeMissionId.inclusion, 0), throwsStateError);
  });

  test('an alternative kind choice branches locally, never farms a reward', () {
    final mission =
        lifeMissions.firstWhere((m) => m.id == LifeMissionId.inclusion);
    final play = LifePlaySession(AgeBand.earlyReader);
    expect(play.begin(mission, 5), isFalse);
    expect(play.begin(mission, 6), isTrue);
    expect(play.choose(mission.id, 0, LifeItem.ignore), isTrue);
    expect(play.feedback, LifeFeedback.retry);
    expect(play.lastChoice, LifeItem.ignore);
    expect(play.stepIndex, 0);
    expect(play.choose(mission.id, 0, LifeItem.checkin), isTrue);
    expect(play.feedback, LifeFeedback.correct);
    expect(play.lastChoice, LifeItem.checkin);
    expect(play.stars, 0);
    play.next();
    expect(play.step!.prompt, 'life.garden.inclusion.branch');
    expect(play.lastChoice, isNull);
    expect(play.choose(mission.id, 1, LifeItem.playnearby), isTrue);
    play.next();
    for (var index = 2; index < play.steps.length; index++) {
      expect(play.choose(mission.id, index, play.step!.correct), isTrue);
      play.next();
    }
    expect(play.finished, isTrue);
    expect(play.gardenFlowers, 0);
    play.acceptSavedCompletions({mission.id});
    expect(play.gardenFlowers, 1);
    complete(play, mission);
    expect(play.gardenFlowers, 1);
    expect(play.steps[1].prompt, 'life.garden.inclusion2');
    expect(LifePlaySession(AgeBand.toddler).gardenFlowers, 0);
  });

  test('both branching routes retain age-sized choices and complete', () {
    for (final age in [AgeBand.preschool, AgeBand.earlyReader]) {
      for (final mission in kindnessMissions
          .where((m) => m.steps.first.alternateNext != null)) {
        final play = LifePlaySession(age);
        expect(play.begin(mission, 6), isTrue);
        expect(play.choose(mission.id, 0, mission.steps.first.alternative!),
            isTrue);
        play.next();
        expect(play.step, mission.steps.first.alternateNext);
        for (var index = 1; index < play.steps.length; index++) {
          expect(play.choices, hasLength(play.choiceCount));
          expect(play.choose(mission.id, index, play.step!.correct), isTrue);
          play.next();
        }
        expect(play.finished, isTrue);
        expect(play.stars, 0);
      }
    }
  });

  test('kitchen sequencing and counts are age-specific and recipe-bound', () {
    for (final meal in KitchenMeal.values) {
      final recipes =
          lifeMissions.where((entry) => entry.meal == meal).toList();
      expect(recipes, hasLength(3));
      for (final recipe in recipes) {
        expect(recipe.quantity!.item,
            isIn(recipe.steps.map((step) => step.correct)));
        expect(recipe.stepsFor(AgeBand.toddler), recipe.steps);
        expect(recipe.stepsFor(AgeBand.preschool).first.correct,
            LifeItem.washhands);
        expect(recipe.stepsFor(AgeBand.preschool).last.correct, LifeItem.serve);
        final older = recipe.stepsFor(AgeBand.earlyReader);
        expect(older[4].correct.name, 'number${recipe.quantity!.total}');
        expect(older.last.correct, LifeItem.serve);
      }
    }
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
