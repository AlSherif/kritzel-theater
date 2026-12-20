#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""On-device inpainting models spike (plan inpainting-models-spike): exports the PyTorch-only
candidates to ONNX, for `scripts/inpainting_models.py`.

Local only, never run in CI. Needs `torch`, `onnx` and `onnxruntime` in the spike's throwaway venv
outside the repository (the owner allowed `torch` there on 2026-12-20, never in the app). The
checkpoints are third-party downloads, each in its own folder, loaded with
`torch.load(weights_only=True)` only (a checkpoint that refuses it is not loaded). The model code
is not in this repository: fetch it at the pinned commits into a folder of its own and pass it as
`--vendor` (the files are imported from there):

- `lama_ffc.py`: advimman/lama@786f5936 `saicinpainting/training/modules/ffc.py` (Apache-2.0),
  its imports of other `saicinpainting` modules replaced by `BaseDiscriminator = object` and a
  `get_activation` that returns `nn.Sigmoid()` or `nn.Tanh()`;
- `migan_inference.py`: Picsart-AI-Research/MI-GAN@2b793c5e `lib/model_zoo/migan_inference.py` (MIT);
- `aotgan.py`: researchmm/AOT-GAN-for-Inpainting@2cd1afd8 `src/model/aotgan.py` (Apache-2.0),
  `from .common import BaseNetwork` replaced by an `nn.Module` with an empty `init_weights`.

Run it with `python -I`:

    python -I scripts/inpainting_export.py --vendor <folder> lama <lama_large_512px.ckpt> <out.onnx>
    python -I scripts/inpainting_export.py --vendor <folder> aotgan <pytorch_model.bin> <out.onnx>
    python -I scripts/inpainting_export.py --vendor <folder> migan <migan_256_places2.pt> <out.onnx> --size 256

Each export has the interface `scripts/inpainting_models.py` already uses: LaMa and AOT-GAN take
`image` (float RGB 0..1, 1 × 3 × 512 × 512) and `mask` (1 = hole) and return `output` (0..255,
the known pixels kept), like Carve/LaMa-ONNX; MI-GAN takes uint8 `image` and `mask` (255 = known)
and returns uint8, like the authors' ONNX pipeline but at the model's own size (no crop inside).
It prints the largest difference between PyTorch and ONNX Runtime on a random input.
"""
import argparse
import math
import sys
import types

import torch
import torch.nn as nn


class LamaWrap(nn.Module):
    """Carve/LaMa-ONNX's interface for the LaMa generator (FFCResNetGenerator)."""

    def __init__(self, gen):
        super().__init__()
        self.gen = gen

    def forward(self, image, mask):
        out = self.gen(torch.cat([image * (1 - mask), mask], dim=1))
        return (mask * out + (1 - mask) * image) * 255


class AotWrap(nn.Module):
    """The same interface for AOT-GAN, prepared as its `test.py` does (image in [-1, 1], the hole
    set to 1, mask 1 = hole)."""

    def __init__(self, gen):
        super().__init__()
        self.gen = gen

    def forward(self, image, mask):
        img = image * 2 - 1
        pred = self.gen(img * (1 - mask) + mask, mask)
        out = (1 - mask) * img + mask * pred
        return (out.clamp(-1, 1) + 1) / 2 * 255


class MiganWrap(nn.Module):
    """MI-GAN's pipeline interface at the model's size: generator input `cat([mask - 0.5,
    image * mask])` with the image in [-1, 1], the known pixels kept."""

    def __init__(self, gen):
        super().__init__()
        self.gen = gen

    def forward(self, image, mask):
        img = image.to(torch.float32) * 2 / 255 - 1
        m = mask.to(torch.float32) / 255
        out = self.gen(torch.cat([m - 0.5, img * m], dim=1))
        out = ((out * 0.5 + 0.5) * 255).clamp(0, 255)
        res = image.to(torch.float32) * m + out * (1 - m)
        return res.round().clamp(0, 255).to(torch.uint8)


def dft(n, rows):
    """cos and sin of the DFT matrix [rows × n], computed in NumPy so the export stores them as
    constants: traced, they became Range and double Cos/Sin nodes, which the mobile ONNX Runtime
    (iOS) has no kernel for."""
    import numpy as np
    n, rows = int(n), int(rows)
    a = 2 * math.pi * np.arange(rows, dtype=np.float64)[:, None] * np.arange(n, dtype=np.float64)[None, :] / n
    return torch.from_numpy(np.cos(a).astype(np.float32)), torch.from_numpy(np.sin(a).astype(np.float32))


