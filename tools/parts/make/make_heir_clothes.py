"""Dress the slim base body as the heir (docs/art-to-3d/inputs3/char_heir_apose.jpg). Procedural Blender geometry,
no downloaded assets beyond the CC0 base body (headless Blender 5.x):

    blender -b --factory-startup -P make_heir_clothes.py -- BASE_SLIM.glb OUT.glb OUT.json

How the clothes are made
  Fitted garments are SHELLS of the body: the body's own faces for that region, copied and pushed out along the
  body's normals by a few millimetres. A shell vertex keeps its body vertex's skin weights exactly, so it moves with
  the skin in every clip and cannot cross it. The body faces a shell covers are deleted.
      hood (deep, peaked; the face left open and in shadow), cowl over the neck and mouth, scarf over the shoulders
      with a torn edge, navy undershirt and sleeves, forearm wraps with ember cracks, gloves, two belts and a cross
      strap, navy trousers, boots, steel toe caps.
  Free-hanging cloth is built from grids: the tabard skirt (left and right front panels, a back panel, split at the
  sides, a dark strap apron between the front panels), torn at the hem, bone white with grey patches toward the hem;
  a torn mantle hanging behind the left shoulder. These get chains of extra bones for the game's spring bones.
  Rigid steel is built from lathed/partial shells: a layered pauldron on the left shoulder (upperarm.l) with a neck
  guard (chest), round kneecops (lowerleg), toe caps (toes); each weighted 100% to one bone.

Skeleton: KayKit's 41 bones unchanged (names, parents, rest pose), plus cloth_front/back/left/right_1..4 (parent
hips) and cloth_mantle_1..3 (parent chest).
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

a = sys.argv[sys.argv.index("--") + 1:]
BODY, OUT, REP = (os.path.abspath(p) for p in a[:3])
rng = random.Random(7)
log = lambda s: print("[heir]", s)
rep = {"licence": "Own work (procedural geometry in this script) over the CC0 Quaternius UAL mannequin base body on "
                  "the CC0 KayKit skeleton", "source_body": os.path.basename(BODY)}

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=BODY, bone_heuristic="BLENDER")
A = next(o for o in sc.objects if o.type == "ARMATURE")
M = next(o for o in sc.objects if o.type == "MESH")
KAYKIT_BONES = [b.name for b in A.data.bones]
REST_BEFORE = {b.name: b.matrix_local.copy() for b in A.data.bones}

# ---------------------------------------------------------------- materials (flat colours, sRGB hex)
def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


COLOURS = {"cloth_slate": "#5C6576", "cloth_navy": "#1E2433", "cloth_bone": "#DAD5C8", "steel": "#C2C5C9",
           "ember": "#FF6A1A", "skin": "#4A3730", "leather": "#1C1B1F",
           "shadow": "#121317"}  # skin: a hint at the nose bridge; shadow: the hood's lining and the eye band
MAT = {}
for n, h in COLOURS.items():
    m = bpy.data.materials.new(n)
    m.diffuse_color = lin(h)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(h)
    b.inputs["Roughness"].default_value = 0.45 if n == "steel" else 0.9
    if n == "steel":
        b.inputs["Metallic"].default_value = 0.6
    if n == "ember":
        b.inputs["Emission Color"].default_value = lin(h)
        b.inputs["Emission Strength"].default_value = 2.0
    MAT[n] = m
MNAMES = list(COLOURS)

# ---------------------------------------------------------------- the body: welded, smooth, with its weights
bm = bmesh.new()
bm.from_mesh(M.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
bm.to_mesh(M.data)
bm.free()
for p in M.data.polygons:
    p.use_smooth = True
M.data.update()
GN = [g.name for g in M.vertex_groups]
nV = len(M.data.vertices)
VW = np.zeros((nV, len(GN)))
for v in M.data.vertices:
    for e in v.groups:
        VW[v.index, e.group] = e.weight
P = np.array([v.co[:] for v in M.data.vertices])
gi = {n: i for i, n in enumerate(GN)}
BV = {n: A.data.bones[n].head_local.copy() for n in KAYKIT_BONES}  # armature at identity: these are world

# ---- a lean rogue, not a bodybuilder: slimmed on the mesh only (bones, rest pose and height unchanged)
P0 = P.copy()
clip01 = lambda x: np.clip(x, 0.0, 1.0)
# 1) chest and shoulders 12% narrower (chest/spine-weighted skin, from the lower ribs up)
trunk = clip01(VW[:, gi["chest"]] + VW[:, gi["spine"]] + 0.5 * VW[:, gi["head"]] * (P[:, 2] < 1.56))
P[:, 0] *= 1.0 - 0.12 * trunk * clip01((P[:, 2] - 1.10) / 0.15)
# 2) upper arm and forearm girth -15%, about the arm's own axis (the T-pose arm lies along X)
for sd, sg in (("l", 1.0), ("r", -1.0)):
    wa = clip01(sum(VW[:, gi[f"{b}.{sd}"]] for b in ("upperarm", "lowerarm", "wrist")))
    ax_ = np.array([BV[f"upperarm.{sd}"].y, BV[f"upperarm.{sd}"].z])
    on = (sg * P[:, 0] > 0.15)
    k = 1.0 - 0.15 * wa * on
    P[:, 1:3] = ax_ + (P[:, 1:3] - ax_) * k[:, None]
# 3) shallower pec and ab relief: relax the front of the torso (Laplacian smoothing, masked)
nbr = [[] for _ in range(nV)]
for e in M.data.edges:
    a_, b_ = e.vertices
    nbr[a_].append(b_); nbr[b_].append(a_)
front = clip01((0.03 - P[:, 1]) / 0.04) * clip01((P[:, 2] - 1.02) / 0.06) * clip01((1.44 - P[:, 2]) / 0.05) \
    * clip01((0.19 - np.abs(P[:, 0])) / 0.04) * trunk.clip(0.3, 1)
for _ in range(10):
    avg = np.array([P[n_].mean(0) if n_ else P[i_] for i_, n_ in enumerate(nbr)])
    P += 0.5 * front[:, None] * (avg - P)
rep["slimming"] = {"chest_shoulder_width": -0.12, "arm_girth": -0.15, "front_relief_smoothing_iters": 10,
                   "max_vertex_move_m": round(float(np.linalg.norm(P - P0, axis=1).max()), 4)}
for v in M.data.vertices:
    v.co = Vector(P[v.index])
M.data.update()
NRM = np.array([v.normal[:] for v in M.data.vertices])
FC = np.array([p.center[:] for p in M.data.polygons])


def face_dom(p):
    w = VW[list(p.vertices)].sum(0)
    return GN[int(w.argmax())]


FDOM = [face_dom(p) for p in M.data.polygons]
assert A.matrix_world == Matrix.Identity(4) and M.matrix_world == Matrix.Identity(4)

# ---------------------------------------------------------------- classify the body's faces
nF = len(M.data.polygons)
cls = ["" for _ in range(nF)]
for i, p in enumerate(M.data.polygons):
    x, y, z = FC[i]
    d = FDOM[i]
    side = "l" if x > 0 else "r"
    ax = abs(x)
    if d == "head" or (z > 1.56 and ax < 0.11):
        if y < -0.035 and 1.675 <= z < 1.765 and ax < 0.062:
            cls[i] = "face"  # the eye band: left as the body, in shadow, a hint of skin at the nose bridge
        elif y < -0.02 and 1.56 < z < 1.675 and ax < 0.075:
            cls[i] = "mask"  # the scarf pulled up over nose and mouth
        elif z < 1.625:
            cls[i] = "cowl"
        else:
            cls[i] = "hood"
    elif d in ("hand.l", "hand.r", "handslot.l", "handslot.r"):
        cls[i] = "glove"
    elif d.startswith(("lowerarm", "wrist")) and ax > 0.50:
        cls[i] = "wrap"
    elif d.startswith(("upperarm", "lowerarm", "wrist")):
        cls[i] = "shirt"
    elif d.startswith(("foot", "toes")) or (d.startswith("lowerleg") and z < 0.27):
        cls[i] = "toecap" if (y < -0.165 and z < 0.10) else "boot"
    elif d.startswith(("upperleg", "lowerleg")) or z < 0.93:
        cls[i] = "trousers"
    else:  # trunk
        # the scarf: everything above a torn edge, lower in a V at the front, a little lower behind
        ang = math.atan2(x, -y)
        edge = 1.28 + 0.06 * min(abs(ang), 1.2) - (0.10 * max(0.0, 1 - abs(ang) / 0.7))
        edge += 0.025 * math.sin(ang * 7.0) + rng.uniform(-0.015, 0.015)
        if abs(ang) > 2.2:
            edge -= 0.03
        cls[i] = "shirt"  # the loose scarf drape (built below) covers the top
        if z < 0.93:
            cls[i] = "trousers"

# straps over the shell (extra copies of trunk faces): two belts and a cross strap (left shoulder to right hip)
belt = [i for i in range(nF) if cls[i] in ("shirt", "trousers") and FDOM[i] in ("hips", "spine", "chest")
        and (0.975 < FC[i][2] < 1.03 or 1.055 < FC[i][2] < 1.085)]
la, lb = np.array([0.15, 1.47]), np.array([-0.15, 0.98])
def dline(x, z):
    p_ = np.array([x, z]); t = np.clip((p_ - la) @ (lb - la) / ((lb - la) @ (lb - la)), 0, 1)
    return np.linalg.norm(p_ - (la + t * (lb - la)))
strap = [i for i in range(nF) if FDOM[i] in ("hips", "spine", "chest") and cls[i] == "shirt"
         and dline(FC[i][0], FC[i][2]) < 0.028]
rep["body_faces"] = {k: cls.count(k) for k in sorted(set(cls))}
log(f"body faces by garment: {rep['body_faces']}")


# ---------------------------------------------------------------- shells
def new_obj(name, me):
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    for g in GN:
        o.vertex_groups.new(name=g)
    return o


BODY_POLYS = [tuple(p_.vertices) for p_ in M.data.polygons]
BODY_BVH = BVHTree.FromPolygons([tuple(p_) for p_ in P], BODY_POLYS)


def body_weights(co):
    """Skin weights at the nearest point of the body surface (nearest face, interpolated): a data transfer."""
    loc, _, fi, _ = BODY_BVH.find_nearest(co)
    vs = BODY_POLYS[fi]
    w = poly_3d_calc([Vector(P[v]) for v in vs], loc)
    return sum(wi * VW[v] for wi, v in zip(w, vs))


def wrap_out(co, off):
    """The point `off` outside the body surface nearest to co."""
    loc, nrm, _, _ = BODY_BVH.find_nearest(co)
    return loc + nrm * off


def shell(name, faces, offset, mat_of_face, rigid=None, push=None, smooth=0, clear=None, flat_top=None):
    """Copy body faces `faces`, push each vertex out along the body normal by offset (+ push(v) extra). `smooth`
    relaxes the copy (cloth does not show every muscle), then `clear` puts back any vertex nearer the skin than that."""
    keep = set(faces)
    bm_ = bmesh.new()
    bm_.from_mesh(M.data)
    src = bm_.verts.layers.int.new("src")
    for v in bm_.verts:
        v[src] = v.index
    bm_.faces.ensure_lookup_table()
    fidx = {f: f.index for f in bm_.faces}
    bmesh.ops.delete(bm_, geom=[f for f in bm_.faces if f.index not in keep], context="FACES")
    bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if not v.link_faces], context="VERTS")
    for v in bm_.verts:
        s_ = v[src]
        d = offset(s_) if callable(offset) else offset
        v.co = Vector(P[s_] + NRM[s_] * d)
        if push:
            v.co = push(v.co, s_)
    for _ in range(smooth):
        bmesh.ops.smooth_vert(bm_, verts=[v for v in bm_.verts if not v.is_boundary], factor=0.5,
                              use_axis_x=True, use_axis_y=True, use_axis_z=True)
    if flat_top:  # a straight top edge (the face wrap's line under the eyes), not the body's face-by-face stair
        for v in bm_.verts:
            if v.is_boundary and v.co.z > flat_top - 0.07:
                v.co.z = flat_top
    if clear:
        for v in bm_.verts:
            loc, nrm, _, _ = BODY_BVH.find_nearest(v.co)
            if loc is not None and (v.co - loc).dot(nrm) < clear:
                v.co = loc + nrm * clear
    for f in bm_.faces:
        f.material_index = MNAMES.index(mat_of_face(fidx.get(f, 0)) if callable(mat_of_face) else mat_of_face)
        f.smooth = True
    srcs = [v[src] for v in bm_.verts]
    me = bpy.data.meshes.new(name)
    bm_.to_mesh(me)
    bm_.free()
    for m in MNAMES:
        me.materials.append(MAT[m])
    o = new_obj(name, me)
    for vi, s_ in enumerate(srcs):
        if rigid:
            o.vertex_groups[rigid].add([vi], 1.0, "REPLACE")
        else:
            for j in np.nonzero(VW[s_] > 1e-4)[0]:
                o.vertex_groups[GN[j]].add([vi], float(VW[s_, j]), "REPLACE")
    return o


def faces_of(k):
    return [i for i in range(nF) if cls[i] == k]


parts = []
# hood: 3.5 cm off the head, more over the crown and back; the front rim pulled forward into a peak
def hood_push(co, s_):
    x, y, z = co
    if z > 1.62:  # the front rim reaches forward over the face
        co.y -= 0.065 * max(0.0, (z - 1.62) / 0.18) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
    if y > -0.02 and z > 1.60:  # roomy at the back
        co.y += 0.02
    co.z += 0.05 * max(0.0, (z - 1.74) / 0.09) ** 1.5  # a peak on top
    co.x *= 1.0 + 0.10 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)  # wider round the sides of the head
    return co
parts.append(shell("hood", faces_of("hood"), lambda s_: 0.044 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1,
                   "cloth_slate", push=hood_push, smooth=3, clear=0.035))
# the hood's lining: a second, closer shell, dark, facing inward, so the opening falls off into shadow
lining = shell("hood_lining", faces_of("hood"), lambda s_: 0.030 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1,
               "shadow", push=hood_push, smooth=3, clear=0.022)
for p_ in lining.data.polygons:
    p_.flip()
parts.append(lining)
parts.append(shell("cowl", faces_of("cowl"), 0.032, "cloth_slate", smooth=3, clear=0.024))
# the lower face wrap: the scarf over nose and mouth, standing off the face so it reads as cloth
parts.append(shell("mask", faces_of("mask"), lambda s_: 0.026 + 0.012 * float(np.clip((1.66 - P[s_][2]) / 0.08, 0, 1)),
                   "cloth_slate", smooth=8, clear=0.018, flat_top=1.676))
parts.append(shell("shirt", faces_of("shirt"), 0.010, "cloth_navy", smooth=3, clear=0.007))
wrapf = faces_of("wrap")
ember = set(rng.sample(wrapf, max(1, len(wrapf) * 22 // 100)))
parts.append(shell("wraps", wrapf, 0.014, lambda fi: "ember" if fi in ember else "leather"))
parts.append(shell("gloves", faces_of("glove"), 0.005, "leather"))
parts.append(shell("trousers", faces_of("trousers"), 0.010, "cloth_navy", smooth=2, clear=0.007))
parts.append(shell("boots", faces_of("boot") + faces_of("toecap"), 0.013, "leather"))
for s_ in "lr":
    tc = [i for i in faces_of("toecap") if (FC[i][0] > 0) == (s_ == "l")]
    parts.append(shell(f"toecap.{s_}", tc, 0.024, "steel", rigid=f"toes.{s_}"))
# ---------------------------------------------------------------- free cloth: grids
def grid_obj(name, rows, mats_of_face, keep_face=None):
    """rows: list of rows of Vector; quads between consecutive rows/columns. mats_of_face(r, c) -> material."""
    bm_ = bmesh.new()
    vs = [[bm_.verts.new(p) for p in row] for row in rows]
    for r in range(len(rows) - 1):
        for c in range(len(rows[0]) - 1):
            if keep_face and not keep_face(r, c):
                continue
            f = bm_.faces.new((vs[r][c], vs[r][c + 1], vs[r + 1][c + 1], vs[r + 1][c]))
            f.material_index = MNAMES.index(mats_of_face(r, c))
            f.smooth = True
    bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if not v.link_faces], context="VERTS")
    me = bpy.data.meshes.new(name)
    bm_.to_mesh(me)
    bm_.free()
    for m in MNAMES:
        me.materials.append(MAT[m])
    return new_obj(name, me)


# ---- belts, cross strap (baldric) and the back's shirt detail: clean bands laid on the body (not copies of body
#      faces: those gave stair-stepped edges and dark slivers on the back)
def detail_obj(name, grids):
    """One object from several grids [(rows, mat(r, c))]; faces turned away from the body; the body's weights."""
    bm_ = bmesh.new()
    for rows, mat in grids:
        vs = [[bm_.verts.new(p_) for p_ in row] for row in rows]
        for r in range(len(rows) - 1):
            for c in range(len(rows[0]) - 1):
                f = bm_.faces.new((vs[r][c], vs[r][c + 1], vs[r + 1][c + 1], vs[r + 1][c]))
                f.material_index = MNAMES.index(mat(r, c))
                f.smooth = True
    bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=1e-5)
    bm_.normal_update()
    for f in bm_.faces:
        cen = f.calc_center_median()
        loc, _, _, _ = BODY_BVH.find_nearest(cen)
        if f.normal.dot(cen - loc) < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm_.to_mesh(me)
    bm_.free()
    for m in MNAMES:
        me.materials.append(MAT[m])
    o = new_obj(name, me)
    for v in me.vertices:
        w = body_weights(v.co)
        for j in np.nonzero(w > 1e-4)[0]:
            o.vertex_groups[GN[j]].add([v.index], float(w[j]), "REPLACE")
    return o


