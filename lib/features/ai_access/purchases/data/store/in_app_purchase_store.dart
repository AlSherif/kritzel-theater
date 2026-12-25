// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../../domain/store_purchases.dart';

/// [StorePurchases] on `in_app_purchase` (BSD-3-Clause, the Flutter team; StoreKit 2 on iOS, Google
/// Play Billing on Android). Store builds only: `fdroid/play_only_packages.txt` lists the plugin and
/// its platform packages, and only the part `purchases`, reached through the module's store entry,
/// imports it (`test/architecture/fdroid_closure_test.dart`). Nothing is asked of the store until
/// purchases are switched on and the family opens the subscription.
final class InAppPurchaseStore implements StorePurchases {
  InAppPurchaseStore({InAppPurchase? plugin, TargetPlatform? platform})
      : _plugin = plugin,
        _platform = platform ?? defaultTargetPlatform;

  InAppPurchase? _plugin;
  final TargetPlatform _platform;

  InAppPurchase get _iap => _plugin ??= InAppPurchase.instance;

  @override
  StoreKind get store => _platform == TargetPlatform.iOS
      ? StoreKind.appStore
      : StoreKind.googlePlay;

  @override
  Future<bool> available() => _iap.isAvailable();

  @override
  Future<StoreProduct?> product(String id) async {
    final response = await _iap.queryProductDetails({id});
    for (final details in response.productDetails) {
      if (details.id == id) return StoreProduct(id: id, price: details.price);
    }
    return null;
  }

  final _products = <String, ProductDetails>{};

  @override
  Stream<List<StorePurchase>> get updates =>
      _iap.purchaseStream.map((list) => list.map(_purchase).toList());

  @override
  Future<bool> buy(StoreProduct product) async {
    var details = _products[product.id];
    if (details == null) {
      final response = await _iap.queryProductDetails({product.id});
      if (response.productDetails.isEmpty) return false;
      details = _products[product.id] = response.productDetails.first;
    }
    // A subscription is bought like a non-consumable (the plugin's documented way).
    return _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details));
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Future<List<StorePurchase>> unfinished() async {
    if (store != StoreKind.googlePlay) return const [];
    final android =
        _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await android.queryPastPurchases();
    return [
      for (final details in response.pastPurchases)
        if (details.pendingCompletePurchase) _purchase(details),
    ];
  }

  @override
  Future<void> finish(StorePurchase purchase) async {
    final details = purchase.handle;
    if (details is PurchaseDetails) await _iap.completePurchase(details);
  }

  static StorePurchase _purchase(PurchaseDetails details) => StorePurchase(
        productId: details.productID,
        state: switch (details.status) {
          PurchaseStatus.pending => PurchaseState.pending,
          PurchaseStatus.purchased => PurchaseState.purchased,
          PurchaseStatus.restored => PurchaseState.restored,
          PurchaseStatus.canceled => PurchaseState.canceled,
          PurchaseStatus.error => PurchaseState.failed,
        },
        verification: details.verificationData.serverVerificationData,
        needsFinish: details.pendingCompletePurchase,
        handle: details,
      );
}
