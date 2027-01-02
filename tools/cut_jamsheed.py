#!/usr/bin/env python3
"""Jamsheed's cutscene stills and portrait (art/cut_jamsheed_1..3.webp, art/portrait_jamsheed.webp), drawn in code.

    python3 tools/cut_jamsheed.py [1 2 3 portrait] [--out=DIR] [--draft]      (needs bpy, numpy, Pillow)

Two halves. The stage (Blender as a module) poses the figures the game itself draws (models/, outfit `jamsheed` and the heir), dresses them
with what a still wants and the game has no room for (more mane, torn coat tails, fists, the mace), and gives plain maps at twice the size:
what is where, which way it faces, how the key and the rim light fall on it. The brush (numpy and Pillow) never shows a render: it cuts those
maps into three flat tones with feathered, hatched edges, inks the lines with a pressure that varies, draws his face by hand, and lays all of it
over a painted sky, pines, dust and speed lines. Everything is seeded: the same picture comes out each time."""
import json
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "models"
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
OPT = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[1:] if a.startswith("--"))
DRAFT = "draft" in OPT
W, H = 1280, 717
SS = 1 if DRAFT else 2            # the maps and the ink are drawn this many times larger, then brought down
TMP = Path(OPT.get("tmp", "/tmp/cut_jamsheed"))

# ================================================================ the stage
import bpy                                                            # noqa: E402
import bmesh                                                          # noqa: E402
from mathutils import Matrix, Quaternion, Vector                      # noqa: E402

V = Vector


def hex3(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def quiet(fn, *a, **k):
    """Blender talks a lot: keep it off the console."""
    sys.stdout.flush()
    keep, null = os.dup(1), os.open(os.devnull, os.O_WRONLY)
    os.dup2(null, 1)
    try:
        return fn(*a, **k)
    finally:
        sys.stdout.flush()
        os.dup2(keep, 1)
        os.close(keep)
        os.close(null)


class Stage:
    """Meshes with an id a material a piece; `mats[id]` says what the brush is to make of it."""

    def __init__(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.sc = bpy.context.scene
        self.mats, self.obs, self.marks = [None], [], {}

    def mesh(self, name, verts, faces, slots, rest=None, sub=0, crease=55.0):
        """faces' slots: a list of (tone name, colour, kind) a face. `rest` keeps folds and hair still while a figure moves."""
        me = bpy.data.meshes.new(name)
        me.from_pydata([V(v) for v in verts], [], faces)
        uniq = list(dict.fromkeys(slots))
        for u in uniq:
            m = bpy.data.materials.new(f"m{len(self.mats)}")
            m["id"] = len(self.mats)
            self.mats.append(dict(part=name, tone=u[0], col=u[1], kind=u[2]))
            me.materials.append(m)
        at = me.attributes.new("rest", "FLOAT_VECTOR", "POINT")
        at.data.foreach_set("vector", np.array([tuple(v) for v in (rest or verts)], np.float32).ravel())
        for p, s in zip(me.polygons, slots):
            p.material_index = uniq.index(s)
            p.use_smooth = True
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4)
        if sub:
            cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
            for e in bm.edges:
                if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(crease):
                    e[cl] = .75
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        self.sc.collection.objects.link(o)
        if sub:
            md = o.modifiers.new("s", "SUBSURF")
            md.levels = md.render_levels = sub
        self.obs.append(o)
        return o

    def tube(self, name, pts, radii, slot, n=8, flat=1.0, side=None, sub=0, rest=None):
        """A tapered solid along pts; flat < 1 squashes it along `side`."""
        pts = [V(p) for p in pts]
        vs, fs, own = [], [], []
        prev, run, z = None, 0.0, (len(self.mats) * .37) % 5
        for i, p in enumerate(pts):
            run += (p - pts[i - 1]).length if i else 0
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = V(side) if side is not None else (prev if prev is not None else t.orthogonal())
            a = (a - t * a.dot(t)).normalized()
            prev = a
            b = t.cross(a)
            for j in range(n):
                q = 2 * math.pi * j / n
                vs.append(p + (a * math.cos(q) * flat + b * math.sin(q)) * max(radii[i], 1e-3))
                own.append(V((math.cos(q) * .05 + z, math.sin(q) * .05 * flat, run)))
        for i in range(len(pts) - 1):
            for j in range(n):
                fs.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
        fs += [tuple(range(n))[::-1], tuple(range((len(pts) - 1) * n, len(pts) * n))]
        return self.mesh(name, vs, fs, [slot] * len(fs), sub=sub, rest=rest or own)

    def sheet(self, name, rows, slot, hem=None, sub=2):
        """Cloth from rows of points; the last column band and the last row take `hem`. Solid, so both faces draw."""
        n, m = len(rows[0]), len(rows)
        vs = [V(p) for r in rows for p in r]
        fs, sl = [], []
        for i in range(m - 1):
            for j in range(n - 1):
                fs.append((i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j))
                sl.append(hem if hem and (i == m - 2) else slot)
        rest = [V((.1 * j, 0, -.1 * i)) for i in range(m) for j in range(n)]
        return self.mesh(name, vs, fs, sl, rest=rest, sub=sub)


KIND = {"skin": "skin", "cloth": "cloth", "blood": "cloth", "robe": "cloth", "leather": "cloth", "bone": "bone", "iron": "metal", "steel": "metal", "edge": "metal", "straw": "cloth"}


def figure(st, tag, outfit, pose, place=Matrix(), build=None, skip=(), extra=(), cols=None, sub=2, drop=None, hair=("cloth_navy",), grips=()):
    """Stand a dressed figure on the stage. pose: {bone: (x, y, z) the way it points[, twist degrees]} in the figure's own space (front is -y, its
    left is +x), "hips": (dx, dy, dz) moves it. Returns f(bone) -> its matrix in the world."""
    man = json.load(open(MODELS / "mod_manifest.json"))
    fit = man["outfits"][outfit]
    row = {p["file"][:-4]: p for p in man["pieces"]}
    on = [q for q in dict.fromkeys(list(fit["pieces"]) + list(extra)) if not q.startswith(tuple(skip) or ("?",))]
    bare = {s for q in on for s in row[q].get("hides_slots", [])}
    on = [q for q in on if row[q]["slot"] not in bare or row[q].get("hides_slots")]
    hide = {"hide_" + r for q in on for r in row[q].get("hides_regions", [])}
    dyes = {**fit.get("dyes", {}), **(cols or {})}
    place = place @ Matrix.Scale(fit.get("scale", 1.0), 4)
    keep = {}
    for q in ["body", *on]:
        before = set(bpy.data.objects)
        quiet(bpy.ops.import_scene.gltf, filepath=str(MODELS / f"mod_{q}.glb"), bone_heuristic="BLENDER")
        new = [o for o in bpy.data.objects if o not in before]
        arm = next(o for o in new if o.type == "ARMATURE")
        for o in new:
            if o.type == "MESH" and o.data.shape_keys:
                for kb in o.data.shape_keys.key_blocks:
                    if kb.name != "Basis":
                        kb.value = (build or fit.get("default_build", {})).get(kb.name, 0.0)
        arm.animation_data_clear()
        for pb in arm.pose.bones:
            pb.matrix_basis = Matrix()
            for c in list(pb.constraints):
                pb.constraints.remove(c)
        for bn in [b.name for b in arm.data.bones]:                       # parents come first
            if bn not in pose:
                continue
            bpy.context.view_layer.update()
            pb = arm.pose.bones[bn]
            m = pb.matrix.copy()
            d = pose[bn]
            if bn == "hips" and len(d) == 2:                              # ((move), (way it points))
                m.translation = m.translation + V(d[0])
                d = d[1]
            head = m.translation.copy()
            rot = m.to_3x3().normalized()
            turn = rot.col[1].rotation_difference(V(d[:3]).normalized()).to_matrix()
            rot = turn @ rot
            if len(d) > 3:
                rot = Matrix.Rotation(math.radians(d[3]), 3, V(d[:3]).normalized()) @ rot
            pb.matrix = Matrix.Translation(head) @ rot.to_4x4()
        bpy.context.view_layer.update()
        if q == "body":
            for pb in arm.pose.bones:
                keep[pb.name] = place @ arm.matrix_world @ pb.matrix
                keep["was:" + pb.name] = arm.matrix_world @ pb.bone.matrix_local
        dg = bpy.context.evaluated_depsgraph_get()
        for o in new:
            if o.type != "MESH" or not o.data.materials:
                continue
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            mw = place @ o.matrix_world
            vs = [mw @ v.co for v in me.vertices]
            rest = [v.co.copy() for v in o.data.vertices]
            fs, sl = [], []
            for p in me.polygons:
                mt = o.data.materials[p.material_index]
                nm = mt.name.split(".")[0]
                if nm in hide:
                    continue
                if nm == "hide_hands" and any(s * rest[p.vertices[0]].x > 0 for s in grips):
                    continue
                if drop and drop(q, nm, sum((rest[i] for i in p.vertices), V((0, 0, 0))) / len(p.vertices)):
                    continue
                tone = "skin" if nm.startswith("hide_") else nm
                if tone in dyes:
                    c = tuple(hex3(dyes[tone]))
                else:
                    b = mt.node_tree.nodes.get("Principled BSDF")
                    c = np.clip(np.array(b.inputs["Base Color"].default_value[:3]), 0, 1)
                    c = tuple(np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055) * 255)
                fs.append(tuple(p.vertices))
                sl.append((tone, tuple(round(x) for x in c), "hair" if tone in hair and q.startswith(("head", "hair")) else next((k for n, k in KIND.items() if tone.startswith(n)), "ink")))
            ev.to_mesh_clear()
            if fs:
                st.mesh(f"{tag}:{q}", vs, fs, sl, rest=rest, sub=sub)
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
    return keep


