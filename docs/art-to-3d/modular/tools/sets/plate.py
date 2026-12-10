"""Plate armour set (`plate`): a visored sallet, cuirass (breast, back, fauld) over an arming doublet, vambraces,
cuisses + poleyns + greaves, lamed sabatons and a pair of layered pauldrons. Steel with leather straps.

Built from simple procedural lofts, NOT shells of the body: each plate is a grid of rings whose cross-sections are
sampled from the body (ray casts against BODY_BVH round a bone axis / the torso's centre line), pushed out to the
armour layer (22-45 mm), smoothed, cut to a few flat facets and given a turned-out rim (a second ring). Single plates
are weighted 100% to one bone (rigid steel); the fauld lames, which span the hip joints, blend hips/spine with the
body's own weights. Exec'd inside make_modular.py's globals (see BRIEF_COMMON.md for the API).
"""
import math

import bmesh
import numpy as np
from mathutils import Vector

_new_obj, _bw = ns["new_obj"], ns["body_weights"]
_D = math.radians
_BVH = BODY_BVH


# ---------------------------------------------------------------- helpers
def _cl(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def _ray_in(c, d, far=0.6):
    """Distance from c to the outermost body surface along direction d (cast from outside, toward c)."""
    loc, _, _, dist = _BVH.ray_cast(c + d * far, -d, far)
    return (far - dist, loc) if loc is not None else (None, None)


def _ray_out(c, d, maxd=0.4):
    """Distance from c (inside the body) to the surface along d."""
    loc, _, _, dist = _BVH.ray_cast(c, d, maxd)
    return (dist, loc) if loc is not None else (None, None)


def _clear(p, c, it=8):
    """Push p out until it is at least c off the nearest body surface."""
    for _ in range(it):
        loc, nrm, _, _ = _BVH.find_nearest(p)
        if loc is None:
            break
        d = (p - loc).dot(nrm)
        if d >= c - 1e-4:
            break
        p = p + nrm * (c - d)
    return p


def _smooth2(R, it=1, k=0.5, closed=False, rows=True, cols=True):
    """Laplacian smoothing of a rows x cols array (interior only along open directions)."""
    R = np.array(R, float)
    for _ in range(it):
        S = R.copy()
        if cols:
            if closed:
                S = 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1))
            else:
                S[:, 1:-1] = 0.5 * R[:, 1:-1] + 0.25 * (R[:, :-2] + R[:, 2:])
        T = S.copy()
        if rows and len(R) > 2:
            T[1:-1] = 0.5 * S[1:-1] + 0.25 * (S[:-2] + S[2:])
        R = R + k * 2 * (T - R)
    return R


def _rim(rows, ref, w=0.007, back=0.012, at_end=True, fold=False):
    """Add a turned-out rim at the last (or first) row: a second ring out by w and back by `back` (fold=True: a
    rolled edge, two rings: over and back)."""
    rows = [list(r) for r in rows]
    if not at_end:
        rows = rows[::-1]
    e_row, p_row = rows[-1], rows[-2]
    r1, r2 = [], []
    for p, q in zip(e_row, p_row):
        e = (p - q)
        e = e.normalized() if e.length > 1e-6 else Vector((0, 0, -1))
        n = p - ref(p)
        n = (n - e * n.dot(e))
        n = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))
        r1.append(p + n * (w * 0.7) + e * 0.003)
        r2.append(p + n * w - e * back)
    rows += [r1, r2] if fold else [r2]
    return rows if at_end else rows[::-1]


def _mk(name, rows, mat, ref, closed=False, keep=None, extra=None, smooth_shade=True):
    """Mesh from a grid of rows (lists of Vector, equal length); quads between rows/columns, wrapping if closed.
    mat: name or f(r, c). extra: list of (verts, mat) n-gons / tris added as-is. Normals are turned to face away
    from ref(point)."""
    bm_ = bmesh.new()
    vs = [[bm_.verts.new(p) for p in row] for row in rows]
    nc = len(rows[0])
    for r in range(len(rows) - 1):
        for c in range(nc if closed else nc - 1):
            if keep and not keep(r, c):
                continue
            c2 = (c + 1) % nc
            f = bm_.faces.new((vs[r][c], vs[r][c2], vs[r + 1][c2], vs[r + 1][c]))
            f.material_index = MNAMES.index(mat(r, c) if callable(mat) else mat)
    for pts, m in (extra or []):
        f = bm_.faces.new([bm_.verts.new(p) if isinstance(p, Vector) else p for p in pts])
        f.material_index = MNAMES.index(m)
    bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=1e-6)
    bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if not v.link_faces], context="VERTS")
    bm_.normal_update()
    vote = 0.0
    for f in bm_.faces:
        c_ = f.calc_center_median()
        vote += f.calc_area() * (1 if f.normal.dot(c_ - ref(c_)) > 0 else -1)
    if vote < 0:
        bmesh.ops.reverse_faces(bm_, faces=bm_.faces[:])
    for f in bm_.faces:
        f.smooth = smooth_shade
    me = bpy.data.meshes.new(name)
    bm_.to_mesh(me)
    bm_.free()
    for m in MNAMES:
        me.materials.append(MAT[m])
    return _new_obj(name, me)


