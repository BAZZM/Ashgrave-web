"""An outline of their own for the figures that looked alike: the five Sworn of the tower (each in the colours of its floor's master),
three lesser foes, the two of the choir, Jamsheed, the Duelist's tails and the two odd men of the cities' fights. Each has one mass that
no other has, made from its trade: swords, mallets, a strongbox, a pagoda, the moon; a ring of bells, one great bell, a ledger.
The rest of what they wear is shared parts, dyed (WEAR in tools/tailor_import.py). SG_SETS=blade,maul draws only those."""


def _oni_identities():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "blade,maul,vault,tower,moon,thrall,lurker,abbess,cantor,slayer,fox,knocker,chair,mayor").split(",")
    H = lambda x, y, z: V((x, hy + y, z))
    Y = lambda x, y, z: V((x, SG_YC + y, z))
    UP, FRONT, BACK = V((0, 0, 1)), V((0, -1, 0)), V((0, 1, 0))
    arc = lambda u, k=1.0: max(sin(pi * min(max(u, 0), 1)), 0) ** k
    rr = lambda r, prof, n: [r * float(x) for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(prof)), prof)]

    class Bag:
        """The solids of one part."""
        def __init__(self, tag, cols=None):
            self.T, self.o = tag, []
            sg_paint({"shadow": "121317", **(cols or {})})

        def add(self, fn, *a, **k):
            self.o.append(fn(f"{self.T}{len(self.o)}", *a, **k))
            return self.o[-1]

        def done(self, name, more=()):
            sg_plain(name, [*more, *self.o])

    def spun(name, c, ax, prof, mat, seg=12, up=UP, oval=1.0):
        """A solid turned about ax: prof [(along, radius)], mat(row, column) or a name."""
        ax = V(ax).normalized()
        a = (up - ax * up.dot(ax)).normalized() if abs(up.dot(ax)) < .98 else ax.orthogonal().normalized()
        b, c = ax.cross(a), V(c)
        return sg_solid(sg_grid(name, [[c + ax * t + (a * cos(2 * pi * j / seg) + b * sin(2 * pi * j / seg) * oval) * max(r, .0005) for j in range(seg)] for t, r in prof], mat, closed=True))

    def slab(name, pts, t, mat, edge=None, o=(0, 0, 0), ax=(1, 0, 0), dep=(0, 1, 0), bend=0.0):
        """A flat shape: pts [(along ax, up)] round its outline, t thick each way along dep, its rim eased; bend curls it back."""
        o, ax, dep = V(o), V(ax).normalized(), V(dep).normalized()
        mx, mz = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        ring = lambda k, d: [o + ax * (mx + (x - mx) * k) + UP * (mz + (z - mz) * k) + dep * (d + bend * (mx + (x - mx) * k) ** 2) for x, z in pts]
        return sg_solid(sg_grid(name, [ring(.02, -t), ring(.90, -t), ring(1, -t * .45), ring(1, t * .45), ring(.90, t), ring(.02, t)],
                                lambda r, c: (edge or mat) if r in (1, 2, 3) else mat, closed=True))

    def hoop(name, c, r, t, mat, n=20, up=BACK, flat=1.0, sides=6, ax=(1, 0, 0), a0=0, a1=360):
        """A round bar in the plane of ax and straight up."""
        ax = V(ax).normalized()
        return sg_sweep(name, [V(c) + ax * (sin(R(a0 + (a1 - a0) * i / n)) * r) + UP * (cos(R(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)], t, mat, sides, up=up, flat=flat, cap=a1 - a0 < 360)

    # ================================================================ Sworn Blade, floor 1: winged shoulders, and four more swords behind him
    if "blade" in want:
        C = {"cloth_slate": "B8682C", "cloth_navy": "2B2730", "cloth_bone": "D9A441", "iron_grey": "D9A441", "leather": "5A2E22", "iron_dark": "3A3844", "blood_dark": "D9A441"}
        b = Bag("ibl", C)
        for s in (1, -1):  # the stiff wings of a court vest, in one piece with the lapel down the breast
            edge = [(.060, 1.535, .010), (.160, 1.552, .020), (.290, 1.575, .030), (.400, 1.606, .035)]
            low = [(.050, 1.090, -.172), (.110, 1.200, -.176), (.235, 1.385, -.120), (.385, 1.500, -.025)]
            bk = [(.050, 1.090, .150), (.110, 1.200, .160), (.235, 1.385, .135), (.385, 1.500, .085)]
            top, lo, hi = ([V((s * p.x, SG_YC + p.y, p.z)) for p in sg_curve([V((x, y, z)) for x, z, y in q], 7)] for q in (edge, low, bk))
            rows = []
            for A, d in ((lo, 1), (None, 0), (hi, -1)):
                if A:
                    rows += [[q.lerp(p, t) + V((0, -d * .030 * arc(t), .010 * arc(t))) for p, q in zip(top, A)] for t in ((0, .35, .7) if d > 0 else (.7, .35, 0))]
                else:
                    rows.append(top)
            n_ = len(rows)
            o = sg_grid("x", rows, lambda r, c: "cloth_bone" if c == 6 or r in (0, n_ - 2) else "cloth_slate", hint=lambda p: V((0, p.y - SG_YC, .15)))
            inner = sg_grid("y", [[p + V((0, .016 * (1 if i < 3 else -1 if i > 3 else 0), -.018)) for p in r] for i, r in enumerate(rows)], "cloth_navy", hint=lambda p: V((0, SG_YC - p.y, -.15)))
            b.o += [o, inner]
            for A, B in ((rows[0], .009), ([r[-1] for r in rows], .012), (rows[-1], .009)):
                b.add(sg_sweep, A, B, "cloth_bone", 5)
        hub = Y(0, .205, 1.130)
        b.add(sg_ball, hub, .070, "leather", 10, 6, (1.5, .6, 1))
        for k, a in enumerate((-58, -26, 26, 58)):  # four sheathed swords, hilts up
            d = V((sin(R(a)), .02 * (k % 2), cos(R(a)))).normalized()
            e = hub + V((0, .020 * (k - 1.5), 0))
            L = .50 if abs(a) > 40 else .56
            b.add(sg_sweep, [e - d * .30, e - d * .28, e, e + d * L], [.014, .030, .034, .034], "cloth_navy" if k % 2 else "leather", 7, flat=.55, up=BACK)
            b.add(sg_sweep, [e + d * (L - .10), e + d * (L - .04)], .040, "cloth_bone", 7, flat=.6, up=BACK)
            b.add(spun, e + d * L, d, [(0, .002), (0, .056), (.008, .062), (.018, .056), (.018, .002)], "iron_grey", 10)
            b.add(sg_sweep, [e + d * (L + .014), e + d * (L + .12), e + d * (L + .22)], [.023, .020, .023], "cloth_slate", 7)
            b.add(sg_ball, e + d * (L + .225), .028, "iron_grey", 7, 5)
        b.done("back_sblade_rack")
        sg_paint(C)
        sg_plain("torso_sblade_kimono", sg_kimono("iblk_", "cloth_navy", "cloth_bone", "cloth_navy", .022) + sg_sash("iblk_", "leather", 1.035, .054, .036, "cloth_bone"))
        sg_plain("skirt_sblade_hakama", sg_hakama("iblh_", "cloth_slate", knee=.30, full=.125, folds=6) + sg_seat("iblh_", "cloth_slate"))

    # ================================================================ Sworn Maul, floor 2: a keg of a man, two mallet heads for shoulders
    if "maul" in want:
        C = {"iron_dark": "B03628", "iron_grey": "EFE7D2", "cloth_navy": "2B2E3E", "robe_charcoal": "2B2E3E", "leather": "3A2C30", "bone_ivory": "D9A441", "cloth_bone": "EFE7D2", "blood_dark": "B03628"}
        sg_paint({"shadow": "121317", **C})
        o = sg_do("imd_", "iron_dark", "iron_grey", "robe_charcoal", lames=3, swell=.050)
        path = [sg_trunk(2 * pi * i / 24, 1.085, .060)[0] + V((0, 0, -.030 * (.5 + .5 * cos(2 * pi * i / 24)))) for i in range(25)]
        o.append(_civ_skinw(sg_rope("imd_rope", path, .044, "cloth_bone", "bone_ivory", 6, strands=2, closed=True)))
        sg_plain("torso_smaul_do", o)
        for s, q in ((1, "l"), (-1, "r")):  # a banded mallet head round each upper arm
            b = Bag("ims", C)
            prof = [(.105, .002), (.105, .125), (.125, .150), (.165, .152), (.172, .140), (.255, .147), (.340, .140), (.347, .152), (.387, .150), (.402, .128), (.402, .086), (.360, .080)]
            b.add(spun, V((0, .068, 1.441)), V((s, 0, 0)), prof, lambda r, c: "bone_ivory" if r in (2, 7) else "shadow" if r > 9 else "iron_grey" if r in (0, 1, 8, 9) else "iron_dark", 16)
            b.done(f"shoulder_{q}_smaul_cask")
        sg_paint(C)
        sg_plain("skirt_smaul_kusazuri", sg_tassets("imk_", [("fc", -27, 27, "lr", False), ("sl", 33, 104, "l", False), ("sr", -104, -33, "r", False), ("bl", 110, 177, "l", True), ("br", -177, -110, "r", True)],
                                                    1.000, .330, 3, "iron_dark", "iron_grey", off=.066, bloom=.36))

    # ================================================================ Sworn Keeper, floor 3: the store itself on his back, and its keys
    if "vault" in want:
        C = {"leather": "6E4A2E", "iron_dark": "3C3A42", "bone_ivory": "D9A441", "iron_grey": "A08A5C", "cloth_white": "CFC6B4", "cloth_soot": "4A332E", "cloth_bone": "9A3A30"}
        b = Bag("iva", C)
        x0, zb, zt, y = .345, .930, 1.665, .285
        b.add(sg_beam, [Y(0, y, zb), Y(0, y, zt)], x0, .125, "leather", up=BACK, bev=.022)
        for z in (zb + .030, 1.300, zt - .030):  # iron straps right round it
            b.add(sg_beam, [Y(0, y, z - .028), Y(0, y, z + .028)], x0 + .012, .137, "iron_dark", up=BACK, bev=.014)
        b.add(spun, Y(0, y + .130, 1.290), BACK, [(-.01, .100), (.014, .098), (.024, .080), (.024, .002)], "bone_ivory", 14)  # and the lock
        b.add(sg_sweep, [Y(0, y + .156, 1.315), Y(0, y + .156, 1.300), Y(0, y + .156, 1.245)], [.024, .020, .012], "shadow", 6, up=BACK, flat=.3)
        for s in (1, -1):
            for z in (zb + .060, zt - .060):
                b.add(sg_ball, Y(s * (x0 - .010), y - .118, z), .040, "bone_ivory", 8, 5)
            # a great key from each end of the yoke, clear of the arms
            k = Y(s * .430, y - .030, 1.500)
            b.add(sg_sweep, [Y(s * .30, y, 1.690), Y(s * .430, y - .020, 1.690), Y(s * .430, y - .028, 1.570)], .016, "iron_dark", 6)
            b.add(hoop, k, .062, .019, "bone_ivory", 14)
            b.add(sg_sweep, [k - UP * .055, k - UP * .330], .020, "bone_ivory", 7)
            for z, L in ((.235, .075), (.280, .050), (.318, .085)):
                b.add(sg_beam, [k - UP * z, k - UP * z + V((s * L, 0, 0))], .014, .016, "bone_ivory", bev=.004)
        for s in (1, -1):  # shoulder straps
            b.add(sg_sweep, sg_curve([Y(s * .130, .170, 1.560), Y(s * .118, .060, 1.565), Y(s * .120, -.090, 1.480), Y(s * .128, -.170, 1.330), Y(s * .150, -.120, 1.180), Y(s * .200, .020, 1.130), Y(s * .190, .170, 1.130)], 12), .024, "cloth_bone", 6, flat=.5,
                  up=lambda p: p - V((0, SG_YC, 1.33)))
        # the lid: a shallow tiled one, so the top of it is not a plain box
        rows = [[Y(x * w, y + yy * d, z + .030 * abs(x) ** 3 * k) for x, yy in ((-1, -1), (-.5, -1), (0, -1), (.5, -1), (1, -1), (1, 1), (.5, 1), (0, 1), (-.5, 1), (-1, 1))] for w, d, z, k in
                ((.33, .11, zt - .01, 0), (.400, .165, zt + .004, 1), (.405, .170, zt + .030, 1), (.300, .060, zt + .105, .5), (.285, .004, zt + .125, .5))]
        b.o.append(sg_solid(sg_grid("ivalid", rows, lambda r, c: "bone_ivory" if r == 1 else "iron_dark", closed=True)))
        # a boar's hide round his neck
        for i in range(11):
            a = -150 + 30 * i
            p = H(sin(R(a)) * .150, .030 - cos(R(a)) * .140, 1.520)
            d = V((sin(R(a)), -cos(R(a)), 0))
            L = .13 if abs(a) < 80 else .18
            b.add(sg_sweep, sg_curve([p - d * .05 + UP * .02, p + d * .030 + UP * .012, p + d * .085 - UP * L * .55, p + d * .075 - UP * L], 5), rr(.056, [.7, 1, 1, .7, 0], 5), "cloth_soot" if i % 2 else "cloth_white", 6, flat=.6, up=d, cap=False)
        b.done("back_svault_store")

    # ================================================================ Sworn Warden, floor 4: a watchtower that walks, eave under eave
    if "tower" in want:
        C = {"iron_dark": "9A2E34", "iron_grey": "D9A441", "cloth_soot": "252432", "robe_charcoal": "252432", "ember": "FFB347", "leather": "3A2A30", "cloth_bone": "D9A441", "bone_ivory": "D9A441", "cloth_slate": "9A2E34"}
        sg_paint({"shadow": "121317", **C})
        prof = [(.00, 1.00, 0), (.10, 1.12, 0), (.30, 1.75, 1), (.33, 1.80, 1), (.34, 1.32, 0), (.60, 2.08, 1), (.63, 2.14, 1), (.64, 1.62, 0), (.95, 2.52, 1), (.99, 2.58, 1), (.99, 2.44, .8), (.66, 1.50, 0)]
        m = 40
        rows = []
        for t, k, up_ in prof:
            row = []
            for i in range(m):
                a = 2 * pi * i / m
                c_ = abs(sin(2 * a)) ** 6  # the corners turn up
                sq = 1 + .10 * abs(sin(2 * a)) ** 2 * (k > 1.2)
                row.append(V((sin(a) * .170 * k * sq, .012 + .020 * t - cos(a) * .140 * k * sq, 1.020 - .880 * t + .050 * c_ * up_)))
            rows.append(row)
        g = sg_solid(sg_grid("itw_robe", rows, lambda r, c: "iron_grey" if r in (2, 5, 8, 9) else "robe_charcoal" if r in (3, 6, 10) else ("cloth_soot" if c % 5 == 0 else "iron_dark"), closed=True))
        sg_plain("skirt_stower_robe", [_civ_skinw(g)])
        for s, q in ((1, "l"), (-1, "r")):  # an eave over each shoulder, and a smaller one over that
            b = Bag("its", C)
            rows = []
            for x, rad, k in ((.120, .060, 0), (.145, .098, 0), (.235, .140, 1), (.250, .146, 1), (.248, .092, 0), (.290, .104, 0), (.395, .172, 1), (.412, .178, 1), (.408, .150, .8), (.290, .080, 0)):
                rows.append([V((s * (x - .035 * k * abs(sin(2 * a)) ** 6), .066 + sin(a) * rad * 1.10 * (1 + .12 * k * sin(2 * a) ** 2), 1.441 + cos(a) * rad * (1 + .12 * k * sin(2 * a) ** 2))) for a in [2 * pi * j / 24 for j in range(24)]])
            b.o.append(sg_solid(sg_grid("itse", rows, lambda r, c: "iron_grey" if r in (2, 6, 7) else "robe_charcoal" if r in (3, 8) else ("cloth_soot" if c % 3 == 0 else "iron_dark"), closed=True)))
            b.done(f"shoulder_{q}_stower_eave")
        sg_paint(C)
        o = sg_do("itd_", "iron_dark", "cloth_soot", "robe_charcoal", lames=3, swell=.026)
        c0 = sg_trunk(0, 1.335, .066)[0]  # the lamp is lit: a round window in the breast
        o.append(spun("itd_lamp", c0, FRONT, [(-.02, .002), (-.02, .082), (.010, .086), (.018, .070), (.008, .062), (.012, .002)], lambda r, c: "ember" if r == 4 else "iron_grey", 16))
        for d in (-.022, .022):
            o.append(sg_sweep(f"itd_v{d}", [c0 + V((d, -.014, -.064)), c0 + V((d, -.014, .064))], .0060, "leather", 5))
            o.append(sg_sweep(f"itd_h{d}", [c0 + V((-.064, -.015, d)), c0 + V((.064, -.015, d))], .0060, "leather", 5))
        sg_plain("torso_stower_do", o)

    # ================================================================ Sworn Keeper, floor 5: a full moon of stretched cloth behind the crescent
    if "moon" in want:
        b = Bag("imo", {"bone_ivory": "E9CF8C", "cloth_navy": "2C2936", "leather": "A8742A", "cloth_white": "F4E6BC"})
        c, seg = Y(0, .400, 1.520), 24
        prof = [(-.055, .004), (-.055, .300), (-.050, .435), (-.018, .475), (.030, .478), (.120, .440), (.200, .330), (.245, .170), (.255, .004)]
        b.add(spun, c, BACK, prof, lambda r, k: "leather" if r in (2, 3) else "cloth_white" if r < 2 else "bone_ivory", seg)
        for a in (-60, 0, 60):  # cords over the swell of it
            d = V((sin(R(a)), 0, cos(R(a))))
            b.add(sg_sweep, [c + d * (w * r) + BACK * (t + .004) for t, r, w in ((.030, .478, 1), (.120, .440, 1), (.200, .330, 1), (.250, .150, 1), (.258, 0, 1), (.250, .150, -1), (.200, .330, -1), (.120, .440, -1), (.030, .478, -1))], .011, "leather", 5)
        b.add(sg_ball, c + BACK * .262, .034, "leather", 8, 5)
        for x, z, q in ((-.16, .10, .060), (.19, -.13, .045), (.05, .27, .040)):  # seas on its face
            b.add(spun, c + V((x, -.056, z)), FRONT, [(-.004, q * 1.05), (.004, q), (.005, .002)], "bone_ivory", 12)
        b.add(sg_beam, [Y(0, .140, 1.180), Y(0, .250, 1.300), Y(0, .345, 1.420)], .040, .030, "leather", up=BACK)
        b.add(sg_beam, [Y(0, .150, 1.420), Y(0, .345, 1.440)], .046, .030, "leather")
        b.done("back_smoon_horo")

    # ================================================================ the Ash Thrall: the stair's firewood, all of it
    if "thrall" in want:
        b = Bag("iat", {"leather": "7A5230", "bone_ivory": "D8BE8A", "cloth_bone": "B8682C", "iron_grey": "4A3A34", "ember": "FFA23A"})
        rnd = np.random.RandomState(4)
        for k, (z, y, r) in enumerate(((1.02, .205, .056), (1.02, .315, .052), (1.125, .240, .060), (1.235, .205, .052), (1.235, .315, .058), (1.345, .250, .060), (1.455, .215, .055), (1.455, .320, .050), (1.560, .262, .058), (1.655, .245, .046))):
            L, t, dx = .40 + .05 * rnd.rand(), .030 * (rnd.rand() - .5), .05 * (rnd.rand() - .5)
            p0, p1 = Y(dx - L, y, z - t), Y(dx + L, y, z + t)
            d = (p1 - p0).normalized()
            b.add(sg_sweep, [p0 - d * .004, p0, p0.lerp(p1, .5) + UP * .01, p1, p1 + d * .004], [r * .80, r, r * .94, r, r * .80], lambda i, j: "leather" if i in (1, 2) else "bone_ivory", 7)
        for s in (1, -1):
            b.add(sg_sweep, [Y(s * .20, .160, .93), Y(s * .20, .168, 1.35), Y(s * .20, .180, 1.76)], .022, "iron_grey", 6)
            b.add(sg_sweep, sg_curve([Y(s * .20, .150, 1.70), Y(s * .215, .270, 1.735), Y(s * .215, .395, 1.56), Y(s * .215, .400, 1.15), Y(s * .20, .290, .945), Y(s * .20, .160, .96)], 10), .017, "cloth_bone", 6)
            b.add(sg_sweep, sg_curve([Y(s * .17, .165, 1.53), Y(s * .125, .070, 1.560), Y(s * .120, -.085, 1.480), Y(s * .130, -.160, 1.330), Y(s * .170, -.060, 1.190), Y(s * .19, .160, 1.140)], 9), .021, "cloth_bone", 6, flat=.5, up=lambda p: p - V((0, SG_YC, 1.33)))
        b.done("back_sthrall_wood")

    # ================================================================ the Cistern Lurker: a newt's sail from nape to seat, and its tail
    if "lurker" in want:
        C = {"blood_dark": "D2452E", "verdigris": "3F7F78", "cloth_soot": "24504E", "ember": "FFC861", "bone_ivory": "E8A05A"}
        b = Bag("ilu", C)
        sp = sg_curve([Y(0, .100, 1.560), Y(0, .150, 1.420), Y(0, .155, 1.250), Y(0, .130, 1.080), Y(0, .120, .960)], 12)
        hg = rr(.26, [.25, .80, 1, .85, .60, .20], 12)
        for s in (1, -1):
            b.o.append(sg_grid(f"ilus{s}", [[p + V((s * .020 * (1 - t) ** .6, (.0 + h * t) * (1 - .12 * (i % 2)), h * .35 * t)) for i, (p, h) in enumerate(zip(sp, hg))] for t in (0, .35, .7, 1)],
                               lambda r, c: "bone_ivory" if r == 2 else "blood_dark", hint=lambda p, s=s: V((s, 0, 0))))
        for i in range(0, 13, 2):  # its rays
            b.add(sg_sweep, [sp[i], sp[i] + V((0, hg[i] * 1.02, hg[i] * .36))], [.022, .009], "verdigris", 5)
        # a frill behind the neck, leaning back: he goes bent double, and then it stands up (rig.json `hunch`)
        c, lean = Y(0, .100, 1.470), R(32)
        fr = lambda a, r, o=0.0: c + V((sin(R(a)) * r, (cos(R(a)) * .8 + .2) * r * sin(lean) + o, cos(R(a)) * r * cos(lean)))
        an = [-112 + 224 * i / 16 for i in range(17)]
        for o_ in (-.007, .007):
            b.add(sg_grid, [[fr(a, r * (1 if i % 2 == 0 else k), o_ * (1 - .6 * (r > .3))) for i, a in enumerate(an)] for r, k in ((.06, 1), (.20, 1), (.335, .94), (.390, .84))], lambda r, c_: "bone_ivory" if r == 2 else "blood_dark", hint=lambda p, o_=o_: V((0, o_, 0)))
        for a in an[::2]:
            b.add(sg_sweep, [fr(a, .05), fr(a, .22), fr(a, .405)], [.020, .014, .007], "verdigris", 5)
        b.done("back_slurker_sail")
        b = Bag("ila", C)
        for s in (1, -1):  # and a fin down the outside of each forearm
            ax = [(.345, .050), (.400, .165), (.455, .170), (.510, .135), (.570, .085), (.610, .045)]
            for o_ in (-.008, .008):
                b.add(sg_grid, [[V((s * (x - .030 * t), .072 + o_ * (1 - .5 * t), 1.441 + .030 + h_ * t * (1 if i % 2 else .86))) for i, (x, h_) in enumerate(ax)] for t in (0, .5, 1)], "blood_dark", hint=lambda p, o_=o_: V((0, o_, 0)))
            for x, h_ in ax[1:-1]:
                b.add(sg_sweep, [V((s * x, .072, 1.460)), V((s * (x - .030), .072, 1.475 + h_))], [.014, .007], "verdigris", 5)
        b.done("arms_slurker_fins")
        b = Bag("ilt", C)
        path = sg_curve([Y(0, .080, .985), Y(0, .230, .900), Y(.02, .400, .700), Y(.10, .560, .480), Y(.24, .700, .400), Y(.34, .800, .470)], 13)
        b.add(sg_sweep, path, rr(.088, [.80, 1, .92, .70, .42, 0], 13), lambda i, j: "bone_ivory" if j in (3, 4, 5) else "verdigris", 9, cap=False)
        fin = rr(.110, [.15, .8, 1, 1, .9, .15], 13)
        for s in (1, -1):
            b.o.append(sg_grid(f"ilf{s}", [[p + V((s * .014 * (1 - t), 0, r * .8 + f * t)) for p, r, f in zip(path, rr(.088, [.80, 1, .92, .70, .42, .05], 13), fin)] for t in (0, .5, 1)], "blood_dark", hint=lambda p, s=s: V((s, 0, 0))))
        b.done("back_slurker_tail")

    # ================================================================ the Drowned Abbess: a nun's white wimple, wet hair, a ring as wide as a well
    if "abbess" in want:
        C = {"robe_charcoal": "E3E4D6", "cloth_slate": "3F8C7C", "cloth_bone": "DDE6DC", "ember": "3FE0B0", "cloth_soot": "1D3036", "iron_grey": "8FC7B2", "cloth_navy": "24505A"}
        h = SgHead("iab", C)
        h.lining(.098)
        h.hood("robe_charcoal", "robe_charcoal", (.020, 1.880), .172, 56, 1.455, .006)
        F = SgFace(.106, .132, hy, [(0, 1.655, 9, .020, .014)])
        h.add(lambda nm: F.sheet(nm, -80, 80, lambda a: 1.528 + .075 * (abs(a) / 80) ** 2, lambda a: 1.800 - .040 * (abs(a) / 80) ** 2, "cloth_bone", 16, 9))
        h.ring((0, -.150, 1.742), .030, .0085, "ember", n=12)
        for s in (1, -1):
            h.add(lambda nm: F.brush(nm, [(s * 12, 1.678), (s * 25, 1.666), (s * 40, 1.680)], [.003, .008, .002], "shadow", .001, 6, 4))  # shut eyes
            h.add(lambda nm: F.brush(nm, [(s * 25, 1.655), (s * 27, 1.610), (s * 26, 1.560)], [.003, .006, .003], "ember", .001, 5, 4))  # and the water still runs
            for a, z, L, r in ((58, 1.700, .50, .027),):  # hair, out from under the cloth and down the breast
                h.add(sg_sweep, sg_curve([h.p(s * a, .120, z), h.p(s * (a - 4), .160, z - .10), V((s * .135, hy - .140, z - L * .50)), V((s * .120, hy - .165, z - L * .80)), V((s * .135, hy - .150, z - L))], 9), rr(r, [.5, 1, 1, .9, .7, 0], 9), "cloth_soot", 6, flat=.55,
                      up=lambda p: V((p.x * .5, p.y - hy, 0)), cap=False)
        h.add(lambda nm: F.lens(nm, -9, 9, lambda u: 1.592 - .006 * arc(u), lambda u: 1.592 + .005 * arc(u), "cloth_navy", .004, 5))
        # a heavy veil over the cowl, standing off at the temples and falling to the shoulders
        rows = []
        for z, w, k, a0 in ((1.915, .004, 0, 70), (1.905, .085, .02, 70), (1.865, .160, .02, 72), (1.790, .205, .02, 74), (1.690, .222, .03, 76), (1.570, .232, .05, 80), (1.450, .262, .08, 84), (1.395, .290, .09, 86)):
            rows.append([h.p(a0 + (360 - 2 * a0) * c / 18, w * (1 + .05 * cos(c * pi / 1.5) * (z < 1.7)), z, .88) + V((0, k, 0)) for c in range(19)])
        for off, m_, sg in ((0, "robe_charcoal", 1), (-.016, "robe_charcoal", -1)):
            h.add(sg_grid, [[p + V((p.x, p.y - hy, 0)).normalized() * off - UP * (.010 if off else 0) for p in r] for r in rows], lambda r, c: "cloth_slate" if r == len(rows) - 2 and sg > 0 else m_, hint=lambda p, sg=sg: V((p.x, p.y - hy - .03, .1 + (p.z > 1.85))) * sg)
        rim = [r[0] for r in rows[::-1]] + [r[-1] for r in rows[1:]]
        h.add(sg_sweep, sg_curve(rim, 22), .013, "cloth_slate", 6, up=lambda p: V((p.x, p.y - hy, 0)) if p.z < 1.86 else FRONT)
        h.add(sg_sweep, rows[-1], .012, "cloth_slate", 5)
        h.done("head_tide_abbess")
        b = Bag("iar", C)
        c = Y(0, .285, 1.620)
        b.add(hoop, c, .475, .027, "iron_grey", 28, sides=6)
        b.add(hoop, c, .405, .0105, "ember", 24, sides=4)
        for k in range(12):
            a = 30 * k
            d = V((sin(R(a)), 0, cos(R(a))))
            b.add(sg_sweep, [c + d * .395, c + d * .480], .011, "iron_grey", 5, up=BACK)
            if 4 <= k <= 8:
                continue
            p = c + d * .500
            b.add(spun, p + d * .012, d, [(-.012, .012), (.006, .034), (.040, .044), (.066, .060), (.074, .058), (.070, .002)], lambda r, _: "ember" if r > 3 else "iron_grey", 8)
        for s in (1, -1):
            b.add(sg_sweep, sg_curve([Y(s * .050, .130, 1.130), Y(s * .100, .230, 1.170), c + V((s * .235, 0, -.413))], 5), .017, "cloth_navy", 6)
        b.add(sg_ball, Y(0, .150, 1.140), .062, "cloth_navy", 10, 6, (1.3, .7, 1))
        b.done("back_tide_ring")
        sg_paint(C)
        # the robe spreads like a wave on a shore, its foam curling over at the hem
        o = sg_robe("iaw_", "cloth_slate", "iron_grey", "cloth_navy", 1.010, .070, .255, 9, .060)
        for k in range(12):  # none in the very middle, where the two knees would pull it apart
            a = 2 * pi * (k + .5) / 12
            d, q = V((sin(a), -cos(a), 0)), V((cos(a), sin(a), 0))
            p = V((0, .042, .060)) + V((sin(a) * .492, -cos(a) * .452, 0))
            r0 = .066
            pts = [p - q * .100 - d * .012 + UP * .010] + [p + d * .020 + q * (r0 * cos(R(t)) * s_ + .012) + UP * (.068 + r0 * sin(R(t)) * s_) for t, s_ in ((215, 1), (150, 1), (80, 1), (10, .9), (-60, .7), (-130, .5))]
            o.append(_civ_skinw(sg_sweep(f"iaw_foam{k}", sg_curve(pts, 8), rr(.034, [.5, 1, .9, .75, .6, .45, .2], 8), "robe_charcoal", 5, flat=.8, up=d)))
        sg_plain("skirt_tide_robe", o)
        sg_plain("sleeves_tide_sode", sg_sleeves("iav_", "cloth_slate", "iron_grey", "cloth_navy", .215, back=.085))

    # ================================================================ Jamsheed: a red war coat, a lion's mane, and everybody he has beaten in one book
    if "slayer" in want:
        C = {"skin": "A07E6C", "blood_dark": "B82E26", "iron_dark": "2C2A36", "iron_grey": "D9A441", "bone_ivory": "EFE0BC", "cloth_navy": "1E1D28", "cloth_slate": "B82E26", "cloth_bone": "EFE7D2", "leather": "6A3A26", "cloth_soot": "2C2A36"}
        h = SgHead("ija", C)
        h.lining(.090)
        B = SgFace(.108, .124, hy, [(0, 1.652, 9, .022, .028), (0, 1.680, 8, .022, .010), (-36, 1.645, 15, .018, .014), (36, 1.645, 15, .018, .014), (0, 1.550, 26, .024, .024)])
        h.add(lambda nm: B.sheet(nm, -84, 84, lambda a: 1.525 + .060 * (abs(a) / 84) ** 2, lambda a: 1.766, "skin", 16, 11))
        h.scalp("cloth_navy", .121, 1.60, 1.850, 1.757)
        band = SgFace(.120, .136, hy, [(0, 1.67, 13, .05, .020)])
        h.add(sg_grid, [[band.at(a, 1.688 + dz - .010 * cos(R(a)), o) for a in range(0, 360, 20)] for dz, o in ((-.030, -.012), (-.029, .002), (0, .006), (.029, .002), (.030, -.012))], "blood_dark", closed=True, hint=lambda p: p - V((0, hy, p.z)))
        h.add(lambda nm: B.lens(nm, -20, 20, lambda u: 1.592 - .006 * arc(u), lambda u: 1.594 + .008 * arc(u), "shadow", .012, 6))
        for s in (1, -1):
            h.add(lambda nm: B.brush(nm, [(s * 2, 1.620), (s * 20, 1.616), (s * 40, 1.596), (s * 54, 1.610)], [.011, .020, .016, .0], "cloth_navy", .005, 6))
            h.horn([(s * .070, -.085, 1.785), (s * .120, -.110, 1.850), (s * .150, -.100, 1.960), (s * .120, -.085, 2.050)], .034, "bone_ivory", "iron_grey", 7, 8, mirror=False)
            for a, z, out, fall, r, sw, lf in ((34, 1.815, .110, .120, .046, 26, .060), (58, 1.815, .170, .300, .058, 10, .070), (84, 1.800, .215, .400, .066, 6, .070), (112, 1.790, .210, .480, .068, 4, .060), (146, 1.780, .180, .560, .068, 2, .050)):
                h.lock(s * a, z, out, fall, r, "cloth_navy", .100, lf, s * sw, flat=.70, n=6, tip=1.15)
            h.lock(s * 72, 1.800, .195, .200, .036, "blood_dark", .112, .090, s * 6, flat=.6, n=6, tip=1.25)  # one red lock a side
        h.lock(180, 1.80, .170, .600, .070, "cloth_navy", .102, .050, 0, n=7)
        for a, z, L in ((0, 1.845, .120), (0, 1.855, .0)):
            if L:
                h.add(sg_sweep, sg_curve([H(0, -.050, 1.830), H(0, -.070, 1.930), H(0, .020, 1.985), H(0, .130, 1.930), H(0, .200, 1.800)], 7), rr(.062, [.7, 1, 1.05, .9, .5, 0], 7), "cloth_navy", 7, flat=.8, up=V((1, 0, 0)), cap=False)
        for a, r, fall in ((0, .040, .175), (21, .034, .155), (-21, .034, .155)):
            h.lock(a, 1.580, .034, fall, r, "cloth_navy", .104, -.004, 0, tip=1.2)
        h.done("head_slayer_mane")
        sg_paint(C)
        o = sg_kimono("ijk_", "blood_dark", "iron_grey", "iron_dark", .024, low=1.060) + sg_sash("ijk_", "iron_dark", 1.030, .056, .040, "iron_grey")
        sg_plain("torso_slayer_coat", o)
        sg_plain("sleeves_slayer_sode", sg_sleeves("ijs_", "blood_dark", "iron_grey", "iron_dark", .175, end=.640, back=.060))
        o = sg_robe("ijt_", "blood_dark", "iron_grey", "iron_dark", 1.015, .210, .200, 8, .030, gap=40, lean=.05)

        def coat(a, t, off=.015):  # a point on the coat's outside, `a` degrees from the middle of its back
            a = pi - R(a)
            f = 1 + .030 * sg_ss(.10, .9, t) * cos(8 * a)
            w, l = (q + d * sin(pi * min(t * 1.6, 1) / 2) + .200 * t ** 1.3 for q, d in ((.172, .052), (.128, .046)))
            return V((sin(a) * (w * f + off), .012 + .05 * t - cos(a) * (l * f + off), 1.015 - .805 * t + .012 * cos(8 * a) * t))
        out_ = lambda p: V((p.x, p.y - .03, .05))
        # his back, which is what most people remember: his crest, and under it a stroke for each of the beaten, in fives
        for r, w, m_ in ((16.5, .017, "iron_grey"), (11.5, .009, "cloth_bone")):
            o.append(_civ_skinw(sg_sweep(f"ijt_mon{r}", [coat(r * 1.75 * sin(R(q)), .390 - r * .0086 * cos(R(q))) for q in range(0, 361, 20)], w, m_, 5, flat=.5, up=out_, cap=False)))
        for k, (x, y, x1, y1, w) in enumerate(((-9, -.060, 7, .074, .024), (1, -.072, 15, .048, .019), (-17, -.030, -3, .078, .019))):  # three claws across it
            o.append(_civ_skinw(sg_sweep(f"ijt_claw{k}", [coat(x + (x1 - x) * q, .395 + y + (y1 - y) * q, .017) for q in (0, .25, .5, .75, 1)], [.004, w, w, w * .7, 0], "cloth_bone", 5, flat=.5, up=out_, cap=False)))
        for row, (t, cs) in enumerate(((.655, (-50, -25, 0, 25, 50)), (.820, (-56, -33, -10, 13, 36)))):
            for k, a in enumerate(cs):
                for j in range(4):
                    b_ = a + (j - 1.5) * 4.4
                    o.append(_civ_skinw(sg_sweep(f"ijt_s{row}{k}{j}", [coat(b_ + .4 * (j % 2), t - .056), coat(b_, t), coat(b_ - .5, t + .056)], [.010, .013, .008], "cloth_bone", 4, flat=.5, up=out_)))
                if (row, k) != (1, 4):  # the last five still wants its bar
                    o.append(_civ_skinw(sg_sweep(f"ijt_b{row}{k}", [coat(a + q * 9.2, t + .024 * q * -1, .021) for q in (-1, -.3, .4, 1)], [.008, .014, .014, .007], "iron_grey", 4, flat=.5, up=out_)))
        for q in o[1:]:  # only what looks outward: the rest would be taken for lining, and hang inside the coat
            b_ = _sbm.new(); b_.from_mesh(q.data)
            _sbm.ops.delete(b_, geom=[f for f in b_.faces if f.normal.x * f.calc_center_median().x + f.normal.y * f.calc_center_median().y < .004], context="FACES")
            b_.to_mesh(q.data); b_.free()
        sg_plain("skirt_slayer_tails", o)
        g, _ = sg_sode("ijg_", 1, "iron_dark", "iron_grey", "blood_dark", n=5, size=1.22)
        sg_plain("shoulder_l_slayer_sode", g)
        b = Bag("ijl", C)  # the ledger: a scroll as long as a man is wide, kept shut with two red cords
        p0, p1 = Y(-.400, .250, 1.060), Y(.420, .235, 1.640)
        d = (p1 - p0).normalized()
        at = lambda t: p0.lerp(p1, t)
        L = (p1 - p0).length
        b.add(sg_sweep, [at(0), at(0) + d * .010, at(.5), at(1) - d * .010, at(1)], [.080, .094, .096, .094, .080], "cloth_bone", 12)
        for t, s in ((0, -1), (1, 1)):
            b.add(spun, at(t), d * s, [(-.03, .100), (.0, .106), (.016, .100), (.020, .052), (.060, .046), (.066, .060), (.096, .060), (.106, .030), (.106, .002)], lambda r, c: "iron_dark" if r < 3 else "iron_grey", 11)
        for t in (.25, .75):
            b.add(sg_sweep, [at(t) - d * .020, at(t) - d * .016, at(t) + d * .016, at(t) + d * .020], [.090, .106, .106, .090], "blood_dark", 12)
        side = d.cross(BACK).normalized()
        for k in range(5):  # names on the outside, one of them in red
            for w, q0 in enumerate((-38, 2, 40)):
                b.add(sg_sweep, [at(.345 + .077 * k + .006 * (w % 2)) + (BACK * cos(R(q0 + q)) + side * sin(R(q0 + q))) * .096 for q in ((-15, 0, 15) if k != 3 else (-17, 0, 17))], [.012, .017, .010], "blood_dark" if k == 3 else "cloth_navy", 5, flat=.5, up=lambda p: p - p0 - d * (p - p0).dot(d))
        b.add(sg_sweep, sg_curve([at(.25) + V((0, -.080, .020)), sg_trunk(R(-128), 1.150, .040)[0], sg_trunk(R(-88), 1.200, .046)[0], sg_trunk(R(-34), 1.270, .052)[0], sg_trunk(R(4), 1.350, .054)[0], V((.098, hy - .056, 1.485)), V((.128, hy + .040, 1.520)), at(.72) + V((0, -.085, .0))], 14), .023, "leather", 6,
              flat=.5, up=lambda p: p - V((0, SG_YC, 1.33)))
        b.done("back_slayer_ledger")


    # ================================================================ the Precentor: a whole belfry on his back, and his mouth open
    if "cantor" in want:
        C = {"cloth_slate": "8E2638", "robe_charcoal": "2A2029", "cloth_bone": "EFE7D2", "iron_grey": "D9A441", "blood_dark": "B02A3C", "iron_dark": "8A6430", "leather": "3A2A30", "cloth_soot": "1F1A22"}
        h = SgHead("ica", C)
        h.lining(.100)
        h.scalp("cloth_soot", .118, 1.560, 1.850, 1.765)
        F = SgFace(.110, .134, hy, [(0, 1.665, 9, .022, .016), (-30, 1.625, 16, .020, .012), (30, 1.625, 16, .020, .012)])
        h.add(lambda nm: F.sheet(nm, -86, 86, lambda a: 1.500 + .085 * (abs(a) / 86) ** 2, lambda a: 1.800 - .020 * (abs(a) / 86) ** 2, "cloth_bone", 18, 11))
        h.add(lambda nm: F.lens(nm, -15, 15, lambda u: 1.582 - .048 * arc(u, .5), lambda u: 1.582 + .046 * arc(u, .5), "blood_dark", .006, 10))  # singing
        h.add(lambda nm: F.lens(nm, -11, 11, lambda u: 1.582 - .037 * arc(u, .5), lambda u: 1.582 + .034 * arc(u, .5), "shadow", .012, 8))
        h.add(lambda nm: F.lens(nm, -5, 5, lambda u: 1.692 - .020 * arc(u, .6), lambda u: 1.692 + .075 * arc(u, .6), "blood_dark", .005, 6))  # the choir's stroke
        for s in (1, -1):
            h.add(lambda nm: F.brush(nm, [(s * 12, 1.690), (s * 26, 1.700), (s * 42, 1.686)], [.003, .009, .002], "shadow", .002, 6, 4))  # eyes shut for the high note
            h.add(lambda nm: F.brush(nm, [(s * 14, 1.738), (s * 28, 1.758), (s * 46, 1.738)], [.005, .010, .003], "cloth_soot", .002, 6, 5))
        prof = [(1.770, .118), (1.776, .134), (1.806, .134), (1.812, .122), (1.890, .116), (1.990, .104), (2.075, .078), (2.110, .040), (2.118, .002)]
        o = h.lathe(prof, lambda r, c: "iron_grey" if r < 3 else "cloth_soot" if c % 4 else "iron_dark", 16, 1.10)
        for v in o.data.vertices:  # the tall cap leans back and is flat from front to back
            t = max(v.co.z - 1.80, 0)
            v.co.y = hy + (v.co.y - hy) * (1 - 1.5 * t) + 1.1 * t * t
        for s in (1, -1):
            h.add(sg_sweep, sg_curve([H(s * .134, .000, 1.790), H(s * .140, -.020, 1.660), H(s * .085, -.110, 1.520), H(0, -.140, 1.492)], 7), .010, "blood_dark", 6)
        h.done("head_cantor_cap")
        b = Bag("icb", C)
        c = Y(0, .430, 1.560)
        prof = [(.340, .004), (.338, .090), (.318, .165), (.270, .215), (.170, .238), (.160, .250), (.130, .250), (.120, .240), (-.100, .262), (-.110, .276), (-.145, .278), (-.155, .268), (-.290, .300), (-.330, .345), (-.390, .350), (-.392, .310), (-.300, .262), (.200, .190), (.250, .004)]
        b.add(spun, c, UP, prof, lambda r, k: "shadow" if r > 14 else "iron_dark" if r in (4, 5, 6, 8, 9, 10) else "iron_grey", 18)
        b.add(sg_studs, [(c + V((sin(R(a)) * r, -cos(R(a)) * r, z)), V((sin(R(a)), -cos(R(a)), .2))) for z, r in ((.235, .226), (.060, .248), (.000, .254)) for a in range(20, 360, 40)], .017, .020, "iron_dark")
        b.add(hoop, c + UP * .395, .060, .022, "iron_dark", 12)
        beam = sg_curve([Y(-.560, .400, 2.085), Y(-.44, .415, 2.020), Y(-.22, .430, 1.995), Y(0, .430, 1.990), Y(.22, .430, 1.995), Y(.44, .415, 2.020), Y(.560, .400, 2.085)], 12)
        b.add(sg_beam, beam, .042, .036, "blood_dark", end="iron_grey")
        for s in (1, -1):  # the posts come down to his hips inside the shoulders' width
            b.add(sg_beam, [Y(s * .300, .155, 1.000), Y(s * .345, .300, 1.50), Y(s * .395, .415, 2.010)], .024, .028, "blood_dark", up=BACK, end="iron_grey")
            b.add(sg_sweep, [Y(s * .500, .405, 2.045), Y(s * .505, .405, 1.88)], .009, "iron_grey", 5)
            b.add(spun, Y(s * .505, .405, 1.885), -UP, [(-.006, .010), (.010, .036), (.055, .044), (.086, .062), (.096, .060), (.090, .002)], "iron_grey", 9)
        b.add(sg_beam, [Y(-.33, .165, 1.075), Y(.33, .165, 1.075)], .028, .034, "blood_dark", end="iron_grey")
        b.done("back_cantor_belfry")
        sg_paint(C)
        o = sg_kimono("icr_", "cloth_slate", "cloth_bone", "robe_charcoal") + sg_sash("icr_", "robe_charcoal", 1.045, .070, .034, "iron_grey")
        for s in (1, -1):  # a stole over the shoulders
            o.append(_civ_skinw(sg_sweep(f"icr_stole{s}", sg_over(sg_curve([V((s * .100, hy + .070, 1.530)), V((s * .150, hy + .0, 1.530)), sg_trunk(R(s * 40), 1.420, .040)[0], sg_trunk(R(s * 30), 1.280, .046)[0], sg_trunk(R(s * 24), 1.130, .050)[0]], 12), o[0], .014), .044, "cloth_bone", 6, up=lambda p: p - V((0, SG_YC, p.z - .1 * (p.z > 1.45))), flat=.28)))
        sg_plain("torso_cantor_robe", o)
        sg_plain("skirt_cantor_robe", sg_robe("ics_", "cloth_slate", "iron_grey", "robe_charcoal", 1.010, .090, .045, 12, .075))

    # ================================================================ the Ashbound Duelist: six tails, spread like a fan
    if "fox" in want:
        b = Bag("ifx", {"cloth_bone": "EFE7D2", "blood_dark": "D23A2A"})
        for k, (a, L) in enumerate(((24, .98), (58, .90), (94, .74))):
            for s in (1, -1):
                u, w = V((s * sin(R(a)), 0, cos(R(a)))), V((s * cos(R(a)), 0, -sin(R(a))))
                c = Y(s * .020, .115, .985)
                pts = [c, c + BACK * (.110 + .020 * k) + u * .10, c + BACK * (.190 + .025 * k) + u * L * .42 + w * .050, c + BACK * (.210 + .025 * k) + u * L * .74 + w * .030, c + BACK * (.180 + .025 * k) + u * L - w * .085]
                b.add(sg_sweep, sg_curve(pts, 12), rr(.098, [.34, .42, .70, .98, 1.08, .92, .55, 0], 12), lambda i, j: "blood_dark" if i > 8 else "cloth_bone", 8, up=BACK, flat=.8, cap=False)
        b.done("back_foxfan_tails")

    # ================================================================ the Knocker-Up: an alarm clock the size of a door, and his own nightcap
    if "knocker" in want:
        C = {"cloth_bone": "EFE7D2", "blood_dark": "B3342A", "iron_grey": "D9A441", "cloth_soot": "20222E", "leather": "5A4030", "iron_dark": "3A3F54"}
        h = SgHead("ikn", C)
        h.lathe([(1.740, .108), (1.748, .136), (1.772, .146), (1.798, .140), (1.806, .124)], "blood_dark", 16, 1.10)
        pts = [H(0, .006, 1.790), H(.004, .010, 1.890), H(.060, .020, 1.985), H(.180, .030, 2.010), H(.285, .030, 1.930), H(.330, .020, 1.800), H(.335, .010, 1.690)]
        h.add(sg_sweep, sg_curve(pts, 14), [.126, .128, .124, .114, .102, .090, .080, .070, .061, .052, .044, .036, .029, .022, .016], lambda i, j: "blood_dark" if i % 4 == 3 else "cloth_bone", 12, up=V((0, -1, .01)))
        h.add(sg_ball, H(.336, .008, 1.655), .050, "blood_dark", 9, 6)
        h.done("head_town_nightcap")
        b = Bag("ikc", C)
        c = Y(0, .235, 1.480)
        b.add(spun, c, BACK, [(-.040, .004), (-.040, .290), (-.044, .315), (-.030, .345), (.060, .350), (.082, .330), (.078, .300), (.066, .292), (.064, .004)], lambda r, k: "cloth_bone" if r == 7 else "iron_dark" if r < 1 else "iron_grey", 24)
        f = c + BACK * .066
        for k in range(12):
            d = V((-sin(R(30 * k)), 0, cos(R(30 * k))))
            b.add(sg_sweep, [f + d * (.215 if k % 3 == 0 else .240), f + d * .278], .013 if k % 3 == 0 else .009, "cloth_soot", 5, up=BACK, flat=.5)
        b.add(sg_sweep, [f + BACK * .006, f + BACK * .006 + UP * .215], [.018, .009], "cloth_soot", 6, up=BACK, flat=.5)  # three o'clock
        b.add(sg_sweep, [f + BACK * .010, f + BACK * .010 - V((.150, 0, 0))], [.022, .012], "blood_dark", 6, up=BACK, flat=.5)
        b.add(sg_ball, f + BACK * .008, .028, "iron_grey", 8, 5)
        for s in (1, -1):  # the two bells, and the hammer between them
            d = V((s * .62, 0, .80)).normalized()
            b.add(sg_sweep, [c + d * .335, c + d * .430], .016, "iron_dark", 6)
            b.add(spun, c + d * .405, d, [(.0, .004), (-.008, .122), (.006, .132), (.030, .128), (.080, .100), (.108, .054), (.116, .004)], lambda r, k: "iron_dark" if r == 0 else "iron_grey", 14)
            b.add(sg_ball, c + d * .530, .022, "blood_dark", 7, 4)
            b.add(sg_sweep, sg_curve([c + V((s * .18, 0, -.27)), c + V((s * .27, .0, -.42))], 3), [.026, .024, .020, .030], "iron_dark", 6)  # feet
            b.add(sg_sweep, sg_curve([c + V((s * .20, -.03, .22)), Y(s * .125, .070, 1.570), Y(s * .122, -.090, 1.480), Y(s * .130, -.165, 1.330), Y(s * .190, -.030, 1.180), c + V((s * .22, -.02, -.20))], 10), .022, "leather", 6, flat=.5, up=lambda p: p - V((0, SG_YC, 1.33)))
        b.add(sg_sweep, [c + UP * .330, c + UP * .445], .014, "iron_dark", 6)
        b.add(sg_sweep, [c + V((-.050, 0, .455)), c + V((.050, 0, .455))], .030, "blood_dark", 8)
        b.done("back_knocker_clock")

    # ================================================================ the Bath-chair Bandit: he carries it, when nobody is looking
    if "chair" in want:
        C = {"cloth_bone": "EFE7D2", "blood_dark": "B3342A", "leather": "B98A4C", "iron_grey": "D9A441", "iron_dark": "3A3438", "verdigris": "9DB8CC", "cloth_white": "EFE7D2", "bone_ivory": "8A5E34"}
        h = SgHead("ich", C)
        h.lathe([(1.735, .106), (1.742, .128), (1.786, .130), (1.794, .112)], "cloth_white", 16, 1.10)  # a bandage, and an ice bag on top
        o = h.lathe([(1.780, .060), (1.788, .130), (1.818, .168), (1.866, .160), (1.908, .104), (1.926, .052), (1.932, .072), (1.958, .074), (1.968, .056), (1.970, .003)], lambda r, c: "blood_dark" if r > 5 else "cloth_white" if r == 5 else "verdigris", 14, 1.0, wob=lambda a, i: 1 + .05 * cos(R(a * 5)) * (i in (2, 3, 4)))
        for v in o.data.vertices:
            v.co.x += (v.co.z - 1.78) * .30
        half = [H(0, .010, 1.800), H(.110, .005, 1.770), H(.128, -.010, 1.670), H(.100, -.050, 1.560), H(0, -.080, 1.512)]  # his jaw is tied up too
        for s in (1, -1):
            h.add(sg_sweep, sg_curve([V((s * p.x, p.y, p.z)) for p in half], 9), .026, "cloth_white", 6, flat=.34, up=lambda p: p - H(0, 0, 1.660))
            h.add(sg_sweep, sg_curve([H(-.090, -.020, 1.790), H(-.090 - .030 * (s > 0), -.02, 1.850), H(-.140 - .060 * (s > 0), -.02, 1.870 - .050 * (s > 0))], 5), [.014, .024, .034, .036, .026, .006], "cloth_white", 6, flat=.45, up=FRONT)
        h.done("head_town_icebag")
        b = Bag("icw", C)
        # the basket: a tall wicker back with sides that come forward and a rolled top
        def shell(s, u):
            a = R(-78 + 156 * u)
            hw = .330 - .060 * s
            z = 1.930 - .860 * s - .140 * (2 * u - 1) ** 2 * (1 - s)
            return Y(sin(a) * hw, .165 + .190 * cos(a) + .050 * (1 - s), z), V((sin(a), cos(a), 0))
        b.add(sg_plates, shell, 5, 8, "leather", "bone_ivory", lift=.014, edge=.24, thick=.018, border=True)
        b.add(sg_sweep, [shell(0, i / 12)[0] for i in range(13)], .030, "bone_ivory", 6)
        for s in (1, -1):  # the two great wheels, strapped on flat
            c = Y(s * .345, .235 + .060 * (s > 0), 1.080)
            b.add(hoop, c, .300, .024, "iron_dark", 20, sides=6)
            b.add(hoop, c, .268, .013, "iron_grey", 20, sides=4)
            for k in range(5):
                d = V((sin(R(36 * k + 12)), 0, cos(R(36 * k + 12))))
                b.add(sg_sweep, [c - d * .275, c + d * .275], .0115, "iron_grey", 5)
            b.add(spun, c - BACK * .035, BACK, [(0, .002), (0, .040), (.07, .040), (.085, .026), (.085, .002)], "blood_dark", 10)
            b.add(sg_sweep, [c, V((s * .16, c.y, 1.16))], .018, "iron_dark", 6)
        b.add(sg_sweep, sg_curve([Y(-.24, .300, 1.72), Y(-.20, .440, 1.80), Y(0, .470, 1.81), Y(.20, .440, 1.80), Y(.24, .300, 1.72)], 10), .019, "iron_dark", 6)  # the bar it is pushed by
        b.done("back_chair_basket")

    # ================================================================ Alderman Pomfret: a rosette as wide as his chest, and the lamps of both towns
    if "mayor" in want:
        C = {"blood_dark": "C23A2C", "cloth_linen": "EFE7D2", "iron_grey": "D9A441", "leather": "5A4030", "ember": "FFB347", "cloth_white": "3F5FA8", "iron_dark": "2A2630"}
        b = Bag("imy", C)
        c = Y(.0, -.325, 1.290)
        seg = 16
        for r0, y, m_ in ((.150, 0, "blood_dark"), (.108, -.016, "cloth_linen")):  # pleats
            b.add(lambda nm: sg_solid(sg_grid(nm, [[c + V((sin(2 * pi * j / seg) * r, y + d + (.012 if j % 2 else 0) * (r > .03), cos(2 * pi * j / seg) * r * (1 if j % 2 else .95))) for j in range(seg)] for r, d in ((.002, .020), (r0 * .9, .020), (r0, .008), (r0 * .97, -.006), (r0 * .4, -.016), (.002, -.016))], m_, closed=True)))
        b.add(spun, c + V((0, -.030, 0)), FRONT, [(-.01, .050), (.006, .056), (.016, .046), (.018, .002)], "iron_grey", 14)
        b.add(sg_sweep, [c + V((0, .010, 0)), c + V((0, .16, 0))], .030, "blood_dark", 6)
        for s in (1, -1):
            b.add(sg_sweep, [c + V((s * .020, .012, -.08)), c + V((s * .062, .006, -.190)), c + V((s * .100, .010, -.330))], [.034, .038, .042], "blood_dark", 6, up=FRONT, flat=.25)
        b.add(sg_sweep, sg_curve([Y(-.60, .190, 1.575), Y(-.36, .195, 1.625), Y(0, .195, 1.640), Y(.36, .195, 1.625), Y(.60, .190, 1.575)], 10), .026, "leather", 8)
        b.add(sg_sweep, [Y(0, .110, 1.48), Y(0, .195, 1.640)], .030, "leather", 6)
        for s in (1, -1):  # a red lamp for the one town, a blue for the other
            p = Y(s * .565, .188, 1.320)
            b.add(sg_sweep, [p + UP * .18, p + UP * .275], .010, "iron_dark", 5)
            m_ = "blood_dark" if s > 0 else "cloth_white"
            b.add(spun, p, UP, [(-.205, .002), (-.205, .070), (-.180, .078), (-.170, .100), (-.110, .124), (0, .138), (.110, .124), (.170, .100), (.180, .078), (.200, .070), (.200, .002)],
                  lambda r, k: "iron_dark" if r in (0, 1, 2, 7, 8, 9) else "ember" if r in (4, 5) and k % 3 == 1 else m_, 12)
            b.add(sg_sweep, [p - UP * .20, p - UP * .24, p - UP * .36], [.010, .024, .012], "iron_grey", 6)
        b.done("back_mayor_lamps")


_oni_identities()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
