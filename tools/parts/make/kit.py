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


SG_LOW = bool(os.environ.get("SG_LOW"))  # phone versions of the built things: the same outlines, plain bars, no trifles; files end in _low


def sg_trifle(o, small):
    """Marks what a phone version leaves out."""
    if SG_LOW and small:
        o["trifle"] = 1
    return o


def sg_sweep(name, path, rad, mat, sides=8, flat=1.0, up=None, cap=True):
    """A tapered tube along path (points). rad: number or list; flat squashes it across `up`. mat(i, j) or a name.
    A radius of 0 at an end closes it to a point."""
    n = len(path)
    if SG_LOW:
        sides = 4
    rad = rad if isinstance(rad, (list, tuple)) else [rad] * n
    if len(rad) != n:  # a radius list of another length is stretched over the path
        rad = [float(q) for q in np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(rad)), rad)]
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
    return sg_trifle(sg_mesh(name, v, f, m, h), max(rad) < .040)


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
    if SG_LOW:
        seg, ring = 6, 4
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
    return sg_trifle(sg_mesh(name, v, f, m, [sum((v[x] for x in q), _sV()) / len(q) - c for q in f]), r < .09)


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


# ================================================================ heads: helmets, hoods, hair and masks
class SgHead:
    """Collects the parts of one head and writes them. rx, ry: the helmet or hood's half width and depth at the brow."""

    def __init__(self, tag, colours):
        self.T, self.o, self.n = tag + "_", [], 0
        self.hy = SG_HC.y
        sg_paint({"shadow": "121317", **colours})

    def add(self, fn, *a, **k):
        self.n += 1
        o = fn(f"{self.T}{self.n}", *a, **k)
        self.o.append(_civ_rigid(o, "head"))
        return o

    def p(self, an, r, z, k=1.12):
        return _sV((_sm.sin(_sR(an)) * r, self.hy - _sm.cos(_sR(an)) * r * k, z))

    def lathe(self, prof, mat, seg=16, k=1.12, wob=None):
        """prof: [(z, r)] from the bottom up (z may go back down); mat(r, c) or a name."""
        rows = [[self.p(360 * c / seg, r * (wob(360 * c / seg, i) if wob else 1), z, k) for c in range(seg)] for i, (z, r) in enumerate(prof)]
        o = self.add(sg_grid, rows, mat, closed=True)
        b_ = _sbm.new(); b_.from_mesh(o.data)
        _sbm.ops.remove_doubles(b_, verts=b_.verts[:], dist=1e-5)
        _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        b_.to_mesh(o.data); b_.free()
        return o

    def lining(self, r=0.106, top=1.76):
        self.add(sg_grid, [[self.p(a, w, z, 1.08) for a in range(0, 360, 36)] for z, w in ((1.525, r * .66), (1.60, r * .88), (1.69, r), (top, r))],
                 "shadow", closed=True, hint=lambda q: q - _sV((0, self.hy, q.z)))

    def kabuto(self, main, trim, rx=0.138, ry=0.156, zr=1.728, zt=1.905, ribs=10, brim=0.044, flare=0.092, drop=0.176, lames=4, lift=0.010):
        """A ribbed war helmet with a peak and a flaring plated neck guard."""
        hy = self.hy

        def bowl(an, t, off=0.0):
            k = _sm.cos(t * _sm.pi / 2) ** 0.80
            return _sV((_sm.sin(an) * (rx + off) * k, hy - _sm.cos(an) * (ry + off) * k, zr + (zt - zr) * _sm.sin(t * _sm.pi / 2) + off * t))
        st = 360 / ribs
        angs = [a * st + d for a in range(ribs) for d in (-3.5, 3.5, st / 2)]
        rows = [[bowl(_sR(a), t, o + (0.006 if i % 3 == 2 and t > 0.14 else 0)) for i, a in enumerate(angs)] for t, o in
                ((0.0, -0.012), (0.0, 0.012), (0.13, 0.013), (0.15, 0.0), (0.45, 0), (0.74, 0), (0.95, 0))]
        self.add(sg_grid, rows, lambda r, c: trim if r < 3 else ("shadow" if c % 3 == 0 else main), closed=True, hint=lambda p: p - _sV((0, hy, 1.74)))
        self.add(sg_ball, _sV((0, hy, zt - 0.006)), 0.034, trim, 10, 4, (1, 1, 0.8))
        if brim:
            pk = [[_sV((_sm.sin(_sR(a)) * (rx + o * _sm.cos(_sR(a) * 0.9) ** 0.5), hy - _sm.cos(_sR(a)) * (ry + o), zr + dz + 0.012 * (a / 70) ** 2))
                   for a in range(-70, 71, 14)] for o, dz in ((0, .016), (brim * .6, .010), (brim, -.002), (brim * .98, -.012), (0, -.004))]
            self.add(sg_grid, pk, lambda r, c: ("shadow" if r == 3 else trim if r == 2 else main),
                     hint=lambda p: _sV((0, -0.3, 1)) if p.z > zr - 0.003 else _sV((0, 0, -1)))
        if lames:
            def nape(s, u):
                an = _sR(68 + 224 * u)
                fl = 0.010 + flare * s ** 0.85
                return (_sV((_sm.sin(an) * (rx + fl), hy - _sm.cos(an) * (ry + fl * 0.8), zr + 0.012 - drop * s + 0.030 * s * abs(2 * u - 1) ** 3)),
                        _sV((_sm.sin(an), -_sm.cos(an), 0.45)).normalized())
            self.add(sg_plates, nape, lames, 11, main, trim, lift=lift, edge=0.22)

    def horn(self, pts, r, mat, base=None, n=8, sides=8, mirror=True):
        """A thick tapering horn through (x, y from the head's centre, z) points, on both sides."""
        rr = [r * x for x in np.interp(np.linspace(0, 1, n + 1), [0, .12, .35, .6, .8, .93, 1], [.92, 1, .86, .68, .46, .24, 0])]
        for sg in ((1, -1) if mirror else (1,)):
            self.add(sg_sweep, sg_curve([_sV((sg * x, self.hy + y, z)) for x, y, z in pts], n), [float(x) for x in rr],
                     lambda i, j: base if base and i < 2 else mat, sides, cap=False)

    def lock(self, an, z0, out, fall, r, mat, r0=0.104, lift=0.02, swing=0.0, flat=0.62, n=6, tip=0.75):
        """One fat lock of hair: from the scalp at (an, z0), out by `out`, down by `fall`, its tip turned by `swing` degrees."""
        pts = [self.p(an, r0 - 0.012, z0), self.p(an + swing * .2, r0 + out * .7, z0 + lift), self.p(an + swing * .6, r0 + out, z0 - fall * .45),
               self.p(an + swing, r0 + out * tip, z0 - fall)]
        rr = [float(x) * r for x in np.interp(np.linspace(0, 1, n + 1), [0, .3, .6, .85, 1], [.75, 1, .92, .55, 0])]
        self.add(sg_sweep, sg_curve(pts, n), rr, mat, 6, flat=flat, up=lambda p: _sV((p.x, p.y - self.hy, 0.05)), cap=False)

    def scalp(self, mat, r=0.108, lo=1.66, top=1.842, front=1.755, seg=16):
        """A smooth cap of hair or cloth: low at the back, up at the hairline."""
        rows = []
        for t in (-0.06, 0.0, 0.3, 0.6, 0.85, 1.0):
            row = []
            for c in range(seg):
                a = 360 * c / seg
                f_ = 0.5 + 0.5 * _sm.cos(_sR(a))
                z0 = lo + (front - lo) * sg_ss(0.35, 0.85, f_)
                tt = max(t, 0)
                row.append(self.p(a, max(r * _sm.cos(tt * _sm.pi / 2) ** .75, 0.002) - (0.02 if t < 0 else 0), z0 + (top - z0) * _sm.sin(tt * _sm.pi / 2)))
            rows.append(row)
        self.add(sg_grid, rows, mat, closed=True, hint=lambda p: p - _sV((0, self.hy, 1.70)))

    def hood(self, mat, hem, peak=(0.03, 1.95), wide=0.150, op=62, lo=1.50, folds=0.0):
        """A tall soft hood: open at the face, closed to a rounded crown at peak (y back, z), with a thick rolled hem."""
        zs = [lo, 1.57, 1.65, 1.72, 1.78, 1.83, 1.83 + (peak[1] - 1.83) * .55, peak[1]]
        wd = [wide * 1.10, wide * 1.04, wide, wide * .98, wide * .92, wide * .80, wide * .46, 0.012]
        ops = [op * .55, op * .88, op, op * .95, op * .62, 4, 0, 0]
        cy = [0.0, 0.0, 0.0, 0.004, 0.010, peak[0] * .4, peak[0] * .8, peak[0]]
        for off, m_ in ((0.0, mat), (-0.014, "shadow")):
            rows = []
            for z, w, o_, c_ in zip(zs, wd, ops, cy):
                row = []
                for c in range(17):
                    a = o_ + (360 - 2 * o_) * c / 16
                    q = self.p(a, max(w + off + folds * _sm.cos(_sR(a * 6)) * (z < 1.7), 0.004), z + (off if z > 1.84 else 0))
                    q.y += c_
                    row.append(q)
                rows.append(row)
            self.add(sg_grid, rows, m_, hint=(lambda p: p - _sV((0, self.hy, min(p.z, 1.75)))) if off == 0 else
                     (lambda p: _sV((0, self.hy, 1.70)) - p))
            if off == 0:
                rim = [row[0] for row in rows[:6]] + [(rows[5][0] + rows[5][-1]) / 2] + [row[-1] for row in rows[:6]][::-1]
                rim = rim[:5] + [rim[6]] + rim[8:]
        self.add(sg_sweep, sg_curve(rim, 16), [0.012] + [0.015] * 15 + [0.012], hem, 6, up=lambda p: _sV((p.x, p.y - self.hy - 0.05, 0)))

    def ring(self, c, r, t, mat, gap=28, n=14, face=(0, -1, 0), flat=0.7):
        """The town's crest: a brushed ring that is not closed."""
        c = _sV(c) + _sV((0, self.hy, 0))
        self.add(sg_sweep, [c + _sV((r * _sm.sin(_sR(gap + (360 - 2 * gap) * i / n)), 0, r * _sm.cos(_sR(gap + (360 - 2 * gap) * i / n)))) for i in range(n + 1)],
                 [t * .5] + [t] * (n - 1) + [t * .5], mat, 6, up=_sV(face), flat=flat)

    def done(self, name):
        sg_plain(name, self.o)
        return self.o


