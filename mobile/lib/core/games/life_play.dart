import '../profiles/child_profile.dart';

part 'life_kindness.dart';
part 'life_technology.dart';
part 'life_language.dart';

/// Informal, picture-led play. These are not assessed curriculum items.
enum LifeWorld { kitchen, kindness, technology, language }

enum LifeMissionId {
  breakfast,
  lunch,
  dinner,
  greetings,
  sharing,
  empathy,
  devices,
  robot,
  safety,
  yogurtbowl,
  avocadotoast,
  pastalunch,
  chickpealunch,
  potatopeas,
  lentilrice,
  feelings,
  tidy,
  turntaking,
  boundaries,
  inclusion,
  repair,
  computerbuilder,
  inputoutput,
  patternlab,
  robotroute,
  debugrobot,
  smartchoices,
  wordhome,
  wordschool,
  wordmarket,
  wordweather,
  wordactions,
  wordsentences,
}

enum LifeItem {
  oats,
  water,
  banana,
  injera,
  lentils,
  carrot,
  rice,
  beans,
  vegetables,
  hello,
  please,
  thanks,
  share,
  wait,
  grab,
  shout,
  listen,
  help,
  sorry,
  ignore,
  screen,
  keyboard,
  mouse,
  speaker,
  up,
  right,
  down,
  left,
  askadult,
  close,
  click,
  tellname,
  yogurt,
  strawberry,
  bread,
  avocado,
  tomato,
  pasta,
  peas,
  chickpeas,
  potato,
  washhands,
  mix,
  serve,
  settable,
  number1,
  number2,
  number3,
  number4,
  number5,
  happy,
  sad,
  worried,
  angry,
  breathe,
  invite,
  playnearby,
  askfirst,
  sayno,
  takebreak,
  rebuild,
  askturn,
  choosetoy,
  shareidea,
  givespace,
  checkin,
  askhelp,
  floor,
  shelf,
  basket,
  storage,
  processor,
  circle,
  square,
  triangle,
  diamond,
  cup,
  bed,
  door,
  chair,
  book,
  pencil,
  bag,
  ruler,
  sun,
  cloud,
  rain,
  tree,
  run,
  read,
  sleep,
  drink,
}

final class LifeStep {
  const LifeStep(this.prompt, this.options,
      {this.scene, this.alternative, this.alternateNext});
  final String prompt;
  // The first item is correct; display order is determined by the session.
  final List<LifeItem> options;
  LifeItem get correct => options.first;
  final KindnessTheme? scene;
  final LifeItem? alternative;
  // Optional route-local replacement for the next scene after an equally
  // appropriate choice. Never contributes a separate saved completion.
  final LifeStep? alternateNext;
  bool accepts(LifeItem item) => item == correct || item == alternative;
  String consequenceKey(LifeItem item) =>
      '$prompt.${item == correct ? 'why' : item == alternative ? 'alternate' : 'retry'}';
}

enum KitchenMeal { breakfast, lunch, dinner }

/// A count of pretend ingredient pieces, not a real recipe measurement.
final class KitchenQuantity {
  const KitchenQuantity(this.item, this.first, this.more);
  final LifeItem item;
  final int first;
  final int more;
  int get total => first + more;

  LifeStep get step {
    const numbers = [
      LifeItem.number1,
      LifeItem.number2,
      LifeItem.number3,
      LifeItem.number4,
      LifeItem.number5,
    ];
    final answer = numbers[total - 1];
    return LifeStep('life.kitchen.count', [
      answer,
      ...numbers.where((number) => number != answer).take(3),
    ]);
  }
}

const kitchenWashStep = LifeStep('life.kitchen.wash', [
  LifeItem.washhands,
  LifeItem.serve,
  LifeItem.mix,
  LifeItem.settable,
]);
const kitchenServeStep = LifeStep('life.kitchen.serve', [
  LifeItem.serve,
  LifeItem.washhands,
  LifeItem.mix,
  LifeItem.settable,
]);

final class LifeMission {
  const LifeMission(this.id, this.world, this.level, this.steps,
      {this.meal,
      this.quantity,
      this.garden,
      this.olderStep,
      this.technology,
      this.language});
  final LifeMissionId id;
  final LifeWorld world;
  final int level;

