"""Run one private source trial using a disposable native pack and profile."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

trial, *cases = sys.argv[1:]
if trial not in ("screens", "war", "table", "keeper", "pacts", "stream", "authority"):
    raise SystemExit("choose screens, war, table, keeper, pacts, stream, authority")
sys.argv = ["probe", "--update-url="]
import build
import desktop

exe = desktop.template("windows").resolve()
with tempfile.TemporaryDirectory() as tmp:
    files = dict(desktop.desktop_files())
    files["probe.gd"] = Path(f"tools/{trial}_05_trial.gd").read_bytes()
    pack = Path(tmp, "probe.pck")
    pack.write_bytes(build.pack_files(sorted(files.items())))
    for case in cases or ["default"]:
        log = Path(tmp, case + ".log")
        if not case.isalnum():
            raise ValueError(case)
        cmd = [str(exe), "--headless", "--audio-driver", "Dummy", "--main-pack", str(pack),
               "--log-file", str(log), "--fixed-fps", "60", "--quit-after", "900",
               "-s", "res://probe.gd", "--", "--offline", case]
        r = subprocess.run(cmd, cwd=tmp, creationflags=subprocess.CREATE_NO_WINDOW,
                           env=dict(os.environ, APPDATA=tmp, LOCALAPPDATA=tmp, HOME=tmp),
                           capture_output=True, timeout=60)
        lines = log.read_text("utf8").splitlines()
        result = [x for x in lines if x.startswith("PASS05 ")]
        if r.returncode or not result or any("ERROR:" in x for x in lines):
            raise SystemExit("\n".join(lines[:18]+lines[-4:]))
        print(*result)