# ================================================================ chest armour and shoulder shields
def sg_sode(T, sg, main, trim, cord, n=5, size=1.0, under="shadow", scallop=0.0, length=0.226, knots=True):
    """A curved shoulder shield of n rows round the upper arm (T-pose), with a round cap over the joint. sg: 1 left, -1 right."""
    s_ = "l" if sg > 0 else "r"

    def surf(s, u):
        an = _sR(-100 + 200 * u)
        x = 0.190 + length * s + scallop * abs(_sm.sin(_sm.pi * 4 * u)) * s
        w = (0.142 + 0.030 * _sm.sin(_sm.pi * (0.25 + 0.6 * s))) * size
        h = (0.112 + 0.024 * _sm.sin(_sm.pi * (0.30 + 0.5 * s)) + 0.016 * s) * (0.5 + 0.5 * size)
        ca, sa = _sm.cos(an), _sm.sin(an)
        return (_sV((sg * x, 0.065 + w * abs(sa) ** 0.85 * (1 if sa > 0 else -1), 1.441 + h * (abs(ca) ** 0.85 * (1 if ca > 0 else -1)))),
                _sV((0.22 * sg, sa, ca)).normalized())
    out = [sg_plates(T + "sode_" + s_, surf, n, 8, main, trim, lift=0.013, edge=0.22, under=under)]
    rows = []
    for t in (0.0, 0.35, 0.72, 1.0):
        row = []
        for c in range(9):
            p, n_ = surf(0.0, c / 8)
            p0 = _sV((sg * 0.128, 0.065 + (p.y - 0.065) * 0.35, 1.441 + 0.070))
            row.append(p0.lerp(p, t) + _sV((0, 0, 1)) * 0.040 * _sm.sin(_sm.pi * t) * max(n_.z, 0) + n_ * 0.013 * t)
        rows.append(row)
    rows.append([q - _sV((0, 0, 0.010)) - surf(0, c / 8)[1] * 0.012 for c, q in enumerate(rows[-1])])
    out.append(sg_grid(T + "cap_" + s_, rows, lambda r, c: (under if r == 3 else trim if r == 2 else main), hint=lambda p: p - _sV((sg * 0.20, 0.065, 1.40))))
    if knots:
        kn = [surf((k + 0.34) / n, u) for k in range(1, n) for u in (0.24, 0.5, 0.76)]
        out.append(sg_studs(T + "cords_" + s_, [(p + d * 0.006, d) for p, d in kn], 0.015, 0.012, cord))
    return [_civ_rigid(o, "upperarm." + s_) for o in out], surf


def sg_do(T, main, trim, shirt, lames=4, under="shadow", breast=True, top=1.262, swell=0.024):
    """A rounded chest armour: belly rows all round, one smooth swelling plate front and back, over a dark undershirt."""
    out = [_civ_dec(shell(T + "shirt", sg_trunk_faces("neck"), 0.012, shirt, smooth=8, clear=0.010), 340, 0.010)]
    sg_cover(out[0], sg_trunk_faces("neck"), 0.007)
    belly = sg_plates(T + "belly", lambda s, u: sg_trunk(2 * _sm.pi * u, top - (top - 1.012) * s, 0.032 + 0.014 * _sm.sin(_sm.pi * s)),
                      lames, 18, main, trim, lift=0.011, closed=True, edge=0.18, back=False, under=under)
    out.append(_civ_skinw(sg_out(belly, 0.020)))
    for nm, cen in (("breast", 0.0), ("back", 180.0)) if breast else ():
        g_ = []
        for r in range(8):
            t = r / 7
            z = 1.440 - (1.440 - top + 0.008) * t
            ha = 62 * (0.70 + 0.52 * sg_ss(0.0, 0.75, t))
            row = []
            for c in range(11):
                u = 2 * c / 10 - 1
                p, d = sg_trunk(_sR(cen + ha * u), z, 0.038 + swell * _sm.sin(_sm.pi * min(t * 0.75 + 0.2, 1)) * (1 - u * u))
                if abs(u) == 1 or r in (0, 7):
                    p -= d * 0.018
                p.z += -0.020 * (1 - u * u) * (1 - t)
                row.append(p)
            g_.append(row)
        out.append(_civ_skinw(sg_out(sg_grid(T + nm, g_, lambda r, c: trim if r == 0 or c in (0, 9) else main,
                                            hint=lambda p: p - _sV((0, SG_YC, p.z))), 0.020)))
    return out


