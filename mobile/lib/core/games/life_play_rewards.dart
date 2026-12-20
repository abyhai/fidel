import '../profiles/child_profile.dart';
import 'life_play.dart';

/// Versioned, bounded participation summary: one flag per stable mission ID.
const _originalMissions = {
  LifeMissionId.breakfast,
  LifeMissionId.lunch,
  LifeMissionId.dinner,
  LifeMissionId.greetings,
  LifeMissionId.sharing,
  LifeMissionId.empathy,
  LifeMissionId.devices,
  LifeMissionId.robot,
  LifeMissionId.safety,
};

const _kitchenMissions = {
  ..._originalMissions,
  LifeMissionId.yogurtbowl,
  LifeMissionId.avocadotoast,
  LifeMissionId.pastalunch,
  LifeMissionId.chickpealunch,
  LifeMissionId.potatopeas,
  LifeMissionId.lentilrice,
};

const _kindnessMissions = {
  ..._kitchenMissions,
  LifeMissionId.feelings,
  LifeMissionId.tidy,
  LifeMissionId.turntaking,
  LifeMissionId.boundaries,
  LifeMissionId.inclusion,
  LifeMissionId.repair,
};

const _technologyMissions = {
  ..._kindnessMissions,
  LifeMissionId.computerbuilder,
  LifeMissionId.inputoutput,
  LifeMissionId.patternlab,
  LifeMissionId.robotroute,
  LifeMissionId.debugrobot,
  LifeMissionId.smartchoices,
};

/// Version 1 retains the original nine IDs; version 2 adds the kitchen pack.
/// Version 3 adds six kindness scenes; version 4 adds six tech projects.
/// Version 5 adds six language collections.
/// No answers, dates, history, profile names or assessed skills are stored here.
final class LifePlayRewards {
  LifePlayRewards([Iterable<LifeMissionId> completed = const []])
      : completed = Set.unmodifiable(completed);

  final Set<LifeMissionId> completed;
  int get stars => completed.length;

  bool unlocked(LifeMissionId id, int fidelStars) =>
      completed.contains(id) ||
      stars + fidelStars >=
          lifeMissions.firstWhere((mission) => mission.id == id).requiredStars;

  LifePlayRewards complete(LifeMissionId id, int fidelStars) {
    if (completed.contains(id)) return this;
    if (!unlocked(id, fidelStars)) {
      throw StateError('Life play mission is locked');
    }
    return LifePlayRewards({...completed, id});
  }

  Map<String, Object> toJson() => {
        'version': completed.every(_originalMissions.contains)
            ? '1'
            : completed.every(_kitchenMissions.contains)
                ? '2'
                : completed.every(_kindnessMissions.contains)
                    ? '3'
                    : completed.every(_technologyMissions.contains)
                        ? '4'
                        : '5',
        'completed': [
          for (final id in LifeMissionId.values)
            if (completed.contains(id)) id.name,
        ],
      };

  factory LifePlayRewards.fromJson(Map<String, Object?> json) {
    final values = json['completed'];
    final version = json['version'];
    final allowed = switch (version) {
      '1' => _originalMissions,
      '2' => _kitchenMissions,
      '3' => _kindnessMissions,
      '4' => _technologyMissions,
      '5' => LifeMissionId.values.toSet(),
      _ => null,
    };
    if (json.length != 2 ||
        allowed == null ||
        values is! List ||
        values.length > allowed.length) {
      throw const FormatException('Unsupported life play rewards');
    }
    final ids = <LifeMissionId>{};
    for (final value in values) {
      final id =
          LifeMissionId.values.where((id) => id.name == value).firstOrNull;
      if (id == null || !allowed.contains(id) || !ids.add(id)) {
        throw const FormatException('Unknown or duplicate life play mission');
      }
    }
    return LifePlayRewards(ids);
  }
}

/// Bound to the repository's existing learner incarnation, not just an ID.
/// Kept in memory; never exported as additional child data.
typedef LifePlayRewardBinding = ({
  String learnerId,
  String databaseNonce,
  int generation,
  AgeBand ageBand,
});

final class LifePlayRewardSnapshot {
  const LifePlayRewardSnapshot(this.binding, this.rewards, this.fidelStars);
  final LifePlayRewardBinding binding;
  final LifePlayRewards rewards;
  final int fidelStars;
}

/// Separate from assessed learning evidence. Writes are idempotent and must
/// verify the active learner, incarnation and authoritative unlock threshold.
abstract interface class LifePlayRewardRepository {
  Future<LifePlayRewardSnapshot> loadLifePlayRewards(String learnerId);
  Future<LifePlayRewardSnapshot> completeLifePlayMission(
      LifePlayRewardBinding binding, LifeMissionId missionId);
}
