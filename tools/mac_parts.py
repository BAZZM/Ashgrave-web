#!/usr/bin/env python3
"""Mac, the boss with the glasses and the moustache: his head, jacket, undershirt and sash (models/mod_*_mac*.glb), his rolled
newspaper (models/wpn_newspaper.glb), the plane he turns into (wpn_snot_rocket.glb) and his rows in models/mod_manifest.json and models/weapons.json.

Everything is made here from numbers. A solid (head_sdf, hair_sdf) says where the surface is; face features are flat
shapes drawn from the front and laid on it, so each is one clean colour with no picture behind it.

What changes from round to round (game/scripts/mac_look.gd) hangs on bones of its own, children of the body's: the glasses
on mac_specs, the moustache on mac_tache, the curled one on mac_curl, the jacket on mac_j_<bone>. The figure stays one joined
mesh, and a bone made tiny puts its part away.

Run it, then `node tools/low_figures.mjs`. Needs Blender's Python module (pip install bpy) and NumPy."""
import json
import struct
from pathlib import Path
import bpy  # noqa: F401  (brings mathutils)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt
import numpy as np
import tailor_modular as tm

LENDER = "torso_tg_gravecage"  # lends the plain skeleton
SKIN = "E2AC88"
COL = dict(skin_mac="E2AC88", stubble="C2967E", blush="E09C7E", crease="8A4F3E", lens_tint="F0C9B0", eye_white="FBF8F0", iris="6B4226",
           ink="14131C", tooth="FFFCF2", tooth_line="C9C2B4", gum="7A2430", lip="C4705F", hair_mac="38241B", hair_hi="5E3E2C", tache="2C1B14",
           tache_hi="543626", glass_rim="191821", rim_hi="6E7A96", glint="F4FBFF", lens_sky="A9C6DE", jade_glow="3FE0B0", coat_white="F1EFE8", coat_navy="27325A",
           coat_face="27325A", coat_line="C9CCD4", tee="FFFDF6", zip="8C95A8", sash="27325A", sash_fold="3D4C80", shell_rim="9A5A24", shell_hi="F0B866", tape="F4EFE2", paper="EFE7D2", print_="4A4B58", string="D23A2A",
           hull_green="1E7A46", hull_deep="135233", hull_yellow="F6CC1E", hull_cream="F1E9CF", pane="1B2538", metal="B4BDCB", metal_deep="454C5E", fan="D7DEE8", snot="9BE23C")
# Drawn without an ink line of their own (mj_figure.gd _cel_mats, "fine_"): the line is as thick as a spectacle frame.
FINE = set("stubble blush crease lens_tint eye_white iris ink tooth gum lip tooth_line glass_rim rim_hi glint lens_sky shell_rim shell_hi tape coat_face coat_line zip sash_fold tache tache_hi hair_hi jade_glow snot pane fan".split())
C = np.array([0, 1.70, 0.0])  # the middle of the head


# ------------------------------------------------------------------ solids

def ell(p, c, r):
    q = (p-c)/r
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q/np.asarray(r), axis=-1)
    return k0*(k0-1)/np.maximum(k1, 1e-9)


def cap(p, a, b, ra, rb):
    a, b = np.array(a), np.array(b)
    t = np.clip(((p-a) @ (b-a))/((b-a) @ (b-a)), 0, 1)
    return np.linalg.norm(p-a-t[..., None]*(b-a), axis=-1)-(ra+(rb-ra)*t)


def mix(a, b, k):
    h = np.clip(.5+.5*(b-a)/k, 0, 1)
    return b*(1-h)+a*h-k*h*(1-h)


def head_sdf(p):
    d = ell(p, (0, 1.752, -.014), (.099, .108, .122))
    d = mix(d, ell(p, (0, 1.655, .012), (.085, .098, .090)), .035)
    d = mix(d, ell(p, (0, 1.574, .062), (.044, .032, .034)), .035)  # chin
    for s in (-1, 1):
        d = mix(d, ell(p, (s*.050, 1.668, .058), (.036, .034, .038)), .02)  # the cheeks a grin pushes up
        d = mix(d, cap(p, (s*.018, 1.745, .096), (s*.064, 1.744, .070), .014, .012), .02)  # brow
        d = -mix(-d, ell(p, (s*.040, 1.712, .128), (.032, .024, .022)), .014)  # eye socket
    d = mix(d, cap(p, (0, 1.735, .100), (0, 1.682, .124), .010, .015), .016)
    d = mix(d, ell(p, (0, 1.677, .130), (.019, .016, .019)), .010)
    for s in (-1, 1):
        d = mix(d, ell(p, (s*.018, 1.672, .113), (.012, .011, .014)), .008)
    return d


def hair_sdf(p):
    d = ell(p, (0, 1.752, -.016), (.106, .116, .130))
    d = mix(d, ell(p, (-.004, 1.808, .008), (.102, .070, .112)), .03)
    d = mix(d, ell(p, (-.012, 1.832, .062), (.080, .045, .052)), .035)
    return d


def trace(sdf, o, d, far=.5):
    """The first point of the solid along each ray, coming from outside."""
    t = np.zeros(len(o))
    for _ in range(90):
        t = np.minimum(t+sdf(o+d*t[:, None])*.8, far)
    return o+d*t[:, None]


def grad(sdf, p):
    e = .0015
    g = np.stack([sdf(p+np.eye(3)[i]*e)-sdf(p-np.eye(3)[i]*e) for i in range(3)], -1)
    return g/np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]


def front(xy, sdf=head_sdf):
    xy = np.asarray(xy, float)
    o = np.column_stack([xy, np.full(len(xy), .35)])
    return trace(sdf, o, np.tile([0, 0, -1.], (len(xy), 1)))


def radial(dirs, sdf):
    dirs = dirs/np.linalg.norm(dirs, axis=1)[:, None]
    return trace(sdf, C+dirs*.4, -dirs)


# ------------------------------------------------------------------ flat shapes

def spline(pts, n=8, closed=False):
    """A smooth line through the points (Catmull-Rom)."""
    p = np.asarray(pts, float)
    m = len(p)
    out = []
    for i in range(m if closed else m-1):
        g = [p[(i+k) % m] if closed else p[min(max(i+k, 0), m-1)] for k in (-1, 0, 1, 2)]
        for t in np.arange(n)/n:
            out.append(.5*(2*g[1]+(g[2]-g[0])*t+(2*g[0]-5*g[1]+4*g[2]-g[3])*t*t+(3*g[1]-g[0]-3*g[2]+g[3])*t**3))
    return np.array(out if closed else out+[p[-1]])


def inside(poly, q):
    x, y = q[:, 0], q[:, 1]
    hit = np.zeros(len(q), bool)
    for a, b in zip(poly, np.roll(poly, -1, 0)):
        c = (a[1] > y) != (b[1] > y)
        with np.errstate(divide="ignore", invalid="ignore"):
            hit ^= c & (x < (b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0])
    return hit


def hexes(lo, hi, step):
    ys = np.arange(lo[1], hi[1]+step, step*.866)
    return np.concatenate([np.column_stack([np.arange(lo[0]+(i % 2)*step/2, hi[0]+step, step), np.full(len(np.arange(lo[0]+(i % 2)*step/2, hi[0]+step, step)), y)])
                           for i, y in enumerate(ys)])


def fill(poly, step, extra=None):
    """(points, triangles) of a flat shape; the outline is kept."""
    poly = np.asarray(poly, float)
    q = hexes(poly.min(0), poly.max(0), step) if extra is None else extra
    near = np.min(np.linalg.norm(q[:, None]-poly[None], axis=2), axis=1) if len(q) else np.zeros(0)
    q = q[inside(poly, q) & (near > step*.45)] if len(q) else q
    pts = np.concatenate([poly, q]) if len(q) else poly
    n = len(poly)
    got = delaunay_2d_cdt([Vector(p) for p in pts], [(i, (i+1) % n) for i in range(n)], [], 0, 1e-7)
    v = np.array([tuple(p) for p in got[0]])
    t = np.array([f for f in got[2]])
    t = t[inside(poly, v[t].mean(1))]
    return v, t


def stroke(path, wide):
    """The outline of a brush stroke along a path: `wide` is its half width at evenly spaced places."""
    p = np.asarray(path, float)
    s = np.linspace(0, 1, len(p))
    w = np.interp(s, np.linspace(0, 1, len(wide)), wide)
    d = np.gradient(p, axis=0)
    n = np.column_stack([-d[:, 1], d[:, 0]])/np.linalg.norm(d, axis=1)[:, None]
    return np.concatenate([p+n*w[:, None], (p-n*w[:, None])[::-1]])


# ------------------------------------------------------------------ pieces

