"""Gear for the five tower guardians (rig.json guardian1..guardian5), merged into ashgrave.glb by make_gear.extra_pieces().

Each guardian is drawn big (look scale 1.45 to 1.85), so each gets its own outline here: the Cinder Warden's stovepipe
helm, burning chest cage and bell on a pole; the Ashbound Duelist's bandaged head, trailing ribbons and two long black
blades; Gravemaul's bone shoulders, open ribcage and stone hammer; the Widow's crowned helm, floor-length veil, gown
and greatsword; the Hollow Regent's flaming crown, bone pauldrons, spotted cape and cleaver. Frames and helpers as in
make_gear.py's header.
"""
from make_gear import *  # noqa: F401,F403
from make_gear import _all, _interp, _slit, _seam  # noqa: F401  (underscored helpers are not star-exported)


def _hang(width_top, width_low, y_top, y_low, z_top, z_low, hem, sw_body, sw_hem, cols=None, bow=0.20, cut=0.86):
    """A cloth hung behind the shoulders (the chest frame): rows from y_top down to the ragged `hem` (one y per column).
    The last band, below `cut` of the way down, is in sw_hem (the burnt edge)."""
    cols = cols or len(hem)
    ts = [0.0, 0.2, 0.42, 0.64, cut, 1.0]
    rows = []
    for t in ts:
        row = []
        for c in range(cols):
            u = c / (cols - 1) * 2.0 - 1.0
            half = width_top + (width_low - width_top) * t
            y_end = hem[c] if t > cut else y_low
            y = y_top + (y_end - y_top) * t
            z = z_top + (z_low - z_top) * t + bow * u * u * (1.0 - 0.3 * t) + 0.03 * math.sin(c * 2.1) * t
            row.append([u * half, y, z])
        rows.append(row)
    p = np.asarray(rows, np.float32)
    return p, [grid(p[:5], sw_body), grid(p[4:], sw_hem)]


# ---------------------------------------------------------------- guardian1: the Cinder Warden

def g_stove_helm():
    """The Cinder Warden's helm: a tall iron stovepipe, flat-topped, one line of light and a breathing cross below it."""
    prof = [(0.52, -0.14), (0.60, 0.0), (0.62, 0.30), (0.62, 1.72), (0.66, 1.80), (0.0, 1.84)]
    at = _interp(prof)
    parts = [lathe(prof, 8, "iron_black", sz=1.03, smooth=False)]
    for y in (0.78,):
        parts.append(lathe([(0.625, y - 0.05), (0.655, y), (0.625, y + 0.05)], 8, "iron_edge", sz=1.03))
    parts += _slit(at, 0.52, 0.03, 1.0, seg=6, sz=1.03)
    front = at(0.2) * 1.03 + 0.004
    parts.append(box((-0.03, 0.02, 0.0), (0.03, 0.40, 0.014), "void").moved(dz=front))
    parts.append(box((-0.14, 0.22, 0.0), (0.14, 0.27, 0.014), "void").moved(dz=front))
    return parts


def g_fire_cage():
    """The Warden's burning cage: an iron cage over the chest with live coals in it, plate on the shoulders, a gorget."""
    parts = []
    cy0, cy1, rx, rz, cz = -0.50, 0.24, 0.46, 0.30, 0.16
    for k in range(7):
        a = -1.2 + 2.4 * k / 6
        x, z = math.sin(a) * rx, math.cos(a) * rz + cz
        parts.append(rod((x * 0.92, cy0, z - 0.04), (x * 0.95, cy1, z - 0.02), 0.026, "iron_black", 4))
    for y in (cy0, -0.13, cy1):
        parts.append(lathe([(1.0, y - 0.03), (1.02, y + 0.03)], 6, "iron", sx=rx * 1.0, sz=rz * 1.06, arc=(-1.35, 1.35)).moved(dz=cz - 0.02))
    parts.append(lathe([(0.0, -0.40), (0.85, -0.30), (1.0, -0.12), (0.85, 0.08), (0.0, 0.16)], 6, "fire", sx=0.30, sz=0.14, smooth=False).moved(dz=0.32))
    parts.append(lathe([(0.0, -0.46), (1.0, -0.30), (1.0, 0.12), (0.0, 0.22)], 6, "void", sx=0.40, sz=0.10, arc=(-1.4, 1.4)).moved(dz=0.30))
    for sgn in (1.0, -1.0):
        c = (0.58 * sgn, 0.22, 0.0)
        parts.append(lathe([(1.0, -0.02), (0.95, 0.07), (0.70, 0.17), (0.0, 0.23)], 6, "iron_black", sx=0.30, sz=0.36, smooth=False).moved(*c))
    parts.append(lathe([(0.50, 0.22), (0.56, 0.30), (0.50, 0.44)], 8, "iron_black", sx=1.0, sz=0.9, smooth=False))
    return parts


