import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fixed Park-Miller vector is identical on VM and JavaScript', () {
    final random = SeededGameRandom(0);
    expect(List.generate(6, (_) => random.nextInt(2147483646)), [
      16806,
      282475248,
      1622650072,
      984943657,
      1144108929,
      470211271,
    ]);
    expect(SeededGameRandom.algorithm, 'park-miller-game-1');
  });

  test('equal seeds repeat while distinct seeds produce different streams', () {
    List<int> trace(int seed) {
      final random = SeededGameRandom(seed);
      return List.generate(100, (_) => random.nextInt(231));
    }

    expect(trace(42), trace(42));
    expect(trace(42), isNot(trace(43)));
  });

  test('bounded samples, booleans and doubles stay in their documented ranges',
      () {
    final random = SeededGameRandom(2147483645);
    final booleans = <bool>{};
    for (var index = 0; index < 1000; index++) {
      expect(random.nextInt(1), 0);
      expect(random.nextInt(17), inInclusiveRange(0, 16));
      expect(random.nextDouble(), allOf(greaterThanOrEqualTo(0), lessThan(1)));
      booleans.add(random.nextBool());
    }
    expect(booleans, {false, true});
  });

  test('invalid seeds and bounds fail before producing a stream', () {
    for (final seed in [-1, 2147483646, 9007199254740992]) {
      expect(() => SeededGameRandom(seed), throwsArgumentError);
    }
    final random = SeededGameRandom(0);
    for (final max in [-1, 0, 2147483647]) {
      expect(() => random.nextInt(max), throwsRangeError);
    }
  });
}
