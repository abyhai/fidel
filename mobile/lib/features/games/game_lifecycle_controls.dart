import 'package:flutter/material.dart';

import '../../core/audio/audio_preference_scope.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/games/framework/game_round.dart';
import '../../core/learning/durable_evidence.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/learning_evidence.dart';
import 'game_evidence_status.dart';
import 'learner_switch_coordinator.dart';

/// Visibility fences user actions, never storage acknowledgement of a round
/// that temporarily sits under another route or a retained tab.
bool gameViewIsActive(BuildContext context) =>
    context.mounted &&
    (context.getInheritedWidgetOfExactType<AudioVisibilityScope>()?.visible ??
        true) &&
    ModalRoute.of(context)?.isCurrent != false;

/// A presentation callback fence. It does not issue or persist commands.
final class GameViewStamp {
  GameViewStamp._(this.driver, this.round, this.driverRevision,
      this.roundRevision, this.generation);
  final EvidenceGameDriver driver;
  final GameRound? round;
  final int? driverRevision, roundRevision;
  final Object generation;
}

/// Keeps one presentation intent while the existing driver owns exact retry.
/// It never copies evidence, opens storage or supplies a transport queue.
final class GameLifecycleBridge {
  GameLifecycleBridge({
    required this.driver,
    required this.round,
    required this.storageBusy,
    required this.mounted,
    required this.active,
    required this.refresh,
    required this.reject,
    this.switchOwnerIdentity,
  });
  final EvidenceGameDriver Function() driver;
  final GameRound? Function() round;
  final bool Function() storageBusy, mounted, active;
  final VoidCallback refresh;
  final void Function(GameRound) reject;
  final Object? switchOwnerIdentity;
  Object _generation = Object();
  Object? _confirmation;
  _LifecycleIntent? _intent;

  GameViewStamp stamp() => GameViewStamp._(
      driver(),
      round(),
      driver().session?.session.revision,
      round()?.session?.revision,
      _generation);

  bool _sameView(GameViewStamp stamp) =>
      mounted() &&
      identical(stamp.generation, _generation) &&
      identical(stamp.driver, driver()) &&
      identical(stamp.round, round()) &&
      stamp.roundRevision == round()?.session?.revision;

  bool accepts(GameViewStamp stamp) =>
      active() &&
      _sameView(stamp) &&
      stamp.driverRevision == driver().session?.session.revision;

  bool get blocked =>
      !active() ||
      storageBusy() ||
      driver().busy ||
      driver().hasPending ||
      _intent != null ||
      _confirmation != null;

  bool get suspended {
    final status = round()?.session?.status;
    return status == LearningSessionStatus.paused ||
        status == LearningSessionStatus.interrupted;
  }

  bool get showPausePanel => suspended || _intent != null;
  bool get hasView => round() != null || driver().busy || driver().hasPending;
  bool get safeToPop =>
      !blocked &&
      (round() == null ||
          round()!.invalidated ||
          round()!.finished ||
          driver().requiresNewRound);

  /// Call with every view retirement, learner deletion, expiry and disposal.
  void clear() {
    _generation = Object();
    _confirmation = null;
    _intent = null;
  }

  Future<bool> pause(GameViewStamp stamp) =>
      _transition(stamp, DurableEvidenceCommandKind.pause);
  Future<bool> resume(GameViewStamp stamp) =>
      _transition(stamp, DurableEvidenceCommandKind.resume);

  Future<bool> retry(GameViewStamp stamp) {
    if (!accepts(stamp) ||
        storageBusy() ||
        driver().busy ||
        !driver().hasPending ||
        driver().requiresNewRound) {
      return Future.value(false);
    }
    return driver().retry();
  }

  /// Only a registered explicit foreground Family request can resolve a hidden
  /// owner's exact pending save. Normal Retry still requires the active route.
  Future<bool> retryForLearnerSwitch(LearnerSwitchCapability capability) {
    final owner = switchOwnerIdentity;
    final writing = driver();
    if (owner == null ||
        !mounted() ||
        storageBusy() ||
        writing.busy ||
        !writing.hasPending ||
        writing.requiresNewRound ||
        !capability.claim(
            owner: owner, driver: writing, action: LearnerSwitchAction.retry)) {
      return Future.value(false);
    }
    return writing.retry();
  }

