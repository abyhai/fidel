@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/local_data_screen.dart';
import 'support/journey_app_fixture.dart';

void main() {
  for (final am in [false, true]) {
    testWidgets(
        'data/retention/backup/deletion boundaries are readable without collection at 320px/200%, am $am',
        (tester) async {
      final repository = await readyJourneyRepository(amharic: am);
      final before = (await repository.exportArchive()).encode();
      final container = ProviderContainer(overrides: [
        learningRepositoryOpenerProvider
            .overrideWithValue(() async => repository)
      ]);
      addTearDown(container.dispose);
      await container.read(journeyProvider.notifier).ready;
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: fidelTheme(),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!),
              home: const LocalDataScreen())));
      await tester.pumpAndSettle();
      final strings = FidelStrings(am);
      for (final key in [
        'privacy.records',
        'privacy.retention',
        'privacy.backups',
        'privacy.deletion',
        'privacy.exports',
        'privacy.network',
        'privacy.shared_device'
      ]) {
        final target = find.text(strings.message(key));
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 180);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        expect(target, findsOneWidget);
      }
      expect(find.byType(FilledButton), findsNothing);
      expect((await repository.exportArchive()).encode(), before);
      expect(await repository.retainedSessions('test-explorer'), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
