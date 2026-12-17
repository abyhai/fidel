import 'package:flutter/material.dart';
import '../design/fidel_icon.dart';
import '../design/fidel_theme.dart';

/// A shared grown-up interaction, not identity authentication. Phase 13 owns
/// future challenge variation; retain the existing reviewed interaction here.
class GrownUpGate extends StatefulWidget {
  const GrownUpGate(
      {super.key, required this.onUnlocked, this.amharic = false});
  final VoidCallback onUnlocked;
  final bool amharic;
  @override
  State<GrownUpGate> createState() => _GrownUpGateState();
}

class _GrownUpGateState extends State<GrownUpGate> {
  bool incorrect = false;
  String tr(String en, String am) => widget.amharic ? am : en;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: FidelColors.peach, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const FidelIcon(FidelIconType.lock,
              size: 22, color: FidelColors.primary),
          const SizedBox(width: 10),
          Expanded(
              child: Text(tr('A moment for grown-ups', 'ለወላጆች ትንሽ ጊዜ'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: FidelColors.primary))),
        ]),
        const SizedBox(height: 12),
        Text(tr('Grown-ups: what is 7 + 5?', 'ወላጆች፦ 7 + 5 ስንት ነው?')),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final answer in [10, 12, 14])
            OutlinedButton(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 52),
                    backgroundColor: FidelColors.paper),
                onPressed: () {
                  if (answer == 12) {
                    widget.onUnlocked();
                  } else {
                    setState(() => incorrect = true);
                  }
                },
                child: Text('$answer')),
        ]),
        if (incorrect)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                  liveRegion: true,
                  child: Text(tr('Please try again.', 'እንደገና ይሞክሩ።')))),
      ]));
}
