"""Lane A of the foe bodies: the land's nine foes (rig.json figures thrall, bandit, wight, brute, keeper, poacher,
hexer, seer, pyre), each piece shaped after its foe_<key>_turnaround.png. Merged into make_gear.py's PIECES by
make_gear.extra_pieces(). Frames and helpers as make_gear.py's header says; every name here starts with LA_."""
from make_gear import *  # noqa: F401,F403
from make_gear import _all, _cowl, _interp, _shield, _slit  # noqa: F401  (underscore names are not star-imported)


# ---------------------------------------------------------------- kit

def _orient(part, d, roll=0.0, at=(0.0, 0.0, 0.0)):
    """Turn a part modelled along +Y so +Y runs along d, rolled about it by `roll` degrees, and move it to `at`."""
    p = part.turned("y", roll)
    d = np.asarray(d, np.float32)
    d = d / np.linalg.norm(d)
    y = np.array([0.0, 1.0, 0.0], np.float32)
    v = np.cross(y, d)
    s, c = float(np.linalg.norm(v)), float(np.dot(y, d))
    if s < 1e-6:
        m = np.eye(3, dtype=np.float32) if c > 0 else np.diag([1.0, -1.0, -1.0]).astype(np.float32)
    else:
        k = v / s
        kx = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]], np.float32)
        m = np.eye(3, dtype=np.float32) + s * kx + (1 - c) * (kx @ kx)
    f = p.f
    return Part(p.v @ m.T + np.asarray(at, np.float32), f, p.swatch, p.smooth)


def _chain(points, size, sw="iron_black", step=None):
    """Links along a polyline: square rings (24 triangles each), every other one turned a quarter."""
    pts = [np.asarray(p, np.float32) for p in points]
    step = step or size * 1.5
    out, k = [], 0
    for a, b in zip(pts, pts[1:]):
        d = b - a
        n = max(1, int(round(float(np.linalg.norm(d)) / step)))
        for i in range(n):
            c = a + d * (i + 0.5) / n
            link = ring(size * 0.5, size * 0.13, sw, 4, 3).turned("z", 45).scaled(1.0, 1.5, 1.0)
            out.append(_orient(link, d, 90.0 * (k % 2), c))
            k += 1
    return out


def _skirt(prof, seg, sw, sx=1.0, sz=1.0, arc=None, hem=None, flat=True):
    """A hanging sheet: lathe of prof (bottom row first); hem(a) -> how much lower the bottom row hangs at angle a."""
    def shape(a, i, r, y):
        return (r, y - hem(a)) if (hem and i == 0) else (r, y)
    return lathe(prof, seg, sw, sx, sz, shape=shape, arc=arc, smooth=not flat)


def _tatter(a):
    """A torn hem: deep uneven cuts."""
    return 0.5 + 0.5 * math.sin(a * 7.0 + 0.4) * math.cos(a * 3.0 - 1.1)


def _strip(top, d, length, w0, w1, sw, bend=(0.0, 0.0, 0.0), rows=3):
    """A ribbon from `top` hanging along d (a tatter, a scarf tail), w0 wide at the top and w1 at the end, bending."""
    top, d, bend = np.asarray(top, np.float32), np.asarray(d, np.float32), np.asarray(bend, np.float32)
    d = d / np.linalg.norm(d)
    side = np.cross(d, [0.0, 0.0, 1.0] if abs(d[2]) < 0.9 else [1.0, 0.0, 0.0])
    side /= np.linalg.norm(side)
    pts = []
    for i in range(rows + 1):
        t = i / rows
        c = top + d * length * t + bend * t * t
        w = w0 + (w1 - w0) * t
        pts.append([c - side * w, c + side * w])
    p = grid(pts, sw, smooth=False)
    # Both faces: a ribbon is seen from behind as often as in front.
    return [p, Part(p.v, p.f[:, ::-1], sw)]


# ---------------------------------------------------------------- the Field Thrall: a lanky corpse with a hand-bell

def thrall_bell():
    """The thrall's hand-bell on a short chain, a claw round the grip."""
    parts = _chain([(0, 0.02, 0), (0, 0.40, 0)], 0.10, "iron_black")
    bell = lathe([(0.0, 0.40), (0.07, 0.41), (0.10, 0.47), (0.12, 0.60), (0.16, 0.72), (0.23, 0.80), (0.20, 0.80), (0.13, 0.70), (0.0, 0.66)],
                 10, "tarnish", smooth=False)
    parts += [bell, ball((0.0, 0.80, 0.0), 0.05, "iron_black", 5, 3)]
    for k in range(4):  # claws over the fist
        x = -0.09 + 0.06 * k
        parts.append(tube([(x, -0.02, 0.06), (x * 1.3, 0.10, 0.13), (x * 1.5, 0.18, 0.10)], [0.022, 0.016, 0.004], "bone", 3))
    return parts


def thrall_claw():
    """The thrall's empty hand: long hooked fingers."""
    parts = []
    for k in range(4):
        x = -0.10 + 0.065 * k
        parts.append(tube([(x, -0.02, 0.0), (x * 1.4, 0.14, 0.05), (x * 1.7, 0.30, 0.02), (x * 1.8, 0.38, -0.06)], [0.03, 0.024, 0.016, 0.004], "bone", 3))
    return parts


