#!/usr/bin/env python3
"""Check the built launcher against a library, with no window, sound or network, on Linux or Windows (docs/LAUNCHER.md).

    python3 tools/launcher_test.py LAUNCHER_FOLDER LIBRARY

LAUNCHER_FOLDER is the extracted zip. Every run gets a user folder of its own in a temporary directory, with a made-up
"usual save" in it, so nobody's real saves, settings or versions are read or written. The library is served from
127.0.0.1. Prints PASS or FAIL for each thing checked; exit 1 on any failure.
"""
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import threading
from concurrent.futures import ThreadPoolExecutor
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

WIN = os.name == "nt"
GODOT = "Godot" if WIN else "godot"
GAME = "app_userdata/BONSAI BADMEN 44"
folder, library = (Path(p).resolve() for p in sys.argv[1:3])
exe = folder / ("BonsaiLauncher.exe" if WIN else "BonsaiLauncher.x86_64")
index = json.loads((library / "index.json").read_text(encoding="utf-8"))
versions = index["versions"]
new = next(v for v in versions if v["channel"] == "playtest")
old = next(v for v in reversed(versions) if v["channel"] == "playtest" and v is not new)
results = []


def say(ok, what, more=""):
    results.append(bool(ok))
    print(("PASS  " if ok else "FAIL  ") + what + (("  " + str(more)) if more != "" else ""), flush=True)


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        broken = getattr(self.server, "broken", "")
        if broken and "/pieces/" in self.path and int(self.path.rsplit("/", 1)[1][:2], 16) < 16:
            if broken == "gone":
                return self.send_error(404)
            data = b"\x78\x9c" + b"not the piece" * 9
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            return self.wfile.write(data)
        super().do_GET()


def serve(broken=""):
    s = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(library)))
    s.broken = broken
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s, "http://127.0.0.1:%d/" % s.server_port


def digest(path):
    return {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(path.iterdir()) if p.is_file()}


def launch(home, url, *args):
    """One headless run of the launcher; its SELFTEST lines: [the list, then one for each version]."""
    log = home / ("log%d.txt" % len(list(home.glob("log*"))))
    env = dict(os.environ, **{k: str(home) for k in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME")})
    for k in ("http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY", "all_proxy", "ALL_PROXY"):
        env.pop(k, None)
    subprocess.run([str(exe), "--headless", "--audio-driver", "Dummy", "--log-file", str(log), "--", "--library=" + url, *args],
                   env=env, cwd=home, timeout=170, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    text = log.read_text(encoding="utf-8", errors="replace")
    wrong = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    if wrong:
        say(False, "the launcher's own scripts run clean", wrong[:3])
    return [json.loads(l[9:]) for l in text.splitlines() if l.startswith("SELFTEST ")]


def usual(home):
    save = home / GODOT / GAME
    save.mkdir(parents=True)
    (save / "save.json").write_text('{"made_up": true}')
    (save / "audio.json").write_text("{}")
    return save


def whole(home):
    """Get one, then the next (only what is new), play both, and play again with the library gone."""
    save = usual(home)
    before = digest(save)
    s, url = serve()
    got = launch(home, url, "--selftest=%s,%s" % (old["id"], new["id"]))
    s.shutdown()
    s.server_close()
    say(got and got[0]["versions"] == [v["id"] for v in versions], "the list shows every version, newest first")
    a, b = got[1:3]
    say(a["install"] == "" and a["sha256"] == old["sha256"], "%s arrives as published" % old["id"], "%.1f MB" % (a["fetched"] / 1e6))
    say(b["install"] == "" and b["sha256"] == new["sha256"] and b["fetched"] < a["fetched"] / 2,
        "%s fetches only what is new" % new["id"], "%.1f MB" % (b["fetched"] / 1e6))
    for r in (a, b):
        s_ = r.get("session", {})
        say(r["play"] == "" and s_.get("code") == 0 and s_.get("errors") == [], "%s starts and ends clean" % r["id"], s_)
        prof = home / "BonsaiLauncher/saves" / r["id"] / GODOT / GAME
        log = prof / "logs/godot.log"
        number = next(v for v in versions if v["id"] == r["id"])["build"]
        say(log.is_file() and "DESK build=%d" % number in log.read_text(encoding="utf-8", errors="replace"),
            "%s ran on its own profile, and was that build" % r["id"])
    say(digest(save) == before, "the usual save is untouched")
    again = launch(home, url, "--selftest=" + new["id"], "--frames=60")
    say(again[0]["notice"] != "" and again[-1]["play"] == "" and again[-1]["session"]["code"] == 0, "with no network it says so, and what is installed still plays")


def stopped(home):
    """A download stopped half way goes on from there; a copied save starts from the usual one and leaves it alone."""
    save = usual(home)
    before = digest(save)
    s, url = serve()
    half = launch(home, url, "--selftest=" + new["id"], "--stop-at=20000000")[-1]
    say("Stopped" in half["install"] and "sha256" not in half, "a stopped download is not a version", half["install"])
    rest = launch(home, url, "--selftest=" + new["id"], "--frames=60", "--save-from=" + save.as_posix())[-1]
    say(rest["install"] == "" and rest["sha256"] == new["sha256"] and rest["fetched"] < half["needed"] - 15000000,
        "it goes on from where it stopped", "%.1f of %.1f MB left" % (rest["fetched"] / 1e6, half["needed"] / 1e6))
    say(rest.get("copied") == "" and digest(save) == before, "a save is copied, and the one it came from is untouched")
    s.shutdown()


def damaged(kind, home):
    s, url = serve(kind)
    r = launch(home, url, "--selftest=" + new["id"])[-1]
    say(r["install"] != "" and "sha256" not in r, "a library with %s files installs nothing" % {"gone": "missing", "bad": "damaged"}[kind], r["install"])
    s.shutdown()


def guarded(job, *args):
    with tempfile.TemporaryDirectory(prefix="bonsai-", ignore_cleanup_errors=True) as d:
        try:
            job(*args, Path(d).resolve())
        except Exception as e:  # a crash in one check must not hide the others
            say(False, "%s ran to its end" % job.__name__, repr(e))


with ThreadPoolExecutor(2) as pool:
    for f in [pool.submit(guarded, whole), pool.submit(guarded, stopped), pool.submit(guarded, damaged, "bad"), pool.submit(guarded, damaged, "gone")]:
        f.result()
print("%d of %d passed" % (sum(results), len(results)))
sys.exit(0 if all(results) else 1)
