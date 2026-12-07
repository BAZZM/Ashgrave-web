"""The tower's gear: the Sworn (elite1..elite5) and the five lesser guards (lesser1..lesser5) of rig.json.

Merged into make_gear.py's PIECES by make_gear.extra_pieces(). Frames as make_gear.py's header says. Every name here
starts with T so it cannot meet another lane's piece. Art: foe_sworn, foe_lurker, foe_forge_hand, foe_rook_sentry,
foe_pyre and foe_thrall in the Midjourney picks.
"""
from make_gear import *  # noqa: F401,F403
from make_gear import _all, _interp, _shield, _slit, _hilt, _seam  # noqa: F401  (underscored names skip the star)


# ---------------------------------------------------------------- the Sworn: one order, four arms

def _sworn_helm(tines, tall, glow_k=1.0):
    """A closed barrel helm, flat on top, one eye-line; a crown of iron tines round the top, each tipped with fire."""
    prof = [(0.50, -0.12), (0.60, 0.04), (0.62, 0.70), (0.61, 1.00), (0.52, 1.06), (0.0, 1.07)]
    at = _interp(prof)
    parts = [lathe(prof, 8, "iron_black", sz=1.03, smooth=False)]
    parts += _slit(at, 0.52, 0.026, 0.70, sz=1.03)
    parts.append(box((-0.02, 0.10, 0.0), (0.02, 0.42, 0.012), "void").moved(dz=at(0.3) * 1.03 + 0.004))
    parts.append(lathe([(0.64, 0.90), (0.67, 1.10), (0.60, 1.10)], 8, "char", sz=1.03, smooth=False))
    for k in range(tines):
        a = 2 * math.pi * (k + 0.5) / tines
        x, z = math.sin(a) * 0.60, math.cos(a) * 0.60 * 1.03
        h = tall * (1.0 if k % 2 == 0 else 0.72) * (1.0 + 0.15 * math.cos(a))
        top = (x * 1.10, 1.06 + h, z * 1.10)
        parts.append(spike((x, 1.04, z), top, 0.075, "iron_black", 4))
        parts.append(spike((top[0] * 0.98, top[1] - 0.10, top[2] * 0.98), (top[0], top[1] + 0.16 * glow_k, top[2]), 0.05, "fire", 3))
    return parts


def sworn_helm():
    return _sworn_helm(7, 0.36)


def sworn_helm_tall():
    """The Warden's helm: the same barrel, a taller crown."""
    return _sworn_helm(9, 0.56, 1.3)


def _sun(r, rays, sw_core="fire", sw_ray="seam", ray_len=2.6):
    """The Sworn's red sun, lying in the XY plane facing +Z: a disc and uneven rays."""
    parts = [lathe([(0.0, 0.02), (r, 0.0)], 8, sw_core).turned("x", 90)]
    for k in range(rays):
        a = 2 * math.pi * k / rays + 0.2
        ln = r * ray_len * (1.0 if k % 2 == 0 else 0.62)
        c, s = math.cos(a), math.sin(a)
        poly = [(c * r * 0.8 - s * r * 0.22, s * r * 0.8 + c * r * 0.22), (c * ln, s * ln), (c * r * 0.8 + s * r * 0.22, s * r * 0.8 - c * r * 0.22)]
        parts.append(Part([(x, y, 0.012) for x, y in poly][::-1], [[0, 1, 2]], sw_ray))
    return parts


