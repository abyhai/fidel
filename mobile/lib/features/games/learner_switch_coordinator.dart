import '../../core/journey/journey_preferences.dart';

enum LearnerSwitchPhase {
  idle,
  blocked,
  waitingForSave,
  needsConfirmation,
  retiring,
  selecting,
  completed,
  cancelled,
  failed,
}

enum LearnerSwitchParticipantState { idle, busy, pending, live, safe }

enum LearnerSwitchAction { retry, retire }

/// One explicit Family/chooser request, never a command or persisted record.
final class LearnerSwitchRequest {
  LearnerSwitchRequest._(this.targetId, this._requester);
  final String targetId;
  final Object _requester;
}

final class LearnerSwitchState {
  const LearnerSwitchState({
    this.phase = LearnerSwitchPhase.idle,
    this.request,
    this.cause,
    this.selectionCommitted = false,
  });
  final LearnerSwitchPhase phase;
  final LearnerSwitchRequest? request;
  final Object? cause;
  final bool selectionCommitted;
}

/// A one-use callback/concurrency fence, not authentication. Only the
/// coordinator can issue it to its registered participant during an explicit
/// foreground Family request. It cannot be manufactured from an active flag.
final class LearnerSwitchCapability {
  LearnerSwitchCapability._(
      this._valid, this._owner, this._driver, this._action);
  final bool Function() _valid;
  final Object _owner, _driver;
  final LearnerSwitchAction _action;
  bool _claimed = false;

  bool claim({
    required Object owner,
    required Object driver,
    required LearnerSwitchAction action,
  }) {
    if (_claimed ||
        !identical(owner, _owner) ||
        !identical(driver, _driver) ||
        action != _action ||
        !_valid()) {
      return false;
    }
    _claimed = true;
    return true;
  }
}

/// A mounted owner's minimal port. The driver remains the sole command queue;
/// implementations must not copy pending commands, sessions or outcome history.
abstract interface class LearnerSwitchParticipant {
  Object get ownerIdentity;
  Object get driverIdentity;

  /// The original driver learner, or launch ID captured before Start awaits.
  /// Unknown non-idle bindings must never imply a same-learner no-op.
  String? get presentationLearnerId;
  LearnerSwitchParticipantState get switchState;
  Future<bool> retryForSwitch(LearnerSwitchCapability capability);
  Future<bool> retireForSwitch(LearnerSwitchCapability capability);

  /// Clear all old presentation, including terminal/idle views, only if the
  /// captured driver is still current and has no unresolved transport work.
  /// This must not start a game, navigate or write evidence.
  bool resetAfterSwitch(Object expectedDriver);
}

/// Application composition supplies the foreground predicate from registered
/// ProfileScreen/LearnerChooser owner tokens and their live mounted/current
/// routes. Renderers receive no predicate/issuer API. All explicit selection
/// entry points must use this coordinator before changing AppShell keys.
///
/// This retains a destination intent and owner identities only. It performs no
/// automatic lifecycle writes on tab changes, hydration, deletion or expiry.
final class LearnerSwitchCoordinator {
  LearnerSwitchCoordinator({
    required bool Function(Object requester) isForegroundFamilyRequester,
    required this.activeLearnerId,
    required this.learnerExists,
    required this.storageBusy,
    required this.selectLearner,
    this.onChanged,
  }) : _isForegroundFamilyRequester = isForegroundFamilyRequester;

  final bool Function(Object) _isForegroundFamilyRequester;
  final String? Function() activeLearnerId;
  final bool Function(String) learnerExists;
  final bool Function() storageBusy;
  final Future<bool> Function(String) selectLearner;
  final void Function(LearnerSwitchState)? onChanged;
  final Map<Object, LearnerSwitchParticipant> _participants = Map.identity();
  LearnerSwitchState _state = const LearnerSwitchState();
  LearnerSwitchState get state => _state;
  LearnerSwitchRequest? _request;
  bool _running = false, _confirmed = false, _selectionCommitted = false;
  List<_CleanupBinding>? _cleanup;
  Object _registrationGeneration = Object();
  Object? _operationGeneration, _cleanupRegistrationGeneration;
  Object? _completionGeneration;

