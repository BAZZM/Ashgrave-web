#!/usr/bin/env python3
"""The foes' Medieval Ninja Magic shapes (docs/ART_BIBLE_CEL.md section 10). Used by tailor_cast.py, which writes the files.

Each kind says what it does in a group fight by its outline, before its colour:
  striker  close cowl, half mask, long headband tails
  archer   antlers over a painted deer mask, a bow and a fan of arrows above the shoulder
  hexer    a tall lacquer hat, paper charms hung round the brim and on a hoop carried on the back
  healer   a round straw hat and a ring of big prayer beads over the shoulders, pale robes
  thrall   nobody's fighter: a wide straw hat with one charm hung over the face, the charm that commands it
Coordinates are mm from the jaw (y 0 = 1.6 m), as in tailor_cast.Cut. Shapes are rigid to one joint: the head, or
the chest for what is carried on the back.
"""
import math

from tailor_modular import material

SWATCHES = {"paper_charm": "EFE7D2", "vermilion": "9C332B", "straw": "D3AE66", "straw_dark": "8A6636",
            "lacquer": "1B1E33", "indigo": "2C3557", "steel_plate": "A9B4C6", "pine_dark": "24443A", "bow_wood": "7A4A2C",
            "bead_wood": "8A3B2A"}
SIDES = (-1, 1)


def inks():
    return {k: material(k, v) for k, v in SWATCHES.items()}


def at(a, w, d, x=0, z=0):
    """A point of an ellipse, by the angle from straight ahead (degrees, to the figure's left)."""
    a = math.radians(a)
    return x + w * math.sin(a), z + d * math.cos(a)


def shell(c, rows, ink, n=16):
    """A closed skin through rows of (y, half width, half depth, z). `ink(row, angle)` names each face, None leaves a hole."""
    for r, (lo, hi) in enumerate(zip(rows, rows[1:])):
        for i in range(n):
            a, b = 360 * i / n - 180, 360 * (i + 1) / n - 180
            name = ink(r, (a + b) / 2)
            if name is None:
                continue
            quad = []
            for (y, w, d, z), t in ((lo, a), (lo, b), (hi, b), (hi, a)):
                px, pz = at(t, w, d, 0, z)
                quad.append((px, y, pz))
            if hi[1] < 1:
                quad = quad[:3]
            c.face(name, *quad)


def ribbon(c, ink, pts, width, up=(0, 1, 0)):
    """A flat strip through points, `width` at each of them."""
    edge = [[tuple(p[k] + s * w / 2 * up[k] for k in range(3)) for s in SIDES] for p, w in zip(pts, width)]
    for (a, b), (d, e) in zip(edge, edge[1:]):
        c.face(ink, a, b, e, d)


def charm(c, x, y, z, w, h, turn=0.0, lean=0.0, mark="vermilion"):
    """A paper charm hung by its top edge at (x, y, z), facing `turn` degrees from straight ahead, with one brush mark."""
    s, k = math.sin(math.radians(turn)), math.cos(math.radians(turn))

    def p(u, v, out=0.0):
        o = out + lean * v / h
        return x + u * k + o * s, y - v, z - u * s + o * k

    c.face("paper_charm", p(-w / 2, 0), p(w / 2, 0), p(w / 2, h), p(-w / 2, h))
    for out in (4, -4):  # both faces, so it reads from behind too
        c.face(mark, p(-w * .30, h * .16, out), p(w * .30, h * .12, out), p(w * .30, h * .22, out), p(-w * .30, h * .26, out))
        c.face(mark, p(-w * .08, h * .12, out), p(w * .10, h * .12, out), p(w * .05, h * .80, out), p(-w * .04, h * .86, out))
        c.face(mark, p(-w * .28, h * .52, out), p(w * .30, h * .44, out), p(w * .28, h * .55, out), p(-w * .22, h * .62, out))


