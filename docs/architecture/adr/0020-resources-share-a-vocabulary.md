---
type: Decision
title: "ADR-0020: Resources share a vocabulary, not a store"
description: Accepted - a small pure-Dart module resources (domain only, no data, no Flutter, no dependencies) holds what is identical for every kind of thing the family keeps (ResourceRef, ResourceKind, the family's tag rules; later ResourceInfo, ResourceOrigin and the ports ResourceUsage and ResourceSearch with their first users); every module keeps its entities, tables and rules; usage is answered by the using module, search per owner; drawings and stories depend on it, the tag copy in stories is gone. Amended - ResourceUsage built (story-store), and the reserved SystemMark set (draft, sample) apart from tags (script-format-v3).
tags: [adr, resources, drawings, stories, tags, structure, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T06:00:00Z }
---

# ADR-0020: Resources share a vocabulary, not a store
Status: **accepted**: drafted in the [resources and audio spike](../../evaluations/architecture-spike-resources-audio.md)
(decision 3, option a), approved by the owner on 2026-12-18 ("all as recommended", which approves the new top-level
module), built by plan [stories-parts](../../plans/m4-story-foundations-2-stories-parts.md) (2026-12-19).

## Context
Figures, drawings, plates, stage sets, stories and recordings all have a name, a description, the family's tags and
users. The tag rules existed twice: in `drawings` (`tags.dart`) and as a copy in `stories` (`stage_set_tags.dart`)
held equal by an agreement test. Story types b and c search the library; deletes and edits need "where used".
[ADR-0004](0004-data-ownership.md) gives each piece of data one owner and no transactions across modules.

## Decision
- A pure-Dart module `resources` (`lib/features/resources/`, `domain/` only: no data, no Flutter, no dependencies on
  other modules or packages) holds the shared vocabulary:
  - `ResourceKind` (`drawing`, `figure`, `plate`, `stageSet`, `screen`, `story`, `recording`) and `ResourceRef(kind,
    id)`, a value type with the owner's id as a string;
  - the family's tag rules: `TagLimits`, `normalizeTag`, `normalizeTags`, `tagKey`, `compareTags`, `countTags` with
    `TagCount` (identical for figures, saved backdrops and stage sets).
- **Admission rule:** only what is identical for at least two kinds; no kind-specific field, no storage, no Flutter.
  The library views' grouping helpers (`groupByTag`, `groupByDrawing`) stay in `drawings`.
- `ResourceOrigin`, `ResourceInfo` (a read projection: ref, name, description, tags, origin, dates) and the ports
  `ResourceUsage` and `ResourceSearch` arrive with their first users (the story store and the recorded lines), not
  before.
- Every module keeps its entities, tables and rules and projects them to `ResourceInfo` when that comes.
- The using module answers `ResourceUsage` from its own data (an index table written in the user's own transaction);
  providers keep no copies. Across modules it is wired in `lib/app`, across parts inside the module (`stage_sets` of
  `stories` learns its story users this way, implemented in `library`, from plan 5 of the batch "Story foundations";
  it replaces the `StageSetUsage` port review B3 proposed).
- Edits of a used resource ask "overwrite" or "save as a new copy"; deletes name the users behind the parent gate and
  proceed; users fall back (placeholder, voice, paper fill).
- Search is per owner, aggregated by the consumer; no central index.
- Shared metadata widgets live in `lib/core`, parameterised, without rules (rule for new ones; the existing
  `TagEditor` of `drawings` stays where it is).

## Alternatives
- **Convention only** (each module copies the rules, agreement tests keep them equal): a copy and a test per kind and
  rule, no common type for search or usage.
- **A module that owns everything's metadata and tags** (`library.sqlite`): moves data ownership, splits each module's
  writes across two databases without a transaction (ADR-0004) and becomes a god-entity.
- **Per module only:** search and "where used" invented per pair, more tag copies.

## Consequences
- `drawings → resources` and `stories → resources` (level-1 diagram, `architecture-rules.json`); later `audio →
  resources`. `resources` uses no module.
- The tag copy in `stories` and its agreement test are gone; stored tags are unchanged (the same normalization).
- The `drawings` barrel no longer exports `TagLimits` or `TagCount`; users import `resources`.
- A central metadata module stays possible later but is not planned.

## Amendment (2026-12-19, built by plan story-store)
- `ResourceUsage` is built ([story-store](../../plans/m4-story-foundations-5-story-store.md)): `usesOf(ref)` →
  `List<ResourceUse>`, `allUses(kind)` → users per id (one query for a whole tab), and a `changes` stream so a view
  that shows users reloads when they change; `ResourceUse(user, title)` carries the user's title, so the asking module
  names users without reading another module's data. `NoResourceUsage` is the default until wired.
- The answer comes from `stories` (`StoriesResourceUsage`): stage sets from their own table (a figure or plate shown
  on a screen), stories from the `story_uses` index written in the story's own save transaction. `ResourceInfo` and
  `ResourceSearch` still wait for their users.
- Wiring: `lib/app/usage_wiring.dart` (`usageOverrides()`, applied in `lib/main.dart`) points `drawings`'
  `resourceUsageProvider` and, through `storiesUsageOverrides()`, `stage_sets`' `stageSetUsageProvider` at it. A
  `stage_sets` file never imports `library`; the part map is unchanged.
- The rules "overwrite or save as a new copy" (a stage set whose used screens change) and "deletes name the users
  behind the parent gate" are built; the users' fallbacks (a placeholder figure, paper) already existed.

## Amendment: system marks (2026-12-19, plan [script-format-v3](../../plans/m4-story-writing-4-script-format-v3.md))
`SystemMark` (`resources/domain/system_marks.dart`): a closed, reserved set of marks the app sets on a resource to say
what it is to the app (`draft`: a story the family hasn't finished, listed under "Drafts", not shared; `sample`: comes
with the app, origin demo). It is here by the admission rule: one mechanism for every kind (owner, 2026-12-19), though
only stories store marks today. Marks are kept apart from the family's tags: stored in their own list, never typed,
renamed or sent to the AI, and not counted against `TagLimits`. A new mark (e.g. `favourite`) is added by a format bump
of each kind that stores it. `SystemMark.sorted` gives the stored order (by name, each once).

## Amendment: system marks are open (2026-12-20, plan [chain-use-cases](../../plans/m4-one-tap-story-1-chain-use-cases.md), [ADR-0026](0026-robustness-and-extensibility.md))
`SystemMark` is no longer a closed set but an open, well-formed word (`extension type SystemMark(String name)`:
lower-case letters and digits in words joined by single hyphens, starting with a letter, at most 40 characters;
`SystemMark.isWellFormed`, `maxCount` 16). `SystemMark.draft` and `SystemMark.sample` are the known marks
(`SystemMark.known`, `isKnown`); a mark this version doesn't know is read, kept and written back, and features react
only to the known ones (the Stories tab shows chips for those only). A new mark needs no format change. It stays in
`resources` as a rule identical for every kind (the review's D7 proposal to move it into `stories` is withdrawn): the
rule is the shared vocabulary, even while only stories store marks.

## Note: light and glow tags (2026-12-22, plan [glow-tags](../../plans/m4-lighting-looks-2-glow-tags.md))
`TagCategory` gains `light` and `glow` with fixed words (ADR-0017, amendment "lights and glows"); both are figure
categories. They stay in `resources`: the categories and words are the shared tag vocabulary of every description that
carries figure tags. `TagSet.withCategoriesFrom` and `sameIn` are the rule for one row's undo over some categories.

## Note: `LightTags`, the one reading of the light and glow words (2026-12-23, review "Lighting & looks" F2, plan [review-fixes-lighting-looks](../../plans/m4-single-review-fixes-lighting-looks.md))
`LightTags` (`kind` = the first light word, `glow` = the glow words, `optional`, `colour`) joins the vocabulary. It is
admitted because the same words describe two kinds of resources, a figure (its tags) and a drawing (the light findings
its plate keeps, read with `LightTags.fromWords`), and `drawings`, `stories` and `theater` read them the same way; it
carries no kind-specific field. What a light kind does on stage (`sun` → a sun's glow) stays the theater's rule.

## Note: `light` becomes `lightsource` (2026-12-24, plan [effects-round-2](../../plans/m4-single-effects-round-2.md), Decision 9)
`TagCategory.light` is renamed `TagCategory.lightsource` (id `lightsource`; `byId('light')` still returns it, and a
stored `light:<word>` reads as `lightsource:<word>` and is written back as `lightsource:<word>`; the words are
unchanged). The glow words gain `yellow`, `orange`, `colourful` and `cold`. The category names a figure's light
*source*, which a light effect's `source` refers to (ADR-0030); "light" is now the effect. The AI scan's request and
answer keep the wire key `light` until plan B re-measures the scan (owner, Q2); `drawings` maps it beside the request.

## Note: `SkyTags`, the one reading of "this is a cloud" (2026-12-26, plan [drawn-clouds](../../plans/m5-lights-stage-6-drawn-clouds.md); recorded 2026-12-28, review "Lights & stage" H10)
`SkyTags` with `SkyKind` (today one value, `cloud`) joins the vocabulary on the same ground as `LightTags`: the open
kind words the AI scan answers and the family edits describe two kinds of resources, a figure (its tags) and a drawing
(the cloud findings its plate keeps, `drawings`' `plateClouds`), and `drawings`, `stories` and `theater` read them the
same way (`SkyTags.of`, `SkyTags.fromKindWords`). It carries no kind-specific field; what a cloud does on stage
(darkening in rain, drifting with the wind) stays the theater's rule.
