// SPDX-License-Identifier: AGPL-3.0-or-later

/// `playwright`, a part of `stories` (ADR-0038, decision 2): the role that plans, writes and
/// edits the play. It owns the [StoryPlan], the [Play] and the checks on them, the port
/// [Playwright] with its adapter on `ai_access`'s gateway (text requests, the slot `writer`;
/// [playwrightProvider]), the [PlayCommission] `writing` hands it, which steps write a story
/// ([WriterSteps]), and the craft cards: the tones, genres and story ideas a family
/// can pick, as data in `assets/stories/playwright/cards.json` (format
/// `kritzel-theater.story-craft`, open kinds and ids, ADR-0026 and ADR-0028) with their labels,
/// the text the writer is sent and, per tone, the story mood and the looks it starts from;
/// the loaded [CraftDeck]; and the pure deal ([dealCards]: what a story is dealt from the
/// deck; [matchFacts]: the checked true facts its figures match, from the [FactDeck] of
/// `assets/stories/playwright/facts.json`, plan fact-cards); the deck also holds the craft core, the audience and language cards and the step
/// cards the playwright's prompts are built from (plan writer-pipeline). Uses the part `script`
/// only, and `ai_access`'s gateway in its adapter.
///
/// The entry the other parts of `stories` use (`writing`, `maker`, `one_tap`; their domain
/// code uses `playwright_model.dart`); `scripts/check_boundaries.py` enforces it. See
/// docs/modules/stories.md, "Playwright (part)".
library;

export 'domain/craft_card.dart' show CardKinds, CraftCard, StepIds;
export 'domain/craft_deck.dart' show CraftDeck;
export 'domain/deal.dart' show CardPicks, DealtCards, dealCards, surpriseIdea;
export 'domain/fact_card.dart' show FactCard, FactDeck, FactSubject;
export 'domain/fact_match.dart' show matchFacts, mostFacts;
export 'domain/play.dart'
    show
        playName,
        Play,
        PlayItem,
        PlayLine,
        StageBusiness,
        lineRef,
        narratorName,
        narratorNames,
        sceneBreak,
        wordsOf;
export 'domain/play_checks.dart'
    show
        leastLength,
        lengthTolerance,
        linesSaidAt,
        lostOwnLines,
        misgivenOwnLines,
        misgivenProblem,
        maxWordsOf,
        minWordsOf,
        playProblems,
        stageable,
        speakersOf;
export 'domain/play_of_script.dart'
    show isStagingRequest, playOf, saidIn, spokenLinesKept;
export 'domain/play_commission.dart'
    show
        CastPart,
        CommissionFigure,
        CommissionLine,
        saidByOf,
        CommissionText,
        PlayCommission,
        PlayLength;
export 'domain/playwright_port.dart'
    show
        FlaggedCommissionText,
        Planned,
        PlannedPlay,
        Played,
        Playwright,
        PlaywrightAiFailed,
        PlaywrightAiProblem,
        PlaywrightInvalid,
        PlaywrightProblem,
        PlaywrightUnsuitableAnswer,
        PlaywrightUnsuitableRequest,
        StepReceipt,
        WriterSteps;
export 'domain/story_plan.dart' show StoryPlan;
export 'domain/write_play_use_case.dart'
    show
        PlayRun,
        ProgressDealt,
        ProgressEdited,
        ProgressPlanned,
        ProgressPlayed,
        ProgressStaged,
        WriteProgress,
        writePlay;
export 'domain/tone_looks.dart' show ToneLooks, moodLooks;
export 'presentation/craft_deck_provider.dart' show craftDeckProvider;
export 'presentation/fact_deck_provider.dart' show factDeckProvider;
export 'presentation/playwright_provider.dart'
    show playwrightProvider, writerStepsProvider;
