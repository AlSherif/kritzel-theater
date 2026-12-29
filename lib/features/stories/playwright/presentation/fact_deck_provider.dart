// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_fact_deck.dart';
import '../domain/fact_card.dart';

FactDeck? _bundled;

/// The shipped fact cards, read once per app run and kept (the deck, not the Future, as
/// [craftDeckProvider] keeps its own).
Future<FactDeck> _bundledFactDeck() async =>
    _bundled ??= await loadBundledFactDeck();

/// The fact cards (plan fact-cards): the shipped fact file; a test overrides it. The one way
/// to the facts: the writer's request reads it, and a story is dealt its facts from it. A
/// broken file is this provider's error, so a write fails visibly.
final factDeckProvider = FutureProvider<FactDeck>((ref) => _bundledFactDeck());
