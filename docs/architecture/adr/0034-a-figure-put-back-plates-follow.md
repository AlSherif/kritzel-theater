---
type: Decision
title: "ADR-0034: A figure put back into its picture: the plates that hid it are painted again"
description: "Accepted - when a cut-out is put back into its picture ('Not a figure') or deleted, drawings paints again not only the picture's automatic plate but every plate made on request that had painted that figure out, in place and under the same id, so a stage set made from the picture shows the figure in its background again instead of a patch; stage sets and stories that used the figure are named before, through ResourceUsage, and keep playing without it as today. Amends ADR-0013 and ADR-0015 (a plate made on request is a snapshot, except for a figure that no longer exists). Data ownership unchanged."
tags: [adr, drawings, plates, figures, stage-sets, stories, parent-gate, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
---

# ADR-0034: A figure put back into its picture: the plates that hid it are painted again
Status: **accepted** 2026-12-26 by the owner with revision 2 of the batch "Themes & design" ("7. till 8. as
recommended"); proposed 2026-12-25 (usability round 5, questions A6 and
A7; the owner's answer 3 of the same day: any cut-out may be put back without the parent gate, after a question that
names where it is used; deleting keeps the gate). Checked with `isaqb-software-architect` in planning mode. **Built** 2026-12-30 by
plan [item-pages-and-links](../../plans/m5-themes-design-7-item-pages-and-links.md)
(`BackgroundPlates.forgetGone`, called by `FigureDeleter`, the plate backfill and the figure review's save). Amends
[ADR-0013](0013-saved-backdrops.md) and [ADR-0015](0015-role-free-figures-and-stage-sets.md).

## Context
`FigureDeleter` deletes a cut-out and paints the picture's automatic plate again, so the figure's area shows the
drawing. A plate made on request (`ChosenRemoved`: the plate of a stage set made from a picture) is a snapshot and
is not painted again. Once a wrong cut-out is put back after a stage set exists, the stage set skips the missing
figure but its background still has the figure painted out: a patch where the drawing was (round 5, A6). The owner
wants a figure removable from a bad scan at any time, also after a stage set exists.

## Options
1. **Leave it:** the family sees a patch and must make the stage set again.
2. **`stories` repaints:** it would ask `drawings` for a new plate and swap the screen's plate id; a second owner of
   the rule "what a plate shows", and every stage set that shares the plate must be found and changed.
3. **`drawings` repaints its own plates in place** (chosen).

## Decision
1. `FigureDeleter` (both `delete` and `putBackIntoBackground`), after removing a cut-out, paints again **every
   plate of that drawing whose recipe names the figure**: the automatic plate as today, and each `ChosenRemoved`
   plate with the figure taken out of its `removed` set. The plate keeps its id, so stage sets that show it need no
   change. A plate whose `removed` set becomes empty stays a plate (it shows the whole drawing).
2. The refresh is marked and redone at the next start exactly like the automatic plate's
   (`PlateRefreshMarks`, the plate backfill).
3. **The snapshot rule stays for everything else:** a plate made on request does not follow new cut-outs or edits
   of masks. It follows only the disappearance of a figure it had painted out.
4. **Who is told.** Before the figure goes, the screen asks once and names the stage sets and stories that use it
   (`usesOfAll` with `failOnUnknown`, as every delete does). Afterwards they behave as with any missing figure
   today: a stage set skips it (`FlatPainter`, the editor's note "missing figures"); what a story that cast it
   shows is recorded by the plan's first task and not changed. No note is stored on them.
5. **The gate** is a product rule, recorded in `CLAUDE.md` "Targets" and FIRST_DRAFT.md: putting a cut-out back is a
   correction of the scan, with a question but without the parent gate, for every cut-out; deleting keeps the gate.
   In code both run through `FigureDeleter`; only the screens differ.

## Consequences
- The rule "what a plate shows" stays with `drawings`; `stories` changes nothing and gets no new dependency.
- A stored plate's recipe (`removed`) changes as data in the existing column; no schema or format change.
- A stage set's flat image made from such a plate is painted again by `stories` without a change there: a flat's
  key holds a hash of the plate's image (`FlatPainter.stamp`: "a refreshed plate paints a new one").
- One more plate to paint per stage set of the picture; done in the background as today.
