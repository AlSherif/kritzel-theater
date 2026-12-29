// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model of part `definitions` (domain only), for other parts' domain code (ADR-0023).
library;

export 'domain/interface_sounds.dart'
    show
        SoundId,
        InterfaceSounds,
        SilentSounds,
        LookEvent,
        EventSounds,
        SoundMap;
export 'domain/look_catalog.dart'
    show
        LookCatalog,
        builtInKidsPreset,
        builtInZeichenblock,
        builtInColouredPencil;
export 'domain/look_choice.dart' show GraphiteUse, LookChoice, LookChoiceStore;
export 'domain/look_memory.dart' show LookMemory, LookMemoryStore;
export 'domain/look_definitions.dart'
    show
        PresetId,
        LookPreset,
        ThemeShapes,
        ThemeDefinition,
        MediumRenderer,
        MediumDefinition,
        DefinitionProblem;
export 'domain/look_rules.dart'
    show
        DrawnThing,
        Pace,
        LookTimes,
        paceFor,
        paceOf,
        WritingPlan,
        maxLiftMilliseconds,
        writingSeconds,
        fitWriting,
        GraphiteVariant,
        ScreenVisit,
        ScreenVisits,
        graphiteVariantFor;
export 'domain/look_source.dart' show LookSource;
