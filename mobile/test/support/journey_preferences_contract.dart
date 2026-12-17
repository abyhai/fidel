import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';

import 'learning_repository_contract.dart';

/// The same preference behavior runs against real SQLite and IndexedDB stores.
void registerJourneyPreferencesContract({
  required String backend,
  required Future<LearningRepositoryFixture> Function() createFixture,
  bool supportsReopen = false,
}) {
  group('$backend journey preferences', () {
    late LearningRepositoryFixture fixture;
    final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler);
    final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool);

    setUp(() async {
      fixture = await createFixture();
    });
    tearDown(() async => fixture.dispose());

    test('a fresh store has no selected learner or invented setup', () async {
      final journey = await fixture.repository.loadJourney();
      expect(journey.profiles, isEmpty);
      expect(journey.learnerPreferences, isEmpty);
      expect(journey.activeProfile, isNull);
      expect(journey.activeLearnerPreferences, isNull);
      expect(journey.preferences.toJson(), const AppPreferences().toJson());
    });

    test('initial setup creates one learner and all preferences atomically',
        () async {
      final journey =
          await fixture.repository.completeSetup(InitialJourneySetup(
        profile: a,
        language: AppLanguage.am,
        companion: JourneyCompanion.tera,
        soundEnabled: false,
        reduceMotion: true,
      ));
      expect(journey.profiles.single.toJson(), a.toJson());
      expect(journey.activeProfile?.id, a.id);
      expect(
          journey.activeLearnerPreferences?.companion, JourneyCompanion.tera);
      expect(journey.preferences.toJson(), {
        'activeProfileId': a.id,
        'language': 'am',
        'soundEnabled': false,
        'reduceMotion': true,
        'setupComplete': true,
      });
      expect(
          (await fixture.repository.learningReport(a.id, DateTime.utc(2026)))
              .attempts,
          0);
      await expectLater(
          fixture.repository.completeSetup(InitialJourneySetup(profile: b)),
          throwsStateError);
      expect(_json(await fixture.repository.loadJourney()), _json(journey));
    });

    test('setup never replaces existing learners', () async {
      await fixture.repository.replaceAll([a, b]);
      final existing = await fixture.repository.loadJourney();
      expect(existing.preferences.setupComplete, isTrue);
      expect(existing.preferences.activeProfileId, isNull);
      final before = _json(existing);
      await expectLater(
          fixture.repository.completeSetup(InitialJourneySetup(profile: a)),
          throwsStateError);
      expect(_json(await fixture.repository.loadJourney()), before);
    });

    test('field patches preserve selection and independently saved fields',
        () async {
      await fixture.repository.completeSetup(InitialJourneySetup(profile: a));
      await Future.wait([
        fixture.repository.patchAppPreferences(
            const AppPreferencesPatch(language: AppLanguage.am)),
        fixture.repository.patchAppPreferences(
            const AppPreferencesPatch(soundEnabled: false)),
        fixture.repository
            .patchAppPreferences(const AppPreferencesPatch(reduceMotion: true)),
      ]);
      final saved = (await fixture.repository.loadJourney()).preferences;
      expect(saved.activeProfileId, a.id);
      expect(saved.setupComplete, isTrue);
      expect(saved.language, AppLanguage.am);
      expect(saved.soundEnabled, isFalse);
      expect(saved.reduceMotion, isTrue);
      final unchanged = await fixture.repository
          .patchAppPreferences(const AppPreferencesPatch());
      expect(unchanged.toJson(), saved.toJson());
    });

    test('companions stay isolated when profiles reorder or change age',
        () async {
      await fixture.repository.replaceAll([a, b]);
      await fixture.repository.setCompanion(a.id, JourneyCompanion.tera);
      await fixture.repository.setCompanion(b.id, JourneyCompanion.anbessa);
      await fixture.repository.selectActiveProfile(b.id);
      await fixture.repository.replaceAll([
        ChildProfile(id: b.id, ageBand: AgeBand.earlyReader),
        a,
      ]);
      final journey = await fixture.repository.loadJourney();
      expect(journey.profiles.map((profile) => profile.id), [b.id, a.id]);
      expect(journey.activeProfile?.ageBand, AgeBand.earlyReader);
      expect(
          journey.learnerPreferences[a.id]?.companion, JourneyCompanion.tera);
      expect(journey.activeLearnerPreferences?.companion,
          JourneyCompanion.anbessa);
    });

    test('deletion clears active and child data while retaining app choices',
        () async {
      await fixture.repository.completeSetup(InitialJourneySetup(
        profile: a,
        language: AppLanguage.am,
        companion: JourneyCompanion.tera,
        soundEnabled: false,
        reduceMotion: true,
      ));
      await fixture.repository.replaceAll([a, b]);
      await fixture.repository.setCompanion(b.id, JourneyCompanion.anbessa);
      await fixture.repository.recordAttempt(a.id, 'ሀ',
          correctAnswer: true, assisted: false, now: DateTime.utc(2026));
      await fixture.repository.replaceAll([b]);
      final deleted = await fixture.repository.loadJourney();
      expect(deleted.preferences.activeProfileId, isNull);
      expect(deleted.activeProfile, isNull);
      expect(deleted.learnerPreferences.keys, [b.id]);
      expect(deleted.learnerPreferences[b.id]?.companion,
          JourneyCompanion.anbessa);
      expect(deleted.preferences.language, AppLanguage.am);
      expect(deleted.preferences.soundEnabled, isFalse);
      expect(deleted.preferences.reduceMotion, isTrue);
      expect(deleted.preferences.setupComplete, isTrue);
      await fixture.repository.replaceAll([b, a]);
      final readded = await fixture.repository.loadJourney();
      expect(readded.preferences.activeProfileId, isNull);
      expect(
          readded.learnerPreferences[a.id]?.companion, JourneyCompanion.buna);
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 0);
    });

    test('invalid selection and companion targets leave preferences unchanged',
        () async {
      await fixture.repository.completeSetup(InitialJourneySetup(profile: a));
      final before = _json(await fixture.repository.loadJourney());
      for (final id in ['missing', '', '../learner']) {
        await expectLater(
            fixture.repository.selectActiveProfile(id), throwsFormatException);
        await expectLater(
            fixture.repository.setCompanion(id, JourneyCompanion.tera),
            throwsFormatException);
      }
      expect(_json(await fixture.repository.loadJourney()), before);
    });

    test('clearing selection never chooses a sibling automatically', () async {
      await fixture.repository.replaceAll([a, b]);
      await fixture.repository.selectActiveProfile(b.id);
      expect(
          (await fixture.repository.selectActiveProfile(null)).activeProfileId,
          isNull);
      final journey = await fixture.repository.loadJourney();
      expect(journey.profiles, hasLength(2));
      expect(journey.activeProfile, isNull);
    });

    if (supportsReopen) {
      test('preferences and real aggregates survive closing and reopening',
          () async {
        await fixture.repository.completeSetup(InitialJourneySetup(
          profile: a,
          language: AppLanguage.am,
          companion: JourneyCompanion.anbessa,
          soundEnabled: false,
          reduceMotion: true,
        ));
        await fixture.repository.recordAttempt(a.id, 'ሀ',
            correctAnswer: true, assisted: true, now: DateTime.utc(2026));
        final before = _json(await fixture.repository.loadJourney());
        await fixture.reopen();
        expect(_json(await fixture.repository.loadJourney()), before);
        final mastery = await fixture.repository.loadMastery(a.id, 'ሀ');
        expect(mastery.attempts, 1);
        expect(mastery.streak, 0);
      });
    }
  });
}

Map<String, Object?> _json(JourneySnapshot journey) => {
      'profiles': journey.profiles.map((profile) => profile.toJson()).toList(),
      'preferences': journey.preferences.toJson(),
      'learnerPreferences': {
        for (final entry in journey.learnerPreferences.entries)
          entry.key: entry.value.toJson(),
      },
    };
