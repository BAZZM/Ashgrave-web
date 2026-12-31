"""The test pack of the Lantern House checks: python3 tools/lantern/qa_pack.py OUT.pck  (Linux, macOS or Windows)
The desktop pack's files with the test scripts beside them, and a few seams so that a deal and a pocket can be named by
a test and the power can be cut between two writes (Engine metas qa_seed, qa_pocket, qa_cut). Nothing under game/ is written; every seam is asserted to be found once."""
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
out = Path(sys.argv[1])
sys.argv = [sys.argv[0], "--update-url="]
import build
import desktop

SEAMS = [
    # A secret and the guest's answer that a test can name: qa_seed picks the deal, and "find" in qa_client.gd looks for one.
    ("scripts/lantern_house.gd", "\treturn Fair.word()\n", '\treturn "%032x" % int(Engine.get_meta("qa_seed")) if Engine.has_meta("qa_seed") else Fair.word()\n'),
    ("scripts/lantern_house.gd", "\treturn Fair.word(8)\n", '\treturn "0".repeat(16)\n'),
    ("scripts/roulette.gd", "result = rng.randi_range(0,36)", 'result = int(Engine.get_meta("qa_pocket",rng.randi_range(0,36)))'),
    # The power cut: after qa_cut more writes to disk nothing is written any more (ledger_checks.gd).
    ("scripts/lantern_book.gd", "\tvar tmp := _where() + \".\" + _me()\n", '\tif not Run.qa_power():\n\t\treturn "ok"\n\tvar tmp := _where() + "." + _me()\n'),
    ("scripts/run.gd", "static func save() -> void:\n\tif no_save:\n", 'static func qa_power() -> bool:\n\tif not Engine.has_meta("qa_cut"):\n\t\treturn true\n\tvar left: int = Engine.get_meta("qa_cut")\n\tEngine.set_meta("qa_cut", left - 1)\n\treturn left > 0\n\n\nstatic func save() -> void:\n\tif no_save or not qa_power():\n'),
]

files = dict(desktop.desktop_files())
for name in ("holdem_checks.gd", "roulette_test.gd", "qa_rules.gd", "qa_client.gd", "qa_save.gd", "ledger_checks.gd", "bell_trial.gd"):
    files["scripts/" + name] = (here / name).read_bytes()
for path, was, now in SEAMS:
    text = files[path].decode()
    assert text.count(was) == 1, "seam not found once in %s: %s" % (path, was)
    files[path] = text.replace(was, now).encode()
out.write_bytes(build.pack_files(sorted(files.items())))
