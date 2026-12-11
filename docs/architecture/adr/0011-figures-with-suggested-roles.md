---
type: Decision
title: "ADR-0011: Every cut-out is a figure with a suggested role; the script decides who acts"
description: Accepted - drawings keeps a suggested role (actor, prop, background element) and a speech suggestion as descriptive figure data next to the name; they sort, pre-select and are input for the AI, but no longer limit where a figure is used; the story's script alone decides who acts; nothing moves to stories; hooks for figures that are part of another figure or a backdrop.
tags: [adr, drawings, stories, figure-model, roles, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T12:00:00Z }
---

# ADR-0011: Every cut-out is a figure with a suggested role; the script decides who acts
Status: **accepted** by the owner on 2026-12-10 with the approval of the M2.5 batch (plan
[figure-roles](../../plans/m2.5-figure-model-library-4-figure-roles.md)); owner request 2026-12-09, decision on where the role lives 2026-12-10
(FIRST_DRAFT.md, "Owner feedback after the M2 batch", item 2).

**Partly superseded by [ADR-0015](0015-role-free-figures-and-stage-sets.md) (2026-12-10):** its role part (the suggested
role, `speaks`, the review's role tiles and role check, roles as figure data for the AI) moves to placed figures in
stage sets owned by `stories`. Kept: every cut-out is a figure, the script decides who acts, the `partOf` hook.

## Context
Until M2 every figure in `drawings` had a hard kind, `character`, `prop` or `scenery`: only characters could be cast
and speak, characters could never be placed in a backdrop layout, and making a figure a character removed it from
every layout. The owner wants every cut-out to be a figure that any story may use in any part: a bush can be
background in one story and a talking actor in the next. The script model (`story_script`) already allows that: a
`CastMember` refers to any figure by `FigureRef`, and a `BackdropItem` can hold any figure. The storage format v1 and
`.story` files never stored a kind.

The open question was who owns the role. A role in a *story* belongs to that story; a family's marking of what a
figure *is* belongs to the figure. The owner: the marking matters mainly as *input*, it is what the AI uses when
writing.

## Options
1. **Suggestion in `drawings`, use in the script.** `drawings` keeps a suggested role and a speech suggestion as
   descriptive figure data next to the name; the story's script alone decides who acts. Nothing moves.
2. **A role table per story in `stories.sqlite`.** Needs the M4 story store first, duplicates the script's cast and
   splits what is known about a figure across two owners.
3. **Keep the kind as a hard property.** The status quo the owner wants to end.

## Decision
Option 1.
- **Who decides a figure's use in a story:** the story's script, alone. Being in the cast makes a figure act (and
  every role may speak); being a backdrop item or part of a backdrop drawing makes it scenery. `drawings` no longer
  restricts where a figure may be used: layouts accept every figure, and changing a suggestion never touches layouts.
- **What `drawings` keeps:** `SuggestedRole {actor, prop, scenery}` (shown as actor, prop, background element) and
  `speaks` (a suggestion that an actor talks; false for the others, a new actor speaks unless told otherwise). They
  pre-sort and pre-select (the composer's filter, try on stage's cast order), drive the default actor-free backdrop
  (actors and props are painted out, `SuggestedRole.isActor`) and are input for the AI.
- **The role marking is input:** what the family marks is what the AI uses when writing. M3's AI scan pre-fills it;
  M4's LLM format sends suggested role and `speaks` per figure as metadata and gets the cast back. So the review
  makes it a prominent, quick choice (role tiles always visible for the selected figure, and a "Check the roles"
  overview before saving while roles are only guessed), not a detail behind a panel.
- **Storage:** the role is stored as text (`actor`, `prop`, `scenery`) and decoded through one mapping in
  `drawings/data`; drift schema v2 renames `figures.kind` to `suggested_role` (`character` becomes `actor`) and
  `can_speak` to `speaks`, with the app's first drift migration and schema dumps.
- **Formats:** storage format v1 and `.story` are unchanged (no kind in them). The M4 export bundle carries a figure's
  suggestion with its sprite.

### Hook: figures that are part of another figure or a backdrop
A figure will be able to be *part of* another figure or of a saved backdrop. Example (owner, 2026-12-10): a castle is
a fixed part of the backdrop; its gate is cut out as its own figure but belongs to the castle, and so to the backdrop.
Prompt "A knight conquers the castle": the knight hits the gate, the gate wobbles and opens, the knight walks in.
The later model is `PartOf(parent: FigureId | BackdropId, anchor: x/y in 0..1 of the parent's box, label: e.g.
"gate")` in its own table, added by a later migration and deleted with either side (the part figure stays a figure).
This decision must not block it, so:
- `SuggestedRole` is stored as text through one mapping, so a fourth value ("movable part of the background") can be
  added without touching other columns;
- the review's role choice is a row of tiles that can take a fourth;
- no rule assumes a figure is always standalone.
Marking parts, script steps for parts and the AI using part labels are later work (TASKS.md, M6, "Movable parts").

## Consequences
- `FigureKind`, `canSpeak` and `canBeScenery` are gone from the `drawings` barrel; callers use `SuggestedRole`,
  `speaks` and `isActor`. Try on stage offers every figure as cast (suggested actors first), the composer every figure
  (filter chips, background elements by default).
- Existing libraries keep every figure and choice: the migration maps `character` to `actor` and keeps `speaks`.
- Later plans add their drift steps the same way (`drift_schemas/drawings/`, generated test helpers, a migration test).
- The suggestion can be wrong for a story; that costs nothing, because the script decides.