def _rigid(o, bone):
    o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o


def _set_w(o, wfun):
    """wfun(co) -> weight vector over GN."""
    for v in o.data.vertices:
        w = wfun(v.co.copy())
        w = np.clip(w, 0, None)
        s_ = w.sum()
        if s_ <= 0:
            continue
        w = w / s_
        for j in np.nonzero(w > 2e-3)[0]:
            o.vertex_groups[GN[j]].add([v.index], float(w[j]), "REPLACE")


def _onehot(**kw):
    w = np.zeros(len(GN))
    for k, v in kw.items():
        w[gi[k]] = v
    return w


PLATE = {}  # piece -> [object names]

# ================================================================= head: visored sallet (rigid head)
def _sallet():
    yc = 0.004
    cz = 1.70
    N = 16
    th = [2 * math.pi * k / N for k in range(N)]  # 0 = front (-y), + toward +x

    def d(t):
        return Vector((math.sin(t), -math.cos(t), 0.0))

    def zb(t):  # bottom edge: visor at the front, lower at the sides, the tail lowest behind
        a = abs(math.atan2(math.sin(t), math.cos(t)))
        f = (1 - math.cos(a)) / 2  # 0 front .. 1 back
        return 1.652 - 0.042 * f - 0.040 * f ** 3

    # the skull: an ellipsoid dome over the head's widest outline (per direction), straight below its equator
    zc, top = 1.700, 1.838
    a = []
    for t in th:
        rr = [(_ray_in(Vector((0, yc, z)), d(t), 0.4)[0] or 0.06) for z in np.arange(1.64, 1.80, 0.012)]
        a.append(max(rr) + 0.024 + 0.006 * max(0.0, math.cos(t)))
    a = _smooth2(np.array([a]), it=3, k=0.5, closed=True, rows=False)[0]
    zrows = [1.826, 1.806, 1.778, 1.742, 1.716, 1.690, None]
    rows = []
    for i, z in enumerate(zrows):
        row = []
        for j, t in enumerate(th):
            zz = z if z is not None else zb(t)
            h = _cl((zz - zc) / (top - zc), 0, 1)
            r = a[j] * math.sqrt(max(0.0, 1 - h * h))
            back = max(0.0, -math.cos(t))
            if z is None:  # the tail flares out and back over the nape
                r += 0.050 * back ** 1.5 + 0.006
            if z is not None and z < 1.72 and math.cos(t) > 0.3:  # the visor stands proud of the skull
                r += 0.004
            p = Vector((0, yc, zz)) + d(t) * r
            if z is None:
                p.y += 0.012 * back
            row.append(p)
        rows.append(row)
    # a low comb running front to back over the crown
    ref = lambda p: Vector((0, yc, min(max(p.z, 1.62), 1.76)))
    rows = [[_clear(p, 0.022) for p in row] for row in rows]
    rows = _rim(rows, ref, w=0.008, back=0.012, at_end=True)
    tip = Vector((0, yc, top + 0.010))
    fan = [((rows[0][j], rows[0][(j + 1) % N], tip), "steel") for j in range(N)]
    slit_r = 3  # the eye slit: between the 1.742 and 1.716 rows, across the front

    def keep(r, c):
        tc = (th[c] + math.pi / N)
        tc = math.atan2(math.sin(tc), math.cos(tc))
        return not (r == slit_r and abs(tc) < _D(62))

    o = _mk("plate_sallet", rows, "steel", ref, closed=True, keep=keep, extra=fan)
    _rigid(o, "head")
    # dark band behind the slit (the face is hidden under the helm)
    br = []
    for z in (1.744, 1.704):
        row = []
        for k in range(9):
            t = _D(-70 + 140 * k / 8)
            r, _ = _ray_in(Vector((0, yc, z)), d(t), 0.4)
            row.append(Vector((0, yc, z)) + d(t) * ((r or 0.06) + 0.019))
        br.append(row)
    b = _mk("plate_sallet_shadow", br, "shadow", ref)
    _rigid(b, "head")
    return [o.name, b.name]


