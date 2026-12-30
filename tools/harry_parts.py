#!/usr/bin/env python3
"""Harry the tradesman (docs/HARRY.md): his head with the cap and the rimless glasses, and his knitted quarter-zip
(models/mod_head_harry.glb, mod_torso_harry.glb), and his rows in models/mod_manifest.json. Made from numbers with the same
solids, flat shapes and tailoring as Mac (mac_parts.py). Run it, then `node tools/low_figures.mjs`. Needs `pip install bpy`."""
import json
import numpy as np
import tailor_modular as tm
import mac_parts as mp
from mac_parts import ell, cap, mix, front, grad, trace, spline, stroke, fill, tube, UP, ARMS

SKIN = "EDBB9A"
mp.COL.update(skin_harry=SKIN, h_stubble="D3A084", h_blush="EDAF91", h_crease="9A5A45", h_lens="F6D0B6", h_iris="5E7F86", h_lip="D3917B", h_hair="3E2B20",
              h_face=SKIN, cap_dark="2B3452", cap_under="171B2C", cap_seam="4C5884", h_gold="D9A441", h_rim="F3E3C0", knit="5E8F62", knit_rib="3F6A48", knit_mark="7FAE7E",
              h_zip="C9CCD4", under="1B1E2C", under_edge="343A52")
mp.FINE |= set("h_face h_stubble h_blush h_crease h_lens h_iris h_lip h_gold h_rim cap_seam knit_mark h_zip under_edge".split())


def head_sdf(p):
    """A longer, leaner head than Mac's, at rest."""
    d = ell(p, (0, 1.752, -.014), (.097, .108, .122))
    d = mix(d, ell(p, (0, 1.652, .010), (.078, .100, .088)), .035)
    d = mix(d, ell(p, (0, 1.568, .060), (.043, .030, .034)), .032)  # chin
    for s in (-1, 1):
        d = mix(d, ell(p, (s*.052, 1.676, .056), (.030, .026, .034)), .02)  # cheekbone
        d = mix(d, cap(p, (s*.018, 1.742, .097), (s*.064, 1.741, .070), .013, .011), .02)  # brow
        d = -mix(-d, ell(p, (s*.040, 1.711, .128), (.031, .021, .022)), .014)  # eye socket
    d = mix(d, cap(p, (0, 1.733, .100), (0, 1.678, .125), .0095, .0135), .016)
    d = mix(d, ell(p, (0, 1.673, .130), (.0165, .0145, .018)), .010)
    for s in (-1, 1):
        d = mix(d, ell(p, (s*.0165, 1.669, .113), (.011, .010, .014)), .008)
    return d


def hair_sdf(p):
    return ell(p, (0, 1.752, -.016), (.1025, .112, .1265))


def cap_sdf(p):
    d = ell(p, (0, 1.765, -.012), (.116, .112, .138))
    return mix(d, ell(p, (0, 1.800, .040), (.094, .076, .086)), .03)


HAIR = [(-180, 1.605), (-140, 1.618), (-118, 1.655), (-104, 1.722), (-90, 1.722), (-84, 1.680), (-77, 1.684), (-71, 1.745), (-55, 1.80),
        (55, 1.80), (71, 1.745), (77, 1.684), (84, 1.680), (90, 1.722), (104, 1.722), (118, 1.655), (140, 1.618), (180, 1.605)]
EDGE = [(-180, 1.742), (-120, 1.748), (-60, 1.768), (0, 1.782), (60, 1.768), (120, 1.748), (180, 1.742)]


