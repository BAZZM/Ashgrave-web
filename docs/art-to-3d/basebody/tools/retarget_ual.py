"""Retarget Quaternius Universal Animation Library clips onto the KayKit skeleton, time-warped to KayKit's clip
lengths and key moments, and write anims_mj.glb (headless Blender).

    blender -b --factory-startup -P retarget_ual.py -- OUT.glb [REPORT.json]

Sources: ual/UAL1.glb, ual/UAL2.glb (Quaternius UAL 1 and 2, CC0) and the KayKit Skeleton_Warrior.glb (CC0; the
skeleton and clip lengths of the game's anims.glb). Both skeletons rest in a T-pose facing -Y (Blender), so each
mapped bone takes the source bone's world rotation change from its rest: R_kaykit = (R_src_pose R_src_rest^-1)
R_kaykit_rest. Unmapped KayKit bones (handslot, IK and control bones) keep their rest relative to their parent.
The hips also take the source hips' movement, scaled by the leg-length ratio (KayKit legs are about half as long).

Each clip: the source timeline (one or more UAL clips back to back) is time-warped piecewise linearly so that its
key moment (fastest right hand = sword contact, furthest reach for the stab, lowest hips for the death) lands at the
game's key time, start and end pinned to 0 and KayKit's length. Loops play n whole source cycles in KayKit's length,
so the last frame equals the first. Sampled at 30 fps. Clips with no UAL counterpart are KayKit's own, resampled.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
REP = os.path.abspath(sys.argv[sys.argv.index("--") + 2]) if len(sys.argv) > sys.argv.index("--") + 2 else OUT + ".json"
SKW = os.path.join(ROOT, "kaykit_skel", "addons", "kaykit_character_pack_skeletons", "Characters", "gltf", "Skeleton_Warrior.glb")
TARGET = os.environ.get("TARGET_RIG")  # another rig with KayKit's bones and rest orientations (e.g. base_slim.glb)
FPS = 30
SRC_FPS = 24  # glTF import turns seconds into frames at the scene's default 24 fps

# KayKit bone <- (UAL1 bone, UAL2 bone)
MAP = {"hips": ("DEF-hips", "pelvis"), "spine": ("DEF-spine.002", "spine_02"), "chest": ("DEF-spine.003", "spine_03"),
       "head": ("DEF-head", "Head")}
for k, u1, u2 in (("l", "L", "l"), ("r", "R", "r")):
    MAP.update({f"upperarm.{k}": (f"DEF-upper_arm.{u1}", f"upperarm_{u2}"), f"lowerarm.{k}": (f"DEF-forearm.{u1}", f"lowerarm_{u2}"),
                f"wrist.{k}": (f"DEF-hand.{u1}", f"hand_{u2}"), f"hand.{k}": (f"DEF-hand.{u1}", f"hand_{u2}"),
                f"upperleg.{k}": (f"DEF-thigh.{u1}", f"thigh_{u2}"), f"lowerleg.{k}": (f"DEF-shin.{u1}", f"calf_{u2}"),
                f"foot.{k}": (f"DEF-foot.{u1}", f"foot_{u2}"), f"toes.{k}": (f"DEF-toe.{u1}", f"ball_{u2}")})

# target clip -> source parts, warp keys [(target time, key kind)], loop cycles, strip ground travel
SPEC = {
    "Idle": dict(src=["Idle_Loop"], loop=1),
    "Idle_Combat": dict(src=["Sword_Idle"], loop=3),
    "Walking_A": dict(src=["Walk_Loop"], loop=1),
    "Running_A": dict(src=["Jog_Fwd_Loop"], loop=1),
    "1H_Melee_Attack_Slice_Horizontal": dict(src=["Sword_Attack"], keys=[(0.255, "peak")]),
    "1H_Melee_Attack_Chop": dict(kaykit=True),  # no overhead chop in UAL (its sword clips are combo pieces with spins and leaps)
    "1H_Melee_Attack_Stab": dict(src=["Punch_Cross"], keys=[(0.44, "reach")]),
    "Blocking": dict(src=["Idle_Shield_Loop"], loop=1),
    "Block_Hit": dict(src=["Shield_OneShot"], keys=[(0.133, "peak")]),
    "Hit_A": dict(src=["Hit_Chest"]),
    "Hit_B": dict(src=["Hit_Head"]),
    "PickUp": dict(src=["PickUp_Table"]),
    "Death_A": dict(src=["Death01"], keys=[(0.533, "hips_low")]),
    "Dodge_Left": dict(kaykit=True, strip=True),
    "Dodge_Right": dict(kaykit=True, strip=True),
    "Taunt": dict(src=["Punch_Enter"]),
    "Cheer": dict(src=["Dance_Loop"]),
    "Dodge_Forward": dict(kaykit=True, strip=True),
    "Dodge_Backward": dict(kaykit=True, strip=True),
    "Jump_Start": dict(src=["Jump_Start"]),
    "Jump_Idle": dict(src=["Jump_Loop"], loop=1),
    "Jump_Land": dict(src=["Jump_Land"]),
    "1H_Melee_Attack_Jump_Chop": dict(kaykit=True, strip=True),  # Sword_Regular_C is a spinning leap: tumbles on these figures
    "2H_Ranged_Aiming": dict(src=["Pistol_Idle_Loop"], loop=1),
    "2H_Ranged_Shoot": dict(src=["Pistol_Shoot"]),
    "Throw": dict(src=["OverhandThrow"]),
    "Spellcast_Shoot": dict(src=["Spell_Simple_Shoot"]),
    "Spellcast_Raise": dict(src=["Spell_Simple_Enter", "Spell_Simple_Idle_Loop"]),
}
ONLY = os.environ.get("CLIPS")  # comma list, for quick tests
if ONLY:
    SPEC = {k: v for k, v in SPEC.items() if k in ONLY.split(",")}

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def imp(path):
    before_o, before_a = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path, bone_heuristic="BLENDER")
    arm = next(o for o in bpy.data.objects if o not in before_o and o.type == "ARMATURE")
    for o in [o for o in bpy.data.objects if o not in before_o and o.type != "ARMATURE"]:
        bpy.data.objects.remove(o, do_unlink=True)
    return arm, {a.name: a for a in bpy.data.actions if a not in before_a}


KREF, KREF_ACTS = imp(SKW)  # KayKit's clips: lengths and the clips kept from KayKit
if TARGET:
    K, _ = imp(TARGET)
    K_ACTS = KREF_ACTS
else:
    K, _ = imp(SKW)  # the target (keyed)
    K_ACTS = KREF_ACTS
U1, U1_ACTS = imp(os.path.join(ROOT, "ual", "UAL1.glb"))
U2, U2_ACTS = imp(os.path.join(ROOT, "ual", "UAL2.glb"))
for a in (K, KREF, U1, U2):
    a.animation_data_create()
SRC = {}
for arm, acts, col in ((U1, U1_ACTS, 0), (U2, U2_ACTS, 1)):
    for n, a in acts.items():
        base = n.rsplit(".", 1)[0] if n.rsplit(".", 1)[-1].isdigit() else n  # Blender renames clashes (Jump_Start.002)
        SRC.setdefault(base, (arm, a, col))


def length_s(act):
    f0, f1 = act.frame_range
    return (f1 - f0) / SRC_FPS


def set_action(arm, act, t):
    ad = arm.animation_data
    if ad.action is not act:
        ad.action = act
        if getattr(act, "slots", None):
            ad.action_slot = act.slots[0]
    f = act.frame_range[0] + t * SRC_FPS
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))


def rot3(m):
    return m.to_3x3().normalized()


K_BONES = [b.name for b in K.data.bones]  # parents come before children
KMW = rot3(K.matrix_world)
K_REST = {b.name: b.matrix_local.copy() for b in K.data.bones}
K_REST_W = {n: KMW @ rot3(m) for n, m in K_REST.items()}
LEG_K = (K.data.bones["upperleg.l"].head_local - K.data.bones["foot.l"].head_local).length
U_REST = {}
for arm, col in ((U1, 0), (U2, 1)):
    mw = rot3(arm.matrix_world)
    names = {v[col] for v in MAP.values()}
    U_REST[col] = {n: mw @ rot3(arm.data.bones[n].matrix_local) for n in names}
    hb = arm.data.bones[MAP["hips"][col]]
    U_REST[col]["_hips"] = (arm.matrix_world @ hb.head_local).copy()
    th, ft = MAP["upperleg.l"][col], MAP["foot.l"][col]
    U_REST[col]["_leg"] = (arm.data.bones[th].head_local - arm.data.bones[ft].head_local).length * arm.matrix_world.to_scale()[0]
K_HIPS_REST = K.matrix_world @ K.data.bones["hips"].head_local
KREF_HIPS_REST = KREF.matrix_world @ KREF.data.bones["hips"].head_local
LEGLEN = {s_: ((K.data.bones[f"lowerleg.{s_}"].head_local - K.data.bones[f"upperleg.{s_}"].head_local).length,
               (K.data.bones[f"foot.{s_}"].head_local - K.data.bones[f"lowerleg.{s_}"].head_local).length) for s_ in "lr"}
K_ANKLE_REST = {s_: K.matrix_world @ K.data.bones[f"foot.{s_}"].head_local for s_ in "lr"}
for arm, col in ((U1, 0), (U2, 1)):
    for s_ in "lr":
        U_REST[col][f"_ankle_{s_}"] = arm.matrix_world @ arm.data.bones[MAP[f"foot.{s_}"][col]].head_local


def solve_pose(world_rot, hips_pos):
    """KayKit basis matrices from target world rotations of mapped bones and the hips' world position."""
    inv_kmw = KMW.inverted()
    pose = {}  # armature-space 4x4
    basis = {}
    for n in K_BONES:
        b = K.data.bones[n]
        rest = K_REST[n]
        if b.parent:
            pp = pose[b.parent.name]
            rel = K_REST[b.parent.name].inverted() @ rest
            head = (pp @ rel).to_translation()
        else:
            pp = None
            head = rest.to_translation()
        if n == "hips" and hips_pos is not None:
            head = K.matrix_world.inverted() @ hips_pos
        if n in world_rot:
            r = inv_kmw @ world_rot[n]
            m = Matrix.Translation(head) @ r.to_4x4()
        elif pp is not None:
            m = pp @ (K_REST[b.parent.name].inverted() @ rest)
            m = Matrix.Translation(head) @ rot3(m).to_4x4()
        else:
            m = rest.copy()
        pose[n] = m
        if pp is not None:
            basis[n] = (K_REST[b.parent.name].inverted() @ rest).inverted() @ pp.inverted() @ m
        else:
            basis[n] = rest.inverted() @ m
    return basis, pose


