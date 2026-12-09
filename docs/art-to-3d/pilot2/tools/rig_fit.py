"""Fit the KayKit humanoid skeleton to a TRELLIS figure and skin it (headless Blender).

    blender -b --factory-startup -P rig_fit.py -- MODEL.glb OUT.glb [REPORT.json] [--mirror]

--mirror flips the model left-to-right first (for art that holds its weapon in the left hand: KayKit's one-hand
clips swing the right hand).

MODEL.glb: one figure, 1.8 m tall (any height works), feet on y=0, facing +Z in glTF (-Y in Blender).
OUT.glb:   the figure skinned to KayKit's armature (41 bones, KayKit names, hierarchy and bone frames),
           rest pose = KayKit's T-pose, no animations, +Y up.

How:
 1. KayKit's Knight.glb is imported with bone_heuristic=BLENDER, so each Blender bone's frame is exactly the
    glTF node's frame and the export writes KayKit's own local rotations back. Only the meshes go; the armature stays.
 2. Joint positions are measured on the model (fractions of its height H; legs and shoulders from mesh slices;
    arm direction from the outline of the arm below the shoulder).
 3. A plain helper armature with the same deform-bone names is built in the model's own pose (arms as they hang)
    and the mesh is skinned to it with Automatic Weights (vertices heat weighting misses get envelope-style
    weights from the nearest bones, logged).
 4. The helper's arms are posed into KayKit's T-pose and that deformation is applied to the mesh, so the mesh's
    bind pose is the T-pose that KayKit's clips are authored against.
 5. KayKit's bones are moved (translation only: rotation and roll untouched) onto the fitted T-pose joints, the
    mesh is bound to them with the weights from step 3, and the result is exported.
"""
import json
import math
import os
import struct
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
KNIGHT = os.environ.get("KAYKIT_KNIGHT", os.path.join(
    ROOT, "kaykit", "addons", "kaykit_character_pack_adventures", "Characters", "gltf", "Knight.glb"))

args = sys.argv[sys.argv.index("--") + 1:]
MIRROR = "--mirror" in args
NO_WEAPON = "--no-weapon" in args  # figure drawn without a weapon: only the hand itself keeps hand weights
CENTRE = "--arm-centreline" in args  # fit each arm to its own mesh (needs arms clear of the body below the shoulder)
OUTLINE_N = "--outline-normals" in args  # one normal per position (area-weighted), so an inverted-hull outline stays whole
CHAINS = "--cloth-chains" in args  # cloth panels on their own bone chains (cloth_<panel>_<n>) for spring bones; needs --calm-cloth
CALM = "--calm-cloth" in args or CHAINS  # polish 2: below-waist cloth mostly on hips/spine, leg weight capped; cloak behind the body on the trunk
# RIG_ARM_CONE: sides ("l", "r", "lr") whose arm is found by the A-pose cone search even if the centreline finds a cluster;
# the cone search is also the fallback for any side where the centreline finds nothing
CONE_SIDES = os.environ.get("RIG_ARM_CONE", "")
args = [a for a in args if a not in ("--mirror", "--no-weapon", "--arm-centreline", "--calm-cloth", "--cloth-chains", "--outline-normals")]
MODEL, OUT = args[0], args[1]
REPORT = args[2] if len(args) > 2 else os.path.splitext(OUT)[0] + ".rig.json"
rep = {"model": MODEL, "out": OUT, "kaykit": os.path.relpath(KNIGHT, ROOT), "mirrored": MIRROR, "no_weapon": NO_WEAPON, "arm_centreline": CENTRE, "calm_cloth": CALM,
       "arm_cone_sides": CONE_SIDES, "log": []}


def log(msg):
    print("[rig_fit]", msg, flush=True)
    rep["log"].append(msg)


bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------- 1. KayKit armature
bpy.ops.import_scene.gltf(filepath=KNIGHT, bone_heuristic="BLENDER")
R = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
for o in list(bpy.context.scene.objects):
    if o is not R:
        bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.meshes):
    bpy.data.meshes.remove(m)
bpy.ops.object.select_all(action="DESELECT")
R.select_set(True)
bpy.context.view_layer.objects.active = R
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
R.animation_data_clear()
K = {b.name: Vector(b.head_local) for b in R.data.bones}  # KayKit rest heads (armature space = world)
KPAR = {b.name: (b.parent.name if b.parent else None) for b in R.data.bones}
rep["bones"] = len(K)

# ---------- 2. model
before = set(bpy.context.scene.objects)
bpy.ops.import_scene.gltf(filepath=MODEL)
meshes = [o for o in bpy.context.scene.objects if o not in before and o.type == "MESH"]
for o in list(bpy.context.scene.objects):
    if o not in before and o.type != "MESH":
        o.select_set(False)
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
for o in meshes:
    if o.parent:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
if len(meshes) > 1:
    bpy.ops.object.join()
M = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o not in (R, M):
        bpy.data.objects.remove(o, do_unlink=True)
M.name = "Figure"
if MIRROR:
    M.scale.x = -1
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
# glTF splits vertices at UV seams; heat weighting needs one connected surface. Blender keeps UVs per face
# corner, so merging the split vertices loses nothing (the exporter splits them again).
import bmesh
bm = bmesh.new()
bm.from_mesh(M.data)
nv = len(bm.verts)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.to_mesh(M.data)
bm.free()
log(f"merged UV-seam vertices: {nv} -> {len(M.data.vertices)}")
if MIRROR:
    log("mirrored left-to-right (X scaled by -1, normals recalculated outward) so the held weapon is in the right hand")

V = np.array([v.co[:] for v in M.data.vertices])
zmin, zmax = V[:, 2].min(), V[:, 2].max()
H = zmax - zmin
log(f"model: {len(M.data.polygons)} faces, {len(V)} verts, height {H:.3f} m, feet at z={zmin:.3f}")


def sl(z0, z1):
    return V[(V[:, 2] >= zmin + z0 * H) & (V[:, 2] <= zmin + z1 * H)]


def z(f):
    return zmin + f * H


# torso depth centre: median y of the core of the 0.45-0.75H band
core = sl(0.45, 0.75)
core = core[np.abs(core[:, 0]) < 0.08 * H]
yc = float(np.median(core[:, 1])) if len(core) else 0.0