def fourier_unit_as_matmul(self, x):
    """LaMa's FourierUnit.forward (adapted from advimman/lama, Apache-2.0) for its configuration
    here (no spatial scaling, no spectral position encoding, no SE, 2-D, `ortho`) with rfftn and
    irfftn written as matrix products: the ONNX exporter has no FFT operator."""
    b, c, h, w = x.shape
    wr = w // 2 + 1
    cw, sw = dft(w, wr)
    ch, sh = dft(h, h)
    scale = 1.0 / math.sqrt(h * w)
    yr, yi = x @ cw.t(), -(x @ sw.t())                                   # along W
    xr, xi = (ch @ yr + sh @ yi) * scale, (ch @ yi - sh @ yr) * scale    # along H
    ff = torch.stack((xr, xi), dim=2).reshape(b, c * 2, h, wr)
    ff = self.relu(self.bn(self.conv_layer(ff)))
    ff = ff.view(b, -1, 2, h, wr)
    fr, fi = ff[:, :, 0], ff[:, :, 1]
    zr, zi = ch @ fr - sh @ fi, ch @ fi + sh @ fr                        # inverse along H
    coef = torch.full((wr,), 2.0)
    coef[0] = 1.0
    if w % 2 == 0:
        coef[-1] = 1.0
    return ((zr * coef) @ cw - (zi * coef) @ sw) * scale                 # complex to real along W


def lama(ckpt, dst):
    import lama_ffc
    gen = lama_ffc.FFCResNetGenerator(
        4, 3, ngf=64, n_downsampling=3, n_blocks=18, max_features=1024,
        init_conv_kwargs=dict(ratio_gin=0, ratio_gout=0, enable_lfu=False),
        downsample_conv_kwargs=dict(ratio_gin=0, ratio_gout=0, enable_lfu=False),
        resnet_conv_kwargs=dict(ratio_gin=0.75, ratio_gout=0.75, enable_lfu=False),
        add_out_act='sigmoid')  # big-lama's configuration
    print(gen.load_state_dict(torch.load(ckpt, map_location='cpu', weights_only=True)['gen_state_dict']))
    model = LamaWrap(gen).eval()
    x = (torch.rand(1, 3, 512, 512), (torch.rand(1, 1, 512, 512) > 0.9).float())
    with torch.no_grad():
        ref = model(*x)
        lama_ffc.FourierUnit.forward = fourier_unit_as_matmul
        print('FFT against matrix products, largest difference (0..255):', float((ref - model(*x)).abs().max()))
    export(model, x, dst)


def aotgan(ckpt, dst):
    import aotgan
    gen = aotgan.InpaintGenerator(types.SimpleNamespace(block_num=8, rates=[1, 2, 4, 8]))
    print(gen.load_state_dict(torch.load(ckpt, map_location='cpu', weights_only=True)))
    export(AotWrap(gen).eval(), (torch.rand(1, 3, 512, 512), (torch.rand(1, 1, 512, 512) > 0.9).float()), dst)


def migan(ckpt, dst, size):
    import migan_inference
    gen = migan_inference.Generator(resolution=size)
    print(gen.load_state_dict(torch.load(ckpt, map_location='cpu', weights_only=True)))
    x = (torch.randint(0, 256, (1, 3, size, size), dtype=torch.uint8),
         torch.where(torch.rand(1, 1, size, size) > 0.1, 255, 0).to(torch.uint8))
    export(MiganWrap(gen).eval(), x, dst)


def export(model, x, dst):
    import numpy as np
    import onnxruntime as ort
    with torch.no_grad():
        ref = model(*x).float().numpy()
        torch.onnx.export(model, x, dst, input_names=['image', 'mask'], output_names=['output'],
                          opset_version=17, dynamo=False)
    session = ort.InferenceSession(dst, providers=['CPUExecutionProvider'])
    got = session.run(None, {'image': x[0].numpy(), 'mask': x[1].numpy()})[0].astype(np.float32)
    print(dst, 'PyTorch against ONNX Runtime, largest difference:', float(np.abs(got - ref).max()))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--vendor', required=True, help='the folder with the fetched model code')
    parser.add_argument('kind', choices=['lama', 'aotgan', 'migan'])
    parser.add_argument('checkpoint')
    parser.add_argument('out')
    parser.add_argument('--size', type=int, default=256, help="MI-GAN's resolution")
    args = parser.parse_args()
    sys.path.insert(0, args.vendor)
    if args.kind == 'lama':
        lama(args.checkpoint, args.out)
    elif args.kind == 'aotgan':
        aotgan(args.checkpoint, args.out)
    else:
        migan(args.checkpoint, args.out, args.size)


if __name__ == '__main__':
    main()
