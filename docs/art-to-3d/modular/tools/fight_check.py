"""Jamsheed's beard in the fight poses (batch 9). Plays the fight clips, and a synthetic hard head turn and nod, on an
assembled QC figure at his default build; prints how much of the beard's front has fur or chest within 10 cm in front of
it, and renders the worst frame of each clip.
    blender -b --factory-startup -P fight_check.py -- QC_jamsheed.glb ANIMS.glb OUT_DIR
"""
import bpy, sys, os, math, struct, json
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
a = sys.argv[sys.argv.index("--") + 1:]
RIG, ANIMS, OUT = a[:3]; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=ANIMS, bone_heuristic="BLENDER")
for o in list(sc.objects): bpy.data.objects.remove(o, do_unlink=True)
fps = sc.render.fps / sc.render.fps_base
acts = {}
for x in bpy.data.actions: acts.setdefault(x.name.split("|")[-1].split(".")[0], x)
bpy.ops.import_scene.gltf(filepath=RIG, bone_heuristic="BLENDER")
A = next(o for o in sc.objects if o.type == "ARMATURE"); ob = next(o for o in sc.objects if o.type == "MESH" and o.parent == A and o.data.shape_keys)
for kb in ob.data.shape_keys.key_blocks:
    kb.value = {"bulk": 1.2, "broad": 1.2, "thick_arms": 1.0, "heavy": 0.6}.get(kb.name, 0)
me = ob.data; gn = {g.index: g.name for g in ob.vertex_groups}
hw = [sum(g.weight for g in v.groups if gn[g.group] == "head") for v in me.vertices]
mats = [m.name.split(".")[0] for m in me.materials]
f = open(RIG, "rb").read(); n = struct.unpack("<I", f[12:16])[0]
for m in json.loads(f[20:20 + n])["materials"]:
    c = m["pbrMetallicRoughness"].get("baseColorFactor", [.8, .8, .8, 1])
    for k in me.materials:
        if k.name == m["name"]: k.diffuse_color = c
beard, chest, fur, bf = set(), [], [], []
for p in me.polygons:
    m = mats[p.material_index]; h = min(hw[i] for i in p.vertices)
    if m in ("iron_dark", "stone_grey") and h > 0.99 and p.center.length: beard.update(p.vertices); bf.append(tuple(p.vertices))
    elif h < 0.5:
        z = (ob.matrix_world @ p.center).z
        if m in ("shadow", "robe_charcoal") and z > 1.0: fur.append(tuple(p.vertices))
        elif m in ("skin_ash", "iron_black", "blood_red") and 1.15 < z < 1.56: chest.append(tuple(p.vertices))
mw = ob.matrix_world; mr = mw.to_3x3(); front = []
for fv in bf:
    q = [mw @ me.vertices[i].co for i in fv]; c = sum(q, Vector()) / len(q); nn = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
    if abs(math.degrees(math.atan2(c.x, -c.y))) < 60 and c.z < 1.60 and nn.dot(Vector((c.x, c.y, 0)).normalized()) > 0.3: front.append(fv)
print("F front beard faces", len(front))
beard = sorted(beard); print("F beard verts", len(beard), "chest", len(chest), "fur", len(fur))
sc.render.engine = "BLENDER_WORKBENCH"; sh = sc.display.shading; sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_object_outline = False
sh.show_cavity = False; sc.world = bpy.data.worlds.new("w"); sh.background_type = "VIEWPORT"; sh.background_color = (.55, .55, .57)
sc.render.resolution_x, sc.render.resolution_y = 420, 420
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 0.95
ad = A.animation_data or A.animation_data_create()
def pose(act, fr, turn=(0, 0)):
    ad.action = act
    if getattr(act, "slots", None): ad.action_slot = act.slots[0]
    sc.frame_set(int(fr), subframe=fr - int(fr))
    b = {p.name: p.matrix_basis.copy() for p in A.pose.bones}; ad.action = None
    for p in A.pose.bones: p.matrix_basis = b[p.name]
    bpy.context.view_layer.update()
    if turn != (0, 0):
        h = A.pose.bones["head"]; M = h.matrix.copy(); t = M.to_translation()
        AX = A.matrix_world.to_3x3().inverted()
        R = Matrix.Rotation(math.radians(turn[0]), 3, AX @ Vector((0, 0, 1))) @ Matrix.Rotation(math.radians(turn[1]), 3, AX @ Vector((1, 0, 0)))
        N = (R @ M.to_3x3()).to_4x4(); N.translation = t; h.matrix = N; bpy.context.view_layer.update()
