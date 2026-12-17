import '../profiles/child_profile.dart';
import '../games/framework/game_configuration.dart';

class PracticePlan {
  PracticePlan(this.ageBand, Iterable<String> due)
      : due = List.unmodifiable(due.toSet());
  final AgeBand ageBand;
  final List<String> due;
  int get choices => MatchingDefaults(ageBand).choices;
  int get length => MatchingDefaults(ageBand).length;
}
