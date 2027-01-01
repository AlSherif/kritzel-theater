// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `playwright` of `stories` (ADR-0038, decision 2): the craft
/// cards' and the fact cards' pure types, the deal, the plan, the play and the playwright's port, without the
/// providers and the adapter, for the domain code of the other
/// parts (`writing`'s request, `one_tap`'s use case). A domain file's whole import closure
/// stays free of Flutter (ADR-0023); `scripts/check_boundaries.py` checks that this file
/// exports only `domain/` files.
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
