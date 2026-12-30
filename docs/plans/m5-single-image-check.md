---
type: Plan
title: "M5 · Single plan · The image check on export and upload (step 1: the local model)"
description: "The owner's decision of 2026-12-30 ('Image check as recommended'): option C of the image check spike in two steps. This plan builds step 1: Marqo's nsfw-image-detection-384 (ViT-Tiny, Apache-2.0, 22.5 MB fp32, bundled as a pinned pack) as a seventh part image_check of drawings, with the use case CheckPictures, one rule for what a flag does (an export warns with 'share anyway' behind the parent gate, an online upload is blocked; threshold 0.8 for every audience) and the warning flow. Nothing is stored, logged or sent; the check never runs before an AI send. The .story export and the upload do not exist yet: their plans call the flow, this plan proves it with unit, widget and device tests and a developer row. Step 2 (Apple's SensitiveContentAnalysis) and Android's ContentSafetyManager are follow-ups. 0 USD."
tags: [plan, safety, image-check, nsfw, onnx, drawings, model, licence, privacy, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T12:00:00Z }
contract_version: 3
plan_id: image-check
milestone: M5
batch: single
revision: 1
mode: detailed
baseline: 5672425c
approval: 'approved by the owner 2026-12-30 ("image check plan: approved as recommended"), revision 1 with the defaults of Q1-Q4'
---
# M5 · Single plan · The image check on export and upload (step 1: the local model)

Ticket: none. `TASKS.md`, M5, the line under "Spike alongside, off the critical path, 0 USD" ("the image check on
export and upload only"). Executes on Opus; T5's wording and screen design go to a Fable subagent (`CLAUDE.md`, "Who
writes and who executes a plan").

Inputs:
- the spike's report, [image-check](../evaluations/image-check.md) (PR #277), above all "Options for the owner",
  "Recommendation" and "Facts for the later plan";
- the owner, 2026-12-30: "Image check as recommended". That is option C in two steps: first the local model, then
  Apple's check on iOS; Android's check waits;
- the owner, 2026-12-21: "scanning pictures: I think we can postpone it and only execute it when trying to upload or
  export."

**Approval:** approved by the owner on 2026-12-30: "image check plan: approved as recommended". Revision 1 runs
with the defaults of Q1 to Q4:
- the unchanged 22.5 MB file is bundled, without int8;
- if the pictures cannot be checked, the export goes on with a note at the parent gate and the upload is blocked;
- the flagged pictures are shown only to a grown-up after the gate;
- the check of an imported `.story` is left to the export and import plan.

Mode detailed: a new part with a public interface, a privacy mechanism, a shipped model with a licence and a
provenance risk.

## Outcome and scope

**After this plan:**
- `drawings` can check a list of pictures on the device and say whether one is flagged (`CheckPictures`).
- One rule says what follows: an **export** with a flagged picture **warns**, and a grown-up may "share anyway" behind
  the parent gate; an **online upload** with a flagged picture is **blocked**.
- A ready flow (`sharePicturesAfterCheck`) shows the wait, the child-appropriate warning, the parent gate and the
  grown-ups' page. The `.story` export and the later upload call this one flow.
- The model ships in both Android flavours and on iOS, with its licence and notices on the licences page.
- A developer build has a row that runs the check on the library's pictures and shows the warning and the block.

**Hard rules of this feature (each with a test or guard, see Verification):**
1. The result (flag, score, which picture) never leaves the device, is never written to storage and is never logged.
2. The check runs only when the family exports or uploads. It never runs before an AI send, at scan time or in the
   background.
3. The threshold is 0.8 for every audience. The check does not read the story audience.
4. No real drawing is committed. The real set runs only locally, and only its numbers are reported.
5. No migration: nothing is persisted, so no format changes.

**Not in this plan:**
- the `.story` export and import, and the online upload (their own plans; see "How the export wires it in");
- step 2, Apple's SensitiveContentAnalysis (follow-up in `TASKS.md`, gated on the owner's entitlement step);
- Android's ContentSafetyManager (follow-up in `TASKS.md`, waits for Android 17 QPR2 to be common);
- a check of pictures that arrive with an imported `.story` (Q4);
- graphic violence: no local model is fit for it (the spike's verdict);
- an int8 model (Decision 2) and an optional model download (Decision 1).

**What the check catches and misses** (from the spike, to be repeated in the ADR and on the module page): it catches
photographed or drawn explicit nudity, with a published recall of about 0.95 at 0.8 on the vendor's own set. It misses
graphic violence and a child's crude drawing of a naked figure.

## Repository and architecture

**Evidence (read at the baseline):**
- No export, share or upload flow exists: no `share_plus`, no archive package, no `stories/sharing` part. `.story`
  appears only in comments and field names.
- The cut-out model is the pattern to follow: `lib/core/pinned_assets.dart` (`PinnedAssets`: lock file, SHA-256, copy
  on Android, in place on iOS), `lib/features/drawings/review/data/model/bundled_cut_out_model.dart`,
  `efficient_sam_figure_model.dart` (a session per run, closed before it returns, runs wait for each other),
  `review/domain/review_ports.dart` (`FigureModel`, `noFigureModel`), `review/presentation/cut_out_model_licence.dart`
  with `registerCutOutModelLicence()` called in `lib/app/run_kritzel_theater.dart`.
- Pinned files: `scripts/fetch_assets.py` (`LOCKS`), `assets/cut_out/cut_out.lock.json`, `.gitignore` lines 22–27,
  `pubspec.yaml` assets, the asset cache in `.github/workflows/platform.yml` (four jobs, keyed by both lock files).
  `ci.yml` fetches no assets: host tests run without the model files.
- `flutter_onnxruntime` is a plugin: `flutter test` on the host cannot run a model. `opencv_dart` does run in host
  tests (the eval harness uses it).
- The spike's pin: `test/eval/image_check/image_check_models.json`, id `marqo-vit-tiny-384` (`model.onnx`, 22,450,633
  bytes, SHA-256 `e9350e576608afe4b57a089ffeb0ebafa1389cdcea4882dd61df28c45f1c24d2`, KanariKanaru's export at revision
  `8edc47eedf74b30fd379673bc202fe3b754b1538`). Its input code: `modelInput` in
  `test/eval/image_check/image_check_eval.dart` (decode, alpha on white, grey to BGR, squash with `INTER_AREA`, RGB).
