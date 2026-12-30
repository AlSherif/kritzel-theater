---
type: Decision
title: "ADR-0015: Figures are role-free library items; stage sets in stories hold roles and composition"
description: Accepted - figures in drawings become role-free library items (sprite, mask, box, name, orientation, tags, metadata, optional plate recipe); every scanned drawing keeps an automatic background plate (a figure with its cut-outs painted out and the holes filled from the surroundings); stage sets (screens with a base, placed figures with roles and the way between screens) are owned by stories in its first drift database; rendering stays a drawings capability (FlatImages, BackgroundPlates); saved backdrops are handed over to stories idempotently; supersedes the role part of ADR-0011 and the ownership part of ADR-0013.
tags: [adr, drawings, stories, figures, stage-sets, background-plate, migration, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-11T09:00:00Z }
---

# ADR-0015: Figures are role-free library items; stage sets in stories hold roles and composition
Status: **accepted** by the owner on 2026-12-11 with the approval of the M2.6 batch "Library & stage sets" (plan
[background-plates](../../plans/m2.6-library-stage-sets-1-background-plates.md) writes it; the owner's decisions of
2026-12-10 are in FIRST_DRAFT.md, "Library and stage sets").
**Amended by the owner on 2026-12-11 (item 1):** figures keep a *default role* (fixed, movable or actor) and a
default "makes sounds" as the starting values for placing them; see "Amendment" below.

## Context
[ADR-0011](0011-figures-with-suggested-roles.md) made every cut-out a figure that any story may use, but kept a
*suggested role* (actor, prop, background element) and `speaks` on the figure as data and AI input.
[ADR-0013](0013-saved-backdrops.md) made backdrops saved items owned by `drawings`: a paper or drawing base with
per-figure keep or remove, placed figures and a flat image. After the M2.5 batch the owner decided ten points
(FIRST_DRAFT.md, "Library and stage sets"): a figure is a library item without a role; what a figure *does* belongs to
the place where it is used; each extraction also keeps the drawing's background as a figure of its own (the image with
the cut figures painted out, filled believably from the surroundings); a backdrop becomes a *stage set* that can span
several screens and holds roles, names and descriptions for the figures placed in it; stage sets are the start of a
story and are AI input for M3 and M4.

## Options
1. **Role-free figures in `drawings`, background plates as figures, stage sets in `stories`** (the decision below).
2. **Keep roles on figures and let stage sets override them:** two sources of truth for one fact; the AI and the family
   would see a role on the figure that a stage set contradicts.
3. **Stage sets inside `drawings`:** `drawings` would own story-setup knowledge such as roles and settings, and
   `stories` would only read it; the module that cuts figures would grow a second purpose.
4. **A new top-level module for stage sets:** a new module and two new module dependencies for a concept that is the
   start of a story; kept as a seam (see consequences).

## Decision
Option 1.

1. **Figures are role-free** (`drawings`): a figure has its sprite, mask, box, name, orientation
   ([ADR-0012](0012-figure-orientation.md)), tags and metadata ([ADR-0014](0014-figure-and-drawing-metadata.md)), plus
   an optional plate recipe (item 2). No suggested role, no `speaks`; the review has no role choice. Plan
   [role-free-figures](../../plans/m2.6-library-stage-sets-4-default-roles.md) (now default-roles, see the amendment) drops both (schema v8) after the
   handover (item 7) has taken them over.
2. **A background plate is a figure:** `Figure.plate` is a `PlateRecipe?`: `AllCutOutsRemoved` (the drawing's
   *automatic* plate; exactly one per scanned drawing, re-rendered under the same id whenever the drawing's cut-outs are
   saved, deleted only with its drawing) or `ChosenRemoved(Set<FigureId>)` (made on request, a snapshot, deletable).
   Its box is the whole drawing, its sprite an opaque JPEG (no mask file), its view `none`. It is painted by the
   `ActorRemover`, which fills every hole from its surroundings (inpainting for thin holes, a patch-based exemplar fill
   for larger ones; never an assumed paper colour). Plates are listed only where asked for
   (`figures(withPlates: true)`). Other fills (classical, learned on-device, AI image models through `ai_access`) are
   compared by the spike "Hole filling: research and test" (TASKS.md, Evaluations, after M4).
