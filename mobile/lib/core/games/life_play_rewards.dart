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

/// Version 1 retains the original nine IDs; version 2 adds the kitchen pack.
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
        'version': completed.every(_originalMissions.contains) ? '1' : '2',
        'completed': [
          for (final id in LifeMissionId.values)
            if (completed.contains(id)) id.name,
        ],
      };

  factory LifePlayRewards.fromJson(Map<String, Object?> json) {
    final values = json['completed'];
    final version = json['version'];
    if (json.length != 2 ||
        (version != '1' && version != '2') ||
        values is! List ||
        values.length >
            (version == '1'
                ? _originalMissions.length
                : LifeMissionId.values.length)) {
      throw const FormatException('Unsupported life play rewards');
    }
    final ids = <LifeMissionId>{};
    for (final value in values) {
      final id =
          LifeMissionId.values.where((id) => id.name == value).firstOrNull;
      if (id == null ||
          (version == '1' && !_originalMissions.contains(id)) ||
          !ids.add(id)) {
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
