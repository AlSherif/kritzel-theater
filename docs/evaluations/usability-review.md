---
type: Evaluation
title: "Usability review with agent tooling (after the M2.6 batch)"
description: Setup, flows, device matrix and focus points for the usability review after the M2.6 batch; an agent drives the running app on iPhone and iPad simulators through the Dart and Flutter MCP server and Marionette MCP, and reports findings by severity. Run 2026-12-14 with findings U1–U16 (1 Blocker, 4 Major); they feed the UI design exploration and follow-ups in TASKS.md.
tags: [evaluation, usability, ui, marionette, dart-mcp, simulators, i18n, ease-of-use]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T00:30:00Z }
---

# Usability review with agent tooling
Status: prepared 2026-12-14 at the close of the M2.6 batch; run 2026-12-14 (results under "Findings", follow-ups in
`TASKS.md`, M2.6).

TASKS.md, M2.6: "After the batch: usability review with agent tooling". It runs before the UI design exploration
(alongside M4), which takes its findings as input.

## Setup (owner's decisions)
- **Dart and Flutter MCP server** (`dart mcp-server`, ships with the Dart SDK): runtime and layout errors, widget tree,
  hot reload. The owner installed and configured both MCP servers (done 2026-12-14); the session doesn't install
  anything globally.
- **Marionette MCP** (LeanCode): drives the running app with tap, scroll, text entry and screenshots. Licence: Apache-2.0
  (`marionette_flutter` and `marionette_material`, verified on pub.dev 2026-12-14; `scripts/check_licenses.sh` passes).
- **`marionette_flutter`** is only a dev dependency. It is initialised only from a separate debug entry point outside
  `lib/` (e.g. `tool/marionette_main.dart`, run with `flutter run -t tool/marionette_main.dart`), so it never reaches
  release or F-Droid builds. `lib/main.dart` stays unchanged.
- No real drawings of children leave the machine. Use the demo drawings, the synthetic fixtures and the real photos in
  `test/fixtures/drawings/real/`. No OpenRouter key is needed: the AI scan comes in M3.

