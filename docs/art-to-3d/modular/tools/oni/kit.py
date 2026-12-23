"""SENGOKU KIT (`sg_`): smooth armour and mask parts for the Medieval Ninja Magic look (batch 12). Exec'd inside
make_modular.py's globals after civ.py (MOD_SETS=civ,... MOD_EXTRA=oni/kit.py,oni/<who>.py; see oni/build.sh). It only
defines functions; the <who>.py files build with them. The parts handed over are PLAIN meshes in the T-pose
(modular/oni/*.glb, written by sg_plain); the weights made here only pose the pictures.

What the look asks for, and how the kit gives it:
  no boxes            every part is a loft or a sweep with rounded sections, shaded smooth
  no floating line    parts are whole sheets with a turned-in rim, or closed; nothing thin hangs loose
  no diamonds         studs, bells and gems are round
  lines inside        the game's ink runs round the outline only, so each plate carries its own dark return (`shadow`)
                      under a narrow trim edge: `plates()` makes a whole stack as ONE continuous sheet
  smooth movement     cloth and belts take the body's own weights; loose plates hang on cloth chains and ride the thighs;
                      only helmets, masks, shoulder guards and shin guards are rigid to one bone

Units: metres, Z up, the figure faces -Y, its left is +X, arms along X. Angles run from straight ahead to its left.
"""
import math as _sm

import bmesh as _sbm

_sV, _sR = Vector, _sm.radians
CIV_HEX.update({"iron_grey": "#8A8F98", "verdigris": "#5E8C7A"})
SG_YC = float(BV["spine"].y)
SG_HC = _sV((0.0, float(np.mean([FC[i][1] for i in range(nF) if REGION[i] == "head_top"])) - 0.004, 0.0))


def sg_ss(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def sg_bump(x, c, w):
    return _sm.exp(-((x - c) / w) ** 2)


def sg_curve(pts, n):
    """n + 1 points on a smooth (Catmull-Rom) curve through pts; works for vectors and numbers."""
    p = [pts[0] * 2 - pts[1], *pts, pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(n + 1):
        u = (len(pts) - 1) * i / n
        k = min(int(u), len(pts) - 2)
        t = u - k
        a, b, c, d = p[k:k + 4]
        out.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) * 0.5)
    return out


def sg_mesh(name, verts, faces, mats, hints):
    civ_mat("shadow")
    for m_ in set(mats):
        civ_mat(m_)
    return _civ_mk(name, verts, faces, mats, hints=hints)


def sg_grid(name, rows, mat, closed=False, hint=None):
    """A smooth sheet through rows of points; mat(r, c) names each cell (None leaves it out)."""
    nc = len(rows[0])
    v = [p for row in rows for p in row]
    f, m, h = [], [], []
    for r in range(len(rows) - 1):
        for c in range(nc if closed else nc - 1):
            mt = mat(r, c) if callable(mat) else mat
            if mt is None:
                continue
            d = (c + 1) % nc
            q = (r * nc + c, r * nc + d, (r + 1) * nc + d, (r + 1) * nc + c)
            f.append(q); m.append(mt)
            h.append(hint(sum((v[i] for i in q), _sV()) / 4) if hint else None)
    return sg_mesh(name, v, f, m, h if hint else None)


