@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_providers.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence_repository.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/progress/learning_report.dart';
import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/learning_report_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

final _now = DateTime.utc(2026, 12, 17, 12);

/// Controls transport failures around the real durable repository. It never
/// substitutes in-memory learning outcomes for the SQLite implementation.
class _ReportConnection
    implements LearningRepository, LearningEvidenceRepository {
  _ReportConnection(this.delegate);
  final SqliteProfileRepository delegate;
  bool failReport = false;
  bool failSummary = false;
  bool closed = false;
  int closeCount = 0;
  Completer<void>? patchEntered;
  Completer<void>? patchBarrier;
  Completer<void>? attemptEntered;
  Completer<void>? attemptBarrier;

  void _available() {
    if (closed) throw StateError('Synthetic closed connection');
  }

  @override
  Future<LearningReport> learningReport(String id, DateTime now) {
    _available();
    if (failReport) throw StateError('Synthetic report read failure');
    return delegate.learningReport(id, now);
  }

  @override
  Future<LearnerEvidenceSummary> evidenceSummary(String id) {
    _available();
    if (failSummary) throw StateError('Synthetic summary read failure');
    return delegate.evidenceSummary(id);
  }

  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) async {
    _available();
    if (patchEntered?.isCompleted == false) patchEntered!.complete();
    await patchBarrier?.future;
    _available();
    return delegate.patchAppPreferences(patch);
  }

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
      DurableEvidenceCommand command) async {
    _available();
    if (command.kind == DurableEvidenceCommandKind.attempt) {
      if (attemptEntered?.isCompleted == false) attemptEntered!.complete();
      await attemptBarrier?.future;
    }
    _available();
    return delegate.applyEvidenceCommand(command);
  }

  @override
  Future<List<ChildProfile>> load() {
    _available();
    return delegate.load();
  }

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) {
    _available();
    return delegate.replaceAll(profiles);
  }

  @override
  Future<JourneySnapshot> loadJourney() {
    _available();
    return delegate.loadJourney();
  }

  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) {
    _available();
    return delegate.completeSetup(setup);
  }

  @override
  Future<AppPreferences> selectActiveProfile(String? id) {
    _available();
    return delegate.selectActiveProfile(id);
  }

  @override
  Future<LearnerPreferences> setCompanion(
      String id, JourneyCompanion companion) {
    _available();
    return delegate.setCompanion(id, companion);
  }

  @override
  Future<Mastery> loadMastery(String id, String glyph) {
    _available();
    return delegate.loadMastery(id, glyph);
  }

  @override
  Future<Mastery> recordAttempt(String id, String glyph,
      {required bool correctAnswer,
      required bool assisted,
      required DateTime now}) {
    _available();
    return delegate.recordAttempt(id, glyph,
        correctAnswer: correctAnswer, assisted: assisted, now: now);
  }

  @override
  Future<List<String>> dueGlyphs(String id, DateTime now) {
    _available();
    return delegate.dueGlyphs(id, now);
  }

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String id) {
    _available();
    return delegate.prepareEvidenceSession(id);
  }

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
      SessionIssueCommand command) {
    _available();
    return delegate.issueEvidenceSession(command);
  }

  @override
  Future<DurableEvidenceSession> loadEvidenceSession(String id) {
    _available();
    return delegate.loadEvidenceSession(id);
  }

  @override
  Future<int> pruneEvidence() {
    _available();
    return delegate.pruneEvidence();
  }

  @override
  void close() {
    if (closed) return;
    closed = true;
    closeCount++;
    delegate.close();
  }
}

class _ReportFixture {
  _ReportFixture(this.directory, this.temporaryRoot)
      : path = p.join(directory.path, 'report.sqlite') {
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        final connection = _ReportConnection(
            SqliteProfileRepository(sqlite3.open(path), clock: () => _now));
        connections.add(connection);
        return connection;
      }),
      journeyClockProvider.overrideWithValue(() => _now),
    ]);
  }
  final Directory directory;
  final String temporaryRoot, path;
  late final ProviderContainer container;
  final connections = <_ReportConnection>[];
  _ReportConnection get first => connections.first;

  static Future<_ReportFixture> create({bool amharic = false}) async {
    final directory =
        Directory.systemTemp.createTempSync('fidel_report_widget_');
    final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
    final fixture = _ReportFixture(directory, temporaryRoot);
    final seed =
        SqliteProfileRepository(sqlite3.open(fixture.path), clock: () => _now);
    try {
      final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool);
      await seed.completeSetup(InitialJourneySetup(
          profile: a, language: amharic ? AppLanguage.am : AppLanguage.en));
      await seed.replaceAll(
          [a, ChildProfile(id: 'learnerB', ageBand: AgeBand.toddler)]);
    } finally {
      seed.close();
    }
    await fixture.container.read(journeyProvider.notifier).ready;
    return fixture;
  }

  Future<void> pump(WidgetTester tester,
      {String profileId = 'learnerA',
      double textScale = 1,
      bool reducedMotion = false}) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: fidelTheme(),
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(textScale),
                    disableAnimations: reducedMotion),
                child: child!),
            home: LearningReportScreen(profileId: profileId))));
    await tester.pumpAndSettle();
  }

  void dispose() {
    container.dispose();
    for (final connection in connections) {
      connection.close();
    }
    final resolved = directory.resolveSymbolicLinksSync();
    if (p.dirname(resolved) != temporaryRoot ||
        !p.basename(resolved).startsWith('fidel_report_widget_')) {
      throw StateError('Refusing cleanup outside the owned report fixture');
    }
    directory.deleteSync(recursive: true);
  }
}

