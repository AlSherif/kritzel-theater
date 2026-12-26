// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `playwright` of `stories` (ADR-0038, decision 2): the craft
/// cards' pure types and the deal, without the provider, for the domain code of the other
/// parts (`writing`'s request, `one_tap`'s use case). A domain file's whole import closure
/// stays free of Flutter (ADR-0023); `scripts/check_boundaries.py` checks that this file
/// exports only `domain/` files.
library;

export 'domain/craft_card.dart' show CardKinds, CraftCard;
export 'domain/craft_deck.dart' show CraftDeck;
export 'domain/deal.dart' show CardPicks, DealtCards, dealCards, surpriseIdea;
export 'domain/tone_looks.dart' show ToneLooks, moodLooks;