def straw_hat(c, y, r, h, tilt=0.0, back=0):
    """A wide shallow cone. The ribs are every fourth face, the rim is a darker band."""
    def lift(pt):
        px, py, pz = pt
        return px, py + pz * tilt, pz - back

    n = 16
    for i in range(n):
        a, b = 360 * i / n, 360 * (i + 1) / n
        rim = [lift((at(t, r, r)[0], y, at(t, r, r)[1])) for t in (a, b)]
        band = [lift((at(t, r * .86, r * .86)[0], y + h * .13, at(t, r * .86, r * .86)[1])) for t in (a, b)]
        top = lift((0, y + h, 0))
        c.face("straw_dark", rim[0], rim[1], band[1], band[0])
        c.face("straw_dark" if i % 4 == 0 else "straw", band[0], band[1], top)
        c.face("straw_dark", rim[0], rim[1], lift((0, y + h * .3, 0)))


def thrall(c):
    straw_hat(c, 196, 262, 150, .20, 40)  # tipped back: the head hangs forward
    charm(c, 0, 204, 168, 84, 190, lean=-14)
    for s in SIDES:  # the cord under the chin
        ribbon(c, "vermilion", [(s * 92, 190, 30), (s * 84, 60, 44), (0, -34, 96)], [12, 12, 12], (0, 0, 1))


def striker(c):
    c.part.parts.clear()
    rows = [(-70, 88, 92, -6), (-30, 96, 118, 2), (20, 103, 134, 4), (74, 108, 136, 2), (134, 112, 134, -2),
            (150, 114, 136, -3), (190, 113, 135, -4), (238, 92, 108, -10), (274, 48, 60, -16), (286, 0, 0, -18)]

    def ink(r, a):
        front = abs(a) < 68
        if r == 3 and abs(a) < 60:
            return None  # the eyes
        if r < 3:
            return "vermilion" if front else "indigo"
        return "vermilion" if r in (5, 4) else "indigo"
    shell(c, rows, ink)
    # The fold down the mask, the brow plate with one brushed stroke, the knot and two long tails.
    c.fold("vermilion", (0, 44, 158), (-34, 70, 128), (34, 70, 128), (22, -26, 122), (-22, -26, 122))
    c.face("steel_plate", (-56, 146, 128), (56, 146, 128), (50, 196, 126), (-50, 196, 126))
    c.face("lacquer", (-30, 160, 133), (26, 172, 133), (30, 182, 133), (-26, 170, 133))
    c.stone("vermilion", 0, 168, -150, 34, 26, -26)
    for s, fall in ((1, 150), (-1, 250)):
        ribbon(c, "vermilion", [(0, 170, -146), (s * 60, 176, -210), (s * 130, 140 - fall * .3, -290),
                                (s * 176, 150 - fall * .8, -360), (s * 236, 120 - fall, -420)], [34, 46, 52, 48, 14])


