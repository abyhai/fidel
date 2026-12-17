import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profile serialization round trips', () {
    final profile = ChildProfile(id: 'explorer-1', ageBand: AgeBand.preschool);
    final restored = ChildProfile.fromJson(profile.toJson());
    expect(restored.id, profile.id);
    expect(restored.ageBand, profile.ageBand);
  });

  test('invalid profile replacement preserves previous data', () async {
    final repo = MemoryProfileRepository();
    final profile = ChildProfile(id: 'one', ageBand: AgeBand.toddler);
    await repo.replaceAll([profile]);
    await expectLater(
        repo.replaceAll([profile, profile]), throwsFormatException);
    expect((await repo.load()).single.id, 'one');
  });

  test('invalid age band is rejected', () {
    expect(() => ChildProfile.fromJson({'id': 'one', 'ageBand': 'unknown'}),
        throwsFormatException);
  });
}