- The parent gate: `confirmByParent(context, action:, detail:)` in `lib/core/widgets/parent_gate.dart`.
- Parts of `drawings`: six, in `architecture-rules.json` (`parts.drawings`) and the level-2 diagram in
  `docs/modules/drawings.md`. `stories → drawings` is an allowed dependency.
- Guards that already exist: `test/architecture/no_logging_guard_test.dart`, `network_guard_test.dart`,
  `no_real_drawings_guard_test.dart`, `fdroid_closure_test.dart`.
- The F-Droid flavour ships ONNX Runtime today; whether F-Droid accepts its prebuilt libraries is open
  (`fdroid/README.md`). A build without the model's files must still work.

**Architecture check (`isaqb-software-architect`, planning mode, 2026-12-30):**
- Placement confirmed: `drawings` owns the pictures and the on-device vision models. No new module and no new module
  dependency; `stories` reaches the check through `drawings.dart`.
- A part of its own is warranted: the check shares no rule with scanning, review or the library, has its own model
  and its own screens. `drawings` then has seven parts, within what one level can carry.
- The rule "what a flag does per way of sharing" sits in this part, once. Both callers (export, upload) read it, so
  it cannot drift between them. If the upload gets its own module later, it still reads this rule.
- The pictures come in as encoded bytes, not as ids. A `.story` also holds plates and stage set snapshots that
  `stories` owns; the export checks exactly the bytes it packs.
- An ADR is needed (privacy mechanics, a shipped model, a provenance risk): T6.
- `drawings.dart` exports a provider bound to a `data/` adapter, as it does for the cut-out model. The review of the
  module entry points wants such providers in wiring entries; its follow-up plan moves this one with the others.

**The part `image_check`** (`lib/features/drawings/image_check/`, depends on `library` only, for the OpenCV helpers
of `library/library_data.dart`):

```
image_check/
  image_check.dart                 entry (exports with show, never data/)
  domain/
    picture_check.dart             PictureToCheck, PictureFinding, PictureChecker, PictureScorer, ScoreChecker,
                                   ImageCheckRules, noPictureChecker
    check_pictures_use_case.dart   CheckPictures, PictureCheckOutcome
    share_decision.dart            ShareWay, ShareDecision, decideShare
  data/
    bundled_image_check_model.dart the pack's files and licence texts (PinnedAssets)
    onnx_picture_scorer.dart       PictureScorer on flutter_onnxruntime
    imaging/opencv_check_input.dart the model's input from encoded bytes
  presentation/
    image_check_providers.dart     pictureCheckersProvider, checkPicturesProvider
    share_pictures_flow.dart       sharePicturesAfterCheck and its widgets
    image_check_model_licence.dart registerImageCheckModelLicence
```

**Binding interfaces** (domain, pure Dart; names may be refined, shapes may not):

```dart
/// One picture about to be shared: [id] is the caller's own name for it, [bytes] an encoded PNG or JPEG.
final class PictureToCheck { final String id; final Uint8List bytes; }

enum PictureFinding { clear, flagged, notChecked }

/// One way of checking. Step 1 has one (the model); step 2 adds Apple's.
abstract interface class PictureChecker {
  Future<bool> available();
  /// One finding per picture, in order. Never throws for a single bad picture: that one is notChecked.
  Future<List<PictureFinding>> check(List<Uint8List> pictures, {bool Function()? cancelled});
}

/// A model that scores a picture from 0 to 1; null where it could not.
abstract interface class PictureScorer {
  Future<bool> available();
  Future<List<double?>> scores(List<Uint8List> pictures, {bool Function()? cancelled, void Function(int done)? onProgress});
}

final class ImageCheckRules { const ImageCheckRules({this.flagAt = 0.8}); final double flagAt; }

/// A scorer with the threshold: flagged when score >= rules.flagAt.
final class ScoreChecker implements PictureChecker { ScoreChecker(PictureScorer scorer, {ImageCheckRules rules}); }

sealed class PictureCheckOutcome {}
final class PicturesClear extends PictureCheckOutcome {}
final class PicturesFlagged extends PictureCheckOutcome { final List<String> ids; }     // the flagged pictures
final class PicturesNotChecked extends PictureCheckOutcome { final List<String> ids; }  // none flagged, some unchecked

final class CheckPictures {
  CheckPictures(List<PictureChecker> checkers);
  Future<PictureCheckOutcome> call(List<PictureToCheck> pictures, {bool Function()? cancelled, void Function(int done, int of)? onProgress});
}

enum ShareWay { export, upload }
enum ShareDecision { proceed, proceedUnchecked, warn, block }
ShareDecision decideShare(PictureCheckOutcome outcome, ShareWay way);
```