def sg_plates(name, surf, n, cols, main, trim, lift=0.010, closed=False, edge=0.16, mid=False, under="shadow",
              thick=0.009, back=True, border=False):
    """A stack of n overlapping plates as one skin. surf(s, u) -> (point, outward normal), s down the stack 0..1,
    u across 0..1. Each plate swells to `lift`, ends in a trim edge (share `edge`) and returns dark to the next.
    back: a plain inner sheet `thick` behind closes it, so it reads as a solid from any side."""
    rows, mr = [], []
    for k in range(n):
        prof = [(0.0, 0.0)] + ([(0.45, 0.75)] if mid else []) + [(1 - edge, 1.0), (1.0, 1.05)]
        for t, o in prof:
            rows.append(((k + t) / n, o * lift))
        mr += ([main] * (2 if mid else 1)) + [trim, under]
    rows.append((1.0, -thick if back else -0.2 * lift))
    front = len(rows) - 1
    if back:
        rows += [(k / n, -thick) for k in range(n - 1, -1, -1)] + [(0.0, 0.0)]
        mr += [under] * (n + 1)
    us = [c / cols for c in range(cols + (0 if closed else 1))]
    if not closed:
        w = 0.30 / cols
        us = [0.0] + ([0.0, w] + us[1:-1] + [1 - w, 1.0] if border else us) + [1.0]
    nc = len(us)
    v, hint = [], []
    for s, o in rows:
        for j, u in enumerate(us):
            p, nn = surf(s, u)
            v.append(p + nn * (-thick if not closed and j in (0, nc - 1) else o)); hint.append((p, nn))
    f, m, h = [], [], []
    for r in range(len(rows) - 1):
        inner = r >= front
        for c in range(nc if closed else nc - 1):
            d = (c + 1) % nc
            q = (r * nc + c, r * nc + d, (r + 1) * nc + d, (r + 1) * nc + c)
            rim = not closed and c in (0, nc - 2)
            if inner and rim:
                continue
            mt = mr[r]
            if rim or (border and not closed and mt == main and c in (1, nc - 3)):
                mt = trim
            f.append(q); m.append(mt)
            nn = hint[r * nc + c][1] + hint[r * nc + d][1]
            if inner:
                nn = -nn if r < len(rows) - 2 else hint[0][0] - hint[nc * 2][0]
            elif rim:
                nn = hint[r * nc + (0 if c == 0 else nc - 1)][0] - hint[r * nc + (nc - 1 if c == 0 else 0)][0]
            elif mr[r] == under:
                nn = nn * 0.2 + (hint[min(r + 1, front) * nc + c][0] - hint[max(r - 2, 0) * nc + c][0]).normalized()
            h.append(nn)
    o_ = sg_mesh(name, v, f, m, h)
    _civ_weld(o_)
    return o_


def sg_sweep(name, path, rad, mat, sides=8, flat=1.0, up=None, cap=True):
    """A tapered tube along path (points). rad: number or list; flat squashes it across `up`. mat(i, j) or a name.
    A radius of 0 at an end closes it to a point."""
    n = len(path)
    rad = rad if isinstance(rad, (list, tuple)) else [rad] * n
    up = up or _sV((0, 0, 1))
    v, rings, cen = [], [], []
    ref = None
    for i, p in enumerate(path):
        t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        a = up(p) if callable(up) else (up if ref is None else ref)
        a = a - t * a.dot(t)
        a = a.normalized() if a.length > 1e-6 else t.orthogonal().normalized()
        ref = a
        b = t.cross(a)
        if rad[i] <= 1e-6:
            rings.append([len(v)]); v.append(p.copy())
        else:
            rings.append(list(range(len(v), len(v) + sides)))
            for j in range(sides):
                an = 2 * _sm.pi * j / sides
                v.append(p + (a * _sm.cos(an) * flat + b * _sm.sin(an)) * rad[i])
        cen.append(p)
    f, m, h = [], [], []
    mm = mat if callable(mat) else (lambda i, j: mat)
    for i in range(n - 1):
        A_, B_ = rings[i], rings[i + 1]
        for j in range(sides):
            k = (j + 1) % sides
            if len(A_) == 1 and len(B_) == 1:
                continue
            q = (A_[0], B_[j], B_[k]) if len(A_) == 1 else ((A_[j], A_[k], B_[0]) if len(B_) == 1
                                                           else (A_[j], A_[k], B_[k], B_[j]))
            f.append(q); m.append(mm(i, j))
            h.append(sum((v[x] for x in q), _sV()) / len(q) - (cen[i] + cen[i + 1]) / 2)
    if cap:
        for r_, d in ((rings[0], path[0] - path[1]), (rings[-1], path[-1] - path[-2])):
            if len(r_) > 1:
                f.append(tuple(r_)); m.append(mm(0 if r_ is rings[0] else n - 2, 0)); h.append(d)
    return sg_mesh(name, v, f, m, h)


