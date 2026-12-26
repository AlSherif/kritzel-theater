// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_craft_deck.dart';
import '../domain/craft_deck.dart';

CraftDeck? _bundled;

/// The shipped craft cards, read once per app run and kept. Keeps the deck, not the Future: a
/// Future kept across zones (one widget test's) would never complete in another.
Future<CraftDeck> _bundledCraftDeck() async =>
    _bundled ??= await loadBundledCraftDeck();

/// The craft cards (ADR-0038, decision 2): the shipped card file; a test overrides it with a
/// deck read from the file. The one way to the cards: the maker's chips, "Surprise me" and the
/// writer's request read it. A broken file is this provider's error, so the chips stay away
/// and a write fails visibly.
final craftDeckProvider =
    FutureProvider<CraftDeck>((ref) => _bundledCraftDeck());