PLATE["head_plate_sallet"] = _sallet()


# ================================================================= torso: cuirass
def _cy(z):
    f, _ = _ray_in(Vector((0, 0, z)), Vector((0, -1, 0)), 0.5)
    b, _ = _ray_in(Vector((0, 0, z)), Vector((0, 1, 0)), 0.5)
    if f is None or b is None:
        return 0.02
    return (b - f) / 2


def _tdir(t):  # 0 = front (-y), + toward +x (the figure's left)
    return Vector((math.sin(t), -math.cos(t), 0.0))


def _torso_env(z, t, xlim=0.17):
    c = Vector((0, _cy(z), z))
    r, loc = _ray_in(c, _tdir(t), 0.6)
    if r is None or abs(loc.x) > xlim:
        return None
    return r


def _plate_half(name, thetas, ztop, z0, s_rows, off, ridge=0.0, bone="chest", rim_top=True):
    """A breast/back plate: columns at angles `thetas`, each running from z0 up to ztop(theta) in s_rows steps."""
    nR, nC = len(s_rows), len(thetas)
    Z = np.array([[z0 + (ztop(t) - z0) * s for t in thetas] for s in s_rows])
    R = np.zeros((nR, nC))
    for i in range(nR):
        for j, t in enumerate(thetas):
            r = _torso_env(Z[i, j], t)
            R[i, j] = r if r is not None else (R[i - 1, j] if i else 0.12)
    # monotone-ish: a plate does not dip into the waist between ribs and pecs
    R = _smooth2(R, it=2, k=0.5)
    R = R + np.array([[off(t, Z[i, j]) for j, t in enumerate(thetas)] for i in range(nR)])
    rows = []
    for i in range(nR):
        row = []
        for j, t in enumerate(thetas):
            z = Z[i, j]
            p = Vector((0, _cy(z), z)) + _tdir(t) * R[i, j]
            if ridge and abs(math.sin(t)) < 1e-3 and math.cos(t) > 0:
                p += _tdir(t) * ridge * math.sin(math.pi * _cl((z - z0) / 0.40))
            row.append(_clear(p, 0.024))
        rows.append(row)
    ref = lambda p: Vector((0, _cy(p.z), p.z))
    rows = _rim(rows, ref, w=0.007, back=0.010, at_end=False)  # turned-out bottom edge
    if rim_top:
        rows = _rim(rows, ref, w=0.006, back=0.010, at_end=True)
    o = _mk(name, rows, "steel", ref)
    return _rigid(o, bone)


