---
type: Plan
title: "M5 · Themes & design · 4/15 · Motion and sound"
description: "Fourth plan of the batch: how the look moves and sounds. The visit pace (slow the first time a screen is shown after an app start, twice as fast afterwards and on coming back; the grown-ups' graphite variant per visit), the three themes' screen changes (tear off and lay down, page turn from a tab or the corner, flicker) with reduced motion, and the interface sounds: a port in themes that the app shell wires to audio's playback under the one sound focus, with a small set of generated sounds, quiet and on by default."
tags: [plan, themes, design, motion, transitions, sound, audio, accessibility, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: motion-and-sound
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 4/15 · Motion and sound

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 4. Inputs: the [design system](../design-system.md)
(sections 6 and 7), [ADR-0031](../architecture/adr/0031-themes-module.md) (the `InterfaceSounds` port), plans 1 to 3
as delivered, `docs/modules/audio.md` (the part `playback` and the sound focus).

Mode **detailed**: a port wired across modules, navigation behaviour in every module, new sound assets.

**When and where:** after plan 3 is merged; worktree `../kritzel-theater-next`, branch `feat/motion-and-sound`.

## Outcome and scope
- **Outcome:** a screen built with `ScreenHeading` knows its visit: headings and icons draw in slowly the first
  time since the app started and fast afterwards and on coming back. Screens change the way the theme says. The
  look has quiet sounds that never talk over speech.
- **Acceptance:**
  - visit tests: first visit slow, second visit and coming back (a route popped above it) at the later pace, a new
    app run slow again; the grown-ups' "random" draws once per visit and is the same for everything on the screen
    (seeded in tests); "by content" gives shaded for a screen marked `pictures`;
  - route tests per theme at phone and tablet size: the change ends within 450 ms, the old screen is not tappable
    during it, the system back gesture and Android's predictive back still work; with reduced motion the change is
    a plain cut;
  - Bilderbuch's page turn starts only from a tab or the page corner, never from a swipe across content;
  - sound tests with a fake player: one sound per event kind, none when "Sounds" is off, none while the sound focus
    is held by a hint, a recording, dictation or a show, none more often than every 80 ms;
  - setting and removing a filter mark plays the medium's existing tape or tab sound (revision 2, usability
    round 5); no new sound file;
  - the sound files: each at most 1.5 s and 40 KB, peak at most −12 dBFS; a test checks length, size and level;
  - an integration test walks home → library → a figure → back on the Android phone and tablet with the kids'
    preset and passes with animations on.
- **Non-goals:** no screen is rebuilt (plans 10 to 13); no chooser or switches on a settings page (plan 5; the
  switches are read from the choice of plan 1); no sounds for the stage; no haptics.