def shader(mode, mid, kind, sun=None):
    """An emission that says one thing of a face: its id, or its normal (with folds or strands in it)."""
    m = bpy.data.materials.new("x")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    L = nt.links.new
    out = N("ShaderNodeOutputMaterial")
    bump = None
    if kind in ("cloth", "hair", "bone", "skin", "bark", "rock") and mode != "id":
        a = N("ShaderNodeAttribute")
        a.attribute_name = "rest"
        mp = N("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = {"cloth": (17, 17, 3.4), "hair": (70, 70, 5), "bone": (20, 20, 20), "skin": (14, 14, 8), "bark": (46, 46, 5), "rock": (9, 9, 9)}[kind]
        mp.inputs["Rotation"].default_value = {"cloth": (.15, .35, 0)}.get(kind, (0, 0, 0))
        nz = N("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = 1.0
        nz.inputs["Detail"].default_value = {"cloth": 1.5, "hair": 1.0}.get(kind, 1.0)
        nz.inputs["Distortion"].default_value = {"cloth": .9, "hair": .2}.get(kind, .3)
        bump = N("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 1.0
        bump.inputs["Distance"].default_value = {"cloth": .050, "hair": .020, "bone": .006, "skin": .012, "bark": .13, "rock": .10}[kind]
        L(a.outputs["Vector"], mp.inputs["Vector"]); L(mp.outputs[0], nz.inputs["Vector"])
        L(nz.outputs[0], bump.inputs["Height"])
    if mode == "light":
        d = N("ShaderNodeBsdfDiffuse")
        d.inputs[0].default_value = (1, 1, 1, 1)
        if bump:
            L(bump.outputs[0], d.inputs["Normal"])
        L(d.outputs[0], out.inputs[0])
        return m
    em = N("ShaderNodeEmission")
    L(em.outputs[0], out.inputs[0])
    if mode == "id":
        em.inputs[0].default_value = ((mid % 16) / 15, (mid // 16 % 16) / 15, (mid // 256) / 15, 1)
    else:
        g = N("ShaderNodeNewGeometry")
        t = N("ShaderNodeVectorTransform")
        t.vector_type, t.convert_from, t.convert_to = "NORMAL", "WORLD", "CAMERA"
        L((bump or g).outputs["Normal" if bump else "Normal"], t.inputs[0])
        k = N("ShaderNodeVectorMath"); k.operation = "MULTIPLY_ADD"
        k.inputs[1].default_value = k.inputs[2].default_value = (.5, .5, .5)
        L(t.outputs[0], k.inputs[0]); L(k.outputs[0], em.inputs[0])
    return m


def shoot(st, name, eye, look, lens, key, rim, roll=0.0, shift=(0, 0), size=None):
    """The maps of a stage from one camera: id, n (normals, camera space), key, rim (0..1), z; and project(p) -> picture place."""
    sc = st.sc
    w, h = (size or (W, H))
    w, h = w * SS, h * SS
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens, cam.data.shift_x, cam.data.shift_y = lens, *shift
    cam.data.clip_start = .02
    cam.location = V(eye)
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (V(look) - V(eye)).to_track_quat("-Z", "Y") @ Quaternion((0, 0, 1), math.radians(roll))
    sc.render.engine = "CYCLES"
    sc.cycles.device, sc.cycles.samples, sc.cycles.use_denoising = "CPU", 1, False
    sc.cycles.max_bounces = 0
    sc.cycles.pixel_filter_type = "BOX"
    sc.cycles.filter_width = .01
    sc.view_settings.view_transform = "Raw"
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.render.image_settings.color_mode = "RGBA"
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.angle, sun.data.energy = 0, math.pi
    sun.rotation_mode = "QUATERNION"
    sc.collection.objects.link(sun)
    TMP.mkdir(parents=True, exist_ok=True)
    out = {}
    cq = cam.rotation_quaternion
    for mode in ("id", "n", "key", "rim"):
        cache = {}
        for o in st.obs:
            for i, s in enumerate(o.material_slots):
                mid = s.material["id"] if "id" in s.material else s.material["was"]
                mk = {"key": "light", "rim": "light"}.get(mode, mode)
                mm = shader(mk, mid, st.mats[mid]["kind"])
                mm["was"] = mid
                s.material = mm
        if mode in ("key", "rim"):
            d = cq @ V(key if mode == "key" else rim)                     # given in the camera's space: x right, y up, z toward us
            sun.rotation_quaternion = d.to_track_quat("Z", "Y")
        f = TMP / f"{name}_{mode}.exr"
        sc.render.filepath = str(f)
        quiet(bpy.ops.render.render, write_still=True)
        im = bpy.data.images.load(str(f))
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(a)
        bpy.data.images.remove(im)
        out[mode] = a.reshape(h, w, 4)[::-1]
    ids = np.rint(out["id"][..., :3] * 15).astype(int)
    solid = out["id"][..., 3] > .5
    out["id"] = np.where(solid, ids[..., 0] + 16 * ids[..., 1] + 256 * ids[..., 2], 0)
    out["n"] = out["n"][..., :3] * 2 - 1
    out["key"], out["rim"] = out["key"][..., 0], out["rim"][..., 0]
    bpy.context.view_layer.update()
    mv = cam.matrix_world.inverted()
    pr = cam.calc_matrix_camera(bpy.context.evaluated_depsgraph_get(), x=w, y=h)

    def project(p):
        q = pr @ mv @ V((*p, 1.0))
        return ((q.x / q.w * .5 + .5) * w, (.5 - q.y / q.w * .5) * h)
    bpy.data.objects.remove(sun)
    out["project"], out["eye"] = project, V(eye)
    return out


# ---------------------------------------------------------------- what he carries, and what the wind does
COAT = ("blood_dark", (138, 44, 40), "cloth")
GOLD = ("iron_grey", (163, 130, 78), "metal")
IRON = ("iron_dark", (52, 50, 64), "metal")
MANE = ("mane", (60, 64, 100), "hair")
REDLOCK = ("redlock", (184, 46, 38), "hair")
BONE = ("bone_ivory", (239, 224, 188), "bone")
HIDE = ("leather", (106, 58, 38), "cloth")
SKIN = ("skin", (160, 126, 108), "skin")
CORD = ("cord", (184, 46, 38), "cloth")


def mace(st, at, way, k=1.0, lo=.55, hi=1.15):
    """His mace: a bell-metal barrel in gold hoops, rows of square studs, a cord at the butt. `at` is the fist, `way` the head."""
    d = V(way).normalized()
    at = V(at)
    p = lambda t: at + d * t * k
    n = 14
    st.tube("mace:haft", [p(-lo + (hi + lo) * i / n) for i in range(n + 1)], [(.030 if i % 2 else .034) * k for i in range(n + 1)], HIDE, 10)
    for t, r, w in ((-lo, .050, .05), (hi - .03, .060, .05)):
        st.tube("mace:ring", [p(t - w), p(t - w * .9), p(t + w * .9), p(t + w)], [r * .6 * k, r * k, r * k, r * .6 * k], GOLD, 10)
    a = d.orthogonal().normalized()
    b = d.cross(a)
    L = .52
    st.tube("mace:head", [p(hi), p(hi + .02), p(hi + .06), p(hi + L - .06), p(hi + L - .02), p(hi + L)], [x * k for x in (.10, .165, .185, .215, .19, .12)], IRON, 8)
    for t, r in ((.05, .197), (L * .5 - .012, .212), (L - .09, .226)):
        st.tube("mace:hoop", [p(hi + t - .004), p(hi + t), p(hi + t + .036), p(hi + t + .040)], [r * .9 * k, r * k, (r + .003) * k, r * .9 * k], GOLD, 16)
    for i in range(8):
        q = math.radians(45 * i + 22.5)
        o = a * math.cos(q) + b * math.sin(q)
        for t in (.155, .355):
            c = p(hi + t) + o * (.178 + .03 * t) * k
            st.tube("mace:stud", [c, c + o * .035 * k, c + o * .105 * k], [.052 * k, .046 * k, .004], BONE, 4)
    st.tube("mace:top", [p(hi + L - .01), p(hi + L + .03), p(hi + L + .19)], [.085 * k, .075 * k, .004], GOLD, 8)


def fist(st, wrist, at, way, side, k=1.0):
    """A closed hand round a haft: knuckles on `side`, away from the wrist."""
    wrist, at, d = V(wrist), V(at), V(way).normalized()
    o = (V(side) - d * d.dot(V(side))).normalized()
    c = d.cross(o)
    st.tube("fist:palm", [wrist, wrist.lerp(at, .45), at + (wrist - at).normalized() * .022 * k], [.040 * k, .054 * k, .058 * k], SKIN, 10, sub=1)
    for i in range(4):
        m = at + d * (i - 1.5) * .036 * k
        r = (.056 if i in (1, 2) else .052) * k
        st.tube(f"fist:f{i}", [m + (c * math.cos(math.radians(q)) + o * math.sin(math.radians(q))) * r for q in (-40, 5, 50, 95, 140, 185, 225)],
                [x * k for x in (.020, .022, .024, .022, .021, .020, .014)], SKIN, 8, sub=1)
    st.tube("fist:thumb", [at - c * .045 * k - d * .05 * k, at - c * .062 * k + o * .01 * k, at - c * .03 * k + o * .062 * k + d * .035 * k, at + c * .012 * k + o * .078 * k + d * .045 * k], [x * k for x in (.026, .025, .022, .014)], SKIN, 8, sub=1)


def mane(st, rest_to_world, wind, seed, n=46, size=1.0, droop=.35, face=52, long=1.0):
    """More mane: tapered locks off the whole scalp, thrown along `wind` (world). Kept clear of the face by `face` degrees."""
    rg = np.random.default_rng(seed)
    wind = V(wind)
    hy = 0.0
    for i in range(n):
        a = math.radians(face + (360 - 2 * face) * (i + rg.random() * .6) / n)
        up = rg.uniform(-.2, 1.0)
        out = V((math.sin(a), -math.cos(a) + hy, 0))
        root = V((0, .01, 1.70)) + out * .105 * math.sqrt(max(1 - max(up, 0) ** 2 * .7, .1)) + V((0, 0, up * .11))
        r3 = rest_to_world.to_3x3()
        p0, o3 = rest_to_world @ root, (r3 @ (out + V((0, 0, max(up, 0) * .8)))).normalized()
        L = rg.uniform(.45, .95) * size * long
        pts, v, p = [p0], o3, p0.copy()
        sway = V(rg.normal(0, .25, 3))
        for j in range(7):
            t = (j + 1) / 7
            v = (v * .62 + (wind + sway * math.sin(t * 5 + i) - V((0, 0, droop * t))) * .38)
            p = p + v.normalized() * L / 7
            pts.append(p.copy())
        w = rg.uniform(.030, .058) * size
        st.tube(f"head:lock{i}", pts, [w * x for x in (.7, 1.0, 1.1, 1.0, .85, .62, .34, .02)], REDLOCK if i % 11 == 5 else MANE, 7, flat=.55, sub=1)


def tails(st, tag, roots, wind, L, seed, slot=COAT, hem=GOLD, waves=1.0, rows=9, torn=.25, sub=2, pleat=1.0, fan=.45):
    """Cloth streaming from a row of points: long, folded, its end torn into points."""
    rg = np.random.default_rng(seed)
    roots = [V(r) for r in roots]
    wind = V(wind).normalized()
    across = (roots[-1] - roots[0]).normalized()
    lift = wind.cross(across).normalized()
    ph = rg.random() * 6
    n = len(roots)
    ends = [1 - torn * rg.random() * (1 if j % 2 else .2) for j in range(n)]
    out = []
    for i in range(rows):
        t = i / (rows - 1)
        row = []
        for j, r in enumerate(roots):
            u = j / (n - 1) - .5
            f = waves * (math.sin(u * 15.2 + ph + t * 2.2) * .075 * pleat * t + math.sin(t * 7.5 + ph + u * 2.2) * .12 * t)
            row.append(r + wind * L * t * ends[j] + across * u * L * fan * t + lift * f * L)
        out.append(row)
    return st.sheet(tag, out, slot, hem, sub=sub)


def sleeve(st, shoulder, elbow, wrist, hang, size=1.0, wide=.34, seed=1, stop=.80):
    """A war coat's sleeve: close at the shoulder, a long open mouth that hangs (or flies) along `hang`, gold round the mouth."""
    shoulder, elbow, wrist, hang = V(shoulder), V(elbow), V(wrist), V(hang).normalized()
    end = elbow.lerp(wrist, stop)
    rg = np.random.default_rng(seed)
    path = [shoulder.lerp(elbow, t) for t in (0, .33, .66)] + [elbow.lerp(end, t) for t in (0, .35, .7, .94, 1.0)]
    vs, fs, sl, rest = [], [], [], []
    n = 18
    for i, p in enumerate(path):
        u = i / (len(path) - 1)
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        b = (hang - t * hang.dot(t)).normalized()
        a = t.cross(b)
        r = (.120 + .012 * u) * size
        drop = wide * size * max(u - .12, 0) ** 1.15
        for j in range(n):
            q = 2 * math.pi * j / n
            c = math.cos(q)
            fold = 1 + .10 * u * math.sin(q * 4 + seed + u * 5)
            lag = .10 * size * u * max(c, 0) * rg.uniform(.7, 1.3)
            vs.append(p + a * math.sin(q) * r * fold * (1 - .25 * max(c, 0) * u) + b * (c * r + max(c, 0) * drop) * fold - t * lag)
            rest.append(V((math.cos(q) * .25, math.sin(q) * .25, u * .5 + seed)))
    for i in range(len(path) - 1):
        for j in range(n):
            fs.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
            sl.append(GOLD if i == len(path) - 2 else COAT)
    st.mesh("sleeve", vs, fs, sl, rest=rest, sub=2)


def horns(st, r2w, k=1.35):
    for s in (1, -1):
        pts = [(s * .060, -.075, 1.775), (s * .105, -.095, 1.825), (s * .150, -.105, 1.905), (s * .152, -.095, 1.99), (s * .118, -.085, 2.07)]
        o = V(pts[0])
        pts = [r2w @ (o + (V(p) - o) * k) for p in pts]
        m = [pts[0].lerp(pts[1], t) for t in (0, .5)] + [pts[1], pts[1].lerp(pts[2], .5) , pts[2], pts[2].lerp(pts[3], .5), pts[3], pts[3].lerp(pts[4], .5), pts[4]]
        sc = r2w.to_scale().x * k
        st.tube("head:horn", m, [x * sc for x in (.040, .041, .039, .036, .032, .027, .021, .013, .002)], BONE, 10, sub=1)
        st.tube("head:hornring", [m[0], m[0].lerp(m[1], .2), m[0].lerp(m[1], .9), m[1]], [x * sc for x in (.030, .050, .049, .030)], GOLD, 10)


def ledger(st, chest, k, way, L, seed=7, waves=1.3):
    """The book of everybody he has beaten: a roll as wide as he is, come undone, its list streaming out along `way`."""
    p0, p1 = V((-.52, .33, 1.00)), V((.54, .31, 1.74))
    at = lambda t, r=V((0, 0, 0)): chest @ (p0.lerp(p1, t) + r)
    paper, text, red = ("paper", (239, 231, 210), "paper"), ("text", (30, 29, 40), "ink"), ("text", (184, 46, 38), "ink")
    st.tube("roll", [at(t) for t in (0, .02, .5, .98, 1)], [x * k for x in (.11, .135, .140, .135, .11)], paper, 16, sub=1)
    for t in (.16, .84):
        st.tube("cord", [at(t - .018), at(t - .012), at(t + .012), at(t + .018)], [x * k for x in (.13, .152, .152, .13)], CORD, 16)
    d = (p1 - p0).normalized()
    for t, s in ((0, -1), (1, 1)):
        st.tube("knob", [at(t, d * s * x) for x in (-.02, .0, .02, .025, .08, .09, .13, .15)], [x * k for x in (.140, .150, .140, .060, .055, .085, .085, .03)], GOLD, 14)
    n, m = 38, 100
    rg = np.random.default_rng(seed)
    o = tails(st, "list", [at(.24 + .52 * j / (n - 1), V((0, .10, -.04))) for j in range(n)], way, L * k, seed, paper, None, waves, rows=m, torn=.02, sub=1, pleat=.12, fan=.06)
    me = o.data                                                           # names in columns, the heir's own line in red
    for c in (text, red):
        mt = bpy.data.materials.new(f"m{len(st.mats)}")
        mt["id"] = len(st.mats)
        st.mats.append(dict(part="list", tone=c[0], col=c[1], kind=c[2]))
        me.materials.append(mt)
    ends = rg.integers(0, 4, (n, m))
    for i, p in enumerate(me.polygons):
        r, c = i // (n - 1), i % (n - 1)
        if c % 4 in (1, 2) and c < n - 2 and 3 < r < m - 4 and r % 4 and ends[c, r]:
            p.material_index = 2 if c // 4 == 4 and r > 20 else 1


def bald(q, nm, c):
    """What of his game head stays: the face, the brow band, moustache and beard. The mane and horns are made again, larger."""
    if q.startswith("back_slayer"):
        return nm != "leather"                                            # the strap stays; the book is made again, open
    if not q.startswith("head_slayer"):
        return False
    if nm in ("bone_ivory", "iron_grey", "shadow"):
        return True
    if nm == "cloth_navy":
        return not (c.z < 1.632 and abs(c.x) < .105 and c.y < -.07)
    return nm == "blood_dark" and abs(c.x) > .135


# ================================================================ the brush
def blur(a, r):
    """A soft blur: three box runs each way, with parts of a pixel counted."""
    a = np.asarray(a, np.float32)
    if r <= 0:
        return a
    w = math.sqrt(4 * r * r + 1)                                          # the width of three boxes that make this sigma
    k = max(int((w - 1) / 2), 0)
    fr = (w - 1) / 2 - k
    for ax in (0, 1):
        for _ in range(3):
            p = np.pad(a, [(k + 1, k + 1) if i == ax else (0, 0) for i in (0, 1)], mode="edge")
            p = np.moveaxis(p, ax, 0)
            c = np.concatenate([np.zeros((1, p.shape[1]), np.float64), np.cumsum(p, 0, dtype=np.float64)])
            n = a.shape[ax]
            core = c[2 * k + 2:2 * k + 2 + n] - c[1:1 + n]
            a = np.moveaxis(((core + fr * (p[:n] + p[2 * k + 2:2 * k + 2 + n])) / w).astype(np.float32), 0, ax)
    return a


def soft(w, h, cell, seed, octaves=3, stretch=(1, 1)):
    """Cloudy noise 0..1, its cells `cell` pixels wide, stretched."""
    rg = np.random.default_rng(seed)
    t, amp, tot = np.zeros((h, w), np.float32), 1.0, 0.0
    for o in range(octaves):
        cx, cy = max(cell * stretch[0] / 2 ** o, 1), max(cell * stretch[1] / 2 ** o, 1)
        g = rg.random((int(h / cy) + 4, int(w / cx) + 4)).astype(np.float32)
        b = Image.fromarray(g, "F").resize((int(g.shape[1] * cx), int(g.shape[0] * cy)), Image.BICUBIC)
        t += amp * np.asarray(b)[int(cy):int(cy) + h, int(cx):int(cx) + w]
        tot += amp
        amp *= .5
    t /= tot
    return np.clip((t - .5) * 1.7 + .5, 0, 1)


def rgb(h):
    return hex3(h).astype(np.float32)


def grow(m, r):
    """A mask made r pixels fatter, round."""
    if r < .5:
        return m
    return blur(m.astype(np.float32), r * .8) > .14


def hatch(sh, sw, ang, pitch, seed):
    """Tapering strokes: 0..1, high in the middle of each; laid along ang."""
    y, x = np.mgrid[0:sh, 0:sw].astype(np.float32)
    wob = soft(sw, sh, 90 * SS, seed) * 6 * SS
    u = (x * -math.sin(ang) + y * math.cos(ang) + wob) / (pitch * SS)
    i = np.floor(u).astype(int)
    rg = np.random.default_rng(seed)
    lot = rg.random(4096).astype(np.float32)
    return (1 - np.abs(u - i - .5) * 2) * (.35 + .65 * lot[i % 4096])


def base_sat(c):
    return ((c.max(-1) - c.min(-1)) / np.maximum(c.max(-1), 1) > .6).astype(np.float32)


def ink(mp, st, key, tint, shade, rimcol, black="07070B", rim_at=.35, feather=.30, hatch_ang=(1.0, 2.2), line=1.0, seed=3, deep=-.12, pitch=1.0, keep_rim=True):
    """A drawn figure from the maps: RGBA at SS times the size. tint: the lit tones' light; shade: (colour, how much of it) the dark tones lean to."""
    ids = mp["id"]
    sh, sw = ids.shape
    mats = st.mats
    col = np.zeros((len(mats), 3), np.float32)
    kind = np.array(["" if m is None else m["kind"] for m in mats])
    for i, m in enumerate(mats):
        if m:
            col[i] = FACE[0] if m["tone"] == "skin" and not m["part"].startswith("h:") else m["col"]   # his hands are as his drawn face is
    parts = {}
    pid = np.array([0] + [parts.setdefault(m["part"], len(parts) + 1) for m in mats[1:]])[ids]
    solid = ids > 0
    key = V(key).normalized()
    nd = (mp["n"] * np.array(key, np.float32)).sum(-1)
    lit = blur(mp["key"], .9 * SS)
    nd = blur(nd, .9 * SS)
    K = kind[ids]
    h1, h2 = hatch(sh, sw, hatch_ang[0], 4.2 * pitch, seed), hatch(sh, sw, hatch_ang[1], 4.8 * pitch, seed + 1)
    wide = soft(sw, sh, 120 * SS, seed + 2)
    hz = np.where(wide > .5, h1, h2)
    f = feather * np.where(K == "metal", .45, np.where(K == "skin", .55, np.where(K == "bone", .40, 1.0)))
    th = .30 + (hz - .35) * f
    light = lit > th
    sat = base_sat(col)[ids]
    spot = (nd + (hz - .4) * f * .9 < deep - .22 * sat) & ~light             # a strong colour holds on longer before it goes to ink
    spot &= K != "paper"
    rim = (blur(mp["rim"], .7 * SS) > rim_at + np.where(K == "bark", .38, 0) + (hz - .3) * np.where(K == "bone", .08, .35)) & keep_rim
    base = col[ids]
    L = base.mean(-1, keepdims=True)
    lc = np.clip((L + (base - L) * 1.15) * np.array(tint, np.float32), 0, 255)
    sc, sk = np.array(shade[0], np.float32), shade[1]
    dc = (L + (base - L) * 1.1) * .36 * (1 - sk) + sc * sk * (.45 + L / 255 * .9)
    dc = np.where((K == "paper")[..., None], lc * .66 + sc * .16, dc)          # paper lets light through: its dark side is never ink
    out = np.where(light[..., None], lc, dc)
    bl = rgb(black)
    out = np.where(spot[..., None], bl, out)
    half = (lit > th + .42) & (K == "metal")                               # a hard glint on metal
    out = np.where(half[..., None], np.minimum(lc * 1.35 + 18, 255), out)
    rc = np.array(rimcol, np.float32) * (.55 + .45 * np.clip(L / 150, 0, 1))
    out = np.where((rim & ~light)[..., None] | (rim & (K == "hair"))[..., None], rc, out)
    # the lines: outline of a part, then the seam between two stuffs, then a fold; pressed harder where the wide noise says
    def edge(a):
        e = np.zeros(a.shape, bool)
        e[:, 1:] |= a[:, 1:] != a[:, :-1]
        e[1:] |= a[1:] != a[:-1]
        return e
    hairy = K == "hair"
    eo, ei = edge(solid), edge(np.where(hairy, -1, pid))
    words = np.array([bool(m) and m["tone"] == "text" for m in mats])[ids]
    el = edge(np.where(words, 0, ids)) & ~grow(words, 1.2 * SS)
    n = np.stack([blur(mp["n"][..., i], .8 * SS) for i in range(3)], -1)
    dn = np.zeros((sh, sw), np.float32)
    dn[:, 2:] += 1 - (n[:, 2:] * n[:, :-2]).sum(-1)
    dn[2:] += 1 - (n[2:] * n[:-2]).sum(-1)
    ef = (dn > .42) & solid & ~hairy & (K != "skin")
    w = soft(sw, sh, 46 * SS, seed + 5)
    thin, mid, fat = .55 * SS * line, 1.05 * SS * line, 1.9 * SS * line
    ln = grow(el, thin) & ~hairy | grow(ei, thin) | grow(ei, mid) & (w > .40) | grow(eo, mid) | grow(eo, fat) & (w > .52) | ef & (w > .45)
    ln |= grow(edge(np.where(hairy, ids, 0)) & hairy, .45 * SS) & (w > .30)
    out = np.where(ln[..., None] & ~(rim & ~grow(eo, .6 * SS))[..., None], bl, out)
    a = solid | grow(eo, mid) | grow(eo, fat) & (w > .52)
    out = np.where((a & ~solid)[..., None], bl, out)
    rgba = np.dstack([out, a * 255.0])
    return Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- his face, drawn
class Face:
    """Places on his face by the angle from its middle and the height (metres, as he stands at rest), drawn where the camera sees them."""

    def __init__(self, mp, st, r2w, hy, on=("j:head", "j:body", "head:")):
        self.mp, self.r2w, self.hy = mp, r2w, hy
        ok = np.array([False] + [m["part"].startswith(on[:2]) for m in st.mats[1:]])
        self.mask = Image.fromarray((ok[mp["id"]] * 255).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(3))
        self.im = Image.new("RGBA", self.mask.size, (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def at(self, a, z, o=.004):
        q = math.radians(a)
        return self.mp["project"](self.r2w @ V((math.sin(q) * (.108 + o), self.hy - math.cos(q) * (.124 + o), z)))

    def poly(self, pts, col, o=.004):
        self.d.polygon([self.at(a, z, o) for a, z in smooth(pts)], fill=col)

    def stroke(self, pts, w, col, o=.004):
        """A brush line, thin at both ends; w in metres."""
        p = [self.at(a, z, o) for a, z in smooth(pts, closed=False)]
        k = math.dist(self.at(-10, 1.62), self.at(10, 1.62)) / .0375
        brushline(self.d, p, w * k, col)


def smooth(pts, closed=True, n=5):
    """A curve through the points (Catmull-Rom). A point with a third value is a corner."""
    P = [np.array(p[:2], float) for p in pts]
    hard = [len(p) > 2 for p in pts]
    m = len(P)
    out = []
    for i in range(m if closed else m - 1):
        a, b = P[i], P[(i + 1) % m]
        p0 = a if hard[i] or (not closed and i == 0) else P[i - 1]
        p3 = b if hard[(i + 1) % m] or (not closed and i == m - 2) else P[(i + 2) % m]
        for j in range(n):
            t = j / n
            out.append(tuple(.5 * (2 * a + (b - p0) * t + (2 * p0 - 5 * a + 4 * b - p3) * t * t + (3 * a - p0 - 3 * b + p3) * t ** 3)))
    return out + ([] if closed else [tuple(P[-1])])


def brushline(d, p, w, col, taper=(.0, .0), full=.35):
    p = np.array(p, float)
    t = np.gradient(p, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-6)
    nrm = np.stack([-t[:, 1], t[:, 0]], 1)
    u = np.linspace(0, 1, len(p))
    r = np.minimum(np.minimum(u / full, (1 - u) / (1 - full)), 1)
    r = np.sin(np.clip(r, 0, 1) * math.pi / 2)
    r = taper[0] * (1 - u) + taper[1] * u + r * (1 - taper[0] * (1 - u) - taper[1] * u)
    r = (r * w / 2)[:, None]
    d.polygon([tuple(q) for q in np.concatenate([p + nrm * r, (p - nrm * r)[::-1]])], fill=col)


def scowl(mp, st, r2w, hy, lit, shade, tooth, eye, sneer=1.0, look=0.0, side=1):
    """His face, in two flat tones and ink: a brow like a shut door, narrow eyes, and a mouth that goes up at one corner. `side` is the dark one."""
    f = Face(mp, st, r2w, hy)
    K = (7, 7, 11, 255)
    lit, shade, tooth, eye = ((*c, 255) for c in (lit, shade, tooth, eye))
    f.poly([(-74, 1.664, 1), (74, 1.664, 1), (76, 1.620), (66, 1.586), (40, 1.574), (0, 1.571), (-40, 1.574), (-66, 1.586), (-76, 1.620)], lit, .0035)
    s = side
    f.poly([(s * 3, 1.664, 1), (s * 74, 1.664, 1), (s * 76, 1.620), (s * 66, 1.586), (s * 40, 1.574), (s * 12, 1.571, 1), (s * 24, 1.588), (s * 40, 1.606), (s * 47, 1.620), (s * 36, 1.630), (s * 16, 1.628), (s * 6, 1.640)], shade)
    f.poly([(-62, 1.668), (62, 1.668), (58, 1.648), (34, 1.642), (12, 1.651), (0, 1.646), (-12, 1.651), (-34, 1.642), (-58, 1.648)], shade)
    f.poly([(-s * 56, 1.632), (-s * 64, 1.600), (-s * 44, 1.580), (-s * 40, 1.598), (-s * 48, 1.614)], shade)
    for s in (1, -1):
        f.poly([(s * 8, 1.6320, 1), (s * 17, 1.6400), (s * 30, 1.6445), (s * 39, 1.6435, 1), (s * 32, 1.6345), (s * 19, 1.6295)], K, .006)
        f.poly([(s * 11, 1.6330, 1), (s * 19, 1.6380), (s * 29, 1.6415), (s * 36, 1.6420, 1), (s * 30, 1.6360), (s * 20, 1.6320)], eye, .007)
        c = s * 21 + look
        f.poly([(c - 2.8, 1.6365), (c, 1.6400), (c + 2.8, 1.6370), (c, 1.6325)], K, .008)
        f.poly([(s * 4, 1.6360, 1), (s * 11, 1.6470), (s * 27, 1.6565), (s * 44, 1.6590), (s * 54, 1.6500, 1), (s * 39, 1.6500), (s * 23, 1.6445), (s * 10, 1.6370)], K, .012)
        f.stroke([(s * 13, 1.6255), (s * 24, 1.6235), (s * 35, 1.6285)], .0026, K)
        f.stroke([(s * 42, 1.6350), (s * 50, 1.6300), (s * 57, 1.6310)], .0022, K)
        f.stroke([(s * 40, 1.6150), (s * 46, 1.6030), (s * 45, 1.5900)], .0030, K)
    for a in (-2.6, 2.8):
        f.stroke([(a, 1.655), (a * 1.35, 1.643), (a, 1.635)], .0028, K, .012)
    s = side                                                              # the nose: a ridge, its dark side, the nostrils
    f.poly([(s * 1, 1.642, 1), (s * 4, 1.626), (s * 10, 1.6150), (s * 6, 1.6105), (0, 1.6115, 1), (s * 1.5, 1.622)], shade, .018)
    f.stroke([(s * 2.5, 1.640), (s * 5, 1.626), (s * 11, 1.6165), (s * 9, 1.6110)], .0026, K, .018)
    f.stroke([(-9, 1.6150), (-6, 1.6105), (0, 1.6120), (6, 1.6105), (9, 1.6150)], .0038, K, .020)
    # the mouth: shut on one side, a sneer on the other
    q = -side
    f.poly([(-q * 15, 1.5895, 1), (0, 1.5925), (q * 14, 1.5965), (q * 27, 1.6020 + .004 * sneer, 1), (q * 24, 1.5925), (q * 12, 1.5855 - .002 * sneer), (0, 1.5865)], K, .014)
    f.poly([(-q * 2, 1.5900, 1), (q * 13, 1.5945), (q * 24, 1.5995 + .003 * sneer, 1), (q * 21, 1.5935), (q * 12, 1.5880 - .001 * sneer)], tooth, .015)
    for a in (4, 10, 16, 21):
        f.stroke([(q * a, 1.5960 + a * .00018), (q * a * .97, 1.5875 + a * .00014)], .0016, K, .016)
    f.stroke([(q * 30, 1.6130), (q * 35, 1.6050), (q * 33, 1.5950)], .0032, K)
    # moustache: two horns of hair, clear of the mouth; the beard is the figure's own, its top edge drawn in
    for s in (1, -1):
        up = .004 * sneer if s == q else 0
        f.poly([(s * 1, 1.6090, 1), (s * 10, 1.6090 + up * .5), (s * 24, 1.6070 + up), (s * 37, 1.5960 + up), (s * 43, 1.5790, 1), (s * 33, 1.5900 + up), (s * 21, 1.6000 + up), (s * 9, 1.6010 + up * .5), (s * 1, 1.6005, 1)], K, .020)
    f.poly([(-46, 1.5780, 1), (-30, 1.5800), (-12, 1.5800), (0, 1.5765), (12, 1.5800), (30, 1.5800), (46, 1.5780, 1), (40, 1.560), (0, 1.552), (-40, 1.560)], K, .016)
    im = f.im
    im.putalpha(ImageChops.multiply(im.getchannel("A"), f.mask))
    return im


# ---------------------------------------------------------------- the world behind him
def paint(a):
    """An array of colour (h, w, 3) at SS as a picture."""
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def ramp(t, stops):
    """Flat steps of colour: t in 0..1, stops [(from, colour)]."""
    out = np.zeros((*t.shape, 3), np.float32)
    for a, c in stops:
        out[t >= a] = rgb(c)
    return out


def dry(w, h, seed, ang=0.0, n=900, size=(60, 260), wid=(1, 5)):
    """Bristle marks: a mask of many thin strokes along ang."""
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    rg = np.random.default_rng(seed)
    for _ in range(n):
        x, y, L = rg.uniform(-.1, 1.1) * w, rg.uniform(-.1, 1.1) * h, rg.uniform(*size) * SS
        a = ang + rg.normal(0, .05)
        brushline(d, [(x + math.cos(a) * L * t, y + math.sin(a) * L * t + math.sin(t * 3) * L * .03) for t in np.linspace(0, 1, 6)], rg.uniform(*wid) * SS, int(rg.uniform(60, 255)))
    return im


def splat(d, x, y, r, rg, col, n=16, far=3.2, toward=None):
    """Ink flicked off a brush."""
    for _ in range(n):
        a = rg.uniform(0, 2 * math.pi) if toward is None else toward + rg.normal(0, .35)
        q = r * rg.uniform(.2, far)
        s = r * rg.uniform(.03, .22) * (1 - q / (r * far) * .7)
        cx, cy = x + math.cos(a) * q, y + math.sin(a) * q
        L = s * rg.uniform(1, 4.5)
        d.polygon([(cx - math.cos(a) * L, cy - math.sin(a) * L), (cx - math.sin(a) * s * .6, cy + math.cos(a) * s * .6), (cx + math.cos(a) * s, cy + math.sin(a) * s), (cx + math.sin(a) * s * .6, cy - math.cos(a) * s * .6)], fill=col)


def tuft(d, x, y, r, ang, rg, col, lit=None, n=26, moon=-2.2):
    """A pine's hand of needles: a fan of thorns, the ones toward the moon picked out."""
    for i in range(n):
        a = ang + rg.normal(0, .85)
        L = r * rg.uniform(.55, 1.1) * (1 - .25 * min(abs(a - ang), 1.5))
        w = r * rg.uniform(.035, .075)
        bx, by = x + rg.normal(0, r * .10), y + rg.normal(0, r * .07)
        c = lit if lit and math.cos(a - moon) > .35 and rg.random() < .55 else col
        ex, ey = bx + math.cos(a) * L, by + math.sin(a) * L
        d.polygon([(bx - math.sin(a) * w, by + math.cos(a) * w), (ex, ey), (bx + math.sin(a) * w, by - math.cos(a) * w)], fill=c)


def bough(im, p0, p1, w, r, rg, col, lit=None, sag=.12, tufts=16, twigs=True, moon=-2.2):
    """A limb of a pine with its needles in clumps, in picture pixels at 1280 wide."""
    d = ImageDraw.Draw(im)
    p0, p1 = np.array(p0, float) * SS, np.array(p1, float) * SS
    L = np.linalg.norm(p1 - p0)
    a = math.atan2(*(p1 - p0)[::-1])
    nrm = np.array((-math.sin(a), math.cos(a)))
    k1, k2 = rg.uniform(0, 6), rg.uniform(2.5, 4.5)
    P = lambda t: p0 + (p1 - p0) * t + nrm * L * (.030 * math.sin(k1 + t * k2 * 2)) + np.array((0, L * sag * t * t))
    pts = [P(t) for t in np.linspace(0, 1, 22)]
    brushline(d, pts, w * SS * 2, col, taper=(1, .1), full=.02)
    for i in range(tufts):
        t = .22 + .78 * (i + rg.random() * .7) / tufts
        p = P(min(t, 1))
        s = -1 if i % 2 else 1
        q = a + s * rg.uniform(.5, 1.15)
        m = rg.uniform(.25, 1.3) * r * SS * (1.25 - .6 * t)
        e = p + np.array((math.cos(q), math.sin(q) * .8)) * m
        if twigs:
            brushline(d, [p, (p + e) / 2 + np.array((0, r * .08 * SS)), e], w * SS * .55, col, taper=(1, .2), full=.05)
        for f in (.45, .8, 1.0):
            z = p + (e - p) * f
            tuft(d, z[0], z[1], r * SS * rg.uniform(.55, .95), (q + -math.pi / 2) / 2 if s > 0 else q * .7 - .3, rg, col, lit, moon=moon)


def pine(im, x, foot, top, w, rg, col, lit=None, moon=-2.2):
    """A whole pine far off: shelves of needles on a bent trunk."""
    d = ImageDraw.Draw(im)
    h = foot - top
    bend = rg.normal(0, .05) * h
    d.polygon([(SS * (x - w * .05), SS * foot), (SS * (x + bend), SS * top), (SS * (x + w * .05), SS * foot)], fill=col)
    n = int(7 + h / 45)
    for i in range(n):
        t = (i + .3) / n
        y = top + h * .92 * t
        half = w * (.10 + .55 * t) * rg.uniform(.75, 1.2)
        cx = x + bend * (1 - t)
        for s in (-1, 1):
            m = int(4 + half / 9)
            for j in range(m):
                u = (j + .5) / m
                tuft(d, SS * (cx + s * half * u), SS * (y + half * .26 * u * u), SS * (8 + w * .11) * (1.1 - .3 * u), s * .55 + (math.pi if s < 0 else 0) + .25 * s, rg, col, lit if s * math.cos(moon) > 0 else None, n=12, moon=moon)


def moon(im, cx, cy, r, face, dark, halo, seed):
    """A flat disc with worn seas on it, a ring of paper-light round it, its edge a dry brush's."""
    w, h = im.size
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = x - cx * SS, y - cy * SS
    q = np.sqrt(dx * dx + dy * dy) / (r * SS)
    n = soft(w, h, 26 * SS, seed)
    big = soft(w, h, 130 * SS, seed + 1, 4)
    a = np.asarray(im.convert("RGB"), np.float32).copy()
    for k, al in ((1.42, .20), (1.20, .32)):
        m = q + (n - .5) * .05 < k
        a[m] = a[m] * (1 - al) + rgb(halo) * al
    disc = q + (n - .5) * .018 < 1
    a[disc] = rgb(face)
    a[disc & (big + (n - .5) * .25 > .60)] = rgb(dark)
    return paint(a)


def wolf(d, x, y, s, flip, phase, col, rim=None):
    """A wolf at full stretch, seen from the side: ink, with the moon along its back. s is its length."""
    k = math.sin(phase)
    f = -1 if flip else 1
    P = lambda q: [(SS * (x + f * a * s), SS * (y + b * s)) for a, b in q]
    body = [(-.42, -.20), (-.30, -.30), (-.10, -.31), (.08, -.37, 1), (.15, -.34), (.22, -.44), (.27, -.52, 1), (.29, -.45), (.34, -.50, 1), (.36, -.43), (.42, -.39), (.53, -.36, 1), (.50, -.32), (.42, -.31), (.40, -.28, 1), (.34, -.28), (.27, -.20), (.18, -.12), (.02, -.13), (-.14, -.19), (-.30, -.10), (-.40, -.12)]
    d.polygon(P(smooth(body)), fill=col)
    d.polygon(P(smooth([(-.38, -.24, 1), (-.54, -.34), (-.74, -.30 - .08 * k), (-.88, -.20 - .1 * k, 1), (-.70, -.19), (-.54, -.18), (-.38, -.16, 1)])), fill=col)
    for hip, out in (((-.36, -.16), (-.62 - .1 * k, .02)), ((-.30, -.15), (-.44 + .18 * k, .08)), ((.20, -.20), (.50 + .05 * k, -.02)), ((.15, -.17), (.30 - .15 * k, .07))):
        a, b = np.array(hip), np.array(out)
        m = (a + b) / 2 + np.array((.05 if hip[0] < 0 else .02, .02))
        brushline(d, P([a, (a + m) / 2, m, (m + b) / 2, b, b + np.array((.045, .004))]), s * .085 * SS, col, taper=(1.1, .35), full=.1)
    if rim:
        brushline(d, P(smooth([(-.80, -.25 - .09 * k), (-.56, -.33), (-.40, -.24), (-.28, -.30), (-.10, -.31), (.08, -.36), (.15, -.34), (.22, -.44)], closed=False)), s * .022 * SS, rim)
        for a in ((.36, -.43),):
            d.ellipse([*P([(a[0] - .012, a[1] + .025)])[0], *P([(a[0] + .012, a[1] + .045)])[0]] if f > 0 else [*P([(a[0] + .012, a[1] + .025)])[0], *P([(a[0] - .012, a[1] + .045)])[0]], fill=rim)


def finish(im, name, out, size, kb, grain=3.2, seed=9, vig=.30, lens=(0.5, .45)):
    """Down to size, paper grain, the corners held darker; saved as large as its limit lets it be."""
    w, h = size
    a = np.asarray(im.convert("RGB").resize((w, h), Image.LANCZOS), np.float32)
    rg = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    q = np.hypot((x / w - lens[0]) * 1.1, (y / h - lens[1]))
    a *= (1 - vig * np.clip((q - .35) / .5, 0, 1) ** 1.5)[..., None]
    g = rg.normal(0, 1, (h // 2 + 1, w // 2 + 1)).astype(np.float32)
    g = np.asarray(Image.fromarray(g, "F").resize((w, h), Image.BICUBIC))
    a += (g * grain * (.25 + .75 * np.clip(a.mean(-1) / 120, 0, 1)))[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")
    out.mkdir(parents=True, exist_ok=True)
    im.save(out / f"{name}.png") if "png" in OPT else None
    for q in range(90, 20, -2):
        im.save(out / f"{name}.webp", quality=q, method=6)
        n = (out / f"{name}.webp").stat().st_size
        if n <= kb:
            break
    print(f"{name}: {n} bytes at quality {q}")


NIGHT = dict(shade=((30, 44, 92), .50), rimcol=(168, 204, 240), tint=(.98, .98, 1.02))
SHAPE = dict(bulk=1, broad=1.6, thick_arms=1, heavy=.2)


def jamsheed(st, pose, place=Matrix(), wind=(.9, .25, .2), grips=(-1,), hang=((0, 0, -1), (0, 0, -1)), seed=5, mane_k=1.0, locks=60, skip=(), book=((.9, .3, -.1), 1.6)):
    """Him, dressed for a still. Returns (bones, rest head -> world, where a bone is)."""
    f = figure(st, "j", "jamsheed", pose, place, build=SHAPE, grips=grips, skip=("sleeves", "skirt", *skip), drop=bald)
    r2w = f["head"] @ f["was:head"].inverted()
    T = lambda b: f[b].translation.copy()
    k = place.to_scale().x
    mane(st, r2w, wind, seed, n=locks, size=k, long=mane_k)
    horns(st, r2w)
    ledger(st, f["chest"] @ f["was:chest"].inverted(), k, *book)
    for s in "lr":                                                        # what shows between the wraps and the sandal
        a, b = T("lowerleg." + s), T("foot." + s)
        st.tube("ankle", [a.lerp(b, .62), a.lerp(b, .85), b, b + (b - a) * .10], [x * k for x in (.075, .066, .064, .05)], ("sock", (44, 42, 54), "cloth"), 10, sub=1)
    sleeve(st, T("upperarm.l"), T("lowerarm.l"), T("wrist.l"), hang[0], size=k)
    sleeve(st, T("upperarm.r"), T("lowerarm.r"), T("wrist.r"), hang[1], size=k, seed=2)
    return f, r2w, T


FACE = ((188, 146, 122), (104, 72, 76), (226, 212, 180), (246, 214, 140))


def shot1(out):
    """He sits in the top of a giant pine with the moon behind him; the wolves are already leaving."""
    st = Stage()
    pose = {"hips": ((0, .02, -.60), (0, -.25, 1)), "spine": (0, -.42, .9), "chest": (.03, -.55, .82), "head": (.10, -.62, .78, -6),
            "upperleg.l": (.84, -.60, .42), "lowerleg.l": (.10, .22, -1), "foot.l": (.45, -.88, -.20),
            "upperleg.r": (-.80, -.66, .42), "lowerleg.r": (-.10, .20, -1), "foot.r": (-.45, -.88, -.20),
            "upperarm.l": (.62, -.55, -.52), "lowerarm.l": (-.18, -.75, -.60), "hand.l": (-.1, -.45, -.9),
            "upperarm.r": (-.80, -.45, -.50), "lowerarm.r": (-.30, -.50, .72), "hand.r": (.0, -.3, .95)}
    f, r2w, T = jamsheed(st, pose, wind=(.95, .25, .22), hang=((.25, .1, -1), (.35, .1, -1)), mane_k=1.15, locks=70, book=((.86, .30, -.30), 1.7))
    wr = T("hand.r")
    d = V((-.86, .10, .36)).normalized()
    at = wr + V((0, -.05, .09))
    fist(st, wr, at, d, (-.2, -1, .1), 1.25)
    mace(st, at, d, 1.05, lo=.24, hi=.36)
    hip = T("hips")
    for i, (x0, x1, y, way, L) in enumerate(((-.34, .30, .16, (.85, .45, -.38), 1.55), (-.10, .36, .20, (.95, .30, -.12), 1.75), (-.36, .05, .12, (.55, .35, -.80), 1.05))):
        tails(st, f"tail{i}", [hip + V((x0 + (x1 - x0) * t, y * (1 - (2 * t - 1) ** 2 * .6), -.02)) for t in np.linspace(0, 1, 9)], way, L, 20 + i)
    for s in (1, -1):                                                     # the coat's front skirts over his thighs
        a, b = T("upperleg.l" if s > 0 else "upperleg.r"), T("lowerleg.l" if s > 0 else "lowerleg.r")
        rows = []
        for i in range(7):
            t = i / 6
            c = (a + V((0, 0, .05))).lerp(b + V((s * .02, -.05, .08)), min(t * 1.25, 1)) - V((0, 0, max(t - .8, 0) * 1.5))
            rows.append([c + V((s * (-.02 + .17 * math.sin(q)) , -.13 * math.sin(q * .5 - .4) , .135 * math.cos(q) - .03)) for q in np.linspace(-1.5, 1.7, 8)])
        st.sheet("lap", rows, COAT, GOLD)
    fl, fr = T("foot.l"), T("foot.r")
    z, yy = min(fl.z, fr.z) - .11, (fl.y + fr.y) / 2 - .05
    BARK = ("bark", (66, 60, 76), "bark")
    st.tube("branch", [(-3.6, 1.0, z - .75), (-2.2, .45, z - .46), (-1.1, yy + .25, z - .24), (-.5, yy, z - .19), (.1, yy, z - .17), (.7, yy, z - .15), (1.9, yy - .05, z + .0), (3.2, yy - .2, z + .30)], [.40, .31, .22, .19, .175, .16, .12, .06], BARK, 12, sub=1)
    st.tube("trunk", [(-2.9, 1.3, -4), (-2.65, 1.2, -1.2), (-2.75, 1.3, .8), (-2.5, 1.4, 2.4), (-2.7, 1.5, 4.5)], [.95, .74, .62, .50, .42], BARK, 16, sub=1)
    key, rim = (-.62, .55, .56), (.80, .45, -.52)
    o = shoot(st, "s1", (.45, -5.1, .30), (.16, 0, .56), 41, key, rim, roll=-4)
    him = ink(o, st, key, **NIGHT)
    him.alpha_composite(scowl(o, st, r2w, .034, *FACE))
    # ---- the night
    w, h = W * SS, H * SS
    rg = np.random.default_rng(11)
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None] * np.ones((1, w), np.float32)
    c = soft(w, h, 240 * SS, 3, 5, (2.6, .55))
    sky = ramp(np.clip(y * .62 + c * .50, 0, 1), [(0, "0E1630"), (.34, "142044"), (.50, "1C2E5C"), (.64, "294276"), (.78, "3D5B92")])
    m = np.asarray(dry(w, h, 5, -.10, 700), np.float32)[..., None] / 255
    sky = sky * (1 - m * .16) + rgb("5C7DB4") * m * .16
    im = moon(paint(sky), 690, 262, 268, "EFE3C2", "DCCB9F", "6F8FC0", 21)
    # far wood, mist, near wood: three flats
    for base, hi, cc, lit, mist in ((570, 190, "213564", None, "47669C"), (618, 170, "14214A", None, "34507F"), (668, 190, "0B1226", "34507F", None)):
        x = -30
        ly = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        while x < W + 40:
            hh = hi * rg.uniform(.6, 1.15) * (.72 + .5 * abs(x / W - .5))
            if hi == 150 and 300 < x < 1120:                              # a clearing in the near wood, for the wolves
                x += 30
                continue
            pine(ly, x, base + 30, base - hh, hh * .62, rg, (*rgb(cc).astype(int), 255), (*rgb(lit).astype(int), 255) if lit else None)
            x += rg.uniform(24, 62) * (1.5 if hi == 150 else 1)
        im.alpha_composite(ly)
        if mist:
            n = soft(w, h, 150 * SS, int(base), 4, (3.0, .5))
            a = np.asarray(im.convert("RGB"), np.float32).copy()
            band = np.exp(-((y * H - base - 22) / 34) ** 2) * 1.25
            q = band * n
            a[q > .40] = rgb(mist)
            im = paint(a)
    d = ImageDraw.Draw(im)
    snow = [(0, 640), (200, 622), (420, 628), (640, 616), (860, 626), (1090, 612), (1280, 624), (1280, 760), (0, 760)]
    d.polygon([(x * SS, yy * SS) for x, yy in snow], fill=(*rgb("5876A8").astype(int), 255))
    a = np.asarray(im.convert("RGB"), np.float32).copy()
    n = soft(w, h, 60 * SS, 77, 4, (4.0, .5))
    g = (y * H > 632)
    a[g & (n > .52)] = rgb("3C5687")
    a[g & (n > .66)] = rgb("22345E")
    im = paint(a)
    d = ImageDraw.Draw(im)
    for x, yy, s, fl_, ph in ((985, 660, 96, False, 1.1), (1130, 642, 74, False, 2.6), (842, 676, 112, False, -1.0), (742, 694, 84, True, .4)):
        d.polygon([(SS * (x + q * s * .55), SS * (yy + s * .07 + rr * s * .05)) for q, rr in ((-1, 0), (0, -1), (1, 0), (0, 1))], fill=(*rgb("1A2A50").astype(int), 255))
        wolf(d, x, yy, s, fl_, ph, (8, 9, 16, 255), (*rgb("B9D2F0").astype(int), 255))
        for _ in range(5):
            splat(d, SS * (x - (-1 if fl_ else 1) * s * .55), SS * (yy + s * .05), SS * s * .16, rg, (*rgb("C9DBF2").astype(int), 255), 3, toward=(-.5 if fl_ else math.pi + .5))
    INKC, LIT = (8, 9, 16, 255), (*rgb("3B5A8C").astype(int), 255)
    back = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bough(back, (190, 20), (480, -10), 9, 40, rg, INKC, LIT, tufts=12)
    bough(back, (150, 330), (400, 300), 8, 38, rg, INKC, LIT, tufts=10)
    bough(back, (1330, 250), (1010, 330), 7, 40, rg, INKC, LIT, tufts=12)
    im.alpha_composite(back)
    im.alpha_composite(him)
    fore = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for p0, p1, ww, r, tt in (((-40, 20), (250, -30), 12, 56, 10), ((1330, 10), (985, 70), 12, 58, 13), ((1340, 560), (1040, 520), 10, 50, 12), ((-40, 560), (215, 500), 12, 58, 11), ((1330, 130), (1130, 190), 9, 48, 8)):
        bough(fore, p0, p1, ww, r, rg, INKC, LIT, tufts=tt)
    im.alpha_composite(fore)
    d = ImageDraw.Draw(im)
    for _ in range(70):                                                   # needles shaken loose, on the wind
        x, yy, L, q = rg.uniform(0, W), rg.uniform(0, H * .85), rg.uniform(5, 15), rg.normal(.35, .4)
        brushline(d, [(SS * x, SS * yy), (SS * (x + L * math.cos(q) * .5), SS * (yy + L * math.sin(q) * .5 + 1)), (SS * (x + L * math.cos(q)), SS * (yy + L * math.sin(q)))], 2.0 * SS, INKC if rg.random() < .7 else (*rgb("C43A30").astype(int), 255))
    finish(im, "cut_jamsheed_1", out, (W, H), 91052)


def speed(im, cx, cy, n, r0, r1, wid, cols, seed, jag=.35):
    """Lines of speed out of (cx, cy): long thorns, thick at the edge of the picture."""
    rg = np.random.default_rng(seed)
    d = ImageDraw.Draw(im)
    for i in range(n):
        a = 2 * math.pi * (i + rg.random() * .9) / n
        u, v = math.cos(a), math.sin(a)
        q = r0 * rg.uniform(1 - jag, 1 + jag * 2)
        w = rg.uniform(*wid) * (2.2 if rg.random() < .12 else 1)
        c = cols[int(rg.random() ** 1.5 * len(cols))]
        x0, y0, x1, y1 = cx + u * q, cy + v * q, cx + u * r1, cy + v * r1
        d.polygon([(SS * x0, SS * y0), (SS * (x1 - v * w), SS * (y1 + u * w)), (SS * (x1 + v * w), SS * (y1 - u * w))], fill=(*rgb(c).astype(int), 255))


def shards(im, pts, rg, size, lit, dark, line=(8, 8, 12, 255)):
    """Broken stone or bark in the air: a few flat faces each, inked round."""
    d = ImageDraw.Draw(im)
    for x, y, k in pts:
        r = rg.uniform(*size) * k
        n = int(rg.integers(5, 8))
        a0 = rg.uniform(0, 6)
        P = [(SS * (x + math.cos(a0 + 2 * math.pi * i / n) * r * rg.uniform(.6, 1.15)), SS * (y + math.sin(a0 + 2 * math.pi * i / n) * r * rg.uniform(.45, .95))) for i in range(n)]
        m = (SS * (x + r * .1), SS * (y - r * .12))
        d.polygon(P, fill=(*rgb(dark).astype(int), 255))
        k0 = min(range(n), key=lambda i: P[i][1] + P[i][0] * .5)
        for j in (-1, 0):
            d.polygon([P[(k0 + j) % n], P[(k0 + j + 1) % n], m], fill=(*rgb(lit).astype(int), 255))
        d.line(P + [P[0]], fill=line, width=max(int(SS * min(1 + r * .05, 3)), 1), joint="curve")


def billow(w, h, pts, seed, rough=.34):
    """How deep in a bank of dust each place is: pts (x, y, r) in picture pixels; > 0 is inside. Its edge is lumped like drawn smoke."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    n = 1 - np.abs(soft(w, h, 74 * SS, seed, 3) - .5) * 2
    f = np.full((h, w), -9, np.float32)
    for a, b, r in pts:
        f = np.maximum(f, 1 - np.hypot(x - a * SS, (y - b * SS) * 1.15) / (r * SS))
    return f + (n - .62) * rough


def shot2(out):
    """The leap: all of him coming down the picture at us, the mace still over his head."""
    st = Stage()
    place = Matrix.Translation((0, 0, 1.5)) @ Matrix.Rotation(math.radians(34), 4, "X") @ Matrix.Rotation(math.radians(-8), 4, "Y")
    pose = {"hips": ((0, 0, 0), (.05, -.15, 1)), "spine": (.03, -.35, .93), "chest": (-.02, -.45, .88), "head": (-.02, .22, 1, 6),
            "upperleg.l": (.62, -.80, .18), "lowerleg.l": (.10, .30, -.95), "foot.l": (.15, -.55, -.8),
            "upperleg.r": (-.62, -.30, -.62), "lowerleg.r": (-.25, .80, -.42), "foot.r": (-.1, .1, -1),
            "upperarm.l": (.88, -.42, .05), "lowerarm.l": (.42, -.86, .05), "hand.l": (.25, -.80, .45),
            "upperarm.r": (-.62, -.05, .78), "lowerarm.r": (-.22, -.10, .95), "hand.r": (.1, -.1, 1)}
    f, r2w, T = jamsheed(st, pose, place, wind=(.25, .55, .95), hang=((.15, .75, .35), (-.6, .5, -.3)), mane_k=1.25, locks=80, seed=8, book=((.80, .50, .42), 2.3))
    wr = T("hand.r")
    d = V((-.80, -.42, .10)).normalized()
    at = wr + V((.01, -.03, .10))
    fist(st, wr, at, d, (.1, -1, .25), 1.35)
    mace(st, at, d, 1.10, lo=.34, hi=.36)
    hip = T("hips")
    for i, (x0, x1, y, way, L) in enumerate(((.02, .42, .05, (.90, .55, .08), 2.0), (-.42, .0, .05, (-.80, .55, .30), 1.9), (-.3, .34, .22, (.20, .75, .75), 1.8), (.10, .44, -.05, (.80, .35, -.45), 1.4), (-.44, -.16, -.05, (-.85, .35, -.25), 1.3))):
        tails(st, f"tail{i}", [hip + V((x0 + (x1 - x0) * t, y, -.04 + .05 * math.sin(t * 3))) for t in np.linspace(0, 1, 9)], way, L, 40 + i, waves=1.25)
    key, rim = (-.35, .62, .70), (.62, .62, -.48)
    c = T("head").lerp(hip, .40) + V((-.10, 0, .40))
    o = shoot(st, "s2", c + V((.35, -2.95, -1.25)), c, 25, key, rim, roll=7)
    him = ink(o, st, key, (1.06, 1.0, .94), ((58, 20, 44), .45), (250, 206, 120))
    him.alpha_composite(scowl(o, st, r2w, .034, *FACE, sneer=1.5))
    w, h = W * SS, H * SS
    rg = np.random.default_rng(4)
    cx, cy = 655, 300
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    q = np.hypot(x - cx * SS, (y - cy * SS) * 1.1) / (w * .6)
    ang = np.arctan2(y - cy * SS, x - cx * SS)
    lot = np.random.default_rng(6).random(240)
    lot[-1] = lot[0]
    rays = np.interp(ang, np.linspace(-math.pi, math.pi, 240), lot).astype(np.float32)
    n = soft(w, h, 130 * SS, 12, 4)
    im = paint(ramp(np.clip(q + (rays - .5) * .30 + (n - .5) * .22, 0, 1), [(0, "D8392C"), (.30, "B8271F"), (.52, "8E1A1B"), (.74, "5E1219"), (.90, "3A0D18")]))
    m = np.asarray(dry(w, h, 15, .9, 500), np.float32)[..., None] / 255
    im = paint(np.asarray(im.convert("RGB"), np.float32) * (1 - m * .18) + rgb("E8503A") * m * .18)
    im = moon(im, 690, 262, 246, "F1E5C6", "E2CFA0", "E8573A", 31)
    sp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    speed(sp, cx, cy, 190, 330, 860, (1.5, 7), ("0A090E", "0A090E", "F1E5C6", "3A0D18"), 2)
    im.alpha_composite(sp)
    back = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    INKC, RED = (9, 8, 13, 255), (*rgb("8E1A1B").astype(int), 255)
    for p0, p1, r in (((-40, 300), (210, 420), 54), ((1330, 200), (1080, 330), 54), ((1330, 480), (1050, 560), 62), ((-40, 520), (260, 610), 62)):
        bough(back, p0, p1, 11, r, rg, INKC, RED, tufts=11)
    im.alpha_composite(back)
    im.alpha_composite(him)
    top = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dd = ImageDraw.Draw(top)
    P = []
    for _ in range(46):                                                   # bark and needles torn loose with him, thrown outward
        a, r = rg.uniform(0, 2 * math.pi), rg.uniform(250, 720)
        P.append((cx + math.cos(a) * r * 1.1, cy + math.sin(a) * r * .8, .35 + r / 520))
    shards(top, P[:30], rg, (5, 17), "9A5A3A", "2C1A22")
    for xx, yy, k in P[30:]:
        a = math.atan2(yy - cy, xx - cx)
        tuft(dd, xx * SS, yy * SS, 26 * k * SS, a, rg, INKC, RED, n=12)
    speed(top, cx, cy, 46, 610, 900, (1.5, 6), ("F1E5C6", "0A090E"), 3, jag=.18)
    for a in np.linspace(.3, 6, 9):
        splat(dd, SS * (cx + math.cos(a) * 560), SS * (cy + math.sin(a) * 330), 40 * SS, rg, INKC, 12, toward=a)
    im.alpha_composite(top)
    finish(im, "cut_jamsheed_2", out, (W, H), 129748, vig=.22)


def shot3(out):
    """Landed: a broken ring of ground, and his shadow all the way to the heir's feet."""
    st = Stage()
    K = 1.78
    place = Matrix.Rotation(math.radians(8), 4, "Z") @ Matrix.Scale(K, 4)
    pose = {"hips": ((0, .03, -.13), (0, -.08, 1)), "spine": (0, -.22, 1), "chest": (.02, -.30, .95), "head": (.10, -.42, .90, -6),
            "upperleg.l": (.48, -.30, -.86), "lowerleg.l": (.10, .22, -1), "foot.l": (.45, -.85, -.30),
            "upperleg.r": (-.50, -.16, -.86), "lowerleg.r": (-.14, .18, -1), "foot.r": (-.55, -.80, -.30),
            "upperarm.l": (.80, -.22, -.52), "lowerarm.l": (.20, -.90, -.20), "hand.l": (.20, -.85, -.45),
            "upperarm.r": (-.86, -.30, -.48), "lowerarm.r": (-.30, -.66, -.55), "hand.r": (-.1, -.5, -.8)}
    f, r2w, T = jamsheed(st, pose, place, wind=(-.85, .35, .30), hang=((-.30, .2, -1), (-.55, .2, -.85)), mane_k=1.15, locks=76, seed=13, book=((.66, -.05, -.70), 2.1))
    wr = T("hand.r")
    at = wr + V((-.04, -.09, -.06))
    d = V((-.10, -.10, -1)).normalized()
    fist(st, wr, at, d, (-.2, -1, .2), 1.3 * K)
    hi = (at.z / K - .30)
    mace(st, at, d, K, lo=.16, hi=hi)
    hip = T("hips")
    for i, (x0, x1, y, way, L) in enumerate(((-.50, .36, .26, (-.85, .30, -.30), 2.5), (-.52, .10, .22, (-.90, .30, .02), 2.7), (-.46, .44, .20, (-.45, .25, -.85), 1.75))):
        tails(st, f"tail{i}", [hip + V((x0 + (x1 - x0) * t, y * (1 - (2 * t - 1) ** 2 * .5), -.04)) for t in np.linspace(0, 1, 9)], way, L, 60 + i)
    for s in (1, -1):
        a, b = T("upperleg.l" if s > 0 else "upperleg.r"), T("lowerleg.l" if s > 0 else "lowerleg.r")
        rows = []
        for i in range(8):
            t = i / 7
            c = a + V((0, 0, .06)) + (b - a) * 1.45 * t + V((-.16 * t * t, -.02, 0))
            rows.append([c + V((s * (.02 + .24 * math.sin(q)), -.24 * math.cos(q * .75) - .06 * math.sin(q * 5 + s) * t, 0)) * (1 + .35 * t) for q in np.linspace(-.9, 2.0, 9)])
        st.sheet("lap", rows, COAT, GOLD)
    # the ring: slabs of the road stood on end
    rg = np.random.default_rng(17)
    ROCK = ("rock", (112, 112, 134), "rock")
    for ring, n, r0, tall in ((0, 26, 2.9, .62), (1, 34, 3.9, .42)):
        for i in range(n):
            a = 2 * math.pi * (i + rg.random() * .6) / n
            if abs((a - math.radians(276) + math.pi) % (2 * math.pi) - math.pi) < (1.05 if ring else .95):    # open toward us: the heir stands in the gap
                continue
            r = r0 * rg.uniform(.9, 1.1)
            u, v = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
            c, hh, ww, tt = u * r, tall * rg.uniform(.5, 1.5), rg.uniform(.22, .48), rg.uniform(.07, .14)
            lean = rg.uniform(.3, .9)
            up = (V((0, 0, 1)) + u * lean + v * rg.normal(0, .2)).normalized()
            thick = (u - V((0, 0, 1)) * lean * .6).normalized() * tt
            q = [c - v * ww * .6, c + v * ww * .6, c + v * ww * rg.uniform(.2, .6) + up * hh, c - v * ww * rg.uniform(.0, .5) + up * hh * rg.uniform(.6, 1.1)]
            q = [p - V((0, 0, .06)) for p in q]
            vs = [p - thick for p in q] + [p + thick for p in q]
            st.mesh(f"rock{i % 7}", vs, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], [ROCK] * 6)
    giant = list(st.obs)
    figure(st, "h", "start", {"hips": ((0, 0, -.04), (0, -.06, 1)), "spine": (0, -.1, 1), "head": (0, .22, 1),
                              "upperleg.l": (.26, -.10, -.95), "lowerleg.l": (.06, .14, -1), "upperleg.r": (-.24, .05, -.95), "lowerleg.r": (-.05, .18, -1),
                              "upperarm.l": (.50, -.05, -.85), "lowerarm.l": (.20, -.40, -.85), "upperarm.r": (-.50, .05, -.85), "lowerarm.r": (-.18, -.30, -.90)},
           Matrix.Translation((1.62, -1.75, 0)) @ Matrix.Rotation(math.radians(158), 4, "Z"), extra=("head_town_kasa", "neck_heir_scarf"))
    key, rim = (-.50, .48, .72), (.58, .62, -.55)
    o = shoot(st, "s3", (.75, -7.9, 1.20), (.10, 0, 1.80), 29, key, rim, roll=3)
    him = ink(o, st, key, **NIGHT)
    him.alpha_composite(scowl(o, st, r2w, .034, *FACE, sneer=.7))
    w, h = W * SS, H * SS
    pj = o["project"]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    c = soft(w, h, 230 * SS, 43, 5, (2.4, .6))
    im = paint(ramp(np.clip(y / h * .8 + c * .55, 0, 1), [(0, "0C142C"), (.36, "13204A"), (.54, "1D3262"), (.70, "2C4880"), (.86, "4A6BA2")]))
    im = moon(im, 560, 236, 226, "EFE3C2", "DCCB9F", "6F8FC0", 51)
    far = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    hz = pj((0, 60, 0))[1] / SS
    for hh, cc, step in ((170, "1C2E5A", 46), (240, "0D1630", 92)):
        xx = -40
        while xx < W + 60:
            k = .5 + .9 * abs(xx / W - .44) * 1.6
            pine(far, xx, hz + 24, hz - hh * k * rg.uniform(.8, 1.2), hh * .42 * k, rg, (*rgb(cc).astype(int), 255))
            xx += step * rg.uniform(.6, 1.3)
    im.alpha_composite(far)
    # the ground, in its own perspective
    gy = np.clip((y / SS - hz) / (H - hz), 0, 1)
    gr = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    n = soft(w, h, 90 * SS, 71, 4, (3.4, .5))
    a = np.dstack([ramp(np.clip(n * .8 + gy * .18, 0, 1), [(0, "3A4C78"), (.34, "62789F"), (.56, "8497BE"), (.74, "A9B8D4")]), (y / SS > hz + 6) * 255.0])
    gr = Image.fromarray(a.astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(gr)
    G = lambda r, a: pj((math.cos(a) * r, math.sin(a) * r, 0))
    INKC = (8, 9, 16, 255)
    disc = [G(2.9 * (1 + .05 * math.sin(k * 1.7)), k * math.pi / 40) for k in range(80)]
    d.polygon(disc, fill=(*rgb("6A80AE").astype(int), 255))
    d.polygon([G(2.0 * (1 + .09 * math.sin(k * 2.3)), k * math.pi / 40) for k in range(80)], fill=(*rgb("54699A").astype(int), 255))
    for k in range(34):                                                   # cracks out of the middle, each forking
        a0 = 2 * math.pi * (k + rg.random() * .7) / 34
        r, b, pts = .5, a0, []
        far_ = rg.uniform(2.6, 6.2)
        while r < far_:
            p = (math.cos(b) * r, math.sin(b) * r)
            if p[1] > -6.3:
                pts.append(p)
            r += rg.uniform(.22, .5)
            b += rg.normal(0, .05)
        for i in range(len(pts) - 1):
            p, q = V((*pts[i], 0)), V((*pts[i + 1], 0))
            s = (q - p).cross(V((0, 0, 1))).normalized()
            w0, w1 = (.075 * (1 - i / len(pts)) + .012), (.075 * (1 - (i + 1) / len(pts)) + .004)
            d.polygon([pj(p + s * w0), pj(q + s * w1), pj(q - s * w1), pj(p - s * w0)], fill=INKC)
            if rg.random() < .45 and i:
                e = q + (q - p).lerp(s * rg.choice((-1, 1)) * .5, .55) * rg.uniform(.8, 1.6)
                if e.y > -6.3:
                    d.polygon([pj(p + s * w0 * .6), pj(e), pj(p - s * w0 * .6)], fill=INKC)
    sh = Image.new("L", (w, h), 0)                                        # his own shadow, cast by the moon at his back
    ds = ImageDraw.Draw(sh)
    L = V((.30, -1.02, -1)).normalized()
    dg = bpy.context.evaluated_depsgraph_get()
    for ob in giant:
        if ob.name.startswith("rock"):
            continue
        me = ob.evaluated_get(dg).to_mesh()
        q = []
        for v in me.vertices:
            p = v.co + L * (v.co.z / -L.z)
            q.append(pj((p.x, max(p.y, -6.6), 0)))
        for p in me.polygons:
            ds.polygon([q[i] for i in p.vertices], fill=255)
    gr.paste((*rgb("111A36").astype(int), 255), (0, 0), ImageChops.multiply(sh.filter(ImageFilter.MaxFilter(5)), gr.getchannel("A")))
    im.alpha_composite(gr)

    def dust(pts, seed, cols):
        f_ = billow(w, h, pts, seed)
        a = np.asarray(im.convert("RGB"), np.float32).copy()
        for t, c_ in cols:
            a[f_ > t] = rgb(c_)
        e = np.zeros((h, w), bool)
        b = f_ > cols[0][0]
        e[1:] |= b[1:] != b[:-1]
        e[:, 1:] |= b[:, 1:] != b[:, :-1]
        a[grow(e, .8 * SS) & (soft(w, h, 60 * SS, seed + 3) > .47)] = rgb("0B1226")
        return paint(a)
    im = dust([(150, hz - 10, 150), (40, hz - 70, 130), (300, hz + 20, 110), (960, hz + 10, 120), (1110, hz - 40, 150), (1260, hz - 60, 170), (820, hz + 26, 80), (440, hz + 30, 70)], 81,
              [(.05, "5B78AC"), (.22, "8FA9CF"), (.44, "C6D5E8")])
    im.alpha_composite(him)
    front = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    P = [(560 + math.cos(a) * r * 1.5, 420 - abs(math.sin(a)) * r * .95, .5 + r / 420) for a, r in zip(rg.uniform(0, math.pi, 34), rg.uniform(300, 520, 34))]
    P = [q for q in P if abs(q[0] - 570) > 230 or q[1] > 420]
    shards(front, P, rg, (4, 17), "A9BAD8", "26345C")
    im.alpha_composite(front)
    im = dust([(-10, 700, 150), (120, 745, 120), (1290, 690, 150), (1150, 750, 120)], 91, [(.05, "24345E"), (.25, "3A5083"), (.5, "5B78AC")])
    dd = ImageDraw.Draw(im)
    for a in np.linspace(3.3, 6.1, 9):
        splat(dd, SS * (560 + math.cos(a) * 430), SS * (430 + math.sin(a) * 300), 34 * SS, rg, INKC, 9, toward=a)
    finish(im, "cut_jamsheed_3", out, (W, H), 99988)


def portrait(out):
    """The face on the boss card: bust, three quarters, the book of the beaten at his shoulder."""
    global SS
    keep, SS = SS, 4
    st = Stage()
    pose = {"spine": (0, -.15, 1), "chest": (0, -.26, 1), "head": (.10, -.34, .93, -12),
            "upperarm.l": (.80, -.20, -.62), "lowerarm.l": (.10, -.85, -.35),
            "upperarm.r": (-.74, -.25, -.62), "lowerarm.r": (.06, -.65, .72), "hand.r": (.1, -.4, .9)}
    f, r2w, T = jamsheed(st, pose, wind=(.55, .30, .42), mane_k=.95, locks=80, seed=5, book=((.5, .5, -.6), .8))
    wr = T("hand.r")
    d = V((-.30, .40, .75)).normalized()
    at = wr + V((0, -.05, .09))
    fist(st, wr, at, d, (-.2, -1, .1), 1.25)
    mace(st, at, d, .95, lo=.6, hi=.20)
    key, rim = (-.50, .42, .76), (.85, .35, -.50)
    o = shoot(st, "p", (-.70, -2.75, 1.84), (.01, -.05, 2.00), 100, key, rim, size=(288, 288))
    him = ink(o, st, key, (1.0, 1.0, 1.0), ((40, 30, 56), .35), (214, 226, 240), line=.75, pitch=.5, feather=.22)
    him.alpha_composite(scowl(o, st, r2w, .034, *FACE, sneer=1.1))
    w = h = 288 * SS
    rg = np.random.default_rng(3)
    im = Image.new("RGBA", (w, h), (*rgb("E9E6E0").astype(int), 255))
    d = ImageDraw.Draw(im)
    for k in range(26):                                                   # one sweep of red behind him, off a worn brush
        r = (92 + k * 1.9) * SS
        a0, a1 = rg.uniform(-3.5, -3.1), rg.uniform(-.1, .55)
        brushline(d, [(150 * SS + math.cos(a) * r, 150 * SS + math.sin(a) * r) for a in np.linspace(a0, a1, 40)], rg.uniform(1, 3.4) * SS, (*rgb("B8271F").astype(int), 255), full=.05)
    im.alpha_composite(him)
    finish(im, "portrait_jamsheed", out, (288, 288), 14800, grain=0, vig=0)
    SS = keep


SHOTS = {"1": shot1, "2": shot2, "3": shot3, "portrait": portrait}
if __name__ == "__main__":
    for a in ARGS or list(SHOTS):
        SHOTS[a](Path(OPT.get("out", ROOT / "art")))