def _cuirass():
    names = []
    # --- arming doublet under the plates: fills the armholes and shoulders (the torso region is hidden)
    # only where the plates leave the body open: the armholes, the shoulder tops and a band under the gorget
    tf = [i for i in range(len(REGION)) if REGION[i] == "torso" and
          ((FC[i][2] > 1.27 and abs(FC[i][0]) > 0.112) or FC[i][2] > 1.462)]
    dbl = shell("plate_doublet", tf, 0.009, "cloth_navy", smooth=3, clear=0.006)
    decimate(dbl, 76)
    for v in dbl.data.vertices:
        v.co = _clear(v.co.copy(), 0.006)
    for p_ in dbl.data.polygons:
        p_.use_smooth = True
    # rigid to the chest like the plates over it: it keeps its shape with them (in every clip and build key), so
    # it never pushes through the breast/back/gorget; the body under it is hidden
    allv = list(range(len(dbl.data.vertices)))
    for vg in dbl.vertex_groups:
        vg.remove(allv)
    _rigid(dbl, "chest")
    names.append(dbl.name)

    z0 = 1.030
    s_rows = [0.0, 0.2, 0.42, 0.64, 0.83, 1.0]
    # breastplate: a few broad facets across the front, a keel ridge down the centre
    bth = [_D(a) for a in (-97, -70, -44, -18, 0, 18, 44, 70, 97)]

    def btop(t):
        a = abs(math.degrees(t))
        return float(np.interp(a, [0, 18, 44, 70, 97], [1.462, 1.466, 1.470, 1.395, 1.300]))

    def boff(t, z):
        return 0.031 + 0.004 * max(0.0, math.cos(t))

    names.append(_plate_half("plate_breast", bth, btop, z0, s_rows, boff, ridge=0.016).name)
    # backplate: wider than the breast at the sides so it laps over the breastplate's edges
    kth = [_D(a) for a in np.linspace(83, 277, 9)]

    def ktop(t):
        a = abs(180 - math.degrees(t) % 360)
        return float(np.interp(a, [0, 24, 48, 72, 97], [1.470, 1.468, 1.455, 1.400, 1.300]))

    def koff(t, z):
        return 0.038

    names.append(_plate_half("plate_back", kth, ktop, z0 + 0.004, s_rows, koff, rim_top=True).name)
    # --- gorget: a collar of steel over the neck base and the tops of breast and back
    N = 11
    th = [2 * math.pi * k / N for k in range(N)]
    ref = lambda p: Vector((0, _cy(min(p.z, 1.50)), p.z))
    gz = [lambda t: 1.432 + 0.068 * abs(math.sin(t)) ** 1.5, lambda t: 1.505 + 0.022 * abs(math.sin(t)),
          lambda t: 1.560]
    goff = [lambda t: 0.050 - 0.016 * abs(math.sin(t)), lambda t: 0.034, lambda t: 0.024]
    rows = []
    for zf, offf in zip(gz, goff):
        row = []
        for t in th:
            z = zf(t)
            c = Vector((0, _cy(min(z, 1.50)), z))
            off = offf(t)
            r = _torso_env(z, t, xlim=0.122) if z < 1.50 else None
            if r is None:
                r = _ray_in(c, _tdir(t), 0.6)[0] or 0.07
                r = min(r, 0.122)
            row.append(c + _tdir(t) * (r + off))
        rows.append(row)
    R = np.array([[(p - Vector((0, _cy(min(p.z, 1.50)), p.z))).length for p in row] for row in rows])
    R = _smooth2(R, it=2, k=0.5, closed=True, rows=False)
    rows = [[Vector((0, _cy(min(p.z, 1.50)), p.z)) + _tdir(t) * R[i, j] for j, (p, t) in enumerate(zip(row, th))]
            for i, row in enumerate(rows)]
    rows = [[_clear(p, 0.024) for p in row] for row in rows]
    rows = _rim(rows, ref, w=0.007, back=0.008, at_end=False)
    rows = _rim(rows, lambda p: Vector((0, 0.03, p.z)), w=0.006, back=0.008, at_end=True)
    o = _mk("plate_gorget", rows, "steel", ref, closed=True)
    names.append(_rigid(o, "chest").name)
    # --- spaulders: a plate over each shoulder top, from under the gorget's edge out to the arm; weighted like the
    #     skin under it (chest blending into the upper arm), so it rides on the sleeve's top instead of cutting it
    for s_, sg in (("l", 1), ("r", -1)):
        xs = [0.100, 0.140, 0.180, 0.218]
        ys = [-0.085, -0.025, 0.035, 0.095, 0.160]
        rows = []
        for y in ys:
            row = []
            for x in xs:
                loc, nrm, _, _ = _BVH.ray_cast(Vector((sg * x, y, 1.62)), Vector((0, 0, -1)), 0.20)
                if loc is None:  # off the front/back of the arm: drape round it
                    loc, nrm, _, _ = _BVH.find_nearest(Vector((sg * x, y, 1.47)))
                    loc = loc + nrm * 0.026 - Vector((0, 0, 0.026))
                row.append(loc + Vector((0, 0, 0.026 + 0.004 * (x > 0.15))))
            rows.append(row)
        R = np.array([[p.z for p in row] for row in rows])
        R = _smooth2(R, it=2, k=0.5)
        rows = [[_clear(Vector((p.x, p.y, R[i, j])), 0.026) for j, p in enumerate(row)] for i, row in enumerate(rows)]
        refs = lambda p, sg=sg: Vector((sg * 0.14, 0.04, 1.36))
        rows = [list(r) for r in zip(*rows)]  # columns become rows: rim the outer edge (toward the arm)
        rows = _rim(rows, refs, w=0.006, back=0.008, at_end=True)
        o = _mk(f"plate_spaulder_{s_}", rows, "steel", refs)
        _set_w(o, lambda co: _bw(co))
        names.append(o.name)
    # --- side straps across the breast/back seam
    ref_t = lambda p: Vector((0, _cy(p.z), p.z))
    for s_, sg in (("l", 1), ("r", -1)):
        for zc in (1.115, 1.235):
            rows = []
            for dz in (-0.014, 0.014):
                z = zc + dz
                row = []
                for a in (-17, -5, 5, 17):
                    t = _D(sg * (90 + a))
                    r = _torso_env(z, t) or 0.11
                    row.append(Vector((0, _cy(z), z)) + _tdir(t) * (r + 0.043))
                rows.append(row)
            o = _mk(f"plate_sidestrap_{s_}_{int(zc * 1000)}", rows, "leather", ref_t)
            names.append(_rigid(o, "chest").name)

    # --- fauld: three overlapping lames below the waist, hips/spine with the body's weights lower down
    N = 10
    th = [2 * math.pi * k / N for k in range(N)]
    ref = lambda p: Vector((0, _cy(p.z), p.z))
    for k in range(3):
        zt = 1.060 - 0.052 * k
        zb_ = zt - 0.066
        rows = []
        for z in (zt, zb_):
            row = []
            for t in th:
                r, _ = _ray_in(Vector((0, _cy(z), z)), _tdir(t), 0.6)
                row.append(r or 0.12)
            rows.append(row)
        R = np.array(rows)
        R[1] = np.maximum(R[1], R[0])
        R = _smooth2(R, it=2, k=0.5, closed=True, rows=False)
        pts = []
        for i, (z, extra) in enumerate(((zt, 0.0), (zb_, 0.010))):
            off = 0.026 + 0.006 * k + extra
            row = [_clear(Vector((0, _cy(z), z)) + _tdir(t) * (R[i, j] + off), 0.024) for j, t in enumerate(th)]
            pts.append(row)
        pts = _rim(pts, ref, w=0.006, back=0.010, at_end=True)
        o = _mk(f"plate_fauld_{k}", pts, "steel", ref, closed=True)

        def wf(co):
            a = _cl((1.07 - co.z) / 0.19)
            return (1 - a) * _onehot(spine=0.5, hips=0.5) + a * (0.45 * _onehot(hips=1.0) + 0.55 * _bw(co))

        _set_w(o, wf)
        names.append(o.name)
    return names


