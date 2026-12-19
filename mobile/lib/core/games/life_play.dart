import '../profiles/child_profile.dart';

/// Informal, picture-led play. These are not assessed curriculum items.
enum LifeWorld { kitchen, kindness, technology }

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
}

final class LifeStep {
  const LifeStep(this.prompt, this.options);
  final String prompt;
  // The first item is correct; display order is determined by the session.
  final List<LifeItem> options;
  LifeItem get correct => options.first;
}

final class LifeMission {
  const LifeMission(this.id, this.world, this.level, this.steps);
  final LifeMissionId id;
  final LifeWorld world;
  final int level;
  final List<LifeStep> steps;
  int get requiredStars => (level - 1) * 3;
  String get titleKey => 'life.mission.${id.name}';
  String get resultKey => 'life.result.${id.name}';
}

const lifeMissions = [
  LifeMission(LifeMissionId.breakfast, LifeWorld.kitchen, 1, [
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
  ]),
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
  LifeMission(LifeMissionId.lunch, LifeWorld.kitchen, 2, [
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
  ]),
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
  LifeMission(LifeMissionId.dinner, LifeWorld.kitchen, 3, [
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
  ]),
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
];

enum LifeFeedback { ready, retry, correct }

/// Route-local challenge state. Stars reflect only acknowledged saved
/// completions, never a final answer awaiting a storage commit.
final class LifePlaySession {
  LifePlaySession(this.ageBand);
  final AgeBand ageBand;
  final Set<LifeMissionId> _completed = {};
  LifeMission? mission;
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
  LifeStep? get step => mission?.steps[stepIndex];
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
    stepIndex = 0;
    feedback = LifeFeedback.ready;
    hinted = false;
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
    if (mission?.id != expected ||
        stepIndex != index ||
        finished ||
        feedback == LifeFeedback.correct ||
        !choices.contains(item)) {
      return false;
    }
    feedback =
        item == step!.correct ? LifeFeedback.correct : LifeFeedback.retry;
    if (feedback == LifeFeedback.correct &&
        stepIndex + 1 == mission!.steps.length) {
      finished = true;
    }
    return true;
  }

  void next() {
    if (finished || feedback != LifeFeedback.correct) return;
    stepIndex++;
    feedback = LifeFeedback.ready;
    hinted = false;
  }

  void backToMap() {
    mission = null;
    stepIndex = 0;
    feedback = LifeFeedback.ready;
    hinted = false;
    finished = false;
  }
}