# ================================================================ forearms, shins, feet, wide sleeves
def sg_arms(T, main, trim, under, plates=3, splints=(-48, 0, 48), r0=0.058, cap=True):
    """A pair of armoured forearms: rows of soft plates with raised splints. Each side is one object."""
    out = []
    for s_, sg in (("l", 1), ("r", -1)):
        a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        prof = lambda s: r0 + 0.012 * s
        o = [sg_guard(T + f"kote_{s_}", a, b, f"lowerarm.{s_}", 0.10, 0.97, plates, prof, under, trim, cols=10, clear=0.018, lift=0.006)]
        for k, an in enumerate(splints):
            d = _sV((0, _sm.sin(_sR(an)), _sm.cos(_sR(an))))
            path = [a.lerp(b, 0.14 + 0.76 * i / 4) + d * (prof(i / 4) + 0.009 + 0.004 * _sm.sin(_sm.pi * i / 4)) for i in range(5)]
            o.append(_civ_rigid(sg_sweep(T + f"splint_{s_}{k}", path, [0.013, 0.021, 0.022, 0.021, 0.013], main, 6, flat=0.55, up=d), f"lowerarm.{s_}"))
        if cap:  # a round plate over the elbow's back
            o.append(sg_dome(T + f"elbow_{s_}", a + _sV((sg * 0.012, 0.050, 0.018)), _sV((0, 1, 0.35)), _sV((1, 0, 0)), 0.052, 0.026, main, trim, f"lowerarm.{s_}", 10))
        out.append(sg_join(T + f"forearm_{s_}", o))
    return out


def sg_legs(T, main, trim, under, plates=3, splints=(-44, 0, 44), knee=0.074, puff=0.0):
    """A pair of shin guards with raised splints and a round knee plate. Each side is one object."""
    out = []
    for s_, sg in (("l", 1), ("r", -1)):
        a, b = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        mid_ = lambda t: _sV((sg * 0.089, float(np.interp(t, [0, 0.3, 1], [0.010, 0.030, 0.045])), a.z + (b.z - a.z) * t))
        ps = lambda s: 0.078 + puff + 0.012 * _sm.sin(_sm.pi * min(s * 1.25, 1)) - 0.010 * s
        o = [sg_guard(T + f"shin_{s_}", mid_(0), mid_(1), f"lowerleg.{s_}", 0.20, 0.92, plates, ps, under, trim, cols=12, clear=0.024, lift=0.006)]
        for k, an in enumerate(splints):
            d = _sV((_sm.sin(_sR(an)), -_sm.cos(_sR(an)), 0))
            path = []
            for i in range(5):
                c = mid_(0.24 + 0.62 * i / 4)
                hit, _, _, _ = BODY_BVH.ray_cast(c + d * 0.3, -d)
                path.append(c + d * (max(ps(i / 4), (hit - c).length + 0.024) + 0.008))
            o.append(_civ_rigid(sg_sweep(T + f"greave_{s_}{k}", path, [0.016, 0.026, 0.027, 0.025, 0.015], main, 6, flat=0.55, up=d), f"lowerleg.{s_}"))
        if knee:
            hit, _, _, _ = BODY_BVH.ray_cast(_sV((sg * 0.089, -0.6, 0.515)), _sV((0, 1, 0)))
            o.append(sg_dome(T + f"knee_{s_}", hit + _sV((0, -0.022, 0)), _sV((0, -1, 0.10)), _sV((0, 0, 1)), knee, knee * 0.6, main, trim, f"lowerleg.{s_}", 12))
        out.append(sg_join(T + f"shinguard_{s_}", o))
    return out


def sg_foot_table():
    """Body foot outline on the left: stations from heel to toe, each (y, x middle, half width, top)."""
    co = np.array([v.co[:] for v in body.data.vertices]) if "body" in globals() else None
    if co is None:
        co = np.array([FC[i][:] for i in range(len(FC))])
    f = co[(co[:, 0] > 0.0) & (co[:, 2] < 0.115)]
    y0, y1 = f[:, 1].max(), f[:, 1].min()
    st = []
    for t in np.linspace(0.04, 0.97, 9):
        y = y0 + (y1 - y0) * t
        b = f[abs(f[:, 1] - y) < 0.022]
        st.append((y, (b[:, 0].min() + b[:, 0].max()) / 2, (b[:, 0].max() - b[:, 0].min()) / 2, b[:, 2].max()))
    return y0, y1, st


