#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Makes the look's interface sounds (plan motion-and-sound, Decision 5; design system section 7).

Seven short sounds, each made from filtered noise and short envelopes with the Python standard
library alone: no recording, no sound pack, nothing downloaded. The same script gives the same
samples on every run (fixed seeds).

    python3 tool/themes/sounds/make_sounds.py            # writes assets/themes/sounds/
    python3 tool/themes/sounds/make_sounds.py --check    # compares the files with made.json
    python3 tool/themes/sounds/make_sounds.py --wav DIR  # also keeps the WAV masters in DIR

Each sound is written as a 16-bit mono WAV master (22 050 Hz) and encoded as AAC in an `.m4a` with
macOS's `afconvert` (the platform tool; the encoded files are committed, so nobody else needs it).
The encoded file is decoded again and measured: its length and its peak level go into
`assets/themes/sounds/made.json` beside its SHA-256, and `test/features/themes/sound_files_test.dart`
checks them against the limits: at most 1.5 s, 40 KB and -12 dBFS.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import random
import shutil
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

RATE = 22050
ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets" / "themes" / "sounds"

# The limits the files keep (plan motion-and-sound, Acceptance).
MAX_SECONDS = 1.5
MAX_BYTES = 40 * 1024
MAX_PEAK_DB = -12.0
# The masters peak a little lower: the encoder overshoots by up to about two decibels.
MASTER_PEAK_DB = -16.0
BITRATE = 40000


def noise(n: int, seed: int) -> list[float]:
    rng = random.Random(seed)
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def low_pass(x: list[float], hz) -> list[float]:
    """A one-pole low pass; `hz` is a number or a function of the position 0..1."""
    out, y, n = [], 0.0, len(x)
    for i, v in enumerate(x):
        f = hz(i / n) if callable(hz) else hz
        a = 1.0 - math.exp(-2.0 * math.pi * f / RATE)
        y += a * (v - y)
        out.append(y)
    return out


def high_pass(x: list[float], hz) -> list[float]:
    low = low_pass(x, hz)
    return [v - l for v, l in zip(x, low)]


def band(x: list[float], lo, hi) -> list[float]:
    return low_pass(high_pass(x, lo), hi)


def envelope(n: int, attack: float, decay: float, hold: float = 0.0) -> list[float]:
    """Rises over `attack` seconds, holds, then falls off with the time constant `decay`."""
    a, h = max(1, int(attack * RATE)), int(hold * RATE)
    out = []
    for i in range(n):
        if i < a:
            out.append(0.5 - 0.5 * math.cos(math.pi * i / a))
        elif i < a + h:
            out.append(1.0)
        else:
            out.append(math.exp(-(i - a - h) / (decay * RATE)))
    return out


def bell(n: int, peak: float = 0.5, power: float = 1.0) -> list[float]:
    """A soft hill that peaks at the share `peak` of the sound."""
    out = []
    for i in range(n):
        t = i / n
        u = t / peak if t < peak else (1.0 - t) / (1.0 - peak)
        out.append(math.sin(0.5 * math.pi * max(0.0, u)) ** (2 * power))
    return out


def mul(*xs: list[float]) -> list[float]:
    return [math.prod(v) for v in zip(*xs)]


def add(*xs: list[float]) -> list[float]:
    n = max(len(x) for x in xs)
    return [sum(x[i] for x in xs if i < len(x)) for i in range(n)]


def gain(x: list[float], g: float) -> list[float]:
    return [v * g for v in x]


def fade_out(x: list[float], seconds: float = 0.012) -> list[float]:
    k = min(len(x), int(seconds * RATE))
    out = list(x)
    for i in range(k):
        out[len(x) - 1 - i] *= i / k
    return out


def sweep(n: int, f0: float, f1: float, vibrato: float = 0.0, vib_hz: float = 0.0) -> list[float]:
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 + (f1 - f0) * t
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2.0 * math.pi * vib_hz * i / RATE)
        phase += 2.0 * math.pi * f / RATE
        out.append(math.sin(phase))
    return out


