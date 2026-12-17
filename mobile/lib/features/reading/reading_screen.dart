import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/reading/vocabulary.dart';
import '../../core/reading/word_builder.dart';

class ReadingScreen extends StatefulWidget {
  const ReadingScreen({super.key, required this.amharic});
  final bool amharic;
  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  int index = 0;
  WordBuilder? builder;
  String? feedback;
  String tr(String en, String am) => widget.amharic ? am : en;
  @override
  Widget build(BuildContext context) {
    final word = vocabulary[index];
    final game = builder;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(tr('Reading Academy', 'የንባብ ትምህርት'), style: Theme.of(context).textTheme.headlineMedium),
      Text('${index + 1} / ${vocabulary.length}'),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        Text(word.word, style: const TextStyle(fontSize: 52)),
        Text(word.meaning),
        Wrap(spacing: 8, children: [for (final glyph in word.letters)
          Chip(label: Text(glyph, style: const TextStyle(fontSize: 24)))]),
      ]))),
      if (game == null)
        FilledButton(onPressed: () => setState(() {
          builder = WordBuilder(word, Random()); feedback = null;
        }), child: Text(tr('Build this word', 'ቃሉን ሥራ')))
      else ...[
        Text(tr('Choose the letters in order', 'ፊደሎቹን በቅደም ተከተል ምረጥ')),
        Text(game.built, style: const TextStyle(fontSize: 40)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < game.tiles.length; i++)
            OutlinedButton(onPressed: game.used(i) || game.finished ? null : () => setState(() {
              feedback = game.select(i) ? tr('Well done!', 'በጣም ጥሩ!') : tr('Try again', 'እንደገና ሞክር');
            }), child: Text(game.tiles[i], style: const TextStyle(fontSize: 32))),
        ]),
        if (game.finished) Text(tr('Word complete!', 'ተጠናቋል!')),
        if (feedback != null) Text(feedback!),
      ],
      Row(children: [
        TextButton(onPressed: index == 0 ? null : () => setState(() {
          index--; builder = null; feedback = null;
        }), child: Text(tr('Previous', 'ቀዳሚ'))),
        const Spacer(),
        TextButton(onPressed: index == vocabulary.length - 1 ? null : () => setState(() {
          index++; builder = null; feedback = null;
        }), child: Text(tr('Next word', 'ቀጣይ ቃል'))),
      ]),
    ]);
  }
}
