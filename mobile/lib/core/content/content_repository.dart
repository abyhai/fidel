import 'content_entry.dart';
import 'content_json.dart';
import 'content_package.dart';

/// A single transactional value in a separate content database. Mutations run
/// inside the adapter's transaction, including validation of the previous value.
abstract interface class ContentStorage {
  Future<String?> read();
  Future<void> update(String Function(String? current) change);
  void close();
}

final class ContentSelection {
  const ContentSelection(this.active,
      {this.recovered = false, this.canRollback = false});
  final ContentPackage? active;
  final bool recovered;
  final bool canRollback;
}

/// This runtime consumes reviewed lesson selections for the existing visual
/// matching engine. Other authored kinds require their own reviewed consumers;
/// unsupported packages are rejected explicitly, never partially activated.
void requireLessonRuntime(ContentPackage package) {
  package.requireApprovedActivation();
  if (package.approvedLessons.isEmpty) {
    throw const FormatException('Package has no reviewed lessons');
  }
  for (final entry in package.entries.values) {
    if (!{ContentKind.reference, ContentKind.lesson, ContentKind.gameConfig}
        .contains(entry.kind)) {
      throw const FormatException(
          'Package needs a content consumer not yet available');
    }
    if (entry.kind == ContentKind.gameConfig &&
        entry.data['task'] != 'visualMatching') {
      throw const FormatException('Package needs an unavailable game consumer');
    }
    if (entry.kind == ContentKind.lesson &&
        contentIds(entry.data['prerequisites']).isNotEmpty) {
      throw const FormatException(
          'Lesson prerequisite consumer is not yet available');
    }
  }
}

final class ContentRepository {
  ContentRepository(this.storage);
  final ContentStorage storage;

  Future<ContentSelection> load() async {
    final raw = await storage.read();
    if (raw == null) return const ContentSelection(null);
    final state = _State.decode(raw);
    ContentPackage? valid(Object? value) {
      try {
        if (value is! String) return null;
        final package = ContentPackage.decode(value);
        requireLessonRuntime(package);
        if (state.identities[package.identity] != package.contentHash) {
          return null;
        }
        return package;
      } on FormatException {
        return null;
      }
    }

    final active = valid(state.active);
    final previous = valid(state.previous);
    if (active != null) {
      return ContentSelection(active, canRollback: previous != null);
    }
    // Preserve the damaged value for diagnosis until an explicit mutation. A
    // valid previous snapshot remains usable offline; otherwise use bundled data.
    return ContentSelection(previous,
        recovered: true, canRollback: previous != null);
  }

  Future<void> activate(String source) async {
    final package = ContentPackage.decode(source);
    requireLessonRuntime(package);
    final encoded = package.encode();
    // Normalizing review timestamps can change encoded size. Reject before
    // writing if the canonical snapshot would exceed the same import limit.
    ContentPackage.decode(encoded);
    await storage.update((raw) {
      final state = raw == null ? _State.empty() : _State.decode(raw);
      final known = state.identities[package.identity];
      if (known != null && known != package.contentHash) {
        throw const FormatException(
            'Package version already names different content');
      }
      final high = state.versions[package.id] ?? 0;
      if (package.version < high) {
        throw const FormatException(
            'Use explicit rollback for an older package');
      }
      if (state.active == encoded) return state.encode();
      if (known == null && state.identities.length >= 128) {
        throw const FormatException('Content version history is full');
      }
      if (!state.versions.containsKey(package.id) &&
          state.versions.length >= 16) {
        throw const FormatException('Content package history is full');
      }
      // Never retain a corrupt active snapshot as the only rollback option.
      final previous = _validated(state.active) ?? _validated(state.previous);
      return _State(encoded, previous, {
        ...state.identities,
        package.identity: package.contentHash,
      }, {
        ...state.versions,
        package.id: package.version
      }).encode();
    });
  }

  Future<void> rollback() => storage.update((raw) {
        if (raw == null) {
          throw const FormatException('No previous content package');
        }
        final state = _State.decode(raw);
        final previous = _validated(state.previous);
        if (previous == null) {
          throw const FormatException('No valid previous package');
        }
        final package = ContentPackage.decode(previous);
        if (state.identities[package.identity] != package.contentHash) {
          throw const FormatException('Previous content identity differs');
        }
        return _State(previous, _validated(state.active), state.identities,
                state.versions)
            .encode();
      });

  static String? _validated(String? raw) {
    if (raw == null) return null;
    try {
      final package = ContentPackage.decode(raw);
      requireLessonRuntime(package);
      return package.encode();
    } on FormatException {
      return null;
    }
  }

  void close() => storage.close();
}

final class _State {
  _State(this.active, this.previous, this.identities, this.versions);
  factory _State.empty() => _State(null, null, {}, {});
  final String? active, previous;
  final Map<String, String> identities;
  final Map<String, int> versions;
  factory _State.decode(String raw) {
    final map = contentObject(
        decodeContentJson(raw, maximumBytes: 20 * 1024 * 1024),
        {'schemaVersion', 'active', 'previous', 'identities', 'versions'});
    if (map['schemaVersion'] != '1') {
      throw const FormatException('Unsupported content storage');
    }
    String? payload(String key) {
      final value = map[key];
      if (value != null &&
          (value is! String || value.length > ContentPackage.maximumBytes)) {
        throw const FormatException('Invalid stored package');
      }
      return value as String?;
    }

    final ids = contentObject(map['identities']);
    final versions = contentObject(map['versions']);
    if (ids.length > 128 || versions.length > 16) {
      throw const FormatException('Content history exceeds limits');
    }
    final hashes = <String, String>{};
    for (final record in ids.entries) {
      final id = contentIdentifier(record.key);
      final hash = contentText(record.value, maximum: 64);
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) {
        throw const FormatException('Invalid content digest');
      }
      hashes[id] = hash;
    }
    return _State(payload('active'), payload('previous'), hashes, {
      for (final entry in versions.entries)
        contentIdentifier(entry.key): contentInteger(entry.value, minimum: 1),
    });
  }
  String encode() => canonicalContentJson({
        'schemaVersion': '1',
        'active': active,
        'previous': previous,
        'identities': identities,
        'versions': versions,
      });
}