  /// Composition calls this from its profile hydration/deletion listener, never
  /// from build/state reads. It only cancels an obsolete destination intent.
  void reconcileLearners() {
    final request = _request;
    if (request != null && !learnerExists(request.targetId)) cancel(request);
  }

  /// Read-only panel ownership. This neither grants a capability nor replaces
  /// the live foreground checks performed by every operation.
  bool isRequestFor(LearnerSwitchRequest request, Object requester) =>
      identical(_request, request) && identical(request._requester, requester);

  /// Register once per mounted owner; unregister on disposal. A driver's getter
  /// may change when that owner explicitly resets, so each operation binds it.
  void Function() register(LearnerSwitchParticipant participant) {
    final owner = participant.ownerIdentity;
    if (_participants.containsKey(owner)) {
      throw ArgumentError('Duplicate learner-switch owner');
    }
    _participants[owner] = participant;
    _registrationGeneration = Object();
    var removed = false;
    return () {
      if (removed) return;
      removed = true;
      if (identical(_participants[owner], participant)) {
        _participants.remove(owner);
        _registrationGeneration = Object();
      }
    };
  }

  Future<bool> request(String targetId, {required Object requester}) async {
    if (_running ||
        (_request != null &&
            _state.phase != LearnerSwitchPhase.completed &&
            _state.phase != LearnerSwitchPhase.cancelled)) {
      return false;
    }
    if (!_isForegroundFamilyRequester(requester) ||
        !isValidJourneyProfileId(targetId) ||
        !learnerExists(targetId)) {
      return false;
    }
    final token = LearnerSwitchRequest._(targetId, requester);
    _request = token;
    _confirmed = false;
    _selectionCommitted = false;
    _completionGeneration = null;
    _cleanup = null;
    _cleanupRegistrationGeneration = null;
    _publish(LearnerSwitchPhase.idle);
    if (!_current(token)) return false;
    final samePresentation = _participants.values.every((participant) =>
        participant.switchState == LearnerSwitchParticipantState.idle ||
        participant.presentationLearnerId == targetId);
    if (activeLearnerId() == targetId && samePresentation) {
      _running = true;
      try {
        return _complete(token);
      } finally {
        _running = false;
      }
    }
    return _run(token, retryPending: false);
  }

  Future<bool> confirm(LearnerSwitchRequest request) {
    if (_state.phase != LearnerSwitchPhase.needsConfirmation ||
        !_valid(request)) {
      return Future.value(false);
    }
    _confirmed = true;
    return _run(request, retryPending: false);
  }

  Future<bool> retry(LearnerSwitchRequest request) =>
      _run(request, retryPending: true);

  void cancel(LearnerSwitchRequest request) {
    if (!identical(_request, request)) return;
    _request = null;
    _confirmed = false;
    _cleanup = null;
    _cleanupRegistrationGeneration = null;
    _completionGeneration = null;
    _publish(LearnerSwitchPhase.cancelled);
  }

  bool _valid(LearnerSwitchRequest request) =>
      identical(_request, request) &&
      _state.phase != LearnerSwitchPhase.completed &&
      _state.phase != LearnerSwitchPhase.cancelled &&
      _isForegroundFamilyRequester(request._requester);

  bool _current(LearnerSwitchRequest request) {
    if (_valid(request)) return true;
    if (identical(_request, request)) cancel(request);
    return false;
  }

  List<_CleanupBinding> _bindings() {
    final drivers = Set<Object>.identity();
    final result = <_CleanupBinding>[];
    for (final participant in _participants.values) {
      final driver = participant.driverIdentity;
      if (!drivers.add(driver)) {
        throw StateError('A driver cannot belong to two switch owners');
      }
      result.add(_CleanupBinding(participant, driver));
    }
    return result;
  }

