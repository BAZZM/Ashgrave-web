"""Outfit set `bandit` (docs/art-to-3d/inputs4/foe_bandit_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a lean hooded cut-throat. A tall peaked navy hood, the face lost in black shadow, the lower face wrapped; a big
navy scarf over both shoulders falling in a V to the chest, its torn ends hanging down the right side to mid-thigh.
A ragged bone-white long-sleeved tunic, crossed by two dark leather bandoliers and wrapped with belts at the waist (one
slung low), its torn skirt hanging to the knees in front and behind (short on the right side), a dark strap hanging
at the front and a pouch on the right hip. A dark band round the right upper arm; navy forearm wraps with a grey cuff
and dark bindings; navy fingerless gloves. Navy trousers with dark grey knee pads, two straps round the right thigh;
navy foot wraps with grey bindings, the toes bare.

Pieces (all objects prefixed bandit_):
  head_bandit_hood      cloak         hood, its dark lining, the face in shadow, the navy face wrap   (hides hair)
  neck_bandit_scarf     cloak         cowl over the neck, the shoulder drape, the torn hanging ends (chain)
  torso_bandit_tunic    underclothes  bone tunic, two crossed bandoliers, three belts, hip pouch
  arms_bandit_sleeves   underclothes  bone sleeves, dark arm band (right), navy forearm wraps with cuff + bindings
  hands_bandit_gloves   underclothes  navy fingerless gloves (bare finger tips)
  legs_bandit_trousers  underclothes  navy trousers, knee pads (rigid, lower leg), two thigh straps (right)
  feet_bandit_wraps     underclothes  navy foot wraps with grey bindings, bare toes
  skirt_bandit_tunic    cloak         torn bone tunic skirt: front, right (short) and back panels + hanging strap (chains)
"""


def _bandit_face6(name, items):
    """The slot-"face" piece seen in the hood's opening: one object, rigid to `head`. items are
    ("grid", [theta], [z or f(theta)], off, material, [objects][, pad]) or ("poly", [(theta, z)], off, material, [objects]);
    a point (theta deg round the head's vertical axis, 0 = straight ahead, + = the figure's left; z) is cast from
    outside onto the body and the given objects of the hood piece, then set `off` proud of the outermost."""
    import math
    from mathutils.bvhtree import BVHTree
    HEX = {"shadow": "#121317", "ember": "#FF6A1A", "eyes": "#1A1A22", "skin_bare": "#9C7A66",
           "cloth_indigo": "#2E3A55", "cloth_slate": "#5C6576"}
    cache = {}

    def trees(objs):
        k = tuple(o.name for o in objs)
        if k not in cache:
            cache[k] = [BODY_BVH] + [BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices],
                                                          [tuple(p_.vertices) for p_ in o.data.polygons]) for o in objs]
        return cache[k]

    def cast(th, z, off, objs, pad=0.0):
        t = math.radians(th)
        d = Vector((math.sin(t), -math.cos(t), 0.0))
        o = Vector((0.0, 0.0, z)) + d * 0.5
        best = 0.42
        for k, tr in enumerate(trees(objs)):
            loc, _, _, dist = tr.ray_cast(o, -d, 0.5)
            if loc is not None and dist - (pad if k == 0 else 0.0) < best:
                best = dist - (pad if k == 0 else 0.0)  # pad: count the bare skin as that much proud
        return o - d * (best - off)

    vs, fs, ms = [], [], []
    for it in items:
        i0 = len(vs)
        if it[0] == "grid":
            _, ths, zs, off, m, objs = it[:6]
            pad = it[6] if len(it) > 6 else 0.0
            for z in zs:
                vs.extend(cast(th, z(th) if callable(z) else z, off, objs, pad) for th in ths)
            n = len(ths)
            for r in range(len(zs) - 1):
                for c in range(n - 1):
                    fs.append((i0 + r * n + c, i0 + r * n + c + 1, i0 + (r + 1) * n + c + 1, i0 + (r + 1) * n + c))
                    ms.append(m)
        else:
            _, pts, off, m, objs = it
            vs.extend(cast(th, z, off, objs) for th, z in pts)
            n = len(pts)
            vs.append(cast(sum(p_[0] for p_ in pts) / n, sum(p_[1] for p_ in pts) / n, off, objs))
            for k in range(n):
                fs.append((i0 + n, i0 + k, i0 + (k + 1) % n))
                ms.append(m)
    for k, f in enumerate(fs):  # every face looks out of the hood
        cen = sum((vs[i] for i in f), Vector()) / len(f)
        nrm = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]])
        if nrm.dot(Vector((cen.x, cen.y, 0.0))) < 0:
            fs[k] = tuple(reversed(f))
    names = sorted(set(ms))
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], fs)
    for n_ in names:
        m_ = bpy.data.materials.get(n_)
        if m_ is None:
            m_ = bpy.data.materials.new(n_)
            m_.diffuse_color = ns["lin"](HEX[n_])
            m_.use_nodes = True
            b_ = m_.node_tree.nodes.get("Principled BSDF")
            if b_:
                b_.inputs["Base Color"].default_value = ns["lin"](HEX[n_])
                b_.inputs["Roughness"].default_value = 0.9
        me.materials.append(m_)
    for p_, m in zip(me.polygons, ms):
        p_.material_index = names.index(m)
        p_.use_smooth = True
    me.update()
    o = ns["new_obj"](name, me)
    o.vertex_groups["head"].add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return o


