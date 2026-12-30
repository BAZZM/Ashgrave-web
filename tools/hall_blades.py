#!/usr/bin/env python3
"""The dungeon halls' own weapons, drawn in Blender (28 Dec; docs/GEAR_EFFECTS.md, "How a blade shows it").

Every hall has one shape of blade that all its weapons share, so a weapon is known for its hall by its outline alone,
and one palette (the hall's set's). Seven models a hall: longsword, twin, greatsword, polearm, staff, scythe and chain (the
hall's blade as a hook on a short haft, with a line and a weight that belong to the hall: `chain()`). Written to models/wpn_<hall>_<family>.glb with their rows in models/weapons.json, and
named for each hall weapon in models/mod_wear.json `weapons` (no hall drops a scythe: its model waits for a forged one).
The plain steel scythe (models/wpn_scythe.glb) is made here too.

    pip install bpy            (Blender as a Python module: no Blender install and no laptop needed)
    python3 tools/hall_blades.py [--only still_water|plain|sumi] [--family scythe|chain]

`sumi` is no hall: it is Old Sumi's set, dropped by the painted shadows of beaten bosses. Its blade is one brush stroke in wet
lacquer (`ink()`), and it has two things more: the Reet Big Brush (`brush()`) and a scroll for a shield (`scroll()`).

The game reads a model's materials by NAME (mj_figure.gd): `steel*` and `edge` are drawn as a blade's steel
(Mats.MJBLADE), `ember*` glows in its own colour, the rest take the cel tones. Grip at the origin, blade along +Y.
"""
import json
import math
import re
import sys
from pathlib import Path

import bpy  # before bmesh and mathutils: as a module, Blender brings them
import bmesh
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "models"

# steel, edge, dark (inlay), grip, wrap, accent, ember: each hall's set's colours (models/mod_wear.json item_dyes).
HALLS = {
    "still_water":   {"steel": "A9C6DE", "edge": "EEF7FF", "dark": "4A668C", "grip": "2C3557", "wrap": "DCE9F2", "accent": "9DB2C8", "ember": "66CCFF"},
    "root_court":    {"steel": "B9C8A0", "edge": "E6F0D0", "dark": "3F4A3A", "grip": "6B4A2E", "wrap": "C9B98A", "accent": "6E8F5A", "ember": "9FE870"},
    "lantern_vault": {"steel": "E8A24A", "edge": "FFE6B0", "dark": "4A3A3C", "grip": "33242B", "wrap": "A3442B", "accent": "D9A441", "ember": "FF7A1F"},
    "hollow_drum":   {"steel": "D9C8F0", "edge": "F6F0FF", "dark": "5E1F1E", "grip": "8E2A25", "wrap": "D8C08A", "accent": "C9A24A", "ember": "BFA0FF"},
    "paper_keep":    {"steel": "EFE7D2", "edge": "FFFFFF", "dark": "20222E", "grip": "20222E", "wrap": "B3342A", "accent": "B3342A", "ember": "E23A2A"},
    "twelve":        {"steel": "9AA3A4", "edge": "DADFDD", "dark": "4F565C", "grip": "4A5148", "wrap": "A9AEA6", "accent": "4C6A5E", "ember": "8FD0B0"},
    "glass_kiln":    {"steel": "BFEFE6", "edge": "F2FFFB", "dark": "35494C", "grip": "243338", "wrap": "7FB8B0", "accent": "4E7A7A", "ember": "FF8A3A"},
    # Its blade is `steel_dark`: the game lifts plain dark `steel` to grey metal (mj_figure.gd _steel), and wet ink is black.
    "sumi":          {"steel": "EFE7D2", "edge": "F4EFE2", "dark": "1A1C28", "grip": "2A2C3A", "wrap": "E8DFC8", "accent": "4A4E62", "ember": "E23A2A"},
}
# The plain steel of the smith's own scythe.
PLAIN = {"steel": "AEB6C2", "edge": "F2F5FA", "dark": "39404C", "grip": "5A4030", "wrap": "C8B48A", "accent": "6B7280", "ember": "FF9A3A"}
# Which hall weapon holds which model (items.json ids).
WEAPONS = {
    "still_water":   {"longsword": "heron_blade", "twin": "reed_cutters", "greatsword": "weir_breaker", "polearm": "wading_spear", "staff": "reed_staff", "chain": "eel_line"},
    "root_court":    {"longsword": "graft_knife", "twin": "pine_shears", "greatsword": "root_maul", "polearm": "pruning_pole", "staff": "rooted_staff", "chain": "ivy_snare"},
    "lantern_vault": {"longsword": "wick_trimmer", "twin": "moth_sickles", "greatsword": "long_lamp", "polearm": "long_snuffer", "staff": "taper_staff", "chain": "censer_chain"},
    "hollow_drum":   {"longsword": "hide_knife", "twin": "thunder_sticks", "greatsword": "thunder_mallet", "polearm": "bearers_pole", "staff": "storm_baton", "chain": "rattle_chain"},
    "paper_keep":    {"longsword": "red_margin", "twin": "unwritten_pair", "greatsword": "last_word", "polearm": "ruling_pen", "staff": "brush_staff", "chain": "red_ribbon"},
    "twelve":        {"longsword": "grit_club", "twin": "quarry_picks", "greatsword": "capstone", "polearm": "menhir_pike", "staff": "dowsing_staff", "chain": "plumb_line"},
    "glass_kiln":    {"longsword": "kiln_edge", "twin": "glass_fangs", "greatsword": "gathering_iron", "polearm": "blowpipe", "staff": "punty_rod", "chain": "glass_thread"},
    "sumi":          {"longsword": "wet_paint", "twin": "dot_and_cross", "greatsword": "the_blot", "polearm": "long_downstroke", "staff": "see_me_after", "scythe": "crossing_out", "chain": "run_on_sentence", "brush": "reet_big_brush"},
}
# family: blade length, blade width, grip below the hand, pole above the hand (0: a sword), thickness
FAMILIES = {
    "longsword":  (1.20, 0.150, 0.26, 0.0, 0.026),
    "twin":       (0.80, 0.135, 0.18, 0.0, 0.024),
    "greatsword": (1.62, 0.230, 0.44, 0.0, 0.034),
    "polearm":    (0.66, 0.170, 0.95, 0.86, 0.028),
    "scythe":     (1.12, 0.230, 0.80, 1.06, 0.030),
}
STEPS = 24


# ---------------------------------------------------------------- a hall's outline

def _profile(hall: str, u: float, length: float, width: float):
    """The blade's back and cutting edge (x of each) at u (0 at the guard, 1 at the tip), and how far up that is."""
    w = width
    if hall == "still_water":  # a heron's beak: slender, swept back, a long point; reed joints nick the back
        sweep = -0.11 * length * u * u
        nick = 0.012 if 0.33 < u < 0.37 or 0.60 < u < 0.64 else 0.0
        return sweep - w * 0.34 * (1 - u ** 2.4) + nick, sweep + w * 0.42 * (1 - u ** 3.2), u * length
    if hall == "root_court":  # a leaf with a pruning saw down its back
        half = w * (0.30 + 0.42 * math.sin(math.pi * min(u * 1.04, 1.0) ** 0.85)) * (1 - u ** 7)
        tooth = 0.024 * ((u * 10.0) % 1.0) if 0.12 < u < 0.82 else 0.0
        return -half * 0.8 - tooth, half * 1.15, u * length
    if hall == "lantern_vault":  # a flame: both sides waver, and it leans as a flame does
        c = 0.045 * math.sin(u * math.pi * 4.5) * (1 - u * 0.35) * (w / 0.15)
        half = w * 0.46 * (1 - u ** 2.2) + 0.004
        return c - half, c + half, u * length
    if hall == "hollow_drum":  # a broad chopper with a clipped tip; lightning runs down its back
        zig = 0.022 * (1 if int(u * 12) % 2 else -1) if 0.28 < u < 0.62 else 0.0
        back = -w * 0.34 + zig if u < 0.74 else -w * 0.34 + (u - 0.74) / 0.26 * w * 0.86
        edge = w * (0.40 + 0.34 * u ** 1.4) if u < 0.86 else w * (0.40 + 0.34 * 0.86 ** 1.4) - (u - 0.86) / 0.14 * w * 0.14
        return back, edge, u * length
    if hall == "paper_keep":  # a folded strip of paper: straight, one fold half way, a chisel tip
        fold = 0.034 * (w / 0.15) if u > 0.52 else 0.0
        back_y = min(u, 0.84) * length
        return fold - w * 0.40, fold + w * 0.40, u * length if u < 0.84 else None, back_y
    if hall == "twelve":  # a standing stone: a thick slab, rough sides, a blunt head
        rough = 0.010 * math.sin(u * 23.0) + 0.007 * math.sin(u * 41.0 + 1.0)
        half = w * (0.50 - 0.13 * u) * (1.0 if u < 0.93 else 1.0 - (u - 0.93) / 0.07 * 0.45)
        return -half + rough, half * 0.92 - rough * 0.6, u * length
    if hall == "sumi":  # a brush stroke: pressed down at the guard, drawn thin, pressed again (its split end is ink()'s)
        c = _ink_mid(u, length)
        half = w * _lerp_keys(INK_WIDE, u)
        return c - half, c + half * 0.94, u * length
    if hall == "plain":  # a mower's blade: even, drawn out to a point
        half = w * 0.42 * (1 - u ** 2.6)
        return -half * 0.7, half * 1.2, u * length
    # glass_kiln: a shard of glass, no two facets alike
    keys_e = [(0.0, 0.42), (0.20, 0.56), (0.42, 0.36), (0.50, 0.64), (0.74, 0.30), (1.0, 0.10)]
    keys_b = [(0.0, -0.36), (0.30, -0.44), (0.36, -0.22), (0.70, -0.20), (1.0, 0.08)]
    return _lerp_keys(keys_b, u) * w, _lerp_keys(keys_e, u) * w, u * length


