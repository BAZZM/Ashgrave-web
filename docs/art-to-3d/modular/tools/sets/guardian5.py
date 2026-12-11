"""Outfit set `guardian5`, the tower boss "regent" (docs/art-to-3d/inputs5/boss_regent_apose.jpg). Exec'd inside
make_modular.py's globals.

The art: a tall, lean undead king. A bone-white skull face with dark sockets, framed by black hair falling behind;
a black crown of tall spires with pale ghost-flames flickering above it; a high black collar standing up behind the
head. Big layered bone-white pauldrons rimmed in black, each with a tall fin rising beside the collar. A slate-blue
chest under a black ribcage ornament, three dark beads down the sternum, bone-white side plates and a black belt with a
bone buckle plate. Bone-white arm plates with black bands and round elbow joints, black gloves. A long narrow slate
panel hanging in front to the ankles, flanked by torn dark charcoal tassets; bone-white thigh plates, black spiked
knee cops, pale grey shins, bone-white pointed sabatons with black straps. A huge torn black cloak falls from the
shoulders behind, flaring wide to the ankles, pocked with holes.

Pieces (all objects prefixed guardian5_):
  head_guardian5_skull      armour        skull face + sockets, black hair, spired crown, ghost flames (hides hair)
  neck_guardian5_cloak      cloak         high black collar + the huge torn cloak (chain)
  torso_guardian5_chest     armour        slate chest, ribcage ornament, bone side plates, beads, belt + buckle plate
  shoulder_l_guardian5_pauldron armour    layered bone pauldron, black rims, upright fin
  shoulder_r_guardian5_pauldron armour    (mirror)
  arms_guardian5_plate      armour        bone arm plates, black bands, elbow joints
  hands_guardian5_gloves    underclothes  black gloves
  legs_guardian5_greaves    armour        bone thighs, grey shins, black knee cops
  feet_guardian5_sabatons   armour        bone pointed sabatons, black straps
  skirt_guardian5_tassets   cloak         front in 3 columns (long slate centre to the ankles, torn charcoal outer
                                          columns on their thigh), side + back tassets (chains)
"""


