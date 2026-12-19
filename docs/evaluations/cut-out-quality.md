---
type: Evaluation
title: "Cut-out quality: whole figures on the six real photos"
description: 'The cut-out quality spike of M4 (plan cut-out-quality-spike). The owner''s rule "no figure can have its face or middle or lower half cut off" as a measured whole-figure check (head, middle and lower region points, height, nothing of another figure) on the 18 actors of the six real photos; today''s paths measured (local presort, seed taps, the cut assist with the default model''s, the free variant''s and Haiku''s recorded answers, the saved sprite); where the pixels go (the assist''s split leaves heads and lower halves as leftovers; the sprite loses nothing); model-free repairs and a paid hints request (0.0164 USD) compared with EfficientSAM Ti and S prompted by the AI''s boxes (host quality and speed, device times, sizes, licences, SA-1B terms); recommended (17/18 with the default answers) is the model-free repair, no model in the app for now.'
tags: [evaluation, drawings, cut-out, segmentation, cut-assist, efficientsam, onnx, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T18:00:00Z }
---

# Cut-out quality: whole figures on the six real photos
Status: measured 2026-12-19 with plan [cut-out-quality-spike](../plans/m4-single-cut-out-quality-spike.md) (single
plan alongside the batch "Story writing"). The owner chose EfficientSAM-S on 2026-12-19; plan
[cut-out-fix](../plans/m4-single-cut-out-fix.md) built it (see "Fix" at the end, [ADR-0025](../architecture/adr/0025-cut-assist-on-device-model.md)).
The owl's lower region points were checked and the overlays re-rendered for the owner to look at again.

## Summary
- **The rule as a check.** The owner (2026-12-19): "no figure can have it face or middle or lower half cut off". Per
  actor, on the mask the family would get: it holds the actor's head, middle and lower region point (within a finger
  radius, 1.5 % of the sheet's long side), reaches the top and bottom of the expected box (within 5 % of its height
  plus the boxes' 1 % sheet margin), and is clean (holds no other actor's seed or region point, and at most 1 % of it
  lies in another figure's box outside its own). Pass = all three. Items get height and clean only.
- **Today** (default model's recorded answers): local presort **4/18**, one seed tap per actor 4/18, with background
  taps 6/18, the cut assist **11/18**, and the sprite the stage shows **11/18** (identical to the mask: `cutOut`'s
  crop, edge smoothing and speck removal lose nothing measurable).
- **Where the pixels go.** Every AI box (grown as the assist grows it) holds its whole figure except the smallest's
  toe tips. The losses come from the assist's split (step 1): a head or a lower half stays a leftover the review
  doesn't show (tallest person, cat, child, frog, girl); and the large princess holds the child's head.
- **Model-free repair: 17/18** (sprite 17/18): join the leftovers inside the finding's box (whole, or their part in
  the box when it touches the figure), cut to the ink, let the actors' boxes arbitrate, fill holes. Free variant
  16/18, Haiku 15/18 (their misses are missing or merged boxes, which no repair fixes). The one miss left: the
  smallest's toe tips, outside the AI box.
- **Hints (paid, 0.0164 USD):** a head point and a lowest point per figure don't help as must-keep seeds (11/18);
  no scan contract change is recommended.
- **A promptable model:** EfficientSAM-S prompted by the AI box reaches 17/18, and 18/18 grown with the ink pieces it
  touches, with visibly cleaner edges (no fence posts, no sky scribble); EfficientSAM-Ti 14–15/18. Cost: +106 MB
  (S, fp32) or +41 MB (Ti), 1.4 s (S) or 0.66 s (Ti) per photo for the encoder on the host CPU; SA-1B's research-only
  terms are unclear for weights trained on it. On the iPhone simulator and the Android emulator the app's ONNX Runtime
  gives the host's masks exactly (S: 1.5 s and 7.2 s per photo there). Prompted by a seed tap alone (the offline case): 3–5/18, no better
  than the local taps.