def g_tabard():
    """The Warden's tabard: a white skirt to the shin with a black band at the hem and a burning cross on the front."""
    def flare(a, i, r, y):
        return r * (1.0 + 0.04 * math.sin(a * 5.0) * i * 0.3), y - (0.04 * (0.5 + 0.5 * math.sin(a * 7.0)) if i == 3 else 0.0)
    prof = [(0.44, 0.14), (0.52, -0.10), (0.60, -0.30), (0.64, -0.36)]
    skirt = lathe(prof[:3], 10, "bone", sz=0.82, shape=flare)
    hem = lathe([(0.60 * 1.0, -0.30), (0.64, -0.36)], 10, "char", sz=0.82, shape=flare)
    belt = lathe([(0.45, 0.10), (0.46, 0.18)], 10, "strap", sz=0.82)
    zf = 0.52 * 0.82
    cross = [box((-0.035, -0.12, 0.0), (0.035, 0.10, 0.02), "seam").turned("x", -18).moved(dy=-0.02, dz=zf - 0.005),
             box((-0.12, -0.005, 0.0), (0.12, 0.05, 0.02), "seam").turned("x", -18).moved(dy=-0.02, dz=zf - 0.005)]
    return [skirt, hem, belt] + cross


def g_long_cloak():
    """The Warden's long grey cloak: from the shoulders to the ground, wide, burnt along the hem."""
    hem = [-1.20, -1.06, -1.26, -1.02, -1.30, -1.08, -1.24, -1.12, -1.22]
    _, parts = _hang(0.44, 0.78, 0.30, -1.22, -0.40, -0.74, hem, "stone", "char")
    parts.append(lathe([(0.46, 0.24), (0.50, 0.32), (0.44, 0.40)], 10, "stone", sx=1.25, sz=0.95))
    return parts


def g_bell_mace():
    """The Warden's bell: a great iron bell hung on top of a long pole, swung like a mace."""
    parts = [rod((0, -0.62, 0), (0, 1.12, 0), 0.042, "iron_black", 6)]
    for y in (-0.62, 0.90):
        parts.append(lathe([(0.06, y - 0.04), (0.065, y + 0.04)], 6, "iron_edge"))
    bell = [(0.38, 1.05), (0.40, 1.10), (0.32, 1.18), (0.24, 1.36), (0.20, 1.62), (0.0, 1.70)]
    parts.append(lathe(bell, 8, "iron_black", smooth=True))
    parts.append(lathe([(0.0, 1.10), (0.34, 1.10)], 8, "void"))
    parts.append(lathe([(0.38, 1.12), (0.405, 1.15), (0.38, 1.18)], 8, "tarnish"))
    parts.append(ball((0, 1.74, 0), 0.07, "iron_edge", 5, 2))
    return parts


# ---------------------------------------------------------------- guardian2: the Ashbound Duelist

def _ribbon(points, w, sw, twist=0.0):
    """A thin strip through points (a list of (x, y, z)), `w` wide across X (turned by `twist` along its length)."""
    rows = []
    n = len(points)
    for i, (x, y, z) in enumerate(points):
        a = twist * i / max(n - 1, 1)
        dx, dz = math.cos(a) * w * (1.0 - 0.4 * i / n), math.sin(a) * w * (1.0 - 0.4 * i / n)
        rows.append([[x - dx, y, z - dz], [x + dx, y, z + dz]])
    return grid(rows, sw, smooth=True)


