import 'dart:async';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/progress/learning_report.dart';
import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/profiles/learning_report_screen.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SavedAttempt {
  const _SavedAttempt(this.profileId, this.glyph, this.assisted);

  final String profileId;
  final String glyph;
  final bool assisted;
}

class _LearningStore {
  List<ChildProfile> profiles = [
    ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler),
    ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool),
  ];
  final mastery = <String, Map<String, Mastery>>{};
  final savedAttempts = <_SavedAttempt>[];
  AppPreferences preferences =
      const AppPreferences(activeProfileId: 'learnerA', setupComplete: true);
  final learnerPreferences = <String, LearnerPreferences>{
    'learnerA': const LearnerPreferences(profileId: 'learnerA'),
    'learnerB': const LearnerPreferences(profileId: 'learnerB'),
  };
}

/// A connection can become unavailable while its durable store survives.
/// Tests exercise widget/provider recovery, independently of either adapter.
class _Connection implements LearningRepository {
  _Connection(this.store);

  final _LearningStore store;
  bool unavailable = false;
  bool failWrites = false;
  bool closed = false;
  int closeCount = 0;
  int loadCount = 0;
  final attemptedProfiles = <String>[];

  void _requireAvailable() {
    if (unavailable || closed) throw StateError('Connection was closed');
  }

  @override
  Future<List<ChildProfile>> load() async {
    _requireAvailable();
    loadCount++;
    return List.unmodifiable(store.profiles);
  }

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    _requireAvailable();
    final retained = profiles.map((profile) => profile.id).toSet();
    if (profiles.length > 8 || retained.length != profiles.length) {
      throw const FormatException('Invalid profiles');
    }
    store.profiles = List.of(profiles);
    store.mastery.removeWhere((id, _) => !retained.contains(id));
    store.learnerPreferences.removeWhere((id, _) => !retained.contains(id));
    for (final profile in profiles) {
      store.learnerPreferences.putIfAbsent(
          profile.id, () => LearnerPreferences(profileId: profile.id));
    }
    store.preferences = AppPreferences.fromJson({
      ...store.preferences.toJson(),
      'activeProfileId': retained.contains(store.preferences.activeProfileId)
          ? store.preferences.activeProfileId
          : null,
      'setupComplete': profiles.isNotEmpty || store.preferences.setupComplete,
    });
  }

  @override
  Future<JourneySnapshot> loadJourney() async {
    _requireAvailable();
    loadCount++;
    return JourneySnapshot(
      profiles: store.profiles,
      preferences: store.preferences,
      learnerPreferences: store.learnerPreferences,
    );
  }

  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) async {
    _requireAvailable();
    if (store.profiles.isNotEmpty || store.preferences.setupComplete) {
      throw StateError('Already configured');
    }
    store.profiles = [setup.profile];
    store.preferences = AppPreferences(
      activeProfileId: setup.profile.id,
      language: setup.language,
      soundEnabled: setup.soundEnabled,
      reduceMotion: setup.reduceMotion,
      setupComplete: true,
    );
    store.learnerPreferences[setup.profile.id] = LearnerPreferences(
        profileId: setup.profile.id, companion: setup.companion);
    return loadJourney();
  }

  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) async {
    _requireAvailable();
    return store.preferences = store.preferences.apply(patch);
  }

  @override
  Future<AppPreferences> selectActiveProfile(String? profileId) async {
    _requireAvailable();
    if (profileId != null &&
        !store.profiles.any((profile) => profile.id == profileId)) {
      throw const FormatException('Unknown learner');
    }
    return store.preferences = store.preferences.withActiveProfile(profileId);
  }

  @override
  Future<LearnerPreferences> setCompanion(
      String profileId, JourneyCompanion companion) async {
    _requireAvailable();
    if (!store.profiles.any((profile) => profile.id == profileId)) {
      throw const FormatException('Unknown learner');
    }
    return store.learnerPreferences[profileId] =
        LearnerPreferences(profileId: profileId, companion: companion);
  }

  @override
  Future<Mastery> loadMastery(String profileId, String glyph) async {
    _requireAvailable();
    return store.mastery[profileId]?[glyph] ?? const Mastery();
  }

  @override
  Future<Mastery> recordAttempt(
    String profileId,
    String glyph, {
    required bool correctAnswer,
    required bool assisted,
    required DateTime now,
  }) async {
    attemptedProfiles.add(profileId);
    _requireAvailable();
    if (failWrites) throw StateError('Synthetic persistence failure');
    if (!store.profiles.any((profile) => profile.id == profileId)) {
      throw const FormatException('Unknown learner');
    }
    final records = store.mastery.putIfAbsent(profileId, () => {});
    final next = (records[glyph] ?? const Mastery()).record(
      correctAnswer: correctAnswer,
      assisted: assisted,
      now: now,
    );
    records[glyph] = next;
    store.savedAttempts.add(_SavedAttempt(profileId, glyph, assisted));
    return next;
  }

  @override
  Future<List<String>> dueGlyphs(String profileId, DateTime now) async {
    _requireAvailable();
    // Keep the first question deterministic without altering the game itself.
    return ['ሀ'];
  }

  @override
  Future<LearningReport> learningReport(String profileId, DateTime now) async {
    _requireAvailable();
    return LearningReport(store.mastery[profileId] ?? {}, now);
  }

  @override
  void close() {
    closeCount++;
    closed = true;
  }
}

