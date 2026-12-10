"""Trunk and head pitch per loop: trunk = hips joint -> head joint (neck base) from vertical; head = head bone axis
from vertical; positive = leaning forward (-Y). Mean / min / max over the cycle (30 fps)."""
import bpy, sys, json, math, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=a[0], bone_heuristic="BLENDER"); fps = sc.render.fps / sc.render.fps_base
K = next(o for o in sc.objects if o.type == "ARMATURE"); acts = {x.name.split("|")[-1].split(".")[0]: x for x in bpy.data.actions}
out = {}
for clip in a[1].split(","):
    act = acts[clip]; K.animation_data.action = act
    if getattr(act, "slots", None): K.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range; n = int(round((f1 - f0) / fps * 30))
    tp, hp = [], []
    for i in range(n):
        f = f0 + i / 30 * fps; sc.frame_set(int(f), subframe=f - int(f))
        h = K.matrix_world @ K.pose.bones["hips"].head; nk = K.matrix_world @ K.pose.bones["head"].head
        hd = K.matrix_world @ K.pose.bones["head"].tail
        tp.append(math.degrees(math.atan2(-(nk - h).y, (nk - h).z))); hp.append(math.degrees(math.atan2(-(hd - nk).y, (hd - nk).z)))
    out[clip] = dict(trunk_mean=round(float(np.mean(tp)), 1), trunk_min=round(min(tp), 1), trunk_max=round(max(tp), 1),
                     head_mean=round(float(np.mean(hp)), 1), head_min=round(min(hp), 1), head_max=round(max(hp), 1))
    print("[pitch]", clip, json.dumps(out[clip]))
if len(a) > 2: json.dump(out, open(a[2], "w"), indent=1)
