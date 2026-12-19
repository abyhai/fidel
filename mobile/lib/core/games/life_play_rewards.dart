import '../profiles/child_profile.dart';
import 'life_play.dart';

/// Versioned, bounded participation summary: one flag per original mission ID.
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
        'version': '1',
        'completed': [
          for (final id in LifeMissionId.values)
            if (completed.contains(id)) id.name,
        ],
      };

  factory LifePlayRewards.fromJson(Map<String, Object?> json) {
    final values = json['completed'];
    if (json.length != 2 ||
        json['version'] != '1' ||
        values is! List ||
        values.length > LifeMissionId.values.length) {
      throw const FormatException('Unsupported life play rewards');
    }
    final ids = <LifeMissionId>{};
    for (final value in values) {
      final id =
          LifeMissionId.values.where((id) => id.name == value).firstOrNull;
      if (id == null || !ids.add(id)) {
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