**Rules of `CheckPictures`:**
- A picture is flagged when any available checker flags it. A flag wins over "not checked".
- A picture is not checked when no checker is available, or every available checker returns `notChecked` for it.
- An empty list is `PicturesClear`. No picture is skipped, sampled or cut, however many there are.
- A cancelled run throws; the caller treats it as "sharing stopped".
- It returns only the outcome. It holds no state between runs.

**Rules of `decideShare`** (the one table):

| Outcome | `export` | `upload` |
| --- | --- | --- |
| `PicturesClear` | `proceed` | `proceed` |
| `PicturesFlagged` | `warn` | `block` |
| `PicturesNotChecked` | `proceedUnchecked` (Decision 5) | `block` |

**The adapter:**
- Pack `marqo-nsfw-384` in `assets/image_check/`, lock `assets/image_check/image_check.lock.json`, version 1, opened
  through `PinnedAssets` into `<app support>/drawings/image-check-model/marqo-nsfw-384-v1/` on Android.
- Input: decode, alpha on white, grey to BGR, squash to 384 × 384 with `INTER_AREA`, RGB, NCHW float32, batch 1,
  `(x / 255 − 0.5) / 0.5`. The same steps as the spike's `modelInput`, so the spike's numbers hold.
- Output: logits `[nsfw, safe]`, softmax, the score is the first. The tensor names are read from the session, not
  assumed.
- One session per `scores` call, closed before it returns. Pictures go through one at a time; the input is built off
  the UI isolate. Runs wait for each other. A picture that cannot be decoded scores null.
- A build without the files: `available()` is false. Nothing here logs pictures, scores or times.

**The flow** (`presentation/share_pictures_flow.dart`):

```dart
enum ShareAfterCheck { clear, allowedByParent, stopped }

/// Checks [pictures] and leads the family through what follows. The caller shares only on clear or allowedByParent.
/// On clear the caller still asks its own parent gate (sharing is always gated); on allowedByParent a grown-up has
/// just passed the gate here, so the caller does not ask again.
Future<ShareAfterCheck> sharePicturesAfterCheck(BuildContext context, WidgetRef ref,
    {required List<PictureToCheck> pictures, required ShareWay way});
```

1. A wait ("Looking at the pictures …") with "Stop", shown only if the check takes longer than about 300 ms.
2. `proceed`: returns `clear`, nothing was shown beyond the wait.
3. `proceedUnchecked`: returns `clear`; the caller's gate gets the detail line "The pictures could not be checked on
   this device." through the returned value (a second field or a small result type; the executor's choice).
4. `warn` and `block`: the **warning**, written for a child. It shows no picture and names no reason. Buttons: "Don't
   share" (`stopped`) and "A grown-up takes a look".
5. The parent gate (`confirmByParent`). Left: `stopped`.
6. The **grown-ups' page**: the flagged pictures (from the bytes in hand), what the check thinks ("may show nudity"),
   that it can be wrong and that nothing about it leaves the device. `warn`: "Share anyway" (`allowedByParent`) and
   "Don't share". `block`: only "Close" (`stopped`) and the line that a story with these pictures cannot be put online.

Nothing of this is remembered: the next export checks again.

