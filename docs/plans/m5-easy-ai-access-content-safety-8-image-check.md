---
type: Plan
title: "M5 · Easy AI access & content safety · 8/9 · The on-device image check"
description: "Eighth plan of the batch: the image content check the spike recommends (docs/evaluations/image-check.md, 'Recommendation', binding). It runs on the device in drawings' new part image_check through ONNX Runtime and is enforced in ai_access's gateway through the port ImageSafety, which the app shell wires, so every picture sent to the AI is checked. A flagged picture isn't sent: the family sees why and a parent may override. drawings exports the check for the import paths (.story import, figure import), which call it when they are built. If the spike found no fit model, this plan stops and the owner decides. 0 USD."
tags: [plan, safety, image-check, drawings, ai_access, onnx, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: image-check
milestone: M5
batch: "Easy AI access & content safety"
revision: 1
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 8/9 · The on-device image check

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 8. Inputs:
- the [image check spike](m5-single-image-check-spike.md) and its evaluation `docs/evaluations/image-check.md`, whose
  "Recommendation" binds this plan (model, files, thresholds, delivery); the spike runs before this plan;
- the owner, 2026-12-21: "Ideally we should also scan pictures locally for improper content";
- Q3 (recommended, **the owner's confirmation pending**).

Mode **detailed**: a new on-device model, a new gateway rule, a new port across modules wired by the shell.

**When and where:** after plan 7 is merged and the spike's PR is merged; worktree `../kritzel-theater-next`, branch
`feat/image-check`. Re-read the Recommendation first; where it differs from this plan's assumptions (size, delivery,
categories), follow it and record the adjustment in the execution notes.

## Outcome and scope
- **Outcome:**
  - before any picture leaves the device for the AI (the scan's paper area, a cut-out for the parts or the
    assessment, a stage set's contact sheet), the gateway asks `ImageSafety`;
  - a picture over the Recommendation's thresholds is not sent; the consumer shows "This picture may not be suitable
    to send" with "Send anyway" behind the parent gate (the override is for this picture and this send);
  - `drawings` exports `ImageCheck` (`checkImage(bytes) → ImageVerdict`) for imports;
  - the model is delivered as the Recommendation says.
- **Acceptance:**
  - unit tests of the verdict rules (thresholds per category, the audience rule of Decision 3);
  - gateway tests: a flagged image → `AiImageFlagged` before any send, no spend; with `allowFlaggedImages` after the
    parent gate → sent;
  - an unwired port → images refused (`AiImageUnchecked`), so no path can skip the check;
  - the spike's negative set passes through the real check on the host (no false flags at the chosen threshold);
  - the hard negatives within the spike's rate;
  - widget tests of the flagged message and override in the scan, the parts and the stage set description, at phone
    and tablet sizes;
  - an integration test with a fake check that flags;
  - the time per picture on the Android emulator in CI under the Recommendation's bound;
  - F-Droid: included if its licence allows (it should: the allowlist was the spike's condition);
  - all gates.
- **Non-goals:**
  - no import UI (the `.story` import and the figure import call `ImageCheck` when they are built; notes on their
    `TASKS.md` lines);
  - no server-side check;
  - no check of pictures that never leave the device (the library itself);
  - no change to OpenRouter's own screening.
- **Stop if:** the spike's evaluation says no candidate is fit; report it, and the owner decides whether the beta goes
  without a local image check (the AI's own refusal, OpenRouter's screening and the parent's consent remain).

## Repository and architecture
- **Port in `ai_access`** (`gateway/domain/`):

```dart
abstract interface class ImageSafety {
  Future<ImageVerdict> check(AiImage image, AiAudience audience);
}
sealed class ImageVerdict { const ImageVerdict(); }
final class ImageOk extends ImageVerdict { const ImageOk(); }
final class ImageFlagged extends ImageVerdict { final List<String> categories; const ImageFlagged(this.categories); }
```

  The gateway runs it on every `AiImage` after the limits and before the send. Failures `AiImageFlagged(categories)`
  and `AiImageUnchecked` join `AiFailure` and `AiProblem`. `AiRequest.allowFlaggedImages` is set only by
  `resolveFlaggedImage` (presentation helper: the parent gate first).
- **Implementation in `drawings`**, new part **`image_check`** (bottom part, no other part needed):
  - `domain/` (the verdict rules, thresholds from config);
  - `data/` (the ONNX adapter on `flutter_onnxruntime`, the model file through `lib/core/pinned_assets.dart` like the
    cut-out model);
  - exported from `drawings.dart` as `ImageCheck` and `drawingsImageSafety` (the `ImageSafety` implementation).
- `lib/app/app_overrides.dart` wires `drawingsImageSafety` into `ai_access`'s `imageSafetyProvider`; tests override it
  with fakes. `ai_access` does not depend on `drawings` (the shell wires it, like `StoryStage`).
- **Delivery:** as the Recommendation says. Bundled: through `scripts/fetch_assets.py` and a release asset pinned by
  SHA-256, like ADR-0025. Optional download: through the delivery path of D4 if it exists by then, otherwise bundled
  now with a `TASKS.md` line to move it.

```mermaid
flowchart LR
  consumers["drawings and stories consumers"] -->|AiRequest with images| gw["ai_access gateway (changed)"]
  gw -->|check each image| port["ImageSafety port (new)"]
  shell["lib/app appOverrides (changed)"] -. "wires" .-> port
  port --> impl["drawings/image_check (new part): ONNX model"]
  imports["later: .story import, figure import"] --> impl
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Placement | Implemented in `drawings` (pictures and on-device vision models live there), enforced by `ai_access` through a port the shell wires | Every picture sent passes the gateway; `ai_access → drawings` would be a cycle (`drawings → ai_access`); a new safety module would be a new top-level module for one model | isaqb |
| 2. Unwired = refuse | An unwired `ImageSafety` refuses images | A forgotten wiring must not silently skip the check (fail closed) | isaqb |
| 3. Audiences | The check runs for every audience; thresholds per audience as the Recommendation sets them (stricter for `child`), the override behind the parent gate for all | Pictures go to a third party under the project's account (Kritzel AI) or the family's; the owner's "scan pictures locally" names no audience exception (Q3 pending) | Q3 |
| 4. The override | Per picture and per send, after the parent gate; nothing remembered | Keeps a later send checked again | judgement |
| 5. Budget | 0 USD | No AI requests; the check is local | coordinator |

## Tasks
### T1 — The port and the gateway rule
- `ImageSafety`, the verdicts, the failures, `allowFlaggedImages`, `resolveFlaggedImage`, ARB de and en; gateway tests.
- Check: `flutter test test/features/ai_access/`.

### T2 — The part `drawings/image_check`
- The model adapter, pinned asset or download, the rules with the Recommendation's thresholds; `parts.drawings` gains
  `image_check`; the level-2 diagram on `docs/modules/drawings.md`; `ImageCheck` exported.
- Check: unit tests; a host test over the spike's negative set (skipped in CI if the model file is too big for the
  `checks` job: then the eval's dry-run plus one tiny fixture); boundary check.

### T3 — Wiring and consumers
- `appOverrides()` wires it; every consumer handles `AiImageFlagged` through the helper.
- Check: widget tests (Acceptance); `integration_test/image_check_test.dart` with a flagging fake; the time per picture
  measured on the Android emulator in the PR's run.

### T4 — Docs and delivery
- `docs/modules/drawings.md` (part `image_check`), `docs/modules/ai_access.md` (the port, the gateway's order),
  architecture §5 (`drawings` row) and §8 (privacy and safety: the local check), an ADR (next free number) "Pictures
  are checked on the device before they leave it" if the Recommendation brings a model (licence, provenance, delivery,
  as ADR-0025), `TASKS.md` (notes on the `.story` import and the figure import lines), `docs/log.md`.
- Batch pipeline; next branch `feat/privacy-and-store-texts`.

## Verification
All gates of CLAUDE.md "Build & test"; Android device tests in CI; a local iOS simulator run of `image_check_test`
and the scan test if the model brings native settings (ONNX Runtime is already in the app). Deferred: the owner's
phone check (a scan of a real drawing passes without a flag).

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/drawings/**`, `lib/features/stories/**` (consumers'
handling), `lib/app/**`, `lib/core/pinned_assets.dart`, `scripts/fetch_assets.py`, `assets/**`, `lib/core/l10n/*.arb`,
`test/**`, `integration_test/**`, `architecture-rules.json`, `docs/**`, `TASKS.md`. Agreed extensions: fetching the
recommended model file into the build (pinned) and, if the Recommendation says so, publishing it as a release asset of
this repository (as `cut-out-model-v1`; a remote write the executor notes before and after). Stop for the owner: the
spike's "no fit model", or a model licence the spike didn't clear. VCS writes as the batch pipeline describes.
Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: implemented where the
pictures and models live, enforced at the one gate, wired by the shell, fail closed). Submitted with the batch for the
owner's approval.