def thrall_rags():
    """A rotten shirt over the chest, torn into hanging strips; a rag collar."""
    shirt = _skirt([(0.64, -0.48), (0.60, -0.16), (0.60, 0.12), (0.50, 0.26)], 12, "char", 0.78, 0.64,
                   hem=lambda a: 0.26 * _tatter(a))
    parts = [shirt]
    for a, ln in ((0.3, 0.44), (2.2, 0.36), (3.4, 0.52), (4.6, 0.40), (5.6, 0.30)):
        x, z = math.sin(a) * 0.52, math.cos(a) * 0.43
        parts += _strip((x, -0.40, z), (math.sin(a) * 0.4, -1.0, math.cos(a) * 0.3), ln, 0.06, 0.01, "linen")
    return parts


def thrall_hair():
    """Lank hair off a bare skull: strands over the brow and down the back."""
    parts = [lathe([(0.56, 0.62), (0.58, 0.82), (0.44, 1.02), (0.22, 1.10), (0.0, 1.12)], 8, "hair", sz=1.03, arc=(0.9, 2 * math.pi - 0.9), smooth=False)]
    for k in range(9):
        a = 1.0 + (2 * math.pi - 2.0) * k / 8
        x, z = math.sin(a) * 0.58, math.cos(a) * 0.60
        ln = 0.55 + 0.20 * math.sin(k * 2.3)
        parts.append(tube([(x, 0.86, z), (x * 1.12, 0.50, z * 1.12), (x * 1.18, 0.86 - ln, z * 1.20)], [0.06, 0.04, 0.01], "hair", 3))
    for x in (-0.22, 0.10, 0.30):  # over the brow
        parts.append(tube([(x, 1.04, 0.36), (x * 1.1, 0.92, 0.58), (x * 1.2, 0.70, 0.64)], [0.05, 0.035, 0.008], "hair", 3))
    return parts


# ---------------------------------------------------------------- the Greywood Bandit: hood, scarf, sword, spotted shield

def bandit_hood():
    """A peaked hood with the face in darkness, a scarf wound round the neck and chin."""
    prof = [(0.52, -0.12), (0.61, 0.06), (0.66, 0.38), (0.64, 0.72), (0.52, 0.98), (0.30, 1.18), (0.0, 1.26)]
    at = _interp(prof)
    parts = [_cowl(prof, "cloth_dk", seg=12, peak=0.9, ragged=0.05)]
    parts.append(lathe([(at(0.10) * 1.045, 0.10), (at(0.45) * 1.045, 0.45), (at(0.82) * 1.045, 0.82)], 8, "void", sz=1.04, arc=(-0.72, 0.72)))
    parts.append(lathe([(at(0.50) * 1.06, 0.50), (at(0.55) * 1.06, 0.55)], 8, "glow", sz=1.04, arc=(-0.45, 0.45)))
    parts.append(lathe([(0.40, -0.16), (0.56, -0.04), (0.60, 0.12), (0.56, 0.24)], 10, "char", sz=1.06, smooth=False))
    return parts


def bandit_scarf():
    """The scarf's two long tails, thrown back over the left shoulder and streaming."""
    parts = []
    parts += _strip((0.30, 0.34, -0.30), (1.0, -0.10, -0.45), 1.10, 0.11, 0.05, "cloth_dk", bend=(0.10, -0.30, -0.10), rows=4)
    parts += _strip((0.20, 0.32, -0.36), (0.6, -0.5, -0.6), 0.85, 0.09, 0.03, "cloth_dk", bend=(0.20, -0.10, 0.0), rows=3)
    return parts


def bandit_sword():
    """A plain straight arming sword."""
    parts = [blade(0.05, 0.98, 1.16, 0.07, 0.024, "iron", 0.06)]
    parts += [prism([(-0.22, 0.0), (0.22, 0.0), (0.22, 0.05), (-0.22, 0.05)], -0.03, 0.03, "iron_black"),
              rod((0, -0.26, 0), (0, 0.0, 0), 0.034, "strap", 5), ball((0, -0.29, 0), 0.05, "iron_black", 5, 3)]
    return parts


def spot_shield():
    """A round dark shield with bone studs scattered over it."""
    face = lathe([(0.44, 0.0), (0.42, 0.04), (0.20, 0.07), (0.0, 0.08)], 12, "iron_black", smooth=False)
    rim = lathe([(0.42, 0.03), (0.46, 0.04), (0.46, -0.01), (0.42, -0.015)], 12, "char")
    back = lathe([(0.0, -0.012), (0.44, -0.012)], 12, "strap")
    parts = [face, rim, back]
    for x, y, r in ((0.18, 0.20, 0.06), (-0.12, 0.26, 0.045), (-0.24, -0.05, 0.07), (0.05, -0.02, 0.05), (0.22, -0.20, 0.05),
                    (-0.08, -0.28, 0.06), (0.30, 0.04, 0.035)):
        h = 0.08 - (x * x + y * y) * 0.22
        parts.append(lathe([(r, 0.0), (r * 0.6, 0.02), (0.0, 0.025)], 5, "bone", smooth=False).moved(x, h, -y))
    return _all(_all(parts, turn=("x", 90)), dy=0.02, dz=0.03)


# ---------------------------------------------------------------- the Bog Wight: a hunched dead miner

