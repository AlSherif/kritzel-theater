#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""On-device inpainting models spike (plan inpainting-models-spike): learned inpainters (ONNX
files) on the holes of the background clean-up spike, on the host with ONNX Runtime (CPU).

Local only, never run in CI. Needs numpy, opencv-contrib-python-headless and onnxruntime in a
throwaway venv outside the repository; the model files are third-party downloads, each in its
own folder, read by ONNX Runtime only (nothing unpickled). Run it with `python -I`:

    python -I scripts/inpainting_models.py build/eval/background \
        --model mi-gan-512=<folder>/migan_pipeline_v2.onnx --model lama=<folder>/lama_fp32.onnx \
        [--runs build/eval/inpainting] [--bench build/eval/inpainting-bench]

Every case folder that `test/eval/background_clean_up_eval_test.dart` wrote (`drawing.png`,
`hole.png` dilated as the app's remover sees it) gets `learned-<model>.png`: the model's fill
pasted only into the holes with the background clean-up's 4 px blend. Then
`python -I scripts/background_clean_up.py build/eval/background --skip-methods` draws the
sheets and metrics with the learned columns.

How a model is applied (the plan's Decision 5): the holes are grouped (holes closer than
`PAD` px are one group); per group a square crop of the holes' box grown by `PAD` px on each
side, at least the model's input size (as MI-GAN's own pipeline crops), padded by reflection
where it leaves the sheet, scaled to the model's input (512 px), filled, scaled back, and only
its own group's hole pixels kept; the groups run one after another on the updated sheet. A hole covering
most of the sheet (the owl) so runs on the whole sheet at the input size.

`<runs>/runs.json` gets the host times (model load, per case and per crop inference) and each
model's peak memory (every model runs in its own process). `--bench` also writes the device
bench's inputs (`tool/inpainting_bench_main.dart`): per model and crop the model's input image
and mask and the host's raw output for the agreement check (`<model>/<case>-<n>-image.png`,
`-mask.png`, `-host.png`, 512 × 512), plus `bench.json`.

`--table <metrics.json>` prints the report's tables from the metrics and the runs.
`--halve <in.onnx> <out.onnx>` stores a model's float weights as fp16 (needs `onnx`): each
weight is cast back to fp32 when the session loads, so the file is half as big and the model
computes as before, up to the weights' rounding.
"""

import argparse
import json
import pathlib
import resource
import subprocess
import sys
import time

import cv2
import numpy as np

sys.dont_write_bytecode = True  # no scripts/__pycache__ from the import below
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from background_clean_up import blend_paste  # noqa: E402  (the clean-up spike's paste)

PAD = 128  # px of context around a hole group (MI-GAN's pipeline uses 128)
SIZE = 512  # the smallest crop, and the input size of a model whose input size is not fixed


def kind_of(path):
    """How a model file is called: `migan` (MI-GAN's ONNX pipeline: uint8 RGB image and mask,
    255 = known, uint8 RGB out) or `lama` (LaMa exports: float RGB 0..1 and mask 1 = hole;
    output 0..255 or 0..1, told apart by the output's name)."""
    return 'migan' if 'migan' in pathlib.Path(path).name else 'lama'


class Model:
    def __init__(self, path, threads=0):
        import onnxruntime as ort
        options = ort.SessionOptions()
        options.log_severity_level = 3
        if threads:
            options.intra_op_num_threads = threads
        start = time.perf_counter()
        self.session = ort.InferenceSession(str(path), options, providers=['CPUExecutionProvider'])
        self.load_ms = int(1000 * (time.perf_counter() - start))
        self.kind = kind_of(path)
        self.output = self.session.get_outputs()[0].name
        # A fixed input size (MI-GAN 256: 256) or SIZE for a model that takes any size.
        side = self.session.get_inputs()[0].shape[-1]
        self.size = side if isinstance(side, int) else SIZE
        # Qualcomm's LaMa-Dilated answers 0..1 ("painted_image"); the big-lama exports 0..255.
        self.unit_output = self.output == 'painted_image'

    def run(self, rgb, hole):
        """[rgb] (size × size × 3 uint8) and [hole] (size × size, 0/255): the model's raw RGB
        output (uint8) and the inference time in ms."""
        if self.kind == 'migan':
            feed = {'image': rgb.transpose(2, 0, 1)[None].copy(),
                    'mask': np.where(hole > 0, 0, 255).astype(np.uint8)[None, None]}
        else:
            m = (hole > 0).astype(np.float32)
            img = rgb.astype(np.float32).transpose(2, 0, 1) / 255 * (1 - m)
            feed = {'image': img[None], 'mask': m[None, None]}
        start = time.perf_counter()
        out = self.session.run([self.output], feed)[0][0]
        ms = (time.perf_counter() - start) * 1000
        out = out.transpose(1, 2, 0).astype(np.float32)
        if self.kind == 'lama' and self.unit_output:
            out = out * 255
        return np.clip(np.round(out), 0, 255).astype(np.uint8), ms


def groups(holes):
    """The hole groups (holes closer than PAD px to each other): per group its box
    (x0, y0, x1, y1) and its holes (0/255), top to bottom."""
    joined = cv2.dilate(holes, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (PAD + 1, PAD + 1)))
    n, labels = cv2.connectedComponents(joined)
    found = []
    for label in range(1, n):
        own = (labels == label) & (holes > 0)
        ys, xs = np.nonzero(own)
        if len(xs):
            box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
            found.append((box, np.where(own, 255, 0).astype(np.uint8)))
    return sorted(found, key=lambda g: (g[0][1], g[0][0]))


