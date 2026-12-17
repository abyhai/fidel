import '../profiles/child_profile.dart';

class PracticePlan {
  PracticePlan(this.ageBand, Iterable<String> due)
      : due = List.unmodifiable(due.toSet());
  final AgeBand ageBand;
  final List<String> due;
  int get choices => switch (ageBand) {
        AgeBand.toddler => 2,
        AgeBand.preschool => 3,
        AgeBand.earlyReader => 4,
      };
  int get length => switch (ageBand) {
        AgeBand.toddler => 3,
        AgeBand.preschool => 5,
        AgeBand.earlyReader => 7,
      };
}
