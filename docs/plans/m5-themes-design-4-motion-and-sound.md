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
- rev 2, executed 2026-12-29 on `feat/motion-and-sound` from `origin/main` 5b55803d (plan baseline 06016929; plans
  1 to 3 delivered as PRs #254, #260 and #262); the branch started with plan 3's `Done` commit 932fb555 and a clean
  tree. No user changes in the planned files.
- Adapted to what plans 1 to 3 delivered:
  - `ScreenVisits`, `ScreenVisit` and `graphiteVariantFor` exist since plan 1 (`look_rules.dart`); `VisitLog` is the
    per-route keeper on top of them, not a second rule.
  - The gallery's home board already shows the first and the later pace (plans 2 and 3: its pace switch); nothing
    was added there.
  - The app's screens are still Material's (plans 10 to 13 rebuild them), so on the app's screens this plan shows
    as the screen change and its sound; visits, written headings, tabs and taps act wherever the components are used
    (the gallery, tests, later the screens).
  - The theme definitions already carry `screenChange` (`tearOrLay`, `pageTurn`, `flicker`): the change is chosen by
    that word (`ScreenChanges`), an unknown one is a short fade (ADR-0026), and not by a method of `ShapeLanguage`:
    the Material theme is built from the definition's values, without a language instance.
- T1 done: `visit_pace.dart` (`VisitLog`, `VisitPace`, the observer), `ScreenHeading(screenId:)`, `DrawnBox(visit:)`,
  `KritzelThemeScope(visits:, media:)`, `LookScope(byVisit:)`, `lib/app/app.dart` adds `kritzelRouteObserver`.
  Decisions:
  - Components get the visit through the look: `KritzelThemeScope.of` returns the look of the route's visit
    (`drawIn`, the graphite variant, the visit as a token), so `WrittenText`, `DrawnIcon`, `DrawnLogo`,
    `KritzelButton` and `DrawnTile` needed no pace code of their own and "the same for everything on the screen"
    holds by construction. `VisitPace.of` stays for a caller that wants the visit itself.
  - A screen counts visits once a `ScreenHeading` is on its route (the plan's "a screen built with `ScreenHeading`
    knows its visit"); what was built before the heading in the route's first frame joins the visit in the next
    frame (code review).
  - Closing a sheet, a dialog or a menu is no coming back (only a left page is): the screen was visible all along,
    and rewriting its heading after every dialog would be restless.
  - `kritzelRouteObserver` is a function of the context (the log lives in the scope's state), not a global.
  - A given look (`LookScope`: the gallery, golden tests) is shown as it is; visits apply only below
    `KritzelThemeScope` and `ParentAreaScope`, so no golden changed.
- T2 done: `themed_route.dart` (`themedRoute`, `ThemedPageRoute`, `LookPageTransitionsBuilder`, the three changes,
  the back gestures), `themeDataFor(screenChange:)` with the builder for every platform. Decisions:
  - Zeichenblock's sheet comes down from above and is torn off upwards: one movement in both directions, so a back
    gesture can move it with the finger without a jump (a different picture for leaving would need a switch of
    pictures in the middle of a given-up gesture).
  - The system's ways back go through the route's public back-gesture handlers (`handleStartBackGesture` …):
    Android's predictive back from the platform's messages, and on iOS an own edge swipe (20 points or the safe
    area), because Cupertino's detector comes only with Cupertino's transition. The stop condition did not occur:
    both work in every theme (tests by platform messages and by drags).
  - A back gesture let go to leave (the edge swipe and Android's predictive back) goes on from where the finger
    was: the module pops the route itself and ends the user gesture when the change has ended; the route's own
    commit handler starts the change over from the full screen, which the look's changes would show as a jump
    (code review).
  - Reduced motion is the device's setting or "Less motion"; the slow-device fallback of the painter does not cut
    the screen changes (it is about drawing in). With reduced motion a screen change makes no sound.
  - A page turn is a clip that uncovers the page from the origin with a shaded fold, no shader and no 3D: cheap on
    the slow tablets of the speed check.
- T3 done: `interface_sounds.dart`, `sound_codec.dart`, `assets/themes/sounds.json`, `look_sounds.dart`,
  `tool/themes/sounds/make_sounds.py` with the seven files, `made.json` and `credits.txt`, `audio`'s `QuietPlayback`
  and `SoundFocus.isFree` (Decision 8 was needed), `lib/app/look_sound_wiring.dart`. Decisions and deviations:
  - **iOS plays no look sounds yet (needs the owner; `TASKS.md`).** `audioplayers` has one audio session for the
    whole app on iOS, which the app keeps in the `playback` category so shows and hints are heard with the silent
    switch on. A look sound in that session would ignore the silent switch and stop the family's music; switching
    the session to `ambient` for a sound would silence a hint or show that starts right after a tap. Both are worse
    than silence, and the fix (an ambient player of our own in `ios/Runner`) is native code outside this plan's
    paths. Android plays them as interface sounds (`assistanceSonification`, no audio focus), which follow the
    ringer mode. The plan's "by ear on the iPhone simulator" check has nothing to hear.
  - `playQuietly` is its own small port `QuietPlayback` beside `AudioPlayback`, not a method on it: every show's
    player and five test fakes implement `AudioPlayback` and would have had to grow a method they never use.
  - Python's standard library only (no `numpy`: it is not installed here, and the sounds need none); encoded with
    macOS's `afconvert`; the script decodes each encoded file again and records its length, peak, size and SHA-256
    in `made.json`, which the Dart test checks against the limits and the committed files (a Dart test can't decode
    AAC). Masters peak at −16 dBFS because the encoder overshoots by up to 2 dB; the files peak at −14.1 dBFS or
    lower, 0.07 to 0.52 s, 4.6 to 7.6 KB.
  - Level (Decision 6): the files' −14 dBFS or lower, played at half (−6 dB): about 18 to 20 dB under a voice at
    full level.
  - The map is by medium, then theme, then the event: writing is the medium's (pencil, dab, marker), the screen
    change the theme's (rip, page turn, marker). The filter mark's "tape or tab sound": `rip` for Zeichenblock's
    tape, `tabSlide` for Bilderbuch's ribbon, `marker` for Nachtmarker; no new file.
  - A plain tap waits 40 ms and gives way to what it set off; otherwise every button that opens a screen would be
    a tap and never the rip (the 80 ms rule lets only the first sound through).
  - Only a written text's start sounds (the design system's "a pencil stroke while a heading is written"), not
    every icon.
  - The gallery stays silent (the plan: "without the wiring (tests, the gallery) the port is silent").
- T4 done: `docs/modules/themes.md`, `docs/modules/audio.md`, `docs/architecture/architecture.md` (the shell's
  wiring in section 5, a runtime sequence in section 6, the look's rule in section 8), `docs/design-system.md`
  (sections 6, 7 and 9, "As built"), `docs/log.md`, `TASKS.md` (the line ticked, the iOS follow-up, the owner's
  checks); the `document-with-okf` impact check found one stale table row (fixed); the validator is conformant with
  its 5 known warnings. No new ADR: ADR-0031 already decides the port.
- Added beyond the plan's list: `integration_test/look_motion_test.dart` (the acceptance's device walk: home →
  library → a figure → back, once with animations and once with reduced motion; it sets the flag itself, so both run
  on CI's emulators whose animations are off) and a "Screen change" page in the developer gallery, where the page
  turn and the flicker can be seen before plan look-setting brings the chooser.
- Device check (my own emulators, API 34, Pixel 7 and Pixel Tablet profiles, created for this and deleted
  afterwards; `--flavor play`): `look_motion_test.dart`, `app_test.dart` and `story_trip_test.dart` pass on the
  phone and the tablet, each with the device's animations on and off (12 runs). The first run found a real fault:
  `audioplayers`' default position updater asks for a frame as long as a sound counts as playing, and a low-latency
  player never reports its end, so after the first rip the app drew frames for ever (and `pumpAndSettle` never
  returned with animations on); the quiet players now have no position updater, with a test. Nobody has heard the
  sounds: the emulators ran without audio, and the by-ear check is the owner's (`TASKS.md`).
- Code review (`/code-review`, medium): 7 findings, all confirmed and fixed with tests: a sound could start after a
  claim of the sound focus (a stop counter in the quiet player); two plays could make two players (one future per
  sound); the iOS edge strip took horizontal drags where no swipe back was possible (it takes a touch only when one
  is); a back gesture let go jumped on iOS (easing switched on) and on Android (the route's commit handler starts
  over): both now leave from where the finger was; what was built before the heading joined the visit late (now in
  the next frame); with reduced motion a left screen stayed for the change's time (now gone at once).
- No golden was added or changed; `goldens.yml` was not needed. Size marks: `stories/writing` is past its mark as
  before this plan (not touched).
- Local gates on the final state: format, analyze (no issues), `flutter test` (5,662 passed, 163 skipped),
  boundaries (0 violations), SPDX, licences, website and store texts, `make_sounds.py --check`, the docs validator.
- Next (remote writes): push `feat/motion-and-sound` (with plan 3's `Done` commit 932fb555) and open the pull
  request `feat(themes): motion and sound`; not merged by this session (the coordinator watches CI and merges).
- Pushed 2026-12-29: head a8834330; pull request #266 (https://github.com/AlSherif/kritzel-theater/pull/266); runs
  CI 52488705676, Platform 52488705735, Goldens 52488705601, CLA 52488706145. Handed back to the coordinator, which
  watches CI and merges. (This line is an unpushed local commit: no notes-only push.)
- CI on a8834330 (Platform run 52488705735): every job green except `android-test (tablet 3/3)`, two files:
  - `look_motion_test.dart`, "with animations": no sheet was seen under way. The test looked one 50 ms pump after
    the tap, and the device binding draws frames by itself, so on an emulator with frames of 0.7 to 4.2 s the 380 ms
    change was over before the test looked. Fixed in the test: the change is stretched a hundredfold
    (`timeDilation`) while the test looks at it, in both directions, and the route's animation status and the
    theme's builder are checked too. Fixed in the code on the way: with reduced motion a left screen was gone one
    frame late (at the change's first tick); it is gone with the status change now.
  - `story_audience_test.dart` (en): the card read `child` right after the tap on `little`. Not this plan's:
    the card shows a choice only after `shared_preferences` stored it, and the test reads it after one
    `pumpAndSettle`; no code of this plan runs there (animations off: a cut, no sound; Material's radios; neither
    file is touched by the branch). Not reproduced locally (tablet emulator with software rendering under full CPU
    load, 3 runs; phone 1 run). No earlier failure of this test found in the last nine failed Platform runs. Left
    as it is (no loosening); a follow-up line in `TASKS.md`.
- Seen in the CI log: `OnBackInvokedCallback is not enabled for the application`: Android's predictive back does not
  reach the app until the manifest switches it on (outside this plan's paths; a follow-up line in `TASKS.md`).
- After the fix: `look_motion_test.dart` and `story_audience_test.dart` pass on my tablet emulator (software
  rendering, two cores, animations off, the machine's CPUs under full load; 3 runs each) and, with `app_test.dart`,
  on the phone emulator the same way; format, analyze and the themes and shell tests pass. Next: push the fix with
  the notes commit and refresh the pull request's links.
- Outside the Authority paths: `lib/features/audio/audio.dart` (the module's barrel: two export lines for
  `QuietPlayback` and `DeviceQuietPlayback`, without which the shell could not reach the port Decision 8 adds in
  `playback/`). `test/architecture/developer_build_guard_test.dart` got the two new asset
  entries (its list wants a deliberate edit for a new asset folder; `test/**` is in the paths).
- Done: merged as PR #266 (merge commit 3609b266, 2026-12-29; after the first CI run the device test's look at
  the change was made robust to slow frames; one rerun of the known flaky `wide_stage_sets` test). Not to be resumed.

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T2: sounds through
a port, no `themes → audio`). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: setting and removing a filter mark uses the existing tape or tab sound (one acceptance line); nothing new.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