def archer(c):
    # A painted deer mask under the antlers that were there already.
    top, brow, mid, low = 196, 142, 62, -34
    for s in SIDES:
        c.face("paper_charm", (0, top, 134), (s * 58, top - 14, 112), (s * 74, brow, 104), (0, brow, 146))
        c.face("paper_charm", (0, brow, 146), (s * 74, brow, 104), (s * 62, mid, 112), (0, mid, 178))
        c.face("paper_charm", (0, mid, 178), (s * 62, mid, 112), (s * 26, low, 128), (0, low, 164))
        c.face("lacquer", (s * 18, 124, 146), (s * 66, 138, 114), (s * 60, 108, 120), (s * 26, 98, 154))
        c.face("vermilion", (s * 34, 92, 150), (s * 60, 100, 122), (s * 40, 24, 134), (s * 30, 30, 146))
        c.fold("bone_ivory", (s * 156, 152, 8), (s * 100, 178, 40), (s * 96, 132, 50), (s * 104, 150, 6))
    c.face("vermilion", (-9, 190, 140), (9, 190, 140), (5, 146, 150), (-5, 146, 150))
    c.face("lacquer", (-20, 0, 172), (20, 0, 172), (12, -30, 168), (-12, -30, 168))
    # On the back: a quiver over the right shoulder with its arrows fanned high, and the long bow across.
    c.on("chest")
    c.rings("bow_wood", (-60, -400, -236, 44, 40), (-128, -44, -226, 52, 46), n=6)
    c.rings("vermilion", (-120, -86, -227, 56, 50), (-126, -56, -226, 56, 50), n=6)
    for i in range(5):
        a = math.radians(4 + i * 13)
        x0, y0 = -120 - i * 6, -50
        x1, y1 = x0 - 470 * math.sin(a), y0 + 470 * math.cos(a)
        nx, ny = math.cos(a), math.sin(a)
        z = -226 - (i - 2) * 8
        c.face("bow_wood", (x0 - 5 * nx, y0 - 5 * ny, z), (x0 + 5 * nx, y0 + 5 * ny, z), (x1 + 5 * nx, y1 + 5 * ny, z), (x1 - 5 * nx, y1 - 5 * ny, z))
        xm, ym = x0 + (x1 - x0) * .66, y0 + (y1 - y0) * .66
        for s in SIDES:
            c.face("paper_charm" if i % 2 == 0 else "vermilion", (xm, ym, z + 3), (xm + s * 30 * nx, ym + s * 30 * ny + 26, z + 3),
                   (x1 + s * 30 * nx, y1 + s * 30 * ny + 18, z + 3), (x1, y1, z + 3))
    bow = []
    for i in range(11):
        t = i / 5 - 1
        bow.append((300 * t + 150 * (1 - t * t) + (40 if abs(t) > .95 else 0) * (1 if t > 0 else -1),
                    -330 + 520 * -t - 90 * (1 - t * t) * -1, -276))
    ribbon(c, "bow_wood", bow, [10, 22, 26, 28, 30, 34, 30, 28, 26, 22, 10], (.86, .5, 0))
    ribbon(c, "paper_charm", [bow[0], bow[-1]], [5, 5], (.86, .5, 0))


def hexer(c):
    # A tall lacquer hat on a flat brim, over the hood.
    shell(c, [(190, 214, 206, -14), (198, 214, 206, -14), (204, 104, 116, -18), (320, 84, 92, -34), (450, 62, 66, -68),
              (540, 34, 36, -108), (568, 0, 0, -126)], lambda r, a: "lacquer")
    shell(c, [(206, 110, 122, -18), (236, 106, 117, -22)], lambda r, a: "vermilion")
    for i, a in enumerate((-78, -47, 47, 78, 118, 180, -118)):
        x, z = at(a, 196, 188)
        charm(c, x, 194, z - 14, 50, 128 + 24 * (i % 3), turn=a)
    # Seven charms pegged along a bent wooden hoop on the back, as a thunder god carries his drums: nothing hovers.
    c.on("chest")

    def tube(pts, r, n=6):
        rows = []
        for i, q in enumerate(pts):
            d = [b - a for a, b in zip(pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)])]
            size = math.hypot(d[0], d[1]) or 1
            side = (-d[1] / size, d[0] / size)
            rows.append([(q[0] + r * math.cos(k * math.tau / n) * side[0], q[1] + r * math.cos(k * math.tau / n) * side[1],
                          q[2] + r * math.sin(k * math.tau / n)) for k in range(n)])
        for lo, hi in zip(rows, rows[1:]):
            for k in range(n):
                c.face("bow_wood", lo[k], hi[k], hi[(k + 1) % n], lo[(k + 1) % n])
        for row in (rows[0][::-1], rows[-1]):
            c.face("bow_wood", *row)
    tube([(390 * math.sin(math.radians(a)), -110 + 390 * math.cos(math.radians(a)), -226) for a in range(-150, 151, 15)], 15)
    for s in SIDES:  # the two arms that hold it to the back
        tube([(s * 195, -448, -226), (s * 150, -400, -190), (s * 80, -330, -120)], 15)
    for i in range(7):
        a = math.radians(-96 + i * 32)
        x, y = 390 * math.sin(a), -110 + 390 * math.cos(a)
        u = (math.cos(a), -math.sin(a))
        v = (math.sin(a), math.cos(a))

        def p(du, dv, z=-250):
            return x + du * u[0] + dv * v[0], y + du * u[1] + dv * v[1], z
        c.face("paper_charm", p(-34, -66), p(34, -66), p(34, 66), p(-34, 66))
        for z in (-245, -255):
            c.face("ember", p(-6, -50, z), p(8, -50, z), p(5, 48, z), p(-5, 52, z))
            c.face("ember", p(-22, 20, z), p(24, 28, z), p(24, 38, z), p(-22, 32, z))
            c.face("ember", p(-20, -22, z), p(20, -14, z), p(20, -4, z), p(-20, -10, z))