# legs: x centres of each side of the 0.15H slice (shins and boots, below most robes), hip half-width 0.06-0.09H
legs = sl(0.13, 0.17)
lx, legy, foot_r = {}, {}, {}
for side, sgn in (("l", 1), ("r", -1)):
    pts = legs[legs[:, 0] * sgn > 0.01 * H]
    lx[side] = sgn * float(np.clip(np.median(np.abs(pts[:, 0])) if len(pts) else 0.075 * H, 0.06 * H, 0.09 * H))
    legy[side] = float(np.median(pts[:, 1])) if len(pts) else yc
    d = np.hypot(pts[:, 0] - lx[side], pts[:, 1] - legy[side]) if len(pts) else np.array([0.05 * H])
    foot_r[side] = float(np.clip(np.percentile(d, 80), 0.03 * H, 0.08 * H))  # footprint radius of the shin slice
log(f"legs at x {lx['l']/H:+.3f}H / {lx['r']/H:+.3f}H, shin footprint radius {foot_r['l']/H:.3f}H / {foot_r['r']/H:.3f}H")

# shoulders: widest extent of 0.70-0.80H
sh = sl(0.70, 0.80)
half_w = {"l": float(np.percentile(sh[sh[:, 0] > 0][:, 0], 99)), "r": float(-np.percentile(sh[sh[:, 0] < 0][:, 0], 1))}
arm_r = 0.035 * H
shoulder_z = z(0.775)
# shoulder joint inset from the outline by the arm radius (wider figures have thicker arms)
shoulder_x = {s: float(np.clip(half_w[s] - max(arm_r, 0.25 * half_w[s]), 0.09 * H, 0.24 * H)) for s in ("l", "r")}
if os.environ.get("RIG_SHOULDER_X"):  # override (fraction of H), e.g. a shorter clavicle for slim figures
    shoulder_x = {k: float(os.environ["RIG_SHOULDER_X"]) * H for k in shoulder_x}
log(f"shoulders at x +-{shoulder_x['l']/H:.3f}H / {shoulder_x['r']/H:.3f}H")

# arm depth per side: capes behind the body drag the torso median back, so take the arm band's own depth,
# biased to the front (the arm hangs in front of any cape)
arm_y = {}
for s_, sg in (("l", 1), ("r", -1)):
    band = sl(0.45, 0.72)
    ax = np.abs(band[:, 0])
    pts = band[(band[:, 0] * sg > 0) & (ax > shoulder_x[s_] - 0.05 * H) & (ax < shoulder_x[s_] + 0.08 * H)]
    arm_y[s_] = float((np.percentile(pts[:, 1], 5) + np.percentile(pts[:, 1], 50)) / 2) if len(pts) > 10 else yc
log(f"arm depth y {arm_y['l']:+.3f} / {arm_y['r']:+.3f} m (torso {yc:+.3f} m)")

# arm direction from the outline below the shoulder: outer x per slice, fitted to a line
ARM_LEN = 0.42 * H  # shoulder to the end of the hand
arm_len = {"l": ARM_LEN, "r": ARM_LEN}
arm_dir = {}
for s, sgn in (("l", 1), ("r", -1)):
    if half_w[s] > 0.40 * H:  # a T-pose arm reaches ~0.5H; held weapons and fur can pass 0.3H
        arm_dir[s] = Vector((sgn, 0, 0))
        log(f"arm {s}: outline reaches {half_w[s]/H:.2f}H, arms already out (T-pose)")
        continue
    zs, xs = [], []
    for f in np.arange(0.55, 0.74, 0.02):  # above the hands, so a held weapon does not steer the fit
        p = sl(f, f + 0.02)
        p = p[p[:, 0] * sgn > 0]
        if len(p) > 5:
            zs.append(z(f + 0.01))
            xs.append(float(np.percentile(np.abs(p[:, 0]), 98)))
    slope = np.polyfit(zs, xs, 1)[0] if len(zs) >= 3 else 0.0  # d|x|/dz along the outline (negative = flares out going down)
    ang = math.degrees(math.atan(max(0.0, -slope)))
    ang = float(np.clip(ang, 5.0, 60.0))
    d = Vector((sgn * math.sin(math.radians(ang)), 0, -math.cos(math.radians(ang))))
    arm_dir[s] = d
    log(f"arm {s}: shoulder half-width {half_w[s]/H:.3f}H, outline slope {slope:.3f}, arm {ang:.0f} deg from vertical")
if NO_WEAPON and not CENTRE and not os.environ.get("RIG_NO_SYM") and "l" in arm_dir and "r" in arm_dir:
    # A-pose art is symmetric; a cloak or sleeve widens one side's outline, so the narrower side is the truer
    # shoulder: use its shoulder width, arm angle and arm depth for both sides
    n = min(("l", "r"), key=lambda k: half_w[k])
    o = "r" if n == "l" else "l"
    shoulder_x[o] = shoulder_x[n]
    arm_y[o] = arm_y[n]
    arm_dir[o] = Vector((-arm_dir[n].x, arm_dir[n].y, arm_dir[n].z))
    log(f"symmetric arms from the narrower side ({n}): shoulder {shoulder_x[n]/H:.3f}H, "
        f"arm {math.degrees(math.atan2(abs(arm_dir[n].x), -arm_dir[n].z)):.0f} deg from vertical")
