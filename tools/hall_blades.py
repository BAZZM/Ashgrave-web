#!/usr/bin/env python3
"""The dungeon halls' own weapons, drawn in Blender (28 Dec; docs/GEAR_EFFECTS.md, "How a blade shows it").

Every hall has one shape of blade that all its weapons share, so a weapon is known for its hall by its outline alone,
and one palette (the hall's set's). Six models a hall: longsword, twin, greatsword, polearm, staff, scythe; a hall's
chain stays the sickle and chain. Written to models/wpn_<hall>_<family>.glb with their rows in models/weapons.json, and
named for each hall weapon in models/mod_wear.json `weapons` (no hall drops a scythe: its model waits for a forged one).
The plain steel scythe (models/wpn_scythe.glb) is made here too.

    pip install bpy            (Blender as a Python module: no Blender install and no laptop needed)
    python3 tools/hall_blades.py [--only still_water|plain] [--family scythe]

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
}
# The plain steel of the smith's own scythe.
PLAIN = {"steel": "AEB6C2", "edge": "F2F5FA", "dark": "39404C", "grip": "5A4030", "wrap": "C8B48A", "accent": "6B7280", "ember": "FF9A3A"}
# Which hall weapon holds which model (items.json ids).
WEAPONS = {
    "still_water":   {"longsword": "heron_blade", "twin": "reed_cutters", "greatsword": "weir_breaker", "polearm": "wading_spear", "staff": "reed_staff"},
    "root_court":    {"longsword": "graft_knife", "twin": "pine_shears", "greatsword": "root_maul", "polearm": "pruning_pole", "staff": "rooted_staff"},
    "lantern_vault": {"longsword": "wick_trimmer", "twin": "moth_sickles", "greatsword": "long_lamp", "polearm": "long_snuffer", "staff": "taper_staff"},
    "hollow_drum":   {"longsword": "hide_knife", "twin": "thunder_sticks", "greatsword": "thunder_mallet", "polearm": "bearers_pole", "staff": "storm_baton"},
    "paper_keep":    {"longsword": "red_margin", "twin": "unwritten_pair", "greatsword": "last_word", "polearm": "ruling_pen", "staff": "brush_staff"},
    "twelve":        {"longsword": "grit_club", "twin": "quarry_picks", "greatsword": "capstone", "polearm": "menhir_pike", "staff": "dowsing_staff"},
    "glass_kiln":    {"longsword": "kiln_edge", "twin": "glass_fangs", "greatsword": "gathering_iron", "polearm": "blowpipe", "staff": "punty_rod"},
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
    if hall == "plain":  # a mower's blade: even, drawn out to a point
        half = w * 0.42 * (1 - u ** 2.6)
        return -half * 0.7, half * 1.2, u * length
    # glass_kiln: a shard of glass, no two facets alike
    keys_e = [(0.0, 0.42), (0.20, 0.56), (0.42, 0.36), (0.50, 0.64), (0.74, 0.30), (1.0, 0.10)]
    keys_b = [(0.0, -0.36), (0.30, -0.44), (0.36, -0.22), (0.70, -0.20), (1.0, 0.08)]
    return _lerp_keys(keys_b, u) * w, _lerp_keys(keys_e, u) * w, u * length


def _lerp_keys(keys, u):
    for (u0, v0), (u1, v1) in zip(keys, keys[1:]):
        if u <= u1:
            return v0 + (v1 - v0) * (u - u0) / max(u1 - u0, 1e-6)
    return keys[-1][1]


def outline(hall: str, length: float, width: float):
    """The blade's outline, counter-clockwise from the guard up the cutting edge and down the back, and its spine."""
    edge, back, spine = [], [], []
    for i in range(STEPS + 1):
        u = i / STEPS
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

    def plate(self, pts, thick, face, bevel, y0=0.0, inset=0.55, spine=None, x0=0.0, z0=0.0):
        """A flat shape with bevelled sides: the outline at the middle of its thickness, a smaller one on each face."""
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
                self._f(q if side > 0 else q[::-1], bevel)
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

    def ball(self, x, y, z, r, mat, squash=(1.0, 1.0, 1.0)):
        m = Matrix.Translation((x, -z, y)) @ Matrix.Diagonal((r * squash[0], r * squash[2], r * squash[1], 1.0))
        got = bmesh.ops.create_icosphere(self.bm, subdivisions=2, radius=1.0, matrix=m)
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
            "blood_dark": _lin(p["wrap"] if hall in ("lantern_vault", "paper_keep") else p["accent"]),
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
    elif hall == "twelve":
        m.ball(0, y, 0, r * 1.9, "stone", (1, 0.75, 0.9))
    else:
        m.tube(y - 0.025, y, r * 1.5, r * 1.1, "iron_dark", 8)


def _grip(m: Model, hall: str, y0: float, y1: float, r: float):
    m.tube(y0, y1, r, r * 0.92, "leather", 8)
    n = max(2, int((y1 - y0) / 0.075))
    for i in range(n):  # the wrap's turns
        y = y0 + (y1 - y0) * (i + 0.5) / n
        m.tube(y - 0.012, y + 0.012, r * 1.16, r * 1.16, "cloth_bone" if hall != "lantern_vault" else "blood_dark", 8)


def _blade(m: Model, hall: str, length: float, width: float, thick: float, y0: float):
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


def build(hall: str, family: str) -> tuple:
    more = {}
    if family == "scythe":
        # `point` is the blade's own point and `root` where it leaves the snath: off the snath's line, so named apart from `tip`.
        m, tip, butt, point, root = scythe(hall)
        more = {"root": [round(v, 3) for v in root], "point": [round(v, 3) for v in point]}
    else:
        m, tip, butt = staff(hall) if family == "staff" else sword(hall, family)
    name = family if hall == "plain" else f"{hall}_{family}"
    tris = m.save("wpn_" + name, _colours(hall))
    return name, {"grip": [0, 0, 0], "axis": [0, 1, 0], "tip": round(tip, 3), "butt": round(butt, 3), **more}, tris


def main() -> None:
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
    one = sys.argv[sys.argv.index("--family") + 1] if "--family" in sys.argv else ""
    table = json.loads((OUT / "weapons.json").read_text())
    for hall in [*HALLS, "plain"]:
        if only and hall != only:
            continue
        for family in ["scythe"] if hall == "plain" else [*FAMILIES, "staff"]:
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
            if not only or hall == only:
                block, n = re.subn(r'"%s": "[a-z_0-9]+"' % wid, '"%s": "%s_%s"' % (wid, hall, family), block)
                assert n == 1, wid
    (OUT / "mod_wear.json").write_text(text[:at] + block + text[end:])

if __name__ == "__main__":
    main()