def pickaxe():
    """A miner's pick: a long haft, a curved iron head pointed at both ends."""
    parts = [rod((0, -0.40, 0), (0, 1.22, 0), 0.04, "wood", 5)]
    pts_f = [(0.0, 1.16, 0.0), (0.22, 1.18, 0.0), (0.42, 1.10, 0.0), (0.58, 0.94, 0.0)]
    parts.append(tube(pts_f, [0.07, 0.06, 0.04, 0.006], "rust", 4))
    pts_b = [(0.0, 1.16, 0.0), (-0.20, 1.18, 0.0), (-0.38, 1.12, 0.0), (-0.50, 1.00, 0.0)]
    parts.append(tube(pts_b, [0.07, 0.055, 0.035, 0.01], "rust", 4))
    parts.append(box((-0.07, 1.06, -0.07), (0.07, 1.28, 0.07), "iron_black"))
    return parts


def overalls():
    """Overalls: a bib over the chest and two braces over the shoulders, crossing on the back."""
    bib = [[[u * 0.34, y, 0.40 - 0.10 * u * u + (0.04 if y < -0.2 else 0.0)] for u in (-1.0, -0.5, 0.0, 0.5, 1.0)] for y in (0.10, -0.20, -0.52)]
    parts = [grid(np.asarray(bib, np.float32)[::-1], "cloth_dk", smooth=False), box((-0.10, -0.12, 0.44), (0.10, 0.02, 0.47), "strap")]
    for sgn in (1.0, -1.0):
        parts.append(tube([(0.28 * sgn, 0.08, 0.42), (0.28 * sgn, 0.24, 0.30), (0.27 * sgn, 0.28, 0.04)], 0.035, "strap", 4))
    return parts


def wight_hair():
    """Matted hair and weed hanging off a skull."""
    parts = [lathe([(0.58, 0.58), (0.61, 0.84), (0.48, 1.04), (0.0, 1.16)], 8, "hair", sz=1.04, arc=(0.75, 2 * math.pi - 0.75), smooth=False)]
    for k in range(10):
        a = 0.7 + (2 * math.pi - 1.4) * k / 9
        x, z = math.sin(a) * 0.6, math.cos(a) * 0.62
        ln = 0.45 + 0.25 * abs(math.sin(k * 1.7))
        parts.append(tube([(x, 0.90, z), (x * 1.25, 0.70, z * 1.2), (x * 1.3, 0.90 - ln, z * 1.25)], [0.07, 0.045, 0.01], "hair", 3))
    for k in range(5):  # tufts standing off the crown
        a = k * 1.3
        parts.append(spike((math.sin(a) * 0.3, 1.06, math.cos(a) * 0.3 - 0.05), (math.sin(a) * 0.55, 1.34, math.cos(a) * 0.45 - 0.1), 0.06, "hair", 3))
    return parts


def wight_belt():
    """Baggy work trousers bunched at the waist, a lamp hung at the right hip."""
    parts = [_skirt([(0.92, -0.20), (1.0, 0.0), (0.92, 0.22)], 10, "cloth_dk", 0.50, 0.42, hem=lambda a: 0.06 * _tatter(a))]
    parts.append(lathe([(1.0, 0.14), (1.0, 0.22)], 10, "strap", sx=0.47, sz=0.40))
    c = np.array([-0.52, -0.08, -0.10])  # the lamp
    parts.append(box(tuple(c + [-0.08, -0.10, -0.08]), tuple(c + [0.08, 0.10, 0.08]), "glow"))
    parts.append(box(tuple(c + [-0.10, 0.10, -0.10]), tuple(c + [0.10, 0.14, 0.10]), "iron_black"))
    parts.append(box(tuple(c + [-0.10, -0.14, -0.10]), tuple(c + [0.10, -0.10, 0.10]), "iron_black"))
    parts.append(ring(0.06, 0.012, "iron_black", 6, 3).moved(*(c + [0, 0.20, 0])))
    return parts


# ---------------------------------------------------------------- the Stone Brute: a golem of blocks in chains

def gasmask_helm():
    """A head of dressed stone with a gas mask strapped over it: round goggle eyes and a filter snout."""
    head = lathe([(0.56, -0.10), (0.64, 0.10), (0.66, 0.70), (0.58, 0.98), (0.0, 1.02)], 6, "stone", sz=1.0, smooth=False)
    parts = [head.turned("y", 30)]
    mask = lathe([(0.0, 0.0), (0.24, 0.0), (0.26, 0.10), (0.18, 0.22), (0.0, 0.24)], 8, "iron_black", smooth=False)
    parts.append(mask.turned("x", 90).moved(dy=0.26, dz=0.52))
    parts.append(lathe([(0.0, 0.0), (0.13, 0.0), (0.14, 0.18), (0.0, 0.20)], 8, "rust", smooth=False).turned("x", 90).moved(dy=0.20, dz=0.74))
    for sgn in (1.0, -1.0):
        parts.append(lathe([(0.17, 0.0), (0.17, 0.07), (0.13, 0.09)], 8, "iron_black", smooth=False).turned("x", 90).moved(0.25 * sgn, 0.58, 0.55))
        parts.append(lathe([(0.0, 0.0), (0.13, 0.0), (0.0, 0.02)], 8, "fire").turned("x", 90).moved(0.25 * sgn, 0.58, 0.61))
    parts.append(lathe([(0.67, 0.56), (0.67, 0.70)], 8, "strap", sz=1.0))
    return parts


