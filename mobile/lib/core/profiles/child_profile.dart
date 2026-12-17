enum AgeBand { toddler, preschool, earlyReader }

final class ChildProfile {
  ChildProfile({required this.id, required this.ageBand}) {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(id)) {
      throw const FormatException('Invalid profile identifier');
    }
  }

  final String id;
  final AgeBand ageBand;

  Map<String, Object> toJson() => {'id': id, 'ageBand': ageBand.name};

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final age = json['ageBand'];
    if (id is! String || age is! String) {
      throw const FormatException('Invalid profile');
    }
    final matches = AgeBand.values.where((band) => band.name == age);
    if (matches.isEmpty) throw const FormatException('Invalid age band');
    return ChildProfile(id: id, ageBand: matches.first);
  }
}