def sg_feet(T, kind, sock, sole, cord, plate=None, trim=None):
    """A pair of feet. kind "tabi": split-toe sock on a straw sandal with thick thongs. "sabaton": lapped iron over the sock."""
    y0, y1, st = sg_foot_table()
    log(f"foot y {y0:.3f}..{y1:.3f} " + " ".join(f"({a:.3f},{b:.3f},{c:.3f},{d:.3f})" for a, b, c, d in st))
    out = []
    for s_, sg in (("l", 1), ("r", -1)):
        o = []

        def ring(y, cx, hw, top, off, n=12, split=0.0):
            row = []
            for k in range(n):
                a = 2 * _sm.pi * k / n
                x, z = _sm.sin(a), _sm.cos(a)
                q = _sV((cx + abs(x) ** 0.8 * (1 if x > 0 else -1) * (hw + off), y, 0.012 + (top - 0.012 + off) * max(z, 0) ** 0.75 if z > 0 else 0.012 - 0.008 * abs(z) ** 0.5))
                row.append(_sV((sg * q.x, q.y, q.z)))
            return row
        top = lambda i: min(st[i][3], [0.112, 0.112, 0.110, 0.104, 0.090, 0.074, 0.060, 0.050, 0.038][i])
        rows = [ring(y0 + 0.016, st[0][1], st[0][2] * 0.72, 0.092, 0.0)] + [ring(*st[i][:3], top(i), 0.010) for i in range(9)]
        rows.append(ring(y1 - 0.012, st[8][1], st[8][2] * 0.62, 0.030, 0.002))
        cen = [sum(r, _sV()) / len(r) for r in rows]
        rows = [[cen[0]] * 12] + rows + [[cen[-1]] * 12]
        o.append(sg_grid(T + f"sock_{s_}", rows, sock, closed=True, hint=lambda p, cen=cen: p - min(cen, key=lambda q: (q - p).length)))
        if kind == "tabi":  # the split between the big toe and the rest, as a thick dark seam
            xs = lambda i: st[i][1] - st[i][2] * 0.38
            o.append(sg_sweep(T + f"split_{s_}", [_sV((sg * xs(6), st[6][0], top(6) + 0.004)), _sV((sg * xs(7), st[7][0], top(7) + 0.006)), _sV((sg * xs(8), st[8][0], top(8) + 0.005)), _sV((sg * xs(8), y1 - 0.014, 0.020))],
                              [0.003, 0.006, 0.007, 0.004], "shadow", 5))
        so = []  # the sole: one rounded slab
        for y, cx, hw in [(y0 + 0.022, st[0][1], st[0][2] * 0.75)] + [(q[0], q[1], q[2] + 0.018) for q in st] + [(y1 - 0.024, st[8][1], st[8][2] * 0.66)]:
            so.append([_sV((sg * (cx + x * hw), y, z)) for x, z in ((-0.94, -0.006), (-1, 0.006), (-0.94, 0.018), (0.94, 0.018), (1, 0.006), (0.94, -0.006))])
        sc_ = [sum(r, _sV()) / 6 for r in so]
        so = [[sc_[0]] * 6] + so + [[sc_[-1]] * 6]
        o.append(sg_grid(T + f"sole_{s_}", so, sole, closed=True, hint=lambda p, c=sc_: p - min(c, key=lambda q: (q - p).length)))
        if kind == "tabi":
            for sd in (1, -1):  # thongs from the split back to the sides, and one round the ankle
                pts = [_sV((sg * (st[6][1] - st[6][2] * 0.38), st[6][0], top(6) + 0.010)), _sV((sg * (st[4][1] + sd * st[4][2] * 0.62), st[4][0], top(4) * 0.93 + 0.010)),
                       _sV((sg * (st[3][1] + sd * (st[3][2] + 0.011)), st[3][0], 0.050)), _sV((sg * (st[2][1] + sd * (st[2][2] + 0.010)), st[2][0], 0.018))]
                o.append(sg_sweep(T + f"thong_{s_}{sd}", sg_curve(pts, 7), 0.0085, cord, 6))
        else:
            for k, (i0, i1) in enumerate(((7, 8), (5, 7), (3, 5))):  # three lapped plates, the ankle's on top
                pr = []
                for i, of in ((i1, 0.016 + 0.004 * k), (i1, 0.026 + 0.004 * k), ((i0 + i1) // 2, 0.026 + 0.004 * k), (i0, 0.020 + 0.004 * k), (i0, 0.010)):
                    y, cx, hw = st[i][:3]
                    y -= 0.010 if i == i1 else 0
                    pr.append([_sV((sg * (cx + _sm.sin(_sR(a)) * (hw + of)), y, 0.014 + (top(i) - 0.014 + of) * max(_sm.cos(_sR(a)), 0) ** 0.75)) for a in range(-90, 91, 20)])
                o.append(sg_grid(T + f"plate_{s_}{k}", pr, lambda r, c: trim if r < 1 else plate, hint=lambda p, cx=st[i0][1]: p - _sV((sg * cx, p.y + 0.0, 0.0))))
            o.append(sg_dome(T + f"cap_{s_}", _sV((sg * st[8][1], y1 + 0.006, 0.026)), _sV((0, -1, 0.5)), _sV((0, 0, 1)), 0.036, 0.022, plate, trim, f"foot.{s_}", 10, 1.25))
        out.append(sg_join(T + f"foot_{s_}", [_civ_rigid(q, f"foot.{s_}") for q in o]))
    return out


def sg_sleeves(T, main, hem, inner, wide=0.135, start=0.300, end=0.700, back=0.045, folds=4):
    """A pair of wide bell sleeves, open at the wrist, thick at the hem, falling to the back when the arm is down."""
    out = []
    for s_, sg in (("l", 1), ("r", -1)):
        rows = []
        for t, off in ((0.0, 0), (0.12, 0), (0.35, 0), (0.60, 0), (0.82, 0), (0.93, 0), (0.94, 0.007), (1.0, 0.007), (0.995, -0.010), (0.80, -0.014), (0.40, -0.016)):
            r = 0.060 + (wide - 0.060) * sg_ss(0.10, 1.0, t) ** 0.9 + off
            c = _sV((sg * (start + (end - start) * t), 0.066 + back * t ** 1.4, 1.441 - 0.010 * t))
            rows.append([c + _sV((0, _sm.sin(a) * r * 1.12, _sm.cos(a) * r * (1 + 0.05 * t * _sm.cos(folds * a)))) for a in [2 * _sm.pi * k / 16 for k in range(16)]])
        n = len(rows)
        g = sg_grid(T + f"sleeve_{s_}", rows, lambda r, c: inner if r >= 8 else hem if r in (5, 6, 7) else main, closed=True, hint=None)
        b_ = _sbm.new(); b_.from_mesh(g.data)
        _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        f = max((f for f in b_.faces if f.material_index == b_.faces[:][0].material_index), key=lambda f: f.calc_center_median().z)
        if f.normal.z < 0:
            _sbm.ops.reverse_faces(b_, faces=b_.faces[:])
        b_.to_mesh(g.data); b_.free()
        out.append(_civ_rigid(g, f"lowerarm.{s_}"))
        # the upper sleeve: a soft tube from the shoulder to just past the elbow, its lower end inside the bell
        up_ = [[_sV((sg * x, 0.065 + _sm.sin(a) * r * 1.08, 1.441 + dz + _sm.cos(a) * r)) for a in [2 * _sm.pi * k / 12 for k in range(12)]]
               for x, r, dz in ((0.135, 0.070, 0.0), (0.165, 0.088, 0.004), (0.24, 0.086, 0.0), (0.33, 0.076, 0.0), (start + 0.025, 0.068, 0.0), (start + 0.03, 0.050, 0.0))]
        out.append(_civ_rigid(sg_grid(T + f"upsleeve_{s_}", up_, main, closed=True, hint=lambda p: p - _sV((p.x, 0.065, 1.441))), f"upperarm.{s_}"))
    return out


def sg_short_sleeves(T, main, hem, inner, end=0.345):
    """A pair of short sleeves over the upper arm: a soft tube with a thick hem, open and dark inside."""
    out = []
    for s_, sg in (("l", 1), ("r", -1)):
        rows = [[_sV((sg * x, 0.065 + _sm.sin(a) * r * 1.08, 1.441 + _sm.cos(a) * r)) for a in [2 * _sm.pi * k / 14 for k in range(14)]]
                for x, r in ((0.130, 0.072), (0.165, 0.092), (0.225, 0.094), (end - 0.030, 0.096), (end - 0.028, 0.104), (end, 0.105), (end - 0.002, 0.086), (0.24, 0.074))]
        o = sg_grid(T + f"short_{s_}", rows, lambda r, c: inner if r >= 5 else hem if r in (3, 4) else main, closed=True,
                    hint=lambda p, sg=sg: _sV((sg, 0, 0)) if abs(p.x) > end - 0.0035 else (p - _sV((p.x, 0.065, 1.441))) * (1 if _sm.hypot((p.y - 0.065) / 1.08, p.z - 1.441) > 0.0815 else -1) if abs(p.x) > 0.2 else p - _sV((p.x, 0.065, 1.441)))
        out.append(_civ_rigid(o, f"upperarm.{s_}"))
    return out


def sg_seat(T, mat, zt=0.990, zb=0.800):
    """The seat that joins loose trousers under a sash: one smooth closed bowl round the hips."""
    rows = []
    for t in (0, 0.3, 0.6, 0.82, 0.95, 1.0):
        k = (1 - max(0, (t - 0.5) / 0.5) ** 2.4) ** 0.5
        rows.append([_sV((_sm.sin(a) * (0.165 + 0.024 * min(t * 2, 1)) * max(k, 0.02), 0.012 - _sm.cos(a) * (0.128 + 0.014 * min(t * 2, 1)) * max(k, 0.02), zt + (zb - zt) * t)) for a in [2 * _sm.pi * i / 18 for i in range(18)]])
    return [_civ_rigid(sg_grid(T + "seat", rows, mat, closed=True, hint=lambda p: p - _sV((0, 0.012, 0.93))), "hips")]


def sg_robe(T, main, hem, inner, z0=1.010, z1=0.230, flare=0.150, folds=9, depth=0.085, gap=0.0, lean=0.03):
    """A long skirt: one thick bell of soft folds from the waist to the shins. gap > 0 opens it down the front by so many degrees."""
    rows = []
    m = 45
    for t, o in ((0, 0), (0.12, 0), (0.3, 0), (0.5, 0), (0.7, 0), (0.87, 0), (0.93, 0), (0.935, 0.008), (1.0, 0.008), (0.995, -0.012), (0.6, -0.014)):
        row = []
        for i in range(m + (1 if gap else 0)):
            a = _sR(gap * sg_ss(0.30, 1, t) + (360 - 2 * gap * sg_ss(0.30, 1, t)) * i / m) if gap else 2 * _sm.pi * i / m
            f = 1 + depth * sg_ss(0.10, 0.9, t) * _sm.cos(folds * a)
            rx = (0.172 + 0.052 * _sm.sin(_sm.pi * min(t * 1.6, 1) / 2) + flare * t ** 1.3) * f + o
            ry = (0.128 + 0.046 * _sm.sin(_sm.pi * min(t * 1.6, 1) / 2) + flare * t ** 1.3) * f + o
            row.append(_sV((_sm.sin(a) * rx, 0.012 + lean * t - _sm.cos(a) * ry, z0 + (z1 - z0) * t + 0.012 * _sm.cos(folds * a) * t)))
        rows.append(row)
    g = sg_grid(T + "robe", rows, lambda r, c: inner if r >= 9 else hem if r in (6, 7, 8) else main, closed=not gap, hint=None)
    b_ = _sbm.new(); b_.from_mesh(g.data); _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
    f = max(b_.faces, key=lambda f: abs(f.calc_center_median().x) - abs(f.calc_center_median().z - 0.7))
    if f.normal.x * f.calc_center_median().x < 0:
        _sbm.ops.reverse_faces(b_, faces=b_.faces[:])
    b_.to_mesh(g.data); b_.free()
    return [_civ_skinw(g)]


# ================================================================ wrapped cloth, sashes, things carried on the back
def sg_trunk_faces(*more):
    """The trunk with the backs of the shoulders, which the body counts as upper arm."""
    return _civ_faces("torso", *more) + [i for i in _civ_faces("upper_arms") if abs(FC[i][0]) < 0.215]


def sg_cover(o, faces, clear=0.010, rounds=10):
    """Push the cloth out wherever the body still shows through it (thinning the mesh cuts corners at the shoulder blades)."""
    from mathutils.bvhtree import BVHTree
    me = o.data
    pts = [(_sV(FC[i]), BODY_BVH.find_nearest(_sV(FC[i]))[1]) for i in faces]
    for _ in range(rounds):
        t = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [p.vertices[:] for p in me.polygons])
        push = {}
        for c, n in pts:
            loc, _n, fi, _d = t.find_nearest(c)
            gap_ = (loc - c).dot(n)
            if gap_ < clear and (loc - c).length < 0.05:
                for vi in me.polygons[fi].vertices:
                    q = n * (clear - gap_)
                    if vi not in push or push[vi].length < q.length:
                        push[vi] = q
        if not push:
            break
        for vi, q in push.items():
            me.vertices[vi].co += q
    me.update()
    return o


def sg_over(path, cloth, off=0.010):
    """Lift a band's points so it lies on top of the cloth, seen from the middle of the chest."""
    from mathutils.bvhtree import BVHTree
    t = BVHTree.FromPolygons([v.co[:] for v in cloth.data.vertices], [p.vertices[:] for p in cloth.data.polygons])
    c, out = _sV((0, 0.045, 1.30)), []
    for p in path:
        d = (p - c).normalized()
        hit = t.ray_cast(c + d * 0.6, -d)
        out.append(c + d * max((p - c).length, (hit[0] - c).length + off) if hit[0] is not None and (hit[0] - c).length < (p - c).length + 0.07 else p)
    return out


def sg_kimono(T, main, collar, under, wide=0.026, thick=0.018, low=1.050):
    """A wrapped jacket: smooth cloth over the trunk, a thick collar band crossing on the breast, the left side lapped over."""
    o = [_civ_dec(shell(T + "cloth", sg_trunk_faces(), thick, main, smooth=8, clear=thick - 0.004), 480, thick - 0.004)]
    sg_cover(o[0], sg_trunk_faces())
    V, hy = _sV, SG_HC.y
    for sg, off, tail in ((-1, 0.026, ((8, 1.300), (0, 1.262))), (1, 0.036, ((12, 1.310), (-4, 1.225), (-17, 1.140), (-24, low)))):
        pts = [V((0, hy + 0.106, 1.522)), V((sg * 0.074, hy + 0.076, 1.524)), V((sg * 0.108, hy + 0.004, 1.518)), V((sg * 0.102, hy - 0.080, 1.478))]
        pts += [sg_trunk(_sR(sg * a) if a > 0 else _sR(a * sg), z, off + 0.004)[0] for a, z in (((27, 1.400),) + tail)]
        cen = lambda p: V((0, hy if p.z > 1.45 else SG_YC, p.z))
        o.append(_civ_skinw(sg_sweep(T + f"collar{sg}", sg_over(sg_curve(pts, 18), o[0], 0.009 if sg > 0 else 0.004), wide, collar, 6, up=lambda p, cen=cen: p - cen(p), flat=0.46)))
    return o


def sg_sash(T, mat, z=1.030, h=0.060, off=0.040, cord=None, seg=24, dip=0.012):
    """A broad stiff sash round the waist, with an optional round cord over the middle."""
    base = [sg_trunk(2 * _sm.pi * i / seg, z, off)[0] + _sV((0, 0, dip * _sm.cos(2 * _sm.pi * i / seg) - dip)) for i in range(seg)]
    out_ = lambda p: (p - _sV((0, SG_YC, p.z))).normalized()
    rows = [[p + _sV((0, 0, q * h)) + out_(p) * d for p in base] for q, d in ((-1, -0.012), (-0.9, 0.010), (-0.3, 0.016), (0.3, 0.016), (0.9, 0.010), (1, -0.012))]
    o = [sg_grid(T + "sash", rows, mat, closed=True, hint=lambda p: p - _sV((0, SG_YC, p.z)))]
    if cord:
        o.append(sg_sweep(T + "cord", [p + out_(p) * 0.020 for p in base] + [base[0] + out_(base[0]) * 0.020], 0.011, cord, 6, up=lambda p: out_(p), cap=False))
        o.append(sg_ball(T + "knot", base[0] + out_(base[0]) * 0.030, 0.026, cord, 8, 5, (1.3, 1, 1)))
    return [_civ_skinw(q) for q in o]


def sg_beads(T, big, small, n=15, r=0.021, low=1.225, off=0.052):
    """A loop of prayer beads round the neck and down to the breast, strung on a cord so nothing floats."""
    V, hy = _sV, SG_HC.y
    half = [V((0, hy + 0.112, 1.520)), V((0.080, hy + 0.076, 1.515)), V((0.108, hy, 1.500)), V((0.098, hy - 0.080, 1.455)), sg_trunk(_sR(24), 1.36, off)[0], sg_trunk(_sR(13), 1.27, off)[0], sg_trunk(0, low, off)[0]]
    path = sg_curve(half, 10)
    path = path + [V((-p.x, p.y, p.z)) for p in path[-2::-1]]
    o = [sg_sweep(T + "string", path, 0.007, "shadow", 5, cap=False)]
    at = np.cumsum([0] + [(b - a).length for a, b in zip(path, path[1:])])
    for k in range(n):
        s_ = at[-1] * (k + 0.5) / n
        j = min(int(np.searchsorted(at, s_)) - 1, len(path) - 2)
        p = path[j].lerp(path[j + 1], (s_ - at[j]) / (at[j + 1] - at[j]))
        mid = k == n // 2
        o.append(sg_ball(T + f"bead{k}", p, r * (1.5 if mid else 1), big if mid else small, 8, 5))
    return [_civ_skinw(q) for q in o]


# ================================================================ weapons: grip at the origin, blade along +Z here (+Y in the file)
def sg_blade(name, z0, L, w, curve, main="steel", edge="cloth_bone", spine="iron_dark", thick=0.0065, tip=0.10, n=9, widen=0.0):
    """A curved single-edged blade: spine, ridge and a pale tempered edge. The edge looks to -Y here (+Z in the file)."""
    rows = []
    for i in range(n + 1):
        t = i / n
        ww = w * (1 + widen * _sm.sin(_sm.pi * min(t * 1.1, 1)))
        k = 1.0
        s_ = t * L
        cy_ = curve * t * t
        if s_ > L - tip:  # the point sweeps back to the spine
            k = max(1 - ((s_ - (L - tip)) / tip) ** 1.6, 0.02)
        sp = cy_ + ww * .5
        th = thick * (0.55 + 0.45 * k) * (1 - .25 * t)
        rows.append([_sV((x * th, sp - ww * q * k, z0 + s_)) for x, q in ((.75, 0), (1.0, .34), (.62, .70), (0, 1.0), (-.62, .70), (-1.0, .34), (-.75, 0))])
    c = sum(rows[-1], _sV()) / 7
    rows.append([c + _sV((0, 0, .004))] * 7)
    rows.insert(0, [sum(rows[0], _sV()) / 7] * 7)
    return sg_grid(name, rows, lambda r, c_: main if r > n - 2 else spine if c_ == 6 else edge if c_ in (2, 3) else main, closed=True,
                   hint=lambda p: _sV((p.x * 30, 0, 0)) if abs(p.x) > .0004 else _sV((0, p.y - curve * min(max((p.z - z0) / L, 0), 1) ** 2, 0)))


def sg_grip(T, za, zb, r, wrap, cord, trim, turns=6, guard=None, oval=1.25):
    """A wrapped handle from za to zb: crossed cord as raised diagonal bands, a pommel cap, and a round guard of radius `guard`."""
    ax = lambda z: _sV((0, 0, z))
    out = [sg_sweep(T + "grip", [ax(za), ax((za + zb) / 2), ax(zb)], [r, r * .94, r], wrap, 8, up=_sV((0, 1, 0)), flat=oval)]
    for sg in (1, -1):
        n = turns * 6
        out.append(sg_sweep(T + f"cord{sg}", [_sV((sg * _sm.sin(2 * _sm.pi * turns * .5 * i / n) * r * 1.02, _sm.cos(2 * _sm.pi * turns * .5 * i / n) * r * 1.02 * oval, za + .01 + (zb - za - .02) * i / n))
                                              for i in range(n + 1)], .0055, cord, 4, up=lambda p: _sV((p.x, p.y, 0)), cap=False))
    out.append(sg_sweep(T + "cap", [ax(za - .022), ax(za - .016), ax(za + .010), ax(za + .014)], [r * .75, r * 1.18, r * 1.2, r], trim, 8, up=_sV((0, 1, 0)), flat=oval))
    if guard:
        out.append(sg_sweep(T + "guard", [ax(zb - .003), ax(zb), ax(zb + .010), ax(zb + .013)], [guard * .86, guard, guard, guard * .86], trim, 14, up=_sV((0, 1, 0)), flat=1.12))
        out.append(sg_sweep(T + "collar", [ax(zb + .010), ax(zb + .040)], [r * .92, r * .80], "iron_grey", 8, up=_sV((0, 1, 0)), flat=oval))
    return out


def sg_band(name, z, r, h, mat, seg=10):
    ax = lambda q: _sV((0, 0, z + q))
    return sg_sweep(name, [ax(-h), ax(-h * .6), ax(h * .6), ax(h)], [r * .75, r, r, r * .75], mat, seg, up=_sV((0, 1, 0)))


# ================================================================ handing over
def sg_plain(fname, objs, paint=None):
    """Write the objects as one plain GLB: no bones, no weights, no build shapes, in the T-pose, one flat colour each."""
    dst = os.environ.get("SG_PLAIN")
    if not dst:
        return
    if SG_LOW:
        objs = [o for o in objs if not o.get("trifle")]
        fname += "_low"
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


# ================================================================ things that are built: timbers, turned stone, sheets of paper
def sg_solid(o):
    """Weld, close and turn a mesh's faces outward."""
    b = _sbm.new(); b.from_mesh(o.data)
    _sbm.ops.remove_doubles(b, verts=b.verts[:], dist=1e-5)
    if any(e.is_boundary for e in b.edges):
        _sbm.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary], sides=0)
    _sbm.ops.recalc_face_normals(b, faces=b.faces[:])
    if b.calc_volume(signed=True) < 0:
        _sbm.ops.reverse_faces(b, faces=b.faces[:])
    b.to_mesh(o.data); b.free()
    return o


