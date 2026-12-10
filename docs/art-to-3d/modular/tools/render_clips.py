"""Render a rigged figure playing clips from an animation GLB (headless Blender, Workbench) as filmstrips.

    blender -b --factory-startup -P render_clips.py -- RIGGED.glb ANIMS.glb OUT_DIR CLIP[,CLIP...] [--frames N] [--yaw DEG] [--all]

ANIMS.glb: any GLB whose armature has the KayKit bone names (anims_mj.glb, or KayKit's Skeleton_Warrior.glb). Its
actions are played on the rigged figure's armature (same bone names, both imported with bone_heuristic=BLENDER).
For each clip writes OUT_DIR/<clip>_strip.png (N evenly spaced frames, three-quarter front) and with --all every
frame at 30 fps as OUT_DIR/<clip>/f####.png (for GIF/MP4).
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
RIG, ANIMS, OUTD = [os.path.abspath(p) for p in a[:3]]
CLIPS = a[3].split(",")
NF = int(a[a.index("--frames") + 1]) if "--frames" in a else 6
YAW = float(a[a.index("--yaw") + 1]) if "--yaw" in a else -30
ALL = "--all" in a
CLAY = "--clay" in a  # one light colour, so the shape and the deformation read clearly
OUTLINE = float(a[a.index("--outline") + 1]) if "--outline" in a else 0.0  # inverted-hull width in metres (0 = none)
TILE = (360, 480)
os.makedirs(OUTD, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=ANIMS, bone_heuristic="BLENDER")
fps_src = sc.render.fps / sc.render.fps_base
for o in list(sc.objects):
    bpy.data.objects.remove(o, do_unlink=True)
acts = {}
for act in bpy.data.actions:
    acts.setdefault(act.name.split("|")[-1].split(".")[0], act)
bpy.ops.import_scene.gltf(filepath=RIG, bone_heuristic="BLENDER")
A = next(o for o in sc.objects if o.type == "ARMATURE")
if "--shape" in a:  # shape key values for every mesh, e.g. --shape bulk=1,lean=0.5
    _sv = dict(kv.split("=") for kv in a[a.index("--shape") + 1].split(",") if kv)
    for _o in sc.objects:
        if _o.type == "MESH" and _o.data.shape_keys:
            for _kb in _o.data.shape_keys.key_blocks:
                if _kb.name in _sv:
                    _kb.value = float(_sv[_kb.name])
ad = A.animation_data or A.animation_data_create()
# hips movement is in KayKit units (hips 0.406 above the root); the game scales it to the figure: do the same
HS = (A.data.bones["hips"].head_local - A.data.bones["root"].head_local).length / 0.406 if "hips" in A.data.bones else 1.0
if "--anim-units" in a:  # the clip file is already in this rig's units (e.g. anims_slim on base_slim)
    HS = 1.0

if OUTLINE > 0:
    # the game's outline: a copy of the surface pushed out along the vertex normals, flipped, drawn black, back faces
    # culled. Where a mesh has split normals the pushed copy tears open, which is the broken outline seen in game.
    blk = bpy.data.materials.new("outline_black")
    blk.use_nodes = True
    blk.use_backface_culling = True
    img = bpy.data.images.new("black", 4, 4)
    img.pixels[:] = [0, 0, 0, 1] * 16
    tn = blk.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = img
    bsdf = blk.node_tree.nodes.get("Principled BSDF")
    blk.node_tree.links.new(tn.outputs[0], bsdf.inputs[0])
    blk.diffuse_color = (0, 0, 0, 1)
    for o in [o for o in sc.objects if o.type == "MESH" and o.find_armature()]:
        o.data.materials.append(blk)
        for m_ in o.data.materials:
            m_.use_backface_culling = True
        if "--two-sided" in a:  # single-sided cloth: give it a thin slab so back-face culling keeps both sides
            ts = o.modifiers.new("twosided", "SOLIDIFY")
            ts.thickness, ts.offset, ts.use_rim = 0.004, 0.0, True
        mod = o.modifiers.new("outline", "SOLIDIFY")
        mod.thickness = -OUTLINE
        mod.offset = -1.0
        mod.use_flip_normals = True
        mod.use_rim = False
        mod.material_offset = len(o.data.materials) - 1
        mod.use_even_offset = False
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light, sh.color_type, sh.background_type = "STUDIO", ("MATERIAL" if CLAY and OUTLINE else "SINGLE" if CLAY else "TEXTURE"), "VIEWPORT"
sh.single_color = (0.75, 0.72, 0.68)
if "--matcol" in a:  # the materials' own flat colours (figures with named colour materials, no textures)
    sh.color_type = "MATERIAL"
    sc.view_settings.view_transform = "Standard"
    import json as _j, struct as _st
    with open(RIG, "rb") as _f:
        _f.read(12); _n = _st.unpack("<I", _f.read(4))[0]; _f.read(4); _g = _j.loads(_f.read(_n))
    _fac = {m["name"]: m.get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.8, 0.8, 0.8, 1]) for m in _g.get("materials", [])}
    for m_ in bpy.data.materials:
        if m_.name.split(".")[0] in _fac:
            m_.diffuse_color = tuple(_fac[m_.name.split(".")[0]])
if "--flat" in a:  # unlit: flat colour fills, the cel look with --outline
    sh.light = "FLAT"
sh.show_backface_culling = OUTLINE > 0
if CLAY and OUTLINE:
    for m_ in bpy.data.materials:
        if m_.name != "outline_black":
            m_.diffuse_color = (0.75, 0.72, 0.68, 1)
sh.background_color = (0.55, 0.55, 0.57) if "--light-bg" in a else (0.16, 0.16, 0.17)
sc.render.resolution_x, sc.render.resolution_y = TILE
sc.render.image_settings.file_format = "PNG"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = float(a[a.index("--ortho") + 1]) if "--ortho" in a else 2.6
# ground line
bpy.ops.mesh.primitive_plane_add(size=3, location=(0, 0, 0))
yaw = math.radians(YAW)
target = Vector((0, 0, float(a[a.index("--target-z") + 1]) if "--target-z" in a else 0.95))
cam.location = target + Vector((math.sin(yaw) * 6, -math.cos(yaw) * 6, 0.9))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


def pose_at(act, f):
    ad.action = act
    if getattr(act, "slots", None):
        ad.action_slot = act.slots[0]
    sc.frame_set(int(f), subframe=f - int(f))
    basis = {b.name: b.matrix_basis.copy() for b in A.pose.bones}
    ad.action = None
    for b in A.pose.bones:
        m = basis[b.name]
        if b.name == "hips":
            m.translation = m.translation * HS
        b.matrix_basis = m
    bpy.context.view_layer.update()


def render(path):
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---- a stand-in for the game's SpringBoneSimulator3D on the cloth_* chains: each chain's joints are point masses
# pulled toward where the animated pose (cloth bones at rest relative to the hips) puts them, with gravity, damping
# and fixed bone lengths, kept above the ground. Stepped at 30 fps from the clip start (loops run once first).
CHAINS = {}
for b in A.pose.bones:
    if b.name.startswith("cloth_") and not (b.parent and b.parent.name.startswith("cloth_")):
        ch, c = [b], b
        while True:
            kids = [k for k in c.children if k.name.startswith("cloth_")]
            if not kids:
                break
            c = kids[0]; ch.append(c)
        CHAINS[b.name] = ch
SPRING = bool(CHAINS) and "--no-spring" not in a


def chain_targets():
    out = {}
    for k, ch in CHAINS.items():
        out[k] = [np.array((A.matrix_world @ ch[0].head)[:])] + [np.array((A.matrix_world @ b.tail)[:]) for b in ch]
    return out


def spring_step(state, dt=1 / 30):
    tg = chain_targets()
    for k, ch in CHAINS.items():
        t = tg[k]
        if k not in state:
            state[k] = [x.copy() for x in t], [x.copy() for x in t]
        x, xp = state[k]
        x[0] = t[0]
        for i in range(1, len(t)):
            v = (x[i] - xp[i]) * 0.82
            xp[i] = x[i].copy()
            x[i] = x[i] + v + np.array((0, 0, -9.8)) * dt * dt * 0.6 + (t[i] - x[i]) * 0.35
        for _ in range(3):
            for i in range(1, len(t)):
                L = np.linalg.norm(t[i] - t[i - 1])
                d = x[i] - x[i - 1]
                x[i] = x[i - 1] + d / max(np.linalg.norm(d), 1e-9) * L
        # aim the bones along the simulated joints
        for i, b in enumerate(ch):
            bpy.context.view_layer.update()
            cur = (A.matrix_world @ b.tail) - (A.matrix_world @ b.head)
            want = Vector(x[i + 1]) - (A.matrix_world @ b.head)
            r = cur.rotation_difference(want).to_matrix().to_4x4()
            mw_ = A.matrix_world @ b.matrix
            hd = mw_.translation.copy()
            mw_ = Matrix.Translation(hd) @ r @ Matrix.Translation(-hd) @ mw_
            b.matrix = A.matrix_world.inverted() @ mw_
    bpy.context.view_layer.update()


def play(act, want_frames, warm):
    """Step the clip at 30 fps; call back at the wanted 30-fps frame indices with the pose applied."""
    f0, f1 = act.frame_range
    n = int(round((f1 - f0) / fps_src * 30))
    state = {}
    seq = ([(i, False) for i in range(n + 1)] if warm else []) + [(i, True) for i in range(n + 1)]
    for i, rec in seq:
        pose_at(act, f0 + i / 30 * fps_src)
        if SPRING:
            spring_step(state)
        if rec and i in want_frames:
            yield i


from mathutils import Matrix
tmp = os.path.join(OUTD, "_tile.png")
for clip in CLIPS:
    act = acts.get(clip)
    if act is None:
        print("[render_clips] missing", clip, sorted(acts)[:10])
        continue
    f0, f1 = act.frame_range
    n = int(round((f1 - f0) / fps_src * 30))
    loop = clip in ("Idle", "Idle_Combat", "Walking_A", "Running_A", "Blocking", "Jump_Idle", "2H_Ranged_Aiming")
    want = sorted(set(int(round(x)) for x in np.linspace(0, n, NF)))
    tiles = []
    for i in play(act, set(want), loop):
        render(tmp)
        img = bpy.data.images.load(tmp)
        tiles.append(np.array(img.pixels[:]).reshape(TILE[1], TILE[0], 4))
        bpy.data.images.remove(img)
    strip = np.concatenate(tiles, axis=1)
    out = bpy.data.images.new("strip", strip.shape[1], strip.shape[0], alpha=True)
    out.pixels[:] = strip.ravel()
    out.filepath_raw = os.path.join(OUTD, f"{clip}_strip.png")
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)
    if ALL:
        d = os.path.join(OUTD, clip)
        os.makedirs(d, exist_ok=True)
        for i in play(act, set(range(n + 1)), loop):
            render(os.path.join(d, f"f{i:04d}.png"))
    print("[render_clips]", clip, "frames", f0, f1, "spring" if SPRING else "")
if os.path.exists(tmp):
    os.remove(tmp)
