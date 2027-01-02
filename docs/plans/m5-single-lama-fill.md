---
type: Plan
title: "M5 · Single plan · The better background: LaMa fills the holes behind the figures"
description: "LaMa, the on-device model that fills the holes behind cut-out figures better than today's fill, goes into the app before the beta (owner, 2027-01-02). Today's fill stays first, so nobody waits; afterwards, while nothing else runs, the app paints the same background again with LaMa and replaces the picture in place. Only backgrounds painted from now on are improved, older ones stay as they are. Bundled as one pinned pack through PinnedPack (plan app-size, built first): 106 MB, the app about 286 MB on Android. A memory check, a time limit and a memory of crashes keep a weak device on today's fill. First task: measure it on the slow tablet. Before the merge the owner compares both fills on the made-up drawings. No new screen, no network, no new dependency; 0 USD."
tags: [plan, lama-fill, drawings, background-plate, inpainting, onnx, models, samples, adr, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T12:00:00Z }
contract_version: 3
plan_id: lama-fill
milestone: M5
batch: single
revision: 2
approval: 'approved by the owner 2027-01-02 as recommended ("Lama plan and deleting recreatable files as recommended"): Q1 A, Q2 A, Q3 A'
mode: detailed
baseline: dcd826ca
---
# M5 · Single plan · The better background: LaMa fills the holes behind the figures

Ticket: none. `TASKS.md`, M5: "LaMa local fill". Measurements: the spike's report
[inpainting-models](../evaluations/inpainting-models.md).

Written on Opus at the coordinator's request, like [app-size](m5-single-app-size.md). Executes on Opus, **after app-size is
merged**: it uses that plan's `PinnedPack`, bundle check and size check.

Mode detailed: a model that needs a lot of memory, background work, and pictures a family already has.

**Approval:** approved by the owner on 2027-01-02 as recommended ("The owner's answers"). No further approval is needed.

## In short

- When a figure is cut out, the app paints the hole behind it. Today's fill leaves pale blobs and copied pieces. LaMa was
  better in 8 of 9 photo cases and equal in one (2026-12-20), and invented nothing.
- **Nobody waits for it.** The app paints today's fill first, as now. When the device is free, it paints the same
  background again with LaMa and swaps the picture.
- **Older backgrounds stay as they are.** Only what is painted from now on gets better.
- **It needs about 1 GB of memory for a few seconds.** A device that can't give that, or takes too long, keeps today's fill.
  Nothing breaks and no message appears.
- **The slow tablet decides first.** Task 1 measures it there before anything is built into the app.
- The app grows by about 98 MB, to about 286 MB on Android and 279 MB on iPhones. Everything stays on the device.

## The owner's answers (2027-01-02)

To revision 1 and its three questions, verbatim:
> Lama plan and deleting recreatable files as recommended

So all three recommendations hold:
1. **Q1, a new background may get better on its own**, a little after it was made. Only the filled spots change, nothing moves,
   nobody waits.
2. **Q2, backgrounds families already have stay as they are.** One gets better only when the family changes something in that
   picture, because it is painted again then anyway. No button and no run over old pictures.
3. **Q3, LaMa goes into the app even if the slow tablet can't do it.** Such devices keep today's fill.

The order he agreed to the same day ("Okay sounds good"): app-size, this plan,
[figure roles](m5-single-figure-roles.md), the [stage set editor](m5-single-stage-set-editor.md).

## Outcome and scope

| Who | Today | After |
| --- | --- | --- |
| A family scans a drawing | the background is painted with today's fill | the same, and some time later the better one is there |
| Makes a stage set from a picture | preview and background with today's fill | the preview as today; the background improves afterwards |
| Starts a story at once | today's fill | maybe still today's fill in the first show; nothing waits |
| Has older pictures and stage sets | – | unchanged (Q2) |
| Has a weak or full device | today's fill | today's fill |
| Opens a sample story | today's fill | painted with LaMa on our side, good at the first start |
| F-Droid | today's fill (no models in that build) | the same |

