#!/usr/bin/env python3
"""Build scratch sites for the Stage 0 audit (docs/audit/MEMORY.md): the repo's own engine files plus a different pack.

    python3 tools/audit/site.py OUTDIR VARIANT [VARIANT...]
    python3 tools/audit/site.py OUTDIR all

OUTDIR is made outside the repo (it holds ~44 MB of engine copies per site, as symlinks). Each VARIANT becomes OUTDIR/VARIANT/ and is
served by tools/audit/lib.js. Nothing under game/ is touched and nothing here is committed. Variants:

  game      the release pack exactly as tools/build.py makes it (a check that this script packs the same bytes)
  bot       the release pack with scripts/soak_bot.gd replaced by tools/audit/audit_bot.gd (Perf attaches soak_bot.gd for `--soak=...`),
            so a run can stop at a duel, count scene contents and toggle shadows. Used for every measured cell of the matrix.
  empty     a pack of one 2-line project.godot and one empty text scene (a single Node): the engine on its own
  empty3d   the same defaults, plus a Camera3D, a procedural sky and one shadowed DirectionalLight3D: the cheapest 3D scene
  settings  empty3d's scene under this game's own project.godot (stretch mode, MSAA, 2D item buffer, ...) with no autoloads, no scripts
  tuned     the `settings` scene plus a 12-line script that does what the game does in code at start: MSAA off, the 3D render scale
            640 / shorter window side, the directional shadow atlas 1024 (tools: game/scripts/quality.gd). The cheapest 3D scene a
            game with these settings can be: a floor under "what the game adds"
  scripts   this game's project.godot with its two autoloads (Online, Perf) and every release script compiled by one loader scene,
            nothing built: the game at the moment before the world exists (prints AUDIT scripts_* with the engine's own clock)
"""
import hashlib
import importlib.util
import re
import struct
import sys
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
spec = importlib.util.spec_from_file_location("ag_build", ROOT / "tools" / "build.py")
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)
GAME = build.GAME


def pack_files(files: dict) -> bytes:
    """The same pack layout as tools/build.py build_pack (checked below), for an arbitrary {name: bytes} set."""
    items = sorted(files.items())
    names = [name.encode() + b"\0" * (build.pad(len(name.encode()), 4) or 4) for name, _ in items]
    dir_size = 4 + sum(4 + len(n) + 8 + 8 + 16 + 4 for n in names)
    header_size = 4 + 4 * 4 + 4 + 8 + 16 * 4
    base = header_size + dir_size
    base += build.pad(base, build.ALIGN)
    directory = struct.pack("<I", len(items))
    blob = b""
    for (_, data), name in zip(items, names):
        blob += b"\0" * build.pad(len(blob), build.ALIGN)
        directory += struct.pack("<I", len(name)) + name
        directory += struct.pack("<QQ", len(blob), len(data))
        directory += hashlib.md5(data).digest() + struct.pack("<I", 0)
        blob += data
    header = b"GDPC" + struct.pack("<4I", 2, *build.GODOT_VERSION)
    header += struct.pack("<IQ", 0, base) + b"\0" * 64
    head = header + directory
    return head + b"\0" * (base - len(head)) + blob


def release_files() -> dict:
    skip = build.look_test_only() | build.rig_paths()
    return {p.relative_to(GAME).as_posix(): p.read_bytes() for p in GAME.rglob("*") if p.is_file() and p.relative_to(GAME).as_posix() not in skip}


EMPTY_PROJECT = """config_version=5

[application]
config/name="Empty"
run/main_scene="res://empty.tscn"
config/features=PackedStringArray("4.4")
"""

EMPTY_SCENE = """[gd_scene format=3]

[node name="Empty" type="Node"]
"""

SCENE_3D = """[gd_scene load_steps=4 format=3]

[sub_resource type="ProceduralSkyMaterial" id="sky_mat"]

[sub_resource type="Sky" id="sky"]
sky_material = SubResource("sky_mat")

[sub_resource type="Environment" id="env"]
background_mode = 2
sky = SubResource("sky")

[node name="Root" type="Node3D"]

[node name="Camera3D" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 5)
current = true

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("env")

[node name="Sun" type="DirectionalLight3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.866, 0.5, 0, -0.5, 0.866, 0, 5, 0)
shadow_enabled = true
"""

TUNED_SCENE = SCENE_3D.replace('[gd_scene load_steps=4 format=3]\n', '[gd_scene load_steps=5 format=3]\n\n[ext_resource type="Script" path="res://tune.gd" id="1"]\n').replace('[node name="Root" type="Node3D"]\n', '[node name="Root" type="Node3D"]\nscript = ExtResource("1")\n')