class Body:
    """The body: its points, bones by name and build shapes."""
    def __init__(self):
        p = tm.Part("body")
        self.names = [p.g["nodes"][j]["name"] for j in p.g["skins"][0]["joints"]]
        got = [[p.array(q["attributes"][k]).astype(float) for q in p.parts] for k in ("POSITION", "JOINTS_0", "WEIGHTS_0")]
        self.pos, j, w = map(np.concatenate, got)
        self.sh = np.concatenate([np.stack([tm.deltas(p, t["POSITION"]) for t in q["targets"]], axis=1) for q in p.parts])
        self.full = np.zeros((len(self.pos), len(self.names)))
        for k in range(4):
            np.add.at(self.full, (np.arange(len(self.pos)), j[:, k].astype(int)), w[:, k])
        base, tris = 0, []
        for q in p.parts:
            tris.append(p.array(q["indices"]).reshape(-1, 3).astype(int)+base)
            base += len(p.array(q["attributes"]["POSITION"]))
        self.tris = np.concatenate(tris)

    def near(self, pts, k=16, wide=.03, but=()):
        """Bones and shapes of the skin round each point, evenly blended."""
        ok = np.ones(len(self.pos), bool)
        for b in but:
            ok &= self.full[:, self.names.index(b)] < .5
        at, full, sh = self.pos[ok], self.full[ok], self.sh[ok]
        w, s = np.zeros((len(pts), len(self.names))), np.zeros((len(pts), 6, 3))
        for i, p in enumerate(pts):
            d = np.linalg.norm(at-p, axis=1)
            q = np.argpartition(d, k)[:k]
            f = np.exp(-((d[q]-d[q].min())/wide)**2)
            f /= f.sum()
            w[i], s[i] = f @ full[q], np.tensordot(f, sh[q], axes=1)
        return w, s


class Piece:
    def __init__(self, names):
        self.names, self.got, self.more = list(names), {}, []

    def bone(self, name, parent):
        """A bone of the piece's own that sits where its parent does."""
        if name not in self.names:
            self.names.append(name)
            self.more.append((name, parent))
        return self.names.index(name)

    def add(self, mat, pos, nor, tris, w, sh=None):
        """w: a bone's name, or weights for each point (columns as self.names; short rows are filled)."""
        pos, tris = np.asarray(pos, float), np.asarray(tris, int)
        if isinstance(w, str):
            i = self.names.index(w)
            w = np.zeros((len(pos), len(self.names)))
            w[:, i] = 1
        sh = np.zeros((len(pos), 6, 3)) if sh is None else sh
        # wind each triangle the way its normals look
        nor = np.asarray(nor, float)
        f = np.cross(pos[tris[:, 1]]-pos[tris[:, 0]], pos[tris[:, 2]]-pos[tris[:, 0]])
        bad = (f*nor[tris].sum(1)).sum(1) < 0
        tris = np.where(bad[:, None], tris[:, ::-1], tris)
        self.got.setdefault(mat, []).append((pos, nor, tris, w, sh))

    def save(self, name):
        part = tm.Part(LENDER)
        g, skin = part.g, part.g["skins"][0]
        have = [g["nodes"][j]["name"] for j in skin["joints"]]
        ibm = part.array(skin["inverseBindMatrices"]).astype(np.float32).copy()
        for n, parent in self.more:
            i = have.index(parent)
            g["nodes"][skin["joints"][i]].setdefault("children", []).append(len(g["nodes"]))
            skin["joints"].append(len(g["nodes"]))
            g["nodes"].append(dict(name=n, scale=[.001]*3) if n in ("mac_curl", "mac_lens") else dict(name=n))  # these wait, put away
            ibm = np.concatenate([ibm, ibm[i:i+1]])
            have.append(n)
        skin["inverseBindMatrices"] = part.push(ibm, 5126, "MAT4")
        col = [have.index(n) for n in self.names]
        part.parts.clear()
        part.mats.clear()
        total = 0
        for mat, bits in self.got.items():
            pos, nor, sh = (np.concatenate([b[i] for b in bits]) for i in (0, 1, 4))
            w = np.zeros((len(pos), len(have)))
            base, tris = 0, []
            for p, _, t, wt, _ in bits:
                w[base:base+len(p), col[:wt.shape[1]]] = wt
                tris.append(t+base)
                base += len(p)
            tris = np.concatenate(tris)
            total += len(tris)
            order = np.argsort(-w, axis=1)[:, :4]
            wt = np.take_along_axis(w, order, axis=1)
            wt /= wt.sum(1)[:, None]
            order[wt == 0] = 0
            part.mats.append(tm.material(("fine_" if mat in FINE else "")+mat.rstrip("_"), COL[mat]))
            part.parts.append(dict(
                attributes=dict(POSITION=part.push(pos.astype(np.float32), 5126, "VEC3", True), NORMAL=part.push(nor, 5126, "VEC3"),
                                JOINTS_0=part.push(order, 5121, "VEC4"), WEIGHTS_0=part.push(wt, 5126, "VEC4")),
                material=len(part.mats)-1, indices=part.push(tris, 5123, "SCALAR"), extras={"round": 1},
                targets=[dict(POSITION=part.push(sh[:, m], 5126, "VEC3", True)) for m in range(6)]))
        part.save(name)
        print(f"{name}: {total} triangles, {len(tm.outputs[tm.ROOT/f'mod_{name}.glb'])} bytes")


def tube(path, r, n=8, flat=1.0, up=(0, 1, 0), ends=True, closed=False):
    """A tube along a path: r a radius, or one for each point; `flat` squashes it across `up`. (points, normals, triangles)"""
    p = np.asarray(path, float)
    r = np.broadcast_to(np.asarray(r, float), (len(p),))
    d = np.roll(p, -1, 0)-np.roll(p, 1, 0) if closed else np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    a = np.cross(np.broadcast_to(up, p.shape), d)
    a /= np.maximum(np.linalg.norm(a, axis=1), 1e-9)[:, None]
    b = np.cross(d, a)
    t = np.arange(n)/n*2*np.pi
    ring = np.cos(t)[None, :, None]*a[:, None]*flat+np.sin(t)[None, :, None]*b[:, None]
    nor = np.cos(t)[None, :, None]*a[:, None]/flat+np.sin(t)[None, :, None]*b[:, None]
    pos = (p[:, None]+ring*r[:, None, None]).reshape(-1, 3)
    nor = (nor/np.linalg.norm(nor, axis=2)[..., None]).reshape(-1, 3)
    m, tris = len(p), []
    for i in range(m if closed else m-1):
        j = (i+1) % m
        for k in range(n):
            q = (k+1) % n
            tris += [[i*n+k, j*n+k, j*n+q], [i*n+k, j*n+q, i*n+q]]
    if ends and not closed:
        for i, s in ((0, -1), (m-1, 1)):
            pos, nor = np.vstack([pos, p[i]]), np.vstack([nor, d[i]*s])
            tris += [[i*n+k, i*n+(k+1) % n, len(pos)-1] for k in range(n)]
    return pos, nor, np.array(tris)


# ------------------------------------------------------------------ the head

EYE = (.0405, 1.711)
LENS = (.0415, 1.706, .0345, .0320)  # middle, half width, half height
UP = np.array([-.25, .45, .86])  # what teeth and eyes face: always the lit tone


def lens_line(s, k=1.0, n=40):
    """The outline of a lens from the front, flatter at the top than below."""
    t = np.arange(n)/n*2*np.pi
    x, y = np.cos(t), np.sin(t)
    y = np.where(y > 0, np.abs(y)**.82*.90, y)
    x = np.sign(x)*np.abs(x)**.90
    return np.column_stack([s*(LENS[0]+x*LENS[2]*k), LENS[1]+y*LENS[3]*k])


def specs_z(x):
    x = np.abs(np.asarray(x))
    return .1290-.22*np.maximum(x-.006, 0)-2.6*x**2


def mirror(pts):
    return np.asarray(pts)*(-1, 1)


