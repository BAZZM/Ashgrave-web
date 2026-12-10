"""GAIT LOOPS (Jog_A, Sprint_A) for anims_slim: a copy of retarget_ual.py whose main section is replaced (see below);
the export holds only the new clips, merged into anims_slim.glb by merge_gait.py. Original header follows.

Retarget Quaternius Universal Animation Library clips onto the KayKit skeleton, time-warped to KayKit's clip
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

ROOT = os.environ.get("TRELLIS_ROOT", r"C:/Users/basim/dev/trellis")  # ual/ and kaykit_skel/ live here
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

# ---- gait loops added on top of anims_slim (see the header of the main section below)
GAIT = {
    "Jog_A": dict(src="Jog_Fwd_Loop", L=0.7667, speed=3.0, lean=0.0, arm_gain=1.0),
    "Sprint_A": dict(src="Sprint_Loop", L=0.5333, speed=6.8, lean=12.0, arm_gain=1.6, swing_gain=1.25),
    # Sprint_A with the trunk at ~60% of its pitch and the head raised to a level gaze (for heavy two-handed carries)
    "Sprint_B": dict(src="Sprint_Loop", L=0.5333, speed=6.8, lean=-7.6, head_extra=-20.0, arm_gain=1.6, swing_gain=1.25),
}
if os.environ.get("GAIT_PARAMS"):  # JSON overrides for quick iteration, e.g. {"Sprint_A": {"lean": 8}}
    for k, v in json.loads(os.environ["GAIT_PARAMS"]).items():
        GAIT[k].update(v)
ONLY = os.environ.get("CLIPS")
if ONLY:
    GAIT = {k: v for k, v in GAIT.items() if k in ONLY.split(",")}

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
        # knee side from the FK leg's own bend (not from the new hip-target line, which flips sign when the FK leg is
        # nearly straight), nudged toward the body's horizontal forward so a straight leg still bends forward
        fkdir = (Af - H).normalized()
        fwd = (wr["hips"] @ K_REST_W["hips"].inverted()) @ Vector((0, -1, 0))  # body forward (rest faces -Y)
        fwd.z = 0
        pole = (Kf - H) - fkdir * (Kf - H).dot(fkdir) + fwd.normalized() * 0.03
        pole = pole - dirv * pole.dot(dirv)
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

# ======================================================================================================================
# Gait loops (Jog_A, Sprint_A). Same retarget as the library clips (world rotation delta per mapped bone, hips motion
# in body metres, leg IK onto the source feet with this body's stance), plus:
#  * a per-cycle time warp: the source cycle (S s) plays in L s; within it each foot's ground contact (ball of the
#    foot within CONTACT_TOL of its lowest) is stretched or squeezed to D = contact sweep / speed, the flight phases
#    take the rest, so the planted foot moves backwards at `speed` body m/s;
#  * foot-contact correction: during contact the ball of the foot is driven on a straight line at ground height at
#    constant speed between the source's touchdown and lift-off points (the leg IK solves the rest), so it does not
#    slide relative to a figure moving at `speed`;
#  * optional extra forward lean of the trunk (deg, pelvis, spine, chest and arms; the head 40% of it, plus head_extra) and arm swing gain (shoulder swing about its
#    cycle mean, relative to the chest).
# ======================================================================================================================
CONTACT_TOL = 0.02
UPPER = ["spine", "chest", "head"] + [f"{b}.{s}" for s in "lr" for b in ("upperarm", "lowerarm", "wrist", "hand")]
DESC = {s: [f"{b}.{s}" for b in ("lowerarm", "wrist", "hand")] for s in "lr"}
KMW4 = K.matrix_world
BALL_OFF = {s: KMW4.to_3x3() @ (K_REST[f"toes.{s}"].to_translation() - K_REST[f"foot.{s}"].to_translation()) for s in "lr"}
BALL_GROUND = {s: (KMW4 @ K_REST[f"toes.{s}"].to_translation()).z for s in "lr"}


def foot_targets(col, scale, d):
    tg = {}
    for s_ in "lr":
        sp, yaw = sample_ual.feet[s_]
        corr = K_ANKLE_REST[s_] - U_REST[col][f"_ankle_{s_}"] * scale
        corr = Matrix.Rotation(yaw, 3, "Z") @ corr
        tg[s_] = sp * scale + corr
        tg[s_].z = max(tg[s_].z, K_ANKLE_REST[s_].z * 0.98)
    return tg


def ball_of(wr, s_, ankle):
    return ankle + (wr[f"foot.{s_}"] @ K_REST_W[f"foot.{s_}"].inverted()) @ BALL_OFF[s_]


def windows(ss, z, ground):
    """Contact window [start, end] (source s) of one foot: the longest periodic run of z < min + tol."""
    con = z < ground + CONTACT_TOL
    n = len(con)
    best = None
    for i in range(n):
        if con[i] and not con[i - 1]:
            j = i
            while con[(j + 1) % n] and (j + 1) % n != i:
                j += 1
            ln = j - i
            if best is None or ln > best[1] - best[0]:
                best = (i, j)
    return best  # sample indices (j may exceed n-1 -> wrap)


def amp_rel(wr, bone, parent, mean_q, gain):
    rel = (wr[parent].inverted() @ wr[bone]).to_quaternion()
    dev = rel @ mean_q.inverted()
    ax, ang = dev.to_axis_angle()
    if ang > math.pi:
        ang -= 2 * math.pi
    new_rel = Quaternion(ax, ang * gain) @ mean_q
    new_w = wr[parent] @ new_rel.to_matrix()
    return new_w @ wr[bone].inverted()  # world delta for the bone and its children


report = {"fps": FPS, "clips": {}}
new_actions = []
for name, spec in GAIT.items():
    arm, sact, col = SRC[spec["src"]]
    S = length_s(sact)
    L = spec["L"]
    n = int(round(L * FPS))
    scale = LEG_K / U_REST[col]["_leg"]
    # ---- pre-pass over the source cycle: ball-of-foot positions on this body
    NS = 240
    ss = np.arange(NS) * S / NS
    balls = {s_: [] for s_ in "lr"}
    for s in ss:
        wr, hp, _ = sample_ual(arm, col, sact, s)
        d = (hp - U_REST[col]["_hips"]) * scale
        tg = foot_targets(col, scale, d)
        for s_ in "lr":
            balls[s_].append(ball_of(wr, s_, tg[s_]))
    win = {}
    for s_ in "lr":
        z = np.array([b.z for b in balls[s_]])
        if os.environ.get("GAIT_DEBUG"):
            print("[zdbg]", name, s_, " ".join(f"{v:.3f}" for v in z[::4]), "/ y", " ".join(f"{b.y:.2f}" for b in balls[s_][::4]))
        i, j = windows(ss, z, BALL_GROUND[s_])
        b_td, b_lo = balls[s_][i % NS].copy(), balls[s_][j % NS].copy()
        b_td.z = b_lo.z = BALL_GROUND[s_]
        sweep = (b_lo - b_td).length
        win[s_] = dict(s_td=ss[i % NS], s_len=(j - i) * S / NS, b_td=b_td, b_lo=b_lo, sweep=sweep, D=sweep / spec["speed"])
    # ---- warp knots, relative to the left touchdown (source u = s - s_tdL, target tr = t - t0)
    sL, sR = win["l"], win["r"]
    uR = (sR["s_td"] - sL["s_td"]) % S
    tR = uR * L / S
    U = [0.0, sL["s_len"], uR, uR + sR["s_len"], S]
    T = [0.0, sL["D"], tR, tR + sR["D"], L]
    assert all(b > a for a, b in zip(T, T[1:])) and all(b > a for a, b in zip(U, U[1:])), (T, U)
    t0 = sL["s_td"] * L / S  # so that clip time 0 is near source time 0

    def src_time(t):
        tr = (t + t0) % L
        return (sL["s_td"] + float(np.interp(tr, T, U))) % S, tr
    # ---- arm swing means (relative to the chest), for the gain
    def cycle_mean(bone, parent):
        acc, q0 = None, None
        for i in range(n):
            wr, _, _ = sample_ual(arm, col, sact, src_time(i / FPS)[0])
            q = (wr[parent].inverted() @ wr[bone]).to_quaternion()
            if acc is None:
                acc, q0 = Quaternion((0, 0, 0, 0)), q
            if q.dot(q0) < 0:
                q = -q
            acc = acc + q
        return acc.normalized()
    means = {s_: cycle_mean(f"upperarm.{s_}", "chest") for s_ in "lr"} if spec["arm_gain"] != 1.0 else {}
    lmeans = {s_: cycle_mean(f"upperleg.{s_}", "hips") for s_ in "lr"} if spec.get("swing_gain", 1.0) != 1.0 else {}
    act = bpy.data.actions.new(name + "__gait")
    K.animation_data.action = act
    lean = Matrix.Rotation(math.radians(spec["lean"]), 3, "X")
    lean_head = Matrix.Rotation(math.radians(spec["lean"] * 0.4 + spec.get("head_extra", 0.0)), 3, "X")
    for i in range(n + 1):
        s, tr = src_time(i / FPS)
        wr, hp, _ = sample_ual(arm, col, sact, s)
        d = (hp - U_REST[col]["_hips"]) * scale
        for s_ in means:
            dw = amp_rel(wr, f"upperarm.{s_}", "chest", means[s_], spec["arm_gain"])
            for b in [f"upperarm.{s_}"] + DESC[s_]:
                wr[b] = dw @ wr[b]
        tg = foot_targets(col, scale, d)
        if lmeans:  # wider thigh swing in flight only: weight sin(pi * swing phase), 0 at touchdown and lift-off
            _, pose0 = solve_pose(wr, K_HIPS_REST + d)
            for s_, td_t in (("l", 0.0), ("r", tR)):
                x = (tr - td_t) % L
                D_ = win[s_]["D"]
                if x > D_:
                    g = 1 + (spec["swing_gain"] - 1) * math.sin(math.pi * (x - D_) / (L - D_))
                    dw = amp_rel(wr, f"upperleg.{s_}", "hips", lmeans[s_], g)
                    for b in (f"upperleg.{s_}", f"lowerleg.{s_}", f"foot.{s_}", f"toes.{s_}"):
                        wr[b] = dw @ wr[b]
            _, pose1 = solve_pose(wr, K_HIPS_REST + d)
            for s_ in "lr":
                tg[s_] = tg[s_] + KMW4.to_3x3() @ (pose1[f"foot.{s_}"].to_translation() - pose0[f"foot.{s_}"].to_translation())
                tg[s_].z = max(tg[s_].z, K_ANKLE_REST[s_].z * 0.98)
        if spec["lean"] or spec.get("head_extra"):  # the whole trunk tips forward about the hips (pelvis included; after the thigh gain, which works relative to the source pelvis); the head keeps its gaze up; head_extra (deg, negative = up) turns the head about the neck base
            for b in ["hips"] + UPPER:
                wr[b] = (lean_head if b == "head" else lean) @ wr[b]
        for s_, td_t in (("l", 0.0), ("r", tR)):
            w = win[s_]
            x = (tr - td_t) % L
            if x <= w["D"] + 1e-9:
                b = w["b_td"].lerp(w["b_lo"], x / w["D"])
                ank = b - (wr[f"foot.{s_}"] @ K_REST_W[f"foot.{s_}"].inverted()) @ BALL_OFF[s_]
                ank.z = max(ank.z, K_ANKLE_REST[s_].z * 0.98)
                tg[s_] = ank
        wr = leg_ik(wr, K_HIPS_REST + d, tg)
        basis, _ = solve_pose(wr, K_HIPS_REST + d)
        for pb in K.pose.bones:
            m = basis[pb.name]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = m.to_quaternion()
            pb.location = m.to_translation() if pb.name == "hips" else Vector()
            pb.keyframe_insert("rotation_quaternion", frame=i)
            pb.keyframe_insert("location", frame=i)
    rec = {"length_s": round(L, 4), "frames": n + 1,
           "source": f"{spec['src']} (UAL{col + 1}, {S:.3f} s)",
           "warp": (f"loop: 1 source cycle of {S:.3f} s in {L:.4f} s ({S / L:.3f}x); ground contact "
                    f"{sL['s_len']:.3f}/{sR['s_len']:.3f} s -> {sL['D']:.3f}/{sR['D']:.3f} s (l/r), foot planted at "
                    f"{spec['speed']} m/s"),
           "hips_scale": round(scale, 4)}
    if spec["lean"]:
        rec["extra_lean_deg"] = spec["lean"]
    if spec.get("head_extra"):
        rec["extra_head_pitch_deg"] = spec["head_extra"]
    if spec["arm_gain"] != 1.0:
        rec["arm_swing_gain"] = spec["arm_gain"]
    if spec.get("swing_gain", 1.0) != 1.0:
        rec["thigh_swing_gain_in_flight"] = spec["swing_gain"]
    rec["ground_contact_s"] = {s_: round(w["D"], 4) for s_, w in win.items()}
    rec["left_touchdown_s"] = round((L - t0) % L, 4)
    new_actions.append((name, act))
    report["clips"][name] = rec
    print("[gait]", name, json.dumps(rec))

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
