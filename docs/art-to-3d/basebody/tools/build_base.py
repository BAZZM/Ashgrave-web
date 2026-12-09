"""Build a realistic-proportion base body on the KayKit 41-bone skeleton (headless Blender).

    blender -b --factory-startup -P build_base.py -- OUT.glb REPORT.json [--head 0.93] [--slim 0.92] [--tris 4500]

Body: the Quaternius Universal Animation Library mannequin (ual/UAL1.glb, CC0), 1.83 m, T-pose facing -Y.
Skeleton: KayKit Skeleton_Warrior (CC0). Its bones keep their names, parents and rest ORIENTATIONS (so every KayKit
clip and anims_mj.glb plays unchanged); only their positions move onto the mannequin's joints, and each bone's tail
is re-set along its own direction to the next joint (length only). Weights come from the mannequin's own skin,
DEF bone -> KayKit bone (fingers onto the hand, clavicle shared chest/upper arm, neck shared chest/head).
Before binding: fingers curled into a relaxed hand, the head scaled down (--head) for ~7.5 heads, limbs thinned
about their bones (--slim), two materials merged into one, decimated to about --tris triangles.
"""
import json, math, os, struct, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
a = sys.argv[sys.argv.index("--") + 1:]
OUT, REP = os.path.abspath(a[0]), os.path.abspath(a[1])
opt = lambda k, d: float(a[a.index(k) + 1]) if k in a else d
HEAD_S, SLIM, TRIS = opt("--head", 0.87), opt("--slim", 0.92), int(opt("--tris", 4500))
SKW = os.path.join(ROOT, "kaykit_skel", "addons", "kaykit_character_pack_skeletons", "Characters", "gltf", "Skeleton_Warrior.glb")
rep = {"source_body": "Quaternius Universal Animation Library (UAL1.glb) 'Mannequin', CC0",
       "source_skeleton": "KayKit Character Pack Skeletons, Skeleton_Warrior.glb, CC0", "options": {"head": HEAD_S, "slim": SLIM, "tris": TRIS}}
log = lambda s: print("[base]", s)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "ual", "UAL1.glb"), bone_heuristic="BLENDER")
U = next(o for o in sc.objects if o.type == "ARMATURE")
M = bpy.data.objects["Mannequin"]
for o in [o for o in sc.objects if o not in (U, M)]:
    bpy.data.objects.remove(o, do_unlink=True)
U.animation_data_clear()
before = set(sc.objects)
bpy.ops.import_scene.gltf(filepath=SKW, bone_heuristic="BLENDER")
K = next(o for o in sc.objects if o not in before and o.type == "ARMATURE")
for o in [o for o in sc.objects if o not in before and o.type != "ARMATURE"]:
    bpy.data.objects.remove(o, do_unlink=True)
K.animation_data_clear()
for act in list(bpy.data.actions):
    bpy.data.actions.remove(act)


def uj(n, tail=False):
    b = U.data.bones[n]
    return U.matrix_world @ (b.tail_local if tail else b.head_local)


# ---- 1. relaxed hands: curl the fingers in the mannequin's own rig and bake it into the mesh
bpy.context.view_layer.objects.active = U
bpy.ops.object.mode_set(mode="POSE")
for pb in U.pose.bones:
    n = pb.name
    if n.startswith(("DEF-f_", "DEF-thumb")) or n.startswith(("ORG-f_", "f_", "thumb")):
        pass
for pb in U.pose.bones:
    if not pb.name.startswith(("DEF-f_", "DEF-thumb")):
        continue
    ang = math.radians(10 if "thumb" in pb.name else 22)
    pb.rotation_mode = "XYZ"
    pb.rotation_euler = (ang, 0, 0)  # Rigify-style finger bones curl about their local X
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.view_layer.update()
bpy.context.view_layer.objects.active = M
mod = next(m for m in M.modifiers if m.type == "ARMATURE")
bpy.ops.object.modifier_apply(modifier=mod.name)
mw = M.matrix_world.copy(); M.parent = None; M.matrix_world = mw
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
log("fingers curled 22 deg per segment (thumb 10) and baked")