def sg_beam(name, path, w, h, mat, up=(0, 0, 1), bev=0.012, end=None, cut=True):
    """A squared timber with soft edges along a path. w: half-width across, h: half-height along `up`; numbers or one a point. end: colour of its cut ends.
    bev=0 is a plain four-sided bar (12 triangles), cut=False leaves the ends unbevelled (28)."""
    path = [_sV(p) for p in path]
    n = len(path)
    bev = 0 if SG_LOW else bev
    ww = w if isinstance(w, (list, tuple)) else [w] * n
    hh = h if isinstance(h, (list, tuple)) else [h] * n

    def ring(i, along=0.0, inset=0.0):
        t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        u = _sV(up); u = (u - t * u.dot(t)).normalized()
        s = t.cross(u)
        a, b = max(ww[i] - inset, .0005), max(hh[i] - inset, .0005)
        k = min(bev, a * .6, b * .6)
        c = path[i] + t * along
        if not bev:
            return [c - s * a - u * b, c - s * a + u * b, c + s * a + u * b, c + s * a - u * b]
        return [c + s * x + u * y for x, y in ((-a, -b + k), (-a, b - k), (-a + k, b), (a - k, b), (a, b - k), (a, -b + k), (a - k, -b), (-a + k, -b))]
    if not bev or not cut:
        return sg_trifle(sg_solid(sg_grid(name, [ring(i) for i in range(n)], mat, closed=True, hint=None)), max(max(ww), max(hh)) < .042)
    rows = [[path[0]] * 8, ring(0, 0, bev)] + [ring(i, bev if i == 0 else -bev if i == n - 1 else 0) for i in range(n)] + [ring(n - 1, 0, bev), [path[-1]] * 8]
    k = len(rows)
    return sg_solid(sg_grid(name, rows, lambda r, c: end if end and r in (0, k - 2) else mat, closed=True, hint=None))


