import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/games/framework/game_round.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import 'game_lifecycle_controls.dart';
import 'learner_switch_coordinator.dart';

export 'learner_switch_coordinator.dart';

final learnerSwitchStateProvider =
    StateProvider<LearnerSwitchState>((ref) => const LearnerSwitchState());

final familySwitchRequesterRegistryProvider =
    ChangeNotifierProvider<FamilySwitchRequesterRegistry>((ref) =>
        FamilySwitchRequesterRegistry(
            snapshot: () => ref.read(journeyProvider).snapshot,
            binding: WidgetsBinding.instance));

final learnerSwitchCoordinatorProvider =
    Provider<LearnerSwitchCoordinator>((ref) {
  final requesters = ref.read(familySwitchRequesterRegistryProvider);
  var disposed = false;
  final coordinator = LearnerSwitchCoordinator(
    isForegroundFamilyRequester: requesters.isCurrent,
    activeLearnerId: () => ref.read(activeChildProvider),
    learnerExists: (id) =>
        ref
            .read(journeyProvider)
            .snapshot
            ?.profiles
            .any((profile) => profile.id == id) ??
        false,
    storageBusy: () => ref.read(learningStorageBusyProvider),
    selectLearner: (id) => ref.read(journeyProvider.notifier).selectLearner(id),
    onChanged: (state) {
      if (!disposed) {
        ref.read(learnerSwitchStateProvider.notifier).state = state;
      }
    },
  );
  final detach = requesters.attachRevocationListener((token) {
    if (disposed) return;
    final request = coordinator.state.request;
    if (request != null && coordinator.isRequestFor(request, token)) {
      coordinator.cancel(request);
    }
  });
  ref.listen(journeyProvider.select((state) => state.snapshot), (_, next) {
    if (disposed) return;
    coordinator.reconcileLearners();
    requesters.reconcileExposure();
  });
  ref.onDispose(() {
    disposed = true;
    detach();
    final request = coordinator.state.request;
    if (request != null) coordinator.cancel(request);
  });
  return coordinator;
});

enum FamilySwitchRequesterRole { family, chooser }

/// Owned only by ProfileScreen/LearnerChooser composition. Tokens identify one
/// exposure, never a learner, and cannot become valid again after coverage.
final class FamilySwitchRequesterLease {
  FamilySwitchRequesterLease._(
      this._registry, this._context, this._route, this.role);
  final FamilySwitchRequesterRegistry _registry;
  final BuildContext _context;
  final Route<dynamic>? _route;
  final FamilySwitchRequesterRole role;
  Object? _token;
  bool _closed = false;
  Object? get token {
    final token = _token;
    return token != null && _registry.isCurrent(token) ? token : null;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _registry._revoke(this);
    _registry._leases.remove(this);
    _registry._scheduleRefresh();
  }
}

