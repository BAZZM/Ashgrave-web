#!/usr/bin/env python3
"""Pack KayKit characters for RigVisual (docs/RIG_PLAN.md R1): no clip or texture is loaded twice.

    python3 -I tools/pack_characters.py [--src DIR] [--out DIR] [--slot 256]

Reads the raw KayKit packs (default /home/claude/assets_src/kaykit, CC0, never committed) and writes
into assets_src/rig/ (git-ignored; tools/import_assets.py turns it into res://assets/rig/):

  <base>.glb   one per character: skeleton, the skinned body parts merged into two meshes ("Body" and
               "Head"), the gear meshes on their bone nodes; no animation, no image, no texture.
               UVs are moved into the character's slot of the shared atlas.
  anims.glb    the skeleton of Skeleton_Warrior (the superset of clip names) plus exactly the clips in
               CLIPS and no mesh: imported once, its AnimationLibrary is shared by every RigVisual.
  gear.glb     loose gear from other files (GEAR), each a plain mesh at the origin with its UVs in its
               texture's atlas slot: RigVisual hangs them on a bone at run time (Skeleton_Blade on handslot.r).
  atlas.png    one atlas for every character: each pack texture (1024 px) scaled to SLOT px into its slot, and Ashgrave's
               own swatch sheet (tools/make_gear.py writes it; run that first) in slot (1, 0). The alpha channel is a
               class mask, one class per swatch (8 x 4 swatches per slot; CLASS_CODES): 20 emissive, 60 skin, 120 cloth
               (takes the identity colour), 170 leather, 190 keep (the atlas colour), 210 bone, 235 mail, 255 plate
               (takes the metal tint). KayKit's swatches are classed by hand in SWATCH_CLASS (each sheet checked against
               the triangles that use it), anything not listed from its colour. Both shaders read it: the R2 shader
               knows four classes (face under 0.35, cloth to 0.6, metal over 0.9), the Cinderlight one all eight.

Every mesh also gets a second UV set: a box projection of the rest pose in model units (one tile per unit), which the
Cinderlight shader uses for the tiling detail grain so the grain does not swim when the figure moves (docs/FIDELITY.md 2.1).

Also strips the ground travel of root and hips from the dodges and the leap (NO_SIDEWAYS: the game moves the node itself).
Prints sizes. Needs numpy and Pillow.
"""
import argparse
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ADV = "KayKit-Character-Pack-Adventures-1.0/addons/kaykit_character_pack_adventures/Characters/gltf/"
SKE = "KayKit-Character-Pack-Skeletons-1.0/addons/kaykit_character_pack_skeletons/Characters/gltf/"

