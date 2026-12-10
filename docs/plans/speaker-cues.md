---
type: Plan
title: "Speaker cues v1: show who is speaking, and captions as a speech bubble"
description: While a line plays, its speaker gets a visual cue (outline glow, wiggle, spotlight, breathing or a hop) chosen in an app setting with a live preview; the caption can be a bottom band or a speech bubble pointing at the speaker; theater code only, no script format change; plus an always-shown hint on installing premium system voices.
tags: [plan, theater, speaker-cues, captions, settings, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: speaker-cues
revision: 1
mode: detailed
baseline: df69b84
---
# Speaker cues v1: show who is speaking, and captions as a speech bubble

Ticket: none. TASKS.md, M2.5: "Speaker cues v1". Owner decision 2026-12-09 (FIRST_DRAFT.md, "Owner feedback, part 2",
item 11), with the small follow-up "Voice settings: a short hint on how to install premium voices, always shown"
(owner, 2026-12-10), because it touches the same screen. Batch plan 1 of 8 of the M2.5 batch (first because the
owner wants it as early as possible). Mode
**detailed**: new stage visuals that must work with every drawing style, two new persisted settings, a settings
section with a live preview, all at four screen sizes.

## Outcome and scope
- **Outcome:** in every show (sample show, try on stage), while a line is spoken the speaking figure gets the chosen
  cue; the narrator gets a gentle stage equivalent or nothing. A parent picks the cue style ("none" plus five) and the
  caption style (bottom band or speech bubble) next to the voice settings, behind the parent gate, and sees a live
  preview.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of each cue style and of the speech bubble
  in the PR.
- **Non-goals:** no per-story style (comes with the next script or story format change, M4: TASKS.md "Script model:
  every sound has an actor … the speaker-cue style per story"), no cue for sound effects or music (they don't exist
  yet), no loudness-following wiggle (only real audio has a level; TTS gets a steady rhythm), no tints or flashes (M5),
  no use of the figure's main colour (comes with local metadata, plan [local-metadata](local-metadata.md); noted as a
  follow-up there).

## Repository and architecture
- `theater/domain/timeline_runner.dart`: `_say` knows the `RoleSpeaker.role` but passes only the cast name in
  `Caption(speakerName, text)` (`stage_port.dart`). `theater/presentation/theater_game.dart` (`TheaterGame implements
  StagePort`) holds `_onStage: Map<RoleId, FigureComponent>` and a `ValueNotifier<Caption?> caption` read by
  `CaptionOverlay` (bottom band, `caption_overlay.dart`). `FigureComponent` (`figure_component.dart`): layers
  `this` (foot point, size factor) → `_hop` (bob, bounce) → `_turn` (rotation, mirror) → art.
- Settings: `VoicePreferences` (`theater/data`, `shared_preferences`, keys `theater.*`) and `VoiceSettingsScreen`
  (`theater/presentation`, opened from the start screen's gear button in `lib/app/app.dart` behind
  `confirmByParent`). `TheaterScreen` is created by `lib/app/app.dart` (sample show) and
  `stories/presentation/try_on_stage_screen.dart`; its constructor is the public interface.
- Tests: `test/features/theater/` (runner with fakes, Flame game tests, widget tests), `integration_test/
  sample_show_test.dart` (uses `TheaterProbe.pauseWhen` for screenshots).

### Behavior (binding)
- **Who speaks:** `Caption` gains `RoleId? role` (null for the narrator); the runner sets it from `RoleSpeaker.role`.
  `showCaption` starts the cue for that role, `clearCaption` ends it (cue fades out over 200 ms). A role that is not on
  stage (allowed with a warning) gets no figure cue and its caption uses the bottom band.