def _spiked_pauldrons(span, spikes, k=1.0, sw="iron_black"):
    """Narrow black plate shoulders (the Sworn are lean, not the KayKit knight's barrels), spikes standing out of each."""
    parts = []
    for sgn in (1.0, -1.0):
        c = (span * sgn, 0.24, 0.0)
        parts.append(lathe([(1.0, -0.06), (0.92, 0.08), (0.0, 0.18)], 7, sw, sx=0.30 * k, sz=0.34 * k, smooth=False).moved(*c))
        parts.append(lathe([(1.0, -0.18), (0.94, -0.06)], 7, sw, sx=0.31 * k, sz=0.35 * k, smooth=False).moved(c[0] + 0.02 * sgn, c[1], c[2]))
        for j in range(spikes):
            dz = (j - (spikes - 1) / 2.0) * 0.18
            b = np.array([c[0] + 0.05 * sgn, c[1] + 0.08, dz])
            parts.append(spike(b, b + np.array([0.20 * sgn * k, (0.26 - 0.08 * abs(dz) / 0.18) * k, dz * 0.5]), 0.06, "iron_edge", 4))
    return parts


def _surcoat():
    """A black surcoat over the KayKit breastplate, so the Sworn read black from the front."""
    return [lathe([(0.42, -0.52), (0.47, -0.22), (0.48, 0.06), (0.43, 0.24), (0.36, 0.40)], 10, "char", sx=0.95, sz=0.86, smooth=False)]


def sun_mantle():
    """The Sworn harness: a black surcoat, spiked black pauldrons, a gorget, the red sun on the breast."""
    return _surcoat() + _spiked_pauldrons(0.54, 2) + _all(_sun(0.075, 8), dy=0.02, dz=0.43)


def sun_mantle_heavy():
    """The Maul's harness: broader pauldrons with three spikes each and a bigger sun."""
    return _surcoat() + _spiked_pauldrons(0.58, 3, 1.15) + _all(_sun(0.095, 10), dy=0.0, dz=0.45)


def _coat_skirt(r_top, r_low, y_low, front_gap, sw="char", hem="void", tails=13):
    """A long coat skirt on the hips, open at the front so the legs can stride, with a narrow tabard hung between them."""
    seg = tails
    a0, a1 = front_gap, 2 * math.pi - front_gap

    def rag(a, i, r, y):
        if i == 2:
            k = int(round((a - a0) / (a1 - a0) * seg))
            return r * (1.0 + 0.04 * (k % 2)), y - (0.16 if k % 2 else 0.0) - 0.05 * math.sin(k * 2.3)
        return r, y
    prof = [(r_top, 0.08), ((r_top + r_low) * 0.5, (0.08 + y_low) * 0.5), (r_low, y_low)]
    body = lathe(prof[:2], seg, sw, sz=0.9, arc=(a0, a1))
    low = lathe(prof[1:], seg, hem, sz=0.9, arc=(a0, a1), shape=lambda a, i, r, y: rag(a, i + 1, r, y))
    tab = slab([(-0.15, 0.15, 0.06), (-0.17, 0.17, y_low * 0.6), (-0.13, 0.13, y_low - 0.04), (-0.02, 0.02, y_low - 0.16)], 0.012, sw).moved(dz=r_top * 0.9 + 0.03)
    belt = lathe([(r_top + 0.02, 0.02), (r_top + 0.03, 0.12)], 10, "strap", sz=0.9)
    return [body, low, tab, belt]


def sworn_skirt():
    return _coat_skirt(0.40, 0.56, -0.86, 0.85)


def sworn_greatsword():
    """The Blade's greatsword: a long pale blade, a wide guard, a long grip for two hands."""
    parts = [blade(0.06, 1.78, 2.10, 0.13, 0.03, "iron_edge", 0.11)]
    parts.append(prism([(-0.13, 0.06), (-0.20, 0.10), (-0.13, 0.20)], -0.02, 0.02, "iron_edge"))
    parts.append(prism([(0.13, 0.20), (0.20, 0.10), (0.13, 0.06)], -0.02, 0.02, "iron_edge"))
    parts += _hilt([(-0.36, -0.02), (0.36, -0.02), (0.40, 0.08), (-0.40, 0.08)], 0.46, [ball((0, -0.50, 0), 0.07, "iron_black", 6, 3)])
    parts += _seam(0.30, 1.40, 0.03, "char", 0.018)
    return parts


