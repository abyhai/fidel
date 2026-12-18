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
    String tr(String en, String am) => amharic ? am : en;
    final working = state.phase == LearnerSwitchPhase.retiring ||
        state.phase == LearnerSwitchPhase.selecting;
    final busy = working || ref.watch(learningStorageBusyProvider);
    final message = switch (state.phase) {
      LearnerSwitchPhase.waitingForSave => tr(
          'A turn is waiting to be saved. Save it before switching explorers.',
          'አንድ ተራ ለመቀመጥ እየጠበቀ ነው። ተጫዋች ከመቀየር በፊት አስቀምጠው።'),
      LearnerSwitchPhase.needsConfirmation => tr(
          'Switch explorers? Your saved answers stay. Open rounds will end.',
          'ተጫዋች ትቀይራለህ? የተቀመጡ መልሶች ይቆያሉ። ክፍት ዙሮች ያበቃሉ።'),
      LearnerSwitchPhase.retiring =>
        tr('Ending the open rounds…', 'ክፍት ዙሮችን በማብቃት ላይ…'),
      LearnerSwitchPhase.selecting =>
        tr('Opening the selected explorer…', 'የተመረጠውን ተጫዋች በመክፈት ላይ…'),
      LearnerSwitchPhase.blocked => tr(
          'Finish the current save before switching.',
          'ከመቀየርህ በፊት የአሁኑ ማስቀመጥ ያብቃ።'),
      LearnerSwitchPhase.failed => state.selectionCommitted
          ? tr(
              'Your learner choice was saved. Try again to return to the selected explorer.',
              'የተጫዋች ምርጫህ ተቀምጧል። ወደ ተመረጠው ተጫዋች ለመመለስ እንደገና ሞክር።')
          : tr(
              'We could not confirm the switch. Saved answers stay. Try again.',
              'መቀየሩን ማረጋገጥ አልተቻለም። የተቀመጡ መልሶች ይቆያሉ። እንደገና ሞክር።'),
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
                    ? tr('End rounds and switch', 'ዙሮችን ጨርስና ቀይር')
                    : state.phase == LearnerSwitchPhase.waitingForSave
                        ? tr('Retry saved turn', 'ተራውን እንደገና አስቀምጥ')
                        : tr('Retry switch', 'መቀየርን እንደገና ሞክር')),
              ),
              TextButton(
                  key: const ValueKey('learner-switch-cancel'),
                  onPressed: () {
                    if (fresh()) coordinator.cancel(request);
                  },
                  child: Text(state.selectionCommitted
                      ? tr('Close notice', 'መልእክቱን ዝጋ')
                      : tr('Cancel switch', 'መቀየርን ተው'))),
            ]),
        ]),
      ),
    );
  }
}