/// A callback/exposure fence, not authentication. Revocation is synchronous;
/// cancellation and notifications run outside build. Re-exposure mints a new
/// opaque token, so old Confirm/Retry callbacks never revive.
class FamilySwitchRequesterRegistry extends ChangeNotifier
    with WidgetsBindingObserver {
  FamilySwitchRequesterRegistry(
      {required this.snapshot, required this.binding}) {
    navigatorObserver = _FamilySwitchNavigationObserver(this);
    final initial = binding.lifecycleState;
    _active = initial == null || initial == AppLifecycleState.resumed;
    binding.addObserver(this);
  }
  final JourneySnapshot? Function() snapshot;
  final WidgetsBinding binding;
  late final NavigatorObserver navigatorObserver;
  final Set<FamilySwitchRequesterLease> _leases = Set.identity();
  void Function(Object)? _onRevoked;
  bool _active = true,
      _disposed = false,
      _scheduled = false,
      _needsNotify = false;

  FamilySwitchRequesterLease register(
      BuildContext context, FamilySwitchRequesterRole role) {
    final lease = FamilySwitchRequesterLease._(
        this, context, ModalRoute.of(context), role);
    _leases.add(lease);
    _scheduleRefresh();
    return lease;
  }

  void Function() attachRevocationListener(void Function(Object) listener) {
    if (_onRevoked != null) {
      throw StateError('Switch composition is already attached');
    }
    _onRevoked = listener;
    return () {
      if (identical(_onRevoked, listener)) _onRevoked = null;
    };
  }

  bool _canExpose(FamilySwitchRequesterLease lease) {
    if (_disposed ||
        !_active ||
        lease._closed ||
        !lease._context.mounted ||
        lease._route?.isCurrent != true) {
      return false;
    }
    if (lease.role == FamilySwitchRequesterRole.family) return true;
    final journey = snapshot();
    return journey != null &&
        journey.preferences.setupComplete &&
        journey.activeProfile == null &&
        journey.profiles.isNotEmpty;
  }

  bool isCurrent(Object token) =>
      !_disposed &&
      _leases
          .any((lease) => identical(lease._token, token) && _canExpose(lease));

  void _revoke(FamilySwitchRequesterLease lease) {
    final token = lease._token;
    if (token == null) return;
    lease._token = null;
    _needsNotify = true;
    final listener = _onRevoked;
    scheduleMicrotask(() {
      if (!_disposed && listener != null && identical(_onRevoked, listener)) {
        listener(token);
      }
    });
  }

  void exposureChanged() {
    if (_disposed) return;
    for (final lease in _leases) {
      _revoke(lease);
    }
    _scheduleRefresh();
  }

  void reconcileExposure() {
    if (_disposed) return;
    for (final lease in _leases) {
      if (!_canExpose(lease)) _revoke(lease);
    }
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    if (_disposed || _scheduled) return;
    _scheduled = true;
    binding.addPostFrameCallback((_) {
      _scheduled = false;
      if (_disposed) return;
      var changed = _needsNotify;
      _needsNotify = false;
      for (final lease in _leases) {
        if (_canExpose(lease)) {
          if (lease._token == null) {
            lease._token = Object();
            changed = true;
          }
        } else {
          if (lease._token != null) {
            _revoke(lease);
            changed = true;
          }
        }
      }
      if (changed) notifyListeners();
    });
    binding.scheduleFrame();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    exposureChanged();
  }

  @override
  void dispose() {
    _disposed = true;
    binding.removeObserver(this);
    _onRevoked = null;
    for (final lease in _leases) {
      lease._token = null;
      lease._closed = true;
    }
    _leases.clear();
    super.dispose();
  }
}

class _FamilySwitchNavigationObserver extends NavigatorObserver {
  _FamilySwitchNavigationObserver(this.registry);
  final FamilySwitchRequesterRegistry registry;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      registry.exposureChanged();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      registry.exposureChanged();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      registry.exposureChanged();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      registry.exposureChanged();
}

/// One stable registration per mounted game State. Replacing its lazy driver
/// updates these getters; it never re-registers or owns another transport queue.
final class GameLearnerSwitchParticipant implements LearnerSwitchParticipant {
  GameLearnerSwitchParticipant(
      {required this.ownerIdentity,
      required this.driver,
      required this.round,
      required this.launchLearnerId,
      required this.busy,
      required this.bridge,
      required this.reset});
  @override
  final Object ownerIdentity;
  final EvidenceGameDriver Function() driver;
  final GameRound? Function() round;
  final String? Function() launchLearnerId;
  final bool Function() busy;
  final GameLifecycleBridge bridge;
  final bool Function(Object expectedDriver) reset;
  @override
  Object get driverIdentity => driver();
  @override
  String? get presentationLearnerId {
    final current = driver();
    final bound = current.learnerId;
    if (bound != null) return bound;
    return current.requiresNewRound ? null : launchLearnerId();
  }

  @override
  LearnerSwitchParticipantState get switchState {
    final current = driver();
    current.checkExpiry(notify: false);
    if (busy() || current.busy) return LearnerSwitchParticipantState.busy;
    if (current.hasPending) return LearnerSwitchParticipantState.pending;
    if (current.requiresNewRound ||
        current.session?.session.terminal == true ||
        round()?.invalidated == true) {
      return LearnerSwitchParticipantState.safe;
    }
    if (current.session != null || round() != null) {
      return LearnerSwitchParticipantState.live;
    }
    return LearnerSwitchParticipantState.idle;
  }

  @override
  Future<bool> retryForSwitch(LearnerSwitchCapability capability) =>
      bridge.retryForLearnerSwitch(capability);
  @override
  Future<bool> retireForSwitch(LearnerSwitchCapability capability) =>
      bridge.retireForLearnerSwitch(capability);
  @override
  bool resetAfterSwitch(Object expectedDriver) {
    if (!identical(expectedDriver, driver()) ||
        switchState == LearnerSwitchParticipantState.busy ||
        switchState == LearnerSwitchParticipantState.pending ||
        switchState == LearnerSwitchParticipantState.live) {
      return false;
    }
    return reset(expectedDriver);
  }
}
