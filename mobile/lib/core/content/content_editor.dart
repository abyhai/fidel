import 'dart:convert';
import '../curriculum/versioned_fidel_catalog.dart';
import 'content_entry.dart';
import 'content_json.dart';
import 'content_package.dart';

final class ContentEditResult {
  const ContentEditResult(this.text, {this.writes = true});
  final String text;
  final bool writes;
}

/// Pure commands shared by the local CLI and tests. Every edit revalidates the
/// whole package. Publication review never survives a package change.
abstract final class ContentEditor {
  static ContentEditResult run(String command, String? input,
      {Map<String, String> options = const {}, String? draftId}) {
    final opts = Map<String, String>.of(options);
    String take(String key) {
      final result = opts.remove(key);
      if (result == null) throw FormatException('Missing --$key');
      return result;
    }

    void complete() {
      if (opts.isNotEmpty) throw const FormatException('Unknown options');
    }

    if (command == 'draft') {
      final body = <String, Object?>{
        'kind': 'fidel-content-package',
        'schemaVersion': '1',
        'packageId': draftId,
        'version': 1,
        'baseVersion': VersionedFidelCatalog.currentVersion,
        'minimumAppVersion': contentAppVersion,
        'engineVersion': contentEngineVersion,
        'provenance': [
          {
            'id': take('source-id'),
            'reference': take('source'),
            'revision': take('revision')
          }
        ],
        'entries': <Object?>[],
        'review': {'status': 'draft'},
      };
      complete();
      return ContentEditResult(ContentPackage.fromJson(body).encode());
    }
    if (input == null) throw const FormatException('Missing package');
    final package = ContentPackage.decode(input);
    final body = package.toJson();
    final entries = package.entries.values.map((e) => e.toJson()).toList();
    body['entries'] = entries;
    switch (command) {
      case 'preview':
      case 'review':
        complete();
        return ContentEditResult(
            const JsonEncoder.withIndent('  ').convert({
              'identity': package.identity,
              'status': package.review.state.name,
              'contentHash': package.contentHash,
              'minimumAppVersion': package.minimumAppVersion,
              'engineVersion': package.engineVersion,
              'records': [
                for (final entry in package.entries.values)
                  {
                    'id': entry.id,
                    'kind': entry.kind.name,
                    'status': entry.review.state.name,
                    'contentHash': entry.contentHash,
                    if (command == 'review') 'content': entry.toJson(),
                  }
              ],
            }),
            writes: false);
      case 'import':
        package.requireCompatible();
        complete();
        return ContentEditResult(package.encode());
      case 'export':
        complete();
        return ContentEditResult(package.encode());
      case 'rollback':
        final previous = ContentPackage.decode(take('previous-json'));
        package.requireApprovedActivation();
        previous.requireApprovedActivation();
        if (previous.id != package.id || previous.version >= package.version) {
          throw const FormatException(
              'Rollback requires an earlier reviewed snapshot of the same package');
        }
        complete();
        return ContentEditResult(previous.encode());
      case 'version':
        final version = int.tryParse(take('number'));
        if (version == null || version <= package.version) {
          throw const FormatException('Version must increase');
        }
        body['version'] = version;
        body['review'] = {'status': 'draft'};
      case 'put-entry':
        if (package.review.approved) {
          throw const FormatException(
              'Version published package before editing');
        }
        final raw = contentObject(decodeContentJson(take('entry-json')));
        raw['review'] = {'status': 'draft'};
        final entry = ContentEntry.fromJson(raw, packageId: package.id);
        final previous = package.entries[entry.id];
        if (previous != null &&
            (entry.version < previous.version ||
                (entry.contentHash != previous.contentHash &&
                    entry.version <= previous.version))) {
          throw const FormatException('Changed entry version must increase');
        }
        entries.removeWhere((e) => e['id'] == entry.id);
        entries.add(entry.toJson());
        // A core reference can affect a lesson transitively through a family or
        // order. Conservatively request review again for the entire edited
        // snapshot; the previous immutable output file retains its evidence.
        for (final record in entries) {
          record['review'] = {'status': 'draft'};
        }
        body['review'] = {'status': 'draft'};
      case 'approve':
      case 'reject':
        final id = opts.remove('entry');
        final target =
            id == null ? body : entries.where((e) => e['id'] == id).firstOrNull;
        if (target == null) throw const FormatException('Unknown entry');
        final expected =
            id == null ? package.contentHash : package.entries[id]!.contentHash;
        final hash = take('hash');
        if (hash != expected) {
          throw const FormatException('Review hash mismatch');
        }
        target['review'] = {
          'status': command == 'approve' ? 'approved' : 'rejected',
          'reviewer': take('reviewer'),
          'reference': take('reference'),
          'reviewedAt': take('at'),
          'contentHash': hash,
          if (command == 'reject') 'reason': take('reason'),
        };
        if (id != null) body['review'] = {'status': 'draft'};
      default:
        throw const FormatException('Unknown content command');
    }
    complete();
    return ContentEditResult(ContentPackage.fromJson(body).encode());
  }
}
