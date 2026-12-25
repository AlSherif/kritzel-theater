// SPDX-License-Identifier: AGPL-3.0-or-later

/// The store a purchase is made in.
enum StoreKind { appStore, googlePlay }

/// A product as the store sells it: its id and its price, localized by the store (never set in the
/// app: decision 6).
final class StoreProduct {
  const StoreProduct({required this.id, required this.price});

  final String id;
  final String price;
}

/// Where a store purchase stands.
enum PurchaseState { pending, purchased, restored, canceled, failed }

/// A purchase the store reports: [verification] is what the key service checks (StoreKit 2's
/// signed transaction, Google Play's purchase token); [needsFinish] says the store waits for the
/// app to finish (iOS) or acknowledge (Play) it; [handle] is the store adapter's own object.
final class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.state,
    required this.verification,
    required this.needsFinish,
    this.handle,
  });

  final String productId;
  final PurchaseState state;
  final String verification;
  final bool needsFinish;
  final Object? handle;

  // Never prints the verification data.
  @override
  String toString() => 'StorePurchase($productId, ${state.name})';
}

/// The store's purchases (`in_app_purchase` in the Play and App Store builds only; plan
/// subscription).
abstract interface class StorePurchases {
  StoreKind get store;

  /// Whether the store can sell on this device now.
  Future<bool> available();

  /// The product [id] with its price; null when the store doesn't know it.
  Future<StoreProduct?> product(String id);

  /// Every purchase update the store reports (new purchases, restores, the unfinished ones the
  /// App Store re-delivers at launch).
  Stream<List<StorePurchase>> get updates;

  /// Opens the store's sheet for [product]; the result comes on [updates]. False when it couldn't
  /// open.
  Future<bool> buy(StoreProduct product);

  /// Asks the store for the active purchases again (they come on [updates] as restored).
  Future<void> restore();

  /// Purchases the store still waits to have acknowledged (Google Play; the App Store re-delivers
  /// its unfinished ones on [updates] instead).
  Future<List<StorePurchase>> unfinished();

  /// Finishes (iOS) or acknowledges (Play) [purchase].
  Future<void> finish(StorePurchase purchase);
}

/// The service's confirmation of a purchase (the key service raises the allowance).
abstract interface class PurchaseConfirmation {
  /// Throws [PurchaseNotConfirmed].
  Future<void> confirm(StoreKind store, String verification);
}

/// The service didn't confirm a purchase; [problem] is the confirming part's reason (shown by its
/// screens). [rejected]: the service judged the purchase itself (invalid, another product, ended),
/// so asking again won't change the answer; otherwise it may (offline, busy).
final class PurchaseNotConfirmed implements Exception {
  const PurchaseNotConfirmed(this.problem, {this.rejected = false});

  final Object problem;
  final bool rejected;

  @override
  String toString() => 'PurchaseNotConfirmed($problem)';
}
