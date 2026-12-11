"""Outfit set `wight` (docs/art-to-3d/inputs4/foe_wight_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a dead field-surgeon. Grey-blue cracked skin, a shock of spiky grey hair, pale eyes in dark sockets, drool
strands from the mouth. A thick black scarf round the neck with a pair of goggles hanging on it. A torn, stained,
bone-white long coat (two chest pockets, short torn sleeves to the elbow) falling below the knee at the back and on the
left, open in front over the right leg; a leather bandolier from the right shoulder to the left hip carrying a glowing
lamp on the chest; a brown belt with a steel buckle and a holster on the right hip. Bare grey forearms with chunky black
wrist cuffs, bare grey hands. Baggy navy trousers to mid-shin, bare shins, black ankle wraps, sandals.

Pieces (all objects prefixed wight_):
  head_wight_head      underclothes  skin head, dark sockets, pale eyes, drool strands, spiky grey hair (hides hair)
  neck_wight_scarf     cloak         thick black scarf cowl + the goggles
  torso_wight_coat     underclothes  coat body + torn sleeves, pockets, bandolier + lamp, belt + buckle + holster
  skirt_wight_coat     cloak         the coat's long torn skirt: left-front, left, back and right panels (chains)
  arms_wight_bare      underclothes  bare grey arms, black wrist cuffs
  hands_wight_bare     underclothes  bare grey hands
  legs_wight_trousers  underclothes  baggy navy trousers to mid-shin, bare shins
  feet_wight_sandals   underclothes  bare feet, sandal soles + straps, black ankle wraps
"""