# Half the stroke's width (of the blade's) along it, and where along it the hairs part.
INK_WIDE = [(0.0, 0.34), (0.03, 0.56), (0.08, 0.60), (0.16, 0.44), (0.30, 0.33), (0.46, 0.36), (0.62, 0.47), (0.74, 0.52), (1.0, 0.50)]
INK_SPLIT = 0.70


def _ink_mid(u: float, length: float) -> float:
    return length * (0.050 * math.sin(math.pi * u * 1.25) - 0.075 * u * u)


def _lerp_keys(keys, u):
    for (u0, v0), (u1, v1) in zip(keys, keys[1:]):
        if u <= u1:
            return v0 + (v1 - v0) * (u - u0) / max(u1 - u0, 1e-6)
    return keys[-1][1]


def outline(hall: str, length: float, width: float, steps: int = STEPS):
    """The blade's outline, counter-clockwise from the guard up the cutting edge and down the back, and its spine."""
    edge, back, spine = [], [], []
    for i in range(steps + 1):
        u = i / steps
        p = _profile(hall, u, length, width)
        if hall == "paper_keep":
            b, e, _, back_y = p
            edge.append((e, u * length))
            back.append((b, back_y))
        else:
            b, e, y = p
            edge.append((e, y))
            back.append((b, y))
        spine.append((u * length, (edge[-1][0] + back[-1][0]) * 0.5))
    pts = edge + back[::-1]
    out = [pts[0]]
    for p in pts[1:]:
        if (p[0] - out[-1][0]) ** 2 + (p[1] - out[-1][1]) ** 2 > 1e-8:
            out.append(p)
    return out, spine


# ---------------------------------------------------------------- shapes