# --arm-centreline: the forearm and hand hang clear of the body, so in each height slice they are the outer cluster
# beyond the widest gap in |x|. The arm runs from the shoulder to the lowest point of that cluster (the hand's end).
ARM_CLUSTER = {}
BELT_PROP = {}
def cone_arm(s_, sg, why):
    """A-pose arm search: the art holds the arms ~30-50 deg below horizontal, which horizontal slices cannot separate
    from the body. From the shoulder, the hand is the furthest point of the mesh inside the cone 42-88 deg from
    vertical (a cloak hanging down the side stays below 42 deg; the shoulder itself is near, so never the furthest).
    The arm cluster is the tube (0.045H in the front view, 0.07H in depth) from 35% of the way along to the hand."""
    sx = min(shoulder_x.values())  # a cloak widens one side's shoulder outline; the narrower one is the truer
    sh2 = np.array([sg * sx, shoulder_z])
    q = V[:, [0, 2]] - sh2
    ang = np.degrees(np.arctan2(q[:, 0] * sg, -q[:, 1]))
    dist = np.hypot(q[:, 0], q[:, 1])
    ok = (ang > 42) & (ang < 88) & (q[:, 0] * sg > 0)
    if ok.sum() < 20:
        return False
    far = np.nonzero(ok)[0][np.argsort(dist[ok])[-12:]]
    tip = V[far].mean(0)
    v2 = tip[[0, 2]] - sh2
    L = float(np.hypot(*v2))
    if L < 0.15 * H:
        return False
    d2 = v2 / L
    t = q @ d2
    r = np.abs(q @ np.array([-d2[1], d2[0]]))
    tube = (r < 0.045 * H) & (t > 0.35 * L) & (t < L + 0.03 * H)
    ay = float(np.median(V[tube & (t > 0.7 * L), 1])) if (tube & (t > 0.7 * L)).sum() > 5 else yc
    tube &= np.abs(V[:, 1] - ay) < 0.07 * H
    # the hand itself: the art's hands droop below the arm line, out of the tube; take everything near the tip
    # (outer side of the shoulder only), or the fingers fall to the cloak rules and hook down in the T-pose
    hand = (np.linalg.norm(V - tip, axis=1) < 0.07 * H) & (V[:, 0] * sg > sx + 0.05 * H)
    tube |= hand
    cl = V[tube]
    if len(cl) < 20:
        return False
    shoulder_x[s_] = sx
    arm_y[s_] = ay
    sh_ = Vector((sg * sx, ay, shoulder_z))
    v_ = Vector(tip[:]) - sh_
    v_.y = 0.0
    arm_len[s_] = v_.length
    arm_dir[s_] = v_.normalized()
    ARM_CLUSTER[s_] = cl
    log(f"arm {s_} (A-pose cone, {why}): hand end at x {tip[0]/H:+.3f}H z {(tip[2] - zmin)/H:.3f}H, arm length "
        f"{v_.length/H:.3f}H, {math.degrees(math.atan2(abs(v_.x), -v_.z)):.0f} deg from vertical, {len(cl)} arm-cluster vertices")
    return True


if CENTRE:
    sides = os.environ.get("RIG_CENTRE_SIDES", "lr")  # sides to fit; any other side mirrors a fitted one
    for s_, sg in (("l", 1), ("r", -1)):
        parts = []
        for f in np.arange(0.35, 0.66, 0.025):
            p = sl(f, f + 0.05)  # overlapping slices
            p = p[p[:, 0] * sg > 0]
            if len(p) < 10:
                continue
            ax_ = np.abs(p[:, 0])
            o = np.argsort(ax_)
            g = np.diff(ax_[o])
            i = int(g.argmax())
            if g[i] > 0.04 * H and ax_[o][i + 1] > 0.15 * H and len(o) - i - 1 >= 5:
                parts.append(p[o[i + 1:]])
        if len(parts) < 3 or s_ in CONE_SIDES:
            why = "forced by RIG_ARM_CONE" if len(parts) >= 3 else "no clear arm cluster in height slices"
            if cone_arm(s_, sg, why):
                continue
            log(f"arm {s_}: no clear arm cluster, keeping the outline fit")
            continue
        cl = np.concatenate(parts)
        if s_ not in sides:  # this side's outer cluster is not an arm (e.g. a sheathed weapon at the belt): pin it to the hips
            BELT_PROP[s_] = cl
            log(f"side {s_}: outer cluster of {len(cl)} vertices treated as a belt prop (hips), arm mirrored instead")
            continue
        zlow = cl[:, 2].min()
        tip = cl[cl[:, 2] < zlow + 0.05 * H].mean(0)
        tip[2] = zlow
        arm_y[s_] = float(cl[:, 1].mean())
        sh_ = Vector((sg * shoulder_x[s_], arm_y[s_], shoulder_z))
        v_ = Vector(tip[:]) - sh_
        arm_len[s_] = v_.length
        arm_dir[s_] = v_.normalized()
        ARM_CLUSTER[s_] = cl
        log(f"arm {s_} (centreline): hand end at x {tip[0]/H:+.3f}H z {(zlow - zmin)/H:.3f}H, arm length {v_.length/H:.3f}H, "
            f"{math.degrees(math.atan2(abs(v_.x), -v_.z)):.0f} deg from vertical, {len(cl)} arm-cluster vertices")
if CENTRE and len(ARM_CLUSTER) == 1:
    n_ = next(iter(ARM_CLUSTER))
    o_ = "r" if n_ == "l" else "l"
    shoulder_x[o_], arm_y[o_], arm_len[o_] = shoulder_x[n_], arm_y[n_], arm_len[n_]
    arm_dir[o_] = Vector((-arm_dir[n_].x, arm_dir[n_].y, arm_dir[n_].z))
    log(f"arm {o_}: mirrored from the centreline fit of arm {n_}")
rep["fit"] = {"H": round(H, 4), "torso_y": round(yc, 4), "leg_x": {k: round(v, 4) for k, v in lx.items()},
              "shoulder_half_width": {k: round(v, 4) for k, v in half_w.items()},
              "arm_dir": {k: [round(x, 3) for x in v] for k, v in arm_dir.items()}}

# ---------- targets
ARM = ["upperarm", "lowerarm", "wrist", "hand", "handslot"]
LEG = ["upperleg", "lowerleg", "foot", "toes"]


def arm_targets(s, direction):
    """Arm joint heads along `direction` with KayKit's segment proportions, scaled to ARM_LEN."""
    k0 = K[f"upperarm.{s}"]
    kl = (K[f"hand.{s}"] - k0).length + 0.112  # KayKit hand bone is 0.112 long
    sc = arm_len[s] / kl
    t = {}
    # KayKit T-pose arm, scaled, then rotated from its own direction to `direction`
    kdir = Vector((1 if s == "l" else -1, 0, 0))
    rot = kdir.rotation_difference(direction).to_matrix()
    base = Vector((shoulder_x[s] if s == "l" else -shoulder_x[s], arm_y[s], shoulder_z))
    for b in ARM:
        t[f"{b}.{s}"] = base + rot @ ((K[f"{b}.{s}"] - k0) * sc)
    return t, sc


T = {}  # final T-pose targets for the deform bones
T["root"] = Vector((0, 0, zmin))
T["hips"] = Vector((0, yc, z(0.52)))
T["spine"] = Vector((0, yc, z(0.60)))
T["chest"] = Vector((0, yc, z(0.70)))
T["head"] = Vector((0, yc, z(0.84)))
arm_scale = {}
for s in ("l", "r"):
    t, arm_scale[s] = arm_targets(s, Vector((1 if s == "l" else -1, 0, 0)))
    T.update(t)
    x = lx[s]
    ly = legy[s]
    T[f"upperleg.{s}"] = Vector((x, ly, z(0.50)))
    T[f"lowerleg.{s}"] = Vector((x, ly, z(0.27)))
    T[f"foot.{s}"] = Vector((x, ly, z(0.05)))
    T[f"toes.{s}"] = Vector((x, ly - 0.07 * H, z(0.012)))
