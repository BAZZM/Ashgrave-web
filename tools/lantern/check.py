"""Windows, from the repo root. python tools/lantern/check.py path/to/BonsaiBadmen44.exe [--pair]
On Linux the binary is Godot itself, headless: python3 tools/lantern/check.py $(tools/get_godot.sh DIR) [--pair]
Use a Godot 4.5.2 desktop binary. The test pack and both profiles are temporary.
The optional pair test needs the same tools/node_modules as the online checks.
"""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
import build
import desktop

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("exe", type=Path)
parser.add_argument("--pair", action="store_true")
args = parser.parse_args()
sys.argv.append('--update-url=')
exe = args.exe.resolve(strict=True)
files = dict(desktop.desktop_files())
for name in ("holdem_checks.gd", "roulette_test.gd"):
    files["scripts/" + name] = (here / name).read_bytes()
entry = "scripts/overworld.gd"
source = files[entry].decode()
anchor = "func _ready() -> void:"
assert source.count(anchor) == 1
script = (here / "pair.gd").read_text(encoding="utf8") if args.pair else """
func check07() -> void:
	for test in ["holdem_checks","roulette_test"]:
		print("QA07 ",test," ",load("res://scripts/"+test+".gd").call("run"))
	get_tree().quit()
"""
files[entry] = (source.replace(anchor, anchor + '\n\tcall_deferred("check07")\n\treturn') + "\n" + script).encode()
relay = None
jobs = []
with tempfile.TemporaryDirectory(prefix="lantern-") as tmp:
    base = Path(tmp)
    package = base / "tables.pck"
    package.write_bytes(build.pack_files(list(files.items())))
    try:
        if args.pair:
            relay = subprocess.Popen(["node", "-e", """
const check = require('./tools/check.js')
;(async () => {
  await check.loadRelayPackages()
  const server = await check.startRelay()
  console.log(server.url)
  setTimeout(() => process.exit(1), 150000)
})().catch(e => { console.error(e); process.exit(1) })
"""], stdout=subprocess.PIPE, text=True)
            url = relay.stdout.readline().strip()
            if not re.fullmatch(r"ws://127\.0\.0\.1:\d+", url):
                raise RuntimeError("Local test relay did not start")
        for label in (["host", "peer"] if args.pair else ["rules"]):
            profile = base / label
            profile.mkdir()
            env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile), XDG_DATA_HOME=str(profile))
            flags = ["--windowed", "--resolution", "1280x720"] if args.pair and os.name == "nt" else ["--headless"]
            game = ["--relay=" + url, "--" + label + "7"] if args.pair else ["--offline"]
            startup = None
            if os.name == "nt":
                startup = subprocess.STARTUPINFO()
                startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
            jobs.append((profile, subprocess.Popen(
                [str(exe), *flags, "--main-pack", str(package), "--rendering-method", "gl_compatibility",
                 "--max-fps", "45", "--", "--figures=mod", *game],
                cwd=profile, env=env, startupinfo=startup)))
        states = []
        for profile, proc in jobs:
            status = proc.wait(timeout=120)
            log = next(profile.rglob("godot.log")).read_text(encoding="utf8")
            print("\n".join(line for line in log.splitlines() if "QA07" in line or "ERROR:" in line))
            assert status == 0 and "ERROR:" not in log and "QA07 FAIL" not in log
            if args.pair:
                hand = re.search(r"QA07 result (.+) wallet (\d+) stacks \[([\d, ]+)\] ack true", log)
                roll = re.search(r"QA07 wheel (\d+) wallet (\d+) .+ ack true", log)
                assert hand and roll
                stacks = [int(v) for v in hand[3].split(",")]
                assert sum(stacks) == 80 and int(hand[2]) == 30 + stacks[0 if profile.name == "host" else 2]
                assert abs(int(roll[2]) - int(hand[2])) == 1
                states.append((hand[1], hand[3], roll[1], int(roll[2]) - int(hand[2])))
            else:
                assert "QA07 holdem_checks OK" in log and "QA07 roulette_test OK" in log
        if args.pair:
            assert states[0] == states[1]
    finally:
        for _, proc in jobs:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
        if relay is not None:
            relay.terminate()
            relay.wait()
