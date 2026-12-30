"""Render .glb files the way the game draws them (game/scripts/mats.gd MJCEL + CELHULL, 19 Dec 2026), headless Blender:

    blender -b --factory-startup -P cel_qc.py -- OUT.png [--yaws 0,180] [--size W,H] [--ortho H] [--cx X] [--cz Z]
        [--pitch DEG] [--hull M] [--bg RRGGBB] [--gap M] [--anims ANIMS.glb --clip Idle --frame 0.0] [--shape k=v,...]
        [--skip MATERIAL] [--ember RRGGBB] [--dye NAME=RRGGBB,...] -- A.glb [B.glb ...]

Each material's flat colour in two hard tones (lit, cool dark), spot black where a face looks right away from the key,
and anything darker than 0.05 linear as ink; "ember*" unshaded and lifted. The key is fixed to the view. Normals are
averaged per place within one material, and the ink hull is pushed out along them, as the game does at load. Files are
set side by side ("A.glb+B.glb" lays parts over one another; "outfit:NAME" is a whole dressed figure from models/mod_manifest.json,
its build and dyes with it; "outfit:NAME-SLOT" leaves the pieces that start with SLOT off, as in outfit:brute-head+NEW.glb;
"item:HELM,ARMOUR,SHIELD" is the hero in those items by models/mod_wear.json, the shield beside the left hand)) (--gap apart), each once per yaw (0 = front). --dye recolours materials by name, as an outfit's `dyes` do. Orthographic; --ortho is the height shown.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

a = sys.argv[sys.argv.index("--") + 1:]
k = a.index("--")
opt, files = a[:k], a[k + 1:]
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../models"))
OUTP = os.path.abspath(opt[0])


def g(n, d=None):
    return opt[opt.index(n) + 1] if n in opt else d


yaws = [float(x) for x in g("--yaws", "0").split(",")]
W, H = (int(x) for x in g("--size", "1600,1000").split(","))
HULL = float(g("--hull", "0.012"))
GAP = float(g("--gap", "0.5"))


def srgb(h):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))]


DYE = dict(kv.split("=") for kv in g("--dye", "").split(",") if kv)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
KEY = Vector((-0.45, 0.55, 0.70))
act = None
if "--anims" in opt:
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(g("--anims")), bone_heuristic="BLENDER")
    for o in list(sc.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    act = next(x for x in bpy.data.actions if x.name.split("|")[-1].split(".")[0] == g("--clip", "Idle"))


def emission(name, col, cull=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out, em = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs[0])
    em.inputs[0].default_value = (*col, 1)
    m.use_backface_culling = cull
    return m, nt, em


INK = emission("ink", (0.0044, 0.0037, 0.0034), True)[0]
CACHE = {}


def cel(name, c, right, up, back):
    """The MJCEL colours for one material, its tones chosen by dot(view-space normal, KEY)."""
    ck = (name, tuple(round(x, 4) for x in c))
    if ck in CACHE:
        return CACHE[ck]
    c = np.array(c[:3]); l = float(c @ (0.299, 0.587, 0.114))
    lit = np.clip(l + (c - l) * 1.25, 0, 1)
    shade = lit * (np.array((0.36, 0.40, 0.50)) * (1 - l) + np.array((0.48, 0.51, 0.62)) * l)
    m, nt, em = emission("cel_" + name, lit)
    if name.startswith("ember"):                                     # --ember: another glow colour, as the game would set by level
        c = np.array(srgb(g("--ember"))) if g("--ember") else c
        em.inputs[0].default_value = (*np.minimum(c * 1.42, 1), 1)
    elif l < 0.05:
        em.inputs[0].default_value = (0.045, 0.04, 0.045, 1)
    else:
        geo, dot, ramp = (nt.nodes.new(x) for x in ("ShaderNodeNewGeometry", "ShaderNodeVectorMath", "ShaderNodeValToRGB"))
        dot.operation = "DOT_PRODUCT"
        dot.inputs[1].default_value = right * KEY.x + up * KEY.y + back * KEY.z
        add = nt.nodes.new("ShaderNodeMath"); add.operation = "MULTIPLY_ADD"
        add.inputs[1].default_value, add.inputs[2].default_value = 0.5, 0.5
        nt.links.new(geo.outputs["Normal"], dot.inputs[0]); nt.links.new(dot.outputs["Value"], add.inputs[0])
        nt.links.new(add.outputs[0], ramp.inputs[0]); nt.links.new(ramp.outputs[0], em.inputs[0])
        r = ramp.color_ramp
        r.interpolation = "CONSTANT"
        r.elements[0].position, r.elements[0].color = 0.0, (*(shade * 0.4), 1)
        r.elements[1].position, r.elements[1].color = 0.25, (*shade, 1)
        e = r.elements.new(0.59); e.color = (*lit, 1)
    CACHE[ck] = m
    return m


def load(path):
    """The file's triangles as posed, by material: colour, positions, one normal per place."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path, bone_heuristic="BLENDER")
    obs = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in obs if o.type == "ARMATURE"), None)
    sh = dict(kv.split("=") for kv in g("--shape", "").split(",") if kv)
    for o in obs:
        if o.type == "MESH" and o.data.shape_keys:
            for kb in o.data.shape_keys.key_blocks:
                if kb.name in sh:
                    kb.value = float(sh[kb.name])
    if arm and act:
        ad = arm.animation_data or arm.animation_data_create()
        ad.action = act
        if getattr(act, "slots", None):
            ad.action_slot = act.slots[0]
        f0, f1 = act.frame_range
        f = f0 + (f1 - f0) * float(g("--frame", "0"))
        sc.frame_set(int(f), subframe=f - int(f))
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    parts = {}
    for o in obs:
        if o.type != "MESH" or not o.data.materials:
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        mw = o.matrix_world.copy()
        m3 = mw.to_3x3()
        rest = o.data.vertices
        for p in me.polygons:
            mt = o.data.materials[p.material_index]
            nm = mt.name.split(".")[0]
            if nm == g("--skip"):
                continue
            b = mt.node_tree.nodes.get("Principled BSDF")
            d = parts.setdefault(nm, dict(col=[*srgb(DYE[nm]), 1] if nm in DYE else list(b.inputs["Base Color"].default_value), v=[], f=[], ix={}, n=[]))
            fs = []
            for li in p.loop_indices:
                vi = me.loops[li].vertex_index
                key = tuple(round(x * 2000) for x in rest[vi].co)
                if key not in d["ix"]:
                    d["ix"][key] = len(d["v"])
                    d["v"].append(mw @ me.vertices[vi].co); d["n"].append({})
                i = d["ix"][key]
                nn = m3 @ me.corner_normals[li].vector
                d["n"][i][tuple(round(x, 3) for x in nn)] = nn
                fs.append(i)
            if len(set(fs)) >= 3:
                d["f"].append(fs)
        ev.to_mesh_clear()
    for o in obs:
        bpy.data.objects.remove(o, do_unlink=True)
    for d in parts.values():
        d["n"] = [sum(q.values(), Vector()).normalized() if q else Vector((0, 0, 1)) for q in d["n"]]
    return parts


