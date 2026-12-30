# face_hair set: a bare stylised anime-cel face (slot face) and two hair pieces (slot hair), all rigid to `head`.
# Exec'd inside make_modular.py's globals (see BRIEF_COMMON.md). Every object is prefixed face_hair_.
import math as _m
import random as _rnd

import bmesh as _bm
import bpy as _bpy
from mathutils import Vector as _V
from mathutils.bvhtree import BVHTree as _BVH

_lin, _new_obj = ns["lin"], ns["new_obj"]


def _fh_mat(n, hexc):
    m = _bpy.data.materials.get(n) or _bpy.data.materials.new(n)
    m.diffuse_color = _lin(hexc)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    if b:
        b.inputs["Base Color"].default_value = _lin(hexc)
        b.inputs["Roughness"].default_value = 0.9
    return m


# MAT["skin"] is #4A3730 (the hood's shadowed nose bridge), far too dark for a bare face: a new skin_face instead
FH_MATS = {"skin_face": _fh_mat("skin_face", "#C69C7E"), "eyes": _fh_mat("eyes", "#1A1A22"),
           "hair": _fh_mat("hair", "#2A2320")}


def _fh_object(name, verts, faces, mats, mat_names, smooth=True):
    """verts: list of Vector; faces: list of vertex-index tuples; mats: material name per face. Rigid to head."""
    me = _bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    for n in mat_names:
        me.materials.append(FH_MATS[n])
    for p_, mn in zip(me.polygons, mats):
        p_.material_index = mat_names.index(mn)
        p_.use_smooth = smooth
    me.update()
    o = _new_obj(name, me)
    o.vertex_groups["head"].add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return o


def _fh_orient(vs, f, hint):
    """Reverse face f (indices into vs) unless its normal points along hint."""
    n = _V()  # Newell normal: right for concave polygons too (the brow and mouth strips)
    for k in range(len(f)):
        p, q = vs[f[k]], vs[f[(k + 1) % len(f)]]
        n += _V(((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y)))
    return f if n.dot(hint) >= 0 else tuple(reversed(f))


def _fh_clear(co, d):
    loc, nrm, _, _ = BODY_BVH.find_nearest(co)
    if loc is not None and (co - loc).dot(nrm) < d:
        return loc + nrm * d
    return co


def _fh_hit(origin, d, fallback):
    loc, nrm, _, dist = BODY_BVH.ray_cast(origin, d, 0.5)
    return (loc, nrm) if loc is not None else (origin + d * fallback, d)


# ================================================================ head_face_base
# A closed wrap round the head and neck (z 1.53 up to under the hairline); its top/back edge hides under the hair,
# its bottom edge under a collar. Rows are horizontal rings (rays out from the head's vertical axis).
_TH = [0, 7, 16, 25, 33, 46, 64, 82, 100, 125, 152, 180, -152, -125, -100, -82, -64, -46, -33, -25, -16, -7]
_ZR = [1.530, 1.552, 1.575, 1.600, 1.630, 1.660, 1.682, 1.696, 1.712, 1.726, 1.742, 1.788]
_EYE_COLS = (7, 16, 25, 33)       # |theta| of the columns bounding the eye quads
_EYE_ROWS = (7, 8, 9)             # row indices: lower lid, middle, upper lid
# the almond: narrow at the inner corner, tall in the middle, the outer corner lifted
_EYE_Z = {(7, 7): 1.703, (8, 7): 1.707, (9, 7): 1.711, (7, 16): 1.695, (9, 16): 1.727, (7, 25): 1.695,
          (9, 25): 1.729, (7, 33): 1.707, (8, 33): 1.714, (9, 33): 1.719}
_body_weights = ns["body_weights"]


