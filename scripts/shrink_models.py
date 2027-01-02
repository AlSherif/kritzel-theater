# SPDX-License-Identifier: AGPL-3.0-or-later
"""Store the app's model files at half precision, and compare them with their originals (plan app-size, T1).

Development only, never run in CI and never shipped. Every 32-bit weight of at least 1 KiB is stored with 16 bits and
turned back into 32 bits when the model is loaded (one `Cast` node per weight), so a model computes, and needs memory,
as before; only its file is about half as large. Needs `onnx`, `onnxruntime` and `numpy` in a throwaway venv
(`compare` of the picture check goes through test/eval/image_check, of the cut-outs through scripts/cut_out_sam.py):

    python -I scripts/shrink_models.py make <originals-dir> <out-dir>

Reads the originals of SOURCES (looked up by file name anywhere below <originals-dir>; a file whose SHA-256 isn't the
pinned one is refused) and writes <out-dir>/<pack>/<file> with the same name; prints each file's size and SHA-256. Two
runs with the same `onnx` version give the same bytes.

    python -I scripts/shrink_models.py compare-voice <original.onnx> <small.onnx> <lines.json>

Renders every line of <lines.json> (`[{"text": …, "sentences": [[id, …], …]}]`, phoneme ids written by
test/eval/shrink_models/shrink_models_eval_test.dart) with both files without the voice's random part and prints the
length difference in frames and the signal to difference in dB.

    python -I scripts/shrink_models.py render-pair <original.onnx> <small.onnx> <lines.json> <index> <seed> <out-dir>

Renders one line with both files as the app does (the voice config's own noise, normal speed), with the same random
part, into <out-dir>/original.wav and small.wav.

    python -I scripts/shrink_models.py serve <model.onnx> [<model.onnx> …]

Runs models for the Dart eval: one JSON request per line on stdin (`{"model": 0, "inputs": {name: {"type": "int64" |
"float32", "shape": […], "data": […]}}}`), the first output per line on stdout (`{"shape": […], "data": […]}`).
"""

import hashlib
import json
import sys
import wave
from pathlib import Path

# The pinned originals: pack folder, file name, SHA-256. Where they come from is in the history of the lock files
# (assets/*/*.lock.json before the release half-precision-models-v1) and in the release's notes.
SOURCES = [
    ("voices/de-thorsten-medium", "de_DE-thorsten-medium.onnx",
     "fd270eb3d1ebf91d763f8a0f949b1b1bebdfefaea18c3aaf8577dd34536e064f"),
    ("voices/de-thorsten-medium", "apptor-g2p-de.onnx",
     "d981694e7a03030b2169be46b2094775dde4ec5a3e9406c92a3fc8f1ed8bbec3"),
    ("voices/en-hifi-tts-92-medium", "en_US-hifi_tts_92-medium.onnx",
     "14d19c09e5b08c9416ef856fd669118f91813b0772714e3d989adbd70f05ff91"),
    ("cut_out/efficientsam-s", "efficientsam_s_encoder.onnx",
     "3eea4544db4647570ca5bea8ab6bbe057f2fc767ad089c14b8f67f482a2493ed"),
    ("cut_out/efficientsam-s", "efficientsam_s_decoder.onnx",
     "d40a537f617c8ced3b2034b6971bc16cc291c49d3d80f740a394cdb78f0e1d06"),
    ("image_check/marqo-nsfw-384", "model.onnx",
     "e9350e576608afe4b57a089ffeb0ebafa1389cdcea4882dd61df28c45f1c24d2"),
]
MIN_BYTES = 1024
FLOAT16_MAX = 65504.0
# Apache-2.0 section 4(b) and CC BY 4.0: a changed file says so, here in the file itself as well.
CHANGE_NOTE = ("modified", "Kritzel-Theater stored the 32-bit weights with 16 bits (scripts/shrink_models.py); "
                           "nothing else was changed")
