"""Outfit set `guardian1`, the tower boss "cinder warden" (docs/art-to-3d/inputs5/boss_cinder_warden_apose.jpg).
Exec'd inside make_modular.py's globals.

The art: a broad, heavy knight whose head is a huge black iron cage (a lantern) wider than the head, sitting on a
solid bowl at the shoulders and topped by a short chimney; embers glow at the bottom of the cage. Under it a white
surcoat over the shoulders and chest, cinched by a dark belt, with a second belt slung diagonally across the hips; the
surcoat becomes a white tabard to below the knee with a brown cross, its hem torn. Dark slate plate arms (big rounded
plates on the upper arm, round elbow cops, wide flared gauntlet cuffs), dark gauntlets, dark plate legs with knee cops
and thigh lames, dark sabatons. A long dark torn cape hangs from the shoulders behind, flaring to the calves.

Pieces (all objects prefixed guardian1_):
  head_guardian1_cage     armour   the lantern cage: base bowl, open bars over a dark core with embers, chimney
                                   (hides hair)
  neck_guardian1_cape     cloak    gorget + the long torn cape behind (chain)
  torso_guardian1_surcoat armour   white surcoat, waist belt + buckle, diagonal hip belt + buckle
  arms_guardian1_plate    armour   rerebraces + vambraces, upper-arm plates, elbow cops, flared cuffs
  hands_guardian1_gauntlets underclothes  gauntlets
  legs_guardian1_greaves  armour   cuisses + greaves, thigh lames, knee cops
  feet_guardian1_sabatons armour   sabatons + ankle rims
  skirt_guardian1_tabard  cloak    torn white tabard with the brown cross: front in 3 columns (outer on their thigh,
                                   turning back round it), back panel (chains)
"""


