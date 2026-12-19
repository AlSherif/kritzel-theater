# SPDX-License-Identifier: AGPL-3.0-or-later
"""Quantize the cut-out model's ONNX files to int8 weights (plan cut-out-fix, Decision 5).

Development only, never run in CI and never shipped: ONNX Runtime's dynamic quantization (weights int8, activations
quantized at run time) of EfficientSAM's encoder and decoder, once for MatMul and Gemm only and once for every
operator type it supports. The result is measured with the app's pipeline (scripts/cut_out_sam.py --findings, then
the eval test) before it may replace the fp32 files. Needs `onnx` and `onnxruntime` in a throwaway venv:

    python -I scripts/quantize_cut_out_model.py <fp32-dir> <out-dir>

Reads <fp32-dir>/efficientsam_s_encoder.onnx and _decoder.onnx; writes
<out-dir>/int8-matmul/efficientsam_s_{encoder,decoder}_int8.onnx and <out-dir>/int8-all/... and prints each file's
size and SHA-256.
"""

import hashlib
import os
import sys

import onnx
import onnxruntime
from onnxruntime.quantization import QuantType, quantize_dynamic

PARTS = ("encoder", "decoder")
VARIANTS = {
    "int8-matmul": ["MatMul", "Gemm"],
    "int8-all": None,  # every operator type quantize_dynamic supports
}


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as fh:
        for block in iter(lambda: fh.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def main(source, out):
    print(f"onnx {onnx.__version__}, onnxruntime {onnxruntime.__version__}")
    for variant, ops in VARIANTS.items():
        folder = os.path.join(out, variant)
        os.makedirs(folder, exist_ok=True)
        for part in PARTS:
            src = os.path.join(source, f"efficientsam_s_{part}.onnx")
            dst = os.path.join(folder, f"efficientsam_s_{part}_int8.onnx")
            quantize_dynamic(
                src,
                dst,
                op_types_to_quantize=ops,
                weight_type=QuantType.QInt8,
            )
            print(f"{variant} {part}: {os.path.getsize(dst)} B, {sha256(dst)}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
