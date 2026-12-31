"""The test pack of the Lantern House checks: python3 tools/lantern/qa_pack.py OUT.pck  (Linux, macOS or Windows)
The desktop pack's files with the test scripts beside them, and three seams so that a deal and a pocket can be named by
a test (Engine metas qa_seed and qa_pocket). Nothing under game/ is written; every seam is asserted to be found once."""
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
out = Path(sys.argv[1])
sys.argv = [sys.argv[0], "--update-url="]
import build
import desktop

SEAMS = [
    ("scripts/lantern_house.gd", "new(0,BUY,1)", 'new(int(Engine.get_meta("qa_seed",0)),BUY,1)'),
    ("scripts/lantern_house.gd", "var n := randi_range(0,36)", 'var n := int(Engine.get_meta("qa_pocket",randi_range(0,36)))'),
    ("scripts/roulette.gd", "result = rng.randi_range(0,36)", 'result = int(Engine.get_meta("qa_pocket",rng.randi_range(0,36)))'),
]

files = dict(desktop.desktop_files())
for name in ("holdem_checks.gd", "roulette_test.gd", "qa_rules.gd", "qa_client.gd", "qa_save.gd"):
    files["scripts/" + name] = (here / name).read_bytes()
for path, was, now in SEAMS:
    text = files[path].decode()
    assert text.count(was) == 1, "seam not found once in %s: %s" % (path, was)
    files[path] = text.replace(was, now).encode()
out.write_bytes(build.pack_files(sorted(files.items())))
