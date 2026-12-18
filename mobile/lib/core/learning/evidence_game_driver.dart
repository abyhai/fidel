import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show WidgetsBinding, WidgetsBindingObserver, AppLifecycleState;

import '../curriculum/curriculum_reference.dart';
import '../curriculum/versioned_fidel_catalog.dart';
import 'durable_evidence.dart';
import 'evidence_commit_contract.dart';
import 'learning_evidence.dart';
import 'learning_evidence_repository.dart';

/// Owns one visible round's pending transport work. Game engines change only
/// inside the acknowledged action callback, never from an optimistic tap.
class EvidenceGameDriver extends ChangeNotifier with WidgetsBindingObserver {
  EvidenceGameDriver({
    required this.load,
    required this.canMutate,
    required this.reopen,
    required this.clock,
    required this.beginWrite,
    required this.onPracticeCommit,
    this.onEvidenceCommit,
    this.availability,
    this.binding,
  }) {
    availability?.addListener(_storageChanged);
    binding?.addObserver(this);
  }

  final Future<LearningEvidenceRepository> Function() load;
  final bool Function() canMutate;
  final bool Function() reopen;
  final DateTime Function() clock;
  final VoidCallback Function() beginWrite;
  final VoidCallback onPracticeCommit;
  final VoidCallback? onEvidenceCommit;
  final ValueListenable<bool>? availability;
  final WidgetsBinding? binding;

  DurableEvidenceSession? _session;
  DurableEvidenceSession? get session {
    checkExpiry(notify: false);
    return _session;
  }

  Object? error;
  bool busy = false;
  bool requiresNewRound = false;
  bool _reopen = false;
  bool _disposed = false;
  bool _resumeRequested = false;
  bool _needsPrune = false;
  bool _detailsInvalidated = false;
  Timer? _expiryTimer;
  DateTime? _startDeadline;
  final Set<String> _observedPracticeAttempts = {};
  _PendingAction? _pending;
  bool get hasPending => _pending != null;
  String? get learnerId => session?.session.learnerId;
  bool get complete =>
      session?.session.status == LearningSessionStatus.completed;

  /// A local clock cannot prove real-world elapsed time, but an expired cached
  /// envelope must never remain visible while the database prunes its copy.
  bool checkExpiry({bool notify = true}) {
    final expiry = _session?.expiresAt ?? _startDeadline;
    if (expiry == null || clock().isBefore(expiry)) return false;
    _dropDetails(EvidenceExpired(), notify: notify);
    return true;
  }

  void _dropDetails(Object cause, {bool notify = true}) {
    _session = null;
    _startDeadline = null;
    _observedPracticeAttempts.clear();
    _detailsInvalidated = true;
    _pending = null;
    _expiryTimer?.cancel();
    requiresNewRound = true;
    error = cause;
    if (cause is EvidenceExpired && !_disposed) {
      _needsPrune = true;
      scheduleMicrotask(() {
        if (!_disposed) unawaited(reconcile());
      });
    }
    if (notify) {
      _changed();
    } else {
      scheduleMicrotask(_changed);
    }
  }

  void _acceptSession(DurableEvidenceSession next) {
    if (_disposed) throw StateError('The visible round has ended');
    if (_detailsInvalidated ||
        (_startDeadline != null && !clock().isBefore(_startDeadline!)) ||
        !clock().isBefore(next.expiresAt)) {
      _dropDetails(EvidenceExpired(), notify: false);
      throw EvidenceExpired();
    }
    _session = next;
    _startDeadline = null;
    _watchExpiry();
  }

  void _watchExpiry() {
    _expiryTimer?.cancel();
    final expiry = _session?.expiresAt ?? _startDeadline;
    if (expiry == null || _disposed) return;
    final remaining = expiry.difference(clock());
    _expiryTimer = Timer(
        remaining < const Duration(minutes: 1)
            ? remaining
            : const Duration(minutes: 1), () {
      if (!checkExpiry()) _watchExpiry();
    });
  }

  void _storageChanged() {
    if (!_disposed && availability?.value == false && _resumeRequested) {
      _resumeRequested = false;
      unawaited(reconcile());
    }
  }

