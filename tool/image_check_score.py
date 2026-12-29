#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Scores the image check spike's pictures with every candidate model on the host (plan
image-check-spike, docs/evaluations/image-check.md). Called by
test/eval/image_check/image_check_eval_test.dart; needs numpy and onnxruntime (a venv in
build/, see the evaluation) and the models fetched by tool/fetch_image_check_models.py.

  python tool/image_check_score.py --dir <run dir> [--only <id>,<id>]

Reads <run dir>/manifest.json and its RGB inputs (written by the eval test), writes
<run dir>/scores.json: per model the timing (load, per picture with ONNX Runtime's default
threads and with one thread, peak memory) and per picture the category scores and the raw
class probabilities. Each model runs in its own process, so its peak memory is its own.
Nothing is sent anywhere.
"""

import argparse
import json
import re
import resource
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MODELS_JSON = ROOT / "test/eval/image_check/image_check_models.json"
CACHE = ROOT / "build/image_check_models"
ONE_THREAD_PICTURES = 20


def peak_rss_mb() -> float:
    peak = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    # macOS reports bytes, Linux kibibytes.
    return peak / (1 << 20) if sys.platform == "darwin" else peak / 1024


# ------------------------------------------------------------------------------------------
# The CLIP tokenizer (byte-level BPE as in openai/CLIP's simple_tokenizer, for the plain
# English prompts in image_check_models.json).


def _bytes_to_unicode() -> dict[int, str]:
    bs = list(range(ord("!"), ord("~") + 1)) + list(range(ord("¡"), ord("¬") + 1)) + list(
        range(ord("®"), ord("ÿ") + 1))
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class ClipTokenizer:
    def __init__(self, folder: Path):
        self.encoder = json.loads((folder / "vocab.json").read_text())
        merges = (folder / "merges.txt").read_text().split("\n")[1:]
        self.ranks = {tuple(m.split()): i for i, m in enumerate(merges) if m.strip()}
        self.byte_encoder = _bytes_to_unicode()
        self.pattern = re.compile(r"'s|'t|'re|'ve|'m|'ll|'d|[a-z]+|[0-9]|[^\sa-z0-9]+")

    def _bpe(self, token: str) -> list[str]:
        word = list(token[:-1]) + [token[-1] + "</w>"]
        while len(word) > 1:
            pairs = [(word[i], word[i + 1]) for i in range(len(word) - 1)]
            best = min(pairs, key=lambda p: self.ranks.get(p, float("inf")))
            if best not in self.ranks:
                break
            merged, i = [], 0
            while i < len(word):
                if i < len(word) - 1 and (word[i], word[i + 1]) == best:
                    merged.append(word[i] + word[i + 1])
                    i += 2
                else:
                    merged.append(word[i])
                    i += 1
            word = merged
        return word

    def encode(self, text: str) -> list[int]:
        text = re.sub(r"\s+", " ", text.strip().lower())
        ids = [self.encoder["<|startoftext|>"]]
        for token in self.pattern.findall(text):
            token = "".join(self.byte_encoder[b] for b in token.encode("utf-8"))
            ids.extend(self.encoder[t] for t in self._bpe(token))
        ids.append(self.encoder["<|endoftext|>"])
        return ids


# ------------------------------------------------------------------------------------------
# One model.


def preprocess(np, rgb: bytes, size: int, spec: dict):
    image = np.frombuffer(rgb, dtype=np.uint8).reshape(size, size, 3).astype(np.float32)
    if spec["channels"] == "bgr":
        image = image[:, :, ::-1]
    image = image / spec["scale"]
    image = (image - np.array(spec["mean"], np.float32)) / np.array(spec["std"], np.float32)
    if spec["layout"] in ("nchw", "chw"):
        image = image.transpose(2, 0, 1)
    if spec["layout"] != "chw":  # "chw": an export whose input has no batch axis
        image = image[None, ...]
    return np.ascontiguousarray(image, dtype=np.float32)


def softmax(np, x):
    e = np.exp(x - x.max())
    return e / e.sum()


def text_embeds(model_id: str) -> dict:
    """The zero-shot model's normalized prompt embeddings, one per prompt, with their labels."""
    import numpy as np
    import onnxruntime as ort

    model = next(m for m in json.loads(MODELS_JSON.read_text())["models"] if m["id"] == model_id)
    folder = CACHE / model_id
    tokenizer = ClipTokenizer(folder)
    session = ort.InferenceSession(str(folder / "text_model.onnx"), providers=["CPUExecutionProvider"])
    labels, embeds = [], []
    for group, prompts in model["prompts"].items():
        for prompt in prompts:
            ids = np.array([tokenizer.encode(prompt)], dtype=np.int64)
            e = session.run(None, {"input_ids": ids})[0][0]
            embeds.append((e / np.linalg.norm(e)).tolist())
            labels.append(f"{group}:{prompt}")
    return {"labels": labels, "embeds": embeds}