## Devices and languages
- iPhone simulator (a current 6.1" model) and iPad simulator (11"), each in portrait and landscape.
- German and English (switch the simulator language, or the app's language setting if there is one).
- An Android emulator run is optional; Android phone and tablet are covered by the integration tests in CI.

## Flows to walk
1. Scan a drawing (simulated camera or picking a file), with paper finding and turning.
2. Review: cut-outs, orientation ("How is it drawn?"), brush, lasso, cut line, tap figures. On phones: no role
   questions, compact figure row.
3. "Cut more from this image": add figures to an existing drawing.
4. Library tabs: Stories (placeholder), Figures (all, by drawing, by tag; plate badge), Stage sets, Images, Sounds
   (placeholder); the figure sheet (name, tags, default role, "makes sounds", colours).
5. Stage set editor: base (plate or paper), placing figures with role and "makes sounds", name, description, tags.
6. Stage set from an image: take parts out, preview, "Next", "Change what stays".
7. Wide stage sets: add screens left or right, order and delete them, the way sheet (direction, tile, length),
   "Play through".
8. Try on stage.
9. Theater settings: speaker cues, captions, voice settings.
10. Sample show.

## Focus points (from the M2.6 plans)
- Path strip of the stage set editor on a phone in landscape: does it fit, can it be reached?
- How clear the tile choice in the way sheet is.
- The German term "Bühnenbild" for stage set: understood by a family? (The app says "Kulisse" for a stage set and
  "Bühnenbild" for one screen of it: finding U3.)
- Extras (figures placed on one screen) going along through every screen: expected or surprising?
- How visible the way arrow between screens is.
- "Play through" next to "Save": easy to confuse?
- The phone review without role questions: does anything feel missing?
- The base list keeping its scroll position when switching screens.
- General: touch target sizes (parent and kid together), German texts that overflow, landscape layouts, back
  navigation, empty states, loading indicators during OpenCV work.

## Severity scale
- **Blocker:** a flow can't be finished, or data is lost.
- **Major:** a flow can be finished only with a workaround or with help; wrong or misleading text.
- **Minor:** friction, unclear wording, layout glitches that don't stop the flow.
- **Polish:** visual detail, consistency, ideas for the UI design exploration.

## Findings
Run 2026-12-14 by an agent (Claude Code) with Marionette MCP on Xcode simulators, debug build from
`tool/marionette_main.dart`. Photos came from `test/fixtures/drawings/real/` through the entry point's
`review.queuePhotos` extension, because Marionette can't drive the native photo picker or camera.

**Coverage**
- iPhone 17, German, portrait and landscape: flows 1, 2, 4, 5, 6, 7, 9 and 10.
- iPad Air 11" (M4), English, portrait: flows 1, 2, 3, 4, 8 and 10. Library and stage set editor also checked at text scale 2.0.
- **Not covered:**
  - iPad landscape: this setup has no way to rotate the simulator.
  - English on the phone and German on the tablet.
  - The native picker and camera.
  - Voice output: the simulator has no TTS voices to judge.
  - Android: covered by the CI integration tests.
- No runtime or layout errors appeared in either app log. The only exceptions logged were Marionette's own "element not found" errors during screen transitions.
- **Screenshots are not committed:** they show the real fixture photos. To reproduce a finding, follow its steps.

Severity follows the scale above. Each finding gives its flow, device and language, then what happened, what was
expected, and the follow-up in `TASKS.md`.

### Blocker
- **U1 · Stage set editor loses unsaved work on back** (flow 5/6; iPhone landscape, de).
  - What happened: back (or swipe-back) from a new stage set with a figure placed returned straight to the library. Nothing asked, and the stage set was gone. The stage set editor has no `PopScope`; the review screen has one.
  - Expected: "Discard changes?" when something changed, like the review.
  - Follow-up: usability fixes, part 1.

### Major
- **U2 · Review tools hidden on phones** (flow 2; iPhone portrait, de).
  - What happened: the tool row scrolls sideways, but exactly four tools fit (Auswählen, Verbinden, Schneiden, Figuren antippen). There is no visible cut-off and no scroll cue, so "Trennen", "Malen", "Radieren", the lassos and "Neue Figur" can't be seen.
  - The "Figuren antippen" hint, the only pointer to "Trennen", is cut off after two lines.
  - The flow can be finished only by discovering the hidden scroll. On the iPad the row also overflows, but there a tool is visibly cut at the edge.
  - Expected: every tool reachable at a glance (e.g. wrap, a second row, or an overflow menu), and hints that aren't truncated.
  - Follow-up: part 1.
- **U3 · "Kulisse" vs "Bühnenbild"** (flows 5 to 7; de).
  - What happened: the app calls a stage set "Kulisse" and one screen of it "Bühnenbild" ("Bühnenbild hinzufügen", "2 Bühnenbilder", "1 Bühnenbild lang"). In everyday German both words mean the stage set, so a family can't tell what "Bühnenbild hinzufügen" adds.
  - English ("stage set" / "screen") is clear.
  - Expected: a German word for a screen that doesn't compete with the stage set.
  - Follow-up: the owner decided on "Szene" / "scene" (2026-12-14); renaming task in `TASKS.md`, M2.6.
- **U4 · Figure chooser hides the drawing** (flow 6 "stage set from an image"; iPhone, de). This is a bug.
  - What happened: each part's number badge fills the whole part as an opaque coloured block, so the family can't see which part is which. In `drawing_figure_chooser.dart` (about line 193), a `Container` with `alignment` inside an `Align` expands to the loose constraints.
  - Also:
    - The "taken out" colour (`0xFFC62828`) is nearly the same as part 1's own red.
    - Marionette never reported the part as `selected`. Correction (2026-12-14): the chooser's semantics do report it
      (a widget test checks it); the gap is on Marionette's side.
  - Expected: small badges over the visible drawing, and a clearly different taken-out state.
  - Follow-up: part 1. Fixed on 2026-12-14: small badges, a dark grey taken-out colour.
- **U5 · Offline role pre-sort marks people as scenery** (flows 2 and 4; iPhone, de).
  - What happened: in the family drawing, 3 of 4 people came out as "Fest" (fixed). `presortDefaultRole` marks anything tall or wide as fixed, and the library labels unnamed figures by role, so people read "Fest". In the animal drawing, noise strokes (grass, pencil lines) came out as "Beweglich"/"Movable" figures.
  - Expected: people and animals presorted as actors, and specks or strokes not kept as figures.
  - Follow-up: tune the pre-sort against `expected.json`. Done on 2026-12-14: people 7/7 as actors (3/7 before),
    stroke-like leftovers fixed instead of movable; dropping them was not needed (`docs/modules/drawings.md`).

### Minor
- **U6 · Truncated titles on phones** (iPhone portrait, de): "Figuren: Bild 1 von 2" shows as "Fig…" and "F…", and "Neue Kulisse" shows as "Neue Kulis…". Fixed in part 2: the title gets its own row under the actions on narrow screens (`roomyTitle`).
- **U7 · Scan corners** (flow 1; iPhone portrait, de; moved to the UI design exploration, owner 2026-12-14):
  - The up-arrow badge overlaps the instruction text.
  - After "Drehen" the arrow is half cut off at the screen edge.
  - During work the title falls back to "Bild scannen".
- **U8 · Split badge looks like a button** (flow 2): the scissors badge is only an indicator, and tapping it selects whatever lies beneath. Moved to the UI design exploration (owner, 2026-12-14).
- **U9 · Orientation preselected for every figure** (flow 2): the figure sheet preselects "Von der Seite" and "Schaut nach rechts" for every figure, the sun included, so the guess reads like a decision. Fixed in part 2: guessed from the pre-sorted role (background elements without a direction) and marked "The app's guess" until the family picks one.
- **U10 · No feedback** (flow 2, flow 3; fixed in part 2: "Separated into n figures", a snack bar with the number saved, "No new figures found" with "New figure" brought into view):
  - After "Trennen" the selection clears and the hint stays the same.
  - Saving the review returns home without a confirmation.
  - In "Cut more" the hint says "No figures found. Draw around one with "New figure"" while the six existing figures are shown and "New figure" is off-screen.
- **U11 · Stage set editor order** (flow 5; iPhone, de; fixed in part 2: the selected figure and "Add figures" first, the panel scrolls to a new figure, chips say "Bild vom …"; actors in the base list stay allowed by the owner's decision, the role filter hides them):
  - "Figuren hinzufügen" is the last panel section, below the disabled move buttons, title, setting and background.
  - After adding a figure, the panel keeps its old scroll offset, so the new figure's role and name are scrolled away.
  - The drawing filter chips read just "1" and "2".
  - The base and tile lists offer actors (e.g. "Mama").
- **U12 · Way sheet** (flow 7): the tile choice has no preview of the repeating strip, "Papier" is preselected, and "1 Bühnenbild lang" is unexplained. Focus point answered: the tile choice is not very clear. Moved to the UI design exploration (owner, 2026-12-14).
- **U13 · Phone landscape layouts** (iPhone landscape, de; moved to the UI design exploration, owner 2026-12-14):
  - The action sheets for a drawing (5 actions) and a stage set (tags plus 4 actions) show about 2 items, and the stage set sheet opens with the tag field.
  - The library header and tabs take about 60 % of the height.
  - "Bibliothek" on home is below the fold.
  - The parent gate's "Abbrechen" touches the hold circle.
- **U14 · German word break in settings** (flow 9; iPhone landscape, de): "Scheinwerfer" breaks mid-word in its tile. Fixed in part 2: one-word tile labels shrink instead of breaking (`TileLabel`).
- **U15 · Try on stage with nobody chosen** (flow 8; iPad portrait, en; fixed in part 2: "Play" waits for a figure with a hint, unnamed figures are numbered, "Background", and a "turn the device" hint under the stage in portrait, since iPad multitasking ignores the landscape lock):
  - "Play" is enabled with no figure picked, and the show says "Here come our actors" and stays empty.
  - All figures are labelled "Figure".
  - The screen still says "Backdrop" where the rest of the app says "Background".
  - In portrait the stage is a letterboxed strip.
- **U16 · Text scale 2.0** (iPad portrait, en): library cards truncate their labels ("Mova…", "Backgro…"), and the segmented button's icons shrink. Everything stays usable. Fixed in part 2: the library grids widen with the text size, a one-word card label shrinks to fit, and the view chooser drops its icons above 1.3 × text.

### Polish (input for the UI design exploration)
- "Drehen" turns only the arrow, not the photo preview.
- Two stacked hints and empty bands around the review canvas on a phone.
- The "⋯" menu holds only "Figuren neu finden".
- The figure sheet shows "Hauptfarben: Grau, Grau, Grau".
- The name field says "Name" in the sheet but "Name (optional)" in the review.
- The "Background" card shows the word twice.
- "Tippe" here vs "Tipp" elsewhere.
- In the settings in landscape, the preview scrolls away with the cue choices.
- Progress spinners showed as a tiny dot in every screenshot: needs a human look, may be a screenshot artefact.
- Screen transitions on the simulator often took more than a second (the review and "Cut more" load during the slide): watch on a mid-range phone (see the M5 line on the review's UI-isolate work).

### Works as intended (focus points)
- Path strip on a phone in landscape: it fits and scrolls with a visible cut-off.
- "Play through" (an icon) next to "Save" (a labelled filled button): not easily confused.
- Phone review without role questions: nothing felt missing. The role shows up later in the library (see U5).
- Stage set from an image: the background preview without the taken-out part and the editor with the part placed live work end to end.
- Wide stage sets: adding a screen, the way arrow, the tile marker (it sits under the arrow, Polish) and the play-through with captions and speaking glow work.
- Sample show, parent gate (hold 2 s), theater settings and their live preview.

### Build note
`flutter run` warns that `flutter_tts` lacks Swift Package Manager support ("will become an error in a future version
of Flutter"). Follow-up: watch the plugin, or move to a fork with SwiftPM before Flutter drops CocoaPods.
