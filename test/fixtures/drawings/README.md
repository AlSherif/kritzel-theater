# Drawing fixtures for the segmentation tests

## Synthetic set (`synthetic.dart`)
Generated at test time, so it needs no binary files and its masks are exact:

- Figures are painted with the crayon painters of the sample show (`lib/app/demo/demo_art.dart`, `crayon.dart`) or
  with the crayon toolkit directly (coloured fill without outline, thin grey pencil outlines).
- Each figure is painted once onto the sheet and once alone onto a transparent canvas. Its alpha channel (from 25 %,
  so the crayon's lighter passes count) is its mask; for outline-only figures the filled outline is. A figure's
  *visible* mask leaves out the pixels a figure painted later covers, so overlapping pairs have disjoint masks.
- Cases: well separated figures (`separateSheets`: crayon figures, the owl whose eyes are lighter than the paper, fill
  without outline, pencil outlines); touching pairs (`touchingSheets`: two figures side by side, the right one pushed
  5–25 % of the narrower width over the left one beyond first contact); noisy sheets (`noisySheets`: stronger grain,
  speckles and a lighting gradient); a blank sheet and a grid of many small figures (the candidate cap).
- Every case is seeded: the same call renders the same sheet. Sheets are encoded as JPEG (quality 90), like a saved
  drawing; the lossless PNG is kept for the generator's own test.
- `iou` and `bestIou` compare candidates with the known masks. The quality bar (plan `figure-segmentation`) is
  checked in `test/features/drawings/review/opencv_segmenter_test.dart`.

## Photo set (`photos/`)
17 made-up photos of children's drawings (CC0, made by `tool/made_up_drawings/`), with exact ground truth, recorded
scan answers and model masks; the expected results per photo are in `photos/README.md`. The tests turn each photo
upright and crop it with the scan code (as the family would), segment it and check the README's measured criteria:
no error, within the time bound, at least as many candidates as listed actors and at most 24, and the acceptable
cut-outs per actor. The candidate outlines per photo are written as images (host test: `build/segmentation/`;
integration test: screenshots `segmentation-<photo>`).

No real child's drawing, nor anything made from one, is committed (CLAUDE.md, "No real drawings in the repository"). Real drawings for
demos, spikes, evaluations and fine-tuning stay in the local, git-ignored `samples/` folder; the harnesses read them
with `KRITZEL_PHOTOS_DIR=<checkout>/samples/real-set` (see `photos/README.md`, "The real set, locally").