def head(names):
    h = mp.Piece(names)

    def lay(mat, poly, lift, step=.008, nor=None):
        v, t = fill(poly, step)
        p = front(v, head_sdf)
        n = grad(head_sdf, p)
        h.add(mat, p+n*lift, n if nor is None else np.tile(nor, (len(p), 1)), t, "head")

    def wrap(mat, poly, lift, step, scale=.10):
        """Drawn round the head: angle, height."""
        v, t = fill(np.asarray(poly, float)*(np.pi/180*scale, 1), step)
        az = v[:, 0]/scale
        d = np.column_stack([np.sin(az), 0*az, np.cos(az)])
        p = trace(head_sdf, d*.4+np.column_stack([0*az, v[:, 1], 0*az]), -d)
        n = grad(head_sdf, p)
        h.add(mat, p+n*lift, n, t, "head")

    mp.skin(h, head_sdf, "skin_harry")
    # Round the nose the ink line would show under its tip and read as a moustache: that part of the skin has none.
    p, n, t, w, sh = h.got["skin_harry"][0]
    c = p[t].mean(1)
    mid = (np.abs(c[:, 0]) < .045) & (c[:, 1] > 1.625) & (c[:, 1] < 1.76) & (c[:, 2] > .06)
    h.got["skin_harry"][0] = (p, n, t[~mid], w, sh)
    h.got["h_face"] = [(p, n, t[mid], w, sh)]
    # Light stubble: the jaw, and a shadow of it on the lip.
    top = spline([(-88, 1.680), (-76, 1.652), (-58, 1.622), (-42, 1.616), (-26, 1.628), (-10, 1.6015), (10, 1.6015), (26, 1.628), (42, 1.616), (58, 1.622), (76, 1.652), (88, 1.680)], 5)
    low = spline([(88, 1.625), (70, 1.588), (45, 1.557), (20, 1.543), (0, 1.541), (-20, 1.543), (-45, 1.557), (-70, 1.588), (-88, 1.625)], 5)
    wrap("h_stubble", np.concatenate([top, low]), .0012, .020)
    lay("h_stubble", np.concatenate([spline([(-.031, 1.6375), (-.017, 1.6505), (0, 1.6485), (.017, 1.6505), (.031, 1.6375)], 5)[:-1],
                                     spline([(.031, 1.6375), (.014, 1.6395), (0, 1.6375), (-.014, 1.6395), (-.031, 1.6375)], 5)[:-1]]), .0014)

    for s in (-1, 1):
        def m(q):
            return np.asarray(q, float)*(s, 1)
        lens = lens_line(s, .98, 28)
        lay("h_lens", lens, .0012, .018)
        # an easy eye: the lid rests on the iris
        ex, ey = .0400, 1.7095
        up = spline([(ex-.0230, ey-.0045), (ex-.013, ey+.0062), (ex+.002, ey+.0090), (ex+.016, ey+.0066), (ex+.0245, ey-.0010)], 5)
        dn = spline([(ex+.0245, ey-.0010), (ex+.013, ey-.0102), (ex-.001, ey-.0122), (ex-.014, ey-.0102), (ex-.0230, ey-.0045)], 5)
        eye = np.concatenate([up[:-1], dn[:-1]])
        lay("eye_white", m(eye), .0026, .009, UP)
        ang = np.arange(20)/20*2*np.pi
        disc = np.column_stack([np.cos(ang), np.sin(ang)])

        def under_lid(q):  # what the lids cover is cut away
            q = np.array(q)
            q[:, 1] = np.minimum(q[:, 1], np.interp(q[:, 0], up[:, 0], up[:, 1])-.0004)
            q[:, 1] = np.maximum(q[:, 1], np.interp(q[:, 0], dn[::-1, 0], dn[::-1, 1])+.0004)
            return q
        look = np.array([ex-.0010*1, ey-.0004])
        for mat, r, lift in (("ink", .0108, .0036), ("h_iris", .0089, .0044), ("ink", .0050, .0052)):
            lay(mat, m(under_lid(look+disc*r)), lift, .01, UP)
        lay("eye_white", look*(s, 1)+(-.0032, .0032)+disc*.0025, .0060, .01, UP)
        lay("ink", m(stroke(up+(0, .0004), [.0010, .0026, .0031, .0030, .0014])), .0060, .02)
        lay("h_crease", m(stroke(dn-(0, .0005), [.0005, .0009, .0009, .0004])), .0052, .02)
        lay("h_crease", m(stroke(up[3:-2]+(0, .0064), [.0003, .0011, .0004])), .0030, .02)
        # level brows, one a touch higher: he has a price in mind
        brow = spline([(.0145, 1.7395), (.027, 1.7450), (.046, 1.7480), (.062, 1.7440), (.0735, 1.7350)], 5)+(0, .0045 if s > 0 else 0)
        lay("h_hair", m(stroke(brow, [.0032, .0052, .0050, .0038, .0008])), .0042, .009)
        lay("h_blush", m(spline([(.047, 1.672), (.059, 1.676), (.069, 1.668), (.066, 1.656), (.055, 1.652), (.047, 1.660)], 5, True)), .0018, .009)
        lay("h_crease", m(stroke(spline([(.0175, 1.6605), (.0118, 1.6565), (.0062, 1.6595)], 5), [.0003, .0019, .0003])), .0024, .02)
        lay("h_crease", m(stroke(spline([(.0262, 1.6785), (.0284, 1.6700), (.0246, 1.6610)], 5), [.0003, .0011, .0003])), .0024, .02)
    # A closed smile that goes up on one side.
    line = spline([(-.0335, 1.6175), (-.018, 1.6140), (0, 1.6150), (.018, 1.6150), (.0340, 1.6235), (.0375, 1.6270)], 6)
    lay("h_lip", np.concatenate([line[2:-4]+(0, .0002), spline([(.026, 1.6145), (.013, 1.6035), (-.002, 1.6015), (-.017, 1.6050), (-.027, 1.6130)], 5)]), .0022, .008)
    lay("h_lip", np.concatenate([spline([(-.029, 1.6170), (-.010, 1.6232), (0, 1.6215), (.011, 1.6235), (.030, 1.6225)], 5), line[4:-5][::-1]]), .0024, .008)
    lay("ink", stroke(line, [.0005, .0014, .0017, .0016, .0017, .0006]), .0040, .02)
    lay("h_crease", stroke(spline([(.0415, 1.6365), (.0452, 1.6280), (.0425, 1.6190)], 5), [.0003, .0015, .0003]), .0030, .02)
    lay("h_crease", stroke(spline([(-.0385, 1.6225), (-.0405, 1.6165), (-.0385, 1.6110)], 5), [.0003, .0010, .0003]), .0030, .02)
    lay("h_crease", stroke(spline([(-.013, 1.5905), (0, 1.5885), (.013, 1.5905)], 5), [.0003, .0013, .0003]), .0024, .02)

    specs(h)
    mp.shell(h, "h_hair", hair_sdf, HAIR)
    the_cap(h)
    h.save("head_harry")


