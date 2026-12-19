// SPDX-License-Identifier: AGPL-3.0-or-later

/// resources: the vocabulary the modules share about the things the family keeps (ADR-0020):
/// [ResourceRef], [ResourceKind], [ResourceOrigin] and the family's tag rules ([normalizeTags],
/// [TagLimits], [countTags]). A shared vocabulary, not a store: each module keeps its own
/// entities, tables and rules.
///
/// Public entry point of the module: other modules import only this file. **Admission rule:**
/// only what is identical for at least two kinds of resources comes here; no kind-specific
/// field, no storage, no Flutter, no dependencies on other modules or packages. `ResourceInfo`,
/// `ResourceUsage` and `ResourceSearch` arrive with their first users. See
/// docs/modules/resources.md.
library;

export 'domain/resource_ref.dart'
    show ResourceKind, ResourceOrigin, ResourceRef;
export 'domain/tags.dart'
    show
        TagCount,
        TagLimits,
        compareTags,
        countTags,
        normalizeTag,
        normalizeTags,
        tagKey;
