// SPDX-License-Identifier: AGPL-3.0-or-later

/// The data entry of `stage_sets`: the one database of `stories` (`stories.sqlite`), which this
/// part holds for every part (ADR-0018 amendment). Only other parts' `data/` may import it
/// (`scripts/check_boundaries.py`); each table belongs to one part, which alone queries it (see
/// docs/modules/stories.md, "Structure (level 2)").
library;

export 'data/stories_database.dart'
    show
        // The library part's tables and what its drift accessor's generated code names.
        $$StoriesTableTableManager,
        $$StoryUsesTableTableManager,
        $StoriesTable,
        $StoryUsesTable,
        Stories,
        StoriesCompanion,
        StoriesDatabase,
        StoryRow,
        StoryUses,
        StoryUsesCompanion;
