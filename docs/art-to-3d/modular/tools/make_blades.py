"""Tiered blades for the smith (batch 9): longsword, twin, greatsword, five tiers each. Procedural, no AI, no downloads.

    blender -b --factory-startup -P make_blades.py -- OUT_DIR [EXISTING_WEAPONS_JSON]

Writes OUT_DIR/wpn_<family>_t<N>.glb and OUT_DIR/weapons.json (the existing rows, then one per blade).

Space (glTF): the hand grips the origin, the blade runs along +Y, its flat faces +Z/-Z, its cutting side is +X (the same
as the game's own MeshKit.blade). In Blender that is length Z, width X, thickness Y. Metres.

Built for the game's MJCEL shader and ink hull (game/scripts/mats.gd), which decide how it is modelled:
  * two flat tones per material, cut by one key light: every plane is its own facet. The game averages normals per
    position WITHIN one material, so neighbouring planes carry different materials, or meet over a small chamfer whose
    vertices take the big plane's normal (weighted normals, written to the file).
  * the ink hull pushes out along the normals: a cutting edge wraps round both sides in ONE material, so its normals
    point sideways and the line is drawn.
  * the ink line is thick at game distance, so tiers differ by big shapes, not by small notches.
Materials, flat colours: steel, steel_dark, edge, leather, cloth_bone, ember (glows), shadow (drawn ink lines).
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

a = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(a[0])
OLD = a[1] if len(a) > 1 else os.path.join(OUT, "weapons.json")
os.makedirs(OUT, exist_ok=True)

COLOURS = {"steel": "#C2C5C9", "steel_dark": "#6E7683", "edge": "#F4F1E8", "leather": "#5A4A3C",
           "cloth_bone": "#DAD5C8", "ember": "#FF6A1A", "shadow": "#121317"}


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {}
for n_, h_ in COLOURS.items():
    m_ = bpy.data.materials.new(n_)
    m_.use_nodes = True
    m_.diffuse_color = lin(h_)
    b_ = m_.node_tree.nodes["Principled BSDF"]
    b_.inputs["Base Color"].default_value = lin(h_)
    b_.inputs["Roughness"].default_value = 0.9
    if n_ == "ember":
        b_.inputs["Emission Color"].default_value = lin(h_)
        b_.inputs["Emission Strength"].default_value = 2.0
    MATS[n_] = m_


class Mesh:
    """Vertices, faces and a material per face; parts are added with their faces already turned outward."""

    def __init__(self):
        self.v, self.f, self.m, self.n = [], [], [], {}  # n: vertex -> a normal of its own

    def add(self, verts, faces, mats, ref=None):
        """ref(centre) -> a point inside the part; faces are turned away from it."""
        i0 = len(self.v)
        verts = [Vector(p) for p in verts]
        self.v += verts
        for f, mt in zip(faces, mats if isinstance(mats, list) else [mats] * len(faces)):
            pts, keep = [], []
            for i in f:
                if not any((verts[i] - p).length < 1e-6 for p in pts):
                    pts.append(verts[i]); keep.append(i)
            if len(keep) < 3:
                continue
            n = Vector((0, 0, 0))
            for k in range(len(pts)):
                n += pts[k].cross(pts[(k + 1) % len(pts)])
            if n.length < 1e-10:
                continue
            c = sum(pts, Vector()) / len(pts)
            if ref is not None and n.dot(c - ref(c)) < 0:
                keep.reverse()
            self.f.append([i + i0 for i in keep]); self.m.append(mt)

    # ---- the blade
    def blade(self, st, apex, ridge=0.5, bevel="steel", lit="steel", dark="steel_dark", channel=None):
        """st: stations from the guard up, each (z, coreL, coreR, outL, outR, dzL, dzR, t): the core's two sides in x,
        how far the cutting bevel stands out from each, that edge point's shift in z, half thickness. apex (x, z).
        channel: {z0, z1, w, depth, mat}: a groove down the ridge between z0 and z1, w its half width."""
        cols = []
        for (z, cl, cr, ol, or_, dl, dr, t) in st:
            xr = cl + (cr - cl) * ridge
            w = d = 0.0
            if channel and channel["z0"] <= z <= channel["z1"]:
                u = (z - channel["z0"]) / (channel["z1"] - channel["z0"])
                w = channel["w"] * (1 - 0.55 * u ** 2)
                d = channel["depth"]
            cols.append([(cl - ol, 0.0, z + dl), (cl, t * 0.62, z), (xr - w, t, z), (xr - w * 0.55, t - d, z),
                         (xr + w * 0.55, t - d, z), (xr + w, t, z), (cr, t * 0.62, z), (cr + or_, 0.0, z + dr)])
        cmat = channel["mat"] if channel else lit
        for sg in (-1, 1):                                      # -y is the front (glTF +Z)
            lf, rt = (lit, dark) if sg < 0 else (dark, lit)     # each viewer sees the left plane lit, the right dark
            mats = [bevel, lf, "shadow", cmat, "shadow", rt, bevel]
            verts = [(x, sg * y, z) for row in cols for (x, y, z) in row]
            # the point is one wedge of the bevel's material over both sides, so the ink hull closes to a single tip;
            # the planes run out below it
            lz, lx, lt = st[-1][0], (cols[-1][2][0] + cols[-1][5][0]) / 2, st[-1][7]
            verts += [(apex[0], 0.0, apex[1]), (lx + (apex[0] - lx) * 0.62, sg * lt * 0.5, lz + (apex[1] - lz) * 0.62)]
            faces, fm = [], []
            for r in range(len(cols) - 1):
                for c in range(7):
                    faces.append([r * 8 + c, r * 8 + c + 1, (r + 1) * 8 + c + 1, (r + 1) * 8 + c]); fm.append(mats[c])
            r = len(cols) - 1
            tip, run = len(verts) - 2, len(verts) - 1
            for c in range(1, 6):
                faces.append([r * 8 + c, r * 8 + c + 1, run]); fm.append(mats[c])
            faces += [[r * 8, r * 8 + 1, run, tip], [r * 8 + 6, r * 8 + 7, tip, run]]; fm += [bevel, bevel]
            self.add(verts, faces, fm, ref=lambda c_, s_=sg: Vector((c_.x, -s_ * 1.0, c_.z)))

    # ---- flat hardware: an outline in (x, z), extruded in y with a chamfer
    def plate(self, pts, hy, mat, ch=0.004, side=None, cy=0.0):
        n = len(pts)
        area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
        if area < 0:
            pts = pts[::-1]
        ins = []
        for i in range(n):
            p0, p1, p2 = (Vector(pts[(i + k) % n]) for k in (-1, 0, 1))
            d0, d1 = (p1 - p0).normalized(), (p2 - p1).normalized()
            n0, n1 = Vector((-d0.y, d0.x)), Vector((-d1.y, d1.x))
            b = n0 + n1
            b = b.normalized() if b.length > 1e-3 else n0
            ins.append(p1 + b * min(ch / max(b.dot(n0), 0.35), ch * 2.2))
        v = ([(p.x, cy - hy, p.y) for p in ins] + [(p[0], cy - hy + ch, p[1]) for p in pts] +
             [(p[0], cy + hy - ch, p[1]) for p in pts] + [(p.x, cy + hy, p.y) for p in ins])
        f, m = [list(range(n)), list(range(4 * n - 1, 3 * n - 1, -1))], [mat, mat]
        for k in range(3):
            for i in range(n):
                j = (i + 1) % n
                f.append([k * n + i, (k + 1) * n + i, (k + 1) * n + j, k * n + j]); m.append(side or mat)
        self.add(v, f, m)                                       # wound consistently: counter-clockwise seen from -y

    def lathe(self, prof, mats, seg=8, sy=0.8, slant=0.0, close=True, radial=False):
        """prof: [(z, r)]; mats: one per ring gap (or one name); slant tilts each ring (a diagonal wrap)."""
        v, f, m = [], [], []
        for z, r in prof:
            for k in range(seg):
                an = 2 * math.pi * k / seg
                v.append((math.sin(an) * r, -math.cos(an) * r * sy, z + slant * math.sin(an)))
        for i in range(len(prof) - 1):
            for k in range(seg):
                j = (k + 1) % seg
                f.append([i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k])
                m.append(mats if isinstance(mats, str) else mats[i % len(mats)])
        if close:
            f += [list(range(seg)), [(len(prof) - 1) * seg + k for k in range(seg)]]
            m += [m[0], m[-1]]
        z0, z1 = prof[0][0], prof[-1][0]
        if radial:  # bands of two materials on one round handle: same normals, or the ink hull opens between them
            for i, q in enumerate(v):
                self.n[len(self.v) + i] = Vector((q[0], q[1] / sy ** 2, 0)).normalized()
        self.add(v, f, m, ref=lambda c_: Vector((0, 0, min(max(c_.z, z0 + 1e-3), z1 - 1e-3))))

    def grip(self, z0, z1, r, wrap, gap, turns, sy=0.78):
        """A handle bound on the slant: broad bands of `wrap`, thin sunk bands of `gap`."""
        prof, mats = [], []
        h = (z1 - z0) / turns
        for k in range(turns):
            z = z0 + k * h
            rr = r * (1.0 + 0.08 * math.sin(math.pi * (k + 0.5) / turns))
            prof += [(z + h * 0.10, rr), (z + h * 0.80, rr)]
            mats += [wrap, gap]
        self.lathe([(z0 - 0.012, r * 0.9)] + prof + [(z1 + 0.012, r * 0.9)], [gap] + mats[:-1] + [gap], seg=7, sy=sy,
                   slant=h * 0.30, radial=True)

    # ---- ink: thin dark slivers drawn on whatever surface is there, both faces
    def ink(self, lines, mat="shadow", lift=0.0010):
        bvh = BVHTree.FromPolygons(self.v, self.f)
        new = []
        for pts, w in lines:
            pts = [Vector((p[0], 0, p[1])) for p in pts]
            for sg in (-1, 1):
                v, n = [], len(pts)
                for i, p in enumerate(pts):
                    t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
                    s = Vector((-t.z, 0, t.x))
                    ww = w if 0 < i < n - 1 else w * 0.12
                    for q in (p - s * ww / 2, p + s * ww / 2):
                        hit = bvh.ray_cast(Vector((q.x, sg * 1.0, q.z)), Vector((0, -sg, 0)))[0]
                        v.append(Vector((q.x, (hit.y if hit is not None else 0.0) + sg * lift, q.z)))
                new.append((v, [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(n - 1)], sg))
        for v, f, sg in new:
            self.add(v, f, mat, ref=lambda c_, s_=sg: c_ - Vector((0, s_, 0)))

    def build(self, name):
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in self.v]
        names = [n for n in COLOURS if n in self.m]
        for f, mt in zip(self.f, self.m):
            try:
                bf = bm.faces.new([vs[i] for i in f])
            except ValueError:
                continue
            bf.material_index = names.index(mt)
            bf.smooth = True
        own = {tuple(round(x * 5000) for x in self.v[i]): n for i, n in self.n.items()}
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me); bm.free()
        for n in names:
            me.materials.append(MATS[n])
        # one normal per place and material, weighted to the big planes, so a chamfered plane shades flat
        acc, key = {}, lambda vi, mi: (tuple(round(x * 5000) for x in me.vertices[vi].co), mi)
        for p in me.polygons:
            for vi in p.vertices:
                k = key(vi, p.material_index)
                acc[k] = acc.get(k, Vector()) + p.normal * p.area ** 1.5
        nor = [None] * len(me.loops)
        for p in me.polygons:
            for li in p.loop_indices:
                k = key(me.loops[li].vertex_index, p.material_index)
                n = own.get(k[0]) or acc[k]
                nor[li] = n.normalized() if n.length > 1e-12 else p.normal.copy()
        me.normals_split_custom_set(nor)
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def mir(pts):
    """The right half of an outline, bottom to top, mirrored."""
    return pts + [(-x, z) for x, z in reversed(pts) if abs(x) > 1e-6]


def even(z0, z1, w0, w1, t0, t1, n, e0=0.010, e1=0.010):
    """A plain straight blade: n stations, half widths w0 to w1, bevels e0 to e1."""
    out = []
    for k in range(n):
        u = k / (n - 1)
        w, e = w0 + (w1 - w0) * u, e0 + (e1 - e0) * u
        out.append((z0 + (z1 - z0) * u, -w, w, e, e, 0, 0, t0 + (t1 - t0) * u))
    return out


# =============================================================== longsword: hand-and-a-half, about 1.15 m
def longsword(t):
    m = Mesh()
    if t == 1:    # worn iron: straight, a bite out of the edge, a bar for a guard
        m.grip(-0.105, 0.085, 0.017, "cloth_bone", "shadow", 6)
        m.lathe([(-0.150, 0.016), (-0.140, 0.026), (-0.118, 0.026), (-0.110, 0.016)], "steel_dark", seg=6)
        m.plate([(-0.115, 0.095), (0.115, 0.095), (0.115, 0.125), (-0.115, 0.125)], 0.017, "steel_dark")
        s = even(0.115, 0.80, 0.027, 0.024, 0.010, 0.008, 5)
        s[2] = s[2][:4] + (-0.004, 0, 0.012, s[2][7])           # the bite
        m.blade(s, (0.0, 0.930), bevel="steel")
        m.ink([([(-0.016, 0.30), (-0.004, 0.335), (0.010, 0.350)], 0.006), ([(0.004, 0.62), (0.016, 0.66), (0.020, 0.70)], 0.005),
               ([(-0.018, 0.70), (-0.008, 0.725), (0.0, 0.730)], 0.005)])
    elif t == 2:  # fitted: flared guard, tapered blade, a fuller
        m.grip(-0.105, 0.085, 0.017, "leather", "shadow", 7)
        m.lathe([(-0.165, 0.012), (-0.150, 0.030), (-0.130, 0.030), (-0.112, 0.016)], "steel", seg=8)
        m.plate(mir([(0.0, 0.088), (0.060, 0.094), (0.135, 0.082), (0.150, 0.108), (0.135, 0.136), (0.060, 0.122), (0.0, 0.132)]),
                0.018, "steel")
        m.blade(even(0.120, 0.83, 0.034, 0.023, 0.012, 0.009, 6), (0.0, 0.985), bevel="steel",
                channel=dict(z0=0.11, z1=0.70, w=0.009, depth=0.006, mat="steel_dark"))
        m.ink([([(-0.11, 0.108), (-0.07, 0.109), (-0.03, 0.110)], 0.005), ([(0.03, 0.110), (0.07, 0.109), (0.11, 0.108)], 0.005)])
    elif t == 3:  # a ricasso with two lugs, the guard's arms curve up round it, edge lit
        m.grip(-0.115, 0.085, 0.018, "leather", "cloth_bone", 7)
        m.plate(mir([(0.0, -0.185), (0.030, -0.155), (0.018, -0.118), (0.0, -0.112)]), 0.016, "steel")
        m.plate(mir([(0.0, 0.084), (0.050, 0.084), (0.115, 0.104), (0.165, 0.160), (0.172, 0.225), (0.142, 0.180), (0.095, 0.146),
                     (0.040, 0.134), (0.0, 0.142)]), 0.019, "steel_dark")
        s = [(0.125, -0.022, 0.022, 0.004, 0.004, 0, 0, 0.013), (0.225, -0.022, 0.022, 0.004, 0.004, 0, 0, 0.013),
             (0.235, -0.034, 0.034, 0.048, 0.048, 0.055, 0.055, 0.013), (0.300, -0.034, 0.034, 0.012, 0.012, 0, 0, 0.012),
             (0.52, -0.030, 0.030, 0.013, 0.013, 0, 0, 0.011), (0.72, -0.033, 0.033, 0.013, 0.013, 0, 0, 0.010),
             (0.86, -0.026, 0.026, 0.013, 0.013, 0, 0, 0.009)]
        m.blade(s, (0.0, 1.050), bevel="edge", channel=dict(z0=0.225, z1=0.72, w=0.009, depth=0.006, mat="steel_dark"))
        m.ink([([(-0.020, 0.170), (0.0, 0.180), (0.020, 0.170)], 0.006),
               ([(-0.150, 0.190), (-0.110, 0.140), (-0.045, 0.112)], 0.007), ([(0.045, 0.112), (0.110, 0.140), (0.150, 0.190)], 0.007)])
    elif t == 4:  # ornate: winged guard with an ember stone, waisted leaf blade, the inlay channel
        m.grip(-0.120, 0.085, 0.018, "leather", "steel", 6)
        m.plate(mir([(0.0, -0.215), (0.022, -0.180), (0.046, -0.160), (0.022, -0.140), (0.016, -0.118), (0.0, -0.114)]), 0.018, "steel")
        m.plate(mir([(0.0, -0.178), (0.012, -0.160), (0.0, -0.142)]), 0.0215, "ember", ch=0.003)
        m.plate(mir([(0.0, 0.066), (0.045, 0.084), (0.130, 0.066), (0.225, 0.110), (0.290, 0.215), (0.196, 0.150), (0.196, 0.232),
                     (0.104, 0.146), (0.0, 0.165)]), 0.020, "steel")
        m.plate(mir([(0.0, 0.082), (0.022, 0.115), (0.0, 0.150)]), 0.026, "ember", ch=0.005)
        s = [(0.150, -0.036, 0.036, 0.012, 0.012, 0, 0, 0.014), (0.25, -0.028, 0.028, 0.012, 0.012, 0, 0, 0.013),
             (0.42, -0.030, 0.030, 0.014, 0.014, 0, 0, 0.012), (0.66, -0.044, 0.044, 0.016, 0.016, 0, 0, 0.011),
             (0.80, -0.042, 0.042, 0.016, 0.016, 0, 0, 0.010), (0.93, -0.024, 0.024, 0.015, 0.015, 0, 0, 0.009)]
        m.blade(s, (0.0, 1.120), bevel="edge", channel=dict(z0=0.14, z1=0.84, w=0.014, depth=0.004, mat="ember"))
        m.ink([([(-0.190, 0.118), (-0.120, 0.108), (-0.040, 0.112)], 0.007), ([(0.040, 0.112), (0.120, 0.108), (0.190, 0.118)], 0.007),
               ([(-0.040, 0.60), (-0.030, 0.70), (-0.032, 0.80)], 0.005), ([(0.040, 0.60), (0.030, 0.70), (0.032, 0.80)], 0.005)])
    else:         # legendary: a broken crown of a blade, flames torn up its cutting side, one great horn for a guard
        m.grip(-0.125, 0.085, 0.019, "leather", "ember", 6)
        m.plate([(0.0, -0.120), (0.030, -0.140), (0.052, -0.185), (0.040, -0.245), (0.026, -0.195), (0.0, -0.170), (-0.026, -0.180),
                 (-0.034, -0.145)], 0.018, "steel_dark")
        m.plate([(-0.030, 0.070), (0.060, 0.076), (0.150, 0.055), (0.250, 0.085), (0.300, 0.200), (0.232, 0.150), (0.170, 0.142),
                 (0.130, 0.215), (0.085, 0.150), (-0.045, 0.165), (-0.100, 0.145), (-0.185, 0.030), (-0.095, 0.085)], 0.021, "steel_dark")
        m.plate([(-0.030, 0.112), (0.005, 0.085), (0.044, 0.112), (0.005, 0.150)], 0.028, "ember", ch=0.005)
        s = [(0.145, -0.040, 0.044, 0.012, 0.012, 0, 0, 0.015), (0.24, -0.036, 0.042, 0.012, 0.016, 0, 0, 0.015),
             (0.31, -0.038, 0.048, 0.014, 0.076, 0, 0.085, 0.014), (0.42, -0.044, 0.044, 0.014, 0.016, 0, 0, 0.014),
             (0.50, -0.048, 0.050, 0.015, 0.084, 0, 0.095, 0.013), (0.62, -0.054, 0.046, 0.015, 0.016, 0, 0, 0.013),
             (0.71, -0.058, 0.050, 0.058, 0.078, 0.085, 0.100, 0.012), (0.83, -0.050, 0.044, 0.015, 0.015, 0, 0, 0.012),
             (0.95, -0.036, 0.040, 0.015, 0.016, 0, 0, 0.010), (1.02, -0.018, 0.040, 0.014, 0.016, -0.02, 0.0, 0.009)]
        m.blade(s, (0.052, 1.235), ridge=0.46, bevel="edge", channel=dict(z0=0.14, z1=1.0, w=0.016, depth=0.004, mat="ember"))
        m.ink([([(0.030, 0.30), (0.060, 0.340), (0.094, 0.385)], 0.008), ([(0.030, 0.49), (0.066, 0.535), (0.100, 0.580)], 0.008),
               ([(0.030, 0.70), (0.066, 0.750), (0.100, 0.795)], 0.008), ([(-0.030, 0.70), (-0.070, 0.745), (-0.100, 0.780)], 0.008),
               ([(0.070, 0.108), (0.170, 0.098), (0.262, 0.135)], 0.008), ([(-0.055, 0.120), (-0.100, 0.108), (-0.150, 0.065)], 0.007)])
    return m


# =============================================================== twin: short single-edged blades, 0.55 to 0.9 m
def twin(t):
    m = Mesh()
    if t == 1:    # a plain worn knife
        m.grip(-0.060, 0.050, 0.016, "cloth_bone", "shadow", 4)
        m.lathe([(-0.092, 0.015), (-0.084, 0.022), (-0.070, 0.022), (-0.064, 0.015)], "steel_dark", seg=6)
        m.plate([(-0.048, 0.058), (0.048, 0.058), (0.048, 0.080), (-0.048, 0.080)], 0.015, "steel_dark")
        s = [(0.072, -0.022, 0.022, 0.003, 0.010, 0, 0, 0.009), (0.20, -0.022, 0.024, 0.003, 0.010, 0, 0, 0.009),
             (0.34, -0.022, 0.022, 0.003, 0.010, 0, 0, 0.008)]
        m.blade(s, (-0.016, 0.465), ridge=0.35, bevel="steel")
        m.ink([([(-0.006, 0.20), (0.008, 0.222), (0.018, 0.228)], 0.005), ([(-0.014, 0.31), (-0.004, 0.330), (0.006, 0.334)], 0.005)])
    elif t == 2:  # fitted: a tanto point, a round guard, a fuller along the spine
        m.grip(-0.065, 0.050, 0.016, "leather", "shadow", 5)
        m.lathe([(-0.102, 0.012), (-0.090, 0.024), (-0.076, 0.024), (-0.068, 0.015)], "steel", seg=8)
        m.lathe([(0.056, 0.030), (0.062, 0.056), (0.074, 0.056), (0.080, 0.030)], "steel", seg=8, sy=0.62)
        s = [(0.076, -0.024, 0.026, 0.003, 0.011, 0, 0, 0.010), (0.21, -0.025, 0.027, 0.003, 0.011, 0, 0, 0.010),
             (0.33, -0.025, 0.028, 0.003, 0.011, 0, 0, 0.009), (0.415, -0.025, 0.028, 0.003, 0.011, 0, 0, 0.009)]
        m.blade(s, (-0.024, 0.525), ridge=0.34, bevel="steel", channel=dict(z0=0.07, z1=0.36, w=0.007, depth=0.005, mat="steel_dark"))
        m.ink([([(-0.022, 0.424), (0.004, 0.418), (0.034, 0.408)], 0.006)])
    elif t == 3:  # a hooked fang: curved blade, a notch behind the point, a claw of a guard
        m.grip(-0.070, 0.050, 0.017, "leather", "cloth_bone", 5)
        m.plate(mir([(0.0, -0.118), (0.026, -0.098), (0.016, -0.074), (0.0, -0.070)]), 0.015, "steel")
        m.plate([(-0.040, 0.052), (0.045, 0.052), (0.090, 0.066), (0.118, 0.140), (0.072, 0.100), (0.030, 0.094), (-0.034, 0.094),
                 (-0.072, 0.062), (-0.092, 0.010)], 0.017, "steel_dark")
        s = [(0.086, -0.022, 0.024, 0.004, 0.012, 0, 0, 0.011), (0.19, -0.030, 0.020, 0.004, 0.014, 0, 0, 0.011),
             (0.30, -0.028, 0.028, 0.004, 0.015, 0, 0, 0.010), (0.365, -0.022, 0.036, 0.050, 0.016, 0.052, 0, 0.010),
             (0.44, -0.002, 0.046, 0.004, 0.016, 0, 0, 0.009)]
        m.blade(s, (0.082, 0.595), ridge=0.36, bevel="edge", channel=dict(z0=0.08, z1=0.32, w=0.007, depth=0.005, mat="steel_dark"))
        m.ink([([(-0.060, 0.400), (-0.030, 0.372), (0.004, 0.350)], 0.007), ([(0.095, 0.112), (0.066, 0.082), (0.020, 0.072)], 0.006)])
    elif t == 4:  # swept, belly-heavy, ember down the spine, a winged half guard
        m.grip(-0.072, 0.050, 0.017, "leather", "steel", 5)
        m.plate(mir([(0.0, -0.142), (0.018, -0.120), (0.036, -0.104), (0.016, -0.086), (0.0, -0.072)]), 0.016, "steel")
        m.plate(mir([(0.0, -0.118), (0.010, -0.104), (0.0, -0.090)]), 0.0195, "ember", ch=0.003)
        m.plate([(-0.040, 0.048), (0.050, 0.048), (0.120, 0.062), (0.158, 0.128), (0.112, 0.108), (0.104, 0.160), (0.060, 0.106),
                 (-0.036, 0.104), (-0.086, 0.086), (-0.112, 0.018), (-0.070, 0.050)], 0.018, "steel")
        m.plate([(-0.020, 0.076), (0.002, 0.056), (0.024, 0.076), (0.002, 0.098)], 0.0235, "ember", ch=0.004)
        s = [(0.098, -0.026, 0.026, 0.004, 0.013, 0, 0, 0.012), (0.20, -0.034, 0.020, 0.004, 0.014, 0, 0, 0.012),
             (0.32, -0.030, 0.036, 0.004, 0.017, 0, 0, 0.011), (0.43, -0.018, 0.060, 0.004, 0.019, 0, 0, 0.010),
             (0.52, 0.006, 0.066, 0.034, 0.019, 0.040, 0, 0.010), (0.59, 0.034, 0.072, 0.004, 0.018, 0, 0, 0.009)]
        m.blade(s, (0.112, 0.715), ridge=0.36, bevel="edge", channel=dict(z0=0.09, z1=0.56, w=0.011, depth=0.004, mat="ember"))
        m.ink([([(0.020, 0.30), (0.040, 0.40), (0.052, 0.49)], 0.006), ([(0.140, 0.104), (0.098, 0.078), (0.044, 0.074)], 0.006),
               ([(-0.034, 0.076), (-0.070, 0.066), (-0.096, 0.038)], 0.006)])
    else:         # legendary: a burning fang, split in two prongs, flames off its back, a knuckle horn
        m.grip(-0.075, 0.050, 0.018, "leather", "ember", 5)
        m.plate([(0.0, -0.076), (0.024, -0.090), (0.040, -0.130), (0.026, -0.180), (0.014, -0.138), (-0.010, -0.124), (-0.026, -0.098)],
                0.016, "steel_dark")
        m.plate([(-0.040, 0.046), (0.050, 0.044), (0.120, 0.010), (0.160, -0.070), (0.172, 0.040), (0.130, 0.108), (0.100, 0.176),
                 (0.056, 0.110), (-0.040, 0.112), (-0.092, 0.108), (-0.150, 0.170), (-0.128, 0.076)], 0.019, "steel_dark")
        m.plate([(-0.022, 0.078), (0.004, 0.056), (0.030, 0.078), (0.004, 0.102)], 0.0255, "ember", ch=0.004)
        s = [(0.102, -0.030, 0.030, 0.006, 0.014, 0, 0, 0.013), (0.19, -0.036, 0.026, 0.010, 0.015, 0, 0, 0.013),
             (0.25, -0.034, 0.034, 0.066, 0.016, 0.070, 0, 0.012), (0.34, -0.026, 0.046, 0.010, 0.018, 0, 0, 0.012),
             (0.41, -0.016, 0.060, 0.072, 0.019, 0.080, 0, 0.011), (0.50, 0.004, 0.072, 0.010, 0.020, 0, 0, 0.011),
             (0.57, 0.026, 0.078, 0.066, 0.052, 0.090, 0.055, 0.010), (0.65, 0.052, 0.088, 0.010, 0.014, 0, 0, 0.009)]
        m.blade(s, (0.124, 0.830), ridge=0.40, bevel="edge", channel=dict(z0=0.10, z1=0.62, w=0.013, depth=0.004, mat="ember"))
        m.ink([([(-0.080, 0.300), (-0.046, 0.268), (-0.016, 0.240)], 0.007), ([(-0.066, 0.465), (-0.030, 0.430), (0.004, 0.400)], 0.007),
               ([(0.156, -0.02), (0.136, 0.050), (0.060, 0.078)], 0.007), ([(-0.136, 0.134), (-0.100, 0.092), (-0.040, 0.078)], 0.006)])
    return m


# =============================================================== greatsword: 1.6 to 2.2 m, broad
def greatsword(t):
    m = Mesh()
    G0, G1 = -0.200, 0.130

    def wide(st, k):  # broad slabs: what sets them apart from a long longsword
        return [(z, cl * k, cr * k, ol * (1 + (k - 1) * 0.6), or_ * (1 + (k - 1) * 0.6), dl, dr, t_) for z, cl, cr, ol, or_, dl, dr, t_ in st]
    if t == 1:    # a slab of worn iron
        m.grip(G0, G1, 0.021, "cloth_bone", "shadow", 9)
        m.lathe([(-0.262, 0.020), (-0.250, 0.036), (-0.220, 0.036), (-0.208, 0.020)], "steel_dark", seg=6)
        m.plate([(-0.150, 0.140), (0.150, 0.140), (0.150, 0.180), (-0.150, 0.180)], 0.024, "steel_dark")
        s = even(0.170, 1.19, 0.052, 0.050, 0.015, 0.012, 5, 0.016, 0.016)
        s[3] = s[3][:3] + (-0.012, 0.016, -0.02, 0, s[3][7])
        m.blade(wide(s, 1.45), (0.026, 1.335), bevel="steel")
        m.ink([([(-0.036, 0.42), (-0.012, 0.470), (0.016, 0.485)], 0.010), ([(0.010, 0.98), (0.032, 1.030), (0.040, 1.080)], 0.009),
               ([(-0.034, 0.66), (-0.020, 0.700), (0.0, 0.712)], 0.008)])
    elif t == 2:  # fitted: a broad fuller, flared guard, a proper point
        m.grip(G0, G1, 0.021, "leather", "shadow", 10)
        m.lathe([(-0.282, 0.014), (-0.262, 0.040), (-0.232, 0.040), (-0.206, 0.020)], "steel", seg=8)
        m.plate(mir([(0.0, 0.132), (0.090, 0.140), (0.185, 0.118), (0.208, 0.158), (0.185, 0.204), (0.090, 0.182), (0.0, 0.196)]),
                0.026, "steel")
        m.blade(wide(even(0.180, 1.20, 0.064, 0.050, 0.018, 0.013, 6, 0.017, 0.017), 1.5), (0.0, 1.430), bevel="steel",
                channel=dict(z0=0.17, z1=0.98, w=0.028, depth=0.009, mat="steel_dark"))
        m.ink([([(-0.16, 0.158), (-0.10, 0.160), (-0.04, 0.162)], 0.008), ([(0.04, 0.162), (0.10, 0.160), (0.16, 0.158)], 0.008)])
    elif t == 3:  # ricasso with parrying hooks, the blade widens to a chopping head with one deep notch
        m.grip(G0, G1, 0.022, "leather", "cloth_bone", 10)
        m.plate(mir([(0.0, -0.300), (0.042, -0.255), (0.024, -0.210), (0.0, -0.202)]), 0.021, "steel")
        m.plate(mir([(0.0, 0.126), (0.070, 0.126), (0.170, 0.150), (0.236, 0.232), (0.244, 0.320), (0.200, 0.256), (0.130, 0.206),
                     (0.055, 0.192), (0.0, 0.200)]), 0.027, "steel_dark")
        s = [(0.180, -0.038, 0.038, 0.006, 0.006, 0, 0, 0.019), (0.340, -0.038, 0.038, 0.006, 0.006, 0, 0, 0.019),
             (0.355, -0.056, 0.056, 0.076, 0.076, 0.085, 0.085, 0.019), (0.460, -0.056, 0.056, 0.018, 0.018, 0, 0, 0.018),
             (0.78, -0.058, 0.060, 0.019, 0.019, 0, 0, 0.016), (0.98, -0.062, 0.070, 0.019, 0.020, 0, 0, 0.015),
             (1.05, -0.030, 0.074, 0.010, 0.020, 0, 0, 0.015), (1.11, -0.062, 0.076, 0.030, 0.020, 0.05, 0, 0.014),
             (1.25, -0.056, 0.070, 0.019, 0.020, 0, 0, 0.013)]
        s = wide(s[:2], 1.15) + wide(s[2:], 1.5)
        m.blade(s, (0.096, 1.520), ridge=0.47, bevel="edge", channel=dict(z0=0.33, z1=0.99, w=0.022, depth=0.008, mat="steel_dark"))
        m.ink([([(-0.036, 0.265), (0.0, 0.280), (0.036, 0.265)], 0.009), ([(-0.210, 0.270), (-0.150, 0.198), (-0.060, 0.160)], 0.010),
               ([(0.060, 0.160), (0.150, 0.198), (0.210, 0.270)], 0.010), ([(0.020, 1.10), (0.040, 1.20), (0.044, 1.30)], 0.008)])
    elif t == 4:  # a cathedral door of a sword: crowned guard, wide ember channel, a shouldered point
        m.grip(G0, G1, 0.022, "leather", "steel", 9)
        m.plate(mir([(0.0, -0.345), (0.030, -0.300), (0.066, -0.272), (0.030, -0.242), (0.022, -0.210), (0.0, -0.204)]), 0.024, "steel")
        m.plate(mir([(0.0, -0.300), (0.018, -0.272), (0.0, -0.244)]), 0.029, "ember", ch=0.004)
        m.plate(mir([(0.0, 0.106), (0.066, 0.126), (0.160, 0.104), (0.272, 0.140), (0.326, 0.240), (0.252, 0.206), (0.244, 0.284),
                     (0.176, 0.216), (0.146, 0.300), (0.086, 0.222), (0.0, 0.240)]), 0.029, "steel")
        m.plate(mir([(0.0, 0.122), (0.034, 0.172), (0.0, 0.224)]), 0.037, "ember", ch=0.006)
        s = [(0.220, -0.062, 0.062, 0.018, 0.018, 0, 0, 0.021), (0.40, -0.052, 0.052, 0.018, 0.018, 0, 0, 0.020),
             (0.62, -0.056, 0.056, 0.020, 0.020, 0, 0, 0.018), (0.98, -0.078, 0.078, 0.024, 0.024, 0, 0, 0.016),
             (1.18, -0.082, 0.082, 0.056, 0.056, 0.065, 0.065, 0.015), (1.30, -0.058, 0.058, 0.022, 0.022, 0, 0, 0.014)]
        m.blade(wide(s, 1.4), (0.0, 1.640), bevel="edge", channel=dict(z0=0.21, z1=1.25, w=0.036, depth=0.005, mat="ember"))
        m.ink([([(-0.270, 0.178), (-0.170, 0.158), (-0.060, 0.164)], 0.010), ([(0.060, 0.164), (0.170, 0.158), (0.270, 0.178)], 0.010),
               ([(-0.072, 0.90), (-0.056, 1.02), (-0.060, 1.16)], 0.009), ([(0.072, 0.90), (0.056, 1.02), (0.060, 1.16)], 0.009)])
    else:         # legendary: a broken slab of a colossus's sword, burning through the break
        m.grip(G0, G1, 0.024, "leather", "ember", 9)
        m.plate([(0.0, -0.206), (0.044, -0.232), (0.078, -0.300), (0.060, -0.390), (0.036, -0.310), (0.0, -0.278), (-0.040, -0.292),
                 (-0.052, -0.240)], 0.025, "steel_dark")
        m.plate([(-0.050, 0.104), (0.090, 0.112), (0.210, 0.078), (0.350, 0.120), (0.430, 0.300), (0.330, 0.222), (0.250, 0.212),
                 (0.196, 0.330), (0.124, 0.226), (-0.070, 0.244), (-0.150, 0.216), (-0.290, 0.030), (-0.140, 0.122)], 0.031, "steel_dark")
        m.plate([(-0.044, 0.170), (0.008, 0.126), (0.066, 0.170), (0.008, 0.228)], 0.041, "ember", ch=0.007)
        # one cutting side (+x), a spine with three burning vents, the head snapped off on the slant to a jagged horn
        s = [(0.215, -0.070, 0.100, 0.014, 0.026, 0, 0, 0.024), (0.33, -0.070, 0.100, 0.014, 0.028, 0, 0, 0.023),
             (0.40, -0.080, 0.130, 0.014, 0.130, 0, -0.085, 0.022), (0.56, -0.088, 0.146, 0.015, 0.034, 0, 0, 0.021),
             (0.66, -0.092, 0.152, 0.080, 0.034, 0.105, 0, 0.020), (0.80, -0.094, 0.158, 0.016, 0.036, 0, 0, 0.019),
             (0.90, -0.096, 0.164, 0.084, 0.036, 0.115, 0, 0.018), (1.06, -0.098, 0.170, 0.016, 0.038, 0, 0, 0.017),
             (1.16, -0.098, 0.176, 0.090, 0.038, 0.130, 0, 0.016), (1.30, -0.076, 0.182, 0.016, 0.038, 0, 0, 0.015),
             (1.36, 0.004, 0.184, 0.016, 0.038, 0.070, 0, 0.014), (1.40, 0.052, 0.184, 0.030, 0.038, -0.030, 0, 0.013),
             (1.50, 0.096, 0.180, 0.030, 0.036, 0.080, 0, 0.012)]
        m.blade(s, (0.214, 1.800), ridge=0.36, bevel="edge", channel=dict(z0=0.205, z1=1.37, w=0.034, depth=0.005, mat="ember"))
        m.ink([([(-0.085, 0.640), (-0.126, 0.700), (-0.156, 0.750)], 0.013), ([(-0.088, 0.885), (-0.130, 0.945), (-0.164, 1.000)], 0.013),
               ([(-0.090, 1.145), (-0.134, 1.210), (-0.170, 1.270)], 0.013), ([(0.130, 0.440), (0.180, 0.395), (0.226, 0.345)], 0.013),
               ([(0.096, 0.860), (0.130, 0.960), (0.136, 1.080)], 0.011), ([(0.150, 1.200), (0.160, 1.320), (0.150, 1.450)], 0.011),
               ([(0.100, 0.158), (0.240, 0.142), (0.370, 0.200)], 0.012), ([(-0.085, 0.180), (-0.150, 0.164), (-0.230, 0.090)], 0.011)])
    return m


rows = json.load(open(OLD)) if os.path.exists(OLD) else {}
for fam, fn in (("longsword", longsword), ("twin", twin), ("greatsword", greatsword)):
    for t in range(1, 6):
        key = f"{fam}_t{t}"
        o = fn(t).build("wpn_" + key)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        path = os.path.join(OUT, f"wpn_{key}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                                  export_animations=False, export_texcoords=False)
        z = [v.co.z for v in o.data.vertices]
        rows[key] = {"grip": [0.0, 0.0, 0.0], "axis": [0.0, 1.0, 0.0], "tip": round(max(z), 4), "butt": round(-min(z), 4)}
        print(f"[blades] {key}: {len(o.data.polygons)} tris, {os.path.getsize(path) / 1024:.0f} KB, tip {max(z):.3f} butt {-min(z):.3f},",
              sorted(m.name for m in o.data.materials), flush=True)
        bpy.data.objects.remove(o)
json.dump(rows, open(os.path.join(OUT, "weapons.json"), "w"), indent=1)