def skin(h, sdf=head_sdf, mat_="skin_mac"):
    """The face's skin and both ears."""
    # The skin: seen from the front as a disc, close points on the face and wide ones round the back.
    far = hexes((-2.3, -2.3), (2.3, 2.3), .24)
    close = hexes((-.95, -.95), (.95, .95), .098)
    ra, rb = np.linalg.norm(far, axis=1), np.linalg.norm(close, axis=1)
    pts = np.concatenate([far[(ra > .97) & (ra < 2.2)], close[rb < .92]])
    ring = np.arange(60)/60*2*np.pi
    v, t = fill(np.column_stack([np.cos(ring), np.sin(ring)])*2.3, .05, pts)
    a = np.linalg.norm(v, axis=1)
    d = np.column_stack([v[:, 0]*np.sinc(a/np.pi), v[:, 1]*np.sinc(a/np.pi), np.cos(a)])
    p = radial(d, sdf)
    keep = ~((p[t][:, :, 1].min(1) > 1.815) | ((p[t][:, :, 2].max(1) < -.03) & (p[t][:, :, 1].min(1) > 1.70)))
    t = t[keep]
    used, t = np.unique(t, return_inverse=True)
    p = p[used]
    h.add(mat_, p, grad(sdf, p), t.reshape(-1, 3), "head")
    # A neck of his own weight: the body's is too slim for this head.
    # Ears
    for s in (-1, 1):
        line = spline([(0, -.026), (.012, -.018), (.017, .004), (.015, .022), (.004, .030), (-.008, .022), (-.010, 0), (-.007, -.020)], 4, True)
        for mat, k, out in ((mat_, 1.0, 0), ("crease", .55, .0035)):
            v, t = fill(line*k+(0, .002 if k < 1 else 0), .02)
            edge = np.linalg.norm(v/(.017, .030), axis=1)
            # the ear stands off the head at the back
            base = np.array([s*.095, 1.700, -.004])
            q = base+np.column_stack([s*(.012+.55*v[:, 0]+out-.004*edge**2), v[:, 1], -v[:, 0]*.95])
            nn = np.column_stack([np.full(len(v), s*.8), v[:, 1]*8, .5-v[:, 0]*12])
            nn /= np.linalg.norm(nn, axis=1)[:, None]
            h.add(mat, q, nn, t, "head")
            if k == 1:  # its back, and the rim between
                rim = np.arange(len(line))
                q2 = q.copy()
                q2[:, 0] -= s*.013
                h.add(mat, q2, nn*(-1, 1, -1), t, "head")
                m = len(rim)
                side = np.concatenate([[[i, (i+1) % m, m+i], [(i+1) % m, m+(i+1) % m, m+i]] for i in rim])
                rr = np.concatenate([q[:m], q2[:m]])
                out_ = rr-rr.mean(0)
                h.add(mat, rr, out_/np.linalg.norm(out_, axis=1)[:, None], side, "head")


def head(names):
    h = Piece(names)
    for b in ("mac_specs", "mac_tint", "mac_tache", "mac_curl"):
        h.bone(b, "head")
    h.bone("mac_lens", "mac_specs")

    def lay(mat, poly, lift, bone="head", step=.008, nor=None, sdf=head_sdf):
        """A flat shape drawn from the front, laid on the face `lift` above it."""
        v, t = fill(poly, step)
        p = front(v, sdf)
        n = grad(sdf, p)
        h.add(mat, p+n*lift, n if nor is None else np.tile(nor, (len(p), 1)), t, bone)

    skin(h)

    # Stubble: the jaw from ear to ear, lifted a hair off the skin. Drawn round the head: angle, height.
    def wrap(mat, poly, lift, step, scale=.10):
        poly = np.asarray(poly, float)*(np.pi/180*scale, 1)
        v, t = fill(poly, step)
        az = v[:, 0]/scale
        o = np.column_stack([np.sin(az)*.4, v[:, 1], np.cos(az)*.4])
        p = trace(head_sdf, o, -np.column_stack([np.sin(az), 0*az, np.cos(az)]))
        n = grad(head_sdf, p)
        h.add(mat, p+n*lift, n, t, "head")
    top = spline([(-90, 1.690), (-76, 1.664), (-58, 1.634), (-40, 1.632), (-26, 1.654), (-10, 1.660), (10, 1.660), (26, 1.654), (40, 1.632), (58, 1.634), (76, 1.664), (90, 1.690)], 5)
    low = spline([(90, 1.625), (70, 1.590), (45, 1.562), (20, 1.549), (0, 1.547), (-20, 1.549), (-45, 1.562), (-70, 1.590), (-90, 1.625)], 5)
    wrap("stubble", np.concatenate([top, low]), .0012, .020)

    for s in (-1, 1):
        def m(q):
            return np.asarray(q, float)*(s, 1)
        # what the lens does to the skin behind it
        lay("lens_tint", lens_line(s, .97, 24), .0012, "mac_tint", .018)
        # the eye: wide open, the lower lid pushed up by the smile
        ex, ey = EYE
        up = spline([(ex-.0245, ey-.005), (ex-.014, ey+.0095), (ex+.002, ey+.0142), (ex+.017, ey+.0100), (ex+.0260, ey-.002)], 5)
        dn = spline([(ex+.0260, ey-.002), (ex+.014, ey-.0150), (ex-.001, ey-.0175), (ex-.015, ey-.0140), (ex-.0245, ey-.005)], 5)
        white = np.concatenate([up[:-1], dn[:-1]])
        lay("eye_white", m(white), .0026, step=.009, nor=UP)
        look = np.array([ex-.0020, ey-.0010])
        ang = np.arange(18)/18*2*np.pi
        disc = np.column_stack([np.cos(ang), np.sin(ang)])
        lay("ink", m(look+disc*.0122), .0036, step=.01, nor=UP)
        lay("iris", m(look+disc*.0101), .0044, step=.01, nor=UP)
        lay("ink", m(look+disc*.0060), .0052, step=.01, nor=UP)
        lay("eye_white", np.array([look*(s, 1)+(-.0036, .0042)]) + disc*.0032, .0060, step=.01, nor=UP)
        lay("ink", m(stroke(up+(0, .0006), [.0012, .0030, .0036, .0034, .0016])), .0060, step=.02)
        lay("crease", m(stroke(dn+(0, -.0006), [.0006, .0010, .0010, .0005])), .0052, step=.02)
        lay("crease", m(stroke(spline([(ex-.014, ey+.0175), (ex+.002, ey+.0222), (ex+.019, ey+.0165)], 5), [.0003, .0010, .0004])), .0030, step=.02)
        # brows: strong, lifted, friendly
        brow = spline([(.0135, 1.7530), (.026, 1.7625), (.046, 1.7665), (.064, 1.7600), (.0745, 1.7480)], 5)
        lay("hair_mac", m(stroke(brow, [.0040, .0066, .0064, .0050, .0010])), .0042, step=.009)
        # the fold from nose to mouth corner, and a dimple
        lay("crease", m(stroke(spline([(.0245, 1.6730), (.040, 1.6600), (.0535, 1.6400), (.0570, 1.6190)], 6), [.0004, .0014, .0017, .0004])), .0030, step=.02)
        lay("crease", m(stroke(spline([(.0190, 1.6655), (.0130, 1.6605), (.0070, 1.6640)], 5), [.0003, .0022, .0003])), .0024, step=.02)
        lay("blush", m(spline([(.044, 1.678), (.058, 1.682), (.070, 1.674), (.068, 1.660), (.056, 1.655), (.046, 1.664)], 5, True)), .0018, step=.009)
        # the nose's shaded side is the light's; its wing gets a line
        lay("crease", m(stroke(spline([(.0290, 1.6830), (.0318, 1.6735), (.0275, 1.6640)], 5), [.0003, .0013, .0003])), .0024, step=.02)
    # The grin: gum-dark, teeth, lip
    mouth = np.concatenate([spline([(-.0500, 1.6420), (-.030, 1.6385), (0, 1.6370), (.030, 1.6385), (.0500, 1.6420)], 6)[:-1],
                            spline([(.0500, 1.6420), (.0450, 1.6180), (.0290, 1.5985), (0, 1.5905), (-.0290, 1.5985), (-.0450, 1.6180), (-.0500, 1.6420)], 6)[:-1]])
    mid = mouth.mean(0)
    lay("ink", (mouth-mid)*(1.075, 1.12)+mid-(0, .0005), .0022, step=.009)
    lay("gum", mouth, .0030, step=.009)
    lipline = spline([(-.0330, 1.5955), (-.018, 1.5880), (0, 1.5855), (.018, 1.5880), (.0330, 1.5955)], 6)
    lay("lip", stroke(lipline, [.0004, .0040, .0050, .0040, .0004]), .0034, step=.01)
    lay("crease", stroke(spline([(-.017, 1.5735), (0, 1.5715), (.017, 1.5735)], 6), [.0003, .0014, .0003]), .0024, step=.02)
    teeth = np.concatenate([spline([(-.0462, 1.6440), (0, 1.6410), (.0462, 1.6440)], 8)[:-1],
                            spline([(.0462, 1.6440), (.0400, 1.6215), (.0250, 1.6095), (0, 1.6045), (-.0250, 1.6095), (-.0400, 1.6215), (-.0462, 1.6440)], 5)[:-1]])
    lay("tooth", teeth, .0042, step=.009, nor=UP)
    for x in (0, .0120, .0230, .0330):
        for s in ((1,) if x == 0 else (1, -1)):
            y = np.interp(x, [0, .025, .040, .0462], [1.6045, 1.6095, 1.6215, 1.644])
            lay("tooth_line", stroke(np.array([(s*x, 1.6440), (s*x*.985, (1.644+y)/2), (s*x*.97, y+.0008)]), [.0007, .0007, .0004]), .0050, step=.05)
    low_teeth = np.concatenate([spline([(-.0230, 1.6010), (0, 1.5975), (.0230, 1.6010)], 5)[:-1], spline([(.0230, 1.6010), (0, 1.5925), (-.0230, 1.6010)], 5)[:-1]])
    lay("tooth", low_teeth, .0042, step=.01, nor=UP)

    tache(h)
    specs(h)
    hair(h)
    h.save("head_mac")
    return h