# Atlas slots (column, row). Slot 1,1 is the skeleton texture, shared by every skeleton.
TEXTURES = {
    "knight": (ADV + "knight_texture.png", (0, 0)),
    "ashgrave": ("_work/ashgrave_swatches.png", (1, 0)),  # Ashgrave's own sheet (make_gear.py), read from --out; no packed mesh used the Barbarian's
    "rogue": (ADV + "rogue_texture.png", (0, 1)),
    "skeleton": (SKE + "skeleton_texture.png", (1, 1)),
}
# base name -> (source file, texture, skinned parts merged into Body, part kept as Head)
BASES = {
    "knight": (ADV + "Knight.glb", "knight",
               ["Knight_Body", "Knight_ArmLeft", "Knight_ArmRight", "Knight_LegLeft", "Knight_LegRight"], "Knight_Head"),
    "skeleton_warrior": (SKE + "Skeleton_Warrior.glb", "skeleton",
                         ["Skeleton_Warrior_Body", "Skeleton_Warrior_ArmLeft", "Skeleton_Warrior_ArmRight",
                          "Skeleton_Warrior_LegLeft", "Skeleton_Warrior_LegRight", "Skeleton_Warrior_Cloak",
                          "Skeleton_Warrior_Jaw", "Skeleton_Warrior_Eyes"], "Skeleton_Warrior_Head"),
}
# The roll-out's bodies (docs/CHAR_PROOF.md section 6): one KayKit base per body type. These three have no sheet of their
# own in the atlas (it stays 256 px): every triangle is moved onto a swatch of Ashgrave's own sheet (REMAP), which keeps the
# gradient down each swatch and gives each a material class. Their KayKit gear (knives, axes, hats, capes) is left out: a
# Cinderlight figure wears Ashgrave's own.
BASES.update({
    "rogue": (ADV + "Rogue.glb", "rogue", ["Rogue_Body", "Rogue_ArmLeft", "Rogue_ArmRight", "Rogue_LegLeft", "Rogue_LegRight"], "Rogue_Head"),
    "barbarian": (ADV + "Barbarian.glb", "barbarian",
                  ["Barbarian_Body", "Barbarian_ArmLeft", "Barbarian_ArmRight", "Barbarian_LegLeft", "Barbarian_LegRight"], "Barbarian_Head"),
    "mage": (ADV + "Mage.glb", "mage", ["Mage_Body", "Mage_ArmLeft", "Mage_ArmRight", "Mage_LegLeft", "Mage_LegRight"], "Mage_Head"),
})
# (swatch column, row) of the KayKit sheet -> swatch of Ashgrave's sheet (tools/make_gear.py SWATCHES). Read off the
# triangles that use each swatch, 3 Dec 2026. Eyes go to skin: a villager's face is plain (docs/ART_BIBLE.md section 1).
REMAP = {
    "rogue": {(0, 0): "skin", (1, 0): "hair", (2, 0): "skin", (3, 0): "iron", (5, 0): "leather", (6, 0): "leather", (0, 1): "cloth_dk", (1, 1): "cloak",
              (7, 1): "leather", (5, 2): "leather", (3, 2): "strap"},
    "barbarian": {(0, 0): "skin", (1, 0): "hair", (2, 0): "skin", (3, 0): "iron", (6, 0): "leather", (7, 0): "fur", (0, 1): "cloth_dk", (1, 1): "cloth_dk",
                  (2, 1): "fur_tip", (7, 1): "linen", (7, 2): "linen", (3, 2): "strap"},
    "mage": {(0, 0): "skin", (1, 0): "hair", (2, 0): "skin", (3, 0): "linen", (4, 0): "linen", (5, 0): "leather", (0, 1): "cloth_dk", (1, 1): "cloak",
             (7, 1): "char", (0, 2): "linen", (2, 2): "linen", (7, 2): "skin", (3, 2): "strap"},
}
ANIM_SOURCE = SKE + "Skeleton_Warrior.glb"
# Exactly the clips of RIG_PLAN section 3 that the contract actions and locomotion use.
CLIPS = ["Idle", "Idle_Combat", "Walking_A", "Running_A", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop",
         "1H_Melee_Attack_Stab", "Blocking", "Block_Hit", "Hit_A", "Hit_B", "PickUp", "Death_A",
         "Dodge_Left", "Dodge_Right", "Taunt", "Cheer",
         # 6 Dec: the forward and back dodges (the overworld dash), the jump in three parts, Jamsheed's leap-and-slam,
         # the bow (aim, shoot), the thrown knife, and the two casts (a bolt from the hand, a raised ward).
         "Dodge_Forward", "Dodge_Backward", "Jump_Start", "Jump_Idle", "Jump_Land", "1H_Melee_Attack_Jump_Chop",
         "2H_Ranged_Aiming", "2H_Ranged_Shoot", "Throw", "Spellcast_Shoot", "Spellcast_Raise"]
