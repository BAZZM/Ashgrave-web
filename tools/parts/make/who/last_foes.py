"""The last figures without an outline of their own (phase 4, F2.8), each from his own work and story: the Unburied King (a crown of the
spades he dug with, a mountain for a mantle with the ore still singing in it, his great spade), the Forge Hand (the bellows), the Pyre Guard
(the fire stands behind him). And lighter things in the hands that hid their owners' fronts: Sworn Maul's keg lid, the Mayor's mace.
Who wears them: WEAR in tools/tailor_import.py. SG_SETS=king,... draws only those."""


def _oni_last_foes():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "king,bellows,flames,lid,mace,stones,sledge").split(",")
    H = lambda x, y, z: V((x, hy + y, z))
    Y = lambda x, y, z: V((x, SG_YC + y, z))
    UP, FRONT, BACK = V((0, 0, 1)), V((0, -1, 0)), V((0, 1, 0))
    arc = lambda u, k=1.0: max(sin(pi * min(max(u, 0), 1)), 0) ** k
    rr = lambda r, prof, n: [r * float(x) for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(prof)), prof)]

    class Bag:
        """The solids of one part."""
        def __init__(self, tag, cols):
            self.T, self.o = tag, []
            sg_paint({"shadow": "121317", **cols})

        def add(self, fn, *a, **k):
            self.o.append(fn(f"{self.T}{len(self.o)}", *a, **k))
            return self.o[-1]

        def done(self, name):
            sg_plain(name, self.o)

    def spun(name, c, ax, prof, mat, seg=12, up=UP):
        """A solid turned about ax: prof [(along, radius)]."""
        ax = V(ax).normalized()
        a = (up - ax * up.dot(ax)).normalized() if abs(up.dot(ax)) < .98 else ax.orthogonal().normalized()
        b, c = ax.cross(a), V(c)
        return sg_solid(sg_grid(name, [[c + ax * t + (a * cos(2 * pi * j / seg) + b * sin(2 * pi * j / seg)) * max(r, .0005) for j in range(seg)] for t, r in prof], mat, closed=True))

    def leaf(name, half, o, ax, up, dep, t, mat, edge, rim=.80, bend=0.0, ridge=0.0):
        """A flat blade, flame or board with a border: half [(along up, half-width)] from foot to tip; t thick each way along dep."""
        o, ax, up, dep = V(o), V(ax).normalized(), V(up).normalized(), V(dep).normalized()
        half = list(half)
        pts = [(w, z) for z, w in half] + [(-w, z) for z, w in half[::-1] if w > .001]
        mz = sum(z for z, _ in half) / len(half)
        at = lambda x, z, d: o + ax * x + up * z + dep * (d + bend * x * x)
        ring = lambda k, d: [at(x * k, mz + (z - mz) * k, d) for x, z in pts]
        rows = [ring(.02, -t - ridge), ring(rim, -t), ring(1, -t * .4), ring(1, t * .4), ring(rim, t), ring(.02, t + ridge)]
        return sg_solid(sg_grid(name, rows, lambda r, c: mat if r in (0, 4) else edge, closed=True))

    SPADE = [(.00, .30), (.06, .47), (.30, .50), (.55, .46), (.78, .34), (.92, .16), (1.0, .0)]  # height, half-width of its width
    spade = lambda L, W: [(z * L, w * W) for z, w in SPADE]

    # ================================================================ the Unburied King
    if "king" in want:
        C = {"iron_black": "1E3A3A", "iron_grey": "D9A441", "bone_ivory": "EDE6D0", "verdigris": "D9A441", "ember": "3FE0B0", "cloth_white": "EFEADB", "cloth_slate": "2F6A62", "cloth_navy": "16262C", "cloth_linen": "B9BEB2", "iron_dark": "8A939A", "leather": "5A3A2C"}
        h = SgHead("lki", C)
        h.lining(.112, 1.77)
        h.scalp("cloth_white", .124, 1.56, 1.850, 1.757)
        h.lathe([(1.742, .118), (1.736, .146), (1.750, .154), (1.800, .150), (1.826, .156), (1.836, .148), (1.832, .120)], lambda r, c: "iron_grey" if r != 3 else ("ember" if c % 4 == 0 else "iron_grey"), 24)
        for k, (a, L, W) in enumerate(((0, .330, .190), (47, .270, .160), (-47, .270, .160), (100, .225, .150), (-100, .225, .150), (152, .200, .140), (-152, .200, .140))):
            d = V((sin(R(a)), -cos(R(a)) * 1.12, 0)).normalized()
            up = (UP + d * (.16 if a == 0 else .34)).normalized()
            p = h.p(a, .150, 1.800)
            h.add(leaf, spade(L, W), p + up * .030, UP.cross(d), up, d, .010, "iron_dark", "iron_grey", .74, -1.2, .006)
            h.add(sg_sweep, [p - up * .030, p + up * .050, p + up * (L * .52)], [.021, .020, .009], "iron_grey", 6)  # the socket, riveted up the blade
        F = SgFace(.108, .128, hy, [(0, 1.645, 9, .022, .030), (-34, 1.632, 15, .020, .018), (34, 1.632, 15, .020, .018), (0, 1.706, 40, .016, .014)])
        h.add(lambda nm: F.sheet(nm, -80, 80, lambda a: 1.540 + .050 * (abs(a) / 80) ** 2, lambda a: 1.765, "cloth_linen", 18, 11))
        for s in (1, -1):
            h.add(lambda nm: F.lens(nm, s * 8, s * 44, lambda u: 1.676 - .020 * arc(u, .6), lambda u: 1.690 + .014 * arc(u, .6), "shadow", .004, 7))
            h.add(lambda nm: F.lens(nm, s * 14, s * 38, lambda u: 1.678 + .006 * u - .008 * arc(u), lambda u: 1.679 + .006 * u + .012 * arc(u, .8), "ember", .010, 6))
            h.add(lambda nm: F.brush(nm, [(s * 3, 1.694), (s * 20, 1.716), (s * 42, 1.712), (s * 60, 1.680)], [.012, .020, .018, .0], "cloth_white", .006, 6))
            h.add(lambda nm: F.brush(nm, [(s * 1, 1.606), (s * 18, 1.600), (s * 36, 1.566), (s * 46, 1.520)], [.012, .022, .017, .0], "cloth_white", .008, 6))
            for a, L, r, sw in ((66, .30, .046, 4), (100, .36, .050, 6), (140, .40, .052, 4)):
                h.lock(s * a, 1.760, .060, L, r, "cloth_white", .112, .000, s * sw, tip=1.2)
            # a father's beard, in two plaits with a gold ring on each
            h.add(sg_sweep, sg_curve([F.at(s * 20, 1.570, .000), H(s * .060, -.185, 1.480), H(s * .070, -.225, 1.360), H(s * .062, -.235, 1.230), H(s * .066, -.225, 1.140)], 9), rr(.050, [.8, 1.1, .9, 1.0, .8, .9, .7, .5, .9, 0], 9), "cloth_white", 7, flat=.8, up=FRONT)
            h.add(sg_sweep, [H(s * .0635, -.234, 1.235), H(s * .063, -.233, 1.205)], .036, "iron_grey", 8, up=FRONT)
        h.add(sg_sweep, sg_curve([F.at(0, 1.565, .005), H(0, -.195, 1.470), H(0, -.232, 1.370), H(0, -.235, 1.290)], 7), rr(.062, [.8, 1, .9, .6, 0], 7), "cloth_white", 7, flat=.75, up=FRONT, cap=False)
        h.done("head_spade_king")

        b = Bag("lkm", C)  # the mantle: the hill he came up through, pinned at both shoulders
        prof = [(1.560, .135, .075), (1.540, .300, .165), (1.440, .440, .275), (1.250, .480, .325), (1.000, .510, .355), (.720, .550, .390), (.440, .610, .450), (.230, .655, .500)]
        n = 24

        def hill(a, i, off=0.0):
            z, rx, ry = prof[i]
            t = i / (len(prof) - 1)
            f = 1 + .055 * t * cos(R(a) * 7)
            # the hem is a row of peaks upside down
            return Y(sin(R(a)) * (rx * f + off), .030 + cos(R(a)) * (ry * f + off), z - .060 * t * cos(R(a) * 7))
        an = [-96 + 192 * c / n for c in range(n + 1)]
        out = [[hill(a, i) for a in an] for i in range(len(prof))]
        inn = [[hill(a, i, -.022) for a in an] for i in range(len(prof))]
        last = len(prof) - 1
        hemr = [[p.lerp(q, .14) for p, q in zip(out[last], out[last - 1])]]
        rows = out[:-1] + hemr + [out[last]] + [inn[last]] + inn[:-1][::-1]
        b.o.append(sg_solid(sg_grid("lkm_hill", rows + [rows[0]], lambda r, c: "iron_grey" if r in (last, last + 1) else "cloth_slate" if r < last and (c in (0, n - 1)) else "iron_black" if r < last else "cloth_navy", hint=None)))

        def seam(way, w, mat="ember", off=.018):  # way: [(angle, row)], rows may be between two
            pts = []
            for a, i in way:
                i0 = min(int(i), last - 1)
                p = hill(a, i0, off).lerp(hill(a, i0 + 1, off), i - i0)
                pts.append(p)
            b.add(sg_sweep, pts, rr(w, [.6, 1, 1, .7, .15], len(pts) - 1), mat, 5, flat=.6, up=lambda p: V((p.x, p.y - SG_YC, 0)))
        fine = lambda w_: [(a0 + (a1 - a0) * q / 3, i0 + (i1 - i0) * q / 3) for (a0, i0), (a1, i1) in zip(w_, w_[1:]) for q in range(3)] + [w_[-1]]
        seam(fine([(2, 2.0), (-8, 2.9), (6, 3.7), (-4, 4.6), (10, 5.6), (4, 6.6)]), .024)
        seam(fine([(-6, 2.8), (-28, 3.4), (-34, 4.3), (-50, 5.0), (-48, 6.2)]), .019)
        seam(fine([(4, 3.6), (26, 4.0), (34, 4.9), (52, 5.3), (56, 6.4)]), .019)
        seam(fine([(-34, 4.3), (-22, 5.2), (-26, 6.3)]), .014)
        seam(fine([(34, 4.9), (28, 5.8), (33, 6.6)]), .014)
        for a, i, r in ((-8, 2.9, .030), (6, 3.7, .034), (-34, 4.3, .030), (34, 4.9, .030), (-50, 5.0, .024), (52, 5.3, .024)):  # where it comes to the surface
            i0 = int(i)
            b.add(sg_ball, hill(a, i0, .014).lerp(hill(a, i0 + 1, .014), i - i0), r, "ember", 6, 4, (1, .6, 1.25))
        # a winter ruff, whiter than anything near it, standing off both shoulders
        for k in range(15):
            a = -126 + 18 * k
            q = abs(a) / 126
            p = Y(sin(R(a)) * .185, .035 + cos(R(a)) * (.135 if abs(a) < 90 else .185), 1.545 - .045 * max(q - .6, 0))
            d = V((sin(R(a)), cos(R(a)) * .8, 0)).normalized()
            L = .205 if 40 < abs(a) < 110 else .165
            b.add(sg_sweep, sg_curve([p - d * .06 + UP * .01, p + d * L * .35 + UP * .050, p + d * L * .80 + UP * .005, p + d * L - UP * .085], 6), rr(.070, [.8, 1.05, 1, .75, .4, 0], 6), "cloth_white" if k % 2 else "cloth_linen", 7, flat=.7, up=UP, cap=False)
        b.done("back_king_cape")

        b = Bag("lkw", C)  # the spade: as tall as the glaive he used to carry
        b.add(sg_sweep, [V((0, 0, z)) for z in (-.78, -.40, 0, .50, .98)], [.022, .021, .021, .021, .024], "leather", 8)
        for z in (-.16, .16, .62):
            b.add(sg_band, z, .031, .030, "iron_grey", 8)
        b.add(sg_sweep, sg_curve([V((0, .085, -.90)), V((0, .070, -.83)), V((0, .0, -.76)), V((0, -.070, -.83)), V((0, -.085, -.90))], 8), .019, "iron_grey", 6, up=V((1, 0, 0)))
        b.add(sg_sweep, [V((0, .090, -.90)), V((0, -.090, -.90))], .022, "leather", 7)
        b.add(leaf, spade(.47, .330), V((0, 0, .93)), V((0, 1, 0)), UP, V((1, 0, 0)), .011, "iron_dark", "iron_grey", .78, 0, .006)
        b.add(sg_sweep, [V((0, 0, .86)), V((0, 0, .98)), V((0, 0, 1.18))], [.036, .032, .014], "iron_grey", 7)
        for s in (1, -1):  # one line of the ore runs in the iron
            b.add(sg_sweep, [V((s * .017, .055, 1.00)), V((s * .019, .070, 1.10)), V((s * .018, .045, 1.20)), V((s * .016, .040, 1.28))], [.006, .011, .009, .003], "ember", 5, flat=.5, up=V((1, 0, 0)))
        b.done("wpn_king_spade")

    # ================================================================ the Forge Hand: he has brought the bellows, and it still breathes
    if "bellows" in want:
        b = Bag("lbe", {"leather": "7A4A2A", "bone_ivory": "E6CF9A", "iron_grey": "D9A441", "iron_dark": "3A3338", "ember": "FF8A2A", "cloth_bone": "9A3A30"})
        half = [(-.04, .080), (.08, .190), (.26, .370), (.46, .450), (.64, .430), (.78, .320), (.85, .150)]  # from the nozzle (up) to its round end (down)
        o = Y(0, .230, 1.700)
        D = -UP
        lean = lambda z, k: BACK * (k * z)  # the boards part toward the bottom
        rows, n = [], len(half)
        outline = lambda w, z0: [(x, z) for z, x in half] + [(-x, z) for z, x in half[::-1]]
        folds = [(-.018, .86), (.0, .86)] + [(q, .80 if k % 2 else .97) for k, q in enumerate(np.linspace(.03, .97, 9))] + [(1.0, .86), (1.018, .86)]
        for q, s in folds:  # the pleats between the two boards
            rows.append([o + V((x * s, 0, 0)) + D * (.41 + (z - .41) * s) + lean(z * .36, q) + BACK * .02 for x, z in outline(0, 0)])
        b.o.append(sg_solid(sg_grid("lbe_bag", rows, lambda r, c: "leather" if r % 2 else "bone_ivory", closed=True)))
        for q, t in ((-.0, -.018), (1.0, .020)):
            dep = (BACK + UP * (.36 if q else 0)).normalized()
            b.add(leaf, [(z, x) for z, x in half], o + BACK * (.02 + t), V((1, 0, 0)), (D + BACK * (.36 * q)).normalized(), dep, .018, "cloth_bone", "iron_grey", .84)
        c = o + D * .47 + BACK * (.36 * .47 + .066)
        nrm = (BACK + UP * .36).normalized()
        b.add(spun, c, nrm, [(-.01, .105), (.018, .100), (.026, .080), (.012, .066), (.010, .002)], lambda r, c_: "iron_grey" if r < 3 else "iron_dark", 14)  # the valve
        for z in (.20, .74):
            b.add(sg_ball, o + D * z + BACK * (.36 * z + .055), .026, "iron_grey", 7, 4)
        # the nozzle turns up over his left shoulder, lit
        b.add(sg_sweep, sg_curve([o + D * .06 + BACK * .03, o + UP * .06 + BACK * .03, o + V((.020, .03, .160)), o + V((.060, .01, .270)), o + V((.085, -.02, .335))], 7), rr(.075, [1, .85, .66, .58, .52, .52], 7), "iron_dark", 9)
        tip, td = o + V((.085, -.02, .335)), V((.35, -.35, .9)).normalized()
        b.add(spun, tip - td * .03, td, [(0, .038), (.004, .058), (.040, .062), (.048, .046), (.030, .040), (.030, .002)], lambda r, c_: "ember" if r > 3 else "iron_grey", 10)
        for k, (x, y, L, r) in enumerate(((0, 0, .170, .036), (.030, .010, .110, .024), (-.028, 0, .095, .022))):
            p = tip + V((x, y, 0))
            b.add(sg_sweep, sg_curve([p, p + td * L * .45 + V((.012, 0, 0)), p + td * L * .75 - V((.008, 0, 0)), p + td * L], 5), rr(r, [.8, 1.1, .9, .5, 0], 5), "ember", 6, cap=False)
        for s in (1, -1):  # two handles out at the bottom, and the straps
            b.add(sg_sweep, [o + V((s * .16, .03, -.74)), o + V((s * .20, .06, -.86)), o + V((s * .215, .07, -.93))], [.026, .024, .032], "leather", 7)
            b.add(sg_sweep, sg_curve([Y(s * .150, .190, 1.500), Y(s * .135, .070, 1.560), Y(s * .135, -.085, 1.480), Y(s * .140, -.165, 1.330), Y(s * .170, -.080, 1.190), Y(s * .18, .190, 1.140)], 9), .024, "cloth_bone", 6, flat=.5, up=lambda p: p - V((0, SG_YC, 1.33)))
        b.done("back_forge_bellows")

    if "sledge" in want:  # and a smith's sledge, small enough to see him past
        b = Bag("lsl", {"leather": "6B4A2E", "iron_dark": "5A565C", "iron_grey": "D9A441", "ember": "FF8A2A"})
        b.add(sg_sweep, [V((0, 0, z)) for z in (-.50, -.20, .20, .70, 1.16)], [.024, .022, .022, .021, .022], "leather", 8)
        for z in (-.46, -.10, .20):
            b.add(sg_band, z, .031, .026, "iron_grey", 8)
        b.add(spun, V((0, -.100, 1.105)), BACK, [(-.012, .002), (-.012, .056), (.0, .074), (.042, .078), (.054, .062), (.140, .062), (.152, .076), (.190, .070), (.200, .052), (.200, .002)], lambda r, c_: "ember" if r < 1 else "iron_grey" if r in (3, 5) else "iron_dark", 10)
        b.add(sg_ball, V((0, 0, 1.180)), .032, "iron_grey", 7, 4)
        b.done("wpn_forge_sledge")

    # ================================================================ the Pyre Guard: the fire itself, standing behind him like a temple guardian's
    if "flames" in want:
        b = Bag("lfl", {"blood_dark": "D2452E", "bone_ivory": "FFC861", "ember": "FF8A2A", "iron_grey": "D9A441", "iron_dark": "3A2A30", "leather": "5A2E22"})
        c = Y(0, .250, 1.330)
        tong = ((0, .78, .170, .0), (26, .70, .155, .05), (-26, .70, .155, -.05), (54, .64, .150, .07), (-54, .64, .150, -.07), (84, .57, .140, .08), (-84, .57, .140, -.08), (116, .47, .120, .07), (-116, .47, .120, -.07))
        for k, (a, L, W, sw) in enumerate(tong):  # each tongue leans up as it goes out, as flame does
            d = V((sin(R(a)), 0, cos(R(a))))
            lift = .34 * (1 - cos(R(a))) * .9
            way = sg_curve([c + d * .16, c + d * (.16 + L * .40) + UP * lift * L * .25, c + d * (.16 + L * .75) + UP * lift * L * .9 + V((sw, 0, 0)) * .2, c + d * (.16 + L) + UP * lift * L * 2.0 - V((sw, 0, 0)) * .6], 8)
            y = BACK * (.014 * (k % 2))
            b.add(sg_sweep, [p + y for p in way], rr(W, [.75, 1.0, 1.02, .86, .62, .40, .20, 0], 8), "blood_dark", 8, flat=.20, up=BACK, cap=False)
            for s in (1, -1):  # a lighter heart on both sides
                wi = [c + (p - c) * 1.0 for p in way[:7]]
                b.add(sg_sweep, [p + y + BACK * s * .020 for p in wi], rr(W * .58, [.7, 1, 1, .8, .5, 0], 6), "ember", 6, flat=.16, up=BACK, cap=False)
        ring = [c + V((sin(R(a)) * .215, .0, cos(R(a)) * .215)) for a in range(0, 361, 20)]
        for s in (1, -1):
            b.add(sg_sweep, [p + BACK * s * .030 for p in ring], .024, "iron_grey", 6, up=BACK, cap=False)
        b.add(spun, c - BACK * .045, BACK, [(0, .002), (0, .195), (.012, .205), (.078, .205), (.090, .195), (.096, .100), (.100, .002)], lambda r, c_: "bone_ivory" if r > 4 else "iron_dark", 18)
        b.add(sg_sweep, [Y(0, .110, 1.250), Y(0, .230, 1.300)], .045, "leather", 7)
        b.done("back_pyreguard_flames")

    # ================================================================ Sworn Maul: the lid of the keg, where a whole door was
    if "lid" in want:
        b = Bag("lli", {"iron_dark": "B03628", "iron_grey": "EFE7D2", "bone_ivory": "D9A441", "leather": "3A2C30"})
        c = V((0, 0, -.02))
        b.add(spun, c, FRONT, [(-.022, .002), (-.022, .190), (-.016, .222), (.006, .228), (.020, .220), (.022, .194), (.012, .186), (.018, .100), (.020, .066), (.046, .056), (.058, .030), (.060, .002)],
              lambda r, c_: "leather" if r < 1 else "iron_grey" if r in (1, 2, 3, 4, 5) else "bone_ivory" if r > 7 else "iron_dark", 18)
        for s in (1, -1):
            b.add(sg_sweep, [c + V((s * .070, -.020, -.165)), c + V((s * .070, -.022, .165))], .008, "leather", 5, flat=.5, up=FRONT)
        b.done("shield_smaul_lid")

    # ================================================================ the Mayor of Both: a mace of office, slim, with both cities' bells on it
    if "mace" in want:
        b = Bag("lma", {"leather": "3A2430", "bone_ivory": "E8C25A", "iron_grey": "B08A3E", "blood_dark": "B3342A"})
        b.add(sg_sweep, [V((0, 0, z)) for z in (-.16, 0, .30, .62, .84)], [.022, .021, .018, .018, .020], "leather", 8)
        b.add(sg_ball, V((0, 0, -.175)), .034, "bone_ivory", 8, 5)
        for z in (.10, .36, .62):
            b.add(sg_band, z, .028, .020, "bone_ivory", 8)
        b.add(spun, V((0, 0, .80)), UP, [(0, .018), (.010, .050), (.040, .058), (.110, .072), (.120, .066), (.120, .002)], lambda r, c_: "iron_grey" if r == 2 else "bone_ivory", 12)
        for k in range(4):  # a crown over it, four bows and a ball
            a = 90 * k + 45
            d = V((sin(R(a)), cos(R(a)), 0))
            b.add(sg_sweep, sg_curve([V((0, 0, .915)) + d * .062, V((0, 0, .965)) + d * .074, V((0, 0, 1.010)) + d * .040, V((0, 0, 1.022))], 5), .011, "bone_ivory", 5)
        b.add(sg_ball, V((0, 0, 1.045)), .028, "blood_dark", 8, 5)
        b.done("wpn_mayor_mace")

    # ================================================================ the Moor Slinger, from in front: the pick of the moor's stones across his breast
    if "stones" in want:
        C = {"leather": "8A6238", "iron_grey": "D9A441", "bone_ivory": "E8E2D0", "blood_dark": "A3342B", "iron_dark": "B9BEB2"}
        b = Bag("lst", C)
        ring = []
        for a, z in ((-52, 1.500), (-26, 1.420), (-6, 1.320), (16, 1.215), (42, 1.110), (80, 1.050), (130, 1.120), (172, 1.270), (-150, 1.420), (-95, 1.520)):
            p, d = sg_trunk(R(a), z, .062)
            ring.append(p)
        way = sg_curve(ring + [ring[0]], 30)
        b.add(sg_sweep, way, .034, "leather", 6, flat=.35, up=lambda p: p - V((0, SG_YC, p.z)), cap=False)
        for k, (a, z, r) in enumerate(((-38, 1.460, .052), (-17, 1.368, .058), (4, 1.258, .062), (28, 1.150, .058))):
            p, d = sg_trunk(R(a), z, .086)
            d = V((d.x, d.y, 0)).normalized()
            b.add(sg_ball, p, r, "bone_ivory" if k % 2 == 0 else "iron_dark", 8, 6, (1.05, .85, .95))
            x = UP.cross(d)
            for s in (1, -1):  # each in a cradle of cord
                b.add(sg_sweep, [p + (x * sin(R(q)) * .6 * s + UP * cos(R(q)) + d * sin(R(q)) * .72) * (r * 1.06) for q in (0, 35, 70, 110, 145, 180)], .007, "leather", 4)
        b.done("belt_stones_strap")


_oni_last_foes()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