- **Cue styles** (`SpeakerCueStyle { none, glow, wiggle, spotlight, breathe, hop }`, theater domain), all running on
  the game clock, composed with every gesture or move the figure performs at the same time (a `together` group may
  say and move at once):
  - *glow:* a soft halo along the figure's outline: the sprite's alpha, blurred (radius 3 % of the figure's art
    height), tinted warm gold `#FFC94D`, drawn behind the art inside the turn layer (so it mirrors and rotates with
    it), alpha pulsing 0.45 ↔ 0.8 at 1.2 Hz. Gold reads on white paper and on dark backdrops; a light neutral would
    vanish on paper.
  - *wiggle:* a rock of ±3° about the foot point at 2.5 Hz (a steady speech rhythm) on a new cue layer.
  - *spotlight:* every other figure on stage (not backdrop items) dims to 70 % brightness over 250 ms (a colour
    filter on its art), restored when the line ends.
  - *breathe:* the speaker's size pulses 1.0 ↔ 1.04 at 1.2 Hz, feet kept on the line.
  - *hop:* one hop of 4 % of the stage height over 300 ms when the line starts; nothing afterwards.
  - The cue layer sits between `_hop` and `_turn` (`this → _hop → _cue → _turn → art`) and always returns to rest
    (angle 0, scale 1, no offset) when the cue ends or the figure is removed.
- **Narrator:** glow and spotlight → a soft vignette over the stage (edges darkened up to 25 % alpha), pulsing
  slowly at 0.6 Hz, drawn above the roles and below the curtain; wiggle, breathe and hop → nothing (a moving backdrop
  looks wrong). "Backdrop as speaker" doesn't exist in the script yet; it takes the narrator's rule when it comes.
- **Reduced motion:** when the platform asks for reduced motion (`MediaQuery.disableAnimationsOf`), wiggle,
  breathe and hop are shown as glow.