def sample_ual(arm, col, act, t):
    set_action(arm, act, t)
    mw = rot3(arm.matrix_world)
    wr = {}
    for kn, src in MAP.items():
        sn = src[col]
        pb = arm.pose.bones[sn]
        d = (mw @ rot3(pb.matrix)) @ U_REST[col][sn].inverted()
        wr[kn] = d @ K_REST_W[kn]
    hp = arm.matrix_world @ arm.pose.bones[MAP["hips"][col]].head
    feet = {}
    for s_ in "lr":
        sn = MAP[f"foot.{s_}"][col]
        d = (mw @ rot3(arm.pose.bones[sn].matrix)) @ U_REST[col][sn].inverted()
        fw = d @ Vector((0, -1, 0))
        feet[s_] = (arm.matrix_world @ arm.pose.bones[sn].head, math.atan2(fw.x, -fw.y))
    sample_ual.feet = feet
    return wr, hp, arm.matrix_world @ arm.pose.bones[MAP["hand.r"][col]].head


def leg_ik(wr, hips_pos, targets):
    """Two-bone IK on each leg so the ankle reaches targets[side] (world), knee kept in the FK bend plane."""
    _, pose = solve_pose(wr, hips_pos)
    kmw = K.matrix_world
    for s_ in "lr":
        H = kmw @ pose[f"upperleg.{s_}"].to_translation()
        Kf = kmw @ pose[f"lowerleg.{s_}"].to_translation()
        Af = kmw @ pose[f"foot.{s_}"].to_translation()
        T = targets[s_]
        a, b = LEGLEN[s_]
        dv = T - H
        dist = min(max(dv.length, abs(a - b) + 1e-4), (a + b) * 0.999)
        dirv = dv.normalized()
        pole = (Kf - H) - dirv * (Kf - H).dot(dirv)
        if pole.length < 1e-6:
            pole = wr["hips"] @ Vector((0, -1, 0))
            pole = pole - dirv * pole.dot(dirv)
        pole.normalize()
        x = (a * a - b * b + dist * dist) / (2 * dist)
        h = math.sqrt(max(a * a - x * x, 0.0))
        Kn = H + dirv * x + pole * h
        An = H + dirv * dist
        r1 = (Kf - H).rotation_difference(Kn - H).to_matrix()
        wr[f"upperleg.{s_}"] = r1 @ wr[f"upperleg.{s_}"]
        lo_fk = r1 @ (Af - Kf)
        r2 = lo_fk.rotation_difference(An - Kn).to_matrix()
        wr[f"lowerleg.{s_}"] = r2 @ r1 @ wr[f"lowerleg.{s_}"]
    return wr


