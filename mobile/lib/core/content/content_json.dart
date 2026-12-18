import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Data-only bounded JSON. Duplicate keys are rejected before decoding, including
/// escaped spellings, rather than silently accepting the last value.
Object? decodeContentJson(String source, {int maximumBytes = 4 * 1024 * 1024}) {
  if (source.length > maximumBytes ||
      utf8.encode(source).length > maximumBytes) {
    throw const FormatException('Content package exceeds its size limit');
  }
  final frames = <({bool object, Set<String> keys, bool key})>[];
  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (char == '"') {
      final start = i;
      while (++i < source.length) {
        if (source[i] == '\\') {
          i++;
          continue;
        }
        if (source[i] == '"') break;
      }
      if (i >= source.length) {
        throw const FormatException('Unclosed content string');
      }
      if (frames.isNotEmpty && frames.last.object && frames.last.key) {
        if (i - start > 258) {
          throw const FormatException('Oversized content key');
        }
        final key = jsonDecode(source.substring(start, i + 1)) as String;
        final frame = frames.removeLast();
        if (!frame.keys.add(key) || frame.keys.length > 1024) {
          throw const FormatException('Duplicate or excessive content keys');
        }
        frames.add((object: true, keys: frame.keys, key: false));
      }
    } else if (char == '{' || char == '[') {
      frames.add((object: char == '{', keys: <String>{}, key: char == '{'));
      if (frames.length > 24) {
        throw const FormatException('Content nesting exceeds 24 levels');
      }
    } else if (char == '}' || char == ']') {
      if (frames.isEmpty || frames.last.object != (char == '}')) {
        throw const FormatException('Unbalanced content JSON');
      }
      frames.removeLast();
    } else if (char == ',' && frames.isNotEmpty && frames.last.object) {
      final frame = frames.removeLast();
      frames.add((object: true, keys: frame.keys, key: true));
    }
  }
  if (frames.isNotEmpty) throw const FormatException('Unbalanced content JSON');
  return jsonDecode(source);
}

Map<String, Object?> contentObject(Object? value, [Set<String>? keys]) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw const FormatException('Expected content object');
  }
  final result = Map<String, Object?>.from(value);
  if (keys != null &&
      (result.length != keys.length || !result.keys.every(keys.contains))) {
    throw const FormatException('Unknown or missing content fields');
  }
  return result;
}

String contentText(Object? value, {int maximum = 2000}) {
  if (value is! String ||
      value.trim().isEmpty ||
      value.length > maximum ||
      value.contains('\u0000')) {
    throw const FormatException('Invalid content text');
  }
  return value;
}

int contentInteger(Object? value,
    {int minimum = 0, int maximum = 9007199254740991}) {
  if (value is! num ||
      !value.isFinite ||
      value != value.truncateToDouble() ||
      value < minimum ||
      value > maximum) {
    throw const FormatException('Invalid content integer');
  }
  return value.toInt();
}

List<Object?> contentList(Object? value,
    {int minimum = 0, int maximum = 1024}) {
  if (value is! List || value.length < minimum || value.length > maximum) {
    throw const FormatException('Invalid content list');
  }
  return List<Object?>.from(value);
}

String contentIdentifier(Object? value) {
  final text = contentText(value, maximum: 160);
  if (!RegExp(r'^[a-z][a-z0-9]*(?:[._-][a-z0-9]+)*$').hasMatch(text)) {
    throw const FormatException('Invalid content identifier');
  }
  return text;
}

Object? immutableContentJson(Object? value) {
  if (value is Map) {
    return Map<String, Object?>.unmodifiable({
      for (final entry in contentObject(value).entries)
        entry.key: immutableContentJson(entry.value)
    });
  }
  if (value is List) {
    return List<Object?>.unmodifiable(value.map(immutableContentJson));
  }
  if (value == null || value is String || value is bool) return value;
  if (value is num) return contentInteger(value, minimum: -9007199254740991);
  throw const FormatException('Unsupported content value');
}

String canonicalContentJson(Object? value) {
  Object? canonical(Object? v) {
    if (v is Map) {
      final map = contentObject(v);
      final keys = map.keys.toList()..sort();
      return {for (final key in keys) key: canonical(map[key])};
    }
    if (v is List) return v.map(canonical).toList();
    if (v is num) return contentInteger(v, minimum: -9007199254740991);
    if (v == null || v is bool || v is String) return v;
    throw const FormatException('Unsupported content value');
  }

  return jsonEncode(canonical(value));
}

String contentSha256(Object? value) =>
    sha256.convert(utf8.encode(canonicalContentJson(value))).toString();

DateTime contentUtc(Object? value) {
  final text = contentText(value, maximum: 32);
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{3}(?:\d{3})?)?Z$')
      .hasMatch(text)) {
    throw const FormatException('Expected UTC content date');
  }
  final date = DateTime.tryParse(text);
  if (date == null ||
      !date.isUtc ||
      date.toIso8601String().substring(0, 19) != text.substring(0, 19)) {
    throw const FormatException('Invalid content calendar date');
  }
  return date;
}
