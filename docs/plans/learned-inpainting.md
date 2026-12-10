---
type: Plan
title: "Evaluation: learned inpainting for background plates (LaMa, MI-GAN)"
description: An evaluation page, no app code - whether a learned inpainting model should fill the holes of background plates instead of (or after) OpenCV's Telea inpainting; licences of code, weights and training data, model size, on-device runtime and speed, F-Droid consequences, and the quality on the six real photos measured in a throwaway local setup against today's plates; a recommendation for the owner. Last plan of the M2.6 batch; closes the batch.
tags: [plan, evaluation, drawings, background-plate, inpainting, lama, mi-gan, onnx, licence, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: learned-inpainting
revision: 1
mode: compact
baseline: 303046d
---
# Evaluation: learned inpainting for background plates

Ticket: none. TASKS.md, Evaluations: "Learned inpainting for background plates". Owner decision 2026-12-10
(FIRST_DRAFT.md, "Library and stage sets", item 2). Batch plan 7 of 7 (last; after
[wide-stage-sets](wide-stage-sets.md)). Mode **compact**: a documentation deliverable with an optional local
measurement; no app code, no dependency change.

**Goal:** `docs/evaluations/learned-inpainting.md` (frontmatter `type: Evaluation`, like `tap-to-segment.md`) answers,
with sources: (1) candidates: LaMa (big-lama and smaller exports), MI-GAN, and any other permissively licensed
inpainting model found (check each, e.g. ONNX exports used by open-source apps); (2) licences of code, weights and
training data (Places365 and others), judged against the CLAUDE.md allowlist and the AGPL/App Store/F-Droid rules;
(3) size (fp32, fp16, int8 where offered) and runtime (ONNX Runtime, shared with the tap-to-segment spike, or
others), F-Droid build consequences (prebuilt native libraries); (4) speed: measured on the host CPU, plus published
mobile figures with their sources (no device measurement in this plan); (5) quality on the six real photos in
`test/fixtures/drawings/real/` (holes from the actor boxes in `expected.json`, refined to the ink inside them): Telea
(today's plate, `cv2.inpaint` with the app's dilation 4 px and radius 5) versus each model, judged on crayon texture,
lines running into the hole and paper colour, with a short table and the owner's own look at the side-by-side images;
(6) a recommendation (keep Telea, add a model as an optional download, or bundle one) with the decision the owner has
to make. **Preserve:** "Spike code stays on local branches, never in `main`" (`docs/evaluations/index.md`); images of
the children's drawings and results stay outside git. **Non-goal:** integrating a model into the app.

## Change
- `docs/evaluations/learned-inpainting.md` (new), `docs/evaluations/index.md` (entry), `docs/log.md`, `TASKS.md` (tick
  the Evaluations line; add follow-ups the recommendation needs, e.g. a spike or "no change").
- Measurement (optional, only with the owner's batch approval of the extension below): throwaway scripts and outputs
  in `build/inpainting-eval/` (gitignored) or the session's scratch folder; a Python virtual environment there with
  `numpy`, `opencv-python`, `onnxruntime`; model files downloaded from their official release pages (GitHub, Hugging
  Face), licences read before download. If the extension is not approved, write the page from public sources and
  mark quality and speed as "not measured".
- Batch close-out (last plan): CLAUDE.md batch paragraph says the M2.6 batch is done (PR numbers), on a local
  `docs/close-m2.6-batch` branch that the owner lands (CLAUDE.md "Batch pipeline").

## Check
- Docs validator conformant (2 known warnings):
  the docs validator from the owner's checkout run on the worktree's `docs` (CLAUDE.local.md: `.venv/bin/python
  .claude/skills/validate/scripts/okf_validate.py docs`, with absolute paths to the main checkout's `.venv` and script); review of the diff (text-only change); `git status` shows no files from `build/` staged.
- CI: `checks`; `platform` skips the device jobs for a docs-only PR and passes.

## Authority
Edits to the paths in *Change*; the docs validator. Agreed extensions (owner batch approval): **downloads into a
throwaway folder outside git** (Python packages above, model files) for the local measurement only, nothing added to
the app, `pubspec.*` or the repository; **external runs and VCS** as in [background-plates](background-plates.md),
for branch `docs/learned-inpainting`, plus the local `docs/close-m2.6-batch` branch (not pushed). No paid services, no
accounts. Blocking questions: none (if the download extension isn't approved, the page is written from public
sources only).

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
