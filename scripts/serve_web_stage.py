#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Serve a web stage build on this computer only (plan web-stage-spike, Decision 10).

  python3 scripts/serve_web_stage.py [--local] [--port 8642]

Serves `build/web_stage/<publish|local>/site` under `http://127.0.0.1:<port>/s/webstage/` (a
path below the root, as an artifact host serves it, so a wrong absolute address shows up) and
takes the player's measurements: `POST /result` writes the JSON body to
`build/web_stage/results/<time>-<story>.json`. Bound to 127.0.0.1: the local build may hold real
drawings and never leaves this computer.
"""
import argparse
import json
import re
import time
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PREFIX = "/s/webstage/"
MAX_RESULT = 4 * 1024 * 1024


class Handler(SimpleHTTPRequestHandler):
    results: Path

    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".js": "text/javascript",
        ".mjs": "text/javascript",
        ".json": "application/json",
    }

    def translate_path(self, path):
        clean = path.split("?", 1)[0].split("#", 1)[0]
        if not clean.startswith(PREFIX):
            return str(Path(self.directory) / "__nothing__")
        return super().translate_path("/" + clean[len(PREFIX):])

    def do_GET(self):
        if self.path in ("/", "/s/webstage"):
            self.send_response(302)
            self.send_header("Location", PREFIX)
            self.end_headers()
            return
        super().do_GET()

    def do_POST(self):
        if self.path.split("?", 1)[0] != "/result":
            self.send_error(404)
            return
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0 or length > MAX_RESULT:
            self.send_error(413)
            return
        body = self.rfile.read(length)
        try:
            result = json.loads(body)
        except ValueError:
            self.send_error(400)
            return
        story = re.sub(r"[^a-z0-9-]+", "-", str(result.get("story", "story")).lower())[:80]
        browser = re.sub(r"[^a-z0-9-]+", "-", str(result.get("browser", "browser")).lower())[:20]
        self.results.mkdir(parents=True, exist_ok=True)
        name = f"{time.strftime('%Y%m%d-%H%M%S')}-{browser}-{story}.json"
        (self.results / name).write_text(json.dumps(result, indent=1) + "\n")
        print(f"result: {self.results / name}")
        self.send_response(204)
        self.end_headers()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--local", action="store_true", help="serve the local build (default: publish)")
    parser.add_argument("--port", type=int, default=8642)
    args = parser.parse_args()
    site = ROOT / "build" / "web_stage" / ("local" if args.local else "publish") / "site"
    if not (site / "index.html").exists():
        raise SystemExit(f"{site} has no build; run scripts/build_web_stage.py first")
    Handler.results = ROOT / "build" / "web_stage" / "results"
    server = ThreadingHTTPServer(("127.0.0.1", args.port), partial(Handler, directory=str(site)))
    print(f"http://127.0.0.1:{args.port}{PREFIX}  (player: {PREFIX}player/)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
