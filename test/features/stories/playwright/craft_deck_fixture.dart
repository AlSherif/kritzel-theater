// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/stories/playwright/data/bundled_craft_deck.dart';
import 'package:kritzel_theater/features/stories/playwright/data/bundled_fact_deck.dart';
import 'package:kritzel_theater/features/stories/playwright/data/craft_deck_codec.dart';
import 'package:kritzel_theater/features/stories/playwright/data/fact_deck_codec.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart';

export 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show
        CardKinds,
        CardPicks,
        CraftCard,
        CraftDeck,
        DealtCards,
        FactCard,
        FactDeck,
        FactSubject,
        ToneLooks,
        craftDeckProvider,
        dealCards,
        factDeckProvider,
        matchFacts,
        moodLooks,
        surpriseIdea;

/// The shipped craft cards with their device notes, read from the asset files (no asset
/// bundle needed).
final shippedCraftDeck = () {
  final deck = decodeCraftDeck(File(craftDeckAsset).readAsStringSync());
  return deck.withDeviceNotes({
    for (final id in deck.deviceIds)
      if (File(deviceNoteAsset(id)) case final file when file.existsSync())
        if (deviceNoteOf(file.readAsStringSync()) case final note?) id: note,
  });
}();

/// The shipped craft cards as the writer's request source and the one-tap use case read them.
Future<CraftDeck> shippedDeck() async => shippedCraftDeck;

/// The overrides that give a widget test the shipped craft cards and fact cards at once (the app reads them
/// from its asset bundle, which a widget test's fake clock doesn't wait for).
List<Override> craftDeckOverrides([CraftDeck? deck]) => [
      craftDeckProvider.overrideWith((ref) => deck ?? shippedCraftDeck),
      factDeckProvider.overrideWith((ref) => shippedFactDeck),
    ];

/// The shipped card file as the codec reads it, without the device notes.
CraftDeck decodeDeckFile() =>
    decodeCraftDeck(File(craftDeckAsset).readAsStringSync());

/// The shipped fact cards, read from the asset file (plan fact-cards).
final shippedFactDeck = decodeFactDeck(File(factDeckAsset).readAsStringSync());
