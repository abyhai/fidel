import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';

import '../../core/design/fidel_theme.dart';
import '../../core/learning/evidence_game_driver.dart';

/// Feedback stays beside the current action; the driver owns lifecycle watching
/// independently of lazy scrolling. Browsing never issues a session.
class GameEvidenceStatus extends StatelessWidget {
  const GameEvidenceStatus(
      {super.key,
      required this.driver,
      required this.amharic,
      required this.storageBusy,
      this.onRetry});
  final EvidenceGameDriver driver;
  final bool amharic;
  final bool storageBusy;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    if (driver.error == null && !driver.busy) return const SizedBox.shrink();
    String tr(String key, [List<Object?> args = const []]) =>
        FidelStrings(amharic).message(key, args);
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: driver.error == null ? FidelColors.sky : FidelColors.peach,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (driver.busy) ...[
            const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(height: 10),
            Text(tr('s_622dcd7de6a0')),
          ] else ...[
            Text(
                driver.requiresNewRound
                    ? tr('s_1cf6997a36dc')
                    : tr('s_c67167128256'),
                textAlign: TextAlign.center),
            if (!driver.requiresNewRound && driver.hasPending) ...[
              const SizedBox(height: 10),
              FilledButton(
                onPressed: storageBusy ? null : onRetry ?? driver.retry,
                child: Text(tr('s_afdf1209b640')),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}
