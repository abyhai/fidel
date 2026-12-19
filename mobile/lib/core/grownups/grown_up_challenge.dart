import 'dart:math';

/// Friction for adult controls, never authentication or verified parental consent.
final class GrownUpChallenge {
  const GrownUpChallenge(this.left, this.right, this.answers);
  final int left, right;
  final List<int> answers;
  int get solution => left + right;
  factory GrownUpChallenge.generate(Random random) {
    final left = 11 + random.nextInt(19);
    final right = 3 + random.nextInt(14);
    final solution = left + right;
    final answers = [solution - 2, solution, solution + 3]..shuffle(random);
    return GrownUpChallenge(left, right, List.unmodifiable(answers));
  }
}
