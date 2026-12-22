// SPDX-License-Identifier: AGPL-3.0-or-later

/// `ai_wishes`, a part of `stories` (plan ai-wishes-and-test-stories, ADR-0029): what the
/// writer's AI asked for that the app doesn't have, counted on this device. The model
/// ([AiWish], the privacy filter [wishOf], the [AiWishLog] port), its store on
/// `shared_preferences` (key `stories.aiWishes`, private) and the screen the settings hub opens
/// ([AiWishesScreen]). The bottom part beside `script`: it uses no other part; `writing` feeds
/// it through the port (`WriteStory`).
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "AI wishes (part)".
library;

export 'domain/ai_wish.dart'
    show AiWish, AiWishCount, AiWishKind, AiWishLog, AiWishes, wishOf, wordsOf;
export 'presentation/ai_wishes_screen.dart'
    show AiWishesScreen, aiWishLogProvider;
