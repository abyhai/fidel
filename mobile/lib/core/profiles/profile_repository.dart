import 'child_profile.dart';

abstract interface class ProfileRepository {
  Future<List<ChildProfile>> load();
  Future<void> replaceAll(List<ChildProfile> profiles);
}

/// Test double only. Production storage must be durable and transactional.
final class MemoryProfileRepository implements ProfileRepository {
  List<ChildProfile> _profiles = const [];

  @override
  Future<List<ChildProfile>> load() async => List.unmodifiable(_profiles);

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    if (profiles.length > 8 ||
        profiles.map((profile) => profile.id).toSet().length !=
            profiles.length) {
      throw const FormatException('Invalid profile collection');
    }
    _profiles = List.unmodifiable(profiles);
  }
}