def square(box, w, h):
    """The square crop (x0, y0, side) for a hole box: grown by PAD, at least SIZE, centred
    on the box and moved into the sheet where it fits (it may stick out where it doesn't)."""
    x0, y0, x1, y1 = box
    side = max(SIZE, max(x1 - x0, y1 - y0) + 2 * PAD)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    sx, sy = cx - side // 2, cy - side // 2
    sx = min(max(sx, 0), max(0, w - side)) if side <= w else (w - side) // 2
    sy = min(max(sy, 0), max(0, h - side)) if side <= h else (h - side) // 2
    return sx, sy, side


def take(img, sx, sy, side):
    """The square [sx, sy, side] of [img], reflected where it leaves the image."""
    h, w = img.shape[:2]
    left, top = max(0, -sx), max(0, -sy)
    right, bottom = max(0, sx + side - w), max(0, sy + side - h)
    part = img[max(0, sy):min(h, sy + side), max(0, sx):min(w, sx + side)]
    if left or top or right or bottom:
        part = cv2.copyMakeBorder(part, top, bottom, left, right, cv2.BORDER_REFLECT_101)
    return part


def fill(model, drawing, holes, bench=None, case=''):
    """[drawing] with its [holes] filled by [model], pasted with the 4 px blend; the
    inference times per crop."""
    h, w = holes.shape
    work = drawing.copy()
    left = holes.copy()  # holes not filled yet
    times = []
    for n, (box, own) in enumerate(groups(holes)):
        sx, sy, side = square(box, w, h)
        crop = take(work, sx, sy, side)
        # The model sees every hole not filled yet as unknown (another group's holes are no
        # context), but only this group's holes are taken from its answer: another group's
        # holes get their own crop with their own context.
        mask = take(left, sx, sy, side)
        size = model.size
        scale = size / side
        rgb = cv2.cvtColor(cv2.resize(crop, (size, size), interpolation=cv2.INTER_AREA)
                           if scale < 1 else crop, cv2.COLOR_BGR2RGB)
        small = cv2.resize(mask, (size, size), interpolation=cv2.INTER_AREA) if scale < 1 else mask
        small = np.where(small > 0, 255, 0).astype(np.uint8)
        if not small.any():
            continue  # nothing of this group left (no crop here has this, kept for safety)
        out, ms = model.run(rgb, small)
        times.append(round(ms))
        if bench is not None:
            bench(f'{case}-{n}', rgb, small, out)
        back = cv2.cvtColor(out, cv2.COLOR_RGB2BGR)
        if scale < 1:
            back = cv2.resize(back, (side, side), interpolation=cv2.INTER_CUBIC)
        # Back into the sheet: only this group's holes (all inside the crop).
        x0, y0 = max(0, sx), max(0, sy)
        x1, y1 = min(w, sx + side), min(h, sy + side)
        part = back[y0 - sy:y1 - sy, x0 - sx:x1 - sx]
        sel = own[y0:y1, x0:x1] > 0
        work[y0:y1, x0:x1][sel] = part[sel]
        left[y0:y1, x0:x1][sel] = 0
    return blend_paste(drawing, work, holes), times


