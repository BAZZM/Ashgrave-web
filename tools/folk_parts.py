#!/usr/bin/env python3
"""The townsfolk's own faces, hair and beards (models/mod_head_face_folk_*.glb, mod_hair_folk_*.glb, mod_mask_folk_*.glb), made
from numbers with the solids and flat shapes of mac_parts.py. A face is a row of FACES: how the head differs from the plain one,
then its eyes, brows, mouth and lines. Who wears which is FOLK in tools/tailor_import.py, which also has the pieces' manifest rows
and colours what is drawn on the skin to suit it (complexion()).

Run this file (`pip install bpy`), then tools/tailor_cast.py and `node tools/low_figures.mjs`. Names after the command make only
those: `python3 tools/folk_parts.py nan bob`. Everything is drawn at Harry's size and shrunk at the end (FIT) to go under the hats."""
import sys
import numpy as np
import tailor_modular as tm
import mac_parts as mp
from mac_parts import ell, cap, mix, front, grad, radial, spline, stroke, fill, hexes, tube, UP, C

mp.COL.update(skin="D9A07C", face="D9A07C", blush="D08A6C", crease="8A4F3E", lip="B96B59", iris="7A4C2C", eye_white="FBF8F0", hair="33272A", strand="1E181C",
              brow="2A2024", stubble="BE8C70", scarf="7A302A", scarf_fold="54221F", brass="D9A441", blood_dark="B3342A", cloth_bone="C9BEA6", tooth="FBF8F0")
mp.FINE |= set("face strand brow scarf_fold".split())
FIT, ABOUT = np.array([.945, .965, .935]), np.array([0, 1.72, -.018])
DISC = np.column_stack([np.cos(np.arange(14)/14*2*np.pi), np.sin(np.arange(14)/14*2*np.pi)])


class Bit(mp.Piece):
    def save(self, name):
        for bits in self.got.values():
            for i, (pos, nor, t, w, sh) in enumerate(bits):
                pos = np.array(pos)
                if name.startswith("head_") or name.endswith("wisps"):  # a crown low enough for the city's hats
                    pos[:, 1] -= .24*np.clip(pos[:, 1]-1.775, 0, None)
                bits[i] = (ABOUT+(pos-ABOUT)*FIT, nor, t, w, sh)
        super().save(name)


# ------------------------------------------------------------------ heads

def solid(s):
    """The head's solid: Harry's, bent by the row."""
    g = lambda k, d: np.array(s.get(k, d), float)
    skull, jaw, chin = g("skull", (.095, .106, .120)), g("jaw", (.076, .098, .088)), g("chin", (0, 1.568, .060, .040, .029, .033))
    cheek, nose = g("cheek", (.052, 1.674, .056, .030, .027, .034)), g("nose", (1.678, .124, .0125))
    ridge, socket, bridge = s.get("ridge", .008), s.get("socket", .018), s.get("bridge", .0085)

    def sdf(p):
        d = ell(p, (0, 1.752, -.014), skull)
        d = mix(d, ell(p, (0, 1.652, .010), jaw), .035)
        d = mix(d, ell(p, chin[:3], chin[3:]), .032)
        for m in (-1, 1):
            d = mix(d, ell(p, cheek[:3]*(m, 1, 1), cheek[3:]), .022)
            if ridge:
                d = mix(d, cap(p, (m*.018, 1.744, .096), (m*.064, 1.742, .070), ridge+.004, ridge+.002), .02)
            d = -mix(-d, ell(p, (m*.041, 1.704, .130), (.031, .024, socket)), .014)
            for q in s.get("lumps", ()):
                d = mix(d, ell(p, np.array(q[:3])*(m, 1, 1), np.array(q[3:])), .022)
        ny, nz, nr = nose
        if s.get("hook"):
            d = mix(d, ell(p, (0, 1.708, nz-.010), (.009, .017, .013)), .012)
        d = mix(d, cap(p, (0, 1.732, .099), (0, ny+.004, nz-.004), bridge, nr*.9), .016)
        d = mix(d, ell(p, (0, ny-.002, nz+.004), (nr*1.15, nr, nr*1.2)), .010)
        for m in (-1, 1):
            d = mix(d, ell(p, (m*nr*1.12, ny-.005, nz-.012), (nr*.72, nr*.68, nr)), .008)
        return d
    return sdf


