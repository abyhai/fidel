import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'lifetime_purchase_controller.dart';
import 'purchase_gateway.dart';

final purchaseGatewayProvider =
    Provider<PurchaseGateway>((ref) => const UnavailablePurchaseGateway());
// Product IDs and price are owner decisions. No placeholder SKU/price is used.
final lifetimeProductIdProvider = Provider<String?>((ref) => null);
final lifetimePurchaseProvider =
    StateNotifierProvider<LifetimePurchaseController, LifetimePurchaseState>(
        (ref) => LifetimePurchaseController(ref.watch(purchaseGatewayProvider),
            productId: ref.watch(lifetimeProductIdProvider)));