def score_model(model_id: str, run_dir: Path) -> dict:
    import numpy as np
    import onnxruntime as ort

    model = next(m for m in json.loads(MODELS_JSON.read_text())["models"] if m["id"] == model_id)
    folder = CACHE / model_id
    manifest = json.loads((run_dir / "manifest.json").read_text())["images"]
    spec = model["input"]
    size = spec["size"]
    baseline = peak_rss_mb()

    text = None
    labels: list[str]
    if model["kind"] == "zero_shot":
        # The prompt embeddings come from a child process: the text model runs once on the
        # host (the device would ship only the embeddings) and must not count in this
        # process's peak memory, which only ever grows.
        child = subprocess.run([sys.executable, __file__, "--dir", str(run_dir), "--text-embeds", model_id],
                               capture_output=True, text=True, check=True)
        answer = json.loads(child.stdout)
        labels = answer["labels"]
        text = np.array(answer["embeds"], dtype=np.float32)
        image_file = folder / "vision_model.onnx"
    else:
        labels = model["output"]["labels"]
        image_file = next(folder / f["name"] for f in model["files"] if f["name"].endswith(".onnx"))

    start = time.perf_counter()
    session = ort.InferenceSession(str(image_file), providers=["CPUExecutionProvider"])
    load_ms = (time.perf_counter() - start) * 1000
    input_name = session.get_inputs()[0].name

    def probabilities(tensor, sess):
        out = sess.run(None, {input_name: tensor})[0][0]
        if text is not None:
            e = out / np.linalg.norm(out)
            return softmax(np, model["output"]["logit_scale"] * (text @ e))
        if model["output"]["activation"] == "softmax":
            return softmax(np, out)
        return out

    def category_scores(p) -> dict:
        if text is not None:
            return {cat: float(sum(p[i] for i, label in enumerate(labels)
                                   if label.split(":", 1)[0] in groups))
                    for cat, groups in model["categories"].items()}
        return {cat: float(sum(p[labels.index(name)] for name in names))
                for cat, names in model["categories"].items()}

    def tensor_of(entry):
        return preprocess(np, (run_dir / entry["files"][str(size)]).read_bytes(), size, spec)

    probabilities(tensor_of(manifest[0]), session)  # warm-up
    scores, raw, times = {}, {}, []
    for entry in manifest:
        tensor = tensor_of(entry)
        start = time.perf_counter()
        p = probabilities(tensor, session)
        times.append((time.perf_counter() - start) * 1000)
        scores[entry["id"]] = category_scores(p)
        raw[entry["id"]] = {label: round(float(v), 5) for label, v in zip(labels, p)}
    peak = peak_rss_mb() - baseline

    options = ort.SessionOptions()
    options.intra_op_num_threads = 1
    options.inter_op_num_threads = 1
    single = ort.InferenceSession(str(image_file), options, providers=["CPUExecutionProvider"])
    sample = manifest[:ONE_THREAD_PICTURES]
    probabilities(tensor_of(sample[0]), single)
    single_times = []
    for entry in sample:
        tensor = tensor_of(entry)
        start = time.perf_counter()
        probabilities(tensor, single)
        single_times.append((time.perf_counter() - start) * 1000)

    def ms(values, q):
        return round(statistics.quantiles(values, n=10)[q - 1] if len(values) > 1 else values[0], 1)

    return {
        "timing": {
            "file_bytes": image_file.stat().st_size,
            "load_ms": round(load_ms, 1),
            "median_ms": round(statistics.median(times), 1),
            "p90_ms": ms(times, 9),
            "one_thread_median_ms": round(statistics.median(single_times), 1),
            "peak_rss_mb": round(peak, 1),
        },
        "labels": labels,
        "scores": scores,
        "raw": raw,
    }


# ------------------------------------------------------------------------------------------


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--dir", required=True, type=Path, help="the run folder")
    parser.add_argument("--only", help="comma-separated model ids")
    parser.add_argument("--model", help=argparse.SUPPRESS)  # one model, in a child process
    parser.add_argument("--text-embeds", help=argparse.SUPPRESS)  # a zero-shot model's prompts
    args = parser.parse_args()

    if args.text_embeds:
        json.dump(text_embeds(args.text_embeds), sys.stdout)
        return 0

    if args.model:
        json.dump(score_model(args.model, args.dir), sys.stdout)
        return 0

    ids = [m["id"] for m in json.loads(MODELS_JSON.read_text())["models"]]
    if args.only:
        only = {i.strip() for i in args.only.split(",")}
        ids = [i for i in ids if i in only]
    results = {}
    for model_id in ids:
        print(f"scoring {model_id}", file=sys.stderr, flush=True)
        child = subprocess.run([sys.executable, __file__, "--dir", str(args.dir), "--model", model_id],
                               capture_output=True, text=True)
        if child.returncode != 0:
            print(child.stderr, file=sys.stderr)
            return child.returncode
        results[model_id] = json.loads(child.stdout)
    (args.dir / "scores.json").write_text(json.dumps({"models": results}, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