  /// The three ingredient choices (kitchen) or original activity steps.
  final List<LifeStep> steps;
  final KitchenMeal? meal;
  final KitchenQuantity? quantity;
  final KindnessTheme? garden;
  final LifeStep? olderStep;
  final TechnologyTheme? technology;
  final LanguageTheme? language;
  bool get isProgram =>
      technology == TechnologyTheme.route ||
      technology == TechnologyTheme.debug;

  List<LifeStep> stepsFor(AgeBand age) {
    if (isProgram) {
      return TechRoutePlan.forAge(age,
              debug: technology == TechnologyTheme.debug)
          .steps;
    }
    if (garden != null || technology != null || language != null) {
      return List.unmodifiable([
        ...steps.take(age == AgeBand.toddler ? 2 : 3),
        if (age == AgeBand.earlyReader) olderStep!,
      ]);
    }
    if (meal == null || age == AgeBand.toddler) return steps;
    return List.unmodifiable([
      kitchenWashStep,
      ...steps,
      if (age == AgeBand.earlyReader) quantity!.step,
      kitchenServeStep,
    ]);
  }

  String get parentRecipeKey => 'life.kitchen.recipe.${id.name}';
  int get requiredStars => (level - 1) * 3;
  String get titleKey => 'life.mission.${id.name}';
  String get resultKey => 'life.result.${id.name}';
}