  bool _same(_CleanupBinding binding) =>
      identical(_participants[binding.participant.ownerIdentity],
          binding.participant) &&
      identical(binding.participant.driverIdentity, binding.driver);

  LearnerSwitchCapability _capability(LearnerSwitchRequest request,
      _CleanupBinding binding, LearnerSwitchAction action) {
    final operation = _operationGeneration;
    return LearnerSwitchCapability._(
        () =>
            operation != null &&
            _running &&
            identical(operation, _operationGeneration) &&
            _valid(request) &&
            _same(binding) &&
            !storageBusy(),
        binding.participant.ownerIdentity,
        binding.driver,
        action);
  }

  Future<bool> _run(LearnerSwitchRequest request,
      {required bool retryPending}) async {
    if (_running || !_current(request)) return false;
    _running = true;
    _operationGeneration = Object();
    try {
      if (_selectionCommitted) return _finishCleanup(request, _cleanup ?? []);
      if (!learnerExists(request.targetId)) {
        cancel(request);
        return false;
      }
      if (storageBusy()) {
        _publish(LearnerSwitchPhase.blocked);
        return false;
      }
      var bindings = _bindings();
      if (bindings.any((binding) =>
          binding.participant.switchState ==
          LearnerSwitchParticipantState.busy)) {
        _publish(LearnerSwitchPhase.blocked);
        return false;
      }
      final pending = bindings
          .where((binding) =>
              binding.participant.switchState ==
              LearnerSwitchParticipantState.pending)
          .firstOrNull;
      if (pending != null) {
        if (!retryPending) {
          _publish(LearnerSwitchPhase.waitingForSave);
          return false;
        }
        _publish(LearnerSwitchPhase.waitingForSave);
        final saved = await pending.participant.retryForSwitch(
            _capability(request, pending, LearnerSwitchAction.retry));
        if (!_current(request)) return false;
        if (!_same(pending)) throw StateError('The pending owner changed');
        if (!saved &&
            pending.participant.switchState !=
                LearnerSwitchParticipantState.safe &&
            pending.participant.switchState !=
                LearnerSwitchParticipantState.idle) {
          _publish(LearnerSwitchPhase.waitingForSave);
          return false;
        }
        bindings = _bindings();
      }
      while (true) {
        if (!_current(request)) return false;
        if (storageBusy() ||
            bindings.any((binding) =>
                binding.participant.switchState ==
                LearnerSwitchParticipantState.busy)) {
          _publish(LearnerSwitchPhase.blocked);
          return false;
        }
        if (bindings.any((binding) =>
            binding.participant.switchState ==
            LearnerSwitchParticipantState.pending)) {
          _publish(LearnerSwitchPhase.waitingForSave);
          return false;
        }
        final live = bindings
            .where((binding) =>
                binding.participant.switchState ==
                LearnerSwitchParticipantState.live)
            .firstOrNull;
        if (live == null) break;
        if (!_confirmed) {
          _publish(LearnerSwitchPhase.needsConfirmation);
          return false;
        }
        _publish(LearnerSwitchPhase.retiring);
        final retired = await live.participant.retireForSwitch(
            _capability(request, live, LearnerSwitchAction.retire));
        if (!_current(request)) return false;
        if (!_same(live)) throw StateError('The retiring owner changed');
        if (!retired &&
            live.participant.switchState !=
                LearnerSwitchParticipantState.safe &&
            live.participant.switchState !=
                LearnerSwitchParticipantState.idle) {
          _publish(live.participant.switchState ==
                  LearnerSwitchParticipantState.pending
              ? LearnerSwitchPhase.waitingForSave
              : LearnerSwitchPhase.failed);
          return false;
        }
        if (live.participant.switchState ==
            LearnerSwitchParticipantState.live) {
          throw StateError('The round was not safely retired');
        }
        bindings = _bindings();
      }
      if (!_current(request) || !learnerExists(request.targetId)) {
        if (identical(_request, request)) cancel(request);
        return false;
      }
      _cleanup = bindings;
      final registration = _registrationGeneration;
      _cleanupRegistrationGeneration = registration;
      _publish(LearnerSwitchPhase.selecting);
      if (!_current(request) || !learnerExists(request.targetId)) {
        if (identical(_request, request)) cancel(request);
        return false;
      }
      if (!identical(registration, _registrationGeneration) ||
          storageBusy() ||
          bindings.any((binding) =>
              !_same(binding) ||
              binding.participant.switchState ==
                  LearnerSwitchParticipantState.busy ||
              binding.participant.switchState ==
                  LearnerSwitchParticipantState.pending ||
              binding.participant.switchState ==
                  LearnerSwitchParticipantState.live)) {
        throw StateError('The owner changed before learner selection');
      }
      final saved = await selectLearner(request.targetId);
      if (!saved) {
        if (_current(request)) _publish(LearnerSwitchPhase.failed);
        return false;
      }
      if (activeLearnerId() != request.targetId) {
        throw StateError('The selected learner was not confirmed');
      }
      // A confirmed preference write, like a command ACK, cannot be undone by
      // later route coverage/cancellation. Clear only its original safe views.
      _selectionCommitted = true;
      return _finishCleanup(request, bindings,
          registrationGeneration: registration);
    } catch (cause) {
      if (identical(_request, request)) {
        _publish(LearnerSwitchPhase.failed, cause: cause);
      }
      return false;
    } finally {
      _operationGeneration = null;
      _running = false;
    }
  }

