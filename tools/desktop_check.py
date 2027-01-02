#!/usr/bin/env python3
"""Plays the desktop pack on Linux as it ships (the release template, this pack's own autoloads) and watches its connections.

    python3 tools/desktop_check.py [OUTDIR] [--steam] [--only=scripts,walk,war]

Each part is a game of its own, side by side, about a minute in all; no window, no sound, no save of yours. Parts:
  scripts  every script in the pack compiles (the web checks cannot see a clash with the desktop's own autoloads)
  walk     title, settings, Ballusbag, L for the Lantern House; with --steam also what tools/steam.py promises: the credits,
           no Lantern House, no Online, figures still dressed although `--figures=mj` is asked for
  war      (--steam) the title's War, which is played against bots
With --steam any connection at all is a failure; without it nothing is looked at there, and the game is kept offline.
Needs xvfb-run, and strace for --steam. Pictures go to OUTDIR (default dist/desktop-check/).
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build  # noqa: E402
import desktop  # noqa: E402

STEAM = bool(desktop.STEAM)
only = next((a[7:].split(",") for a in sys.argv[1:] if a.startswith("--only=")), ["scripts", "walk"] + ["war"] * STEAM)
out = Path(next((a for a in sys.argv[1:] if not a.startswith("--")), build.ROOT / "dist" / "desktop-check")).resolve()
out.mkdir(parents=True, exist_ok=True)

bad = 0
with tempfile.TemporaryDirectory(prefix="desktop-check-") as tmp:
    tmp = Path(tmp)
    files = dict(desktop.desktop_files())
    project = files["project.godot"].decode("utf-8")
    assert project.count("\nDesk=") == 1
    files["project.godot"] = project.replace("\nDesk=", '\nCheck="*res://desktop_check.gd"\nDesk=').encode("utf-8")
    files["desktop_check.gd"] = (build.ROOT / "tools" / "desktop_check.gd").read_bytes()
    (tmp / "game.pck").write_bytes(build.pack_files(sorted(files.items())))
    (tmp / "game").write_bytes(desktop.exe_bytes("linux"))
    (tmp / "game").chmod(0o755)
    runs = {}
    for part in only:
        net = tmp / (part + ".net")
        watch = ["strace", "-f", "--seccomp-bpf", "-e", "trace=connect,bind,listen,sendto", "-o", str(net)] if STEAM else []
        args = ["--check=" + part, "--out=%s" % out, "--steam=%d" % STEAM]
        if part == "walk":
            args += ["--start=act2", "--start-fresh", "--at=3.4,28.2"]
        if STEAM:
            args += ["--relay=ws://127.0.0.1:9", "--figures=mj"]  # a relay nobody answers at, should it ever be dialled
        else:
            args += ["--offline", "--no-update"]
        env = {"PATH": "/usr/local/bin:/usr/bin:/bin", "HOME": str(tmp), "XDG_DATA_HOME": str(tmp / (part + ".data"))}
        log = open(tmp / (part + ".log"), "w+")
        runs[part] = (subprocess.Popen(["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", *watch, str(tmp / "game"), "--fixed-fps", "60", "--audio-driver", "Dummy",
                                        "--rendering-driver", "opengl3", "--resolution", "1280x720", "--main-pack", str(tmp / "game.pck"), "--", *args],
                                       stdout=log, stderr=subprocess.STDOUT, env=env), log, net)
    for part, (run, log, net) in runs.items():
        try:
            run.wait(timeout=240)
        except subprocess.TimeoutExpired:
            run.terminate()
        log.seek(0)
        text = log.read()
        notes = [l for l in text.splitlines() if re.match(r"(OK|FAIL) ", l)]
        errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or "Failed to load" in l]
        if "\nDONE" not in text:
            notes.append("FAIL it did not get to the end")
        if STEAM:
            far = [l for l in net.read_text().splitlines() if re.search(r"AF_INET|AF_INET6", l)]
            notes.append(("FAIL %d connections: %s" % (len(far), far[0][:160])) if far else "OK not one connection was opened")
        fails = [n for n in notes if n.startswith("FAIL")] + errors[:5]
        bad += len(fails)
        print("%s  %s" % ("FAIL" if fails else "PASS", part))
        print("\n".join("      " + n for n in notes + errors[:5]))
sys.exit(1 if bad else 0)
