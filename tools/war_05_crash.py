"""Terminate fresh private Godot clients and the open host at receipt boundaries."""
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time

sys.argv = ["trial", "--update-url="]
import build
import desktop

exe = desktop.template("windows").resolve()


def run(root):
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    files = dict(desktop.desktop_files())
    files["cut.gd"] = Path("tools/war_05_crash.gd").read_bytes()
    files["quiet.gd"] = Path("tools/war_05_quiet.gd").read_bytes()
    pack = root / "trial.pck"
    pack.write_bytes(build.pack_files(sorted(files.items())))
    save = root / "realm.json"
    clients = []

    def launch(name, server=False):
        home = root / ("host" if server else "client")
        home.mkdir(exist_ok=True)
        log = root / (name + ".log")
        script = "scripts/war_host.gd" if server else "cut.gd"
        opts = ([f"--port={port}", f"--save={save}", "--stop-after=90"] if server else
                [f"--war-at=127.0.0.1:{port}", str(save), name])
        p = subprocess.Popen([str(exe), "--headless", "--audio-driver", "Dummy", "--main-pack", str(pack),
                              "--log-file", str(log), "-s", "res://" + script, "--", "--offline", *opts],
                             cwd=str(home), env=dict(os.environ, APPDATA=str(home), LOCALAPPDATA=str(home), HOME=str(home)),
                             creationflags=subprocess.CREATE_NO_WINDOW, stdout=subprocess.DEVNULL,
                             stderr=subprocess.STDOUT)
        clients.append(p)
        until = time.monotonic() + 20
        marker = "HOST ready" if server else ("PASS05 " if name in ("initial", "final") else "CUT05 ") + name
        while time.monotonic() < until:
            output = log.read_text(encoding="utf8", errors="replace") if log.exists() else ""
            if "ERROR:" in output or "HOST fail" in output:
                break
            if marker in output:
                if marker.startswith("PASS") and p.wait(timeout=10):
                    break
                return p
            if p.poll() is not None:
                break
            time.sleep(.04)
        raise RuntimeError(name + " " + output[-1000:])

    def crash(process):
        assert process.poll() is None
        process.kill()
        process.wait(timeout=10)

    try:
        launch("initial")
        host = launch("host1", True)
        for stage, bag, vault, seq, pending in [
                ("reserved", 0, 0, 0, True), ("deposited", 0, 40, 1, True),
                ("withdraw", 0, 0, 2, True), ("credit", 40, 0, 2, False),
                ("final", 40, 0, 2, False)]:
            p = launch(stage)
            if stage != "final":
                crash(p)
            if stage in ("deposited", "withdraw"):
                crash(host)
            client = json.loads(next((root / "client").rglob("save.json")).read_text("utf8"))
            realm = json.loads(save.read_text("utf8"))
            who = realm["folk"][client["pid"]]
            items = realm["clans"][who["clan"]]["vault"]["items"]
            got = (client["mats"].get("oak_log", 0), items.get("oak_log", 0),
                   who.get("transfer", {}).get("seq", 0), "war_transfer" in client["settings"])
            assert got == (bag, vault, seq, pending), (stage, got)
            print(stage, got)
            if host.poll() is not None:
                host = launch("host" + stage, True)
    finally:
        for p in clients:
            if p.poll() is None:
                crash(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
