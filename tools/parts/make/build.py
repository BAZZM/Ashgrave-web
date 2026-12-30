#!/usr/bin/env python3
"""Draw a character's parts: `python3 tools/parts/make/build.py NAME [OUT_DIR]` runs who/NAME.py on kit.py's shapes and writes
plain meshes (.glb: no bones, flat colours, the body's T-pose) into OUT_DIR (default tools/parts/oni). About 3 seconds.
Needs Blender as a Python module (`pip install bpy`); no Blender install, no laptop. Then tools/tailor_import.py, tools/tailor_cast.py
and `node tools/low_figures.mjs` make game pieces of them. What each part rides on, and the sizes, are in PARTS.md.

`python3 tools/parts/make/build.py --look OUT.png [cel_qc options] -- A.glb [B.glb ...]` draws parts as the game would (cel_qc.py)."""
import os
import sys
import tempfile
from pathlib import Path
import bpy  # noqa: F401  before bmesh and mathutils

HERE = Path(__file__).resolve().parent


def run(script, *args):
    sys.argv = [str(script), "--", *map(str, args)]
    exec(compile(script.read_text(), str(script), "exec"), {"__name__": "__main__", "__file__": str(script)})


if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "--look":
        run(HERE / "cel_qc.py", *a[1:])
    elif a:
        out = Path(a[1] if len(a) > 1 else HERE.parent / "oni").resolve()
        out.mkdir(parents=True, exist_ok=True)
        tmp = tempfile.mkdtemp()
        os.environ.update(SG_ONLY="1", SG_PLAIN=str(out), MOD_SETS="civ,face_hair,guardian5", MOD_EXTRA=f"kit.py,who/{a[0]}.py")
        run(HERE / "make_modular.py", HERE / "base_slim.glb", HERE / "make_heir_clothes.py", tmp + "/out", tmp + "/qc")
    else:
        sys.exit(__doc__)
