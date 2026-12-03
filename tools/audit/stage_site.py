#!/usr/bin/env python3
"""Stage a copy of the site in a scratch folder with another engine and/or another pack, for the Stage 0
baselines and the Stage 1 option A engine test (docs/audit/PERF.md, docs/audit/ENGINE_UPGRADE.md).
The repo root is never touched.

    python3 tools/audit/stage_site.py OUT --engine=repo|DIR --pack=game|empty|mesh|FILE [--pack-version=4.5.2]

--engine: `repo` keeps the repo's engine (part0-2.wasm, index.js, worklets: stock 4.5.2). A DIR is an unpacked
  web_nothreads_release.zip (godot.js, godot.wasm, godot.audio*.worklet.js; tools/audit/get_templates.py makes one);
  its wasm is split into 15 MiB parts like the repo's, so index.html is used unchanged apart from the sizes and the pack name.
--pack: `game` packs game/ exactly as tools/build.py does (release pack). `empty` is a minimal project: project.godot with the
  game's display and rendering settings and a main scene holding one Node whose script prints the Godot monitors ("BASE ...")
  every 2 s. `mesh` is the same plus a Camera3D, a DirectionalLight3D with shadows and one BoxMesh. A FILE is used as is.
--with-tools: also copy tools/ into OUT (node_modules linked), so `node OUT/tools/check.js` runs the bots against the staged site.
--pack-version: the engine version written in the pack header (build.py writes 4.5.2; an engine reads packs of its own minor version or older, so give 4.4.1 when staging a 4.4.1 engine).
"""
import hashlib
import importlib.util
import re
import shutil
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
PART = 15 * 1024 * 1024

PROJECT = """config_version=5

[application]

config/name="Baseline"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.4", "Mobile")

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"

[rendering]

gl_compatibility/item_buffer_size=1024
renderer/rendering_method="mobile"
textures/vram_compression/import_etc2_astc=true
anti_aliasing/quality/msaa_3d=1
"""

MAIN_GD = """extends Node
## Baseline probe: prints the Godot monitors every 2 s (keys as soak_bot.gd's survey lines).
var _t := 0.0
var _d := [0, 0, 0]
var _n := 0

func _process(delta: float) -> void:
	_d[0] += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_d[1] += int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_d[2] += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_n += 1
	_t += delta
	if _t < 2.0:
		return
	_t = 0.0
	var m := func(x: int) -> int: return int(Performance.get_monitor(x))
	print("BASE engine=%s draw8=%d obj8=%d prim8=%d nc=%d oc=%d res=%d tex=%d buf=%d vid=%d static=%d fps=%d" % [
		Engine.get_version_info().string, _d[0] / _n, _d[1] / _n, _d[2] / _n, m.call(Performance.OBJECT_NODE_COUNT), m.call(Performance.OBJECT_COUNT),
		m.call(Performance.OBJECT_RESOURCE_COUNT), m.call(Performance.RENDER_TEXTURE_MEM_USED), m.call(Performance.RENDER_BUFFER_MEM_USED),
		m.call(Performance.RENDER_VIDEO_MEM_USED), m.call(Performance.MEMORY_STATIC), int(Engine.get_frames_per_second())])
	_d = [0, 0, 0]
	_n = 0
"""