def group_w(name):
    g = M.vertex_groups.get(name)
    w = np.zeros(len(M.data.vertices))
    if g is None:
        return w
    for v in M.data.vertices:
        for e in v.groups:
            if e.group == g.index:
                w[v.index] = e.weight
    return w


Vt = np.array([v.co[:] for v in M.data.vertices])
def chin_z(V, z_from, z_to):
    """Going up the front of the neck: the first height where two 1 cm slices near the midline reach 7 cm in front
    of the spine line (the face), i.e. the bottom of the chin."""
    mid = V[np.abs(V[:, 0]) < 0.07]
    hits = []
    for z in np.arange(z_from, z_to, 0.01):
        sl = mid[(mid[:, 2] >= z) & (mid[:, 2] < z + 0.01)]
        hits.append(len(sl) > 0 and sl[:, 1].min() < -0.07)
        if len(hits) >= 2 and hits[-1] and hits[-2]:
            return float(z - 0.01)
    return float(z_from)


# ---- 2. head down to ~7.3 heads: scale the head about the chin, weighted by the head's skin weight
H0 = Vt[:, 2].max()
CHIN0 = chin_z(Vt, 1.45, 1.70)
neck_top = np.array(uj("DEF-head")[:]); neck_top[2] = CHIN0
wh = np.clip(group_w("DEF-head") + 0.5 * group_w("DEF-neck"), 0, 1)
s = 1 - (1 - HEAD_S) * wh
Vt = neck_top + (Vt - neck_top) * s[:, None]
# ---- 3. thinner limbs: pull arm and leg vertices toward their bone's axis
def seg_pull(V, w, a_, b_, f):
    a_, b_ = np.array(a_[:]), np.array(b_[:])
    ab = b_ - a_
    t = np.clip(((V - a_) @ ab) / (ab @ ab), 0, 1)
    c = a_ + t[:, None] * ab
    k = 1 - (1 - f) * w
    return c + (V - c) * k[:, None]


for side in "LR":
    for bn in ("upper_arm", "forearm", "thigh", "shin"):
        n = f"DEF-{bn}.{side}"
        Vt = seg_pull(Vt, group_w(n), uj(n), uj(n, True), SLIM)
for i, v in enumerate(M.data.vertices):
    v.co = Vector(Vt[i])
H1 = Vt[:, 2].max()
log(f"head scaled x{HEAD_S} about the neck; arms and legs thinned to x{SLIM} about their bones; height {H0:.3f} -> {H1:.3f} m")

# ---- 4. one material, one UV map
for i, m in enumerate(list(M.data.materials)):
    pass
mat = bpy.data.materials.new("base_body")
mat.diffuse_color = (0.78, 0.72, 0.64, 1)
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.78, 0.72, 0.64, 1)
mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.8
M.data.materials.clear()
M.data.materials.append(mat)
for p in M.data.polygons:
    p.material_index = 0
while len(M.data.uv_layers) > 1:
    M.data.uv_layers.remove(M.data.uv_layers[-1])

# ---- 5. joint targets on the mannequin (after the head/limb edits the joints themselves do not move)
T = {"root": Vector((0, 0, 0)), "hips": uj("DEF-hips"), "spine": uj("DEF-spine.002"), "chest": uj("DEF-spine.003"),
     "head": uj("DEF-neck")}
for k_, s_ in (("l", "L"), ("r", "R")):
    T[f"upperarm.{k_}"] = uj(f"DEF-upper_arm.{s_}")
    T[f"lowerarm.{k_}"] = uj(f"DEF-forearm.{s_}")
    T[f"wrist.{k_}"] = uj(f"DEF-hand.{s_}")
    out = 1 if s_ == "L" else -1
    T[f"hand.{k_}"] = uj(f"DEF-hand.{s_}") + Vector((0.04 * out, 0, 0))
    T[f"handslot.{k_}"] = uj(f"DEF-hand.{s_}") + Vector((0.09 * out, -0.01, -0.03))
    T[f"upperleg.{k_}"] = uj(f"DEF-thigh.{s_}")
    T[f"lowerleg.{k_}"] = uj(f"DEF-shin.{s_}")
    T[f"foot.{k_}"] = uj(f"DEF-foot.{s_}")
    T[f"toes.{k_}"] = uj(f"DEF-toe.{s_}")