def peak_mb():
    peak = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    return round(peak / (1 << 20) if sys.platform == 'darwin' else peak / 1024)


def run_one(root, name, path, runs, bench_dir, threads):
    before = peak_mb()  # the interpreter with numpy, OpenCV and ONNX Runtime loaded
    model = Model(path, threads)
    # One warm-up run (the first run of a session allocates).
    s = model.size
    model.run(np.full((s, s, 3), 230, np.uint8), np.pad(np.full((s // 8, s // 8), 255, np.uint8), s * 7 // 16))
    record = {'model': name, 'file': pathlib.Path(path).name, 'kind': model.kind,
              'bytes': model_bytes(path), 'loadMs': model.load_ms,
              'peakBeforeLoadMb': before, 'peakAfterWarmUpMb': peak_mb(), 'cases': {}}
    if bench_dir:
        (bench_dir / name).mkdir(parents=True, exist_ok=True)

    def bench(key, rgb, mask, out):
        # Per model: a later crop of a case starts from this model's fill of the earlier ones.
        folder = bench_dir / name
        cv2.imwrite(str(folder / f'{key}-image.png'), cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR))
        cv2.imwrite(str(folder / f'{key}-mask.png'), mask)
        cv2.imwrite(str(folder / f'{key}-host.png'), cv2.cvtColor(out, cv2.COLOR_RGB2BGR))

    for folder in sorted(p for p in root.iterdir() if (p / 'case.json').exists()):
        drawing = cv2.imread(str(folder / 'drawing.png'), cv2.IMREAD_COLOR)
        holes = np.where(cv2.imread(str(folder / 'hole.png'), cv2.IMREAD_GRAYSCALE) > 0, 255, 0).astype(np.uint8)
        start = time.perf_counter()
        out, times = fill(model, drawing, holes, bench if bench_dir else None, folder.name)
        total = int(1000 * (time.perf_counter() - start))
        cv2.imwrite(str(folder / f'learned-{name}.png'), out)
        record['cases'][folder.name] = {'crops': len(times), 'inferenceMs': times, 'totalMs': total}
        print(name, folder.name, times, total, file=sys.stderr)
    record['peakRssMb'] = peak_mb()
    record['threads'] = threads or 'default'
    (runs / f'{name}.json').write_text(json.dumps(record, indent=2))


def halve(src, dst):
    """[src]'s fp32 initializers above 1 KiB stored as fp16, each behind a Cast to fp32."""
    import onnx
    from onnx import helper, numpy_helper
    model = onnx.load(src)
    graph = model.graph
    kept, casts = [], []
    for init in graph.initializer:
        if init.data_type != onnx.TensorProto.FLOAT or len(init.raw_data) <= 1024:
            kept.append(init)
            continue
        half = numpy_helper.from_array(numpy_helper.to_array(init).astype(np.float16), init.name + '_fp16')
        kept.append(half)
        casts.append(helper.make_node('Cast', [half.name], [init.name], to=onnx.TensorProto.FLOAT))
    del graph.initializer[:]
    graph.initializer.extend(kept)
    nodes = casts + list(graph.node)
    del graph.node[:]
    graph.node.extend(nodes)
    onnx.save(model, dst)
    print(f'{len(casts)} weights halved: {pathlib.Path(dst).stat().st_size / 1e6:.1f} MB', file=sys.stderr)


def model_bytes(path):
    """The model file's size, with its external weights (`<name>.data`) where it has them."""
    path = pathlib.Path(path)
    data = path.with_suffix('.data')
    return path.stat().st_size + (data.stat().st_size if data.exists() else 0)


def table(metrics_path, runs):
    """The report's tables (markdown) from background_clean_up.py's metrics and the runs."""
    summary = json.loads(pathlib.Path(metrics_path).read_text())
    records = {p.stem: json.loads(p.read_text()) for p in sorted(runs.glob('*.json'), key=lambda p: p.stat().st_mtime)}
    learned = [f'learned {n}' for n in records]
    refs = ['app 35 %', 'AI openai-gpt-image-2.6-flare-v2 raw', 'AI openai-gpt-image-2.6-flare raw',
            'AI google-gemini-nano-banana-3-run2 raw', 'AI google-gemini-nano-banana-3-v2 raw']
    cols = ['app 35 %'] + learned + refs[1:]
    print('| Case | value | ' + ' | '.join(cols) + ' |')
    print('| --- | --- |' + ' --- |' * len(cols))
    for case, s in summary.items():
        m = s['metrics']
        keys = ['errorToTruth'] if s['group'] == 'synthetic' else (
            ['warmInHole', 'inkInHole', 'rimStep'] if s['group'] == 'light' else ['inkInHole', 'rimStep'])
        for k in keys:
            cells = [str(m[c].get(k, '–')) if c in m else '–' for c in cols]
            print(f'| {case} | {k} | ' + ' | '.join(cells) + ' |')
    print()
    print('| Model | file | MB | load ms | median ms per crop | max ms per case | peak MB: before load, '
          'after warm-up, end |')
    print('| --- | --- | --- | --- | --- | --- | --- |')
    for n, r in records.items():
        crops = sorted(t for c in r['cases'].values() for t in c['inferenceMs'])
        print(f"| {n} | {r['file']} | {r['bytes'] / 1e6:.1f} | {r['loadMs']} | {crops[len(crops) // 2]} | "
              f"{max(c['totalMs'] for c in r['cases'].values())} | {r['peakBeforeLoadMb']}, "
              f"{r['peakAfterWarmUpMb']}, {r['peakRssMb']} |")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('root')
    parser.add_argument('--model', action='append', default=[], help='name=path of an ONNX file')
    parser.add_argument('--runs', default='build/eval/inpainting')
    parser.add_argument('--bench', help='also write the device bench inputs here')
    parser.add_argument('--threads', type=int, default=0)
    parser.add_argument('--one', help=argparse.SUPPRESS)  # run one model in this process
    parser.add_argument('--table', help="print the report's tables from this metrics.json")
    parser.add_argument('--halve', nargs=2, metavar=('SRC', 'DST'), help='store the weights as fp16')
    args = parser.parse_args()
    if args.halve:
        halve(*args.halve)
        return
    root, runs = pathlib.Path(args.root), pathlib.Path(args.runs)
    runs.mkdir(parents=True, exist_ok=True)
    if args.table:
        table(args.table, runs)
        return
    bench_dir = pathlib.Path(args.bench) if args.bench else None
    if bench_dir:
        bench_dir.mkdir(parents=True, exist_ok=True)
    if args.one:
        name, path = args.one.split('=', 1)
        run_one(root, name, path, runs, bench_dir, args.threads)
        return
    for spec in args.model:
        # Each model in its own process, so its peak memory is its own.
        cmd = [sys.executable, '-I', __file__, str(root), '--one', spec, '--runs', str(runs),
               '--threads', str(args.threads)] + (['--bench', str(bench_dir)] if bench_dir else [])
        subprocess.run(cmd, check=True)
    if bench_dir:
        known = bench_dir / 'bench.json'  # a later run adds its models to the earlier ones
        models = json.loads(known.read_text())['models'] if known.exists() else {}
        for spec in args.model:
            name, path = spec.split('=', 1)
            keys = sorted(p.name[:-len('-image.png')] for p in (bench_dir / name).glob('*-image.png'))
            image = cv2.imread(str(bench_dir / name / f'{keys[0]}-image.png')) if keys else None
            models[name] = {'file': pathlib.Path(path).name, 'kind': kind_of(path), 'crops': keys,
                            'size': SIZE if image is None else image.shape[0]}
        (bench_dir / 'bench.json').write_text(json.dumps({'size': SIZE, 'models': models}, indent=2))


if __name__ == '__main__':
    main()
