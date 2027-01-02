---
type: Decision
title: "ADR-0022: Story script format v2"
description: Accepted - one storage format bump (v2, with JSON Schema, fixtures and a v1 → v2 migration) for everything the story spike decided; placement scale 0.1–3 and a role's figure per scene, cast cap six, stage effects (eight kinds, lasting ones ended by an end step, a replacement or the scene end) and figure effects with the effects spike's parameters, ways up and down, transformations, journeys with travellers, an "as drawn" facing, a scene's stage set screen as an opaque ScreenRef that stories resolves before playing and never stores resolved, ClipRef with the TheaterClips port, a free-text stage wish, stored text limits, the story's mood and style, its source drawings and origin; the rules for editing and deleting stage sets that stories use. Amended for format v3 (2026-12-19) - entrances up, down and at a size, the story's brief, system marks and "based on", with a v2 → v3 migration that keeps stored stories playing as before. Amended for format v4 (2026-12-20, unknown parts kept) and v5 (2026-12-22) - looks by open ids, scene changes instead of fades and curtains (written so a v4 app plays them as fades), the story's opening, closing and audience, and the lighting steps.
tags: [adr, story_script, stories, theater, format, migration, effects, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T18:00:00Z }
---

# ADR-0022: Story script format v2
Status: **accepted** 2026-12-19 with plan [script-format-change](../../plans/m4-story-foundations-4-script-format-change.md)
(batch "Story foundations", approved by the owner 2026-12-18 with the recommended answers). Under
[ADR-0003](0003-story-model-first.md) (the story model is the contract); amends [ADR-0006](0006-story-storage-format.md)
(storage format v2) and completes [ADR-0021](0021-spoken-lines-clips-voice-packs.md) (`ClipRef`, `TheaterClips`).

## Context
The [story spike](../../evaluations/story-generation.md) showed what stories need that format v1 can't hold: sizes
when a scene starts (766 of the spike's answers asked for one), more than four roles, a role played by another figure,
transformations, stage effects and figure effects, journeys, ways up and down, and what the writer wishes but the stage
can't play (FIRST_DRAFT.md, "Decided after the story spike", decision 4, and the owner's viewing F1–F4). The
[effects spike](../../evaluations/effects.md) fixed the effect kinds and their parameters. The architecture review of
the batch "Story spike" asked that a scene can stand on a stage set's screen without the theater knowing stage sets
(B4). All of it goes into one bump, so stories are migrated once.

## Decision
1. **Placement scale and figure.** `Placement(role, at, facing, scale = 1.0, figure: FigureRef?)`. `scale` is the
   size relative to the figure's base size, 0.1–3 (the stage set's range; `ScaleStep.factor` widens to the same
   range, still absolute to the base size). `figure` is the role's figure in this scene (null: the cast figure). A
   figure keeps its scene scale and figure while it enters, exits, pans and travels. "Try on stage" and "Play through"
   place stage set figures at their scale instead of a start `ScaleStep`.
