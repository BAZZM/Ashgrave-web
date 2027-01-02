#!/usr/bin/env python3
"""Run this checkout's game natively on Linux, desktop tier, no browser: a robot's lines in seconds, or a picture of a place.

    python3 tools/land_native.py run  [--until=TEXT] [--timeout=75] [--all] -- GAME ARGS      no window; prints its lines; exit 1 on a script error or no TEXT
    python3 tools/land_native.py shot OUT.png [--on=TEXT] [--wait=3] [--more=N] [--every=2] [--size=1280x720] [--timeout=75] -- GAME ARGS
    python3 tools/land_native.py sizes                       what each pack would weigh from this checkout's source, in bytes of gzip

`shot` opens the game in a screen of its own (xvfb) and takes the picture --wait seconds after it prints TEXT ("GOLDEN ready" unless given); --more takes N
further ones, --every seconds apart, as OUT-1.png and so on. A place: --autoplay=gather --golden=at:X,Z,TURN --booky=2 [--hour=0.75] (degrees,
0 looks north; hour 0.25 noon, 0.6 dusk, 0.75 night).
The files are this checkout's source, packed into a scratch pack (the committed packs are neither read nor written), with a save folder
of its own, --offline and no sound. It is the desktop build's own renderer and code; what a browser does differently needs tools/check.js."""
import gzip
import os
import re
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build  # noqa: E402
import desktop  # noqa: E402


def main() -> int:
    if sys.argv[1:] == ["sizes"]:
        for part in ("core", "land", "east", "halls"):
            print("%-6s %9d" % (part, len(gzip.compress(build.build_pack(part=part), 9))))
        return 0
    if len(sys.argv) < 3 or "--" not in sys.argv or sys.argv[1] not in ("run", "shot"):
        print(__doc__)
        return 2
    cut = sys.argv.index("--")
    mine, args = sys.argv[2:cut], sys.argv[cut + 1:]
    opt = {m.group(1): m.group(2) or "1" for m in (re.match(r"--([\w-]+)(?:=(.*))?$", a) for a in mine) if m}
    exe = desktop.template("linux")
    exe.chmod(0o755)
    screen = None
    bad, seen = [], "until" not in opt
    with tempfile.TemporaryDirectory() as home:
        pack = Path(home) / "game.pck"
        pack.write_bytes(build.pack_files(sorted(dict(desktop.desktop_files()).items())))
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home)
        cmd = [str(exe), "--audio-driver", "Dummy", "--main-pack", str(pack)]
        if sys.argv[1] == "run":
            cmd += ["--headless", "--fixed-fps", "60", "--disable-render-loop", "--", "--offline", *args]
        else:
            out = Path(next(a for a in mine if not a.startswith("--"))).resolve()
            out.parent.mkdir(parents=True, exist_ok=True)
            out.unlink(missing_ok=True)
            size = opt.get("size", "1280x720")
            opt.setdefault("on", "GOLDEN ready")
            say, hear = os.pipe()
            screen = subprocess.Popen(["Xvfb", "-displayfd", str(hear), "-screen", "0", size + "x24"], pass_fds=[hear], stderr=subprocess.DEVNULL)
            os.close(hear)
            env["DISPLAY"] = ":" + os.read(say, 16).decode().strip()
            env["LP_NUM_THREADS"] = "2"  # several of these at once share the machine
            cmd += ["--rendering-driver", "opengl3", "--resolution", size, "--", "--offline", *args]
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", env=env, start_new_session=True)
        stop = threading.Timer(float(opt.get("timeout", "75")), lambda: os.killpg(p.pid, 9))
        stop.start()
        for line in p.stdout:
            if "SCRIPT ERROR" in line or "Parse Error" in line:
                bad.append(line)
            if "all" in opt or not line.startswith(("Godot Engine", "OpenGL", "WARNING", "     at:", "\n")):
                print(line, end="", flush=True)
            if screen and opt["on"] in line and not out.exists():
                time.sleep(float(opt.get("wait", "3")))
                for i in range(1 + int(opt.get("more", "0"))):
                    time.sleep(float(opt.get("every", "2")) if i else 0)
                    subprocess.run(["import", "-window", "root", str(out if i == 0 else out.with_name("%s-%d%s" % (out.stem, i, out.suffix)))], env=env, check=True)
                break
            if "until" in opt and opt["until"] in line:
                seen = True
                break
        stop.cancel()
        if p.poll() is None:
            os.killpg(p.pid, 9)
        p.wait()
        if screen:
            screen.terminate()
            screen.wait()
    if sys.argv[1] == "shot":
        seen = out.exists()
        print("picture", out if seen else "NOT taken")
    print("NATIVE %s, %d script errors" % ("ok" if seen and not bad else "FAILED", len(bad)))
    return 0 if seen and not bad else 1


if __name__ == "__main__":
    sys.exit(main())
