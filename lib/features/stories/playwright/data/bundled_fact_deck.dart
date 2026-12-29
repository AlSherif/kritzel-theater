// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../domain/fact_card.dart';
import 'fact_deck_codec.dart';

/// The shipped fact file (plan fact-cards): 180 checked facts and their synonym table.
const factDeckAsset = 'assets/stories/playwright/facts.json';

/// The shipped fact cards, read from [bundle] (the app's by default).
Future<FactDeck> loadBundledFactDeck([AssetBundle? bundle]) async =>
    decodeFactDeck(await (bundle ?? rootBundle).loadString(factDeckAsset));