FRAME = 256  # samples per frame of a Piper medium voice (its decoder's upsampling)


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as fh:
        for block in iter(lambda: fh.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def shrink(src, dst):
    """Writes [src] with its large fp32 initializers stored as fp16 behind a Cast; returns how many."""
    import numpy as np
    import onnx
    from onnx import TensorProto, helper, numpy_helper

    model = onnx.load(str(src))
    graph = model.graph
    casts = []
    for init in graph.initializer:
        if init.data_type != TensorProto.FLOAT:
            continue
        values = numpy_helper.to_array(init)
        if values.nbytes < MIN_BYTES:
            continue
        if not np.isfinite(values).all() or np.abs(values).max() > FLOAT16_MAX:
            print(f"  kept with 32 bits (out of range): {init.name}", file=sys.stderr)
            continue
        name = init.name
        init.CopyFrom(numpy_helper.from_array(values.astype(np.float16), name + "__f16"))
        casts.append(helper.make_node("Cast", [name + "__f16"], [name], name=name + "__f32",
                                      to=TensorProto.FLOAT))
    # Older exports list their initializers as inputs too; a cast weight is no input any more.
    produced = {cast.output[0] for cast in casts}
    inputs = [i for i in graph.input if i.name not in produced]
    del graph.input[:]
    graph.input.extend(inputs)
    nodes = list(graph.node)
    del graph.node[:]
    graph.node.extend(casts + nodes)
    note = model.metadata_props.add()
    note.key, note.value = CHANGE_NOTE
    onnx.checker.check_model(model)
    Path(dst).parent.mkdir(parents=True, exist_ok=True)
    Path(dst).write_bytes(model.SerializeToString(deterministic=True))
    return len(casts)


def make(originals, out):
    import onnx

    print(f"onnx {onnx.__version__}")
    for pack, name, pinned in SOURCES:
        found = [p for p in sorted(Path(originals).rglob(name)) if sha256(p) == pinned]
        if not found:
            raise SystemExit(f"{name}: no file below {originals} has the pinned SHA-256 {pinned}")
        dst = Path(out) / pack / name
        casts = shrink(found[0], dst)
        before, after = found[0].stat().st_size, dst.stat().st_size
        print(f"{pack}/{name}: {casts} weights, {before} -> {after} B ({100 * after / before:.1f} %), {sha256(dst)}")


def session(path):
    import onnxruntime as ort

    return ort.InferenceSession(str(path), providers=["CPUExecutionProvider"])


def synthesize(voice, ids, scales):
    import numpy as np

    return voice.run(None, {
        "input": np.array([ids], dtype=np.int64),
        "input_lengths": np.array([len(ids)], dtype=np.int64),
        "scales": np.array(scales, dtype=np.float32),
    })[0].ravel()


def compare_voice(original, small, lines_path):
    import numpy as np

    a, b = session(original), session(small)
    lines = json.loads(Path(lines_path).read_text())
    ratios, worst = [], 0
    for line in lines:
        signal = difference = 0.0
        frames, sounds, ok = 0, 0, True
        for ids in line["sentences"]:
            # No noise: both files are then deterministic.
            x, y = synthesize(a, ids, [0, 1, 0]), synthesize(b, ids, [0, 1, 0])
            delta = (len(y) - len(x)) / FRAME
            frames += delta
            sounds += len(ids)
            ok = ok and len(x) == len(y)
            if len(x) == len(y):
                signal += float((x ** 2).sum())
                difference += float(((x - y) ** 2).sum())
        ratio = 10 * np.log10(signal / difference) if ok and difference else None
        if ratio is not None:
            ratios.append(ratio)
        worst = max(worst, abs(frames))
        print(f"{'-' if ratio is None else f'{ratio:5.1f} dB'}  {frames:+.0f} frames of {sounds} sounds  {line['text']}")
    print(f"{Path(small).name}: {len(lines)} lines, {len(lines) - len(ratios)} with another length, largest difference "
          f"{worst:.0f} frames; signal to difference min {min(ratios):.1f}, median {np.median(ratios):.1f} dB")


def seeded_session(path, seed):
    """A session whose random nodes draw the same numbers whatever else the graph holds: without a seed of its own ONNX
    Runtime seeds such a node by its place in the graph, and a half-precision file has more nodes."""
    import onnx
    import onnxruntime as ort
    from onnx import helper

    model = onnx.load(str(path))
    random_nodes = [n for n in model.graph.node if n.op_type.startswith("Random")]
    if not random_nodes:
        raise SystemExit(f"{path}: no random nodes found")
    for i, node in enumerate(random_nodes):
        kept = [a for a in node.attribute if a.name != "seed"]
        del node.attribute[:]
        node.attribute.extend(kept + [helper.make_attribute("seed", float(seed * 100 + i))])
    return ort.InferenceSession(model.SerializeToString(), providers=["CPUExecutionProvider"])


def render_pair(original, small, lines_path, index, seed, out):
    import numpy as np

    line = json.loads(Path(lines_path).read_text())[int(index)]
    config = json.loads(Path(str(original) + ".json").read_text())
    inference = config["inference"]
    scales = [inference["noise_scale"], inference["length_scale"], inference["noise_w"]]
    Path(out).mkdir(parents=True, exist_ok=True)
    rendered = []
    for name, path in (("original", original), ("small", small)):
        voice = seeded_session(path, int(seed))
        samples = np.concatenate([synthesize(voice, ids, scales) for ids in line["sentences"]])
        rendered.append(samples)
        pcm = (np.clip(samples, -1, 1) * 32767).astype("<i2")
        with wave.open(str(Path(out) / f"{name}.wav"), "wb") as fh:
            fh.setnchannels(1)
            fh.setsampwidth(2)
            fh.setframerate(config["audio"]["sample_rate"])
            fh.writeframes(pcm.tobytes())
    x, y = rendered
    same = len(x) == len(y)
    ratio = 10 * np.log10(float((x ** 2).sum()) / float(((x - y) ** 2).sum())) if same else None
    print(json.dumps({"text": line["text"], "samples": [len(x), len(y)],
                      "signalToDifferenceDb": ratio if ratio is None else round(float(ratio), 1)}, ensure_ascii=False))


def serve(paths):
    import numpy as np

    sessions = [session(p) for p in paths]
    for request in sys.stdin:
        spec = json.loads(request)
        inputs = {name: np.array(v["data"], dtype=v["type"]).reshape(v["shape"]) for name, v in spec["inputs"].items()}
        out = sessions[spec["model"]].run(None, inputs)[0]
        print(json.dumps({"shape": list(out.shape), "data": out.ravel().tolist()}), flush=True)


if __name__ == "__main__":
    commands = {"make": (make, 2), "compare-voice": (compare_voice, 3), "render-pair": (render_pair, 6)}
    if len(sys.argv) > 2 and sys.argv[1] == "serve":
        serve(sys.argv[2:])
    elif len(sys.argv) > 1 and sys.argv[1] in commands and len(sys.argv) - 2 == commands[sys.argv[1]][1]:
        commands[sys.argv[1]][0](*sys.argv[2:])
    else:
        raise SystemExit(__doc__)