def out_from(origin, d, off):
    """The body surface along d from a point inside the trunk, `off` outside it."""
    loc, nrm, _, _ = BODY_BVH.ray_cast(origin, d, 0.6)
    if loc is None:
        return wrap_out(origin + d * 0.15, off)
    if nrm.dot(d) < 0:
        nrm = -nrm
    co = loc + (nrm + d).normalized() * off
    l2, n2, _, _ = BODY_BVH.find_nearest(co)
    return l2 + n2 * off if (co - l2).dot(n2) < off else co


def on_back(x, z, off):
    loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, 0.6, z)), Vector((0, -1, 0)))
    if loc is None:
        return wrap_out(Vector((x, 0.1, z)), off)
    return loc + nrm * off


def belt_ring(z0, z1, off, over_skirt=False):
    rows = []
    for z, o_ in ((z0, off - 0.003), ((z0 + z1) / 2, off), (z1, off - 0.003)):
        row = []
        for c in range(25):
            an = 2 * math.pi * (c % 24) / 24
            ax = Vector((0.0, 0.01, z))
            d = Vector((math.sin(an), -math.cos(an), 0.0))
            co = out_from(ax, d, o_)
            if over_skirt:  # the hip belt sits over the back skirt's top edge (see skirt_panel): nothing pokes through
                drop = max(0.0, 1.00 - z0)
                xs = math.sin(an) * (0.170 + 0.30 * drop)
                ys = -math.cos(an) * ((0.128 if math.cos(an) > 0 else 0.118) + 0.20 * drop) \
                    + (0.012 if math.cos(an) < 0 else 0.0) - 0.01
                rs = math.hypot(xs, ys) + 0.009 + (o_ - off)
                r0 = (co - ax).length
                if r0 < rs:  # only round the back and the hips: the front panels hang clear of the belt already
                    co = ax + d * (r0 + (rs - r0) * min(1.0, max(0.0, 0.35 - math.cos(an)) / 0.5))
            row.append(co)
        rows.append(row)
    return rows, (lambda r, c: "leather")