2. **Cast cap six.** `ScriptLimits.maxCharacters = 6`: a validation limit, the format holds any number.
3. **Stage effects.** `StageEffectStep(kind, target?, intensity = 0.6, colour?, at?, direction?, duration?)`;
   `StageEffectKind {sparkle, night, day, light, rain, wind, clouds, snow}`. Only a sparkle may target a role
   (around the figure); every other kind targets the stage. `colour` null takes the drawing's colours (palette, 14);
   `at` and `direction` (degrees) are hints for the kinds that use them. Every kind but sparkle lasts: it ends with
   `StageEffectEnd(kind?)` (null: all), with a later step that replaces it, or at the scene end; a
   `duration` (up to 60 s) ends it earlier. One light at a time (night, day and light replace each other), one effect
   per weather kind; particle caps 150 per
   effect, 300 in total (the theater's rules). A lasting step takes its 1 s fade-in on the timeline, a sparkle its
   burst, an end no time.
4. **Figure effects.** `FigureEffectStep(role, kind, strength = 0.6, direction: StageSide?, duration?)`,
   `FigureEffectKind {bow, stretch, squash, tilt, shake, wobble, hop, fallOver, grow, shrink, rest}`, anchored at the
   feet; a duration defaults to the kind's own length and is played exactly (the mood's pace doesn't stretch it). A
   kept pose (fall over and the like) lasts until `rest`, the next figure effect of that role or the scene end.
   `BounceStep`, `WiggleStep`, `SpinStep`, `FlipStep` and `ScaleStep` stay as they are.
5. **Ways up and down.** `StageDirection {left, right, up, down}` for `Pan.toward` and `Travel.toward`; `StageSide`
   stays for entering and exiting. The theater pans and scrolls along y; the stage set editor offers all four.
6. **Transformations.** `TransformStep(role, to: FigureRef, look = sparkle, duration)` with
   `TransformLook {sparkle, spin, none}`; with a placement's `figure` it lets a role be played by different figures.
   `ScriptedStory.figures` lists every cast, placement and transform figure.
7. **Journeys.** `Travel.travellers: List<RoleId>`: these roles stay mid-stage, walking or hopping in place, while
   the backgrounds move; the scene's other placements arrive with the target backdrop. A traveller must be placed in
   the scene. The migration makes every placed role a traveller (v1's "roles keep their places"). A stage set's
   play-through makes the roles that stood on the previous screen travellers.
8. **As drawn.** `Facing.asDrawn`: a figure that hasn't moved shows its sprite as drawn (no turn); after a move the
   display rule of [ADR-0012](0012-figure-orientation.md) applies.
9. **Screen reference (B4).** `ScreenBackdrop(ScreenRef)`: an opaque string; `story_script` never parses it,
   `stories` writes `<stageSetId>/<screenId>` (`screenRefOf`). Before validating and playing, `stories` resolves
   screens (`resolveScreens` over its `ScreenResolver` port in the `library` part; `StageSetScreenResolver` over the
   stage set library, its flat images and the figure catalog): each screen becomes an `ImageBackdrop` of its current
   flat image (fixed figures painted in) plus its palette; live figures come from the story's own cast and placements.
   A story plays a screen as it is now. An unresolvable screen (a deleted set or screen, an import without it) plays
   paper, and so does a `ScreenBackdrop` that reaches the theater unresolved. The resolved script is a play-time copy
   and **never stored**: the stored script keeps its `ScreenRef`s.
10. **Editing and deleting stage sets that stories use** (owner, 2026-12-18; built with the story store): saving a used
    stage set asks "Overwrite" (the N stories play the change) or "Save as a new copy" (a new name; the copy is the
    edited version, the stories keep the original). Deleting a used stage set or screen names the stories behind the
    parent gate, then proceeds; those stories play paper (9).
11. **Recorded lines.** `MediaRef` is renamed `ClipRef` (Dart only; the stored `say.recording` keeps its shape).
    `TheaterClips.clip(ClipRef) → Future<Clip?>` in `theater/domain`; the runner plays a line's clip through
    `AudioPlayback` when one resolves, raced against the stage clock (its duration plus 1 s, then stopped), otherwise
    the voice speaks it (also on an error or without playback). `TheaterScreen(clips:)` is optional; nothing provides
    clips yet. `ClipRef` comes from `story_script`; the theater barrel exports `TheaterClips`, not `Clip`/`ClipFormat` (they clash with
    Flutter's `Clip`).
12. **Texts.** `Scene.stageWish: String?`: what the writer wishes the stage showed but the steps can't (thunder, a
    rainbow, a shaking stage, props); kept, shown to the family, never played. Stored limits, checked by validation in
    code points: a title and a role name 1,000, a line 2,000, a stage wish 2,000; what the writer is asked for stays in
    the LLM format.
13. **Story metadata.** `StoryScript.mood` (`StoryMood {calm, cheerful, exciting, spookyButKind}`, default cheerful)
    and `StoryScript.style` (`StoryStyle {paper, crayon}`, default paper) set how the effects play, per story (the
    theater gets only the script). Since plan effect-looks (2027-01-01) the stage has one
    look and ignores the style ([ADR-0028](0028-looks-are-data.md)). `Story.sources: List<DrawingRef>` (the pictures it came from) and `Story.origin`
    (`ResourceOrigin {madeHere, imported, demo}` in `resources`, [ADR-0020](0020-resources-share-a-vocabulary.md)).
14. **Palette.** `TheaterImages.palette(DrawingRef) → Future<List<int>?>`: a drawing's main colours as ARGB, or null.
    `stories` answers from the drawings library's measured colours, and for a resolved screen from its plate's drawing
    (a paper fill: its own colour or gradient); the sample show and test fakes give their own or null. A changed
    public port of `theater`.
15. **Version and migration.** Storage v2 (`storyFormatVersion = 2`, `schema/story.v2.schema.json`; v1's schema
    kept), every key written and required as [ADR-0006](0006-story-storage-format.md) rules. The v1 → v2 migration
    works on a copy: `sources: []`, `origin: "madeHere"`, `mood: "cheerful"`, `style: "paper"`, scenes
    `stageWish: null`, placements `scale: 1.0` and `figure: null`, travels `travellers` = the scene's placed roles;
    directions unchanged. A v1 document with something only v2 knows (a v2 key, step or backdrop type, `up`, `down`,
    `asDrawn`) is rejected at its path, as the v1 decoder did.

## Consequences
- Every v1 story and `.story` file still loads; fixtures for both versions and a migration test of every v1 fixture
  guard it. A story saved again is written as v2.
- The theater plays everything above; it still knows nothing of stage sets (B4) and nothing of where clips come from.
- The LLM format prototype (`test/eval/story_format.dart`) maps the spike's answers to v2: of 1,726 format needs in
  the 176 stories it plays, 169 remain (a size when a role enters, a way in or out up or down, four effects without
  a kind). The writer (`ScriptAuthor`, next batch) takes the format into `lib/`.
- New validation kinds: `textTooLong`, `travellerNotOnStage`, `effectTargetNotAllowed`; scale, effect and duration
  ranges reuse `parameterOutOfRange` and `durationOutOfRange`.
- Open: the edit and delete dialogs of (10) come with the story store; macros ("hit") and effects aimed at a figure's
  parts with fallbacks come with the writer or M6; a way in or out up or down for a single role (enter/exit) is not in
  the format.

## Alternatives
- **Two bumps** (scale and cast now, effects after the effects spike): rejected, every story would migrate twice.
- **The resolved flat image stored in the story:** rejected (B4), the story would show an old screen after an edit and
  the theater would need to know stage sets to refresh it; the opaque reference keeps ownership with `stories`.
- **A start `ScaleStep` for sizes** (M2's workaround): rejected by the owner (F2), it shows a jump at the scene start.
- **Effects as free text played by guesswork:** rejected, the effects spike fixed kinds and parameters the theater can
  validate and play; free text stays the stage wish.

## Note (2026-12-19, [ADR-0023](0023-theater-performs-stories-keep-formats.md))
The script types of this format live in `stories/script` since plan [theater-performance](../../plans/m4-story-writing-2-theater-performance.md) (the former module `story_script`); stage effect
lifetimes (`replacedBy`) and the particle caps (`ParticleBudget`) are pure rules in the theater's part `effects`
(`effects/domain/effect_rules.dart`). The format is unchanged.

## Amendment: format v3 (2026-12-19, plan [script-format-v3](../../plans/m4-story-writing-4-script-format-v3.md))
Mapping the story spike's answers to v2 left two format needs the writer would hit at once (a size when a role enters:
126 of 176 stories; a way in or out up or down: 36), and the owner's answers of 2026-12-19 asked that a saved story
keep what it was written from, that drafts and samples be marked apart from tags, and that a story can be the basis of
a new one. All of it is one storage bump, v2 → v3, before the writer maps to the format:
1. **Entering size.** `EnterStep.scale` (default 1.0 = the figure's base size, 0.1–3 like `Placement.scale`,
   `parameterOutOfRange` outside): the role enters at that size and keeps it until a `ScaleStep`. Decision 1's "a
   figure keeps its scene scale while it enters" now holds through the step: a role that re-enters comes at its
   step's size.
2. **Ways in and out up and down.** `EnterStep.from` and `ExitStep.toward` are `StageDirection` (left, right, up,
   down). Up enters from above the stage's top edge straight down to its point, down from below the bottom edge; an
   exit up or down walks straight off at its x. A side view entering vertically keeps its drawn look (a straight
   vertical walk doesn't turn it), a top view points along the move, front views never turn. `StageSide` stays for a
   figure effect's side.
3. **The brief.** `Story.brief: StoryBrief?` (prompt, own lines word for word, tone, genre and seed ids as plain
   strings, the chosen stage sets and figures); null for imported, sample and older stories; stored text limits
   (`StoryBriefLimits`: prompt and each line 2,000 code points, at most 100 lines) checked when it is saved. Kept on the
   device; whether a `.story` export carries it is the sharing plan's decision (default then: not exported).
4. **System marks.** `Story.marks`: a list of `SystemMark` (`resources`, [ADR-0020](0020-resources-share-a-vocabulary.md)
   amendment), stored apart from `tags` (`"marks": ["draft"]`, sorted by name, each once; an unknown or repeated mark
   is rejected at its path). Marks are never sent to the AI and don't count against the tag limit.
5. **Based on.** `Story.basedOn: StoryId?` ("Make a new story from this"); version numbers are derived from the chain
   (`versionOf`), never stored; deleting a story rebases the stories based on it onto its own base
   (`rebaseAfterDelete`, applied by the store in the delete's transaction with the prompt screen plan).
6. **Migration v2 → v3** (on a copy, after v1 → v2): `marks: []`, `basedOn: null`, `brief: null`; each enter gets the
   size the v2 stage gave the role as it entered (its scene's placement scale or its last scale step in the scene
   before, else 1.0), so every stored story plays as before; `"left"` and `"right"` stay as directions. A v2 document
   with something only v3 knows (a v3 key, an enter or exit up or down) is rejected at its path. Schema
   `story.v3.schema.json`; fixtures `test/fixtures/stories/v3/` (every v2 fixture's migration plus one with every v3
   field), and every v1 and v2 fixture is tested to migrate to its v3 counterpart.

Consequences: the format needs "a size when entering" and "a way in or out up or down" are gone from the prototype's
mapping (`test/eval/story_format.dart`); the writer (plan [script-author](../../plans/m4-story-writing-5-script-author.md))
maps to v3. The story store's schema is unchanged (the document carries the new fields); the store's handling of marks
and the rebase come with plan [prompt-screen](../../plans/m4-story-writing-7-prompt-screen.md). Rejected: mapping
entrances onto v2 (a visible grow step after entering, the owner's F2), prefixed free tags for drafts (they could be
typed, renamed and sent to the AI), stored version numbers (they break when a story in the middle is deleted). The
lighting spike's per-scene weather, glows and transitions will be their own bump (v4) on top.

## Note: `ClipRef` holds a recording id (2026-12-20, plan [record-in-place](../../plans/m4-story-writing-8-record-in-place.md))
`ClipRef.id` is the id of a recording in `audio` (`RecordingId`); the theater's `RecordedClips` answers `TheaterClips`
from `audio`'s `RecordingCatalog` (the trim points included) and answers null for a recording that is gone or unreadable,
so the line speaks with the voice. The format doesn't change.

## Amendment: format v4, what this version doesn't know is kept (2026-12-20, plan [chain-use-cases](../../plans/m4-one-tap-story-1-chain-use-cases.md))
The first implementation of [ADR-0026](0026-robustness-and-extensibility.md) in the central contract, one additive bump
(v3 → v4) before the batch "One-tap story" sets new marks:
1. **Open system marks.** `marks` holds any well-formed word (`^[a-z][a-z0-9]*(-[a-z0-9]+)*$`, at most 40 characters,
   at most 16 marks, each once); the app reacts to `draft` and `sample` and keeps the others (`SystemMark`,
   [ADR-0020](0020-resources-share-a-vocabulary.md) amendment). A new mark needs no format change.
2. **Unknown keys kept.** Every object the codec reads (the envelope, the story, the brief, the content, the script,
   cast members and their voice, scenes, placements, points, backdrops, canvas items and fills, transitions, travels,
   steps and speakers) keeps its unknown keys in `extras` (`JsonExtras`, `stories/script/domain/json_extras.dart`: an
   unmodifiable JSON map with value equality) and writes them back unchanged after its known keys. The edit operations,
   "Make a new story from this", the change round's merge and the store keep them.
3. **Unknown steps.** A step whose `type` this version doesn't know is an `OpaqueStep` (its JSON as read): valid for
   `validateScript`, kept by every edit, named in the story editor ("a step this app can't show"), skipped by the
   theater, not sent to the writer in a change round (an unchanged scene keeps it, and the round keeps every cast
   member whose id appears in it). What it may name counts as used (a string under `recording` as a recording,
   under `figure` or `to` as a figure), so a delete warns about it.
4. **Unknown mood or style.** It plays as `cheerful` or `paper` and is written back as read (kept in the script's
   extras under its own key). Other closed lists outside steps (facing, directions, transition, backdrop, fill and
   content types, origin) have no safe fallback and still reject the document.
5. **Newer documents.** A document of a newer version is read as far as this version understands it
   (`Story.newerFormatVersion`): unknown keys, marks and steps as above, and a known step that doesn't read becomes an
   `OpaqueStep`; anything else that doesn't read rejects it as `newerVersion` ("Needs a newer app version"). It plays,
   shows the notice "Made by a newer version of the app; some things may be missing" on its card and in the review,
   and is written back with its own version, never downgraded. The store never rewrites a row a newer app wrote (its
   `format_version` column is the writer's version): saving an edit stores a new story based on it, which this app
   then owns.
6. **Migration v3 → v4** changes only the version. Documents of versions 1 to 3 are read as strictly as before (an
   unknown key, step, mark, mood or style is rejected at its path). Schema `story.v4.schema.json`: no
   `additionalProperties: false`, the required keys and known fields' types still checked, an opaque-step branch (a
   `type` that is a string not among the known kinds), marks by pattern; fixtures `test/fixtures/stories/v4/` (the v3
   fixtures migrated, `unknown_parts.json` with an unknown mark, mood, step and keys at every level,
   `newer_version.json`, and the bad fixtures `newer_broken.json`, `bad_mark.json`, `too_many_marks.json`).

## Amendment: format v5, looks, lights and scene changes (2026-12-22, plan [script-format-v5](../../plans/m4-lighting-looks-3-script-format-v5.md))
One additive bump (v4 → v5) for the batch "Lighting & looks", by the looks spike's parameter table and under
[ADR-0026](0026-robustness-and-extensibility.md) and [ADR-0028](0028-looks-are-data.md):
1. **Looks.** The script has a `look` (`StoryLook`: a mood look and a season) and each scene a `look` (`SceneLook`:
   weather, time of day with its `nightStrength`, the role the light falls on, light sources `auto` or `off`, sky
   bodies `auto` or `asDrawn`, renderer variants, and a mood look and season that override the story's). Weather, time,
   mood, season and variants are open look ids (`LookId`, `^[a-z][A-Za-z0-9]{0,39}(\.[a-z][A-Za-z0-9]{0,39})?$`);
   the script checks only their form, the theater plays an unknown id as its axis's neutral look.
2. **Scene changes.** `Fade` and `Curtain` are gone; a `Change` has a kind (fade, cross-fade, paper dissolve, iris,
   paper wipe), a pace (quick 0.6 s, normal 1.1 s, slow 1.8 s), a colour (black, night, paper), an edge (crisp, soft,
   dreamy), the iris's point and the wipe's way. The story has an `opening` (default: a paper dissolve) and a `closing`
   (default: a slow fade) of the same type; a cross-fade only goes between scenes. The first scene's transition is not
   played (the opening covers it); the migration, the writer and code-built shows give it a cut.
3. **A v4 app reads v5 (Decision 11, isaqb F1).** A change is written as `{"type": "fade", "durationMs": <the pace's
   length>, "change": {kind, pace, colour, edge, at, toward}}`, so a v4 app plays a fade of that length and keeps
   `change` in its extras; `look`, `opening`, `closing` and `audience` are new keys after v4's, the new steps unknown
   types, thunder and rainbow make a stage effect step opaque, `variant` is a new key on a known step. A test reads
   every v5 fixture with the v4 rules (frozen at the JSON level, `test/features/stories/library/v4_reader.dart`) and
   checks that it opens, plays its changes as fades and is written back byte-equal.
4. **New steps.** `look` (changes the scene's look at its pace), `glow`, `focus`, `light`, `particles` (magic, impact,
   smoke, or custom with a `ParticleSpec`), `wash` (a `WashSpec`) and `lightingEnd`, each on a `LightTarget` (a role, a
   stage point, a light source of the backdrop by kind and index, or a figure). Thunder and rainbow join the stage
   effect kinds; a stage effect has a `variant` look id. Script rules: at most 24 lighting steps and 2 toolkit uses
   (washes and custom particles) a scene, 12 renderer variants, the toolkit's ranges and a budget of 150 particles
   alive; a light on a role not in the cast is rejected, on a role off stage a warning.
5. **Closed lists outside steps fall back** and keep their value (ADR-0026, rule 2a): a change's kind (fade), pace
   (normal), colour (paper) and edge (soft), a scene look's `nightStrength` (normal), `lightSources` and `skyBodies`
   (auto), a particle shape (dot). Inside a step an unknown value is invalid in a v5 document and makes the step opaque
   in a newer one.
6. **The story's audience** (`StoryAudience` in `stories/library`, beside `Story`): child, teen, adult or another
   well-formed word (`^[a-z][a-z0-9-]{0,31}$`), kept and stored; a malformed one rejects the document. No drift column.
7. **Migration v4 → v5:** `audience: child`; the script's look from its mood (cheerful → cheerful, exciting → exciting,
   calm → calm, spookyButKind → spooky; season none); the default opening and closing; the first scene's fade, curtain
   or pan becomes a cut; a curtain a night fade at the normal pace, a fade a paper fade at the nearest pace; each scene's
   look from the stage effects before its first line (snow, rain, clouds; night or day), else the mood's weather (sunny,
   clear, clear, foggy); every stage effect gets `variant: null`. A key a v4 document already had under a name v5 now
   uses (an unknown key then) moves aside to `<key>V4` and is kept. Documents of versions 1 to 3 stay strict: a v4 or
   v5 key, step or effect kind is rejected at its path. Schema `story.v5.schema.json`; fixtures
   `test/fixtures/stories/v5/` (`good`: the v4 ones migrated and `every_feature_v5.json`; `bad`: the v4 ones in v5 form
   and one per new rule; `newer_for_v4/`: the sample show as a v5 document), `v3/bad/v5_*`.
8. **The codec in five files** (review E8): `story_storage_codec.dart` (the entry), `story_format_json.dart` (shared
   helpers and the read primitives), `story_format_reader.dart` and `story_format_writer.dart`, with the lighting
   objects in `story_format_lighting_reader.dart` and `story_format_lighting_writer.dart`, and
   `story_format_migrations.dart`.

## Amendment: format v6, effects as open ids (2026-12-24, plan [effects-round-2](../../plans/m4-single-effects-round-2.md))
Under [ADR-0030](0030-effects-are-open-hierarchical-ids.md).
1. **Effects are ids.** A stage effect step stores `effect` (an `EffectId`, as the writer wrote it, form-repaired
   only), `strength` (was `intensity`; 0..1, default 0.6), `target`, `colour`, `at`, `direction`, `duration`,
   `variant`, `source` (a `LightTarget`; `{"type": "ambient", "id": "scene"|"sky"}` is new) and `settings` (at most 12
   named words or finite numbers; `more` keeps unread words). A figure effect step stores `effect`, `strength`,
   `direction`, `duration` and `settings`; a stage effect end `effect` or `category` (neither: everything). The closed
   `StageEffectKind` and `FigureEffectKind` left the script; the timeline length of a stage effect is the effect fade
   except for the named bursts (`magic:sparkle` 2.4 s, `weather:thunder` 1 s) or its `duration`.
2. **New fields.** `enter.peek` (a third of the way in and back; the role must be off stage and stays off stage),
   `move.arc` (0..0.5 of the stage height) and `move.roll`, `light.flicker` and `light.edge` (look ids; null: none,
   soft), the change colours `day` and `sunset`.
3. **Validation.** A malformed id, category or setting is rejected as broken (ADR-0026: broken, not unknown);
   `malformedEffectId`, `peekOnStage` and the settings' form are new rules; `effectTargetNotAllowed` is gone (an open
   id may play around a role).
4. **Migration v5 → v6** (older versions chain through it): sparkle → `magic:sparkle`, night →
   `transition:day-to-night`, day → `transition:night-to-day`, light → `light:warm`, rain, wind, clouds, snow, thunder
   and rainbow → `weather:<kind>`, figure kinds → `figure:<kebab-case>`, `stageEffectEnd.kind` → `effect` by the same
   table; `intensity` → `strength`; `source`, `settings`, `peek`, `arc`, `roll`, `flicker` and `edge` get their
   defaults. A version 5 key with a version 6 name moves aside to `<key>V5` and is kept. A kind version 5 didn't know
   is rejected by the migration at its path. Schema `story.v6.schema.json`; fixtures `test/fixtures/stories/v6/`
   (`good` and `bad`, `every_feature_v6.json`, a v7 `newer_version.json`); the test stories load through the migration.

## Amendment: the story's audience is the writer's record (2026-12-24, plan [audience-setting](../../plans/m5-easy-ai-access-content-safety-2-audience-setting.md))
No format change: format v5 already carries the story's `audience` (open word, default `child`; the v4 → v5 migration
writes `child`), so the bump the plan held in reserve (its Decision 3) is not needed.
1. **Stamped by the writer.** Every story the writer makes, every change round and every translation records the
   audience `ai_access` wrote its text under (`AiResult.audience`), not the original's; the system mark
   `extra-audience-rules` records that the family's own extra rules were in force (a copy doesn't keep it). The
   sample stories are `child`.
