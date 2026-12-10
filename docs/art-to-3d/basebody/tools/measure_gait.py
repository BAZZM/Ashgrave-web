"""Measure gait loops in an animation GLB (KayKit bones, body metres, imported at 24 fps; clips sampled at 30 fps).
    blender -b --factory-startup -P measure.py -- ANIMS.glb CLIP[,CLIP] OUT.json
Per clip: cycle length; per foot the contact frames (ball of the foot = toes joint below GROUND_TOL above its lowest
height in the cycle, or ankle within tolerance of its lowest); planted-foot speed = median backward speed (+Y) of the
contact point over contact frames; left touchdown phase = first contact frame of the left foot after a non-contact
frame, / cycle. Also the legacy measure of retarget_ual.py (median over all frames of the lower ankle's +Y speed)."""
import bpy, sys, json, math
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
GLB, CLIPS, OUT = a[0], a[1].split(","), a[2]
TOL = 0.025
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=GLB, bone_heuristic="BLENDER")
fps_src = sc.render.fps / sc.render.fps_base
K = next(o for o in sc.objects if o.type == "ARMATURE")
acts = {}
for act in bpy.data.actions:
    acts.setdefault(act.name.split("|")[-1].split(".")[0], act)
res = {}
for clip in CLIPS:
    act = acts[clip]
    K.animation_data.action = act
    if getattr(act, "slots", None):
        K.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    L = (f1 - f0) / fps_src
    n = int(round(L * 30))
    P = []  # frame, side, (ankle xyz, ball xyz)
    for i in range(n + 1):
        f = f0 + i / 30 * fps_src
        sc.frame_set(int(f), subframe=f - int(f))
        P.append([[list(K.matrix_world @ K.pose.bones[f"{b}.{s}"].head) for b in ("foot", "toes")] for s in "lr"])
    P = np.array(P)  # (n+1, 2, 2, 3)
    rec = {"cycle_s": round(L, 4), "frames": n + 1}
    legacy = []
    for i in range(n):
        low = int(P[i, :, 0, 2].argmin())
        legacy.append((P[i + 1, low, 0, 1] - P[i, low, 0, 1]) * 30)
    rec["legacy_median_lower_ankle_speed"] = round(float(np.median(legacy)), 3)
    sp_all = []
    for si, s in enumerate("lr"):
        az, bz = P[:n, si, 0, 2], P[:n, si, 1, 2]
        con = (bz < bz.min() + TOL) | (az < az.min() + TOL)
        # contact point: the ball when it is down, else the ankle
        v = []
        for i in range(n):
            if con[i] and con[(i + 1) % n] :
                j = 1 if bz[i] < bz.min() + TOL else 0
                v.append((P[i + 1, si, j, 1] - P[i, si, j, 1]) * 30)
        sp_all += v
        td = [i for i in range(n) if con[i] and not con[i - 1]]
        rec[f"{s}_contact_frames"] = [int(i) for i in np.nonzero(con)[0]]
        rec[f"{s}_touchdown_phase"] = [round(i / n, 3) for i in td]
        rec[f"{s}_duty"] = round(float(con.mean()), 3)
        rec[f"{s}_contact_speed_med"] = round(float(np.median(v)), 3) if v else None
        rec[f"{s}_contact_speed_minmax"] = [round(float(min(v)), 2), round(float(max(v)), 2)] if v else None
        rec[f"{s}_lowest_ankle_z"] = round(float(az.min()), 4)
        rec[f"{s}_lowest_ball_z"] = round(float(bz.min()), 4)
    rec["planted_foot_speed"] = round(float(np.median(sp_all)), 3)
    res[clip] = rec
    print("[measure]", clip, json.dumps(rec))
json.dump(res, open(OUT, "w"), indent=1)