def samples(seconds: float) -> int:
    return int(seconds * RATE)


def pencil() -> list[float]:
    """A coloured pencil on paper: a short, dry scratch that wavers as the hand moves."""
    n = samples(0.34)
    scratch = band(noise(n, 11), 1800, 5200)
    rng = random.Random(12)
    # the paper's tooth: the pressure flutters about forty times a second
    flutter, level = [], 0.6
    for i in range(n):
        if i % 540 == 0:
            level = 0.45 + 0.55 * rng.random()
        flutter.append(level)
    flutter = low_pass(flutter, 60)
    return fade_out(mul(scratch, flutter, bell(n, 0.35)))


def rip() -> list[float]:
    """A paper strip torn off: a bright crackling tear that falls away."""
    n = samples(0.46)
    tear = high_pass(noise(n, 21), lambda t: 900 + 2600 * t)
    rng = random.Random(22)
    # fibres letting go: many small clicks, denser at the start
    crackle = [0.0] * n
    for i in range(n):
        if rng.random() < 0.035 * (1.0 - 0.6 * i / n):
            crackle[i] = rng.uniform(0.5, 1.0)
    crackle = low_pass(crackle, 300)
    peak = max(crackle) or 1.0
    body = mul(tear, [0.35 + 0.65 * c / peak for c in crackle])
    return fade_out(mul(body, envelope(n, 0.012, 0.16, hold=0.05)))


def page_turn() -> list[float]:
    """A page turned: a soft swish that opens and closes."""
    n = samples(0.52)
    swish = band(noise(n, 31), 500, lambda t: 1400 + 3200 * math.sin(math.pi * t))
    flick = mul(band(noise(n, 32), 2500, 6000), envelope(n, 0.004, 0.03))
    late = [0.0] * samples(0.36) + gain(flick, 0.5)
    return fade_out(add(mul(swish, bell(n, 0.45, 1.3)), late[:n]))


def tab_slide() -> list[float]:
    """A paper tab slid along: a short brush with a soft stop."""
    n = samples(0.24)
    brush = mul(band(noise(n, 41), 900, 3600), bell(n, 0.4))
    stop_n = samples(0.05)
    stop = mul(sweep(stop_n, 320, 180), envelope(stop_n, 0.002, 0.012))
    return fade_out(add(brush, [0.0] * (n - stop_n) + gain(stop, 0.8)))


def marker() -> list[float]:
    """A marker on a smooth wall: a soft squeak with a little hiss."""
    n = samples(0.30)
    squeak = sweep(n, 1500, 2100, vibrato=0.03, vib_hz=31)
    over = gain(sweep(n, 3000, 4200, vibrato=0.03, vib_hz=31), 0.25)
    hiss = gain(band(noise(n, 51), 2500, 7000), 0.35)
    return fade_out(mul(add(squeak, over, hiss), bell(n, 0.3, 1.2)))


def dab() -> list[float]:
    """A finger dabbed into paint: a low, wet pat."""
    n = samples(0.20)
    pat = mul(sweep(n, 210, 95), envelope(n, 0.004, 0.045))
    wet = mul(band(noise(n, 61), 700, 2600), envelope(n, 0.002, 0.02))
    return fade_out(add(pat, gain(wet, 0.45)))


def tap() -> list[float]:
    """A plain tap: a fingertip on paper."""
    n = samples(0.07)
    knock = mul(sweep(n, 950, 620), envelope(n, 0.0015, 0.012))
    tick = mul(band(noise(n, 71), 1500, 5000), envelope(n, 0.001, 0.006))
    return fade_out(add(knock, gain(tick, 0.5)))


SOUNDS = {
    "pencil": pencil,
    "rip": rip,
    "pageTurn": page_turn,
    "tabSlide": tab_slide,
    "marker": marker,
    "dab": dab,
    "tap": tap,
}


def file_name(sound: str) -> str:
    return "".join("_" + c.lower() if c.isupper() else c for c in sound) + ".m4a"


def normalized(x: list[float], peak_db: float) -> list[float]:
    peak = max(abs(v) for v in x) or 1.0
    g = 10 ** (peak_db / 20) / peak
    return [v * g for v in x]


