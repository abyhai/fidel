import 'package:intl/intl.dart';
import 'messages.g.dart';

/// Ephemeral UI feedback stores its key/values, never a frozen-language string.
/// No learning/session schema or educational result changes when it is resolved.
final class FidelMessage {
  FidelMessage(this.key, [List<Object?> arguments = const []])
      : arguments = List.unmodifiable(arguments);
  final String key;
  final List<Object?> arguments;
  String resolve(bool amharic) => FidelStrings(amharic).message(key, arguments);
}

class FidelStrings {
  const FidelStrings(this.amharic);
  final bool amharic;
  String message(String key, [List<Object?> arguments = const []]) {
    final row = fidelMessages[key];
    if (row == null || arguments.length != row.$3) {
      throw ArgumentError('Missing localization message or arguments: $key');
    }
    final template = amharic ? row.$2 : row.$1;
    return template.replaceAllMapped(RegExp(r'\{p(\d+)\}'),
        (match) => arguments[int.parse(match[1]!)].toString());
  }

  String _count(String prefix, int count) {
    if (count < 0) throw ArgumentError.value(count, 'count');
    return Intl.pluralLogic(count,
        locale: amharic ? 'am' : 'en',
        one: message('$prefix.one', [count]),
        other: message('$prefix.other', [count]));
  }

  String earnedStars(int count) => _count('count.earned_stars', count);
  String trainOrder(int order, String? glyph) =>
      message('train.order', [order, glyph ?? message('train.waiting')]);
  String adventureSummary(int stars, int treasures) => message(
      'summary.adventure',
      [earnedStars(stars), _count('count.treasures', treasures)]);
  String matchingSummary(int attempts, int due) => message('summary.matching', [
        _count('count.matching_answers', attempts),
        _count('count.due_letters', due)
      ]);
  String familyCount(int count) => _count('count.families', count);
  String get home => message('nav.home');
  String get learn => message('nav.learn');
  String get play => message('nav.play');
  String get read => message('nav.read');
  String get welcome => message('welcome');
  String get explore => message('explore');
  String get close => message('close');
  String get pending => message('pending');
}
