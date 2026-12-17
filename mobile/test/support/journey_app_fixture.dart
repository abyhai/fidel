import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

Future<SqliteProfileRepository> readyJourneyRepository(
    {bool amharic = false}) async {
  final repository = SqliteProfileRepository(sqlite3.openInMemory());
  addTearDown(repository.close);
  await repository.completeSetup(InitialJourneySetup(
      profile: ChildProfile(id: 'test-explorer', ageBand: AgeBand.preschool),
      language: amharic ? AppLanguage.am : AppLanguage.en));
  return repository;
}

Widget journeyApp(SqliteProfileRepository repository,
        {Widget child = const FidelKidsApp()}) =>
    ProviderScope(overrides: [
      learningRepositoryOpenerProvider
          .overrideWithValue(() async => repository),
    ], child: child);

Future<void> pumpReadyJourney(WidgetTester tester,
    {bool amharic = false, Widget Function(Widget)? wrapper}) async {
  final repository = await readyJourneyRepository(amharic: amharic);
  final app = journeyApp(repository);
  await tester.pumpWidget(wrapper?.call(app) ?? app);
  await tester.pumpAndSettle();
}
