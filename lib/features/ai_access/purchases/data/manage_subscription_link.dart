// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/store_purchases.dart';

/// Opens the store's own subscription page (plan subscription): the only place a subscription is
/// changed or cancelled; the app can't cancel it (owner, 2026-12-25).
class ManageSubscriptionLink {
  const ManageSubscriptionLink();

  /// The store's page for [productId] of [packageName] (Play) or the account's subscriptions (App
  /// Store).
  static Uri uriFor(StoreKind store,
          {required String productId, required String packageName}) =>
      store == StoreKind.appStore
          ? Uri.parse('https://apps.apple.com/account/subscriptions')
          : Uri.https('play.google.com', '/store/account/subscriptions',
              {'sku': productId, 'package': packageName});

  /// Opens it in the store app or the browser; false when nothing could open it.
  Future<bool> open(StoreKind store, {required String productId}) async {
    try {
      return await launchUrl(
          uriFor(store, productId: productId, packageName: androidPackage),
          mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }

  /// The `play` flavour's application id.
  static const androidPackage = 'app.kritzeltheater.kritzel_theater';

  /// The store of this device.
  static StoreKind get deviceStore =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? StoreKind.appStore
          : StoreKind.googlePlay;
}
