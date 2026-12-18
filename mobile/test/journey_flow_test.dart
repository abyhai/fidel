import 'support/unlock_grown_up.dart';
import 'dart:io';
import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/audio/audio_preference_scope.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:fidel_kids/core/progress/learning_report.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/journey/journey_landing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqlite3/sqlite3.dart';
import 'support/journey_app_fixture.dart';

Future<void> reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 180,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final amharic in [false, true]) {
    testWidgets(
        'first setup is explicit, bilingual and durable: Amharic $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final base = Directory.systemTemp.resolveSymbolicLinksSync();
      final folder =
          Directory.systemTemp.createTempSync('fidel-journey-widget-');
      final file = path.join(folder.path, 'learning.sqlite');
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        final target = folder.resolveSymbolicLinksSync();
        expect(path.dirname(target), base);
        expect(
            path.basename(target).startsWith('fidel-journey-widget-'), isTrue);
        folder.deleteSync(recursive: true);
      });
      var firstConnection = true;
      Widget app() => MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: ProviderScope(
              key: UniqueKey(),
              overrides: [
                learningRepositoryOpenerProvider.overrideWithValue(() async {
                  final repository =
                      SqliteProfileRepository(sqlite3.open(file));
                  final failSetup = firstConnection && !amharic;
                  firstConnection = false;
                  return failSetup ? _FailSetup(repository) : repository;
                }),
              ],
              child: const FidelKidsApp()));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.byType(JourneySetupScreen), findsOneWidget);
      if (amharic) await tapVisible(tester, find.text('አማርኛ'));
      final proceed = amharic ? 'ቀጥል' : 'Continue';
      await tapVisible(tester, find.text(proceed));
      await unlockGrownUp(tester, correct: false);
      expect(find.text(amharic ? 'እንደገና ይሞክሩ።' : 'Please try again.'),
          findsOneWidget);
      final before = SqliteProfileRepository(sqlite3.open(file));
      expect(await before.load(), isEmpty);
      before.close();
      await unlockGrownUp(tester);
      await tapVisible(tester, find.text(amharic ? 'ድምፅ' : 'Sound'));
      await tapVisible(
          tester, find.text(amharic ? 'እንቅስቃሴ ይቀንስ' : 'Gentler motion'));
      await tapVisible(tester, find.text(proceed));
      await tapVisible(tester, find.text(amharic ? 'ዕድሜ 4–5' : 'Ages 4–5'));
      await tapVisible(tester, find.text(proceed));
      await tapVisible(tester, find.text(amharic ? 'ቴራ' : 'Tera'));
      await tapVisible(tester, find.text(amharic ? 'እንጀምር' : 'Let’s explore'));
      if (!amharic) {
        expect(find.text('Every adventure needs a friend.'), findsOneWidget);
        expect(
            find.text(
                'We couldn’t confirm your saved choices. Your choices are still here. Try again.'),
            findsOneWidget);
        final untouched = SqliteProfileRepository(sqlite3.open(file));
        expect(await untouched.load(), isEmpty);
        untouched.close();
        await tapVisible(tester, find.text('Let’s explore'));
      }
      expect(find.byType(JourneySetupScreen), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      final check = SqliteProfileRepository(sqlite3.open(file));
      final saved = await check.loadJourney();
      expect(saved.profiles, hasLength(1));
      expect(saved.activeProfile!.ageBand, AgeBand.preschool);
      expect(saved.preferences.language,
          amharic ? AppLanguage.am : AppLanguage.en);
      expect(saved.preferences.soundEnabled, isFalse);
      expect(saved.preferences.reduceMotion, isTrue);
      expect(saved.activeLearnerPreferences!.companion, JourneyCompanion.tera);
      expect(
          (await check.learningReport(saved.activeProfile!.id, DateTime.now()))
              .attempts,
          0);
      check.close();
      final context = tester.element(find.byType(NavigationBar));
      expect(MediaQuery.disableAnimationsOf(context), isTrue);
      expect(AudioPreferenceScope.soundEnabledOf(context), isFalse);
      if (!amharic) {
        await tapVisible(tester, find.text('Read'));
        await tapVisible(tester, find.text('Build this word'));
        await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
        expect(find.text('Well done!'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.byType(JourneySetupScreen), findsNothing);
      expect(find.byType(LearnerChooser), findsNothing);
      expect(find.text(amharic ? 'መነሻ' : 'Home'), findsOneWidget);
      if (!amharic) {
        await tapVisible(tester, find.text('Read'));
        expect(find.text('Well done!'), findsNothing);
        await tapVisible(tester, find.text('Build this word'));
        final tile = find.widgetWithText(OutlinedButton, 'ማ');
        await reveal(tester, tile);
        expect(tester.widget<OutlinedButton>(tile).onPressed, isNotNull);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'legacy learners require a chooser and deleting the last learner keeps configured preferences',
      (tester) async {
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repository.close);
    await repository
        .replaceAll([ChildProfile(id: 'existing', ageBand: AgeBand.toddler)]);
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    expect(find.byType(LearnerChooser), findsOneWidget);
    expect(container.read(activeChildProvider), isNull);
    await tapVisible(tester, find.text('Explorer 1'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(container.read(activeChildProvider), 'existing');
    await container.read(journeyProvider.notifier).preferences(
        const AppPreferencesPatch(soundEnabled: false, reduceMotion: true));
    await container.read(journeyProvider.notifier).profiles((_) => []);
    await tester.pumpAndSettle();
    expect(find.byType(LearnerChooser), findsOneWidget);
    expect(find.byType(JourneySetupScreen), findsNothing);
    expect(container.read(activeChildProvider), isNull);
    final saved = await repository.loadJourney();
    expect(saved.preferences.setupComplete, isTrue);
    expect(saved.preferences.soundEnabled, isFalse);
    expect(saved.preferences.reduceMotion, isTrue);
  });

  testWidgets(
      'learner switches retain library search and preferences retain the current reading round',
      (tester) async {
    final repository = await readyJourneyRepository();
    await repository.replaceAll([
      ...(await repository.load()),
      ChildProfile(id: 'second', ageBand: AgeBand.toddler)
    ]);
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Learn'));
    await tester.enterText(find.byType(TextField), 'ሙ');
    await tester.pumpAndSettle();
    await container
        .read(journeyProvider.notifier)
        .preferences(const AppPreferencesPatch(reduceMotion: true));
    await container.read(journeyProvider.notifier).selectLearner('second');
    await tester.pumpAndSettle();
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'ሙ');
    expect(find.text('1 Fidel families'), findsOneWidget);
    await tapVisible(tester, find.text('Read'));
    await tapVisible(tester, find.text('Build this word'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
    expect(find.text('Well done!'), findsOneWidget);
    await container
        .read(journeyProvider.notifier)
        .preferences(const AppPreferencesPatch(soundEnabled: false));
    await container
        .read(journeyProvider.notifier)
        .companion('second', JourneyCompanion.anbessa);
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ማ'))
            .onPressed,
        isNull);
    await tapVisible(tester, find.text('Learn'));
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'ሙ');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'deleting a bound practice learner blocks advancement and requires a new round',
      (tester) async {
    final repository = await readyJourneyRepository();
    final id = (await repository.loadJourney()).activeProfile!.id;
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await container.read(journeyProvider.notifier).ready;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PersonalizedPractice())));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Start personalized practice'));
    await container.read(journeyProvider.notifier).profiles((_) => []);
    await tester.pumpAndSettle();
    expect(
        find.text('This learner was removed. Start a new round to continue.'),
        findsOneWidget);
    final choiceFinder = find.byWidgetPredicate(
        (widget) => widget is OutlinedButton && widget.child is FittedBox);
    expect(find.text('0 / 5'), findsOneWidget);
    for (var scroll = 0;
        scroll < 10 && choiceFinder.evaluate().isEmpty;
        scroll++) {
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pumpAndSettle();
    }
    final choices = tester
        .widgetList<OutlinedButton>(find.byType(OutlinedButton))
        .where((button) => button.child is FittedBox);
    expect(choices, isNotEmpty);
    expect(choices.every((button) => button.onPressed == null), isTrue);
    expect(
        choices.every((button) =>
            ((button.child as FittedBox).child as Text).data == '·'),
        isTrue);
    expect(
        find.byWidgetPredicate((widget) =>
            widget is Semantics &&
            (widget.properties.label?.startsWith('Target letter: ') ?? false)),
        findsNothing);
    expect(await repository.load(), isEmpty);
    await expectLater(repository.loadMastery(id, 'ሀ'), throwsFormatException);
  });

  testWidgets('saved motion preference cannot override OS reduced motion',
      (tester) async {
    final repository = await readyJourneyRepository();
    await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: journeyApp(repository)));
    await tester.pumpAndSettle();
    expect((await repository.loadJourney()).preferences.reduceMotion, isFalse);
    expect(
        MediaQuery.disableAnimationsOf(
            tester.element(find.byType(NavigationBar))),
        isTrue);
  });

  testWidgets(
      'Home recommendation uses only saved matching answers and due review',
      (tester) async {
    final repository = await readyJourneyRepository();
    final now = DateTime.utc(2026, 1, 3);
    await repository.recordAttempt('test-explorer', 'ሀ',
        correctAnswer: true,
        assisted: false,
        now: now.subtract(const Duration(days: 2)));
    await tester.pumpWidget(ProviderScope(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository),
      journeyClockProvider.overrideWithValue(() => now),
    ], child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('A little review, just for you'), 180);
    expect(find.text('1 saved matching answer · 1 letter due for review'),
        findsOneWidget);
    final report = await repository.learningReport('test-explorer', now);
    expect(report.attempts, 1);
    expect(report.practiced, 1);
    expect(report.mastered, 0);
  });

  testWidgets(
      'practice entered from Games refreshes Home after a committed answer',
      (tester) async {
    final repository = await readyJourneyRepository();
    await tester.pumpWidget(journeyApp(repository));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Play'));
    await tapVisible(tester, find.text('My practice'));
    await tapVisible(tester, find.text('Start personalized practice'));
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    await tapVisible(tester, find.widgetWithText(OutlinedButton, target));
    expect(
        (await repository.learningReport('test-explorer', DateTime.now()))
            .attempts,
        1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Leave this round?'), findsOneWidget);
    await tapVisible(
        tester, find.byKey(const ValueKey('round-confirm-retirement')));
    expect(find.byType(PersonalizedPractice), findsNothing);
    final recorded = (await repository.evidenceSummary('test-explorer'))
        .activities
        .values
        .single;
    expect(recorded.attempts, 1);
    expect(recorded.completedSessions, 0);
    await tapVisible(tester, find.text('Home'));
    final summary =
        find.text('1 saved matching answer · 0 letters due for review');
    await tester.scrollUntilVisible(summary, 180);
    expect(summary, findsOneWidget);
    expect(find.text('Ready for your first letter game?'), findsNothing);
  });

  testWidgets(
      'Home Retry reloads selection after an externally deleted learner',
      (tester) async {
    final repository = await readyJourneyRepository();
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await repository.replaceAll([]);
    expect(container.read(activeChildProvider), 'test-explorer');
    container.invalidate(homeRecommendationProvider);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Retry'));
    expect(container.read(activeChildProvider), isNull);
    expect(find.byType(LearnerChooser), findsOneWidget);
    expect(find.byType(JourneySetupScreen), findsNothing);
    expect((await repository.loadJourney()).preferences.setupComplete, isTrue);
  });
  testWidgets('learner switches start fresh reading tiles and game scores',
      (tester) async {
    final repository = await readyJourneyRepository();
    await repository.replaceAll([
      ...(await repository.load()),
      ChildProfile(id: 'second', ageBand: AgeBand.toddler)
    ]);
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Read'));
    await tapVisible(tester, find.text('Build this word'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
    expect(find.text('Well done!'), findsOneWidget);
    await tapVisible(tester, find.text('Play'));
    await tapVisible(tester, find.text('Let’s play'));
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    await tapVisible(tester, find.widgetWithText(OutlinedButton, target));
    expect(find.text('1 / 5'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Family profiles'));
    await tapVisible(tester, find.text('Explorer 2'));
    await tapVisible(
        tester, find.byKey(const ValueKey('learner-switch-confirm')));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 / 5'), findsNothing);
    expect(find.text('Let’s play'), findsOneWidget);
    await tapVisible(tester, find.text('Read'));
    expect(find.text('Well done!'), findsNothing);
    await tapVisible(tester, find.text('Build this word'));
    final firstTile = find.widgetWithText(OutlinedButton, 'ማ');
    await tester.ensureVisible(firstTile);
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(firstTile).onPressed, isNotNull);
    await tapVisible(tester, find.byTooltip('Family profiles'));
    await tapVisible(tester, find.text('Explorer 1'));
    await tapVisible(
        tester, find.byKey(const ValueKey('learner-switch-confirm')));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsNothing);
    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Build this word'));
    await tester.ensureVisible(firstTile);
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(firstTile).onPressed, isNotNull);
  });

  testWidgets(
      'a pushed practice route keeps its original learner after the shell switches',
      (tester) async {
    final repository = await readyJourneyRepository();
    await repository.replaceAll([
      ...(await repository.load()),
      ChildProfile(id: 'second', ageBand: AgeBand.toddler)
    ]);
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Play'));
    await tapVisible(tester, find.text('My practice'));
    await tapVisible(tester, find.text('Start personalized practice'));
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    await container.read(journeyProvider.notifier).selectLearner('second');
    await tester.pumpAndSettle();
    expect(find.text('This round: Explorer 1'), findsOneWidget);
    expect(
        find.text(
            'You changed explorers. This round still belongs to the learner who started it.'),
        findsOneWidget);
    await tapVisible(tester, find.widgetWithText(OutlinedButton, target));
    expect(find.text('1 / 5'), findsOneWidget);
    expect(
        (await repository.learningReport('test-explorer', DateTime.now()))
            .attempts,
        1);
    expect((await repository.learningReport('second', DateTime.now())).attempts,
        0);
    expect(container.read(activeChildProvider), 'second');
  });
  testWidgets(
      'practice relabels a retained learner after an earlier sibling is deleted',
      (tester) async {
    final repository = await readyJourneyRepository();
    await repository.replaceAll([
      ...(await repository.load()),
      ChildProfile(id: 'second', ageBand: AgeBand.toddler)
    ]);
    await repository.selectActiveProfile('second');
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await container.read(journeyProvider.notifier).ready;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PersonalizedPractice())));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Start personalized practice'));
    expect(find.text('This round: Explorer 2'), findsOneWidget);
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    await container.read(journeyProvider.notifier).profiles((profiles) =>
        profiles.where((profile) => profile.id == 'second').toList());
    await tester.pumpAndSettle();
    expect(find.text('This round: Explorer 1'), findsOneWidget);
    expect(find.text('This round: Explorer 2'), findsNothing);
    await tapVisible(tester, find.widgetWithText(OutlinedButton, target));
    expect((await repository.learningReport('second', DateTime.now())).attempts,
        1);
    expect(container.read(activeChildProvider), 'second');
  });
  testWidgets(
      'a setup completed elsewhere is adopted only after explicit reload',
      (tester) async {
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repository.close);
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Continue'));
    await unlockGrownUp(tester);
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('Ages 4–5'));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('Tera'));
    await repository.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'other-tab', ageBand: AgeBand.toddler),
        companion: JourneyCompanion.anbessa,
        soundEnabled: false,
        reduceMotion: true));
    expect(container.read(activeChildProvider), isNull);
    await tapVisible(tester, find.text('Let’s explore'));
    expect(find.byType(JourneySetupScreen), findsOneWidget);
    expect(find.text('Every adventure needs a friend.'), findsOneWidget);
    expect((await repository.load()).single.id, 'other-tab');
    await tapVisible(tester, find.text('Reload saved choices'));
    expect(find.byType(JourneySetupScreen), findsNothing);
    expect(container.read(activeChildProvider), 'other-tab');
    final committed = await repository.loadJourney();
    expect(committed.profiles, hasLength(1));
    expect(committed.activeProfile!.ageBand, AgeBand.toddler);
    expect(committed.activeLearnerPreferences!.companion,
        JourneyCompanion.anbessa);
    expect(committed.preferences.soundEnabled, isFalse);
    expect(committed.preferences.reduceMotion, isTrue);
  });
}

