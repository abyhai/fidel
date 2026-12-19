import 'dart:io';
import 'package:fidel_kids/core/content/content_editor.dart';
import 'package:fidel_kids/core/content/content_package.dart';

/// Local maintainer tool. Review metadata is evidence, not authentication.
Future<void> main(List<String> args) async {
  try {
    if (args.length < 2) {
      throw const FormatException(
          'Usage: dart run tool/content_tool.dart COMMAND FILE [--name=value]\n'
          'Commands: draft, put-entry, preview, review, approve, reject, version, '
          'import, export, rollback. Writes require a new --out=PATH.\n'
          'Review: --reviewer=ID --reference=EVIDENCE --at=UTC --hash=SHA256 '
          '[--entry=ID] [--reason=TEXT]. No production approvals are bundled.');
    }
    final options = <String, String>{};
    for (final arg in args.skip(2)) {
      final match = RegExp(r'^--([a-z-]+)=(.+)$', dotAll: true).firstMatch(arg);
      if (match == null || options.containsKey(match[1])) {
        throw const FormatException('Invalid or duplicate option');
      }
      options[match[1]!] = match[2]!;
    }
    final input = args[0] == 'draft' ? null : await _read(args[1]);
    if (options['entry-file'] != null) {
      options['entry-json'] = await _read(options.remove('entry-file')!);
    }
    if (options['previous-file'] != null) {
      options['previous-json'] = await _read(options.remove('previous-file')!);
    }
    final output = options.remove('out');
    final result =
        ContentEditor.run(args[0], input, options: options, draftId: args[1]);
    if (result.writes) {
      if (output == null) {
        throw const FormatException('A new --out path is required');
      }
      // Exclusive create avoids replacing an existing file, including symlinks.
      final file = File(output);
      await file.create(exclusive: true);
      await file.writeAsString('${result.text}\n', flush: true);
      stdout.writeln('Wrote ${file.path}');
    } else {
      if (output != null) throw const FormatException('Read-only command');
      stdout.writeln(result.text);
    }
  } on Object catch (error) {
    stderr.writeln('Content command failed: $error');
    exitCode = 1;
  }
}

Future<String> _read(String path) async {
  final file = File(path);
  if (await file.length() > ContentPackage.maximumBytes) {
    throw const FormatException('Content file exceeds its size limit');
  }
  return file.readAsString();
}