parts.append(detail_obj("belts", [belt_ring(0.972, 1.030, 0.025, over_skirt=True), belt_ring(1.057, 1.089, 0.027)]))

SU = Vector((la[0] - lb[0], 0.0, la[1] - lb[1])).normalized()  # along the strap, up to the left shoulder
SN = Vector((-SU.z, 0.0, SU.x))                                  # across it
SC = Vector((0.0, 0.01, (la[1] + lb[1]) / 2))                    # inside the trunk, on the strap's plane
S_HW = 0.022


def baldric():
    """The cross strap: a band round the trunk in the plane of the old strap line (left shoulder to right hip, front
    and back), a little proud of the shirt, its edges bevelled down to it; a steel buckle low on the back."""
    lanes = ((-1.0, 0.012), (-0.62, 0.021), (0.62, 0.021), (1.0, 0.012))
    rows, n = [], 40
    for k in range(n + 1):
        ph = 2 * math.pi * (k % n) / n
        d = SU * math.cos(ph) + Vector((0, 1, 0)) * math.sin(ph)
        rows.append([out_from(SC + SN * (s_ * S_HW), d, o_) for s_, o_ in lanes])
    zc = [sum(p_.z for p_ in row) / 4 for row in rows]
    segs, cur = [], []                                           # the low end tucks under the belts
    for k in range(n + 1):
        if zc[k] > 0.995:
            cur.append(rows[k])
        elif cur:
            segs.append(cur); cur = []
    if cur:
        segs.append(cur)
    grids = [(sg, (lambda r, c: "leather")) for sg in segs if len(sg) > 1]
    bk = []                                                      # buckle: a steel plate on the strap, low on the back
    for t in (-0.014, 0.014):
        cx, cz = lb[0] + SU.x * (0.155 + t), lb[1] + SU.z * (0.155 + t)
        bk.append([on_back(cx + SN.x * s_ * S_HW, cz + SN.z * s_ * S_HW, o_)
                   for s_, o_ in ((-1.3, 0.019), (-0.8, 0.028), (0.8, 0.028), (1.3, 0.019))])
    grids.append((bk, (lambda r, c: "steel")))
    return detail_obj("strap", grids)


