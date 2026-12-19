part of 'life_play.dart';

enum TechnologyTheme { assembly, roles, patterns, route, debug, citizenship }

const technologyMissions = [
  LifeMission(
      LifeMissionId.computerbuilder,
      LifeWorld.technology,
      1,
      [
        LifeStep('life.tech.build1', [
          LifeItem.screen,
          LifeItem.mouse,
          LifeItem.speaker,
          LifeItem.keyboard
        ]),
        LifeStep('life.tech.build2', [
          LifeItem.keyboard,
          LifeItem.speaker,
          LifeItem.mouse,
          LifeItem.screen
        ]),
        LifeStep('life.tech.build3', [
          LifeItem.mouse,
          LifeItem.screen,
          LifeItem.keyboard,
          LifeItem.speaker
        ]),
      ],
      technology: TechnologyTheme.assembly,
      olderStep: LifeStep('life.tech.build4', [
        LifeItem.speaker,
        LifeItem.mouse,
        LifeItem.keyboard,
        LifeItem.screen
      ])),
  LifeMission(
      LifeMissionId.inputoutput,
      LifeWorld.technology,
      1,
      [
        LifeStep('life.tech.role1', [
          LifeItem.keyboard,
          LifeItem.speaker,
          LifeItem.screen,
          LifeItem.storage
        ]),
        LifeStep('life.tech.role2', [
          LifeItem.speaker,
          LifeItem.mouse,
          LifeItem.keyboard,
          LifeItem.storage
        ]),
        LifeStep('life.tech.role3', [
          LifeItem.storage,
          LifeItem.screen,
          LifeItem.speaker,
          LifeItem.mouse
        ]),
      ],
      technology: TechnologyTheme.roles,
      olderStep: LifeStep('life.tech.role4', [
        LifeItem.processor,
        LifeItem.screen,
        LifeItem.mouse,
        LifeItem.speaker
      ])),
  LifeMission(
      LifeMissionId.patternlab,
      LifeWorld.technology,
      2,
      [
        LifeStep('life.tech.pattern', [
          LifeItem.circle,
          LifeItem.square,
          LifeItem.triangle,
          LifeItem.diamond
        ]),
        LifeStep('life.tech.pattern', [
          LifeItem.triangle,
          LifeItem.circle,
          LifeItem.square,
          LifeItem.diamond
        ]),
        LifeStep('life.tech.pattern', [
          LifeItem.square,
          LifeItem.triangle,
          LifeItem.diamond,
          LifeItem.circle
        ]),
      ],
      technology: TechnologyTheme.patterns,
      olderStep: LifeStep('life.tech.pattern', [
        LifeItem.diamond,
        LifeItem.triangle,
        LifeItem.circle,
        LifeItem.square
      ])),
  LifeMission(LifeMissionId.robotroute, LifeWorld.technology, 2, [],
      technology: TechnologyTheme.route),
  LifeMission(LifeMissionId.debugrobot, LifeWorld.technology, 3, [],
      technology: TechnologyTheme.debug),
  LifeMission(
      LifeMissionId.smartchoices,
      LifeWorld.technology,
      3,
      [
        LifeStep('life.tech.safe1', [
          LifeItem.askadult,
          LifeItem.click,
          LifeItem.tellname,
          LifeItem.ignore
        ]),
        LifeStep('life.tech.safe2', [
          LifeItem.close,
          LifeItem.tellname,
          LifeItem.click,
          LifeItem.ignore
        ]),
        LifeStep('life.tech.safe3', [
          LifeItem.takebreak,
          LifeItem.shout,
          LifeItem.click,
          LifeItem.tellname
        ]),
      ],
      technology: TechnologyTheme.citizenship,
      olderStep: LifeStep('life.tech.safe4', [
        LifeItem.askfirst,
        LifeItem.click,
        LifeItem.tellname,
        LifeItem.ignore
      ])),
];

const techDirections = [
  LifeItem.up,
  LifeItem.right,
  LifeItem.down,
  LifeItem.left
];