def measure():
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg); mm = ev.to_mesh()
    co = [ob.matrix_world @ v.co for v in mm.vertices]; ev.to_mesh_clear()
    H = A.matrix_world @ A.pose.bones["head"].matrix; C = A.pose.bones["chest"]
    fwd = (A.matrix_world.to_3x3() @ (C.matrix.to_3x3() @ C.bone.matrix_local.to_3x3().inverted()) @ A.matrix_world.to_3x3().inverted() @ Vector((0, -1, 0))).normalized()
    r = []; cov = 0
    Ts = [BVHTree.FromPolygons(co, fs) for fs in (chest, fur)]
    for fv in front:  # the visible front of the beard: is there fur or chest within 10 cm in front of this face?
        c = sum((co[i] for i in fv), Vector()) / len(fv); nn = (co[fv[1]] - co[fv[0]]).cross(co[fv[2]] - co[fv[0]]).normalized()
        cov += any(T.ray_cast(c + nn * 1e-3, nn, 0.10)[0] is not None for T in Ts)
    BT = BVHTree.FromPolygons(co, bf)
    for fs in (chest, fur):
        T = BVHTree.FromPolygons(co, fs); k = 0; deep = 0
        for i in beard:
            hit = T.ray_cast(co[i], fwd, 0.25)
            if hit[0] is not None and (fs is fur or hit[1].dot(fwd) > 0): k += 1; deep = max(deep, hit[3])
        r.append((k, round(deep * 1000), len(set(x for x, _ in BT.overlap(T)))))
    r.append((round(100 * cov / len(front)), 0, 0)); return r, H.to_translation(), fwd
TESTS = [("strike", "1H_Melee_Attack_Chop", (0, 0)), ("slice", "1H_Melee_Attack_Slice_Horizontal", (0, 0)), ("block", "Blocking", (0, 0)), ("blockhit", "Block_Hit", (0, 0)),
         ("hurt", "Hit_A", (0, 0)), ("hurtB", "Hit_B", (0, 0)), ("slam", "1H_Melee_Attack_Jump_Chop", (0, 0)), ("land", "Jump_Land", (0, 0)), ("combat", "Idle_Combat", (0, 0)), ("idle", "Idle", (0, 0)),
         ("turnL", "Idle_Combat", (50, 0)), ("turnR", "Idle_Combat", (-50, 0)), ("nod", "Idle_Combat", (0, 15))]
for tag, clip, turn in TESTS:
    act = acts[clip]; f0, f1 = act.frame_range; N = 12; best = None; rows = []
    for k in range(N + 1):
        fr = f0 + (f1 - f0) * k / N; pose(act, fr, turn); r, H, fw = measure(); rows.append(r)
        sc_ = r[2][0]
        if best is None or sc_ > best[0]: best = (sc_, fr)
    pose(act, best[1], turn); r, H, fw = measure()
    yaw = math.atan2(fw.x, -fw.y) + math.radians(-30)
    t = H + Vector((0, 0, 0.04)); cam.location = t + Vector((math.sin(yaw) * 5, -math.cos(yaw) * 5, 0.6)); cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = f"{OUT}/{tag}.png"; bpy.ops.render.render(write_still=True)
    print("F %-9s front of beard covered by fur/chest: worst %3d%%, mean %3d%%  (frames over 25%%: %d of %d)" % (tag, max(x[2][0] for x in rows), sum(x[2][0] for x in rows) / len(rows), sum(x[2][0] > 25 for x in rows), len(rows)))
