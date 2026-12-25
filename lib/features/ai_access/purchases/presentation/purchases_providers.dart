// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kritzel_ai/kritzel_ai.dart';
import '../data/manage_subscription_link.dart';
import '../data/store/in_app_purchase_store.dart';
import '../domain/store_purchases.dart';
import '../domain/subscribe_use_case.dart';

/// The store's purchases (tests override it with a fake).
final storePurchasesProvider =
    Provider<StorePurchases>((ref) => InAppPurchaseStore());

/// The store's subscription page (tests override it).
final manageSubscriptionLinkProvider =
    Provider<ManageSubscriptionLink>((ref) => const ManageSubscriptionLink());

/// Whether the subscription is offered: switched on in `kritzel_ai.json` (false until the public
/// release) and the store available on this device. Nothing asks the store while it is off.
final purchasesOfferedProvider = FutureProvider<bool>((ref) async {
  final config = await ref.watch(kritzelAiConfigProvider.future);
  if (!config.purchases) return false;
  try {
    return await ref.watch(storePurchasesProvider).available();
  } on Object {
    return false;
  }
});

/// The subscription product with the store's localized price (null: the store doesn't sell it).
final subscriptionProductProvider = FutureProvider<StoreProduct?>((ref) async {
  if (!await ref.watch(purchasesOfferedProvider.future)) return null;
  final config = await ref.watch(kritzelAiConfigProvider.future);
  try {
    return await ref.watch(storePurchasesProvider).product(config.productId);
  } on Object {
    return null;
  }
});

/// The use case, confirming through Kritzel AI's registration (the install id and secret it keeps).
final subscriptionPurchasesProvider = Provider<SubscriptionPurchases>((ref) {
  final purchases = SubscriptionPurchases(
    store: ref.watch(storePurchasesProvider),
    confirmation:
        _RegistrationConfirmation(ref.watch(kritzelAiRegistrationProvider)),
    productId: ref.watch(kritzelAiConfigProvider).value?.productId ??
        'kritzel_ai_monthly',
  );
  ref.onDispose(purchases.dispose);
  return purchases;
});

/// [PurchaseConfirmation] through [KritzelAiRegistration.confirmPurchase]: a [KritzelAiFailure]
/// becomes [PurchaseNotConfirmed] with its [KritzelAiProblem].
final class _RegistrationConfirmation implements PurchaseConfirmation {
  const _RegistrationConfirmation(this._registration);

  final KritzelAiRegistration _registration;

  @override
  Future<void> confirm(StoreKind store, String verification) async {
    try {
      await _registration.confirmPurchase(
          store == StoreKind.appStore
              ? PurchaseStore.appStore
              : PurchaseStore.googlePlay,
          verification);
    } on KritzelAiFailure catch (failure) {
      throw PurchaseNotConfirmed(failure.problem,
          rejected: const {
            KritzelAiProblem.purchaseInvalid,
            KritzelAiProblem.purchaseNotAccepted,
            KritzelAiProblem.purchaseInactive,
          }.contains(failure.problem));
    }
  }
}