def flesh(h, sdf, ny, ear):
    """The skin all round and both ears; round the nose it has no ink line, which would read as a moustache."""
    far, close = hexes((-3.2, -3.2), (3.2, 3.2), .42), hexes((-1.5, -1.75), (1.5, 1.2), .138)
    egg = lambda q: np.hypot(q[:, 0], (q[:, 1]+.36)/1.12)  # close points on the face and jaw, wide ones where the hair is
    ra, rb = egg(far), egg(close)
    ring = np.arange(18)/18*2*np.pi
    v, t = fill(np.column_stack([np.cos(ring), np.sin(ring)])*2.95, .05, np.concatenate([far[(ra > 1.24) & (np.linalg.norm(far, axis=1) < 2.75)], close[rb < 1.12]]))
    a = np.linalg.norm(v, axis=1)
    p = radial(np.column_stack([v[:, 0]*np.sinc(a/np.pi), v[:, 1]*np.sinc(a/np.pi), np.cos(a)]), sdf)
    n = grad(sdf, p)
    c = p[t].mean(1)
    mid = (np.abs(c[:, 0]) < .045) & (c[:, 1] > ny-.052) & (c[:, 1] < 1.76) & (c[:, 2] > .06)
    # the crown at the back is closed with a fan
    k = np.arange(18)
    back = radial(np.array([[0, 0, -1.]]), sdf)
    h.add("skin", np.vstack([p, back]), np.vstack([n, [0, 0, -1]]), np.vstack([t[~mid], np.column_stack([k, (k+1) % 18, np.full(18, len(p))])]), "head")
    h.add("face", p, n, t[mid], "head")
    # the nose is drawn, not shaded: round it every point looks to the light (set last: add() winds triangles by the normals)
    k = np.clip(2.6-1.6*np.hypot(p[:, 0]/.034, (p[:, 1]-ny-.014)/.050), 0, 1)*(p[:, 2] > .05)
    n = n*(1-k)[:, None]+UP*k[:, None]
    n /= np.linalg.norm(n, axis=1)[:, None]
    for mat, m in (("skin", np.vstack([n, [0, 0, -1]])), ("face", n)):
        q = h.got[mat][0]
        h.got[mat][0] = (q[0], m, *q[2:])
    for s in (-1, 1):
        line = spline([(0, -.026), (.012, -.018), (.017, .004), (.015, .022), (.004, .030), (-.008, .022), (-.010, 0), (-.007, -.020)], 2, True)*ear
        m = len(line)
        q = np.array([s*.090, 1.700, -.004])+np.column_stack([s*(.014+.55*line[:, 0]), line[:, 1], -line[:, 0]*.95])
        nn = np.tile([s*.75, .15, .55], (m, 1))
        mid_ = q.mean(0)-(s*.004, 0, 0)
        i = np.arange(m)
        h.add("skin", np.vstack([q, mid_]), np.vstack([nn, nn[:1]]), np.column_stack([i, (i+1) % m, np.full(m, m)]), "head")
        q2 = q-(s*.016, 0, .004)
        rr = np.concatenate([q, q2])
        out = rr-rr.mean(0)
        h.add("skin", rr, out/np.linalg.norm(out, axis=1)[:, None], np.concatenate([[[j, (j+1) % m, m+j], [(j+1) % m, m+(j+1) % m, m+j]] for j in i]), "head")
        inner = spline([(.004, .017), (.008, .004), (.003, -.010)], 2)*ear
        s1 = stroke(inner, [.0006, .0034, .0008])
        w, tt = fill(s1, .02)
        h.add("crease", np.array([s*.090, 1.700, -.004])+np.column_stack([s*(.016+.55*w[:, 0]), w[:, 1], -w[:, 0]*.95]), np.tile(nn[:1], (len(w), 1)), tt, "head")


