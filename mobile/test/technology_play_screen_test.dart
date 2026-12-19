@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/games/life_play_rewards.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/features/games/life_play_screen.dart';
import 'package:fidel_kids/features/games/life_world_shortcuts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'life_play_screen_test.dart' show tapLife;
import 'support/journey_app_fixture.dart';

void main() {
  test('navigation uses Ethiopic fallback', () {
    final theme = fidelTheme();
    final bar = theme.navigationBarTheme;
    final rail = theme.navigationRailTheme;
    final selected = bar.labelTextStyle!.resolve({WidgetState.selected})!;
    final unselected = bar.labelTextStyle!.resolve({})!;
    expect(selected.fontFamilyFallback, contains('NotoSansEthiopic'));
    expect(unselected.fontFamilyFallback, contains('NotoSansEthiopic'));
    final railSelected = rail.selectedLabelTextStyle!;
    final railUnselected = rail.unselectedLabelTextStyle!;
    expect(railSelected.fontFamilyFallback, contains('NotoSansEthiopic'));
    expect(railUnselected.fontFamilyFallback, contains('NotoSansEthiopic'));
  });

  testWidgets('phone home opens all three worlds in one visible tap',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    for (final world in LifeWorld.values) {
      final shortcut = find.byKey(ValueKey('life-shortcut-${world.name}'));
      expect(shortcut.hitTestable(), findsOneWidget);
      expect(tester.getSize(shortcut).height, greaterThanOrEqualTo(48));
      await tester.tap(shortcut);
      await tester.pumpAndSettle();
      final screen = tester.widget<LifePlayScreen>(find.byType(LifePlayScreen));
      expect(screen.initialWorld, world);
      final chip = tester
          .widget<ChoiceChip>(find.byKey(ValueKey('life-world-${world.name}')));
      expect(chip.selected, isTrue);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('all shortcuts remain reachable on 320px at 200% text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final amharic in [false, true]) {
      LifeWorld? selected;
      await tester.pumpWidget(MaterialApp(
          theme: fidelTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!),
          home: Scaffold(
              body: ListView(padding: const EdgeInsets.all(16), children: [
            LifeWorldShortcuts(
                amharic: amharic, onOpen: (world) => selected = world),
          ]))));
      await tester.pumpAndSettle();
      for (final world in LifeWorld.values) {
        await tapLife(
            tester, find.byKey(ValueKey('life-shortcut-${world.name}')));
        expect(selected, world);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('robot rejects a bad program, edits, saves once and replays',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = await readyJourneyRepository();
    final LifePlayRewardRepository rewards = repository;
    final binding =
        (await rewards.loadLifePlayRewards('test-explorer')).binding;
    for (final id in [
      LifeMissionId.breakfast,
      LifeMissionId.greetings,
      LifeMissionId.devices
    ]) {
      await rewards.completeLifePlayMission(binding, id);
    }
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
            theme: fidelTheme(),
            home: LifePlayScreen(
                profile: ChildProfile(
                    id: 'test-explorer', ageBand: AgeBand.preschool),
                amharic: false,
                initialWorld: LifeWorld.technology))));
    await tester.pumpAndSettle();
    Future<void> tap(String key) => tapLife(tester, find.byKey(ValueKey(key)));
    await tap('life-mission-robotroute');
    for (var i = 0; i < 3; i++) {
      await tap('life-command-up');
    }
    await tap('life-program-run');
    expect(find.text('A wall stopped the robot. Change the commands.'),
        findsOneWidget);
    expect(
        (await rewards.loadLifePlayRewards('test-explorer')).rewards.stars, 3);
    await tap('life-program-undo');
    await tap('life-program-clear');
    for (final command in ['right', 'up', 'right']) {
      await tap('life-command-$command');
    }
    await tap('life-program-run');
    expect(find.text('Mission complete!'), findsOneWidget);
    final completed = await repository.evidenceSummary('test-explorer');
    expect(completed.lifePlay.stars, 4);
    expect(completed.activities, isEmpty);
    expect(completed.lifePlay.toJson()['version'], '4');
    await tapLife(tester, find.widgetWithText(FilledButton, 'Back to worlds'));
    await tap('life-mission-robotroute');
    for (final command in ['right', 'up', 'right']) {
      await tap('life-command-$command');
    }
    await tap('life-program-run');
    expect(
        (await rewards.loadLifePlayRewards('test-explorer')).rewards.stars, 4);
    expect(tester.takeException(), isNull);
  });
}