# Clips whose root and hips travel along the ground is taken out: the game moves the node itself (the duel's side
# step, the overworld dash, Jamsheed's leap), so the body must stay over it. Height (the leap's arc) is kept.
NO_SIDEWAYS = {"Dodge_Left", "Dodge_Right", "Dodge_Forward", "Dodge_Backward", "1H_Melee_Attack_Jump_Chop"}
# Loose gear (.gltf with its .bin): name -> (source, texture slot).
ADV_ASSETS = ADV.replace("Characters/gltf/", "Assets/gltf/")
GEAR = {"Skeleton_Blade": (SKE.replace("Characters/gltf/", "Assets/gltf/") + "Skeleton_Blade.gltf", "skeleton"),
        "Dagger": (ADV_ASSETS + "dagger.gltf", "rogue"),  # twin_fangs, frostbite_pair (docs/RIG_PLAN.md section 2: Knife)
        "Crossbow": (ADV_ASSETS + "crossbow_2handed.gltf", "rogue")}  # the Hunter's Crossbow on the back
CLASS_CODES = {"emissive": 20, "skin": 60, "cloth": 120, "leather": 170, "keep": 190, "bone": 210, "mail": 235, "plate": 255}
CLASS_FACE, CLASS_CLOTH, CLASS_KEEP, CLASS_METAL = CLASS_CODES["skin"], CLASS_CODES["cloth"], CLASS_CODES["keep"], CLASS_CODES["plate"]
# (texture, swatch column, swatch row) -> class. Read off the triangles that use each swatch (3 Dec 2026):
# knight: head 0,0 skin, 1,0 hair and brows, 2,0 eyes; plates 3,0 4,0 7,0; mail 2,1 and 7,1 (the dark steel of the legs and
# skirt); leather 5,0 6,0 5,1; the red tabard and cape 0,1 and 2,2, the white trim 1,1; sword and shield steel 3,1; gold 4,1;
# 6,1 is the shields' face (it takes the identity colour, as the code hero's blue shield did).
# skeleton: bone 1,1; armour 3,0 4,0 3,1; leather and wraps 6,0 7,0 6,2; the cloak 2,2; the eyes 7,3.
SWATCH_CLASS = {
    "knight": {(0, 0): "skin", (1, 0): "skin", (2, 0): "keep", (3, 0): "plate", (4, 0): "plate", (5, 0): "leather", (6, 0): "leather", (7, 0): "plate",
               (0, 1): "cloth", (1, 1): "cloth", (2, 1): "mail", (3, 1): "plate", (4, 1): "plate", (5, 1): "leather", (6, 1): "cloth", (7, 1): "mail",
               (2, 2): "cloth"},
    "skeleton": {(1, 1): "bone", (3, 0): "plate", (4, 0): "plate", (3, 1): "plate", (6, 0): "leather", (7, 0): "leather", (6, 2): "leather",
                 (2, 0): "keep", (2, 2): "cloth", (7, 3): "emissive"},
}

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    d = Path(path).read_bytes()
    jl, = struct.unpack_from("<I", d, 12)
    j = json.loads(d[20:20 + jl])
    bl, = struct.unpack_from("<I", d, 20 + jl)
    return j, d[28 + jl:28 + jl + bl]


def acc(j, b, i):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    n = NC[a["type"]]
    dt = np.dtype(CT[a["componentType"]])
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    if stride and stride != n * dt.itemsize:
        rows = [np.frombuffer(b, dt, n, off + k * stride) for k in range(a["count"])]
        arr = np.array(rows)
    else:
        arr = np.frombuffer(b, dt, a["count"] * n, off).reshape(a["count"], n).copy()
    return arr, a