/// Rejects the first setup before any write; a fresh connection can retry it.
class _FailSetup implements LearningRepository {
  _FailSetup(this.delegate);
  final LearningRepository delegate;
  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) async =>
      throw StateError('Synthetic setup storage failure');
  @override
  Future<JourneySnapshot> loadJourney() => delegate.loadJourney();
  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) =>
      delegate.patchAppPreferences(patch);
  @override
  Future<AppPreferences> selectActiveProfile(String? id) =>
      delegate.selectActiveProfile(id);
  @override
  Future<LearnerPreferences> setCompanion(
          String id, JourneyCompanion companion) =>
      delegate.setCompanion(id, companion);
  @override
  Future<List<ChildProfile>> load() => delegate.load();
  @override
  Future<void> replaceAll(List<ChildProfile> profiles) =>
      delegate.replaceAll(profiles);
  @override
  Future<Mastery> loadMastery(String id, String glyph) =>
      delegate.loadMastery(id, glyph);
  @override
  Future<Mastery> recordAttempt(String id, String glyph,
          {required bool correctAnswer,
          required bool assisted,
          required DateTime now}) =>
      delegate.recordAttempt(id, glyph,
          correctAnswer: correctAnswer, assisted: assisted, now: now);
  @override
  Future<List<String>> dueGlyphs(String id, DateTime now) =>
      delegate.dueGlyphs(id, now);
  @override
  Future<LearningReport> learningReport(String id, DateTime now) =>
      delegate.learningReport(id, now);
  @override
  void close() => delegate.close();
}