def face(names, who, s):
    h = Bit(names)
    sdf = solid(s)
    ny = s.get("nose", (1.678,))[0]
    flesh(h, sdf, ny, s.get("ear", 1.0))

    def lay(mat, poly, lift, step=.012, nor=None):
        v, t = fill(poly, step)
        p = front(v, sdf)
        n = grad(sdf, p)
        h.add(mat, p+n*lift, n, t, "head")
        if nor is not None:  # set last: add() winds triangles by the normals
            q = h.got[mat][-1]
            h.got[mat][-1] = (q[0], np.tile(nor, (len(p), 1)), *q[2:])

    def line(pts, wide, lift=.0030, mat="crease", n=4):
        lay(mat, stroke(spline(pts, n), wide), lift, .03)

    def wrap(mat, poly, lift, step=.022, scale=.10):  # drawn round the head: degrees, height
        v, t = fill(np.asarray(poly, float)*(np.pi/180*scale, 1), step)
        az = v[:, 0]/scale
        d = np.column_stack([np.sin(az), 0*az, np.cos(az)])
        p = mp.trace(sdf, d*.4+np.column_stack([0*az, v[:, 1], 0*az]), -d)
        n = grad(sdf, p)
        h.add(mat, p+n*lift, n, t, "head")

    if s.get("stubble"):
        top = spline([(-84, 1.672), (-60, 1.624), (-42, 1.618), (-26, 1.630), (0, 1.600), (26, 1.630), (42, 1.618), (60, 1.624), (84, 1.672)], 3)
        low = spline([(84, 1.622), (62, 1.578), (30, 1.548), (0, 1.542), (-30, 1.548), (-62, 1.578), (-84, 1.622)], 3)
        wrap("stubble", np.concatenate([top, low]), .0024, .016)
    e = dict(x=.0400, y=1.7045, w=.0225, top=.0150, low=.0125, tilt=.003, iris=.0118, lid=0., line=.0034, lash=.004, look=0., white=1.)
    e.update(s.get("eye", {}))
    b = dict(y=1.7455, arch=.007, end=-.006, inn=-.002, thick=.0042, x0=.015, x1=.070, cock=0.)
    b.update(s.get("brow", {}))
    for m in (-1, 1):
        q = lambda pts: np.asarray(pts, float)*(m, 1)
        ex, ey, w = e["x"], e["y"], e["w"]
        if e.get("arc"):  # shut with laughing
            a = spline([(ex-w, ey-.006), (ex-w*.5, ey+.0035), (ex+.001, ey+.0068), (ex+w*.55, ey+.0030), (ex+w*1.08, ey-.0085)], 4)
            lay("ink", q(stroke(a, [.0012, .0036, .0042, .0036, .0010])), .0040, .03)
            line(q([(ex-w*.5, ey-.0125), (ex, ey-.0105), (ex+w*.6, ey-.0135)]), [.0003, .0012, .0003])
        else:
            peak = e["top"]*(1-e["lid"])
            up = spline([(ex-w, ey-.0045), (ex-w*.58, ey+peak*.66), (ex+w*.02, ey+peak), (ex+w*.66, ey+peak*.72), (ex+w*1.04, ey+e["tilt"]-.001)], 4)
            dn = spline([(ex+w*1.04, ey+e["tilt"]-.001), (ex+w*.62, ey-e["low"]*.80), (ex, ey-e["low"]), (ex-w*.62, ey-e["low"]*.82), (ex-w, ey-.0045)], 4)
            lay("eye_white", q(np.concatenate([up[:-1], dn[:-1]])), .0026, .014, UP)

            def lids(p):  # what the lids cover is cut away
                p = np.array(p)
                p[:, 1] = np.minimum(p[:, 1], np.interp(p[:, 0], up[:, 0], up[:, 1])-.0003)
                p[:, 1] = np.maximum(p[:, 1], np.interp(p[:, 0], dn[::-1, 0], dn[::-1, 1])+.0003)
                return p
            at = np.array([ex-.0012+e["look"]*m, ey+.0005])
            r = e["iris"]*np.array([.92, 1.06])
            lay("ink", q(lids(at+DISC*r)), .0036, .02, UP)
            lay("iris", q(lids(at+(0, -.0008)+DISC*r*.82)), .0044, .02, UP)
            lay("ink", q(lids(at+DISC*r*.46)), .0052, .02, UP)
            lay("eye_white", at*(m, 1)+(-.0034, .0040*(1-e["lid"]))+DISC[::2]*.0029, .0060, .02, UP)
            t = e["line"]
            lash = np.concatenate([up, up[-1:]+[(e["lash"], .0012+e["lash"]*.45)]]) if e["lash"] else up
            lay("ink", q(stroke(lash+(0, .0004), [t*.35, t*.85, t, t*1.05, t*.75, t*.1])), .0060, .03)
            lay("crease", q(stroke(dn-(0, .0004), [.0004, .0009, .0010, .0009, .0004])), .0050, .03)
            line(q([(ex-w*.55, ey+e["top"]*.90+.0062), (ex+.002, ey+e["top"]+.0060), (ex+w*.95, ey+e["top"]*.5+.0068)]), [.0003, .0011, .0004])
        up_ = b["y"]+(b["cock"] if m > 0 else 0)
        c = spline([(b["x0"], up_+b["inn"]), (b["x0"]+.016, up_+b["arch"]*.7), (b["x0"]+.034, up_+b["arch"]), (b["x1"], up_+b["end"])], 5)
        lay("brow", q(stroke(c, [b["thick"]*.35, b["thick"]*.95, b["thick"], b["thick"]*.75, .0006])), .0042, .016)
        if s.get("bushy"):  # hairs over the edge
            for x, dy in ((.024, .006), (.040, .0075), (.055, .006)):
                line(q([(x-.006, up_+b["arch"]*.6), (x+.002, up_+b["arch"]+dy)]), [.0028, .0006], .0050, "brow", 2)
        lines = s.get("lines", "")
        if "blush" in lines:
            lay("blush", q(spline([(.046, 1.668), (.058, 1.673), (.069, 1.665), (.066, 1.653), (.055, 1.649), (.046, 1.656)], 3, True)), .0018, .02)
        if "bags" in lines:
            line(q([(ex-w*.75, ey-e["low"]-.0040), (ex, ey-e["low"]-.0072), (ex+w*.8, ey-e["low"]-.0030)]), [.0004, .0015, .0004])
        if "folds" in lines:
            line(q([(.0250, ny-.006), (.0375, ny-.022), (.0450, ny-.044)]), [.0004, .0018, .0004])
        if "crow" in lines:
            for dy, k in ((.004, .5), (-.003, 0), (-.010, -.6)):
                line(q([(ex+w+.0085, ey+dy*.6), (ex+w+.0185, ey+dy+k*.006)]), [.0010, .0003], n=2)
        if "fore" in lines:
            for y, x in ((1.7690, .030), (1.7800, .024)):
                line(q([(0, y), (x*.6, y+.0016), (x, y-.0012)]), [.0010, .0011, .0003])
        if "frown" in lines:
            line(q([(.0085, 1.7520), (.0068, 1.7400)]), [.0005, .0015], n=2)
        if "hollow" in lines:
            line(q([(.0600, 1.6560), (.0520, 1.6400), (.0500, 1.6240)]), [.0004, .0016, .0004])
        if "freckles" in lines:
            for x, y in ((.030, 1.668), (.040, 1.6625), (.050, 1.669)):
                lay("blush", q(np.array([x, y])+DISC[::2]*.0019), .0022, .02)
        nr = s.get("nose", (0, 0, .0125))[2]
        if m > 0:  # the nose's own shade: down its far side and under the tip
            lay("blush", spline([(.0042, ny+.030), (.0070, ny+.012), (nr*1.35, ny-.004), (nr*1.75, ny-.0125), (nr*.6, ny-.0160), (-nr*.8, ny-.0165), (nr*.5, ny-.0085), (nr*.62, ny+.004)], 3, True), .0018, .02, UP)
        line(q([(nr*1.45, ny-.0150), (nr*.95, ny-.0185), (nr*.42, ny-.0155)]), [.0003, .0019, .0003], .0024)
        line(q([(nr*2.02, ny+.002), (nr*2.20, ny-.007), (nr*1.85, ny-.0140)]), [.0003, .0011, .0003], .0024)
    if "mole" in s.get("lines", ""):
        lay("ink", np.array([.036, 1.634])+DISC[::2]*.0024, .0030, .02)
    if "scar" in s.get("lines", ""):
        line([(-.060, 1.752), (-.050, 1.720), (-.046, 1.690), (-.050, 1.662)], [.0006, .0022, .0020, .0004], .0064)
    mouth(lay, line, dict(dict(y=1.6160, w=.031, c=.004, skew=0., lip=.0085, open=0.), **s.get("mouth", {})))
    h.save("head_face_folk_"+who)