PLATE["torso_plate_cuirass"] = _cuirass()


# ================================================================= limbs: tubes round a bone axis
def _axis_frame(a_, b_):
    u = (b_ - a_).normalized()
    up = Vector((0, 0, 1)) if abs(u.z) < 0.9 else Vector((0, -1, 0))
    v1 = (up - u * up.dot(u)).normalized()  # "top" (for an arm) / "front" (for a leg)
    v2 = u.cross(v1).normalized()
    return u, v1, v2


def _tube(name, a_, b_, ts, angs, off, frame=None, closed=True, rim_ends=(True, True), clear=0.026,
          rmin=0.0, taper_smooth=2, mat="steel"):
    """Rings round the segment a_->b_ at fractions ts; angs in radians round the axis (0 = v1)."""
    u, v1, v2 = frame or _axis_frame(a_, b_)
    L = (b_ - a_).length
    R = np.zeros((len(ts), len(angs)))
    for i, t in enumerate(ts):
        c = a_ + u * (L * t)
        for j, g in enumerate(angs):
            d = v1 * math.cos(g) + v2 * math.sin(g)
            r, _ = _ray_out(c, d, 0.3)
            R[i, j] = max(r or 0.04, rmin)
    R = _smooth2(R, it=taper_smooth, k=0.5, closed=closed)
    rows = []
    for i, t in enumerate(ts):
        c = a_ + u * (L * t)
        row = []
        for j, g in enumerate(angs):
            d = v1 * math.cos(g) + v2 * math.sin(g)
            o_ = off(i, g) if callable(off) else off
            row.append(_clear(c + d * (R[i, j] + o_), clear))
        rows.append(row)

    def ref(p):
        tt = (p - a_).dot(u)
        return a_ + u * tt

    if rim_ends[0]:
        rows = _rim(rows, ref, w=0.006, back=0.010, at_end=False)
    if rim_ends[1]:
        rows = _rim(rows, ref, w=0.006, back=0.010, at_end=True)
    return _mk(name, rows, mat, ref, closed=closed)