Future<void> _observed(_ReportConnection repository, LearningActivityKind kind,
    {bool wrong = false, bool hint = false}) async {
  var session = await repository.issueEvidenceSession(SessionIssueCommand(
      ticket: await repository.prepareEvidenceSession('learnerA'),
      activity: LearningActivity(kind),
      curriculumVersion: 'fidel-core-1',
      plannedItemCount: 1));
  session = (await repository.applyEvidenceCommand(
          DurableEvidenceCommand.beginPrompt(
              sessionId: session.session.id,
              expectedRevision: session.session.revision,
              promptId: 'first',
              item: const CurriculumItemReference(
                  curriculumVersion: 'fidel-core-1',
                  kind: CurriculumItemKind.glyph,
                  itemId: 'fidel.glyph.u1200'))))
      .next;
  if (wrong) {
    session = (await repository.applyEvidenceCommand(
            DurableEvidenceCommand.attempt(
                sessionId: session.session.id,
                expectedRevision: session.session.revision,
                correct: false,
                occurredAt: _now)))
        .next;
  }
  if (hint) {
    session = (await repository.applyEvidenceCommand(
            DurableEvidenceCommand.hint(
                sessionId: session.session.id,
                expectedRevision: session.session.revision)))
        .next;
  }
  session = (await repository.applyEvidenceCommand(
          DurableEvidenceCommand.attempt(
              sessionId: session.session.id,
              expectedRevision: session.session.revision,
              correct: true,
              occurredAt: _now)))
      .next;
  await repository.applyEvidenceCommand(DurableEvidenceCommand.finish(
      sessionId: session.session.id,
      expectedRevision: session.session.revision,
      completedAt: _now));
}

Finder _card(LearningActivityKind kind) =>
    find.byKey(ValueKey('report-activity-${kind.name}'));
Finder _within(Finder parent, String text) =>
    find.descendant(of: parent, matching: find.text(text));

