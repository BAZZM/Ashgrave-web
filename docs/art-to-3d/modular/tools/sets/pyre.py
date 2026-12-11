"""Outfit set `pyre` (docs/art-to-3d/inputs4/foe_pyre_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a burnt-out crusader. Dark slate-iron plate head to foot: a round bucket helm with a lighter grey crown, a
black visor slit and one ember eye glowing at its centre; a gorget; a cuirass with ember light leaking through the rib
seams, crossed on the chest by two white cloth straps; a big layered pauldron on the left, a smaller one wrapped in
white cloth on the right; arm plates with ember glowing at the elbows, gauntlets with flared grey cuffs; dark greaves
with knee cops, sabatons with grey ankle rims. A leather belt with pouches; a white tabard hanging in front to the
shins with a black cross, long torn white flaps on the left hip, shorter on the right and behind.

Pieces (all objects prefixed pyre_):
  head_pyre_helm            armour        bucket helm, crown, visor slit, breath vent, ember eye   (hides hair)
  neck_pyre_gorget          armour        gorget
  torso_pyre_cuirass        armour        cuirass with ember seams, white cross straps, belt, pouches
  shoulder_l_pyre_pauldron  armour        large cap + two lames
  shoulder_r_pyre_pauldron  armour        smaller cap, white cloth on top, two lames
  arms_pyre_braces          armour        rerebraces + vambraces, ember elbows, grey gauntlet cuffs
  hands_pyre_gauntlets      underclothes  gauntlets
  legs_pyre_greaves         armour        greaves + rigid knee cops
  feet_pyre_sabatons        armour        sabatons + grey ankle rims
  skirt_pyre_tabard         cloak         hip-wide tabard (outer columns on each thigh, centre blends), l/r/back flaps (chains)
"""