def stone_hulk():
    """Blocks of stone over shoulders and chest, bound in chains, an ember X burnt into the breast."""
    parts = []
    for sgn in (1.0, -1.0):
        parts.append(box((0.28, 0.02, -0.26), (0.66, 0.38, 0.26), "stone").turned("y", 8).scaled(sx=sgn))
        parts.append(box((0.36, -0.24, -0.20), (0.62, 0.06, 0.20), "stone").turned("y", -10).scaled(sx=sgn))
    parts.append(box((-0.34, -0.30, 0.20), (0.34, 0.24, 0.40), "stone"))
    parts.append(box((-0.32, -0.34, -0.40), (0.32, 0.26, -0.20), "stone"))
    for sgn in (1.0, -1.0):  # the ember X
        parts.append(rod((-0.22 * sgn, 0.14, 0.41), (0.22 * sgn, -0.24, 0.41), 0.03, "seam", 4))
    parts += _chain([(0.50, 0.40, 0.0), (0.24, 0.18, 0.43), (-0.18, -0.16, 0.43), (-0.44, -0.36, 0.26)], 0.13)
    parts += _chain([(-0.50, 0.40, 0.0), (-0.24, 0.18, -0.43), (0.18, -0.16, -0.43), (0.44, -0.36, -0.26)], 0.13)
    return parts


def chain_hook():
    """A great iron hook on a length of chain, swung from the fist."""
    parts = _chain([(0, -0.05, 0), (0, 0.80, 0)], 0.16, "iron_black")
    parts.append(ring(0.10, 0.03, "iron_black", 6, 3).moved(dy=0.90))
    hook = [(0.0, 0.98, 0.0), (0.02, 1.30, 0.0), (-0.04, 1.62, 0.0), (-0.22, 1.82, 0.0), (-0.46, 1.78, 0.0), (-0.56, 1.58, 0.0), (-0.46, 1.42, 0.0)]
    parts.append(tube(hook, [0.07, 0.085, 0.09, 0.085, 0.07, 0.05, 0.012], "rust", 5, smooth=False))
    parts.append(spike((-0.46, 1.44, 0.0), (-0.30, 1.40, 0.0), 0.05, "iron_edge", 4))
    return parts


def stone_belt():
    """A girdle of stone blocks and a chain looped down between the legs."""
    parts = []
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        x, z = math.sin(a) * 0.52, math.cos(a) * 0.40
        parts.append(box((-0.20, -0.18, -0.10), (0.20, 0.14, 0.10), "stone").turned("y", math.degrees(a)).moved(x, 0.04, z))
    parts += _chain([(0.40, 0.0, 0.32), (0.10, -0.42, 0.38), (-0.30, -0.30, 0.38), (-0.46, 0.0, 0.30)], 0.14)
    return parts


# ---------------------------------------------------------------- the Ruin Keeper: a tall pale knight with a gravestone

def spire_helm():
    """A closed helm drawn up into a tall spire, one eye-line, a nasal ridge."""
    prof = [(0.50, -0.12), (0.58, 0.02), (0.62, 0.30), (0.62, 0.66), (0.52, 0.98), (0.36, 1.30), (0.20, 1.70), (0.08, 2.02), (0.0, 2.10)]
    at = _interp(prof)
    parts = [lathe(prof, 8, "iron", sz=1.04, smooth=False)]
    parts += _slit(lambda y: at(y) * 1.06, 0.50, 0.028, 0.70, sz=1.04)
    parts.append(lathe([(0.635, 0.70), (0.67, 0.76), (0.62, 0.82)], 8, "tarnish", sz=1.04))
    parts.append(box((-0.03, 0.0, 0.0), (0.03, 0.44, 0.03), "tarnish").moved(dz=at(0.2) * 1.04))
    return parts


def pole_axe():
    """A long pole-axe: a crescent blade, a top spike, a back fluke, a spiked foot."""
    parts = [rod((0, -0.95, 0), (0, 1.62, 0), 0.035, "iron_black", 5)]
    parts.append(blade(1.58, 1.70, 2.06, 0.04, 0.02, "iron", 0.05))
    axe = [(0.03, 1.18), (0.16, 1.10), (0.36, 1.06), (0.48, 1.22), (0.52, 1.40), (0.46, 1.58), (0.32, 1.70), (0.16, 1.62), (0.03, 1.54)]
    parts.append(prism(axe, -0.02, 0.02, "iron"))
    parts.append(prism([(-0.03, 1.30), (-0.03, 1.46), (-0.32, 1.36)], -0.02, 0.02, "iron"))
    for y in (1.04, 1.62):
        parts.append(lathe([(0.05, y - 0.04), (0.06, y), (0.05, y + 0.04)], 5, "tarnish"))
    parts.append(prism([(-0.13, 0.70), (0.13, 0.70), (0.0, 0.84)], -0.016, 0.016, "tarnish"))
    parts.append(spike((0, -0.95, 0), (0, -1.15, 0), 0.05, "tarnish", 4))
    return parts