def back_folds():
    """Shirt detail on the back, as low ridges with a lit upper plane (navy) and a dark under plane (shadow): the
    spine seam, two folds over each shoulder blade, one above the belt."""
    def ridge(a_, b_, hw, hi, n=5, flip=False):
        a_, b_ = np.array(a_), np.array(b_)
        dv = (b_ - a_) / np.linalg.norm(b_ - a_)
        pv = np.array([-dv[1], dv[0]])
        if (pv[1] < 0) != flip:
            pv = -pv
        rows = []
        for k in range(n + 1):
            t = k / n
            e = math.sin(math.pi * t)
            c_ = a_ + (b_ - a_) * t
            w = max(hw * e, 0.0015)
            rows.append([on_back(c_[0] + pv[0] * w, c_[1] + pv[1] * w, 0.007),
                         on_back(c_[0], c_[1], 0.0095 + hi * e),
                         on_back(c_[0] - pv[0] * w, c_[1] - pv[1] * w, 0.007)])
        return rows, (lambda r, c: "cloth_navy" if c == 0 else "shadow")
    g = [ridge((0.0, 1.40), (0.0, 1.092), 0.008, 0.006, n=8)]                       # spine seam
    g.append(ridge((-0.128, 1.345), (-0.030, 1.270), 0.010, 0.0065, n=6))            # right shoulder blade
    g.append(ridge((-0.125, 1.270), (-0.055, 1.205), 0.008, 0.0055))
    g.append(ridge((0.130, 1.335), (0.080, 1.297), 0.009, 0.0065, n=4))              # left (the strap crosses it)
    g.append(ridge((0.128, 1.280), (0.035, 1.200), 0.010, 0.0065, n=6))
    g.append(ridge((0.115, 1.150), (0.025, 1.118), 0.008, 0.0055, n=4))              # bunched above the belt
    return detail_obj("shirt_back", g)