def src_timeline(parts):
    segs, t0 = [], 0.0
    for p in parts:
        arm, act, col = SRC[p]
        L = length_s(act)
        segs.append((t0, t0 + L, arm, act, col))
        t0 += L
    return segs, t0


def at(segs, s):
    for a, b, arm, act, col in segs:
        if s <= b + 1e-9 or (a, b) == segs[-1][:2]:
            return arm, act, col, min(max(s - a, 0.0), b - a)


def find_key(segs, S, kind):
    ts = np.linspace(0, S, int(S * 120) + 2)
    hand, hips = [], []
    for s in ts:
        arm, act, col, tl = at(segs, s)
        _, hp, hr = sample_ual(arm, col, act, tl)
        hand.append(hr[:]); hips.append(hp[:])
    hand, hips = np.array(hand), np.array(hips)
    if kind == "peak":
        v = np.linalg.norm(np.diff(hand, axis=0), axis=1)
        return float(ts[int(v.argmax()) + 1])
    if kind == "reach":
        fwd = -(hand[:, 1] - hips[:, 1])  # forward is -Y
        return float(ts[int(fwd.argmax())])
    if kind == "hips_low":
        return float(ts[int(hips[:, 2].argmin())])
    raise ValueError(kind)


def warp_fn(pairs):
    tt, ss = zip(*pairs)
    return lambda t: float(np.interp(t, tt, ss))


