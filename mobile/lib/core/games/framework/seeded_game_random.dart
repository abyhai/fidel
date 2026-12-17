import 'dart:math';

/// A specified, reproducible source for engine factories and cross-platform
/// fixtures. Seeds are launch inputs, never learner identifiers or stored data.
/// Park-Miller products stay below 2^53, so VM and JavaScript use exact integers.
final class SeededGameRandom implements Random {
  SeededGameRandom(int seed) : _state = seed + 1 {
    if (seed < 0 || seed >= _range) {
      throw ArgumentError.value(seed, 'seed', 'Expected 0..2147483645');
    }
  }
  static const algorithm = 'park-miller-game-1';
  static const _modulus = 2147483647;
  static const _range = _modulus - 1;
  int _state;

  int _sample() {
    _state = (_state * 16807) % _modulus;
    return _state - 1;
  }

  @override
  int nextInt(int max) {
    if (max < 1 || max > _range) {
      throw RangeError.range(max, 1, _range, 'max');
    }
    final limit = _range - _range % max;
    var value = _sample();
    while (value >= limit) {
      value = _sample();
    }
    return value % max;
  }

  @override
  bool nextBool() => nextInt(2) == 0;

  @override
  double nextDouble() =>
      (nextInt(1 << 26) * 134217728.0 + nextInt(1 << 27)) / 9007199254740992.0;
}