# hips cross-section (the belt line) for the skirt's top
Z0, ZHEM = 1.00, 0.27
CHAINS = []  # (bone, head, tail, parent)
CH_W = []  # (object, {bone: weights array})


def leg_follow(co, side, z0, fmax, back=False, z_full=0.70):
    """Leg-follow weights for free cloth hanging over the thighs (so a raised thigh carries the cloth with it even
    with no springs). For each leg in `side` ("l", "r" or "lr"): weight on that upperleg growing down the panel,
    fast below the waist, to the full `fmax` from mid-thigh down, for vertices over the thigh (within 5 cm of its
    axis, fading out by 15 cm) and in front of it (behind it when back=True), shared with the lowerleg below the
    knee. Returns ({bone: w}, sum)."""
    out, tot = {}, np.zeros(len(co))
    if not fmax:
        return out, tot
    for s_ in side:
        a_, b_ = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"]
        tz = np.clip((a_.z - co[:, 2]) / (a_.z - b_.z), 0, 1.4)
        xt, yt = a_.x + (b_.x - a_.x) * tz, a_.y + (b_.y - a_.y) * tz
        over = np.clip(1 - (np.abs(co[:, 0] - xt) - 0.05) / 0.10, 0, 1)
        gate = np.clip(((co[:, 1] - yt) if back else (yt - co[:, 1])) / 0.06 + 0.5, 0, 1)
        down = np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
        w = fmax * over * gate * down
        low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
        out[f"upperleg.{s_}"] = w - low
        out[f"lowerleg.{s_}"] = low
        tot += w
    sc_ = np.where(tot > 0.95, 0.95 / np.maximum(tot, 1e-9), 1.0)
    for k in out:
        out[k] = out[k] * sc_
    return out, tot * sc_


def skirt_panel(name, a0, a1, z_hem, mat_top, chain, leg_share, apron=False, side="lr", back=False):
    cols = max(3, int(round((a1 - a0) / math.radians(6.5))))
    nrow = 16
    rows = []
    hem = [z_hem + rng.uniform(-0.05, 0.05) + (0.06 if (c % 3 == 1) else 0.0) for c in range(cols + 1)]
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(cols + 1):
            ang = a0 + (a1 - a0) * c / cols
            z = Z0 + (hem[c] - Z0) * t
            drop = Z0 - z
            rx = 0.170 + 0.30 * drop + (0.006 if apron else 0.0)
            ry = (0.128 if math.cos(ang) > 0 else 0.118) + 0.20 * drop
            if apron:
                rx, ry = rx - 0.012, ry - 0.012
            x, y = math.sin(ang) * rx, -math.cos(ang) * ry
            y -= 0.0 if apron else 0.008 * math.sin(c * 2.3 + r)  # a little irregular
            row.append(Vector((x, y + (0.012 if math.cos(ang) < 0 else 0.0), z)))
        rows.append(row)

    def mat(r, c):
        if apron:
            return "leather"
        t = r / nrow
        return "cloth_slate" if (t > 0.55 and rng.random() < (t - 0.55) * 1.6) else mat_top

    # torn hem: drop the last faces of some columns, and cut V notches
    tear = {c: nrow - rng.choice((0, 0, 1, 2, 3)) for c in range(cols)}
    o = grid_obj(name, rows, mat, keep_face=lambda r, c: r < tear[c])
    # chain down the panel's middle
    mid = (a0 + a1) / 2
    zb = sum(hem) / len(hem)
    nb = 4
    joints = []
    for j in range(nb + 1):
        z = Z0 + (zb - Z0) * j / nb
        drop = Z0 - z
        rx, ry = 0.170 + 0.26 * drop, 0.125 + 0.20 * drop
        joints.append(Vector((math.sin(mid) * rx, -math.cos(mid) * ry, z)))
    for j in range(nb):
        CHAINS.append((f"{chain}_{j + 1}", joints[j], joints[j + 1], "hips" if j == 0 else f"{chain}_{j}"))
    # weights: hips at the waist, then the chain with smooth falloff; part of the thigh on the front panels
    co = np.array([v.co[:] for v in o.data.vertices])
    u = np.clip((Z0 - co[:, 2]) / max(Z0 - zb, 1e-3), 0, 1.3) * nb
    hipw = np.clip(1 - (Z0 - co[:, 2]) / 0.07, 0, 1)
    ws = {}
    tot = np.zeros(len(co))
    for j in range(nb):
        w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
        if j == 0:
            w = np.where(u < 0.5, 1.0, w)
        if j == nb - 1:
            w = np.where(u > nb - 0.5, 1.0, w)
        ws[f"{chain}_{j + 1}"] = w
        tot += w
    for k in ws:
        ws[k] = ws[k] / np.maximum(tot, 1e-9)
    legw, lsum = leg_follow(co, side, Z0, leg_share, back=back)
    rest = (1 - hipw) * (1 - lsum)
    final = {"hips": hipw + (1 - hipw) * 0}
    for k, w in ws.items():
        final[k] = w * rest
    for k, w in legw.items():
        final[k] = w * (1 - hipw)
    s_ = sum(final.values())
    for k in final:
        final[k] = final[k] / np.maximum(s_, 1e-9)
    CH_W.append((o, final))
    return o