report = {"fps": FPS, "clips": {}}
new_actions = []
for name, spec in SPEC.items():
    kact = K_ACTS[name]
    L = round(length_s(kact) * 30) / 30  # KayKit lengths are whole 1/30 s? keep exact value below
    L = length_s(kact)
    n = int(round(L * FPS))
    act = bpy.data.actions.new(name + "__mj")
    K.animation_data.action = act
    rec = {"length_s": round(L, 4), "frames": n + 1}
    if spec.get("kaykit"):
        rec["source"] = "KayKit (no UAL counterpart), resampled"
        h0 = None
        for i in range(n + 1):
            t = i / FPS
            set_action(KREF, kact, t)
            wr = {nm: KMW @ rot3(KREF.pose.bones[nm].matrix) for nm in K_BONES
                  if nm != "root" and not any(x in nm for x in ("IK", "control"))}
            hp = KREF.matrix_world @ KREF.pose.bones["hips"].head
            hp = K_HIPS_REST + (hp - KREF_HIPS_REST) * (K_HIPS_REST.z / KREF_HIPS_REST.z)  # KayKit hips motion, scaled to the target
            if h0 is None:
                h0 = hp.copy()
            if spec.get("strip"):
                hp = Vector((h0.x, h0.y, hp.z))
            basis, _ = solve_pose(wr, hp)
            for pb in K.pose.bones:
                m = basis[pb.name]
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = m.to_quaternion()
                pb.location = m.to_translation() if pb.name == "hips" else Vector()
                pb.keyframe_insert("rotation_quaternion", frame=i)
                pb.keyframe_insert("location", frame=i)
    else:
        segs, S = src_timeline(spec["src"])
        rec["source"] = " + ".join(f"{p} (UAL{SRC[p][2] + 1}, {length_s(SRC[p][1]):.3f} s)" for p in spec["src"])
        if spec.get("loop"):
            cyc = spec["loop"]
            warp = lambda t, S=S, cyc=cyc: (t / L * cyc * S) % S if t < L - 1e-9 else 0.0
            rec["warp"] = f"loop: {cyc} source cycle(s) of {S:.3f} s in {L:.4f} s"
        else:
            pairs = [(0.0, 0.0)]
            for tk, kind in spec.get("keys", []):
                sk = find_key(segs, S, kind)
                pairs.append((tk, sk))
                rec.setdefault("keys", []).append({"kind": kind, "target_s": tk, "source_s": round(sk, 3)})
            pairs.append((L, S))
            warp = warp_fn(pairs)
            rec["warp"] = "piecewise linear " + ", ".join(f"{a:.3f}<-{b:.3f}" for a, b in pairs)
        col0 = SRC[spec["src"][0]][2]
        scale = LEG_K / U_REST[col0]["_leg"]
        h_first = None
        for i in range(n + 1):
            t = i / FPS
            s = warp(t)
            arm, a_, col, tl = at(segs, s)
            wr, hp, _ = sample_ual(arm, col, a_, tl)
            d = (hp - U_REST[col]["_hips"]) * scale
            if h_first is None:
                h_first = d.copy()
            travel = Vector((d.x - h_first.x, d.y - h_first.y, 0)) if spec.get("strip") else Vector()
            if spec.get("strip"):
                d = Vector((h_first.x, h_first.y, d.z))
            if not spec.get("no_ik"):
                tg = {}
                for s_ in "lr":
                    sp, yaw = sample_ual.feet[s_]
                    corr = K_ANKLE_REST[s_] - U_REST[col][f"_ankle_{s_}"] * scale  # stance width/height of KayKit
                    corr = Matrix.Rotation(yaw, 3, "Z") @ corr
                    tg[s_] = sp * scale + corr - travel
                    tg[s_].z = max(tg[s_].z, K_ANKLE_REST[s_].z * 0.98)  # not below the ground
                wr = leg_ik(wr, K_HIPS_REST + d, tg)
            basis, _ = solve_pose(wr, K_HIPS_REST + d)
            for pb in K.pose.bones:
                m = basis[pb.name]
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = m.to_quaternion()
                pb.location = m.to_translation() if pb.name == "hips" else Vector()
                pb.keyframe_insert("rotation_quaternion", frame=i)
                pb.keyframe_insert("location", frame=i)
        rec["hips_scale"] = round(scale, 4)
    new_actions.append((name, act))
    report["clips"][name] = rec
    print("[retarget]", name, rec.get("source"), rec.get("warp"))