def sworn_maul():
    """The Maul's weapon: a ball of iron thick with spikes on a long black haft."""
    parts = [rod((0, -0.62, 0), (0, 1.36, 0), 0.045, "iron_black", 6), ball((0, -0.64, 0), 0.06, "iron", 5, 3)]
    for y in (-0.30, 0.0):
        parts.append(lathe([(0.055, y), (0.055, y + 0.12)], 6, "strap"))
    c = np.array([0.0, 1.50, 0.0])
    parts.append(ball(tuple(c), 0.21, "iron_black", 6, 3))
    dirs = [(0, 1, 0)] + [(math.cos(a) * 0.9, 0.35, math.sin(a) * 0.9) for a in np.linspace(0, 2 * math.pi, 6, endpoint=False)] + \
           [(math.cos(a + 0.5) * 0.8, -0.55, math.sin(a + 0.5) * 0.8) for a in np.linspace(0, 2 * math.pi, 4, endpoint=False)]
    for d in dirs:
        d = np.asarray(d, np.float32)
        d /= np.linalg.norm(d)
        parts.append(spike(c + d * 0.17, c + d * 0.40, 0.06, "iron_edge", 4))
    return parts


def sun_shield():
    """The Maul's shield: tall, square-shouldered, black, a pale rim and the red sun."""
    def half(y):
        if y > 0.86:
            return 0.44 * max(0.1, 1.0 - (y - 0.86) / 0.12)
        if y < -0.80:
            return 0.44 * max(0.35, 1.0 - (-0.80 - y) / 0.20)
        return 0.44 + 0.02 * (y + 0.8) / 1.6
    parts = _shield(half, [0.98, 0.86, -0.80, -1.00], 0.45, "char", "bone", depth=0.06, cols=4)
    parts += _all(_sun(0.12, 8, ray_len=2.5), dy=0.12, dz=0.07)
    return parts


def sworn_sword():
    """The Keeper's sword: a slim straight blade, a down-swept guard."""
    parts = [blade(0.05, 1.22, 1.50, 0.07, 0.024, "iron_edge", 0.055)]
    parts += _hilt([(-0.26, -0.08), (-0.20, -0.01), (0.20, -0.01), (0.26, -0.08), (0.28, 0.0), (0.20, 0.06), (-0.20, 0.06), (-0.28, 0.0)],
                   0.30, [ball((0, -0.33, 0), 0.06, "iron_black", 6, 3)])
    return parts


def sworn_dagger():
    """The Keeper's off-hand dagger: a long narrow parrying blade."""
    parts = [blade(0.04, 0.62, 0.80, 0.05, 0.02, "iron_edge", 0.035)]
    parts += _hilt([(-0.16, 0.0), (0.16, 0.0), (0.18, 0.06), (-0.18, 0.06)], 0.20, [ball((0, -0.22, 0), 0.045, "iron_black", 5, 3)])
    return parts


def bell_staff():
    """The Warden's bell-staff: a tall black staff, ringed, with a great pale bell for a head."""
    parts = [rod((0, -0.90, 0), (0, 1.50, 0), 0.04, "iron_black", 6), spike((0, -0.90, 0), (0, -1.08, 0), 0.04, "iron_black", 4)]
    for y in (0.70, 1.44):
        parts.append(lathe([(0.04, y - 0.03), (0.08, y), (0.04, y + 0.03)], 5, "iron_black", smooth=False))
    bell = [(0.06, 1.50), (0.15, 1.60), (0.17, 1.82), (0.26, 1.99), (0.30, 2.06)]
    parts.append(lathe(bell, 9, "bone", smooth=False))
    parts.append(lathe([(0.29, 2.05), (0.0, 1.84)], 9, "void"))
    parts.append(lathe([(0.175, 1.79), (0.185, 1.85)], 9, "seam"))
    return parts