KR = {b.name: (K.matrix_world @ b.head_local) for b in K.data.bones}
KT = {b.name: (K.matrix_world @ b.tail_local) for b in K.data.bones}
leg_s = (T["upperleg.l"] - T["foot.l"]).length / (KR["upperleg.l"] - KR["foot.l"]).length
arm_s = (T["upperarm.l"] - T["wrist.l"]).length / (KR["upperarm.l"] - KR["wrist.l"]).length


def target(n):
    if n in T:
        return T[n]
    anchor = min(T, key=lambda m: (KR[m] - KR[n]).length if m != "root" else 1e9)
    sc_ = arm_s if any(x in anchor for x in ("arm", "wrist", "hand")) else leg_s
    return T[anchor] + (KR[n] - KR[anchor]) * sc_


# report: KayKit vs new rest lengths (head to parent's head)
kpar = {b.name: b.parent.name if b.parent else None for b in K.data.bones}
lengths = {}
for n, p in kpar.items():
    if p and n in T and p in T:
        lk, ln = (KR[n] - KR[p]).length, (T[n] - T[p]).length
        lengths[n] = {"parent": p, "kaykit_m": round(lk, 4), "new_m": round(ln, 4), "ratio": round(ln / lk, 3) if lk > 1e-6 else None}
rep["bone_offsets_from_parent"] = lengths

inv = K.matrix_world.inverted()
bpy.context.view_layer.objects.active = K
bpy.ops.object.mode_set(mode="EDIT")
eb = K.data.edit_bones
rot_before = {b.name: b.matrix.to_3x3().copy() for b in eb}
for b in eb:
    b.use_connect = False
heads = {b.name: inv @ target(b.name) for b in eb}
for b in eb:
    d = (b.tail - b.head)
    kids = [c for c in b.children if c.name in T]
    L = d.length
    if kids:
        L = max((heads[kids[0].name] - heads[b.name]).length, 0.02)
    elif b.name.split(".")[0] in ("hand", "toes", "head", "handslot"):
        L = {"hand": 0.08, "toes": 0.08, "head": 0.25, "handslot": 0.05}[b.name.split(".")[0]]
    b.translate(heads[b.name] - b.head)
    b.tail = b.head + d.normalized() * L
    b.roll = b.roll  # keep
rot_err = max(max(abs(x) for row in (rot_before[b.name] - b.matrix.to_3x3()) for x in row) for b in eb)
bpy.ops.object.mode_set(mode="OBJECT")
log(f"KayKit bones moved onto the mannequin's joints; largest change to a bone's rotation matrix {rot_err:.1e}")

# ---- 6. weights: DEF groups -> KayKit groups
MAPW = {"DEF-hips": {"hips": 1}, "DEF-spine.001": {"hips": 0.5, "spine": 0.5}, "DEF-spine.002": {"spine": 1},
        "DEF-spine.003": {"chest": 1}, "DEF-neck": {"chest": 0.4, "head": 0.6}, "DEF-head": {"head": 1}, "root": {"hips": 1}}
for k_, s_ in (("l", "L"), ("r", "R")):
    MAPW[f"DEF-shoulder.{s_}"] = {"chest": 0.6, f"upperarm.{k_}": 0.4}
    MAPW[f"DEF-upper_arm.{s_}"] = {f"upperarm.{k_}": 1}
    MAPW[f"DEF-forearm.{s_}"] = {f"lowerarm.{k_}": 1}
    MAPW[f"DEF-hand.{s_}"] = {f"hand.{k_}": 1}
    MAPW[f"DEF-thigh.{s_}"] = {f"upperleg.{k_}": 1}
    MAPW[f"DEF-shin.{s_}"] = {f"lowerleg.{k_}": 1}
    MAPW[f"DEF-foot.{s_}"] = {f"foot.{k_}": 1}
    MAPW[f"DEF-toe.{s_}"] = {f"toes.{k_}": 1}
    for g in M.vertex_groups:
        if g.name.endswith(f".{s_}") and g.name.startswith(("DEF-f_", "DEF-thumb")):
            MAPW[g.name] = {f"hand.{k_}": 1}
