import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/progress/weekly_learning.dart';
import 'package:flutter_test/flutter_test.dart';
import 'durable_evidence_test.dart' as f;

void main() {
  test(
      'weekly observations separate assistance, exclude future/expired windows and reject mixed learners',
      () {
    var session = f.fresh();
    void apply(DurableEvidenceCommand command) {
      session = reduceEvidenceCommand(session, command).next;
    }

    apply(f.begin(session));
    apply(f.hint(session));
    apply(f.answer(session, false));
    apply(f.answer(session, true));
    apply(f.finish(session));
    final week = WeeklyLearning([session], 'learnerA', f.instant);
    expect(week.attempts, 2);
    expect(week.independentCorrect, 0);
    expect(week.assistedCorrect, 1);
    expect(week.incorrect, 1);
    expect(week.completed, 1);
    expect(
        WeeklyLearning([session], 'learnerA',
                f.instant.subtract(const Duration(seconds: 1)))
            .attempts,
        0);
    expect(
        WeeklyLearning(
                [session], 'learnerA', f.instant.add(const Duration(days: 8)))
            .completed,
        0);
    expect(WeeklyLearning([], 'learnerA', f.instant).attempts, 0);
    expect(() => WeeklyLearning([session], 'other', f.instant),
        throwsArgumentError);
  });
}
