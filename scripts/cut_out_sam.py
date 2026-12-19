# SPDX-License-Identifier: AGPL-3.0-or-later
"""Promptable segmentation on the six real photos (plan cut-out-quality-spike, Decision 6).

Runs EfficientSAM (Ti and S, the authors' ONNX exports) with ONNX Runtime on the host, prompted
by the AI scan's boxes (and the scan hints' points), and writes one mask per actor and variant as
PNG at the review's working size, where the Dart eval test
(test/features/drawings/review/cut_out_quality_eval_test.dart) scores it with the same
whole-figure check as every other path. Not run in CI. Needs numpy, opencv-python-headless and
onnxruntime in a throwaway venv, and the models in their own folders (see the evaluation):

    python -I scripts/cut_out_sam.py <repo> <models-dir>

Reads <repo>/build/eval/cut-out/prompts.json and work/<photo>.png (written by the eval test with
KRITZEL_EVAL_DETAILS=1); writes <repo>/build/eval/cut-out/sam/<variant>/<photo>/<actor>.png and
<repo>/build/eval/cut-out/sam-times.json.
"""

import json
import os
import sys
import time

import cv2
import numpy as np
import onnxruntime as ort

MODELS = {
    "effsam-ti": ("efficientsam_ti_encoder", "efficientsam_ti_decoder"),
    "effsam-s": ("efficientsam_s_encoder", "efficientsam_s_decoder"),
}


def session(models, name):
    return ort.InferenceSession(
        os.path.join(models, name, name + ".onnx"), providers=["CPUExecutionProvider"]
    )


def decode(decoder, embeddings, points, labels, h, w):
    """The best of the decoder's masks (by its predicted IoU) for one prompt."""
    logits, iou, _ = decoder.run(
        None,
        {
            "image_embeddings": embeddings,
            "batched_point_coords": np.array([[points]], dtype=np.float32),
            "batched_point_labels": np.array([[labels]], dtype=np.float32),
            "orig_im_size": np.array([h, w], dtype=np.int64),
        },
    )
    best = int(np.argmax(iou[0, 0]))
    return (logits[0, 0, best] >= 0).astype(np.uint8) * 255


def prompts_for(p, answer, w, h, variant):
    """Points and labels (1 inside, 0 outside, 2 and 3 a box's corners) of a variant."""
    px = lambda x, y: [x * w, y * h]
    if variant == "seed":
        return [px(*p["seed"])], [1]
    box = answer.get("box")
    if box is None:
        return None
    points, labels = [px(box[0], box[1]), px(box[2], box[3])], [2, 3]
    if "hints" in variant:
        for key in ("head", "lowest"):
            if answer.get(key) and None not in answer[key]:
                points.append(px(*answer[key]))
                labels.append(1)
    if "neg" in variant:
        for o in answer.get("others", []):
            cx, cy = (o[0] + o[2]) / 2, (o[1] + o[3]) / 2
            # Only the centres inside the box: the others can't confuse the decoder.
            if box[0] <= cx <= box[2] and box[1] <= cy <= box[3]:
                points.append(px(cx, cy))
                labels.append(0)
    return points, labels


def main(repo, models):
    out = os.path.join(repo, "build", "eval", "cut-out")
    with open(os.path.join(out, "prompts.json")) as f:
        prompts = json.load(f)
    photos = sorted({p["photo"] for p in prompts.values()})
    times = {}
    for model, (enc_name, dec_name) in MODELS.items():
        if not os.path.isdir(os.path.join(models, enc_name)):
            continue
        encoder, decoder = session(models, enc_name), session(models, dec_name)
        enc_ms, dec_ms = [], []
        for photo in photos:
            image = cv2.imread(os.path.join(out, "work", photo + ".png"))
            h, w = image.shape[:2]
            rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
            batch = rgb.transpose(2, 0, 1)[None].astype(np.float32) / 255.0
            t = time.perf_counter()
            (embeddings,) = encoder.run(None, {"batched_images": batch})
            enc_ms.append((time.perf_counter() - t) * 1000)
            for key, p in prompts.items():
                if p["photo"] != photo:
                    continue
                actor = key.split("/")[1]
                for answer_name, answer in p["answers"].items():
                    variants = (
                        ["box", "box-neg"]
                        if answer_name == "default"
                        else ["box", "box-hints", "box-hints-neg"]
                    )
                    if answer_name == "default":
                        variants.append("seed")
                    for variant in variants:
                        prompt = prompts_for(p, answer, w, h, variant)
                        name = f"{model}-{variant}"
                        if answer_name != "default":
                            name = f"{answer_name}-{name}"
                        path = os.path.join(out, "sam", name, photo, actor + ".png")
                        os.makedirs(os.path.dirname(path), exist_ok=True)
                        if prompt is None:
                            mask = np.zeros((h, w), np.uint8)
                        else:
                            t = time.perf_counter()
                            mask = decode(decoder, embeddings, *prompt, h, w)
                            dec_ms.append((time.perf_counter() - t) * 1000)
                        cv2.imwrite(path, mask)
        times[model] = {
            "encoderMsPerPhoto": round(float(np.median(enc_ms)), 1),
            "encoderMsMax": round(float(np.max(enc_ms)), 1),
            "decoderMsPerFigure": round(float(np.median(dec_ms)), 1),
            "decoderMsMax": round(float(np.max(dec_ms)), 1),
            "decodes": len(dec_ms),
        }
        print(model, times[model])
    with open(os.path.join(out, "sam-times.json"), "w") as f:
        json.dump(times, f, indent=2)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