D = math.radians
# leg-follow (leg_follow): each front panel follows only its own thigh, the back panel both trailing legs, softer
parts.append(skirt_panel("skirt_left", D(34), D(100), ZHEM, "cloth_bone", "cloth_left", 0.85, side="l"))
parts.append(skirt_panel("skirt_right", D(-100), D(-34), ZHEM + 0.04, "cloth_bone", "cloth_right", 0.85, side="r"))
parts.append(skirt_panel("skirt_back", D(104), D(256), ZHEM - 0.02, "cloth_bone", "cloth_back", 0.45, back=True))
parts.append(skirt_panel("apron", D(-9), D(9), 0.62, "leather", "cloth_front", 0.4, apron=True))

# ---- the scarf: a big loose drape round the neck, over both shoulders, hanging in a V to the sternum
def drape():
    ncol, nrow = 40, 7
    rows = []
    reach = [nrow - rng.choice((0, 0, 1, 1, 2)) for _ in range(ncol)]  # torn edge: columns of random length
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(ncol + 1):
            th = 2 * math.pi * c / ncol  # 0 = front, +pi/2 = his left
            fr, bk, sd = max(0.0, math.cos(th)), max(0.0, -math.cos(th)), math.sin(th) ** 2
            drop = 0.30 * fr ** 3 + 0.10 * sd + 0.20 * bk ** 2  # V to the sternum, short over the shoulders
            rad = 0.085 + t * (0.15 * sd + 0.11 * fr + 0.12 * bk)
            z = 1.565 - t * drop - 0.03 * t * sd
            if r == nrow and math.cos(th) < -0.25:
                z -= 0.022 * (c % 2)                 # the back hem: torn to points (square notches read as marks)
            p_ = Vector((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
            # stands 3-6 cm off the body; thick folds running down the cloth
            off = 0.030 + 0.030 * t + 0.014 * t * math.sin(7 * th + 1.3) + 0.006 * math.sin(13 * th)
            row.append(wrap_out(p_, off))
        rows.append(row)
    for c in range(ncol):
        if math.cos(2 * math.pi * (c + 0.5) / ncol) < -0.25:
            reach[c] = nrow
    o = grid_obj("scarf", rows, lambda r, c: "cloth_slate", keep_face=lambda r, c: r < reach[c])
    # weld the seam at the back
    bm_ = bmesh.new(); bm_.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=1e-4)
    bm_.to_mesh(o.data); bm_.free()
    # weights: the body's at the nearest skin; the front end blends into a short chain
    j = [Vector((0.0, -0.20, 1.44)), Vector((0.0, -0.215, 1.35)), Vector((0.0, -0.22, 1.26))]
    CHAINS.append(("cloth_scarf_1", j[0], j[1], "chest"))
    CHAINS.append(("cloth_scarf_2", j[1], j[2], "cloth_scarf_1"))
    co = np.array([v.co[:] for v in o.data.vertices])
    bw = np.array([body_weights(Vector(c_)) for c_ in co])
    ang = np.arctan2(co[:, 0], -co[:, 1])
    f = np.clip(np.cos(ang), 0, 1) ** 3 * np.clip((1.47 - co[:, 2]) / 0.12, 0, 1)
    u = np.clip((1.44 - co[:, 2]) / 0.18, 0, 1)
    final = {GN[k]: bw[:, k] * (1 - f) for k in range(len(GN)) if bw[:, k].max() > 1e-4}
    final["cloth_scarf_1"] = f * (1 - u)
    final["cloth_scarf_2"] = f * u
    CH_W.append((o, final))
    return o


parts.append(drape())


# ---- the mantle: torn bone-white cloth down the outside of the left upper arm, from under the pauldron to the elbow
def mantle():
    ua_, el_ = BV["upperarm.l"], BV["lowerarm.l"]
    seg, nrow = 12, 8
    x0, x1 = ua_.x + 0.03, el_.x + 0.05
    ends = [x1 + rng.uniform(-0.06, 0.04) + (0.03 if c % 3 == 1 else 0.0) for c in range(seg + 1)]
    rows = []
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(seg + 1):
            a_ = D(-115) + D(230) * c / seg  # 0 = top of the T-pose arm = the outside once the arm is down
            x = x0 + (ends[c] - x0) * t
            rad = 0.078 + 0.050 * t + 0.008 * math.sin(c * 2.1 + r)
            p_ = Vector((x, ua_.y + math.sin(a_) * rad, ua_.z + math.cos(a_) * rad))
            loc, nrm, _, _ = BODY_BVH.find_nearest(p_)
            if (p_ - loc).dot(nrm) < 0.022:
                p_ = loc + nrm * 0.022
            row.append(p_)
        rows.append(row)
    tear = {c: nrow - rng.choice((0, 0, 1, 2)) for c in range(seg)}
    # grey only as a ragged band along the torn hem (scattered grey squares read as marks on the back)
    o = grid_obj("mantle", rows, lambda r, c: "cloth_slate" if ((r > 4 and rng.random() < 0)  # (keeps the rng stream as it was)
                                                               or r >= tear[c] - 1 - (c % 3 == 0)) else "cloth_bone",
                 keep_face=lambda r, c: r < tear[c])
    js = [Vector((x0 + (x1 - x0) * k / 3, ua_.y, ua_.z + 0.095)) for k in range(4)]
    for k in range(3):
        CHAINS.append((f"cloth_mantle_{k + 1}", js[k], js[k + 1], "upperarm.l" if k == 0 else f"cloth_mantle_{k}"))
    co = np.array([v.co[:] for v in o.data.vertices])
    u = np.clip((co[:, 0] - x0) / (x1 - x0), 0, 1.2)
    arm = 1.0 - 0.6 * np.clip(u, 0, 1)  # always partly on the arm, so it follows it with no springs running
    ws, tot = {}, np.zeros(len(co))
    for k in range(3):
        w = np.clip(1 - np.abs(u * 3 - (k + 0.5)), 0, 1)
        if k == 0:
            w = np.where(u * 3 < 0.5, 1.0, w)
        if k == 2:
            w = np.where(u * 3 > 2.5, 1.0, w)
        ws[f"cloth_mantle_{k + 1}"] = w; tot += w
    final = {"upperarm.l": arm}
    for k_, w in ws.items():
        final[k_] = w / np.maximum(tot, 1e-9) * (1 - arm)
    CH_W.append((o, final))
    return o


parts.append(mantle())


# ---- a sheathed blade across the back on the cross strap: hilt over the left shoulder, tip at the right hip
def sheath():
    top = (lb[0] + SU.x * 0.50, lb[1] + SU.z * 0.50)             # on the strap's line, from the left shoulder blade
    tip = (lb[0] + SU.x * 0.215, lb[1] + SU.z * 0.215)           # a short sheath: ends at mid-back
    nseg = 5
    pts = []
    for k in range(nseg + 1):
        t = k / nseg
        x, z = top[0] + (tip[0] - top[0]) * t, top[1] + (tip[1] - top[1]) * t
        loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, 0.6, z)), Vector((0, -1, 0)))
        y = (loc.y if loc else 0.12) + 0.046
        pts.append(Vector((x, y, z)))
    d = (pts[-1] - pts[0]).normalized()
    side = d.cross(Vector((0, 1, 0))).normalized()
    up = Vector((0, 1, 0))
    rows = []
    for k, c_ in enumerate(pts):
        w = 0.021 * (1.0 - 0.30 * k / nseg) if k < nseg else 0.006
        ring = []
        for a_ in range(6):
            an = 2 * math.pi * a_ / 6
            ring.append(c_ + side * math.cos(an) * w + up * math.sin(an) * (0.015 if k < nseg else 0.005))
        ring.append(ring[0].copy())
        rows.append(ring)
    sh = grid_obj("sheath", rows, lambda r, c: "steel" if r in (0, nseg - 1) else "leather")  # throat and chape
    # hilt: guard, grip and pommel above the sheath's mouth (steel), pointing up over the left shoulder
    hp = []
    for k, (l_, w) in enumerate(((0.0, 0.07), (0.012, 0.07), (0.016, 0.016), (0.13, 0.014), (0.135, 0.026), (0.16, 0.022))):
        c_ = pts[0] - d * l_
        ring = [c_ + side * math.cos(2 * math.pi * a_ / 6) * w + up * math.sin(2 * math.pi * a_ / 6) * min(w, 0.018)
                for a_ in range(6)]
        ring.append(ring[0].copy())
        hp.append(ring)
    hilt = grid_obj("hilt", hp, lambda r, c: "steel")
    for o in (sh, hilt):
        o.vertex_groups["chest"].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return [sh, hilt]