def tache(h):
    """A full moustache, two swept halves that meet under the nose; and the same with its ends curled up, for the last round."""
    def half(s, path, r, bone, flat=.62):
        path = spline(path, 2)
        face = front(path[:, :2]*(s, 1))
        lift = np.interp(np.linspace(0, 1, len(path)), np.linspace(0, 1, 6), path_lift)
        p = face+np.column_stack([0*lift, 0*lift, lift])
        p[:, 2] = np.where(path[:, 2] > 0, path[:, 2], p[:, 2])
        pos, nor, t = tube(p, np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(r)), r), 7, flat, up=(0, 1, .01))
        h.add("tache", pos, nor, t, bone)
        return p
    path_lift = [.004, .005, .005, .004, .003, .002]
    plain = [(.000, 1.6500, 0), (.012, 1.6515, 0), (.027, 1.6480, 0), (.043, 1.6400, 0), (.0565, 1.6285, 0), (.0630, 1.6200, 0)]
    for s in (-1, 1):
        p = half(s, plain, [.0135, .0165, .0162, .0132, .0080, .0012], "mac_tache")
        hairs(h, p, s, "mac_tache")
    curl = [(.000, 1.6500, 0), (.013, 1.6515, 0), (.027, 1.6475, 0), (.042, 1.6420, 0), (.0580, 1.6390, 0)]
    for s in (-1, 1):
        p = half(s, curl, [.0135, .0165, .0155, .0120, .0072], "mac_curl")
        hairs(h, p, s, "mac_curl")
        # the end leaves the face and winds up and in
        a = np.linspace(-100, 235, 16)*np.pi/180
        r = np.linspace(.0190, .0072, 16)
        mid = np.array([.0665, 1.6560])
        c = np.column_stack([s*(mid[0]+np.cos(a)*r), mid[1]+np.sin(a)*r, np.interp(np.arange(16), [0, 5, 15], [p[-1][2], p[-1][2]+.012, p[-1][2]+.016])])
        c = np.vstack([p[-2], c])
        rr = np.interp(np.arange(17), [0, 4, 12, 16], [.0072, .0062, .0050, .0046])
        pos, nor, t = tube(c[:9], rr[:9], 6, 1, up=(0, 0, 1))
        h.add("tache", pos, nor, t, "mac_curl")
        pos, nor, t = tube(c[8:], rr[8:]*1.15, 6, 1, up=(0, 0, 1))
        h.add("jade_glow", pos, nor, t, "mac_curl")


def hairs(h, p, s, bone):
    """A few lighter hairs combed along the moustache."""
    n = len(p)
    for a, b, dy in ((.10, .55, .0062), (.30, .80, .0014), (.05, .40, -.0046)):
        q = p[int(a*n):int(b*n)+2].copy()
        q[:, 1] += dy
        q[:, 2] += np.interp(abs(dy), [0, .005], [.0098, .0082])
        pos, nor, t = tube(q, np.interp(np.linspace(0, 1, len(q)), [0, .5, 1], [.0003, .0013, .0003]), 3, 1, ends=False)
        h.add("tache_hi", pos, nor, t, bone)


def specs(h, b="mac_specs", spare=False):
    """Round lenses in a thin dark rim, a heavier line across the brow, and two cuts of light on each lens.
    `spare`: the pair he gives away (face_mac_specs), in tortoiseshell, with tape round the bridge."""
    dark, high = ("shell_rim", "shell_hi") if spare else ("glass_rim", "rim_hi")

    def at(xy, dz=0):
        xy = np.asarray(xy, float)
        return np.column_stack([xy, specs_z(xy[:, 0])+dz-(LENS[1]-xy[:, 1])*.10])
    for s in (-1, 1):
        line = lens_line(s, 1.0, 24)
        pos, nor, t = tube(at(line), .0026, 4, 1, up=(0, 0, 1), closed=True)
        h.add(dark, pos, nor, t, b)
        k = np.arange(-2, 30, 2)[:9]*1  # from hinge to nose over the top
        top = lens_line(s, 1.03, 30)[k % 30]
        r = np.interp(np.arange(len(k)), [0, 1, 4, 7, 8], [.0040, .0062, .0056, .0048, .0026])
        pos, nor, t = tube(at(top, .0010), r, 5, .72, up=(0, 0, 1))
        h.add(dark, pos, nor, t, b)
        # a small light on the brow line
        q = at(lens_line(s, 1.03, 30)[2:8], .0056)
        q[:, 1] += .0012
        pos, nor, t = tube(q, np.interp(np.arange(6), [0, 2.5, 5], [.0003, .0011, .0003]), 4, 1, ends=False)
        h.add(high, pos, nor, t, b)
        # in his hair the lenses hold the sky, or nobody would see dark glasses on dark hair
        if not spare:
            v, t = fill(lens_line(s, .96, 24), .05)
            h.add("lens_sky", at(v, -.0005), np.tile(UP, (len(v), 1)), t, "mac_lens")
        # the arm: from the hinge back over the ear
        z = specs_z(.0765)
        arm = spline([(.0750, 1.7170, z), (.0860, 1.7180, z-.012), (.0985, 1.7180, .075), (.1080, 1.7170, .030), (.1110, 1.7150, -.005), (.1090, 1.7000, -.026)], 2)*(s, 1, 1)
        pos, nor, t = tube(arm, np.interp(np.arange(len(arm)), [0, 3, len(arm)-1], [.0052, .0036, .0026]), 4, .8)
        h.add(dark, pos, nor, t, b)
        # the glint: a broad cut and a thin one, high on the outer side of each lens, leaning the same way
        for x0, wide, y0, y1 in ((-.0290, .0032, -.0060, .0120), (-.0205, .0012, .001, .0165)):
            lo, hi = np.array([x0, y0]), np.array([x0+(y1-y0)*.55, y1])
            # on the outer side, so that the eye behind it stays clear
            q = np.array([lo+(-wide, 0), lo+(wide, 0), hi+(wide, 0), hi+(-wide, 0)])+((LENS[0] if s < 0 else LENS[0])*s+(0 if s < 0 else .001), LENS[1])
            h.add("glint", at(q, .0012), np.tile(UP, (4, 1)), [[0, 1, 2], [0, 2, 3]], b)
    bridge = spline([(-.0125, 1.7150), (-.006, 1.7205), (.006, 1.7205), (.0125, 1.7150)], 4)
    q = at(bridge, .003)
    pos, nor, t = tube(q, .0036, 6, .8, up=(0, 0, 1))
    h.add(dark, pos, nor, t, b)
    if spare:
        pos, nor, t = tube(at([(-.0052, 1.7203), (0, 1.7208), (.0052, 1.7203)], .003), .0056, 6, .8, up=(0, 0, 1))
        h.add("tape", pos, nor, t, b)


def spare_specs(names):
    """His spare glasses, for the hero (item `macs_spares`): the same frame, let down to the hero's eyes."""
    h = Piece(names)
    specs(h, "head", True)
    for bits in h.got.values():
        for pos, *_ in bits:
            pos -= (0, .007, .004)
    h.save("face_mac_specs")


LINE = [(-180, 1.600), (-140, 1.615), (-118, 1.655), (-104, 1.722), (-90, 1.722), (-84, 1.672), (-76, 1.676), (-70, 1.738), (-52, 1.783),
        (-20, 1.800), (15, 1.806), (45, 1.795), (62, 1.768), (72, 1.738), (77, 1.676), (84, 1.672), (90, 1.722), (104, 1.722), (118, 1.655), (140, 1.615), (180, 1.600)]


def shell(h, mat, sdf, line):
    """What covers the skull down to `line` (degrees round the head, height): hair, or a cap."""
    ring = np.linspace(-180, 180, 73)[:-1]
    want = np.interp(ring, *np.array(line).T)
    az = np.radians(ring)
    lo, hi = np.full(72, .2), np.full(72, 2.6)
    for _ in range(26):  # how far down from the crown the hair's edge lies
        m = (lo+hi)/2
        y = radial(np.column_stack([np.sin(m)*np.sin(az), np.cos(m), np.sin(m)*np.cos(az)]), sdf)[:, 1]
        lo, hi = np.where(y > want, m, lo), np.where(y > want, hi, m)
    edge = np.column_stack([np.sin(az), np.cos(az)])*lo[:, None]
    v, t = fill(edge, .19)
    a = np.linalg.norm(v, axis=1)
    d = np.column_stack([v[:, 0]*np.sinc(a/np.pi), np.cos(a), v[:, 1]*np.sinc(a/np.pi)])
    p = radial(d, sdf)
    h.add(mat, p, grad(sdf, p), t, "head")
    # its edge turns in to the skin
    e = p[:72]
    q = e+(C-e)*.10
    side = np.concatenate([[[i, (i+1) % 72, 72+i], [(i+1) % 72, 72+(i+1) % 72, 72+i]] for i in range(72)])
    n = grad(sdf, e)-(0, .8, 0)
    n = np.tile(n/np.linalg.norm(n, axis=1)[:, None], (2, 1))
    h.add(mat, np.concatenate([e, q]), n, side, "head")