def g_wrapped_head():
    """The Duelist's head: bound in bandages, a dark slot for the eyes with one ember in it, two ribbons trailing behind."""
    prof = [(0.46, -0.16), (0.54, 0.04), (0.59, 0.34), (0.58, 0.70), (0.48, 0.96), (0.30, 1.10), (0.0, 1.15)]
    at = _interp(prof)
    parts = [lathe(prof, 10, "bone", sz=1.06)]
    for k, (y, tx, tz) in enumerate([(0.12, 12, -6), (0.72, -14, 8), (0.92, 18, 4), (0.30, -8, 10)]):
        r0 = at(y) * 1.035
        parts.append(lathe([(r0, y - 0.05), (r0 + 0.012, y + 0.05)], 10, "cloak" if k % 2 else "linen", sz=1.06).turned("z", tx * 0.4).turned("x", tz * 0.4))
    parts += _slit(lambda y: at(y) * 1.08, 0.48, 0.022, 0.55, sw="fire", sz=1.06)
    parts.append(_ribbon([(0.12, 0.70, -0.55), (0.34, 0.55, -0.95), (0.66, 0.42, -1.25), (1.00, 0.10, -1.40), (1.24, -0.30, -1.48)], 0.07, "bone", 1.2))
    parts.append(_ribbon([(-0.10, 0.62, -0.56), (-0.20, 0.30, -0.92), (-0.30, -0.10, -1.10), (-0.36, -0.55, -1.20), (-0.30, -0.95, -1.24)], 0.06, "cloak", -0.9))
    return parts


def g_wrap_scarf():
    """The Duelist's wrappings: a bandage scarf high round the neck, bands across the chest, a black baldric."""
    parts = [lathe([(0.42, 0.18), (0.48, 0.30), (0.46, 0.44)], 10, "bone", sz=0.9)]
    parts.append(lathe([(0.44, 0.27), (0.49, 0.31)], 10, "cloak", sz=0.9).turned("z", 8))
    for y, tilt in ((0.02, 14), (-0.22, -12)):
        parts.append(lathe([(0.47, y - 0.05), (0.48, y + 0.05)], 10, "linen", sx=1.0, sz=0.80).turned("z", tilt))
    parts.append(slab([(-0.48, -0.40, 0.26), (0.36, 0.46, -0.48)], 0.02, "void").moved(dz=0.36))
    return parts


def g_ember_sash():
    """A bandage tied round the Duelist's hips, burning through at the front; the ends hang to the knee."""
    parts = [lathe([(0.42, -0.06), (0.45, 0.04), (0.43, 0.14)], 10, "bone", sz=0.80)]
    for pts in ([(0.10, 0.04), (0.04, -0.05), (0.13, -0.12), (0.06, -0.22)], [(-0.16, 0.10), (-0.08, 0.0), (-0.18, -0.10)], [(0.26, 0.02), (0.20, -0.08)]):
        p3 = [(x, y, 0.44 * 0.80 * math.cos(math.asin(min(0.95, abs(x) / 0.45))) + 0.02) for x, y in pts]
        parts.append(tube(p3, 0.022, "fire", 3))
    parts.append(_ribbon([(0.30, 0.0, 0.22), (0.38, -0.20, 0.26), (0.40, -0.48, 0.24), (0.36, -0.70, 0.20)], 0.05, "bone", 0.6))
    parts.append(_ribbon([(0.26, 0.0, -0.24), (0.34, -0.22, -0.30), (0.42, -0.42, -0.40)], 0.045, "cloak", -0.5))
    return parts