- **Recommendation:** the model-free repair in the cut assist (the fix plan's scope below); no model in the app now
  (the owner: "better of course if we can do without"); EfficientSAM-S stays the measured option if the fix plan's
  check on more drawings shows misses the repair can't reach.

## Method
- **Ground truth:** `test/fixtures/drawings/real/expected.json` version 2: per actor a `regions` object with a `head`,
  `middle` and `lower` point on the figure's own strokes (54 points, drafted from crops of each actor;
  [overlays](cut-out-quality/regions/): boxes, seeds and the three points with the finger radius). The loader reads
  versions 1 and 2. The check is `checkWholeFigure` in `test/support/real_photos.dart`; the rules are in
  `test/fixtures/drawings/real/README.md`, "Whole-figure check".
- **Adjustments to the plan's check (Decision 2):** the height slack adds the boxes' 1 % sheet margin (without it the
  two red birds, cut whole, failed "top": the margin alone is 8 % of their height); "clean" also fails when more than
  1 % of a mask lies in another figure's box outside its own (the owner's "parts of other figures": the points alone
  let the large princess with the child's head pass).
- **Eval:** `test/features/drawings/review/cut_out_quality_eval_test.dart` runs in `flutter test` offline on the
  recorded answers (about 14 s: today's paths with the default model and the recommended repair). With
  `KRITZEL_EVAL_DETAILS=1` it runs every model, repair, hints answer and model mask (about 100 s) and writes
  `build/eval/cut-out/check.md` (summary, per actor, items, the trace), overlays per path, the cut-out strips and
  `prompts.json` (the prompts for the model). Helpers in `test/eval/cut_out/`.
- **Recorded answers:** the AI scan evaluation's answers of Muse Ember 1.1 at `minimal` (default), its free variant and
  Claude Haiku 5.5 at `medium` (`docs/evaluations/ai-scan/raw/`); the hints answers in
  [cut-out-quality/raw/](cut-out-quality/raw/).
- **Model:** `scripts/cut_out_sam.py` (not run in CI) runs EfficientSAM's ONNX encoder and decoder on the host with
  ONNX Runtime 1.32 (Python, a throwaway venv; numpy, opencv-python-headless) on the working images and the prompts,
  and writes masks to `build/eval/cut-out/sam/`, which the eval scores like every other path. The device bench is
  `tool/cut_out_bench_main.dart` (debug-only, outside `lib/`) on the app's `flutter_onnxruntime`.

## Results with the default model's answers
| Path | Pass | Head | Middle | Lower | Height | Clean | Mask area / box (median) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| (i) local presort | **4/18** | 17 | 17 | 15 | 15 | 6 | 122 % |
| (ii) one seed tap per actor (A) | **4/18** | 15 | 16 | 13 | 10 | 11 | 48 % |
| (ii) with background taps (B) | **6/18** | 15 | 17 | 14 | 10 | 13 | 50 % |
| (iii) cut assist | **11/18** | 14 | 16 | 17 | 14 | 17 | 46 % |
| (iv) its sprite | **11/18** | 14 | 16 | 17 | 14 | 17 | – |
| (a) holes filled | 12/18 | 15 | 17 | 17 | 14 | 17 | 47 % |
| (a) grown with ink pieces | 13/18 | 16 | 17 | 17 | 14 | 17 | 47 % |
| (a) leftovers joined | 15/18 | 17 | 18 | 18 | 16 | 17 | 50 % |
| (a) leftovers joined, in-box parts too | 16/18 | 18 | 18 | 18 | 17 | 17 | 52 % |
| (a) … trimmed to ink | 15/18 | 18 | 18 | 18 | 17 | 16 | 50 % |
| (a) … boxes arbitrate | 17/18 | 18 | 18 | 18 | 17 | 18 | 52 % |
| **(a) … trimmed to ink, boxes arbitrate (recommended)** | **17/18** | 18 | 18 | 18 | 17 | 18 | 52 % |
| (iv) its sprite | **17/18** | 18 | 18 | 18 | 17 | 18 | – |
| (b) EfficientSAM-S, AI box | 17/18 | 18 | 18 | 17 | 17 | 18 | 46 % |
| (b) EfficientSAM-S, AI box, grown with ink pieces | **18/18** | 18 | 18 | 18 | 18 | 18 | 46 % |
| (b) EfficientSAM-Ti, AI box | 14/18 | 18 | 18 | 16 | 14 | 18 | 44 % |
| (b) EfficientSAM-Ti, AI box, grown with ink pieces | 15/18 | 18 | 18 | 17 | 15 | 18 | 44 % |
| (b) EfficientSAM-S, seed tap only (offline) | 5/18 | 13 | 11 | 9 | 5 | 18 | 23 % |
| (b) EfficientSAM-Ti, seed tap only (offline) | 3/18 | 11 | 10 | 8 | 3 | 18 | 17 % |

Negative points (the other findings' centres) change nothing for either model ("box-neg" rows in `check.md`). The
"mask area / box" column is a rough cleanliness number the check doesn't see: the share of the expected box a mask
covers (paper, fence posts and scribble a mask takes along raise it).

### Per actor
Default model's answers; ✓ = pass, else what fails ("+name": holds another actor's point; "x % foreign": that share
of the mask lies in another figure's box). "Taps B" is one seed tap per actor plus the background taps; the model
columns are the box prompt without the ink growth (EfficientSAM-S misses only the owl's feet on the branch, which the
ink growth adds back).

| Actor | Presort | Taps B | Assist | Repaired | EfficientSAM-S | EfficientSAM-Ti |
| --- | --- | --- | --- | --- | --- | --- |
| family / tallest person | 2.5 % foreign | top, bottom | middle, lower, bottom | ✓ | ✓ | ✓ |
| family / person in blue | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| family / middle person | +second smallest+smallest | head, top | ✓ | ✓ | ✓ | ✓ |
| family / second smallest | +middle person+smallest | +middle person | ✓ | ✓ | ✓ | ✓ |
| family / smallest | +middle person+second smallest | ✓ | bottom | bottom | ✓ | ✓ |
| cat / cat | ✓ | ✓ | head, middle | ✓ | ✓ | ✓ |
| owl / owl | ✓ | top | ✓ | ✓ | lower, bottom | lower, bottom |
| princesses / princess left | +princess with star+child | lower, bottom | ✓ | ✓ | ✓ | ✓ |
| princesses / princess with star | +princess left+child | +princess left+child | ✓ | ✓ | ✓ | ✓ |
| princesses / child | lower, +large princess | lower, bottom, 10.8 % foreign | head, top | ✓ | ✓ | ✓ |
| princesses / large princess | middle, lower, bottom | head, top | 1.8 % foreign | ✓ | ✓ | lower, bottom |
| princesses / princess with glasses | lower, bottom | middle, lower, bottom | ✓ | ✓ | ✓ | ✓ |
| animals / bunny | +frog+owl | +frog+owl | ✓ | ✓ | ✓ | ✓ |
| animals / frog | head, top, +bunny | head, top, 6.3 % foreign | head, top | ✓ | ✓ | ✓ |
| animals / owl | +bunny+frog | lower | ✓ | ✓ | ✓ | ✓ |
| animals / red bird left | +red bird right | ✓ | ✓ | ✓ | ✓ | bottom |
| animals / red bird right | +red bird left | ✓ | ✓ | ✓ | ✓ | bottom |
| girl / girl | ✓ | ✓ | head | ✓ | ✓ | ✓ |

### Other models' answers
| Path | Muse Ember 1.1 free | Haiku 5.5 |
| --- | --- | --- |
| (iii) cut assist | 10/18 | 8/18 |
| (a) recommended repair | 16/18 | 15/18 |
| Misses left | middle person (1.3 % foreign), bunny (no box) | child (no box), the two red birds (one merged box) |

### Items (height and clean only)
Default model: local presort 7/36, cut assist 15/36, recommended repair 15/36 (per item in `check.md`). The repair
targets actors; items mostly fail where the scan finds no box (fences, small hearts, lamps) or the box holds an actor
(the box in the bunny's enclosure).

## Where the pixels go (default model)
| Actor | Today | Lost to | Fixed by |
| --- | --- | --- | --- |
| tallest person | middle, lower, bottom | the assist's split: the lower half stays a leftover | leftovers joined |
| smallest | bottom (toe tips) | the AI box ends above the toes | not fixed (EfficientSAM-S gets them) |
| cat | head, middle | the split: the face is a leftover | leftovers joined |
| child (princesses) | head, top | its head is in the large princess's figure and a background leftover | boxes arbitrate |
| large princess | 1.8 % foreign | holds the child's head | boxes arbitrate |
| frog | head, top | the split: the head stays in a leftover with the fence | in-box parts (the leftover's part in the frog's box) |
| girl | head | the split: the face is a leftover | leftovers joined |

- **The sprite** (`cutOut`: crop, edge smoothing, speck removal) loses nothing measurable: (iv) equals (iii) on every
  actor, before and after the repair.
- **The owner's F5 cases** (the story spike's viewing, [story-generation](story-generation.md)): the frog with parts
  missing, the princess with the bag holding parts of other figures and the girl with parts missing are the frog,
  large princess and girl rows above. The tiny house (an item, no region points) is whole with today's code and the
  default answers (height and clean pass; [its cut-out](cut-out-quality/cut-outs/animals-in-enclosures__house.jpg)
  shows the whole house); the half-cut house of the story spike's bundle doesn't reproduce here.
- **Before and after:** [cut-out strips](cut-out-quality/cut-outs/) per actor (today, repaired, EfficientSAM-S),
  e.g. [frog](cut-out-quality/cut-outs/animals-in-enclosures__1.jpg),
  [girl](cut-out-quality/cut-outs/girl-in-her-room__0.jpg),
  [large princess](cut-out-quality/cut-outs/pencil-princesses-sideways__3.jpg),
  [child](cut-out-quality/cut-outs/pencil-princesses-sideways__2.jpg),
  [cat](cut-out-quality/cut-outs/cat-by-tree-sideways__0.jpg),
  [tallest person](cut-out-quality/cut-outs/family-on-meadow-sideways__0.jpg),
  [house](cut-out-quality/cut-outs/animals-in-enclosures__house.jpg).
- **What the repair doesn't clean:** pieces of the fence the frog touches, the family's sky scribble behind the
  figures (as before); EfficientSAM-S leaves both out.

## (a) Repairs with the AI's answers
All on the recorded answers, no spend (`test/eval/cut_out/repair.dart`):
- **Holes filled** (+1): a split part can miss an unpainted face.
- **Grown with ink pieces** (+2): ink pieces (strokes within 0.4 % of the long side are one piece) touching the
  figure, at least half inside the finding's box, not claimed by another finding.
- **Leftovers joined** (+4): every leftover (a figure without a finding) with at least 60 % inside the finding's box
  grown by 4 %, unless it holds another finding's centre.
- **In-box parts too** (+5): a leftover mostly outside the box (a fence, the ground with a head on it) gives its part
  inside the box when that part touches the figure.
- **Trimmed to ink** (−1 alone): the mask cut to the ink within 4 px, its largest piece, holes filled; removes the
  paper a box-shaped cut took along (smaller sprites, cleaner edges); a gap of 2 px lost the child's faint head.
- **Others cut** (±0): pixels outside the finding's grown box inside another finding's box removed.
- **Boxes arbitrate** (+6 with the others): between actors only, a pixel outside the finding's box and inside another
  actor's box is that one's, and a piece of any figure or leftover inside this box only, touching the figure, is this
  one's; fixed and movable things don't arbitrate (the branch's box covers the owl's feet).
- **Hints kept** (with the hints answer): the head and lowest points as must-keep seeds: 11/18, worse than the
  repairs.

### Hints request (paid)
`test/eval/cut_out/hints.dart` and `hints_eval_test.dart`: the app's scan request plus two fields per figure, `head`
and `lowest` (points in 0..1), through the app's gateway with `data_collection: deny` (0 privacy violations); the
app's request is unchanged. Spend: 0.0006 USD (probe, default, cat) + 0.0040 USD (default, 6 photos) + 0.0112 USD
(Haiku, 6 photos) = **0.0164 USD** of 1.00 USD. The hints answers' own boxes give 16/18 (default) and 17/18 (Haiku)
with the recommended repair; their points add nothing. No scan contract change is recommended.

## (b) Promptable model
| Model | Files (fp32) | SHA-256 (encoder / decoder) | Encoder per photo (host) | Decoder per figure (host) |
| --- | --- | --- | --- | --- |
| EfficientSAM-Ti | encoder 24.8 MB + decoder 16.6 MB = 41.4 MB | `84ed466f…0951` / `a62f8fa5…0b11` | 656 ms median, 696 ms max | 17 ms |
| EfficientSAM-S | encoder 89.6 MB + decoder 16.6 MB = 106 MB | `3eea4544…93ed` / `d40a537f…06b6` | 1,386 ms median, 1,499 ms max | 17 ms |

- **Source:** the ONNX exports the authors publish with their demo (Hugging Face Space `yunyangx/EfficientSAM`,
  Apache-2.0), downloaded into the gitignored `build/eval/models/`; full hashes in the plan's execution notes. Host:
  Apple M2 Pro CPU, ONNX Runtime 1.32 (Python); the process's peak memory with both models loaded in turn 1.85 GB.
- **Device** (`tool/cut_out_bench_main.dart`, the app's `flutter_onnxruntime`, debug build, the six working images, one
  box prompt per actor; "peak memory" is the app process's peak resident size, which includes the Flutter engine,
  about 0.5 GB at start):

  | Device | Model | Load | Encoder per photo | Decoder per figure | Peak memory | Mask IoU with the host |
  | --- | --- | --- | --- | --- | --- | --- |
  | iPhone 17 simulator (iOS 26, on the M2 Pro host) | Ti | 0.33 s | 732 ms median, 771 ms max | 23 ms | 1.23 GB | 1.00 (all 18) |
  | | S | 0.25 s | 1,541 ms median, 1,647 ms max | 25 ms | 1.78 GB | 1.00 (all 18) |
  | Android emulator (Medium Phone, API 37, arm64, `nproc` 1) | Ti | 2.0 s | 3,341 ms median, 4,515 ms max | 73 ms | 1.15 GB | 1.00 (all 18) |
  | | S | 0.5 s | 7,191 ms median, 8,185 ms max | 73 ms | 1.64 GB | 1.00 (all 18) |

  Simulators and emulators run on the host's CPU (the emulator on one virtual core here), so these are not phone
  times; the masks match the host's exactly on both platforms. A real phone run is open (none was connected).
- **int8:** not measured (the quantizer needs the `onnx` Python package, outside the approved downloads); weight-only
  int8 usually brings the files to about a quarter (Ti about 11 MB, S about 28 MB), with a quality cost to measure.
- **Prompts:** the AI box (corner labels 2 and 3) is what works; the hint points as positive points help Ti (14 → 17)
  but not S; the other findings' centres as negative points change nothing; a seed tap alone is poor (3–5/18).
- **MobileSAM:** not measured. Its repository publishes a single-file ONNX export command but no ONNX encoder, and
  exporting needs PyTorch, outside the approved downloads. EfficientSAM-Ti is the same class (about 10 M parameters).
- **App size** (review C3: the voices already add about 172 MB to the APK and 194 MB to the iOS app): S adds about
  106 MB, Ti about 41 MB (ONNX files compress little); ONNX Runtime is already in the app for the voices.
- **F-Droid:** ONNX Runtime ships prebuilt native libraries already (the voices); a model adds only an asset, which
  the F-Droid build would leave out or ship (the licence is permissive) with the same build question as the voices.

### Licences
- **EfficientSAM:** code and weights Apache-2.0 (repository `LICENSE`; the ONNX files from the authors' Space).
- **SA-1B** (the dataset SAM and EfficientSAM's fine-tuning used): the "SA-1B Dataset Research License" grants
  access "to access and Reproduce the Licensed Images solely for Research Purposes", defined as "for the purposes of
  conducting research activities and research publications" on "a non-commercial basis", and forbids uses "primarily
  intended for or directed toward commercial purpose" and "any commercial or production purpose". It doesn't mention
  models or their outputs. Read from a mirror of the licence text, not from Meta's own page. **Unclear for weights
  trained on it: a blocker for shipping, not for measuring**; a model in the app needs the owner's (or a lawyer's)
  reading first.
- **EdgeSAM** (another small SAM): S-Lab License 1.0, non-commercial: excluded.

## (c) Research
- **Classical:** closing outline gaps and filling (the repairs' hole fill and ink trim are this); GrabCut with the
  hint points as definite foreground was not measured separately: the losses come from the split, not from the
  in-box cut, and the hint points as must-keep seeds didn't help.
- **Apple Vision** (`VNGenerateForegroundInstanceMaskRequest`, iOS 17+): instance masks of salient foreground
  objects, no download, no Android: reported, not recommended alone (the app is Android and iOS).
- **Salient-object and matting models:** U²-Net (Apache-2.0, u2netp about 4.7 MB) and BiRefNet (MIT, large) give one
  mask per image or crop; per AI box they would compete with EfficientSAM but don't take prompts; not measured
  (training data DUTS and DIS5K with their own terms).
- **SAM 2 tiny** (Apache-2.0, about 150 MB at fp32): larger than EfficientSAM-S; not measured.

## Recommendation
**Rule (owner, 2026-12-19):** a model in the app only if it clearly solves what the model-free repairs don't
("better of course if we can do without, but if it solves our problem that's good"). The model-free repair passes
17/18 with the default answers, the one miss (the smallest's toe tips) being a box miss; EfficientSAM-S solves that
one too and cuts cleaner, but costs 106 MB, about 1.4 s per photo on a fast CPU and an open SA-1B question. So:

1. **Fix plan (before plan 11 and the one-tap story):** in the cut assist (`drawings`, `review/domain/cut_assist.dart`
   and the cutter), after matching: join a finding's leftovers (whole when at least 60 % lies in its box grown by 4 %,
   else their part in the box when it touches the figure; never one holding another finding's centre), cut to the ink
   within 4 px, let the actors' boxes arbitrate, fill holes. Assert the whole-figure check (after the owner confirms
   the region points) at 17/18 with the default model's recorded answers, sprite included; keep the eval's other rows
   as reported numbers. No scan contract change, no new dependency, no model.
2. **No model now.** EfficientSAM-S (box prompt, grown with ink pieces: 18/18) is the measured fallback if the fix
   misses on more drawings; it needs the owner's decision on app size and SA-1B first.
3. **Offline (tap-to-segment):** a seed tap alone doesn't help (EfficientSAM 3–5/18 against the local taps' 4–6/18);
   a box prompt does (17/18 from the AI's boxes). An offline model needs a box from the family (drag a box instead of a
   tap), which the tap-to-segment spike should measure.

## Owner decisions
1. Confirm the 54 region points on the [overlays](cut-out-quality/regions/) (draft ground truth until then).
2. Look at the before and after cut-outs (the [strips](cut-out-quality/cut-outs/)): is "repaired" good enough, and do
   the remaining fence bits and sky scribble matter?
3. The recommendation: the model-free repair now and no model in the app (or EfficientSAM-S, +106 MB, after the SA-1B
   question).

## Fix (plan cut-out-fix, 2026-12-19)
The owner's answers: EfficientSAM-S ("the 3rd pics … is by far superior"), its licence under Apache-2.0 despite SA-1B
("1. yes"), bundled now with an optional download before the beta, hosted on the repository's own release ("3. sure
that's fine"). Built as [ADR-0025](../architecture/adr/0025-cut-assist-on-device-model.md) describes; the numbers below
are the app's own `assistCut` (`test/features/drawings/review/cut_out_quality_eval_test.dart`, default model's answers).

- **The owl's region points:** the animals' owl's lower point lies on its pencil foot (kept); the painted owl's lay in
  the light fork between two toes and moved to the darkest stroke within 8 px, (0.407, 0.816) → (0.411, 0.811). The
  [overlays](cut-out-quality/regions/) now draw large ringed, labelled markers (H, M, L), with a 5× zoom of each owl's
  lower point (`*__owl-lower.jpg`). No result changed.
- **int8:** `scripts/quantize_cut_out_model.py` (onnxruntime 1.32 `quantize_dynamic`, int8 weights) scored with the
  app's pipeline on host masks:

  | Variant | Files | Actors whole | Items (height and clean) | Encoder (host, median) |
  | --- | --- | --- | --- | --- |
  | fp32 (chosen) | 89.6 + 16.6 MB | **18/18** | 21/36 | 1,361 ms |
  | int8, MatMul/Gemm | 26.0 + 4.9 MB | 17/18 | 20/36 | 1,112 ms |
  | int8, all ops | 23.0 + 4.9 MB | 17/18 | 20/36 | 1,074 ms |

  Both int8 variants cut the right red bird short at the bottom; the plan's rule (18/18 first) keeps fp32, so the
  device checks of int8 were not run.
- **Results** (mask and the saved sprite alike):

  | Path | Actors whole | Items (height and clean) | Figures without a finding (family, cat, owl, princesses, animals, girl) |
  | --- | --- | --- | --- |
  | Before the fix (the cut assist alone) | 11/18 | 15/36 | – |
  | Fallback: the steps before, then the repair | **17/18** | 15/36 | 4, 1, 0, 2, 6, 0 |
  | Model path (EfficientSAM-S, recorded masks) | **18/18** | 21/36 | 5, 1, 2, 3, 6, 0 |

  The fallback's one miss is the smallest's toe tips (outside the AI's box). With the free variant's answers the
  fallback gives 16/18, with Haiku's 15/18 (missing or merged boxes). The recorded model masks
  (`test/fixtures/drawings/real/model-masks/`, 43 PNGs, 208 KB) were made from the release's files, and a test checks
  their manifest against the lock.
- **Deviations from the spike's repair,** each measured on the six photos: a background leftover joins only a
  background finding (as the cut assist's step 0 joins pieces); a leftover lying in several findings'
  grown boxes joins only the smallest (else the painted owl, whose box is the whole sheet, took the branch); the
  actors' boxes take back only leftovers' and actors' pieces, never another finding's figure (items acceptable by box
  17 → 19 of 36); the repaired figures arbitrate with actors first (else the branch's smaller box took the owl's feet:
  16/18); trimming to the ink doesn't fill holes, the caller does. In the model path a local figure's rest is opened by
  2 px before the share rule (a sliver along a finding's edge is no figure). `ai_cut_assist_eval_test.dart`: actors
  acceptable 17 → 18, items acceptable 20 → 19 (the background rule gives one piece back to the background).
- **The owl:** on the model path the painted owl keeps its feet and holds none of the items (the hearts are the
  hearts'); a thin outline stroke of the large heart stays on it (top right of its [strip](cut-out-quality/cut-outs/painted-owl-on-branch__0.jpg)).
  The fallback's painted owl holds the top-left heart's leftover piece, the spider and the pink leaf: its box is the
  whole sheet, a known limit of the fallback.
- **The [strips](cut-out-quality/cut-outs/)** now show before the fix, the fallback and EfficientSAM-S.
- **On the simulators** (`integration_test/cut_out_model_test.dart`: the 1000 px photos, the recorded answers, the real
  model through the review's own loading): iPhone 18 Pro (iOS 27.2) **18/18**, all 43 findings cut by the model,
  2.9–4.4 s per review load, peak memory 1,669 MB; iPad Pro 13" (M5) 18/18, 2.8–4.8 s, 1,660 MB. Simulators run on the
  Mac's CPU: a real phone, an older one included, is the owner's check.
- **App size** (release builds with and without the model's files): APK (arm64) 262.2 → 360.6 MB (+98.4 MB), iOS app
  227.1 → 333.3 MB (+106.2 MB); on Android the model is copied once more into app storage (106 MB).

