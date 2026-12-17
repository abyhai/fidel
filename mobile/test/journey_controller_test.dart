import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('an existing learner requires explicit durable selection', () async {
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    await repository
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.preschool)]);
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider
          .overrideWithValue(() async => repository),
    ]);
    addTearDown(container.dispose);
    final controller = container.read(journeyProvider.notifier);
    await controller.ready;
    expect(container.read(activeChildProvider), isNull);
    final selected = await controller.selectLearner('one');
    expect(selected, isTrue,
        reason: container.read(journeyProvider).cause.toString());
    expect(container.read(activeChildProvider), 'one');
    expect((await repository.loadJourney()).preferences.activeProfileId, 'one');
    final saved = await controller.preferences(const AppPreferencesPatch(
        language: AppLanguage.am, soundEnabled: false));
    expect(saved, isTrue,
        reason: container.read(journeyProvider).cause.toString());
    expect(container.read(journeyProvider).snapshot!.preferences.language,
        AppLanguage.am);
  });
}