## Repository and architecture
```mermaid
sequenceDiagram
  participant S as Screen (any module)
  participant H as ScreenHeading / VisitPace (themes, changed)
  participant D as DrawnBox (themes/media)
  participant P as InterfaceSounds port (themes, new)
  participant A as audio playback and sound focus (wired by lib/app, new wiring)
  S->>H: build with a screen id
  H->>H: first visit since app start?
  H->>D: draw in, first or later pace
  D->>P: stroke started, kind pencil
  P->>A: play quietly if the focus is free
  A-->>P: played or skipped
```
- **Visit pace** (`components/presentation/visit_pace.dart` on the rules of `definitions`): a `VisitLog` kept by
  `KritzelThemeScope` for the app's run (not stored); a route observer (`kritzelRouteObserver`, added to
  `MaterialApp.navigatorObservers`) tells a screen when it is shown again. `ScreenHeading` takes a `screenId`
  (default: the route's name or the title) and provides `VisitPace.of(context)` to the components below it.
- **Screen changes** (`components/presentation/themed_route.dart`): `themedRoute<T>(builder, {origin})` returns a
  `PageRoute` whose transition comes from the shape language (`paperStrips`: the new sheet is laid on, the old one
  torn off upwards on leaving; `bookPages`: a page turn anchored at `origin`; `neonMarks`: a two-frame flicker and
  a cut). `MaterialApp.theme.pageTransitionsTheme` uses the same builders, so screens opened with a plain
  `MaterialPageRoute` change the same way.
- **Sounds:** `definitions/domain/interface_sounds.dart`:

```dart
extension type const SoundId(String id) {}          // open ids: pencil, rip, pageTurn, tabSlide, marker, dab, tap
abstract interface class InterfaceSounds { void play(SoundId id); }   // never throws, never waits
```
  `assets/themes/sounds.json` maps event kinds to sound ids per medium and theme; the files live in
  `assets/themes/sounds/` (AAC in `.m4a`, mono). `lib/app/look_sound_wiring.dart` implements the port with
  `audio`'s `AudioPlayback` and `SoundFocus` at a fixed low gain and overrides `interfaceSoundsProvider`; without
  the wiring (tests, the gallery) the port is silent.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. "First time" | Per screen, per app run, nothing stored | Owner, 2026-12-23: "slow once per app start, faster after that", "per screen is ok for now" | owner |
| 2. Coming back | Headings and icons draw again at the later pace | Owner, 2026-12-23 | owner |
| 3. Page turn | Only from a tab or the page corner | Owner, Q6 | owner |
| 4. Reduced motion | The device's setting or the app's "Less motion": cuts, finished pictures | Design system §6 | owner |
| 5. Where the sounds come from | Generated by a committed script, `tool/themes/sounds/make_sounds.py` (filtered noise and short envelopes; Python standard library and `numpy` only), written as WAV and encoded with the platform tool the script names; the files are committed | No licence question, no account, repeatable; a recorded CC0 sound may replace one later if its source and licence are recorded in `assets/themes/sounds/credits.txt` | owner Q14, batch question 4 |
| 6. Level | A fixed gain of about −18 dB under the voices' level, no setting for it | Owner: "not loudly"; one switch is enough | owner |
| 7. Focus | A look sound never takes the sound focus: it plays only while nobody holds it and stops when someone claims it | The focus protects hints, recordings, dictation and shows | ADR-0019, T2 |
| 8. If `audio` can't mix a short sound without claiming the focus | Add the smallest read-only query to `audio`'s playback part (`SoundFocus.isFree`) and a `playQuietly` on `AudioPlayback`; no new dependency | The port stays in `themes`; `audio` learns nothing about looks | isaqb |

## Tasks
### T1 — Visit pace
- `VisitLog`, `VisitPace`, `kritzelRouteObserver`; `ScreenHeading`, `DrawnIcon`, `DrawnLogo`, `KritzelButton` and
  `DrawnTile` read it; `lib/app/app.dart` adds the observer.
- Check: visit tests (Acceptance); the gallery's home board shows first and later pace.

### T2 — Screen changes
- `themedRoute`, the three transitions, `pageTransitionsTheme` in `themeDataFor`; reduced motion.
- Check: route tests; `integration_test/app_test.dart` and `story_trip_test.dart` on the Android phone emulator
  locally with animations on and off.
- Stop if: a transition breaks Android's predictive back or iOS's edge swipe. Then that theme gets a plain slide
  with its sound, and the finding goes to the owner.

### T3 — Sounds
- The port, `sounds.json`, the script and the seven files, `look_sound_wiring.dart`, Decision 8 if needed
  (`lib/features/audio/playback/**`, its tests and `docs/modules/audio.md`).
- Components call the port: writing start, a strip torn, a page turned, a tab, a tap.
- Check: sound tests; the file test; on the iPhone simulator and the Android emulator by ear, noted in the PR.

### T4 — Docs and delivery
- `docs/modules/themes.md`, `docs/modules/audio.md`, `docs/architecture/architecture.md` (§5: the shell's wiring
  line; §6: the sequence above without its new marks), the design system (sections 6 and 7), `TASKS.md`,
  `docs/log.md`.
- Batch pipeline; next branch `feat/look-setting`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. If Decision 8 touches `audio`'s native
side (it should not: `audioplayers` already plays assets), the full integration suite on an iPhone and an iPad
simulator locally, reported in the PR. Deferred to the owner: the sounds by ear on the iPhone and the iPad, with
the mute switch on and off; the page turn and the tear by hand.

## Authority
Repository edits in `lib/features/themes/**`, `lib/app/**`, `lib/features/audio/playback/**` (Decision 8 only),
`assets/themes/**`, `pubspec.yaml` (assets), `tool/themes/sounds/**`, `tool/themes_gallery/**`, `test/**`,
`integration_test/**`, `docs/**`, `TASKS.md`. No new Dart dependency, no AI spend. VCS writes as the batch pipeline
describes. Blocking questions: none (batch question 4, generated sounds: answered yes by the owner on 2026-12-25).

## Execution notes (nonbinding)

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T2: sounds through
a port, no `themes → audio`). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: setting and removing a filter mark uses the existing tape or tab sound (one acceptance line); nothing new.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
