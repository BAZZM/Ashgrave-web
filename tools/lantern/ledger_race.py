"""Windows: python -B tools/lantern/ledger_race.py PATH_TO_DESKTOP_EXE

Pack the local QA scripts. Leave a dead writer's lock, then contend for
40 shared round IDs from three offline desktop processes in one scratch
profile. Three isolated scratch profiles check recovery and stale clients
within one shared 120-second window.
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
                          name if mode == "focused" else "shared")

        check("pack", launch("pack", [sys.executable, "-B", here / "qa_pack.py", pack], "pack"))
        owner = game("owner", "abandon", "--ledger-owner")
        try:
            for _ in range(200):
                if list((root / "shared").rglob("save_book.json.lock")):
                    break
                time.sleep(.025)
            lock, = (root / "shared").rglob("save_book.json.lock")
            check_busy = game("busy", "abandon")
            try:
                assert check_busy.wait(timeout=10) == 1 and owner.poll() is None, "live lock taken"
            finally:
                if check_busy.poll() is None:
                    check_busy.kill()
                    check_busy.wait()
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
        print("PASS live lock respected, abandoned lock recovered, 3 clients, 40 holds, one winner per round", flush=True)

        # Each hand begins with a fresh save on every cut. Run independent
        # ranges in parallel, including process startup in the same deadline.
        jobs = {}
        reports = {}
        cuts = 0
        start = time.monotonic()
        deadline = start + 120
        try:
            for first in (9, 1, 5):
                name = f"focused-{first}"
                jobs[name] = game(name, "focused", f"--hands-from={first}")
                reports[name] = ""
            while jobs:
                for name, proc in list(jobs.items()):
                    if proc.poll() is None:
                        log = (root / (name + ".log")).read_text(errors="replace")
                        latest = next((s for s in reversed(log.splitlines()) if s.startswith("LEDGER ")), "")
                        if latest != reports[name]:
                            print(f"{time.monotonic() - start:.1f}s {name} {latest}", flush=True)
                            reports[name] = latest
                        continue
                    log = check(name, proc)
                    lines = log.splitlines()
                    cases = [line.split()[2] for line in lines if line.startswith("CASE PASS ")]
                    expected = ["ledger-no-pack"]
                    first = int(name.split("-")[1])
                    if first == 9:
                        expected += ["ledger-host-return", "ledger-once", "ledger-saves", "ledger-two-windows"]
                    assert sorted(cases) == sorted(expected), log
                    done = [s.split() for s in lines if s.startswith("LEDGER done ")]
                    assert [int(row[2]) for row in done] == list(range(first, first + 4)), log
                    cuts += sum(int(row[4]) for row in done)
                    print(name, log, flush=True)
                    del jobs[name]
                remaining = deadline - time.monotonic()
                if jobs and remaining <= 0:
                    raise subprocess.TimeoutExpired(f"focused {reports}", 120)
                if jobs:
                    time.sleep(min(1, remaining))
        finally:
            for proc in jobs.values():
                if proc.poll() is None:
                    proc.kill()
                    proc.wait()
        print(f"PASS focused in {time.monotonic() - start:.1f}s, 12 hands, {cuts} cuts", flush=True)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve(strict=True))