def _pyre_build():
    import math
    import random

    import bmesh
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    T = "pyre_"
    rng = random.Random(4472)
    lin, wrap_out, new_obj, body_weights = ns["lin"], ns["wrap_out"], ns["new_obj"], ns["body_weights"]
    D = math.radians

    def mat(n, hexc):
        m = bpy.data.materials.get(n)
        if m is None:
            m = bpy.data.materials.new(n)
            m.diffuse_color = lin(hexc)
            m.use_nodes = True
            b = m.node_tree.nodes.get("Principled BSDF")
            if b:
                b.inputs["Base Color"].default_value = lin(hexc)
                b.inputs["Roughness"].default_value = 0.9
        MAT[n] = m
        if n not in MNAMES:
            MNAMES.append(n)

    mat("iron_pyre", "#414856")      # the dark slate plate (dark band)
    mat("iron_grey", "#8E949E")      # the helm's crown, cuffs and ankle rims (mid grey band)
    mat("cloth_linen", "#ECEBE6")    # tabard and cross straps (as the thrall's tunic)
    mat("leather_brown", "#5A4A3C")  # pouches (as the wight's belt)

    cl = lambda x: float(np.clip(x, 0.0, 1.0))

    def faces(regions, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regions and pred(i)]

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = False
        return o

    def mk(name, verts, fs, mats):
        bm_ = bmesh.new()
        vs = [bm_.verts.new(Vector(v)) for v in verts]
        for f, m in zip(fs, mats):
            bf = bm_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(m)
        me = bpy.data.meshes.new(name)
        bm_.to_mesh(me)
        bm_.free()
        for m in MNAMES:
            me.materials.append(MAT[m])
        return new_obj(name, me)

    def front(x, z):
        loc, _, _, _ = BODY_BVH.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)))
        return loc

    def skin_weigh(o):
        for vi, v in enumerate(o.data.vertices):
            w = body_weights(v.co)
            for j in np.nonzero(w > 2e-3)[0]:
                o.vertex_groups[GN[j]].add([vi], float(w[j]), "REPLACE")
        return o

    def set_weights(o, final):
        s_ = sum(final.values())
        for k, w in final.items():
            w = w / np.maximum(s_, 1e-9)
            g = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
            for vi in np.nonzero(w > 0.003)[0]:
                g.add([int(vi)], float(w[vi]), "REPLACE")

    def reclear(o, d, iters=6):
        for _ in range(iters):
            moved = 0
            for v in o.data.vertices:
                loc, nrm, _, _ = BODY_BVH.find_nearest(v.co)
                if (v.co - loc).dot(nrm) < d - 1e-5:
                    v.co = loc + nrm * d
                    moved += 1
            if not moved:
                break
        o.data.update()
        return o

    def weld(o, d=1e-5):
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=d)
        bm_.to_mesh(o.data); bm_.free()

    def strip(name, path, width, off, m, closed=False):
        path = [(p_, nr) for p_, nr in path if p_ is not None]
        n = len(path)
        rows = [[], []]
        for k, (p_, nr) in enumerate(path):
            a_ = path[(k + 1) % n if closed else min(k + 1, n - 1)][0]
            b_ = path[(k - 1) % n if closed else max(k - 1, 0)][0]
            side = (a_ - b_).cross(nr).normalized()
            for r, sg in enumerate((-1, 1)):
                q = p_ + nr * off + side * sg * width / 2
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < off * 0.8:
                    q = loc + nrm * off * 0.8
                rows[r].append(q)
        if closed:
            rows = [r_ + [r_[0].copy()] for r_ in rows]
        o = grid_obj(name, rows, lambda r, c: m)
        if closed:
            weld(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return skin_weigh(o)

    def limb_pt(a, b, t, ang):
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        v = d.cross(u)
        c_ = a + (b - a) * t
        r = u * math.cos(ang) + v * math.sin(ang)
        loc, _, _, _ = BODY_BVH.ray_cast(c_ + r * 0.10, -r)
        return (loc if loc is not None else c_ + r * 0.04), r

    def ring(name, a, b, t, width, off, m, n=12):
        return strip(name, [limb_pt(a, b, t, 2 * math.pi * k / n) for k in range(n)], width, off, m, closed=True)

    def disc(name, c_, axis, R, H, m_side, m_cap, bone, n=10):
        """A short cylinder (lens, lamp) centred at c_, along axis."""
        axis = axis.normalized()
        u = axis.orthogonal().normalized()
        w = axis.cross(u)
        vs = [c_ - axis * H / 2]
        vs += [c_ - axis * H / 2 + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * R
               for k in range(n)]
        vs += [c_ + axis * H / 2 + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * R
               for k in range(n)]
        vs.append(c_ + axis * H / 2)
        fs, ms = [], []
        for k in range(n):
            k1 = (k + 1) % n
            fs += [(0, 1 + k1, 1 + k), (1 + k, 1 + k1, 1 + n + k1, 1 + n + k), (2 * n + 1, 1 + n + k, 1 + n + k1)]
            ms += [m_side, m_side, m_cap]
        o = mk(name, vs, fs, ms)
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(o.data); bm_.free()
        return rigid(o, bone)

    def box(name, c_, hx, hy, hz, m, bone):
        vs = [c_ + Vector((sx * hx, sy * hy, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return rigid(mk(name, vs, fs, [m] * 6), bone)

    # ------------------------------------------------------------ head: great helm, crown, visor slit, ember eye
    hy = float(BV["head"].y)

    def helm_push(co, s_):
        x, y, z = co
        dx, dy = x, y - hy
        r = math.hypot(dx, dy)
        if 1.585 < z < 1.80 and r > 1e-4:  # a round bucket, not the face's relief
            k = max(r, 0.116 * (1.0 if z > 1.62 else 0.92 + 0.08 * (z - 1.585) / 0.035)) / r
            co.x, co.y = dx * k, hy + dy * k
        if z > 1.80:
            co.z = 1.80 + (z - 1.80) * 0.6
        return co

    def helm_mat(fi):
        return "iron_grey" if FC[fi][2] > 1.765 else "iron_pyre"

    helm = shell(T + "helm", faces(("head_top", "face_upper", "face_lower")), 0.030, helm_mat, rigid="head",
                 push=helm_push, smooth=3, clear=0.026)
    hbvh = BVHTree.FromPolygons([v.co.copy() for v in helm.data.vertices], [p_.vertices[:] for p_ in helm.data.polygons])

    def on_helm(x, z, out):
        loc, _, _, _ = hbvh.ray_cast(Vector((x, hy - 0.5, z)), Vector((0, 1, 0)))
        return loc + Vector((0, -out, 0))

    xs = [-0.075 + 0.150 * k / 10 for k in range(11)]
    slit = rigid(grid_obj(T + "visor", [[on_helm(x, z, 0.003) for x in xs] for z in (1.698, 1.722)],
                          lambda r, c: "shadow"), "head")
    vents = rigid(grid_obj(T + "vents", [[on_helm(x, z, 0.003) for x in (-0.006, 0.006)] for z in (1.60, 1.69)],
                           lambda r, c: "shadow"), "head")
    ec = on_helm(0.0, 1.710, 0.006)
    eye = rigid(mk(T + "eye", [ec + Vector((-0.009, 0, 0)), ec + Vector((0, 0, 0.008)), ec + Vector((0.009, 0, 0)),
                               ec + Vector((0, 0, -0.008))], [(3, 2, 1, 0)], ["ember"]), "head")
    gorget = shell(T + "gorget", faces(("neck",)), 0.042, "iron_pyre", smooth=3, clear=0.034)

    # ------------------------------------------------------------ torso: cuirass, ember seams, white cross straps
    def cuir_mat(fi):
        x, y, z = FC[fi]
        if y < -0.02 and 1.07 < z < 1.17 and 0.055 < abs(x) < 0.125 and int(z * 36) % 2 == 0:
            return "ember"
        return "iron_pyre"

    cuirass = reclear(shell(T + "cuirass", faces(("torso",), lambda i: FC[i][2] > 0.97), 0.034, cuir_mat, smooth=6,
                            clear=0.030), 0.030)
    yc = float(BV["spine"].y)

    def strap_path(x0, z0, x1, z1, n=16):
        side = []
        for fr in (True, False):
            pts = []
            for k in range(n + 1):
                t = k / n
                x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
                a_ = (math.pi / 2) * min(1.0, t / 0.2)
                d = Vector((0.0, (-1 if fr else 1) * math.sin(a_), math.cos(a_)))
                tgt = Vector((x, yc, z))
                hit, nrm, _, _ = BODY_BVH.ray_cast(tgt + d * 0.6, -d)
                pts.append((hit, nrm))
            side.append(pts)
        return list(reversed(side[1]))[:-1] + side[0]

    cross = [strip(T + f"cross{k}", strap_path(sg * 0.125, 1.47, -sg * 0.115, 1.19), 0.050, 0.050, "cloth_linen")
             for k, sg in enumerate((1, -1))]
    belt = shell(T + "belt", faces(("torso", "legs"), lambda i: FDOM[i] in ("hips", "spine") and
                                   0.975 < FC[i][2] < 1.04), 0.050, "leather", smooth=2, clear=0.044)
    pouches = []
    for k, (x, w) in enumerate(((0.115, 0.030), (0.165, 0.024), (-0.120, 0.030), (-0.165, 0.024))):
        p_ = wrap_out(Vector((x, yc - 0.12, 0.985)), 0.080)
        pouches.append(box(T + f"pouch{k}", p_, w, 0.018, 0.034, "leather_brown", "hips"))

    # ------------------------------------------------------------ shoulders: big layered left pauldron, smaller right
    def clear_pt(q, d, it=8):
        for _ in range(it):
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) >= d:
                break
            q = loc + nrm * d
        return q

    def pauldron(s_, R, cap_mat, nl=2):
        """A dome over the shoulder joint (rows from the arm side up over the top toward the neck, columns from front
        to back) and `nl` lames hanging below it round the arm; all rigid on the upper arm."""
        J = BV[f"upperarm.{s_}"] + Vector((0, 0, 0.012))
        sg = 1 if s_ == "l" else -1
        X, Y, Z = Vector((sg, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

        def pt(phi, a, r):  # phi from the arm's axis (0 = out along the arm), a round it (0 = up, - = front)
            d = X * math.cos(D(phi)) + (Z * math.cos(D(a)) + Y * math.sin(D(a))) * math.sin(D(phi))
            return J + d * r

        objs = []
        rows = [[clear_pt(pt(phi, a, R), 0.030) for a in np.linspace(-lim, lim, 11)]
                for phi, lim in ((58, 80), (78, 96), (98, 104), (116, 100))]
        if sg < 0:
            rows = [list(reversed(r)) for r in rows]
        cap = grid_obj(T + f"pauldron_{s_}", rows, lambda r, c: cap_mat if (r == 1 or (r == 2 and cap_mat == "cloth_linen")) and 2 <= c <= 8 else "iron_pyre")
        objs.append(cap)
        for k in range(nl):  # lames down the arm, each tucked under the one above
            x0, x1 = 0.035 + 0.040 * k, 0.085 + 0.040 * k
            rr = R * (0.92 - 0.06 * k)
            rows = [[clear_pt(J + X * x + (Z * math.cos(D(a)) + Y * math.sin(D(a))) * rr, 0.026)
                     for a in np.linspace(-112, 112, 11)] for x in (x0, x1)]
            if sg < 0:
                rows = [list(reversed(r)) for r in rows]
            objs.append(grid_obj(T + f"lame{k}_{s_}", rows, lambda r, c: "iron_pyre"))
        for o in objs:
            rigid(o, f"upperarm.{s_}")
            for p_ in o.data.polygons:
                p_.use_smooth = True
        return objs

    paul_l = pauldron("l", 0.150, "iron_grey", nl=2)
    paul_r = pauldron("r", 0.125, "cloth_linen", nl=1)

    # ------------------------------------------------------------ arms: rerebraces, vambraces, ember at the elbows
    def arm_off(s_):
        x = abs(P[s_][0])
        return 0.020 + 0.012 * cl((x - abs(BV["lowerarm.l"].x) - 0.02) / 0.04)

    def arm_mat(fi):
        x, y, z = FC[fi]
        s_ = "l" if x > 0 else "r"
        if (Vector(FC[fi]) - BV[f"lowerarm.{s_}"]).length < 0.034 and z > BV[f"lowerarm.{s_}"].z - 0.01:
            return "ember"
        return "iron_pyre"

    arms = reclear(shell(T + "arms", faces(("upper_arms", "forearms")), arm_off, arm_mat, smooth=3, clear=0.018),
                   0.018)
    hands = shell(T + "gauntlets", faces(("hands",)), 0.009, "iron_pyre", clear=0.007)
    decimate(hands, 480)
    reclear(hands, 0.007)
    cuffs = [ring(T + f"cuff.{s_}", BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"], 0.90, 0.045, 0.046, "iron_grey", n=14)
             for s_ in "lr"]

    # ------------------------------------------------------------ legs: dark greaves with knee cops; sabatons
    legs = reclear(shell(T + "greaves", faces(("legs",)), 0.024, "iron_pyre", smooth=2, clear=0.020), 0.020)
    knees = []
    for s_ in "lr":
        K = BV[f"lowerleg.{s_}"]
        fs = [i for i in range(nF) if REGION[i] == "legs" and (Vector(FC[i]) - K).length < 0.075 and FC[i][1] < K.y]
        knees.append(shell(T + f"knee.{s_}", fs, 0.040, "iron_pyre", rigid=f"lowerleg.{s_}", smooth=2, clear=0.034))
    feet = reclear(shell(T + "sabatons", faces(("feet",)), 0.024, "iron_pyre", smooth=1, clear=0.020), 0.020)
    ankles = [ring(T + f"ankle.{s_}", BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"], 0.86, 0.030, 0.034, "iron_grey", n=14)
              for s_ in "lr"]

    # ------------------------------------------------------------ tabard: white front with a black cross, side flaps
    HC = Vector((0.0, float(BV["hips"].y), 0.0))

    def hang(name, a0, a1, z0, hem_fn, mat_fn, chain, leg_share, off0=0.044, bloom=0.08, nrow=10, notch=(0,),
             leg_side=None, cols=None, jit=0.0, flat=False, low=0.45, sharp=0.12, ramp=0.12):
        cols = cols or max(3, int(round((a1 - a0) / math.radians(7.5))))
        hem = [hem_fn(c / cols) + rng.uniform(-jit, jit) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                if flat:  # a stiff panel hanging straight down in front of both thighs (no folds round each leg)
                    z = z0 + (hem[c] - z0) * t
                    row.append(Vector((math.sin(ang) * 0.17, plane_y(z, math.sin(ang) * 0.17) - off0, z)))
                    continue
                p0 = Vector((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off0)
                z = z0 + (hem[c] - z0) * t
                drop = z0 - z
                rd = Vector((top.x - HC.x, top.y - HC.y, 0)).normalized()
                q = Vector((top.x, top.y, z)) + rd * bloom * drop
                need = off0 + 0.03 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        o = grid_obj(name, rows, lambda r, c: mat_fn((r + 0.5) / nrow,
                                                     math.sin(a0 + (a1 - a0) * (c + 0.5) / cols) * 0.17),
                     keep_face=lambda r, c: r < tear[c])
        mid = cols // 2
        zb = sum(hem) / len(hem)
        nb = 3
        js = []
        for j in range(nb + 1):
            z = z0 + (zb - z0) * j / nb
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(Vector((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "hips")
        co = np.array([v.co[:] for v in o.data.vertices])
        u = np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1.3) * nb
        hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
        ws, tot = {}, np.zeros(len(co))
        for j in range(nb):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            ws[ch[j]] = w
            tot += w
        legw = {}
        # leg-follow (as bandit/heir leg_follow): builds to leg_share over `ramp` below the hip line, the part below
        # the knee shared with the lower leg, so a raised thigh carries its own panel with the springs off
        down = np.clip((z0 - co[:, 2]) / ramp, 0, 1)
        lowf = low * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
        for s_ in "lr":
            sidew = np.clip(0.5 + (co[:, 0] if s_ == "l" else -co[:, 0]) / sharp, 0, 1)
            if leg_side in ("l", "r", "both"):  # "blend": outer columns on their own thigh, the centre blends
                sidew = np.full(len(co), 0.5 if leg_side == "both" else (1.0 if s_ == leg_side else 0.0))
            w = sidew * leg_share * down
            legw[f"upperleg.{s_}"] = w * (1 - lowf)
            legw[f"lowerleg.{s_}"] = w * lowf
        lsum = sum(legw.values())
        rest = (1 - hipw) * (1 - lsum)
        final = {"hips": hipw}
        for k, w in ws.items():
            final[k] = w / np.maximum(tot, 1e-9) * rest
        for k, w in legw.items():
            final[k] = w * (1 - hipw)
        set_weights(o, final)
        return o

    # the front of the body under the tabard, per column x and height z: the most forward skin within +-4 cm of x,
    # then a running minimum downward so the panel falls straight past the thighs instead of folding round them
    _fz = [0.995 - 0.01 * k for k in range(75)]
    _fx = list(np.linspace(-0.20, 0.20, 41))
    _hit = np.zeros((len(_fx), len(_fz)))
    for i, x in enumerate(_fx):
        for j, z in enumerate(_fz):
            h = BODY_BVH.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))[0]
            _hit[i, j] = h.y if h is not None else 0.05
    _prof = np.array([np.minimum.accumulate(np.min(_hit[max(0, i - 4):i + 5], axis=0)) for i in range(len(_fx))])

    def plane_y(z, x=0.0):
        col = np.array([np.interp(-z, [-q for q in _fz], _prof[i]) for i in range(len(_fx))])
        return float(np.interp(x, _fx, col))

    def tab_mat(t, x):
        if abs(x) < 0.017 and 0.10 < t < 0.62:
            return "shadow"
        if 0.24 < t < 0.31 and abs(x) < 0.062:
            return "shadow"
        return "cloth_linen"

    flap_mat = lambda t, x: "shadow" if (t > 0.5 and rng.random() < 0.04) else "cloth_linen"
    # a broad panel, hip wide, the hem pointed at the centre near mid-shin; it bends over each thigh: the outer
    # columns follow their own thigh, the centre blends across 9 cm (one panel, so the cross stays whole at rest).
    tab = hang(T + "tabard", D(-56), D(56), 0.995, lambda c: 0.30 + 0.09 * abs(2 * c - 1) ** 1.5, tab_mat,
               "cloth_pyre_f", 0.9, leg_side="blend", cols=22, nrow=14, bloom=0.0, notch=(0,), jit=0.0, flat=True,
               off0=0.056, sharp=0.09, low=0.5)
    flap_l = hang(T + "flap_l", D(42), D(106), 0.995, lambda c: 0.33 + 0.10 * c, flap_mat, "cloth_pyre_l", 0.7,
                  notch=(0, 0, 1, 2), jit=0.03)
    flap_r = hang(T + "flap_r", D(-106), D(-42), 0.995, lambda c: 0.62 - 0.06 * c, flap_mat, "cloth_pyre_r", 0.7,
                  nrow=6, notch=(0, 0, 1), jit=0.03)
    flap_b = hang(T + "flap_b", D(110), D(250), 0.995, lambda c: 0.52, flap_mat, "cloth_pyre_b", 0.55, nrow=7,
                  notch=(0, 0, 1), jit=0.03)

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_pyre_helm", "head", "armour", nm(helm, slit, vents, eye), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("neck_pyre_gorget", "neck", "armour", nm(gorget), ["neck"]),
        ("torso_pyre_cuirass", "torso", "armour", nm(cuirass, cross, belt, pouches), ["torso"]),
        ("shoulder_l_pyre_pauldron", "shoulder_l", "armour", nm(paul_l), []),
        ("shoulder_r_pyre_pauldron", "shoulder_r", "armour", nm(paul_r), []),
        ("arms_pyre_braces", "arms", "armour", nm(arms, cuffs), ["upper_arms", "forearms"]),
        ("hands_pyre_gauntlets", "hands", "underclothes", nm(hands), ["hands"]),
        ("legs_pyre_greaves", "legs", "armour", nm(legs, knees), ["legs"]),
        ("feet_pyre_sabatons", "feet", "armour", nm(feet, ankles), ["feet"]),
        ("skirt_pyre_tabard", "skirt", "cloak", nm(tab, flap_l, flap_r, flap_b), []),
    ]
    PIECES.extend(pieces)
    OUTFITS["pyre"] = {"pieces": [p[0] for p in pieces], "default_build": {"bulk": 0.3, "broad": 0.4}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_pyre_helm": nm(helm), "neck_pyre_gorget": nm(gorget), "torso_pyre_cuirass": nm(cuirass, cross, belt),
        "arms_pyre_braces": nm(arms), "hands_pyre_gauntlets": nm(hands), "legs_pyre_greaves": nm(legs),
        "feet_pyre_sabatons": nm(feet, ankles)})
    log("pyre tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_pyre_build()