def g_ribbons():
    """Long ribbons that stream off the Duelist's shoulders behind it (worn as a cloak, so they sway)."""
    return [_ribbon([(0.30, 0.30, -0.36), (0.44, 0.10, -0.60), (0.56, -0.30, -0.80), (0.62, -0.80, -0.92), (0.58, -1.20, -1.02)], 0.06, "bone", 1.0),
            _ribbon([(-0.34, 0.26, -0.34), (-0.52, 0.0, -0.62), (-0.72, -0.30, -0.70), (-0.86, -0.66, -0.84), (-0.94, -1.00, -0.88)], 0.055, "cloak", -0.8),
            _ribbon([(0.02, 0.32, -0.40), (0.06, -0.10, -0.62), (0.0, -0.56, -0.74), (-0.08, -0.96, -0.80)], 0.05, "bone", 0.5)]


def g_ash_blade():
    """The Ashbound Duelist's blade: long, thin, curved like a scythe's, black with an ember edge and a notched back."""
    rows = [(-0.04, 0.05, 0.04), (-0.06, 0.07, 0.40), (-0.07, 0.08, 0.80), (-0.05, 0.10, 1.12), (0.02, 0.15, 1.40), (0.14, 0.22, 1.62), (0.32, 0.32, 1.82)]
    parts = [wedge(rows, 0.02, "iron_black")]
    edge = [(ex + 0.004, y, 0.0) for _sx, ex, y in rows[:-1]] + [(rows[-1][1], rows[-1][2], 0.0)]
    parts.append(tube(edge, [0.014] * (len(edge) - 1) + [0.004], "fire", 3))
    for y, x in ((0.55, -0.065), (0.95, -0.06)):
        parts.append(prism([(x, y - 0.07), (x - 0.12, y + 0.05), (x + 0.005, y + 0.06)], -0.014, 0.014, "iron_black"))
    parts.append(prism([(-0.12, -0.02), (0.13, -0.02), (0.16, 0.05), (-0.14, 0.05)], -0.03, 0.03, "iron_black"))
    parts += [rod((0, -0.30, 0), (0, 0.0, 0), 0.034, "linen", 5), spike((0, -0.30, 0), (0, -0.44, 0), 0.04, "iron_black", 4)]
    return parts


# ---------------------------------------------------------------- guardian3: Gravemaul

def g_grave_helm():
    """Gravemaul's head: a small black skull-helm with a slot of light and a crest of bone teeth along the crown."""
    prof = [(0.50, -0.10), (0.58, 0.06), (0.62, 0.40), (0.58, 0.82), (0.44, 1.02), (0.0, 1.10)]
    at = _interp(prof)
    parts = [lathe(prof, 8, "iron_black", sz=1.05, smooth=False)]
    parts += _slit(at, 0.48, 0.035, 0.7, sz=1.05)
    for k, z in enumerate([0.42, 0.18, -0.08, -0.34]):
        h = 0.50 - 0.08 * k
        parts.append(spike((0.0, 1.0 - 0.06 * k, z), (0.0, 1.0 + h, z - 0.10), 0.09, "bone", 4))
    for sgn in (1.0, -1.0):
        parts.append(spike((0.50 * sgn, 0.78, 0.0), (0.82 * sgn, 1.08, -0.06), 0.08, "bone", 4))
    return parts


