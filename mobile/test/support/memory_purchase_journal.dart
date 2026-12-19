import 'package:fidel_kids/core/entitlements/purchase_journal.dart';

final class MemoryPurchaseJournal implements PurchaseJournal {
  bool pending = false;
  bool failRead = false, failMark = false, failClear = false;
  @override
  Future<bool> hasPendingPurchase() async {
    if (failRead) throw StateError('Synthetic journal read failure');
    return pending;
  }

  @override
  Future<void> markPending() async {
    if (failMark) throw StateError('Synthetic journal write failure');
    pending = true;
  }

  @override
  Future<void> clearPending() async {
    if (failClear) throw StateError('Synthetic journal clear failure');
    pending = false;
  }
}