nV = len(M.data.vertices)
kn = sorted({t for m in MAPW.values() for t in m})
col = {n: i for i, n in enumerate(kn)}
W = np.zeros((nV, len(kn)))
gname = {g.index: g.name for g in M.vertex_groups}
unmapped = set()
for v in M.data.vertices:
    for e in v.groups:
        src = gname[e.group]
        if src not in MAPW:
            unmapped.add(src); continue
        for t, f in MAPW[src].items():
            W[v.index, col[t]] += e.weight * f
W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
for g in list(M.vertex_groups):
    M.vertex_groups.remove(g)
for n, i in col.items():
    g = M.vertex_groups.new(name=n)
    for vi in np.nonzero(W[:, i] > 0.005)[0]:
        g.add([int(vi)], float(W[vi, i]), "REPLACE")
rep["weights"] = {"map": MAPW, "unmapped_groups": sorted(unmapped), "zero_weight_vertices": int((W.sum(1) < 0.5).sum())}
bpy.data.objects.remove(U, do_unlink=True)

# ---- 7. decimate (vertex groups follow), smooth shading with one normal per position
tri0 = sum(len(p.vertices) - 2 for p in M.data.polygons)
bpy.context.view_layer.objects.active = M
bm = bmesh.new(); bm.from_mesh(M.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
bm.to_mesh(M.data); bm.free()
dm = M.modifiers.new("dec", "DECIMATE"); dm.ratio = TRIS / tri0; dm.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=dm.name)
for p in M.data.polygons:
    p.use_smooth = True
tri1 = sum(len(p.vertices) - 2 for p in M.data.polygons)
log(f"triangles {tri0} -> {tri1}")

# ---- 8. bind, export
M.parent = K
am = M.modifiers.new("Armature", "ARMATURE"); am.object = K
bpy.ops.object.select_all(action="DESELECT")
K.select_set(True); M.select_set(True)
bpy.context.view_layer.objects.active = K
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True,
                          export_animations=False, export_skins=True, export_apply=False)

# ---- measurements
V = np.array([v.co[:] for v in M.data.vertices])
top, ztop = V[:, 2].max(), None
hw = np.zeros(nV)
# chin: lowest point of the face region (in front of the neck, above the shoulders)
chin = chin_z(V, 1.45, 1.70)
rep["measure_note"] = f"chin found at {chin:.3f} m (before the head scale: {CHIN0:.3f} m)"
headh = top - chin
sh = np.array(T["upperarm.l"][:]) - np.array(T["upperarm.r"][:])
torso = V[(V[:, 2] > T["chest"].z) & (V[:, 2] < T["upperarm.l"].z) & (np.abs(V[:, 0]) < T["upperarm.l"].x + 0.02)]
rep["measure"] = {"height_m": round(float(top), 4), "head_height_m (chin to crown)": round(headh, 4),
                  "heads_tall": round(float(top) / headh, 2), "shoulder_joint_width_m": round(float(sh[0]), 4),
                  "shoulder_outer_width_m": round(float(torso[:, 0].max() - torso[:, 0].min()), 4) if len(torso) else None,
                  "hips_height_m": round(T["hips"].z, 4), "kaykit_hips_height_m": round(KR["hips"].z, 4),
                  "hips_scale_vs_kaykit": round(T["hips"].z / KR["hips"].z, 4),
                  "arm_length_shoulder_to_wrist_m": round((T["upperarm.l"] - T["wrist.l"]).length, 4),
                  "leg_length_hip_to_ankle_m": round((T["upperleg.l"] - T["foot.l"]).length, 4),
                  "triangles": tri1, "vertices": len(M.data.vertices)}
rep["joints_world_m"] = {n: [round(x, 4) for x in target(n)] for n in sorted(KR)}
with open(OUT, "rb") as f:
    f.read(12); n_ = struct.unpack("<I", f.read(4))[0]; f.read(4); g = json.loads(f.read(n_))
kj = None
names = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]
rep["export"] = {"joints": len(names), "rest_rotation_change": float(rot_err)}
json.dump(rep, open(REP, "w"), indent=1)
log(f"wrote {OUT}: {len(names)} joints; {rep['measure']}")