def g_bone_hulk():
    """Gravemaul's harness: huge black shoulder blocks striped with bone, an open ribcage with a fire in it, a bone spine."""
    parts = []
    for sgn in (1.0, -1.0):
        c = (0.60 * sgn, 0.22, 0.0)
        parts.append(lathe([(0.80, -0.24), (1.0, -0.08), (1.0, 0.10), (0.70, 0.24), (0.0, 0.30)], 6, "iron_black", sx=0.34, sz=0.40, smooth=False).moved(*c))
        parts.append(lathe([(1.03, -0.05), (1.05, 0.02)], 6, "bone", sx=0.34, sz=0.40).moved(*c))
        parts.append(lathe([(0.74, 0.22), (0.78, 0.27)], 6, "bone", sx=0.34, sz=0.40).moved(*c))
        parts.append(prism([(0.0, 0.0), (0.16, 0.06), (0.30, 0.42), (0.06, 0.18)], -0.06, 0.06, "bone").moved(0.62 * sgn - 0.06, 0.40, -0.10)
                     if sgn > 0 else prism([(0.0, 0.0), (-0.06, 0.18), (-0.30, 0.42), (-0.16, 0.06)], -0.06, 0.06, "bone").moved(0.62 * sgn + 0.06, 0.40, -0.10))
    parts.append(ball((0.0, -0.14, 0.26), 0.20, "fire", 6, 3, sy=1.3))
    parts.append(lathe([(0.0, -0.44), (1.0, -0.30), (1.0, 0.10), (0.0, 0.22)], 6, "void", sx=0.36, sz=0.10, arc=(-1.4, 1.4)).moved(dz=0.30))
    for k, y in enumerate([0.06, -0.12, -0.30]):
        w = 0.36 - 0.03 * k
        for sgn in (1.0, -1.0):
            parts.append(tube([(0.04 * sgn, y, 0.44), (w * 0.8 * sgn, y, 0.38), (w * 1.12 * sgn, y - 0.08, 0.10)], [0.035, 0.032, 0.025], "bone", 4))
    parts.append(box((-0.035, -0.40, 0.40), (0.035, 0.14, 0.47), "bone"))
    return parts


def g_bone_tassets():
    """Gravemaul's tassets: a skirt of hanging bone blades round the hips."""
    parts = [lathe([(0.48, 0.02), (0.50, 0.14)], 8, "iron_black", sz=0.85)]
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        p = slab([(-0.07, 0.07, 0.06), (-0.08, 0.08, -0.26), (0.0, 0.0, -0.40)], 0.016, "bone" if k % 2 else "iron_black")
        parts.append(p.moved(dz=0.50).turned("x", 10).turned("y", math.degrees(a)).scaled(1.0, 1.0, 0.85))
    return parts


def g_grave_hammer():
    """Gravemaul's hammer: a great block of black stone, cracked through with fire, on a thick haft."""
    parts = [rod((0, -0.55, 0), (0, 1.20, 0), 0.055, "iron_black", 6)]
    head = lathe([(0.0, -0.46), (0.86, -0.46), (1.0, -0.36), (1.0, 0.34), (0.90, 0.46), (0.0, 0.46)], 6, "char", sx=0.36, sz=0.32, smooth=False)
    parts.append(head.turned("z", 90).moved(dy=1.20))
    for x in (-0.20, 0.22):
        parts.append(lathe([(1.03, -0.04), (1.03, 0.04)], 6, "iron_black", sx=0.36, sz=0.32).turned("z", 90).moved(dx=x, dy=1.20))
    for sz_ in (1.0, -1.0):
        crack = [(-0.40, 1.30), (-0.22, 1.18), (-0.06, 1.32), (0.10, 1.10), (0.30, 1.24), (0.42, 1.06)]
        parts.append(tube([(x, y, 0.30 * sz_) for x, y in crack], 0.022, "fire", 3))
    parts.append(tube([(0.47, 1.00, 0.0), (0.47, 1.18, 0.10), (0.47, 1.36, -0.08)], 0.022, "fire", 3))
    return parts


# ---------------------------------------------------------------- guardian4: the Widow of the Tower

def g_widow_helm():
    """The Widow's helm: a close black helm with a long sloped visor, one thin line of light, and a small crown."""
    prof = [(0.46, -0.12), (0.54, 0.04), (0.58, 0.36), (0.58, 0.70), (0.50, 0.94), (0.32, 1.10), (0.0, 1.14)]
    at = _interp(prof)
    parts = [lathe(prof, 10, "iron_black", sz=1.08)]
    parts += _slit(lambda y: at(y) * 1.04, 0.52, 0.02, 0.62, sz=1.08)
    parts.append(lathe([(0.36, 1.00), (0.38, 1.08), (0.37, 1.14)], 8, "tarnish", sz=1.08))
    for k in range(5):
        a = 2 * math.pi * k / 5
        x, z = math.sin(a) * 0.37, math.cos(a) * 0.37 * 1.08
        parts.append(spike((x, 1.12, z), (x * 1.08, 1.40, z * 1.08), 0.05, "tarnish", 4))
    veil = lathe([(0.60, -0.10), (0.58, 0.40), (0.52, 0.90), (0.36, 1.10)], 6, "bone", sz=1.12, arc=(math.pi - 1.25, math.pi + 1.25))
    parts.append(veil)
    return parts