def sworn_cloak():
    """The Warden's long cloak: from the shoulders to the ground, wrapped round the sides, the hem burnt and torn."""
    cols = 13
    rows = []
    for r, t in enumerate([0.0, 0.25, 0.55, 0.85, 1.0]):
        row = []
        for c in range(cols):
            u = c / (cols - 1) * 2.0 - 1.0
            ang = u * (1.75 + 0.45 * t)  # round the back and well onto the sides, closing in front at the hem
            rad = 0.60 + 0.38 * t
            y = 0.34 - 1.70 * t
            if t == 1.0:
                y -= 0.12 * ((c * 7) % 3) / 2.0
            row.append([math.sin(ang) * rad, y, -math.cos(ang) * rad * 0.82])
        rows.append(row)
    p = np.asarray(rows, np.float32)
    parts = [grid(p[:4], "char"), grid(p[3:], "void")]
    parts.append(prism([(-0.03, 0.10), (0.03, 0.10), (0.04, -1.30), (0.0, -1.40), (-0.04, -1.30)], 0.0, 0.01, "seam").moved(dz=-0.60))
    for sgn in (1.0, -1.0):
        parts.append(ball((0.42 * sgn, 0.30, 0.30), 0.05, "tarnish", 5, 3))
    parts.append(tube([(0.42, 0.30, 0.30), (0.20, 0.14, 0.42), (0.0, 0.10, 0.45), (-0.20, 0.14, 0.42), (-0.42, 0.30, 0.30)], 0.02, "tarnish", 4))
    return parts


# ---------------------------------------------------------------- the lesser guards

def ash_cleaver():
    """The Ash Thrall's cleaver: broad, square-ended, the edge eaten into teeth."""
    rows = [(-0.06, 0.06, 0.05), (-0.07, 0.24, 0.18), (-0.07, 0.30, 0.40), (-0.07, 0.22, 0.46), (-0.07, 0.31, 0.56), (-0.07, 0.24, 0.66),
            (-0.07, 0.32, 0.78), (-0.07, 0.32, 1.06), (-0.07, 0.12, 1.12)]
    parts = [wedge(rows, 0.03, "rust")]
    parts += [rod((0, -0.36, 0), (0, 0.05, 0), 0.04, "wood", 5), box((-0.09, 0.02, -0.045), (0.09, 0.07, 0.045), "iron_black")]
    parts.append(box((-0.07, 0.30, -0.036), (-0.03, 1.04, 0.036), "iron_black"))
    return parts


def ash_rags():
    """The Ash Thrall's rags: a torn grey shroud over the shoulders, strips hanging to the knee."""
    def tear(a, i, r, y):
        if i == 0:
            return r * (1.0 + 0.06 * math.sin(a * 5.0)), y - 0.22 * (0.5 + 0.5 * math.sin(a * 7.0 + 1.0)) - 0.12 * max(0.0, math.cos(a))
        return r, y
    parts = [lathe([(1.0, -0.30), (0.90, 0.06), (0.70, 0.30), (0.56, 0.40)], 10, "linen", sx=0.64, sz=0.52, shape=tear, smooth=False, arc=(1.9, 2 * math.pi - 1.9))]
    for x, ln, z in ((0.30, 0.50, -0.40), (-0.26, 0.62, -0.42), (0.02, 0.70, -0.46), (0.50, 0.40, 0.0)):
        parts.append(slab([(x - 0.07, x + 0.06, -0.20), (x - 0.05, x + 0.05, -0.20 - ln * 0.6), (x - 0.01, x + 0.02, -0.20 - ln)], 0.01, "linen").moved(dz=z))
    return parts