POSED = dict(T)  # same joints in the model's own arm pose
for s in ("l", "r"):
    POSED.update(arm_targets(s, arm_dir[s])[0])

DEFORM = ["hips", "spine", "chest", "head"] + [f"{b}.{s}" for s in ("l", "r") for b in ARM[:-1] + LEG]
TAIL = {"hips": "spine", "spine": "chest", "chest": "head"}
for s in ("l", "r"):
    TAIL.update({f"upperarm.{s}": f"lowerarm.{s}", f"lowerarm.{s}": f"wrist.{s}", f"wrist.{s}": f"hand.{s}",
                 f"upperleg.{s}": f"lowerleg.{s}", f"lowerleg.{s}": f"foot.{s}", f"foot.{s}": f"toes.{s}"})


def tail_of(name, J):
    if name in TAIL:
        return J[TAIL[name]]
    if name == "head":
        return Vector((0, yc, zmax))
    if name.startswith("hand."):
        s = name[-1]
        return J[name] + (J[name] - J[f"wrist.{s}"]).normalized() * 0.05 * H
    if name.startswith("toes."):
        return J[name] + Vector((0, -0.05 * H, 0))
    raise KeyError(name)


# ---------- 3. helper armature in the model's pose, automatic weights
wa = bpy.data.armatures.new("W")
W = bpy.data.objects.new("W", wa)
bpy.context.scene.collection.objects.link(W)
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = W
W.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
for n in DEFORM:
    eb = wa.edit_bones.new(n)
    eb.head, eb.tail = POSED[n], tail_of(n, POSED)
for n in DEFORM:
    p = KPAR[n]
    while p and p not in DEFORM:
        p = KPAR[p]
    if p:
        wa.edit_bones[n].parent = wa.edit_bones[p]
bpy.ops.object.mode_set(mode="OBJECT")

bpy.ops.object.select_all(action="DESELECT")
M.select_set(True)
W.select_set(True)
bpy.context.view_layer.objects.active = W
res = bpy.ops.object.parent_set(type="ARMATURE_AUTO")
log(f"automatic weights: {res}")

# vertices heat weighting left empty -> envelope-style weights from the two nearest bone segments
vg = {g.index: g.name for g in M.vertex_groups}
segs = {n: (POSED[n], tail_of(n, POSED)) for n in DEFORM}


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


empty = [v.index for v in M.data.vertices if sum(g.weight for g in v.groups) < 1e-4]
per_bone_empty = {}
for i in empty:
    p = M.data.vertices[i].co
    d = sorted((seg_dist(p, a, b), n) for n, (a, b) in segs.items())[:2]
    w0, w1 = 1 / (d[0][0] + 1e-4) ** 2, 1 / (d[1][0] + 1e-4) ** 2
    for (dist, n), w in ((d[0], w0), (d[1], w1)):
        g = M.vertex_groups.get(n) or M.vertex_groups.new(name=n)
        g.add([i], w / (w0 + w1), "REPLACE")
        per_bone_empty[n] = per_bone_empty.get(n, 0) + 1
rep["weights"] = {"vertices": len(M.data.vertices), "heat_missed_vertices": len(empty),
                  "envelope_fallback_by_bone": per_bone_empty}
if empty:
    log(f"heat weighting missed {len(empty)} of {len(M.data.vertices)} vertices; envelope weights used there: {per_bone_empty}")
else:
    log("heat weighting covered every vertex")
bones_with_weight = sorted({vg_name for v in M.data.vertices for g in v.groups for vg_name in [M.vertex_groups[g.group].name] if g.weight > 0.01})
rep["weights"]["bones_with_weight"] = bones_with_weight
missing = [n for n in DEFORM if n not in bones_with_weight]
if missing:
    log(f"deform bones with no weight at all: {missing}")

# ---------- 3b. cloth: robe/cloak vertices that heat weighting gave to the legs or arms go to hips/spine/chest
for n in DEFORM:
    if M.vertex_groups.get(n) is None:
        M.vertex_groups.new(name=n)
col = {n: i for i, n in enumerate(DEFORM)}
nV = len(M.data.vertices)
Wt = np.zeros((nV, len(DEFORM)))
for v in M.data.vertices:
    for g in v.groups:
        nm = M.vertex_groups[g.group].name
        if nm in col:
            Wt[v.index, col[nm]] = g.weight
Wt /= np.maximum(Wt.sum(1, keepdims=True), 1e-9)
P = np.array([v.co[:] for v in M.data.vertices])
Zf = (P[:, 2] - zmin) / H


def segd(a, b):
    a, b = np.array(a[:]), np.array(b[:])
    ab = b - a
    t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(a + t[:, None] * ab - P, axis=1)


D = {n: segd(*segs[n]) for n in DEFORM}
legb = {s: [f"upperleg.{s}", f"lowerleg.{s}", f"foot.{s}"] for s in ("l", "r")}
d_leg_s = {s: np.min([D[n] for n in legb[s]], axis=0) for s in ("l", "r")}
d_leg = np.minimum(d_leg_s["l"], d_leg_s["r"])
near_l = d_leg_s["l"] <= d_leg_s["r"]
d_foot = np.minimum(D["foot.l"], D["foot.r"])
armb = [f"{b}.{s}" for s in ("l", "r") for b in ("upperarm", "lowerarm", "wrist", "hand")]
d_arm = np.min([D[n] for n in armb], axis=0)
armw = sum(Wt[:, col[n]] for n in armb)
handw = sum(Wt[:, col[f"{b}.{s}"]] for s in ("l", "r") for b in ("wrist", "hand"))
protect = handw > 0.5  # hands and whatever they hold
if NO_WEAPON:  # nothing held: robe beside the hand is not the hand
    d_hand = np.min([D[f"{b}.{s}"] for s in ("l", "r") for b in ("wrist", "hand")], axis=0)
    protect &= d_hand < 0.06 * H
hor = {s: np.hypot(P[:, 0] - lx[s], P[:, 1] - legy[s]) for s in ("l", "r")}
outside_fp = (Zf < 0.35) & (hor["l"] > 1.5 * foot_r["l"]) & (hor["r"] > 1.5 * foot_r["r"])