def _vambraces():
    names = []
    for s_ in "lr":
        a_, b_ = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        angs = [2 * math.pi * k / 10 for k in range(10)]

        def off(i, g):  # the elbow end starts further down the forearm and flares, clear of the sleeve in a hard bend
            return 0.028 + (0.013 if i == 0 else 0.004 if i == 1 else 0.0)

        o = _tube(f"plate_vambrace_{s_}", a_, b_, [0.21, 0.35, 0.53, 0.73, 0.93], angs, off, clear=0.028,
                  taper_smooth=3)
        names.append(_rigid(o, f"lowerarm.{s_}").name)
        # a leather strap round the vambrace
        o = _tube(f"plate_vambracestrap_{s_}", a_, b_, [0.56, 0.64], angs, 0.034, clear=0.034, taper_smooth=1,
                  rim_ends=(False, False), mat="leather")
        names.append(_rigid(o, f"lowerarm.{s_}").name)
    return names


PLATE["arms_plate_vambraces"] = _vambraces()


# ================================================================= legs: cuisses, poleyns, greaves
def _legs():
    names = []
    for s_, sg in (("l", 1.0), ("r", -1.0)):
        ul, ll, ft = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        # leg frame: v1 = front (-y), v2 = outward (sg * x)
        # --- cuisse: front and outer side of the thigh, open behind
        angs_c = [_D(a) for a in np.linspace(-52, 112, 8)]
        a2 = ul + (ll - ul) * 0.15
        b2 = ul + (ll - ul) * 0.79

        def cu_off(i, g):
            return 0.034 + 0.004 * (i == 0)

        fr_c = ((ll - ul).normalized(), Vector((0, -1, 0)), Vector((sg, 0, 0)))
        o = _tube(f"plate_cuisse_{s_}", a2, b2, [0.0, 0.33, 0.67, 1.0], angs_c, cu_off, frame=fr_c,
                  closed=False, clear=0.030, taper_smooth=3)
        for v in o.data.vertices:  # keep the inner edge on its own side of the crotch
            if sg * v.co.x < 0.022:
                v.co.x = sg * 0.022
        names.append(_rigid(o, f"upperleg.{s_}").name)
        # leather strap round the back of the thigh, holding the cuisse on
        o = _tube(f"plate_cuissestrap_{s_}", ul + (ll - ul) * 0.44, ul + (ll - ul) * 0.50, [0.0, 1.0],
                  [_D(a) for a in np.linspace(100, 300, 7)], 0.026, frame=fr_c, closed=False,
                  rim_ends=(False, False), clear=0.024, taper_smooth=1, mat="leather")
        names.append(_rigid(o, f"upperleg.{s_}").name)
        # --- greave: closed tube from under the knee to the ankle, flared at the foot
        a3 = ll + (ft - ll) * 0.17
        b3 = ll + (ft - ll) * 0.93
        fr_g = ((ft - ll).normalized(), Vector((0, -1, 0)), Vector((sg, 0, 0)))
        angs_g = [2 * math.pi * k / 10 for k in range(10)]

        def gr_off(i, g):
            return 0.031 + 0.007 * max(0.0, -math.cos(g)) + (0.006 if i == 4 else 0.0)

        o = _tube(f"plate_greave_{s_}", a3, b3, [0.0, 0.24, 0.50, 0.76, 0.93], angs_g, gr_off, frame=fr_g,
                  clear=0.028, taper_smooth=2)
        names.append(_rigid(o, f"lowerleg.{s_}").name)
        # --- poleyn: a faceted dome over the knee (encloses the heir's kneecop) with a wing on the outer side
        kx, kz = ll.x, ll.z + 0.008
        near = P[(np.abs(P[:, 2] - kz) < 0.05) & (np.abs(P[:, 0] - kx) < 0.07)]
        kf = float(near[:, 1].min())
        rows = []
        for el in (0, 30, 56, 78, 96):
            row = []
            for k in range(11):
                t = _D(360) * k / 10
                rr = math.sin(_D(el))
                x = kx + sg * math.sin(t) * rr * 0.090
                z = kz + math.cos(t) * rr * (0.118 if math.cos(t) > 0 else 0.100)
                y = kf - 0.058 * math.cos(_D(el)) + 0.004
                row.append(Vector((x, y, z)))
            rows.append(row)
        ref_k = lambda p, kx=kx, kz=kz, kf=kf: Vector((kx, kf + 0.04, kz))
        # the upper edge stands proud of the cuisse's lower edge, so bending the knee swings it clear
        rows = [[_clear(p, 0.044 if (p.z > kz + 0.06 and i >= 3) else 0.030) for p in row] for i, row in enumerate(rows)]
        rows[0] = [rows[0][0].copy() for _ in rows[0]]
        o = _mk(f"plate_poleyn_{s_}", rows, "steel", ref_k, closed=True)
        names.append(_rigid(o, f"lowerleg.{s_}").name)
        # wing: a heart-shaped plate on the outside of the knee
        wr = []
        for yy, hz, xo in ((kf + 0.012, 0.045, 0.088), (kf + 0.042, 0.056, 0.086), (kf + 0.072, 0.022, 0.078)):
            wr.append([Vector((kx + sg * (xo - 0.006 * (1 - abs(q))), yy, kz + hz * q)) for q in (-1.0, 0.0, 1.0)])
        wr = [[_clear(p, 0.026) for p in row] for row in wr]
        o = _mk(f"plate_poleynwing_{s_}", wr, "steel", lambda p, kx=kx: Vector((kx, p.y, p.z)))
        names.append(_rigid(o, f"lowerleg.{s_}").name)
    return names