class _RecoveryFixture {
  _RecoveryFixture() {
    first = _Connection(store);
    fresh = _Connection(store);
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        opens++;
        return opens == 1 ? first : fresh;
      }),
    ]);
  }

  final store = _LearningStore();
  late final _Connection first;
  late final _Connection fresh;
  late final ProviderContainer container;
  int opens = 0;

  Future<void> openInitialConnection() async {
    final repository = await container.read(profileRepositoryProvider.future);
    await repository.load();
    final hydrated = Completer<void>();
    final subscription = container.listen(journeyProvider, (_, state) {
      if (!state.busy && !hydrated.isCompleted) hydrated.complete();
    }, fireImmediately: true);
    await hydrated.future;
    subscription.close();
    expect(container.read(journeyProvider).failure, isNull);
    expect(container.read(activeChildProvider), 'learnerA');
  }

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: fidelTheme(), home: home),
    ));
    await tester.pumpAndSettle();
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late _RecoveryFixture fixture;

  setUp(() {
    fixture = _RecoveryFixture();
  });
  tearDown(() => fixture.container.dispose());

  testWidgets('report retry replaces a cached connection that later closed',
      (tester) async {
    fixture.store.mastery['learnerA'] = {
      'ሀ': const Mastery(attempts: 2, correct: 1),
    };
    await fixture.openInitialConnection();
    fixture.first.unavailable = true;
    await fixture.pump(
        tester, const LearningReportScreen(profileId: 'learnerA'));
    expect(find.text('Retry report'), findsOneWidget);
    expect(fixture.opens, 1);

    await _tapVisible(tester, find.text('Retry report'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(find.text('Retry report'), findsNothing);
    expect(find.text('Submitted answers: 2'), findsOneWidget);
    expect(fixture.store.mastery['learnerA']!['ሀ']!.attempts, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice start retry reopens storage after a cached failure',
      (tester) async {
    await fixture.openInitialConnection();
    fixture.first.unavailable = true;
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    expect(find.text('Unable to load practice. Please retry.'), findsOneWidget);
    expect(fixture.opens, 1);
    expect(find.text('Find this letter'), findsNothing);

    await _tapVisible(tester, find.text('Start personalized practice'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(find.text('Find this letter'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'failed answer retry preserves its learner and a hint remains assisted',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final answer = find.widgetWithText(OutlinedButton, 'ሀ');
    expect(answer, findsOneWidget);
    fixture.first.failWrites = true;

    await _tapVisible(tester, answer);

    expect(find.text('Progress could not be saved. Please retry.'),
        findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    expect(fixture.opens, 1);
    // A hint changes the notice but must not hide the need to reopen storage.
    await _tapVisible(tester, find.text('Hint'));
    expect(find.text('Compare the shapes carefully.'), findsOneWidget);
    expect(
        await fixture.container
            .read(journeyProvider.notifier)
            .selectLearner('learnerB'),
        isTrue);
    await tester.pumpAndSettle();

    await _tapVisible(tester, answer);

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.attemptedProfiles, ['learnerA']);
    expect(fixture.store.savedAttempts, hasLength(1));
    final saved = fixture.store.savedAttempts.single;
    expect(saved.profileId, 'learnerA');
    expect(saved.glyph, 'ሀ');
    expect(saved.assisted, isTrue);
    expect(fixture.store.mastery['learnerA']!['ሀ']!.attempts, 1);
    expect(fixture.store.mastery['learnerA']!['ሀ']!.streak, 0);
    expect(fixture.store.mastery['learnerB'], isNull);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(fixture.container.read(activeChildProvider), 'learnerB');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed wrong answer keeps the correct retry assisted',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final correct = find.widgetWithText(OutlinedButton, 'ሀ');
    final wrong = find.byWidgetPredicate((widget) {
      if (widget is! OutlinedButton) return false;
      final child = widget.child;
      if (child is! FittedBox) return false;
      final label = child.child;
      return label is Text && label.data != 'ሀ';
    });
    expect(correct, findsOneWidget);
    expect(wrong, findsOneWidget);
    fixture.first.failWrites = true;

    await _tapVisible(tester, wrong);

    expect(find.text('Progress could not be saved. Please retry.'),
        findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(fixture.store.mastery, isEmpty);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    expect(fixture.opens, 1);

    // No Hint interaction: the earlier wrong choice itself establishes that
    // the correct retry is assisted, even though its write did not commit.
    await _tapVisible(tester, correct);

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.attemptedProfiles, ['learnerA']);
    expect(fixture.store.savedAttempts, hasLength(1));
    final saved = fixture.store.savedAttempts.single;
    expect(saved.profileId, 'learnerA');
    expect(saved.glyph, 'ሀ');
    expect(saved.assisted, isTrue);
    final mastery = fixture.store.mastery['learnerA']!['ሀ']!;
    expect(mastery.attempts, 1);
    expect(mastery.correct, 1);
    expect(mastery.streak, 0);
    expect(mastery.mastered, isFalse);
    expect(fixture.store.mastery['learnerB'], isNull);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed correct write keeps the same retry independent',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final answer = find.widgetWithText(OutlinedButton, 'ሀ');
    expect(answer, findsOneWidget);
    fixture.first.failWrites = true;

    await _tapVisible(tester, answer);

    expect(find.text('Progress could not be saved. Please retry.'),
        findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(fixture.store.mastery, isEmpty);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    expect(fixture.opens, 1);

    // No wrong choice or Hint has occurred; retrying the correct submission
    // after a storage failure must not manufacture assistance or an attempt.
    await _tapVisible(tester, answer);

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.attemptedProfiles, ['learnerA']);
    expect(fixture.store.savedAttempts, hasLength(1));
    final saved = fixture.store.savedAttempts.single;
    expect(saved.profileId, 'learnerA');
    expect(saved.glyph, 'ሀ');
    expect(saved.assisted, isFalse);
    final mastery = fixture.store.mastery['learnerA']!['ሀ']!;
    expect(mastery.attempts, 1);
    expect(mastery.correct, 1);
    expect(mastery.streak, 1);
    expect(mastery.mastered, isFalse);
    expect(fixture.store.mastery['learnerB'], isNull);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Family retains committed choices until an explicit fresh reload',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const ProfileScreen());
    expect(find.text('Explorer 1'), findsOneWidget);
    await _tapVisible(tester, find.text('12'));
    fixture.first.unavailable = true;

    await _tapVisible(tester, find.text('Add child profile'));
    await _tapVisible(
        tester, find.widgetWithText(SimpleDialogOption, 'Ages 4–5'));

    expect(fixture.opens, 1);
    expect(fixture.first.closeCount, 0);
    expect(fixture.store.profiles, hasLength(2));
    expect(find.text('Explorer 1'), findsOneWidget);
    expect(find.text('Explorer 2'), findsOneWidget);
    expect(find.text('Unable to save profiles. Please retry.'), findsOneWidget);
    expect(fixture.container.read(activeChildProvider), 'learnerA');

    await _tapVisible(tester, find.text('Reload saved choices'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.loadCount, greaterThan(0));
    expect(fixture.store.profiles, hasLength(2));
    expect(find.text('Reload saved choices'), findsNothing);
    expect(fixture.container.read(activeChildProvider), 'learnerA');

    await _tapVisible(tester, find.text('Add child profile'));
    await _tapVisible(
        tester, find.widgetWithText(SimpleDialogOption, 'Ages 4–5'));

    expect(fixture.opens, 2);
    expect(fixture.store.profiles, hasLength(3));
    expect(find.text('Explorer 3'), findsOneWidget);
    expect(find.text('Unable to save profiles. Please retry.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
