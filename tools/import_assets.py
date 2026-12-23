#!/usr/bin/env python3
"""Import source assets (.glb, .png, ...) from assets_src/ into game/ with headless Godot.

    python3 tools/import_assets.py [--godot PATH]      # default PATH: $GODOT or /home/claude/godot/...

Sources live in assets_src/<path> (git-ignored, never packed) and appear to the
engine as res://assets/<path>. The import runs in a throwaway copy of game/, so
Godot can never rewrite or delete the existing sounds, font, scenes, uid cache
or project.godot. Only these results are copied back into game/:
  game/assets/<path>.import            remap files the runtime needs (commit them)
  game/.godot/imported/<hash>.scn/.ctex  the imported forms (commit them)
  game/.godot/uid_cache.bin            original entries kept, res://assets/ entries merged in
Desktop-only sources live in assets_src/desk/<path> and appear as res://desk/<path>: their results go to game/desk/ and so into the
desktop add-on (docs/PERF_BUDGET.md, "Tier-aware assets"); their uids stay out of the core pack's cache, nothing asks for them by uid.
Nothing is written when assets_src/ is empty. Re-run after any source change.
"""
import argparse
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
SRC = ROOT / "assets_src"
DEFAULT_GODOT = "/home/claude/godot/Godot_v4.5.2-stable_linux.x86_64"
# Import options that differ from Godot's defaults, by assets_src/ prefix. The rig meshes need no LODs (characters
# are small on screen), no separate shadow meshes and no tangents (no normal maps): less buffer memory on the phone.
PLAIN = {".glb": ["meshes/ensure_tangents=false", "meshes/generate_lods=false", "meshes/create_shadow_meshes=false"]}
PARAMS = {"rig/": PLAIN, "desk/": PLAIN}
RAW = {".glb", ".gltf", ".png", ".jpg", ".jpeg", ".webp", ".wav", ".ogg"}


def res_path(rel) -> Path:
    """Where a source (its path under assets_src/) stands under res://: desk/ at the root, the rest under assets/."""
    rel = Path(rel)
    return rel if rel.parts[0] == "desk" else Path("assets") / rel


def imports(stage: Path) -> list:
    """The .import files this tool may have made in a copy of game/."""
    return sorted(p for d in ("assets", "desk") for p in (stage / d).rglob("*.import"))


def read_uids(path: Path):
    d = path.read_bytes()
    n, = struct.unpack_from("<I", d, 0)
    o, out = 4, []
    for _ in range(n):
        uid, ln = struct.unpack_from("<qi", d, o)
        o += 12
        out.append((uid, d[o:o + ln].decode()))
        o += ln
    return out


def write_uids(path: Path, entries):
    b = struct.pack("<I", len(entries))
    for uid, p in entries:
        e = p.encode()
        b += struct.pack("<qi", uid, len(e)) + e
    path.write_bytes(b)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default=os.environ.get("GODOT", DEFAULT_GODOT))
    args = ap.parse_args()
    # A folder whose name starts with _ holds working files and raw packs, never sources (assets_src/_packs, rig/_work).
    sources = sorted(p for p in SRC.rglob("*") if p.is_file() and p.suffix.lower() in RAW
                     and not any(part.startswith("_") for part in p.relative_to(SRC).parts[:-1])) if SRC.is_dir() else []
    if not sources:
        print("no sources in assets_src/; nothing to import")
        return 0

    with tempfile.TemporaryDirectory(prefix="ashgrave-import-") as tmp:
        stage = Path(tmp) / "game"
        shutil.copytree(GAME, stage)
        for s in sources:
            dst = stage / res_path(s.relative_to(SRC))
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(s, dst)
        # Re-import the sources from scratch. Leaving their old .import files (and uids) in the stage makes
        # Godot log "Invalid UID"/"Unrecognized UID" and sometimes fail to open the old output, so a second
        # run after a source change failed. Other assets (e.g. assets/test) are left alone.
        stems = {(s.parent, s.stem) for s in sources}
        gone = set()
        for imp in imports(stage):
            name = imp.name[:-len(".import")]
            own = any(imp.parent == stage / res_path(s.relative_to(SRC)).parent and s.name == name for s in sources)
            ext = any(name.startswith(stem + "_") and imp.parent == stage / res_path((par / stem).relative_to(SRC)).parent for par, stem in stems)
            if own or ext:
                gone.add("res://" + imp.relative_to(stage).as_posix()[:-len(".import")])
                imp.unlink()
        for s in sources:
            rel = s.relative_to(SRC).as_posix()
            for pre, by_ext in PARAMS.items():
                if rel.startswith(pre) and s.suffix.lower() in by_ext:
                    importer = "scene" if s.suffix.lower() in (".glb", ".gltf") else "texture"
                    (stage / res_path(rel + ".import")).write_text(
                        '[remap]\n\nimporter="%s"\n\n[params]\n\n%s\n' % (importer, "\n".join(by_ext[s.suffix.lower()])))
        stage_cache = stage / ".godot" / "uid_cache.bin"
        write_uids(stage_cache, [e for e in read_uids(stage_cache) if e[1] not in gone])
        r = subprocess.run([args.godot, "--headless", "--path", str(stage), "--import"],
                           capture_output=True, text=True, timeout=600)
        log = r.stdout + r.stderr
        # The dummy headless renderer logs one harmless "texture_2d_get ... null" error per imported texture.
        bad = [l for l in log.splitlines()
               if re.search(r"ERROR|Failed|failed", l) and "texture_2d_get" not in l and "Parameter \"t\" is null" not in l]
        if r.returncode != 0 or bad:
            print(log)
            print("godot import failed")
            return 1
        if (stage / "project.godot").read_bytes() != (GAME / "project.godot").read_bytes():
            shutil.copy2(stage / "project.godot", ROOT / "project.godot.wanted")
            print("Godot wanted to change project.godot; wrote project.godot.wanted, game/project.godot untouched")

        # Every .import under assets/ in the stage (sources plus files the importer extracted, e.g. glb textures).
        copied = []
        for imp in imports(stage):
            rel = imp.relative_to(stage)
            text = imp.read_text()
            dests = re.search(r'dest_files=\[(.*?)\]', text).group(1)
            files = re.findall(r'"res://([^"]+)"', dests)
            out = GAME / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(imp, out)
            for f in files:
                (GAME / f).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(stage / f, GAME / f)
            copied.append((rel.as_posix(), files))

        # uid cache: keep every original entry; only res://assets/ entries come from the stage.
        cache = GAME / ".godot" / "uid_cache.bin"
        old = read_uids(cache)
        new = [(u, p) for u, p in read_uids(stage / ".godot" / "uid_cache.bin") if p.startswith("res://assets/")]
        # Assets imported earlier whose sources are not in assets_src/ now (it is git-ignored, so another
        # checkout has only some of them) keep their entries while their .import is still in game/; Godot
        # drops them from the stage's cache because their source file is missing there.
        fresh = {p for _, p in new}
        kept = [e for e in old if e[1].startswith("res://assets/") and e[1] not in fresh
                and (GAME / (e[1][len("res://"):] + ".import")).is_file()]
        merged = [e for e in old if not e[1].startswith("res://assets/")] + kept + new
        if merged != old:
            write_uids(cache, merged)
    for rel, files in copied:
        print(rel, "->", ", ".join(Path(f).name for f in files))
    print("imported %d file(s); uid cache has %d asset entries" % (len(copied), len(new)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