def lurker_ring():
    """The Cistern Lurker's ring: a heavy iron ring cracked with fire, hung on a chain from the neck under the chin."""
    parts = []
    ring_c = (0.0, -0.06, 0.62)
    parts.append(ring(0.30, 0.065, "iron_black", 12, 5).moved(*ring_c))
    for a0, a1 in ((0.3, 1.3), (2.2, 3.0), (3.9, 5.0)):
        pts = [(math.cos(a) * 0.30, math.sin(a) * 0.30, 0.066) for a in np.linspace(a0, a1, 4)]
        parts.append(tube(pts, 0.02, "seam", 3).moved(*ring_c))
    top = np.array([0.0, ring_c[1] + 0.30, ring_c[2]])
    links = [top, (0.0, 0.30, 0.50), (0.0, 0.46, 0.30), (0.0, 0.50, 0.08)]
    for a, b in zip(links, links[1:]):
        parts.append(rod(a, b, 0.035, "iron_black", 4))
        parts.append(ball(tuple(np.asarray(b, np.float32)), 0.055, "iron", 4, 2))
    # the black ragged ridge down its back
    for k in range(7):
        y = 0.38 - k * 0.14
        z = -0.42 - 0.02 * k
        parts.append(spike((0.0, y, z + 0.06), (0.04 * (-1) ** k, y + 0.16, z - 0.30 - 0.05 * (k % 3)), 0.07, "char", 4))
    return parts


def lurker_claw():
    """The Lurker's hand: three long hooked claws."""
    parts = []
    for k, x in enumerate((-0.07, 0.0, 0.07)):
        ln = 0.78 if k == 1 else 0.64
        pts = [(x, 0.0, 0.0), (x * 1.4, ln * 0.45, 0.05), (x * 1.6, ln * 0.85, 0.16), (x * 1.6, ln, 0.30)]
        parts.append(tube(pts, [0.035, 0.028, 0.016, 0.004], "bone", 4))
    parts.append(ball((0, 0.0, 0), 0.07, "char", 5, 3))
    return parts


def brazier_cage():
    """The Forge Hand's body: a round iron brazier cage over the chest, a fire burning in it."""
    parts = [ball((0.0, 0.12, 0.04), 0.40, "fire", 8, 4, 1.05)]
    bowl = [(0.0, -0.40), (0.30, -0.38), (0.46, -0.26), (0.52, -0.12)]
    parts.append(lathe(bowl, 10, "iron_black", sz=0.95, smooth=False))
    parts.append(lathe([(0.50, 0.50), (0.56, 0.54), (0.56, 0.60), (0.48, 0.60)], 10, "iron_black", sz=0.95, smooth=False))
    for k in range(9):
        a = 2 * math.pi * k / 9 + 0.17
        s, c = math.sin(a), math.cos(a) * 0.95
        pts = [(s * 0.52, -0.12, c * 0.52), (s * 0.60, 0.12, c * 0.60), (s * 0.58, 0.36, c * 0.58), (s * 0.52, 0.56, c * 0.52)]
        parts.append(tube(pts, 0.03, "iron", 4))
    # a back plate, so the fire reads as held in a body and not hung in the air
    parts.append(lathe([(0.50, -0.14), (0.58, 0.14), (0.54, 0.50)], 8, "iron_black", sz=0.95, arc=(2.2, 2 * math.pi - 2.2), smooth=False))
    # the tongues of fire standing out of the top
    for k, (x, z, h) in enumerate(((0.0, 0.05, 0.42), (0.20, 0.0, 0.26), (-0.18, 0.10, 0.30), (0.05, -0.20, 0.22))):
        parts.append(spike((x, 0.40, z), (x * 0.7, 0.60 + h, z * 0.7), 0.13, "fire", 4))
    return parts


def forge_chimney():
    """The Forge Hand's head: no face, a small iron flue with a flared cap, a slot of light."""
    parts = [lathe([(0.36, 0.0), (0.38, 0.30), (0.30, 0.70), (0.30, 0.90), (0.52, 1.0), (0.52, 1.08), (0.0, 1.08)], 6, "iron_black", smooth=False)]
    parts.append(box((-0.14, 0.40, 0.30), (0.14, 0.46, 0.37), "fire"))
    parts.append(box((-0.30, 0.95, -0.04), (0.30, 1.30, 0.04), "iron_black").turned("y", 30))
    return parts