PLATE["legs_plate_greaves"] = _legs()


# ================================================================= feet: lamed sabatons
def _foot_section(y, xc, zcap, sg):
    """Half-width and top of the foot near y (body vertices of the feet region, this side)."""
    m = (np.abs(P[:, 1] - y) < 0.014) & (sg * P[:, 0] > 0.02) & (P[:, 2] < zcap)
    q = P[m]
    if len(q) < 3:
        return None
    return float(q[:, 0].min()), float(q[:, 0].max()), float(q[:, 2].max())


def _arch(y, sec, o, zcap, npt=7, sq=0.65):
    x0, x1, zt = sec
    xc, hw = (x0 + x1) / 2, (x1 - x0) / 2
    zt = min(zt, zcap)
    pts = []
    for k in range(npt):
        a = _D(-90 + 180 * k / (npt - 1))
        sa, ca = math.sin(a), math.cos(a)
        x = xc + math.copysign(abs(sa) ** sq, sa) * (hw + o)
        z = max(0.0, abs(ca) ** sq * (zt + o))
        pts.append(Vector((x, y, z)))
    return pts


def _sabatons():
    names = []
    for s_, sg in (("l", 1.0), ("r", -1.0)):
        ref = lambda p, sg=sg: Vector((sg * 0.095, p.y, 0.02))

        def ring(y, o, zcap):
            sec = _foot_section(y, 0, zcap, sg)
            out = []
            for p in _arch(y, sec, o, zcap):
                q = _clear(p, 0.020)
                q.z = max(q.z, 0.0) if p.z > 0.005 else 0.0
                out.append(q)
            return out

        # heel and ankle cup (rigid foot), closed behind with a fan
        rr = [ring(y, o, zc) for y, o, zc in ((0.090, 0.030, 0.125), (0.055, 0.028, 0.150), (0.015, 0.028, 0.150),
                                               (-0.020, 0.026, 0.135))]
        back = rr[0]
        cen = Vector((sum(p.x for p in back) / len(back), 0.122, 0.0))
        fan = [((back[k], back[k + 1], cen), "steel") for k in range(len(back) - 1)]
        rows = _rim(rr, ref, w=0.005, back=0.008, at_end=True)
        o = _mk(f"plate_sabaton_heel_{s_}", rows, "steel", ref, extra=fan)
        names.append(_rigid(o, f"foot.{s_}").name)
        # three lames over the instep, each lapping over the next one forward
        for k, (y0, y1) in enumerate(((-0.010, -0.050), (-0.042, -0.082), (-0.074, -0.114))):
            o_ = 0.034 - 0.003 * k
            rows = [ring(y0, o_ + 0.002, 0.13), ring(y1, o_, 0.13)]
            rows = _rim(rows, ref, w=0.004, back=0.006, at_end=False)
            o = _mk(f"plate_sabaton_lame{k}_{s_}", rows, "steel", ref)
            names.append(_rigid(o, f"foot.{s_}").name)
        # toe cap (rigid toes): a blunt rounded point
        tips = [(-0.106, 0.024), (-0.140, 0.024), (-0.172, 0.022), (-0.200, 0.020)]
        rows = [ring(y, o_, 0.10) for y, o_ in tips]
        last = rows[-1]
        xc = sum(p.x for p in last) / len(last)
        tip = Vector((xc, -0.236, 0.018))
        rows.append([tip.lerp(p, 0.35) for p in last])
        o = _mk(f"plate_sabaton_toe_{s_}", rows, "steel", ref)
        names.append(_rigid(o, f"toes.{s_}").name)
    return names