# arm thickness per side (bulky figures have arms far thicker than 0.06H): cloak = further than 0.06H or 1.4x the
# arm's own typical surface distance, whichever is larger
arm_thr = np.full(nV, 0.06 * H)
for s_ in ("l", "r"):
    side_b = [f"{b}.{s_}" for b in ("upperarm", "lowerarm", "wrist", "hand")]
    sw = sum(Wt[:, col[n]] for n in side_b)
    ds = np.min([D[n] for n in side_b], axis=0)
    core_d = ds[sw > 0.9]
    thick = float(np.percentile(core_d, 50)) if len(core_d) > 20 else 0.04 * H
    arm_thr[sw > 0] = max(0.06 * H, 1.4 * thick)
    rep.setdefault("arm_thickness", {})[s_] = round(thick / H, 4)
log(f"arm surface distance (median, of H): {rep['arm_thickness']}; cloak threshold "
    f"{max(0.06, 1.4 * rep['arm_thickness']['l']):.3f}H / {max(0.06, 1.4 * rep['arm_thickness']['r']):.3f}H")
arm_cloth = (armw > 0.3) & (d_arm > arm_thr) & ~protect
leg_cloth = ((Zf < 0.55) & ((d_leg > 0.07 * H) | outside_fp) & ~protect & ~arm_cloth
             & ~((armw > 0.5) & (d_arm < arm_thr)) & (d_foot > 0.04 * H))

up = np.clip((Zf - 0.60) / 0.10, 0, 1)  # arm cloak: chest above 0.7H, spine 0.6H, hips below 0.5H
low = np.clip((0.60 - Zf) / 0.10, 0, 1)
Wt[arm_cloth] = 0
Wt[arm_cloth, col["chest"]] = up[arm_cloth]
Wt[arm_cloth, col["spine"]] = (1 - up - low)[arm_cloth]
Wt[arm_cloth, col["hips"]] = low[arm_cloth]

sp = 0.5 * np.clip((Zf - 0.45) / 0.10, 0, 1)  # robe: hips, with spine near the waist
wl = 0.5 * np.clip(1 - (d_leg - 0.05 * H) / (0.05 * H), 0, 1)  # upper leg only within ~0.05H of the leg surface
Wt[leg_cloth] = 0
Wt[leg_cloth, col["hips"]] = ((1 - sp) * (1 - wl))[leg_cloth]
Wt[leg_cloth, col["spine"]] = (sp * (1 - wl))[leg_cloth]
for s, m in (("l", near_l), ("r", ~near_l)):
    Wt[leg_cloth & m, col[f"upperleg.{s}"]] = wl[leg_cloth & m]

# smooth the changed region plus one ring around it, 3 passes
E = np.array([e.vertices[:] for e in M.data.edges])
region = arm_cloth | leg_cloth
ring = region.copy()
ring[E[region[E[:, 0]], 1]] = True
ring[E[region[E[:, 1]], 0]] = True
deg = np.bincount(E.ravel(), minlength=nV).astype(float)
for _ in range(3):
    acc = np.zeros_like(Wt)
    np.add.at(acc, E[:, 0], Wt[E[:, 1]])
    np.add.at(acc, E[:, 1], Wt[E[:, 0]])
    nb = acc / np.maximum(deg, 1)[:, None]
    Wt[ring] = 0.5 * Wt[ring] + 0.5 * nb[ring]
if NO_WEAPON:
    chain = {s_: [col[f"{b}.{s_}"] for b in ("upperarm", "lowerarm", "wrist", "hand")] for s_ in ("l", "r")}
    d_hand = np.min([D[f"{b}.{s_}"] for s_ in ("l", "r") for b in ("wrist", "hand")], axis=0)
    # 1. arm-cluster vertices (centreline fit) weigh only on their own arm chain
    in_arm = np.zeros(nV, bool)
    for s_, cl in ARM_CLUSTER.items():
        key = {tuple(np.round(c, 6)) for c in cl}
        m_ = np.array([tuple(np.round(c, 6)) in key for c in P])
        in_arm |= m_
        ch = chain[s_]
        tot = Wt[m_][:, ch].sum(1)
        keep = Wt[m_][:, ch]
        nearest = np.argmin(np.stack([D[DEFORM[i]][m_] for i in ch], 1), 1)
        fill = np.zeros_like(keep)
        fill[np.arange(len(nearest)), nearest] = 1
        keep = np.where(tot[:, None] > 0.05, keep, fill)
        Wt[m_] = 0
        Wt[np.ix_(np.nonzero(m_)[0], ch)] = keep
    # 2. mantle/fur near the shoulder with arm weights but off the arm itself -> chest/spine
    mantle = np.zeros(nV, bool)
    for s_ in ARM_CLUSTER:
        sh_ = np.array(POSED[f"upperarm.{s_}"][:])
        near = np.linalg.norm(P - sh_, axis=1) < 0.12 * H
        mantle |= near & ~in_arm & (Wt[:, chain[s_]].sum(1) > 0.05) & (D[f"upperarm.{s_}"] > 0.06 * H)
    up_ = np.clip((Zf - 0.65) / 0.10, 0, 1)
    Wt[mantle] = 0
    Wt[mantle, col["chest"]] = up_[mantle]
    Wt[mantle, col["spine"]] = 1 - up_[mantle]
    # 3. skirt: below the waist nothing but the hand itself may weigh on an arm (hips + that side's upper leg)
    waist = (T["hips"].z - zmin) / H + 0.05
    arm_cols = chain["l"] + chain["r"]
    skirt = (Zf < waist) & (Wt[:, arm_cols].sum(1) > 0.01) & (d_hand > 0.05 * H) & ~in_arm
    moved = Wt[skirt][:, arm_cols].sum(1)
    Wt[np.ix_(np.nonzero(skirt)[0], arm_cols)] = 0
    sk_l = skirt & (P[:, 0] >= 0)
    sk_r = skirt & (P[:, 0] < 0)
    Wt[skirt, col["hips"]] += 0.7 * moved
    Wt[sk_l, col["upperleg.l"]] += 0.3 * moved[P[skirt, 0] >= 0]
    Wt[sk_r, col["upperleg.r"]] += 0.3 * moved[P[skirt, 0] < 0]
    # 4. belt props found on a side whose arm was mirrored: hips only
    prop = np.zeros(nV, bool)
    for s_, cl in BELT_PROP.items():
        key = {tuple(np.round(c, 6)) for c in cl}
        prop |= np.array([tuple(np.round(c, 6)) in key for c in P])
    Wt[prop] = 0
    Wt[prop, col["hips"]] = 1
    rep["weights"]["belt_prop_vertices"] = int(prop.sum())
    rep["weights"]["polish1"] = {"arm_cluster_vertices": int(in_arm.sum()), "mantle_vertices": int(mantle.sum()),
                                 "skirt_vertices_off_arms": int(skirt.sum()), "waist_fraction": round(float(waist), 3)}
    log(f"polish 1: {int(in_arm.sum())} arm-cluster vertices on their own chain, {int(mantle.sum())} mantle vertices to chest/spine, "
        f"{int(skirt.sum())} skirt vertices below {waist:.2f}H taken off the arms")