  bool _finishCleanup(
      LearnerSwitchRequest request, List<_CleanupBinding> bindings,
      {Object? registrationGeneration}) {
    final registration =
        registrationGeneration ?? _cleanupRegistrationGeneration;
    if (registration == null ||
        !identical(registration, _registrationGeneration)) {
      _publish(LearnerSwitchPhase.failed,
          cause: StateError(
              'The registered owners changed during learner selection'));
      return false;
    }
    for (final binding in bindings) {
      if (binding.cleared) continue;
      if (!identical(_participants[binding.participant.ownerIdentity],
          binding.participant)) {
        binding.cleared =
            true; // Disposed owners have already cleared their view.
        continue;
      }
      final status = binding.participant.switchState;
      if (!_same(binding) ||
          status == LearnerSwitchParticipantState.busy ||
          status == LearnerSwitchParticipantState.pending ||
          status == LearnerSwitchParticipantState.live ||
          !binding.participant.resetAfterSwitch(binding.driver)) {
        _publish(LearnerSwitchPhase.failed,
            cause: StateError('A newer owner view could not be cleared'));
        return false;
      }
      binding.cleared = true;
      if (!identical(registration, _registrationGeneration)) {
        _publish(LearnerSwitchPhase.failed,
            cause: StateError('The registered owners changed during cleanup'));
        return false;
      }
    }
    final completed = _complete(request);
    if (!identical(registration, _registrationGeneration)) {
      if (_state.phase == LearnerSwitchPhase.completed) {
        _publish(LearnerSwitchPhase.failed,
            cause: StateError('The registered owners changed at completion'));
      }
      return false;
    }
    return completed;
  }

  bool _complete(LearnerSwitchRequest request) {
    _cleanup = null;
    _cleanupRegistrationGeneration = null;
    if (!identical(_request, request)) {
      _publish(LearnerSwitchPhase.cancelled);
      return false;
    }
    _request = null;
    final completed = Object();
    _completionGeneration = completed;
    _publish(LearnerSwitchPhase.completed);
    return _request == null &&
        identical(_completionGeneration, completed) &&
        _state.phase == LearnerSwitchPhase.completed;
  }

  void _publish(LearnerSwitchPhase phase, {Object? cause}) {
    _state = LearnerSwitchState(
        phase: phase,
        request: _request,
        cause: cause,
        selectionCommitted: _selectionCommitted);
    onChanged?.call(_state);
  }
}

final class _CleanupBinding {
  _CleanupBinding(this.participant, this.driver);
  final LearnerSwitchParticipant participant;
  final Object driver;
  bool cleared = false;
}