def gather(spec):
    """One figure from "a.glb+b.glb" or "outfit:NAME", as load() gives it."""
    out = {}

    def lay(parts, dyes=None, hide=()):
        for nm, d in parts.items():
            if nm.startswith("hide_"):
                if nm[5:] in hide:
                    continue
                if dyes and "skin" in dyes:
                    d["col"] = [*srgb(dyes["skin"]), 1]
            elif dyes and nm in dyes:
                d["col"] = [*srgb(dyes[nm]), 1]
            q = nm
            while q in out:
                q += "."
            out[q] = d
    for f in spec.split("+"):
        if f.startswith("item:"):
            wear = json.load(open(os.path.join(ROOT, "mod_wear.json")))
            row = {p["file"][:-4]: p for p in json.load(open(os.path.join(ROOT, "mod_manifest.json")))["pieces"]}
            slots, whose, held = {k: list(v) for k, v in wear["default"].items()}, {}, None
            for it in f[5:].split(","):
                for sl, pcs in wear["items"].get(it, {}).items():
                    slots[sl] = pcs
                    whose.update({q: it for q in pcs})
                held = it if it in wear["shields"] else held
            on = list(dict.fromkeys(q for pcs in slots.values() for q in pcs))
            bare = {s for q in on for s in row[q].get("hides_slots", [])}
            on = [q for q in on if row[q]["slot"] not in bare or row[q].get("hides_slots")]
            hide = {r for q in on for r in row[q].get("hides_regions", [])}
            for q in ["body", *on]:
                lay(load(os.path.join(ROOT, f"mod_{q}.glb")), wear["item_dyes"].get(whose.get(q)), hide)
            if held:  # its shield stands at the figure's left side
                sh = load(os.path.join(ROOT, f"wpn_{wear['shields'][held]}.glb"))
                for d in sh.values():
                    d["v"] = [v + Vector((.62, -.12, .98)) for v in d["v"]]
                lay(sh, wear["item_dyes"].get(held))
        elif f.startswith("outfit:"):
            man = json.load(open(os.path.join(ROOT, "mod_manifest.json")))
            name, *off = f[7:].split("-")
            fit = man["outfits"][name]
            row = {p["file"][:-4]: p for p in man["pieces"]}
            on = [q for q in dict.fromkeys(fit["pieces"]) if not q.startswith(tuple(off) or ("?",))]
            bare = {s for q in on for s in row[q].get("hides_slots", [])}
            on = [q for q in on if row[q]["slot"] not in bare or row[q].get("hides_slots")]
            hide = {r for q in on for r in row[q].get("hides_regions", [])}
            opt[:] = [x for i, x in enumerate(opt) if x != "--shape" and (i == 0 or opt[i - 1] != "--shape")]
            opt.extend(["--shape", ",".join(f"{a}={b}" for a, b in fit.get("default_build", {}).items())])
            for q in ["body", *on]:
                lay(load(os.path.join(ROOT, f"mod_{q}.glb")), fit.get("dyes"), hide)
        else:
            lay(load(os.path.abspath(f)))
    return out