class Model:
    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []
        self.turn = None  # where a point goes, for a blade that is not set straight on

    def mat(self, name: str) -> int:
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def _v(self, x, y, z):
        if self.turn:
            x, y, z = self.turn(x, y, z)
        return self.bm.verts.new((x, -z, y))  # the game's y is up along the blade; Blender's z is

    def _f(self, verts, mat):
        try:
            f = self.bm.faces.new(verts)
            f.material_index = self.mat(mat)
        except ValueError:
            pass

    def plate(self, pts, thick, face, bevel, y0=0.0, inset=0.55, spine=None, x0=0.0, z0=0.0, back=""):
        """A flat shape with bevelled sides: the outline at the middle of its thickness, a smaller one on each face.
        `back`: what the outline's second half (a blade's back) is bevelled in, when it is not `bevel`."""
        cy = sum(p[1] for p in pts) / len(pts)
        cx = sum(p[0] for p in pts) / len(pts)

        def mid(y):
            if not spine:
                return cx
            return min(spine, key=lambda s: abs(s[0] - y))[1]
        rim = [self._v(x + x0, y + y0, z0) for x, y in pts]
        for side in (1, -1):
            inner = [self._v(mid(y) + (x - mid(y)) * inset + x0, cy + (y - cy) * (1 - (1 - inset) * 0.12) + y0, z0 + side * thick * 0.5) for x, y in pts]
            n = len(pts)
            for i in range(n):
                j = (i + 1) % n
                q = [rim[i], rim[j], inner[j], inner[i]]
                self._f(q if side > 0 else q[::-1], back if back and i >= n // 2 else bevel)
            self._f(inner if side > 0 else inner[::-1], face)

    def tube(self, y0, y1, r0, r1, mat, seg=8, x=0.0, z=0.0, cap=True):
        a = [self._v(x + r0 * math.cos(2 * math.pi * i / seg), y0, z + r0 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        b = [self._v(x + r1 * math.cos(2 * math.pi * i / seg), y1, z + r1 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        for i in range(seg):
            j = (i + 1) % seg
            self._f([a[i], b[i], b[j], a[j]], mat)
        if cap:
            self._f(a, mat)
            self._f(b[::-1], mat)

    def pipe(self, pts, radii, mat, seg=6, flat=1.0, loop=False):
        """A tube along any line of points; `mat` may be a list, one a side; `flat` squashes it across x."""
        pts = [Vector(p) for p in pts]
        n = len(pts)
        rings = []
        for i, p in enumerate(pts):
            t = (pts[(i + 1) % n] - pts[i - 1]) if loop else (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
            t.normalize()
            a = Vector((1, 0, 0)) if abs(t.x) < 0.95 else Vector((0, 0, 1))
            a = (a - t * a.dot(t)).normalized()
            b = t.cross(a)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([self._v(*(p + a * (r * flat * math.cos(2 * math.pi * k / seg)) + b * (r * math.sin(2 * math.pi * k / seg)))) for k in range(seg)])
        for i in range(n if loop else n - 1):
            q, w = rings[i], rings[(i + 1) % n]
            for k in range(seg):
                j = (k + 1) % seg
                self._f([q[k], q[j], w[j], w[k]], mat if isinstance(mat, str) else mat[k % len(mat)])
        if not loop:
            for q in (rings[0], rings[-1]):
                self._f(q, mat if isinstance(mat, str) else mat[0])

    def link(self, y, z, long, wide, r, mat, side, lean=0.0):
        """One link of a chain, seen flat from the side or edge on (`side`), leaning back by `lean`."""
        pts = []
        for i in range(8):
            a = 2 * math.pi * (i + 0.5) / 8
            u, v = wide * math.cos(a), long * math.sin(a)
            pts.append((0.0 if side else u, y + v, z + (u if side else 0.0) + v * lean))
        self.pipe(pts, r, mat, 4, 1.0, True)

    def ball(self, x, y, z, r, mat, squash=(1.0, 1.0, 1.0), fine=2):
        m = Matrix.Translation((x, -z, y)) @ Matrix.Diagonal((r * squash[0], r * squash[2], r * squash[1], 1.0))
        got = bmesh.ops.create_icosphere(self.bm, subdivisions=fine, radius=1.0, matrix=m)
        faces = {f for v in got["verts"] for f in v.link_faces}
        for f in faces:
            f.material_index = self.mat(mat)

    def save(self, name: str, colours: dict) -> int:
        self.bm.normal_update()  # without it a hollow outline is filled straight across
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        for f in self.bm.faces:
            f.smooth = True  # one vertex a place: the game works out its own normals (mj_figure.gd _smooth)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            mat = bpy.data.materials.new(m)
            c = colours[m]
            mat.diffuse_color = (*c, 1.0)
            mat.use_nodes = True
            bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            bsdf.inputs["Base Color"].default_value = (*c, 1.0)
            me.materials.append(mat)
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        path = OUT / f"{name}.glb"
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True,
                                  export_apply=True, export_texcoords=False, export_normals=True, export_materials="EXPORT",
                                  export_animations=False, export_skins=False, export_morph=False)
        tris = len(me.polygons)
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)
        for m in list(bpy.data.materials):
            bpy.data.materials.remove(m)
        return tris


def _lin(hexcol: str):
    def ch(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return tuple(ch(int(hexcol[i:i + 2], 16)) for i in (0, 2, 4))


def _colours(hall: str) -> dict:
    p = HALLS.get(hall, PLAIN)
    stone = hall == "twelve"
    return {"steel": _lin(p["steel"]), "edge": _lin(p["edge"]), "steel_dark": _lin(p["dark"]), "leather": _lin(p["grip"]),
            "cloth_bone": _lin(p["wrap"]), "iron_grey": _lin(p["accent"]), "iron_dark": _lin(p["dark"]), "ember": _lin(p["ember"]),
            "blood_dark": _lin(p["ember"] if hall == "sumi" else p["wrap"] if hall in ("lantern_vault", "paper_keep") else p["accent"]),
            # a standing stone is not steel: it takes the cel tones, and only its chipped rim shines
            "stone": _lin(p["steel"]) if stone else _lin(p["dark"])}


# ---------------------------------------------------------------- a hall's furniture

def _guard(m: Model, hall: str, y: float, w: float):
    if hall == "still_water":  # a thin round guard, a ripple
        m.tube(y, y + 0.014, w * 0.62, w * 0.62, "iron_grey", 12)
        m.tube(y + 0.014, y + 0.024, w * 0.38, w * 0.34, "cloth_bone", 12)
    elif hall == "root_court":  # a twig across, a cone at each end
        m.plate([(-w * 0.95, 0), (w * 0.95, 0), (w * 0.8, 0.036), (-w * 0.8, 0.036)], 0.04, "leather", "leather", y)
        m.ball(-w * 0.95, y + 0.018, 0, 0.03, "iron_grey", (1, 1.3, 1))
        m.ball(w * 0.95, y + 0.018, 0, 0.03, "iron_grey", (1, 1.3, 1))
    elif hall == "lantern_vault":  # a lantern's cage, its flame in the middle
        m.tube(y, y + 0.02, w * 0.6, w * 0.6, "iron_dark", 6)
        m.ball(0, y + 0.055, 0, 0.042 * (w / 0.15), "ember")
        m.tube(y + 0.09, y + 0.105, w * 0.5, w * 0.36, "iron_grey", 6)
    elif hall == "hollow_drum":  # a drum: lacquer, a skin on each head
        m.tube(y, y + 0.012, w * 0.6, w * 0.6, "cloth_bone", 12)
        m.tube(y + 0.012, y + 0.058, w * 0.56, w * 0.56, "iron_dark", 12)
        m.tube(y + 0.058, y + 0.07, w * 0.6, w * 0.6, "cloth_bone", 12)
    elif hall == "paper_keep":  # a square seal
        m.tube(y, y + 0.022, w * 0.62, w * 0.62, "blood_dark", 4)
    elif hall == "twelve":  # rope, three turns
        for i in range(3):
            m.tube(y + i * 0.03, y + i * 0.03 + 0.022, w * 0.52 - i * 0.004, w * 0.52 - i * 0.004, "cloth_bone", 8)
    elif hall == "sumi" and 0.13 < w < 0.14:  # the pair: one dots the i's, and both have the bar of a t for a guard
        m.plate([(-0.135, 0), (0.115, 0.012), (0.150, 0.030), (0.105, 0.036), (-0.150, 0.028)], 0.040, "steel_dark", "edge", y, 0.8)
        seal(m, 0.0, y + 0.03 + w * 0.52, w * 0.62, 0.048)
    elif hall == "sumi":  # an ink stone's rim, and the seal on the root of the blade
        m.tube(y, y + 0.018, w * 0.50, w * 0.56, "iron_dark", 10)
        m.tube(y + 0.018, y + 0.028, w * 0.46, w * 0.40, "blood_dark", 10)
        seal(m, w * 0.02, y + 0.03 + w * 0.52, w * 0.62, 0.050 * (w / 0.15) ** 0.5)
    elif hall == "plain":
        m.tube(y, y + 0.03, w * 0.3, w * 0.34, "iron_grey", 8)
    else:  # glass_kiln: an iron collar and the gather still hot at the root
        m.tube(y, y + 0.03, w * 0.34, w * 0.42, "iron_dark", 8)
        m.ball(0, y + 0.06, 0, 0.05 * (w / 0.15), "ember", (1, 0.8, 0.7))


def _pommel(m: Model, hall: str, y: float, r: float):
    if hall == "still_water":
        m.ball(0, y, 0, r * 1.5, "iron_grey", (1, 0.7, 1))
    elif hall == "root_court":
        m.ball(0, y, 0, r * 1.7, "iron_grey", (0.9, 1.3, 0.9))
    elif hall == "lantern_vault":
        m.tube(y - 0.03, y, r * 0.6, r * 1.6, "iron_grey", 6)
    elif hall == "hollow_drum":  # a ring, for the drummer's cord
        for i in range(8):
            a = 2 * math.pi * i / 8
            m.ball(0.045 * math.cos(a), y - 0.045 + 0.045 * math.sin(a), 0, 0.016, "iron_grey")
    elif hall == "paper_keep":  # the tassel of a scroll
        m.tube(y - 0.02, y, r * 1.5, r * 1.5, "blood_dark", 4)
        m.plate([(-0.018, -0.2), (0.018, -0.2), (0.012, 0), (-0.012, 0)], 0.012, "blood_dark", "blood_dark", y - 0.02)
    elif hall == "sumi":  # the loop a brush is hung up by
        m.tube(y - 0.022, y, r * 1.1, r * 1.35, "blood_dark", 8)
        m.pipe([(0.034 * math.sin(a), y - 0.062 + 0.040 * math.cos(a), 0) for a in [2 * math.pi * i / 10 for i in range(10)]], 0.0075, "blood_dark", 5, loop=True)
    elif hall == "twelve":
        m.ball(0, y, 0, r * 1.9, "stone", (1, 0.75, 0.9))
    else:
        m.tube(y - 0.025, y, r * 1.5, r * 1.1, "iron_dark", 8)


def _grip(m: Model, hall: str, y0: float, y1: float, r: float):
    if hall == "sumi":  # paper wound close, the lacquer showing between
        m.tube(y0, y1, r, r * 0.94, "leather", 8)
        n = max(3, round((y1 - y0) / 0.052))
        for i in range(n):
            y = y0 + (y1 - y0) * (i + 0.5) / n
            m.tube(y - 0.019, y + 0.019, r * 1.20, r * 1.10, "cloth_bone", 8)
        return
    m.tube(y0, y1, r, r * 0.92, "leather", 8)
    n = max(2, int((y1 - y0) / 0.075))
    for i in range(n):  # the wrap's turns
        y = y0 + (y1 - y0) * (i + 0.5) / n
        m.tube(y - 0.012, y + 0.012, r * 1.16, r * 1.16, "cloth_bone" if hall != "lantern_vault" else "blood_dark", 8)


def ink(m: Model, length: float, width: float, thick: float, y0: float, steps: int = 16, drops: int = 2, blot: float = 0.0):
    """Old Sumi's blade: one stroke of a loaded brush. The body is wet lacquer; past INK_SPLIT it runs out into separate
    hairs of unlike length, paper shows through it in dry streaks, and a drop or two never landed.
    `blot`: how far it was let stand and spread, half way up."""
    def strip(u0, u1, mid, half, n, face, thicker, inset):
        us = [u0 + (u1 - u0) * i / n for i in range(n + 1)]
        right = [(mid(u) + half(u), u * length) for u in us]
        left = [(mid(u) - half(u), u * length) for u in us]
        m.plate(right + left[::-1], thick * thicker, face, "edge" if inset < 0.9 else face, y0, inset, [(y, mid(y / length)) for _, y in right], back=face)
    spread = lambda u: blot * max(0.0, 1 - ((u - 0.40) / 0.13) ** 2) ** 0.5 * (1 + 0.16 * math.sin(u * 95.0))
    wide = lambda u: width * (_lerp_keys(INK_WIDE, u) + spread(u))
    strip(0.0, INK_SPLIT + 0.045, lambda u: _ink_mid(u, length), wide, steps, "steel_dark", 1.0, 0.84)
    root = width * _lerp_keys(INK_WIDE, INK_SPLIT)
    # the hairs: where each leaves the stroke (of its half width), how wide it is, where it ends
    for at, fat, end, fan in ((-0.78, 0.21, 0.90, -0.30), (-0.30, 0.25, 1.0, -0.10), (0.22, 0.23, 0.955, 0.10), (0.74, 0.22, 0.86, 0.34)):
        way = lambda u: min(max((u - INK_SPLIT) / (end - INK_SPLIT), 0.0), 1.0)
        strip(INK_SPLIT, end, lambda u: _ink_mid(u, length) + root * (at + fan * way(u) ** 1.5), lambda u: root * fat * (1 - way(u) ** 1.7) + 0.0008, 6, "steel_dark", 0.9, 0.74)
    for at, u0, u1 in ((0.36, 0.36, 0.71), (-0.20, 0.47, 0.80), (-0.58, 0.56, 0.69)):  # flying white
        strip(u0, u1, lambda u: _ink_mid(u, length) + wide(u) * at * 0.8, lambda u: width * 0.030 * math.sin(math.pi * min(max((u - u0) / (u1 - u0), 0.02), 0.98)) ** 0.6, 5,
              "cloth_bone", 1.16, 0.95)
    if blot > 0.0:
        for x, u, r in ((1.12, 0.47, 0.10), (1.22, 0.33, 0.065), (-1.10, 0.36, 0.085), (-1.16, 0.50, 0.055)):
            m.ball(_ink_mid(u, length) + width * x, y0 + u * length, 0, width * r, "steel_dark", (1, 1.1, 0.7), 1)
    for i in range(drops):
        u = (1.03, 0.93)[i]
        m.ball(_ink_mid(u, length) + width * (0.40, -0.74)[i], y0 + u * length, 0, width * (0.075, 0.055)[i], "steel_dark", (1, 1.5, 0.8), 1)


def seal(m: Model, x: float, y: float, size: float, deep: float, bars=True):
    """A vermilion seal, square to both faces, with the maker's mark cut in it in paper."""
    h = size * 0.5
    m.plate([(x + h, y - h), (x + h, y + h), (x - h, y + h), (x - h, y - h)], deep, "blood_dark", "blood_dark", 0.0, 0.92)
    if bars:
        for a, b, c, d in ((-0.62, 0.42, 0.62, 0.62), (-0.62, -0.10, 0.62, 0.08), (-0.10, -0.64, 0.10, 0.5), (-0.62, -0.64, -0.42, -0.2), (0.42, -0.64, 0.62, -0.2)):
            m.plate([(x + c * h, y + b * h), (x + c * h, y + d * h), (x + a * h, y + d * h), (x + a * h, y + b * h)], deep * 1.12, "cloth_bone", "cloth_bone", 0.0, 1.0)


def _blade(m: Model, hall: str, length: float, width: float, thick: float, y0: float):
    if hall == "sumi":
        return ink(m, length, width, thick, y0, 26 if length > 1.5 else 16, 2, 0.50 if length > 1.5 else 0.0)
    pts, spine = outline(hall, length, width)
    stone = hall == "twelve"
    m.plate(pts, thick * (2.6 if stone else 1.0), "stone" if stone else "steel", "edge", y0, 0.72 if stone else 0.56, spine)
    # What runs down the middle: the hall's mark, standing a little proud of the flat.
    inl, _ = outline(hall, length * 0.62, width * (0.20 if hall != "paper_keep" else 0.10))
    mark = {"still_water": "steel_dark", "root_court": "iron_grey", "lantern_vault": "ember", "hollow_drum": "steel_dark",
            "paper_keep": "blood_dark", "twelve": "iron_grey", "glass_kiln": "ember", "plain": "steel_dark"}[hall]
    shift = spine[len(spine) // 3][1] * 0.6
    m.plate(inl, thick * (2.6 if stone else 1.0) * 1.22, mark, mark, y0 + length * 0.06, 0.6, None, shift)


def sword(hall: str, family: str) -> tuple:
    length, width, grip, pole, thick = FAMILIES[family]
    m = Model()
    r = 0.024 if family != "greatsword" else 0.028
    if pole > 0.0:
        m.tube(-grip, pole, 0.021, 0.019, "leather", 8)
        for y in (-grip, -grip * 0.5, pole - 0.16, pole - 0.08):
            m.tube(y, y + 0.03, 0.027, 0.027, "iron_grey", 8)
        m.tube(-grip - 0.05, -grip, 0.012, 0.027, "iron_dark", 8)
        _guard(m, hall, pole, width * 0.7)
        _blade(m, hall, length, width, thick, pole + 0.02)
        return m, pole + 0.02 + length, grip + 0.05
    _grip(m, hall, -grip, 0.0, r)
    _pommel(m, hall, -grip, r)
    _guard(m, hall, 0.0, width)
    _blade(m, hall, length, width, thick, 0.03)
    return m, 0.03 + length, grip + 0.05


def scythe(hall: str) -> tuple:
    """A long snath with the hall's blade set across its head, cutting edge inward, its point hooked back down."""
    length, width, butt, top, thick = FAMILIES["scythe"]
    m = Model()
    m.tube(-butt, top, 0.024, 0.021, "leather", 8)
    for y in (-butt, -0.36, 0.42, top - 0.2, top - 0.1):
        m.tube(y, y + 0.032, 0.031, 0.031, "iron_grey", 8)
    for y in (-0.24, 0.3):  # where the hands go
        for i in range(3):
            m.tube(y + i * 0.04, y + i * 0.04 + 0.026, 0.029, 0.029, "cloth_bone", 8)
    m.tube(-butt - 0.07, -butt, 0.008, 0.031, "iron_dark", 8)
    _guard(m, hall, top - 0.05, width * 0.62)

    def across(x, y, z=0.0):  # ahead of the hand (+Z, as the sickles' heads are), rising a little and then falling
        u = max(y / length, 0.0)
        return z, top + 0.05 - x + 0.16 * length * math.sin(min(u * 2.2, 1.6)) * (1 - u) - 0.42 * length * u ** 2.1, y * (1 - 0.10 * u * u) - 0.06
    m.turn = across
    _blade(m, hall, length, width, thick, 0.0)
    # The heel behind the snath: a short beak, so the head balances.
    m.plate([(-width * 0.26, -0.16), (width * 0.30, 0.03), (-width * 0.30, 0.03)], thick, "steel_dark", "edge")
    m.turn = None
    return m, top + 0.1, butt + 0.07, across(outline(hall, length, width)[1][-1][1], length), (0.0, top, 0.0)


def staff(hall: str) -> tuple:
    m = Model()
    top = 0.98
    m.tube(-0.9, top, 0.022, 0.02, "leather", 8)
    for y in (-0.9, -0.3, 0.3, top - 0.05):
        m.tube(y, y + 0.03, 0.028, 0.028, "iron_grey", 8)
    tip = top
    if hall == "still_water":  # a crescent moon over water, reeds hanging from it
        arc = [(0.17 * math.cos(a), 0.17 * math.sin(a)) for a in [math.radians(d) for d in range(-60, 241, 20)]]
        arc += [(0.115 * math.cos(a) + 0.0, 0.115 * math.sin(a) + 0.045) for a in [math.radians(d) for d in range(240, -61, -20)]]
        m.plate(arc, 0.03, "steel", "edge", top + 0.17, 0.6)
        m.ball(0, top + 0.2, 0, 0.045, "ember")
        for x in (-0.13, 0.13):
            m.plate([(-0.012, -0.2), (0.012, -0.2), (0.008, 0), (-0.008, 0)], 0.01, "cloth_bone", "cloth_bone", top + 0.1, 0.6, None, x)
        tip = top + 0.36
    elif hall == "root_court":  # a bonsai: three pads of needles on a bent bough
        m.tube(top, top + 0.16, 0.02, 0.016, "leather", 6, 0.02)
        for x, y, r in ((0.0, 0.26, 0.11), (-0.11, 0.14, 0.085), (0.12, 0.1, 0.075)):
            m.ball(x, top + y, 0, r, "iron_grey", (1.25, 0.5, 1.1))
        m.ball(0.0, top + 0.2, 0.0, 0.035, "ember")
        tip = top + 0.33
    elif hall == "lantern_vault":  # a lantern
        m.tube(top, top + 0.015, 0.075, 0.075, "iron_dark", 6)
        m.ball(0, top + 0.1, 0, 0.065, "ember", (1, 1.25, 1))
        for i in range(6):
            a = 2 * math.pi * i / 6
            m.tube(top, top + 0.19, 0.008, 0.008, "iron_dark", 4, 0.07 * math.cos(a), 0.07 * math.sin(a))
        m.tube(top + 0.19, top + 0.26, 0.09, 0.02, "iron_grey", 6)
        tip = top + 0.28
    elif hall == "hollow_drum":  # a hand drum, its beads on cords
        m.tube(top + 0.03, top + 0.045, 0.125, 0.125, "cloth_bone", 12)
        m.tube(top + 0.045, top + 0.125, 0.115, 0.115, "iron_dark", 12)
        m.tube(top + 0.125, top + 0.14, 0.125, 0.125, "cloth_bone", 12)
        for x in (-0.17, 0.17):
            m.ball(x, top + 0.085, 0, 0.03, "ember")
        m.ball(0, top + 0.17, 0, 0.03, "iron_grey")
        tip = top + 0.2
    elif hall == "paper_keep":  # a great brush, wet with red
        m.tube(top, top + 0.03, 0.04, 0.04, "blood_dark", 8)
        m.tube(top + 0.03, top + 0.2, 0.075, 0.06, "cloth_bone", 8)
        m.tube(top + 0.2, top + 0.4, 0.06, 0.004, "steel_dark", 8)
        m.ball(0, top + 0.02, 0.0, 0.02, "ember")
        tip = top + 0.4
    elif hall == "sumi":  # a circle painted in one breath, not quite closed, and the teacher's stamp in the middle of it
        c, ring = top + 0.215, 0.165
        turn = lambda a, r: (r * math.sin(a), c + r * math.cos(a))
        whole = math.radians(322)
        start = math.radians(196)
        fat = [(0.0, 0.020), (0.04, 0.036), (0.16, 0.031), (0.5, 0.022), (0.72, 0.026)]

        def arc(u0, u1, mid, half, n, face="steel_dark", deep=0.034, inset=0.78):
            us = [u0 + (u1 - u0) * i / n for i in range(n + 1)]
            for a, b in zip(us, us[1:]):  # short plates: a ring's outline must not be filled across
                q = [turn(start + whole * a, mid(a) - half(a)), turn(start + whole * a, mid(a) + half(a)), turn(start + whole * b, mid(b) + half(b)), turn(start + whole * b, mid(b) - half(b))]
                for z in (1, -1):
                    f = [m._v(p[0], p[1], z * deep * 0.5) for p in q]
                    m._f(f if z < 0 else f[::-1], face)
                for i, j in ((0, 3), (2, 1)):
                    f = [m._v(*q[i], -deep * 0.5), m._v(*q[i], deep * 0.5), m._v(*q[j], deep * 0.5), m._v(*q[j], -deep * 0.5)]
                    m._f(f, "edge" if face != "cloth_bone" else face)
        arc(0.0, 0.74, lambda u: ring, lambda u: _lerp_keys(fat, u), 20)
        for at, wide, end in ((-0.019, 0.0062, 0.90), (-0.002, 0.0080, 1.0), (0.017, 0.0070, 0.94)):
            arc(0.73, end, lambda u: ring + at * (1 + 0.5 * (u - 0.73) / 0.27), lambda u: wide * (1 - min((u - 0.73) / (end - 0.73), 1.0) ** 2) + 0.0008, 8, deep=0.028)
        arc(0.50, 0.80, lambda u: ring + 0.008, lambda u: 0.0032, 6, "cloth_bone", 0.038)
        m.tube(top, c - 0.05, 0.016, 0.012, "leather", 6)
        seal(m, 0, c, 0.150, 0.075)
        m.tube(top - 0.005, top + 0.03, 0.034, 0.026, "blood_dark", 8)
        for x in (-0.03, 0.03):  # the ink still running off it
            m.pipe([(x, c - ring + 0.01, 0), (x, c - ring - 0.07 - x, 0)], [0.011, 0.003], "steel_dark", 5)
        tip = c + ring + 0.03
    elif hall == "twelve":  # a cairn
        y = top
        for r in (0.1, 0.08, 0.062, 0.045):
            m.ball(0.012 * (1 if r in (0.1, 0.062) else -1), y + r * 0.55, 0, r, "stone", (1.15, 0.6, 1.0))
            y += r * 1.05
        m.ball(0, y + 0.02, 0, 0.028, "ember")
        tip = y + 0.05
    else:  # glass_kiln: the gather on the end of the rod, and a shard grown from it
        m.ball(0, top + 0.09, 0, 0.095, "ember", (1, 1.1, 1))
        pts, spine = outline("glass_kiln", 0.3, 0.11)
        m.plate(pts, 0.03, "steel", "edge", top + 0.14, 0.56, spine)
        tip = top + 0.44
    return m, tip, 0.9


CHAIN_SIZE = 1.346  # drawn below in the old sickle-and-chain's measure; this makes the hand's 1.3 (mj_figure.gd DRAWN_MOST) its 1.75
CHAIN_TOP = 0.45


def _hook(m: Model, hall: str, line, length: float, width: float, thick: float, steps: int, mark: str = ""):
    """The hall's blade bent along `line` (four points, z and y: a Bezier curve), its cutting edge on the inside."""
    def at(u):
        a, b, c, d = (Vector(p) for p in line)
        v = 1 - u
        return a * v ** 3 + b * 3 * v * v * u + c * 3 * v * u * u + d * u ** 3, ((b - a) * v * v + (c - b) * 2 * v * u + (d - c) * u * u).normalized()

    def bend(x, y, z=0.0):
        p, t = at(min(max(y / length, 0.0), 1.0))
        return z, p.y - t.x * x, p.x + t.y * x
    m.turn = bend
    if hall == "sumi":
        ink(m, length, width, thick, 0.0, steps, 0)
        m.turn = None
        return bend(_ink_mid(1.0, length), length)
    pts, spine = outline(hall, length, width, steps)
    stone = hall == "twelve"
    m.plate(pts, thick, "stone" if stone else "steel", "edge", 0.0, 0.72 if stone else 0.56, spine)
    if mark:
        inl, _ = outline(hall, length * 0.6, width * 0.2, max(steps // 2, 8))
        m.plate(inl, thick * 1.25, mark, mark, length * 0.05, 0.6, None, spine[len(spine) // 3][1] * 0.6)
    m.turn = None
    return bend(spine[-1][1], length)


def _haft(m: Model, y0: float, y1: float, wrap: str, r: float = 0.021):
    m.tube(y0, y1, r, r * 0.86, "leather", 8)
    for i in range(3):
        m.tube(-0.075 + i * 0.05, -0.045 + i * 0.05, r * 1.2, r * 1.2, wrap, 8, cap=False)


def chain(hall: str) -> tuple:
    """A short haft with the hall's blade hooked forward (+Z) at its head; under the hand the hall's line and its weight."""
    m = Model()
    top = CHAIN_TOP
    if hall == "still_water":  # a heron's neck and beak, and the line is an eel
        _haft(m, -0.17, 0.27, "cloth_bone", 0.019)
        neck = [(0, 0.25, 0), (0, 0.31, -0.022), (0, 0.37, -0.035), (0, 0.43, -0.018), (0, 0.47, 0.024), (0, 0.468, 0.066)]
        m.pipe(neck, [0.018, 0.02, 0.021, 0.024, 0.033, 0.026], "cloth_bone", 8)
        m.ball(0, 0.468, 0.03, 0.041, "cloth_bone", (0.85, 0.9, 1.2))
        for x in (-0.034, 0.034):
            m.ball(x, 0.478, 0.045, 0.013, "ember", fine=1)
        m.pipe([(0, 0.49, 0.02), (0, 0.51, -0.05), (0, 0.475, -0.125)], [0.016, 0.013, 0.002], "iron_dark", 5)  # its crest
        root = (0.0, 0.465, 0.06)
        point = _hook(m, hall, ((0.06, 0.465), (0.17, 0.49), (0.29, 0.44), (0.36, 0.33)), 0.34, 0.078, 0.026, 14, "steel_dark")
        eel, fat = [], []
        for i in range(15):
            u = i / 14
            eel.append((0.028 * math.sin(u * 7.0), -0.15 - 0.40 * u, -0.055 * math.sin(u * math.pi * 2.3) * (0.4 + u) - 0.05 * u))
            fat.append(0.010 + 0.019 * min(u * 1.6, 1.0))
        m.pipe(eel, fat, ["iron_dark", "cloth_bone", "iron_dark", "iron_dark", "iron_dark", "iron_dark"], 6)
        x, y, z = eel[-1]
        m.ball(x, y - 0.035, z - 0.006, 0.042, "iron_dark", (0.8, 1.5, 1.0))  # its head, jaws a little open
        m.pipe([(x, y - 0.06, z + 0.022), (x, y - 0.125, z + 0.034)], [0.022, 0.006], "cloth_bone", 5)
        for e in (-1, 1):
            m.ball(x + e * 0.031, y - 0.045, z - 0.012, 0.014, "ember", fine=1)
        for u in (4, 7, 10):  # the fin down its back
            a, b = eel[u], eel[u + 2]
            m.pipe([a, (b[0], b[1] + 0.012, b[2] - 0.055)], [0.02, 0.003], "iron_grey", 4, 0.35)
    elif hall == "root_court":  # a crooked bough, a pruning saw; a bramble, and a pine cone
        m.pipe([(0, -0.18, 0.006), (0, -0.08, 0), (0, 0.08, 0), (0.006, 0.2, -0.012), (-0.004, 0.32, 0.008), (0, 0.42, -0.004), (0, 0.5, -0.03)],
               [0.026, 0.021, 0.021, 0.021, 0.024, 0.027, 0.012], "leather", 7)
        for i in range(3):
            m.tube(-0.075 + i * 0.05, -0.045 + i * 0.05, 0.026, 0.026, "cloth_bone", 8, cap=False)
        m.pipe([(0, 0.27, 0), (0.03, 0.33, -0.055), (0.03, 0.36, -0.06)], [0.013, 0.008, 0.004], "leather", 5)  # a cut twig, with needles
        m.ball(0.03, 0.37, -0.062, 0.038, "iron_grey", (1.1, 0.6, 1.1))
        root = (0.0, 0.42, 0.01)
        point = _hook(m, hall, ((0.01, 0.42), (0.13, 0.52), (0.29, 0.45), (0.30, 0.24)), 0.36, 0.105, 0.024, 22, "iron_grey")
        vine = [(0.022 * math.sin(i * 1.1), -0.17 - 0.032 * i, 0.024 * math.cos(i * 1.1) - 0.0085 * i) for i in range(11)]
        m.pipe(vine, 0.0125, "iron_dark", 5)
        for i in range(1, 10):  # thorns, every way
            a = i * 2.2
            v = Vector(vine[i])
            m.pipe([v, v + Vector((0.043 * math.cos(a), 0.014, 0.043 * math.sin(a)))], [0.010, 0.001], "cloth_bone", 3)
        for i, e in ((3, 1), (6, -1), (8, 1)):  # ivy leaves
            v = vine[i]
            m.plate([(0, 0), (0.03, 0.02), (0.022, 0.05), (0, 0.075), (-0.022, 0.05), (-0.03, 0.02)], 0.012, "iron_grey", "iron_grey", v[1] - 0.02, 0.6, None, v[0] + e * 0.035, v[2])
        z = vine[-1][2]
        for k, (y, r) in enumerate(((-0.495, 0.034), (-0.525, 0.056), (-0.557, 0.066), (-0.590, 0.062), (-0.622, 0.049), (-0.652, 0.030))):
            m.tube(y - 0.034, y + 0.012, r * 1.06, r * 0.45, "leather" if k % 2 else "cloth_bone", 7, 0.0, z)
    elif hall == "lantern_vault":  # a flame blown forward off its wick; a chain, and the censer still lit
        _haft(m, -0.17, 0.37, "blood_dark")
        m.tube(0.36, 0.38, 0.05, 0.05, "iron_dark", 6)
        m.ball(0, 0.415, 0, 0.036, "ember")
        m.tube(0.445, 0.47, 0.046, 0.03, "iron_grey", 6)
        root = (0.0, 0.455, 0.0)
        point = _hook(m, hall, ((-0.02, 0.45), (0.10, 0.60), (0.24, 0.52), (0.36, 0.36)), 0.44, 0.115, 0.026, 18, "ember")
        for i in range(5):
            m.link(-0.195 - 0.05 * i, -0.012 * i, 0.034, 0.02, 0.0075, "iron_grey", i % 2 == 0, 0.24)
        z = -0.062
        m.link(-0.44, z, 0.022, 0.024, 0.007, "iron_grey", True)
        m.tube(-0.505, -0.455, 0.092, 0.018, "iron_dark", 6, 0, z)  # a roof with eaves
        m.tube(-0.517, -0.505, 0.078, 0.092, "iron_grey", 6, 0, z)
        m.ball(0, -0.567, z, 0.053, "ember", (1, 1.05, 1))
        for i in range(6):
            a = 2 * math.pi * i / 6
            m.tube(-0.625, -0.512, 0.0075, 0.0075, "iron_dark", 4, 0.06 * math.cos(a), z + 0.06 * math.sin(a), False)
        m.tube(-0.645, -0.62, 0.045, 0.074, "iron_grey", 6, 0, z)
        m.tube(-0.69, -0.645, 0.004, 0.018, "blood_dark", 6, 0, z)
    elif hall == "hollow_drum":  # a hand drum with a chopper through it; a thong strung with bells, and the beater
        _haft(m, -0.17, 0.36, "cloth_bone")

        def side(x, y, z):  # the drum lies on its side: a skin to the left, a skin to the right
            return y, 0.42 + x, z
        m.turn = side
        m.tube(-0.05, -0.038, 0.082, 0.088, "cloth_bone", 12)
        m.tube(-0.038, 0.038, 0.076, 0.076, "leather", 12, cap=False)
        m.tube(0.038, 0.05, 0.088, 0.082, "cloth_bone", 12)
        m.tube(-0.010, 0.010, 0.082, 0.082, "iron_grey", 12)
        m.turn = None
        root = (0.0, 0.43, 0.05)
        point = _hook(m, hall, ((0.055, 0.44), (0.17, 0.48), (0.26, 0.42), (0.33, 0.28)), 0.33, 0.12, 0.026, 22, "steel_dark")
        thong = [(0.012 * math.sin(i * 0.9), -0.16 - 0.036 * i, -0.03 * math.sin(i * 0.62) - 0.004 * i) for i in range(9)]
        m.pipe(thong, 0.0095, "leather", 5)
        for i, r in ((2, 0.026), (4, 0.03), (6, 0.026)):
            x, y, z = thong[i]
            m.ball(x, y, z, r, "iron_grey", (1.0, 0.9, 1.0))
        x, y, z = thong[-1]
        m.pipe([(x, y + 0.02, z), (x, y - 0.12, z - 0.045)], [0.013, 0.013], "iron_grey", 6)
        m.ball(x, y - 0.165, z - 0.06, 0.062, "cloth_bone", (1.0, 0.92, 1.0))
        m.pipe([(x, y - 0.145, z - 0.054), (x, y - 0.18, z - 0.066)], [0.0645, 0.0645], "blood_dark", 12)
    elif hall == "paper_keep":  # a sheet's corner, folded once; a red ribbon, and the seal that closes it
        _haft(m, -0.17, 0.44, "blood_dark", 0.019)
        m.tube(0.39, 0.475, 0.037, 0.037, "blood_dark", 4)
        root = (0.0, 0.44, 0.02)
        # straight out, then straight down: the one hall whose hook has a corner in it
        face = [(0.02, 0.475), (0.300, 0.475), (0.345, 0.43), (0.300, 0.205), (0.243, 0.265), (0.265, 0.402), (0.02, 0.402)]
        m.turn = lambda x, y, z: (z, y, x)
        for part, off in ((face[:3] + [(0.265, 0.402), (0.02, 0.402)], 0.0), ([(0.345, 0.43), (0.300, 0.205), (0.243, 0.265), (0.265, 0.402)], 0.012)):
            m.plate(part, 0.022, "steel", "edge", 0.0, 0.62, None, 0.0, off)
        m.plate([(0.045, 0.431), (0.235, 0.431), (0.235, 0.446), (0.045, 0.446)], 0.028, "blood_dark", "blood_dark", 0.0, 0.8)
        m.turn = None
        point = (0.012, 0.205, 0.300)
        band, y, z = [], -0.165, 0.0
        for i in range(8):  # folded over and over as a shrine's paper is, and turning as it falls
            band.append((0.030 * math.sin(i * 0.8), y, z + (0.052 if i % 2 else -0.052) * min(1.0, i * 0.5)))
            y -= 0.048
        for a, b in zip(band, band[1:]):
            w = 0.030
            c = [(a[0] - w * 0.7, a[1] + w, a[2]), (a[0] + w * 0.7, a[1] + w * 0.4, a[2]), (b[0] + w * 0.7, b[1] - w * 0.2, b[2]), (b[0] - w * 0.7, b[1] + w * 0.4, b[2])]
            f = [m._v(*p) for p in c]
            g = [m._v(p[0], p[1] - 0.008, p[2]) for p in c]
            m._f(f, "blood_dark")
            m._f(g[::-1], "blood_dark")
            for k in range(4):
                j = (k + 1) % 4
                m._f([f[k], f[j], g[j], g[k]], "blood_dark")
        x, y, z = band[-1]
        m.tube(y - 0.03, y + 0.012, 0.022, 0.016, "iron_dark", 4, x, z)
        m.tube(y - 0.115, y - 0.03, 0.058, 0.058, "cloth_bone", 4, x, z)
        m.tube(y - 0.14, y - 0.115, 0.064, 0.064, "blood_dark", 4, x, z)
    elif hall == "twelve":  # a mason's pick with a standing stone for a head; a knotted line, and the plumb bob
        _haft(m, -0.17, 0.47, "cloth_bone", 0.022)
        for i in range(3):
            m.tube(0.36 + i * 0.045, 0.39 + i * 0.045, 0.036, 0.036, "cloth_bone", 7)
        root = (0.0, 0.43, 0.0)
        point = _hook(m, hall, ((-0.13, 0.41), (0.02, 0.46), (0.17, 0.46), (0.31, 0.375)), 0.46, 0.135, 0.075, 14, "iron_grey")
        rope = [(0.006 * math.sin(i * 1.3), -0.16 - 0.04 * i, -0.0011 * i * i) for i in range(8)]
        m.pipe(rope, 0.0125, "cloth_bone", 6)
        for i in (2, 4, 6):
            x, y, z = rope[i]
            m.ball(x, y, z, 0.026, "cloth_bone", (1, 0.8, 1))
        x, y, z = rope[-1]
        m.tube(y - 0.022, y + 0.006, 0.05, 0.022, "iron_grey", 8, x, z)
        m.tube(y - 0.072, y - 0.022, 0.078, 0.068, "stone", 8, x, z)
        m.tube(y - 0.088, y - 0.072, 0.072, 0.072, "iron_grey", 8, x, z)
        m.tube(y - 0.235, y - 0.088, 0.004, 0.066, "stone", 8, x, z)
    elif hall == "sumi":  # a hooked stroke; a line of running ink with its commas, and the full stop it never gets to
        _haft(m, -0.17, 0.42, "cloth_bone", 0.020)
        m.tube(0.385, 0.41, 0.034, 0.034, "blood_dark", 8)
        root = (0.0, 0.44, 0.0)
        point = _hook(m, hall, ((-0.02, 0.43), (0.18, 0.55), (0.30, 0.44), (0.29, 0.19)), 0.44, 0.125, 0.030, 14)
        m.turn = lambda x, y, z: (z, y, x)
        seal(m, 0.012, 0.462, 0.062, 0.044)
        m.turn = None
        line = [(0.012 * math.sin(i * 1.2), -0.16 - 0.036 * i, -0.030 * math.sin(i * 0.75) - 0.004 * i) for i in range(9)]
        m.pipe(line, [0.013, 0.009, 0.012, 0.007, 0.011, 0.007, 0.012, 0.008, 0.010], "steel_dark", 6)
        for i in (2, 5):  # a comma: a dot and its tail
            x, y, z = line[i]
            m.ball(x, y, z, 0.029, "iron_dark", (0.9, 1, 1))
            m.pipe([(x, y - 0.012, z + 0.012), (x, y - 0.045, z + 0.022), (x, y - 0.075, z + 0.002)], [0.022, 0.014, 0.002], "iron_dark", 6)
        x, y, z = line[-1]
        m.tube(y - 0.02, y + 0.006, 0.026, 0.016, "blood_dark", 8, x, z)
        m.ball(x, y - 0.080, z, 0.070, "iron_dark", (1, 0.96, 1))
        m.pipe([(x, y - 0.066, z), (x, y - 0.094, z)], [0.0725, 0.0725], "cloth_bone", 14)
    else:  # glass_kiln: a shard still on its iron; a drawn thread hung with drops, and a gather that burst as it cooled
        _haft(m, -0.17, 0.42, "cloth_bone", 0.018)
        m.tube(0.36, 0.40, 0.027, 0.036, "iron_dark", 8)
        m.ball(0, 0.435, 0.0, 0.05, "ember", (0.85, 0.9, 1))
        root = (0.0, 0.44, 0.02)
        point = _hook(m, hall, ((0.02, 0.45), (0.20, 0.55), (0.27, 0.42), (0.27, 0.19)), 0.38, 0.115, 0.03, 20, "ember")
        m.pipe([(0, 0.44, -0.01), (0, 0.485, -0.05), (0, 0.55, -0.095)], [0.018, 0.022, 0.001], ["steel", "edge", "steel", "steel"], 4)
        line = [(0.008 * math.sin(i * 1.5), -0.16 - 0.037 * i, -0.02 * math.sin(i * 0.5) - 0.004 * i) for i in range(9)]
        m.pipe(line, 0.006, "ember", 5)
        for i, r in ((1, 0.014), (3, 0.019), (5, 0.024), (7, 0.029)):  # drops, larger as they run down
            x, y, z = line[i]
            m.pipe([(x, y + r * 1.9, z), (x, y + r * 0.3, z), (x, y - r * 0.6, z), (x, y - r, z)], [0.003, r * 0.8, r * 0.85, r * 0.3], "cloth_bone", 6)
        x, y, z = line[-1]
        c = Vector((x, y - 0.075, z))
        m.ball(*c, 0.046, "ember")
        for a, b, l in ((0, -90, 0.125), (10, -25, 0.115), (90, 5, 0.09), (170, -40, 0.11), (270, -10, 0.09), (60, -55, 0.09), (200, 30, 0.085), (330, 38, 0.08)):
            a, b = math.radians(a), math.radians(b)
            d = Vector((math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b)))
            m.pipe([c + d * 0.025, c + d * 0.055, c + d * l], [0.013, 0.021, 0.001], ["steel", "edge", "steel", "steel"], 4)
    bmesh.ops.scale(m.bm, vec=(CHAIN_SIZE,) * 3, verts=m.bm.verts[:])
    big = lambda p: tuple(v * CHAIN_SIZE for v in p)
    return m, 0.48 * CHAIN_SIZE, 0.65 * CHAIN_SIZE, big(point), big(root)


def brush() -> tuple:
    """The Reet Big Brush: a sign writer's brush for signs that can be read from Lancashire. Bamboo, a lacquered collar and
    a head of real hair (locks, not a cone), still loaded."""
    m = Model()
    m.tube(-0.46, 0.50, 0.030, 0.034, "cloth_bone", 10)
    for y in (-0.30, -0.02, 0.26):  # the bamboo's joints
        m.tube(y - 0.010, y + 0.010, 0.037, 0.037, "cloth_bone", 10)
        m.tube(y - 0.003, y + 0.003, 0.0385, 0.0385, "iron_dark", 10, cap=False)
    _pommel(m, "sumi", -0.46, 0.028)
    m.tube(0.44, 0.50, 0.050, 0.070, "blood_dark", 12)
    m.tube(0.50, 0.60, 0.070, 0.120, "leather", 14)
    m.tube(0.60, 0.635, 0.130, 0.130, "blood_dark", 14)
    seal(m, 0.0, 0.535, 0.075, 0.215)
    # The head: rings with a lock to every other corner, fat in the belly, drawn to a point that leans.
    seg, base, long = 18, 0.63, 1.06
    fat = [(0.0, 0.112), (0.10, 0.150), (0.28, 0.190), (0.45, 0.186), (0.62, 0.142), (0.78, 0.086), (0.90, 0.040), (1.0, 0.004)]
    lean = lambda u: 0.10 * u ** 2.6
    wet = 0.34

    def ring(u, k):
        r = _lerp_keys(fat, u)
        out = []
        for i in range(seg):
            a = 2 * math.pi * i / seg + 0.35 * u
            deep = 1.0 if i % 2 else 0.86 - 0.05 * ((i * 7) % 3)
            out.append(m._v(lean(u) + r * k * deep * math.cos(a), base + long * (u + (0.055 * ((i * 5) % 4) / 3 if abs(u - wet) < 0.001 else 0.0)), r * k * deep * math.sin(a)))
        return out
    us = [0.0, 0.10, 0.22, wet, 0.46, 0.62, 0.78, 0.90, 1.0]
    rings = [ring(u, 1.0) for u in us]
    for n, (q, w) in enumerate(zip(rings, rings[1:])):
        for i in range(seg):
            j = (i + 1) % seg
            m._f([q[i], w[i], w[j], q[j]], "cloth_bone" if us[n + 1] <= wet else "steel_dark")
    m._f(rings[0], "cloth_bone")
    for a, u, out in ((0.4, 0.55, 0.10), (2.3, 0.50, 0.09), (4.0, 0.58, 0.11), (5.4, 0.47, 0.08)):  # locks that have come away
        r = _lerp_keys(fat, u)
        d = Vector((math.cos(a), 0, math.sin(a)))
        p = Vector((lean(u), base + long * u, 0)) + d * r * 0.86
        m.pipe([p, p + d * 0.045 + Vector((0, 0.10, 0)), p + d * out + Vector((0, 0.25, 0))], [0.030, 0.022, 0.002], "steel_dark", 5)
    m.ball(lean(1.0) + 0.045, base + long * 1.0, 0.02, 0.019, "steel_dark", (1, 1.6, 1), 1)
    m.ball(lean(1.0) + 0.10, base + long * 0.93, -0.03, 0.013, "steel_dark", (1, 1.5, 1), 1)
    return m, base + long, 0.55


def scroll() -> tuple:
    """A hanging scroll held up as a shield: rollers top and bottom, paper bellied out between them, a circle in one stroke
    on it and a seal. The front is +Z and the arm goes behind, as the other shields have it (models/wpn_shield_*.glb)."""
    m = Model()
    top, low, half = 0.50, -0.48, 0.265

    def bent(x, y, z):  # the paper's belly
        return x, y, z + 0.085 - 0.55 * x * x - 0.10 * (y - 0.01) ** 2

    def across(x, y, z):
        return y, x, z
    for y in (top, low):
        m.turn = lambda x, yy, z, y=y: (yy, y + x, z + 0.055)
        m.tube(-half - 0.035, half + 0.035, 0.030, 0.030, "iron_dark", 10)
        for e in (-1, 1):
            a, b = sorted((e * (half + 0.035), e * (half + 0.075)))
            m.tube(a, b, 0.040, 0.040, "blood_dark", 10)
    m.turn = bent
    nx, ny = 6, 7
    for z, name in ((0.0, "cloth_bone"), (-0.016, "leather")):
        g = [[m._v(-half + 2 * half * i / nx, low + (top - low) * k / ny, z) for i in range(nx + 1)] for k in range(ny + 1)]
        for k in range(ny):
            for i in range(nx):
                f = [g[k][i], g[k][i + 1], g[k + 1][i + 1], g[k + 1][i]]
                m._f(f if z == 0.0 else f[::-1], name)
    for e in (-1, 1):  # its lacquered sides, so that it can take a blow
        for k in range(ny):
            y0, y1 = low + (top - low) * k / ny, low + (top - low) * (k + 1) / ny
            c = [(e * half - 0.018, -0.022), (e * half + 0.018, -0.022), (e * half + 0.018, 0.016), (e * half - 0.018, 0.016)]
            a, b = [m._v(x, y0, z) for x, z in c], [m._v(x, y1, z) for x, z in c]
            for i in range(4):
                j = (i + 1) % 4
                m._f([a[i], a[j], b[j], b[i]], "iron_dark")
    # The circle, and the hairs of its tail.
    cx, cy, ring = 0.0, 0.045, 0.165

    def stroke(a0, a1, r0, fat0, fat1, n):
        for i in range(n):
            q = []
            for t in (i / n, (i + 1) / n):
                a, f = math.radians(a0 + (a1 - a0) * t), fat0 + (fat1 - fat0) * t
                q.append([m._v(cx + (r0 + s * f) * math.sin(a), cy + (r0 + s * f) * math.cos(a), 0.008) for s in (-1, 1)])
            m._f([q[0][0], q[0][1], q[1][1], q[1][0]], "iron_dark")
    stroke(200, 215, ring, 0.014, 0.036, 2)
    stroke(215, 330, ring, 0.036, 0.026, 8)
    stroke(330, 450, ring, 0.026, 0.030, 8)
    for off, end in ((-0.020, 500), (0.000, 528), (0.020, 512)):
        stroke(450, end, ring + off, 0.008, 0.001, 5)
    h, sx, sy = 0.040, 0.165, -0.315
    for g, z in ((1.0, 0.008), ):
        m._f([m._v(sx - h, sy - h, z), m._v(sx + h, sy - h, z), m._v(sx + h, sy + h, z), m._v(sx - h, sy + h, z)], "blood_dark")
    for y in (-0.36, -0.30, -0.24):  # three lines of writing nobody has finished
        m._f([m._v(-0.19, y, 0.008), m._v(-0.19 + 0.16 + y * 0.12, y, 0.008), m._v(-0.19 + 0.17 + y * 0.12, y + 0.018, 0.008), m._v(-0.19, y + 0.018, 0.008)], "iron_dark")
    m.turn = across
    m.tube(-0.13, 0.13, 0.017, 0.017, "leather", 6, 0.0, 0.0)  # the bar the hand holds
    m.turn = None
    for x in (-0.13, 0.13):
        m.pipe([(x, 0, 0), (x * 1.2, 0, 0.055)], 0.015, "leather", 5)
    return m, 0.53, 0.51


def build(hall: str, family: str) -> tuple:
    more = {}
    if family in ("brush", "scroll"):
        m, tip, butt = brush() if family == "brush" else scroll()
    elif family in ("scythe", "chain"):
        # `point` is the blade's own point and `root` where it leaves the haft: off the haft's line, so named apart from `tip`.
        m, tip, butt, point, root = scythe(hall) if family == "scythe" else chain(hall)
        more = {"root": [round(v, 3) for v in root], "point": [round(v, 3) for v in point]}
    else:
        m, tip, butt = staff(hall) if family == "staff" else sword(hall, family)
    name = family if hall == "plain" else "shield_sumi" if family == "scroll" else f"{hall}_{family}"
    tris = m.save("wpn_" + name, _colours(hall))
    return name, {"grip": [0, 0, 0], "axis": [0, 1, 0], "tip": round(tip, 3), "butt": round(butt, 3), **more}, tris


def main() -> None:
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
    one = sys.argv[sys.argv.index("--family") + 1] if "--family" in sys.argv else ""
    table = json.loads((OUT / "weapons.json").read_text())
    for hall in [*HALLS, "plain"]:
        if only and hall != only:
            continue
        for family in ["scythe"] if hall == "plain" else [*FAMILIES, "staff", "chain", *(["brush", "scroll"] if hall == "sumi" else [])]:
            if one and family != one:
                continue
            name, row, tris = build(hall, family)
            table[name] = row
            print(f"wpn_{name}.glb  {tris} triangles  tip {row['tip']}  {(OUT / ('wpn_' + name + '.glb')).stat().st_size} bytes")
    (OUT / "weapons.json").write_text(json.dumps(table, indent=1))
    # mod_wear.json is laid out by hand: only the names in its `weapons` block change.
    text = (OUT / "mod_wear.json").read_text()
    at = text.index('"weapons": {')
    end = text.index("}", at)
    block = text[at:end]
    for hall in HALLS:
        for family, wid in WEAPONS[hall].items():
            if (not only or hall == only) and (not one or family == one):
                block, n = re.subn(r'"%s": "[a-z_0-9]+"' % wid, '"%s": "%s_%s"' % (wid, hall, family), block)
                assert n == 1, wid
    (OUT / "mod_wear.json").write_text(text[:at] + block + text[end:])

if __name__ == "__main__":
    main()
