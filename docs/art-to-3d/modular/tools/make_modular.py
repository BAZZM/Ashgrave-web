"""The heir as a MODULAR character: one base body with build shape keys, and the outfit as separate skinned pieces
by slot, all on the same KayKit skeleton. Headless Blender 5.x:

    blender -b --factory-startup -P make_modular.py -- BASE_SLIM.glb MAKE_HEIR_CLOTHES.py OUT_DIR QC_DIR

It runs ../../heirclothes/tools/make_heir_clothes.py up to the point where that script fuses everything into one
mesh, and takes over from there:
  body.glb         the slimmed body, every face kept, 41 KayKit bones, shape keys, one material per hide region
  <slot>_<name>.glb one per piece, same bones and rest pose, plus only the cloth chain bones that piece uses
  body_regions.json which body faces each region holds, and which regions each slot hides
  manifest.json     per piece: slot, layer, file, tris, bones, chains, materials, hides, shape keys, licence
QC assemblies (body with covered regions removed + pieces) go to QC_DIR for render_clips.py.

Shape keys (morph targets; mesh deltas only, bones untouched, height and joints fixed in every key):
  bulk, lean, broad, thick_arms, heavy, narrow_waist
A piece gets the same keys by transfer: each vertex takes the interpolated delta of the nearest body surface point
(nearest face, barycentric); rigid pieces (one bone, 100%) take one mean translation so they keep their shape.
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

a = sys.argv[sys.argv.index("--") + 1:]
BODY_GLB, CLOTHES_PY, OUT, QC = (os.path.abspath(p) for p in a[:4])
os.makedirs(OUT, exist_ok=True)
os.makedirs(QC, exist_ok=True)
log = lambda s: print("[mod]", s, flush=True)
LICENCE = ("Own work (procedural geometry, docs/art-to-3d/heirclothes/tools/make_heir_clothes.py and this script) "
           "over the CC0 Quaternius UAL mannequin body on the CC0 KayKit skeleton")

# ---------------------------------------------------------------- run the clothes script up to its fuse step
src = open(CLOTHES_PY, encoding="utf-8").read()
cut = src.index("# ---------------------------------------------------------------- body: keep only the face")
sys.argv = [sys.argv[0], "--", BODY_GLB, os.path.join(QC, "_unused.glb"), os.path.join(QC, "_unused.json")]
ns = {"__name__": "heir_clothes", "__file__": CLOTHES_PY}
exec(compile(src[:cut], CLOTHES_PY, "exec"), ns)
A, M, P, VW, GN, cls, FDOM = (ns[k] for k in ("A", "M", "P", "VW", "GN", "cls", "FDOM"))
NRM, FC, MAT, MNAMES, BV = ns["NRM"], ns["FC"], ns["MAT"], ns["MNAMES"], ns["BV"]
BODY_BVH, BODY_POLYS, shell, grid_obj = ns["BODY_BVH"], ns["BODY_POLYS"], ns["shell"], ns["grid_obj"]
gi = {n: i for i, n in enumerate(GN)}
sc = bpy.context.scene
nV, nF = len(P), len(cls)
KAYKIT = list(ns["KAYKIT_BONES"])
obj = lambda n: bpy.data.objects[n]

# ---------------------------------------------------------------- chain bones + their weights (as the clothes script)
bpy.context.view_layer.objects.active = A
bpy.ops.object.mode_set(mode="EDIT")
eb = A.data.edit_bones
for n, h, t, par in ns["CHAINS"]:
    b = eb.new(n)
    b.head, b.tail, b.roll, b.parent, b.use_connect = h, t, 0.0, eb[par], False
bpy.ops.object.mode_set(mode="OBJECT")
for o, ws in ns["CH_W"]:
    for k, w in ws.items():
        g = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
        for vi in np.nonzero(w > 0.003)[0]:
            g.add([int(vi)], float(w[vi]), "REPLACE")
CHAIN_NAMES = [c[0] for c in ns["CHAINS"]]

# ---------------------------------------------------------------- body regions
ARM = ("upperarm", "lowerarm", "wrist")


def region_of(i):
    c = cls[i]
    return {"hood": "head_top", "face": "face_upper", "mask": "face_lower", "cowl": "neck", "glove": "hands",
            "wrap": "forearms", "trousers": "legs", "boot": "feet", "toecap": "feet"}.get(c) or \
        ("upper_arms" if FDOM[i].startswith(ARM) else "torso")


REGION = [region_of(i) for i in range(nF)]
REGIONS = ["head_top", "face_upper", "face_lower", "neck", "torso", "upper_arms", "forearms", "hands", "legs", "feet"]
assert set(REGION) <= set(REGIONS), set(REGION) - set(REGIONS)

# ---------------------------------------------------------------- shape keys on the body
SEG = {"hips": ("hips", "spine"), "spine": ("spine", "chest"), "chest": ("chest", "head")}
for s_ in "lr":
    SEG.update({f"upperarm.{s_}": (f"upperarm.{s_}", f"lowerarm.{s_}"), f"lowerarm.{s_}": (f"lowerarm.{s_}", f"wrist.{s_}"),
                f"wrist.{s_}": (f"wrist.{s_}", f"hand.{s_}"), f"upperleg.{s_}": (f"upperleg.{s_}", f"lowerleg.{s_}"),
                f"lowerleg.{s_}": (f"lowerleg.{s_}", f"foot.{s_}")})


def radial(bone):
    """Each body vertex's offset from the bone's segment, perpendicular to it (so scaling it never moves a joint)."""
    a_, b_ = (np.array(BV[n][:]) for n in SEG[bone])
    if bone in ("hips", "spine", "chest"):  # the trunk: a vertical axis through the spine, so z (height) stays
        r = P.copy(); r[:, 0] -= a_[0]; r[:, 1] -= a_[1]; r[:, 2] = 0.0
        return r
    d = b_ - a_
    t = np.clip((P - a_) @ d / (d @ d), 0, 1)
    return P - (a_ + t[:, None] * d)


RAD = {b: radial(b) for b in SEG}


def girth(scale):
    """scale: {bone-stem: fraction}; stems without a side apply to both sides."""
    D = np.zeros_like(P)
    for b in SEG:
        stem = b.split(".")[0]
        k = scale.get(b, scale.get(stem, 0.0))
        if k:
            D += VW[:, gi[b]][:, None] * k * RAD[b]
    return D


trunk = np.clip(VW[:, gi["chest"]] + VW[:, gi["spine"]] + VW[:, gi["hips"]], 0, 1)
neck = VW[:, gi["head"]] * np.clip((1.585 - P[:, 2]) / 0.04, 0, 1)
KEYS = {}
KEYS["bulk"] = girth({"hips": 0.06, "spine": 0.10, "chest": 0.12, "upperarm": 0.12, "lowerarm": 0.10, "wrist": 0.05,
                      "upperleg": 0.10, "lowerleg": 0.08})
KEYS["lean"] = girth({"hips": -0.05, "spine": -0.10, "chest": -0.04, "upperarm": -0.10, "lowerarm": -0.10,
                      "wrist": -0.05, "upperleg": -0.10, "lowerleg": -0.08})
D = np.zeros_like(P)  # broad: chest and shoulders 10% wider, from the lower ribs up
up = np.clip((P[:, 2] - 1.12) / 0.15, 0, 1)
D[:, 0] = P[:, 0] * 0.10 * np.clip(VW[:, gi["chest"]] + VW[:, gi["spine"]], 0, 1) * up
KEYS["broad"] = D
KEYS["thick_arms"] = girth({"upperarm": 0.12, "lowerarm": 0.12, "wrist": 0.06})
D = np.zeros_like(P)  # heavy: torso depth +10% (about the spine), and a thicker neck
yc = float(BV["spine"].y)
D[:, 1] = (P[:, 1] - yc) * 0.10 * trunk
D[:, 0] += P[:, 0] * 0.10 * neck
D[:, 1] += (P[:, 1] - float(BV["head"].y)) * 0.10 * neck
KEYS["heavy"] = D
D = np.zeros_like(P)  # narrow_waist: -10% round the waist, peaking at z 1.10
f = np.clip(1 - np.abs(P[:, 2] - 1.10) / 0.14, 0, 1) * np.clip(VW[:, gi["spine"]] + VW[:, gi["hips"]] + VW[:, gi["chest"]], 0, 1)
D[:, 0] = -0.10 * P[:, 0] * f
D[:, 1] = -0.10 * (P[:, 1] - yc) * f
KEYS["narrow_waist"] = D
KEY_GAIN = 2.2  # v3: the brief's 10-12% read too subtly in a game camera; 2.2x (bulk ~+26% girth). Joints/height fixed
for k in KEYS:
    KEYS[k] = KEYS[k] * KEY_GAIN
KEY_NAMES = list(KEYS)
key_stats = {k: {"max_move_m": round(float(np.linalg.norm(d, axis=1).max()), 4),
                 "max_z_move_m": round(float(np.abs(d[:, 2]).max()), 4)} for k, d in KEYS.items()}
log(f"keys {key_stats}")


def add_keys(o, deltas):
    o.shape_key_add(name="Basis", from_mix=False)
    base = np.array([v.co[:] for v in o.data.vertices])
    for k in KEY_NAMES:
        kb = o.shape_key_add(name=k, from_mix=False)
        kb.data.foreach_set("co", (base + deltas[k]).ravel())
        kb.value = 0.0


# ---------------------------------------------------------------- transfer to garments
RIGID_BONE = {}


def rigid_bone(o):
    bones = set()
    for v in o.data.vertices:
        for e in v.groups:
            if e.weight > 1e-3:
                bones.add(o.vertex_groups[e.group].name)
    return next(iter(bones)) if len(bones) == 1 else None


def transfer(o):
    co = np.array([v.co[:] for v in o.data.vertices])
    out = {k: np.zeros_like(co) for k in KEY_NAMES}
    for i, c_ in enumerate(co):
        loc, _, fi, _ = BODY_BVH.find_nearest(Vector(c_))
        vs = BODY_POLYS[fi]
        w = poly_3d_calc([Vector(P[v]) for v in vs], loc)
        for k in KEY_NAMES:
            out[k][i] = sum(wi * KEYS[k][v] for wi, v in zip(w, vs))
    rb = rigid_bone(o)
    if rb:  # steel keeps its shape: one translation plus one uniform scale about its centre (least squares fit)
        c0 = co.mean(0)
        r = co - c0
        rr = float((r * r).sum()) or 1.0
        for k in KEY_NAMES:
            t = out[k].mean(0)
            s_ = float((r * (out[k] - t)).sum()) / rr
            out[k][:] = t + s_ * r
    return out, rb


# ---------------------------------------------------------------- gloves under 600 tris
def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def decimate(o, target, planar=False):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    m = o.modifiers.new("dec", "DECIMATE")
    if planar:
        m.decimate_type, m.angle_limit = "DISSOLVE", math.radians(planar)
    else:
        m.ratio = target / max(tri_count(o), 1)
    bpy.ops.object.modifier_apply(modifier=m.name)


g = obj("gloves")
before = tri_count(g)
decimate(g, 520)
log(f"gloves {before} -> {tri_count(g)} tris")
gloves_tris = (before, tri_count(g))


# ---------------------------------------------------------------- split the shirt into torso and sleeves
def split(o, name, pred):
    """Faces of o whose dominant bone satisfies pred move to a new object `name` (weights kept)."""
    o2 = o.copy(); o2.data = o.data.copy(); o2.name = name; o2.data.name = name
    sc.collection.objects.link(o2)
    for ob, keep in ((o, False), (o2, True)):
        bm_ = bmesh.new(); bm_.from_mesh(ob.data)
        dl = bm_.verts.layers.deform.active
        kill = []
        for f_ in bm_.faces:
            w = {}
            for v in f_.verts:
                for gidx, wt in v[dl].items():
                    w[gidx] = w.get(gidx, 0) + wt
            dom = ob.vertex_groups[max(w, key=w.get)].name if w else ""
            if pred(dom) != keep:
                kill.append(f_)
        bmesh.ops.delete(bm_, geom=kill, context="FACES")
        bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if not v.link_faces], context="VERTS")
        bm_.to_mesh(ob.data); bm_.free()
    return o2


split(obj("shirt"), "sleeves", lambda d: d.startswith(ARM))

# ---------------------------------------------------------------- swap-test pieces
torso_faces = [i for i in range(nF) if REGION[i] == "torso"]
plate = shell("plate", torso_faces, 0.030, "steel", smooth=14, clear=0.026)
decimate(plate, 0, planar=12)
for p_ in plate.data.polygons:
    p_.use_smooth = False


def helm_push(co, s_):
    if co.y > 0.0 and co.z < 1.72:  # the sallet's tail flares out over the nape
        k = (1.72 - co.z) / 0.10
        co.y += 0.05 * k
        co.z -= 0.02 * k
    return co


helm = shell("helm", [i for i in range(nF) if REGION[i] == "head_top"], 0.024, "steel", rigid="head", push=helm_push,
             smooth=4, clear=0.022)
decimate(helm, 0, planar=10)
for p_ in helm.data.polygons:
    p_.use_smooth = False

# ---------------------------------------------------------------- pieces
PIECES = [  # file name, slot, layer, objects, hides
    ("head_heir_hood", "head", "cloak", ["hood", "hood_lining", "mask", "eye_band"], ["head_top", "face_upper", "face_lower"],
     {"hides_slots": ["hair", "face"]}),
    ("neck_heir_scarf", "neck", "cloak", ["cowl", "scarf"], ["neck"]),
    ("torso_heir_shirt", "torso", "underclothes", ["shirt", "shirt_back", "belts", "strap", "sheath", "hilt"], ["torso"]),
    ("arms_heir_wraps", "arms", "underclothes", ["sleeves", "wraps"], ["upper_arms", "forearms"]),
    ("hands_heir_gloves", "hands", "underclothes", ["gloves"], ["hands"]),
    ("legs_heir_trousers", "legs", "underclothes", ["trousers", "kneecop.l", "kneecop.r"], ["legs"]),
    ("feet_heir_boots", "feet", "underclothes", ["boots", "toecap.l", "toecap.r"], ["feet"]),
    ("skirt_heir_tabard", "skirt", "cloak", ["skirt_left", "skirt_right", "skirt_back", "apron"], []),
    ("shoulder_l_heir_pauldron", "shoulder_l", "armour", ["pauldron_0", "pauldron_1", "pauldron_2", "pauldron_cap",
                                                          "neck_guard", "mantle"], []),
    ("torso_plate_test", "torso", "armour", ["plate"], ["torso"]),
    ("head_helm_test", "head", "armour", ["helm"], ["head_top"], {"hides_slots": ["hair"]}),
]
LAYERS = {"underclothes": {"order": 0, "gap_from_skin_mm": [5, 14],
                           "rule": "fitted shells of the body; never more than 14 mm off the skin"},
          "armour": {"order": 1, "gap_from_skin_mm": [22, 45],
                     "rule": "at least 22 mm off the skin, so it clears any underclothes plus their own keys"},
          "cloak": {"order": 2, "gap_from_skin_mm": [30, 70],
                    "rule": "hoods, scarves, tabards: at least 30 mm off the skin (8 mm over armour) where they "
                            "overlap; loose cloth hangs on cloth_* chains"}}

# ---------------------------------------------------------------- outfit sets (tools/sets/*.py)
# A set file is exec'd in this script's globals. It builds its objects (weighted to the body's groups / one bone /
# its own cloth chains added with add_chain()), then appends to PIECES and OUTFITS. PIECES entries are
# (file, slot, layer, [object names], [body regions hidden]) with an optional 6th dict of extras, e.g.
# {"hides_slots": ["hair"]}. MOD_SETS=plate,bandit (env) runs only those sets (for working on one set).
OUTFITS = {"heir": {"pieces": [p[0] for p in PIECES if "_heir_" in p[0]], "default_build": {}},
           "test": {"pieces": ["torso_plate_test", "head_helm_test"], "default_build": {}}}


def add_chain(prefix, joints, parent, weights_obj=None):
    """Add cloth bones <prefix>_1..n along `joints` (list of Vector), first parented to `parent`. Returns names."""
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = A
    bpy.ops.object.mode_set(mode="EDIT")
    names = []
    for j in range(len(joints) - 1):
        n = f"{prefix}_{j + 1}"
        b = A.data.edit_bones.new(n)
        b.head, b.tail, b.roll = joints[j], joints[j + 1], 0.0
        b.parent = A.data.edit_bones[parent if j == 0 else names[-1]]
        b.use_connect = False
        names.append(n)
    bpy.ops.object.mode_set(mode="OBJECT")
    CHAIN_NAMES.extend(names)
    return names


SETS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sets")
_only = [x for x in os.environ.get("MOD_SETS", "").split(",") if x]
for _fn in sorted(os.listdir(SETS_DIR)) if os.path.isdir(SETS_DIR) else []:
    if _fn.endswith(".py") and (not _only or _fn[:-3] in _only):
        log(f"set {_fn}")
        exec(compile(open(os.path.join(SETS_DIR, _fn), encoding="utf-8").read(), os.path.join(SETS_DIR, _fn), "exec"),
             globals())
for _fn in [x for x in os.environ.get("MOD_EXTRA", "").split(",") if x]:  # more set files, by path from here (tools/oni)
    log(f"extra {_fn}")
    _fp = os.path.join(os.path.dirname(os.path.abspath(__file__)), _fn)
    exec(compile(open(_fp, encoding="utf-8").read(), _fp, "exec"), globals())
PIECES = [p if len(p) == 6 else tuple(p) + ({},) for p in PIECES]

# ---------------------------------------------------------------- body: materials per region, keys
for m in list(M.data.materials):
    pass
M.data.materials.clear()
skin = bpy.data.materials.new("skin_body")
HIDE_MATS = {}
for r in REGIONS:
    m = bpy.data.materials.new(f"hide_{r}")
    m.use_nodes = True
    c = ns["lin"]("#C69C7E")  # matches skin_face (face_hair set)
    m.diffuse_color = c
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    M.data.materials.append(m)
    HIDE_MATS[r] = m
for i, p_ in enumerate(M.data.polygons):
    p_.material_index = REGIONS.index(REGION[i])
add_keys(M, KEYS)
M.name = "body"

# ---------------------------------------------------------------- piece meshes (joined copies, keys transferred)
def build_piece(fname, names):
    objs = [obj(n) for n in names]
    cps = []
    for o in objs:
        c_ = o.copy(); c_.data = o.data.copy(); sc.collection.objects.link(c_)
        deltas, rb = transfer(c_)
        add_keys(c_, deltas)
        cps.append(c_)
    bpy.ops.object.select_all(action="DESELECT")
    for c_ in cps:
        c_.select_set(True)
    bpy.context.view_layer.objects.active = cps[0]
    if len(cps) > 1:
        bpy.ops.object.join()
    pc = cps[0]
    pc.name = fname
    for vg in list(pc.vertex_groups):  # drop groups no vertex uses
        pass
    used = set()
    for v in pc.data.vertices:
        for e in v.groups:
            if e.weight > 1e-4:
                used.add(pc.vertex_groups[e.group].name)
    for vg in list(pc.vertex_groups):
        if vg.name not in used and vg.name not in KAYKIT:
            pc.vertex_groups.remove(vg)
    return pc, used


def export(objs, path, chains_keep):
    """Export objs skinned to a copy of the armature that keeps the 41 KayKit bones + chains_keep."""
    A2 = A.copy(); A2.data = A.data.copy(); sc.collection.objects.link(A2)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = A2
    A2.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for b in list(A2.data.edit_bones):
        if b.name not in KAYKIT and b.name not in chains_keep:
            A2.data.edit_bones.remove(b)
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in objs:
        o.parent = A2
        for m in [m for m in o.modifiers if m.type == "ARMATURE"]:
            o.modifiers.remove(m)
        o.modifiers.new("Armature", "ARMATURE").object = A2
    bpy.ops.object.select_all(action="DESELECT")
    A2.select_set(True)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = A2
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_animations=False, export_skins=True, export_morph=True, export_morph_normal=False,
                              export_apply=False)
    rest = max(max(abs(x) for row in (A.data.bones[b.name].matrix_local - b.matrix_local) for x in row)
               for b in A2.data.bones)
    return A2, rest


def used_mats(o):
    return sorted({o.data.materials[p_.material_index].name for p_ in o.data.polygons})


manifest = {"skeleton": {"kaykit_bones": KAYKIT, "cloth_chains": CHAIN_NAMES,
                         "rule": "same 41 bone names, parents and rest pose in every file; a piece adds only the "
                                 "cloth_* bones it is weighted to"},
            "shape_keys": KEY_NAMES, "shape_key_gain": KEY_GAIN, "layers": LAYERS, "licence": LICENCE, "body": {},
            "pieces": [], "outfits": OUTFITS,
            "equip_rule": "one piece per equip_key (<slot>.<layer>): armour can be worn over underclothes in the same "
                          "slot (e.g. arms_plate_vambraces over arms_heir_wraps); a piece replaces another with the "
                          "same equip_key"}
piece_objs = {}
for fname, slot, layer, names, hides, extra in PIECES:
    pc, used = build_piece(fname, names)
    piece_objs[fname] = pc
    chains = sorted(n for n in used if n in CHAIN_NAMES)
    path = os.path.join(OUT, fname + ".glb")
    A2, rest = export([pc], path, chains)
    bones = sorted(n for n in used if n in KAYKIT or n in CHAIN_NAMES)
    manifest["pieces"].append({
        "file": fname + ".glb", "slot": slot, "layer": layer, "tris": tri_count(pc), "verts": len(pc.data.vertices),
        "bytes": os.path.getsize(path), "bones_weighted": bones, "cloth_chains": chains,
        "materials": used_mats(pc), "hides_regions": hides, "shape_keys": KEY_NAMES,
        "rigid_parts": [n for n in names if rigid_bone(obj(n))], "kaykit_rest_change": rest, "licence": LICENCE,
        "hides_slots": extra.get("hides_slots", []), "equip_key": f"{slot}.{layer}"})
    bpy.data.objects.remove(A2)
    pc.parent = None
    log(f"{fname}: {tri_count(pc)} tris, chains {chains}")

# body.glb
for m_ in [m_ for m_ in M.modifiers if m_.type == "ARMATURE"]:
    M.modifiers.remove(m_)
path = os.path.join(OUT, "body.glb")
A2, rest = export([M], path, [])
manifest["body"] = {"file": "body.glb", "tris": tri_count(M), "verts": len(M.data.vertices),
                    "bytes": os.path.getsize(path), "shape_keys": KEY_NAMES, "key_stats": key_stats,
                    "materials": [f"hide_{r}" for r in REGIONS], "kaykit_rest_change": rest, "licence": LICENCE}
bpy.data.objects.remove(A2)
M.parent = None

regions = {"how_to_hide": "body.glb has one material (one glTF primitive / Godot surface) per region, named "
                          "hide_<region>; hide a region by hiding that surface. face_indices are Blender polygon "
                          "indices in body.glb's source mesh, for tools.",
           "regions": {r: {"material": f"hide_{r}", "faces": REGION.count(r),
                           "face_indices": [i for i in range(nF) if REGION[i] == r]} for r in REGIONS},
           "slots": {}}
for fname, slot, layer, names, hides, extra in PIECES:
    regions["slots"].setdefault(slot, {})[fname] = hides
regions["hides_slots_rule"] = "a piece listing hides_slots (e.g. a hood or helm hiding 'hair') hides any equipped piece in those slots"
json.dump(regions, open(os.path.join(OUT, "body_regions.json"), "w"), indent=1)

# ---------------------------------------------------------------- clearance check: every key at 1, all at 0.5
FITTED = {"head_heir_hood": ["hood", "mask"], "neck_heir_scarf": ["cowl", "scarf"],
          "torso_heir_shirt": ["shirt", "shirt_back", "belts", "strap"], "arms_heir_wraps": ["sleeves", "wraps"],
          "hands_heir_gloves": ["gloves"], "legs_heir_trousers": ["trousers"], "feet_heir_boots": ["boots"],
          "torso_plate_test": ["plate"], "head_helm_test": ["helm"]}
FITTED.update(globals().get("FITTED_EXTRA", {}))  # sets may add their fitted pieces
cases = {f"{k}=1": {k: 1.0} for k in KEY_NAMES}
cases["all=0.5"] = {k: 0.5 for k in KEY_NAMES}
cases["default"] = {}
check = {}
for cn, vals in cases.items():
    Pd = P + sum((v * KEYS[k] for k, v in vals.items()), np.zeros_like(P))
    bvh = BVHTree.FromPolygons([tuple(p_) for p_ in Pd], BODY_POLYS)
    row = {}
    for fname, pc in piece_objs.items():
        if fname not in FITTED:
            continue
        kb = pc.data.shape_keys.key_blocks
        co = np.array([v.co[:] for v in pc.data.vertices])
        for k, v in vals.items():
            d = np.empty(len(co) * 3); kb[k].data.foreach_get("co", d)
            co = co + v * (d.reshape(-1, 3) - np.array([v_.co[:] for v_ in pc.data.vertices]))
        sd = []
        for c_ in co:
            loc, nrm, _, _ = bvh.find_nearest(Vector(c_))
            sd.append((Vector(c_) - loc).dot(nrm))
        sd = np.array(sd)
        row[fname] = {"min_clearance_mm": round(float(sd.min()) * 1000, 1), "verts_inside": int((sd < 0).sum()),
                      "verts_under_2mm": int((sd < 0.002).sum())}
    check[cn] = row
manifest["clearance_check"] = {"what": "signed distance of each fitted piece's vertices to the body surface with the "
                                       "same keys applied (rest pose)", "cases": check}
manifest["gloves_tris"] = {"before": gloves_tris[0], "after": gloves_tris[1]}
json.dump(manifest, open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
worst = min((r["min_clearance_mm"], cn, f) for cn, rr in check.items() for f, r in rr.items())
log(f"worst clearance {worst}")

# ---------------------------------------------------------------- QC assemblies (body minus hidden regions + pieces)
def assemble(name, fnames):
    byname = {p[0]: p for p in PIECES}
    hidden_slots = set(s_ for fn in fnames for s_ in byname[fn][5].get("hides_slots", []))
    fnames = [fn for fn in fnames if byname[fn][1] not in hidden_slots]
    hide = set(h for fn in fnames for h in byname[fn][4])
    b2 = M.copy(); b2.data = M.data.copy(); sc.collection.objects.link(b2)
    bm_ = bmesh.new(); bm_.from_mesh(b2.data)
    bm_.faces.ensure_lookup_table()
    bmesh.ops.delete(bm_, geom=[f_ for f_ in bm_.faces if REGION[f_.index] in hide], context="FACES")
    bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if not v.link_faces], context="VERTS")
    bm_.to_mesh(b2.data); bm_.free()
    cps = [b2]
    for fn in fnames:
        c_ = piece_objs[fn].copy(); c_.data = piece_objs[fn].data.copy(); sc.collection.objects.link(c_)
        cps.append(c_)
    bpy.ops.object.select_all(action="DESELECT")
    for c_ in cps:
        c_.select_set(True)
    bpy.context.view_layer.objects.active = b2
    bpy.ops.object.join()
    b2.name = name
    A2, _ = export([b2], os.path.join(QC, name + ".glb"), CHAIN_NAMES)
    bpy.data.objects.remove(A2)
    bpy.data.objects.remove(b2)


HEIR = OUTFITS["heir"]["pieces"]
assemble("qc_heir", HEIR)
assemble("qc_swap", [f for f in HEIR if f not in ("torso_heir_shirt", "head_heir_hood")] +
         ["torso_plate_test", "head_helm_test"])
assemble("qc_body", [])
for _on, _o in OUTFITS.items():
    if _on not in ("heir", "test"):
        _have = [fn for fn in _o["pieces"] if fn in piece_objs]
        if _have:
            assemble(f"qc_{_on}", _have)
json.dump({k: v["default_build"] for k, v in OUTFITS.items()}, open(os.path.join(QC, "default_builds.json"), "w"))
log("done")