parts += sheath()
parts.append(baldric())
parts.append(back_folds())


# ---------------------------------------------------------------- rigid steel
def lathe_x(name, cx, cy, cz, prof, a0, a1, seg, mat, rigid):
    """Partial cylinder/dome around the X axis (the T-pose arm): prof = [(x offset, radius), ...]; angle 0 = up."""
    rows = []
    for dx, r in prof:
        row = []
        for k in range(seg + 1):
            t = a0 + (a1 - a0) * k / seg
            row.append(Vector((cx + dx, cy + math.sin(t) * r, cz + math.cos(t) * r)))
        rows.append(row)
    o = grid_obj(name, rows, lambda r, c: mat)
    o.vertex_groups[rigid].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o


ua = BV["upperarm.l"]
# three overlapping lames, the top one largest; they cover the top of the arm from front to back
for k, (dx, r) in enumerate(((0.000, 0.135), (0.050, 0.124), (0.098, 0.112))):
    parts.append(lathe_x(f"pauldron_{k}", ua.x + dx, ua.y - 0.005, ua.z, [(-0.010, r * 0.93), (0.012, r), (0.052, r * 0.97)],
                         D(-125), D(120), 10, "steel", "upperarm.l"))
# the cap over the joint
cap_rows = []
for i, el in enumerate((0, 25, 50, 75)):
    row = []
    for k in range(11):
        t = D(-125) + D(245) * k / 10
        r = 0.138 * math.cos(D(el))
        row.append(Vector((ua.x - 0.012 - 0.110 * math.sin(D(el)), ua.y - 0.005 + math.sin(t) * r, ua.z + math.cos(t) * r)))
    cap_rows.append(row)
cap = grid_obj("pauldron_cap", cap_rows, lambda r, c: "steel")
cap.vertex_groups["upperarm.l"].add(list(range(len(cap.data.vertices))), 1.0, "REPLACE")
parts.append(cap)
# a standing guard by the neck (moves with the chest)
g_rows = [[Vector((0.10 + 0.012 * k, -0.07 + 0.035 * k, 1.47 + h)) for k in range(6)] for h in (0.0, 0.05, 0.10)]
for row in g_rows:
    for k, p_ in enumerate(row):
        p_.x += 0.01 * (row is g_rows[-1])