if CALM:
    # polish 2, cloth calm-down. (a) below the waist, anything off the leg itself (cloak, robe, skirt, tails) keeps at
    # most 30% leg weight, all of it on the upper leg (a shin weight swings cloth backwards when the knee bends), falling
    # smoothly to 0 by 0.10H from the leg; the rest goes to hips (spine near the waist). (b) cloak behind the trunk
    # (more than 0.06H behind its back surface), off the arms and legs: trunk only, by height.
    in_arm_ = in_arm if NO_WEAPON else np.zeros(nV, bool)
    waist2 = (T["hips"].z - zmin) / H + 0.05
    r_core = np.where(Zf > 0.30, 0.05 * H, 0.03 * H)  # thigh vs shin/boot radius around the bone (robes hide the legs: keep it tight)
    keep_leg = (d_leg < r_core) | (d_foot < 0.035 * H) | in_arm_ | protect
    t_ = np.clip((d_leg - r_core) / (0.02 * H), 0, 1)
    cap = (1 - t_) * 1.0 + t_ * 0.3 * np.clip(1 - (d_leg - r_core - 0.02 * H) / (0.08 * H), 0, 1)
    cloth = (Zf < waist2) & ~keep_leg
    nleg = 0
    for s_ in ("l", "r"):
        lc = [col[f"{b}.{s_}"] for b in ("upperleg", "lowerleg", "foot", "toes") if f"{b}.{s_}" in col]
        tot = Wt[:, lc].sum(1)
        m_ = cloth & (tot > 0)
        newl = np.minimum(tot, cap)
        spill = tot - newl
        Wt[np.ix_(np.nonzero(m_)[0], lc)] = 0
        Wt[m_, col[f"upperleg.{s_}"]] = newl[m_]
        spn = 0.5 * np.clip((Zf - (waist2 - 0.10)) / 0.10, 0, 1)
        Wt[m_, col["hips"]] += ((1 - spn) * spill)[m_]
        Wt[m_, col["spine"]] += (spn * spill)[m_]
        nleg += int(m_.sum())
    # back surface of the trunk per height band: 80th percentile depth of the core (|x| < 0.10H)
    behind = np.zeros(nV, bool)
    for z0 in np.arange(0.0, 0.80, 0.05):
        band = (Zf >= z0) & (Zf < z0 + 0.05)
        core_ = band & (np.abs(P[:, 0]) < 0.10 * H) & (d_leg > 0.0)
        if core_.sum() < 10:
            continue
        back = np.percentile(P[core_, 1], 80)
        behind |= band & (P[:, 1] > back + 0.06 * H)
    behind &= ~keep_leg & ~in_arm_ & ~protect & (Zf < 0.78)
    up2 = np.clip((Zf - 0.60) / 0.10, 0, 1)
    low2 = np.clip((0.60 - Zf) / 0.10, 0, 1)
    Wt[behind] = 0
    Wt[behind, col["chest"]] = up2[behind]
    Wt[behind, col["spine"]] = (1 - up2 - low2)[behind]
    Wt[behind, col["hips"]] = low2[behind]
    if os.environ.get("RIG_PROBE"):
        pr = np.array([float(x) for x in os.environ["RIG_PROBE"].split(",")])
        for i in np.argsort(np.linalg.norm(P - pr, axis=1))[:4]:
            log(f"PROBE {np.round(P[i], 3)} Zf {Zf[i]:.3f} d_leg {d_leg[i]/H:.3f}H r_core {r_core[i]/H:.3f}H d_foot {d_foot[i]/H:.3f}H "
                f"keep {keep_leg[i]} cloth {cloth[i]} cap {cap[i]:.2f} W " + str({DEFORM[j]: round(Wt[i, j], 2) for j in np.nonzero(Wt[i] > 0.01)[0]}))
    rep["weights"]["calm_cloth"] = {"below_waist_cloth_vertices": nleg, "behind_trunk_vertices": int(behind.sum()),
                                    "leg_cap": "1.0 at the leg surface -> 0.3 at +0.02H -> 0 at +0.10H, upper leg only"}
    log(f"calm cloth: {nleg} below-waist cloth vertices with leg weight capped (30%, upper leg only), "
        f"{int(behind.sum())} cloak vertices behind the trunk on hips/spine/chest only")
