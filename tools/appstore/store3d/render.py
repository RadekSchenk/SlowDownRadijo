#!/usr/bin/env python3
"""The store's pictures: every card of tools/appstore/store3d/cards.json as a PNG.

    npm i three@0.170   (in any folder; pass its node_modules/three)
    python3 tools/appstore/store3d/render.py <three> <screens> <out> [iphone,mac] [cs,en] [1,2]

<screens> has a folder per platform and language (iphone-cs, ipad-en, mac-cs, play-en).
Needs Google Chrome.
"""
import functools, http.server, json, os, subprocess, sys, tempfile, threading
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
THREE, SHOTS, OUT = map(os.path.abspath, sys.argv[1:4])
CONFIG = json.load(open(os.path.join(HERE, "cards.json")))
pick = lambda n, default: sys.argv[n].split(",") if len(sys.argv) > n and sys.argv[n] != "all" else default
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"


class Files(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        for prefix, folder in (("/_three/", THREE), ("/_shots/", SHOTS)):
            if path.startswith(prefix):
                self.directory = folder
                return super().translate_path(path[len(prefix) - 1:])
        self.directory = ROOT
        return super().translate_path(path)

    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Files)
threading.Thread(target=server.serve_forever, daemon=True).start()


def render(job):
    kind, language, index = job
    width, height = CONFIG["sizes"][kind]["px"]
    folder = os.path.join(OUT, kind, language)
    os.makedirs(folder, exist_ok=True)
    out = os.path.join(folder, f"{index}_{CONFIG['cards'][kind][index - 1]['text']}.png")
    url = f"http://127.0.0.1:{server.server_port}/tools/appstore/store3d/card.html?p={kind}&l={language}&i={index}"
    if os.path.exists(out):
        os.remove(out)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as profile:
        run = subprocess.run([CHROME, "--headless=new", f"--user-data-dir={profile}", "--no-first-run", "--hide-scrollbars", "--force-device-scale-factor=1",
                        f"--window-size={width},{height}", "--virtual-time-budget=20000", "--enable-logging=stderr", f"--screenshot={out}", url], capture_output=True, text=True, timeout=90)
    errors = [line for line in run.stderr.splitlines() if "CONSOLE" in line and "rror" in line]
    print(out if os.path.exists(out) else "MISSING " + out, *errors[:3], flush=True)


jobs = [(k, l, i) for k in pick(4, list(CONFIG["cards"])) for l in pick(5, ["cs", "en"])
        for i in (map(int, pick(6, [])) if len(sys.argv) > 6 else range(1, len(CONFIG["cards"][k]) + 1))]
with ThreadPoolExecutor(3) as pool:
    list(pool.map(render, jobs))
