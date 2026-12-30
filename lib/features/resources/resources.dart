// SPDX-License-Identifier: AGPL-3.0-or-later

/// resources: the vocabulary the modules share about the things the family keeps (ADR-0020):
/// [ResourceRef], [ResourceKind], [ResourceOrigin], the family's tag rules ([normalizeTags],
/// [TagLimits], [countTags]), the descriptive tags by category ([TagSet], [TagCategory]), the one
/// reading of the light and glow words ([LightTags]) and of the sky words ([SkyTags]: a drawn
/// cloud), the reserved system marks ([SystemMark]), the sample pack's file reader ([SampleFiles]) and the
/// [ResourceUsage] port ("where is this used") with its shared loop [usesOfAll]. A shared
/// vocabulary, not a store: each module keeps its own entities, tables and rules.
///
/// Public entry point of the module: other modules import only this file. **Admission rule:**
/// only what is identical for at least two kinds of resources comes here; no kind-specific
/// field, no storage, no Flutter, no dependencies on other modules or packages. Finding things
/// (ADR-0032): [ResourceQuery], what a kind offers ([ResourceFields]) and the one rule
/// ([applyQuery], [matchesText], [optionCounts]). `ResourceInfo` arrives with its first user.
/// See docs/modules/resources.md.
library;

export 'domain/light_tags.dart' show LightTags;
export 'domain/resource_query.dart'
    show
        DropGroup,
        DropText,
        FilterGroup,
        Grouping,
        QueryChoice,
        QueryChoices,
        QueryDrop,
        ResourceFields,
        ResourceGroup,
        ResourceQuery,
        SearchTarget,
        SortKey,
        applyQuery,
        groupsByLabel,
        choicesOf,
        dropsThatHelp,
        matchesText,
        optionCounts;
export 'domain/resource_ref.dart'
    show ResourceKind, ResourceOrigin, ResourceRef;
export 'domain/sample_files.dart' show SampleFiles;
export 'domain/sky_tags.dart' show SkyKind, SkyTags;
export 'domain/resource_usage.dart'
    show
        NoResourceUsage,
        ResourceUsage,
        ResourceUse,
        UnwiredResourceUsage,
        UsageUnknown,
        usesOfAll;
export 'domain/system_marks.dart' show SystemMark;
export 'domain/tag_set.dart' show TagCategory, TagSet;
export 'domain/tags.dart'
    show
        TagCount,
        TagLimits,
        addTags,
        compareTags,
        countTags,
        foldText,
        normalizeTag,
        normalizeTags,
        tagKey;