def tombstone():
    """A gravestone carried as a shield: a slab with a round head and a cross cut in its face."""
    rows = []
    for y in (-0.85, -0.40, 0.10, 0.40, 0.56, 0.68, 0.74):
        top = 0.40
        w = 0.40 if y <= top else 0.40 * math.sqrt(max(0.0, 1.0 - ((y - top) / 0.36) ** 2)) + 0.02
        rows.append((-w, w, y))
    parts = [slab(rows, 0.07, "stone")]
    parts.append(box((-0.04, -0.20, 0.068), (0.04, 0.52, 0.09), "rust"))
    parts.append(box((-0.18, 0.28, 0.068), (0.18, 0.36, 0.09), "rust"))
    for y in (-0.36, -0.48, -0.60):  # the lines of the epitaph
        parts.append(box((-0.26, y, 0.068), (0.26, y + 0.03, 0.08), "char"))
    return _all(parts, dz=0.08)


def tabard():
    """A long white tabard over the armour, front and back to the knee, a red cross on the breast."""
    parts = []
    for side in (1.0, -1.0):
        pts = []
        for t in (0.0, 0.35, 0.7, 1.0):
            y = 0.14 - 1.04 * t
            row = []
            for u in (-1.0, -0.5, 0.0, 0.5, 1.0):
                w = 0.30 + 0.10 * t
                hem = (0.05 * math.sin(u * 5.0 + side) if t == 1.0 else 0.0)
                row.append([u * w, y + hem, side * (0.40 + 0.06 * t - 0.08 * u * u)])
            pts.append(row if side > 0 else row[::-1])
        parts.append(grid(np.asarray(pts, np.float32), "bone", smooth=False))
    parts.append(box((-0.04, -0.55, 0.43), (0.04, -0.15, 0.45), "rust"))
    parts.append(box((-0.15, -0.30, 0.43), (0.15, -0.23, 0.45), "rust"))
    return parts


# ---------------------------------------------------------------- the Greywood Poacher: antlered skull, fur cloak, longbow

def antler_skull():
    """A deer's skull for a face under a shaggy white hood, and a great black rack of antlers."""
    prof = [(0.54, -0.14), (0.63, 0.06), (0.67, 0.40), (0.64, 0.76), (0.50, 1.00), (0.0, 1.14)]
    parts = [_cowl(prof, "fur_tip", seg=10, ragged=0.16, arc=(0.75, 2 * math.pi - 0.75))]
    skull = lathe([(0.0, 0.05), (0.20, 0.10), (0.36, 0.40), (0.42, 0.70), (0.34, 0.92), (0.0, 1.02)], 8, "bone", sx=1.0, sz=0.9, smooth=False)
    parts.append(skull.moved(dz=0.28))
    parts.append(lathe([(0.0, 0.0), (0.16, 0.06), (0.10, 0.30), (0.0, 0.34)], 6, "bone", smooth=False).turned("x", 70).moved(dy=0.18, dz=0.50))
    for sgn in (1.0, -1.0):
        parts.append(box((0.08 * sgn - 0.08, 0.50, 0.58), (0.08 * sgn + 0.08, 0.62, 0.66), "void").moved(dx=0.08 * sgn))
        parts.append(tube([(0.30 * sgn, 0.92, 0.10), (0.56 * sgn, 1.24, 0.0), (0.82 * sgn, 1.50, -0.06), (1.00 * sgn, 1.86, -0.04)], [0.06, 0.05, 0.035, 0.008], "char", 4))
        parts.append(tube([(0.56 * sgn, 1.24, 0.0), (0.62 * sgn, 1.56, 0.08), (0.58 * sgn, 1.80, 0.10)], [0.04, 0.03, 0.006], "char", 4))
        parts.append(tube([(0.82 * sgn, 1.50, -0.06), (1.12 * sgn, 1.54, -0.04), (1.28 * sgn, 1.70, -0.02)], [0.035, 0.025, 0.006], "char", 4))
        parts.append(tube([(0.42 * sgn, 1.06, 0.04), (0.40 * sgn, 1.30, 0.18), (0.30 * sgn, 1.42, 0.22)], [0.035, 0.025, 0.006], "char", 4))
    return parts


def fur_cloak():
    """A shaggy cloak of black and white hide from the shoulders to below the knee, ragged at the hem."""
    seg = 14
    parts = []
    for k in range(seg):
        a0 = 0.55 + (2 * math.pi - 1.10) * k / seg
        a1 = 0.55 + (2 * math.pi - 1.10) * (k + 1) / seg
        sw = "bone" if (k * 5) % 3 == 0 else "fur"
        drop = 0.10 + 0.14 * abs(math.sin(k * 2.4))
        parts.append(lathe([(0.98, -0.92 - drop), (0.82, -0.40), (0.62, 0.10), (0.48, 0.32)], 1, sw, 0.74, 0.62, arc=(a0, a1), smooth=False))
    parts.append(lathe([(0.66, 0.10), (0.60, 0.26), (0.46, 0.40)], 10, "bone", 0.80, 0.66, smooth=False,
                       shape=lambda a, i, r, y: (r, y - (0.08 * abs(math.sin(a * 4.0)) if i == 0 else 0.0))))
    return parts


