"""Windows: python -B tools/lantern/ledger_race.py PATH_TO_DESKTOP_EXE

Pack the local QA scripts. Leave a dead writer's lock, then contend for
40 shared round IDs from three offline desktop processes in one scratch
profile. A separate scratch profile checks recovery and stale clients.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def main(exe):
    here = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory(prefix="ledger-") as tmp:
        root = Path(tmp)
        pack = root / "qa.pck"

        def launch(name, command, area):
            env = os.environ.copy()
            for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
                folder = root / area / key
                folder.mkdir(parents=True, exist_ok=True)
                env[key] = str(folder)
            with (root / (name + ".log")).open("wb") as log:
                return subprocess.Popen(command, env=env, cwd=root,
                                        creationflags=subprocess.CREATE_NO_WINDOW,
                                        stdout=log, stderr=subprocess.STDOUT)

        def check(name, proc):
            try:
                code = proc.wait(timeout=120)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
                raise
            text = (root / (name + ".log")).read_text(errors="replace")
            if code or "ERROR:" in text or "CASE FAIL" in text:
                raise RuntimeError(name + "\n" + text)
            return text

        def game(name, mode, *extra):
            return launch(name, [exe, "--headless", "--audio-driver", "Dummy",
                                 "--log-file", root / (name + ".godot.log"),
                                 "--main-pack", pack, "-s", "res://scripts/ledger_checks.gd",
                                 "--", "--offline", "--ledger-" + mode, *extra],
                          "focus" if mode == "focused" else "shared")

        check("pack", launch("pack", [sys.executable, "-B", here / "qa_pack.py", pack], "pack"))
        owner = game("owner", "abandon", "--ledger-owner")
        try:
            for _ in range(200):
                if list((root / "shared").rglob("save_book.json.lock")):
                    break
                time.sleep(.025)
            lock, = (root / "shared").rglob("save_book.json.lock")
            check_busy = game("busy", "abandon")
            assert check_busy.wait(timeout=10) == 1 and owner.poll() is None, "live lock taken"
            lock.with_name("release").touch()
        finally:
            check("owner", owner)
        assert (lock / str(owner.pid)).is_dir()
        jobs = {}
        wins = []
        try:
            for i in range(3):
                name = "worker%d" % i
                jobs[name] = game(name, "race")
            for name, proc in jobs.items():
                log = check(name, proc)
                assert "CASE PASS ledger-race " in log, log
                wins.extend(line[4:] for line in log.splitlines() if line.startswith("WON "))
        finally:
            for proc in jobs.values():
                if proc.poll() is None:
                    proc.kill()
                    proc.wait()
        ledger = json.loads(lock.with_name("save_book.json").read_text())
        ids = sorted("shared-%d" % i for i in range(40))
        assert not lock.exists() and sorted(wins) == ids, wins
        assert ledger["total"] == -40 and sorted(row["id"] for row in ledger["rows"]) == ids
        print("PASS live lock respected, abandoned lock recovered, 3 clients, 40 holds, one winner per round")
        log = check("focused", game("focused", "focused"))
        cases = [line.split()[2] for line in log.splitlines() if line.startswith("CASE PASS ")]
        assert sorted(cases) == ["ledger-host-return", "ledger-no-pack", "ledger-once",
                                 "ledger-saves", "ledger-two-windows"], log
        print(log)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve(strict=True))