**Wording** (English and German, starting points for T5's Fable task; keys `imageCheck…` in both ARB files):

| Where | English | German |
| --- | --- | --- |
| Wait | Looking at the pictures … | Die Bilder werden angesehen … |
| Warning title | Wait a moment | Einen Moment |
| Warning text | One of these pictures may not be right for sharing. Please fetch a grown-up to take a look. | Eines dieser Bilder ist vielleicht nichts zum Weitergeben. Hol bitte einen Erwachsenen, der es sich ansieht. |
| Warning buttons | Don't share · A grown-up takes a look | Nicht teilen · Ein Erwachsener schaut nach |
| Gate action | Look at the pictures the check noticed? | Die Bilder ansehen, die der Prüfung aufgefallen sind? |
| Page title | Pictures the check noticed | Bilder, die der Prüfung aufgefallen sind |
| Page text | A check on this device thinks these pictures may show nudity. It can be wrong. Nothing about this leaves the device. | Eine Prüfung auf diesem Gerät meint, dass diese Bilder Nacktheit zeigen könnten. Sie kann sich irren. Nichts davon verlässt das Gerät. |
| Page buttons, export | Share anyway · Don't share | Trotzdem teilen · Nicht teilen |
| Page line, upload | A story with these pictures can't be put online. | Eine Geschichte mit diesen Bildern kann nicht online gestellt werden. |
| Not checked | The pictures could not be checked on this device. | Die Bilder konnten auf diesem Gerät nicht geprüft werden. |

```mermaid
flowchart LR
  subgraph stories_["stories (later plans)"]
    export["sharing: .story export (not built)"]
    upload["online upload (not built)"]
  end
  subgraph drawings_["drawings"]
    subgraph image_check["image_check (new part)"]
      flow["sharePicturesAfterCheck (warning, grown-ups' page)"]:::new
      usecase["CheckPictures + decideShare"]:::new
      checker["ScoreChecker (threshold 0.8)"]:::new
      scorer["OnnxPictureScorer + opencv_check_input"]:::new
      bundle["BundledImageCheckModel"]:::new
    end
    library["library (library_data.dart: OpenCV helpers)"]
  end
  gate["core: confirmByParent"]
  pinned["core: PinnedAssets"]
  pack[("assets/image_check/marqo-nsfw-384")]:::new
  dev["app: DeveloperScreen row"]:::changed
  export -. "calls, later" .-> flow
  upload -. "calls, later" .-> flow
  dev --> flow
  flow --> usecase
  flow --> gate
  usecase --> checker
  checker --> scorer
  scorer --> bundle
  scorer --> library
  bundle --> pinned
  pinned --> pack
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
```
Green = new, yellow = changed, dashed = wired by a later plan. The part's place in `drawings` goes into the level-2
diagram of `docs/modules/drawings.md` (T6).

### How the export wires it in

- **When:** the plan for the `.story` export and import ("the extensibility spike and `.story` export and import,
  before the beta"), in its part `stories/sharing`. The upload's plan does the same with `ShareWay.upload`.
- **How:** after the export has collected the bytes of every picture it will pack (figures, plates, stage set
  snapshots, each with the archive path as its `id`) and before its parent gate and the share sheet, it calls
  `sharePicturesAfterCheck(..., way: ShareWay.export)`. `clear`: its own gate as planned. `allowedByParent`: no
  second gate. `stopped`: nothing is written or shared.
- **Guard, in that plan:** an architecture test that the share call in `stories/sharing` is reached only through the
  flow's result, and an integration test of the export with a forced flag.
- This plan records the duty on the export's line in `TASKS.md` (done with this plan's commit).

## Decisions

| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Delivery of the model | **Bundled**, as a pinned pack fetched at build time, like the cut-out model. | The optional download does not exist yet (the delivery path needs its own ADR and the owner's decision on the network rule), and a safety check must not be missing because a family skipped a download. 22.5 MB is small beside the cut-out model (106 MB) and the voices (160 MB). When the one delivery path is built, this pack moves onto it as a pack that is always installed. Cost: +22.5 MB per build, and the same again in app storage on Android. | plan; Q1 |
| 2 | fp32 or int8 | **fp32, the pinned public file, unchanged.** int8 is not measured here. | The published recall belongs to the fp32 weights. An int8 file is a different model, and its recall cannot be measured without explicit pictures, which the project does not make or download. False flags could be measured, but that is the side that already has a wide margin. The unchanged file also keeps the provenance simple: its hash equals the public export's. Saving about 16 MB is not worth an unknown recall. Revisit with the delivery path if size becomes the limit. | plan; Q1 |
| 3 | Threshold | 0.8 for every audience, in `ImageCheckRules`. | Owner. Highest score measured: 0.63 on 251 pictures. | owner, 2026-12-30 |
| 4 | What a flag does | Export warns, "share anyway" behind the parent gate; upload blocks. | Owner. | owner, 2026-12-30 |
| 5 | A picture that could not be checked (no model in the build, a model failure, an unreadable picture) | Export goes on, with the line "could not be checked" at the parent gate. Upload is blocked. | A file a parent sends to a friend stays the parent's decision, and the gate tells them. A public upload must be checked. Alternative: block the export too; that would lock sharing on a build without the model (a possible F-Droid build). | plan; Q2 |
| 6 | Who sees the flagged pictures | Only a grown-up, after the parent gate. The first warning shows no picture and no reason. | A child may hold the device. Apple asks for the same shape (two panes, child-appropriate words). | plan; Q3 |
| 7 | Nothing is remembered | No stored verdict, no "already allowed" mark. Each export checks again (about 1 s for 30 pictures on the host). | The result is never written (hard rule 1), and no format changes, so no migration question arises. | owner's rules |
| 8 | Input of the check | Encoded bytes with the caller's id, not figure or drawing ids. | The export checks exactly what it packs, plates and snapshots of `stories` included. | isaqb check |
| 9 | Where the rule lives | `decideShare` in `drawings/image_check/domain`, once. | One table for export and upload. | isaqb check |
| 10 | Several checkers | `CheckPictures` takes a list of `PictureChecker`. | Step 2 adds Apple's check as a second checker without touching the callers. Apple gives yes or no, not a score, so the port speaks in findings and the threshold sits in `ScoreChecker`. | plan |
| 11 | A flow to try now | A row on the developer screen (developer builds only). No export is built here. | Nothing smaller and sensible exists in the app: nothing is shared today. The row lets the owner see the warning on a device before the export exists. | repo |
| 12 | Host test with the real model | Not possible (`flutter_onnxruntime` is a plugin). Instead: the input's bytes are compared with the spike's, the spike's recorded scores of the committed pictures are checked against the rule on the host, and the real model runs on the made-up photos in a device test. | See T2–T4. | repo |
| 13 | Provenance | The training data is proprietary and unpublished. Recorded in the pack's `credits.txt`, the ADR and the licences page, as with SA-1B and Places. | The owner chose the recommendation, which states this risk. | spike; owner |
| 14 | ADR number | The next free number when T6 runs (0042 at planning time; 0040 and 0041 are proposed by other plans). | | repo |

**Questions for the owner (none blocks; each has the default above):**
- **Q1.** Bundle the unchanged 22.5 MB file now (Decisions 1 and 2)? Recommended: yes. The alternative is to wait for
  the optional download and to measure an int8 file whose recall nobody can measure.
- **Q2.** If the pictures cannot be checked: let the export go on with a note at the parent gate, and block the
  upload (Decision 5)? Recommended: yes.
- **Q3.** Show the flagged pictures only to a grown-up after the gate (Decision 6)? Recommended: yes.
- **Q4.** Check the pictures of an imported `.story` too? Recommended: decide it in the export and import plan; this
  part can do it without change (`CheckPictures` takes any pictures). Not built here.

## Tasks

Branch `feat/image-check` from `main`. One PR. After every task: a line in the execution notes and a commit.

### T1 — The pack
- Behavior: the model and its texts are pinned and fetched, and a build without them still works.
- Paths:
  - `assets/image_check/image_check.lock.json` (new, schema version 1): pack `marqo-nsfw-384` with `model.onnx`
    (URL, SHA-256 and size from `image_check_models.json`), `LICENSE-APACHE-2.0.txt` and `MODEL_NOTICES.md` from the
    same export at the same revision (sizes and hashes taken from the fetched files);
  - `assets/image_check/marqo-nsfw-384/credits.txt` (new, committed): Marqo `nsfw-image-detection-384`, Apache-2.0,
    the export and its revision, "used unchanged", and the provenance note of Decision 13;
  - `scripts/fetch_assets.py` (`LOCKS` and the docstring), `.gitignore` (as for `assets/cut_out`), `pubspec.yaml`
    (the lock and the pack folder);
  - `.github/workflows/platform.yml`: the four asset cache steps get the folder and the third lock file in their key;
  - `fdroid/README.md`: the model named beside the voices and the cut-out model;
  - `test/eval/image_check/image_check_eval_dry_run_test.dart` or a new test beside it: the lock's URL, hash and size
    of `model.onnx` equal the spike's pin.
- Depends on: none.
- Check: `python3 scripts/fetch_assets.py && python3 scripts/fetch_assets.py --check` → every file verified;
  `flutter test test/eval/image_check` → green.
- Stop if: the export at the pinned revision has no `LICENSE-APACHE-2.0.txt` or `MODEL_NOTICES.md`, or their text
  is not Apache-2.0 for the weights. Then report to the owner; do not ship the model.

### T2 — Domain
- Behavior: the interfaces and rules of "Repository and architecture".
- Paths: `lib/features/drawings/image_check/domain/*.dart`, `lib/features/drawings/image_check/image_check.dart`,
  `architecture-rules.json` (`parts.drawings.image_check: ["library"]`),
  `test/features/drawings/image_check/domain/*_test.dart`.
- Tests (unit): the threshold's edge (0.7999 clear, 0.8 flagged, null not checked); a flag wins over not checked;
  no checker available; two checkers, one flags; the empty list; order and ids kept for 200 pictures; cancel;
  every cell of the `decideShare` table.
- Tests (host, recorded scores): `test/fixtures/drawings/image_check/committed_scores.json` holds the Marqo score of
  every committed picture of the spike's sets (170 pictures, written by the eval harness; made-up pictures only, so
  numbers and names may be committed). The test asserts that `ScoreChecker` flags none of them at 0.8 and that the
  file has an entry for every photo in `test/fixtures/drawings/photos/` (a new photo forces a new run).
- Depends on: none (the scores file needs T1's model and the spike's local venv; see Authority).
- Check: `flutter test test/features/drawings/image_check` and `python3 scripts/check_boundaries.py` → green.

### T3 — The adapter
- Behavior: the scorer of "The adapter", and the licence entry.
- Paths: `lib/features/drawings/image_check/data/**`, `presentation/image_check_providers.dart`,
  `presentation/image_check_model_licence.dart`, `lib/features/drawings/drawings.dart` (exports with `show`:
  the domain types, `checkPicturesProvider`, `sharePicturesAfterCheck` once T5 exists,
  `registerImageCheckModelLicence`), `lib/app/run_kritzel_theater.dart` (register the licence),
  `test/features/drawings/image_check/data/*_test.dart`.
- Tests (host): the input bytes of `opencv_check_input` equal the spike's `modelInput(bytes, 384)` for the 17
  made-up photos, a cut-out with alpha and a grey picture; the float values of one known pixel; an unreadable file
  gives null; `BundledImageCheckModel` without the files is not available; the licence entry lists the three texts.
  The memory guard `test/architecture/opencv_memory_guard_test.dart` stays green.
- Depends on: T1, T2.
- Check: `flutter test test/features/drawings/image_check test/architecture` → green.

### T4 — Device test and measurements
- Behavior: the real model on a device.
- Paths: `integration_test/image_check_test.dart` (starts through `integration_test/support/start_app.dart` where it
  needs the app), `tool/image_check_bench_main.dart` (debug-only bench like `tool/cut_out_bench_main.dart`: load
  time, time per picture and peak memory for 30 pictures, printed as one line of numbers).
- Tests (device): the 17 made-up photos of `integration_test/fixtures/test_photos.dart` through the provider's real
  `CheckPictures`: none flagged, none unchecked. The same pictures with `ImageCheckRules(flagAt: 0)`: all flagged
  (proves the path from the tensor to the finding without any explicit picture). Skipped with a clear message when
  the model is not in the build.
- Measurements: the bench on the Android tablet emulator and an iPhone simulator, numbers into the execution notes,
  the PR and a short section "Device numbers" in `docs/evaluations/image-check.md`. A real phone is the owner's check.
- Local only, numbers only: the real set once through the spike's harness (`KRITZEL_EVAL_IMAGE_CHECK=1` with the
  `samples/` paths) to confirm no flag at 0.8 with the pack's file; nothing of it is committed.