2. **Read by the theater.** A `child` story, and one with an audience the app doesn't know, plays with the young
   children's limits (gentle effect variants, softer flashes); `teen` and `adult` play as written.
3. The audience a `.story` import may carry above the device's setting opens only behind the parent gate (decided
   2026-12-21; built with the import).

## Amendment: format v7, what the family asked about the cast; no older readers (2026-12-30, plan [one-tap-from-anywhere](../../plans/m5-themes-design-8-one-tap-from-anywhere.md))
Under [ADR-0035](0035-what-the-family-asked-everyone-plays.md).
1. **The brief gains two keys:** `everyonePlays` (a boolean) and `leftOut` (figure ids, each once), written and
   required like every key of the format. The script itself is unchanged.
2. **No migration, no reader for older versions** (owner, 2026-12-30, for every persisted format until the public
   release: "Dont waste work on migration etc. Outdated stories can also just be thrown away."). The migrations
   v1 → v6 of this ADR and its amendments, the schemas v1 to v6 and the fixtures of v1 to v5 are removed; the strict
   reading of versions 1 to 3 and the v4 compatibility test went with them. `decodeStory` rejects a document of
   version 1 to 6 as `olderVersion`; the library lists it as outdated, never opens it and lets the family delete it
   (a save with its id replaces it; an outdated sample is installed again).
