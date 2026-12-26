// SPDX-License-Identifier: AGPL-3.0-or-later

/// `playwright`, a part of `stories` (ADR-0038, decision 2): the role that plans, writes and
/// edits the play. Today it owns the craft cards: the tones, genres and story ideas a family
/// can pick, as data in `assets/stories/playwright/cards.json` (format
/// `kritzel-theater.story-craft`, open kinds and ids, ADR-0026 and ADR-0028) with their labels,
/// the text the writer is sent and, per tone, the story mood and the looks it starts from;
/// the loaded [CraftDeck]; and the pure deal ([dealCards]: what a story is dealt from the
/// deck). The plan, the lines and the edit steps join it later (plans writer-pipeline and
/// new-cards). Uses the part `script` only.
///
/// The entry the other parts of `stories` use (`writing`, `maker`, `one_tap`; their domain
/// code uses `playwright_model.dart`); `scripts/check_boundaries.py` enforces it. See
/// docs/modules/stories.md, "Playwright (part)".
library;

export 'domain/craft_card.dart' show CardKinds, CraftCard;
export 'domain/craft_deck.dart' show CraftDeck;
export 'domain/deal.dart' show CardPicks, DealtCards, dealCards, surpriseIdea;
export 'domain/tone_looks.dart' show ToneLooks, moodLooks;
export 'presentation/craft_deck_provider.dart' show craftDeckProvider;