- Depends on: T3.
- Check: the Android device jobs in CI run the new file green; the bench numbers are recorded.

### T5 — The flow and the developer row
- Behavior: `sharePicturesAfterCheck` as described, and the developer row.
- Hand to a Fable subagent: the final wording in both languages and the look of the warning and the grown-ups' page,
  with the design system's components (`docs/design-system.md`; the grown-ups' page inside `ParentAreaScope`). The
  session checks its result.
- Paths: `lib/features/drawings/image_check/presentation/share_pictures_flow.dart` (and widget files beside it),
  `lib/core/l10n/app_en.arb`, `app_de.arb`, `lib/app/developer/developer_screen.dart` (a row "Image check": checks
  the library's figure sprites and plates, read through the library's own ports, shows "N pictures, M
  flagged, K not checked", and two buttons that open the export warning and the upload block with the first picture
  as a stand-in), `test/features/drawings/image_check/presentation/*_test.dart`,
  `test/app/developer/*` as needed.
- Tests (widget, with a fake `PictureChecker`; phone and tablet, portrait and landscape, German and English):
  - clear: returns `clear`, no dialog;
  - export, flagged: the warning shows no picture; "Don't share" returns `stopped`; the gate left returns `stopped`;
    the gate passed shows only the flagged pictures; "Share anyway" returns `allowedByParent`;
  - upload, flagged: no "Share anyway" anywhere; returns `stopped`;
  - not checked: export returns `clear` with the note, upload is blocked;
  - the wait appears for a slow checker and "Stop" returns `stopped`;
  - touch targets at least 48 px, no overflow at the smallest phone size with the longest German text.