  /// The same driver and round acknowledgement guard remain authoritative.
  /// This never clears/replaces the owner; successful selection does that later.
  Future<bool> retireForLearnerSwitch(LearnerSwitchCapability capability) =>
      _transition(stamp(), DurableEvidenceCommandKind.abandon,
          externalCapability: capability);

  Future<bool> _transition(GameViewStamp stamp, DurableEvidenceCommandKind kind,
      {VoidCallback? onRetired,
      LearnerSwitchCapability? externalCapability}) async {
    final owner = switchOwnerIdentity;
    final authorized = externalCapability == null
        ? accepts(stamp) && !blocked
        : owner != null &&
            kind == DurableEvidenceCommandKind.abandon &&
            _sameView(stamp) &&
            stamp.driverRevision == driver().session?.session.revision &&
            !storageBusy() &&
            !driver().busy &&
            !driver().hasPending &&
            _intent == null &&
            _confirmation == null &&
            externalCapability.claim(
                owner: owner,
                driver: stamp.driver,
                action: LearnerSwitchAction.retire);
    if (!authorized ||
        stamp.round == null ||
        stamp.round!.invalidated ||
        driver().requiresNewRound) {
      return false;
    }
    final intent = _LifecycleIntent(stamp, kind, onRetired);
    _intent = intent;
    refresh();
    var accepted = false;
    void acknowledged() {
      // Reconciliation may put the driver one revision ahead after a lost ACK.
      // The original round checkpoint and UI intent must still match.
      if (!identical(_intent, intent) || !_sameView(stamp)) return;
      final committed = stamp.driver.session;
      try {
        if (committed == null || stamp.driver.requiresNewRound) {
          throw StateError('The round ended before acknowledgement');
        }
        stamp.round!.acknowledgeLifecycle(kind, committed: committed);
        accepted = true;
        _intent = null;
        _generation = Object();
        refresh();
        onRetired?.call();
      } on StateError {
        clear();
        reject(stamp.round!);
      }
    }

    final saved = switch (kind) {
      DurableEvidenceCommandKind.pause =>
        await stamp.driver.pause(onCommitted: acknowledged),
      DurableEvidenceCommandKind.resume =>
        await stamp.driver.resume(onCommitted: acknowledged),
      DurableEvidenceCommandKind.abandon =>
        await stamp.driver.abandon(onCommitted: acknowledged),
      _ => false,
    };
    if (identical(_intent, intent) &&
        !stamp.driver.hasPending &&
        !stamp.driver.busy) {
      _intent = null;
      if (mounted()) refresh();
    }
    return saved && accepted;
  }

  /// Restart/leave/word navigation cannot displace an answer or finish retry.
  /// [onRetired] runs once, only after the exact abandon receipt is accepted.
  Future<bool> retire(
    GameViewStamp stamp, {
    required VoidCallback onRetired,
    Future<bool> Function()? confirm,
  }) async {
    if (!accepts(stamp) || blocked) return false;
    final current = stamp.round;
    final unresolved = current != null &&
        !current.invalidated &&
        !current.finished &&
        !driver().requiresNewRound;
    if (!unresolved) {
      onRetired();
      return true;
    }
    if (confirm != null) {
      final token = Object();
      _confirmation = token;
      refresh();
      final proceed = await confirm();
      if (!identical(_confirmation, token)) return false;
      _confirmation = null;
      if (mounted()) refresh();
      if (!proceed || !accepts(stamp) || blocked) return false;
    }
    return _transition(stamp, DurableEvidenceCommandKind.abandon,
        onRetired: onRetired);
  }
}

final class _LifecycleIntent {
  const _LifecycleIntent(this.stamp, this.kind, this.onRetired);
  final GameViewStamp stamp;
  final DurableEvidenceCommandKind kind;
  final VoidCallback? onRetired;
}

Future<bool> confirmGameRetirement(BuildContext context,
    {required bool amharic, bool restarting = false}) async {
  String tr(String en, String am) => amharic ? am : en;
  return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
                scrollable: true,
                title: Text(restarting
                    ? tr('Start this round over?', 'ይህን ዙር እንደገና ጀምር?')
                    : tr('Leave this round?', 'ከዚህ ዙር ትወጣለህ?')),
                content: Text(tr(
                    'Your saved answers stay. This round will end.',
                    'የተቀመጡ መልሶች ይቆያሉ። ይህ ዙር ያበቃል።')),
                actions: [
                  TextButton(
                      key: const ValueKey('round-keep-playing'),
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(tr('Keep playing', 'መጫወት ቀጥል'))),
                  FilledButton(
                      key: const ValueKey('round-confirm-retirement'),
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(restarting
                          ? tr('Start over', 'እንደገና ጀምር')
                          : tr('Leave round', 'ከዙሩ ውጣ'))),
                ],
              )) ??
      false;
}