PLATE["feet_plate_sabatons"] = _sabatons()


# ================================================================= shoulders: layered pauldrons (rigid upperarm)
def _pauldron(s_, sg):
    J = BV[f"upperarm.{s_}"]
    X = Vector((sg, 0, 0))

    def pt(phi, psi, R, dx=0.0):
        """phi from the arm axis (+outward), psi round it (0 = up, + = front)."""
        perp = Vector((0, -math.sin(psi), math.cos(psi)))
        return J + X * (R * math.cos(phi) + dx) + perp * (R * math.sin(phi))

    names = []
    # the cap over the joint: a sphere band centred on the joint (so swinging the arm barely moves it)
    rows = []
    for phi, lim in ((118, 70), (100, 90), (80, 106)):
        rows.append([pt(_D(phi), _D(a), 0.118) for a in np.linspace(-lim, lim, 9)])
    rows = [[_clear(p, 0.030) for p in r] for r in rows]
    refJ = lambda p: J.copy()
    rows = _rim(rows, refJ, w=0.007, back=0.010, at_end=False)
    rows = _rim(rows, refJ, w=0.007, back=0.010, at_end=True)
    o = _mk(f"plate_pauldron_cap_{s_}", rows, "steel", refJ)
    names.append(_rigid(o, f"upperarm.{s_}").name)
    # three lames down the arm, each tucked under the one above
    ax = lambda p: Vector((p.x, J.y, J.z))
    for k in range(3):
        x0, x1 = 0.026 + 0.038 * k, 0.072 + 0.038 * k
        r0 = 0.106 - 0.006 * k
        rows = []
        for x, r in ((x0, r0), (x1, r0 - 0.004)):
            rows.append([J + X * x + Vector((0, -math.sin(_D(a)), math.cos(_D(a)))) * r
                         for a in np.linspace(-112, 112, 9)])
        rows = [[_clear(p, 0.028) for p in r] for r in rows]
        rows = _rim(rows, ax, w=0.006, back=0.009, at_end=True)
        o = _mk(f"plate_pauldron_lame{k}_{s_}", rows, "steel", ax)
        names.append(_rigid(o, f"upperarm.{s_}").name)
    return names


PLATE["shoulder_l_plate_pauldron"] = _pauldron("l", 1.0)
PLATE["shoulder_r_plate_pauldron"] = _pauldron("r", -1.0)

# ================================================================= register
for _o in [bpy.data.objects[n] for ns_ in PLATE.values() for n in ns_]:
    if tri_count(_o) == 0:
        log(f"plate: empty object {_o.name}")
PIECES += [
    ("head_plate_sallet", "head", "armour", PLATE["head_plate_sallet"], ["head_top", "face_upper"],
     {"hides_slots": ["hair"]}),
    ("torso_plate_cuirass", "torso", "armour", PLATE["torso_plate_cuirass"], ["torso"]),
    ("arms_plate_vambraces", "arms", "armour", PLATE["arms_plate_vambraces"], ["forearms"]),
    ("legs_plate_greaves", "legs", "armour", PLATE["legs_plate_greaves"], ["legs"]),
    ("feet_plate_sabatons", "feet", "armour", PLATE["feet_plate_sabatons"], ["feet"]),
    ("shoulder_l_plate_pauldron", "shoulder_l", "armour", PLATE["shoulder_l_plate_pauldron"], []),
    ("shoulder_r_plate_pauldron", "shoulder_r", "armour", PLATE["shoulder_r_plate_pauldron"], []),
]
OUTFITS["plate"] = {"pieces": list(PLATE) + ["arms_heir_wraps", "hands_heir_gloves", "legs_heir_trousers"],
                    "default_build": {"bulk": 0.4, "broad": 0.3}}
FITTED_EXTRA = globals().get("FITTED_EXTRA", {})
FITTED_EXTRA.update({k: list(v) for k, v in PLATE.items()})
for k, v in PLATE.items():
    log(f"plate: {k} {sum(tri_count(bpy.data.objects[n]) for n in v)} tris")