def _fh_face_off(r, th):
    """Offset off the skin along the normal: 6-7 mm, plus the planes that make it read as a face."""
    a, z = abs(th), _ZR[r]
    o = 0.006 if z < 1.58 else 0.007
    if r == 10 and a <= 46:
        o += 0.006 if a >= 7 else 0.004              # brow ridge
    if r == 9 and a <= 33:
        o += 0.001                                   # upper lid line under the ridge
    if r in (7, 8, 9) and a == 0:
        o += 0.003                                   # nose bridge
    if r == 6 and a == 46:
        o += 0.004                                   # cheekbone
    if r == 5 and a == 46:
        o += 0.002
    if r == 1 and a == 0:
        o += 0.004                                   # chin point
    return o


def build_face():
    nc, nr = len(_TH), len(_ZR)
    verts, wts = [], []
    for r in range(nr):
        for th in _TH:
            t = _m.radians(th)
            z = _ZR[r]
            d = _V((_m.sin(t), -_m.cos(t), 0.0))
            loc, nrm = _fh_hit(_V((0.0, 0.0, z)), d, 0.07)
            co = _fh_clear(loc + nrm.normalized() * _fh_face_off(r, th), 0.005)
            verts.append(co)
            # the neck rings follow the body's own weights (head + chest), blending to rigid head at the jaw
            s = min(max((co.z - 1.552) / 0.048, 0.0), 1.0)
            wts.append(None if s >= 1.0 else (s, _body_weights(co)))
    faces, mats = [], []
    for r in range(nr - 1):
        for c in range(nc):
            c1 = (c + 1) % nc
            a0, a1 = abs(_TH[c]), abs(_TH[c1])
            if min(a0, a1) >= 100 and _ZR[r] >= 1.655:
                continue                             # the back of the skull: under the hair, not needed
            f = (r * nc + c, r * nc + c1, (r + 1) * nc + c1, (r + 1) * nc + c)
            cen = sum((verts[i] for i in f), _V()) / 4
            faces.append(_fh_orient(verts, f, _V((cen.x, cen.y - 0.01, 0.0))))
            mats.append("skin_face")                 # the eyes are small almonds laid on the grid (below)
    used = sorted({i for f in faces for i in f})
    remap = {o_: n_ for n_, o_ in enumerate(used)}
    face_o = _fh_object("face_hair_face", [verts[i] for i in used], [tuple(remap[i] for i in f) for f in faces],
                        mats, ["skin_face", "eyes"])
    g_head = face_o.vertex_groups["head"]
    for o_, n_ in remap.items():
        if wts[o_] is None:
            continue
        s, w = wts[o_]
        w = w / max(float(w.sum()), 1e-6)
        g_head.add([n_], s, "REPLACE")
        for j in np.nonzero(w > 1e-3)[0]:
            g = face_o.vertex_groups[GN[j]]
            prev = s if GN[j] == "head" else 0.0
            g.add([n_], prev + (1.0 - s) * float(w[j]), "REPLACE")

    # features: projected straight back onto the face grid (+y rays), a hair proud of it
    bm_ = _bm.new(); bm_.from_mesh(face_o.data)
    gbvh = _BVH.FromBMesh(bm_); bm_.free()

    def on(x, z, out=0.003):  # 3 mm: clear of the QC renderer's 2 mm two-sided slab
        loc, nrm, _, _ = gbvh.ray_cast(_V((x, -0.5, z)), _V((0, 1, 0)))
        if loc is None:
            loc, nrm = _V((x, -0.09, z)), _V((0, -1, 0))
        if nrm.y > 0:
            nrm = -nrm
        return loc + nrm * out

    fv, ff, fm = [], [], []

    def mesh(pts, polys, mat, hints=None):
        """pts shared by polys (index lists into pts): one welded little mesh, so the outline hull stays closed."""
        i0 = len(fv)
        fv.extend(pts)
        for n_, pl in enumerate(polys):
            h = hints[n_] if hints else _V((0, -1, 0))
            ff.append(_fh_orient(fv, tuple(i0 + k for k in pl), h))
            fm.append(mat)

    # eyes: small almonds laid on the face grid (about 60% of the old grid-quad eyes), inner corners well apart,
    # the outer corner a little lifted. They are joined into the face object below (town's ember eye recolours them).
    ev, ef = [], []
    eye = [(0.0190, 1.7075), (0.0260, 1.7150), (0.0370, 1.7165), (0.0440, 1.7115), (0.0370, 1.7035), (0.0260, 1.7020)]
    for sx in (1, -1):
        i0 = len(ev)
        ev.extend(on(sx * x, z) for x, z in eye)
        for k in range(1, 5):
            ef.append(_fh_orient(ev, (i0, i0 + k, i0 + k + 1), _V((0, -1, 0))))
        # brow: a clear slanted bar on the ridge, well above the eye, thicker at the inner end (two quads)
        brow = [(0.0120, 1.7310), (0.0300, 1.7345), (0.0490, 1.7335), (0.0490, 1.7375), (0.0300, 1.7405),
                (0.0120, 1.7375)]
        mesh([on(sx * x, z, 0.0035) for x, z in brow], [(0, 1, 4, 5), (1, 2, 3, 4)], "eyes")
    # mouth: a flat line, slightly down-turned at the corners
    mouth = [(-0.0145, 1.5990), (0.0, 1.6005), (0.0145, 1.5990), (0.0145, 1.6022), (0.0, 1.6040), (-0.0145, 1.6022)]
    mesh([on(x, z) for x, z in mouth], [(0, 1, 4, 5), (1, 2, 3, 4)], "eyes")
    # nose: a flat-shaded wedge (two side planes that catch the light differently + an underside), bridge to tip,
    # its base sunk into the face; low and soft, not a beak
    n0 = len(ff)
    B = on(0.0, 1.700, -0.001)
    T = on(0.0, 1.650, 0.0) + _V((0, -0.0095, 0.0))
    L, R = on(0.0125, 1.643, -0.002), on(-0.0125, 1.643, -0.002)
    Lb, Rb = on(0.0060, 1.690, -0.002), on(-0.0060, 1.690, -0.002)
    mesh([B, T, L, R, Lb, Rb], [(0, 4, 1), (4, 2, 1), (0, 1, 5), (5, 1, 3), (1, 2, 3)], "skin_face",
         [_V((1, -1, 0)), _V((1, -1, 0)), _V((-1, -1, 0)), _V((-1, -1, 0)), _V((0, 0, -1))])
    n1 = len(ff)
    feat_o = _fh_object("face_hair_features", fv, ff, fm, ["skin_face", "eyes"])
    for p_ in feat_o.data.polygons[n0:n1]:
        p_.use_smooth = False
    # the eyes go into the face object itself (rigid to head)
    nv0, np0 = len(face_o.data.vertices), len(face_o.data.polygons)
    bm_ = _bm.new(); bm_.from_mesh(face_o.data)
    bvs = [bm_.verts.new(tuple(v)) for v in ev]
    for f in ef:
        bm_.faces.new([bvs[i] for i in f])
    bm_.to_mesh(face_o.data); bm_.free()
    for p_ in face_o.data.polygons[np0:]:
        p_.material_index = 1
        p_.use_smooth = True
    face_o.data.update()
    face_o.vertex_groups["head"].add(list(range(nv0, nv0 + len(ev))), 1.0, "REPLACE")
    return face_o, feat_o