def lens_line(s, k=1.0, n=40):
    """A soft oblong lens, flat along the brow."""
    t = np.arange(n)/n*2*np.pi
    x, y = np.cos(t), np.sin(t)
    x, y = np.sign(x)*np.abs(x)**.62, np.sign(y)*np.abs(y)**.70
    return np.column_stack([s*(.0415+x*.0320*k), 1.7060+y*np.where(y > 0, .0215, .0265)*k])


def specs(h):
    """Rimless: a gold bridge, a gold corner at each hinge, gold arms; the lens itself is only its edge and its light."""
    def at(xy, dz=0):
        xy = np.asarray(xy, float)
        return np.column_stack([xy, mp.specs_z(xy[:, 0])+dz-(1.706-xy[:, 1])*.10])

    def bar(mat, path, r, n=5, **k):
        pos, nor, t = tube(path, r, n, **k)
        h.add(mat, pos, nor, t, "head")
    for s in (-1, 1):
        bar("h_rim", at(lens_line(s, 1.0, 28)), .0010, 3, up=(0, 0, 1), closed=True)
        bar("h_gold", at(spline([(s*.0560, 1.7285), (s*.0680, 1.7265), (s*.0755, 1.7185)], 4), .0010), .0022, up=(0, 0, 1))
        bar("h_gold", at(spline([(s*.0215, 1.7270), (s*.0140, 1.7255), (s*.0100, 1.7205)], 4), .0010), .0019, up=(0, 0, 1))
        z = mp.specs_z(.0765)
        arm = spline([(.0750, 1.7190, z), (.0860, 1.7195, z-.012), (.0985, 1.7190, .075), (.1080, 1.7175, .030), (.1110, 1.7150, -.005), (.1090, 1.7000, -.026)], 2)*(s, 1, 1)
        bar("h_gold", arm, np.interp(np.arange(len(arm)), [0, 3, len(arm)-1], [.0034, .0026, .0022]), 4)
        for x0, wide, y0, y1 in ((-.0265, .0028, -.0110, .0060), (-.0190, .0011, -.0050, .0100)):
            lo, hi = np.array([x0, y0]), np.array([x0+(y1-y0)*.55, y1])
            q = np.array([lo+(-wide, 0), lo+(wide, 0), hi+(wide, 0), hi+(-wide, 0)])+(.0415*s, 1.706)
            h.add("glint", at(q, .0012), np.tile(UP, (4, 1)), [[0, 1, 2], [0, 2, 3]], "head")
    bar("h_gold", at(spline([(-.0105, 1.7200), (-.004, 1.7235), (.004, 1.7235), (.0105, 1.7200)], 4), .0025), .0021, up=(0, 0, 1))


