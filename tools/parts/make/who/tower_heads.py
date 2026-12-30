"""Heads of their own for the tower's lesser figures. The five Sworn (elite1-5) wear one indigo war helmet with an iron half mask,
told apart by what stands on it: a sword's blade, a mallet, a key, a watchtower's roof, a wide moon. Three lesser foes: the Cistern
Lurker is a giant salamander, the Forge Hand has a coal bucket over his head, the Pyre Guard carries his fire on it."""


def _oni_tower_heads():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "blade,mallet,key,roof,moon,lurker,bucket,brazier").split(",")
    H = lambda x, y, z: V((x, hy + y, z))
    arc = lambda u, k=1.0: max(sin(pi * u), 0) ** k
    COL = {"iron_dark": "39405C", "iron_grey": "7F7A78", "cloth_bone": "9A3A30", "cloth_navy": "2B2E40", "bone_ivory": "D9A441", "skin": "8A6A56",
           "ember": "3FE0B0", "cloth_soot": "33343F"}

    def slab(h, pts, t, mat, edge=None, y=0.0):
        """A flat shape standing up across the head: pts [(x, z)] round its outline, t thick, its rim eased."""
        mx, mz = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        ring = lambda k, d: [H(mx + (x - mx) * k, y + d, mz + (z - mz) * k) for x, z in pts]
        rows = [ring(.02, -t), ring(.90, -t), ring(1, -t * .45), ring(1, t * .45), ring(.90, t), ring(.02, t)]
        return h.add(sg_grid, rows, lambda r, c: (edge or mat) if r in (1, 2, 3) else mat, closed=True, hint=lambda p: p - H(mx, y, mz))

    def sworn(tag, bowl=True, eyes="ember", **kw):
        h = SgHead(tag, COL)
        h.lining(.094)
        B = SgFace(.108, .124, hy, [(-22, 1.706, 18, .012, .012), (22, 1.706, 18, .012, .012), (0, 1.668, 8, .020, .016)])
        h.add(lambda nm: B.sheet(nm, -92, 92, lambda a: 1.62, lambda a: 1.765, "skin", 14, 6))
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 7, sg * 40, lambda u: 1.672 + .010 * u - .005 * arc(u), lambda u: 1.680 + .018 * u + .018 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 13, sg * 34, lambda u: 1.679 + .011 * u - .004 * arc(u), lambda u: 1.680 + .012 * u + .012 * arc(u, .8), eyes, .009, 5))
        # the half mask: a plain iron jaw with a slit mouth, a nose and two creases
        F = SgFace(.116, .134, hy, [(0, 1.636, 10, .020, .024), (-36, 1.622, 16, .016, .020), (36, 1.622, 16, .016, .020), (0, 1.545, 26, .022, .030)])
        h.add(lambda nm: F.sheet(nm, -84, 84, lambda a: 1.516 + .060 * (abs(a) / 84) ** 2, lambda a: 1.648 + .024 * (abs(a) / 84) + .016 * sg_bump(a, 0, 14), "iron_grey", 18, 8))
        h.add(lambda nm: F.lens(nm, -26, 26, lambda u: 1.578 - .012 * arc(u, .6), lambda u: 1.584 + .004 * arc(u), "shadow", .004, 8))
        for sg in (1, -1):
            h.add(lambda nm: F.brush(nm, [(sg * 14, 1.634), (sg * 34, 1.606), (sg * 40, 1.566)], [.004, .008, .004], "iron_dark", .002, 6))
            h.add(sg_sweep, sg_curve([H(sg * .128, -.030, 1.730), H(sg * .118, -.062, 1.620), H(sg * .066, -.112, 1.528), H(0, -.142, 1.512)], 7), .0095, "cloth_bone", 6)
        h.add(sg_ball, H(0, -.146, 1.508), .019, "cloth_bone", 8, 5)
        if bowl:
            h.kabuto("iron_dark", "iron_grey", **kw)
        return h

    def seat(h, z=1.768, y=-.158):
        """The clasp a crest stands in."""
        h.add(sg_ball, H(0, y, z), .030, "bone_ivory", 10, 6, (1.3, .7, 1))

    if "blade" in want:  # Sworn Blade: a naked blade standing straight up off the brow, and a red tassel behind
        h = sworn("twb")
        seat(h)
        pts = [(-.030, 1.775), (-.034, 2.02), (-.030, 2.13), (.004, 2.215), (.030, 2.12), (.034, 2.02), (.030, 1.775)]
        slab(h, pts, .010, "steel", "cloth_bone", -.165)
        h.add(sg_sweep, [H(-.075, -.160, 1.800), H(0, -.182, 1.782), H(.075, -.160, 1.800)], [.012, .017, .012], "bone_ivory", 6)
        for k in range(3):
            h.add(sg_sweep, sg_curve([H(0, .02, 1.915), H(.03 * (k - 1), .13, 1.935), H(.05 * (k - 1), .20, 1.84), H(.06 * (k - 1), .205, 1.70)], 6), [.012, .024, .028, .028, .022, .014, .002], "cloth_bone", 6)
        h.done("head_sworn_blade")

    if "mallet" in want:  # Sworn Maul: a great banded mallet lies across the crown
        h = sworn("twm", zt=1.880, brim=.050, flare=.110, lames=4)
        prof = ((-.235, .002), (-.235, .066), (-.222, .080), (-.190, .080), (-.186, .072), (-.02, .078), (.02, .078), (.186, .072), (.190, .080), (.222, .080), (.235, .066), (.235, .002))
        rows = [[H(x, .010 + sin(2 * pi * j / 14) * r, 1.945 + cos(2 * pi * j / 14) * r) for j in range(14)] for x, r in prof]
        h.add(sg_grid, rows, lambda r, c: "bone_ivory" if r in (2, 3, 7, 8) else "leather", closed=True, hint=lambda p: p - H(max(-.2, min(.2, p.x)), .010, 1.945))
        for sg in (1, -1):
            h.add(sg_ball, H(sg * .236, .010, 1.945), .030, "cloth_bone", 9, 5, (.35, 1, 1))
            h.add(sg_sweep, sg_curve([H(sg * .055, -.074, 1.955), H(sg * .058, -.150, 1.860), H(sg * .050, -.172, 1.770)], 5), .013, "cloth_bone", 6)
        seat(h, 1.765, -.165)
        h.done("head_sworn_mallet")

    if "key" in want:  # Sworn Keeper of the forge: the store's great key, bit up
        h = sworn("twk")
        seat(h)
        h.add(sg_sweep, [H(0, -.168, 1.775), H(0, -.172, 1.90), H(0, -.166, 2.13)], [.017, .015, .015], "bone_ivory", 8)
        for z, L in ((2.120, .105), (2.075, .065), (2.030, .105)):
            h.add(sg_beam, [H(0, -.167, z), H(L, -.167, z)], .013, .013, "bone_ivory")
        h.add(sg_sweep, [H(sin(R(a)) * .058, -.182, 1.860 + cos(R(a)) * .058) for a in range(0, 361, 24)], .014, "bone_ivory", 6, up=V((0, -1, 0)), cap=False)
        for sg in (1, -1):  # smaller keys on the cord by each ear
            h.add(sg_sweep, [H(sg * .160, -.050, 1.735), H(sg * .185, -.060, 1.60)], .009, "bone_ivory", 6)
            h.add(sg_beam, [H(sg * .183, -.060, 1.612), H(sg * .183, -.105, 1.612)], .009, .010, "bone_ivory")
        h.done("head_sworn_key")

    if "roof" in want:  # Sworn Warden: the watchtower's own roof, four corners turned up, over a lit window
        h = sworn("twr", bowl=False)
        h.lathe([(1.700, .124), (1.712, .136), (1.800, .132), (1.812, .110)], "iron_dark", 16, 1.10)
        h.add(sg_plates, lambda s, u: (h.p(68 + 224 * u, .140 + .085 * s ** .85, 1.735 - .170 * s, 1.08), V((sin(R(68 + 224 * u)), -cos(R(68 + 224 * u)), .45)).normalized()), 4, 11, "iron_dark", "iron_grey", lift=.010, edge=.22)
        def eave(hw, z, lift, seg=8):
            row = []
            for q in range(4):
                for i in range(seg):
                    t = -1 + 2 * i / seg
                    x, y = [(t, -1), (1, t), (-t, 1), (-1, -t)][q]
                    row.append(H(x * hw, y * hw, z + lift * abs(t) ** 3))
            return row
        for z0, hw, rise, tp in ((1.790, .235, .105, .105), (1.935, .150, .115, .012)):
            rows = [eave(tp, z0 - .010, 0), eave(hw * .96, z0 - .016, .040), eave(hw, z0 - .006, .046), eave(hw, z0 + .012, .046), eave(hw * .70 + tp * .30, z0 + .012 + rise * .24, .016), eave(hw * .34 + tp * .66, z0 + rise * .60, .004), eave(tp, z0 + rise, 0)]
            h.add(sg_grid, rows, lambda r, c: "cloth_soot" if r < 1 else "cloth_bone" if r in (1, 2) else ("iron_grey" if c % 2 == 0 and r < 6 else "iron_dark"), closed=True,
                  hint=lambda p, z0=z0: V((p.x, p.y - hy, .12 if p.z > z0 + .008 else -.6)))
            if hw > .2:
                rows = [eave(.098, z0 + rise - .01, 0), eave(.098, z0 + rise + .050, 0)]
                h.add(sg_grid, rows, lambda r, c: "ember" if c % 8 in (2, 3, 4, 5) else "leather", closed=True, hint=lambda p: V((p.x, p.y - hy, 0)))
        h.add(sg_ball, H(0, 0, 2.066), .024, "bone_ivory", 9, 6)
        h.add(sg_sweep, [H(0, 0, 2.07), H(0, 0, 2.11), H(0, 0, 2.145)], [.013, .010, .001], "bone_ivory", 6)
        h.done("head_sworn_roof")

    if "moon" in want:  # Sworn Keeper of the top floor: a moon wider than his shoulders' worth of helm, a mane behind
        h = sworn("two", eyes="ember", lames=5, flare=.110, drop=.200)
        seat(h, 1.772)
        an = [-122 + 244 * i / 18 for i in range(19)]
        h.add(sg_sweep, [H(sin(R(a)) * .205, -.176, 2.010 - cos(R(a)) * .205) for a in an], [.034 * cos(pi / 2 * a / 122) ** .8 if abs(a) < 121 else 0 for a in an], "bone_ivory", 8, up=V((0, -1, 0)), flat=.42, cap=False)
        h.add(sg_ball, H(0, -.188, 1.806), .026, "cloth_bone", 10, 6, (1, .6, 1))
        for k in range(7):
            a = 100 + 160 * k / 6
            h.lock(a, 1.86, .085, .30 + .03 * (k % 2), .040, "cloth_soot", .110, .03, 0, n=5, tip=1.05)
        h.done("head_sworn_moon")

    if "lurker" in want:  # Cistern Lurker: a giant salamander, all mouth, with a pondweed scarf
        h = SgHead("twl", {"verdigris": "4F7470", "cloth_soot": "2C3E3E", "bone_ivory": "C9C4A0", "ember": "FFC861", "cloth_slate": "35504E", "blood_dark": "8C4A46"})
        secs = [(.115, 1.615, .085, .085), (.070, 1.650, .120, .108), (0, 1.672, .142, .110), (-.090, 1.672, .160, .092), (-.165, 1.664, .150, .070), (-.215, 1.658, .110, .048), (-.236, 1.655, .050, .024), (-.240, 1.655, .002, .002)]
        rows = [[H(sin(2 * pi * j / 20) * w, y, z + cos(2 * pi * j / 20) * hh * (1 if cos(2 * pi * j / 20) > 0 else .92)) for j in range(20)] for y, z, w, hh in secs]
        h.add(sg_grid, rows, lambda r, c: "bone_ivory" if 7 <= c <= 12 else "verdigris", closed=True, hint=lambda p: p - H(0, max(min(p.y - hy, .06), -.17), 1.66))
        at = lambda an, y: next(H(sin(an) * (a[2] + (b[2] - a[2]) * t), y, a[1] + (b[1] - a[1]) * t + cos(an) * (a[3] + (b[3] - a[3]) * t)) for a, b in zip(secs, secs[1:]) if b[0] <= y <= a[0] for t in [(a[0] - y) / (a[0] - b[0])])
        for sg in (1, -1):  # the mouth runs right back to the neck and turns up
            h.add(sg_sweep, sg_curve([H(0, -.243, 1.648), H(sg * .075, -.232, 1.646), H(sg * .140, -.180, 1.640), H(sg * .164, -.090, 1.640), H(sg * .150, -.010, 1.665)], 9), [.008] * 8 + [.006, .002], "shadow", 5)
            e = at(sg * R(44), -.105)
            h.add(sg_ball, e, .030, "verdigris", 9, 6)
            h.add(sg_ball, e + V((sg * .012, -.018, .008)), .019, "ember", 8, 5)
            h.add(sg_ball, e + V((sg * .017, -.034, .010)), .009, "shadow", 6, 4)
            h.add(sg_ball, at(sg * R(22), -.205), .008, "shadow", 6, 4)
            for k, (z, L) in enumerate(((1.715, .115), (1.665, .135), (1.610, .115))):  # three feathered gills behind the cheek
                g = H(sg * .118, .050, z)
                h.add(sg_sweep, sg_curve([g, g + V((sg * L * .55, .030, .030 - .02 * k)), g + V((sg * L, .070, .050 - .045 * k))], 5), [.018, .024, .026, .022, .014, .002], "blood_dark", 6, flat=.5)
            for an, y, r in ((18, -.02, .024), (40, -.03, .018), (28, -.150, .014), (58, .03, .020)):
                h.add(sg_ball, at(sg * R(an), y), r, "cloth_slate", 7, 4, (1, 1, .55))
        for k in range(9):
            h.lock(40 * k + 20, 1.585, .050, .085 + .03 * (k % 2), .036, "cloth_soot", .092, .0, 8, n=5, tip=.9)
        rot = __import__("mathutils").Matrix.Rotation(R(-34), 3, "X")  # he goes bent double (rig.json `hunch`): the face is lifted to look ahead
        for o in h.o:
            for v in o.data.vertices:
                v.co = H(0, .02, 1.60) + rot @ (v.co - H(0, .02, 1.60))
            o.data.update()
        h.done("head_lesser_lurker")

    if "bucket" in want:  # Forge Hand: a coal bucket, two holes cut in it, and the glow of whatever he keeps inside
        h = SgHead("twf", {"iron_dark": "4A4648", "iron_grey": "77706A", "cloth_soot": "2A2628", "ember": "FF8A2A", "cloth_bone": "9A3A30", "leather": "6B4A2E"})
        prof = [(1.535, .160), (1.530, .176), (1.548, .182), (1.562, .172), (1.700, .154), (1.712, .162), (1.728, .162), (1.740, .152), (1.880, .134), (1.892, .124), (1.892, .004)]
        h.lathe(prof, lambda r, c: "iron_grey" if r in (0, 1, 2, 5, 6) else "iron_dark", 18, 1.06)
        h.add(sg_grid, [[h.p(a, r, z, 1.06) for a in range(0, 360, 30)] for z, r in ((1.532, .168), (1.560, .080), (1.500, .070))], "cloth_soot", closed=True, hint=lambda p: V((0, 0, -1)))
        F = SgFace(.152, .161, hy, [])
        rr = lambda z: .172 + (z - 1.562) * (-.018 / .138) - .152
        for sg in (1, -1):
            for off, m, k in ((.006, "shadow", 1.0), (.012, "ember", .62)):
                h.add(lambda nm: F.lens(nm, sg * (25 - 14 * k), sg * (25 + 14 * k), lambda u: 1.652 - .018 * k * arc(u, .6), lambda u: 1.652 + .022 * k * arc(u, .5) + .006 * u, m, rr(1.652) + off, 7))
        for k in range(5):  # air holes for a mouth
            h.add(sg_ball, F.at(-18 + 9 * k, 1.594 - .006 * abs(k - 2), rr(1.594) + .002), .0085, "ember", 6, 4)
        for a in range(20, 360, 40):
            h.add(sg_studs, [(F.at(a, 1.720, .012), F.nrm(a))], .010, .007, "iron_dark")
        for sg in (1, -1):  # the handle has fallen forward over the brow
            h.add(sg_ball, H(sg * .152, 0, 1.850), .022, "iron_grey", 8, 5)
        h.add(sg_sweep, sg_curve([H(.156, 0, 1.850), H(.150, -.090, 1.800), H(.080, -.178, 1.768), H(0, -.196, 1.760), H(-.080, -.178, 1.768), H(-.150, -.090, 1.800), H(-.156, 0, 1.850)], 14), .0105, "iron_grey", 6)
        h.add(sg_sweep, sg_curve([H(-.055, -.190, 1.764), H(0, -.198, 1.760), H(.055, -.190, 1.764)], 4), .018, "leather", 7)
        for x, y, r in ((.03, -.03, .046), (-.05, .02, .042), (.05, .05, .038), (-.01, .07, .036), (-.06, -.05, .034)):  # still has coal on it
            h.add(sg_ball, H(x, y, 1.902), r, "ember" if r == .042 else "cloth_soot", 6, 4, (1, 1, .8))
        h.done("head_lesser_bucket")

    if "brazier" in want:  # Pyre Guard: an iron fire basket on a red cloth, burning
        h = SgHead("twp", {"iron_dark": "4A2E33", "iron_grey": "8A6A4A", "cloth_soot": "33343F", "cloth_bone": "A3342B", "ember": "FF9A3A", "bone_ivory": "FFD27A", "skin": "7B6358"})
        h.lining(.094)
        B = SgFace(.108, .124, hy, [(-22, 1.706, 18, .012, .012), (22, 1.706, 18, .012, .012), (0, 1.668, 8, .020, .016)])
        h.add(lambda nm: B.sheet(nm, -92, 92, lambda a: 1.62, lambda a: 1.765, "skin", 14, 6))
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 7, sg * 40, lambda u: 1.672 + .010 * u - .005 * arc(u), lambda u: 1.680 + .018 * u + .018 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 13, sg * 34, lambda u: 1.679 + .011 * u - .004 * arc(u), lambda u: 1.680 + .012 * u + .012 * arc(u, .8), "ember", .009, 5))
        G = SgFace(.118, .136, hy, [(0, 1.640, 10, .022, .026)])
        h.add(lambda nm: G.sheet(nm, -104, 104, lambda a: 1.500 + .05 * (abs(a) / 104) ** 2, lambda a: 1.655 + .02 * abs(a) / 104, "cloth_bone", 16, 6))  # the cloth over his mouth
        h.add(sg_grid, [[h.p(a, r, z, 1.12) for a in range(0, 360, 30)] for z, r in ((1.502, .114), (1.512, .060))], "cloth_soot", closed=True, hint=lambda p: V((0, 0, -1)))
        h.scalp("cloth_bone", .122, 1.560, 1.850, 1.755)
        h.add(sg_sweep, [h.p(a, .134, 1.768 - .025 * (1 - cos(R(a))) / 2, 1.10) for a in range(0, 361, 20)], .017, "iron_grey", 6, cap=False)
        h.lathe([(1.815, .060), (1.822, .100), (1.838, .108), (1.846, .098), (1.850, .004)], "iron_dark", 14, 1.0)
        for k in range(8):  # the basket's ribs, open like a hand
            a = 45 * k + 22.5
            h.add(sg_sweep, sg_curve([h.p(a, .090, 1.835, 1), h.p(a, .150, 1.880, 1), h.p(a, .158, 1.955, 1), h.p(a, .176, 2.000, 1)], 6), [.014] * 6 + [.004], "iron_dark", 6)
        for z, r in ((1.892, .152), (1.950, .158)):
            h.add(sg_sweep, [h.p(a, r, z, 1) for a in range(0, 361, 24)], .010, "iron_dark", 5, cap=False)
        for k, (x, y, w, L, m) in enumerate(((0, 0, .074, .300, "ember"), (.066, -.02, .052, .200, "ember"), (-.066, .01, .054, .230, "ember"), (.01, .07, .052, .220, "ember"), (.00, -.072, .046, .170, "bone_ivory"), (-.05, -.055, .034, .125, "bone_ivory"), (.052, -.062, .032, .115, "bone_ivory"))):
            s = 1 if k % 2 else -1
            h.add(sg_sweep, sg_curve([H(x * .7, y * .7, 1.845), H(x, y, 1.845 + L * .30), H(x + s * .022, y, 1.845 + L * .66), H(x - s * .016, y, 1.845 + L)], 7), [w * .55, w * .95, w, w * .86, w * .62, w * .40, w * .18, 0], m, 7)
        h.done("head_lesser_brazier")


_oni_tower_heads()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