def sg_rope(name, path, r, light, dark, turns, strands=3, closed=False):
    """A thick laid rope: the strands are the mesh's own columns, so each groove is a clean dark line."""
    n = len(path) - (1 if closed else 0)
    sides = strands * 3
    v, cen = [], []
    for i in range(n):
        p = path[i]
        t = (path[(i + 1) % n] - path[(i - 1) % n]).normalized() if closed else \
            (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        a = _sV((0, 0, 1)); a = (a - t * a.dot(t)); a = a.normalized() if a.length > 1e-4 else t.orthogonal().normalized()
        b = t.cross(a)
        rr = r[i] if isinstance(r, list) else r
        for j in range(sides):
            an = 2 * _sm.pi * (j / sides + turns * i / n)
            v.append(p + (a * _sm.cos(an) + b * _sm.sin(an)) * rr * (0.80 if j % 3 == 0 else 1.06))
        cen.append(p)
    shift = round(turns * strands) * 3 if closed else 0  # where the strands meet themselves again
    f, m, h = [], [], []
    for i in range(n if closed else n - 1):
        k = (i + 1) % n
        sh = shift if closed and i == n - 1 else 0
        for j in range(sides):
            q = (i * sides + j, i * sides + (j + 1) % sides, k * sides + (j + 1 + sh) % sides, k * sides + (j + sh) % sides)
            f.append(q); m.append(dark if j % 3 == 2 else light)
            h.append(sum((v[x] for x in q), _sV()) / 4 - (cen[i] + cen[k]) / 2)
    if not closed:
        for i, s_ in ((0, -1), (n - 1, 1)):
            f.append(tuple(i * sides + j for j in range(sides))); m.append(dark)
            h.append((path[min(i + 1, n - 1)] - path[max(i - 1, 0)]) * s_)
    return sg_mesh(name, v, f, m, h)


def sg_studs(name, spec, r, h, mat, seg=6):
    """Low round bumps (cord knots, rivets): spec is [(point, outward normal)]."""
    v, f, hh = [], [], []
    for p, d in spec:
        d = d.normalized()
        a = d.orthogonal().normalized(); b = d.cross(a)
        k = len(v)
        for q, o in ((1.0, -0.3 * h), (0.72, 0.75 * h)):
            v += [p + (a * _sm.cos(2 * _sm.pi * j / seg) + b * _sm.sin(2 * _sm.pi * j / seg)) * r * q + d * o for j in range(seg)]
        v.append(p + d * h)
        for j in range(seg):
            n_ = (j + 1) % seg
            f += [(k + j, k + n_, k + seg + n_, k + seg + j), (k + seg + j, k + seg + n_, k + 2 * seg)]
            hh += [v[k + j] - p + d * 0.001, d]
    return sg_mesh(name, v, f, [mat] * len(f), hh)


def sg_ball(name, c, r, mat, seg=12, ring=7, sq=(1, 1, 1)):
    """A round stud, bell or bead. mat(theta 0..1 from the top, angle) or a name."""
    v = [c + _sV((0, 0, r * sq[2]))]
    for i in range(1, ring):
        th = _sm.pi * i / ring
        v += [c + _sV((_sm.sin(th) * _sm.sin(2 * _sm.pi * j / seg) * r * sq[0], -_sm.sin(th) * _sm.cos(2 * _sm.pi * j / seg) * r * sq[1],
                       _sm.cos(th) * r * sq[2])) for j in range(seg)]
    v.append(c - _sV((0, 0, r * sq[2])))
    f, m = [], []
    mm = mat if callable(mat) else (lambda t, a: mat)
    for j in range(seg):
        k = (j + 1) % seg
        f.append((0, 1 + j, 1 + k)); m.append(mm(0.5 / ring, 360 * (j + .5) / seg))
        for i in range(ring - 2):
            f.append((1 + i * seg + j, 1 + i * seg + k, 1 + (i + 1) * seg + k, 1 + (i + 1) * seg + j))
            m.append(mm((i + 1.5) / ring, 360 * (j + .5) / seg))
        f.append((len(v) - 1, 1 + (ring - 2) * seg + j, 1 + (ring - 2) * seg + k)); m.append(mm(1 - 0.5 / ring, 360 * (j + .5) / seg))
    return sg_mesh(name, v, f, m, [sum((v[x] for x in q), _sV()) / len(q) - c for q in f])


def sg_polar(an, rx, ry, z, cy=None):
    return _sV((_sm.sin(an) * rx, (SG_YC if cy is None else cy) - _sm.cos(an) * ry, z))


# ---- the trunk, evened out: the radius round the spine by angle and height, with no muscles and no arms in it
_SG_Z = np.arange(0.86, 1.47, 0.02)
_SG_A = np.arange(0, 360, 10)


def _sg_trunk_table():
    T_ = np.zeros((len(_SG_Z), len(_SG_A)))
    for i, z in enumerate(_SG_Z):
        for j, an in enumerate(_SG_A):
            d = _sV((_sm.sin(_sR(an)), -_sm.cos(_sR(an)), 0))
            hit, _, _, _ = BODY_BVH.ray_cast(_sV((0, SG_YC, min(max(z, 0.90), 1.42))) + d * 0.6, -d)
            T_[i, j] = min((hit - _sV((0, SG_YC, z))).xy.length if hit else 0.15, 0.185)
    for _ in range(3):
        T_ = (np.roll(T_, 1, 1) + 2 * T_ + np.roll(T_, -1, 1)) / 4
        P_ = np.pad(T_, ((1, 1), (0, 0)), "edge")
        T_ = (P_[:-2] + 2 * T_ + P_[2:]) / 4
    return T_


_SG_T = _sg_trunk_table()


def sg_trunk(an, z, off=0.0):
    """(point, outward normal) `off` outside the evened trunk at angle an (radians) and height z."""
    a_ = (_sm.degrees(an) % 360) / 10
    j = int(a_) % 36
    fa = a_ - int(a_)
    zi = min(max((z - _SG_Z[0]) / 0.02, 0), len(_SG_Z) - 1.001)
    i = int(zi)
    fz = zi - i
    r = sum(w * _SG_T[a][b % 36] for w, a, b in (((1 - fa) * (1 - fz), i, j), (fa * (1 - fz), i, j + 1),
                                                 ((1 - fa) * fz, i + 1, j), (fa * fz, i + 1, j + 1)))
    d = _sV((_sm.sin(an), -_sm.cos(an), 0))
    return _sV((0, SG_YC, z)) + d * (r + off), d


def sg_join(name, objs):
    """One object from several, so a guard and what sits on it move and widen together."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name
    return objs[0]


def sg_out(o, d):
    """Push any vertex nearer the skin than d back out (cloth over a moving body)."""
    return _civ_reclear(o, d)


def sg_hung(o, ch, z0, zb, side, leg, back=False):
    """Weights for something hanging from the waist: the hips at the top, its chain below, a share on its thigh."""
    co = np.array([v.co[:] for v in o.data.vertices])
    hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
    ws = _civ_chain_w(co, ch, z0, zb)
    legw, ls_ = _civ_legfollow(co, side, z0, leg, back=back)
    final = {"hips": hipw}
    for k, w in ws.items():
        final[k] = w * (1 - hipw) * (1 - ls_)
    for k, w in legw.items():
        final[k] = w * (1 - hipw)
    _civ_setw(o, final)
    return o


def sg_reg(fname, slot, layer, objs, hides, extra=None, fitted=None):
    for o in objs:
        o.data.update()
    PIECES.append((fname, slot, layer, [o.name for o in objs], hides, extra or {}))
    if fitted:
        globals().setdefault("FITTED_EXTRA", {})[fname] = [o.name for o in fitted]
    sg_plain(fname, objs)
    return fname


# ================================================================ parts many outfits share
def sg_tassets(name, spec, z0, drop, n, main, trim, off=0.052, bloom=0.16, cols=3, leg=0.85, lift=0.009):
    """Hanging skirt plates (kusazuri). spec: [(tag, a0, a1 degrees, side, back)]; each hangs on its own chain."""
    out = []
    for tg, a0, a1, side, back in spec:
        def surf(s, u, a0=a0, a1=a1):
            an = _sR(a0 + (a1 - a0) * u)
            z = z0 - drop * s
            p, d = sg_trunk(an, max(z, 0.90), off + bloom * drop * s)
            p.z = z + 0.012 * (2 * u - 1) ** 2 * s
            loc, nrm, _, _ = BODY_BVH.find_nearest(p)
            if (p - loc).dot(nrm) < off * 0.8:
                p = loc + nrm * off * 0.8
            return p, (d + _sV((0, 0, -bloom))).normalized()
        o = sg_plates(name + tg, surf, n, cols, main, trim, lift=lift, edge=0.20, thick=0.016)
        js = [surf(j / 3, 0.5)[0] for j in range(4)]
        ch = add_chain("cloth_" + name + tg, js, "hips")
        out.append(sg_hung(o, ch, z0, z0 - drop, side, leg if abs(a0 + a1) < 130 or back else 0.55, back))
    return out


def sg_hakama(name, col, top=0.96, knee=0.43, full=0.055, folds=5):
    """Loose trousers gathered under the knee, one smooth tube a leg, moving with the body's own weights."""
    out = []
    for s_, sg in (("l", 1), ("r", -1)):
        rows = []
        for r in range(12):
            t = r / 11
            z = top + (knee - top) * t
            puff = full * (0.45 + 0.55 * _sm.sin(_sm.pi * min(t * 0.92 + 0.10, 1)) ** 0.8) * (1 - 0.72 * sg_ss(0.86, 1, t))
            row = []
            cx, cy = 0.089, float(np.interp(z, [0.43, 0.53, 0.93], [0.018, 0.0, 0.012]))
            for c in range(16):
                an = 2 * _sm.pi * c / 16
                d = _sV((_sm.sin(an), -_sm.cos(an), 0))
                hit, _, _, _ = BODY_BVH.ray_cast(_sV((cx, cy, min(z, 0.86))), d, 0.25)
                br = (hit - _sV((cx, cy, min(z, 0.86)))).length if hit else 0.09
                rr = br + 0.010 + puff * (1 + 0.16 * _sm.cos(folds * an + 0.8) * sg_ss(0.05, 0.4, t))
                q = _sV((cx, cy, z)) + d * rr
                q.x = max(q.x, 0.006 + 0.012 * t)
                row.append(_sV((sg * q.x, q.y, q.z)))
            rows.append(row)
        o = sg_grid(f"{name}_{s_}", rows, col, closed=True, hint=lambda p, sg=sg: p - _sV((sg * 0.089, 0.01, p.z)))
        out.append(_civ_skinw(sg_out(o, 0.010)))
    return out


def sg_guard(name, a, b, bone, t0, t1, n, prof, main, trim, arc=360, face=0.0, cols=12, lift=0.007, clear=0.014, ry=1.0):
    """Plates round a limb from a to b between shares t0 and t1; prof(s) -> radius. arc < 360 leaves the inside open."""
    ax = (b - a).normalized()
    f0 = _sV((0, -1, 0)) if abs(ax.z) > 0.7 else _sV((0, 0, 1))
    f0 = (f0 - ax * f0.dot(ax)).normalized()
    g0 = ax.cross(f0)

    def surf(s, u):
        an = _sR(face + (u - 0.5) * arc)
        c = a.lerp(b, t0 + (t1 - t0) * s)
        d = f0 * _sm.cos(an) + g0 * _sm.sin(an) * ry
        p = c + d * prof(s)
        loc, nrm, _, _ = BODY_BVH.find_nearest(p)
        if (p - loc).dot(nrm) < clear:
            p = p + d.normalized() * (clear - (p - loc).dot(nrm))
        return p, d.normalized()
    return _civ_rigid(sg_plates(name, surf, n, cols, main, trim, lift=lift, closed=arc >= 360, back=False), bone)


def sg_dome(name, c, ax, up, r, h, main, trim, bone, seg=12, sq=1.0):
    """A shallow round plate (knee, elbow, shoulder cap): a dome along ax with a turned trim edge."""
    ax = ax.normalized()
    up = (up - ax * up.dot(ax)).normalized()
    sd = ax.cross(up)
    rows = []
    for k, (q, o) in enumerate(((0.0, 1.0), (0.42, 0.90), (0.80, 0.52), (1.0, 0.16), (1.03, -0.25))):
        q = max(q, 0.02)
        rows.append([c + (up * _sm.cos(2 * _sm.pi * j / seg) + sd * _sm.sin(2 * _sm.pi * j / seg) * sq) * r * q + ax * h * o
                     for j in range(seg)])
    return _civ_rigid(sg_grid(name, rows, lambda r_, c_: trim if r_ >= 2 else main, closed=True,
                              hint=lambda p: p - (c - ax * r)), bone)


class SgFace:
    """A mask surface to sculpt and paint on: at(an degrees, z, off) gives a point `off` in front of it."""

    def __init__(self, rx, ry, cy, bumps):
        self.rx, self.ry, self.cy, self.bumps = rx, ry, cy, bumps

    def at(self, an, z, off=0.0):
        k = 1.0
        a = _sR(an)
        o = off + sum(h * sg_bump(an, ca, wa) * sg_bump(z, cz, wz) for ca, cz, wa, wz, h in self.bumps)
        d = _sV((_sm.sin(a), -_sm.cos(a), 0))
        return _sV((_sm.sin(a) * self.rx * k, self.cy - _sm.cos(a) * self.ry * k, z)) + d * o

    def nrm(self, an):
        return _sV((_sm.sin(_sR(an)), -_sm.cos(_sR(an)), 0))

    def sheet(self, name, a0, a1, zlo, zhi, mat, cols=18, rows=12, off=0.0):
        """zlo(an), zhi(an): its lower and upper edge."""
        g_ = []
        for r in range(rows + 1):
            t = r / rows
            g_.append([self.at(an, zhi(an) + (zlo(an) - zhi(an)) * t, off) for an in (a0 + (a1 - a0) * c / cols for c in range(cols + 1))])
        return sg_grid(name, g_, mat, hint=lambda p: p - _sV((0, self.cy + 0.02, p.z)))

    def lens(self, name, a0, a1, lo, hi, mat, off=0.003, n=8):
        """A flat painted shape between two edges lo(u), hi(u) (heights) from angle a0 to a1."""
        g_ = [[self.at(a0 + (a1 - a0) * c / n, f_(c / n), off) for c in range(n + 1)] for f_ in (hi, lo)]
        return sg_grid(name, g_, mat, hint=lambda p: p - _sV((0, self.cy + 0.02, p.z)))

    def brush(self, name, pts, rad, mat, off=0.0, n=8, sides=6, flat=0.6):
        """A raised stroke along (angle, z) points: brows, moustache, scars."""
        cu = sg_curve([_sV((p[0], p[1], 0)) for p in pts], n)
        path = [self.at(q.x, q.y, off) for q in cu]
        rr = [float(x) for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(rad)), rad)]
        c0 = _sV((0, self.cy, 0))
        return sg_sweep(name, path, rr, mat, sides=sides, flat=flat, up=lambda p: _sV((p.x, p.y - self.cy, 0)))