def the_cap(h):
    """A soft dark cap, its long flat peak a little up."""
    mp.shell(h, "cap_dark", cap_sdf, EDGE)
    seam = lambda path, r: h.add("cap_seam", *tube(path, r, 4, ends=False), "head")
    for a in (-90, -30, 30, 90, 150, 210):  # six panels, met under a button
        th = np.linspace(.06, 1.30, 12)
        d = np.column_stack([np.sin(th)*np.sin(np.radians(a)), np.cos(th), np.sin(th)*np.cos(np.radians(a))])
        p = mp.radial(d, cap_sdf)
        want = np.interp((a+180) % 360-180, *np.array(EDGE).T)
        p = p[p[:, 1] > want+.004]
        seam(p+grad(cap_sdf, p)*.0004, .0013)
    b = np.linspace(0, np.pi/2, 4)
    ring = np.arange(8)/8*2*np.pi
    top = mp.radial(np.array([[0, 1., 0]]), cap_sdf)[0]
    ball = np.stack([np.cos(b)[:, None]*np.cos(ring)[None]*.010, np.sin(b)[:, None]*np.ones((1, 8))*.007, np.cos(b)[:, None]*np.sin(ring)[None]*.010], 2)
    nor, t = mp.grid(ball, True)
    q = ball.reshape(-1, 3)
    n = q/(.010**2, .007**2, .010**2)
    h.add("cap_dark", top+q-(0, .002, 0), n/np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None], t, "head")
    # the peak: from the cap's edge forward, bowed down at its sides
    u = np.linspace(-1, 1, 19)
    az = u*np.radians(64)
    y = np.interp(np.degrees(az), *np.array(EDGE).T)
    root = trace(cap_sdf, np.column_stack([np.sin(az)*.4, y+.004, np.cos(az)*.4]), -np.column_stack([np.sin(az), 0*az, np.cos(az)]))-np.column_stack([np.sin(az), 0*az, np.cos(az)])*.006
    out = .112*(1-np.abs(u)**2.6)**.62
    rows = []
    for v in np.linspace(0, 1, 6):
        q = root+np.column_stack([np.sin(az)*.22*out*v, .010*v*(1-u**2)-.010*v*v-.012*np.abs(u)**2*v, out*v])
        rows.append(q)
    over = np.stack(rows)
    nor, t = mp.grid(over, False)
    nor = np.where(nor[:, 1:2] < 0, -nor, nor)
    h.add("cap_dark", over.reshape(-1, 3), nor, t, "head")
    below = over-(0, .0075, 0)
    h.add("cap_under", below.reshape(-1, 3), -nor, t, "head")
    rim = np.stack([over[-1], below[-1]])
    nn = np.tile(np.column_stack([np.sin(az*1.3), 0*az, np.cos(az*1.3)]), (2, 1))
    h.add("cap_dark", rim.reshape(-1, 3), nn, mp.grid(rim, False)[1], "head")
    q = over[-1]*.12+over[-2]*.88
    seam(q[1:-1]+(0, .0012, 0), .0010)


# ------------------------------------------------------------------ the quarter-zip

