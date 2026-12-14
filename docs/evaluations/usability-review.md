---
type: Evaluation
title: "Usability review with agent tooling (after the M2.6 batch)"
description: Setup, flows, device matrix and focus points for the usability review after the M2.6 batch; an agent drives the running app on iPhone and iPad simulators through the Dart and Flutter MCP server and Marionette MCP, and reports findings by severity. The findings feed the UI design exploration and follow-ups in TASKS.md.
tags: [evaluation, usability, ui, marionette, dart-mcp, simulators, i18n, ease-of-use]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T00:30:00Z }
---

# Usability review with agent tooling
Status: prepared 2026-12-14 at the close of the M2.6 batch; the review runs in its own session, started by the owner.
Findings go into "Findings" below and into `TASKS.md` under the right milestone.

TASKS.md, M2.6: "After the batch: usability review with agent tooling". It runs before the UI design exploration
(alongside M4), which takes its findings as input.

## Setup (owner's decisions)
- **Dart and Flutter MCP server** (`dart mcp-server`, ships with the Dart SDK): runtime and layout errors, widget tree,
  hot reload. The owner installed and configured both MCP servers (done 2026-12-14); the session doesn't install
  anything globally.
- **Marionette MCP** (LeanCode): drives the running app with tap, scroll, text entry and screenshots. Licence reported
  as Apache-2.0: verify it before adding the package, and run `scripts/check_licenses.sh`.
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
- The German term "Bühnenbild" for stage set: understood by a family?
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
To be filled in the review session: one entry per finding with severity, flow, device and orientation, language,
screenshot path, what happened, what was expected, and the follow-up (task line in `TASKS.md` or "none").