def _guardian5_build():
    import math
    import random

    import bmesh
    from mathutils import Vector

    T = "guardian5_"
    rng = random.Random(5505)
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


    mat("bone_ivory", "#E8E0CA")     # skull, pauldrons, plates (as the hexer's bones)
    mat("iron_black", "#1D1E23")     # crown, collar, ornament, bands, gloves, knee cops (very dark band)
    mat("robe_charcoal", "#3B4050")  # the torn tassets (as the seer's gown)
    mat("stone_grey", "#868991")     # the shins (mid grey band)
    mat("cloth_white", "#F3F1EB")    # the ghost flames over the crown (near white)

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
             holes=0.0, notch=(0, 0, 1), hip_share=0.4):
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


    def trunk_ring(z_of_ang, n=22):
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = Vector((math.sin(an), -math.cos(an), 0.0))
            hit, nrm, _, _ = BODY_BVH.ray_cast(Vector((0.0, yc, z_of_ang(an))) + d * 0.6, -d)
            out.append((hit, nrm))
        return out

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
             leg_side=None, cols=None, jit=0.0, flat=False, teeth=0.04, ramp=0.12):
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
                    x = math.sin(ang) * 0.17
                    back = 1.3 * max(0.0, abs(x) - 0.07)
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



    # ------------------------------------------------------------ head: skull, hair, crown, ghost flames
    fy = min(FC[i][1] for i in range(nF) if REGION[i] in ("face_upper", "face_lower"))

    skull = shell(T + "skull", faces(("face_upper", "face_lower")), 0.006, "bone_ivory", rigid="head", smooth=1,
                  clear=0.005)
    from mathutils.bvhtree import BVHTree
    sbvh = BVHTree.FromPolygons([v.co.copy() for v in skull.data.vertices],
                                [p_.vertices[:] for p_ in skull.data.polygons])

    def on_skull(x, z, out=0.002):
        loc, nrm, _, _ = sbvh.ray_cast(Vector((x, hy - 0.5, z)), Vector((0, 1, 0)))
        if loc is None:
            return None
        return loc + Vector((0, -out, 0))

    def decal(name, pts):
        """A flat dark fan on the skull's front through the (x, z) outline pts."""
        vs = [on_skull(x, z) for x, z in pts]
        if any(v is None for v in vs):
            return None
        c_ = on_skull(sum(p_[0] for p_ in pts) / len(pts), sum(p_[1] for p_ in pts) / len(pts), 0.003)
        n = len(vs)
        o = mk(name, [c_] + vs, [(0, 1 + (k + 1) % n, 1 + k) for k in range(n)], ["shadow"] * n)
        for p_ in o.data.polygons:
            if p_.normal.y > 0:
                p_.flip()
        return rigid(o, "head")

    feats = []
    for sg in (1, -1):  # round eye sockets, slightly tilted
        feats.append(decal(T + f"socket{sg}", [(sg * 0.036 + math.cos(D(a_)) * 0.021,
                                                1.672 + math.sin(D(a_)) * 0.018 - sg * 0.002 * math.cos(D(a_)))
                                               for a_ in range(0, 360, 36)]))
    feats.append(decal(T + "nose", [(-0.012, 1.618), (0.012, 1.618), (0.0, 1.648)]))
    feats.append(decal(T + "teeth", [(-0.034, 1.584), (0.034, 1.584), (0.030, 1.593), (-0.030, 1.593)]))
    for k in range(-2, 3):  # the gaps between the teeth
        feats.append(decal(T + f"tooth{k}", [(k * 0.012 - 0.002, 1.570), (k * 0.012 + 0.002, 1.570),
                                             (k * 0.012 + 0.002, 1.606), (k * 0.012 - 0.002, 1.606)]))
    feats = [f for f in feats if f is not None]

    def hair_push(co, s_):
        x, y, z = co
        if y > hy - 0.02 and z < 1.70:  # falls straight down behind, onto the collar
            co.y += 0.02 * cl((1.70 - z) / 0.12)
        co.x *= 1.0 + 0.10 * cl((1.72 - z) / 0.12)
        return co

    hair = shell(T + "hair", faces(("head_top",)), 0.018, "iron_black", rigid="head", push=hair_push, smooth=2,
                 clear=0.014)
    from mathutils.bvhtree import BVHTree
    hbvh = BVHTree.FromPolygons([v.co.copy() for v in hair.data.vertices], [p_.vertices[:] for p_ in hair.data.polygons])

    # the crown: a black band round the brow, spires on top (tallest at the front), all rigid on the head
    NCR = 16
    band_lo, band_hi = 1.735, 1.772
    cr = []
    for k in range(NCR):
        a_ = 2 * math.pi * k / NCR
        d = Vector((math.sin(a_), -math.cos(a_), 0.0))
        rr = []
        for z in (band_lo, band_hi):
            o_ = Vector((0.0, hy, z))
            hits = [h_ for h_ in (hbvh.ray_cast(o_ + d * 0.5, -d)[0], BODY_BVH.ray_cast(o_ + d * 0.5, -d)[0])
                    if h_ is not None]
            r_ = max([(h_ - o_).length for h_ in hits] or [0.10])
            rr.append(o_ + d * (r_ + 0.008))
        cr.append(rr)
    band_rows = [[cr[k][0] for k in range(NCR)] + [cr[0][0].copy()], [cr[k][1] for k in range(NCR)] + [cr[0][1].copy()]]
    band = grid_obj(T + "crown_band", band_rows, lambda r, c: "iron_black")
    weld(band)
    orient_out(band, (0.0, hy))
    rigid(band, "head")
    spires = []
    for k in range(NCR):
        a_ = 2 * math.pi * (k + 0.5) / NCR
        front = max(0.0, math.cos(a_))
        h = 0.035 + 0.055 * front ** 3 + (0.020 if k % 2 == 0 else 0.0)
        p0, p1 = cr[k][1], cr[(k + 1) % NCR][1]
        mid = (p0 + p1) / 2
        out = Vector((mid.x, mid.y - hy, 0)).normalized()
        inn = mid - out * 0.005
        apex = mid - out * 0.003 + Vector((0, 0, h))
        spires.append(rigid(mk(T + f"spire{k}", [p0, p1, inn, apex], [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)],
                               ["iron_black"] * 4), "head"))
    # ghost flames: thin pale wisps curling up out of the crown
    flames = []
    for k, (x, y, h, lean_) in enumerate(((-0.05, -0.02, 0.10, -0.03), (0.05, -0.02, 0.11, 0.03),
                                          (-0.02, 0.03, 0.13, -0.01), (0.025, 0.01, 0.14, 0.02))):
        zb = 1.818
        b0 = Vector((x - 0.012, hy + y, zb))
        b1 = Vector((x + 0.012, hy + y, zb))
        m_ = Vector((x + lean_ * 0.5 - 0.004, hy + y, zb + h * 0.55))
        tip = Vector((x + lean_, hy + y + 0.004, zb + h))
        inn = Vector((x, hy + y + 0.012, zb + 0.01))
        flames.append(rigid(mk(T + f"flame{k}", [b0, b1, m_, tip, inn],
                               [(0, 1, 2), (2, 1, 3), (1, 0, 4), (0, 2, 4), (2, 3, 4), (3, 1, 4)],
                               ["cloth_white"] * 6), "head"))
        bm_ = bmesh.new(); bm_.from_mesh(flames[-1].data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(flames[-1].data); bm_.free()

    # ------------------------------------------------------------ neck: the high collar, the huge cloak
    nk = BV["neck"] if "neck" in BV else BV["head"]
    crows = []
    for r, (z, rad) in enumerate(((1.45, 0.105), (1.52, 0.115), (1.59, 0.135), (1.66, 0.160))):
        row = []
        for c in range(13):
            a_ = D(62 + (360 - 124) * c / 12)  # open in front
            d = Vector((math.sin(a_), -math.cos(a_), 0.0))
            q = Vector((0.0, float(nk.y) + 0.01, z)) + d * rad
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < 0.030:
                q = loc + nrm * 0.030
            if r == 3:
                q.z += 0.025 * (1 if c % 2 else -0.4)  # a spiky top edge
            row.append(q)
        crows.append(row)
    collar = grid_obj(T + "collar", crows, lambda r, c: "iron_black")
    skin_weigh(collar)

    cp = cape(T + "cloak", 0.21, 1.45, lambda c: 0.10 + 0.07 * abs(2 * c - 1) ** 2, lambda t: "cloth_navy",
              "cloth_guardian5_cloak", cols=20, nrow=13, holes=0.035, spread=2.3, bloom=0.26, notch=(0, 0, 1, 2),
              off=0.055)

    # ------------------------------------------------------------ torso: slate chest, ribcage, bone sides, belt
    def chest_mat(fi):
        x, y, z = FC[fi]
        ax = abs(x)
        if ax > 0.105 or (y > yc + 0.02 and ax > 0.06):
            return "bone_ivory"
        return "cloth_slate"

    chest = reclear(shell(T + "chest", faces(("torso",)), 0.026, chest_mat, smooth=4, clear=0.022), 0.022)
    def front_path(pts, n=10):
        out = []
        for k in range(n + 1):
            t = k / n
            x = pts[0][0] + (pts[1][0] - pts[0][0]) * t
            z = pts[0][1] + (pts[1][1] - pts[0][1]) * t + pts[2] * math.sin(math.pi * t)
            hit, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))
            out.append((hit, nrm))
        return out

    ribs = [strip(T + "sternum", front_path(((0.0, 1.43), (0.0, 1.16), 0.0), n=8), 0.018, 0.032, "iron_black")]
    for k, z in enumerate((1.40, 1.345, 1.29, 1.235)):  # ribs sweeping out and down from the sternum
        for sg in (1, -1):
            ribs.append(strip(T + f"rib{k}{'lr'[sg < 0]}", front_path(((sg * 0.006, z), (sg * (0.098 - 0.008 * k),
                                                                                         z - 0.075), 0.022), n=8),
                              0.014, 0.032, "iron_black"))
    beads = [disc(T + f"bead{k}", wrap_out(Vector((0.0, yc - 0.2, z)), 0.040), Vector((0, -1, 0)), 0.017, 0.014,
                  "iron_black", "iron_black", "spine" if z < 1.2 else "chest", n=8)
             for k, z in enumerate((1.17, 1.12, 1.07))]
    belt = strip(T + "belt", trunk_ring(lambda an: 1.010), 0.050, 0.040, "iron_black", closed=True)
    bplate = box(T + "belt_plate", wrap_out(Vector((0.0, yc - 0.2, 1.010)), 0.050), 0.050, 0.006, 0.030,
                 "bone_ivory", "hips")
    bdisc = disc(T + "belt_disc", wrap_out(Vector((0.0, yc - 0.2, 0.950)), 0.066), Vector((0, -1, 0)), 0.020, 0.012,
                 "iron_black", "iron_black", "hips", n=10)

    # ------------------------------------------------------------ shoulders: layered bone pauldrons with fins
    def clear_pt(q, d, it=8):
        for _ in range(it):
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) >= d:
                break
            q = loc + nrm * d
        return q

    def pauldron(s_, R, nl=2):
        J = BV[f"upperarm.{s_}"] + Vector((0, 0, 0.014))
        sg = 1 if s_ == "l" else -1
        X, Y, Z = Vector((sg, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

        def pt(phi, a, r):
            d = X * math.cos(D(phi)) + (Z * math.cos(D(a)) + Y * math.sin(D(a))) * math.sin(D(phi))
            return J + d * r

        objs = []
        rows = [[clear_pt(pt(phi, a, R), 0.032) for a in np.linspace(-lim, lim, 11)]
                for phi, lim in ((40, 80), (60, 92), (80, 100), (100, 104), (116, 100))]
        if sg < 0:
            rows = [list(reversed(r)) for r in rows]
        objs.append(grid_obj(T + f"pauldron_{s_}", rows, lambda r, c: "iron_black" if r == 0 else "bone_ivory"))
        for k in range(nl):
            x0, x1 = 0.030 + 0.042 * k, 0.082 + 0.042 * k
            rr = R * (0.92 - 0.06 * k)
            rows = [[clear_pt(J + X * x + (Z * math.cos(D(a)) + Y * math.sin(D(a))) * rr, 0.028)
                     for a in np.linspace(-112, 112, 11)] for x in (x0, x1)]
            if sg < 0:
                rows = [list(reversed(r)) for r in rows]
            objs.append(grid_obj(T + f"lame{k}_{s_}", rows,
                                 lambda r, c: "iron_black" if c in (0, 9) else "bone_ivory"))
        for o in objs:
            rigid(o, f"upperarm.{s_}")
            for p_ in o.data.polygons:
                p_.use_smooth = True
        # the fin: a tall pointed plate standing up off the pauldron's inner edge, striped black, rigid on the chest
        # (it stays beside the collar when the arm drops)
        x0 = sg * 0.165
        vs = []
        for dx in (0.0, sg * 0.010):
            vs += [Vector((x0 + dx, -0.055, 1.480)), Vector((x0 + dx, 0.070, 1.480)),
                   Vector((x0 + dx + sg * 0.030, 0.035, 1.690)), Vector((x0 + dx + sg * 0.022, -0.025, 1.630))]
        fs = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        fin = mk(T + f"fin_{s_}", [v + Vector((0, yc, 0)) for v in vs], fs,
                 ["bone_ivory", "bone_ivory", "iron_black", "iron_black", "iron_black", "iron_black"])
        bm_ = bmesh.new(); bm_.from_mesh(fin.data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(fin.data); bm_.free()
        for v in fin.data.vertices:
            v.co = clear_pt(v.co, 0.030)
        objs.append(rigid(fin, "chest"))
        return objs

    paul_l = pauldron("l", 0.135)
    paul_r = pauldron("r", 0.135)

    # ------------------------------------------------------------ arms: bone plates, black bands, elbow joints
    def arm_mat(fi):
        x, y, z = FC[fi]
        s_ = "l" if x > 0 else "r"
        e = BV[f"lowerarm.{s_}"]
        if abs(abs(x) - abs(e.x)) < 0.022:
            return "iron_black"
        return "bone_ivory"

    arms = reclear(shell(T + "arms", faces(("upper_arms", "forearms")), 0.022, arm_mat, smooth=3, clear=0.019), 0.019)
    bands, joints = [], []
    for s_ in "lr":
        a, b, w_ = BV[f"upperarm.{s_}"], BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        bands.append(ring(T + f"band_u.{s_}", a, b, 0.30, 0.040, 0.036, "iron_black", n=12))
        bands.append(ring(T + f"band_w.{s_}", b, w_, 0.88, 0.030, 0.032, "iron_black", n=12))
        joints.append(disc(T + f"joint.{s_}", b + Vector((0, -0.050, 0.0)), Vector((0, -1, 0)), 0.024, 0.014,
                           "iron_black", "stone_grey", f"lowerarm.{s_}", n=10))
    hands = shell(T + "gloves", faces(("hands",)), 0.008, "iron_black", clear=0.006)
    decimate(hands, 420)
    reclear(hands, 0.006)

    # ------------------------------------------------------------ legs: bone thighs, grey shins, black knee cops
    def leg_mat(fi):
        z = FC[fi][2]
        return "bone_ivory" if z > 0.56 else "stone_grey"

    legs = reclear(shell(T + "greaves", faces(("legs",)), 0.024, leg_mat, smooth=2, clear=0.020), 0.020)
    decimate(legs, 900)
    reclear(legs, 0.020)
    knees = []
    for s_ in "lr":
        K = BV[f"lowerleg.{s_}"]
        fs = [i for i in range(nF) if REGION[i] == "legs" and (Vector(FC[i]) - K).length < 0.085 and FC[i][1] < K.y]

        def knee_push(co, si, K=K):
            dz = co.z - K.z
            co.y -= 0.022 * max(0.0, 1 - abs(dz) / 0.06) * max(0.0, 1 - abs(co.x - K.x) / 0.05)  # a ridge
            return co

        knees.append(shell(T + f"knee.{s_}", fs, 0.040, "iron_black", rigid=f"lowerleg.{s_}", push=knee_push, smooth=1,
                           clear=0.034))
    feet = reclear(shell(T + "sabatons", faces(("feet",)), 0.022, "bone_ivory", smooth=1, clear=0.018), 0.018)
    straps = []
    for s_ in "lr":
        straps.append(ring(T + f"ankle.{s_}", BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"], 0.88, 0.030, 0.034,
                           "iron_black", n=12))
        straps.append(ring(T + f"instep.{s_}", BV[f"foot.{s_}"], BV[f"toes.{s_}"], 0.45, 0.024, 0.030,
                           "iron_black", n=12))

    slate = lambda t, x: "cloth_slate"
    charc = lambda t, x: "robe_charcoal"
    s_fc = hang(T + "panel_fc", D(-13), D(13), 0.975, lambda c: 0.13 + 0.02 * abs(2 * c - 1), slate,
                "cloth_guardian5_fc", 0.85, leg_side="both", cols=4, nrow=16, flat=True, jit=0.02, notch=(0, 0, 1),
                off0=0.050, teeth=0.05)
    s_fl = hang(T + "panel_fl", D(11), D(50), 0.985, lambda c: 0.34 + 0.06 * c, charc, "cloth_guardian5_fl", 0.9,
                leg_side="l", cols=6, nrow=12, flat=True, jit=0.04, notch=(0, 0, 1, 2), off0=0.042)
    s_fr = hang(T + "panel_fr", D(-50), D(-11), 0.985, lambda c: 0.40 - 0.06 * c, charc, "cloth_guardian5_fr", 0.9,
                leg_side="r", cols=6, nrow=12, flat=True, jit=0.04, notch=(0, 0, 1, 2), off0=0.042)
    s_l = hang(T + "panel_l", D(46), D(122), 0.985, lambda c: 0.42, charc, "cloth_guardian5_l", 0.7, nrow=10,
               off0=0.036, jit=0.04, notch=(0, 0, 1, 2))
    s_r = hang(T + "panel_r", D(-122), D(-46), 0.985, lambda c: 0.42, charc, "cloth_guardian5_r", 0.7, nrow=10,
               off0=0.036, jit=0.04, notch=(0, 0, 1, 2))
    s_b = hang(T + "panel_b", D(118), D(242), 0.985, lambda c: 0.36, charc, "cloth_guardian5_b", 0.5, nrow=10,
               off0=0.036, jit=0.04, notch=(0, 0, 1))

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_guardian5_skull", "head", "armour", nm(skull, feats, hair, band, spires, flames),
         ["head_top", "face_upper", "face_lower"], {"hides_slots": ["hair"]}),
        ("neck_guardian5_cloak", "neck", "cloak", nm(collar, cp), ["neck"]),
        ("torso_guardian5_chest", "torso", "armour", nm(chest, ribs, beads, belt, bplate, bdisc), ["torso"]),
        ("shoulder_l_guardian5_pauldron", "shoulder_l", "armour", nm(paul_l), []),
        ("shoulder_r_guardian5_pauldron", "shoulder_r", "armour", nm(paul_r), []),
        ("arms_guardian5_plate", "arms", "armour", nm(arms, bands, joints), ["upper_arms", "forearms"]),
        ("hands_guardian5_gloves", "hands", "underclothes", nm(hands), ["hands"]),
        ("legs_guardian5_greaves", "legs", "armour", nm(legs, knees), ["legs"]),
        ("feet_guardian5_sabatons", "feet", "armour", nm(feet, straps), ["feet"]),
        ("skirt_guardian5_tassets", "skirt", "cloak", nm(s_fc, s_fl, s_fr, s_l, s_r, s_b), []),
    ]
    PIECES.extend(pieces)
    OUTFITS["guardian5"] = {"pieces": [p[0] for p in pieces],
                            "default_build": {"lean": 0.7, "narrow_waist": 0.3, "broad": 0.3}, "scale": 1.2}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_guardian5_skull": nm(skull, hair, band), "neck_guardian5_cloak": nm(collar),
        "torso_guardian5_chest": nm(chest, ribs, belt), "arms_guardian5_plate": nm(arms, bands),
        "hands_guardian5_gloves": nm(hands), "legs_guardian5_greaves": nm(legs),
        "feet_guardian5_sabatons": nm(feet, straps)})
    log("guardian5 tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_guardian5_build()
