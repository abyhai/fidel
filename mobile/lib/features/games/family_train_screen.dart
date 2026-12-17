import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/games/family_train.dart';

class FamilyTrainScreen extends StatefulWidget {
  const FamilyTrainScreen({super.key, required this.amharic});
  final bool amharic;
  @override
  State<FamilyTrainScreen> createState() => _FamilyTrainScreenState();
}

class _FamilyTrainScreenState extends State<FamilyTrainScreen> {
  FamilyTrain game = FamilyTrain(Random());
  String? feedback;
  String tr(String en, String am) => widget.amharic ? am : en;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Family Train', 'የፊደል ባቡር'))),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('Put the seven orders in sequence', 'ሰባቱን ፊደሎች በቅደም ተከተል አስቀምጥ')),
      LinearProgressIndicator(value: game.position / 7),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < 7; i++)
          Chip(label: Text(i < game.position ? game.orders[i] : '${i + 1}',
            style: const TextStyle(fontSize: 24))),
      ]),
      const SizedBox(height: 16),
      if (!game.finished) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final glyph in game.choices)
            OutlinedButton(
              onPressed: game.orders.take(game.position).contains(glyph) ? null : () => setState(() {
                feedback = game.answer(glyph) ? tr('Well done!', 'በጣም ጥሩ!') : tr('Try again', 'እንደገና ሞክር');
              }),
              style: OutlinedButton.styleFrom(minimumSize: const Size(72, 72)),
              child: Text(glyph, style: const TextStyle(fontSize: 32))),
        ]),
        TextButton(onPressed: () => setState(() {
          game.hint();
          feedback = tr('Next letter: ${game.target}', 'ቀጣይ ፊደል: ${game.target}');
        }), child: Text(tr('Hint', 'ፍንጭ'))),
      ] else ...[
        Text(tr('Train complete!', 'ተጠናቋል!')),
        Text(tr('Retries: ${game.mistakes}', 'ድጋሚ ሙከራ: ${game.mistakes}')),
        FilledButton(onPressed: () => setState(() {
          game = FamilyTrain(Random()); feedback = null;
        }), child: Text(tr('Play again', 'እንደገና ተጫወት'))),
      ],
      if (feedback != null) Text(feedback!),
    ])),
  );
}
