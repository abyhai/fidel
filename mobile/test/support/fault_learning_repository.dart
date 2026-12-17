import 'dart:async';

import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence_repository.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/progress/learning_report.dart';
import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';

/// Fault injection decorates the real production adapter. It never invents
/// successful outcomes or supplies a memory fallback. Seed legacy aggregates
/// explicitly through [delegate], outside the game-owned write path.
class FaultLearningRepository
    implements LearningRepository, LearningEvidenceRepository {
  FaultLearningRepository(this.delegate);

  final SqliteProfileRepository delegate;
  bool unavailable = false;
  bool failAttempt = false;
  bool failFinish = false;
  bool loseAttemptReply = false;
  bool loseFinishReply = false;
  bool failPatch = false;
  bool failReport = false;
  bool failSelect = false;
  bool failCompanion = false;
  Completer<void>? commandBarrier;
  Completer<void>? commandEntered;
  DurableEvidenceCommandKind? barrierKind = DurableEvidenceCommandKind.attempt;
  Completer<void>? patchBarrier;
  Completer<void>? patchEntered;
  bool closed = false;
  bool closedWhileEvidenceInFlight = false;
  bool closedWhilePreferenceInFlight = false;
  int closeCount = 0;
  int loadCount = 0;
  int legacyWriteCount = 0;
  int inFlightEvidence = 0;
  int inFlightPreferences = 0;
  final commands = <DurableEvidenceCommand>[];
  final attemptedProfiles = <String>[];
  final results = <EvidenceReduction>[];

  List<DurableEvidenceCommand> get attemptedCommands => commands
      .where((command) => command.kind == DurableEvidenceCommandKind.attempt)
      .toList(growable: false);

  void _requireAvailable() {
    if (unavailable || closed) throw StateError('Connection was closed');
  }

  @override
  Future<List<ChildProfile>> load() async {
    _requireAvailable();
    loadCount++;
    return delegate.load();
  }

  @override
  Future<JourneySnapshot> loadJourney() async {
    _requireAvailable();
    loadCount++;
    return delegate.loadJourney();
  }

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    _requireAvailable();
    return delegate.replaceAll(profiles);
  }

  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) async {
    _requireAvailable();
    return delegate.completeSetup(setup);
  }

  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) async {
    _requireAvailable();
    inFlightPreferences++;
    try {
      if (patchEntered?.isCompleted == false) patchEntered!.complete();
      if (patchBarrier != null) await patchBarrier!.future;
      _requireAvailable();
      if (failPatch) throw StateError('Synthetic preference write failure');
      return await delegate.patchAppPreferences(patch);
    } finally {
      inFlightPreferences--;
    }
  }

  @override
  Future<AppPreferences> selectActiveProfile(String? profileId) async {
    _requireAvailable();
    if (failSelect) throw StateError('Synthetic learner selection failure');
    return delegate.selectActiveProfile(profileId);
  }

  @override
  Future<LearnerPreferences> setCompanion(
      String profileId, JourneyCompanion companion) async {
    _requireAvailable();
    if (failCompanion) throw StateError('Synthetic companion failure');
    return delegate.setCompanion(profileId, companion);
  }

  @override
  Future<Mastery> loadMastery(String profileId, String glyph) async {
    _requireAvailable();
    return delegate.loadMastery(profileId, glyph);
  }

  @override
  Future<Mastery> recordAttempt(String profileId, String glyph,
      {required bool correctAnswer,
      required bool assisted,
      required DateTime now}) async {
    legacyWriteCount++;
    throw StateError('A game bypassed durable assessed commands');
  }

  @override
  Future<List<String>> dueGlyphs(String profileId, DateTime now) async {
    _requireAvailable();
    return delegate.dueGlyphs(profileId, now);
  }

  @override
  Future<LearningReport> learningReport(String profileId, DateTime now) async {
    _requireAvailable();
    if (failReport) throw StateError('Synthetic report read failure');
    return delegate.learningReport(profileId, now);
  }

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId) async {
    _requireAvailable();
    return delegate.prepareEvidenceSession(learnerId);
  }

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
      SessionIssueCommand command) async {
    _requireAvailable();
    return delegate.issueEvidenceSession(command);
  }

  @override
  Future<DurableEvidenceSession> loadEvidenceSession(String sessionId) async {
    _requireAvailable();
    return delegate.loadEvidenceSession(sessionId);
  }

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
      DurableEvidenceCommand command) async {
    _requireAvailable();
    inFlightEvidence++;
    commands.add(command);
    try {
      if (command.kind == DurableEvidenceCommandKind.attempt) {
        attemptedProfiles.add(
            (await delegate.loadEvidenceSession(command.sessionId))
                .session
                .learnerId);
      }
      if (barrierKind == null || barrierKind == command.kind) {
        if (commandEntered?.isCompleted == false) commandEntered!.complete();
        if (commandBarrier != null) await commandBarrier!.future;
      }
      _requireAvailable();
      if ((command.kind == DurableEvidenceCommandKind.attempt && failAttempt) ||
          (command.kind == DurableEvidenceCommandKind.finish && failFinish)) {
        throw StateError('Synthetic assessed-command failure before commit');
      }
      final result = await delegate.applyEvidenceCommand(command);
      results.add(result);
      if ((command.kind == DurableEvidenceCommandKind.attempt &&
              loseAttemptReply) ||
          (command.kind == DurableEvidenceCommandKind.finish &&
              loseFinishReply)) {
        throw StateError('Synthetic lost acknowledgement after commit');
      }
      return result;
    } finally {
      inFlightEvidence--;
    }
  }

  @override
  Future<LearnerEvidenceSummary> evidenceSummary(String learnerId) async {
    _requireAvailable();
    if (failReport) throw StateError('Synthetic report read failure');
    return delegate.evidenceSummary(learnerId);
  }

  @override
  Future<int> pruneEvidence() async {
    _requireAvailable();
    return delegate.pruneEvidence();
  }

  @override
  void close() {
    if (closed) return;
    closedWhileEvidenceInFlight = inFlightEvidence != 0;
    closedWhilePreferenceInFlight = inFlightPreferences != 0;
    closeCount++;
    closed = true;
    delegate.close();
  }
}