Acceptance:
- A scanned picture's background is replaced under the same id after the work is done; stage sets that use it show it
  at their next show without being edited.
- While a show runs, something speaks or is recorded, the cut-out model or the picture check works, or the app is not
  visible, no LaMa step starts.
- An installation with pictures from before the update has the same background files afterwards, byte by byte.
- No crash from too little memory on the slow tablet; or LaMa switches itself off there.
- On the made-up drawings the owner finds no case worse than today and says yes before the merge.

**Non-goals:** the optional AI clean-up step (its own line in `TASKS.md`; it would come on top); a setting or a message
about the fill; improving while a preview is shown; another model; a download; deciding per device class from a list.

## Repository and architecture

Read at the baseline:
- **The seam exists:** `ActorRemover` (`drawings/library/domain/actor_free.dart`) paints figures out of a picture;
  `OpenCvActorRemover` is today's fill.
- `BackgroundPlates` (`library/domain/background_plates.dart`) owns what a background shows. A picture has one automatic
  background (all figures out), painted again at every save of its cut-outs, and any number made on request (a snapshot
  for a stage set, [ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)), painted again only when a figure is gone
  ([ADR-0034](../architecture/adr/0034-a-figure-put-back-plates-follow.md)). It stores through `storePlate(replace:)`, which keeps the id.
- A stage set's flat image is made from the background again when that file changed (`FlatImages.stamp` hashes it). So
  `stories` needs no change.
- Two instances of `BackgroundPlates` exist: the provider's and the one of the work at app start (`PlateBackfill`).
- The part `library` is the bottom part of `drawings`; `review` (cut-out model) and `image_check` (picture check) may use
  it, not the other way round.
- Nothing in the app handles a shortage of memory today.

```mermaid
flowchart LR
  subgraph lib [drawings: library]
    BP["BackgroundPlates"]:::changed -->|first, at once| AR["ActorRemover: today's fill"]
    BP -->|"marks the background"| M["PlateFills port"]:::new
    PI["PlateImprover"]:::new --> M
    PI -->|improve| BP
    BP -->|later| CR["CarefulRemover port"]:::new
    PI --> W["WorkWindow port"]:::new
    T["ModelTurn"]:::new
    LR["LamaRemover (data)"]:::new -.implements.-> CR
    LR --> T
    LR --> MEM["core: DeviceMemory"]:::new
    LR --> PP["core: PinnedPack"]
  end
  RV["drawings: review, cut-out model"]:::changed --> T
  IC["drawings: image_check, picture check"]:::changed --> T
  SH["app shell: sound focus + app visible"]:::changed -.fills.-> W
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
```
Green = new, yellow = changed. No new module, part or dependency between modules. The context and level-1 diagrams stay.

### The pieces

```dart
/// A slower fill with a better result. Null: it can't run now (no model, no memory, too slow) or was cancelled.
abstract interface class CarefulRemover {
  Future<bool> available();
  Future<Uint8List?> removeActors(Uint8List drawingJpeg, List<ActorCutout> actors, {required bool Function() cancelled});
}

/// Which backgrounds still have the quick fill, and what this device learned about the careful one.
abstract interface class PlateFills { … }   // file plate_fills.json in the library's folder

/// Whether heavy work may start now.
abstract interface class WorkWindow { bool get open; Stream<bool> get changes; }
```
- **`BackgroundPlates`** marks every background it stores with painted-out figures, in all three ways (`refresh`, `makePlate`,
  `forgetGone`). New: `improve(FigureId plate)`. It reads the recipe, paints from the **original picture** (so JPEG losses don't
  add up), and stores under the same id only if the background still exists and its recipe and cut-outs are unchanged. It
  checks them again after storing, as `refresh` does; if they changed, `refresh` or `forgetGone` paints again and marks again.