class Out:
    """Collects accessors into one binary chunk and writes a .glb."""

    def __init__(self):
        self.bin = bytearray()
        self.views = []
        self.accs = []

    def add(self, arr, typ, ctype, target=None, minmax=False, normalized=False):
        arr = np.ascontiguousarray(arr.astype(CT[ctype]))
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": arr.nbytes}
        if target:
            v["target"] = target
        self.bin += arr.tobytes()
        self.views.append(v)
        a = {"bufferView": len(self.views) - 1, "componentType": ctype, "count": int(arr.shape[0]), "type": typ}
        if normalized:
            a["normalized"] = True
        if minmax:
            a["min"] = [float(x) for x in arr.min(0)]
            a["max"] = [float(x) for x in arr.max(0)]
        self.accs.append(a)
        return len(self.accs) - 1

    def copy(self, j, b, i, target=None):
        arr, a = acc(j, b, i)
        return self.add(arr, a["type"], a["componentType"], target, "min" in a, a.get("normalized", False))

    def write(self, j, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        j["buffers"] = [{"byteLength": len(self.bin)}]
        j["bufferViews"] = self.views
        j["accessors"] = self.accs
        js = json.dumps(j, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        body = struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(self.bin)) + b"BIN\0" + bytes(self.bin)
        Path(path).write_bytes(b"glTF" + struct.pack("<II", 2, 12 + len(body)) + body)


def slot_uv(uv, slot, cols=2, rows=2):
    # glTF UV origin is the image's top-left, as is the atlas's.
    return np.stack([(uv[:, 0] + slot[0]) / cols, (uv[:, 1] + slot[1]) / rows], 1)


def box_uv(pos, nor):
    """A box projection: each vertex takes the two position axes across its normal's main axis (model units)."""
    ax = np.argmax(np.abs(nor), axis=1)
    return np.where((ax == 0)[:, None], pos[:, [2, 1]], np.where((ax == 1)[:, None], pos[:, [0, 2]], pos[:, [0, 1]])).astype(np.float32)


def remap_uv(uv, table, name):
    """UVs on a KayKit sheet (8 x 4 swatches) -> the same height within the mapped swatch of Ashgrave's own sheet."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))  # under python -I the script folder is not on the path
    from make_gear import SW, SLOT  # make_gear imports this module: import late
    col = np.clip((uv[:, 0] * 8).astype(int), 0, 7)
    row = np.clip((uv[:, 1] * 4).astype(int), 0, 3)
    t = np.clip(uv[:, 1] * 4 - row, 0.0, 1.0)
    out = np.zeros_like(uv, dtype=np.float32)
    for c, r in sorted(set(zip(col.tolist(), row.tolist()))):
        if (c, r) not in table:
            raise SystemExit("%s: swatch %s is used and has no entry in REMAP" % (name, (c, r)))
        i = SW[table[(c, r)]]
        m = (col == c) & (row == r)
        out[m, 0] = ((i % 8 + 0.5) / 8.0 + SLOT[0]) / 2.0
        out[m, 1] = ((i // 8 + 0.12 + 0.76 * t[m]) / 4.0 + SLOT[1]) / 2.0
    return out


def pack_base(src, name, tex, body_parts, head_part, out_path):
    j, b = read_glb(src)
    table = REMAP.get(name)
    slot = None if table else TEXTURES[tex][1]
    o = Out()
    by_name = {n.get("name"): i for i, n in enumerate(j["nodes"])}
    new_meshes = []
    mesh_map = {}

    def prim_arrays(mi):
        p = j["meshes"][mi]["primitives"][0]
        out = {k: acc(j, b, v)[0] for k, v in p["attributes"].items()}
        return out, acc(j, b, p["indices"])[0].reshape(-1)

    def emit(arrays, idx, name_):
        attrs = {}
        attrs["POSITION"] = o.add(arrays["POSITION"], "VEC3", 5126, 34962, True)
        attrs["NORMAL"] = o.add(arrays["NORMAL"], "VEC3", 5126, 34962)
        uv0 = remap_uv(arrays["TEXCOORD_0"], table, name) if table else slot_uv(arrays["TEXCOORD_0"], slot)
        attrs["TEXCOORD_0"] = o.add(uv0, "VEC2", 5126, 34962)
        attrs["TEXCOORD_1"] = o.add(box_uv(arrays["POSITION"], arrays["NORMAL"]), "VEC2", 5126, 34962)
        if "JOINTS_0" in arrays:
            attrs["JOINTS_0"] = o.add(arrays["JOINTS_0"], "VEC4", 5123, 34962)
            attrs["WEIGHTS_0"] = o.add(arrays["WEIGHTS_0"], "VEC4", 5126, 34962)
        ii = o.add(idx.reshape(-1, 1), "SCALAR", 5125 if idx.max() > 65535 else 5123, 34963)
        new_meshes.append({"name": name_, "primitives": [{"attributes": attrs, "indices": ii, "material": 0}]})
        return len(new_meshes) - 1

    # Merge the skinned body parts (same skin, same material) into one primitive.
    merged, idxs, base_v = {}, [], 0
    for part in body_parts:
        arrays, idx = prim_arrays(j["nodes"][by_name[part]]["mesh"])
        for k in ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0"):
            merged.setdefault(k, []).append(arrays[k].astype(np.float32) if k != "JOINTS_0" else arrays[k].astype(np.uint16))
        idxs.append(idx.astype(np.uint32) + base_v)
        base_v += arrays["POSITION"].shape[0]
    body = emit({k: np.concatenate(v) for k, v in merged.items()}, np.concatenate(idxs), "Body")
    head_arr, head_idx = prim_arrays(j["nodes"][by_name[head_part]]["mesh"])
    head = emit(head_arr, head_idx, "Head")

    # Rigid gear (children of bone nodes): one mesh each, UVs moved to the slot.
    for i, n in enumerate(j["nodes"]):
        if "mesh" in n and "skin" not in n and not table:
            arrays, idx = prim_arrays(n["mesh"])
            mesh_map[i] = emit(arrays, idx, n["name"])

    nodes = []
    for i, n in enumerate(j["nodes"]):
        n = dict(n)
        if "mesh" in n:
            if "skin" in n:
                if n["name"] in body_parts[1:]:
                    n.pop("mesh")
                    n.pop("skin")
                else:
                    n["mesh"] = body if n["name"] == body_parts[0] else head
                    n["name"] = "Body" if n["name"] == body_parts[0] else "Head"
            elif i in mesh_map:
                n["mesh"] = mesh_map[i]
            else:
                n.pop("mesh")  # a remapped base carries no KayKit gear
        nodes.append(n)
    # The emptied part nodes stay as empty children of Rig, so node indices (skin joints, scene) stay valid.
    skins = []
    for s in j["skins"]:
        s = dict(s)
        s["inverseBindMatrices"] = o.copy(j, b, s["inverseBindMatrices"])
        skins.append(s)
    nj = {"asset": {"version": "2.0", "generator": "ashgrave pack_characters.py"}, "scene": 0,
          "scenes": j["scenes"], "nodes": nodes, "meshes": new_meshes, "skins": skins,
          "materials": [{"name": "kaykit_shared", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6}}]}
    o.write(nj, out_path)
    return len(new_meshes)


def pack_gear(src, out_path):
    o = Out()
    meshes, nodes = [], []
    for name, (path, tex) in GEAR.items():
        f = Path(src) / path
        j = json.loads(f.read_text())
        b = (f.parent / j["buffers"][0]["uri"]).read_bytes()
        p = j["meshes"][j["nodes"][0]["mesh"]]["primitives"][0]
        a = {k: acc(j, b, v)[0] for k, v in p["attributes"].items()}
        idx = acc(j, b, p["indices"])[0].reshape(-1, 1)
        attrs = {"POSITION": o.add(a["POSITION"], "VEC3", 5126, 34962, True),
                 "NORMAL": o.add(a["NORMAL"], "VEC3", 5126, 34962),
                 "TEXCOORD_0": o.add(slot_uv(a["TEXCOORD_0"], TEXTURES[tex][1]), "VEC2", 5126, 34962),
                 "TEXCOORD_1": o.add(box_uv(a["POSITION"], a["NORMAL"]), "VEC2", 5126, 34962)}
        ii = o.add(idx, "SCALAR", 5125 if idx.max() > 65535 else 5123, 34963)
        meshes.append({"name": name, "primitives": [{"attributes": attrs, "indices": ii, "material": 0}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
    nj = {"asset": {"version": "2.0", "generator": "ashgrave pack_characters.py"}, "scene": 0,
          "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
          "materials": [{"name": "kaykit_shared", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6}}]}
    o.write(nj, out_path)
    return len(meshes)


def pack_anims(src, out_path):
    j, b = read_glb(src)
    o = Out()
    by = {a["name"]: a for a in j["animations"]}
    miss = [c for c in CLIPS if c not in by]
    if miss:
        raise SystemExit("clips missing from %s: %s" % (src, miss))
    travel = {i for i, n in enumerate(j["nodes"]) if n.get("name") in ("root", "hips")}
    anims = []
    for c in CLIPS:
        a = by[c]
        cache = {}
        samplers = []
        for s in a["samplers"]:
            if s["input"] not in cache:
                cache[s["input"]] = o.copy(j, b, s["input"])
            samplers.append({"input": cache[s["input"]], "interpolation": s.get("interpolation", "LINEAR"),
                             "output": None, "_out": s["output"]})
        for ch in a["channels"]:
            s = samplers[ch["sampler"]]
            arr, meta = acc(j, b, s["_out"])
            if c in NO_SIDEWAYS and ch["target"].get("node") in travel and ch["target"]["path"] == "translation":
                arr = arr.copy()
                arr[:, 0] = arr[0, 0]
                arr[:, 2] = arr[0, 2]
            s["output"] = o.add(arr, meta["type"], meta["componentType"])
        for s in samplers:
            s.pop("_out")
        anims.append({"name": c, "samplers": samplers, "channels": a["channels"]})
    # Keep every node (the skeleton) but no mesh: the skin alone makes Godot build the Skeleton3D.
    nodes = []
    for n in j["nodes"]:
        n = dict(n)
        n.pop("mesh", None)
        n.pop("skin", None)
        nodes.append(n)
    skins = []
    for s in j["skins"]:
        s = dict(s)
        s["inverseBindMatrices"] = o.copy(j, b, s["inverseBindMatrices"])
        skins.append(s)
    # Godot only builds a Skeleton3D for a skin that some mesh uses: keep one degenerate skinned triangle.
    first_joint = skins[0]["joints"][0]
    tri = {"POSITION": o.add(np.zeros((3, 3), np.float32), "VEC3", 5126, 34962, True),
           "JOINTS_0": o.add(np.zeros((3, 4), np.uint16), "VEC4", 5123, 34962),
           "WEIGHTS_0": o.add(np.tile(np.array([[1, 0, 0, 0]], np.float32), (3, 1)), "VEC4", 5126, 34962)}
    nodes.append({"name": "AnimAnchor", "mesh": 0, "skin": 0})
    rig = next(i for i, n in enumerate(nodes) if n.get("name") == "Rig")
    nodes[rig]["children"] = [c for c in nodes[rig].get("children", []) if "mesh" not in j["nodes"][c]] + [len(nodes) - 1]
    nj = {"asset": {"version": "2.0", "generator": "ashgrave pack_characters.py"}, "scene": 0,
          "scenes": j["scenes"], "nodes": nodes, "skins": skins, "animations": anims,
          "meshes": [{"name": "AnimAnchor", "primitives": [{"attributes": tri}]}]}
    o.write(nj, out_path)
    return len(anims)


def classify(name, im):
    """Class per swatch (row-major 4 x 8 array of alpha codes) from the mean colour of the 1024 px texture."""
    a = np.asarray(im.convert("RGB"), np.float32) / 255.0
    h, w = a.shape[0] // 4, a.shape[1] // 8
    out = np.full((4, 8), CLASS_KEEP, np.uint8)
    for r in range(4):
        for c in range(8):
            m = a[r * h:(r + 1) * h, c * w:(c + 1) * w].reshape(-1, 3).mean(0)
            hi, lo = m.max(), m.min()
            sat = (hi - lo) / max(hi, 1e-3)
            lum = float(m @ np.array([0.2126, 0.7152, 0.0722]))
            hue = np.degrees(np.arctan2(np.sqrt(3) * (m[1] - m[2]), 2 * m[0] - m[1] - m[2])) % 360
            if name == "skeleton":
                k = CLASS_KEEP
            elif sat < 0.25 and lum > 0.1:
                k = CLASS_METAL
            elif sat > 0.6 and (hue < 8 or hue > 340):  # red only: brown leather (hue 14-18) keeps its colour
                k = CLASS_CLOTH
            else:
                k = CLASS_KEEP
            by_hand = SWATCH_CLASS.get(name, {}).get((c, r))
            out[r, c] = CLASS_CODES[by_hand] if by_hand else k
    return out


def pack_atlas(src, out_path, slot_px):
    atlas = Image.new("RGBA", (slot_px * 2, slot_px * 2), (0, 0, 0, 255))
    for name, (path, (cx, cy)) in TEXTURES.items():
        if name == "ashgrave":
            # Ashgrave's own sheet comes with its classes in the alpha (tools/make_gear.py).
            own = Path(out_path).parent / path
            if not own.is_file():
                raise SystemExit("%s is missing: run tools/make_gear.py first" % own)
            im = Image.open(own).convert("RGBA")
            if im.size != (slot_px, slot_px):
                im = im.resize((slot_px, slot_px), Image.NEAREST)
            atlas.paste(im, (cx * slot_px, cy * slot_px))
            continue
        full = Image.open(Path(src) / path).convert("RGBA")
        im = full.resize((slot_px, slot_px), Image.LANCZOS)
        cls = classify(name, full)
        alpha = np.kron(cls, np.ones((slot_px // 4, slot_px // 8), np.uint8))
        im.putalpha(Image.fromarray(alpha))
        atlas.paste(im, (cx * slot_px, cy * slot_px))
        print("  %-10s classes (rows of 8 swatches; %s): %s" % (name, " ".join("%d %s" % (v, k) for k, v in CLASS_CODES.items()), " | ".join(" ".join("%3d" % v for v in row) for row in cls)))
    atlas.save(out_path, optimize=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="/home/claude/assets_src/kaykit")
    ap.add_argument("--out", default=str(ROOT / "assets_src" / "rig"))
    ap.add_argument("--slot", type=int, default=128, help="pixels per character texture in the atlas (128: the whole atlas is 256 px, 0.26 MB, the plan's budget)")
    ap.add_argument("--bases", default="knight,skeleton_warrior,rogue,barbarian,mage")
    ap.add_argument("--anims-only", action="store_true", help="write anims.glb alone (bodies and atlas untouched)")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    src = Path(args.src)
    if args.anims_only:
        n = pack_anims(src / ANIM_SOURCE, out / "anims.glb")
        print("%-22s %8d B  %d clips" % ("anims.glb", (out / "anims.glb").stat().st_size, n))
        return 0
    for name in args.bases.split(","):
        f, tex, body, head = BASES[name]
        n = pack_base(src / f, name, tex, body, head, out / (name + ".glb"))
        print("%-22s %8d B  %d meshes, no clips, no image  (raw %d B)" % (name + ".glb", (out / (name + ".glb")).stat().st_size, n, (src / f).stat().st_size))
    n = pack_anims(src / ANIM_SOURCE, out / "anims.glb")
    print("%-22s %8d B  %d clips" % ("anims.glb", (out / "anims.glb").stat().st_size, n))
    # gear.glb (GEAR: KayKit's Skeleton_Blade, Dagger and Crossbow) was worn only by the R1/R2 rig look, dropped with
    # Build 22: it is no longer written (pack_gear is kept for whoever needs a loose KayKit piece again).
    pack_atlas(src, out / "atlas.png", args.slot)
    print("%-22s %8d B  %dx%d" % ("atlas.png", (out / "atlas.png").stat().st_size, args.slot * 2, args.slot * 2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