def write_wav(path: Path, x: list[float]) -> None:
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", round(max(-1.0, min(1.0, v)) * 32767)) for v in x))


def read_wav(path: Path) -> tuple[float, float]:
    """The length in seconds and the peak in dBFS of a 16-bit WAV."""
    with wave.open(str(path), "rb") as w:
        frames, rate, channels = w.getnframes(), w.getframerate(), w.getnchannels()
        data = w.readframes(frames)
    values = struct.unpack("<%dh" % (len(data) // 2), data)
    peak = max((abs(v) for v in values), default=0) / 32768
    return frames / rate, (20 * math.log10(peak) if peak > 0 else -120.0)


def afconvert(*args: str) -> None:
    subprocess.run(["afconvert", *args], check=True, capture_output=True)


def make(out: Path, wav_dir: Path | None) -> dict:
    if shutil.which("afconvert") is None:
        sys.exit("afconvert not found: the sounds are encoded on macOS (the encoded files are committed).")
    out.mkdir(parents=True, exist_ok=True)
    made = {}
    with tempfile.TemporaryDirectory() as tmp:
        for sound, build in SOUNDS.items():
            master = Path(tmp) / f"{sound}.wav"
            write_wav(master, normalized(build(), MASTER_PEAK_DB))
            if wav_dir is not None:
                wav_dir.mkdir(parents=True, exist_ok=True)
                shutil.copy(master, wav_dir / master.name)
            target = out / file_name(sound)
            afconvert("-f", "m4af", "-d", "aac", "-b", str(BITRATE), "-c", "1", str(master), str(target))
            decoded = Path(tmp) / f"{sound}.decoded.wav"
            afconvert("-f", "WAVE", "-d", "LEI16", str(target), str(decoded))
            seconds, peak_db = read_wav(decoded)
            made[sound] = {
                "file": target.name,
                "seconds": round(seconds, 3),
                "peakDb": round(peak_db, 2),
                "bytes": target.stat().st_size,
                "sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
            }
    return made


def problems_of(made: dict, out: Path) -> list[str]:
    problems = []
    for sound, m in made.items():
        path = out / m["file"]
        if not path.is_file():
            problems.append(f"{sound}: {m['file']} is missing")
            continue
        data = path.read_bytes()
        if hashlib.sha256(data).hexdigest() != m["sha256"]:
            problems.append(f"{sound}: {m['file']} is not the file made.json measured")
        if len(data) > MAX_BYTES:
            problems.append(f"{sound}: {len(data)} bytes, more than {MAX_BYTES}")
        if m["seconds"] > MAX_SECONDS:
            problems.append(f"{sound}: {m['seconds']} s, longer than {MAX_SECONDS} s")
        if m["peakDb"] > MAX_PEAK_DB:
            problems.append(f"{sound}: peak {m['peakDb']} dBFS, above {MAX_PEAK_DB}")
    for sound in SOUNDS:
        if sound not in made:
            problems.append(f"{sound}: not in made.json")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="check the committed files against made.json")
    parser.add_argument("--wav", type=Path, help="also keep the WAV masters in this folder")
    args = parser.parse_args()
    record = OUT / "made.json"
    if args.check:
        made = json.loads(record.read_text())["sounds"]
    else:
        made = make(OUT, args.wav)
        record.write_text(
            json.dumps(
                {
                    "format": "kritzel-theater.themes.sounds.made",
                    "version": 1,
                    "description": "What tool/themes/sounds/make_sounds.py made and measured on the encoded files: "
                    "length in seconds, peak level in dBFS, size and SHA-256. Written by the script, never by hand.",
                    "sounds": made,
                },
                indent=2,
            )
            + "\n"
        )
    problems = problems_of(made, OUT)
    for p in problems:
        print(p, file=sys.stderr)
    if not problems:
        for sound, m in made.items():
            print(f"{sound:9} {m['file']:14} {m['seconds']:.3f} s  {m['peakDb']:6.2f} dBFS  {m['bytes']:6d} B")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