def forge_hammer():
    """The Forge Hand's sledge: a long iron haft, a block head with a tapered peen."""
    parts = [rod((0, -0.50, 0), (0, 1.12, 0), 0.04, "iron_black", 5), lathe([(0.05, -0.30), (0.05, 0.0)], 5, "strap")]
    parts.append(box((-0.18, 1.04, -0.14), (0.14, 1.36, 0.14), "iron_black"))
    parts.append(lathe([(0.0, 0.0), (0.16, 0.0), (0.06, 0.26), (0.0, 0.26)], 5, "iron", smooth=False).turned("z", 90).moved(dx=-0.18, dy=1.20))
    parts.append(box((0.14, 1.02, -0.16), (0.18, 1.38, 0.16), "iron_edge"))
    return parts


def forge_tongs():
    """The Forge Hand's tongs: two long arms crossed at a rivet, holding a bar still glowing from the fire."""
    parts = []
    for sgn in (1.0, -1.0):
        parts.append(tube([(0.04 * sgn, -0.22, 0), (0.03 * sgn, 0.40, 0), (-0.02 * sgn, 0.78, 0), (-0.07 * sgn, 1.00, 0), (-0.03 * sgn, 1.12, 0)],
                          0.022, "iron_black", 4))
    parts.append(ball((0, 0.62, 0), 0.04, "iron", 4, 2))
    parts.append(slab([(-0.03, 0.03, 1.02), (-0.04, 0.04, 1.40), (-0.01, 0.01, 1.52)], 0.015, "fire").turned("y", 90))
    return parts


def rook_helm():
    """The Rook Sentry's helm: a closed black helm drawn out into a long crow's beak, a ruff of quills at the back."""
    prof = [(0.48, -0.10), (0.56, 0.02), (0.60, 0.28), (0.60, 0.66), (0.54, 0.92), (0.36, 1.08), (0.0, 1.13)]
    at = _interp(prof)
    parts = [lathe(prof, 10, "iron_black", sz=1.04, smooth=False)]
    for sgn in (1.0, -1.0):
        parts.append(box((0.17 * sgn - 0.07, 0.60, at(0.6) * 0.94), (0.17 * sgn + 0.07, 0.65, at(0.6) * 1.04 + 0.02), "glow"))
    beak = [(0.0, 0.62, 0.40), (0.0, 0.54, 0.80), (0.0, 0.40, 1.16), (0.0, 0.20, 1.42), (0.0, 0.02, 1.54)]
    parts.append(tube(beak, [0.24, 0.17, 0.11, 0.06, 0.01], "iron_black", 5))
    parts.append(tube([(0.0, 0.84, 0.30), (0.0, 0.86, 0.66), (0.0, 0.72, 0.94)], [0.07, 0.05, 0.01], "iron_edge", 4))
    for k in range(5):
        a = math.pi + (k - 2) * 0.34
        x, z = math.sin(a) * 0.48, math.cos(a) * 0.48
        parts.append(spike((x, 0.80, z), (x * 1.5, 1.20 + 0.10 * (k % 2), z * 1.7), 0.09, "char", 3))
    return parts


def _feather_tier(rx, rz, y0, y1, sw, seg, cut, phase):
    def quill(a, i, r, y):
        if i == 0:
            k = (int(round(a / (2 * math.pi) * seg)) + phase) % 2
            return r * (1.0 + 0.12 * k), y - cut * (0.4 + 0.6 * k)
        return r, y
    return lathe([(1.0, y0), (0.76, (y0 + y1) * 0.5), (0.58, y1)], seg, sw, sx=rx, sz=rz, shape=quill, smooth=False)