def hair(h):
    """Short at the sides, full on top, and combed from his left across the forehead."""
    shell(h, "hair_mac", hair_sdf, LINE)

    both = lambda x: np.minimum(hair_sdf(x), head_sdf(x)-.004)

    def lock(mat, path, wide, thick, lift=.0, cut=(0, 1)):
        c = spline(path, 3)
        c = c[int(cut[0]*len(c)):int(cut[1]*len(c))]
        s = np.linspace(0, 1, len(c))
        w = np.interp(s, np.linspace(0, 1, len(wide)), wide)
        k = np.interp(s, np.linspace(0, 1, len(wide)), np.array(wide)/max(wide))*thick
        on = radial(c-C, both)
        n = grad(both, on)
        d = np.gradient(on, axis=0)
        d /= np.linalg.norm(d, axis=1)[:, None]
        a = np.cross(n, d)
        a /= np.linalg.norm(a, axis=1)[:, None]
        rows = []
        for f, up_ in ((-1, -.35), (-.55, .75), (0, 1), (.55, .75), (1, -.35)):
            q = on+a*(f*w)[:, None]
            rows.append(on+a*(f*w)[:, None]+n*(up_*k+lift)[:, None])
        rows = np.stack(rows, 1)
        nn = np.stack([n*.45+a*f for f in (-1, -.5, 0, .5, 1)], 1)
        nn /= np.linalg.norm(nn, axis=2)[..., None]
        m = len(c)
        tr = np.concatenate([[[i*5+j, i*5+j+1, i*5+5+j], [i*5+j+1, i*5+6+j, i*5+5+j]] for i in range(m-1) for j in range(4)])
        h.add(mat, rows.reshape(-1, 3), nn.reshape(-1, 3), tr, "head")
    # The fringe, laid over itself from the back forward; each starts at the parting high on his left.
    fr = [
        ("hair_mac", [(.060, 1.850, -.030), (.010, 1.895, -.020), (-.060, 1.870, -.010), (-.108, 1.800, -.005)], [.010, .024, .024, .004]),
        ("hair_mac", [(.062, 1.848, .005), (.010, 1.895, .018), (-.060, 1.866, .035), (-.104, 1.796, .040)], [.010, .024, .024, .004]),
        ("hair_mac", [(.066, 1.842, .030), (.016, 1.888, .062), (-.052, 1.856, .080), (-.092, 1.785, .062)], [.010, .023, .025, .003]),
        ("hair_mac", [(.074, 1.826, .040), (.036, 1.868, .086), (-.026, 1.842, .112), (-.076, 1.778, .092)], [.008, .021, .024, .003]),
        ("hair_mac", [(.080, 1.806, .048), (.052, 1.842, .090), (.004, 1.826, .118), (-.044, 1.782, .112)], [.006, .017, .020, .002]),
        ("hair_mac", [(.084, 1.788, .050), (.066, 1.818, .088), (.034, 1.812, .110), (.000, 1.790, .116)], [.005, .013, .014, .002]),
        ("hair_mac", [(.066, 1.850, -.020), (.092, 1.820, .000), (.106, 1.790, .002), (.108, 1.760, -.008)], [.010, .020, .016, .004]),
        ("hair_mac", [(.040, 1.870, -.060), (.030, 1.850, -.110), (.020, 1.780, -.140), (.010, 1.700, -.140)], [.014, .030, .030, .004]),
        ("hair_mac", [(-.020, 1.875, -.060), (-.050, 1.850, -.100), (-.060, 1.780, -.125), (-.060, 1.700, -.120)], [.014, .030, .030, .004]),
        ("hair_mac", [(.070, 1.850, -.050), (.085, 1.820, -.080), (.080, 1.760, -.105), (.075, 1.690, -.105)], [.012, .026, .026, .004]),
    ]
    for mat, path, wide in fr:
        lock(mat, path, wide, .010)
        a = np.array(path)
        lock("hair_hi", a+(0, .008, 0), [.0006, .0034, .0030, .0006], .0012, .0108, (.2, .8))


# ------------------------------------------------------------------ clothes

class Trunk:
    """The body from collar to hip as seen from its own axis: angle and height to a point of the smoothed skin."""
    def __init__(self, body):
        self.b = body
        arm = body.full[:, [body.names.index(n) for n in ("lowerarm.l", "lowerarm.r", "hand.l", "hand.r")]].sum(1) > .3
        t = body.tris[~arm[body.tris].any(1)]
        tree = BVHTree.FromPolygons([Vector(p) for p in body.pos], [tuple(q) for q in t.tolist()])
        self.az = np.radians(np.arange(-180, 180, 7.5))
        self.y = np.arange(.80, 1.561, .02)
        r = np.zeros((len(self.y), len(self.az)))
        for i, y in enumerate(self.y):
            for j, a in enumerate(self.az):
                d = Vector((np.sin(a), 0, np.cos(a)))
                hit = tree.ray_cast(Vector((0, y, self.mid(y)))+d*.5, -d)
                r[i, j] = .5-hit[3] if hit[0] is not None else .1
        for i, y in enumerate(self.y):  # the arms are not the trunk's
            most = np.interp(y, [.8, 1.1, 1.30, 1.42, 1.50, 1.56], [.20, .16, .170, .174, .152, .13])
            r[i] = np.minimum(r[i], most)
        for _ in range(3):
            r = (np.roll(r, 1, 1)+2*r+np.roll(r, -1, 1))/4
            e = np.pad(r, ((1, 1), (0, 0)), "edge")
            r = (e[:-2]+2*r+e[2:])/4
        self.r = r

    @staticmethod
    def mid(y):
        return np.interp(y, [.9, 1.2, 1.4, 1.5], [-.005, 0, -.025, -.040])

    def at(self, az, y, out):
        i = np.clip((y-self.y[0])/.02, 0, len(self.y)-1.001)
        j = ((az+np.pi)/np.radians(7.5)) % len(self.az)
        i0, j0 = i.astype(int), j.astype(int)
        f, g = i-i0, j-j0
        j1 = (j0+1) % len(self.az)
        r = (self.r[i0, j0]*(1-g)+self.r[i0, j1]*g)*(1-f)+(self.r[i0+1, j0]*(1-g)+self.r[i0+1, j1]*g)*f+out
        return np.column_stack([np.sin(az)*r, y, self.mid(y)+np.cos(az)*r])


def grid(p, wrap):
    """Triangles and smooth normals of a sheet of points [row, column, xyz]."""
    m, n = p.shape[:2]
    du = np.roll(p, -1, 1)-np.roll(p, 1, 1) if wrap else np.gradient(p, axis=1)
    nor = np.cross(du, np.gradient(p, axis=0))
    nor /= np.maximum(np.linalg.norm(nor, axis=2), 1e-9)[..., None]
    t = [[[i*n+j, i*n+(j+1) % n, (i+1)*n+j], [i*n+(j+1) % n, (i+1)*n+(j+1) % n, (i+1)*n+j]] for i in range(m-1) for j in range(n if wrap else n-1)]
    return nor.reshape(-1, 3), np.array(t).reshape(-1, 3)


JACKET = ("hips", "spine", "chest", "head", "upperarm.l", "lowerarm.l", "upperarm.r", "lowerarm.r")
ARMS = ("upperarm.l", "upperarm.r", "lowerarm.l", "lowerarm.r")


