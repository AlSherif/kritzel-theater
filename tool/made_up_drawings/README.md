# Made-up drawings generator

Builds the 17 made-up "phone photos of children's drawings" in `test/fixtures/drawings/photos/` (plan
`replace-real-drawings`): every stroke, the paper, the table, the light and the camera are computed from fixed seeds
with numpy and OpenCV. No image is loaded, traced or embedded, and no AI service is used. The scripts are AGPL like the
repository; the images they make are CC0 (`test/fixtures/drawings/photos/LICENSE-images.md`).

The committed images are authoritative. The generator is a developer tool, not shipped with the app (so outside
`scripts/check_licenses.sh`, like the venv of `scripts/cut_out_sam.py`).

## Rebuild
From the repository root, in a throwaway venv under `build/`:

```bash
python3 -m venv build/made_up_drawings_venv
build/made_up_drawings_venv/bin/pip install -r tool/made_up_drawings/requirements.txt
build/made_up_drawings_venv/bin/python -I tool/made_up_drawings/build.py      # all scenes, or name parts as arguments
build/made_up_drawings_venv/bin/python -I tool/made_up_drawings/finalize.py   # combined files, README, contact sheet
```

Both write into `build/made_up_drawings/` by default; `--out <folder>` writes elsewhere (e.g. the fixture folder, but
check the diff: `mouths.json` there is filtered and `README.md` there is the repository's own). With the pinned
versions a rebuild on 2026-12-23 (macOS, Python 3.13) gave byte-identical photos, masks, truth files and contact sheet.
Per scene `build.py` also writes `overlay.jpg` (masks, boxes, seeds, region points, light boxes) and `zones.jpg`
(stage zones) for checking by eye; they are not committed.

## Files
- `scenes.py`: the 17 scenes (figures, scenery, medium, paper, camera); `kit.py`: the figure parts; `engine.py`: the
  sheet, the media and their strokes; `semantics.py`: the size classes, ways of moving and zones; `photo.py`: the
  photograph (paper relief, curl, table, light, perspective) and the export of the photo, masks and `truth.json`;
  `build.py`: runs the scenes; `finalize.py`: the combined `expected.json`, `lights.json`, `mouths.json`, `zones.json`,
  `README.md`, `sources.json`, `LICENSE-images.md` and the contact sheet.
