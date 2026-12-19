part of 'life_play.dart';

/// Original pretend-play scenes. Feelings and choices are never stored.
enum KindnessTheme { feelings, tidy, turns, boundaries, inclusion, repair }

const kindnessMissions = [
  LifeMission(
      LifeMissionId.feelings,
      LifeWorld.kindness,
      1,
      [
        LifeStep(
            'life.garden.feelings1',
            [
              LifeItem.happy,
              LifeItem.sad,
              LifeItem.worried,
              LifeItem.angry,
            ],
            scene: KindnessTheme.feelings),
        LifeStep(
            'life.garden.feelings2',
            [
              LifeItem.sad,
              LifeItem.happy,
              LifeItem.angry,
              LifeItem.worried,
            ],
            scene: KindnessTheme.feelings),
        LifeStep(
            'life.garden.feelings3',
            [
              LifeItem.breathe,
              LifeItem.grab,
              LifeItem.takebreak,
              LifeItem.shout,
            ],
            scene: KindnessTheme.feelings,
            alternative: LifeItem.takebreak),
      ],
      garden: KindnessTheme.feelings,
      olderStep: LifeStep(
          'life.garden.feelings4',
          [
            LifeItem.checkin,
            LifeItem.shout,
            LifeItem.givespace,
            LifeItem.grab,
          ],
          scene: KindnessTheme.feelings,
          alternative: LifeItem.givespace)),
  LifeMission(
      LifeMissionId.tidy,
      LifeWorld.kindness,
      1,
      [
        LifeStep(
            'life.garden.tidy1',
            [
              LifeItem.basket,
              LifeItem.floor,
              LifeItem.rice,
              LifeItem.screen,
            ],
            scene: KindnessTheme.tidy),
        LifeStep(
            'life.garden.tidy2',
            [
              LifeItem.shelf,
              LifeItem.floor,
              LifeItem.basket,
              LifeItem.screen,
            ],
            scene: KindnessTheme.tidy),
        LifeStep(
            'life.garden.tidy3',
            [
              LifeItem.washhands,
              LifeItem.grab,
              LifeItem.shout,
              LifeItem.ignore,
            ],
            scene: KindnessTheme.tidy),
      ],
      garden: KindnessTheme.tidy,
      olderStep: LifeStep(
          'life.garden.tidy4',
          [
            LifeItem.askadult,
            LifeItem.grab,
            LifeItem.askhelp,
            LifeItem.shout,
          ],
          scene: KindnessTheme.tidy,
          alternative: LifeItem.askhelp)),
  LifeMission(
      LifeMissionId.turntaking,
      LifeWorld.kindness,
      2,
      [
        LifeStep(
            'life.garden.turntaking1',
            [
              LifeItem.askturn,
              LifeItem.grab,
              LifeItem.choosetoy,
              LifeItem.shout,
            ],
            scene: KindnessTheme.turns,
            alternative: LifeItem.choosetoy,
            alternateNext: LifeStep(
                'life.garden.turntakingbranch',
                [
                  LifeItem.wait,
                  LifeItem.grab,
                  LifeItem.playnearby,
                  LifeItem.shout,
                ],
                scene: KindnessTheme.turns,
                alternative: LifeItem.playnearby)),
        LifeStep(
            'life.garden.turntaking2',
            [
              LifeItem.wait,
              LifeItem.grab,
              LifeItem.choosetoy,
              LifeItem.shout,
            ],
            scene: KindnessTheme.turns,
            alternative: LifeItem.choosetoy),
        LifeStep(
            'life.garden.turntaking3',
            [
              LifeItem.thanks,
              LifeItem.shout,
              LifeItem.grab,
              LifeItem.ignore,
            ],
            scene: KindnessTheme.turns),
      ],
      garden: KindnessTheme.turns,
      olderStep: LifeStep(
          'life.garden.turntaking4',
          [
            LifeItem.shareidea,
            LifeItem.grab,
            LifeItem.askadult,
            LifeItem.shout,
          ],
          scene: KindnessTheme.turns,
          alternative: LifeItem.askadult)),
  LifeMission(
      LifeMissionId.boundaries,
      LifeWorld.kindness,
      2,
      [
        LifeStep(
            'life.garden.boundaries1',
            [
              LifeItem.askfirst,
              LifeItem.grab,
              LifeItem.shout,
              LifeItem.ignore,
            ],
            scene: KindnessTheme.boundaries),
        LifeStep(
            'life.garden.boundaries2',
            [
              LifeItem.choosetoy,
              LifeItem.grab,
              LifeItem.givespace,
              LifeItem.shout,
            ],
            scene: KindnessTheme.boundaries,
            alternative: LifeItem.givespace),
        LifeStep(
            'life.garden.boundaries3',
            [
              LifeItem.sayno,
              LifeItem.ignore,
              LifeItem.askadult,
              LifeItem.grab,
            ],
            scene: KindnessTheme.boundaries,
            alternative: LifeItem.askadult),
      ],
      garden: KindnessTheme.boundaries,
      olderStep: LifeStep(
          'life.garden.boundaries4',
          [
            LifeItem.askadult,
            LifeItem.grab,
            LifeItem.takebreak,
            LifeItem.shout,
          ],
          scene: KindnessTheme.boundaries,
          alternative: LifeItem.takebreak)),
  LifeMission(
      LifeMissionId.inclusion,
      LifeWorld.kindness,
      3,
      [
        LifeStep(
            'life.garden.inclusion1',
            [
              LifeItem.invite,
              LifeItem.ignore,
              LifeItem.checkin,
              LifeItem.shout,
            ],
            scene: KindnessTheme.inclusion,
            alternative: LifeItem.checkin,
            alternateNext: LifeStep(
                'life.garden.inclusion.branch',
                [
                  LifeItem.givespace,
                  LifeItem.grab,
                  LifeItem.playnearby,
                  LifeItem.shout,
                ],
                scene: KindnessTheme.inclusion,
                alternative: LifeItem.playnearby)),
        LifeStep(
            'life.garden.inclusion2',
            [
              LifeItem.shareidea,
              LifeItem.shout,
              LifeItem.listen,
              LifeItem.grab,
            ],
            scene: KindnessTheme.inclusion,
            alternative: LifeItem.listen),
        LifeStep(
            'life.garden.inclusion3',
            [
              LifeItem.shareidea,
              LifeItem.grab,
              LifeItem.givespace,
              LifeItem.shout,
            ],
            scene: KindnessTheme.inclusion,
            alternative: LifeItem.givespace),
      ],
      garden: KindnessTheme.inclusion,
      olderStep: LifeStep(
          'life.garden.inclusion4',
          [
            LifeItem.sayno,
            LifeItem.ignore,
            LifeItem.askadult,
            LifeItem.shout,
          ],
          scene: KindnessTheme.inclusion,
          alternative: LifeItem.askadult)),
  LifeMission(
      LifeMissionId.repair,
      LifeWorld.kindness,
      3,
      [
        LifeStep(
            'life.garden.repair1',
            [
              LifeItem.sorry,
              LifeItem.ignore,
              LifeItem.checkin,
              LifeItem.shout,
            ],
            scene: KindnessTheme.repair,
            alternative: LifeItem.checkin),
        LifeStep(
            'life.garden.repair2',
            [
              LifeItem.rebuild,
              LifeItem.grab,
              LifeItem.help,
              LifeItem.ignore,
            ],
            scene: KindnessTheme.repair,
            alternative: LifeItem.help),
        LifeStep(
            'life.garden.repair3',
            [
              LifeItem.givespace,
              LifeItem.shout,
              LifeItem.playnearby,
              LifeItem.grab,
            ],
            scene: KindnessTheme.repair,
            alternative: LifeItem.playnearby),
      ],
      garden: KindnessTheme.repair,
      olderStep: LifeStep(
          'life.garden.repair4',
          [
            LifeItem.listen,
            LifeItem.shout,
            LifeItem.askadult,
            LifeItem.grab,
          ],
          scene: KindnessTheme.repair,
          alternative: LifeItem.askadult)),
];