def longbow_quiver():
    """A tall longbow slung across the back, and a quiver of arrows over the right shoulder."""
    stave = [(math.sin(t) * 0.30 - 0.12, math.cos(t) * -1.20, 0.0) for t in np.linspace(0.36, math.pi - 0.36, 9)]
    stave = [(-(x + 0.18), y, z) for x, y, z in stave]
    parts = [tube(stave, [0.016, 0.03, 0.036, 0.04, 0.044, 0.04, 0.036, 0.03, 0.016], "char", 4), rod(stave[0], stave[-1], 0.006, "bone", 3)]
    parts = _all(parts, turn=("z", 28))
    q = [lathe([(0.10, -0.40), (0.12, 0.28)], 6, "leather", smooth=False), lathe([(0.0, -0.42), (0.10, -0.40)], 6, "strap")]
    for k in range(5):
        x, z = math.sin(k * 1.3) * 0.06, math.cos(k * 1.3) * 0.06
        q += [rod((x, 0.24, z), (x * 1.6, 0.62, z * 1.6), 0.01, "wood", 3),
              prism([(x * 1.6 - 0.06, 0.52), (x * 1.6 + 0.06, 0.52), (x * 1.6, 0.74)], z * 1.6 - 0.005, z * 1.6 + 0.005, "fire")]
    parts += _all(_all(q, turn=("z", 24)), dx=-0.20, dy=0.16, dz=-0.10)
    return _all(parts, dz=-0.66, dy=0.04)


# ---------------------------------------------------------------- the Mire Hexer: a black shroud to the ground

def hex_hood():
    """A tall black hood, the face a hollow with two points of red in it."""
    prof = [(0.60, -0.26), (0.66, 0.04), (0.70, 0.40), (0.66, 0.78), (0.50, 1.06), (0.22, 1.34), (0.0, 1.46)]
    at = _interp(prof)
    parts = [_cowl(prof, "char", seg=12, ragged=0.16)]
    parts.append(lathe([(at(0.0) * 1.045, 0.0), (at(0.5) * 1.045, 0.5), (at(0.95) * 1.045, 0.95)], 8, "void", sz=1.04, arc=(-0.75, 0.75)))
    for sgn in (1.0, -1.0):
        parts.append(ball((0.17 * sgn, 0.52, at(0.52) * 1.04 + 0.02), 0.05, "fire", 5, 3))
    return parts


def hex_shroud():
    """The shroud: from the shoulders to the ground and spread on it, torn into long streaming tatters."""
    parts = [_skirt([(1.40, -1.00), (0.98, -0.55), (0.72, -0.05), (0.56, 0.30)], 14, "char", 0.62, 0.56,
                    arc=(0.35, 2 * math.pi - 0.35), hem=lambda a: 0.06 * _tatter(a))]
    for k, a in enumerate((0.6, 1.3, 2.0, 2.6, 3.1, 3.7, 4.3, 5.0, 5.7)):
        x, z = math.sin(a) * 0.70, math.cos(a) * 0.62
        ln = 0.65 + 0.30 * abs(math.sin(k * 1.9))
        out = 0.70 + 0.35 * (k % 2)
        parts += _strip((x, -0.30, z), (math.sin(a) * out, -1.0, math.cos(a) * out), ln, 0.09, 0.015, "char" if k % 3 else "void",
                        bend=(math.sin(a) * 0.10, 0.0, math.cos(a) * 0.10))
    return parts


def hex_flame():
    """The hexer's weapon is its raised hand: bone fingers and a fire that stands up out of the palm."""
    parts = []
    for k in range(4):
        x = -0.09 + 0.06 * k
        parts.append(tube([(x, -0.02, 0.0), (x * 1.4, 0.12, 0.05), (x * 1.6, 0.24, 0.0)], [0.022, 0.016, 0.004], "bone", 3))
    for k, (x, z, h) in enumerate(((0.0, 0.0, 0.86), (0.10, 0.04, 0.56), (-0.10, -0.03, 0.62), (0.03, -0.10, 0.48), (-0.04, 0.10, 0.44))):
        parts.append(spike((x, 0.10, z), (x * 2.2 + 0.04 * math.sin(k), 0.10 + h, z * 2.0), 0.11 if k == 0 else 0.07, "fire", 4))
    return parts


def hex_bones():
    """Strings of bones and charms hung over the chest."""
    parts = []
    for k, x in enumerate((-0.26, -0.12, 0.02, 0.16, 0.30)):
        ln = 0.40 + 0.18 * abs(math.sin(k * 2.1))
        z = 0.46 - 0.06 * abs(x)
        parts.append(rod((x, 0.30, z - 0.04), (x * 1.05, 0.30 - ln, z), 0.008, "strap", 3))
        parts.append(rod((x * 1.05, 0.30 - ln * 0.55, z + 0.01), (x * 1.05, 0.30 - ln - 0.10, z + 0.01), 0.026, "bone", 4))
        parts.append(ball((x * 1.05, 0.30 - ln - 0.12, z + 0.01), 0.04, "bone", 5, 3))
    return parts


# ---------------------------------------------------------------- the Ruin Seer: a robe of pages, a lantern on a crook

def page_hood():
    """A deep pale hood drawn forward, the face in its shadow, one line of light."""
    prof = [(0.60, -0.20), (0.66, 0.04), (0.69, 0.40), (0.66, 0.74), (0.52, 0.98), (0.30, 1.16), (0.0, 1.22)]
    at = _interp(prof)
    def fwd(a, i, r, y):  # the cowl's lip comes forward over the brow
        f = max(0.0, math.cos(a)) ** 3
        return (r * (1.0 + 0.12 * f), y) if 2 <= i <= 4 else (r, y)
    parts = [lathe(prof, 12, "bone", sz=1.04, shape=fwd)]
    parts.append(lathe([(at(0.16) * 1.16, 0.16), (at(0.5) * 1.16, 0.5), (at(0.80) * 1.16, 0.80)], 8, "void", sz=1.04, arc=(-0.56, 0.56)))
    parts.append(lathe([(at(0.46) * 1.18, 0.46), (at(0.51) * 1.18, 0.51)], 8, "fire", sz=1.04, arc=(-0.42, 0.42)))
    return parts