def healer(c):
    # A dome, not the thrall's cone, over the scarf that was there already.
    rows = [(150, 232, 226, -8), (166, 226, 220, -8), (214, 188, 182, -10), (252, 128, 124, -12), (274, 62, 60, -14), (282, 0, 0, -14)]
    shell(c, rows, lambda r, a: "straw_dark" if r in (0, 2) else "straw")
    shell(c, [(150, 232, 226, -8), (196, 0, 0, -10)], lambda r, a: "straw_dark")
    c.on("chest")
    n = 18
    for i in range(n):  # larger and lower toward the front, where the great bead hangs
        a = math.radians(360 * i / n)
        front = (1 + math.cos(a)) / 2
        x, z = 236 * math.sin(a), -30 + 218 * math.cos(a)
        y, r = -92 - 190 * front ** 2, 30 + 10 * front
        ink = "ember" if i % 6 == 0 else "bead_wood"
        c.rings(ink, (x, y - r, z, r * .45, r * .45), (x, y - r * .4, z, r, r), (x, y + r * .4, z, r, r), (x, y + r, z, r * .45, r * .45), n=6)
    ribbon(c, "vermilion", [(0, -320, 190), (-8, -400, 196), (6, -500, 190)], [26, 40, 52], (1, 0, 0))


FOES = {"thrall": thrall, "bandit": striker, "poacher": archer, "hexer": hexer}
# Whole, clean-hemmed clothes in place of the torn ones (23 Dec 2026: tatters and shards read as noise under the ink line).
WEAR = {
    "thrall": {"torso_thrall_tunic": "torso_civ_tunic_linen", "skirt_thrall_rags": "skirt_civ_skirt_bone",
               "legs_thrall_shorts": "legs_civ_trousers_soot"},
    "bandit": {"torso_bandit_tunic": "torso_civ_tunic_navy", "skirt_bandit_tunic": "skirt_civ_skirt_bone",
               "neck_bandit_scarf": "neck_civ_shawl_blood"},
    "poacher": {"torso_poacher_tunic": "torso_civ_tunic_slate", "neck_poacher_mantle": "neck_civ_shawl_ash",
                "skirt_poacher_loin": "skirt_civ_skirt_bone"},
    "hexer": {"torso_hexer_tunic": "torso_civ_tunic_charcoal", "arms_hexer_sleeves": "arms_civ_sleeves_charcoal",
              "neck_hexer_cape": "neck_civ_cloak_cloakslate", "skirt_hexer_robe": "skirt_civ_gown_charcoal"},
    "lesser1": {"torso_thrall_tunic": "torso_civ_tunic_linen", "legs_thrall_shorts": "legs_civ_trousers_soot"},
    "lesser2": {"skirt_poacher_loin": "skirt_civ_skirt_bone"},
    "wight": {"torso_wight_coat": "torso_civ_tunic_linen", "skirt_wight_coat": "skirt_civ_skirt_bone"},
    "keeper": {"arms_keeper_bracers": "arms_civ_sleeves_bone"},
    "raider": {"skirt_guardian2_loin": "skirt_civ_skirt_bone"},
    "guardian1": {"neck_guardian1_cape": "neck_civ_cloak_cloakslate", "skirt_guardian1_tabard": "skirt_civ_gown_ash"},
    "guardian2": {"torso_guardian2_chest": "torso_civ_tunic_navy", "skirt_guardian2_loin": "skirt_civ_skirt_bone"},
    "guardian5": {"neck_guardian5_cloak": "neck_civ_cloak_cloakslate"},
    "npc_task": {"neck_civ_ragcape_navy": "neck_civ_cloak_cloakslate"},
    "npc_tyler": {"neck_civ_ragcape_navy": "neck_civ_cloak_cloakslate"},
    "npc_oswin": {"neck_civ_ragcape_navy": "neck_civ_cloak_cloakslate"},
    "npc_ketch": {"neck_civ_ragcape_ash_mantle": "neck_civ_cloak_cloakslate"},
    "seer": {"neck_seer_mantle": "neck_civ_cloak_cloakslate"},
    "gaz": {"skirt_tg_bonetassets": "skirt_civ_apron_leather"},
    "jamsheed": {"legs_jamsheed_trousers": "legs_civ_trousers_soot", "neck_jamsheed_mantle": "neck_civ_cloak_charcoal", "skirt_jamsheed_belts": "skirt_civ_skirt_bone"},
}

