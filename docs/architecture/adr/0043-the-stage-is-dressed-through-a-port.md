---
type: Decision
title: "ADR-0043: The stage is dressed through a port"
description: "Accepted 2026-12-31 with plan design-settings-theater (revision 3, batch 'Themes & design', decided by the executing session under the batch pipeline). The frame around the stage (its marks, the end actions, the 'turn the device' note) and the captions (the subtitle's plate, the speech bubble, the caption fonts and colours) are drawn by the stage's port `StageDress` (`stageDressProvider`). The stage keeps the rules (size, pages, tone, place, the tail's tip) in its domain and passes plain values; the app fills the port with the family's look from `themes` (`lib/app/stage_dress.dart`); unwired, the stage wears `PlainStageDress`. So the stage's compile closure (ADR-0040) still holds no other module's widgets, and the web stage needs no `themes`."
tags: [adr, architecture, theater, stage, captions, themes, ports, riverpod, web-stage, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-31T12:00:00Z }
---

# ADR-0043: The stage is dressed through a port
Status: **accepted** 2026-12-31, decided by the session that executed plan
[design-settings-theater](../../plans/m5-themes-design-13-design-settings-theater.md) (revision 3) under the batch
pipeline (an interface inside the approved scope, no new module, no new dependency between modules), **built** by that
plan. Follows [ADR-0040](0040-the-stage-is-wired-through-ports.md) (the stage is wired through ports) and
[ADR-0031](0031-themes-module.md) (the look lives in `themes`).

## Context
- The plan gives the theater's frame and its captions the family's look: drawn marks, the preset's reading font, the
  plate and the speech bubble of the look (`themes`' `CaptionPlate`, `SpeechBubbleFrame`, `captionTextStyleOf`).
- The plan's task T4d named those `themes` components inside `stage/presentation/caption_overlay.dart`. But the
  stage's compile closure (`theater_stage.dart`, ADR-0040) may hold other modules only through their model entries,
  and `themes` has widgets, fonts and assets, no model entry. `test/architecture/stage_closure_guard_test.dart` fails
  on such an import, and the web stage (`webplayer/webstage`) would have to carry the whole look.
- The same holds for `theater_screen.dart` (the frame's marks and notes).

## Decision
The stage has a port `StageDress` (`lib/features/theater/stage/presentation/stage_dress.dart`, provider
`stageDressProvider`), like `StageSound`:

- **The stage keeps every rule.** `stage/domain/caption_rules.dart` decides the caption's size, its pages and their
  times, its tone (bright or dark, from the scene's light), the subtitle's place, the bubble's place and the tail's
  tip. The overlay measures and lays out. None of this is the dress's.
- **The dress draws.** It answers with the caption fonts a family may choose, a caption's colours and fill for a tone
  and a background, the text style at a size, the subtitle's plate and the speech bubble around a child, a mark of the
  frame (`StageMark`), an end action and the frame's note. It gets plain values (tone, fill, padding, the tail's tip)
  and a `BuildContext`.
- **The app fills it.** `lib/app/stage_dress.dart` (`LookStageDress`, `stageDressOverrides()`, part of
  `stageOverrides` in `lib/app/stage_wiring.dart`) draws with the look of the context: the theater's screen runs
  under the family's look, so the dress needs no state of its own.
- **Unwired, the stage is plain.** The provider's default is `PlainStageDress` (Material icons and buttons, the
  platform's font, black and white plates), not a throwing provider: a stage without a look is a complete stage (the
  web stage, the developer lab, tests that build a stage themselves). `test/architecture/port_providers_test.dart`
  names it as the one port provider with a default.
- The stage's settings screen and its preview (`stage_settings_*`, `stage_preview.dart`) and the part `performance`
  are outside the stage entry's closure and use `themes` directly, as every `presentation/` code may (ADR-0031).

## Consequences
- The stage closure guard and the web stage stay as they are; the web stage shows captions in the plain dress until it
  wires its own.
- A new element of the frame or the captions that has a look needs a method on the port, in both dresses.
- The look's caption rules (contrast, the halo, "Text only") are tested twice: the stage's layout with the plain dress
  (`test/features/theater/stage/caption_overlay_test.dart`), the look's drawing with the app's dress
  (`test/app/stage_dress_test.dart`).
- A future part `captions` below `stage` (the named next cut for the stage's size mark) takes the port with it.

## Alternatives
- **Import `themes` from the stage.** Rejected: breaks ADR-0040's closure, and the web stage would compile the look's
  fonts, definitions and preferences.
- **A model entry `themes_model.dart` with the caption components.** Rejected: they are widgets and painters; a model
  entry is pure Dart (ADR-0041).
- **The captions as a layer the performance puts over the stage.** Rejected: the stage settings' preview, the stage
  set play and the web stage would each need their own captions.

## Amendment: the port lives in the part `captions` (2026-12-31)
- The captions became the part `captions` below `stage` ([ADR-0023](0023-theater-performs-stories-keep-formats.md),
  amendment "The part `captions`"), and the port went with them, as named above:
  `lib/features/theater/captions/presentation/stage_dress.dart`, the rules in `captions/domain/caption_rules.dart`, the
  layout's test in `test/features/theater/captions/caption_overlay_test.dart`. The names, the provider, the plain
  default and the exports of `theater.dart` and `theater_stage.dart` are unchanged.
- **One port, though it also draws the frame** (`frameMark` with `StageMark`, the pause marks included, `endAction`,
  `frameNote`). It has to sit where both users reach it: the caption overlay may not import `stage`, while `stage` may
  import `captions`. Splitting it into a caption port and a frame port was rejected: one look fills both, a second port
  and provider would change the interface the app implements, and the frame's methods are few.
