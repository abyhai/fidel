import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/learning/evidence_providers.dart';
import 'learner_switch_providers.dart';

/// Inline feedback keeps its Family/chooser route current. Buttons capture the
/// exact request and exposure token; no Journey reload replaces a pending save.
class LearnerSwitchNotice extends ConsumerWidget {
  const LearnerSwitchNotice(
      {super.key, required this.requester, required this.amharic});
  final Object? requester;
  final bool amharic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(learnerSwitchStateProvider);
    final coordinator = ref.read(learnerSwitchCoordinatorProvider);
    final request = state.request;
    final token = requester;
    final registry = ref.watch(familySwitchRequesterRegistryProvider);
    if (request == null ||
        token == null ||
        !registry.isCurrent(token) ||
        !coordinator.isRequestFor(request, token)) {
      return const SizedBox.shrink();
    }
    String tr(String key, [List<Object?> args = const []]) =>
        FidelStrings(amharic).message(key, args);
    final working = state.phase == LearnerSwitchPhase.retiring ||
        state.phase == LearnerSwitchPhase.selecting;
    final busy = working || ref.watch(learningStorageBusyProvider);
    final message = switch (state.phase) {
      LearnerSwitchPhase.waitingForSave => tr('s_9da3b5f9a0cb'),
      LearnerSwitchPhase.needsConfirmation => tr('s_b364a95255db'),
      LearnerSwitchPhase.retiring => tr('s_939336cd8925'),
      LearnerSwitchPhase.selecting => tr('s_d1da774c185a'),
      LearnerSwitchPhase.blocked => tr('s_86ed16e79787'),
      LearnerSwitchPhase.failed =>
        state.selectionCommitted ? tr('s_455e6c09a15e') : tr('s_37ab4611d768'),
      _ => '',
    };
    if (message.isEmpty) return const SizedBox.shrink();
    bool fresh() =>
        context.mounted &&
        registry.isCurrent(token) &&
        coordinator.isRequestFor(request, token);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('learner-switch-notice'),
        padding: const EdgeInsets.all(20),
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
            color: FidelColors.lavender,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: FidelColors.border)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(
              alignment: Alignment.centerLeft,
              child:
                  FidelIcon(FidelIconType.people, color: FidelColors.primary)),
          const SizedBox(height: 12),
          Text(message),
          const SizedBox(height: 14),
          if (working)
            const Center(
                child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2)))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                key: ValueKey(
                    state.phase == LearnerSwitchPhase.needsConfirmation
                        ? 'learner-switch-confirm'
                        : 'learner-switch-retry'),
                onPressed: busy
                    ? null
                    : () {
                        if (!fresh()) return;
                        if (state.phase ==
                            LearnerSwitchPhase.needsConfirmation) {
                          coordinator.confirm(request);
                        } else {
                          coordinator.retry(request);
                        }
                      },
                child: Text(state.phase == LearnerSwitchPhase.needsConfirmation
                    ? tr('s_abb1f8d05a98')
                    : state.phase == LearnerSwitchPhase.waitingForSave
                        ? tr('s_e75ba1564ea7')
                        : tr('s_88fa68255d58')),
              ),
              TextButton(
                  key: const ValueKey('learner-switch-cancel'),
                  onPressed: () {
                    if (fresh()) coordinator.cancel(request);
                  },
                  child: Text(state.selectionCommitted
                      ? tr('s_ec42fb22e462')
                      : tr('s_f7e6408d8900'))),
            ]),
        ]),
      ),
    );
  }
}
