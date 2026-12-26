// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../domain/craft_deck.dart';
import 'craft_deck_codec.dart';

/// The card file shipped with the app (`pubspec.yaml` assets).
const craftDeckAsset = 'assets/stories/playwright/cards.json';

/// The craft cards shipped with the app, read from the asset [bundle] (default: the app's).
/// A missing or broken file throws (a [CraftDeckFormatException] for a broken one): the writer
/// doesn't write without its cards.
Future<CraftDeck> loadBundledCraftDeck([AssetBundle? bundle]) async =>
    decodeCraftDeck(await (bundle ?? rootBundle).loadString(craftDeckAsset));