const lifeMissions = [
  LifeMission(
      LifeMissionId.breakfast,
      LifeWorld.kitchen,
      1,
      [
        LifeStep('life.step.oats', [
          LifeItem.oats,
          LifeItem.rice,
          LifeItem.beans,
          LifeItem.carrot,
        ]),
        LifeStep('life.step.water', [
          LifeItem.water,
          LifeItem.injera,
          LifeItem.banana,
          LifeItem.lentils,
        ]),
        LifeStep('life.step.banana', [
          LifeItem.banana,
          LifeItem.carrot,
          LifeItem.beans,
          LifeItem.rice,
        ]),
      ],
      meal: KitchenMeal.breakfast,
      quantity: KitchenQuantity(LifeItem.banana, 1, 2)),
  LifeMission(LifeMissionId.greetings, LifeWorld.kindness, 1, [
    LifeStep('life.step.hello', [
      LifeItem.hello,
      LifeItem.shout,
      LifeItem.ignore,
      LifeItem.grab,
    ]),
    LifeStep('life.step.please', [
      LifeItem.please,
      LifeItem.grab,
      LifeItem.shout,
      LifeItem.ignore,
    ]),
    LifeStep('life.step.thanks', [
      LifeItem.thanks,
      LifeItem.ignore,
      LifeItem.grab,
      LifeItem.shout,
    ]),
  ]),
  LifeMission(LifeMissionId.devices, LifeWorld.technology, 1, [
    LifeStep('life.step.screen', [
      LifeItem.screen,
      LifeItem.keyboard,
      LifeItem.mouse,
      LifeItem.speaker,
    ]),
    LifeStep('life.step.keyboard', [
      LifeItem.keyboard,
      LifeItem.speaker,
      LifeItem.screen,
      LifeItem.mouse,
    ]),
    LifeStep('life.step.speaker', [
      LifeItem.speaker,
      LifeItem.mouse,
      LifeItem.keyboard,
      LifeItem.screen,
    ]),
  ]),
  LifeMission(
      LifeMissionId.lunch,
      LifeWorld.kitchen,
      2,
      [
        LifeStep('life.step.injera', [
          LifeItem.injera,
          LifeItem.oats,
          LifeItem.banana,
          LifeItem.rice,
        ]),
        LifeStep('life.step.lentils', [
          LifeItem.lentils,
          LifeItem.water,
          LifeItem.banana,
          LifeItem.oats,
        ]),
        LifeStep('life.step.carrot', [
          LifeItem.carrot,
          LifeItem.banana,
          LifeItem.injera,
          LifeItem.rice,
        ]),
      ],
      meal: KitchenMeal.lunch,
      quantity: KitchenQuantity(LifeItem.carrot, 2, 2)),
  LifeMission(LifeMissionId.sharing, LifeWorld.kindness, 2, [
    LifeStep('life.step.share', [
      LifeItem.share,
      LifeItem.grab,
      LifeItem.shout,
      LifeItem.ignore,
    ]),
    LifeStep('life.step.wait', [
      LifeItem.wait,
      LifeItem.grab,
      LifeItem.shout,
      LifeItem.ignore,
    ]),
    LifeStep('life.step.listen', [
      LifeItem.listen,
      LifeItem.shout,
      LifeItem.grab,
      LifeItem.ignore,
    ]),
  ]),
  LifeMission(LifeMissionId.robot, LifeWorld.technology, 2, [
    LifeStep('life.step.up', [
      LifeItem.up,
      LifeItem.down,
      LifeItem.right,
      LifeItem.left,
    ]),
    LifeStep('life.step.right', [
      LifeItem.right,
      LifeItem.left,
      LifeItem.down,
      LifeItem.up,
    ]),
    LifeStep('life.step.right', [
      LifeItem.right,
      LifeItem.up,
      LifeItem.left,
      LifeItem.down,
    ]),
  ]),
  LifeMission(
      LifeMissionId.dinner,
      LifeWorld.kitchen,
      3,
      [
        LifeStep('life.step.rice', [
          LifeItem.rice,
          LifeItem.oats,
          LifeItem.banana,
          LifeItem.injera,
        ]),
        LifeStep('life.step.beans', [
          LifeItem.beans,
          LifeItem.banana,
          LifeItem.water,
          LifeItem.oats,
        ]),
        LifeStep('life.step.vegetables', [
          LifeItem.vegetables,
          LifeItem.banana,
          LifeItem.oats,
          LifeItem.injera,
        ]),
      ],
      meal: KitchenMeal.dinner,
      quantity: KitchenQuantity(LifeItem.beans, 3, 2)),
  LifeMission(LifeMissionId.empathy, LifeWorld.kindness, 3, [
    LifeStep('life.step.help', [
      LifeItem.help,
      LifeItem.ignore,
      LifeItem.shout,
      LifeItem.grab,
    ]),
    LifeStep('life.step.sorry', [
      LifeItem.sorry,
      LifeItem.shout,
      LifeItem.ignore,
      LifeItem.grab,
    ]),
    LifeStep('life.step.empathy', [
      LifeItem.listen,
      LifeItem.ignore,
      LifeItem.shout,
      LifeItem.grab,
    ]),
  ]),
  LifeMission(LifeMissionId.safety, LifeWorld.technology, 3, [
    LifeStep('life.step.askadult', [
      LifeItem.askadult,
      LifeItem.tellname,
      LifeItem.click,
      LifeItem.ignore,
    ]),
    LifeStep('life.step.close', [
      LifeItem.close,
      LifeItem.click,
      LifeItem.tellname,
      LifeItem.shout,
    ]),
    LifeStep('life.step.safety', [
      LifeItem.askadult,
      LifeItem.click,
      LifeItem.tellname,
      LifeItem.ignore,
    ]),
  ]),
  LifeMission(
      LifeMissionId.yogurtbowl,
      LifeWorld.kitchen,
      1,
      [
        LifeStep('life.kitchen.step.yogurtbowl1', [
          LifeItem.yogurt,
          LifeItem.rice,
          LifeItem.water,
          LifeItem.lentils,
        ]),
        LifeStep('life.kitchen.step.yogurtbowl2', [
          LifeItem.banana,
          LifeItem.carrot,
          LifeItem.beans,
          LifeItem.tomato,
        ]),
        LifeStep('life.kitchen.step.yogurtbowl3', [
          LifeItem.strawberry,
          LifeItem.potato,
          LifeItem.peas,
          LifeItem.injera,
        ]),
      ],
      meal: KitchenMeal.breakfast,
      quantity: KitchenQuantity(LifeItem.strawberry, 1, 1)),
  LifeMission(
      LifeMissionId.avocadotoast,
      LifeWorld.kitchen,
      1,
      [
        LifeStep('life.kitchen.step.avocadotoast1', [
          LifeItem.bread,
          LifeItem.rice,
          LifeItem.oats,
          LifeItem.lentils,
        ]),
        LifeStep('life.kitchen.step.avocadotoast2', [
          LifeItem.avocado,
          LifeItem.banana,
          LifeItem.carrot,
          LifeItem.peas,
        ]),
        LifeStep('life.kitchen.step.avocadotoast3', [
          LifeItem.tomato,
          LifeItem.strawberry,
          LifeItem.beans,
          LifeItem.potato,
        ]),
      ],
      meal: KitchenMeal.breakfast,
      quantity: KitchenQuantity(LifeItem.tomato, 2, 1)),
  LifeMission(
      LifeMissionId.pastalunch,
      LifeWorld.kitchen,
      2,
      [
        LifeStep('life.kitchen.step.pastalunch1', [
          LifeItem.pasta,
          LifeItem.injera,
          LifeItem.rice,
          LifeItem.bread,
        ]),
        LifeStep('life.kitchen.step.pastalunch2', [
          LifeItem.tomato,
          LifeItem.banana,
          LifeItem.yogurt,
          LifeItem.potato,
        ]),
        LifeStep('life.kitchen.step.pastalunch3', [
          LifeItem.peas,
          LifeItem.strawberry,
          LifeItem.carrot,
          LifeItem.oats,
        ]),
      ],
      meal: KitchenMeal.lunch,
      quantity: KitchenQuantity(LifeItem.peas, 1, 3)),
  LifeMission(
      LifeMissionId.chickpealunch,
      LifeWorld.kitchen,
      2,
      [
        LifeStep('life.kitchen.step.chickpealunch1', [
          LifeItem.injera,
          LifeItem.pasta,
          LifeItem.bread,
          LifeItem.banana,
        ]),
        LifeStep('life.kitchen.step.chickpealunch2', [
          LifeItem.chickpeas,
          LifeItem.rice,
          LifeItem.oats,
          LifeItem.strawberry,
        ]),
        LifeStep('life.kitchen.step.chickpealunch3', [
          LifeItem.vegetables,
          LifeItem.yogurt,
          LifeItem.banana,
          LifeItem.bread,
        ]),
      ],
      meal: KitchenMeal.lunch,
      quantity: KitchenQuantity(LifeItem.chickpeas, 2, 3)),
  LifeMission(
      LifeMissionId.potatopeas,
      LifeWorld.kitchen,
      3,
      [
        LifeStep('life.kitchen.step.potatopeas1', [
          LifeItem.potato,
          LifeItem.banana,
          LifeItem.rice,
          LifeItem.bread,
        ]),
        LifeStep('life.kitchen.step.potatopeas2', [
          LifeItem.carrot,
          LifeItem.strawberry,
          LifeItem.yogurt,
          LifeItem.oats,
        ]),
        LifeStep('life.kitchen.step.potatopeas3', [
          LifeItem.peas,
          LifeItem.banana,
          LifeItem.tomato,
          LifeItem.bread,
        ]),
      ],
      meal: KitchenMeal.dinner,
      quantity: KitchenQuantity(LifeItem.potato, 2, 2)),
  LifeMission(
      LifeMissionId.lentilrice,
      LifeWorld.kitchen,
      3,
      [
        LifeStep('life.kitchen.step.lentilrice1', [
          LifeItem.rice,
          LifeItem.oats,
          LifeItem.bread,
          LifeItem.pasta,
        ]),
        LifeStep('life.kitchen.step.lentilrice2', [
          LifeItem.lentils,
          LifeItem.banana,
          LifeItem.strawberry,
          LifeItem.yogurt,
        ]),
        LifeStep('life.kitchen.step.lentilrice3', [
          LifeItem.tomato,
          LifeItem.carrot,
          LifeItem.potato,
          LifeItem.bread,
        ]),
      ],
      meal: KitchenMeal.dinner,
      quantity: KitchenQuantity(LifeItem.tomato, 1, 2)),
  ...kindnessMissions,
  ...technologyMissions,
  ...languageMissions,
];

