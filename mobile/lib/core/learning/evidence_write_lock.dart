import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Connection coordination only; never persisted as child activity or history.
final evidenceMutationCountProvider = StateProvider<int>((ref) => 0);