/// Imperative pop happens after the guarded view rebuilds, never recursively
/// through maybePop. Only the original current route/driver may be closed.
Future<void> popRetiredGameRoute(BuildContext context,
    GameLifecycleBridge bridge, EvidenceGameDriver expected) async {
  final route = ModalRoute.of(context);
  await WidgetsBinding.instance.endOfFrame;
  if (context.mounted &&
      route?.isCurrent == true &&
      route?.isFirst == false &&
      gameViewIsActive(context) &&
      identical(bridge.driver(), expected) &&
      bridge.safeToPop) {
    Navigator.of(context).pop();
  }
}

class GameRouteExitGuard extends StatelessWidget {
  const GameRouteExitGuard(
      {super.key,
      required this.bridge,
      required this.rootTab,
      required this.onExit,
      required this.child});
  final GameLifecycleBridge bridge;
  final bool rootTab;
  final void Function(GameViewStamp stamp) onExit;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final visible = AudioVisibilityScope.visibleOf(context);
    final active = visible && (route?.isCurrent ?? true);
    final stamp = bridge.stamp();
    return PopScope<void>(
      canPop: !active || (rootTab ? !bridge.hasView : bridge.safeToPop),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop ||
            !visible ||
            route?.isCurrent == false ||
            !bridge.accepts(stamp)) {
          return;
        }
        onExit(stamp);
      },
      child: child,
    );
  }
}

/// Reuses the game's layout/art. Only the compact controls and pause card are
/// shared; consumers hide their entire assessed board while this panel shows.
class GameLifecycleControls extends StatelessWidget {
  const GameLifecycleControls(
      {super.key,
      required this.bridge,
      required this.amharic,
      required this.onRestart,
      required this.onLeave,
      this.leaveLabel});
  final GameLifecycleBridge bridge;
  final bool amharic;
  final void Function(GameViewStamp) onRestart, onLeave;
  final String? leaveLabel;
  @override
  Widget build(BuildContext context) {
    String tr(String en, String am) => amharic ? am : en;
    final stamp = bridge.stamp();
    final paused = bridge.showPausePanel;
    final blocked = bridge.blocked;
    final round = bridge.round();
    final actions = Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (!paused)
            TextButton.icon(
                key: const ValueKey('round-pause'),
                onPressed: blocked ? null : () => bridge.pause(stamp),
                icon: const Icon(Icons.pause_rounded, size: 20),
                label: Text(tr('Pause', 'ለአፍታ አቁም'))),
          TextButton(
              key: const ValueKey('round-restart'),
              onPressed: blocked ? null : () => onRestart(stamp),
              child: Text(tr('Restart', 'እንደገና ጀምር'))),
          TextButton(
              key: const ValueKey('round-leave'),
              onPressed: blocked ? null : () => onLeave(stamp),
              child: Text(leaveLabel ?? tr('Leave game', 'ከጨዋታው ውጣ'))),
        ]);
    if (!paused) {
      return Padding(
          padding: const EdgeInsets.only(bottom: 12), child: actions);
    }
    return Container(
      key: const ValueKey('round-pause-panel'),
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
          color: FidelColors.lavender,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: FidelColors.border)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.pause_circle_outline_rounded,
            size: 48, color: FidelColors.primary),
        const SizedBox(height: 12),
        Text(
            bridge.suspended
                ? tr('A little break', 'ትንሽ እረፍት')
                : tr('One moment…', 'አንድ አፍታ…'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
            '${round?.completedItemCount ?? 0} / ${round?.plannedItemCount ?? 0}',
            textAlign: TextAlign.center),
        GameEvidenceStatus(
            driver: bridge.driver(),
            amharic: amharic,
            onRetry: () => bridge.retry(stamp),
            storageBusy: bridge.storageBusy()),
        const SizedBox(height: 12),
        FilledButton.icon(
            key: const ValueKey('round-resume'),
            onPressed: blocked || !bridge.suspended
                ? null
                : () => bridge.resume(stamp),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(tr('Resume', 'ቀጥል'))),
        const SizedBox(height: 8),
        actions,
      ]),
    );
  }
}