3. **Stage sets are owned by `stories`:** `StageSet(id, title, setting, screens, tags, createdAt, updatedAt)`; a
   `StageScreen` has a base (paper fill or a plate figure, shown contained and centred on paper like an image
   backdrop), placed figures (any figure, at most 24, conventions of the script's `BackdropItem`) and, from the second
   screen on, the *way* in from the previous screen: a direction (the screens form a path) and an optional looping
   segment. A stage set has up to six screens (owner, 2026-12-10). The format holds directions left, right, up and down
   and loops of up to three tiles; until the M4 script format change gives `Pan` and `Travel` up, down and several
   tiles, only left, right and one tile are allowed (trimmed batch, owner 2026-12-10). Stored in `stories.sqlite` (the
   module's first drift database, schema v1; the M4 story store adds its tables there) and `<documents>/stories/` (flat
   images). The model uses `story_script` types (`FigureRef`, `Facing`, `Fill`), so `stories/domain` stays free of the
   `drawings` barrel.
4. **Roles exist only on placed figures:** `StageRole {fixed, movable, actor}` plus `makesSounds` (on by default for
   actors, off for the others), and a name, a description and tags scoped to the stage set; the stage set has a title
   and a setting description. All of it is AI input from M3/M4 (text only, through `ai_access` as before).
5. **Flat image and live layers:** each screen has a flat 2048 × 1152 JPEG of its base plus its *fixed, silent*
   figures. Actors, movable figures and fixed figures that make sounds are *live layers*: on stage they are cast
   members placed by the scene's `onStage`; a fixed one gets no motion steps, so speaker cues can highlight it while it
   stays put. This realises ADR-0013's live-layer hook for whole figures without a script change. Limits that follow
   from the script rules: at most 6 scenes per show (Q8 changed by the owner on 2026-12-10; `ScriptLimits.maxScenes`
   3 → 6 in plan [wide-stage-sets](../../plans/m2.6-library-stage-sets-6-wide-stage-sets.md), a limit, not a format
   change) and 4 cast members until M4 raises the cap; a live figure's starting size is reached by a scale step within
   0.5–2.0 (`Placement` gets a scale with the M4 script format change).
6. **Rendering stays in `drawings`:** it needs OpenCV and the figures' sprites. `drawings` exports `FlatImages`
   (renders a flat image from a recipe of library figure ids, fill or plate, positions and looks, with ADR-0012's
   display rule) and `BackgroundPlates` (plates, plate previews). `stories` calls them and stores the results itself.
   `stories → drawings` already exists: no new module dependency, the level-1 diagram only gets a new arrow label.
7. **Handover of saved backdrops:** `drawings` exports `BackdropHandover` (pending legacy backdrops with each figure's
   starting role; `finish(id)` deletes the legacy row, its tags and its flat image). `stories` imports them on first
   use, idempotently and under the same ids: a paper base stays a paper fill, a drawing base becomes the drawing's
   automatic plate with its kept figures placed at their original places, items stay items; starting roles are
   actor → actor, prop → movable, scenery → fixed, `speaks` → `makesSounds`. The legacy tables stay declared (empty)
   until before the beta.
8. **Supersedes** ADR-0011's role part (suggested role, `speaks`, the review's role tiles and role check, roles as
   figure data for the AI) and ADR-0013's ownership part (backdrops in `drawings`, flat images as drawings, drawing
   bases with per-figure choices). Kept: every cut-out is a figure and the script decides who acts (ADR-0011), the
   `partOf` hook, recipe plus flat image, stable item ids and the live-layer idea (ADR-0013).

## Amendment (owner, 2026-12-11)
Item 1 changes: instead of dropping the suggested role and `speaks`, figures keep them as a **default role**
(`DefaultRole {fixed, movable, actor}`, mapped from the old suggestion: scenery → fixed, prop → movable, actor → actor)
and a default **"makes sounds"** (from `speaks`). They are what a figure gets when it is placed in a stage set and no
other information is available (the owner: "that's what they get when dropped into a scene"); the scan's offline
pre-sort sets them silently, the family edits them in the figure sheet, M3's AI scan may fill them. The review no
longer shows role tiles or asks "Check the roles". Plan
[default-roles](../../plans/m2.6-library-stage-sets-4-default-roles.md) renames the columns in schema v8 (no snapshot
table). This is not option 2: the default is copied once at placement, and the placed figure's `StageRole` stays the
only role a story uses; changing a figure's default later changes no stage set.

## Note: drafts from the AI scan and start sizes (plan stage-set-drafts, 2026-12-17)
The default role now also chooses what a stage set from an analysed image takes out: figures that aren't `fixed` are
taken out of the plate and placed where drawn with their default roles (the family changes the choice in the same
chooser). A figure placed from the editor's chooser starts at a height from its size class (ADR-0017, amendment
"stage sets"); like the default role, the start size is copied once at placement and later changes of the figure
change no stage set.

