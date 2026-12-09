"""Skeleton-level checks on every clip of an animation GLB with KayKit bone names (headless Blender).

    blender -b --factory-startup -P qc_clips.py -- ANIMS.glb OUT.json

Per clip, sampled at 30 fps, in KayKit units (hips 0.406 above the ground):
 knee_flip_frames   knee more than 0.015 behind the hip-ankle line (bent backwards) while bent over 10 degrees
 elbow_flip_frames  elbow more than 0.015 in front of the shoulder-wrist line (bent the wrong way) while bent over 15 degrees
 foot_slide         for each foot, the fastest horizontal speed while that foot is planted (within 0.02 of its lowest
                    point in the clip and the lower of the two feet); in walk/run loops it is the treadmill speed
 hand_in_body_frames  a hand head inside the trunk (within 0.10 of the hips-to-head axis between hips and chest height)
"""
import json, math, os, sys
import bpy
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
IN, OUT = a[0], a[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=IN, bone_heuristic="BLENDER")
fps_src = bpy.context.scene.render.fps
A = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
ad = A.animation_data or A.animation_data_create()
mw = A.matrix_world
res = {}
def P(n, tail=False):
    pb = A.pose.bones[n]
    return np.array((mw @ (pb.tail if tail else pb.head))[:])
for act in sorted(bpy.data.actions, key=lambda x: x.name):
    name = act.name.split("|")[-1]
    ad.action = act
    if getattr(act, "slots", None):
        ad.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    n = int(round((f1 - f0) / fps_src * 30))
    fr = []
    for i in range(n + 1):
        f = f0 + i / 30 * fps_src
        bpy.context.scene.frame_set(int(f), subframe=f - int(f))
        d = {k: P(k) for k in ("hips", "chest", "head") + tuple(f"{b}.{s}" for b in ("upperleg", "lowerleg", "foot", "upperarm", "lowerarm", "wrist", "hand") for s in "lr")}
        # forward = hips bone's -Y in world? use the hips pose matrix: KayKit faces -Y at rest (Blender), so take R @ (0,-1,0)
        R = (mw.to_3x3() @ A.pose.bones["hips"].matrix.to_3x3() @ A.data.bones["hips"].matrix_local.to_3x3().inverted())
        d["fwd"] = np.array((R @ __import__("mathutils").Vector((0, -1, 0)))[:])
        fr.append(d)
    def off_line(a_, b_, c_, fwd):
        ab = c_ - a_; t = np.dot(b_ - a_, ab) / max(np.dot(ab, ab), 1e-9)
        return float(np.dot(b_ - (a_ + t * ab), fwd))
    def bend(a_, b_, c_):
        u, v = b_ - a_, c_ - b_
        return math.degrees(math.acos(np.clip(np.dot(u, v) / (np.linalg.norm(u) * np.linalg.norm(v) + 1e-9), -1, 1)))
    knee = elbow = inbody = 0
    for d in fr:
        for s in "lr":
            if bend(d[f"upperleg.{s}"], d[f"lowerleg.{s}"], d[f"foot.{s}"]) > 10 and off_line(d[f"upperleg.{s}"], d[f"lowerleg.{s}"], d[f"foot.{s}"], d["fwd"]) < -0.015:
                knee += 1
            if bend(d[f"upperarm.{s}"], d[f"lowerarm.{s}"], d[f"wrist.{s}"]) > 15 and off_line(d[f"upperarm.{s}"], d[f"lowerarm.{s}"], d[f"wrist.{s}"], d["fwd"]) > 0.015:
                elbow += 1
            h = d[f"hand.{s}"]; ax0, ax1 = d["hips"], d["head"]
            t = np.dot(h - ax0, ax1 - ax0) / np.dot(ax1 - ax0, ax1 - ax0)
            if d["hips"][2] <= h[2] <= d["chest"][2] and np.linalg.norm(h - (ax0 + t * (ax1 - ax0))) < 0.10:
                inbody += 1
    slide = {}
    for s, o in (("l", "r"), ("r", "l")):
        z = np.array([d[f"foot.{s}"][2] for d in fr]); zo = np.array([d[f"foot.{o}"][2] for d in fr])
        xy = np.array([d[f"foot.{s}"][:2] for d in fr])
        pl = (z < z.min() + 0.02) & (z <= zo + 1e-4)
        sp = [np.linalg.norm(xy[i + 1] - xy[i]) * 30 for i in range(len(fr) - 1) if pl[i] and pl[i + 1]]
        slide[s] = round(max(sp), 3) if sp else None
    res[name] = {"frames": len(fr), "knee_flip_frames": knee, "elbow_flip_frames": elbow, "foot_slide_max_u_per_s": slide, "hand_in_body_frames": inbody}
    print("[qc]", name, res[name])
json.dump(res, open(OUT, "w"), indent=1)
