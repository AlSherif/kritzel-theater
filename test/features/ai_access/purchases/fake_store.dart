// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/ai_access/purchases/domain/store_purchases.dart';

/// A store in memory: it sells [products], answers a buy with [onBuy]'s purchases on [updates],
/// keeps [unfinishedPurchases] and records what was finished.
final class FakeStore implements StorePurchases {
  FakeStore({
    this.store = StoreKind.appStore,
    this.isAvailable = true,
    Map<String, StoreProduct>? products,
  }) : products = products ??
            {
              'kritzel_ai_monthly':
                  const StoreProduct(id: 'kritzel_ai_monthly', price: '1,99 €')
            };

  @override
  final StoreKind store;
  bool isAvailable;
  final Map<String, StoreProduct> products;
  final _updates = StreamController<List<StorePurchase>>.broadcast();
  final finished = <StorePurchase>[];
  final events = <String>[];
  List<StorePurchase> unfinishedPurchases = [];

  /// What a buy reports (default: one purchased transaction).
  List<StorePurchase> Function(StoreProduct product) onBuy = (product) => [
        StorePurchase(
            productId: product.id,
            state: PurchaseState.purchased,
            verification: 'jws-1',
            needsFinish: true)
      ];

  /// What a restore reports.
  List<StorePurchase> restored = [];

  void emit(List<StorePurchase> purchases) => _updates.add(purchases);

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<StoreProduct?> product(String id) async => products[id];

  @override
  Stream<List<StorePurchase>> get updates => _updates.stream;

  @override
  Future<bool> buy(StoreProduct product) async {
    events.add('buy ${product.id}');
    final purchases = onBuy(product);
    scheduleMicrotask(() => _updates.add(purchases));
    return true;
  }

  @override
  Future<void> restore() async {
    events.add('restore');
    if (restored.isNotEmpty) _updates.add(restored);
  }

  @override
  Future<List<StorePurchase>> unfinished() async => unfinishedPurchases;

  @override
  Future<void> finish(StorePurchase purchase) async {
    events.add('finish ${purchase.verification}');
    finished.add(purchase);
  }
}

/// A confirmation that records its calls and fails while [failWith] is set.
final class FakeConfirmation implements PurchaseConfirmation {
  final confirmed = <(StoreKind, String)>[];
  Object? failWith;
  bool rejected = false;
  final List<String>? log;

  FakeConfirmation([this.log]);

  @override
  Future<void> confirm(StoreKind store, String verification) async {
    log?.add('confirm $verification');
    if (failWith case final problem?) {
      throw PurchaseNotConfirmed(problem, rejected: rejected);
    }
    confirmed.add((store, verification));
  }
}