# ---- measure: planted-foot speed in walk/run (own units per second), loop seam
def foot_speed(act):
    K.animation_data.action = act
    if getattr(act, "slots", None):
        K.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    ys, zs = [], []
    for f in range(int(f0), int(f1) + 1):
        sc.frame_set(f)
        pl = [K.matrix_world @ K.pose.bones[f"foot.{s}"].head for s in "lr"]
        ys.append([p.y for p in pl]); zs.append([p.z for p in pl])
    ys, zs = np.array(ys), np.array(zs)
    low = zs.argmin(1)
    v = [(ys[i + 1, low[i]] - ys[i, low[i]]) * FPS for i in range(len(ys) - 1)]
    return float(np.median(v))  # foot moving backwards (+Y) while planted = forward ground speed


for name in ("Walking_A", "Running_A"):
    acts = dict(new_actions)
    if name in acts:
        report["clips"][name]["planted_foot_speed_u_per_s"] = round(foot_speed(acts[name]), 3)
        report["clips"][name]["kaykit_planted_foot_speed_u_per_s"] = round(foot_speed(K_ACTS[name]) * SRC_FPS / FPS, 3)

# ---- export: KayKit armature, the new actions only, one degenerate skinned triangle (Godot builds a Skeleton3D only
# for a skin that some mesh uses)
for o in (KREF, U1, U2):
    bpy.data.objects.remove(o, do_unlink=True)
keep = {a for _, a in new_actions}
for a in list(bpy.data.actions):
    if a not in keep:
        bpy.data.actions.remove(a)
for name, a in new_actions:
    a.name = name
me = bpy.data.meshes.new("skin_anchor")
me.from_pydata([(0, 0, 0), (0.0001, 0, 0), (0, 0, 0.0001)], [], [(0, 1, 2)])
ob = bpy.data.objects.new("skin_anchor", me)
sc.collection.objects.link(ob)
ob.parent = K
ob.vertex_groups.new(name="hips").add([0, 1, 2], 1.0, "REPLACE")
ob.modifiers.new("arm", "ARMATURE").object = K
K.animation_data.action = None
for pb in K.pose.bones:
    pb.matrix_basis = Matrix()
sc.render.fps = FPS
for a in keep:
    a.use_fake_user = True
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True,
                          export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
                          export_frame_step=1, export_optimize_animation_size=False, export_def_bones=False,
                          export_anim_single_armature=True, export_reset_pose_bones=True)
json.dump(report, open(REP, "w"), indent=1)
print("[retarget] wrote", OUT, len(new_actions), "clips")
