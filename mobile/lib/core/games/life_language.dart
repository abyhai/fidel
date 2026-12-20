part of 'life_play.dart';

/// Language play is participation, not assessed or reviewed pronunciation.
enum LanguageTheme { home, school, market, weather, actions, sentences }

/// All words have four distinct options. Younger learners see two or three.
/// The fourth prompt is for early readers; only their sentence game uses
/// context clues instead of pictures.
const languageMissions = [
  LifeMission(
      LifeMissionId.wordhome,
      LifeWorld.language,
      1,
      [
        LifeStep('life.words.picture', [
          LifeItem.cup,
          LifeItem.bed,
          LifeItem.chair,
          LifeItem.door,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.bed,
          LifeItem.door,
          LifeItem.cup,
          LifeItem.chair,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.door,
          LifeItem.chair,
          LifeItem.bed,
          LifeItem.cup,
        ]),
      ],
      language: LanguageTheme.home,
      olderStep: LifeStep('life.words.picture', [
        LifeItem.chair,
        LifeItem.cup,
        LifeItem.door,
        LifeItem.bed,
      ])),
  LifeMission(
      LifeMissionId.wordschool,
      LifeWorld.language,
      1,
      [
        LifeStep('life.words.picture', [
          LifeItem.book,
          LifeItem.pencil,
          LifeItem.bag,
          LifeItem.ruler,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.pencil,
          LifeItem.bag,
          LifeItem.ruler,
          LifeItem.book,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.bag,
          LifeItem.ruler,
          LifeItem.book,
          LifeItem.pencil,
        ]),
      ],
      language: LanguageTheme.school,
      olderStep: LifeStep('life.words.picture', [
        LifeItem.ruler,
        LifeItem.book,
        LifeItem.pencil,
        LifeItem.bag,
      ])),
  LifeMission(
      LifeMissionId.wordmarket,
      LifeWorld.language,
      2,
      [
        LifeStep('life.words.picture', [
          LifeItem.banana,
          LifeItem.carrot,
          LifeItem.tomato,
          LifeItem.bread,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.carrot,
          LifeItem.tomato,
          LifeItem.bread,
          LifeItem.banana,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.tomato,
          LifeItem.bread,
          LifeItem.banana,
          LifeItem.carrot,
        ]),
      ],
      language: LanguageTheme.market,
      olderStep: LifeStep('life.words.picture', [
        LifeItem.bread,
        LifeItem.banana,
        LifeItem.carrot,
        LifeItem.tomato,
      ])),
  LifeMission(
      LifeMissionId.wordweather,
      LifeWorld.language,
      2,
      [
        LifeStep('life.words.picture', [
          LifeItem.sun,
          LifeItem.cloud,
          LifeItem.rain,
          LifeItem.tree,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.cloud,
          LifeItem.rain,
          LifeItem.tree,
          LifeItem.sun,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.rain,
          LifeItem.tree,
          LifeItem.sun,
          LifeItem.cloud,
        ]),
      ],
      language: LanguageTheme.weather,
      olderStep: LifeStep('life.words.picture', [
        LifeItem.tree,
        LifeItem.sun,
        LifeItem.cloud,
        LifeItem.rain,
      ])),
  LifeMission(
      LifeMissionId.wordactions,
      LifeWorld.language,
      3,
      [
        LifeStep('life.words.picture', [
          LifeItem.run,
          LifeItem.read,
          LifeItem.sleep,
          LifeItem.drink,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.read,
          LifeItem.sleep,
          LifeItem.drink,
          LifeItem.run,
        ]),
        LifeStep('life.words.picture', [
          LifeItem.sleep,
          LifeItem.drink,
          LifeItem.run,
          LifeItem.read,
        ]),
      ],
      language: LanguageTheme.actions,
      olderStep: LifeStep('life.words.picture', [
        LifeItem.drink,
        LifeItem.run,
        LifeItem.read,
        LifeItem.sleep,
      ])),
  LifeMission(
      LifeMissionId.wordsentences,
      LifeWorld.language,
      3,
      [
        LifeStep('life.words.sentence1', [
          LifeItem.water,
          LifeItem.book,
          LifeItem.bed,
          LifeItem.pencil,
        ]),
        LifeStep('life.words.sentence2', [
          LifeItem.book,
          LifeItem.bed,
          LifeItem.pencil,
          LifeItem.water,
        ]),
        LifeStep('life.words.sentence3', [
          LifeItem.pencil,
          LifeItem.water,
          LifeItem.book,
          LifeItem.bed,
        ]),
      ],
      language: LanguageTheme.sentences,
      olderStep: LifeStep('life.words.sentence4', [
        LifeItem.bed,
        LifeItem.water,
        LifeItem.book,
        LifeItem.pencil,
      ])),
];