guard = grid_obj("neck_guard", g_rows, lambda r, c: "steel")
guard.vertex_groups["chest"].add(list(range(len(guard.data.vertices))), 1.0, "REPLACE")
parts.append(guard)

# kneecops: domes on the front of the knee, 100% lowerleg
for s_ in "lr":
    kx, kz = BV[f"lowerleg.{s_}"].x, BV[f"lowerleg.{s_}"].z + 0.008
    near = P[(np.abs(P[:, 2] - kz) < 0.05) & (np.abs(P[:, 0] - kx) < 0.07)]
    ky = float(near[:, 1].min()) - 0.022
    rows = []
    for el in (0, 30, 55, 75, 90):
        row = []
        for k in range(13):
            t = D(360) * k / 12
            r = math.sin(D(el)) * 0.078 if el else 0.0
            rows_r = r
            row.append(Vector((kx + math.sin(t) * rows_r * 0.95, ky - 0.038 * math.cos(D(el)) + 0.016, kz + math.cos(t) * rows_r * 1.12)))
        rows.append(row)
    o = grid_obj(f"kneecop.{s_}", rows, lambda r, c: "steel")
    o.vertex_groups[f"lowerleg.{s_}"].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    parts.append(o)

# ---- the eye band: a small grid laid on the face between the face wrap and the hood (rigid to the head):
#      dark skin across the nose bridge and cheekbones, the eye sockets and the brow in shadow
def eye_band():
    xs = [-0.062 + 0.124 * k / 10 for k in range(11)]
    zs = [1.668, 1.684, 1.700, 1.716, 1.732, 1.748]
    def on_face(x, z):  # straight back onto the face (nearest-point would bunch every vertex onto the nose)
        loc, _, _, _ = BODY_BVH.ray_cast(Vector((x, -0.4, z)), Vector((0, 1, 0)))
        return loc + Vector((0, -0.004, 0))
    rows = [[on_face(x, z) for x in xs] for z in zs]

    def mat(r, c):
        xc, zc = (xs[c] + xs[c + 1]) / 2, (zs[r] + zs[r + 1]) / 2
        if zc > 1.728 or abs(xc) > 0.050:
            return "shadow"
        if 0.010 < abs(xc) < 0.044 and 1.690 < zc < 1.722:
            return "shadow"
        return "skin"
    o = grid_obj("eye_band", rows, mat)
    o.vertex_groups["head"].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o


parts.append(eye_band())

# ---------------------------------------------------------------- body: keep only the face (in the hood's shadow)
bm = bmesh.new()
bm.from_mesh(M.data)
bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=bm.faces[:], context="FACES")  # all covered; the eye band is its own small grid
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(M.data)
bm.free()
M.data.materials.clear()
for m in MNAMES:
    M.data.materials.append(MAT[m])


# ---------------------------------------------------------------- chain bones
bpy.context.view_layer.objects.active = A
bpy.ops.object.mode_set(mode="EDIT")
eb = A.data.edit_bones
for n, h, t, par in CHAINS:
    b = eb.new(n)
    b.head, b.tail = h, t
    b.roll = 0.0
    b.parent = eb[par]
    b.use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")
for o, ws in CH_W:
    for k, w in ws.items():
        g = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
        for vi in np.nonzero(w > 0.003)[0]:
            g.add([int(vi)], float(w[vi]), "REPLACE")
rep["cloth_chains"] = [c[0] for c in CHAINS]

# ---------------------------------------------------------------- join, bind, export
for o in parts:
    o.select_set(True)
M.select_set(True)
bpy.context.view_layer.objects.active = M
for o in parts:
    o.parent = None
bpy.ops.object.join()
H = M
H.name = "heir"
for g in list(H.vertex_groups):  # drop empty groups (IK/control bones)
    pass
H.parent = A
if not any(m.type == "ARMATURE" for m in H.modifiers):
    H.modifiers.new("Armature", "ARMATURE").object = A
# vertex colour: white, except the cloth fading to grey toward the hem (a hint for a shader that wants it)
ca = H.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
mats = [p.material_index for p in H.data.polygons]
for p in H.data.polygons:
    for li in p.loop_indices:
        z = H.data.vertices[H.data.loops[li].vertex_index].co.z
        f = 1.0
        if MNAMES[p.material_index] in ("cloth_bone", "cloth_slate") and z < 1.0:
            f = 1.0 - 0.45 * float(np.clip((1.0 - z) / 0.62, 0, 1))
        ca.data[li].color = (f, f, f, 1.0)
tris = sum(len(p.vertices) - 2 for p in H.data.polygons)
rep["triangles"] = tris
rep["vertices"] = len(H.data.vertices)
rep["materials"] = {n: {"hex": COLOURS[n], "triangles": sum(len(p.vertices) - 2 for p in H.data.polygons if MNAMES[p.material_index] == n)}
                    for n in MNAMES}
rest_err = max((REST_BEFORE[b.name] - b.matrix_local).to_3x3().to_quaternion().angle if False else
               max(abs(x) for row in (REST_BEFORE[b.name] - b.matrix_local) for x in row) for b in A.data.bones if b.name in REST_BEFORE)
rep["bones"] = {"kaykit": len(KAYKIT_BONES), "total": len(A.data.bones), "kaykit_rest_change": rest_err}
log(f"{tris} triangles, {len(A.data.bones)} bones ({len(KAYKIT_BONES)} KayKit, rest change {rest_err:.1e})")
bpy.ops.object.select_all(action="DESELECT")
A.select_set(True)
H.select_set(True)
bpy.context.view_layer.objects.active = A
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True, export_animations=False,
                          export_skins=True, export_apply=False, export_vertex_color="ACTIVE")
json.dump(rep, open(REP, "w"), indent=1)
log(f"wrote {OUT}")