class Tailor:
    """Cloth laid on the body: sheets round the trunk, sleeves round the arms, held by the bones of the skin under them."""
    def __init__(self, body):
        self.body, self.trunk = body, Trunk(body)


    def weigh(self, piece, pos, own, but=(), sway=None):
        """Weights and shapes of the skin under cloth; `own`: on the jacket's bones."""
        w, sh = self.body.near(pos, 20, .035, but)
        # what hangs at the hips follows a thigh only half way, or a long step bends the sash like rubber
        leg = [i for i, n in enumerate(self.body.names) if n.startswith("upperleg")]
        held = np.interp(pos[:, 1], [.85, .94], [.25, .6])[:, None]
        w[:, self.body.names.index("hips")] += (w[:, leg]*held).sum(1)
        w[:, leg] *= 1-held
        if own:  # but the coat's two front skirts are carried by the thighs under them
            k = np.interp(pos[:, 1], [.86, .955], [1, 0])*np.interp(pos[:, 2], [-.06, .02], [0, 1])
            w *= 1-k[:, None]
            left = np.clip(.5+pos[:, 0]/.05, 0, 1)
            w[:, self.body.names.index("upperleg.l")] += k*left
            w[:, self.body.names.index("upperleg.r")] += k*(1-left)
        full = np.zeros((len(pos), len(piece.names)))
        for i, n in enumerate(self.body.names):
            if w[:, i].any():
                to = piece.bone("mac_j_"+n, n) if own else piece.names.index(n)
                if to >= full.shape[1]:
                    full = np.pad(full, ((0, 0), (0, to+1-full.shape[1])))
                full[:, to] += w[:, i]
        return full, sh

    def sheet(self, piece, mat, az, y, out, own, but=(), neck=None):
        """az, y, out: arrays [row, column]. `neck`: the height of a round neck at each column."""
        p = self.trunk.at(az.ravel(), y.ravel(), out.ravel()).reshape(*az.shape, 3)
        if neck is not None:  # a round neck lies on the neck, not out on the shoulders
            f = np.clip((y-(neck-.045))/.040, 0, 1)[..., None]**1.5
            on = np.stack([np.sin(az)*(.074+out-.009), y, -.031+np.cos(az)*(.066+out-.009)], 2)
            p = p*(1-f)+on*f
        nor, t = grid(p, False)
        w, sh = self.weigh(piece, p.reshape(-1, 3), own, but)
        piece.add(mat, p.reshape(-1, 3), nor, t, w, sh)
        return p

    def arm(self, piece, mat, s, xs, rs, own, n=11):
        """A sleeve round the arm; rs: its radius at each x."""
        xs = np.asarray(xs, float)
        a = np.arange(n)/n*2*np.pi
        my, mz = 1.441, np.interp(xs, [.15, .35, .47, .60, .74], [-.066, -.085, -.072, -.062, -.060])
        rs = np.asarray(rs, float)
        p = np.stack([np.repeat(s*xs[:, None], n, 1), my+np.sin(a)[None]*rs[:, None], mz[:, None]+np.cos(a)[None]*rs[:, None]], 2)
        nor, t = grid(p, True)
        pos = p.reshape(-1, 3)
        rad = pos-np.stack([np.repeat(s*xs, n), np.full(len(pos), my), np.repeat(mz, n)], 1)
        nor = np.where(((nor*rad).sum(1) < 0)[:, None], -nor, nor)
        w, sh = self.weigh(piece, pos, own)
        piece.add(mat, pos, nor, t, w, sh)


def clothes(body):
    tl = Tailor(body)
    trunk, weigh, sheet, arm = tl.trunk, tl.weigh, tl.sheet, tl.arm

    # ---- the undershirt
    tee = Piece(body.names)
    # rows from the hip up to a round neck
    cols = np.radians(np.linspace(-180, 180, 28))
    v = np.linspace(0, 1, 10)[:, None]
    az = np.repeat(cols[None], 10, 0)
    neck = 1.516+.026*(1-np.cos(cols))/2*1.0-.030*np.exp(-(cols/.55)**2)
    y = .965+(neck[None]-.965)*v
    out = np.interp(v, [0, .2, .8, 1], [.012, .010, .010, .009])*np.ones_like(az)
    sheet(tee, "tee", az, y, out, False, ARMS, neck)
    # the neck band
    y = neck[None]+np.array([-.012, -.005, .004])[:, None]
    sheet(tee, "coat_line", np.repeat(cols[None], 3, 0), y, np.array([.0100, .0165, .0060])[:, None]*np.ones((3, 28)), False, ARMS, neck)
    # his own neck, stouter than the body's, and the upper arm that shows when the jacket is off
    rows_ = [(1.455, .100, .070, -.040), (1.485, .086, .062, -.036), (1.510, .068, .058, -.030), (1.535, .060, .056, -.024), (1.565, .057, .056, -.016), (1.610, .055, .056, -.010)]
    a = np.arange(18)/18*2*np.pi
    p = np.array([[(np.sin(t)*x, y, z+np.cos(t)*d) for t in a] for y, x, d, z in rows_])
    nor, t = grid(p, True)
    pos = p.reshape(-1, 3)
    nor = np.where(((nor*(pos-(0, 0, -.03))*(1, 0, 1)).sum(1) < 0)[:, None], -nor, nor)
    w, sh = weigh(tee, pos, False, ARMS)
    tee.add("skin_mac", pos, nor, t, w, sh)
    for s in (-1, 1):
        arm(tee, "skin_mac", s, [.290, .33, .38, .43, .47, .50, .53], [.043, .044, .043, .041, .039, .040, .041], False)
        arm(tee, "tee", s, [.125, .17, .22, .27, .31, .335, .336], [.050, .062, .059, .055, .054, .056, .047], False)
    tee.save("torso_mac_tee")

    # ---- the sash, over whatever he has on
    sash = Piece(body.names)
    n = 26
    cols = np.arange(n+1)/n*2*np.pi-np.pi
    rows = [(.955, .012), (.957, .031), (.975, .036), (1.000, .036), (1.022, .036), (1.040, .030), (1.042, .008)]
    az = np.repeat(cols[None], len(rows), 0)
    tilt = .010*np.cos(cols)[None]
    sheet(sash, "sash", az, np.array([r[0] for r in rows])[:, None]-tilt, np.array([r[1] for r in rows])[:, None]*np.ones_like(az), False, ARMS)
    for y0, k in ((.985, .0375), (1.012, .0375)):
        yy = np.array([-.0016, .0016])[:, None]+y0-tilt+.004*np.sin(cols*2+y0*90)[None]
        sheet(sash, "sash_fold", np.repeat(cols[None], 2, 0), yy, np.full((2, n+1), k), False, ARMS)
    # its knot at his left hip and two ends hanging from it
    k = trunk.at(np.radians([38.]), np.array([.990]), np.array([.046]))[0]
    a = np.linspace(0, np.pi, 7)
    b = np.arange(10)/10*2*np.pi
    ball = np.stack([np.sin(a)[:, None]*np.cos(b)[None]*.026, np.cos(a)[:, None]*np.ones((1, 10))*.021, np.sin(a)[:, None]*np.sin(b)[None]*.018], 2)
    nor, t = grid(ball, True)
    pos = ball.reshape(-1, 3)
    nor = pos/(.026**2, .021**2, .018**2)
    nor /= np.linalg.norm(nor, axis=1)[:, None]
    w = np.zeros((len(pos), len(sash.names)))
    w[:, sash.names.index("hips")] = 1
    sash.add("sash", k+pos, nor, t, w)
    for dx, down, turn in ((-.012, .150, -.25), (.016, .115, .30)):
        L = np.linspace(0, 1, 6)
        c = k+np.column_stack([dx+L*turn*.09, -.006-L*down, .004+.012*np.sin(L*2.2)])
        wide, thick = .013+.007*L, .0045
        pts = np.stack([c+np.array([x, 0, z])*np.column_stack([wide, wide, np.full(6, thick)]) for x, z in ((-1, 0), (-.8, 1), (.8, 1), (1, 0), (.8, -1), (-.8, -1))], 1)
        nor, t = grid(pts, True)
        out_ = (pts-c[:, None]).reshape(-1, 3)*(1, 1, 8)
        w = np.zeros((36, len(sash.names)))
        leg = np.repeat(L, 6)*.75
        w[:, sash.names.index("hips")], w[:, sash.names.index("upperleg.l")] = 1-leg, leg
        q = pts.reshape(-1, 3)
        sash.add("sash", q, out_/np.linalg.norm(out_, axis=1)[:, None], t, w)
        i = [30, 31, 32, 33, 34, 35]
        sash.add("sash", q[i], np.tile([0, -1., 0], (6, 1)), [[0, 1, 5], [1, 2, 5], [2, 4, 5], [2, 3, 4]], w[i])
    sash.save("belt_mac_sash")

    # ---- the jacket: open at the front, navy over the shoulders
    j = Piece(body.names)
    m = 25

    def open_at(y):  # half the opening, in degrees: closed at the sash, wide at the collar
        return np.interp(y, [.84, .94, 1.02, 1.20, 1.36, 1.47, 1.54], [16, 9, 7, 17, 25, 33, 42])
    U = np.linspace(0, 1, m)

    def strip(mat, y0, y1, rows_, out0, out1, u0=0.0, u1=1.0, lift=0.0, cols_=m):
        """The coat between two heights; y0 and y1 may bend with the angle."""
        u = np.linspace(u0, u1, cols_)
        yy0 = y0(u) if callable(y0) else np.full(cols_, y0)
        yy1 = y1(u) if callable(y1) else np.full(cols_, y1)
        v = np.linspace(0, 1, rows_)[:, None]
        y = yy0[None]*(1-v)+yy1[None]*v
        o = open_at(y)
        deg = o+(360-2*o)*u[None]
        az = np.radians(deg)
        az = np.where(az > np.pi, az-2*np.pi, az)
        return sheet(j, mat, az, y, out0*(1-v)+out1*v+lift+0*y, True, ARMS)
    top = lambda u: 1.520+.022*np.sin(np.pi*u)
    yoke = lambda u: 1.395-.030*np.abs(np.sin(2*np.pi*u))-.012*np.sin(np.pi*u)
    strip("coat_navy", .845, .872, 2, .056, .053)  # hem band
    strip("coat_white", .872, 1.00, 4, .053, .022)
    strip("coat_white", 1.00, yoke, 7, .022, .021)
    strip("coat_navy", yoke, top, 6, .021, .016)
    strip("coat_line", lambda u: yoke(u)-.0045, lambda u: yoke(u)+.0045, 2, .0230, .0230)
    # the front edges: a navy facing with the zip on it
    for side in (0, 1):
        for mat, a0, a1, lift in (("coat_face", -.004, .030, .003), ("zip", -.007, .004, .0048)):
            u0, u1 = (a0, a1) if side == 0 else (1-a1, 1-a0)
            y = np.linspace(.845, 1.50, 14)[:, None]
            o = open_at(y)
            deg = o+(360-2*o)*np.linspace(u0, u1, 3)[None]
            az = np.radians(np.where(deg > 180, deg-360, deg))
            base = np.interp(y, [.845, .872, 1.0, 1.4, 1.5], [.056, .053, .022, .021, .018])
            sheet(j, mat, az, y*np.ones((1, 3)), base+lift+0*az, True, ARMS)
    # the collar: stands behind the neck and folds open over the chest
    u = np.linspace(0, 1, 25)
    base_y = 1.522+.020*np.sin(np.pi*u)-.055*np.exp(-(np.minimum(u, 1-u)/.05)**2)
    o = open_at(base_y)
    deg = o+(360-2*o)*u
    az = np.radians(np.where(deg > 180, deg-360, deg))
    foot = trunk.at(az, base_y, np.full(25, .014))
    lean = np.stack([np.sin(az), 0*az, np.cos(az)], 1)
    tall = np.interp(np.minimum(u, 1-u), [0, .08, .2, .5], [.030, .046, .052, .056])
    crown = foot+lean*.004+np.stack([0*u, tall, 0*u], 1)
    fall = crown+lean*np.interp(np.minimum(u, 1-u), [0, .15, .5], [.040, .032, .024])[:, None]-np.stack([0*u, tall*.72, 0*u], 1)
    for mat, a, b, puff in (("coat_navy", foot, crown, 0), ("coat_white", crown, fall, .006)):
        v = np.linspace(0, 1, 5)[:, None, None]
        p = a[None]*(1-v)+b[None]*v+lean[None]*(np.sin(np.pi*v)*puff)
        nor, t = grid(p, False)
        w, sh = weigh(j, np.repeat(foot[None], 5, 0).reshape(-1, 3), True, ARMS)
        if puff == 0:
            nor = -np.repeat(lean[None], 5, 0).reshape(-1, 3)
        else:
            nor = np.where(((nor*np.repeat(lean[None], 5, 0).reshape(-1, 3)).sum(1) < 0)[:, None], -nor, nor)
        j.add(mat, p.reshape(-1, 3), nor, t, w, sh)
    v = np.array([-.05, .06])[:, None, None]  # a navy edge on the fold
    lip = fall[None]+(crown-fall)[None]*(v+.02)+lean[None]*.0035
    nor, t = grid(lip, False)
    w, sh = weigh(j, np.repeat(foot[None], 2, 0).reshape(-1, 3), True, ARMS)
    j.add("coat_navy", lip.reshape(-1, 3), np.repeat(lean[None], 2, 0).reshape(-1, 3), t, w, sh)
    for s in (-1, 1):
        arm(j, "coat_navy", s, [.115, .15, .19, .235, .270], [.058, .080, .083, .079, .076], True)
        arm(j, "coat_line", s, [.268, .268, .280, .280], [.074, .0785, .0785, .074], True)
        arm(j, "coat_white", s, [.278, .32, .37, .42, .455, .48, .52, .57, .62, .67, .695], [.075, .073, .070, .070, .072, .073, .069, .065, .064, .063, .058], True)
        arm(j, "coat_navy", s, [.690, .694, .715, .735, .738, .730], [.050, .0585, .0575, .0555, .046, .036], True)
    j.save("torso_mac_jacket")