def feather_mantle():
    """The Rook Sentry's mantle: three tiers of black feathers over the shoulders, each cut into points."""
    return [_feather_tier(0.86, 0.66, -0.34, 0.10, "char", 16, 0.22, 0),
            _feather_tier(0.78, 0.60, -0.08, 0.30, "fur", 16, 0.18, 1),
            _feather_tier(0.66, 0.54, 0.16, 0.48, "char", 14, 0.14, 0)]


def feather_cloak():
    """The Rook Sentry's cloak: long, black, its hem cut into long feather points."""
    cols = 13
    rows = []
    for t in (0.0, 0.3, 0.65, 1.0):
        row = []
        for c in range(cols):
            u = c / (cols - 1) * 2.0 - 1.0
            ang = u * (1.25 + 0.25 * t)
            rad = 0.54 + 0.26 * t
            y = 0.30 - 1.45 * t
            if t == 1.0:
                y -= 0.34 if c % 2 else 0.0
            row.append([math.sin(ang) * rad, y, -math.cos(ang) * rad * 0.85])
        rows.append(row)
    p = np.asarray(rows, np.float32)
    return [grid(p[:3], "char"), grid(p[2:], "fur")]


def rook_spear():
    """The Rook Sentry's spear: a long black shaft, a long leaf blade, a hook below it."""
    parts = [rod((0, -1.00, 0), (0, 1.90, 0), 0.03, "iron_black", 5), spike((0, -1.00, 0), (0, -1.16, 0), 0.03, "iron_black", 4)]
    parts.append(blade(1.88, 2.20, 2.56, 0.07, 0.02, "iron_edge", 0.05))
    parts.append(prism([(0.02, 1.70), (0.20, 1.86), (0.12, 1.78), (0.02, 1.80)][::-1], -0.012, 0.012, "iron_black"))
    parts.append(lathe([(0.04, 1.80), (0.05, 1.90)], 5, "strap"))
    return parts


def tower_pyre_helm():
    """The tower's Pyre Guard: a pointed black sallet with a spiked crest, and a plume of fire streaming up off the back."""
    prof = [(0.50, -0.12), (0.58, 0.02), (0.62, 0.30), (0.61, 0.70), (0.52, 0.98), (0.30, 1.20), (0.0, 1.42)]
    at = _interp(prof)
    parts = [lathe(prof, 10, "iron_black", sz=1.04, smooth=False)]
    parts += _slit(at, 0.50, 0.028, 0.80, sz=1.04)
    for sgn in (1.0, -1.0):
        parts.append(spike((0.46 * sgn, 0.90, 0.0), (0.84 * sgn, 1.22, -0.10), 0.08, "iron_edge", 4))
    for k, (dx, h, back) in enumerate(((0.0, 0.70, 0.40), (0.14, 0.52, 0.52), (-0.14, 0.58, 0.48), (0.06, 0.40, 0.70))):
        parts.append(spike((dx, 1.08 - 0.06 * k, -0.18 - 0.06 * k), (dx * 1.8, 1.30 + h, -0.30 - back), 0.15 - 0.02 * k, "fire", 4))
    return parts


def tower_pyre_mantle():
    """A black surcoat cracked with ember seams, and spiked black pauldrons."""
    parts = _surcoat()
    for sgn in (1.0, -1.0):
        c = (0.52 * sgn, 0.24, 0.0)
        parts.append(lathe([(1.0, -0.04), (0.92, 0.08), (0.0, 0.20)], 7, "iron_black", sx=0.29, sz=0.34, smooth=False).moved(*c))
        parts.append(lathe([(1.0, -0.075), (1.0, -0.04)], 7, "seam", sx=0.30, sz=0.35).moved(*c))
        parts.append(lathe([(1.0, -0.20), (0.98, -0.075)], 7, "iron_black", sx=0.31, sz=0.36, smooth=False).moved(*c))
        parts.append(spike((c[0] + 0.04 * sgn, 0.38, 0.0), (c[0] + 0.28 * sgn, 0.72, -0.06), 0.07, "iron_edge", 4))
        parts.append(spike((c[0] + 0.10 * sgn, 0.32, -0.16), (c[0] + 0.28 * sgn, 0.52, -0.34), 0.05, "iron_edge", 4))
    # ember cracks in the surcoat: thin zigzags, front and back
    for z, pts in ((0.42, [(0.10, 0.16), (0.02, -0.02), (0.12, -0.16), (0.04, -0.40)]), (0.42, [(-0.16, 0.04), (-0.08, -0.12), (-0.20, -0.30)]),
                   (-0.42, [(0.0, 0.20), (0.10, -0.04), (-0.02, -0.30)])):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            w = 0.014 if z > 0 else -0.014  # wound so the face looks outward, front and back
            quad = [(x0 - w, y0, z), (x1 - w, y1, z), (x1 + w, y1, z), (x0 + w, y0, z)]
            parts.append(Part(quad, [[0, 1, 2], [0, 2, 3]], "seam"))
    return parts