def mouth(lay, line, k):
    y, w, c, sk = k["y"], k["w"], k["c"], k["skew"]
    if k["open"]:  # laughing: dark, a row of teeth, a tongue
        o = k["open"]
        top = spline([(-w, y+c), (-w*.5, y+c*.25), (0, y), (w*.5, y+c*.25), (w, y+c)], 4)
        low = spline([(w, y+c), (w*.82, y-o*.45), (w*.42, y-o*.94), (0, y-o), (-w*.42, y-o*.94), (-w*.82, y-o*.45), (-w, y+c)], 3)
        m = np.concatenate([top[:-1], low[:-1]])
        lay("ink", (m-m.mean(0))*(1.07, 1.10)+m.mean(0), .0024, .014)
        lay("lip", m, .0032, .014)
        d = min(.0085, o*.42)
        teeth = np.concatenate([top[1:-1]-(0, .0004), (top[2:-2]-(0, d))[::-1]])
        lay("tooth", teeth, .0044, .016, UP)
        if k.get("gap"):
            lay("ink", [(.0010, y-.0002), (.0075, y+.0003), (.0072, y-d-.0006), (.0014, y-d-.0008)], .0054, .02)
        line([(-w*.45, y-o-.0075), (0, y-o-.0095), (w*.45, y-o-.0075)], [.0003, .0014, .0003])
        for s in (-1, 1):
            line([(s*(w+.0050), y+c+.0085), (s*(w+.0085), y+c), (s*(w+.0050), y+c-.0085)], [.0003, .0016, .0003])
        return
    p = spline([(-w, y+c-sk), (-w*.52, y+c*.10-sk*.4), (0, y+k.get("mid", 0)), (w*.52, y+c*.10+sk*.4), (w, y+c+sk)], 5)
    f = k["lip"]
    if f:
        lay("lip", np.concatenate([p[2:-2], spline([(w*.70, y-f*.30+sk*.4), (w*.36, y-f), (0, y-f*1.12), (-w*.36, y-f), (-w*.70, y-f*.30-sk*.4)], 3)]), .0022, .014)
        if k.get("bow", 1):
            lay("lip", np.concatenate([spline([(-w*.80, y+c*.6+.0012-sk*.6), (-w*.26, y+f*.66), (0, y+f*.44), (w*.26, y+f*.66), (w*.80, y+c*.6+.0012+sk*.6)], 3), p[3:-3][::-1]]), .0024, .014)
    lay("ink", stroke(p, [.0005, .0014, .0018, .0016, .0006]), .0040, .03)
    for s in (-1, 1):
        up = c+s*sk
        if up > .001:
            line([(s*(w+.0040), y+up+.0075), (s*(w+.0068), y+up), (s*(w+.0040), y+up-.0065)], [.0003, .0014, .0003])
        elif up < -.001:
            line([(s*(w+.0020), y+up+.0010), (s*(w+.0050), y+up-.0070), (s*(w+.0040), y+up-.0125)], [.0003, .0014, .0003])
    line([(-.012, y-f-.0100), (0, y-f-.0118), (.012, y-f-.0100)], [.0003, .0012, .0003])


SOFT = dict(jaw=(.072, .086, .084), chin=(0, 1.581, .058, .031, .026, .031), ridge=0, nose=(1.680, .117, .0098), bridge=.0070, ear=.88)  # a woman's or a child's lines
FACES = dict(
    lass=dict(SOFT, eye=dict(w=.0235, top=.0185, low=.0145, iris=.0142, lash=.0062, line=.0038), brow=dict(y=1.7500, thick=.0028, arch=.0055, end=-.004),
              mouth=dict(w=.0230, c=.0042, lip=.0082), lines="blush"),
    lad=dict(jaw=(.076, .091, .086), chin=(0, 1.574, .061, .039, .028, .033), nose=(1.679, .121, .0112), eye=dict(top=.0150, lid=.16, low=.0110, iris=.0122, tilt=.0045),
             brow=dict(cock=.0075, thick=.0044, arch=.0075, inn=-.0035), mouth=dict(w=.030, c=.0030, skew=.0052, lip=.0062)),
    dame=dict(SOFT, jaw=(.075, .091, .086), chin=(0, 1.574, .061, .034, .028, .033), nose=(1.677, .122, .0105), bridge=.0082,
              eye=dict(w=.0230, top=.0135, low=.0098, iris=.0116, lid=.10, tilt=.0055, lash=.0050), brow=dict(y=1.7440, inn=-.0065, arch=.0070, end=-.001, thick=.0034),
              mouth=dict(w=.0235, c=-.0018, lip=.0080), lines="mole"),
    man=dict(jaw=(.081, .100, .090), chin=(0, 1.564, .063, .047, .030, .034), ridge=.011, nose=(1.675, .127, .0142), bridge=.0098,
             eye=dict(top=.0130, lid=.24, low=.0105, iris=.0112, tilt=-.0025, lash=0), brow=dict(y=1.7450, inn=.0015, arch=.0040, end=-.0085, thick=.0056),
             mouth=dict(w=.0310, c=-.0012, lip=.0060, bow=0), lines="bags folds", stubble=True),
    nan=dict(SOFT, jaw=(.079, .094, .086), chin=(0, 1.569, .061, .033, .027, .032), cheek=(.053, 1.664, .060, .034, .030, .034), nose=(1.673, .124, .0128),
             eye=dict(arc=True, w=.0225), brow=dict(y=1.7400, thick=.0032, inn=.0050, arch=.0085, end=-.006), mouth=dict(w=.0290, c=.0072, lip=.0055), lines="folds crow blush fore"),
    grandad=dict(skull=(.093, .108, .120), jaw=(.075, .100, .088), chin=(0, 1.560, .066, .036, .030, .034), ridge=.012, socket=.021, nose=(1.668, .134, .0152), bridge=.0098, hook=True,
                 ear=1.22, eye=dict(w=.0210, top=.0115, lid=.22, low=.0095, iris=.0098, tilt=-.0045, lash=0, line=.0030), brow=dict(y=1.7430, inn=-.0055, arch=.0060, end=-.0070, thick=.0068),
                 bushy=True, mouth=dict(y=1.6120, w=.0290, c=-.0030, lip=.0045, bow=0), lines="folds bags fore hollow frown"),
    gaffer=dict(skull=(.094, .107, .120), jaw=(.080, .096, .088), chin=(0, 1.564, .064, .040, .030, .034), cheek=(.054, 1.662, .060, .035, .031, .034), nose=(1.670, .131, .0160), bridge=.0092,
                ear=1.25, eye=dict(arc=True, w=.0225), brow=dict(y=1.7420, thick=.0060, inn=.0040, arch=.0085, end=-.0080), bushy=True,
                mouth=dict(y=1.6120, w=.0330, c=.0075, lip=.0045, bow=0), lines="folds crow fore blush"),
    rogue=dict(jaw=(.077, .096, .088), chin=(0, 1.567, .063, .041, .029, .034), ridge=.010, nose=(1.677, .126, .0128), bridge=.0098,
               eye=dict(top=.0140, lid=.26, low=.0100, iris=.0116, tilt=.0030, lash=0, look=.0016), brow=dict(y=1.7430, cock=.0070, inn=-.0045, arch=.0060, end=-.004, thick=.0052),
               mouth=dict(w=.0320, c=.0010, skew=-.0060, lip=.0055, bow=0), stubble=True, lines="scar"),
    bairn=dict(SOFT, skull=(.099, .108, .121), jaw=(.080, .084, .086), chin=(0, 1.584, .056, .030, .024, .030), cheek=(.052, 1.656, .058, .036, .032, .034), nose=(1.676, .112, .0092), bridge=.0055,
               ear=.98, eye=dict(y=1.6990, w=.0245, top=.0200, low=.0165, iris=.0156, lash=.0030, line=.0036), brow=dict(y=1.7500, thick=.0032, arch=.0060, end=-.003, inn=.001),
               mouth=dict(y=1.6260, w=.0240, c=.0060, open=.0170, gap=True), lines="blush freckles"),
    jolly=dict(skull=(.099, .106, .120), jaw=(.092, .092, .092), chin=(0, 1.566, .062, .046, .030, .034), cheek=(.057, 1.660, .058, .040, .035, .036), lumps=((.016, 1.562, .038, .050, .026, .044),),
               nose=(1.672, .128, .0160), eye=dict(w=.0205, top=.0140, low=.0100, iris=.0112, lash=.0020), brow=dict(y=1.7520, arch=.0085, inn=-.001, end=-.006, thick=.0052),
               mouth=dict(y=1.6240, w=.0390, c=.0090, open=.0250), lines="blush crow"),
    gaunt=dict(skull=(.092, .108, .120), jaw=(.069, .106, .086), chin=(0, 1.552, .064, .034, .032, .034), cheek=(.053, 1.680, .058, .028, .022, .034), ridge=.011, socket=.021,
               nose=(1.670, .131, .0118), bridge=.0092, hook=True, eye=dict(w=.0225, top=.0125, lid=.12, low=.0085, iris=.0098, tilt=.0055, lash=0), brow=dict(y=1.7410, inn=-.0080, arch=.0050, end=.0020, thick=.0046),
               mouth=dict(y=1.6080, w=.0275, c=-.0025, lip=.0042, bow=0), lines="hollow frown"),
    bold=dict(SOFT, jaw=(.077, .090, .086), chin=(0, 1.575, .061, .034, .028, .033), nose=(1.679, .121, .0108),
              eye=dict(w=.0240, top=.0170, low=.0110, lid=.20, iris=.0130, tilt=.0050, lash=.0070, line=.0042), brow=dict(y=1.7480, cock=.0060, arch=.0095, inn=-.004, end=-.004, thick=.0036),
              mouth=dict(w=.0290, c=.0050, skew=.0030, lip=.0105), lines="mole blush"),
)


