"""Pictures of the Lantern House as the desktop game draws it, page and all, in about half a minute on Linux. From the repo root:

  python3 tools/lantern/native_look.py OUTDIR [--steps=lobby,left,deal,turn,flop,lean,back,allin,end,wheel,spin,landed] [--rank=N] [--tier=safe] [--rev=REV]

Needs xvfb and the Godot binary (GODOT_BIN, or tools/get_godot.sh fetches it into ~/godot). Works in a temporary copy of game/;
OUTDIR/sheet.jpg holds all of them if Pillow is there. tools/lantern/look.py does the phone tier and the web build, more slowly.
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parent.parent
out = Path(next(a for a in sys.argv[1:] if not a.startswith("--"))).resolve()
opt = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
steps = opt.get("steps", "lobby,left,deal,turn,flop,lean,back,end,wheel,spin,landed").split(",")
out.mkdir(parents=True, exist_ok=True)
godot = os.environ.get("GODOT_BIN") or subprocess.run([str(root / "tools/get_godot.sh"), str(Path.home() / "godot")], check=True, capture_output=True, text=True).stdout.split()[-1]
with tempfile.TemporaryDirectory(prefix="lantern-look-") as tmp:
    if opt.get("rev"):
        tar = subprocess.run(["git", "-C", str(root), "archive", opt["rev"], "game"], check=True, capture_output=True).stdout
        subprocess.run(["tar", "x", "-C", tmp], input=tar, check=True)
    else:
        shutil.copytree(root / "game", Path(tmp) / "game")
    game = Path(tmp) / "game"
    (game / "models").symlink_to(root / "models")  # what the page streams, where the desktop pack has it
    for f in (root / "art").glob("*.webp"):
        shutil.copy2(f, game / "art" / f.name)
    shutil.copy2(here / "native_look.gd", game / "native_look.gd")
    (game / "native_look.tscn").write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://native_look.gd" id="1"]\n[node name="Look" type="Node"]\nscript = ExtResource("1")\n')
    run = subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", godot, "--fixed-fps", "60", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--resolution", "1280x720",
                          "--path", str(game), "res://native_look.tscn", "--", "--steps=" + ",".join(steps), "--out=%s" % out, "--rank=" + opt.get("rank", "0"), "--tier=" + opt.get("tier", "full")],
                         capture_output=True, text=True, timeout=300)
text = run.stdout + run.stderr
bad = [l for l in text.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR")]
print("\n".join([l for l in text.splitlines() if l.startswith("SHOT")] + bad))
try:
    from PIL import Image
    sheet = Image.new("RGB", (1900, 534 * ((len(steps) + 1) // 2)))
    for i, s in enumerate(steps):
        sheet.paste(Image.open(out / (s + ".png")).resize((950, 534)), (i % 2 * 950, i // 2 * 534))
    sheet.save(out / "sheet.jpg", quality=88)
except ImportError:
    pass
sys.exit(1 if bad else 0)