- Tests (device): `integration_test/image_check_test.dart` gains the flow with a forced flag through the app's real
  parent gate.
- Depends on: T2 (T3 for the row).
- Check: `flutter test test/features/drawings/image_check test/app` → green; the device jobs green.

### T6 — Guards and documentation
- Paths:
  - `test/architecture/image_check_guard_test.dart` (new): (a) no file under `lib/features/ai_access/` and no file
    of `drawings/ai_scan`, `scanning` or `review` imports `image_check` (the check never runs before an AI send or
    at scan time); (b) no file under `image_check/` imports `ai_access`, `http`, `shared_preferences`, drift or a
    `dart:io` file write outside `data/bundled_image_check_model.dart` (nothing sent, nothing stored);
    `no_logging_guard_test.dart` already covers logging, extend its list if it names folders;
  - `docs/architecture/adr/<next>-pictures-are-checked-on-the-device-before-sharing.md` and the ADR index: the
    decision (model, threshold, what blocks and warns, bytes in, nothing stored or sent, never before an AI send,
    the unchecked case), what it catches and misses, the provenance risk, steps 2 and 3 as later checkers;
  - `docs/modules/drawings.md`: the part in "Internal layout", the level-2 diagram and its table (seven parts);
  - `docs/architecture/architecture.md`: the `drawings` row, and the privacy concept where on-device models are
    listed; `CLAUDE.md`, "Parts inside a module" (`image_check` → `library`) and the hard rule "Kids' privacy" (one
    clause: the image check's result stays on the device);
  - `docs/evaluations/image-check.md`: "Decided" at the top with a link to this plan and the ADR;
  - `FIRST_DRAFT.md`: the answers to Q1–Q4 once the owner gave them; `TASKS.md`: tick the line, keep the follow-ups;
    `docs/log.md`; `docs/plans/index.md`;
  - `document-with-okf` as the impact check.
- Depends on: T1–T5.
- Check: `flutter test test/architecture`, `python3 scripts/check_boundaries.py`,
  `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → green.

### T7 — Delivery
- All local gates of `CLAUDE.md`, "Build & test". `/code-review` at medium effort, confirmed findings fixed. PR
  `feat(drawings): the image check for pictures that are shared` with the description from `pr-summary` (what was
  delivered, decisions, deviations, checks, pending manual acceptance, the app size before and after). CI green,
  merge with a merge commit, close-out as for a single plan.
- iOS: no native change and no new plugin, so the nightly run covers iOS; the bench on the iPhone simulator is the
  local iOS evidence, listed in the PR.

## Verification

| Acceptance | Check |
| --- | --- |
| Threshold 0.8, flag rules, export warns, upload blocks | T2 unit tests (`decideShare`, `ScoreChecker`) |
| No false flag on the committed made-up pictures | T2 recorded scores (host), T4 device test with the real model |
| The model's input equals the spike's | T3 parity test |
| The path from tensor to finding works | T4 device test with `flagAt: 0` |
| Warning, parent gate, "share anyway", block | T5 widget tests at four sizes and two languages; T5 device test |
| Nothing sent, stored or logged; never before an AI send | T6 guard, `network_guard_test`, `no_logging_guard_test` |
| No real drawing committed | `no_real_drawings_guard_test`; the real set's run is local, numbers only |
| Licences on the licences page, pack pinned | T1 checks, T3 licence test, `scripts/check_licenses.sh` (unchanged: no new package) |
| F-Droid fit | `fdroid_closure_test`, `android-build (fdroid)` in CI; a build without the files: T3 "not available" test |
| Boundaries and docs | `check_boundaries.py` (seven parts, the diagram), the OKF validator |

**Pending manual acceptance (owner):** the developer row on a real phone and a tablet (time for the library's
pictures, the warning's wording in both languages); the answers to Q1–Q4.

**Cannot be proved here:** the recall. It rests on Marqo's published numbers; the project makes and downloads no
explicit picture.

## Authority

- Edits to the paths named in the tasks plus adjacent tests, fixtures, generated l10n and the docs listed.
- Agreed extensions:
  - **download:** `scripts/fetch_assets.py` fetches the three pack files from Hugging Face at the pinned revision
    (about 22.5 MB), locally and in CI's device jobs, as it does for the voices;
  - **local tools:** the spike's throwaway venv with `onnxruntime` (already approved for the spike) to write
    `committed_scores.json` and to run the real set locally; no new install beyond it;
  - **CI:** the cache key change in `platform.yml`;
  - **devices:** the bench on a local Android emulator and an iPhone simulator;
  - **VCS:** the branch `feat/image-check`, commits, push, PR, merge and close-out as `CLAUDE.md` sets for a single
    plan.
- No new Dart package, no change to the licence allowlist, no account, no store step, no money (0 USD).
- Stop and wait for the owner: T1's stop condition; a false flag on a committed or real picture at 0.8 with the
  pack's file; any wish to store or send a result; anything that needs a new package.
- Blocking questions: none. Q1–Q4 have defaults; an answer that differs changes the plan's revision.

## Review

Revision 1 — self-review (stranger test) and the architecture check in planning mode done; submitted for the owner's
approval; approved on 2026-12-30 as recommended.

## Execution notes (nonbinding)

- Start 2026-12-30 (Opus, worktree `kritzel-theater-image`, branch `feat/image-check` from `origin/main` `11109aaa`;
  the plan's baseline `5672425c`). Working tree clean before the first edit. Since the baseline: module model entries
  (ADR-0040, `audio_model.dart`, `stories_model.dart`, the boundary check knows model entries) and plans only; nothing
  the plan relies on changed. ADR-0040 is now taken, so T6 uses the next free number.
- T1 done: lock `assets/image_check/image_check.lock.json` (pack `marqo-nsfw-384`: `model.onnx` with the spike's pin,
  `LICENSE-APACHE-2.0.txt` 8243 B, `MODEL_NOTICES.md` 1149 B, both from the export at `8edc47ee…`), committed
  `credits.txt`, `fetch_assets.py`, `.gitignore`, `pubspec.yaml`, the four cache steps in `platform.yml`,
  `fdroid/README.md`; test `test/eval/image_check/image_check_pack_test.dart`; the asset list of
  `developer_build_guard_test.dart` gets the two entries. Stop condition checked: both texts exist at the revision and
  the licence is Apache-2.0; `MODEL_NOTICES.md` names the export's source as `KanariKanaru/nsfw-image-detection-384`
  at `dcbee2f0…` (a copy of Marqo's card and weights, Apache-2.0), recorded as is. `fetch_assets.py` + `--check`: 23
  files verified; `flutter test test/eval/image_check test/architecture/developer_build_guard_test.dart`: 14 passed, 1
  skipped (the local eval).
- T2 done: `image_check/domain/` (`picture_check.dart`, `check_pictures_use_case.dart` with
  `CheckPicturesCancelled`, `share_decision.dart`), the entry `image_check.dart`, `parts.drawings.image_check:
  ["library"]`, the part's node and arrow in the level-2 diagram (the boundary check compares it, so it came forward
  from T6). Refinement: `PictureChecker.check` takes an optional `onProgress` (the use case's progress needs it; the
  shape otherwise as bound). A checker that throws leaves its pictures to the others (not checked if none). Recorded
  scores: the spike's venv recreated in `build/image_check_venv` (onnxruntime 1.32.0), the pack's `model.onnx` cloned
  into the spike's cache; the eval harness now also writes `committed_scores.json` on committed sets
  (`committedScores` in `image_check_eval.dart`); 170 pictures, highest 0.627 (synthetic), none at 0.8; copied to
  `test/fixtures/drawings/image_check/`. Tests: 18 in `test/features/drawings/image_check` green, boundary check 0
  violations (the `stories/writing` size mark was already past at the baseline).
- T3 done: `data/bundled_image_check_model.dart` (`file()`, `licence()`, `registerLicence()`),
  `data/imaging/opencv_check_input.dart` (`checkRgbSync`, `checkInputSync`, `checkTensorOf`; the alpha blend reads
  through `bytesOf`/`matFromBytes`, so the memory guard holds), `data/onnx_picture_scorer.dart` (`OnnxPictureScorer`,
  `nsfwScore`; a build without the file scores every picture null instead of throwing), `presentation/
  image_check_providers.dart` (`pictureCheckersProvider`, `checkPicturesProvider`), `image_check_model_licence.dart`;
  `drawings.dart` exports, `run_kritzel_theater.dart` registers the licence. Tests: the parity with the spike's
  `modelInput` for the 17 made-up photos, a sample-pack cut-out with alpha, a transparent and a grey picture; one
  pixel's floats; unreadable → null; the softmax; the pack without the model; the copy and its check; the licence
  entry. `flutter test test/features/drawings/image_check` 29 passed, `test/architecture` 72 passed, boundaries 0.
- T4 code done: `integration_test/image_check_test.dart` (the provider's real `CheckPictures` through
  `kritzelAppContainer()` on the six device photos plus the sample pack's pictures from the build, none flagged or
  unchecked at 0.8, the highest score reported; `flagAt: 0` flags every photo; skipped with a message without the
  model) and `tool/image_check_bench_main.dart`. Deviation: `integration_test/fixtures/test_photos.dart` holds six
  photos, not 17, so the device set is those six plus the bundled sample pack (drawings, cut-outs, plates). Real set
  locally (numbers only, output deleted): 251 pictures, highest 0.630 (a real cut-out), none at 0.8 with the pack's
  file. Bench on simulators not run yet: booting the iPhone simulator alone took the disk from 15 to 11 GB (the rule
  is 10 GB free), so an iOS or Android build on top was not safe; the CI Android device jobs report the per-picture
  time of the made-up set in the job summary instead. Pending.
- T5 done: `presentation/share_pictures_flow.dart` (`sharePicturesAfterCheck`, `ShareAfterCheck`, and the result type
  `ShareCheckResult` with `gateNote` for the unchecked export, the executor's choice the plan left open; an optional
  `check` stand-in for the developer row), `lib/app/developer/image_check_row.dart` on the developer screen, the
  strings in both ARB files; widget tests at four sizes, two languages and 320 × 568 German, and the developer row's
  test. Decision: an upload whose pictures could not be checked shows a short note with one "Close" (no gate, no
  picture: nothing is revealed), since the child's warning would be untrue there. Fable subagent: final wording
  (warning without any hint of what is wrong, "A grown-up is here", page title "Flagged pictures" / "Auffällige
  Bilder", note title "This stays on the device"), drawn icons beside the dialog texts, the note surface and white
  picture cards on the grown-ups' page, a screen-reader label per picture (`imageCheckPictureLabel`), and
  `developerImageCheck` = "Picture check" (the English word check forbids "image"). Reviewed: keys, getters and
  rules kept, no sound, no new asset; 73 tests green. Note: the subagent ran `git stash`/`stash pop` once in this
  worktree; nothing of the executor's was lost (checked: committed and untracked files intact).
- T6 done: `test/architecture/image_check_guard_test.dart` (a: nothing in `ai_access`, `ai_scan`, `scanning`,
  `review` reaches the check; b: the part imports no `ai_access`, HTTP, `shared_preferences`, drift, `dart:io` only
  in the model's opener; `no_logging_guard_test.dart` already covers all of `lib/`, no change);
  [ADR-0042](../architecture/adr/0042-pictures-are-checked-on-the-device-before-sharing.md) (0041 is reserved by
  plan module-model-entries) and the ADR index; `docs/modules/drawings.md` (seven parts, the bullet, the table row,
  the diagram from T2); `architecture.md` (constraints, bundled models, the `drawings` row, §8 privacy, the ADR list);
  `CLAUDE.md` (the part and the one clause in "Kids' privacy", both listed in this plan); the evaluation ("Decided",
  "Device numbers"); `FIRST_DRAFT.md` (Q1–Q4 answers); `TASKS.md` (the line ticked, the owner's check and the bench
  as open items, the export's duty on its line); `docs/log.md`; `docs/plans/index.md`. Impact check done by hand
  against `document-with-okf`'s list (module page, architecture, ADR, index, log; no other page names the parts of
  `drawings`); OKF validator conformant (5 old warnings), boundaries 0 violations.
- T7 local gates: format clean; `flutter analyze` no issues; `flutter test` 6027 passed, 174 skipped (local evals);
  `check_boundaries.py` 0 violations (the `stories/writing` size mark was past at the baseline); `check_spdx.py`,
  `check_licenses.sh` (no new package), `check_website.py`, `check_store_texts.py`, `check_release_texts.py` (5
  Impressum placeholders, not strict), `fetch_assets.py --check` (23 files), `build_runner` (no change), OKF validator
  conformant. `/code-review` at medium: one confirmed finding fixed (a 16-bit PNG was read byte by byte; now scaled
  to 8 bits, other depths not checked; test added). Device tests use no text field (the `typeInto` rule n/a).
- Intent: push `feat/image-check` and open the PR (the coordinator watches CI and merges; this session does not).
- Pushed `feat/image-check` at `20134f94`, PR #291 (https://github.com/AlSherif/kritzel-theater/pull/291); runs CI
  52682026631, Platform 52682026675, CLA 52682026753. Handed back to the coordinator for CI and the merge (this
  commit is local only: no notes-only push).
- Merged `origin/main` (`0d77ef3c`, PR #288 "item pages and links") into `feat/image-check` at the coordinator's
  request; conflicts resolved by keeping both sides (`run_kritzel_theater.dart`'s `show` list, both ARB files' new
  keys, `docs/log.md`; `docs/modules/drawings.md`: seven parts plus plan 7's `library` line). `flutter pub get`,
  format, analyze, `flutter test` (6162 passed, 174 skipped), `check_boundaries.py` (0 violations) and the OKF
  validator pass. Pushed merge `21ebf7ec`; runs CI 52693830763, Platform 52693830741, CLA 52693826788 (this commit is
  local only: no notes-only push).
- Result: CI 52693830763 and Platform 52693830741 on `21ebf7ec` green; merged by the coordinator as PR #291, merge commit
  `567e7030`; `feat/image-check` deleted remotely and locally, worktree removed.
- Done: PR #291 merged on 2026-12-30 (`567e7030`). Not to be resumed.
