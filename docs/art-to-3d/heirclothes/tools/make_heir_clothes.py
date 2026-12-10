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
           "ember": "#FF6A1A", "skin": "#2B211D", "leather": "#1C1B1F"}  # skin: the face, deep in the hood's shadow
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
NRM = np.array([v.normal[:] for v in M.data.vertices])
FC = np.array([p.center[:] for p in M.data.polygons])
gi = {n: i for i, n in enumerate(GN)}


def face_dom(p):
    w = VW[list(p.vertices)].sum(0)
    return GN[int(w.argmax())]


FDOM = [face_dom(p) for p in M.data.polygons]
BV = {n: A.data.bones[n].head_local.copy() for n in KAYKIT_BONES}  # armature at identity: these are world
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
        if y < -0.035 and 1.625 < z < 1.765 and ax < 0.062:
            cls[i] = "face"
        elif z < 1.625:
            cls[i] = "cowl"
        else:
            cls[i] = "hood"
    elif d in ("hand.l", "hand.r", "handslot.l", "handslot.r"):
        cls[i] = "glove"
    elif d.startswith(("lowerarm", "wrist")) and ax > 0.50:
        cls[i] = "wrap"
    elif d.startswith(("upperarm", "lowerarm", "wrist")):
        cls[i] = "scarf" if (ax < 0.30 and z > 1.39) else "shirt"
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
        cls[i] = "scarf" if (z > edge and ax < 0.30) or z > 1.47 else "shirt"
        if z < 0.93:
            cls[i] = "trousers"

# straps over the shell (extra copies of trunk faces): two belts and a cross strap (left shoulder to right hip)
belt = [i for i in range(nF) if cls[i] in ("shirt", "trousers") and FDOM[i] in ("hips", "spine", "chest")
        and (0.975 < FC[i][2] < 1.03 or 1.055 < FC[i][2] < 1.085)]
la, lb = np.array([0.15, 1.47]), np.array([-0.15, 0.98])
def dline(x, z):
    p_ = np.array([x, z]); t = np.clip((p_ - la) @ (lb - la) / ((lb - la) @ (lb - la)), 0, 1)
    return np.linalg.norm(p_ - (la + t * (lb - la)))
strap = [i for i in range(nF) if FDOM[i] in ("hips", "spine", "chest") and cls[i] in ("shirt", "scarf")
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


BODY_BVH = BVHTree.FromPolygons([tuple(p_) for p_ in P], [tuple(p_.vertices) for p_ in M.data.polygons])


def shell(name, faces, offset, mat_of_face, rigid=None, push=None, smooth=0, clear=None):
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
parts.append(shell("cowl", faces_of("cowl"), 0.032, "cloth_slate", smooth=3, clear=0.024))
# the scarf hangs off the body: thicker toward its torn edge, so it reads as cloth over the shoulders
parts.append(shell("scarf", faces_of("scarf"), lambda s_: 0.034 + 0.03 * float(np.clip((1.45 - P[s_][2]) / 0.2, 0, 1)), "cloth_slate",
                   smooth=8, clear=0.028))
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
parts.append(shell("belts", belt, lambda s_: 0.020 + (0.003 if P[s_][2] > 1.05 else 0.0), "leather"))
parts.append(shell("strap", strap, lambda s_: 0.016 if cls[0] else 0.016, "leather",
                   push=lambda co, s_: co + Vector(NRM[s_]) * (0.016 if P[s_][2] > 1.30 else 0.0)))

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


# hips cross-section (the belt line) for the skirt's top
Z0, ZHEM = 1.00, 0.27
CHAINS = []  # (bone, head, tail, parent)
CH_W = []  # (object, {bone: weights array})


def skirt_panel(name, a0, a1, z_hem, mat_top, chain, leg_share, apron=False):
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
    legw = {}
    if leg_share:
        for s_ in "lr":
            sidew = np.clip(0.5 + (co[:, 0] if s_ == "l" else -co[:, 0]) / 0.12, 0, 1)
            legw[f"upperleg.{s_}"] = sidew * leg_share * np.clip((Z0 - co[:, 2]) / 0.12, 0, 1)
        lsum = sum(legw.values())
    else:
        lsum = np.zeros(len(co))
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
parts.append(skirt_panel("skirt_left", D(34), D(100), ZHEM, "cloth_bone", "cloth_left", 0.65))
parts.append(skirt_panel("skirt_right", D(-100), D(-34), ZHEM + 0.04, "cloth_bone", "cloth_right", 0.65))
parts.append(skirt_panel("skirt_back", D(104), D(256), ZHEM - 0.02, "cloth_bone", "cloth_back", 0.6))
parts.append(skirt_panel("apron", D(-9), D(9), 0.62, "leather", "cloth_front", 0.0, apron=True))

# mantle: torn cloth hanging behind the left shoulder to the waist, flaring outward
def mantle():
    cols, nrow = 7, 9
    hem = [0.98 + rng.uniform(-0.06, 0.05) for _ in range(cols + 1)]
    rows = []
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(cols + 1):
            uu = c / cols
            z = 1.47 + (hem[c] - 1.47) * t
            x = 0.06 + 0.22 * uu + 0.05 * t * uu
            y = 0.150 - 0.05 * uu * uu + 0.03 * t + 0.01 * math.sin(c * 1.7)
            if t == 0:  # top edge sits on the scarf over the shoulder blade
                y = 0.13 + 0.02 * uu
            row.append(Vector((x, y, z)))
        rows.append(row)
    tear = {c: nrow - rng.choice((0, 1, 1, 2)) for c in range(cols)}
    o = grid_obj("mantle", rows, lambda r, c: "cloth_slate" if (r > 5 and rng.random() < 0.45) else "cloth_bone",
                 keep_face=lambda r, c: r < tear[c])
    joints = [Vector((0.20, 0.16 + 0.02 * j, 1.47 - (1.47 - 0.98) * j / 3)) for j in range(4)]
    for j in range(3):
        CHAINS.append((f"cloth_mantle_{j + 1}", joints[j], joints[j + 1], "chest" if j == 0 else f"cloth_mantle_{j}"))
    co = np.array([v.co[:] for v in o.data.vertices])
    u = np.clip((1.47 - co[:, 2]) / 0.49, 0, 1.3) * 3
    top = np.clip(1 - (1.47 - co[:, 2]) / 0.08, 0, 1)
    ws, tot = {}, np.zeros(len(co))
    for j in range(3):
        w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
        if j == 0:
            w = np.where(u < 0.5, 1.0, w)
        if j == 2:
            w = np.where(u > 2.5, 1.0, w)
        ws[f"cloth_mantle_{j + 1}"] = w; tot += w
    final = {"chest": top * 0.8, "upperarm.l": top * 0.2}
    for k, w in ws.items():
        final[k] = w / np.maximum(tot, 1e-9) * (1 - top)
    CH_W.append((o, final))
    return o


parts.append(mantle())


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

# ---------------------------------------------------------------- body: keep only the face (in the hood's shadow)
bm = bmesh.new()
bm.from_mesh(M.data)
bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[f for f in bm.faces if cls[f.index] != "face"], context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(M.data)
bm.free()
M.data.materials.clear()
for m in MNAMES:
    M.data.materials.append(MAT[m])
for p in M.data.polygons:
    p.material_index = MNAMES.index("skin")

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