- **Caption style** (`CaptionStyle { band, bubble }`, independent of the cue): *band* is today's overlay. *bubble*:
  a paper-coloured rounded bubble (same font rules as the band, at most three lines, max width 45 % of the stage)
  above the speaker's head, its tail pointing at the head point (top centre of the figure's current bounds); kept
  inside the stage box (clamped horizontally; below the head if there's no room above); it follows the figure while
  it moves. The narrator and off-stage speakers always use the band. The speaker's name is not shown in the bubble
  (the tail says who speaks).
- **Settings:** stored by theater in `shared_preferences` as `theater.cue` (style name, default `glow`, owner
  2026-12-10) and `theater.caption` (default `band`); reads never fail (defaults), like `VoicePreferences`. The voice
  settings screen becomes "Theater settings" with a new "Stage" section on top: the cue style as six big choice tiles
  (icon + label), the caption style as two tiles, and a live preview: a small 16:9 stage (a `TheaterGame` running an
  internal two-figure demo script with placeholder figures, no voice) where the two figures take turns "speaking" a
  short localized line every 2.5 s with the chosen styles; it updates at once when a choice changes.
- **Premium voice hint (owner, 2026-12-10):** the voice section always shows a short hint (one line plus "How?",
  which expands today's install steps) on how to install premium or enhanced system voices; the full hint card stays
  for the case where the automatic pick is below "enhanced". The system voices stay until the clean neural voice
  evaluation (TASKS.md, Evaluations) has a result. Phone portrait:
  one column; tablet or landscape: tiles and preview side by side. German and English strings.
- **TheaterScreen** reads both settings once when it opens (optional constructor overrides `cueStyle` /
  `captionStyle` for tests and the preview); a show doesn't change style mid-run.
- `TheaterProbe` gains `speakerCue` (`({RoleId? role, SpeakerCueStyle style})?`, null when no line plays) for tests.

### Diagram
```mermaid
flowchart LR
  runner["TimelineRunner (changed: Caption.role)"] -- "showCaption / clearCaption" --> game["TheaterGame (changed)"]
  game --> cue["SpeakerCue on FigureComponent (new cue layer, glow)"]
  game --> spot["spotlight dim + narrator vignette (new)"]
  game -- "caption + speaker anchor" --> overlay["CaptionOverlay (changed: band or bubble)"]
  screen["TheaterScreen (changed)"] --> prefs["StagePreferences (new, shared_preferences)"]
  settings["Theater settings screen (changed: Stage section + preview)"] --> prefs
```
Theater-internal; no new module dependency; the level-1 diagram is unchanged.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Where the style is chosen | app setting with live preview; per story later | no format change in v1 | owner 2026-12-09 |
| Caption style | separate setting: band or bubble | combines with any cue | owner 2026-12-09 |
| Narrator | vignette pulse for glow/spotlight, else nothing | owner allowed "pulse, vignette or nothing"; a vignette never covers the figures | owner 2026-12-09, planner |
| Signal to the stage | `Caption.role` instead of a new port method | the cue lives exactly as long as the caption; one call site | planner |
| Glow colour | warm gold, not white | a light neutral halo is invisible on white paper | planner |
| Settings owner | theater (`StagePreferences`, `theater.*` keys) | it owns the stage and the voice settings (ADR-0004) | planner |
| Default style | `glow` | visible with one figure on stage; spotlight shows nothing then | owner 2026-12-10 |

## Tasks
### T1 — Runner and stage signal
- `lib/features/theater/domain/stage_port.dart` (`Caption.role`, equality), `timeline_runner.dart`,
  `test/features/theater/timeline_runner_test.dart`: the role arrives for role lines, null for the narrator.

### T2 — Cues on the stage
- `lib/features/theater/domain/` (`SpeakerCueStyle`, `CaptionStyle`), `presentation/figure_component.dart` (cue layer,
  glow component, dim), `presentation/theater_game.dart` (start/stop on caption, spotlight, vignette, speaker anchor
  notifier for the bubble), `presentation/theater_probe.dart`; new presentation files as needed.
- Flame tests in `test/features/theater/` (new `speaker_cue_test.dart`): each style starts on `showCaption`, ends on
  `clearCaption` and returns the figure to rest; a cue composed with a concurrent wiggle/move ends in the move's exact
  end state; spotlight dims only the other figures and restores them; narrator gets the vignette for glow/spotlight and
  nothing else; off-stage speaker gets no cue; removing a figure mid-cue leaves no pending effect; reduced motion maps
  motion styles to glow.

### T3 — Speech bubble
- `presentation/caption_overlay.dart` (band or bubble), `presentation/theater_screen.dart` (passes styles and the
  anchor). Widget tests at phone and tablet sizes, portrait and landscape: bubble above the head, clamped at the
  stage edges, below the head near the top, tail points at the head point, narrator uses the band.

### T4 — Settings and preview
- `lib/features/theater/data/stage_preferences.dart` (new), `presentation/voice_settings_screen.dart` (Stage section,
  title "Theater settings", the always-shown premium voice hint), a preview widget, `lib/core/l10n/app_en.arb` + `app_de.arb`; `TheaterScreen` reads the
  settings (constructor overrides). Tests: preferences round trip and defaults (`stage_preferences_test.dart`), the
  screen at four sizes in both languages (choice saved at once, preview updates, the premium hint is shown with a premium
  voice selected too), `theater_screen_test.dart` (the
  stored style is used).

### T5 — Integration test and docs
- `integration_test/speaker_cues_test.dart` (new): opens the settings through the gate, picks glow + bubble, plays the
  sample show, pauses on a role line (`pauseWhen` on `speakerCue`) and on a narrator line; screenshots
  `cue-glow-bubble-<locale>`, `cue-narrator-<locale>`; then spotlight + band, screenshot `cue-spotlight-<locale>`.
  Adapt `integration_test/voice_settings_test.dart` to the renamed screen.
- Docs: `docs/modules/theater.md` (speaker cues, caption styles, settings, layers), architecture §12 glossary
  ("Speaker cue"), `docs/log.md`, `TASKS.md` (tick the line and the voice-hint follow-up; keep the per-story style in M4).

### T6 — Delivery (batch pipeline, first plan)
Branch `feat/speaker-cues` from `main` after the PR with the M2.5 plans is merged. CLAUDE.md batch pipeline: gates,
`/code-review` medium, push, PR, `checks` and `platform` green, merge commit, close-out onto
`feat/review-removed-parts`.

## Verification
- Local gates (CLAUDE.md "Build & test"): format, analyze, `flutter test`, boundaries, SPDX, licences.
- CI: `checks`; `platform` runs Android phone + tablet for this PR (no native change, so no iOS on the PR); the
  iOS phone and tablet run in the next nightly on `main`; a failure there opens the nightly issue, which the next
  session fixes first. Report the iOS result as pending in the PR.
- Manual (owner, pending, not blocking): each style on a real phone with the owner's drawings ("natural, neutral").

## Authority
Edits to the paths in T1–T5 and adjacent tests and generated l10n; the checks above. Agreed extensions (owner batch
approval, CLAUDE.md "Batch pipeline"): **no dependency changes**; **external runs:** GitHub Actions runs on this
branch and PR, `gh run download` of its artifacts; **VCS and remote:** branch `feat/speaker-cues`, commits, push, one
PR to `main`, CI status reads, merge with a merge commit after green `checks` and `platform`, local branch deletion,
`main` pull, prune, creating the next plan's local branch for the close-out; **judgement** as in the batch pipeline.
No force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10: worktree `kritzel-theater-next`, branch `feat/speaker-cues` from `origin/main` c65dad2 (baseline df69b84; the commits in between change only docs, nothing the plan relies on). No pre-existing changes; no open nightly issue.
- T1 done: `Caption.role` (in equality), set by the runner for role lines; runner test asserts it (15 passed).
- T2 done: `SpeakerCueStyle`/`CaptionStyle` (`domain/stage_style.dart`), cue layer + glow + dim in `FigureComponent`, `StageVignette`, cue start/stop + `speakerHead` + `speakerCue` in `TheaterGame`, probe `speakerCue`; `pauseWhen` now also checks after every frame (needed to pause mid-line). `speaker_cue_test.dart` 20 passed, `theater_game_test.dart` green.
- T3 done: band or bubble in `CaptionOverlay` (`SpeechBubble`/`RenderSpeechBubble`: clamped, below the head near the top, tail tip = head), `TheaterScreen` reads `StagePreferences` (pulled forward from T4) with `cueStyle`/`captionStyle` overrides and sets reduced motion; caption overlay tests at four sizes, theater screen tests (15 passed), stage preferences tests.
- T4 done: Stage section with cue/caption tiles and `StagePreview` (live `TheaterGame` demo, `livePreview: false` for settling tests), title "Theater settings" (new key `theaterSettings`, also the start screen tooltip; `voiceSettings` stays as the voice section heading), always-shown premium hint with "How?"; class name `VoiceSettingsScreen` kept (public entry unchanged). Settings tests at four sizes × en/de (27 passed), `app_test` adapted (pumps instead of settling). Full gates: format, analyze, flutter test 588 passed, boundaries, SPDX.
- T5 done: `integration_test/speaker_cues_test.dart` (glow + bubble, narrator, spotlight + band; resets the styles), `voice_settings_test.dart` adapted (no settle while the preview runs); docs: theater module page ("Speaker cues"), glossary, log, TASKS ticked. Local gates green (format, analyze, flutter test 588, boundaries, SPDX, licences, OKF validator 2 known warnings); integration tests not run locally (CI). Intent: push `feat/speaker-cues` to origin and open one PR to `main`.
- Pushed `feat/speaker-cues` (head 6269aa8), PR https://github.com/AlSherif/kritzel-theater/pull/32 opened. Runs: CI 48448088530, Platform 48448088682 (CLA 48448088444 success). `/code-review` medium running in the background.
- Code review (medium) findings, all confirmed and fixed: spotlight when the speaker enters during its line (`_cueNewFigure` restarts the whole cue), speaker leaving mid-line by exit or pan (`_speakerLeft`, leaving pan figures drop their cue), bubble falls back to the band when the line doesn't fit three lines, hop waits until a walk-in ends, preview caption names match the placeholder labels, the Stage section no longer waits for the voice list (`voiceSettingsList` now keys only the voice part). New tests; gates green (flutter test 594). Intent: push the fixes to `feat/speaker-cues` (PR #32).
- Pushed 767f9f0. Runs: CI 48448817718, Platform 48448817711 (CLA 48448814244 success); the earlier runs on 6269aa8 are superseded (CI 48448088530 success).
- Intent: merge PR #32 with a merge commit (head 767f9f0, checks and platform green).
- Merged PR #32 with merge commit 0bf4b3018dc442c7871ae2fe0d1ee0d8899e5764 (head 767f9f0; `checks` and `platform` green: Android phone + tablet, APK build; iOS skipped, pending for the next nightly run). Remote branch deleted by GitHub; fetched with prune; close-out on `feat/review-removed-parts` from origin/main.
- Done: merged as PR #32, 2026-12-10. Pending: iOS nightly run, manual check of each style on a real phone (owner). Not to be resumed.