def newspaper():
    """A rolled newspaper tied with a red string: held like a short club."""
    n = Piece(["x"])
    prof = [(-.10, .001), (-.10, .030), (-.09, .034), (.10, .035), (.30, .037), (.50, .038), (.515, .036), (.515, .026), (.505, .020), (.505, .001)]
    a = np.arange(16)/16*2*np.pi
    p = np.array([[(np.cos(t)*r*(1+.05*np.cos(t)), y, np.sin(t)*r) for t in a] for y, r in prof])
    nor, t = grid(p, True)
    nor = np.where(((nor*(p.reshape(-1, 3)*(1, 0, 1))).sum(1) < -1e-7)[:, None], -nor, nor)
    n.add("paper", p.reshape(-1, 3), nor, t, "x")

    def patch(mat, a0, a1, y0, y1, r=.0392, k=5):
        aa = np.linspace(a0, a1, k)
        q = np.array([[(np.cos(b)*r*(1+.05*np.cos(b)), y, np.sin(b)*r) for b in aa] for y in (y0, y1)])
        nn, tt = grid(q, False)
        nn = q.reshape(-1, 3)*(1, 0, 1)
        n.add(mat, q.reshape(-1, 3), nn/np.linalg.norm(nn, axis=1)[:, None], tt, "x")
    for side in (0, np.pi):
        patch("print_", side-.75, side+.75, .425, .465)  # the headline
        for i in range(5):
            y = .385-i*.026
            patch("print_", side-.75, side-.08, y, y+.009, .0388)
            patch("print_", side+.08, side+(.75 if i % 3 else .5), y, y+.009, .0388)
        patch("sash_fold", side-.6, side+.6, .165, .235, .0378)  # a picture
    for y in (.085, .100):
        pos, nor, t = tube(np.column_stack([np.cos(a)*.0375, np.full(16, y), np.sin(a)*.0365]), .0048, 6, 1, closed=True)
        n.add("string", pos, nor, t, "x")
    plain(n, "newspaper")


def plain(n, name, fine=()):
    """Saves models/wpn_<name>.glb: a plain mesh, no bones, as the other weapons are."""
    data, views, acc, prims, mats = bytearray(), [], [], [], []

    def push(v, typ, kind, box=False):
        v = np.asarray(v, dtype={5126: np.float32, 5123: np.uint16}[typ])
        views.append(dict(buffer=0, byteOffset=len(data), byteLength=v.nbytes))
        a_ = dict(bufferView=len(views)-1, componentType=typ, count=len(v), type=kind)
        if box:
            a_.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        data.extend(v.tobytes())
        data.extend(bytes(-len(data) % 4))
        acc.append(a_)
        return len(acc)-1
    for mat, bits in n.got.items():
        pos, nor = (np.concatenate([b[i] for b in bits]) for i in (0, 1))
        base = np.cumsum([0]+[len(b[0]) for b in bits])
        tr = np.concatenate([b[2]+o for b, o in zip(bits, base)])
        mats.append(tm.material(("fine_" if mat in fine else "")+mat.rstrip("_"), COL[mat]))
        prims.append(dict(attributes=dict(POSITION=push(pos, 5126, "VEC3", True), NORMAL=push(nor, 5126, "VEC3")), indices=push(tr.ravel(), 5123, "SCALAR"), material=len(mats)-1))
    g = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)], meshes=[dict(name=name, primitives=prims)],
             materials=mats, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(data))])
    meta = json.dumps(g, separators=(",", ":")).encode()
    meta += b" "*(-len(meta) % 4)
    (tm.ROOT/f"wpn_{name}.glb").write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28+len(meta)+len(data), len(meta), b"JSON")+meta
                                              + struct.pack("<I4s", len(data), b"BIN\0")+data)