- **`PlateImprover`** (use case, `library/domain/plate_improver.dart`): takes the marked backgrounds one after another, newest
  first; starts when something is marked, when the window opens and after the work at app start; checks between two holes
  whether it must stop. A background whose picture or recipe is gone loses its mark.
- **`LamaRemover`** (`library/data/model/lama_remover.dart`): exactly the spike's way: holes closer than 128 px form a
  group; per group a square with 128 px around it, at least 512, mirrored at the picture's edge; scaled to 512 × 512; filled; scaled back;
  only the holes pasted, with the soft edge of 4 px; the next group sees the result. Picture work in an isolate, the
  session opened for one background and closed after it, two threads (T1 may change that).
- **`ModelTurn`** (`library/domain`): one large model of `drawings` at a time. The family's own work goes first: the cut-out model
  and the picture check wait at most for the hole that is being filled, then the improver steps back.
- **`WorkWindow`** is filled by the app shell: open when nobody holds the sound focus (show, spoken hint, dictation,
  recording) and the app is visible. Without the shell (tests) it is closed.

### Weak devices

Four guards, in this order:
1. **Memory before the start** (`lib/core/device_memory.dart`): what the system still gives the app. iOS:
   `os_proc_available_memory()` through `dart:ffi` (in the SDK since iOS 13). Android: `MemAvailable` from `/proc/meminfo`. No native code, no
   new package. Less than "need + reserve" (numbers from T1): not now, the mark stays, next try at the next start of the app.
   No answer: treated as too little.
2. **Time:** a hole that takes longer than 30 s (T1 checks the number) ends the run, and this device keeps today's fill.
3. **A crash is remembered.** A "running" note is written before a run and deleted after it, also when the app is put
   away. If it is still there at the next start, the app died while LaMa worked: after the second time this device keeps
   today's fill.