def page_robe():
    """A robe of written pages to the ground, its hem torn black; leaves of paper peel off it."""
    parts = [_skirt([(1.18, -0.80), (0.86, -0.40), (0.66, 0.0), (0.54, 0.32)], 14, "bone", 0.66, 0.58, hem=lambda a: 0.04 * _tatter(a))]
    parts.append(_skirt([(1.36, -1.00), (1.18, -0.80)], 14, "char", 0.66, 0.58, hem=lambda a: 0.10 * _tatter(a)))
    parts.append(_skirt([(1.0, -0.22), (0.80, 0.10), (0.60, 0.34)], 12, "bone", 0.78, 0.68, hem=lambda a: 0.14 * _tatter(a + 1.0)))
    for k in range(7):  # lines of script
        a = 2 * math.pi * k / 7 + 0.2
        for y in (-0.10, -0.40):
            r = (0.70 if y > -0.2 else 0.80) + 0.01
            parts.append(box((-0.10, y, -0.004), (0.10, y + 0.025, 0.004), "char").turned("y", math.degrees(a)).moved(math.sin(a) * r * 0.66, 0.0, math.cos(a) * r * 0.58))
    for k, (x, y, z, rz) in enumerate(((0.62, -0.30, 0.20, 30), (-0.66, -0.55, -0.10, -40), (0.40, -0.75, -0.55, 15), (-0.30, 0.10, -0.62, -20))):
        page = slab([(-0.08, 0.08, -0.10), (-0.08, 0.08, 0.10)], 0.004, "bone").turned("x", 70).turned("z", rz).moved(x, y, z)
        parts.append(page)
    return parts


def crook_lantern():
    """A tall staff whose head curls over into a crook, a lantern hung from it."""
    parts = [rod((0, -0.90, 0), (0, 1.40, 0), 0.032, "wood", 5)]
    curl = [(0.0, 1.38, 0.0), (0.02, 1.62, 0.0), (0.14, 1.78, 0.0), (0.30, 1.80, 0.0), (0.40, 1.70, 0.0), (0.38, 1.56, 0.0), (0.30, 1.52, 0.0)]
    parts.append(tube(curl, [0.034, 0.032, 0.03, 0.028, 0.026, 0.022, 0.018], "tarnish", 4))
    parts.append(rod((0.38, 1.60, 0.0), (0.38, 1.40, 0.0), 0.008, "iron_black", 3))
    c = (0.38, 1.26, 0.0)
    parts.append(box((c[0] - 0.07, c[1] - 0.10, -0.07), (c[0] + 0.07, c[1] + 0.10, 0.07), "fire"))
    parts.append(lathe([(0.10, 0.10), (0.06, 0.18), (0.0, 0.22)], 4, "iron_black", smooth=False).turned("y", 45).moved(*c))
    parts.append(lathe([(0.0, -0.16), (0.10, -0.12), (0.10, -0.10)], 4, "iron_black", smooth=False).turned("y", 45).moved(*c))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        x, z = math.sin(a) * 0.10, math.cos(a) * 0.10
        parts.append(rod((c[0] + x, c[1] - 0.11, z), (c[0] + x, c[1] + 0.11, z), 0.012, "iron_black", 3))
    return parts


# ---------------------------------------------------------------- the Pyre Guard: black spikes, a burning helm, a glaive

def flame_helm():
    """A sharp black helm with an ember eye-line, a flame rising off its crown and streaming back."""
    prof = [(0.50, -0.12), (0.58, 0.02), (0.63, 0.30), (0.63, 0.64), (0.56, 0.92), (0.36, 1.18), (0.0, 1.40)]
    at = _interp(prof)
    def beak(a, i, r, y):  # the visor comes to a ridge in front
        return (r * (1.0 + 0.16 * max(0.0, math.cos(a)) ** 6), y) if 2 <= i <= 4 else (r, y)
    parts = [lathe(prof, 10, "char", sz=1.04, shape=beak, smooth=False)]
    parts += _slit(lambda y: at(y) * 1.10, 0.50, 0.032, 0.90, sz=1.04)
    for sgn in (1.0, -1.0):
        parts.append(spike((0.50 * sgn, 0.80, 0.0), (0.74 * sgn, 1.18, -0.12), 0.08, "char", 4))
    for k, (pts, r) in enumerate((([(0.0, 1.20, 0.0), (0.04, 1.70, -0.10), (0.10, 2.20, -0.50), (0.30, 2.50, -1.10)], 0.30),
                                  ([(0.12, 1.10, -0.20), (0.30, 1.60, -0.50), (0.50, 1.80, -1.00)], 0.20),
                                  ([(-0.12, 1.10, -0.20), (-0.20, 1.70, -0.40), (-0.16, 2.00, -0.90)], 0.20),
                                  ([(0.0, 0.90, -0.50), (0.10, 1.20, -0.90), (0.30, 1.30, -1.40)], 0.16))):
        n = len(pts)
        parts.append(tube(pts, [r * (1.0 - i / (n - 1)) + 0.005 for i in range(n)], "fire", 4, smooth=False))
    return parts


