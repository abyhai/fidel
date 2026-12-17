import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/games/matching_game.dart';
import 'family_train_screen.dart';
import 'personalized_practice.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.amharic});
  final bool amharic;
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  MatchingSession? session;
  String? feedback;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  Widget build(BuildContext context) {
    final game = session;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(tr('Fidel Detective', 'ፊደል ፈልግ'), style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      if (game == null) ...[
        OutlinedButton(onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PersonalizedPractice())),
          child: Text(tr('My practice', 'የእኔ ልምምድ'))),
        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => FamilyTrainScreen(amharic: widget.amharic))),
          icon: const Icon(Icons.train), label: Text(tr('Family Train', 'የፊደል ባቡር'))),
        Text(tr('Find the matching letter. Choose your challenge!', 'ተመሳሳይ ፊደል ፈልግ።')),
        for (final count in [2, 3, 4])
          FilledButton(onPressed: () => setState(() {
            session = MatchingSession(random: Random(), choiceCount: count);
            feedback = null;
          }), child: Text(tr('$count choices', '$count ምርጫዎች'))),
      ] else ...[
        LinearProgressIndicator(value: game.completed / game.length),
        Text('${game.completed} / ${game.length}'),
        if (game.finished) ...[
          Text(tr('Great work!', 'በጣም ጥሩ!')),
          Text(tr('Independent matches: ${game.independentCorrect}', 'ያለ እገዛ: ${game.independentCorrect}')),
          FilledButton(onPressed: () => setState(() { session = null; feedback = null; }),
            child: Text(tr('Play again', 'እንደገና ተጫወት'))),
        ] else ...[
          Text(tr('Find this letter', 'ይህን ፊደል ፈልግ')),
          Center(child: Text(game.question.target, style: const TextStyle(fontSize: 72))),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final glyph in game.question.choices)
              OutlinedButton(onPressed: game.answered ? null : () => setState(() {
                feedback = game.answer(glyph) ? tr('Well done!', 'በጣም ጥሩ!') : tr('Try again', 'እንደገና ሞክር');
              }), style: OutlinedButton.styleFrom(minimumSize: const Size(72, 72)),
                child: Text(glyph, style: const TextStyle(fontSize: 36))),
          ]),
          TextButton(onPressed: game.answered ? null : () => setState(() {
            game.hint();
            feedback = tr('Compare each shape carefully with the big letter.', 'የፊደሎቹን ቅርጽ አወዳድር።');
          }), child: Text(tr('Hint', 'ፍንጭ'))),
          if (feedback != null) Text(feedback!),
          if (game.answered) FilledButton(onPressed: () => setState(() {
            game.next(); feedback = null;
          }), child: Text(tr('Next', 'ቀጣይ'))),
        ],
      ],
    ]);
  }
}