def sg_turned(name, c, prof, mat, seg=12, sq=0.0, turn=0.0):
    """A turned shape on a standing axis at c: prof [(z, r)] from the bottom up. sq=1 makes it four-sided with soft corners. mat(r, c) or a name."""
    c = _sV(c)
    if SG_LOW:
        seg = 8 if seg == 8 or max(r for _, r in prof) > .5 else 6
    rows = []
    for z, r in prof:
        row = []
        for j in range(seg):
            a = 2 * _sm.pi * (j + .5) / seg + turn
            k = 1.0
            if sq:
                q = max(abs(_sm.sin(a - turn)), abs(_sm.cos(a - turn)))
                k = 1 + sq * (min(1 / q, 1.27) - 1)
            row.append(c + _sV((_sm.sin(a) * r * k, _sm.cos(a) * r * k, z)))
        rows.append(row)
    return sg_solid(sg_grid(name, rows, mat, closed=True, hint=None))


def sg_gable_roof(name, w, d, z0, rise, over=0.45, tile="cloth_slate", under="robe_charcoal", trim="iron_black", step=0.62, lift=0.16, x0=0.0, y0=0.0, ends=0.40, thick=0.16, groove="cloth_navy"):
    """A tiled roof with a curved fall and lifted corners, ridge along x, over walls w x d whose tops are at z0. Returns [skin, ridge, ridge ends]; its
    fall is roof_z(y) = z0 + rise * (1 - s) ** 1.25 for s = |y| / (d/2 + over) (sg_roof_z)."""
    hw, hd = w / 2 + ends, d / 2 + over
    n = max(4, int(round(2 * hw / step)))
    xs = []
    for i in range(n):
        a = -hw + 2 * hw * i / n
        p = 2 * hw / n
        xs += [(a + p * .07, 0.0), (a + p * .17, .06), (a + p * .83, .06), (a + p * .93, 0.0)]
    xs = [(-hw, .055)] + xs[2:-2] + [(hw, .055)]
    ss = (1.0, .70, .35, .03)

    def z_(s, x):
        return z0 + rise * (1 - s) ** 1.25 - rise * .04 * s + lift * abs(x / hw) ** 5 * (.35 + .65 * s)
    if SG_LOW:  # a sheet of tiles drawn by colour alone, over a plain board
        n = max(3, int(round(2 * hw / step / 1.6)))
        xs = [-hw] + [x for i in range(1, n) for x in (-hw + 2 * hw * i / n - .05, -hw + 2 * hw * i / n + .05)] + [hw]
        ss = (1.0, .5, .03)
        sheet = [[_sV((x + x0, y0 + sy * hd * s, z_(s, x) + .03)) for sy, q in ((-1, ss), (1, ss[::-1])) for s in q] for x in xs]
        top = sg_grid(name, sheet, lambda r, c: groove if r % 2 else tile, hint=lambda p: _sV((0, 0, 1)))
        board = [[_sV((x + x0, y0 + sy * hd * s, z_(s, x) + e)) for sy, s, e in ((-1, 1, 0), (-1, .5, -.09), (-1, .03, -.09), (1, .03, -.09), (1, .5, -.09), (1, 1, 0), (1, 1, -thick), (1, .5, -thick), (1, .03, -thick), (-1, .03, -thick), (-1, .5, -thick), (-1, 1, -thick))] for x in ([-hw, hw] if not lift else [hw * q for q in (-1, -.87, -.7, -.4, .4, .7, .87, 1)])]
        for i in (0, len(board)):  # the ends close on the middle of the board
            q = board[min(i, len(board) - 1)]
            board.insert(i, [(q[k] + q[11 - k]) / 2 for k in range(12)])
        return [top, sg_solid(sg_grid(name + "_board", board, under, closed=True, hint=None)),
                sg_beam(name + "_ridge", [(x0 + x, y0, z_(0, x) + .02 - rise * .02) for x in (-hw - .04, -hw * .7, hw * .7, hw + .04)], .15, .15 + rise * .035, trim),
                *[sg_ball(name + f"_end{sg}", _sV((x0 + sg * (hw + .02), y0, z_(0, hw) + .15)), .20, trim, 6, 4, (.7, 1, 1.15)) for sg in (1, -1)]]
    rows = []
    for x, e in xs:
        r = [_sV((x + x0, y0 - hd * s, z_(s, x) + e)) for s in ss] + [_sV((x + x0, y0 + hd * s, z_(s, x) + e)) for s in ss[::-1]]
        r += [_sV((x + x0, y0 + hd * s, z_(s, x) - thick)) for s in ss] + [_sV((x + x0, y0 - hd * s, z_(s, x) - thick)) for s in ss[::-1]]
        rows.append(r)
    for i, x in ((0, -hw), (len(rows), hw)):  # the two ends close on the middle of the board
        r = [_sV((x + x0, y0 + sy * hd * s, z_(s, x) - thick / 2)) for sy, q in ((-1, ss), (1, ss[::-1]), (1, ss), (-1, ss[::-1])) for s in q]
        rows.insert(i, r)
    m = len(rows[0])
    skin = sg_solid(sg_grid(name, rows, lambda r, c: under if r in (0, len(rows) - 2) else (groove if (r - 1) % 4 == 2 else tile) if c < 7 else trim if c in (7, 15) else under, closed=True, hint=None))
    out = [skin, sg_beam(name + "_ridge", [(x0 + x, y0, z_(0, x) + .02 - rise * .02) for x in (-hw - .04, -hw * .82, -hw * .5, 0, hw * .5, hw * .82, hw + .04)], .15, .15 + rise * .035, trim, bev=.04)]
    for sg in (1, -1):
        out.append(sg_ball(name + f"_end{sg}", _sV((x0 + sg * (hw + .02), y0, z_(0, hw) + .15)), .20, trim, 9, 6, (.7, 1, 1.15)))
    return out


