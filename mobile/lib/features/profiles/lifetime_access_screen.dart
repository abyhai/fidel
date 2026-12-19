import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/entitlements/lifetime_entitlement.dart';
import '../../core/entitlements/lifetime_purchase_controller.dart';
import '../../core/entitlements/purchase_providers.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/localization/fidel_language_scope.dart';
import '../../core/localization/fidel_strings.dart';

/// Available only from the unlocked Family area. Store authentication remains
/// the platform's responsibility; the grown-up interaction is not authentication.
class LifetimeAccessScreen extends ConsumerStatefulWidget {
  const LifetimeAccessScreen({super.key});
  @override
  ConsumerState<LifetimeAccessScreen> createState() =>
      _LifetimeAccessScreenState();
}

class _LifetimeAccessScreenState extends ConsumerState<LifetimeAccessScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(lifetimePurchaseProvider.notifier).loadOffer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final fallback =
        ref.watch(journeyProvider).snapshot?.preferences.language ==
            AppLanguage.am;
    final strings =
        FidelStrings(FidelLanguageScope.amharicOf(context, fallback: fallback));
    String tr(String key, [List<Object?> args = const []]) =>
        strings.message(key, args);
    final state = ref.watch(lifetimePurchaseProvider);
    final controller = ref.read(lifetimePurchaseProvider.notifier);
    final notice = switch (state.notice) {
      LifetimePurchaseNotice.none => null,
      LifetimePurchaseNotice.offerUnavailable => 'purchase.offer_unavailable',
      LifetimePurchaseNotice.cancelled => 'purchase.cancelled',
      LifetimePurchaseNotice.pending => 'purchase.pending',
      LifetimePurchaseNotice.failed => 'purchase.failed',
      LifetimePurchaseNotice.verificationUnavailable =>
        'purchase.verification_unavailable',
      LifetimePurchaseNotice.lifetimeVerified => 'purchase.verified',
      LifetimePurchaseNotice.noPurchaseVerified => 'purchase.no_purchase',
    };
    return Scaffold(
        appBar: AppBar(title: Text(tr('purchase.title'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(tr('purchase.model'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(tr('purchase.boundary')),
          const SizedBox(height: 20),
          Text(tr(switch (state.entitlement.status) {
            EntitlementStatus.unknown => 'purchase.status_unknown',
            EntitlementStatus.free => 'purchase.status_free',
            EntitlementStatus.lifetime => 'purchase.status_lifetime',
          })),
          if (notice != null)
            Semantics(liveRegion: true, child: Text(tr(notice))),
          if (state.unresolvedPurchase &&
              state.notice != LifetimePurchaseNotice.pending)
            Text(tr('purchase.pending')),
          if (state.busy)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: LinearProgressIndicator(
                    semanticsLabel: tr('purchase.checking'))),
          const SizedBox(height: 20),
          if (state.offer != null &&
              state.entitlement.status != EntitlementStatus.lifetime)
            FilledButton(
                onPressed: state.canPurchase ? controller.purchase : null,
                child: Text(tr('purchase.buy', [state.offer!.localizedPrice]))),
          OutlinedButton(
              onPressed: state.busy ? null : controller.restore,
              child: Text(tr('purchase.restore'))),
          TextButton(
              onPressed: state.busy ? null : controller.loadOffer,
              child: Text(tr('purchase.refresh'))),
        ]));
  }
}
