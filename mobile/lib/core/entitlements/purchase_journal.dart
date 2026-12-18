import 'package:flutter/services.dart';

/// A duplicate-purchase guard only. A marker can never grant learning access.
/// Storage errors must block new purchases until authoritative reconciliation.
abstract interface class PurchaseJournal {
  Future<bool> hasPendingPurchase();
  Future<void> markPending();
  Future<void> clearPending();
}

/// Native app-private, backup-excluded storage. No receipts or learner data.
/// Unsupported platforms fail explicitly; there is no memory-only fallback.
final class NativePurchaseJournal implements PurchaseJournal {
  const NativePurchaseJournal();
  static const _channel = MethodChannel('fidelkids/purchase_journal');

  @override
  Future<bool> hasPendingPurchase() async {
    final value = await _channel.invokeMethod<Object?>('read');
    if (value is! bool) throw StateError('Purchase recovery unavailable');
    return value;
  }

  Future<void> _write(String method) async {
    if (await _channel.invokeMethod<Object?>(method) != true) {
      throw StateError('Purchase recovery unavailable');
    }
  }

  @override
  Future<void> markPending() => _write('mark');
  @override
  Future<void> clearPending() => _write('clear');
}