# The healers of group fights (docs/GROUP_FIGHTS.md): one hat and beads, the robes pale and the shawl and scarf in each
# one's own colour. Foe ids and rig.json rows come with the group fights.
HEALER_HAT = ("head_civ_headscarf_ash", "head_civ_headscarf_ash__healer")
_ROBES = ["neck_civ_shawl_ash", "torso_civ_tunic_bone", "arms_civ_sleeves_bone", "skirt_civ_gown_bone"]
_JADE = "ember:3FE0B0 "


def _healer(face, more, build, dyes, **rest):
    return dict(pieces=[HEALER_HAT[1], face] + _ROBES + more, default_build=build,
                dyes=dict(p.split(":") for p in (_JADE + dyes).split()), **rest)


HEALERS = {
    "mender": _healer("head_face_base__nan", ["legs_civ_trousers_soot", "feet_thrall_bare", "kit_chemist"],
                      {"lean": .6}, "cloth_bone:E4DAC0 cloth_ash:6FA07A cloth_soot:5A4A38"),
    "herbalist": _healer("head_poacher_face", ["legs_poacher_leggings", "feet_poacher_wraps", "kit_chemist"],
                         {"lean": .6}, "cloth_bone:D9D9B4 cloth_ash:5F7F3A cloth_white:A6A06A cloth_slate:4F5F34 cloth_navy:3B4A26"),
    "chanter": _healer("head_hexer_face", ["hands_hexer_bare", "legs_hexer_wraps", "feet_hexer_boots", "kit_priest"],
                       {"lean": .8}, "cloth_bone:C9DDD4 cloth_ash:2F6F6C cloth_indigo:1F5A58 cloth_white:A9D8C8"),
    "bonesetter": _healer("head_civ_face_beard_grey_short__hobb", ["hands_heir_gloves", "legs_civ_trousers_soot", "feet_civ_boots_leather", "kit_smith"],
                          {"broad": .8, "thick_arms": .7, "heavy": .5}, "cloth_bone:D8C9AE cloth_ash:A5762F cloth_soot:6E5A44 leather:54382A", scale=1.05),
    "sutra": _healer("head_seer_face", ["hands_seer_gloves", "legs_seer_hose", "feet_seer_bare", "kit_clerk"],
                     {"lean": .7}, "cloth_bone:EFE7D2 cloth_ash:C49A44 cloth_slate:9A7B3C cloth_navy:6B5324 paper_bone:F0E4C0"),
    "tender": _healer("head_seer_face", ["hands_seer_gloves", "legs_seer_hose", "feet_seer_bare", "kit_priest"],
                      {"lean": .7, "broad": .2}, "cloth_bone:EBD3B4 cloth_ash:C4602E cloth_slate:7A3A24 cloth_navy:4A2A22"),
}