def _bandit_build():
    import math as _m
    import random as _r

    import bmesh as _bm

    rng = _r.Random(44)
    lin = ns["lin"]
    new_obj = ns["new_obj"]
    wrap_out, body_weights = ns["wrap_out"], ns["body_weights"]
    Dg = _m.radians
    V = Vector

    # ------------------------------------------------------------ materials (get-or-create by name)
    def getmat(n, hexc):
        m_ = bpy.data.materials.get(n) or bpy.data.materials.new(n)
        m_.diffuse_color = lin(hexc)
        m_.use_nodes = True
        b_ = m_.node_tree.nodes.get("Principled BSDF")
        if b_:
            b_.inputs["Base Color"].default_value = lin(hexc)
            b_.inputs["Roughness"].default_value = 0.9
        MAT[n] = m_
        if n not in MNAMES:
            MNAMES.append(n)

    getmat("cloth_indigo", "#2E3A55")   # the hood, scarf, trousers and wraps: a blue navy, lighter than cloth_navy
    getmat("cloth_ash", "#B4B2AC")      # grey tear patches on the white cloth
    getmat("cloth_white", "#F3F1EB")    # the tunic: the art's clear white (cloth_bone #DAD5C8 renders mid-grey)
    getmat("iron_dark", "#666D7A")      # knee pads
    getmat("skin_bare", "#9C7A66")      # finger tips and toes (the body's own skin colour)

    yc = float(BV["spine"].y)

    def faces_in(*regs):
        return [i for i in range(nF) if REGION[i] in regs]

    def skin_weights(o):
        for v in o.data.vertices:
            bw = body_weights(v.co)
            for j in np.nonzero(bw > 1e-3)[0]:
                o.vertex_groups[GN[j]].add([v.index], float(bw[j]), "REPLACE")

    def set_weights(o, final):
        for k, w in final.items():
            g_ = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
            for vi in np.nonzero(w > 0.003)[0]:
                g_.add([int(vi)], float(w[vi]), "REPLACE")

    def weld(o, d=1e-4):
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.remove_doubles(b_, verts=b_.verts[:], dist=d)
        b_.to_mesh(o.data); b_.free()

    def ribbon(name, pts, width, off, mat, closed=False):
        """A flat band lying on the body along pts (surface points), `width` wide, `off` off the skin."""
        n = len(pts)
        rows = []
        for i, p_ in enumerate(pts):
            a_ = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
            b_ = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
            tg = (b_ - a_).normalized()
            _, nrm, _, _ = BODY_BVH.find_nearest(p_)
            sd = tg.cross(nrm).normalized()
            rows.append([wrap_out(p_ + sd * width / 2, off), wrap_out(p_ - sd * width / 2, off)])
        if closed:
            rows.append([q.copy() for q in rows[0]])
        o = grid_obj(name, rows, (lambda r, c: mat) if isinstance(mat, str) else mat)
        if closed:
            weld(o)
        skin_weights(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    def join(name, objs):
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        objs[0].name = name
        objs[0].data.name = name
        return objs[0]

    def ring_at(z_of_ang, n=20, cx=0.0, cy=None):
        """Points round the trunk: horizontal rays in toward the spine axis, z per angle (0 = front, +90 = left)."""
        cy = yc if cy is None else cy
        out = []
        for k in range(n):
            an = 2 * _m.pi * k / n
            z = z_of_ang(an)
            d = V((_m.sin(an), -_m.cos(an), 0.0))
            hit, _, _, _ = BODY_BVH.ray_cast(V((cx, cy, z)) + d * 0.6, -d)
            out.append(hit if hit is not None else V((cx, cy, z)) + d * 0.15)
        return out

    def ring_out(cen, axis, n=16, r_max=0.3):
        """Points round a limb: rays from the limb's axis outward (they meet its own skin first)."""
        axis = axis.normalized()
        u = axis.cross(V((0, 0, 1)) if abs(axis.z) < 0.9 else V((1, 0, 0))).normalized()
        w = axis.cross(u)
        out = []
        for k in range(n):
            an = 2 * _m.pi * k / n
            d = u * _m.cos(an) + w * _m.sin(an)
            hit, _, _, _ = BODY_BVH.ray_cast(cen, d, r_max)
            out.append(hit if hit is not None else cen + d * 0.07)
        return out

    def strap_path(x0, z0, x1, z1, n=16):
        """A bandolier from the shoulder top (x0, z0) to the hip (x1, z1): down the back, over the shoulder, down the
        front. Rays from above at the shoulder turning to horizontal (front / back) below it."""
        side = []
        for front in (True, False):
            pts = []
            for k in range(n + 1):
                t = k / n
                x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
                a_ = (_m.pi / 2) * min(1.0, t / 0.2)
                d = V((0.0, (-1 if front else 1) * _m.sin(a_), _m.cos(a_)))
                tgt = V((x, yc, z))
                hit, _, _, _ = BODY_BVH.ray_cast(tgt + d * 0.6, -d)
                pts.append(hit if hit is not None else tgt + d * 0.12)
            side.append(pts)
        return list(reversed(side[1]))[:-1] + side[0]

    # ------------------------------------------------------------ head: hood, lining, face shadow, face wrap
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.62:  # the rim reaches well forward over the face
            co.y -= 0.075 * max(0.0, (z - 1.62) / 0.18) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.60:  # roomy at the back
            co.y += 0.025
        co.z += 0.075 * max(0.0, (z - 1.73) / 0.10) ** 1.6  # a tall point on top
        co.y += 0.03 * max(0.0, (z - 1.76) / 0.08) ** 1.5  # the point leans back a little
        co.x *= 1.0 + 0.12 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)
        return co

    hood_f = [i for i in range(nF) if cls[i] == "hood"]
    hood = shell("bandit_hood", hood_f, lambda s_: 0.044 + 0.014 * max(0.0, P[s_][2] - 1.70) / 0.1, "cloth_indigo",
                 push=hood_push, smooth=3, clear=0.035)
    lining = shell("bandit_hood_lining", hood_f, lambda s_: 0.030 + 0.014 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=hood_push, smooth=3, clear=0.022)
    for p_ in lining.data.polygons:
        p_.flip()
    face = shell("bandit_face", faces_in("face_upper"), 0.010, "shadow", smooth=2, clear=0.006)
    mask = shell("bandit_mask", faces_in("face_lower"),
                 lambda s_: 0.026 + 0.012 * float(np.clip((1.66 - P[s_][2]) / 0.08, 0, 1)), "cloth_indigo",
                 smooth=8, clear=0.018, flat_top=1.668)
    # the face piece (slot face): a band of skin round the eyes, two dark eyes, the wrap's doubled top band
    _fi = [("grid", [-60, -48, -36, -24, -12, 0, 12, 24, 36, 48, 60], [1.660, 1.690, 1.720, 1.745, 1.768], 0.005, "skin_bare", [face], 0.011),
           ("grid", [-60, -48, -36, -24, -12, 0, 12, 24, 36, 48, 60], [1.628, 1.648, 1.665], 0.006, "cloth_indigo", [face, mask])]
    _eye = [(7, 1.711), (15, 1.724), (26, 1.730), (35, 1.727), (27, 1.715), (15, 1.707)]  # an almond slit, the outer corner lifted
    for sg in (1, -1):
        _fi.append(("poly", [(sg * a_, z_) for a_, z_ in _eye], 0.009, "eyes", [face]))
    face6 = _bandit_face6("bandit_face6", _fi)

    # ------------------------------------------------------------ neck: cowl, shoulder drape, hanging torn ends
    cowl = shell("bandit_cowl", faces_in("neck"), 0.032, "cloth_indigo", smooth=3, clear=0.024)

    def drape():
        ncol, nrow = 28, 6
        reach = [nrow - rng.choice((0, 0, 1, 1, 2)) for _ in range(ncol)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol + 1):
                th = 2 * _m.pi * c / ncol
                fr, bk, sd = max(0.0, _m.cos(th)), max(0.0, -_m.cos(th)), _m.sin(th) ** 2
                drop = 0.27 * fr ** 2.5 + 0.10 * sd + 0.20 * bk ** 2
                rad = 0.085 + t * (0.16 * sd + 0.11 * fr + 0.12 * bk)
                z = 1.565 - t * drop - 0.03 * t * sd
                p_ = V((_m.sin(th) * rad, -_m.cos(th) * rad * 0.95 + 0.012, z))
                off = 0.032 + 0.030 * t + 0.014 * t * _m.sin(5 * th + 1.3) + 0.006 * _m.sin(11 * th)
                row.append(wrap_out(p_, off))
            rows.append(row)
        o = grid_obj("bandit_drape", rows, lambda r, c: "cloth_indigo", keep_face=lambda r, c: r < reach[c])
        weld(o)
        skin_weights(o)
        return o

    drp = drape()

    # the torn ends: strips falling from under the drape down the front of the right side to mid-thigh
    def tails():
        ncol, nrow = 7, 11
        ztop, zbot = 1.40, 0.62
        xs0 = [-0.070 - 0.020 * c for c in range(ncol + 1)]
        reach = [nrow - 3, nrow - 1, nrow, nrow, nrow - 1, nrow - 2, nrow - 4]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            z = ztop + (zbot - ztop) * t
            row = []
            for c in range(ncol + 1):
                x = xs0[c] - 0.06 * t ** 1.5 + 0.006 * _m.sin(c * 2.1 + r)
                zz = max(z, 1.0)
                hit, _, _, _ = BODY_BVH.ray_cast(V((x, -0.6, zz)), V((0, 1, 0)))
                y = (hit.y if hit is not None else -0.14) - (0.046 + 0.016 * (1.40 - zz) / 0.4)
                p_ = V((x, y, zz))
                if z < 1.0:  # below the belts: hang outward past the skirt
                    d = V((p_.x, p_.y - yc, 0)).normalized()
                    p_ = p_ + d * (0.03 + 0.30 * (1.0 - z)) + V((0, 0, z - zz))
                row.append(p_)
            rows.append(row)
        o = grid_obj("bandit_tails", rows, lambda r, c: "cloth_indigo", keep_face=lambda r, c: r < reach[c])
        js = [rows[round(k * nrow / 4)][ncol // 2].copy() for k in range(5)]
        ch = add_chain("cloth_bandit_tail", js, "chest")
        co = np.array([v.co[:] for v in o.data.vertices])
        u = np.clip((ztop - co[:, 2]) / (ztop - zbot), 0, 1.2) * len(ch)
        top = np.clip(1 - (ztop - co[:, 2]) / 0.10, 0, 1)  # the top sits on the chest
        ws, tot = {}, np.zeros(len(co))
        for j, n in enumerate(ch):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == len(ch) - 1:
                w = np.where(u > len(ch) - 0.5, 1.0, w)
            ws[n] = w; tot += w
        leg = 0.6 * np.clip((0.98 - co[:, 2]) / 0.15, 0, 1)
        hipw = 0.5 * np.clip((1.10 - co[:, 2]) / 0.1, 0, 1) * np.clip((co[:, 2] - 0.90) / 0.1, 0, 1)
        final = {"chest": top}
        rest = (1 - top)
        final["upperleg.r"] = rest * leg
        final["hips"] = rest * (1 - leg) * hipw
        for n, w in ws.items():
            final[n] = rest * (1 - leg) * (1 - hipw) * w / np.maximum(tot, 1e-9)
        set_weights(o, final)
        return o

    tl = tails()

    # ------------------------------------------------------------ torso: tunic, bandoliers, belts, pouch
    def patchy(fi):  # white with grey tear patches (a smooth 3D pattern, so the patches are blobs, not speckles)
        x, y, z = FC[fi]
        v = _m.sin(x * 31 + 1.3) * _m.sin(z * 23 + 0.4) * _m.sin(y * 37 + 0.7) + 0.35 * _m.sin(x * 11 + z * 17)
        return "cloth_ash" if v > 0.42 else "cloth_white"

    tunic = shell("bandit_tunic", faces_in("torso"), 0.010, patchy, smooth=3, clear=0.007)
    strapA = ribbon("bandit_strap_a", strap_path(0.125, 1.47, -0.15, 0.99), 0.034, 0.019, "leather")
    strapB = ribbon("bandit_strap_b", strap_path(-0.125, 1.47, 0.15, 0.99), 0.030, 0.024, "leather")
    belt1 = ribbon("bandit_belt_1", ring_at(lambda an: 1.005, 22), 0.040, 0.030, "leather", closed=True)
    belt2 = ribbon("bandit_belt_2", ring_at(lambda an: 1.075, 22), 0.026, 0.024, "leather", closed=True)
    belt3 = ribbon("bandit_belt_3", ring_at(lambda an: 0.965 + 0.035 * _m.sin(an), 22), 0.034, 0.036, "leather",
                   closed=True)  # slung: high on the left hip, low on the right

    def box(name, cen, ax_out, size, mat, bone):
        """A small box (pouch) at cen, its back face toward the body (ax_out = outward)."""
        b_ = _bm.new()
        _bm.ops.create_cube(b_, size=1.0)
        up = V((0, 0, 1))
        side = up.cross(ax_out).normalized()
        for v in b_.verts:
            x, y, z = v.co
            v.co = cen + side * x * size[0] + ax_out * y * size[1] + up * z * size[2]
        for f_ in b_.faces:
            f_.material_index = MNAMES.index(mat)
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for m_ in MNAMES:
            me.materials.append(MAT[m_])
        o = new_obj(name, me)
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        return o

    an = Dg(-62)
    dd = V((_m.sin(an), -_m.cos(an), 0))
    hit, _, _, _ = BODY_BVH.ray_cast(V((0, yc, 0.95)) + dd * 0.6, -dd)
    pouch = box("bandit_pouch", hit + dd * 0.068, dd, (0.075, 0.04, 0.085), "leather", "hips")
    flap = box("bandit_pouch_flap", hit + dd * 0.090 + V((0, 0, 0.025)), dd, (0.080, 0.012, 0.045), "cloth_ash", "hips")

    # ------------------------------------------------------------ arms: sleeves, arm band, forearm wraps
    sleeves = shell("bandit_sleeves", faces_in("upper_arms"), 0.010, patchy, smooth=2, clear=0.007)
    fa = faces_in("forearms")

    wraps = shell("bandit_wraps", fa, 0.015, "cloth_indigo", smooth=1, clear=0.010)
    binds = []
    for sd_ in "lr":  # a grey cuff over the sleeve's end, then three dark bindings down the wraps
        a_, b_ = BV[f"lowerarm.{sd_}"], BV[f"wrist.{sd_}"]
        for k, (ax, wd, off, mt) in enumerate(((0.515, 0.040, 0.024, "cloth_slate"), (0.585, 0.016, 0.020, "leather"),
                                              (0.640, 0.016, 0.020, "leather"), (0.695, 0.016, 0.020, "leather"))):
            t_ = (ax - abs(a_.x)) / (abs(b_.x) - abs(a_.x))
            binds.append(ribbon(f"bandit_bind_{sd_}{k}", ring_out(a_.lerp(b_, t_), b_ - a_, 14), wd, off, mt,
                                closed=True))
    binds = join("bandit_arm_binds", binds)
    ua, el = BV["upperarm.r"], BV["lowerarm.r"]
    t_ = (0.31 - abs(ua.x)) / (abs(el.x) - abs(ua.x))
    band = ribbon("bandit_armband", ring_out(ua.lerp(el, t_), el - ua, 16), 0.036, 0.022, "leather", closed=True)

    # ------------------------------------------------------------ hands: fingerless gloves
    hfi = faces_in("hands")
    hx = abs(BV["hand.l"].x)
    hmax = float(max(abs(FC[i][0]) for i in hfi))
    hy = float(BV["hand.l"].y)

    def glove_mat(fi):
        x, y, z = FC[fi]
        ax = abs(x)
        if ax > hx + 0.55 * (hmax - hx):
            return "skin_bare"
        if y < hy - 0.045 and ax > hx + 0.035:  # the thumb's tip
            return "skin_bare"
        return "cloth_indigo"

    gloves = shell("bandit_gloves", hfi, 0.005, glove_mat)
    decimate(gloves, 420)
    for v in gloves.data.vertices:  # decimation pulls some vertices into the skin: put them back out
        loc, nrm, _, _ = BODY_BVH.find_nearest(v.co)
        if (v.co - loc).dot(nrm) < 0.004:
            v.co = loc + nrm * 0.004

    # ------------------------------------------------------------ legs: trousers, knee pads, thigh straps
    trousers = shell("bandit_trousers", faces_in("legs"), 0.010, "cloth_indigo", smooth=2, clear=0.007)
    pads = []
    for s_ in "lr":
        kx, kz = BV[f"lowerleg.{s_}"].x, BV[f"lowerleg.{s_}"].z + 0.010
        near = P[(np.abs(P[:, 2] - kz) < 0.05) & (np.abs(P[:, 0] - kx) < 0.07)]
        ky = float(near[:, 1].min()) - 0.020
        rows = []
        for e_ in (0, 30, 55, 75, 90):
            r_ = _m.sin(Dg(e_)) * 0.068 if e_ else 0.0
            rows.append([V((kx + _m.sin(Dg(360) * k / 10) * r_ * 0.95,
                            ky - 0.034 * _m.cos(Dg(e_)) + 0.014, kz + _m.cos(Dg(360) * k / 10) * r_ * 1.15))
                         for k in range(11)])
        o = grid_obj(f"bandit_kneepad.{s_}", rows, lambda r, c: "iron_dark")
        o.vertex_groups[f"lowerleg.{s_}"].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        weld(o)
        pads.append(o)
    thigh = []
    for k, z0 in enumerate((0.80, 0.71)):
        sel = (VW[:, gi["upperleg.r"]] > 0.6) & (np.abs(P[:, 2] - z0) < 0.015)
        cen = V(P[sel].mean(0))
        cen.z = z0
        thigh.append(ribbon(f"bandit_thighstrap_{k}", ring_out(cen, V((0, 0, 1)), 16, 0.2), 0.026, 0.021, "leather",
                            closed=True))

    # ------------------------------------------------------------ feet: wraps with bindings, bare toes
    toe_y = float(BV["toes.l"].y)

    def foot_mat(fi):
        x, y, z = FC[fi]
        if y < toe_y - 0.012 and z < 0.07:
            return "skin_bare"
        return "cloth_indigo"

    feet = shell("bandit_feet", faces_in("feet"), 0.012, foot_mat, smooth=1, clear=0.009)
    fb = []
    for sd_ in "lr":  # grey bindings up the shin (the top one hides the trousers' edge), a dark one over the instep
        a_, b_ = BV[f"lowerleg.{sd_}"], BV[f"foot.{sd_}"]
        for k, (z, wd, off, mt) in enumerate(((0.262, 0.036, 0.022, "cloth_slate"), (0.205, 0.022, 0.019, "cloth_slate"),
                                             (0.150, 0.022, 0.019, "cloth_slate"))):
            t_ = (a_.z - z) / (a_.z - b_.z)
            fb.append(ribbon(f"bandit_fbind_{sd_}{k}", ring_out(a_.lerp(b_, t_), b_ - a_, 14), wd, off, mt, closed=True))
        f_, t2 = BV[f"foot.{sd_}"], BV[f"toes.{sd_}"]
        fb.append(ribbon(f"bandit_fbind_{sd_}x", ring_out(f_.lerp(t2, 0.55), t2 - f_, 14, 0.15), 0.022, 0.017, "leather",
                         closed=True))
    fb = join("bandit_foot_binds", fb)

    # ------------------------------------------------------------ skirt: torn tunic panels on chains
    Z0 = 1.00

    def leg_follow(co, side, z0, fmax, back=False, z_full=0.70):
        """Leg-follow weights (as make_heir_clothes.leg_follow): weight on the upperleg of each leg in `side` for
        vertices over that thigh and in front of it (behind it if back), growing down the panel to `fmax` at mid-thigh,
        shared with the lowerleg below the knee. Returns ({bone: w}, sum)."""
        out, tot = {}, np.zeros(len(co))
        if not fmax:
            return out, tot
        for s_ in side:
            a_, b_ = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"]
            tz = np.clip((a_.z - co[:, 2]) / (a_.z - b_.z), 0, 1.4)
            xt, yt = a_.x + (b_.x - a_.x) * tz, a_.y + (b_.y - a_.y) * tz
            over = np.clip(1 - (np.abs(co[:, 0] - xt) - 0.05) / 0.10, 0, 1)
            gate = np.clip(((co[:, 1] - yt) if back else (yt - co[:, 1])) / 0.06 + 0.5, 0, 1)
            down = np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
            w = fmax * over * gate * down
            low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
            out[f"upperleg.{s_}"] = w - low
            out[f"lowerleg.{s_}"] = low
            tot += w
        sc_ = np.where(tot > 0.95, 0.95 / np.maximum(tot, 1e-9), 1.0)
        for k_ in out:
            out[k_] = out[k_] * sc_
        return out, tot * sc_

    def panel(name, a0, a1, hem_z, chain, leg_share, step=9.0, nrow=10, base_off=0.018, mat=None, tear_deep=3,
              side="lr", back=False):
        cols = max(2, int(round((a1 - a0) / Dg(step))))
        hem = [hem_z + rng.uniform(-0.05, 0.05) + (0.07 if c % 3 == 1 else 0.0) for c in range(cols + 1)]
        tops = []
        for c in range(cols + 1):
            an_ = a0 + (a1 - a0) * c / cols
            d = V((_m.sin(an_), -_m.cos(an_), 0))
            h_, _, _, _ = BODY_BVH.ray_cast(V((0, yc, Z0)) + d * 0.6, -d)
            tops.append((h_ if h_ is not None else V((0, yc, Z0)) + d * 0.15, d, an_))
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c, (h_, d, an_) in enumerate(tops):
                z = Z0 + (hem[c] - Z0) * t
                drop = Z0 - z
                g = 0.30 * _m.sin(an_) ** 2 + 0.22 * _m.cos(an_) ** 2
                p_ = V((h_.x, h_.y, z)) + d * (base_off + g * drop + 0.006 * _m.sin(c * 2.3 + r) * t)
                row.append(p_)
            rows.append(row)
        tear = {c: nrow - rng.choice([0, 0] + list(range(1, tear_deep + 1))) for c in range(cols)}
        mf = mat or (lambda r, c: "cloth_ash" if (r / nrow > 0.5 and rng.random() < (r / nrow - 0.5) * 0.8)
                     else "cloth_white")
        o = grid_obj(name, rows, mf, keep_face=lambda r, c: r < tear[c])
        mid = cols // 2
        js = [rows[round(k * nrow / 4)][mid].copy() for k in range(5)]
        ch = add_chain(chain, js, "hips")
        co = np.array([v.co[:] for v in o.data.vertices])
        zb = sum(hem) / len(hem)
        nb = len(ch)
        u = np.clip((Z0 - co[:, 2]) / max(Z0 - zb, 1e-3), 0, 1.3) * nb
        hipw = np.clip(1 - (Z0 - co[:, 2]) / 0.07, 0, 1)
        ws, tot = {}, np.zeros(len(co))
        for j, n in enumerate(ch):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            ws[n] = w; tot += w
        legw, lsum = leg_follow(co, side, Z0, leg_share, back=back)
        rest = (1 - hipw) * (1 - lsum)
        final = {"hips": hipw}
        for k_, w in ws.items():
            final[k_] = w / np.maximum(tot, 1e-9) * rest
        for k_, w in legw.items():
            final[k_] = w * (1 - hipw)
        s_ = sum(final.values())
        for k_ in final:
            final[k_] = final[k_] / np.maximum(s_, 1e-9)
        set_weights(o, final)
        return o

    # leg-follow: each front panel follows only its own thigh (the split at 9 deg is between the legs); the back
    # panel follows both trailing legs, softer
    sk_front = panel("bandit_skirt_front", Dg(9), Dg(100), 0.46, "cloth_bandit_front", 0.85, tear_deep=4, side="l")
    sk_right = panel("bandit_skirt_right", Dg(-100), Dg(-9), 0.76, "cloth_bandit_right", 0.85, nrow=6, side="r")
    sk_back = panel("bandit_skirt_back", Dg(104), Dg(256), 0.52, "cloth_bandit_back", 0.45, tear_deep=4, back=True)
    sk_strap = panel("bandit_skirt_strap", Dg(-24), Dg(-15), 0.62, "cloth_bandit_strap", 0.85, step=6, nrow=6,
                     base_off=0.040, mat=lambda r, c: "leather", tear_deep=0, side="r")

    # ------------------------------------------------------------ register
    for o in (hood, lining, face, mask, cowl, drp, tl, tunic, strapA, strapB, belt1, belt2, belt3, pouch, flap, sleeves,
              wraps, band, gloves, trousers, feet, sk_front, sk_right, sk_back, sk_strap, *pads, *thigh, binds, fb):
        o.data.update()
    PIECES.extend([
        ("head_bandit_hood", "head", "cloak", ["bandit_hood", "bandit_hood_lining", "bandit_face", "bandit_mask"],
         ["head_top", "face_upper", "face_lower"], {"hides_slots": ["hair"]}),
        ("head_bandit_face", "face", "underclothes", ["bandit_face6"], ["face_upper", "face_lower"]),
        ("neck_bandit_scarf", "neck", "cloak", ["bandit_cowl", "bandit_drape", "bandit_tails"], ["neck"]),
        ("torso_bandit_tunic", "torso", "underclothes", ["bandit_tunic", "bandit_strap_a", "bandit_strap_b",
                                                         "bandit_belt_1", "bandit_belt_2", "bandit_belt_3",
                                                         "bandit_pouch", "bandit_pouch_flap"], ["torso"]),
        ("arms_bandit_sleeves", "arms", "underclothes", ["bandit_sleeves", "bandit_wraps", "bandit_armband", "bandit_arm_binds"],
         ["upper_arms", "forearms"]),
        ("hands_bandit_gloves", "hands", "underclothes", ["bandit_gloves"], ["hands"]),
        ("legs_bandit_trousers", "legs", "underclothes", ["bandit_trousers", "bandit_kneepad.l", "bandit_kneepad.r",
                                                          "bandit_thighstrap_0", "bandit_thighstrap_1"], ["legs"]),
        ("feet_bandit_wraps", "feet", "underclothes", ["bandit_feet", "bandit_foot_binds"], ["feet"]),
        ("skirt_bandit_tunic", "skirt", "cloak", ["bandit_skirt_front", "bandit_skirt_right", "bandit_skirt_back",
                                                  "bandit_skirt_strap"], []),
    ])
    OUTFITS["bandit"] = {"pieces": ["head_bandit_hood", "head_bandit_face", "neck_bandit_scarf", "torso_bandit_tunic",
                                    "arms_bandit_sleeves", "hands_bandit_gloves", "legs_bandit_trousers",
                                    "feet_bandit_wraps", "skirt_bandit_tunic"],
                         "default_build": {"lean": 0.3, "broad": 0.3}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({"head_bandit_hood": ["bandit_hood", "bandit_face", "bandit_mask"], "head_bandit_face": ["bandit_face6"],
               "neck_bandit_scarf": ["bandit_cowl", "bandit_drape"],
               "torso_bandit_tunic": ["bandit_tunic", "bandit_strap_a", "bandit_strap_b", "bandit_belt_1",
                                      "bandit_belt_2", "bandit_belt_3"],
               "arms_bandit_sleeves": ["bandit_sleeves", "bandit_wraps", "bandit_armband", "bandit_arm_binds"],
               "hands_bandit_gloves": ["bandit_gloves"],
               "legs_bandit_trousers": ["bandit_trousers", "bandit_thighstrap_0", "bandit_thighstrap_1"],
               "feet_bandit_wraps": ["bandit_feet", "bandit_foot_binds"]})
    tot = 0
    for o in (hood, lining, face, mask, cowl, drp, tl, tunic, strapA, strapB, belt1, belt2, belt3, pouch, flap, sleeves,
              wraps, band, gloves, trousers, feet, sk_front, sk_right, sk_back, sk_strap, *pads, *thigh, binds, fb):
        tot += tri_count(o)
    log(f"bandit: {tot} tris; hand x {hx:.3f}..{hmax:.3f} y {hy:.3f}, toes y {toe_y:.3f}, "
        f"elbow {BV['lowerarm.l'].x:.3f}, wrist {BV['wrist.l'].x:.3f}")


_bandit_build()