void main() {
  testWidgets(
      'separates observed skill/activity outcomes from preserved matching totals',
      (tester) async {
    final fixture = await _ReportFixture.create();
    addTearDown(fixture.dispose);
    for (var old = 0; old < 3; old++) {
      await fixture.first.recordAttempt('learnerA', 'ሀ',
          correctAnswer: true, assisted: false, now: _now);
    }
    await _observed(fixture.first, LearningActivityKind.personalizedPractice,
        wrong: true, hint: true);
    await _observed(fixture.first, LearningActivityKind.detective);
    await _observed(fixture.first, LearningActivityKind.familyTrain,
        wrong: true);
    await _observed(fixture.first, LearningActivityKind.wordBuilder,
        hint: true);
    await fixture.pump(tester);
    final practice = _card(LearningActivityKind.personalizedPractice);
    expect(_within(practice, 'Submitted answers: 2'), findsOneWidget);
    expect(_within(practice, 'Incorrect answers: 1'), findsOneWidget);
    expect(_within(practice, 'Independent correct: 0'), findsOneWidget);
    expect(_within(practice, 'Assisted correct: 1'), findsOneWidget);
    expect(_within(practice, 'Completed rounds: 1'), findsOneWidget);
    expect(
        _within(
            _card(LearningActivityKind.detective), 'Independent correct: 1'),
        findsOneWidget);
    expect(
        _within(
            _card(LearningActivityKind.familyTrain), 'Family-order sequencing'),
        findsOneWidget);
    expect(
        _within(_card(LearningActivityKind.wordBuilder),
            'Copying visible word tiles'),
        findsOneWidget);
    final matching = find.byKey(const ValueKey('report-matching-totals'));
    expect(_within(matching, 'Submitted answers: 5'), findsOneWidget);
    expect(_within(matching, 'Accuracy: 80%'), findsOneWidget);
    expect(_within(matching, 'Practiced: 1 / 231'), findsOneWidget);
    expect(find.textContaining('sections must not be added together'),
        findsOneWidget);
    expect(find.textContaining('does not establish reading comprehension'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'empty activity coverage stays empty and profile updates never show sibling totals',
      (tester) async {
    final fixture = await _ReportFixture.create();
    addTearDown(fixture.dispose);
    await fixture.first.recordAttempt('learnerA', 'ሀ',
        correctAnswer: true, assisted: false, now: _now);
    await fixture.pump(tester);
    expect(find.text('No recorded answers yet.'), findsNWidgets(4));
    final matching = find.byKey(const ValueKey('report-matching-totals'));
    expect(_within(matching, 'Submitted answers: 1'), findsOneWidget);
    expect(find.textContaining('Earlier matching progress is preserved'),
        findsOneWidget);
    await _observed(fixture.first, LearningActivityKind.detective);
    await fixture.pump(tester, profileId: 'learnerB');
    expect(find.text('No recorded answers yet.'), findsNWidgets(4));
    expect(_within(matching, 'Submitted answers: 0'), findsOneWidget);
    expect(_within(matching, 'Accuracy: No attempts yet'), findsOneWidget);
    expect(find.text('Independent correct: 1'), findsNothing);
  });

  testWidgets(
      'summary failure is visible and explicit retry reopens without resetting evidence',
      (tester) async {
    final fixture = await _ReportFixture.create();
    addTearDown(fixture.dispose);
    await _observed(fixture.first, LearningActivityKind.wordBuilder,
        hint: true);
    fixture.first.failSummary = true;
    await fixture.pump(tester);
    expect(find.text('Retry report'), findsOneWidget);
    await tester.tap(find.text('Retry report'));
    await tester.pumpAndSettle();
    expect(fixture.connections, hasLength(2));
    expect(fixture.first.closeCount, 1);
    expect(find.text('Retry report'), findsNothing);
    expect(
        _within(_card(LearningActivityKind.wordBuilder), 'Assisted correct: 1'),
        findsOneWidget);
    expect(
        _within(_card(LearningActivityKind.wordBuilder), 'Completed rounds: 1'),
        findsOneWidget);
  });

  testWidgets('stale report retry cannot close a pending preference write',
      (tester) async {
    final fixture = await _ReportFixture.create();
    addTearDown(fixture.dispose);
    fixture.first.failReport = true;
    await fixture.pump(tester);
    final staleRetry = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Retry report'))
        .onPressed!;
    fixture.first.patchEntered = Completer<void>();
    fixture.first.patchBarrier = Completer<void>();
    final saving = fixture.container
        .read(journeyProvider.notifier)
        .preferences(const AppPreferencesPatch(soundEnabled: false));
    await fixture.first.patchEntered!.future;
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Retry report'))
            .onPressed,
        isNull);
    staleRetry();
    await tester.pump();
    expect(fixture.connections, hasLength(1));
    expect(fixture.first.closeCount, 0);
    fixture.first.patchBarrier!.complete();
    expect(await saving, isTrue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry report'));
    await tester.pumpAndSettle();
    expect(fixture.connections, hasLength(2));
    expect(
        (await fixture.connections.last.loadJourney()).preferences.soundEnabled,
        isFalse);
  });

  testWidgets('stale report retry cannot close an actual pending game answer',
      (tester) async {
    final fixture = await _ReportFixture.create();
    addTearDown(fixture.dispose);
    final driver = fixture.container.read(evidenceGameDriverFactoryProvider)();
    try {
      expect(
          await driver.start(
              learnerId: 'learnerA',
              activity: const LearningActivity(
                  LearningActivityKind.personalizedPractice),
              plannedItemCount: 1),
          isTrue);
      fixture.first.failReport = true;
      await fixture.pump(tester);
      final staleRetry = tester
          .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Retry report'))
          .onPressed!;
      fixture.first.attemptEntered = Completer<void>();
      fixture.first.attemptBarrier = Completer<void>();
      var advanced = 0;
      final saving = driver.answer(
          promptId: 'first',
          target: 'ሀ',
          correct: true,
          onCommitted: () => advanced++);
      await fixture.first.attemptEntered!.future;
      await tester.pump();
      expect(
          tester
              .widget<FilledButton>(
                  find.widgetWithText(FilledButton, 'Retry report'))
              .onPressed,
          isNull);
      staleRetry();
      await tester.pump();
      expect(fixture.connections, hasLength(1));
      expect(fixture.first.closeCount, 0);
      expect(advanced, 0);
      fixture.first.attemptBarrier!.complete();
      expect(await saving, isTrue);
      expect(advanced, 1);
      expect((await fixture.first.loadMastery('learnerA', 'ሀ')).attempts, 1);
      expect((await fixture.first.loadMastery('learnerB', 'ሀ')).attempts, 0);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry report'));
      await tester.pumpAndSettle();
      expect(
          _within(_card(LearningActivityKind.personalizedPractice),
              'Independent correct: 1'),
          findsOneWidget);
    } finally {
      driver.dispose();
    }
  });

  for (final amharic in [false, true]) {
    testWidgets('report supports narrow large-text layout and locale $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fixture = await _ReportFixture.create(amharic: amharic);
      addTearDown(fixture.dispose);
      await _observed(fixture.first, LearningActivityKind.wordBuilder,
          hint: true);
      await fixture.pump(tester, textScale: 2, reducedMotion: true);
      expect(
          find.text(amharic ? 'የመማር ሪፖርት' : 'Learning report'), findsOneWidget);
      expect(find.text(amharic ? 'የተመዘገቡ ልምምዶች' : 'Recorded activities'),
          findsOneWidget);
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('report-matching-totals')), 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