def g_widow_veil():
    """The Widow's veil and train: a pale veil falling from the crown to the floor behind her over a long black train."""
    hem = [-1.08, -1.20, -1.02, -1.24, -1.14, -1.26, -1.06, -1.22, -1.00]
    _, veil = _hang(0.42, 0.70, 0.78, -1.18, -0.46, -0.92, hem, "bone", "cloth_dk", bow=0.12)
    hem2 = [-1.14, -1.20, -1.12, -1.22, -1.14, -1.20, -1.14]
    _, train = _hang(0.46, 0.86, -0.30, -1.18, -0.36, -1.20, hem2, "cloth_dk", "char", bow=0.30)
    return veil + train


def g_gown():
    """The Widow's gown: a long black skirt from the waist to the floor, open in front for her stride, ragged at the hem."""
    def rag(a, i, r, y):
        if i == 3:
            back = max(0.0, -math.cos(a))
            return r * (1.0 + 0.25 * back), y - 0.06 * (0.5 + 0.5 * math.sin(a * 6.0)) - 0.04 * back
        return r, y
    arc = (0.75, 2 * math.pi - 0.75)
    skirt = lathe([(0.44, 0.16), (0.52, -0.10), (0.66, -0.36), (0.80, -0.54)], 12, "cloth_dk", sz=0.86, arc=arc, shape=rag)
    belt = lathe([(0.445, 0.08), (0.455, 0.18)], 10, "tarnish", sz=0.84)
    plates = []
    for sgn in (1.0, -1.0):
        plates.append(slab([(-0.10, 0.10, 0.10), (-0.11, 0.11, -0.22), (-0.06, 0.06, -0.30)], 0.016, "iron_black").turned("x", 12).moved(dx=0.18 * sgn, dz=0.40))
    return [skirt, belt] + plates


def g_widow_bodice():
    """The ember at the Widow's breast, set in black plate, and slim pauldrons."""
    parts = [ball((0.0, 0.02, 0.40), 0.07, "fire", 6, 4), lathe([(0.11, 0.0), (0.08, 0.04), (0.0, 0.05)], 6, "tarnish").turned("x", 90).moved(dy=0.02, dz=0.37)]
    for sgn in (1.0, -1.0):
        c = (0.56 * sgn, 0.24, 0.0)
        parts.append(lathe([(1.0, -0.02), (0.95, 0.07), (0.70, 0.17), (0.0, 0.22)], 6, "iron_black", sx=0.28, sz=0.34, smooth=False).moved(*c))
        parts.append(lathe([(1.0, -0.12), (0.98, -0.02)], 6, "iron_black", sx=0.30, sz=0.36).moved(*c))
        parts.append(spike((0.60 * sgn, 0.40, 0.0), (0.70 * sgn, 0.62, -0.04), 0.05, "iron_black", 4))
    return parts


def g_widow_sword():
    """The Widow's greatsword: a long straight black blade, a cross guard drooping at the ends, a long grip."""
    parts = [blade(0.08, 1.86, 2.16, 0.10, 0.026, "iron_black", 0.085)]
    parts.append(prism([(-0.105, 0.08), (0.105, 0.08), (0.09, 1.86), (0.0, 2.16), (-0.09, 1.86)], -0.004, 0.004, "iron_edge"))
    parts.append(prism([(-0.40, -0.06), (-0.34, 0.02), (0.34, 0.02), (0.40, -0.06), (0.42, 0.06), (0.30, 0.08), (-0.30, 0.08), (-0.42, 0.06)], -0.045, 0.045, "iron_black"))
    parts += [rod((0, -0.44, 0), (0, 0.0, 0), 0.04, "strap", 6), ball((0, -0.48, 0), 0.075, "tarnish", 6, 3)]
    return parts


