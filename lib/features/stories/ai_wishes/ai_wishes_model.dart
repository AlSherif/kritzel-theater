// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `ai_wishes` of `stories` (plan ai-wishes-and-test-stories): the
/// wishes' pure types, the privacy filter and the [AiWishLog] port, without the screen, for the
/// domain code of the other parts (`writing`'s `WriteStory` and `AuthoredStory`). A domain
/// file's whole import closure stays free of Flutter (ADR-0023); `scripts/check_boundaries.py`
/// checks that this file exports only `domain/` files.
library;

export 'domain/ai_wish.dart'
    show AiWish, AiWishCount, AiWishKind, AiWishLog, AiWishes, wishOf, wordsOf;
