import 'dart:math';
import '../curriculum/fidel_catalog.dart';

class FamilyTrain {
  FamilyTrain(Random random)
      : orders = List.unmodifiable(FidelCatalog
            .families[random.nextInt(FidelCatalog.families.length)].orders) {
    choices = List.unmodifiable(orders.toList()..shuffle(random));
  }
  final List<String> orders;
  late final List<String> choices;
  int position = 0;
  int mistakes = 0;
  bool assisted = false;
  bool get finished => position == orders.length;
  String? get target => finished ? null : orders[position];
  void hint() {
    if (!finished) assisted = true;
  }

  bool answer(String glyph) {
    if (finished || orders.take(position).contains(glyph)) return false;
    if (glyph != target) {
      mistakes++;
      return false;
    }
    position++;
    return true;
  }
}
