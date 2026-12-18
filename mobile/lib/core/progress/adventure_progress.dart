import '../learning/learning_evidence.dart';
import '../profiles/child_profile.dart';

const adventureRulesVersion = 'adventure.1';

/// Only the current UTC day's aggregate completions; no dated quest history.
final class AdventureDayProgress {
  AdventureDayProgress(
      {this.day, Map<LearningActivityKind, int> completed = const {}})
      : completed = Map.unmodifiable(completed) {
    if ((day != null && (day! < 0 || day! > 100000000)) ||
        (day == null && completed.isNotEmpty) ||
        completed.entries.any((e) =>
            e.key == LearningActivityKind.exploration ||
            e.value < 1 ||
            e.value > 9007199254740991)) {
      throw const FormatException('Invalid daily adventure progress');
    }
  }
  final int? day;
  final Map<LearningActivityKind, int> completed;
  static int utcDay(DateTime now) =>
      now.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  AdventureDayProgress record(
      SessionCompletion completion, LearningActivity activity) {
    if (activity.skill == null) {
      throw const FormatException('Exploration earns no completion');
    }
    final nextDay = utcDay(completion.completedAt);
    if (day != null && nextDay < day!) return this;
    final counts =
        nextDay == day ? {...completed} : <LearningActivityKind, int>{};
    counts[activity.kind] = (counts[activity.kind] ?? 0) + 1;
    return AdventureDayProgress(day: nextDay, completed: counts);
  }

  int count(LearningActivityKind kind, DateTime now) =>
      utcDay(now) == day ? completed[kind] ?? 0 : 0;
  Map<String, Object?> toJson() => {
        'schemaVersion': '1',
        'rulesVersion': adventureRulesVersion,
        'day': day,
        'completed': {
          for (final entry in completed.entries) entry.key.name: entry.value
        }
      };
  factory AdventureDayProgress.fromJson(Map<String, Object?> json) {
    const keys = {'schemaVersion', 'rulesVersion', 'day', 'completed'};
    if (json.length != keys.length ||
        !json.keys.every(keys.contains) ||
        json['schemaVersion'] != '1' ||
        json['rulesVersion'] != adventureRulesVersion ||
        json['completed'] is! Map) {
      throw const FormatException('Unsupported adventure progress');
    }
    int integral(Object? value) {
      if (value is! num ||
          !value.isFinite ||
          value < 0 ||
          value > 9007199254740991 ||
          value.truncateToDouble() != value) {
        throw const FormatException('Invalid adventure counter');
      }
      return value.toInt();
    }

    final counts = <LearningActivityKind, int>{};
    for (final entry in (json['completed'] as Map).entries) {
      final kind = LearningActivityKind.values
          .where((k) => k.name == entry.key)
          .firstOrNull;
      if (kind == null) {
        throw const FormatException('Unknown adventure activity');
      }
      counts[kind] = integral(entry.value);
    }
    return AdventureDayProgress(
        day: json['day'] == null ? null : integral(json['day']),
        completed: counts);
  }
}

final class AdventureQuest {
  const AdventureQuest(this.activity, this.completed);
  final LearningActivityKind activity;
  final bool completed;
}

/// Rewards effort/completion, including assisted completion, never proficiency.
final class AdventureRewards {
  AdventureRewards(Map<LearningActivityKind, int> completions)
      : completions = Map.unmodifiable(completions),
        stars = completions.values.fold(0, (sum, n) => sum + n) {
    if (stars < 0 ||
        stars > 9007199254740991 ||
        completions.entries.any(
            (e) => e.value < 0 || e.key == LearningActivityKind.exploration)) {
      throw const FormatException('Invalid adventure totals');
    }
  }
  final Map<LearningActivityKind, int> completions;
  final int stars;
  static const thresholds = [1, 3, 5, 10];
  static const collectibleIds = [
    'highland-leaf',
    'market-sun',
    'forest-book',
    'island-sparkle'
  ];
  List<String> get collectibles => List.unmodifiable([
        for (var i = 0; i < thresholds.length; i++)
          if (stars >= thresholds[i]) collectibleIds[i],
      ]);
  int get visitedWorlds => [
        completions[LearningActivityKind.familyTrain] ?? 0,
        (completions[LearningActivityKind.detective] ?? 0) +
            (completions[LearningActivityKind.personalizedPractice] ?? 0),
        completions[LearningActivityKind.wordBuilder] ?? 0,
      ].where((n) => n > 0).length;
  List<String> get badges => List.unmodifiable([
        if (stars > 0) 'first-adventure',
        if (visitedWorlds == 3) 'three-world-explorer',
        if (stars >= 10) 'returning-explorer',
      ]);

  static List<AdventureQuest> quests(
      AgeBand age, AdventureDayProgress progress, DateTime now) {
    final kinds = switch (age) {
      AgeBand.toddler => [LearningActivityKind.personalizedPractice],
      AgeBand.preschool => [
          LearningActivityKind.personalizedPractice,
          LearningActivityKind.familyTrain
        ],
      AgeBand.earlyReader => [
          LearningActivityKind.personalizedPractice,
          LearningActivityKind.familyTrain,
          LearningActivityKind.wordBuilder
        ],
    };
    return List.unmodifiable(
        kinds.map((k) => AdventureQuest(k, progress.count(k, now) > 0)));
  }
}