# ------------------------------------------------------------------ hair

def wig(p, k=1.0):
    return ell(p, (0, 1.752, -.016), np.array([.1035, .1130, .1280])*k)


def lock(h, path, wide, thick, sdf=wig, mat="hair", lift=0., n=3):
    """A flat tapering strand laid on the hair, from a path near it."""
    c = spline(path, n)
    s = np.linspace(0, 1, len(c))
    w = np.interp(s, np.linspace(0, 1, len(wide)), wide)
    k = w/max(wide)*thick
    on = radial(c-C, sdf)
    nor = grad(sdf, on)
    d = np.gradient(on, axis=0)
    a = np.cross(nor, d)
    a /= np.linalg.norm(a, axis=1)[:, None]
    f = np.array([-1, -.55, 0, .55, 1])
    up = np.array([-.6, .75, 1, .75, -.6])
    rows = np.stack([on+a*(g*w)[:, None]+nor*(u*k+lift)[:, None] for g, u in zip(f, up)], 1)
    nn = np.stack([nor*.5+a*g for g in f], 1)
    nn /= np.linalg.norm(nn, axis=2)[..., None]
    h.add(mat, rows.reshape(-1, 3), nn.reshape(-1, 3), mp.grid(rows, False)[1], "head")


def strand(h, path, w=.0016, sdf=wig, lift=.0014):
    lock(h, path, [w*.3, w, w, w*.3], .0010, sdf, "strand", lift)


def blob(h, mat, c, r, n=8, m=5):
    """A round lump."""
    th = np.linspace(0, np.pi, m+1)
    ph = np.arange(n)/n*2*np.pi
    q = np.stack([np.sin(th)[:, None]*np.cos(ph), np.cos(th)[:, None]*np.ones(n), np.sin(th)[:, None]*np.sin(ph)], 2)
    r = np.broadcast_to(np.asarray(r, float), (3,))
    nor = (q/r).reshape(-1, 3)
    t = mp.grid(q, True)[1]
    pos = q.reshape(-1, 3)
    good = np.linalg.norm(np.cross(pos[t[:, 1]]-pos[t[:, 0]], pos[t[:, 2]]-pos[t[:, 0]]), axis=1) > 1e-6
    h.add(mat, np.array(c)+pos*r, nor/np.linalg.norm(nor, axis=1)[:, None], t[good], "head")


def rope(h, mat, path, r, n=8, flat=1., up=(0, 0, 1), k=3):
    p = spline(path, k)
    h.add(mat, *tube(p, np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(r)), r), n, flat, up), "head")


both = lambda q: np.concatenate([[(-a, y) for a, y in q[::-1]], q])
SHORT = both([(14, 1.803), (40, 1.795), (60, 1.768), (70, 1.735), (77, 1.690), (84, 1.690), (90, 1.722), (103, 1.724), (118, 1.665), (145, 1.625), (180, 1.610)])
BACK = both([(12, 1.806), (40, 1.800), (58, 1.775), (68, 1.735), (76, 1.705), (84, 1.712), (92, 1.728), (104, 1.722), (120, 1.665), (150, 1.630), (180, 1.625)])
PART = both([(4, 1.822), (18, 1.800), (36, 1.778), (54, 1.748), (68, 1.712), (80, 1.695), (95, 1.690), (115, 1.655), (145, 1.625), (180, 1.615)])