4. **Anything else** (model missing, no space for Android's copy, an error): today's fill stays, tried again at the next start
   of the app, at most three times per background.

What guards 2 and 3 learned counts until the pack's version changes. Nothing is logged except that it is off and why, without a
picture or an id.

### Alternatives

| Alternative | Why not |
| --- | --- |
| LaMa only, everybody waits | a slow device waits for every preview and scan; today's fill is needed as a fallback anyway |
| LaMa first when the device is fast, without today's fill | two ways to test. If T1 shows that LaMa is faster than today's fill, a follow-up can turn the order round |
| A column "which fill" in the database | a new database version, which before the release means families' pictures are thrown away; a small file does it, like `plates_to_repaint.txt` |
| `stories` paints its own better background | the rule what a background shows would have two owners (ADR-0034) |
| A smaller model (MI-GAN, 28 MB) | leaves ghost outlines (spike) |
| Android's `ActivityManager` through a channel | the same number with native code on top |

## Decisions

| Topic | Decision | Why | Source |
| --- | --- | --- | --- |
| LaMa in the app, before the beta | yes, bundled, about 286 MB | the better fill from the first scan on | owner, 2027-01-02 |
| The model | big-lama with 16-bit weights, 106.2 MB | equal to the original at half the size | spike, owner 2026-12-20 |
| Training data (Places) | accepted, recorded in the notice | – | owner, 2026-12-20 |
| Order | today's fill first, LaMa replaces it later | nobody waits | owner, 2027-01-02 (Q1) |
| Older backgrounds | unchanged, no mark for them | no automatic change of what a family chose | owner, 2027-01-02 (Q2) |
| A device that can't | keeps today's fill, no message | there is nothing a family could do about it | owner, 2027-01-02 (Q3) |
| One after another | one model of `drawings` at a time | two at once would need about 2 GB | measured memory |
| The app's own voice | not in the turn; the window is closed while something speaks | `audio` must not know `drawings` | module rules |
| Preview in "make a stage set" | today's fill | it changes with every tap | this plan |
| Sample pictures | painted with LaMa when the pack is built | good at once, also on weak devices | coordinator's brief |

## ADR draft

Written by T8 as `docs/architecture/adr/<next free>-the-better-fill-replaces-the-quick-one.md` (0046 expected, after app-size's).
Status: accepted with the owner's approval of 2027-01-02.

> **Title:** The better fill replaces the quick one in place
>
> **Context.** A background is painted by a quick fill. LaMa fills better but needs about 1 GB and seconds per hole. Backgrounds are used
> by stage sets through their id (ADR-0015, ADR-0034).
>
> **Decision.**
> 1. `drawings` stays the only owner of a background. It is stored with the quick fill at once and may be painted **once** again by the
>    careful fill, under the same id and recipe, from the original picture.
> 2. This concerns only backgrounds stored with the quick fill since this decision. Older ones are left alone until the family's own change paints them again.
> 3. Careful work runs only in the app's quiet time, one large model of `drawings` at a time, and steps back for the family's own work.
> 4. A device that lacks memory or time, or died while it ran, keeps the quick fill. Nobody is told and nothing waits.
>
> **Consequences.** The same picture can look a little different on two devices. A snapshot made on request may change once,
> shortly after it was made; that amends ADR-0015's "a snapshot isn't painted again". A story's first show may still have the quick fill.
> Stage sets paint their flat image once more.

## Tasks

One branch `feat/lama-fill`, one pull request. Order as numbered; T6 may run beside T3 to T5.

### T1 — Measure first, on the slow tablet
- The bench of the spike (`tool/inpainting_bench_main.dart`), adapted: a profile build; only made-up drawings; the base
  memory of the app before, the peak and the memory after closing; 1, 2 and 4 threads; with and without the runtime's own
  memory pool (Android); today's fill on the same holes for comparison.
- Devices: the slow Android tablet (about 3.8 GB memory), an Android emulator with 2 GB and one with 4 GB, iPhone and iPad
  simulators. A real iPhone if one is connected (a simulator has no memory limit).
- **Nothing of the owner's on the tablet is touched:** the bench is an app of its own ("Kritzel Bench", application id ending in
  `.bench`, set only for this build), beside the app and Kritzel Lab, whose ids it never uses. Files go only into its own
  folder. Afterwards only this one app is removed, with its id named in the command; never `flutter install` or `flutter run`.
- On the tablet also: a spoken hint while LaMa runs (does it stutter?), and whether `/proc/meminfo` can be read.
- If the tablet is over the limits: an own export with stored DFT matrices (`scripts/inpainting_export.py`, 25 to 30 % faster for its sister
  model, 5.7 MB more, higher peak on iOS). Only from weights that load with `weights_only=True`.
- Writes into the evaluation: seconds per hole, needed memory; from these "need" and "reserve" (at least 300 MB) and the time limit.
- Check: numbers in `docs/evaluations/inpainting-models.md`, "On a slow device".
- **If** the tablet can't do it within 30 s per hole, or the app is closed by the system, the plan goes on all the same (Q3): the
  tablet keeps today's fill and becomes the test for the guards. The owner gets the numbers either way.
- Needs the tablet connected to the Mac. Without it, T2 to T6 may be built, but nothing is merged.

### T2 — The pack
- `scripts/shrink_models.py` (from app-size) makes `lama_fp16w.onnx` from the pinned `lama_fp32.onnx` (Carve/LaMa-ONNX @
  `c3c0c9e`, SHA-256 `1faef530…a4eb68d6`); two runs give the same bytes.
- A new GitHub release `plate-fill-model-v1` with the model, `LICENSE-lama` (Apache-2.0), `NOTICE-lama` (authors, source
  and export, "weights changed to 16 bits by this project", the training data Places and its terms in the words of the
  evaluation). The intent goes into the execution notes before it is created.
- `assets/fill/fill.lock.json`, `assets/fill/lama/credits.txt`, `pubspec.yaml`, `.gitignore`, `scripts/fetch_assets.py`,
  `scripts/check_release_bundle.py` (one more lock), CI's asset cache key.
- Check: `python3 scripts/fetch_assets.py --check`; the bundle check's self-test; `check_app_size.py` on CI's APK: about 290 MB expected.
- Stop if: the size check fails (330 MB).

### T3 — The adapter
- `CarefulRemover`, `BundledFillModel` (a `PinnedPack`, folder `drawings/fill-model`, licence entry), `LamaRemover`,
  `lib/core/device_memory.dart`, `ModelTurn` with the cut-out model and the picture check moved onto it.
- Tests: the squares and groups against the numbers `scripts/inpainting_models.py` gives for the same holes; with a fake model:
  only hole pixels change, two groups in order, a hole at the edge, a cancelled run, an empty list; too little memory
  and a missing model give null; the session is closed after an error; `ModelTurn` lets the family's work go first.
- Check: `flutter test test/core test/features/drawings`; `python3 scripts/check_boundaries.py`.

### T4 — Marks and the improver
- `PlateFills` and its file, `BackgroundPlates` (marks, `improve`), `PlateImprover`, guards 2 to 4.
- Tests: every way to store a background marks it; same id after improving; a save during the run wins; a figure
  put back during the run wins; the background or picture deleted during the run; the window closes between two holes; two instances of
  `BackgroundPlates`; a damaged or missing file means "nothing marked"; a library from before the update has no marks and
  unchanged files; died once, died twice; too slow; a new pack version clears what was learned.
- Check: `flutter test test/features/drawings/library`.

### T5 — Wiring
- `library_providers.dart` (the improver after the work at app start; the second `BackgroundPlates` there gets the same marks),
  `lib/app/` (the window from `soundFocusProvider` and the app's visibility).
- Stage sets: a widget test and a test with the real flat images: after improving, the next show has the new background, figures in
  the same places; an open stage set editor keeps working; a stage set thrown away during the run leaves no file.
- Check: `flutter test`; the guard tests in `test/architecture`.
- Stop if: `stories` or `theater` would need a change outside tests.

### T6 — The sample pictures
- `scripts/fill_plates.py` (development only): fills the sample backgrounds on a Mac with the pinned model. The pack
  builder (`tool/sample_stories/sample_build.dart`) writes the pictures and holes, the script fills them, the builder takes
  the result by the hash of its input and fails when one is missing or old.
- The present pack is built again with it, flat images included, and looked at picture by picture. If the new sample stories
  ([final-round](m5-story-quality-11-final-round.md), T0) have started by then, only the step is delivered and T0 uses it.
- Check: the pack's tests; the pack grows by less than 1 MB.

### T7 — The comparison for the owner
- The harness of the spike (`test/eval/background_clean_up_eval_test.dart`, `scripts/inpainting_models.py`) on **all made-up
  drawings** and the three synthetic cases: drawing with the hole marked, today's fill, LaMa. Same holes, same crop, named
  on the page. A private page for the owner, no real drawing on it.
- The real drawings from the local `samples/`: only numbers.
- Bars: the synthetic errors within 0.5 of the spike's (3.9, 11.6, 2.5); no case where LaMa is clearly worse. Such a
  case is shown to the owner first and named.
- Results go into the evaluation, with the pictures of the made-up set.

### T8 — Devices and documentation
- `integration_test/plate_fill_test.dart`: a picture is scanned, the background is there at once, later replaced; the
  result matches the Mac's (mean difference inside the holes at most 2 of 255). With `cut_out_model_test`, `image_check_test` and
  `own_voice_test` on local Android emulators and iOS simulators, phone and tablet.
- The slow tablet again with the real app: scan, make a stage set, start a show while LaMa runs. No stutter, no crash.
- An update on an emulator over `main` with pictures in it: files unchanged.
- The ADR with its index; notes in ADR-0015 and ADR-0034; `architecture.md` (§4 models, §9, §11 memory);
  `docs/modules/drawings.md`; `fdroid/README.md`; `CLAUDE.md` (size of the fetched files); `TASKS.md`; `docs/log.md`;
  `FIRST_DRAFT.md` (the owner's answers).
- Check: the docs validator; results in the PR.

### T9 — Delivery
- All gates, `/code-review` at medium effort, PR, CI green. **The merge waits for the owner's yes to the comparison and for the
  tablet's run.**

## Steps only the owner can do

- Connect the slow tablet to the Mac twice (T1, T8), and an iPhone if there is one: only a real iPhone shows its memory limit.
- Look at the comparison page and say yes or no.

## Risks

| Risk | What helps |
| --- | --- |
| The system closes the app for lack of memory | guards 1 and 3; one model at a time; measured on the tablet first |
| An iPhone with little memory was never measured | the system itself says what is left; the reserve; the owner's iPhone if possible |
| The device gets warm or the app jerks | two threads, only in quiet time, once per background |
| A family wonders why a picture changed | only the filled spots change, shortly after the scan; Q1 |
| One more copy on Android (106 MB, up to about 261 MB with the other models) | copied only when first needed; no space means today's fill |
| LaMa looks worse on some drawing | T7 on all made-up drawings; the pack can go out by its lock, today's fill is still there |
| Large holes look soft (the network works at 512 px) | seen in the spike and still better than today's fill; T7 shows the largest holes first |

Going back: remove the pack from the build. Every background stays a normal picture; marks are ignored.

## Verification

- T7: quality, by the owner's eye and numbers. T1 and T8: time and memory on a real slow device. T4: no older background changes. T2: size.
- Gates: `CLAUDE.md`, "Build & test". The lock and the packages list trigger CI's emulator tests and the release APK.

## Authority

- Edits to the named paths, adjacent tests, fixtures and docs; local builds, emulators and simulators.
- With this plan's approval:
  - a throwaway Python environment outside the repository (`onnx`, `onnxruntime`, `numpy`, `opencv-python-headless`; `torch`
    only for T1's own export), deleted afterwards;
  - reading the pinned model from Hugging Face;
  - one new GitHub release in `AlSherif/kritzel-theater` (the owner agreed to releases for the models on 2027-01-02);
  - installing test builds on the owner's connected devices;
  - the branch, commits, pushes, one PR and its merge by the pipeline's rules, after the owner's yes.
- Not authorized: a new dependency of the app, a network access of the app, raising the size marks, a change of the
  stories' or the database's format, money.
- Blocking questions: none.

## Architecture check

`isaqb-software-architect`, planning mode, on this revision:
- **Owner:** what a background shows, when it is good enough and which fill made it is one concept with one owner, `BackgroundPlates`
  in `library`. `stories` isn't told and needs nothing: it already follows the file.
- **Ports:** `CarefulRemover` is a port of its own and not a second `ActorRemover`, because it may say "not now" and can be
  stopped; the quick one always answers. Domain code stays free of ONNX, OpenCV and Flutter.
- **Dependencies:** the turn lies in the bottom part, so `review` and `image_check` use it along existing arrows. The window is a
  port because `drawings` must not know shows; the shell already combines such things.
- **Data:** one small file beside the library's own, no schema change. Losing it costs only improvements.
- **Left open on purpose:** the voices aren't in the turn. If T1 shows that a voice and LaMa together need too much memory, the turn has to move to
  `lib/core`, which the executor may do and records.

## Review

- Revision 1 (2027-01-02): self-review (stranger test) done. Not run: no build, no measurement on a device. The iPhone's memory
  limit and the tablet's speed are unknown until T1.
- Revision 2 (2027-01-02): the owner's answers worked in, approved with them as recommended; T1 says how the bench stays apart
  from the owner's apps on the tablet. Nothing else changed.

## Execution notes (nonbinding)
