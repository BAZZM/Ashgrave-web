"""Render a rigged figure in three KayKit poses (headless Blender, Workbench), as a 3 x 2 sheet.

    blender -b --factory-startup -P rig_poses.py -- RIGGED.glb OUT.png

Clips come from KayKit's Knight.glb (same bone names; both imported with bone_heuristic=BLENDER so the bone
frames agree). Columns: bind (T-pose), Idle, Walking_A mid-stride, 1H_Melee_Attack_Chop at the top of the swing;
top row three-quarter front, bottom row three-quarter back.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
KNIGHT = os.path.join(ROOT, "kaykit", "addons", "kaykit_character_pack_adventures", "Characters", "gltf", "Knight.glb")
RIG, OUT = [os.path.abspath(p) for p in sys.argv[sys.argv.index("--") + 1:][:2]]
TILE = (420, 560)
ARM_DEG = float(os.environ.get("ARM_DEG", "0"))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=KNIGHT, bone_heuristic="BLENDER")
for o in list(bpy.context.scene.objects):
    bpy.data.objects.remove(o, do_unlink=True)  # keep only the actions
bpy.ops.import_scene.gltf(filepath=RIG, bone_heuristic="BLENDER")
A = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
ad = A.animation_data or A.animation_data_create()
sc = bpy.context.scene


def use(action, frame):
    act = bpy.data.actions[action]
    ad.action = act
    if getattr(ad, "action_slot", None) is None and getattr(act, "slots", None):
        ad.action_slot = act.slots[0]
    sc.frame_set(int(frame), subframe=frame - int(frame))
    bpy.context.view_layer.update()
    if ARM_DEG:  # game-side correction: turn each upper arm further down about the figure's forward axis
        for side, sg in (("l", 1), ("r", -1)):
            pb = A.pose.bones[f"upperarm.{side}"]
            piv = pb.head.copy()
            q = Matrix.Rotation(math.radians(sg * ARM_DEG), 4, "Y")
            pb.matrix = Matrix.Translation(piv) @ q @ Matrix.Translation(-piv) @ pb.matrix
        bpy.context.view_layer.update()
        # freeze the corrected pose: otherwise the render re-evaluates the clip and drops the correction
        basis = {b.name: b.matrix_basis.copy() for b in A.pose.bones}
        ad.action = None
        for b in A.pose.bones:
            b.matrix_basis = basis[b.name]
        bpy.context.view_layer.update()


def head(b):
    return A.matrix_world @ A.pose.bones[b].head


def pick(action, score):
    act = bpy.data.actions[action]
    f0, f1 = act.frame_range
    best = max(np.linspace(f0, f1, 40), key=lambda f: (use(action, f), score())[1])
    return float(best)


SET = os.environ.get("POSE_SET", "v2")
walk_f = pick("Walking_A", lambda: abs(head("foot.l").y - head("foot.r").y))
if SET == "v3":  # idle, walk, run, slash
    run_f = pick("Running_A", lambda: abs(head("foot.l").y - head("foot.r").y))
    slash_f = pick("1H_Melee_Attack_Slice_Diagonal", lambda: -head("hand.r").y + head("hand.r").z)
    POSES = [("bind", None, 0), ("Idle", "Idle", 0.0), ("Walking_A", "Walking_A", walk_f),
             ("Running_A", "Running_A", run_f), ("1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Diagonal", slash_f)]
else:
    chop_f = pick("1H_Melee_Attack_Chop", lambda: head("hand.r").z)
    POSES = [("bind (T-pose)", None, 0), ("Idle", "Idle", 0.0), ("Walking_A", "Walking_A", walk_f),
             ("1H_Melee_Attack_Chop", "1H_Melee_Attack_Chop", chop_f)]
print("[rig_poses] frames", [(p[0], round(p[2], 1)) for p in POSES])


# arm float: how far the hands sit out from the body, sideways from the hips' centre line, and the gap from each
# hand to the nearest torso vertex (deformed mesh; torso = vertices weighted mostly to hips/spine/chest)
def arm_float(label):
    me = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    dg = bpy.context.evaluated_depsgraph_get()
    ev = me.evaluated_get(dg)
    co = np.array([(me.matrix_world @ v.co)[:] for v in ev.data.vertices])
    gi = {g.index: g.name for g in me.vertex_groups}
    torso = np.array([sum(g.weight for g in v.groups if gi.get(g.group) in ("hips", "spine", "chest")) > 0.6
                      for v in me.data.vertices])
    hc = head("hips")
    out = {}
    for s in ("l", "r"):
        h = head(f"hand.{s}")
        out[s] = {"side_m": round(abs(h.x - hc.x), 3),
                  "gap_to_torso_m": round(float(np.min(np.linalg.norm(co[torso] - np.array(h[:]), axis=1))), 3)}
    # cloth streaming: below-hips surface more than 0.1 m from the leg bones at rest (robe, cloak, tails), moved with the
    # hips taken out: 95th percentile and max of how far it travels from its rest place (metres)
    if CLOTH.any():
        dmov = np.linalg.norm((co[CLOTH] - CO0[CLOTH]) - np.array((hc - HIPS0)[:]), axis=1)
        out["cloth_move_p95_m"] = round(float(np.percentile(dmov, 95)), 3)
        out["cloth_move_max_m"] = round(float(dmov.max()), 3)
    print("[rig_poses] ARMFLOAT", label, out)
    return out


# rest pose: which vertices are cloth (below the hips, > 0.1 m from every leg bone)
ad.action = None
for pb in A.pose.bones:
    pb.matrix_basis.identity()
bpy.context.view_layer.update()
_me = next(o for o in bpy.context.scene.objects if o.type == "MESH")
CO0 = np.array([(_me.matrix_world @ v.co)[:] for v in _me.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.vertices])
HIPS0 = head("hips")


def _segd(P, a, b):
    a, b = np.array(a[:]), np.array(b[:])
    ab = b - a
    t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(a + t[:, None] * ab - P, axis=1)


_dl = np.min([_segd(CO0, A.matrix_world @ A.data.bones[f"{b}.{s}"].head_local, A.matrix_world @ A.data.bones[f"{b}.{s}"].tail_local)
              for s in ("l", "r") for b in ("upperleg", "lowerleg", "foot")], axis=0)
CLOTH = (CO0[:, 2] < HIPS0.z) & (_dl > 0.10)
print("[rig_poses] cloth vertices (rest, below hips, >0.1 m from legs):", int(CLOTH.sum()))
FLOAT = {}
for label, action, f in POSES[1:4 if SET == "v3" else 3]:
    use(action, f)
    FLOAT[label] = arm_float(label)
json.dump(FLOAT, open(os.path.splitext(OUT)[0] + "_armfloat.json", "w"), indent=1)

sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light = "STUDIO"
sh.color_type = "TEXTURE"
sh.background_type = "VIEWPORT"
sh.background_color = (0.16, 0.16, 0.17)
sc.render.resolution_x, sc.render.resolution_y = TILE
sc.render.film_transparent = False
sc.render.image_settings.file_format = "PNG"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = 2.7

tiles = []
tmp = os.path.splitext(OUT)[0] + "_tile.png"
for row, yaw in enumerate((-30, 150)):  # degrees around Z; the figure faces -Y
    for label, action, f in POSES:
        if action:
            use(action, f)
        else:
            ad.action = None
            for pb in A.pose.bones:
                pb.matrix_basis.identity()
            bpy.context.view_layer.update()
        a = math.radians(yaw)
        target = Vector((0, 0, 1.05))
        cam.location = target + Vector((math.sin(a) * 6, -math.cos(a) * 6, 0.5))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp)
        px = np.array(img.pixels[:]).reshape(TILE[1], TILE[0], 4)
        bpy.data.images.remove(img)
        tiles.append(px)
os.remove(tmp)
rows = [np.concatenate(tiles[i * len(POSES):(i + 1) * len(POSES)], axis=1) for i in range(2)]
sheet = np.concatenate(rows[::-1], axis=0)  # Blender images are bottom-up: first row on top
out = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0], alpha=True)
out.pixels[:] = sheet.ravel()
out.filepath_raw = OUT
out.file_format = "PNG"
out.save()
print("[rig_poses] wrote", OUT, [p[0] for p in POSES])