def combed(h, line, to, n=5):
    """Lines of the comb from the hairline to where the hair is gathered."""
    to = np.array(to, float)
    for a, y in line:
        d = np.array([np.sin(np.radians(a)), 0, np.cos(np.radians(a))])
        p0 = np.array([0, y, 0])+d*.1
        strand(h, [p0, p0*.55+to*.45+(0, .055, 0)+d*.02, p0*.15+to*.85+(0, .02, 0)])


def topknot(h):
    mp.shell(h, "hair", wig, BACK)
    combed(h, [(-62, 1.775), (-34, 1.808), (-8, 1.814), (20, 1.812), (48, 1.795), (74, 1.735)], (0, 1.855, -.075))
    blob(h, "cloth_bone", (0, 1.866, -.072), (.022, .014, .022))
    rope(h, "hair", [(0, 1.862, -.078), (0, 1.890, -.092), (0, 1.905, -.060), (0, 1.892, -.012), (0, 1.878, .012)], [.016, .020, .021, .017, .008], 8, 1.15)


def bun(h):
    mp.shell(h, "hair", wig, PART)
    for s in (-1, 1):
        lock(h, [(s*.004, 1.856, .060), (s*.050, 1.810, .080), (s*.086, 1.755, .052), (s*.100, 1.715, .010), (s*.080, 1.690, -.060)], [.006, .022, .026, .020, .008], .012)
        strand(h, [(s*.020, 1.860, .030), (s*.066, 1.810, .040), (s*.092, 1.765, .000), (s*.070, 1.740, -.090)], lift=.0030)
        strand(h, [(s*.024, 1.864, -.020), (s*.066, 1.820, -.050), (s*.040, 1.800, -.110)])
    blob(h, "hair", (0, 1.822, -.142), (.050, .046, .038), 10, 7)
    blob(h, "hair", (0, 1.826, -.176), (.026, .024, .016), 8, 5)
    rope(h, "brass", [(-.082, 1.862, -.140), (0, 1.830, -.156), (.070, 1.800, -.166)], [.0050, .0050, .0040], 6)
    blob(h, "blood_dark", (-.088, 1.865, -.139), .0125, 8, 6)


def tail(h):
    mp.shell(h, "hair", wig, PART)
    for s in (-1, 1):
        lock(h, [(s*.006, 1.856, .062), (s*.048, 1.806, .086), (s*.082, 1.745, .062), (s*.094, 1.680, .040), (s*.084, 1.600, .036)], [.006, .018, .017, .011, .001], .010)
        strand(h, [(s*.022, 1.864, .010), (s*.072, 1.812, .010), (s*.084, 1.750, -.060), (s*.030, 1.690, -.120)])
    blob(h, "blood_dark", (0, 1.672, -.140), (.022, .013, .020))
    rope(h, "hair", [(0, 1.685, -.128), (0, 1.660, -.160), (0, 1.570, -.176), (.006, 1.460, -.172), (.016, 1.385, -.178)], [.017, .026, .032, .026, .002], 8, 1.25)
    rope(h, "strand", [(.012, 1.640, -.184), (.014, 1.560, -.208), (.012, 1.470, -.198)], [.0006, .0020, .0006], 4)


def bob(h):
    full = lambda p: mix(wig(p, 1.03), ell(p, (0, 1.672, -.026), (.121, .090, .112)), .03)
    line = both([(0, 1.762), (24, 1.764), (44, 1.756), (52, 1.735), (57, 1.660), (62, 1.600), (90, 1.588), (130, 1.584), (180, 1.584)])
    mp.shell(h, "hair", full, line)
    for x in (-.052, -.020, .012, .044):
        strand(h, [(x*.5, 1.850, .070), (x*.9, 1.810, .100), (x*1.04, 1.772, .100)], .0018, full)
    for s in (-1, 1):
        strand(h, [(s*.060, 1.830, .020), (s*.105, 1.730, .020), (s*.108, 1.640, .016)], .0018, full)
        strand(h, [(s*.060, 1.830, -.060), (s*.090, 1.730, -.085), (s*.088, 1.630, -.080)], .0018, full)


def crop(h):
    mp.shell(h, "hair", wig, SHORT)
    for path, wide in (
            ([(.060, 1.850, -.010), (.010, 1.895, .010), (-.060, 1.866, .030), (-.106, 1.786, .030)], [.002, .026, .026, .003]),
            ([(.070, 1.838, .030), (.020, 1.880, .065), (-.050, 1.850, .085), (-.094, 1.772, .066)], [.002, .025, .027, .002]),
            ([(.078, 1.818, .044), (.044, 1.856, .092), (-.014, 1.832, .116), (-.066, 1.768, .100)], [.002, .021, .024, .002]),
            ([(.084, 1.794, .050), (.062, 1.826, .092), (.022, 1.814, .116), (-.022, 1.776, .118)], [.002, .015, .017, .002]),
            ([(.066, 1.850, -.020), (.094, 1.815, .004), (.108, 1.775, .000), (.106, 1.735, .010)], [.010, .022, .018, .003]),
            ([(.030, 1.875, -.050), (.030, 1.850, -.110), (.020, 1.770, -.140), (.010, 1.680, -.136)], [.014, .034, .034, .004]),
            ([(-.030, 1.875, -.050), (-.060, 1.840, -.095), (-.070, 1.760, -.110), (-.066, 1.680, -.106)], [.014, .034, .034, .004])):
        lock(h, path, wide, .013)