def clothes(body):
    tl = mp.Tailor(body)
    j = mp.Piece(body.names)
    # his neck, and the dark top under the wool
    a = np.arange(18)/18*2*np.pi
    rows_ = [(1.455, .100, .070, -.040), (1.485, .086, .062, -.036), (1.510, .066, .057, -.030), (1.535, .057, .054, -.024), (1.565, .054, .054, -.016), (1.610, .053, .055, -.010)]
    p = np.array([[(np.sin(t)*x, y, z+np.cos(t)*d) for t in a] for y, x, d, z in rows_])
    nor, t = mp.grid(p, True)
    pos = p.reshape(-1, 3)
    nor = np.where(((nor*(pos-(0, 0, -.03))*(1, 0, 1)).sum(1) < 0)[:, None], -nor, nor)
    w, sh = tl.weigh(j, pos, False, ARMS)
    j.add("skin_harry", pos, nor, t, w, sh)
    cols = np.radians(np.linspace(-75, 75, 15))
    neck = 1.512+.026*(1-np.cos(cols))/2-.012*np.exp(-(cols/.55)**2)
    v = np.linspace(0, 1, 7)[:, None]
    az = np.repeat(cols[None], 7, 0)
    tl.sheet(j, "under", az, 1.30+(neck[None]-1.30)*v, .011+0*az, False, ARMS, neck)
    tl.sheet(j, "under_edge", np.repeat(cols[None], 3, 0), neck[None]+np.array([-.010, -.004, .003])[:, None], np.array([.0115, .0165, .0065])[:, None]*np.ones((3, 15)), False, ARMS, neck)

    FOOT = 1.345  # where the zip ends

    def open_at(y):  # half the opening, in degrees
        return np.interp(y, [FOOT, 1.40, 1.47, 1.53], [0, 9, 21, 33])

    def strip(mat, y0, y1, n, out0, out1, u0=0., u1=1., cols_=29, lift=0.):
        u = np.linspace(u0, u1, cols_)
        a_, b_ = (f(u) if callable(f) else np.full(cols_, f) for f in (y0, y1))
        v = np.linspace(0, 1, n)[:, None]
        y = a_[None]*(1-v)+b_[None]*v
        o = open_at(y)
        deg = o+(360-2*o)*u[None]
        az = np.radians(np.where(deg > 180, deg-360, deg))
        return tl.sheet(j, mat, az, y, out0*(1-v)+out1*v+lift+0*y, False, ARMS)
    top = lambda u: 1.520+.022*np.sin(np.pi*u)
    strip("knit_rib", .872, .915, 3, .040, .036)
    strip("knit", .912, 1.02, 4, .043, .030)
    strip("knit", 1.02, FOOT, 7, .030, .022)
    strip("knit", FOOT, top, 6, .022, .016)
    for i in range(36):  # the ribs of the hem
        strip("knit_mark", .876, .911, 2, .0412, .0372, (i+.25)/36, (i+.55)/36, 2)
    # the waffle of the wool: a few rows of short marks, front and back, thinning out
    rng = np.random.default_rng(44)
    for i, y in enumerate(np.arange(.965, 1.40, .034)):
        for u in np.arange(.03+(i % 2)*.0125, .98, .025):
            if rng.random() < .42 and not (.20 < u < .30 or .70 < u < .80) and (y < FOOT-.01 or .08 < u < .92):
                strip("knit_mark", y, y+.0062, 2, .0325 if y < 1.02 else .0290, .0325 if y < 1.02 else .0290, u, u+.011, 2)
    # the zip: two edges that part, closed below, and its pull
    for side in (0, 1):
        y = np.linspace(FOOT-.012, 1.535, 12)[:, None]
        o = open_at(y)
        for mat, d0, d1, lift in (("knit_rib", -1.2, 5.0, .0030), ("h_zip", -1.6, 1.2, .0046)):
            deg = (o+np.array([[d0, (d0+d1)/2, d1]]))*(1 if side == 0 else -1)
            tl.sheet(j, mat, np.radians(deg), y*np.ones((1, 3)), .021-.004*np.clip((y-1.40)/.13, 0, 1)+lift+0*deg, False, ARMS)
    pull = tl.trunk.at(np.radians([0.]), np.array([FOOT-.004]), np.array([.029]))[0]
    pos, nor, t = tube(pull+np.array([(0, .004, 0), (0, -.012, .002), (0, -.028, .001)]), [.0045, .0036, .0052], 6)
    w, sh = tl.weigh(j, np.tile(pull, (len(pos), 1)), False, ARMS)
    j.add("h_zip", pos, nor, t, w, sh)

    # a tall collar, stood up and leaning open
    u = np.linspace(0, 1, 27)
    e = np.minimum(u, 1-u)
    base_y = 1.522+.020*np.sin(np.pi*u)-.030*np.exp(-(e/.05)**2)
    o = open_at(base_y)
    deg = o+(360-2*o)*u
    az = np.radians(np.where(deg > 180, deg-360, deg))
    foot = tl.trunk.at(az, base_y, np.full(27, .015))
    lean = np.stack([np.sin(az), 0*az, np.cos(az)], 1)
    tall = np.interp(e, [0, .04, .15, .5], [.058, .070, .066, .058])
    out = np.interp(e, [0, .10, .5], [.026, .014, -.002])
    crown = foot+lean*out[:, None]+np.stack([0*u, tall, 0*u], 1)
    w, sh = tl.weigh(j, np.repeat(foot[None], 5, 0).reshape(-1, 3), False, ARMS)
    v = np.linspace(0, 1, 5)[:, None, None]
    L = np.repeat(lean[None], 5, 0)
    for mat, off, way in (("knit", .0045, 1), ("knit_rib", -.0045, -1)):
        p = foot[None]*(1-v)+crown[None]*v+L*(np.sin(np.pi*v)*.006+off)
        nor, t = mp.grid(p, False)
        nor = np.where(((nor*L.reshape(-1, 3)).sum(1)*way < 0)[:, None], -nor, nor)
        j.add(mat, p.reshape(-1, 3), nor, t, w, sh)
    two = np.stack([crown+lean*.0045, crown-lean*.0045])
    j.add("knit_rib", two.reshape(-1, 3), np.tile((0, 1., 0), (54, 1)), mp.grid(two, False)[1], np.tile(w[:27], (2, 1)), np.tile(sh[:27], (2, 1, 1)))
    for i in (0, -1):  # the metal runs up its two ends
        pos, nor, t = tube(np.stack([foot[i]*(1-q)+crown[i]*q+lean[i]*np.sin(np.pi*q)*.006 for q in np.linspace(0, 1, 5)]), .0050, 5)
        w1, s1 = tl.weigh(j, np.tile(foot[i], (len(pos), 1)), False, ARMS)
        j.add("h_zip", pos, nor, t, w1, s1)

    for s in (-1, 1):
        tl.arm(j, "knit", s, [.115, .15, .19, .24, .29, .35, .42, .455, .48, .52, .58, .625, .650], [.056, .076, .078, .073, .069, .066, .064, .066, .067, .063, .060, .060, .054], False)
        tl.arm(j, "knit_rib", s, [.640, .648, .672, .698, .706, .700], [.044, .0530, .0510, .0500, .043, .034], False)
    j.save("torso_harry")


OUTFIT = dict(pieces=["head_harry", "torso_harry", "belt_start_pouch", "legs_civ_trousers_soot", "feet_civ_boots_leather"],
              dyes=dict(skin=SKIN, cloth_soot="454E6C"), scale=1.06, default_build=dict(broad=.3, lean=.3))
ROWS = [dict(file="head_harry.glb", slot="head", hides_regions=["head_top", "face_upper", "face_lower"], hides_slots=["hair", "face"]),
        dict(file="torso_harry.glb", slot="torso", hides_regions=["torso", "neck", "upper_arms"], hides_slots=[])]


if __name__ == "__main__":
    b = mp.Body()
    head(b.names)
    clothes(b)
    for f, blob in tm.outputs.items():
        f.write_bytes(blob)
    path = tm.ROOT/"mod_manifest.json"
    m = json.loads(path.read_text())
    mine = {r["file"] for r in ROWS}
    m["pieces"] = [r for r in m["pieces"] if r["file"] not in mine]+ROWS
    m["outfits"]["npc_harry"] = OUTFIT
    path.write_text(json.dumps(m, ensure_ascii=False, separators=(",", ":"))+"\n")