def tower_pyre_skirt():
    return _coat_skirt(0.40, 0.54, -0.70, 0.95, sw="char", hem="char", tails=11)


def tower_glaive():
    """The Pyre Guard's glaive: a long black pole, a curved single-edged blade with a burning edge, a spike at the foot."""
    parts = [rod((0, -0.95, 0), (0, 1.40, 0), 0.032, "iron_black", 5), spike((0, -0.95, 0), (0, -1.15, 0), 0.03, "iron_black", 4)]
    rows = [(-0.04, 0.06, 1.30), (-0.05, 0.16, 1.54), (-0.04, 0.20, 1.82), (0.0, 0.18, 2.06), (0.06, 0.10, 2.26), (0.10, 0.10, 2.34)]
    parts.append(wedge(rows, 0.024, "iron_black"))
    edge = [(e - 0.03, e + 0.012, y) for _s, e, y in rows[:-1]]
    parts.append(slab(edge, 0.014, "fire"))
    parts.append(lathe([(0.05, 1.22), (0.07, 1.28), (0.05, 1.34)], 5, "iron_edge", smooth=False))
    return parts


PIECES = {
    "TSwornHelm": (sworn_helm, "head"),
    "TSwornHelmTall": (sworn_helm_tall, "head"),
    "TSunMantle": (sun_mantle, "chest"),
    "TSunMantleHeavy": (sun_mantle_heavy, "chest"),
    "TSwornSkirt": (sworn_skirt, "hips"),
    "TSwornCloak": (sworn_cloak, "chest"),
    "TSwornGreatsword": (sworn_greatsword, "handslot.r"),
    "TSwornMaul": (sworn_maul, "handslot.r"),
    "TSunShield": (sun_shield, "handslot.l"),
    "TSwornSword": (sworn_sword, "handslot.r"),
    "TSwornDagger": (sworn_dagger, "handslot.l"),
    "TBellStaff": (bell_staff, "handslot.r"),
    "TAshCleaver": (ash_cleaver, "handslot.r"),
    "TAshRags": (ash_rags, "chest"),
    "TLurkerRing": (lurker_ring, "chest"),
    "TLurkerClaw": (lurker_claw, "handslot.r"),
    "TBrazierCage": (brazier_cage, "chest"),
    "TForgeFlue": (forge_chimney, "head"),
    "TForgeHammer": (forge_hammer, "handslot.r"),
    "TForgeTongs": (forge_tongs, "handslot.l"),
    "TRookHelm": (rook_helm, "head"),
    "TFeatherMantle": (feather_mantle, "chest"),
    "TFeatherCloak": (feather_cloak, "chest"),
    "TRookSpear": (rook_spear, "handslot.r"),
    "TPyreHelm": (tower_pyre_helm, "head"),
    "TPyreMantle": (tower_pyre_mantle, "chest"),
    "TPyreSkirt": (tower_pyre_skirt, "hips"),
    "TGlaive": (tower_glaive, "handslot.r"),
}