def sg_roof_z(y, d, z0, rise, over=0.45):
    s = min(abs(y) / (d / 2 + over), 1)
    return z0 + rise * (1 - s) ** 1.25 - rise * .04 * s


# ================================================================ ruins: a built thing broken off at a height, and its rubble
def sg_slice(o, co, no, cut):
    """Keeps what lies behind the plane and closes the cut in the colour `cut`. Returns False if nothing is left."""
    b = _sbm.new(); b.from_mesh(o.data)
    r = _sbm.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], dist=1e-5, plane_co=co, plane_no=no, clear_outer=True)
    if not b.faces:
        b.free()
        return False
    ed = [e for e in r["geom_cut"] if isinstance(e, _sbm.types.BMEdge) and e.is_valid]
    if ed:
        if cut not in [m.name for m in o.data.materials]:
            civ_mat(cut) if cut not in MAT else None
            o.data.materials.append(MAT[cut])
        ix = [m.name for m in o.data.materials].index(cut)
        for f in _sbm.ops.holes_fill(b, edges=ed, sides=0)["faces"]:
            f.material_index = ix; f.smooth = False
    b.to_mesh(o.data); b.free()
    return True


def sg_break(objs, top, cut, rnd, chunk=0.8, lean=0.4):
    """Copies of objs broken off at the height top(x): long ones in lengths, each with its own slanting break. cut: colour of the broken faces."""
    out = []
    for o in objs:
        co = np.array([v.co[:] for v in o.data.vertices])
        lo, hi = co.min(0), co.max(0)
        tops = [top(x) for x in np.linspace(lo[0], hi[0], 9)]
        c_ = o.copy(); c_.data = o.data.copy(); sc.collection.objects.link(c_)
        if hi[2] <= min(tops) - .02:
            out.append(c_); continue
        n = max(1, int(round((hi[0] - lo[0]) / chunk))) if hi[0] - lo[0] > 1.4 else 1
        es = [lo[0] + (hi[0] - lo[0]) * (i + (rnd.uniform(-.18, .18) if 0 < i < n else 0)) / n for i in range(n + 1)]
        # lengths that stay whole are kept in one
        runs = []
        for a, b_ in zip(es, es[1:]):
            t = top((a + b_) / 2)
            k = "all" if hi[2] <= t - .02 else "none" if lo[2] >= t - .06 else "cut"
            if runs and runs[-1][2] == k and k != "cut":
                runs[-1][1] = b_
            else:
                runs.append([a, b_, k, t])
        for a, b_, k, t in runs:
            if k == "none":
                continue
            p = c_.copy(); p.data = c_.data.copy(); sc.collection.objects.link(p)
            ok = (a <= lo[0] + 1e-4 or sg_slice(p, _sV((a, 0, 0)), _sV((-1, 0, rnd.uniform(-.25, .25))).normalized(), cut)) and (b_ >= hi[0] - 1e-4 or sg_slice(p, _sV((b_, 0, 0)), _sV((1, 0, rnd.uniform(-.25, .25))).normalized(), cut))
            if ok and k == "cut":
                ok = sg_slice(p, _sV(((a + b_) / 2, (lo[1] + hi[1]) / 2, t + rnd.uniform(-.10, .10))), _sV((rnd.uniform(-lean, lean), rnd.uniform(-.2, .2), 1)).normalized(), cut)
            if ok and len(p.data.polygons):
                out.append(p)
    return out


def sg_rubble(T, rnd, n, kinds, x=1.7, y=(0.45, 1.05), size=1.0):
    """n fallen bits either side of an edge along x, none above knee height. kinds: [(mat, half length, half width, half height)]"""
    out = []
    for i in range(n):
        m, L, w, h = kinds[i % len(kinds)]
        k = rnd.uniform(.75, 1.15) * size
        a = rnd.uniform(0, _sm.pi)
        c = _sV((rnd.uniform(-x, x), rnd.uniform(*y) * (1 if i % 2 else -1), h * k * .7))
        d = _sV((_sm.cos(a), _sm.sin(a), rnd.uniform(-.12, .12))) * L * k
        out.append(sg_beam(f"{T}rub{i}", [c - d, c + d], w * k, h * k, m, up=(rnd.uniform(-.3, .3), rnd.uniform(-.3, .3), 1), bev=.03, cut=False))
    return out


def sg_ruins(name, objs, high, cut, kinds, gate=False, rubble=(4, 7, 11)):
    """name_hurt (about five sixths of its height left), name_broken (about half) and name_down (a heap to step over)."""
    rnd = __import__("random").Random(sum(map(ord, name)))
    for tag, h_, bite, n in (("hurt", .86, .60, rubble[0]), ("broken", .54, .34, rubble[1]), ("down", 0, 0, rubble[2])):
        s = rnd.choice((-1, 1))
        if tag == "down":
            top = lambda x: .22 + .12 * _sm.sin(5 * x + s)
        elif gate:
            top = lambda x: -9 if abs(x) < 1.15 else high * (h_ if x * s > 0 else (h_ + bite) / 2)
        else:
            top = lambda x: high * (h_ - (h_ - bite) * sg_bump(x, s * .7, .8)) + .05 * _sm.sin(9 * x)
        o = sg_break(objs, top, cut, rnd)
        o += sg_rubble(name + tag, rnd, n, kinds, x=2.2 if gate else 1.7, y=(.55, 1.1), size=1.0)
        if gate:  # nothing lies in the way through
            o = [q for q in o if "rub" not in q.name or abs(np.mean([v.co.x for v in q.data.vertices])) > 1.0 or tag == "down"]
        sg_plain(f"{name}_{tag}", o)