## Note: a stage set from pictures is a use case (plan chain-use-cases, 2026-12-20)
The core of "make a stage set from pictures" runs without a screen in `stories/stage_sets/domain/
stage_set_from_pictures_use_case.dart` (`StageSetFromPictures`, ADR-0002's use case rule): per picture a plate with the
parts taken out (`choose`: `BackgroundPlates.makePlate`, the parts painted out placed at their original places,
`takenOutFigures` and `startingRole` moved there from the screens), stage set drafts from the choices and the AI scan's
hints (`draft`: one screen per picture joined by ways to the right, or one stage set per picture) and the save with
its flat images (`save`). `makeStageSetFromImages`, the from-image screen and the stage set editor call it; the screens
keep the per-picture chooser, the editor, the plate tidying and the notes. The pure query "which stage sets show this
picture" is `stageSetsShowing` (`domain/picture_stage_sets.dart`). The decisions above are unchanged.

## Amendment: who is given lines (plan eval-inputs, 2026-12-29; its limit on things reversed the same day)
**Reversed in part by the owner on 2026-12-29, see the next amendment:** "a thing has no lines" and "unless the
family gives it a voice" no longer hold. What stays of this amendment: a character is never listed as silent, and
"makes sounds" is a noise, not the right to speak. The text below is kept as the record.

The writer read "makes sounds" as "can speak": a character the scan heard no sound from (six sea animals) was listed
as silent and its story told by the narrator alone, while a campfire, a car or a lamp that "makes sounds" was given
lines. The input check of 2026-12-29 found it; the owner approved the fix the same day, and it was measured before it
was kept (32 stories on the same inputs: stories in which a thing speaks 10 of 16 → 0 of 16, valid stories 16 → 16,
the blind critic picked the play after the fix in 12 of 16 pairs).

- **A character speaks.** The playwright may give lines to every figure whose role is `actor`, by the drawing's facts
  or on a stage set, whatever its "makes sounds" says.
- **A thing has no lines.** A `movable` or `fixed` figure acts, and the narrator says what it does. Its "makes
  sounds" means **a noise of its own** (a honking car, a crackling fire): stage business, never words.
- **Unless the family gives it a voice:** a thing speaks when the family names it as the speaker of an own line, or
  when its name stands in the wish.

`CommissionFigure.speaks` carries the rule (filled by `commissionOf` in `stories/writing`); the cast sheet, the play
step card, the play check and the scan's question for `makesSounds` say the same. Nothing stored changes: the field,
its name, the scan format (3) and the stage set format stay, and so does the theater (a placed figure with "makes
sounds" still says hello in a stage set's show, and a fixed one stays a live layer). **Open (owner):** the stage set
editor's switch still reads "Speaks / makes sounds"; a family that switches it on for a tree to make the tree talk
gets a tree that rustles, unless its wish names the tree. Whether the switch is split, renamed, or gives a voice
again is the owner's to decide. (Decided 2026-12-29: see the next amendment.)

## Amendment: every figure may be given lines (fix things-may-speak, 2026-12-29)
The owner rejected the limit on things the day it merged (PR #263): "i don't see a purpose in forbidding the story
writer from letting objects speak, you twisted the meaning of my setting. … by default all is possible so that the
writer can build the best possible story." And: "if the writer thinks the house on the hill should speak, he can make
it a scene figure. so that roles can follow the story if sensible". On a figure painted into a screen's picture: "if
it's a figure then it is already cut out. if it stays marked 'fixed' it may be painted in the background by the
player, but only then do we know right?"

- **Every figure may be given lines and may make a noise,** a thing and the scenery too. Whether a talking house
  serves the story is the writer's craft, not a rule of the sheet: the play step's card says "A thing or scenery may
  speak if the story needs its voice; its noise is never a line."
- **The sheets describe, they forbid nothing.** The playwright's cast sheet names what a figure is (`character`,
  `thing` or `scenery`: `CommissionFigure.part`, a `CastPart`, from the most active role among the drawing's facts
  and the figure's places on the stage sets) and adds "makes a noise" where the family or the scan marked it. The
  stager's sheet gives the default role and the same mark; neither calls a figure silent. `CommissionFigure.speaks`,
  `StoryRequest.givenVoice` and the play check that turned a speaking thing down are gone.
- **What stays from plan eval-inputs:** a character is never silent, "makes sounds" is only a noise mark, own lines
  stay with their speakers, the scan's question for `makesSounds` is unchanged.
- **A painted figure that speaks is the player's matter, never a limit on the writer.** A placed figure that is
  `fixed` with "makes sounds" off is painted into its screen's flat image; its cut-out stays in the library. When the
  play gives it lines, the stager casts it: the script names the figure, validation accepts it, and the theater plays
  the role as a layer of its own with its voice, caption and speaker cue. No line is dropped: a line whose speaker
  the stager did not cast is said by the narrator, and the stager is asked once to cast the figure
  (`LineNeeds.noRole`). What is not right yet: until the family answers the review's question "take it out of the
  background?" (which makes the placed figure an `actor` in the stage set), the screen's flat image still shows the
  figure too, under its live layer.

Nothing stored changes: no story, stage set, scan or database format, and the switch "Speaks / makes sounds" keeps
its two effects (a fixed figure with it stays a live layer; a placed figure with it says hello in a stage set's
show). **Next (its own plan, owner 2026-12-29):** three roles, scenery (painted into the background), scene figure
(its own piece that stays in its scene, moves a little, speaks and makes noise) and main actor (the cast); abilities
on by default with the opt-out tags "can't speak" and "can't make any noise" in place of the switch; and the story
may raise a figure's role (scenery to scene figure), played live on a background painted without it.

## Amendment: a flat image's picture (plan lighting-part, 2026-12-26)
A plate screen's flat image is 16:9 (2048 × 1152) with the plate contained and centred on paper, so the theater
needs to know where the plate lies to make it the stage opening (the owner's option (a) of 2026-12-26). That
rectangle is **computed, never stored**: `drawings` owns the flat images' one layout rule (`containedInFlat`, with
the renderer's pixel rounding) and gives a plate's rectangle from its figure's `box`, the size of its sprite
(`FlatImages.plateArea`); `stories/stage_sets` maps a flat image to its screen or way tile (`flatOwner`) and serves
it (`FlatPainter.pictureArea`, `StageSetFlats.pictureOf` and `tilePictureOf`, `StageSetCatalog.flatPicture`, and
`StageSetShowImages.pictures` for unstored previews); the theater asks its own port (`TheaterImages.picture`) as it
does for light sources. No stage set, story or scan format changes; a re-cut or refreshed plate gives a new rectangle
at the next show, as it paints a new flat image. `LibraryLightLookup`'s own copy of the contain rule went.

## Note: what a plate still shows is one domain rule (review "Lights & stage" H4, 2026-12-28)
Which cut-outs a plate painted out (the automatic plate: all of them; a plate made on request: its `removed`) and so
which of the AI scan's findings it still shows is one domain function file in `drawings/library/domain`,
`plate_findings.dart` (`paintedOut`, `findingsOnPlate`). The drawn lights (`FigureCatalog.lights`) and the drawn clouds
(`FigureCatalog.clouds`) both read it, per plate (`plate:`; without it the automatic plate), so a stage set's chosen
plate that kept a cut-out light painted shows it as a plate light. The library's data adapter only reads the rows
(plan [review-fixes-lights-stage](../../plans/m5-single-review-fixes-lights-stage.md)). Known limit: a chosen plate
keeps no boxes of its own, so the rule reads its cut-outs as they are now; one deleted or put back since is no
longer counted as painted out; since [ADR-0034](0034-a-figure-put-back-plates-follow.md)'s repaint is built
(2026-12-30) the plate shows the drawing there again, so the reading and the plate agree. A re-cut one counts with
its new box.

## Amendment: a figure that is gone shows again (ADR-0034, built 2026-12-30)
A plate made on request stays a snapshot (it follows no new cut-out and no edited mask), with one exception
([ADR-0034](0034-a-figure-put-back-plates-follow.md), plan
[item-pages-and-links](../../plans/m5-themes-design-7-item-pages-and-links.md)): it never keeps a figure painted
out that no longer exists. When a cut-out is put back into its picture ("Not a figure") or deleted, every plate
whose recipe names it is painted again in place, under the same id, and its recipe loses the figure
(`BackgroundPlates.forgetGone`). Stage sets that show the plate need no change.

## Consequences
- `stories` grows: stage sets next to stories. §11 of the architecture document names the seam: a `stage_sets` module
  if it outgrows `stories`.
- Two databases change in one release (`drawings.sqlite` v7 and v8, `stories.sqlite` v1), so the handover is
  idempotent and crash-safe: a legacy backdrop is deleted only after its stage set is stored under the same id.
- M3's AI scan writes descriptions and may fill a figure's default role (amendment); the AI suggests roles when a figure
  is placed in a stage set.
- Each scanned drawing costs one more JPEG (its automatic plate, about the size of the drawing) and a re-render after
  every save of its cut-outs (seconds on a phone, in a background isolate).
- A plate is stored with the role `scenery` and `speaks = false` (from plan default-roles: `fixed`, silent), so code
  that reads roles treats it as background.