TUNE_SCRIPT = """extends Node3D
## Audit only (tools/audit/site.py, variant `tuned`): the viewport settings game/scripts/quality.gd applies in the full level.
func _ready() -> void:
	var vp := get_viewport()
	var sz := DisplayServer.window_get_size()
	var px := float(mini(sz.x, sz.y))
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = clampf(clampf(640.0 / maxf(px, 1.0), 0.45, 1.0), 0.3, 1.0)
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	print("AUDIT tuned scale=%.3f window=%s" % [vp.scaling_3d_scale, str(sz)])


var _n := 0


func _process(_d: float) -> void:
	_n += 1
	if _n % 120 == 0 and _n >= 240:
		print("AUDIT tuned_monitors tex=%d vid=%d buf=%d draw=%d prim=%d nodes=%d" % [
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
			Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
"""

LOADER_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://loader.gd" id="1"]

[node name="Loader" type="Node3D"]
script = ExtResource("1")
"""

LOADER_SCRIPT = """extends Node3D
## Audit only (tools/audit/site.py, variant `scripts`): compile every script of the release pack, build nothing.
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	print("AUDIT scripts_start ticks=%d" % t0)
	var n := 0
	var dir := DirAccess.open("res://scripts")
	var files := dir.get_files()
	files.sort()
	for f in files:
		if f.ends_with(".gd"):
			load("res://scripts/" + f)
			n += 1
	var t1 := Time.get_ticks_msec()
	print("AUDIT scripts_loaded n=%d ms=%d ticks=%d" % [n, t1 - t0, t1])
"""


def project_without_autoload() -> bytes:
    text = (GAME / "project.godot").read_text()
    text = re.sub(r"\[autoload\]\n(?:.*\n)*?\n", "", text)
    text = re.sub(r'run/main_scene="[^"]*"', 'run/main_scene="res://empty3d.tscn"', text)
    assert "[autoload]" not in text
    return text.encode()


def variant_files(v: str) -> dict:
    if v in ("game", "bot"):
        f = release_files()
        if v == "bot":
            f["scripts/soak_bot.gd"] = (ROOT / "tools" / "audit" / "audit_bot.gd").read_bytes()
        return f
    if v == "empty":
        return {"project.godot": EMPTY_PROJECT.encode(), "empty.tscn": EMPTY_SCENE.encode()}
    if v == "empty3d":
        return {"project.godot": EMPTY_PROJECT.replace("empty.tscn", "empty3d.tscn").encode(), "empty3d.tscn": SCENE_3D.encode()}
    if v == "settings":
        return {"project.godot": project_without_autoload(), "empty3d.tscn": SCENE_3D.encode()}
    if v == "tuned":
        return {"project.godot": project_without_autoload(), "empty3d.tscn": TUNED_SCENE.encode(), "tune.gd": TUNE_SCRIPT.encode()}
    if v == "scripts":
        f = release_files()
        text = (GAME / "project.godot").read_text()
        text = re.sub(r'run/main_scene="[^"]*"', 'run/main_scene="res://loader.tscn"', text)
        f["project.godot"] = text.encode()
        f["loader.tscn"] = LOADER_SCENE.encode()
        f["loader.gd"] = LOADER_SCRIPT.encode()
        return f
    raise SystemExit(f"unknown variant {v}")


def make_site(out: Path, v: str) -> Path:
    dest = out / v
    dest.mkdir(parents=True, exist_ok=True)
    pack = pack_files(variant_files(v))
    name = "game_%s.wasm" % hashlib.sha1(pack).hexdigest()[:10]
    html = (ROOT / "index.html").read_text()
    cur = re.search(r"game_[0-9a-f]{10}\.wasm", html).group(0)
    html = html.replace(cur, name)
    html, n = re.subn(r'"index\.pck":\d+', '"index.pck":%d' % len(pack), html)
    assert n == 1
    for old in dest.glob("game_*.wasm"):
        old.unlink()
    (dest / name).write_bytes(pack)
    (dest / "index.html").write_text(html)
    for f in ["index.js", "index.png", "index.audio.worklet.js", "index.audio.position.worklet.js", "part0.wasm", "part1.wasm", "part2.wasm"]:
        link = dest / f
        if link.exists() or link.is_symlink():
            link.unlink()
        os.symlink(ROOT / f, link)
    print("%-8s %s  %9d bytes  %d files" % (v, name, len(pack), len(variant_files(v))))
    return dest


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    out = Path(sys.argv[1]).resolve()
    if str(out).startswith(str(ROOT) + os.sep):
        print("OUTDIR must be outside the repo")
        return 2
    names = ["game", "bot", "empty", "empty3d", "settings", "tuned", "scripts"] if sys.argv[2] == "all" else sys.argv[2:]
    if "game" in names or sys.argv[2] == "all":
        same = pack_files(release_files()) == build.build_pack()
        print("pack format check: %s" % ("identical to tools/build.py" if same else "DIFFERS from tools/build.py"))
        if not same:
            return 1
    for v in names:
        make_site(out, v)
    return 0


if __name__ == "__main__":
    sys.exit(main())
