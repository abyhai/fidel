import 'package:fidel_kids/core/design/fidel_theme.dart';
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
}

/// A connection can become unavailable while its durable store survives.
/// Tests exercise widget/provider recovery, independently of either adapter.
class _Connection implements LearningRepository {
  _Connection(this.store);

  final _LearningStore store;
  bool unavailable = false;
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
    store.profiles = List.of(profiles);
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
    container.read(activeChildProvider.notifier).state = 'learnerA';
  }

  final store = _LearningStore();
  late final _Connection first;
  late final _Connection fresh;
  late final ProviderContainer container;
  int opens = 0;

  Future<void> openInitialConnection() async {
    final repository = await container.read(profileRepositoryProvider.future);
    await repository.load();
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
    fixture.first.unavailable = true;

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
    fixture.container.read(activeChildProvider.notifier).state = 'learnerB';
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

  testWidgets(
      'a later Family save failure refreshes through a fresh connection',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const ProfileScreen());
    expect(find.text('Explorer 1'), findsOneWidget);
    await _tapVisible(tester, find.text('12'));
    fixture.first.unavailable = true;

    await _tapVisible(tester, find.text('Add child profile'));
    await _tapVisible(
        tester, find.widgetWithText(SimpleDialogOption, 'Ages 4–5'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.loadCount, greaterThan(0));
    expect(fixture.store.profiles, hasLength(2));
    expect(find.text('Explorer 1'), findsOneWidget);
    expect(find.text('Explorer 2'), findsOneWidget);
    expect(find.text('Unable to save profiles. Please retry.'), findsOneWidget);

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