EMPTY_TSCN = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[node name="Main" type="Node"]
script = ExtResource("1")
"""

MESH_TSCN = """[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[sub_resource type="BoxMesh" id="2"]

[node name="Main" type="Node3D"]
script = ExtResource("1")

[node name="Camera3D" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.94, 0.34, 0, -0.34, 0.94, 0, 1.2, 3)
current = true

[node name="Sun" type="DirectionalLight3D" parent="."]
transform = Transform3D(0.87, -0.25, 0.43, 0, 0.87, 0.5, -0.5, -0.43, 0.75, 0, 3, 0)
shadow_enabled = true

[node name="Box" type="MeshInstance3D" parent="."]
mesh = SubResource("2")
"""


def pack_bytes(files, version):
    """A Godot pack (format 2, as tools/build.py writes) of [(path, bytes)]."""
    files = sorted(files)
    names = [n.encode() + b"\0" * ((-len(n.encode()) % 4) or 4) for n, _ in files]
    dir_size = 4 + sum(4 + len(n) + 8 + 8 + 16 + 4 for n in names)
    base = 4 + 16 + 4 + 8 + 64 + dir_size
    base += -base % 16
    directory = struct.pack("<I", len(files))
    blob = b""
    for (_, data), name in zip(files, names):
        blob += b"\0" * (-len(blob) % 16)
        directory += struct.pack("<I", len(name)) + name + struct.pack("<QQ", len(blob), len(data)) + hashlib.md5(data).digest() + struct.pack("<I", 0)
        blob += data
    head = b"GDPC" + struct.pack("<4I", 2, *version) + struct.pack("<IQ", 0, base) + b"\0" * 64 + directory
    return head + b"\0" * (base - len(head)) + blob


def game_pack(version):
    spec = importlib.util.spec_from_file_location("ag_build", ROOT / "tools" / "build.py")
    b = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(b)
    b.GODOT_VERSION = version
    return b.build_pack()


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if not args:
        print(__doc__)
        return 2
    out = Path(args[0]).resolve()
    if ROOT in out.parents or out == ROOT:
        print("OUT must be outside the repository")
        return 2
    version = tuple(int(x) for x in opt.get("pack-version", "4.5.2").split("."))
    engine = opt.get("engine", "repo")
    kind = opt.get("pack", "game")
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)

    if engine == "repo":
        for f in ["part0.wasm", "part1.wasm", "part2.wasm", "index.js", "index.audio.worklet.js", "index.audio.position.worklet.js"]:
            shutil.copy(ROOT / f, out / f)
        wasm_size = sum((ROOT / f).stat().st_size for f in ["part0.wasm", "part1.wasm", "part2.wasm"])
    else:
        e = Path(engine)
        wasm = (e / "godot.wasm").read_bytes()
        parts = [wasm[i * PART:(i + 1) * PART] for i in range(3)]
        parts[2] = wasm[2 * PART:]
        for i, p in enumerate(parts):
            (out / ("part%d.wasm" % i)).write_bytes(p)
        wasm_size = len(wasm)
        shutil.copy(e / "godot.js", out / "index.js")
        shutil.copy(e / "godot.audio.worklet.js", out / "index.audio.worklet.js")
        shutil.copy(e / "godot.audio.position.worklet.js", out / "index.audio.position.worklet.js")
    shutil.copy(ROOT / "index.png", out / "index.png")

    if kind == "game":
        pack = game_pack(version)
    elif kind in ("empty", "mesh"):
        pack = pack_bytes([("project.godot", PROJECT.encode()), ("main.gd", MAIN_GD.encode()), (".godot/global_script_class_cache.cfg", b"list=[]\n"),
                           ("main.tscn", (EMPTY_TSCN if kind == "empty" else MESH_TSCN).encode())], version)
    else:
        pack = Path(kind).read_bytes()
    name = "game_%s.wasm" % hashlib.sha1(pack).hexdigest()[:10]
    (out / name).write_bytes(pack)
    html = (ROOT / "index.html").read_text()
    html = re.sub(r"game_[0-9a-f]{10}\.wasm", name, html)
    html = re.sub(r'"index\.pck":\d+', '"index.pck":%d' % len(pack), html)
    html = re.sub(r'"index\.wasm":\d+', '"index.wasm":%d' % wasm_size, html)
    (out / "index.html").write_text(html)
    if "--with-tools" in sys.argv:
        # A copy of tools/ beside the staged site, so `node OUT/tools/check.js` runs the bot suite against it
        # (check.js serves the folder above its own); node_modules is linked, not copied.
        shutil.copytree(ROOT / "tools", out / "tools", ignore=shutil.ignore_patterns("node_modules", "__pycache__", "audit"))
        if (ROOT / "tools" / "node_modules").exists():
            (out / "tools" / "node_modules").symlink_to((ROOT / "tools" / "node_modules").resolve())
    print("%s: engine %s, pack %s (%d bytes, header %s), wasm %d bytes" % (out, engine, kind, len(pack), ".".join(map(str, version)), wasm_size))
    return 0


if __name__ == "__main__":
    sys.exit(main())