UNIRIG = os.environ.get("RIG_UNIRIG")  # UniRig skin output (FBX) of the same mesh: use its weights off the cloth
if UNIRIG:
    keep_objs = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(UNIRIG))
    new_objs = [o for o in bpy.data.objects if o not in keep_objs]
    UM = max((o for o in new_objs if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    UP = np.array([(UM.matrix_world @ v.co)[:] for v in UM.data.vertices])
    # align by bounding box (UniRig normalises the mesh it reads)
    lo, hi, lo2, hi2 = UP.min(0), UP.max(0), P.min(0), P.max(0)
    UP = (UP - (lo + hi) / 2) * ((hi2[2] - lo2[2]) / (hi[2] - lo[2])) + (lo2 + hi2) / 2
    ugn = [g.name for g in UM.vertex_groups]
    UW = np.zeros((len(UP), len(ugn)))
    for v in UM.data.vertices:
        for g in v.groups:
            UW[v.index, g.group] = g.weight
    from mathutils.kdtree import KDTree
    kd = KDTree(len(UP))
    for i, q in enumerate(UP):
        kd.insert(q, i)
    kd.balance()
    hits = [kd.find(q) for q in P]
    nn = np.array([h[1] for h in hits]); dist = np.array([h[2] for h in hits])
    UWp = UW[nn]
    # UniRig bone -> KayKit bone: the nearest fitted KayKit bone segment (mean distance of 7 points along the bone)
    off_cloth = ~(cloth | behind) if CALM else np.ones(nV, bool)
    UA = next(o for o in new_objs if o.type == "ARMATURE")
    scl = (hi2[2] - lo2[2]) / (hi[2] - lo[2])
    al = lambda v: (np.array((UA.matrix_world @ v)[:]) - (lo + hi) / 2) * scl + (lo2 + hi2) / 2

    def segd(pts, a_, b_):
        a_, b_ = np.array(a_[:]), np.array(b_[:])
        ab = b_ - a_
        t = np.clip(((pts - a_) @ ab) / max(ab @ ab, 1e-12), 0, 1)
        return np.linalg.norm(pts - (a_ + t[:, None] * ab), axis=1).mean()
    m_bone = {}
    for bn in UA.data.bones:
        if bn.name not in ugn:
            continue
        h_, t_ = al(bn.head_local), al(bn.tail_local)
        pts = h_ + np.linspace(0, 1, 7)[:, None] * (t_ - h_)
        m_bone[bn.name] = col[min(DEFORM, key=lambda n: segd(pts, *segs[n]))]
    W2 = np.zeros_like(Wt)
    for j, gname in enumerate(ugn):
        if gname in m_bone:
            W2[:, m_bone[gname]] += UWp[:, j]
    ok = off_cloth & (W2.sum(1) > 0.5) & (dist < 0.01 * H)
    Wt[ok] = W2[ok] / W2[ok].sum(1, keepdims=True)
    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    rep["weights"]["unirig"] = {"file": os.path.basename(UNIRIG), "unirig_bones": len(ugn), "vertices_taken": int(ok.sum()),
                                "match_distance_p95_H": round(float(np.percentile(dist, 95) / H), 4),
                                "bone_map": {k: DEFORM[v] for k, v in m_bone.items()}}
    log(f"UniRig weights on {int(ok.sum())} of {nV} vertices (cloth kept on calm-cloth/chains); {len(ugn)} UniRig bones "
        f"mapped onto {len(set(m_bone.values()))} KayKit bones; match distance p95 {np.percentile(dist, 95) / H:.4f}H")
CHAIN_BONES = []  # (name, head, tail, parent)
CHAIN_W = {}  # bone name -> (vertex indices, weights)
if CHAINS:
    # Cloth panels: the below-waist cloth and the cloak behind the trunk, split by direction around the trunk into
    # back / front / left / right. Each panel with enough vertices gets a chain of 3-4 bones hanging from the trunk
    # down its middle; the back panel and the cloak are weighted to their chain only (spring bones swing them), the
    # front and side panels keep the capped upper-leg share from the calm-cloth rule so legs do not poke through
    # them without physics, the rest of each vertex on its chain.
    pan = (cloth | behind) & ~keep_leg
    az = np.degrees(np.arctan2(P[:, 0], P[:, 1] - yc))  # 0 = straight behind (+Y), +90 = figure's left (+X)
    sector = np.where(np.abs(az) <= 55, 0, np.where(np.abs(az) >= 125, 1, np.where(az > 0, 2, 3)))
    names = ["back", "front", "left", "right"]
    legc = [col[f"upperleg.{s_}"] for s_ in ("l", "r")]
    for k, nm in enumerate(names):
        m_ = pan & (sector == k)
        if m_.sum() < 120:
            continue
        idx = np.nonzero(m_)[0]
        z_ = P[idx, 2]
        ztop, zbot = np.percentile(z_, 98), z_.min()
        if (ztop - zbot) < 0.12 * H:
            continue
        top = P[idx[z_ >= np.percentile(z_, 85)]].mean(0)
        bot = P[idx[z_ <= np.percentile(z_, 10)]].mean(0)
        top[2], bot[2] = ztop, zbot
        nb = 4 if (ztop - zbot) > 0.30 * H else 3
        joints_ = [top + (bot - top) * (j / nb) for j in range(nb + 1)]
        tz = (ztop - zmin) / H
        parent = "chest" if tz > 0.68 else "spine" if tz > 0.58 else "hips"
        u = np.clip((ztop - P[idx, 2]) / (ztop - zbot), 0, 1) * nb  # 0 at the top joint, nb at the hem
        legshare = Wt[np.ix_(idx, legc)].sum(1) if nm != "back" else np.zeros(len(idx))
        chainshare = 1 - legshare
        for j in range(nb):
            bn = f"cloth_{nm}_{j + 1}"
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            CHAIN_W[bn] = (idx, w)
            CHAIN_BONES.append((bn, Vector(joints_[j][:]), Vector(joints_[j + 1][:]),
                                parent if j == 0 else f"cloth_{nm}_{j}"))
        tot = sum(CHAIN_W[f"cloth_{nm}_{j + 1}"][1] for j in range(nb))
        for j in range(nb):
            bn = f"cloth_{nm}_{j + 1}"
            CHAIN_W[bn] = (idx, CHAIN_W[bn][1] / np.maximum(tot, 1e-9) * chainshare)
        keep_cols = np.zeros(len(DEFORM), bool)
        keep_cols[legc] = nm != "back"
        Wt[np.ix_(idx, np.nonzero(~keep_cols)[0])] = 0
        log(f"cloth chain {nm}: {nb} bones from {(ztop - zmin)/H:.2f}H to {(zbot - zmin)/H:.2f}H under {parent}, "
            f"{len(idx)} vertices" + ("" if nm == "back" else f" (mean upper-leg share kept {legshare.mean():.2f})"))
    rep["weights"]["cloth_chains"] = [b[0] for b in CHAIN_BONES]
chain_sum = np.zeros(nV)
for bn, (idx, w) in CHAIN_W.items():
    chain_sum[idx] += w
Wt[Wt < 0.01] = 0
Wt = Wt / np.maximum(Wt.sum(1, keepdims=True), 1e-9) * np.clip(1 - chain_sum, 0, 1)[:, None]
for bn, (idx, w) in CHAIN_W.items():
    g = M.vertex_groups.get(bn) or M.vertex_groups.new(name=bn)
    for vi, wv in zip(idx, w):
        if wv > 0.005:
            g.add([int(vi)], float(wv), "REPLACE")
for n, i in col.items():
    g = M.vertex_groups[n]
    g.remove(list(range(nV)))
    nz = np.nonzero(Wt[:, i])[0]
    for vi in nz:
        g.add([int(vi)], float(Wt[vi, i]), "REPLACE")
if os.environ.get("RIG_DEBUG"):
    for zr in ((0.35, 0.45), (0.45, 0.55), (0.55, 0.65), (0.65, 0.75)):
        m = (P[:, 0] < -0.15 * H) & (Zf >= zr[0]) & (Zf < zr[1])
        tot = Wt[m].sum(0)
        top = sorted(((round(float(tot[i] / max(m.sum(), 1)), 2), n) for n, i in col.items()), reverse=True)[:4]
        log(f"DEBUG x<-0.15H z{zr}: {int(m.sum())} verts, robe {int((m & leg_cloth).sum())}, cloak {int((m & arm_cloth).sum())}, top {top}")
    log(f"DEBUG posed lowerarm.r {POSED['lowerarm.r'][:]}, hand.r {POSED['hand.r'][:]}")
rep["weights"]["cloth"] = {"leg_cloth_vertices": int(leg_cloth.sum()), "arm_cloth_vertices": int(arm_cloth.sum()),
                           "protected_hand_vertices": int(protect.sum()), "smoothed_vertices": int(ring.sum())}
log(f"cloth reweighting: {int(leg_cloth.sum())} robe vertices from the legs to hips/spine, "
    f"{int(arm_cloth.sum())} cloak vertices from the arms to chest/spine, {int(protect.sum())} hand/weapon vertices kept, "
    f"{int(ring.sum())} smoothed")

# ---------- 4. pose the helper's arms into the T-pose and bake that into the mesh
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = W
W.select_set(True)
bpy.ops.object.mode_set(mode="POSE")
for s in ("l", "r"):
    pb = W.pose.bones[f"upperarm.{s}"]
    q = arm_dir[s].rotation_difference(Vector((1 if s == "l" else -1, 0, 0))).to_matrix().to_4x4()
    piv = POSED[f"upperarm.{s}"]
    pb.matrix = Matrix.Translation(piv) @ q @ Matrix.Translation(-piv) @ pb.matrix
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = M
M.select_set(True)
mod = next(m for m in M.modifiers if m.type == "ARMATURE")
bpy.ops.object.modifier_apply(modifier=mod.name)
mw = M.matrix_world.copy()
M.parent = None
M.matrix_world = mw
bpy.data.objects.remove(W, do_unlink=True)
log("mesh baked into KayKit's T-pose (arms raised from the model's pose)")

# ---------- 5. move KayKit's bones onto the fitted T-pose joints (translation only)
DEF_SET = set(DEFORM) | {"root", "handslot.l", "handslot.r"}
gscale = H / (K["head"].z + 0.25)  # rough KayKit-to-model scale for the IK/control bones


def target_for(name):
    if name in T:
        return T[name]
    # IK / control bones: keep their offset from the nearest deform joint, scaled
    anchor = min((n for n in T), key=lambda n: (K[n] - K[name]).length)
    s = arm_scale.get(name[-1], gscale) if "arm" in anchor or "hand" in anchor or "wrist" in anchor else gscale
    return T[anchor] + (K[name] - K[anchor]) * s


bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = R
R.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
eb = R.data.edit_bones
rolls_before = {b.name: (b.matrix.to_3x3().copy()) for b in eb}
for b in eb:
    b.use_connect = False
moves = {b.name: target_for(b.name) - b.head for b in eb}
for b in eb:
    b.translate(moves[b.name])
for bn, hd, tl, par in CHAIN_BONES:  # extra bones after KayKit's 41, for the game's SpringBoneSimulator3D
    nb_ = eb.new(bn)
    nb_.head, nb_.tail = hd, tl
    nb_.roll = 0.0
    nb_.parent = eb[par]
    nb_.use_connect = False
rot_err = max(max(abs(x) for row in (rolls_before[b.name] - b.matrix.to_3x3()) for x in row) for b in eb if b.name in rolls_before)
bpy.ops.object.mode_set(mode="OBJECT")
log(f"KayKit bones moved onto the fitted joints; largest change to any bone's rotation matrix: {rot_err:.2e}")

# bind
bpy.ops.object.select_all(action="DESELECT")
M.parent = R
mod = M.modifiers.new("Armature", "ARMATURE")
mod.object = R
for g in list(M.vertex_groups):
    if g.name not in R.data.bones:
        M.vertex_groups.remove(g)

if OUTLINE_N:
    me = M.data
    nV_ = len(me.vertices)
    co = np.empty(nV_ * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    _, gid = np.unique(np.round(co / 1e-5).astype(np.int64), axis=0, return_inverse=True); gid = gid.ravel()
    acc_ = np.zeros((gid.max() + 1, 3))
    for poly in me.polygons:
        nrm = np.array(poly.normal[:]) * poly.area
        for vi in poly.vertices:
            acc_[gid[vi]] += nrm
    ln = np.linalg.norm(acc_, axis=1, keepdims=True)
    cen = co.mean(0)
    radial = np.zeros_like(acc_); np.add.at(radial, gid, co - cen)
    weak = ln[:, 0] < 1e-9
    acc_[weak] = radial[weak]
    acc_ /= np.linalg.norm(acc_, axis=1, keepdims=True) + 1e-12
    for poly in me.polygons:
        poly.use_smooth = True
    loops_v = np.empty(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", loops_v)
    me.normals_split_custom_set([tuple(v) for v in acc_[gid[loops_v]]])
    rep["outline_normals"] = {"positions": int(gid.max() + 1), "vertices": nV_, "degenerate_positions": int(weak.sum())}
    log(f"outline normals: one normal per position for {gid.max() + 1} positions ({nV_} vertices; {int(weak.sum())} fell back to radial)")

# ---------- export
bpy.ops.object.select_all(action="DESELECT")
R.select_set(True)
M.select_set(True)
bpy.context.view_layer.objects.active = R
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True,
                          export_animations=False, export_skins=True, export_apply=False)


# ---------- check: exported bone rotations equal KayKit's
def glb_json(p):
    with open(p, "rb") as f:
        f.read(12)
        n, _ = struct.unpack("<I4s", f.read(8))
        return json.loads(f.read(n))


def joints(p):
    g = glb_json(p)
    skin = g["skins"][0]
    out = {}
    for j in skin["joints"]:
        nd = g["nodes"][j]
        out[nd["name"]] = (nd.get("rotation", [0, 0, 0, 1]), nd.get("translation", [0, 0, 0]))
    return out, g


kj, _ = joints(KNIGHT)
oj, og = joints(OUT)
qdiff = 0.0
for n, (q, _) in oj.items():
    if n in kj:
        a, b = np.array(q), np.array(kj[n][0])
        qdiff = max(qdiff, float(min(np.abs(a - b).max(), np.abs(a + b).max())))
rep["export"] = {"joints": len(oj), "joint_names_match_kaykit": sorted(oj) == sorted(kj),
                 "max_local_rotation_difference_vs_kaykit": round(qdiff, 6),
                 "animations": len(og.get("animations", [])), "faces": len(M.data.polygons)}
log(f"exported {OUT}: {len(oj)} joints (names match KayKit: {sorted(oj) == sorted(kj)}), "
    f"largest local-rotation difference from KayKit {qdiff:.2e}")
json.dump(rep, open(REPORT, "w"), indent=1)