def pyre_armour():
    """Black plate with spikes off the shoulders and the chest, embers in the cracks between the plates."""
    parts = []
    for sgn in (1.0, -1.0):
        c = (0.48 * sgn, 0.20, 0.0)
        parts.append(lathe([(1.0, -0.04), (0.92, 0.12), (0.60, 0.26), (0.0, 0.32)], 8, "char", sx=0.22, sz=0.27, smooth=False).moved(*c))
        parts.append(lathe([(1.0, -0.06), (1.0, -0.03)], 8, "seam", sx=0.225, sz=0.275).moved(*c))
        for k, (dx, dz, h) in enumerate(((0.08, 0.0, 0.50), (0.0, 0.13, 0.34), (0.0, -0.13, 0.34))):
            b = np.array([c[0] + dx * sgn, c[1] + 0.20, dz])
            parts.append(spike(b, b + np.array([0.20 * sgn, h, dz * 0.8]), 0.06, "char", 4))
    parts.append(lathe([(0.50, -0.46), (0.54, -0.20), (0.56, 0.06), (0.50, 0.28)], 8, "char", sx=0.92, sz=0.86, smooth=False))
    for x, y in ((0.18, -0.10), (-0.14, -0.28), (0.06, 0.08)):
        parts.append(box((x - 0.10, y, 0.47), (x + 0.10, y + 0.03, 0.50), "seam").turned("z", 25 * (1 if x > 0 else -1)))
    return parts


def glaive():
    """A long black glaive: spiked collars on the pole, a long single-edged blade burning red."""
    parts = [rod((0, -1.00, 0), (0, 1.30, 0), 0.034, "iron_black", 5)]
    rows = [(-0.03, 0.06, 1.24), (-0.03, 0.14, 1.50), (-0.02, 0.16, 1.90), (0.02, 0.12, 2.20), (0.04, 0.04, 2.38)]
    parts.append(wedge(rows, 0.022, "seam"))
    parts.append(prism([(-0.03, 1.24), (-0.03, 1.60), (-0.12, 1.40)], -0.024, 0.024, "iron_black"))
    for y in (1.20, 0.50):
        parts.append(lathe([(0.05, y - 0.04), (0.07, y), (0.05, y + 0.04)], 5, "iron_black"))
        for sgn in (1.0, -1.0):
            parts.append(spike((0.05 * sgn, y, 0), (0.24 * sgn, y + 0.05, 0), 0.03, "iron_black", 3))
    parts.append(spike((0, -1.00, 0), (0, -1.22, 0), 0.05, "iron_black", 4))
    return parts


def coat_tails():
    """Long coat-tails from under the plate, torn into points, to the calf."""
    parts = [_skirt([(1.12, -0.96), (0.92, -0.62), (0.76, -0.30)], 12, "cloth_dk", 0.60, 0.52, arc=(1.0, 2 * math.pi - 1.0),
                    hem=lambda a: 0.18 * _tatter(a))]
    parts.append(lathe([(0.78, -0.40), (0.78, -0.30)], 10, "iron_black", 0.60, 0.52))
    parts.append(slab([(-0.16, 0.16, -0.40), (-0.14, 0.14, -0.90)], 0.01, "linen").moved(dz=0.44))
    return parts


PIECES = {
    "LA_ThrallBell": (thrall_bell, "handslot.r"),
    "LA_ThrallClaw": (thrall_claw, "handslot.l"),
    "LA_ThrallRags": (thrall_rags, "chest"),
    "LA_ThrallHair": (thrall_hair, "head"),
    "LA_BanditHood": (bandit_hood, "head"),
    "LA_BanditScarf": (bandit_scarf, "chest"),
    "LA_BanditSword": (bandit_sword, "handslot.r"),
    "LA_SpotShield": (spot_shield, "handslot.l"),
    "LA_Pickaxe": (pickaxe, "handslot.r"),
    "LA_Overalls": (overalls, "chest"),
    "LA_WightHair": (wight_hair, "head"),
    "LA_WightBelt": (wight_belt, "hips"),
    "LA_MaskHelm": (gasmask_helm, "head"),
    "LA_StoneHulk": (stone_hulk, "chest"),
    "LA_ChainHook": (chain_hook, "handslot.r"),
    "LA_StoneBelt": (stone_belt, "hips"),
    "LA_SpireHelm": (spire_helm, "head"),
    "LA_PoleAxe": (pole_axe, "handslot.r"),
    "LA_Tombstone": (tombstone, "handslot.l"),
    "LA_Tabard": (tabard, "chest"),
    "LA_AntlerSkull": (antler_skull, "head"),
    "LA_FurCloak": (fur_cloak, "chest"),
    "LA_Longbow": (longbow_quiver, "chest"),
    "LA_HexHood": (hex_hood, "head"),
    "LA_HexShroud": (hex_shroud, "chest"),
    "LA_HexFlame": (hex_flame, "handslot.r"),
    "LA_HexBones": (hex_bones, "chest"),
    "LA_PageHood": (page_hood, "head"),
    "LA_PageRobe": (page_robe, "chest"),
    "LA_CrookLantern": (crook_lantern, "handslot.r"),
    "LA_FlameHelm": (flame_helm, "head"),
    "LA_PyreArmour": (pyre_armour, "chest"),
    "LA_Glaive": (glaive, "handslot.r"),
    "LA_CoatTails": (coat_tails, "chest"),
}