# ---------------------------------------------------------------- guardian5: the Hollow Regent

def g_flame_crown():
    """The Hollow Regent's head: a black helm with a bone face, a tall spiked crown and fire streaming up out of it."""
    prof = [(0.48, -0.12), (0.57, 0.02), (0.62, 0.30), (0.625, 0.64), (0.59, 0.90), (0.48, 1.04), (0.0, 1.10)]
    at = _interp(prof)
    parts = [lathe(prof, 8, "iron_black", sz=1.03)]
    parts.append(lathe([(at(0.0) * 1.05, 0.0), (at(0.30) * 1.05, 0.30), (at(0.60) * 1.045, 0.60), (at(0.80) * 1.04, 0.80)], 8, "bone", sz=1.03, arc=(-0.72, 0.72)))
    parts.append(box((-0.03, 0.04, 0.0), (0.03, 0.34, 0.02), "void").moved(dz=at(0.2) * 1.08))
    for sgn in (1.0, -1.0):
        parts.append(box((0.13 * sgn - 0.06, 0.42, 0.0), (0.13 * sgn + 0.06, 0.50, 0.02), "fire").turned("y", 14 * sgn).moved(dz=at(0.46) * 1.08))
    parts.append(lathe([(0.60, 0.84), (0.66, 0.92), (0.62, 1.02)], 8, "iron_black", sz=1.03))
    for k in range(7):
        a = 2 * math.pi * k / 7
        x, z = math.sin(a) * 0.60, math.cos(a) * 0.60 * 1.03
        tall = 0.80 if k == 0 else (0.62 if k % 2 else 0.46)
        parts.append(spike((x, 0.96, z), (x * 1.18, 0.96 + tall, z * 1.18), 0.10, "iron_black", 4))
    for (x, z, h, lean) in ((0.0, -0.10, 1.10, -0.40), (0.24, -0.20, 0.80, -0.36), (-0.24, -0.16, 0.86, -0.42), (0.0, 0.16, 0.70, -0.20)):
        parts.append(spike((x, 1.00, z), (x * 1.3, 1.00 + h, z + lean), 0.17, "fire", 4))
    return parts


def g_bone_pauldrons():
    """The Regent's bone plate: great white pauldrons broken into spikes, black between the plates, a high collar."""
    parts = []
    for sgn in (1.0, -1.0):
        c = (0.60 * sgn, 0.24, 0.0)
        parts.append(lathe([(1.0, -0.06), (0.96, 0.06), (0.72, 0.16), (0.0, 0.22)], 6, "bone", sx=0.33, sz=0.38, smooth=False).moved(*c))
        parts.append(lathe([(1.0, -0.18), (0.98, -0.06)], 6, "void", sx=0.35, sz=0.40).moved(*c))
        parts.append(lathe([(1.0, -0.30), (0.98, -0.18)], 6, "bone", sx=0.33, sz=0.38).moved(*c))
        for k, (dx, dz, h) in enumerate([(0.10, 0.0, 0.30), (0.0, 0.22, 0.20), (0.0, -0.22, 0.22), (0.24, 0.0, 0.14)]):
            b = np.array([c[0] + dx * sgn, c[1] + (0.14 if k < 3 else -0.10), dz])
            parts.append(spike(b, b + np.array([0.18 * sgn, h, dz * 0.4]), 0.08, "bone", 4))
    parts.append(lathe([(0.50, 0.30), (0.56, 0.48), (0.62, 0.62)], 8, "iron_black", sz=0.95, arc=(1.9, 2 * math.pi - 1.9), smooth=False))
    parts.append(lathe([(0.51, 0.34), (0.52, 0.42)], 8, "seam", sz=0.95, arc=(1.9, 2 * math.pi - 1.9)))
    return parts