def _guardian1_build():
    import math
    import random

    import bmesh
    from mathutils import Vector

    T = "guardian1_"
    rng = random.Random(5101)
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

    mat("iron_pyre", "#414856")      # the dark slate plate (as the pyre's)
    mat("iron_black", "#1D1E23")     # the lantern cage and chimney (very dark band)
    mat("iron_grey", "#8E949E")      # buckles, ankle rims (mid grey band)
    mat("robe_charcoal", "#3B4050")  # the cape (as the seer's gown)
    mat("cloth_linen", "#ECEBE6")    # surcoat and tabard (as the pyre's tabard)
    mat("leather_brown", "#5A4A3C")  # the cross on the tabard (as the wight's belt)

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

    def box(name, c_, hx, hy_, hz, m, bone):
        vs = [c_ + Vector((sx * hx, sy * hy_, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return rigid(mk(name, vs, fs, [m] * 6), bone)

    def orient_out(o, axis_xy):
        """Flip faces of an open lathe so they face away from the vertical axis through axis_xy (or up on caps)."""
        for p_ in o.data.polygons:
            c_ = p_.center
            out = Vector((c_.x - axis_xy[0], c_.y - axis_xy[1], 0.0))
            if out.length < 1e-3:
                out = Vector((0, 0, 1))
            if p_.normal.dot(out) < 0:
                p_.flip()
        o.data.update()

    def chain_weights(o, ch, ztop, zbot, top_bone, top_band):
        co = np.array([v.co[:] for v in o.data.vertices])
        nb = len(ch)
        u = np.clip((ztop - co[:, 2]) / max(ztop - zbot, 1e-3), 0, 1.3) * nb
        topw = np.clip(1 - (ztop - co[:, 2]) / top_band, 0, 1)
        ws, tot = {}, np.zeros(len(co))
        for j in range(nb):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            ws[ch[j]] = w
            tot += w
        final = {top_bone: topw}
        for k, w in ws.items():
            final[k] = w / np.maximum(tot, 1e-9) * (1 - topw)
        return co, final

    yc = float(BV["spine"].y)
    hy = float(BV["head"].y)

    # ------------------------------------------------------------ head: the lantern cage
    AX = (0.0, hy + 0.004)
    NC = 48

    def lathe(name, prof, mat_fn, keep=None, clear=0.030, NC=NC):
        """Rings at (z, r) round the head's vertical axis; each ring grows until it is `clear` off the body."""
        rows = []
        for z, r in prof:
            if r > 1e-4:
                for _ in range(30):
                    ok = True
                    for c in range(NC):
                        a_ = 2 * math.pi * c / NC
                        q = Vector((AX[0] + math.sin(a_) * r, AX[1] - math.cos(a_) * r, z))
                        loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                        if (q - loc).length < clear or (q - loc).dot(nrm) < 0:
                            ok = False
                            break
                    if ok:
                        break
                    r += 0.004
                if not ok:
                    log(f"{name}: ring z {z:.3f} still inside at r {r:.3f}")
            rows.append([Vector((AX[0] + math.sin(2 * math.pi * c / NC) * r,
                                 AX[1] - math.cos(2 * math.pi * c / NC) * r, z)) for c in range(NC + 1)])
        o = grid_obj(name, rows, mat_fn, keep_face=keep)
        weld(o)
        orient_out(o, AX)
        return rigid(o, "head")

    Z0C, Z1C = 1.568, 1.805  # the open part of the cage
    cage_prof = [(1.528, 0.070), (1.538, 0.115), (1.548, 0.150), (1.557, 0.172), (Z0C, 0.182)]
    nz = 12
    for k in range(1, nz + 1):
        t = k / nz
        cage_prof.append((Z0C + (Z1C - Z0C) * t, 0.182 + 0.012 * math.sin(math.pi * t * 0.8) - 0.045 * t ** 2.2))
    cage_prof += [(1.822, 0.125), (1.834, 0.095), (1.838, 0.076)]
    first_open, last_open = 4, 4 + nz  # face rows 4 .. 4+nz-1 are the cage
    hoops = {4, 8, 12, 15}

    def cage_keep(r, c):
        if r < first_open or r >= last_open:
            return True
        return (c % 4 == 0) or (r in hoops)

    cage = lathe(T + "cage", cage_prof, lambda r, c: "iron_pyre" if first_open <= r < last_open else "iron_black",
                 keep=cage_keep)
    core_prof = [(z, r * 0.80) for z, r in cage_prof[3:last_open + 2]]

    def core_mat(r, c):
        zt = r / max(1, len(core_prof) - 2)
        if zt < 0.5 and rng.random() < 0.75 - zt:
            return "ember"
        return "shadow"

    core = lathe(T + "core", core_prof, core_mat, clear=0.012, NC=20)
    chim = lathe(T + "chimney", [(1.834, 0.076), (1.950, 0.076), (1.950, 0.090), (1.978, 0.090), (1.982, 0.0)],
                 lambda r, c: "iron_black", NC=16)

    # ------------------------------------------------------------ neck: gorget, the long torn cape
    gorget = shell(T + "gorget", faces(("neck",)), 0.032, "iron_pyre", smooth=3, clear=0.026)

    _cz = [1.46 - 0.01 * k for k in range(140)]
    _cx = list(np.linspace(-0.18, 0.18, 19))
    _bk = np.full((len(_cx), len(_cz)), -1.0)
    for i, x in enumerate(_cx):
        for j, z in enumerate(_cz):
            h = BODY_BVH.ray_cast(Vector((x, 0.6, z)), Vector((0, -1, 0)))[0]
            _bk[i, j] = h.y if h is not None else -1.0
    _bprof = np.maximum.accumulate(np.maximum.reduce([np.roll(_bk, s, axis=0) for s in (-1, 0, 1)]), axis=1)

    def back_y(x, z):
        col = np.array([np.interp(-z, [-q for q in _cz], _bprof[i]) for i in range(len(_cx))])
        return float(np.interp(max(-0.18, min(0.18, x)), _cx, col))

    def cape(name, half, ztop, hem_fn, m_fn, chain, cols=18, nrow=12, spread=1.2, bloom=0.20, off=0.045,
             holes=0.0, notch=(0, 0, 1), hip_share=0.4, wrap=0.0):
        hem = [hem_fn(c / cols) + rng.uniform(-0.04, 0.03) + (0.08 if c % 2 else -0.02) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                u = -1 + 2 * c / cols
                x0 = u * half
                z = ztop + (hem[c] - ztop) * t
                x = x0 * (1 + spread * t ** 1.2)
                y = back_y(x0, z) + off + bloom * t ** 1.3 + 0.010 * math.sin(c * 1.9 + r * 0.7) * t
                y -= wrap * abs(u) ** 2 * t ** 1.2  # the side edges come round toward the front
                row.append(Vector((x, y, z)))
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        hole = {(r, c) for r in range(nrow // 2, nrow) for c in range(cols) if rng.random() < holes}
        o = grid_obj(name, rows, lambda r, c: m_fn((r + 0.5) / nrow),
                     keep_face=lambda r, c: r < tear[c] and (r, c) not in hole)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        zb = sum(hem) / len(hem)
        mid = cols // 2
        js = []
        for j in range(5):
            z = ztop - 0.06 + (zb + 0.06 - ztop) * j / 4
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(Vector((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "chest")
        co, final = chain_weights(o, ch, ztop, zb, "chest", 0.10)
        hipw = hip_share * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1)
        for k in final:
            final[k] = final[k] * (1 - hipw)
        final["hips"] = hipw
        set_weights(o, final)
        return o

    cp = cape(T + "cape", 0.21, 1.44, lambda c: 0.12 + 0.06 * abs(2 * c - 1) ** 2, lambda t: "robe_charcoal",
              "cloth_guardian1_cape", cols=20, holes=0.02, spread=1.9, notch=(0, 0, 1, 2), off=0.060,
              wrap=0.16, bloom=0.16)

    # ------------------------------------------------------------ torso: white surcoat, belts
    surcoat = reclear(shell(T + "surcoat", faces(("torso",)), 0.030, "cloth_linen", smooth=5, clear=0.026), 0.026)

    def trunk_ring(z_of_ang, n=22):
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = Vector((math.sin(an), -math.cos(an), 0.0))
            hit, nrm, _, _ = BODY_BVH.ray_cast(Vector((0.0, yc, z_of_ang(an))) + d * 0.6, -d)
            out.append((hit, nrm))
        return out

    belt1 = strip(T + "belt1", trunk_ring(lambda an: 1.020), 0.045, 0.046, "leather", closed=True)
    belt2 = strip(T + "belt2", trunk_ring(lambda an: 0.950 - 0.050 * math.sin(an)), 0.036, 0.062, "leather",
                  closed=True)
    buck1 = box(T + "buckle1", wrap_out(Vector((0.0, yc - 0.2, 1.020)), 0.056), 0.020, 0.006, 0.018, "iron_grey",
                "spine")
    buck2 = box(T + "buckle2", wrap_out(Vector((0.085, yc - 0.2, 0.915)), 0.072), 0.018, 0.006, 0.016, "iron_grey",
                "hips")

    # ------------------------------------------------------------ arms: plate, upper-arm plates, elbow cops, cuffs
    ex = abs(BV["lowerarm.l"].x)

    def arm_off(s_):
        return 0.024 + 0.008 * cl((abs(P[s_][0]) - ex - 0.02) / 0.04)

    def arm_mat(fi):
        return "cloth_linen" if abs(FC[fi][0]) < 0.235 else "iron_pyre"

    arms = reclear(shell(T + "arms", faces(("upper_arms", "forearms")), arm_off, arm_mat, smooth=3, clear=0.022),
                   0.022)
    aplates, cops, cuffs = [], [], []
    for s_ in "lr":
        a, b, w_ = BV[f"upperarm.{s_}"], BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        aplates.append(ring(T + f"rere_a.{s_}", a, b, 0.42, 0.060, 0.044, "iron_pyre", n=14))
        aplates.append(ring(T + f"rere_b.{s_}", a, b, 0.62, 0.050, 0.036, "iron_pyre", n=14))
        cops.append(disc(T + f"elbow.{s_}", b + Vector((0, 0.058, 0.004)), Vector((0, 1, 0)), 0.040, 0.022,
                         "iron_pyre", "iron_pyre", f"lowerarm.{s_}", n=10))
        cuffs.append(ring(T + f"cuff_a.{s_}", b, w_, 0.74, 0.040, 0.040, "iron_pyre", n=14))
        cuffs.append(ring(T + f"cuff_b.{s_}", b, w_, 0.88, 0.045, 0.058, "iron_pyre", n=14))
    hands = shell(T + "gauntlets", faces(("hands",)), 0.010, "iron_pyre", clear=0.008)
    decimate(hands, 480)
    reclear(hands, 0.008)

    # ------------------------------------------------------------ legs: plate, thigh lames, knee cops; sabatons
    legs = reclear(shell(T + "greaves", faces(("legs",)), 0.026, "iron_pyre", smooth=2, clear=0.022), 0.022)
    decimate(legs, 900)
    reclear(legs, 0.022)
    lames, knees = [], []
    for s_ in "lr":
        a, b = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"]
        for k, t in enumerate((0.40, 0.58, 0.76)):
            lames.append(ring(T + f"lame{k}.{s_}", a, b, t, 0.016, 0.034, "iron_black", n=14))
        K = BV[f"lowerleg.{s_}"]
        fs = [i for i in range(nF) if REGION[i] == "legs" and (Vector(FC[i]) - K).length < 0.08 and FC[i][1] < K.y]
        knees.append(shell(T + f"knee.{s_}", fs, 0.042, "iron_pyre", rigid=f"lowerleg.{s_}", smooth=2, clear=0.036))
    feet = reclear(shell(T + "sabatons", faces(("feet",)), 0.024, "iron_pyre", smooth=1, clear=0.020), 0.020)
    ankles = [ring(T + f"ankle.{s_}", BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"], 0.86, 0.030, 0.036, "iron_grey", n=14)
              for s_ in "lr"]

    # ------------------------------------------------------------ tabard: torn white front with the cross, back
    HC = Vector((0.0, float(BV["hips"].y), 0.0))
    _fz = [0.995 - 0.01 * k for k in range(90)]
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

    def hang(name, a0, a1, z0, hem_fn, mat_fn, chain, leg_share, off0=0.030, bloom=0.08, nrow=10, notch=(0,),
             leg_side=None, cols=None, jit=0.0, flat=False, teeth=0.04, ramp=0.12, xw=0.17, bk0=0.07, bk=1.3):
        cols = cols or max(3, int(round((a1 - a0) / math.radians(7.5))))
        hem = [hem_fn(c / cols) + rng.uniform(-jit, jit) + (teeth if c % 2 else 0.0) for c in range(cols + 1)]
        hm = sum(hem) / len(hem)
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                # level rows down the panel (the cross stays square); only the bottom rows reach for the torn hem
                z = z0 + (hm - z0) * t + (hem[c] - hm) * cl((t - 0.6) / 0.4) ** 1.5
                if flat:
                    x = math.sin(ang) * xw
                    back = bk * max(0.0, abs(x) - bk0) ** 1.5 / max(1e-3, xw - bk0) ** 0.5
                    row.append(Vector((x, plane_y(z, x) - off0 - 0.02 * t + back, z)))
                    continue
                p0 = Vector((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off0)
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
        o = grid_obj(name, rows, lambda r, c: mat_fn((r + 0.5) / nrow, (rows[r][c].x + rows[r][c + 1].x) / 2),
                     keep_face=lambda r, c: r < tear[c])
        for p_ in o.data.polygons:
            p_.use_smooth = True
        mid = cols // 2
        zb = sum(hem) / len(hem)
        nb = 3
        js = []
        for j in range(nb + 1):
            z = z0 + (zb - z0) * j / nb
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(Vector((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "hips")
        co, final = chain_weights(o, ch, z0, zb, "hips", 0.07)
        rest = 1 - final["hips"]
        legw = {}
        for s_ in "lr":
            sidew = np.clip(0.5 + (co[:, 0] if s_ == "l" else -co[:, 0]) / 0.12, 0, 1)
            if leg_side in ("l", "r"):
                sidew = np.full(len(co), 1.0 if s_ == leg_side else 0.0)
            elif leg_side == "both":  # the centre column: each side of the middle on its own thigh, blended over 6 cm
                sidew = np.clip(0.5 + (co[:, 0] if s_ == "l" else -co[:, 0]) / 0.06, 0, 1)
            # leg-follow (as bandit.leg_follow): builds to leg_share over `ramp` below the hip line, the part below
            # the knee shared with the lower leg
            w = sidew * leg_share * np.clip((z0 - co[:, 2]) / ramp, 0, 1) * rest
            low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
            legw[f"upperleg.{s_}"] = w - low
            legw[f"lowerleg.{s_}"] = low
        lsum = sum(legw.values())
        for k in list(final):
            if k != "hips":
                final[k] = final[k] * (1 - lsum / np.maximum(rest, 1e-9))
        final.update(legw)
        set_weights(o, final)
        return o

    def tab_mat(t, x):
        if abs(x) < 0.024 and 0.04 < t < 0.66:
            return "leather_brown"
        if 0.19 < t < 0.27 and abs(x) < 0.140:
            return "leather_brown"
        return "cloth_linen"

    back_m = lambda t, x: "cloth_linen"
    t_fc = hang(T + "tab_fc", D(-14), D(14), 0.995, lambda c: 0.30 + 0.03 * abs(2 * c - 1), tab_mat,
                "cloth_guardian1_fc", 0.85, leg_side="both", cols=6, nrow=14, flat=True, jit=0.02, notch=(0, 0, 1),
                off0=0.058, xw=0.205, bk0=0.13, bk=0.9, teeth=0.03)
    t_fl = hang(T + "tab_fl", D(12), D(66), 0.995, lambda c: 0.32 - 0.04 * c, tab_mat, "cloth_guardian1_fl", 0.9,
                leg_side="l", cols=6, nrow=14, flat=True, jit=0.03, notch=(0, 0, 1), off0=0.058, xw=0.205, bk0=0.13, bk=0.9)
    t_fr = hang(T + "tab_fr", D(-66), D(-12), 0.995, lambda c: 0.30 + 0.04 * c, tab_mat, "cloth_guardian1_fr", 0.9,
                leg_side="r", cols=6, nrow=14, flat=True, jit=0.03, notch=(0, 0, 1), off0=0.058, xw=0.205, bk0=0.13, bk=0.9)
    t_b = hang(T + "tab_b", D(118), D(242), 0.995, lambda c: 0.34, back_m, "cloth_guardian1_b", 0.5, nrow=11,
               off0=0.050, jit=0.04, notch=(0, 0, 1))

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_guardian1_cage", "head", "armour", nm(cage, core, chim), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("neck_guardian1_cape", "neck", "cloak", nm(gorget, cp), ["neck"]),
        ("torso_guardian1_surcoat", "torso", "armour", nm(surcoat, belt1, belt2, buck1, buck2), ["torso"]),
        ("arms_guardian1_plate", "arms", "armour", nm(arms, aplates, cops, cuffs), ["upper_arms", "forearms"]),
        ("hands_guardian1_gauntlets", "hands", "underclothes", nm(hands), ["hands"]),
        ("legs_guardian1_greaves", "legs", "armour", nm(legs, lames, knees), ["legs"]),
        ("feet_guardian1_sabatons", "feet", "armour", nm(feet, ankles), ["feet"]),
        ("skirt_guardian1_tabard", "skirt", "cloak", nm(t_fc, t_fl, t_fr, t_b), []),
    ]
    PIECES.extend(pieces)
    OUTFITS["guardian1"] = {"pieces": [p[0] for p in pieces],
                            "default_build": {"bulk": 0.6, "broad": 0.6, "thick_arms": 0.4}, "scale": 1.2}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_guardian1_cage": nm(cage, core), "neck_guardian1_cape": nm(gorget),
        "torso_guardian1_surcoat": nm(surcoat, belt1, belt2), "arms_guardian1_plate": nm(arms, aplates, cuffs),
        "hands_guardian1_gauntlets": nm(hands), "legs_guardian1_greaves": nm(legs, lames),
        "feet_guardian1_sabatons": nm(feet, ankles)})
    log("guardian1 tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_guardian1_build()