def rocket(face):
    """SNOT ROCKET (mac_rocket.gd): a green and yellow jet with Mac's own head for its nose. It flies to +z; the nose is at 0."""
    n = Piece(["x"])
    big, mid = 2.7, np.array([0, 1.690, .02])
    gone = [face.names.index(b) for b in ("mac_curl", "mac_lens")]
    for mat, bits in face.got.items():
        for pos, nor, t, w, _ in bits:
            if w[:, gone].any() or np.abs(pos[:, 0]).min() > .080 and mat in ("skin_mac", "crease"):
                continue  # what waits for other rounds, and the ears, which are inside the plane
            t = t[pos[t][:, :, 2].mean(1) > .012]
            if len(t):
                used, t = np.unique(t, return_inverse=True)
                n.add(mat, (pos[used]-mid)*big, nor[used], t.reshape(-1, 3), "x")

    def skin(mat, rings, wrap=True, mid=None):
        """A sheet of rings, its normals away from the middle of each ring."""
        p = np.asarray(rings, float)
        nor, t = grid(p, wrap)
        c = np.repeat(p.mean(1) if mid is None else np.asarray(mid, float).reshape(-1, 3), p.shape[1], axis=0)
        n.add(mat, p.reshape(-1, 3), np.where(((nor*(p.reshape(-1, 3)-c)).sum(1) < 0)[:, None], -nor, nor), t, "x")

    # The body: z, half width, half height, middle. Green, with a cream crown and a yellow line between them.
    body = np.array([(.02, .300, .385, 0), (-.03, .345, .430, 0), (-.16, .400, .470, 0), (-.45, .440, .490, 0), (-1.0, .445, .490, 0), (-1.75, .430, .470, .01), (-2.3, .330, .360, .08), (-2.75, .180, .200, .17), (-3.0, .050, .060, .23)])
    def ring(a, k=1.0, rows=body):
        return [np.column_stack([np.sin(a)*w*k, m+np.cos(a)*h*k, np.full(len(a), z)]) for z, w, h, m in rows]
    side = np.radians(62)
    skin("hull_cream", ring(np.linspace(-side, side, 13)), False, ring(np.zeros(1), 0))
    skin("hull_green", ring(np.linspace(side, 2*np.pi-side, 25)), False, ring(np.zeros(1), 0))
    for s in (-1, 1):
        skin("hull_yellow", ring(s*np.radians([58, 63, 69]), 1.012), False, ring(np.zeros(1), 0))
        for i in range(9):  # windows
            z = -.42-i*.17
            a = s*np.radians(np.array([77, 88]))
            q = np.array([[(np.sin(b)*.4475, np.cos(b)*.494, z+dz) for b in a] for dz in (0, -.085)])
            n.add("pane", q.reshape(-1, 3), np.tile([s, .1, 0], (4, 1)), [[0, 1, 2], [1, 3, 2]], "x")
    a = np.arange(28)/28*2*np.pi
    pos, nor, t = tube(np.column_stack([np.sin(a)*.305, np.cos(a)*.390, np.full(28, .02)]), .040, 7, 1, up=(0, 0, 1), closed=True)
    n.add("hull_yellow", pos, nor, t, "x")

    def wing(mat, at, chords, thick, lift):
        """A blade of a wing through the points `at`, each `chords` long from its front edge back, `lift` its thin way."""
        prof = [(0, 0), (.06, .5), (.30, 1), (.70, .6), (1, .06), (.70, -.5), (.30, -.8), (.06, -.45)]
        rr = [[np.array(p)+np.array([0, 0, -c*u])+np.array(lift)*th*v for u, v in prof] for p, c, th in zip(at, chords, thick)]
        rr.append([np.mean(rr[-1], 0)]*8)
        skin(mat, rr, True, [np.mean(r, 0) for r in rr])

    for s in (-1, 1):
        at = [(s*.30, -.14, -.62), (s*1.25, -.03, -1.02), (s*2.35, .12, -1.52)]
        wing("hull_green", at, (1.05, .70, .32), (.085, .055, .025), (0, 1, 0))
        wing("hull_yellow", [np.add(p, (0, 0, .035)) for p in at], (.20, .155, .095), (.075, .052, .030), (0, 1, 0))
        tail = [(s*.10, .20, -2.42), (s*.90, .30, -2.80)]
        wing("hull_green", tail, (.42, .20), (.035, .018), (0, 1, 0))
        wing("hull_yellow", [np.add(p, (0, 0, .02)) for p in tail], (.10, .06), (.034, .022), (0, 1, 0))
        # an engine: cowl, lip, the dark inside, a fan and its hub
        ex, ey, ez = s*1.12, -.36, -.72
        def round_(rows, k=18):
            b = np.arange(k)/k*2*np.pi
            return [np.column_stack([ex+np.cos(b)*r, ey+np.sin(b)*r, np.full(k, ez+z)]) for z, r in rows]
        skin("metal", round_([(.02, .245), (-.10, .270), (-.40, .262), (-.72, .190), (-.74, .150)]))
        b = np.arange(18)/18*2*np.pi
        pos, nor, t = tube(np.column_stack([ex+np.cos(b)*.232, ey+np.sin(b)*.232, np.full(18, ez+.02)]), .030, 6, 1, up=(0, 0, 1), closed=True)
        n.add("fan", pos, nor, t, "x")
        for mat, r, z in (("metal_deep", .225, -.06), ("snot", .150, -.745)):  # the well at the front; the glow behind
            q = np.vstack([np.column_stack([ex+np.cos(b)*r, ey+np.sin(b)*r, np.full(18, ez+z)]), [(ex, ey, ez+z)]])
            n.add(mat, q, np.tile([0, 0, 1. if mat == "metal_deep" else -1.], (19, 1)), [[i, (i+1) % 18, 18] for i in range(18)], "x")
        for i in range(9):
            c0, c1 = i/9*2*np.pi, i/9*2*np.pi+.34
            q = np.array([(ex+np.cos(c0)*.05, ey+np.sin(c0)*.05, ez-.04), (ex+np.cos(c0)*.205, ey+np.sin(c0)*.205, ez-.04), (ex+np.cos(c1)*.205, ey+np.sin(c1)*.205, ez-.05)])
            n.add("fan", q, np.tile([0, 0, 1.], (3, 1)), [[0, 1, 2]], "x")
        skin("hull_yellow", round_([(.03, .001), (.02, .035), (-.04, .055)], 10), True, [(ex, ey, ez-.2)]*3)
        wing("hull_deep", [(ex, ey+.22, ez-.12), (ex, -.05, ez-.20)], (.42, .42), (.03, .03), (1, 0, 0))

    # The fin: tall, a yellow edge, and a throwing star where an airline has its bird.
    fin = [(0, .36, -2.05), (0, 1.22, -2.72)]
    wing("hull_green", fin, (.80, .34), (.045, .024), (1, 0, 0))
    wing("hull_yellow", [np.add(p, (0, .01, .03)) for p in fin], (.13, .10), (.048, .032), (1, 0, 0))
    for s in (-1, 1):
        r = np.tile([.155, .050], 4)
        c = np.arange(8)/8*2*np.pi+.2
        v, t = fill(np.column_stack([np.cos(c)*r, np.sin(c)*r]), .5)
        n.add("hull_yellow", np.column_stack([np.full(len(v), s*.050), .80+v[:, 1], -2.74+v[:, 0]]), np.tile([float(s), .15, 0], (len(v), 1)), t, "x")
    # It is a snot rocket: a drip at the end of his nose.
    nose = (np.array([.016, 1.6625, .1235])-mid)*big
    path = nose+np.array([(0, .012, 0), (.003, -.018, .012), (.004, -.055, .018), (.003, -.090, .016)])
    pos, nor, t = tube(path, [.010, .016, .017, .030], 8, 1, up=(0, 0, 1))
    n.add("snot", pos, nor, t, "x")
    k = np.arange(10)/9*np.pi
    skin("snot", [np.column_stack([path[-1][0]+np.sin(y)*.034*np.cos(b), np.full(10, path[-1][1]-.012+np.cos(y)*.040), path[-1][2]+np.sin(y)*.034*np.sin(b)]) for y in k for b in [np.arange(10)/10*2*np.pi]], True, [path[-1]-(0, .012, 0)]*10)
    plain(n, "snot_rocket", FINE)
    print("snot_rocket:", sum(len(b[2]) for bits in n.got.values() for b in bits), "triangles")


OUTFIT = dict(pieces=["head_mac", "torso_mac_tee", "torso_mac_jacket", "belt_mac_sash", "legs_civ_trousers_soot", "legs_start_wraps", "feet_tabi_waraji"],
              dyes=dict(skin=SKIN, cloth_soot="27325A"), scale=1.1, weapon="newspaper", offhand="", default_build=dict(broad=.35, bulk=.15))
ROWS = [dict(file="head_mac.glb", slot="head", hides_regions=["head_top", "face_upper", "face_lower"], hides_slots=["hair", "face"]),
        dict(file="torso_mac_tee.glb", slot="torso", hides_regions=["torso", "neck", "upper_arms"], hides_slots=[]),
        dict(file="torso_mac_jacket.glb", slot="cloak", hides_regions=[], hides_slots=[]),
        dict(file="belt_mac_sash.glb", slot="skirt", hides_regions=[], hides_slots=[]),
        dict(file="face_mac_specs.glb", slot="face", hides_regions=[], hides_slots=[])]


def rows():
    path = tm.ROOT/"mod_manifest.json"
    m = json.loads(path.read_text())
    at = {r["file"]: i for i, r in enumerate(m["pieces"])}
    for r in ROWS:
        if r["file"] in at:
            m["pieces"][at[r["file"]]] = r
        else:
            m["pieces"].append(r)
    m["outfits"]["mac"] = OUTFIT
    path.write_text(json.dumps(m, ensure_ascii=False, separators=(",", ":"))+"\n")
    path = tm.ROOT/"weapons.json"
    text = path.read_text()
    if '"newspaper"' not in text:  # one line more; the rest of the file stays as it is
        path.write_text(text.rstrip().removesuffix("}").rstrip()+',\n "newspaper": {"grip": [0, 0, 0], "axis": [0, 1, 0], "tip": 0.51, "butt": 0.1}\n}\n')


if __name__ == "__main__":
    b = Body()
    face = head(b.names)
    spare_specs(b.names)
    clothes(b)
    newspaper()
    rocket(face)
    for f, blob in tm.outputs.items():
        f.write_bytes(blob)
    rows()