def g_spot_cape():
    """The Regent's cape: wide, to the floor, white hide with great black spots."""
    hem = [-1.04, -0.96, -1.10, -0.98, -1.08, -1.12, -0.96, -1.06, -1.00, -1.10, -0.98]
    p, parts = _hang(0.50, 0.92, 0.32, -1.06, -0.44, -0.80, hem, "bone", "bone", bow=0.26)
    spots = [(1, 2, 0.13), (3, 1, 0.10), (5, 2, 0.14), (8, 1, 0.11), (9, 3, 0.14), (2, 4, 0.16), (6, 4, 0.15), (7, 2, 0.10), (5, 5, 0.12)]
    for c, r, rad in spots:
        q = p[r, c]
        rad = rad * (1.0 + 0.5 * r / 5)
        disc = lathe([(rad, 0.0), (0.0, -0.008)], 7, "void").turned("x", 90)
        parts.append(disc.scaled(1.0, 1.25, 1.0).moved(q[0], q[1], q[2] - 0.012))
    return parts


def g_regent_cleaver():
    """The Regent's cleaver: a huge slab of a blade, square-backed, its end swept into a hook, two coals set in the flat."""
    rows = [(-0.16, 0.20, 0.10), (-0.18, 0.24, 0.40), (-0.18, 0.26, 1.40), (-0.18, 0.30, 1.62), (-0.08, 0.40, 1.78), (0.30, 0.44, 1.86)]
    parts = [wedge(rows, 0.04, "iron_black")]
    parts.append(tube([(ex + 0.004, y, 0.0) for _sx, ex, y in rows], [0.02] * (len(rows) - 1) + [0.008], "iron_edge", 3))
    for y in (0.62, 1.04):
        for z in (0.035, -0.035):
            parts.append(lathe([(0.045, 0.0), (0.0, 0.012)], 6, "fire").turned("x", 90 if z > 0 else -90).moved(0.0, y, z))
    parts.append(box((-0.24, -0.02, -0.07), (0.32, 0.10, 0.07), "iron_black"))
    parts += [rod((0, -0.70, 0), (0, 0.0, 0), 0.045, "strap", 6)]
    for y in (-0.58, -0.40, -0.22):
        parts.append(lathe([(0.052, y - 0.03), (0.052, y + 0.03)], 6, "seam"))
    parts.append(ball((0, -0.76, 0), 0.08, "iron_black", 5, 2))
    for k in range(4):
        parts.append(spike((0, -0.76, 0), (math.sin(k * math.pi / 2) * 0.16, -0.76, math.cos(k * math.pi / 2) * 0.16), 0.03, "iron_black", 3))
    return parts


PIECES = {
    "G1StoveHelm": (g_stove_helm, "head"),
    "G1FireCage": (g_fire_cage, "chest"),
    "G1Tabard": (g_tabard, "hips"),
    "G1LongCloak": (g_long_cloak, "chest"),
    "G1BellMace": (g_bell_mace, "handslot.r"),
    "G2WrapHead": (g_wrapped_head, "head"),
    "G2WrapScarf": (g_wrap_scarf, "chest"),
    "G2EmberSash": (g_ember_sash, "hips"),
    "G2Ribbons": (g_ribbons, "chest"),
    "G2AshBlade": (g_ash_blade, "handslot.r"),
    "G3GraveHelm": (g_grave_helm, "head"),
    "G3BoneHulk": (g_bone_hulk, "chest"),
    "G3BoneTassets": (g_bone_tassets, "hips"),
    "G3GraveHammer": (g_grave_hammer, "handslot.r"),
    "G4WidowHelm": (g_widow_helm, "head"),
    "G4WidowVeil": (g_widow_veil, "chest"),
    "G4Gown": (g_gown, "hips"),
    "G4WidowBodice": (g_widow_bodice, "chest"),
    "G4WidowSword": (g_widow_sword, "handslot.r"),
    "G5FlameCrown": (g_flame_crown, "head"),
    "G5BonePauldrons": (g_bone_pauldrons, "chest"),
    "G5SpotCape": (g_spot_cape, "chest"),
    "G5RegentCleaver": (g_regent_cleaver, "handslot.r"),
}