def _wight_build():
    import math
    import random

    import bmesh
    from mathutils import Vector

    T = "wight_"
    rng = random.Random(4471)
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

    mat("skin_pale", "#A2AEBC")      # grey-blue dead skin (as the thrall)
    mat("skin_dusk", "#4F5C6C")      # shadowed sockets
    mat("cloth_linen", "#ECEBE6")    # the coat (as the thrall's tunic)
    mat("hair_grey", "#8A9098")      # the spiky grey hair (mid grey band)
    mat("leather_brown", "#5A4A3C")  # belt, sandal soles, holster (dark band)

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

    # ------------------------------------------------------------ head: skin, sockets, eyes, drool, hair
    head = shell(T + "head", faces(("head_top", "face_upper", "face_lower")), 0.005, "skin_pale", rigid="head",
                 smooth=1, clear=0.004)

    def sockets():
        xs = [-0.064 + 0.128 * k / 12 for k in range(13)]
        zs = [1.684, 1.698, 1.712, 1.726, 1.740, 1.754]
        rows = [[front(x, z) + Vector((0, -0.006, 0)) for x in xs] for z in zs]

        def m(r, c):
            xc, zc = (xs[c] + xs[c + 1]) / 2, (zs[r] + zs[r + 1]) / 2
            e = ((abs(xc) - 0.031) / 0.024) ** 2 + ((zc - 1.716) / 0.018) ** 2
            return "shadow" if e < 1.0 else ("skin_dusk" if e < 2.0 else "skin_pale")
        o = rigid(grid_obj(T + "sockets", rows, m), "head")
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    sock = sockets()
    ev, ef = [], []
    for sg in (1, -1):  # small pale eyes in the sockets
        c_ = front(sg * 0.031, 1.716) + Vector((0, -0.011, 0))
        k = len(ev)
        ev += [c_ + Vector((-0.008, 0, 0.006)), c_ + Vector((0.008, 0, 0.006)), c_ + Vector((0.008, 0, -0.005)),
               c_ + Vector((-0.008, 0, -0.005))]
        ef.append((k + 3, k + 2, k + 1, k))
    eyes = rigid(mk(T + "eyes", ev, ef, ["cloth_linen"] * 2), "head")
    # the mouth: a dark slit, drool strands hanging from it over the scarf
    mv, mf, mm = [], [], []
    mc = front(0.0, 1.615) + Vector((0, -0.007, 0))
    mv += [mc + Vector((-0.026, 0, 0.006)), mc + Vector((0.026, 0, 0.006)), mc + Vector((0.022, 0, -0.006)),
           mc + Vector((-0.022, 0, -0.006))]
    mf.append((3, 2, 1, 0)); mm.append("shadow")
    for x, ln in ((-0.012, 0.075), (0.004, 0.10), (0.016, 0.06)):
        k = len(mv)
        top = mc + Vector((x, -0.002, -0.004))
        mv += [top + Vector((-0.003, 0, 0)), top + Vector((0.003, 0, 0)),
               top + Vector((0.002, -0.032, -ln)), top + Vector((-0.002, -0.032, -ln))]
        mf.append((k + 3, k + 2, k + 1, k)); mm.append("cloth_linen")
    mouth = rigid(mk(T + "mouth", mv, mf, mm), "head")

    def hair():
        vs, fs = [], []
        pts = []
        for k in range(34):  # golden-angle scatter over the crown
            r = 0.080 * math.sqrt((k + 0.5) / 34)
            a = k * 2.39996
            x, y = r * math.cos(a), 0.012 + r * math.sin(a) * 1.15
            loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, y, 2.2)), Vector((0, 0, -1)))
            if loc is None or loc.z < 1.70 or (y < -0.06 and loc.z < 1.76):
                continue
            pts.append((loc, nrm))
        for loc, nrm in pts:
            out = (nrm + Vector((loc.x, loc.y - 0.01, 0)) * 3.0).normalized()
            t1 = out.orthogonal().normalized()
            t2 = out.cross(t1)
            k = len(vs)
            base = loc + nrm * 0.004
            for a_ in range(3):
                an = 2 * math.pi * a_ / 3 + rng.random()
                vs.append(base + (t1 * math.cos(an) + t2 * math.sin(an)) * 0.010)
            ln = 0.024 + 0.026 * rng.random()
            vs.append(base + out * ln + t1 * 0.012 * (rng.random() - 0.5))
            fs += [(k, k + 1, k + 3), (k + 1, k + 2, k + 3), (k + 2, k, k + 3)]
        o = mk(T + "hair", vs, fs, ["hair_grey"] * len(fs))
        return rigid(o, "head")

    hr = hair()

    # ------------------------------------------------------------ neck: thick scarf, goggles
    cowl = shell(T + "cowl", faces(("neck",)), lambda s_: 0.034 + 0.012 * cl((1.58 - P[s_][2]) / 0.08),
                 "cloth_navy", smooth=4, clear=0.026)
    roll = shell(T + "roll", faces(("torso",), lambda i: FC[i][2] > 1.44 and abs(FC[i][0]) < 0.15),
                 0.040, "cloth_navy", smooth=3, clear=0.030)
    gog = []
    for sg in (1, -1):
        p_ = front(sg * 0.037, 1.465)
        c_ = p_ + Vector((0, -0.052, 0))
        gog.append(disc(T + f"goggle{'l' if sg > 0 else 'r'}", c_, Vector((0, -1, 0.25)), 0.024, 0.016, "leather",
                        "cloth_linen", "chest"))

    # ------------------------------------------------------------ coat body: stained shell, sleeves, pockets
    stain = set(rng.sample(faces(("torso", "upper_arms")), 40))

    def coat_mat(fi):
        return "shadow" if fi in stain else "cloth_linen"

    coat = reclear(shell(T + "coat", faces(("torso",), lambda i: FC[i][2] < 1.47 or abs(FC[i][0]) > 0.11), 0.012,
                         coat_mat, smooth=3, clear=0.009), 0.009)
    ex = abs(BV["lowerarm.l"].x)
    sjag = {}

    def sleeve_edge(i):
        x, y, z = FC[i]
        a_ = int((math.atan2(y - BV["upperarm.l"].y, z - BV["upperarm.l"].z) + math.pi) / (2 * math.pi) * 9) + (x > 0) * 9
        if a_ not in sjag:
            sjag[a_] = rng.uniform(-0.06, 0.0)
        return abs(x) < ex + 0.01 + sjag[a_]

    sleeves = shell(T + "sleeves", faces(("upper_arms", "forearms"), sleeve_edge),
                    lambda s_: 0.016 + 0.016 * cl((abs(P[s_][0]) - 0.24) / 0.14), coat_mat, smooth=2, clear=0.011)
    reclear(sleeves, 0.011)

    def pocket(sg):
        xs = [sg * (0.035 + 0.075 * k / 3) for k in range(4)]
        zs = [1.25, 1.30, 1.335, 1.355]
        rows = [[front(x, z) for x in xs] for z in zs]
        rows = [[p_ + Vector((0, -0.020, 0)) for p_ in r] for r in rows]
        if sg < 0:
            rows = [list(reversed(r)) for r in rows]
        o = grid_obj(T + f"pocket{'l' if sg > 0 else 'r'}", rows, lambda r, c: "cloth_linen")
        reclear(o, 0.018)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return skin_weigh(o)

    pockets = [pocket(1), pocket(-1)]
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

    band = strip(T + "bandolier", strap_path(-0.115, 1.47, 0.14, 1.00), 0.034, 0.024, "leather")
    lp = front(-0.050, 1.395)
    lamp = [disc(T + "lamp", lp + Vector((0, -0.040, 0)), Vector((0, -1, 0.1)), 0.037, 0.026, "leather_brown",
                 "ember", "chest"),
            disc(T + "lamp_glass", lp + Vector((0, -0.055, 0.001)), Vector((0, -1, 0.1)), 0.024, 0.010, "ember",
                 "cloth_linen", "chest")]
    belt = shell(T + "belt", faces(("torso", "legs"), lambda i: FDOM[i] in ("hips", "spine") and
                                   0.975 < FC[i][2] < 1.045), 0.030, "leather_brown", smooth=2, clear=0.026)
    bp = front(0.0, 1.008)
    buckle = box(T + "buckle", bp + Vector((0, -0.040, 0)), 0.026, 0.006, 0.024, "steel", "hips")
    hp = BV["upperleg.r"]
    holster = [box(T + "holster", Vector((hp.x - 0.105, hp.y - 0.02, 0.90)), 0.024, 0.040, 0.075, "leather", "hips"),
               box(T + "holster_grip", Vector((hp.x - 0.105, hp.y - 0.035, 0.99)), 0.016, 0.022, 0.035, "leather_brown",
                   "hips")]

    # ------------------------------------------------------------ coat skirt: long torn panels on chains
    HC = Vector((0.0, float(BV["hips"].y), 0.0))

    def hang(name, a0, a1, z0, hem_fn, chain, leg_share, off0=0.032, bloom=0.10, nrow=10, notch=(0, 0, 1, 2),
             leg_side=None, low=0.45, sharp=0.12, ramp=0.12):
        cols = max(3, int(round((a1 - a0) / math.radians(7.5))))
        hem = [hem_fn(c / cols) + rng.uniform(-0.04, 0.03) + (0.05 if c % 3 == 1 else 0.0) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                p0 = Vector((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off0)
                z = z0 + (hem[c] - z0) * t
                drop = z0 - z
                rd = Vector((top.x - HC.x, top.y - HC.y, 0)).normalized()
                q = Vector((top.x, top.y, z)) + rd * (bloom * drop + 0.006 * math.sin(c * 2.3 + r))
                need = off0 + 0.03 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        o = grid_obj(name, rows,
                     lambda r, c: "shadow" if (r > 2 and rng.random() < 0.06) else "cloth_linen",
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
            if leg_side:
                sidew = np.full(len(co), 1.0 if s_ == leg_side else 0.0)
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

    # front of the left leg (+X): split from the side panel so each follows its own thigh
    sk_fl = hang(T + "skirt_fl", D(4), D(40), 0.985, lambda c: 0.36 - 0.02 * c, "cloth_wight_fl", 0.95,
                 leg_side="l", bloom=0.06)
    sk_l = hang(T + "skirt_l", D(42), D(112), 0.985, lambda c: 0.34 - 0.02 * c, "cloth_wight_l", 0.8,
                 leg_side="l")
    sk_b = hang(T + "skirt_b", D(114), D(246), 0.985, lambda c: 0.30 + 0.04 * c, "cloth_wight_b", 0.55,
                 sharp=0.06)
    sk_r = hang(T + "skirt_r", D(-112), D(-44), 0.985, lambda c: 0.40 + 0.10 * c, "cloth_wight_r", 0.75,
                leg_side="r")

    # ------------------------------------------------------------ arms, hands
    arms = reclear(shell(T + "arm_skin", faces(("upper_arms", "forearms")), 0.005, "skin_pale", clear=0.004), 0.004)
    cuffs = []
    for s_ in "lr":
        a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        for k, (t, w, o_) in enumerate(((0.74, 0.032, 0.014), (0.85, 0.034, 0.019), (0.95, 0.026, 0.013))):
            cuffs.append(ring(T + f"cuff{k}.{s_}", a, b, t, w, o_, "leather", n=14))
    hands = shell(T + "hands", faces(("hands",)), 0.004, "skin_pale", clear=0.003)
    decimate(hands, 480)
    reclear(hands, 0.003)

    # ------------------------------------------------------------ legs: baggy trousers to mid-shin, bare shins
    hj = {}

    def tr_keep(i):
        x, y, z = FC[i]
        s_ = "l" if x > 0 else "r"
        if z > 0.6:
            return True
        lx, ly = BV[f"lowerleg.{s_}"].x, BV[f"lowerleg.{s_}"].y
        b = int((math.atan2(x - lx, -(y - ly)) + math.pi) / (2 * math.pi) * 10)
        if (s_, b) not in hj:
            hj[(s_, b)] = rng.uniform(-0.02, 0.03)
        return z > 0.27 + hj[(s_, b)]

    def tr_off(s_):
        x, y, z = P[s_]
        side = 1 if x > 0 else -1
        outw = 0.5 + 0.5 * max(0.0, NRM[s_][0] * side) + 0.3 * max(0.0, -NRM[s_][1])
        bag = cl((0.80 - z) / 0.25) * cl((z - 0.24) / 0.12)
        return 0.012 + 0.040 * min(outw, 1.0) * bag

    trousers = reclear(shell(T + "trousers", faces(("legs",), tr_keep), tr_off, "cloth_navy", smooth=2, clear=0.009),
                       0.009)
    shins = reclear(shell(T + "shin_skin", faces(("legs",), lambda i: FC[i][2] < 0.40), 0.005, "skin_pale",
                          clear=0.004), 0.004)

    # ------------------------------------------------------------ feet: bare, sandal soles + straps, ankle wraps
    feet = reclear(shell(T + "feet", faces(("feet",)), 0.005, "skin_pale", clear=0.004), 0.004)
    soles = shell(T + "soles", faces(("feet",), lambda i: FC[i][2] < 0.035), 0.012, "leather_brown", clear=0.009)
    wraps = []
    for s_ in "lr":
        a, b = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        for k, (t, w, o_) in enumerate(((0.70, 0.034, 0.012), (0.79, 0.034, 0.016), (0.88, 0.032, 0.013))):
            wraps.append(ring(T + f"wrap{k}.{s_}", a, b, t, w, o_, "leather", n=14))
        wraps.append(ring(T + f"sandal.{s_}", BV[f"foot.{s_}"], BV[f"toes.{s_}"], 0.55, 0.022, 0.009,
                          "leather_brown", n=12))

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_wight_head", "head", "underclothes", nm(head, sock, eyes, mouth, hr),
         ["head_top", "face_upper", "face_lower"], {"hides_slots": ["hair"]}),
        ("neck_wight_scarf", "neck", "cloak", nm(cowl, roll, gog), ["neck"]),
        ("torso_wight_coat", "torso", "underclothes", nm(coat, sleeves, pockets, band, lamp, belt, buckle, holster),
         ["torso"]),
        ("skirt_wight_coat", "skirt", "cloak", nm(sk_fl, sk_l, sk_b, sk_r), []),
        ("arms_wight_bare", "arms", "underclothes", nm(arms, cuffs), ["upper_arms", "forearms"]),
        ("hands_wight_bare", "hands", "underclothes", nm(hands), ["hands"]),
        ("legs_wight_trousers", "legs", "underclothes", nm(trousers, shins), ["legs"]),
        ("feet_wight_sandals", "feet", "underclothes", nm(feet, soles, wraps), ["feet"]),
    ]
    PIECES.extend(pieces)
    OUTFITS["wight"] = {"pieces": [p[0] for p in pieces], "default_build": {"lean": 0.5, "broad": 0.2}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_wight_head": nm(head), "neck_wight_scarf": nm(cowl, roll),
        "torso_wight_coat": nm(coat, sleeves, band, belt), "arms_wight_bare": nm(arms, cuffs),
        "hands_wight_bare": nm(hands), "legs_wight_trousers": nm(trousers, shins),
        "feet_wight_sandals": nm(feet, soles, wraps)})
    log("wight tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_wight_build()