# ================================================================ handing over
def sg_plain(fname, objs, paint=None):
    """Write the objects as one plain GLB: no bones, no weights, no build shapes, in the T-pose, one flat colour each."""
    dst = os.environ.get("SG_PLAIN")
    if not dst:
        return
    os.makedirs(dst, exist_ok=True)
    cps = []
    for o in objs:
        c_ = o.copy(); c_.data = o.data.copy(); sc.collection.objects.link(c_)
        c_.vertex_groups.clear(); c_.modifiers.clear()
        cps.append(c_)
    bpy.ops.object.select_all(action="DESELECT")
    for c_ in cps:
        c_.select_set(True)
    bpy.context.view_layer.objects.active = cps[0]
    if len(cps) > 1:
        bpy.ops.object.join()
    o = cps[0]
    o.name = o.data.name = fname
    used = sorted({p.material_index for p in o.data.polygons})
    mats = [o.data.materials[i] for i in used]
    ix = [used.index(p.material_index) for p in o.data.polygons]
    o.data.materials.clear()
    for m_ in mats:
        o.data.materials.append(m_)
    o.data.polygons.foreach_set("material_index", ix)
    bpy.ops.export_scene.gltf(filepath=os.path.join(dst, fname + ".glb"), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False, export_skins=False, export_morph=False)
    co = np.array([v.co[:] for v in o.data.vertices])
    lo, hi = co.min(0), co.max(0)
    log(f"plain {fname}: {tri_count(o)} tris, x {lo[0]:.2f}..{hi[0]:.2f} y {lo[2]:.2f}..{hi[2]:.2f} z {-hi[1]:.2f}..{-lo[1]:.2f}, "
        f"{len(mats)} colours {[m_.name for m_ in mats]}")
    bpy.data.objects.remove(o)


def sg_paint(cols):
    """The character's own colours on the shared material names (this run only builds one character)."""
    for n_, hexc in cols.items():
        civ_mat(n_)
        c_ = ns["lin"]("#" + hexc)
        MAT[n_].diffuse_color = c_
        MAT[n_].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
