import 'package:flutter/material.dart';
import 'dart:math';
import 'grown_up_challenge.dart';
import '../design/fidel_icon.dart';
import '../design/fidel_theme.dart';

/// A varied grown-up interaction, not identity authentication.
class GrownUpGate extends StatefulWidget {
  const GrownUpGate(
      {super.key,
      required this.onUnlocked,
      this.amharic = false,
      this.createChallenge});
  final VoidCallback onUnlocked;
  final bool amharic;
  final GrownUpChallenge Function()? createChallenge;
  @override
  State<GrownUpGate> createState() => _GrownUpGateState();
}

class _GrownUpGateState extends State<GrownUpGate> {
  bool incorrect = false;
  late final challenge = widget.createChallenge?.call() ??
      GrownUpChallenge.generate(Random.secure());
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
        Text(tr('Grown-ups: what is ${challenge.left} + ${challenge.right}?',
            'ወላጆች፦ ${challenge.left} + ${challenge.right} ስንት ነው?')),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final answer in challenge.answers)
            OutlinedButton(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 52),
                    backgroundColor: FidelColors.paper),
                onPressed: () {
                  if (answer == challenge.solution) {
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
