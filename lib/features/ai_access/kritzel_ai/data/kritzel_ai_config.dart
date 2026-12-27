// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart';

/// Kritzel AI's settings as data (`assets/ai_access/kritzel_ai.json`, plan kritzel-ai-provider):
/// the key service's URL, what one story costs (for the allowance shown as stories: about 150 for
/// the 1 EUR ≈ 1.08 USD allowance; since plan writer-slot the measured 90th-percentile cost of a
/// whole story with the writer and the stager Kritzel AI uses, rounded up), what an AI background clean-up costs in stories, the Play
/// Integrity cloud project number (null until the owner links the Play app to a cloud project),
/// and the subscription (plan subscription): whether it is offered ([purchases], false until the
/// public release) and its store product id.
final class KritzelAiConfig {
  const KritzelAiConfig({
    required this.serviceUrl,
    this.storyCostUsd = 0.0072,
    this.cleanUpStories = 12,
    this.playCloudProjectNumber,
    this.purchases = false,
    this.productId = defaultProductId,
    this.subscriptionUsd = 1.08,
  });

  static const defaultProductId = 'kritzel_ai_monthly';

  static const asset = 'assets/ai_access/kritzel_ai.json';

  /// The built-in values, used when the file can't be read.
  static final fallback =
      KritzelAiConfig(serviceUrl: Uri.parse('https://keys.kritzeltheater.app'));

  final Uri serviceUrl;
  final double storyCostUsd;
  final int cleanUpStories;
  final int? playCloudProjectNumber;

  /// Whether the subscription is offered (the key service's `PURCHASES_MODE` must not be off).
  final bool purchases;

  /// The subscription's store product id (App Store Connect and Play Console).
  final String productId;

  /// The allowance a subscription period brings (USD), shown as stories ("about 150 a month").
  final double subscriptionUsd;

  /// Reads [source]; a value it can't read keeps the built-in one, a service URL other than https
  /// is refused (the built-in one stays).
  static KritzelAiConfig read(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      return fallback;
    }
    if (decoded is! Map) return fallback;
    final url = decoded['serviceUrl'] is String
        ? Uri.tryParse(decoded['serviceUrl'] as String)
        : null;
    final cost = decoded['storyCostUsd'];
    final cleanUp = decoded['cleanUpStories'];
    final project = decoded['playCloudProjectNumber'];
    final purchases = decoded['purchases'];
    final productId = decoded['productId'];
    final subscriptionUsd = decoded['subscriptionUsd'];
    return KritzelAiConfig(
      serviceUrl: url != null && url.scheme == 'https' && url.host.isNotEmpty
          ? url
          : fallback.serviceUrl,
      storyCostUsd:
          cost is num && cost > 0 ? cost.toDouble() : fallback.storyCostUsd,
      cleanUpStories:
          cleanUp is int && cleanUp > 0 ? cleanUp : fallback.cleanUpStories,
      playCloudProjectNumber: project is int ? project : null,
      purchases: purchases == true,
      productId: productId is String && productId.isNotEmpty
          ? productId
          : defaultProductId,
      subscriptionUsd: subscriptionUsd is num && subscriptionUsd > 0
          ? subscriptionUsd.toDouble()
          : 1.08,
    );
  }

  /// The bundled file read.
  static Future<KritzelAiConfig> bundled() async {
    try {
      return read(await rootBundle.loadString(asset));
    } on Object {
      return fallback;
    }
  }
}