pitch = math.radians(float(g("--pitch", "0")))
RIGHT = Vector((1, 0, 0))
UP = Vector((0, math.sin(pitch), math.cos(pitch)))
BACK = Vector((0, -math.cos(pitch), math.sin(pitch)))


def put(parts, x, yaw):
    """The figure turned by yaw about z and set at x; the camera only pitches, so the key stays with the view."""
    R = Matrix.Rotation(math.radians(yaw), 3, "Z")
    for nm, d in parts.items():
        if not d["f"]:
            continue
        v = [R @ p + Vector((x, 0, 0)) for p in d["v"]]
        n = [R @ q for q in d["n"]]
        me = bpy.data.meshes.new(nm)
        me.from_pydata(v, [], d["f"])
        for p in me.polygons:
            p.use_smooth = True
        me.materials.append(cel(nm, d["col"], RIGHT, UP, BACK))
        sc.collection.objects.link(bpy.data.objects.new(nm, me))
        me.normals_split_custom_set_from_vertices(n)
        if HULL > 0 and not nm.startswith("fine_"):  # the game draws no line round these (mj_figure.gd _cel_mats)
            h = bpy.data.meshes.new(nm + "_hull")
            h.from_pydata([p + q * HULL for p, q in zip(v, n)], [], [f[::-1] for f in d["f"]])
            h.materials.append(INK)
            sc.collection.objects.link(bpy.data.objects.new(nm + "_hull", h))


n = len(files) * len(yaws)
i = 0
for f in files:
    parts = gather(f)
    tris = sum(len(q) - 2 for d in parts.values() for q in d["f"])
    print(f"[cel_qc] {os.path.basename(f)} {tris} tris {sorted(parts)}", flush=True)
    for y in yaws:
        put(parts, (i - (n - 1) / 2) * GAP, y)
        i += 1
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = float(g("--ortho", "2.0")) * max(W / H, 1.0)
t = Vector((float(g("--cx", "0")), 0, float(g("--cz", "0.95"))))
cam.location = t + BACK * 20
cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
bgn = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND")
bgn.inputs[0].default_value = (*srgb(g("--bg", "C9C8C3")), 1)
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 16
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.render.filepath = OUTP
sc.render.image_settings.file_format = "PNG"
bpy.ops.render.render(write_still=True)
