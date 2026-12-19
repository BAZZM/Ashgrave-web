"""heir3 (batches 10, 11): a new face for the heir in versions A to E (D and E are the fuller, less gaunt ones), short wild hair, and the hood pushed back.

Exec'd inside make_modular.py's globals after zz_heir2.py (MOD_SETS=civ,face_hair,zz_heir2,zz_heir3).

The face is a low mask of hard planes with the drawing laid on it: brows, lids, nose shadow, cheek hollows and mouth are
flat strips projected on the mask, because the game's two tones alone leave a face blank. Everything that glows is its own
surface with one flat colour and a name starting `ember` (ember_eye, ember_crack), so the game can colour it by level.
Hair is a separate piece in slot `hair`, and the lower face is left clean, so haircuts and beards can be swapped later.
"""
import math as _fm
import random as _fr

_FV = Vector
CIV_HEX.update({"skin_shade": "#8F7767",    # the drawn shadow shapes of the face
                "eye_white": "#D9D4C8", "eye_iris": "#56636F",
                "ember_eye": "#FF6A1A", "ember_crack": "#FF6A1A"})


def _h3_build():
    for n in ("skin_heir", "skin_shade", "eye_white", "eye_iris", "ember_eye", "ember_crack", "shadow", "hair", "hair_dusk",
              "cloth_storm", "cloth_storm_b"):
        civ_mat(n)
    SKIN, SHADE, INKM = "skin_heir", "skin_shade", "shadow"

    def lerp_tab(tab, z):
        for a_, b_ in zip(tab, tab[1:]):
            if z <= b_[0]:
                k = _civ_cl((z - a_[0]) / (b_[0] - a_[0]))
                return [p + (q - p) * k for p, q in zip(a_[1:], b_[1:])]
        return list(tab[-1][1:])

    # ------------------------------------------------------------ the mask
    # z: half width, depth of the middle, half width of the front plane, how far that plane's edge sits back
    MASK = [(1.556, .052, .088, .018, .006), (1.566, .060, .104, .021, .005), (1.585, .069, .107, .029, .008), (1.606, .073, .104, .036, .011),
            (1.630, .074, .104, .043, .014), (1.656, .078, .107, .053, .015), (1.680, .078, .104, .054, .014), (1.694, .077, .099, .054, .010),
            (1.712, .077, .098, .055, .010), (1.722, .078, .108, .056, .016), (1.745, .077, .106, .054, .016), (1.764, .068, .090, .044, .014),
            (1.776, .052, .060, .032, .008)]
    BACK = (110, 145, 180)

    FULL = {1.556: (.004, 0, .003), 1.566: (.005, 0, .004), 1.585: (.005, .001, .005), 1.606: (.006, .003, .006), 1.630: (.007, .003, .007), 1.656: (.003, .001, .003)}

    def mask(jaw, chin, long_, full=0.0):
        """jaw: wider jaw (m); chin: further forward; long_: the chin this much lower; full: flesh on the cheeks and jaw."""
        rows = []
        # the filled-out faces bring their own burnt neck, over the shawl's throat, so no seam shows at the jaw
        for z, off in (((1.496, 0.006), (1.514, 0.024), (1.546, 0.024)) if full else ((1.520, 0.006), (1.546, 0.006))):                                    # the neck, on the body
            row = []
            for k in range(6):
                a_ = (0, 20, 42, 62, 80, 95)[k]
                d = _FV((_fm.sin(_fm.radians(a_)), -_fm.cos(_fm.radians(a_)), 0))
                hit, _, _, _ = BODY_BVH.ray_cast(_FV((0, 0, z)), d, 0.3)
                row.append((hit if hit is not None else d * 0.05 + _FV((0, 0, z))) + d * off)
            rows.append(row)
        for z, w, d, xc, dr in MASK:
            w, d, xc = (q + e * full for q, e in zip((w, d, xc), FULL.get(z, (0, 0, 0))))
            low = _civ_cl((1.640 - z) / 0.070)
            w, d, xc = w + jaw * low, d + chin * _civ_cl((1.615 - z) / 0.04), xc + jaw * 0.6 * low
            lift = _civ_cl((1.625 - z) / 0.060)                     # the jaw line climbs from the chin to the ear
            zz = z - long_ * _civ_cl((1.63 - z) / 0.07)
            row = []
            for x, y, up in ((0, -d, 0), (xc * 0.50, -d + dr * 0.25, 0.000), (xc, -d + dr, 0.003), (xc + (w - xc) * 0.62, -d * 0.60, 0.014),
                             (w, -0.028, 0.030), (w * 0.985, 0.010, 0.042)):
                row.append(_FV((x, y, zz + up * lift)))
            rows.append(row)
        V, F = [], []
        idx = []
        for r, row in enumerate(rows):
            ids = {}
            for k, p in enumerate(row):
                for sg in ((1,) if k == 0 else (1, -1)):
                    ids[k * sg] = len(V); V.append(_FV((p.x * sg, p.y, p.z)))
            z = row[0].z
            for a_ in BACK:
                for sg in ((1,) if a_ == 180 else (1, -1)):
                    d = _FV((_fm.sin(_fm.radians(a_)) * sg, -_fm.cos(_fm.radians(a_)), 0))
                    hit, _, _, _ = BODY_BVH.ray_cast(_FV((0, 0, z)), d, 0.3)
                    ids[(6 + BACK.index(a_)) * sg] = len(V); V.append((hit if hit is not None else d * 0.08 + _FV((0, 0, z))) + d * 0.005)
            ids[-8] = ids[8]
            idx.append(ids)
        for r in range(len(rows) - 1):
            for k in range(8):
                if k >= 6 and rows[r + 1][0].z > 1.66:               # the back of the skull is under the hair
                    continue
                for sg in (1, -1):
                    F.append((idx[r][k * sg], idx[r][(k + 1) * sg], idx[r + 1][(k + 1) * sg], idx[r + 1][k * sg]))
        hints = [_FV((c.x, c.y, 0.0)) for c in (sum((V[i] for i in f), _FV()) / 4 for f in F)]
        return V, F, hints

    def face(tag, jaw=0.0, chin=0.0, long_=0.0, eye=None, brow=None, mouth=None, lines_=(), hollow=1.0, cracks=(), full=0.0):
        V, F, H = mask(jaw, chin, long_, full)
        o = _civ_mk(f"h3_face_{tag}", V, F, ["skin_char" if full and (i < 48 or i % 16 >= 12 and i < 112) else SKIN for i in range(len(F))], hints=H)
        bvh = BVHTree.FromPolygons([v[:] for v in V], F)

        def on(x, z, out):
            loc, nrm, _, _ = bvh.ray_cast(_FV((x, -0.5, z)), _FV((0, 1, 0)))
            if loc is None:
                loc, nrm, _, _ = bvh.find_nearest(_FV((x, -0.10, z)))
            nrm = nrm if nrm.y < 0 else -nrm
            return loc + nrm * out

        fv, ff, fm, fh = [], [], [], []

        def curve(pts, n):
            """n+1 points along a polyline, evenly in x order of its own length."""
            L = [0.0]
            for a_, b_ in zip(pts, pts[1:]):
                L.append(L[-1] + _fm.hypot(b_[0] - a_[0], b_[1] - a_[1]))
            out = []
            for i in range(n + 1):
                t = L[-1] * i / n
                k = next(k for k in range(1, len(L)) if t <= L[k] + 1e-9)
                u = (t - L[k - 1]) / max(L[k] - L[k - 1], 1e-9)
                out.append((pts[k - 1][0] + (pts[k][0] - pts[k - 1][0]) * u, pts[k - 1][1] + (pts[k][1] - pts[k - 1][1]) * u))
            return out

        def strip(top, bot, mat, out, n=4):
            """A flat shape between two lines (x, z), laid on the mask."""
            i0 = len(fv)
            for (x0, z0), (x1, z1) in zip(curve(top, n), curve(bot, n)):
                fv.extend([on(x0, z0, out), on(x1, z1, out)])
            for i in range(n):
                ff.append((i0 + 2 * i, i0 + 2 * i + 1, i0 + 2 * i + 3, i0 + 2 * i + 2)); fm.append(mat); fh.append(_FV((0, -1, 0)))

        def stroke(pts, w, mat, out, n=4, taper=0.2):
            """A pen line: thick in the middle, thin at the ends."""
            c = curve(pts, n)
            top, bot = [], []
            for i, (x, z) in enumerate(c):
                a_, b_ = c[max(i - 1, 0)], c[min(i + 1, n)]
                tx, tz = b_[0] - a_[0], b_[1] - a_[1]
                l_ = max(_fm.hypot(tx, tz), 1e-9)
                ww = w / 2 * (taper + (1 - taper) * _fm.sin(_fm.pi * i / n))
                top.append((x - tz / l_ * ww, z + tx / l_ * ww)); bot.append((x + tz / l_ * ww, z - tx / l_ * ww))
            i0 = len(fv)
            for (x0, z0), (x1, z1) in zip(top, bot):
                fv.extend([on(x0, z0, out), on(x1, z1, out)])
            for i in range(n):
                ff.append((i0 + 2 * i, i0 + 2 * i + 1, i0 + 2 * i + 3, i0 + 2 * i + 2)); fm.append(mat); fh.append(_FV((0, -1, 0)))

        mir = lambda pts, sg: [(x * sg, z) for x, z in pts]

        def at(pts, x):
            for a_, b_ in zip(pts, pts[1:]):
                if x <= b_[0]:
                    return a_[1] + (b_[1] - a_[1]) * _civ_cl((x - a_[0]) / max(b_[0] - a_[0], 1e-9))
            return pts[-1][1]
        for sg in (1, -1):                                           # +1 his left: the ember eye
            up, lo = ([(x, z + d * k) for (x, z), k in zip(eye[q], (0.2, 1.0, 1.0, 0.4))] for q, d in (("up", 0.0024), ("lo", -0.0022)))
            # the socket's shadow, brow to lid and down beside the nose
            strip(mir([(0.009, brow["lo"][0][1])] + brow["lo"][1:], sg), mir([(0.011, up[0][1] - 0.006)] + up, sg), SHADE, 0.0016)
            strip(mir(up, sg), mir(lo, sg), INKM if sg > 0 else "eye_white", 0.0026)
            xi, r_ = eye["iris"][0], eye["iris"][1] * 1.12
            xs = (xi - r_, xi - r_ * 0.5, xi + r_ * 0.5, xi + r_)
            strip(mir([(x, at(up, x)) for x in xs], sg), mir([(x, at(lo, x) + (0.0016 if k in (0, 3) else 0.0)) for k, x in enumerate(xs)], sg),
                  "ember_eye" if sg > 0 else "eye_iris", 0.0036, 3)
            pw = r_ * (0.15 if sg > 0 else 0.40)                     # a slit in the ember eye, a round pupil in the other
            strip(mir([(xi - pw, at(up, xi) - 0.001), (xi + pw, at(up, xi) - 0.001)], sg), mir([(xi - pw, at(lo, xi) + 0.0016), (xi + pw, at(lo, xi) + 0.0016)], sg), INKM, 0.0044, 1)
            lid = [(x, z + eye["lid"] * k) for (x, z), k in zip(up, (0.4, 0.9, 1.0, 0.8))]
            strip(mir(lid + [(up[-1][0] + 0.007, up[-1][1] + 0.003)], sg), mir(up + [(up[-1][0] + 0.006, up[-1][1] + 0.0015)], sg), INKM, 0.0046, 5)
            stroke(mir([(lo[1][0], lo[1][1] - 0.0005), lo[2], (lo[3][0] + 0.002, lo[3][1])], sg), 0.0018, INKM, 0.0040, 3)
            if not full:
                stroke(mir([(lo[0][0] + 0.004, lo[0][1] - 0.008), (lo[1][0] + 0.006, lo[1][1] - 0.0085), (lo[2][0] + 0.004, lo[2][1] - 0.006)], sg), 0.0016, SHADE, 0.0022, 3)
            strip(mir(brow["hi"], sg), mir(brow["lo"], sg), "hair", 0.0060, 4)
            stroke(mir([(0.0055, 1.724), (0.0070, 1.738)], sg), 0.0020, INKM, 0.0035, 2)     # the frown
            # under the cheekbone: a long hard wedge, the far one from the key larger
            k = hollow * (1.0 if sg > 0 else 0.6)
            if full:                                                 # only a short accent under the bone
                strip(mir([(0.077, 1.682), (0.066, 1.672), (0.055, 1.662)], sg), mir([(0.0765, 1.681), (0.067, 1.672 - 0.012 * k), (0.0545, 1.6615)], sg), SHADE, 0.0030, 8)
            else:
                strip(mir([(0.073, 1.672), (0.056, 1.654), (0.033, 1.628)], sg), mir([(0.0725, 1.671), (0.062, 1.659 - 0.020 * k), (0.052, 1.654 - 0.030 * k), (0.0325, 1.627)], sg), SHADE, 0.0030, 8)
        # the nose: a lit plane, a drawn dark one, a dark underside
        up_ = 0.009 if full else 0.0                                 # the nose ends higher on the shorter face
        B, T = on(0, 1.712, 0.0), on(0, 1.652 + up_, 0.0) + _FV((0, -0.017, 0))
        L_, R_ = on(0.0130, 1.642 + up_, -0.001), on(-0.0130, 1.642 + up_, -0.001)
        Lm, Rm = on(0.0065, 1.690, 0.0), on(-0.0065, 1.690, 0.0)
        for tri, mt, h in (((B, Lm, T), SHADE, (1, -1, 0)), ((Lm, L_, T), SHADE, (1, -1, 0)), ((B, Rm, T), SKIN, (-1, -1, 0)), ((Rm, R_, T), SKIN, (-1, -1, 0)),
                           ((L_, R_, T), INKM, (0, -0.2, -1))):
            i0 = len(fv); fv.extend(p.copy() for p in tri); ff.append((i0, i0 + 1, i0 + 2)); fm.append(mt); fh.append(_FV(h))
        # the mouth, and the shadow under the lip
        up_ *= 1.4
        stroke([(x, z + up_) for x, z in mouth["line"]], mouth["w"], INKM, 0.0032, 6, 0.35)
        strip([(-0.011, 1.5965 + up_), (0.012, 1.5965 + up_)], [(-0.006, 1.5920 + up_), (0.008, 1.5915 + up_)], SHADE, 0.0018, 2)
        for pts, w in lines_:
            stroke(pts, w, INKM, 0.0030, 4)
        # cracks from the throat over the jaw on the ember eye's side
        for pts, w in cracks:
            fine = []
            for a_, b_ in zip(pts, pts[1:]):
                fine += [_FV(a_).lerp(_FV(b_), i / 2) for i in range(2)]
            fine.append(_FV(pts[-1]))
            i0, n = len(fv), len(fine)
            for i, p in enumerate(fine):
                loc, nrm, _, _ = bvh.find_nearest(p)
                nrm = nrm if nrm.dot(_FV((loc.x, loc.y, 0))) > 0 else -nrm
                t = fine[min(i + 1, n - 1)] - fine[max(i - 1, 0)]
                s = t.cross(nrm).normalized()
                ww = w / 2 * (1.0 - 0.85 * i / (n - 1))
                for q in (loc + s * ww, loc - s * ww):
                    l2, n2, _, _ = bvh.find_nearest(q)
                    n2 = n2 if n2.dot(_FV((l2.x, l2.y, 0))) > 0 else -n2
                    fv.append(l2 + n2 * 0.0038)
            for i in range(n - 1):
                ff.append((i0 + 2 * i, i0 + 2 * i + 1, i0 + 2 * i + 3, i0 + 2 * i + 2)); fm.append("ember_crack")
                fh.append(_FV((fv[i0 + 2 * i].x, fv[i0 + 2 * i].y, 0)))
        # ears: two planes and a drawn fold
        for sg in (1, -1):
            e = [(.074, .004, 1.712), (.092, .026, 1.722), (.090, .030, 1.690), (.076, .008, 1.658), (.076, .030, 1.690)]
            i0 = len(fv); fv.extend(_FV((x * sg, y, z)) for x, y, z in e)
            for f, mt, h in (((0, 1, 2, 3), SKIN, (sg, -1.0, 0)), ((0, 1, 2, 3), SHADE, (-sg * 0.3, 1.0, 0))):
                if mt == SHADE:
                    i1 = len(fv); fv.extend(fv[i0 + k] + _FV((0, 0.003, 0)) for k in f); f = range(4)
                else:
                    i1 = i0
                ff.append(tuple(i1 + k for k in f)); fm.append(mt); fh.append(_FV(h))
            i0 = len(fv); fv.extend(_FV((x * sg, y - 0.002, z)) for x, y, z in ((.080, .010, 1.706), (.087, .020, 1.712), (.085, .021, 1.690), (.079, .010, 1.680)))
            ff.append((i0, i0 + 1, i0 + 2, i0 + 3)); fm.append(INKM); fh.append(_FV((sg, -1.0, 0)))
        feat = _civ_mk(f"h3_feat_{tag}", fv, ff, fm, hints=fh)
        _civ_rigid(feat, "head")
        # the neck rings follow the body, the rest the head; crack points on the neck do the same
        for ob in (o, feat):
            for v in ob.data.vertices:
                s = _civ_cl((v.co.z - 1.530) / 0.030)
                if s < 1.0:
                    bw = ns["body_weights"](v.co); bw = bw / max(float(bw.sum()), 1e-6)
                    for j in np.nonzero(bw > 1e-3)[0]:
                        ob.vertex_groups[GN[j]].add([v.index], (1 - s) * float(bw[j]) + (s if GN[j] == "head" else 0.0), "REPLACE")
                    if "head" not in [GN[j] for j in np.nonzero(bw > 1e-3)[0]]:
                        ob.vertex_groups["head"].add([v.index], s, "REPLACE")
                elif ob is o:
                    ob.vertex_groups["head"].add([v.index], 1.0, "REPLACE")
        return [o, feat]

    CR = [([(0.022, -0.06, 1.525), (0.030, -0.07, 1.545), (0.036, -0.085, 1.566), (0.047, -0.085, 1.584), (0.044, -0.09, 1.604), (0.056, -0.08, 1.624), (0.053, -0.09, 1.648)], 0.0085),
          ([(0.036, -0.085, 1.566), (0.024, -0.10, 1.580), (0.027, -0.10, 1.594)], 0.0055),
          ([(0.047, -0.085, 1.584), (0.062, -0.06, 1.594), (0.066, -0.05, 1.616), (0.073, -0.04, 1.630)], 0.0065),
          ([(0.056, -0.04, 1.525), (0.050, -0.05, 1.550), (0.060, -0.055, 1.575), (0.062, -0.06, 1.594)], 0.0065),
          ([(-0.012, -0.06, 1.525), (-0.004, -0.07, 1.545), (-0.010, -0.095, 1.562), (-0.004, -0.11, 1.574)], 0.0060)]
    out = {}
    # A: the cold stare. Level slits under low straight brows.
    out["a"] = face("a", jaw=0.003, eye={"up": [(.016, 1.6985), (.028, 1.7065), (.044, 1.7090), (.058, 1.7085)], "lo": [(.016, 1.6965), (.028, 1.6950), (.044, 1.6970), (.057, 1.7050)],
                                         "iris": (.036, .0074), "lid": .0042},
                    brow={"lo": [(.008, 1.7110), (.026, 1.7150), (.046, 1.7200), (.066, 1.7240)], "hi": [(.009, 1.7215), (.026, 1.7270), (.046, 1.7310), (.067, 1.7265)]},
                    mouth={"line": [(-.022, 1.6035), (-.010, 1.6062), (.010, 1.6062), (.022, 1.6030)], "w": .0034}, cracks=CR)
    # B: the hard one. Broad jaw, thick brows pressed down on the eyes, lines beside the mouth.
    out["b"] = face("b", jaw=0.009, chin=0.005, hollow=1.35,
                    eye={"up": [(.017, 1.6950), (.029, 1.7030), (.043, 1.7070), (.057, 1.7075)], "lo": [(.017, 1.6935), (.029, 1.6930), (.043, 1.6955), (.056, 1.7035)], "iris": (.036, .0072), "lid": .0050},
                    brow={"lo": [(.005, 1.7050), (.024, 1.7095), (.046, 1.7175), (.068, 1.7235)], "hi": [(.006, 1.7205), (.024, 1.7265), (.046, 1.7335), (.070, 1.7275)]},
                    mouth={"line": [(-.025, 1.6010), (-.012, 1.6055), (.010, 1.6060), (.024, 1.6025)], "w": .0040},
                    lines_=[([(sg * .021, 1.638), (sg * .030, 1.622), (sg * .031, 1.608)], .0022) for sg in (1, -1)], cracks=CR)
    # C: the blade. Longer, sharper chin, eyes swept up, thin steep brows.
    out["c"] = face("c", jaw=-0.004, chin=0.003, long_=0.007, hollow=1.15,
                    eye={"up": [(.015, 1.6955), (.028, 1.7060), (.043, 1.7125), (.060, 1.7155)], "lo": [(.015, 1.6930), (.028, 1.6945), (.044, 1.6990), (.058, 1.7110)], "iris": (.036, .0078), "lid": .0038},
                    brow={"lo": [(.008, 1.7100), (.026, 1.7190), (.046, 1.7290), (.068, 1.7350)], "hi": [(.009, 1.7180), (.026, 1.7275), (.046, 1.7365), (.070, 1.7375)]},
                    mouth={"line": [(-.019, 1.6040), (-.006, 1.6058), (.010, 1.6052), (.022, 1.6015)], "w": .0030}, cracks=CR)

    # D: B filled out: full cheeks, a shorter face, the same broad jaw and heavy brows.
    CR2 = [([(0.013, -0.06, 1.500), (0.020, -0.07, 1.520), (0.017, -0.07, 1.540), (0.030, -0.085, 1.562), (0.030, -0.095, 1.578), (0.045, -0.09, 1.596), (0.042, -0.09, 1.614), (0.056, -0.08, 1.634), (0.053, -0.09, 1.652)], 0.0085),
           ([(0.030, -0.095, 1.578), (0.020, -0.10, 1.590), (0.023, -0.10, 1.602)], 0.0055),
           ([(0.045, -0.09, 1.596), (0.062, -0.07, 1.606), (0.067, -0.06, 1.626), (0.075, -0.05, 1.642)], 0.0065),
           ([(0.020, -0.07, 1.520), (0.042, -0.05, 1.534), (0.046, -0.05, 1.556), (0.060, -0.06, 1.578), (0.062, -0.07, 1.606)], 0.0060),
           ([(0.017, -0.07, 1.540), (-0.004, -0.07, 1.550), (-0.008, -0.09, 1.570), (-0.002, -0.11, 1.584)], 0.0055)]
    brow_b = {"lo": [(.005, 1.7050), (.024, 1.7095), (.046, 1.7175), (.068, 1.7235)], "hi": [(.006, 1.7205), (.024, 1.7265), (.046, 1.7335), (.070, 1.7275)]}
    out["d"] = face("d", jaw=0.008, chin=0.005, long_=-0.016, full=1.0, hollow=1.0,
                    eye={"up": [(.017, 1.6950), (.029, 1.7030), (.043, 1.7070), (.057, 1.7075)], "lo": [(.017, 1.6935), (.029, 1.6925), (.043, 1.6950), (.056, 1.7035)], "iris": (.036, .0074), "lid": .0050},
                    brow=brow_b, mouth={"line": [(-.025, 1.6020), (-.012, 1.6055), (.010, 1.6060), (.024, 1.6030)], "w": .0040}, cracks=CR2)
    # E: fuller still, squarer and a little younger: bigger eyes, brows a touch lighter.
    out["e"] = face("e", jaw=0.011, chin=0.004, long_=-0.022, full=1.45, hollow=0.7,
                    eye={"up": [(.016, 1.6950), (.028, 1.7045), (.043, 1.7085), (.058, 1.7080)], "lo": [(.016, 1.6930), (.028, 1.6905), (.043, 1.6930), (.057, 1.7025)], "iris": (.036, .0082), "lid": .0048},
                    brow={"lo": [(.007, 1.7080), (.025, 1.7125), (.046, 1.7200), (.066, 1.7250)], "hi": [(.008, 1.7200), (.025, 1.7265), (.046, 1.7325), (.068, 1.7280)]},
                    mouth={"line": [(-.023, 1.6035), (-.010, 1.6058), (.010, 1.6062), (.024, 1.6045)], "w": .0038}, cracks=CR2)

    # ------------------------------------------------------------ short wild hair: a cap under thrown spikes
    def hair():
        rng = _fr.Random(12)
        C = _FV((0, 0.004, 1.690))
        V, F, M, H = [], [], [], []

        def scalp(az, el, off):
            d = _FV((_fm.sin(_fm.radians(az)) * _fm.cos(_fm.radians(el)), -_fm.cos(_fm.radians(az)) * _fm.cos(_fm.radians(el)), _fm.sin(_fm.radians(el))))
            hit, _, _, dist = BODY_BVH.ray_cast(C, d, 0.3)
            return C + d * ((dist if hit is not None else 0.095) + off), d
        # cap: down to the hairline (high in front, to the nape behind)
        line = lambda az: 42 if abs(az) < 50 else (42 - (abs(az) - 50) * 0.95 if abs(az) < 92 else (2 - (abs(az) - 92) * 0.45))
        azs = [-180 + 22.5 * k for k in range(16)]
        rings = []
        for t in (1.0, 0.66, 0.33):
            row = []
            for az in azs:
                e = line(az); p, _ = scalp(az, 90 - (90 - e) * t, 0.018 if abs(az) < 80 else 0.013)
                row.append(len(V)); V.append(p)
            rings.append(row)
        top = len(V); V.append(scalp(0, 90, 0.014)[0])
        for a_, b_ in zip(rings, rings[1:]):
            for k in range(16):
                F.append((a_[k], a_[(k + 1) % 16], b_[(k + 1) % 16], b_[k])); M.append("hair_dusk")
        for k in range(16):
            F.append((rings[-1][k], rings[-1][(k + 1) % 16], top)); M.append("hair_dusk")
        for f in F:
            H.append(sum((V[i] for i in f), _FV()) / len(f) - C)

        def spike(az, el, flow, ln, w, mat, bend=0.35, lift=0.012):
            """A lock: three-sided, ridge outward, from the scalp along `flow`, curling down its length."""
            p, d = scalp(az, el, lift)
            fl = _FV(flow).normalized()
            s = fl.cross(d).normalized()
            ln = ln * 1.28
            i0 = len(V)
            at_ = lambda t: p + fl * ln * t + d * (0.012 + ln * 0.10 * t) * min(1.0, 2.5 * max(t, 0.0)) + _FV((0, 0, -ln * bend * 0.5 * max(t, 0.0) ** 2))
            for t, ww, h in ((-0.20, w * 0.80, 0.010), (0.28, w, 0.017), (0.64, w * 0.60, 0.011)):
                c = at_(t)
                V.extend([c - s * ww / 2 - d * 0.007, c + d * h, c + s * ww / 2 - d * 0.007])
            V.append(at_(1.0)); tip = V[-1]
            for f in ((0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5), (3, 4, 7, 6), (4, 5, 8, 7), (5, 3, 6, 8), (6, 7, 9), (7, 8, 9), (8, 6, 9)):
                F.append(tuple(i0 + k for k in f)); M.append(mat)
                q = sum((V[i0 + k] for k in f), _FV()) / len(f)
                t = _civ_cl((q - p).dot(fl) / ln, -0.1, 0.95)
                H.append(q - (at_(t) + d * 0.001))
        D, I = "hair_dusk", "hair"
        # crown and back: thrown up and back
        for az, el, fl, ln, w, m in ((0, 78, (0.25, 0.75, 0.65), .085, .050, D), (-40, 66, (-0.55, 0.45, 0.70), .080, .048, D), (40, 64, (0.65, 0.40, 0.62), .085, .048, D),
                                     (-100, 58, (-0.85, 0.35, 0.40), .080, .048, I), (100, 56, (0.88, 0.35, 0.36), .078, .048, D), (180, 66, (0.10, 0.95, 0.35), .095, .052, D),
                                     (-140, 52, (-0.55, 0.80, 0.22), .090, .050, D), (140, 50, (0.60, 0.80, 0.20), .092, .050, I), (180, 34, (-0.10, 1.0, 0.0), .085, .052, I),
                                     (-150, 24, (-0.45, 0.85, -0.30), .080, .048, D), (150, 22, (0.45, 0.85, -0.32), .080, .048, D), (180, 8, (0.05, 0.75, -0.65), .075, .048, D),
                                     (-125, 10, (-0.50, 0.60, -0.62), .068, .042, I), (125, 8, (0.52, 0.60, -0.62), .068, .042, D), (-160, -12, (-0.20, 0.55, -0.80), .060, .040, D),
                                     (160, -12, (0.20, 0.55, -0.80), .060, .040, I)):
            spike(az, el, fl, ln, w, m)
        # sides: over the ears, pointing back and down
        for sg in (1, -1):
            spike(sg * 82, 34, (sg * 0.55, 0.30, -0.75), .066, .042, D)
            spike(sg * 98, 22, (sg * 0.45, 0.60, -0.62), .064, .040, I if sg > 0 else D)
            spike(sg * 70, 22, (sg * 0.16, 0.05, -1.0), .050, .022, D, bend=0.0)                 # a point before the ear
        # the fringe: broken points off the forehead, both eyes clear
        for az, el, fl, ln, w, m in ((-46, 46, (-0.62, -0.30, -0.45), .054, .036, D), (-24, 45, (-0.40, -0.42, -0.62), .050, .036, D), (-4, 45, (-0.12, -0.42, -0.80), .058, .032, D),
                                     (16, 46, (0.42, -0.48, -0.55), .052, .036, I), (36, 46, (0.62, -0.36, -0.45), .058, .038, D), (56, 42, (0.75, -0.15, -0.50), .056, .036, D)):
            spike(az, el, fl, ln, w, m, bend=0.15, lift=0.016)
        for az, el, fl, ln, w, m in ((-34, 54, (-0.52, -0.46, -0.10), .058, .044, D), (4, 54, (0.10, -0.62, -0.20), .054, .042, I), (44, 53, (0.62, -0.40, 0.0), .058, .044, D),
                                     (-64, 48, (-0.75, -0.10, -0.25), .058, .044, I), (68, 50, (0.80, 0.05, -0.15), .060, .044, D)):
            spike(az, el, fl, ln, w, m, bend=0.5, lift=0.014)
        # and a few thrown forward over it from the crown
        for az, el, fl, ln, w, m in ((-18, 62, (-0.50, -0.45, 0.42), .066, .044, D), (22, 60, (0.48, -0.50, 0.40), .070, .044, D)):
            spike(az, el, fl, ln, w, m, bend=0.8)
        o = _civ_mk("h3_hair_wild", V, F, M, hints=H)
        return [_civ_rigid(o, "head")]

    # ------------------------------------------------------------ the hood, pushed back: a heap of cloth round the nape
    def hood_back():
        rng = _fr.Random(5)
        n = 22
        prof = ((.086, 1.548), (.096, 1.596), (.118, 1.612), (.148, 1.592), (.168, 1.545), (.160, 1.490), (.138, 1.462))
        rows = []
        for j, (r, z) in enumerate(prof):
            row = []
            for k in range(n + 1):
                th = 62 + (360 - 124) * k / n                        # open in front
                a_ = _fm.radians(th)
                bk = max(0.0, -_fm.cos(a_))
                end = _civ_cl(min(k, n - k) / 4.0)                   # thins into the shawl at both ends
                fold = (0.009 if k % 2 else -0.007) * (1 if j in (2, 3, 4) else 0.4) * end
                rr = .082 + (r - .082) * (0.45 + 0.55 * end) * (1 + 0.22 * bk * (j >= 3)) + fold
                zz = z - 0.045 * (1 - bk) ** 1.5 - 0.020 * (1 - end) + (0.5 * fold if j in (1, 2) else 0) - (0.030 * bk ** 3 if j >= 5 else 0)
                row.append(_FV((_fm.sin(a_) * rr * 1.12, -_fm.cos(a_) * rr + 0.020, zz)))
            rows.append(row)
        for j in range(3, len(rows)):                                # clear of the shoulders
            for k in range(n + 1):
                loc, nrm, _, _ = BODY_BVH.find_nearest(rows[j][k])
                if (rows[j][k] - loc).dot(nrm) < 0.052:
                    rows[j][k] = loc + nrm * 0.052
        V = [p for row in rows for p in row]
        F, M, H = [], [], []
        for j in range(len(rows) - 1):
            for k in range(n):
                f = (j * (n + 1) + k, j * (n + 1) + k + 1, (j + 1) * (n + 1) + k + 1, (j + 1) * (n + 1) + k)
                F.append(f); M.append("shadow" if j == 0 else ("cloth_storm" if k % 2 else "cloth_storm_b"))
                c = sum((V[i] for i in f), _FV()) / 4
                rad = _FV((c.x, c.y - 0.020, 0)).normalized()
                H.append(-rad if j == 0 else c - (_FV((0, 0.020, 1.535)) + rad * 0.115))
        # drawn folds: down the valleys of the heap
        for k, j0, j1, w in ((5, 2, 5, .007), (9, 1, 4, .008), (13, 2, 6, .008), (17, 2, 5, .007)):
            i0, m = len(V), j1 - j0 + 1
            for i in range(m):
                p, q = rows[j0 + i][k], rows[j0 + i][k + 1]
                rad = _FV((p.x, p.y - 0.020, 0)).normalized()
                o_ = (p - (_FV((0, 0.020, 1.535)) + rad * 0.115)).normalized() * 0.004
                V += [p + o_, p.lerp(q, min(0.8, w * _fm.sin(_fm.pi * (i + 0.2) / (m - 0.6)) / max((q - p).length, 1e-6))) + o_]
            for i in range(m - 1):
                F.append((i0 + 2 * i, i0 + 2 * i + 1, i0 + 2 * i + 3, i0 + 2 * i + 2)); M.append("shadow")
                H.append(V[i0 + 2 * i] - _FV((0, 0.020, 1.50)))
        o = _civ_mk("h3_hood_back", V, F, M, hints=H)
        return [_civ_rigid(o, "chest")]

    def reg(fname, slot, layer, objs, hides):
        PIECES.append((fname, slot, layer, [o.name for o in objs], hides, {}))
        log(f"heir3 {fname}: {sum(tri_count(o) for o in objs)} tris")
        return fname
    hr, hd = reg("hair_heir_wild", "hair", "cloak", hair(), ["head_top"]), reg("head_heir_hood_back", "head", "cloak", hood_back(), [])
    rest = [p for p in OUTFITS["heir2"]["pieces"] if p not in ("head_heir_hood_open", "head_heir_face", "hair_heir_long")]
    for t in "abcde":
        fc = reg(f"head_heir_face_{t}", "face", "underclothes", out[t], ["face_upper", "face_lower"])
        OUTFITS[f"heir3_{t}"] = {"pieces": [hd, fc, hr] + rest, "default_build": dict(OUTFITS["heir2"]["default_build"])}


_h3_build()
