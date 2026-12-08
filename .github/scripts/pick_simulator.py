#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Pick an available iOS simulator of the newest iOS runtime for CI (platform.yml).

Simulator names change with every Xcode, so nothing is hard-coded: the newest iOS runtime wins,
then a preferred model (iPhone Pro / iPad Pro), then any iPhone / iPad; the highest model number wins.
Usage: pick_simulator.py phone|tablet [devices.json]  (default: runs `xcrun simctl list devices available -j`)
Prints `udid=…`, `name=…`, `runtime=…` lines for $GITHUB_OUTPUT.
"""
import json
import re
import subprocess
import sys

KINDS = {
    "phone": ("iPhone", re.compile(r"^iPhone \d+ Pro$")),
    "tablet": ("iPad", re.compile(r"^iPad Pro")),
}


def runtime_version(key: str) -> tuple[int, ...] | None:
    """`com.apple.CoreSimulator.SimRuntime.iOS-26-1` -> (26, 1); None for non-iOS runtimes."""
    match = re.search(r"\.iOS-([\d-]+)$", key)
    return tuple(int(p) for p in match.group(1).split("-")) if match else None


def pick(devices: dict, kind: str) -> tuple[str, dict]:
    prefix, preferred = KINDS[kind]
    runtimes = sorted(
        ((runtime_version(key), key) for key in devices if runtime_version(key)),
        reverse=True,
    )
    for version, key in runtimes:
        candidates = [d for d in devices[key]
                      if d.get("isAvailable", True) and d["name"].startswith(prefix)]
        if not candidates:
            continue
        # Preferred model first, then the highest model numbers (newest model, biggest iPad).
        candidates.sort(key=lambda d: (not preferred.search(d["name"]),
                                       [-int(n) for n in re.findall(r"\d+", d["name"])],
                                       d["name"]))
        return "iOS " + ".".join(map(str, version)), candidates[0]
    raise SystemExit(f"no available {prefix} simulator found")


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in KINDS:
        print(__doc__, file=sys.stderr)
        return 2
    if len(sys.argv) > 2:
        with open(sys.argv[2], encoding="utf-8") as fh:
            data = json.load(fh)
    else:
        data = json.loads(subprocess.run(
            ["xcrun", "simctl", "list", "devices", "available", "-j"],
            capture_output=True, text=True, check=True).stdout)
    runtime, device = pick(data["devices"], sys.argv[1])
    print(f"udid={device['udid']}")
    print(f"name={device['name']}")
    print(f"runtime={runtime}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