  /// Reconcile committed storage after resume without issuing a new session.
  Future<void> reconcile() async {
    checkExpiry();
    if ((_session == null && !_needsPrune) || _disposed) return;
    if (busy || !canMutate()) {
      _resumeRequested = true;
      return;
    }
    if (_reopen && !reopen()) {
      _resumeRequested = true;
      return;
    }
    _reopen = false;
    busy = true;
    final release = beginWrite();
    final id = _session?.session.id;
    try {
      final repository = await load();
      if (_needsPrune) {
        await repository.pruneEvidence();
        _needsPrune = false;
      }
      if (id != null) {
        final revision = _session?.session.revision;
        final current = await repository.loadEvidenceSession(id);
        _acceptSession(current);
        if (_pending == null && revision != current.session.revision) {
          error = EvidenceConflict('The round continued in another window');
          requiresNewRound = true;
        }
      }
    } catch (cause) {
      if (cause is EvidenceExpired || cause is EvidenceLearnerMissing) {
        _dropDetails(cause, notify: false);
      } else {
        error = cause;
        _reopen = true;
        if (id != null && !requiresNewRound) {
          _pending ??= _PendingAction((repository) async {
            _acceptSession(await repository.loadEvidenceSession(id));
          }, null);
        }
      }
    } finally {
      busy = false;
      release();
      _changed();
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> _run(_PendingAction action) async {
    checkExpiry();
    if (_disposed || busy || requiresNewRound || !canMutate()) return false;
    if (_pending != null && !identical(_pending, action)) return false;
    if (_reopen && !reopen()) return false;
    _reopen = false;
    _pending = action;
    busy = true;
    error = null;
    final release = beginWrite();
    _changed();
    var saved = false;
    try {
      final repository = await load();
      await action.run(repository);
      if (checkExpiry() || requiresNewRound) throw EvidenceExpired();
      _pending = null;
      saved = true;
    } catch (cause) {
      error = cause;
      requiresNewRound = cause is EvidenceExpired ||
          cause is EvidenceLearnerMissing ||
          cause is EvidenceConflict;
      _reopen = !requiresNewRound;
      if (cause is EvidenceExpired || cause is EvidenceLearnerMissing) {
        _dropDetails(cause, notify: false);
      } else if (requiresNewRound) {
        // Keep the newer committed snapshot for inspection/reconciliation, but
        // never replay an obsolete visual game over it.
        _pending = null;
      }
    } finally {
      busy = false;
      release();
      _changed();
    }
    if (saved && !_disposed) action.onCommitted?.call();
    if (_resumeRequested && !_disposed) {
      _resumeRequested = false;
      unawaited(reconcile());
    }
    return saved;
  }

  Future<bool> retry() {
    final pending = _pending;
    return pending == null ? Future.value(false) : _run(pending);
  }

  Future<bool> start({
    required String learnerId,
    required LearningActivity activity,
    required int plannedItemCount,
    VoidCallback? onCommitted,
  }) {
    if (_disposed ||
        session != null ||
        hasPending ||
        requiresNewRound ||
        !canMutate()) {
      return Future.value(false);
    }
    _startDeadline = clock().add(evidenceDetailRetention);
    _watchExpiry();
    SessionIssueTicket? ticket;
    SessionIssueCommand? issue;
    return _run(_PendingAction((repository) async {
      // Preparation has no client identity before its reply. A lost reply can
      // leave an unused bounded reservation, never an answer or completion.
      ticket ??= await repository.prepareEvidenceSession(learnerId);
      if (_disposed || _detailsInvalidated || checkExpiry()) {
        throw EvidenceExpired();
      }
      issue ??= SessionIssueCommand(
        ticket: ticket!,
        activity: activity,
        curriculumVersion: VersionedFidelCatalog.currentVersion,
        plannedItemCount: plannedItemCount,
      );
      _acceptSession(await repository.issueEvidenceSession(issue!));
    }, onCommitted));
  }

  static CurriculumItemReference _glyph(String glyph) {
    if (glyph.runes.length != 1) {
      throw const FormatException('Expected a single assessed glyph');
    }
    return CurriculumItemReference(
      curriculumVersion: VersionedFidelCatalog.currentVersion,
      kind: CurriculumItemKind.glyph,
      itemId: VersionedFidelCatalog.glyphId(glyph.runes.single),
    );
  }

  Future<EvidenceReduction> _apply(LearningEvidenceRepository repository,
      DurableEvidenceCommand command) async {
    final result = await repository.applyEvidenceCommand(command);
    final current = session;
    if (current != null &&
        result.next.session.revision < current.session.revision) {
      throw EvidenceConflict('A reply cannot rewind the committed round');
    }
    final attempt = result.attempt;
    if (attempt != null || result.completion != null) {
      if (_disposed ||
          _detailsInvalidated ||
          _observedPracticeAttempts.add(attempt?.id ?? result.completion!.id)) {
        onEvidenceCommit?.call();
        if (attempt != null &&
            result.next.session.activity.kind ==
                LearningActivityKind.personalizedPractice) {
          onPracticeCommit();
        }
      }
    }
    _acceptSession(result.next);
    if (result.replayed &&
        result.next.session.revision > command.expectedRevision + 1) {
      throw EvidenceConflict('The committed round continued in another window');
    }
    return result;
  }

  Future<bool> answer({
    required String promptId,
    required String target,
    required bool correct,
    required VoidCallback onCommitted,
  }) {
    if (session?.session.status != LearningSessionStatus.active) {
      return Future.value(false);
    }
    DurableEvidenceCommand? begin, answer, finish;
    EvidenceReduction? assessed;
    return _run(_PendingAction((repository) async {
      if (assessed == null) {
        final current = session ?? (throw StateError('Start a round first'));
        if (current.prompt?.id != promptId) {
          begin ??= DurableEvidenceCommand.beginPrompt(
              sessionId: current.session.id,
              expectedRevision: current.session.revision,
              promptId: promptId,
              item: _glyph(target));
          await _apply(repository, begin!);
        }
        if (session!.prompt?.id != promptId ||
            session!.prompt?.item != _glyph(target)) {
          throw EvidenceConflict(
              'The committed prompt changed in another window');
        }
        answer ??= DurableEvidenceCommand.attempt(
          sessionId: session!.session.id,
          expectedRevision: session!.session.revision,
          correct: correct,
          occurredAt: clock(),
        );
        assessed = await _apply(repository, answer!);
      }
      final current = session!;
      if (finish != null ||
          (correct &&
              current.completedItemCount == current.session.plannedItemCount &&
              !current.session.terminal)) {
        finish ??= DurableEvidenceCommand.finish(
            sessionId: current.session.id,
            expectedRevision: current.session.revision,
            completedAt: clock());
        await _apply(repository, finish!);
      }
      if (session!.session.status == LearningSessionStatus.abandoned) {
        throw EvidenceConflict('This round was ended in another window');
      }
    }, onCommitted));
  }

  Future<bool> hint({
    required String promptId,
    required String target,
    required VoidCallback onCommitted,
  }) {
    if (session?.session.status != LearningSessionStatus.active) {
      return Future.value(false);
    }
    DurableEvidenceCommand? begin, hint;
    return _run(_PendingAction((repository) async {
      final current = session ?? (throw StateError('Start a round first'));
      if (current.prompt?.id != promptId) {
        begin ??= DurableEvidenceCommand.beginPrompt(
            sessionId: current.session.id,
            expectedRevision: current.session.revision,
            promptId: promptId,
            item: _glyph(target));
        await _apply(repository, begin!);
      }
      if (session!.prompt?.id != promptId ||
          session!.prompt?.item != _glyph(target)) {
        throw EvidenceConflict(
            'The committed prompt changed in another window');
      }
      hint ??= DurableEvidenceCommand.hint(
          sessionId: session!.session.id,
          expectedRevision: session!.session.revision);
      await _apply(repository, hint!);
    }, onCommitted));
  }

  /// Explicit user actions only. An observer/disposal never submits these.
  /// A failed acknowledgement stays in the same queue as answers and hints;
  /// retry reuses this exact command even after reconciling committed storage.
  Future<bool> pause({VoidCallback? onCommitted}) =>
      _transition(DurableEvidenceCommandKind.pause, onCommitted);

  Future<bool> interrupt({VoidCallback? onCommitted}) =>
      _transition(DurableEvidenceCommandKind.interrupt, onCommitted);

  Future<bool> resume({VoidCallback? onCommitted}) =>
      _transition(DurableEvidenceCommandKind.resume, onCommitted);

  Future<bool> abandon({VoidCallback? onCommitted}) =>
      _transition(DurableEvidenceCommandKind.abandon, onCommitted);

  Future<bool> _transition(
      DurableEvidenceCommandKind kind, VoidCallback? onCommitted) {
    final current = session?.session;
    if (current == null || current.terminal) return Future.value(false);
    final status = current.status;
    final allowed = switch (kind) {
      DurableEvidenceCommandKind.pause =>
        status == LearningSessionStatus.active,
      DurableEvidenceCommandKind.interrupt =>
        status == LearningSessionStatus.active ||
            status == LearningSessionStatus.paused,
      DurableEvidenceCommandKind.resume =>
        status == LearningSessionStatus.paused ||
            status == LearningSessionStatus.interrupted,
      DurableEvidenceCommandKind.abandon => true,
      _ => false,
    };
    if (!allowed) return Future.value(false);
    final command = switch (kind) {
      DurableEvidenceCommandKind.pause => DurableEvidenceCommand.pause(
          sessionId: current.id, expectedRevision: current.revision),
      DurableEvidenceCommandKind.interrupt => DurableEvidenceCommand.interrupt(
          sessionId: current.id, expectedRevision: current.revision),
      DurableEvidenceCommandKind.resume => DurableEvidenceCommand.resume(
          sessionId: current.id, expectedRevision: current.revision),
      DurableEvidenceCommandKind.abandon => DurableEvidenceCommand.abandon(
          sessionId: current.id, expectedRevision: current.revision),
      _ => throw StateError('Expected an explicit lifecycle action'),
    };
    return _run(_PendingAction((repository) async {
      await _apply(repository, command);
    }, onCommitted));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(reconcile());
  }

  @override
  void dispose() {
    _disposed = true;
    _expiryTimer?.cancel();
    availability?.removeListener(_storageChanged);
    binding?.removeObserver(this);
    _startDeadline = null;
    _observedPracticeAttempts.clear();
    _pending = null;
    _session = null;
    super.dispose();
  }
}

final class _PendingAction {
  const _PendingAction(this.run, this.onCommitted);
  final Future<void> Function(LearningEvidenceRepository repository) run;
  final VoidCallback? onCommitted;
}
