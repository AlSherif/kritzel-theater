// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'store_purchases.dart';

/// How a subscribe ended.
enum SubscribeResult {
  /// Bought and confirmed by the service; the allowance is raised.
  subscribed,

  /// The store waits (Ask to Buy, a slow payment); it is confirmed when it arrives.
  pending,

  /// The parent closed the store's sheet.
  canceled,

  /// The store failed, or its sheet couldn't open.
  failed,

  /// Bought, but the service didn't confirm it (yet): the purchase stays unfinished and is
  /// confirmed again on the next start.
  notConfirmed,

  /// The store doesn't sell the product (not set up yet, or no store on this device).
  unavailable,
}

/// What a subscribe or restore reports: its [result] and, for [SubscribeResult.notConfirmed], the
/// confirming part's [problem].
final class SubscribeOutcome {
  const SubscribeOutcome(this.result, [this.problem]);

  final SubscribeResult result;
  final Object? problem;
}

/// Buying and keeping the Kritzel AI subscription (plan subscription), a use case of the part
/// `purchases`: buy → the store's purchase → confirm with the key service → only then finish
/// (iOS) or acknowledge (Play), so no one pays without the allowance; a purchase whose
/// confirmation failed stays unfinished and is confirmed again from the store's unfinished
/// purchases on the next start ([start]); a restore re-sends the active subscription. The parent
/// gate before buying is the screen's.
final class SubscriptionPurchases {
  SubscriptionPurchases({
    required StorePurchases store,
    required PurchaseConfirmation confirmation,
    required this.productId,
    this.restoreWait = const Duration(seconds: 3),
  })  : _store = store,
        _confirmation = confirmation;

  final StorePurchases _store;
  final PurchaseConfirmation _confirmation;

  /// The subscription's product id.
  final String productId;

  /// How long a restore waits for the store's answers after asking.
  final Duration restoreWait;

  StreamSubscription<List<StorePurchase>>? _updates;
  Future<void>? _started;
  Completer<SubscribeOutcome>? _buying;
  SubscribeOutcome? _lastRestore;
  final _inFlight = <Future<void>>{};

  /// Listens to the store's updates (once) and confirms what the store still waits for.
  Future<void> start() => _started ??= _start();

  Future<void> _start() async {
    _updates = _store.updates.listen(_onUpdates, onError: (Object _) {});
    try {
      for (final purchase in await _store.unfinished()) {
        if (purchase.productId == productId) await _confirmAndFinish(purchase);
      }
    } on Object {
      // The store couldn't be asked; the next start tries again.
    }
  }

  /// Buys the subscription (after the screen's parent gate) and waits until the store and the
  /// service are done with it.
  Future<SubscribeOutcome> subscribe() async {
    await start();
    final StoreProduct? product;
    try {
      product =
          await _store.available() ? await _store.product(productId) : null;
    } on Object {
      return const SubscribeOutcome(SubscribeResult.unavailable);
    }
    if (product == null) {
      return const SubscribeOutcome(SubscribeResult.unavailable);
    }
    final buying = _buying = Completer<SubscribeOutcome>();
    try {
      if (!await _store.buy(product)) {
        _buying = null;
        return const SubscribeOutcome(SubscribeResult.failed);
      }
    } on Object {
      _buying = null;
      return const SubscribeOutcome(SubscribeResult.failed);
    }
    return buying.future;
  }

  /// After [start]: Google Play tells the app nothing when a subscription renews (the store tells
  /// the service), so when the stored period has ended ([periodOver]) the app asks the store
  /// quietly for its active subscription and confirms it again, which brings the new period end.
  /// The App Store hands renewals to the app itself; nothing is asked there.
  Future<void> refreshRenewal({required bool periodOver}) async {
    if (!periodOver || _store.store != StoreKind.googlePlay) return;
    await restore();
  }

  /// Re-sends the active subscription to the service (a new device, a reinstall). Null when the
  /// store reported nothing to restore.
  Future<SubscribeOutcome?> restore() async {
    await start();
    _lastRestore = null;
    try {
      await _store.restore();
    } on Object {
      return const SubscribeOutcome(SubscribeResult.failed);
    }
    await Future<void>.delayed(restoreWait);
    await Future.wait(_inFlight.toList());
    return _lastRestore;
  }

  /// Stops listening (tests; the app keeps it for its lifetime).
  Future<void> dispose() async => _updates?.cancel();

  void _onUpdates(List<StorePurchase> purchases) {
    for (final purchase in purchases) {
      if (purchase.productId != productId) continue;
      switch (purchase.state) {
        case PurchaseState.pending:
          _complete(const SubscribeOutcome(SubscribeResult.pending));
        case PurchaseState.canceled:
        case PurchaseState.failed:
          if (purchase.needsFinish) unawaited(_finish(purchase));
          _complete(SubscribeOutcome(purchase.state == PurchaseState.canceled
              ? SubscribeResult.canceled
              : SubscribeResult.failed));
        case PurchaseState.purchased:
        case PurchaseState.restored:
          final work = _confirmAndFinish(purchase);
          _inFlight.add(work);
          unawaited(work.whenComplete(() => _inFlight.remove(work)));
      }
    }
  }

  Future<void> _confirmAndFinish(StorePurchase purchase) async {
    SubscribeOutcome outcome;
    try {
      await _confirmation.confirm(_store.store, purchase.verification);
      // Finished only now: the service raised the allowance.
      if (purchase.needsFinish) await _finish(purchase);
      outcome = const SubscribeOutcome(SubscribeResult.subscribed);
    } on PurchaseNotConfirmed catch (failure) {
      outcome = SubscribeOutcome(SubscribeResult.notConfirmed, failure.problem);
      // An App Store transaction the service rejected (ended, refunded, another product) is
      // finished, or StoreKit hands it back at every start; Play's is left unacknowledged, so
      // Google refunds it after three days.
      if (failure.rejected &&
          purchase.needsFinish &&
          _store.store == StoreKind.appStore) {
        await _finish(purchase);
      }
    } on Object catch (error) {
      outcome = SubscribeOutcome(SubscribeResult.notConfirmed, error);
    }
    // A restore reports the best answer among the store's transactions (old ones may have ended).
    if (purchase.state == PurchaseState.restored &&
        _lastRestore?.result != SubscribeResult.subscribed) {
      _lastRestore = outcome;
    }
    _complete(outcome);
  }

  Future<void> _finish(StorePurchase purchase) async {
    try {
      await _store.finish(purchase);
    } on Object {
      // The store re-delivers it; it is confirmed (idempotently) and finished then.
    }
  }

  void _complete(SubscribeOutcome outcome) {
    final buying = _buying;
    if (buying == null || buying.isCompleted) return;
    _buying = null;
    buying.complete(outcome);
  }
}