def curly(h):
    mp.shell(h, "hair", lambda p: wig(p, .99), SHORT)
    rng = np.random.default_rng(4)
    for a, y, r in ((-52, 1.812, .034), (-26, 1.836, .036), (2, 1.832, .037), (30, 1.838, .036), (56, 1.808, .034), (-84, 1.775, .033), (86, 1.775, .033), (-70, 1.842, .036), (72, 1.844, .036),
                    (-116, 1.735, .036), (118, 1.735, .036), (-112, 1.808, .038), (114, 1.808, .038), (-150, 1.700, .037), (152, 1.700, .037), (180, 1.765, .040), (-148, 1.782, .040), (148, 1.784, .040), (180, 1.680, .034)):
        d = np.radians(a)
        c = radial(np.array([[np.sin(d)*.12, y-1.70, np.cos(d)*.12]]), wig)[0]
        blob(h, "hair", c+(0, .004, 0), r*rng.uniform(.92, 1.06, 3), 7, 5)
    for c, r in (((-.036, 1.848, .026), .046), ((.038, 1.850, .022), .046), ((-.036, 1.846, -.052), .050), ((.040, 1.844, -.054), .050), ((0, 1.856, -.012), .046)):
        blob(h, "hair", c, r, 7, 5)


def wisps(h):
    """What an old man has left: a ring over the ears and a few hairs across the top."""
    band = lambda p: mix(ell(p, (0, 1.690, -.034), (.108, .052, .110)), ell(p, (0, 1.660, -.060), (.082, .045, .082)), .03)
    mp.shell(h, "hair", band, both([(50, 1.76), (62, 1.750), (72, 1.728), (84, 1.722), (92, 1.722), (104, 1.705), (120, 1.655), (150, 1.628), (180, 1.625)]))
    for s in (-1, 1):
        for y, z, r in ((1.722, -.052, .024), (1.690, -.070, .026), (1.735, -.026, .017)):
            blob(h, "hair", (s*(.098 if z > -.06 else .088), y, z), (r*.8, r, r*1.15), 7, 5)
    top = lambda p: ell(p, (0, 1.752, -.014), (.0965, .108, .122))
    for a in (-.020, .006, .030):
        lock(h, [(.060, 1.835, a-.020), (.010, 1.870, a), (-.050, 1.845, a+.004), (-.086, 1.790, a-.012)], [.0010, .0034, .0034, .0008], .0030, top)


def plaits(h):
    mp.shell(h, "hair", wig, PART)
    for s in (-1, 1):
        lock(h, [(s*.004, 1.858, .058), (s*.046, 1.812, .084), (s*.080, 1.762, .062), (s*.098, 1.712, .020)], [.006, .022, .024, .012], .011)
        strand(h, [(s*.020, 1.864, .000), (s*.070, 1.818, .000), (s*.094, 1.760, -.026)])
        strand(h, [(s*.012, 1.862, -.050), (s*.050, 1.800, -.105), (s*.078, 1.720, -.090)])
        path = spline([(s*.098, 1.698, -.018), (s*.116, 1.650, -.004), (s*.112, 1.590, .030), (s*.092, 1.520, .066), (s*.088, 1.452, .082)], 4)
        for i in range(0, 15, 2):  # a plait is lumps, one over the next
            blob(h, "hair", path[i]+(s*.004*(1 if i % 4 else -1), 0, 0), (.0205-.0006*i, .0220, .0190-.0005*i), 6, 4)
        blob(h, "blood_dark", path[-2], (.0140, .0085, .0140), 7, 4)
        rope(h, "hair", [path[-2], path[-1]-(0, .012, 0), path[-1]-(0, .034, 0)], [.009, .012, .001], 6)


def low_long(h):
    """What shows under a hat or kerchief: a parting at the brow, locks before the ears, the nape."""
    mp.shell(h, "hair", lambda p: wig(p, .945), PART)
    for s in (-1, 1):
        lock(h, [(s*.034, 1.782, .104), (s*.058, 1.772, .092), (s*.080, 1.745, .064), (s*.092, 1.680, .044), (s*.082, 1.605, .040)], [.004, .016, .017, .012, .001], .006)


def low_short(h):
    mp.shell(h, "hair", lambda p: wig(p, .955), SHORT)
    for s in (-1, 1):
        lock(h, [(s*.090, 1.770, .050), (s*.094, 1.725, .036), (s*.092, 1.672, .034)], [.012, .013, .002], .006)


# ------------------------------------------------------------------ beards, spectacles, a scarf

JAW = dict(FACES["man"], stubble=False, lumps=((.030, 1.590, .040, .040, .032, .040),))


def patch(h, mat, poly, sdf, step, turn=.012, scale=.10):
    """A piece of a solid's skin, cut out round the head (degrees, height), its edge turned in."""
    q = np.asarray(poly, float)*(np.pi/180*scale, 1)
    v, t = fill(q, step)
    az = v[:, 0]/scale
    d = np.column_stack([np.sin(az), 0*az, np.cos(az)])
    p = mp.trace(sdf, d*.4+np.column_stack([0*az, v[:, 1], 0*az]), -d)
    n = grad(sdf, p)
    h.add(mat, p, n, t, "head")
    m = len(q)
    i = np.arange(m)
    rim = np.concatenate([p[:m], p[:m]-n[:m]*turn])
    out = p[:m]-np.array([(p[max(j-1, 0)]+p[(j+1) % m])/2 for j in range(m)])
    nn = np.tile(n[:m]+out*20, (2, 1))
    back = np.concatenate([p[:m]-n[:m]*turn, p[:m]-n[:m]*turn*1.6+(p.mean(0)-p[:m])*.10])  # and a little of its back, for the ink line
    h.add(mat, back, np.tile(-n[:m], (2, 1)), np.concatenate([np.column_stack([i, (i+1) % m, m+i]), np.column_stack([(i+1) % m, m+(i+1) % m, m+i])]), "head")
    h.add(mat, rim, nn/np.linalg.norm(nn, axis=1)[:, None], np.concatenate([np.column_stack([i, (i+1) % m, m+i]), np.column_stack([(i+1) % m, m+(i+1) % m, m+i])]), "head")