# ================================================================ hair caps
_HC = _V((0.0, 0.0, 1.66))  # a point well inside the skull: every cap vertex is a ray from here


def _fh_interp(tab, a):
    a = abs(((a + 180.0) % 360.0) - 180.0)
    for (a0, z0), (a1, z1) in zip(tab, tab[1:]):
        if a0 <= a <= a1:
            return z0 + (z1 - z0) * (a - a0) / (a1 - a0)
    return tab[-1][1]


def _fh_bdir(a, ztab):
    """Direction from _HC to the scalp at the hairline for azimuth a (deg; 0 = front, +90 = figure's left)."""
    z = _fh_interp(ztab, a)
    t = _m.radians(a)
    loc, _ = _fh_hit(_V((0.0, 0.0, z)), _V((_m.sin(t), -_m.cos(t), 0.0)), 0.08)
    return (loc - _HC).normalized()


def _fh_scalp(d, off):
    loc, _, _, dist = BODY_BVH.ray_cast(_HC, d, 0.5)
    r0 = dist if loc is not None else 0.09
    return _HC + d * (r0 + off)


def hair_cap(name, pole, ztab, ring_t, off, ncol=24, swirl=0.0, jitter=0.0, tips=None, seed=1, clear=0.010):
    """A cap of rings from `pole` (direction) out to the hairline. off(t, ridge, j, rr) -> offset off the scalp.
    Odd columns are clump ridges, even ones valleys. tips(j, rim_pt, prev_pt, rr) -> tip point or None."""
    rnd = _rnd.Random(seed)
    pole = pole.normalized()
    jit = [rnd.uniform(-jitter, jitter) for _ in range(ncol)]
    rr = [rnd.uniform(0.7, 1.45) for _ in range(ncol)]
    verts = [_fh_scalp(pole, off(0.0, False, 0, 1.0))]
    rings = []
    for t in ring_t:
        ring = []
        for j in range(ncol):
            a = j * 360.0 / ncol + jit[j] + swirl * (1.0 - t)
            d = pole.slerp(_fh_bdir(a, ztab), t).normalized()
            ridge = j % 2 == 1
            co = _fh_scalp(d, off(t, ridge, j, rr[j]))
            ring.append(len(verts))
            verts.append(_fh_clear(co, clear))
        rings.append(ring)
    faces = []
    for j in range(ncol):
        faces.append((0, rings[0][(j + 1) % ncol], rings[0][j]))
    for k in range(len(rings) - 1):
        for j in range(ncol):
            j1 = (j + 1) % ncol
            faces.append((rings[k][j], rings[k][j1], rings[k + 1][j1], rings[k + 1][j]))
    if tips:
        rim, prev = rings[-1], rings[-2]
        for j in range(1, ncol, 2):
            tp = tips(j, verts[rim[j]], verts[prev[j]], rr[j])
            if tp is None:
                continue
            verts.append(_fh_clear(tp, clear))
            ti = len(verts) - 1
            faces.append((rim[j - 1], rim[j], ti))
            faces.append((rim[j], rim[(j + 1) % ncol], ti))
    faces = [_fh_orient(verts, f, (sum((verts[i] for i in f), _V()) / len(f) - _HC)) for f in faces]
    return _fh_object(name, verts, faces, ["hair"] * len(faces), ["hair"])


