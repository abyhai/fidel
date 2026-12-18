import 'dart:convert';
import '../curriculum/fidel_catalog.dart';
import '../journey/journey_preferences.dart';
import '../learning/durable_evidence.dart';
import '../progress/mastery.dart';
import 'child_profile.dart';

/// Summary backup only: never contains purchases, receipts or detailed sessions.
/// Import is data, not proof of assessed ability or entitlement.
final class LearningArchive {
  LearningArchive._(this.journey, this.mastery, this.summaries);
  static const maximumBytes = 2 * 1024 * 1024;
  final JourneySnapshot journey;
  final Map<String, Map<String, Mastery>> mastery;
  final Map<String, LearnerEvidenceSummary> summaries;

  factory LearningArchive.create(
          JourneySnapshot journey,
          Map<String, Map<String, Mastery>> mastery,
          Map<String, LearnerEvidenceSummary> summaries) =>
      LearningArchive.decode(jsonEncode(_json(journey, mastery, summaries)));

  String encode() => jsonEncode(_json(journey, mastery, summaries));

  static Map<String, Object?> _json(
          JourneySnapshot journey,
          Map<String, Map<String, Mastery>> mastery,
          Map<String, LearnerEvidenceSummary> summaries) =>
      {
        'kind': 'fidel-summary-backup',
        'version': '1',
        'preferences': journey.preferences.toJson(),
        'profiles': journey.profiles
            .map((p) => {
                  ...p.toJson(),
                  'preferences': journey.learnerPreferences[p.id]!.toJson(),
                  'summary': summaries[p.id]!.toJson(),
                  'mastery': (mastery[p.id] ?? {})
                      .entries
                      .map((e) => {
                            'glyph': e.key,
                            'attempts': e.value.attempts,
                            'correct': e.value.correct,
                            'streak': e.value.streak,
                            'dueMs': e.value.dueAt?.millisecondsSinceEpoch,
                          })
                      .toList(),
                })
            .toList(),
      };

  factory LearningArchive.decode(String text) {
    if (text.length > maximumBytes || utf8.encode(text).length > maximumBytes) {
      throw const FormatException('Backup exceeds 2 MiB');
    }
    final root = _object(
        jsonDecode(text), {'kind', 'version', 'preferences', 'profiles'});
    if (root['kind'] != 'fidel-summary-backup' || root['version'] != '1') {
      throw const FormatException('Unsupported backup');
    }
    final rows = root['profiles'];
    if (rows is! List || rows.length > 8) {
      throw const FormatException('Invalid profiles');
    }
    final profiles = <ChildProfile>[];
    final preferences = <String, LearnerPreferences>{};
    final mastery = <String, Map<String, Mastery>>{};
    final summaries = <String, LearnerEvidenceSummary>{};
    final glyphs = FidelCatalog.families.expand((f) => f.orders).toSet();
    for (final raw in rows) {
      final row =
          _object(raw, {'id', 'ageBand', 'preferences', 'mastery', 'summary'});
      final profile =
          ChildProfile.fromJson({'id': row['id'], 'ageBand': row['ageBand']});
      if (preferences.containsKey(profile.id)) {
        throw const FormatException('Duplicate learner');
      }
      final learner = LearnerPreferences.fromJson(_map(row['preferences']));
      final summary = LearnerEvidenceSummary.fromJson(_map(row['summary']));
      if (learner.profileId != profile.id || summary.learnerId != profile.id) {
        throw const FormatException('Backup learner mismatch');
      }
      final records = row['mastery'];
      if (records is! List || records.length > glyphs.length) {
        throw const FormatException('Invalid mastery');
      }
      final targets = <String, Mastery>{};
      for (final raw in records) {
        final record =
            _object(raw, {'glyph', 'attempts', 'correct', 'streak', 'dueMs'});
        final glyph = record['glyph'];
        final attempts = _count(record['attempts']);
        final correct = _count(record['correct']);
        final streak = _count(record['streak']);
        final due = record['dueMs'];
        if (glyph is! String ||
            !glyphs.contains(glyph) ||
            targets.containsKey(glyph) ||
            attempts < 1 ||
            correct > attempts ||
            streak > correct ||
            due is! int ||
            due.abs() > 8640000000000000) {
          throw const FormatException('Invalid mastery values');
        }
        targets[glyph] = Mastery(
            attempts: attempts,
            correct: correct,
            streak: streak,
            dueAt: DateTime.fromMillisecondsSinceEpoch(due, isUtc: true));
      }
      profiles.add(profile);
      preferences[profile.id] = learner;
      summaries[profile.id] = summary;
      mastery[profile.id] = Map.unmodifiable(targets);
    }
    final journey = JourneySnapshot(
        profiles: profiles,
        preferences: AppPreferences.fromJson(_map(root['preferences'])),
        learnerPreferences: preferences);
    return LearningArchive._(
        journey, Map.unmodifiable(mastery), Map.unmodifiable(summaries));
  }
  static int _count(Object? value) {
    if (value is! num ||
        !value.isFinite ||
        value != value.truncateToDouble() ||
        value < 0 ||
        value > 9007199254740991) {
      throw const FormatException('Invalid count');
    }
    return value.toInt();
  }

  static Map<String, Object?> _map(Object? value) {
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw const FormatException('Invalid object');
    }
    return Map<String, Object?>.from(value);
  }

  static Map<String, Object?> _object(Object? value, Set<String> keys) {
    final map = _map(value);
    if (map.length != keys.length || !map.keys.every(keys.contains)) {
      throw const FormatException('Unsupported fields');
    }
    return map;
  }
}

abstract interface class LearningArchiveRepository {
  Future<LearningArchive> exportArchive();
  Future<List<DurableEvidenceSession>> retainedSessions(String learnerId);

  /// Atomically replaces learners, creates fresh incarnations and drops detail.
  Future<void> restoreArchive(LearningArchive archive);
}