def whiskers(h, r=.0100, drop=0.):
    """A moustache, parted under the nose."""
    for s in (-1, 1):
        rope(h, "hair", [(s*.002, 1.6440, .124), (s*.018, 1.6425, .124), (s*.036, 1.6310, .112), (s*(.049+drop*.1), 1.6140-drop, .096)], [r*.75, r, r*.85, .0012], 7, 1.0)


def beard(h, grow=.012, low=1.530, long_=False):
    base = solid(JAW)
    sdf = lambda p: base(p)-grow
    top = spline([(-86, 1.700), (-74, 1.668), (-54, 1.630), (-36, 1.628), (-25, 1.630), (-15, 1.6050), (0, 1.6010), (15, 1.6050), (25, 1.630), (36, 1.628), (54, 1.630), (74, 1.668), (86, 1.700)], 2)
    bot = spline([(90, 1.640), (74, 1.588), (45, low+.018), (15, low), (-15, low), (-45, low+.018), (-74, 1.588), (-90, 1.640)], 2)
    patch(h, "hair", np.concatenate([top, bot]), sdf, .020)
    whiskers(h)
    if long_:
        rope(h, "hair", [(0, 1.592, .066), (0, 1.555, .078), (0, 1.500, .092), (0, 1.440, .098), (.004, 1.375, .092)], [.030, .046, .044, .030, .001], 10, 1.10)
        for x in (-.016, .014):
            rope(h, "strand", [(x, 1.560, .121), (x*.9, 1.500, .134), (x*.3, 1.430, .126)], [.0005, .0018, .0005], 4)
    else:
        for x in (-.018, .000, .018):
            strand(h, [(x, 1.590, .12), (x*.9, 1.565, .12), (x*.6, 1.545, .10)], .0016, sdf, .0010)


def tache(h):
    whiskers(h, .0125, -.012)


def specs(h):
    for s in (-1, 1):
        t = np.arange(18)/18*2*np.pi
        x, y = s*.0410+np.cos(t)*.0270, 1.7030+np.sin(t)*.0255
        h.add("brass", *tube(np.column_stack([x, y, .1235-1.7*np.abs(x)**2-(1.703-y)*.08]), .0024, 4, 1., (0, 0, 1), True, True), "head")
        rope(h, "brass", [(s*.0665, 1.706, .115), (s*.0850, 1.711, .080), (s*.1010, 1.712, .030), (s*.1020, 1.700, -.004)], [.0024, .0026, .0022], 4)
        v, tt = fill([(s*.041-.016, 1.700), (s*.041-.011, 1.700), (s*.041-.001, 1.717), (s*.041-.006, 1.717)], .03)
        h.add("glint", np.column_stack([v, np.full(len(v), .1245-1.7*.041**2)]), np.tile(UP, (len(v), 1)), tt, "head")
    rope(h, "brass", [(-.0145, 1.706, .1235), (0, 1.7110, .1285), (.0145, 1.706, .1235)], [.0024, .0024], 4)


def scarf(h):
    """A cloth over nose and mouth, tied behind."""
    base = solid(dict(FACES["lad"], nose=(1.676, .131, .0150), lumps=((.028, 1.60, .050, .040, .040, .044),)))
    sdf = lambda p: base(p)-.009
    a = np.linspace(-180, 180, 25)[:-1]
    y1 = 1.668+.018*np.exp(-(a/30)**2)
    y0 = 1.545+.075*np.clip((np.abs(a)-55)/60, 0, 1)
    az = np.radians(a)
    d = np.column_stack([np.sin(az), 0*az, np.cos(az)])
    rows = []
    for k, out in ((0, -.006), (.02, 0), (.25, .001), (.5, .002), (.75, .001), (.98, 0), (1, -.008)):
        y = y1*(1-k)+y0*k
        p = mp.trace(sdf, d*.4+np.column_stack([0*az, np.maximum(y, 1.575+.0*a), 0*az]), -d)
        p[:, 1] = y
        rows.append(p+d*out)
    q = np.stack(rows)
    n, t = mp.grid(q, True)
    n = np.where(((n*np.tile(d, (7, 1))).sum(1) < 0)[:, None], -n, n)
    h.add("scarf", q.reshape(-1, 3), n, t, "head")
    foot = np.stack([q[-1], q[-1]*(.9, 1, .9)+(0, .02, 0)])
    h.add("scarf", foot.reshape(-1, 3), -np.tile(d, (2, 1)), mp.grid(foot, True)[1], "head")
    for x0, y, x1, y2 in ((-.055, 1.648, .030, 1.612), (-.045, 1.620, .040, 1.584)):
        lock(h, [(x0, y, .10), ((x0+x1)/2, (y+y2)/2-.006, .12), (x1, y2, .10)], [.0006, .0020, .0006], .0010, sdf, "scarf_fold", .0030)
    blob(h, "scarf", (0, 1.640, -.128), (.022, .018, .016))
    for s in (-1, 1):
        rope(h, "scarf", [(0, 1.640, -.130), (s*.030, 1.600, -.156), (s*.045, 1.520, -.160)], [.010, .018, .012], 6, .4, (0, 0, 1))


HAIR = dict(hair_folk_topknot=topknot, hair_folk_bun=bun, hair_folk_tail=tail, hair_folk_bob=bob, hair_folk_crop=crop, hair_folk_curly=curly, hair_folk_wisps=wisps, hair_folk_plaits=plaits,
            locks_folk_long=low_long, locks_folk_short=low_short, beard_folk_full=beard, beard_folk_long=lambda h: beard(h, .010, 1.545, True), beard_folk_tache=tache,
            mask_folk_specs=specs, mask_folk_scarf=scarf)


if __name__ == "__main__":
    only = set(sys.argv[1:])
    body = mp.Body()
    for k, s in FACES.items():
        if not only or k in only:
            face(body.names, k, s)
    for k, f in HAIR.items():
        if not only or k.split("_")[-1] in only or k in only:
            h = Bit(body.names)
            f(h)
            h.save(k)
    for f, blob_ in tm.outputs.items():
        f.write_bytes(blob_)