/// The simulated grid is local play, not a device or network instruction.
final class TechRoutePlan {
  const TechRoutePlan._(this.size, this.start, this.goal, this.blocked,
      this.solution, this.debug, this.commands);
  final int size;
  final int start;
  final int goal;
  final Set<int> blocked;
  final List<LifeItem> solution;
  final bool debug;
  final List<LifeItem> commands;

  static TechRoutePlan forAge(AgeBand age, {required bool debug}) {
    return switch ((age, debug)) {
      (AgeBand.toddler, false) => const TechRoutePlan._(3, 6, 4, {},
          [LifeItem.right, LifeItem.up], false, [LifeItem.up, LifeItem.right]),
      (AgeBand.toddler, true) => const TechRoutePlan._(3, 8, 4, {},
          [LifeItem.left, LifeItem.up], true, [LifeItem.up, LifeItem.left]),
      (AgeBand.preschool, false) => const TechRoutePlan._(3, 6, 5, {3},
          [LifeItem.right, LifeItem.up, LifeItem.right], false, techDirections),
      (AgeBand.preschool, true) => const TechRoutePlan._(3, 8, 3, {5},
          [LifeItem.left, LifeItem.up, LifeItem.left], true, techDirections),
      (AgeBand.earlyReader, false) => const TechRoutePlan._(
          4,
          12,
          6,
          {13, 9},
          [LifeItem.up, LifeItem.up, LifeItem.right, LifeItem.right],
          false,
          techDirections),
      (AgeBand.earlyReader, true) => const TechRoutePlan._(
          4,
          15,
          5,
          {14, 10},
          [LifeItem.up, LifeItem.up, LifeItem.left, LifeItem.left],
          true,
          techDirections),
    };
  }

  List<LifeStep> get steps => List.unmodifiable([
        for (final command in solution)
          LifeStep('life.tech.route_instruction',
              [command, ...techDirections.where((item) => item != command)]),
      ]);
}

enum TechRouteResult { ready, incomplete, blocked, outside, success }

/// Bounded, editable list of commands. Running starts from the same initial
/// cell every time. The terminal cell, not the author solution, decides success.
final class TechRouteSession {
  TechRouteSession(this.plan) : position = plan.start {
    if (plan.debug) {
      _commands.addAll(List.filled(plan.solution.length, plan.commands.first));
    }
  }
  final TechRoutePlan plan;
  final List<LifeItem> _commands = [];
  List<LifeItem> get commands => List.unmodifiable(_commands);
  int position;
  TechRouteResult result = TechRouteResult.ready;
  bool get full => _commands.length >= plan.solution.length;
  bool get solved => result == TechRouteResult.success;

  void _resetPreview() {
    position = plan.start;
    result = TechRouteResult.ready;
  }

  void add(LifeItem item) {
    if (solved || full || !plan.commands.contains(item)) return;
    _commands.add(item);
    _resetPreview();
  }

  void undo() {
    if (solved || _commands.isEmpty) return;
    _commands.removeLast();
    _resetPreview();
  }

  void clear() {
    if (solved) return;
    _commands.clear();
    _resetPreview();
  }

  bool run() {
    if (solved) return true;
    position = plan.start;
    for (final command in _commands) {
      final (dx, dy) = switch (command) {
        LifeItem.up => (0, -1),
        LifeItem.right => (1, 0),
        LifeItem.down => (0, 1),
        LifeItem.left => (-1, 0),
        _ => (0, 0),
      };
      final x = position % plan.size + dx;
      final y = position ~/ plan.size + dy;
      if (x < 0 || y < 0 || x >= plan.size || y >= plan.size) {
        result = TechRouteResult.outside;
        return false;
      }
      final next = y * plan.size + x;
      if (plan.blocked.contains(next)) {
        result = TechRouteResult.blocked;
        return false;
      }
      position = next;
    }
    result = position == plan.goal
        ? TechRouteResult.success
        : TechRouteResult.incomplete;
    return solved;
  }
}