# ---- short messy: chunky spiky clumps from the crown, fringe tips stopping above the brows
_MESSY_Z = [(0, 1.772), (30, 1.766), (55, 1.750), (75, 1.715), (92, 1.655), (110, 1.622), (150, 1.603), (180, 1.598)]


def _messy_off(t, ridge, j, rr):
    v = 0.012 + 0.012 * (1.0 - t) ** 1.5
    if ridge:
        v += (0.030 * (1.0 - 0.3 * t ** 2) + 0.010 * (1.0 - t)) * rr
    return v


def _messy_tip(j, rim, prev, rr):
    a = abs(((j * 15.0 + 180.0) % 360.0) - 180.0)
    down = (rim - prev).normalized()
    ln = (0.024 - 0.004 * min(a, 120.0) / 120.0) * rr
    tp = rim + down * ln + (rim - _HC).normalized() * (0.016 + 0.014 * max(0.0, (a - 110.0) / 70.0))  # nape flicks out off the neck
    if a < 62:
        tp.z = max(tp.z, 1.754)      # the fringe never reaches the eyes or the brows
    return tp


# ---- topknot: hair combed flat back to a bun high on the back of the head
_KNOT_Z = [(0, 1.775), (40, 1.766), (70, 1.722), (92, 1.655), (110, 1.612), (150, 1.596), (180, 1.592)]
_KNOT_POLE = _V((0.0, 0.62, 0.78)).normalized()


def _knot_off(t, ridge, j, rr):
    return 0.010 + 0.004 * (1.0 - t) + (0.004 if ridge else 0.0)  # flat, with combed grooves