def sg_builder(T):
    """The house builder of village_pieces.py for other files: House, beam, turned, ball, lantern and the colour names."""
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    WALL, TIM, TILE, TRIM, GRIT, SLATE, WOOD, RED, GLOW, BRASS, ROPE, PINE, INDIGO, INK = ("cloth_bone", "robe_charcoal", "cloth_slate", "iron_black", "iron_grey", "iron_dark", "leather", "blood_dark", "ember", "steel", "bone_ivory", "verdigris", "cloth_navy", "shadow")
    UY = V((0, 1, 0))
    k_ = [0]

    def nm():
        k_[0] += 1
        return f"{T}{k_[0]}"

    def beam(path, w, h, mat, **k):
        """Small bars are plain, bigger timbers have soft long edges, and only big stones get soft ends too."""
        a, b = (max(q) if isinstance(q, (list, tuple)) else q for q in (w, h))
        if max(a, b) < .062 or min(a, b) < .03:
            k["bev"] = 0
        elif min(a, b) < .2:
            k["cut"] = False
        return sg_beam(nm(), path, w, h, mat, **k)

    turned = lambda c, prof, mat, seg=12, **k: sg_turned(nm(), c, prof, mat, seg, **k)
    ball = lambda p, r, mat, a=9, b=6, s=(1, 1, 1): sg_ball(nm(), V(p), r, mat, a, b, s)

    class House:
        """A timber-framed box w x d with walls from z0 to h; each face is drawn from the front: u to the right, z up."""

        def __init__(self, w, d, h, z0=0.0, y0=0.0, x0=0.0):
            self.w, self.d, self.h, self.z0, self.x0, self.y0, self.o = w, d, h, z0, x0, y0, []

        def at(self, f, u, z, out=0.0):
            w, d = self.w / 2 + out, self.d / 2 + out
            p = [(u, -d), (w, u), (-u, d), (-w, -u)][f]
            return V((self.x0 + p[0], self.y0 + p[1], z))

        def out(self, f):
            return V([(0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0)][f])

        def half(self, f):
            return (self.w if f % 2 == 0 else self.d) / 2

        def walls(self, mat):
            self.o.append(beam([(self.x0 - self.w / 2, self.y0, (self.z0 + self.h) / 2), (self.x0 + self.w / 2, self.y0, (self.z0 + self.h) / 2)], self.d / 2, (self.h - self.z0) / 2, mat, bev=.02))

        def rail(self, f, z, h=.09, out=.04, mat=TIM, a=None, b=None):
            q = self.half(f) + .05
            self.o.append(beam([self.at(f, -q if a is None else a, z, out), self.at(f, q if b is None else b, z, out)], .07, h, mat, bev=.018))

        def post(self, f, u, a, b, w=.10, out=.04, mat=TIM):
            self.o.append(beam([self.at(f, u, a, out), self.at(f, u, b, out)], w, .075, mat, up=self.out(f), bev=.018))

        def window(self, f, u, z, w, h, n=3, m=2, sill=TIM):
            self.o.append(beam([self.at(f, u - w / 2, z, .03), self.at(f, u + w / 2, z, .03)], .035, h / 2, GLOW, bev=.004))
            for i in range(n + 1):
                q = u - w / 2 + w * i / n
                self.o.append(beam([self.at(f, q, z - h / 2, .07), self.at(f, q, z + h / 2, .07)], .045 if i in (0, n) else .022, .035, TIM, up=self.out(f), bev=.006))
            for i in range(1, m):
                self.o.append(beam([self.at(f, u - w / 2, z - h / 2 + h * i / m, .07), self.at(f, u + w / 2, z - h / 2 + h * i / m, .07)], .03, .022, TIM, bev=.006))
            for s, k in ((1, .055), (-1, .07)):
                self.o.append(beam([self.at(f, u - w / 2 - .10, z + s * h / 2, .08), self.at(f, u + w / 2 + .10, z + s * h / 2, .08)], .07 if s > 0 else .11, k, sill if s < 0 else TIM, bev=.014))

        def door(self, f, u, w, h, z=None):
            z = self.z0 if z is None else z
            self.o.append(beam([self.at(f, u, z, .0), self.at(f, u, z + h, .0)], w / 2, .05, INK, up=self.out(f), bev=.005))
            for s in (1, -1):
                self.post(f, u + s * (w / 2 + .06), z, z + h + .06, .08, .06)
            self.o.append(beam([self.at(f, u - w / 2 - .26, z + h + .09, .07), self.at(f, u + w / 2 + .26, z + h + .09, .07)], .10, .09, TIM, bev=.02))

        def curtain(self, f, u, w, z, h, n, mats):
            for i in range(n):
                q = u - w / 2 + w * (i + .5) / n
                b = V(self.out(f)) * .02
                self.o.append(beam([self.at(f, q, z, .13), self.at(f, q, z - h * .5, .14) + b, self.at(f, q, z - h * (1 if i % 2 else .92), .13)], w / n * .46, .016, mats[i % len(mats)], up=self.out(f), bev=.006))

        def gables(self, rise, over, mat, ridge=True):
            """The two end walls up under the roof."""
            for s in (1, -1):
                x = self.x0 + s * (self.w / 2 - .10)
                ys = [self.d / 2 * q for q in (-1, -.7, -.4, -.15, 0, .15, .4, .7, 1)]
                top = [max(sg_roof_z(y, self.d, self.h, rise, over) - (.24 if SG_LOW else .10), self.h - .02) for y in ys]
                rows = [[V((x + e, self.y0 + y, self.h - .05)) for y in ys] + [V((x + e, self.y0 + y, t)) for y, t in zip(ys[::-1], top[::-1])] for e in (-.10, .10)]
                self.o.append(sg_solid(sg_grid(nm(), rows, mat, closed=True, hint=None)))
                xx = self.x0 + s * (self.w / 2 + .05)
                self.o.append(beam([(xx, self.y0, self.h), (xx, self.y0, sg_roof_z(0, self.d, self.h, rise, over) - .15)], .075, .06, TIM, up=(1, 0, 0), bev=.015))
                self.o.append(beam([(xx, self.y0 - self.d * .27, self.h + rise * .30), (xx, self.y0 + self.d * .27, self.h + rise * .30)], .06, .07, TIM, bev=.015))

        def roof(self, rise, over=.45, wall=WALL, **k):
            self.gables(rise, over, wall)
            self.o += sg_gable_roof(nm(), self.w, self.d, self.h, rise, over, TILE, TIM, TRIM, x0=self.x0, y0=self.y0, **k)

    def lantern(p, k=1.0, mat=RED, cord=.25):
        p = V(p)
        return [turned(p, [(-.26 * k, .08 * k), (-.24 * k, .13 * k), (-.12 * k, .195 * k), (.12 * k, .195 * k), (.24 * k, .13 * k), (.26 * k, .08 * k)], mat, 10),
                turned(p, [(-.30 * k, .06 * k), (-.29 * k, .10 * k), (-.24 * k, .10 * k), (-.23 * k, .06 * k)], TIM, 10), turned(p, [(.23 * k, .06 * k), (.24 * k, .10 * k), (.29 * k, .10 * k), (.30 * k, .06 * k)], TIM, 10),
                sg_sweep(nm(), [p + V((0, 0, .28 * k)), p + V((0, 0, .28 * k + cord))], .014, TIM, 5)]
    return __import__("types").SimpleNamespace(**{k: v for k, v in locals().items()})