enum LifeFeedback { ready, retry, correct }

/// Route-local challenge state. Stars reflect only acknowledged saved
/// completions, never a final answer awaiting a storage commit.
final class LifePlaySession {
  LifePlaySession(this.ageBand);
  final AgeBand ageBand;
  final Set<LifeMissionId> _completed = {};
  LifeMission? mission;
  List<LifeStep> _steps = const [];
  List<LifeStep> get steps => _steps;
  int get kitchenRecipes => lifeMissions
      .where((entry) => entry.meal != null && _completed.contains(entry.id))
      .length;
  int get gardenFlowers => lifeMissions
      .where((entry) =>
          entry.world == LifeWorld.kindness && _completed.contains(entry.id))
      .length;
  int get technologyProjects => lifeMissions
      .where((entry) =>
          entry.world == LifeWorld.technology && _completed.contains(entry.id))
      .length;
  int get languageCollections => lifeMissions
      .where((entry) =>
          entry.world == LifeWorld.language && _completed.contains(entry.id))
      .length;
  TechRouteSession? _program;
  TechRouteSession? get program => _program;
  LifeItem? lastChoice;
  int stepIndex = 0;
  LifeFeedback feedback = LifeFeedback.ready;
  bool hinted = false;
  bool finished = false;
  int get stars => _completed.length;
  Set<LifeMissionId> get completed => Set.unmodifiable(_completed);
  int get choiceCount => switch (ageBand) {
        AgeBand.toddler => 2,
        AgeBand.preschool => 3,
        AgeBand.earlyReader => 4,
      };
  LifeStep? get step => mission == null ? null : steps[stepIndex];
  bool unlocked(LifeMission entry, int savedStars) =>
      _completed.contains(entry.id) ||
      stars + savedStars >= entry.requiredStars;