def build_bun(name):
    base = _fh_scalp(_KNOT_POLE, 0.008)
    ax = _KNOT_POLE
    cen = base + ax * 0.040
    rad, seg, rings_ = 0.040, 10, 6
    u = ax.cross(_V((1, 0, 0))).normalized()
    w = ax.cross(u).normalized()
    verts, faces = [cen - ax * rad, cen + ax * rad], []
    ring_ix = []
    for k in range(1, rings_):
        ph = _m.pi * k / rings_
        rr = []
        for s in range(seg):
            q = 2 * _m.pi * (s + 0.5 * (k % 2)) / seg
            r_ = rad * _m.sin(ph) * (1.0 + 0.06 * ((s + k) % 2))   # a little lumpy: gathered hair
            p = cen - ax * (rad * _m.cos(ph)) + (u * _m.cos(q) + w * _m.sin(q)) * r_
            rr.append(len(verts)); verts.append(p)
        ring_ix.append(rr)
    for s in range(seg):
        faces.append((0, ring_ix[0][(s + 1) % seg], ring_ix[0][s]))
        faces.append((1, ring_ix[-1][s], ring_ix[-1][(s + 1) % seg]))
    for k in range(len(ring_ix) - 1):
        for s in range(seg):
            a_, b_ = ring_ix[k], ring_ix[k + 1]
            faces.append((a_[s], a_[(s + 1) % seg], b_[(s + 1) % seg], b_[s]))
    # the tie: a short dark-ish band (same hair colour) where the bun meets the head
    tb = len(verts)
    for h_ in (0.004, 0.016):
        for s in range(seg):
            q = 2 * _m.pi * s / seg
            verts.append(base + ax * h_ + (u * _m.cos(q) + w * _m.sin(q)) * 0.026)
    for s in range(seg):
        faces.append((tb + s, tb + (s + 1) % seg, tb + seg + (s + 1) % seg, tb + seg + s))
    cen_all = cen
    faces = [_fh_orient(verts, f, sum((verts[i] for i in f), _V()) / len(f) - (cen_all if i_ < 2 * seg + (rings_ - 2) * seg else base + ax * 0.01))
             for i_, f in enumerate(faces)]
    return _fh_object(name, verts, faces, ["hair"] * len(faces), ["hair"])


_face_o, _feat_o = build_face()
_messy = hair_cap("face_hair_messy", _V((0.0, 0.15, 1.0)), _MESSY_Z, [0.16, 0.33, 0.50, 0.66, 0.80, 0.91, 1.0],
                  _messy_off, swirl=14.0, jitter=4.0, tips=_messy_tip, seed=7)
_knot = hair_cap("face_hair_knot_cap", _KNOT_POLE, _KNOT_Z, [0.14, 0.30, 0.47, 0.63, 0.78, 0.90, 1.0],
                 _knot_off, seed=3, clear=0.012)
_bun = build_bun("face_hair_knot_bun")
for _o in (_face_o, _feat_o, _messy, _knot, _bun):
    log(f"face_hair {_o.name}: {tri_count(_o)} tris")

PIECES.append(("head_face_base", "face", "underclothes", ["face_hair_face", "face_hair_features"],
               ["face_upper", "face_lower"], {}))
PIECES.append(("hair_short_messy", "hair", "cloak", ["face_hair_messy"], ["head_top"], {}))
PIECES.append(("hair_topknot", "hair", "cloak", ["face_hair_knot_cap", "face_hair_knot_bun"], ["head_top"], {}))
OUTFITS["face_demo"] = {"pieces": ["head_face_base", "hair_short_messy"], "default_build": {}}
OUTFITS["face_demo2"] = {"pieces": ["head_face_base", "hair_topknot"], "default_build": {}}
FITTED_EXTRA = globals().get("FITTED_EXTRA", {})
FITTED_EXTRA.update({"head_face_base": ["face_hair_face"], "hair_short_messy": ["face_hair_messy"],
                     "hair_topknot": ["face_hair_knot_cap"]})