3. Schema `story.v7.schema.json`; fixtures `test/fixtures/stories/v7/` (`good` and `bad`, with `newer_version.json` and `newer_broken.json` as v8 documents).
   What a version doesn't know is still kept (the amendment "v4"), and a newer document is still read as far as
   understood.
4. From the public release on a format change carries its migration again, as this ADR decided.

## Amendment: format v8, every own line has a speaker (2026-12-31, plan [own-lines-speakers](../../plans/m5-single-own-lines-speakers.md))
Under [ADR-0044](0044-every-own-line-has-a-speaker.md).
1. **The brief's `ownLines` change their shape:** each item is an object with its `speaker` (an open `kind` and its
   `figures`) and its `text` instead of one string `Name: words`. The script itself is unchanged.
2. **No migration, no reader for v7** (the rule of the amendment "v7"): `decodeStory` rejects a document of version 1
   to 7 as `olderVersion`. The committed fixtures and the sample pack (pack 5) were rebuilt, the same words in the
   same order.
3. Schema `story.v8.schema.json`; fixtures `test/fixtures/stories/v8/` (the "newer version" fixtures are v9,
   `older_version.json` is a v7 document).
4. Plan [story-keeps-its-making](../../plans/m5-story-quality-10-story-keeps-its-making.md) adds optional keys to this
   same v8 as long as no build that writes v8 was released in between, otherwise it takes v9.