  void acceptSavedCompletions(Iterable<LifeMissionId> completed) {
    _completed
      ..clear()
      ..addAll(completed);
  }

  bool begin(LifeMission entry, int savedStars) {
    if (!unlocked(entry, savedStars)) return false;
    mission = entry;
    _steps = entry.stepsFor(ageBand);
    _program = entry.isProgram
        ? TechRouteSession(TechRoutePlan.forAge(ageBand,
            debug: entry.technology == TechnologyTheme.debug))
        : null;
    stepIndex = 0;
    feedback = LifeFeedback.ready;
    hinted = false;
    lastChoice = null;
    finished = false;
    return true;
  }

  List<LifeItem> get choices {
    final current = step;
    if (current == null) return const [];
    final options = current.options.take(choiceCount).toList();
    final offset = (stepIndex + mission!.level) % options.length;
    return List.unmodifiable([
      ...options.skip(offset),
      ...options.take(offset),
    ]);
  }

  bool choose(LifeMissionId expected, int index, LifeItem item) {
    if (_program != null ||
        mission?.id != expected ||
        stepIndex != index ||
        finished ||
        feedback == LifeFeedback.correct ||
        !choices.contains(item)) {
      return false;
    }
    final current = step!;
    lastChoice = item;
    feedback =
        current.accepts(item) ? LifeFeedback.correct : LifeFeedback.retry;
    if (item == current.alternative &&
        current.alternateNext != null &&
        stepIndex + 1 < steps.length) {
      _steps = List.unmodifiable([
        ...steps.take(stepIndex + 1),
        current.alternateNext!,
        ...steps.skip(stepIndex + 2),
      ]);
    }
    if (feedback == LifeFeedback.correct && stepIndex + 1 == steps.length) {
      finished = true;
    }
    return true;
  }

  bool runProgram(LifeMissionId expected) {
    final route = _program;
    if (mission?.id != expected || route == null || finished) return false;
    if (!route.run()) return false;
    finished = true;
    feedback = LifeFeedback.correct;
    return true;
  }

  void next() {
    if (finished || feedback != LifeFeedback.correct) return;
    stepIndex++;
    lastChoice = null;
    feedback = LifeFeedback.ready;
    hinted = false;
  }

  void backToMap() {
    mission = null;
    _program = null;
    _steps = const [];
    stepIndex = 0;
    feedback = LifeFeedback.ready;
    hinted = false;
    lastChoice = null;
    finished = false;
  }
}
