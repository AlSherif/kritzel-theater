---
type: Plan
title: "M5 · Themes & design · 15/15 · Speed check and close-out"
description: "Last plan of the batch: every converted screen measured. The frame-time bench over all screen groups in all four presets on the Android tablet emulator and an iPhone simulator, memory of the picture cache, the app's size, fixes for whatever misses its limit, the look check's leftovers removed, the owner's real-device checks listed (iPhone, iPad, a cheap Android tablet when one is at hand), and the batch close-out."
tags: [plan, themes, design, performance, memory, device-checks, close-out, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-speed-check
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 15/15 · Speed check and close-out

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 15. Inputs: plans 1 to 14 as delivered,
`docs/evaluations/design-speed.md` (plan 2: method and first numbers), plan 2's limits (Decision 5) and
slow-device rule (Decision 6), the [effects evaluation](../evaluations/effects.md#on-a-tablet) (why an emulator
says nothing about a slow graphics chip).

Mode **detailed**: measured limits decide whether the look ships as built. No diagram: measurement and fixes.

**When and where:** after plan 14 is merged; worktree `../kritzel-theater-next`, branch `feat/design-speed-check`.
As the batch's last plan it carries the close-out (`CLAUDE.md`, "Batch pipeline").

## Outcome and scope
- **Outcome:** numbers for every screen group in every preset, fixes where a limit was missed, and one list of what
  the owner checks on real devices.
- **Acceptance:**
  - the bench's screen list (filled by plans 6 to 13) runs unattended: per screen and preset a first visit, a later
    visit and a scroll or drag where the screen has one; one JSON line each;
  - on the Android tablet emulator (Pixel Tablet image as in CI, cold boot, animations on for the bench,
    `android_settle.sh` first): UI-thread build and paint p90 at most 8 ms in a profile build, or 16 ms where only
    a debug build runs; raster times reported, not judged;
  - revision 2, two cases from usability round 5 on the Android tablet emulator, within the same limit: typing
    five letters into the Figures tab's search field with 200 made-up figures in the grid, and opening the filter
    side panel there;
  - on the iPhone simulator the same list, reported;
  - memory: after visiting every screen once in each preset the picture cache stays inside its budget and the
    app's resident memory is at most 60 MB above the same walk at the batch's baseline (measured on the Android
    tablet emulator);
  - size: the release APK and the iOS app grow by at most 6 MB against the baseline (fonts, stroke data, sounds,
    icons);
  - the theater's own bench (`KRITZEL_LAB=bench-all`) is within 5 % of its numbers before the batch;
  - every miss is fixed, or listed with its numbers, its cause and a proposal for the owner;
  - `tool/look_check*` does not exist on `main` (it never did; a test asserts no file under `tool/` or `lib/`
    embeds base64 font or image data), and no golden or gallery asset comes from a real drawing
    (`test/architecture/no_real_drawings_guard_test.dart` passes; the goldens' sources are listed in
    `test/features/themes/goldens/README.md`).
- **Non-goals:** new components or screens; tuning the stage's effects; a real-device lab.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. What the emulator proves | UI-thread cost and memory, not graphics speed | It has no real graphics chip; the look check ran at about 10 frames a second on the emulators and at 60 on the iPhone | look check, effects evaluation |
| 2. What decides | The owner's real devices: build and raster p90 at most 8 ms and at most 1 frame in 100 over 16.7 ms while a screen draws in | The limit of plan 2 | plan 2 |
| 3. If a real device misses | The slow-device rule already shows finished pictures there; the finding goes to `TASKS.md` with the device and the numbers | The app must stay usable on a cheap tablet | plan 2 |
| 4. CI | No frame-time gate in CI; the bench is a local, documented run. A widget test keeps the strokes-per-frame rule of plan 2 | CI emulators vary too much to gate on times | CLAUDE.local.md |

## Tasks
### T1 — Run the bench
- Baseline numbers first (the commit before plan 1, `main` at the batch's start): the walk's memory, the app's
  sizes, the theater's bench.
- The full list on the Android tablet emulator and the iPhone simulator.
- Check: `docs/evaluations/design-speed.md` holds the tables (device, build mode, screen, preset, visit, p50, p90,
  max, frames over 16.7 and 33 ms, memory, sizes).

### T2 — Fix the misses
- Typical fixes, in the owning part of `themes`: a picture kept instead of repainted, fewer strokes in a fill, a
  smaller cache key space, a tile painted once for a grid.
- Check: the missed cases again; the goldens unchanged or updated with a reason in the PR.
- Stop if: a miss needs a different painting approach (for example pre-rendered pictures shipped as assets).
  Report it with numbers instead.

### T3 — The owner's checks
- One list in `TASKS.md` and the PR, each with the exact command:
  - iPhone 12 Pro Max and an iPad, profile build: the bench
    (`flutter run --profile -t tool/themes_gallery_main.dart --dart-define=KRITZEL_LAB=look-bench -d <device>`),
    then the app itself: first start, all four looks, home, the library, one scan, one story, one show, settings,
    sounds with the mute switch on and off, text size at the largest setting, "Reduce Motion" on;
  - a cheap Android tablet, when one is at hand: the same bench and walk (the open `TASKS.md` line "measure on an
    older Android tablet" is linked);
  - VoiceOver and TalkBack: home, the library and one scan by ear (the look check tested what is announced, nobody
    listened yet);
  - neon on an OLED screen, and the grain's size on each display.

### T4 — Close-out
- `document-with-okf` over the batch; `docs/design-system.md`'s status to "built"; `docs/modules/themes.md`
  complete; `docs/architecture/architecture.md` §11 (two drawing toolkits; the module's size); the three M5 design
  lines and the exploration line in `TASKS.md` ticked or narrowed; `CLAUDE.md` "Batches"; `docs/log.md`.
- The batch pipeline's close-out on `docs/close-themes-design`; afterwards the architecture review of the batch
  (`CLAUDE.md`, "Architecture review after each batch").

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. The bench runs are local and reported
with their numbers; a run that could not be made is reported as pending. Deferred to the owner: T3's list.

## Authority
Repository edits in `lib/features/themes/**`, presentation code of any module for a measured fix,
`tool/themes_gallery/**`, `test/**`, `docs/**`, `TASKS.md`, `CLAUDE.md`. No new dependency, no AI spend, no paid
runner. VCS writes as the batch pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 11): two bench cases (typing in the search field over 200 figures; opening the filter side panel on the Android tablet); the screen list is filled by plans 6 to 13.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
