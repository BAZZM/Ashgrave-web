"""Outfit set `guardian2`, the tower boss "duelist" (docs/art-to-3d/inputs5/boss_duelist_apose.jpg). Exec'd inside
make_modular.py's globals.

The art: a tall, lean figure wrapped head to foot in white bandages (thin dark lines across them). A white cloth hood
over the wrapped, faceless head, falling onto the shoulders; a dark navy chest split by glowing ember cracks; white
wraps over the belly with a dark sash across them; two thin red cords slung round the hips; a white loincloth in front,
torn, to mid-thigh; a long navy panel behind, torn to mid-shin; two long streamers: a navy one from the right hip and a
white one from the left shoulder, trailing to the ground; black spiked cuffs at the wrists and ankles.

Pieces (all objects prefixed guardian2_):
  head_guardian2_wraps     underclothes  bandaged head + wrap lines                       (hides hair)
  neck_guardian2_hood      cloak         white hood, grey lining, shoulder drape, white streamer (chain)
  torso_guardian2_chest    underclothes  navy chest with ember cracks, white belly wraps, sash, red cords
  arms_guardian2_wraps     underclothes  bandaged arms + lines, black spiked wrist cuffs
  hands_guardian2_wraps    underclothes  bandaged hands
  legs_guardian2_wraps     underclothes  bandaged legs + lines
  feet_guardian2_wraps     underclothes  bandaged feet, black spiked ankle cuffs
  skirt_guardian2_loin     cloak         white loincloth (3 columns, leg-follow), side flaps, long navy back panel,
                                         navy streamer (chains)
"""


def _guardian2_build():
    import math
    import random

    import bmesh
    from mathutils import Vector, Matrix
    from mathutils.bvhtree import BVHTree

    T = "guardian2_"
    rng = random.Random(4492)
    lin, wrap_out, new_obj, body_weights = ns["lin"], ns["wrap_out"], ns["new_obj"], ns["body_weights"]
    D = math.radians
    V = Vector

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

    mat("cloth_white", "#F3F1EB")    # the bandages, hood, loincloth (the art's clear white)
    mat("stone_grey", "#868991")     # the wrap lines and the hood's lining (mid grey band)
    mat("iron_black", "#1D1E23")     # the spiked cuffs (very dark band)
    mat("blood_dark", "#7A1A14")     # the red hip cords (red accent)

    cl = lambda x: float(np.clip(x, 0.0, 1.0))
    yc = float(BV["spine"].y)
    hy = float(BV["head"].y)

    def faces(regions, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regions and pred(i)]

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = False
        return o

    def mk(name, verts, fs, mats):
        bm_ = bmesh.new()
        vs = [bm_.verts.new(V(v)) for v in verts]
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

    def ribbon(name, pts, width, off, m, closed=False, weigh=True):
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
        o = grid_obj(name, rows, lambda r, c: m)
        if closed:
            weld(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return skin_weigh(o) if weigh else o

    def ring_at(z_of_ang, n=22):
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = V((math.sin(an), -math.cos(an), 0.0))
            hit, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z_of_ang(an))) + d * 0.6, -d)
            out.append(hit if hit is not None else V((0, yc, z_of_ang(an))) + d * 0.15)
        return out

    def ring_out(cen, axis, n=14, r_max=0.3):
        axis = axis.normalized()
        u = axis.cross(V((0, 0, 1)) if abs(axis.z) < 0.9 else V((1, 0, 0))).normalized()
        w = axis.cross(u)
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = u * math.cos(an) + w * math.sin(an)
            hit, _, _, _ = BODY_BVH.ray_cast(cen, d, r_max)
            out.append(hit if hit is not None else cen + d * 0.07)
        return out

    def tilt(axis, deg, about):
        return (Matrix.Rotation(D(deg), 3, about) @ axis).normalized()

    def tube(name, pts, radii, m, bone, n=5):
        pts = [V(p_) for p_ in pts]
        vs, fs, rings, u = [], [], [], None
        for i, p_ in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if u is None:
                u = t.cross(V((0, 0, 1)) if abs(t.z) < 0.9 else V((1, 0, 0))).normalized()
            u = (u - t * u.dot(t)).normalized()
            w = t.cross(u)
            if radii[i] <= 1e-6:
                rings.append([len(vs)]); vs.append(p_)
                continue
            k0 = len(vs)
            vs += [p_ + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * radii[i]
                   for k in range(n)]
            rings.append(list(range(k0, k0 + n)))
        for a_, b_ in zip(rings[:-1], rings[1:]):
            if len(b_) == 1:
                fs += [(a_[k], a_[(k + 1) % n], b_[0]) for k in range(n)]
            else:
                fs += [(a_[k], a_[(k + 1) % n], b_[(k + 1) % n], b_[k]) for k in range(n)]
        if len(rings[0]) > 1:
            fs.append(tuple(reversed(rings[0])))
        o = mk(name, vs, fs, [m] * len(fs))
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(o.data); bm_.free()
        return rigid(o, bone)

    def chain_w(co, ch, z0, zb):
        nb = len(ch)
        u = np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1.3) * nb
        ws, tot = {}, np.zeros(len(co))
        for j, n_ in enumerate(ch):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            ws[n_] = w
            tot += w
        return {k: w / np.maximum(tot, 1e-9) for k, w in ws.items()}

    def leg_share(co, shares, z0, fmax=0.85, z_full=0.72):
        """Leg-follow for front panels (as bandit.py's leg_follow): weight on each thigh in `shares` growing from
        the belt to `fmax` at mid-thigh, shared with the lowerleg below the knee."""
        out, tot = {}, np.zeros(len(co))
        down = np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
        for s_, sh in shares.items():
            w = fmax * sh * down
            low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
            out[f"upperleg.{s_}"] = w - low
            out[f"lowerleg.{s_}"] = low
            tot += w
        return out, tot

    def leg_follow(co, side, z0, fmax, back=False, z_full=0.70):
        """bandit.py's leg_follow: weight on the thigh for vertices over it, in front of it (behind it if back)."""
        out, tot = {}, np.zeros(len(co))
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
        return {k: w * sc_ for k, w in out.items()}, tot * sc_

    def wrap_lines(prefix, a, b, ts, tilt_deg, off, about, width=0.008, n=14):
        """Thin grey lines round a limb (a -> b) at fractions ts, each tilted a little (bandage turns)."""
        out = []
        ax = (b - a).normalized()
        for k, t_ in enumerate(ts):
            axk = tilt(ax, tilt_deg * (1 if k % 2 else -0.6), about)
            out.append(ribbon(f"{prefix}{k}", ring_out(a.lerp(b, t_), axk, n), width, off, "stone_grey", closed=True))
        return out

    # ------------------------------------------------------------ head: bandaged head + lines
    head = shell(T + "head", faces(("head_top", "face_upper", "face_lower")), 0.008, "cloth_white", rigid="head",
                 smooth=1, clear=0.006)
    hlines = []
    for k, (z, tl) in enumerate(((1.735, 8), (1.700, -10), (1.660, 6), (1.620, -8), (1.585, 10))):
        pts = ring_out(V((0, hy, z)), tilt(V((0, 0, 1)), tl, V((0, 1, 0))), 16)
        hlines.append(rigid(ribbon(T + f"hline{k}", pts, 0.008, 0.011, "stone_grey", closed=True, weigh=False),
                            "head"))

    # ------------------------------------------------------------ neck: hood, lining, shoulder drape, white streamer
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.64:
            co.y -= 0.030 * max(0.0, (z - 1.64) / 0.16) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.58:
            co.y += 0.020
        co.x *= 1.0 + 0.10 * max(0.0, 1.0 - abs(z - 1.64) / 0.14)
        return co

    hood_f = [i for i in range(nF) if cls[i] in ("hood", "cowl")]
    hood = shell(T + "hood", hood_f, lambda s_: 0.032 + 0.010 * max(0.0, P[s_][2] - 1.70) / 0.1, "cloth_white",
                 push=hood_push, smooth=3, clear=0.026)
    lining = shell(T + "hood_lining", hood_f, lambda s_: 0.022 + 0.010 * max(0.0, P[s_][2] - 1.70) / 0.1,
                   "stone_grey", push=hood_push, smooth=3, clear=0.017)
    for p_ in lining.data.polygons:
        p_.flip()
    for o in (hood, lining):
        rigid(o, "head")
        for p_ in o.data.polygons:
            p_.use_smooth = True
    neckw = reclear(shell(T + "neckwrap", faces(("neck",)), 0.024, "cloth_white", smooth=3, clear=0.018), 0.018)

    def drape():
        ncol, nrow = 28, 5
        reach = [nrow - rng.choice((0, 0, 1, 1, 2)) for _ in range(ncol)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol + 1):
                th = 2 * math.pi * c / ncol
                fr, bk, sd = max(0.0, math.cos(th)), max(0.0, -math.cos(th)), math.sin(th) ** 2
                # open at the front centre (the navy chest shows), long panels framing it, longer behind
                drop = 0.20 * (fr * (1 - fr ** 6)) + 0.09 * sd + 0.22 * bk ** 2
                rad = 0.080 + t * (0.15 * sd + 0.09 * fr + 0.11 * bk)
                z = 1.560 - t * drop - 0.02 * t * sd
                p_ = V((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
                off = 0.030 + 0.020 * t + 0.008 * t * math.sin(5 * th + 1.3)
                row.append(wrap_out(p_, off))
            rows.append(row)
        front_gap = lambda c: abs(((c + 0.5) / ncol + 0.5) % 1.0 - 0.5) < 0.045
        o = grid_obj(T + "drape", rows, lambda r, c: "cloth_white",
                     keep_face=lambda r, c: r < reach[c] and not (front_gap(c) and r >= 1))
        weld(o)
        return skin_weigh(o)

    drp = reclear(drape(), 0.022)

    def streamer(name, path, width, m, parent, chain, nseg=20, top_hold=0.10, legs=None, nb=6):
        """A long flat cloth strip along path (control points), its face toward the front; torn tip. On an nb-bone
        chain under `parent`: only the top (top_hold of its length) is held by the parent bone, so the game's spring
        bones swing the rest freely (short bones bend along the length instead of a few stiff rods)."""
        pts = []
        for k in range(nseg + 1):  # Catmull-Rom through the control points
            f = k / nseg * (len(path) - 1)
            i = min(int(f), len(path) - 2)
            t = f - i
            p0, p1, p2, p3 = (path[max(i - 1, 0)], path[i], path[i + 1], path[min(i + 2, len(path) - 1)])
            pts.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t +
                              (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        rows = []
        for k, p_ in enumerate(pts):
            tg = (pts[min(k + 1, nseg)] - pts[max(k - 1, 0)]).normalized()
            sd = tg.cross(V((0, 1, 0))).normalized()
            sd = (Matrix.Rotation(D(30) * math.sin(math.pi * k / nseg * 1.5), 3, tg) @ sd).normalized()  # a twist
            wk = width * (1.0 - 0.45 * max(0.0, (k - nseg * 0.75) / (nseg * 0.25)))
            ta = 0.0 if k < 2 else (0.40 if rng.random() < 0.3 else 0.0)  # torn bites out of the edges
            tb = 0.0 if k < 2 else (0.40 if rng.random() < 0.3 else 0.0)
            jag = 0.0 if k < nseg else 0.04
            rows.append([p_ + sd * wk * (1 - ta) / 2 + V((0, 0, jag)), p_ - sd * wk * (1 - tb) / 2])
        o = grid_obj(name, rows, lambda r, c: m)
        js = [pts[round(j * nseg / nb)].copy() for j in range(nb + 1)]
        ch = add_chain(chain, js, parent)
        co = np.array([v.co[:] for v in o.data.vertices])
        # arc-length parameter per vertex (row index)
        s = np.array([vi // 2 for vi in range(len(co))], dtype=float) / nseg
        u = np.clip(s, 0, 1) * len(ch)
        ws, tot = {}, np.zeros(len(co))
        for j, n_ in enumerate(ch):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == len(ch) - 1:
                w = np.where(u > len(ch) - 0.5, 1.0, w)
            ws[n_] = w; tot += w
        hold = np.clip(1 - s / top_hold, 0, 1)
        final = {parent: hold}
        lsum = np.zeros(len(co))
        if legs:
            lw = 0.35 * np.clip((s - 0.15) / 0.3, 0, 1)
            final[f"upperleg.{legs}"] = lw * (1 - hold)
            lsum = lw
        for k_, w in ws.items():
            final[k_] = w / np.maximum(tot, 1e-9) * (1 - hold) * (1 - lsum)
        set_weights(o, final)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    # (hung further back and out than the arm's swing, so the arm does not graze it)
    sw = streamer(T + "streamer_w", [V((0.13, yc + 0.11, 1.44)), V((0.24, yc + 0.20, 1.18)),
                                     V((0.31, yc + 0.23, 0.88)), V((0.43, yc + 0.22, 0.58)),
                                     V((0.47, yc + 0.18, 0.36)), V((0.56, yc + 0.14, 0.16))], 0.085, "cloth_white",
                  "chest", "cloth_guardian2_sw", top_hold=0.06)

    # ------------------------------------------------------------ torso: navy chest + ember cracks, belly wraps, sash
    def chest_mat(fi):
        x, y, z = FC[fi]
        if z < 1.19:
            return "cloth_white"
        if y < -0.02 and 1.20 < z < 1.47 and abs(x) < 0.14:
            v = math.sin(x * 47 + z * 21 + 0.7) * math.sin(z * 39 - x * 17 + 1.1) + 0.5 * math.sin(x * 23 - z * 31)
            if abs(v) < 0.11:
                return "ember"
        return "cloth_navy"

    chest = reclear(shell(T + "chest", faces(("torso",)), 0.010, chest_mat, smooth=2, clear=0.007), 0.007)
    blines = []
    for k, (z, tl) in enumerate(((1.15, 7), (1.10, -6), (1.05, 8), (0.99, -5))):
        blines.append(ribbon(T + f"bline{k}", ring_at(lambda an, z=z, tl=tl: z + 0.02 * math.sin(an) * tl / 8),
                             0.008, 0.014, "stone_grey", closed=True))

    def strap_path(x0, z0, x1, z1, n=14):
        pts = []
        for k in range(n + 1):
            t = k / n
            x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
            hit, _, _, _ = BODY_BVH.ray_cast(V((x, -0.6, z)), V((0, 1, 0)))
            pts.append(hit)
        return [p_ for p_ in pts if p_ is not None]

    sash = ribbon(T + "sash", strap_path(-0.16, 1.24, 0.17, 1.10), 0.050, 0.020, "cloth_slate")
    cords = [ribbon(T + f"cord{k}", ring_at(lambda an, k=k: 0.975 - 0.030 * k + 0.030 * math.sin(an)), 0.014,
                    0.028 + 0.004 * k, "blood_dark", closed=True) for k in range(2)]

    # ------------------------------------------------------------ arms + hands: bandages, lines, spiked cuffs
    arms = reclear(shell(T + "arms", faces(("upper_arms", "forearms")), 0.009, "cloth_white", smooth=2, clear=0.007),
                   0.007)
    alines, cuffs = [], []
    for s_ in "lr":
        a_, e_, w_ = BV[f"upperarm.{s_}"], BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        alines += wrap_lines(T + f"aline_u{s_}", a_, e_, (0.35, 0.55, 0.75, 0.92), 12, 0.012, V((0, 1, 0)))
        alines += wrap_lines(T + f"aline_f{s_}", e_, w_, (0.15, 0.35, 0.55), 12, 0.012, V((0, 1, 0)))
        cpts = ring_out(e_.lerp(w_, 0.86), w_ - e_, 14)
        cuffs.append(ribbon(T + f"cuff.{s_}", cpts, 0.040, 0.020, "iron_black", closed=True))
        ax = (w_ - e_).normalized()
        for k in range(0, 14, 3):
            p_ = cpts[k]
            loc, nrm, _, _ = BODY_BVH.find_nearest(p_)
            b0 = loc + nrm * 0.016
            cuffs.append(tube(T + f"cspike{k}.{s_}", [b0 - ax * 0.010, b0 + nrm * 0.030 + ax * 0.012],
                              [0.010, 0.0], "iron_black", f"lowerarm.{s_}", n=4))
    hands = shell(T + "hands", faces(("hands",)), 0.006, "cloth_white", clear=0.005)
    decimate(hands, 480)
    reclear(hands, 0.005)

    # ------------------------------------------------------------ legs + feet: bandages, lines, spiked ankle cuffs
    legs = reclear(shell(T + "legs", faces(("legs",)), 0.009, "cloth_white", smooth=2, clear=0.007), 0.007)
    llines, fcuffs = [], []
    for s_ in "lr":
        h_, k_, f_ = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        llines += wrap_lines(T + f"lline_u{s_}", h_, k_, (0.40, 0.58, 0.76, 0.92), 10, 0.012, V((0, 1, 0)), n=16)
        llines += wrap_lines(T + f"lline_l{s_}", k_, f_, (0.15, 0.32, 0.50, 0.66), 10, 0.012, V((0, 1, 0)))
        cpts = ring_out(k_.lerp(f_, 0.84), f_ - k_, 14)
        fcuffs.append(ribbon(T + f"acuff.{s_}", cpts, 0.042, 0.024, "iron_black", closed=True))
        ax = (f_ - k_).normalized()
        for k in range(1, 14, 3):
            p_ = cpts[k]
            loc, nrm, _, _ = BODY_BVH.find_nearest(p_)
            b0 = loc + nrm * 0.020
            fcuffs.append(tube(T + f"aspike{k}.{s_}", [b0 + ax * 0.010, b0 + nrm * 0.030 - ax * 0.014],
                               [0.010, 0.0], "iron_black", f"lowerleg.{s_}", n=4))
    feet = reclear(shell(T + "feet", faces(("feet",)), 0.009, "cloth_white", smooth=1, clear=0.007), 0.007)

    # ------------------------------------------------------------ skirt: white loincloth, flaps, navy back, streamer
    _fz = [1.005 - 0.01 * k for k in range(60)]
    _fx = list(np.linspace(-0.20, 0.20, 41))
    _hit = np.zeros((len(_fx), len(_fz)))
    for i, x in enumerate(_fx):
        for j, z in enumerate(_fz):
            h = BODY_BVH.ray_cast(V((x, -0.6, z)), V((0, 1, 0)))[0]
            _hit[i, j] = h.y if h is not None else 0.05
    _prof = np.array([np.minimum.accumulate(np.min(_hit[max(0, i - 4):i + 5], axis=0)) for i in range(len(_fx))])

    def plane_y(z, x=0.0):
        col = np.array([np.interp(-z, [-q for q in _fz], _prof[i]) for i in range(len(_fx))])
        return float(np.interp(x, _fx, col))

    def front_cols(prefix, edges, z0, hem_fn, mat_fn, off, chain, sub=3, nrow=10, notch=(0,), jit=0.0):
        """A flat front panel hanging straight down, split into columns at `edges`: the outer columns follow their
        own thigh, the centre column (spanning x = 0) is split 50/50; leg-follow grows to 0.85 at mid-thigh."""
        zc = hem_fn(0.0)
        js = [V((0.0, plane_y(z0 + (zc - z0) * j / 3) - off, z0 + (zc - z0) * j / 3)) for j in range(4)]
        ch = add_chain(chain, js, "hips")
        objs = []
        for k in range(len(edges) - 1):
            xa, xb = edges[k], edges[k + 1]
            xs = [xa + (xb - xa) * c / sub for c in range(sub + 1)]
            hem = [hem_fn(x) + rng.uniform(-jit, jit) for x in xs]
            rows = []
            for r in range(nrow + 1):
                t = r / nrow
                row = []
                for c, x in enumerate(xs):
                    z = z0 + (hem[c] - z0) * t
                    q = V((x, plane_y(z, x) - off, z))
                    loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                    if (q - loc).dot(nrm) < off * 0.8:
                        q = loc + nrm * off * 0.8
                    row.append(q)
                rows.append(row)
            tear = {c: nrow - rng.choice(notch) for c in range(sub)}
            o = grid_obj(f"{prefix}{k}", rows, lambda r, c: mat_fn((r + 0.5) / nrow, (xs[c] + xs[c + 1]) / 2),
                         keep_face=lambda r, c: r < tear[c])
            xm = (xa + xb) / 2
            shares = {"l": 0.5, "r": 0.5} if (xa < -1e-4 and xb > 1e-4) else ({"l": 1.0} if xm > 0 else {"r": 1.0})
            co = np.array([v.co[:] for v in o.data.vertices])
            hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
            cw = chain_w(co, ch, z0, sum(hem) / len(hem))
            legw, lsum = leg_share(co, shares, z0)
            rest = (1 - hipw) * (1 - lsum)
            final = {"hips": hipw}
            for kk, w in cw.items():
                final[kk] = w * rest
            for kk, w in legw.items():
                final[kk] = w * (1 - hipw)
            set_weights(o, final)
            objs.append(o)
        return objs

    loin = front_cols(T + "loin", [-0.12, -0.04, 0.04, 0.12], 0.985, lambda x: 0.60 + 0.9 * abs(x) ** 1.5 * 2.5,
                      lambda t, x: "stone_grey" if (0.55 < t < 0.62) else "cloth_white", 0.044, "cloth_guardian2_loin",
                      sub=3, nrow=10, notch=(0, 0, 1, 2))

    HC = V((0.0, float(BV["hips"].y), 0.0))

    def curtain(name, a0, a1, z0, hem_fn, m, chain, fmax, side="lr", back=False, off0=0.034, bloom=0.08,
                nrow=10, notch=(0, 0, 1, 2), jit=0.04):
        cols = max(3, int(round((a1 - a0) / D(8.0))))
        hem = [hem_fn(c / cols) + rng.uniform(-jit, jit) + (0.05 if c % 3 == 1 else 0.0) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                p0 = V((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off0)
                z = z0 + (hem[c] - z0) * t
                drop = z0 - z
                rd = V((top.x - HC.x, top.y - HC.y, 0)).normalized()
                q = V((top.x, top.y, z)) + rd * (bloom * drop + 0.006 * math.sin(c * 2.3 + r))
                need = off0 + 0.03 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        o = grid_obj(name, rows, lambda r, c: m, keep_face=lambda r, c: r < tear[c])
        mid = cols // 2
        zb = sum(hem) / len(hem)
        js = []
        for j in range(5):
            z = z0 + (zb - z0) * j / 4
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(V((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "hips")
        co = np.array([v.co[:] for v in o.data.vertices])
        hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
        cw = chain_w(co, ch, z0, zb)
        legw, lsum = leg_follow(co, side, z0, fmax, back=back)
        rest = (1 - hipw) * (1 - lsum)
        final = {"hips": hipw}
        for k, w in cw.items():
            final[k] = w * rest
        for k, w in legw.items():
            final[k] = w * (1 - hipw)
        set_weights(o, final)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    back = curtain(T + "back", D(100), D(260), 0.985, lambda f: 0.30 + 0.06 * abs(2 * f - 1), "cloth_navy",
                   "cloth_guardian2_back", 0.45, back=True, off0=0.030, bloom=0.07, nrow=12, notch=(0, 0, 1, 2, 3),
                   jit=0.05)
    flap_l = curtain(T + "flap_l", D(36), D(98), 0.985, lambda f: 0.76 - 0.04 * f, "cloth_white",
                     "cloth_guardian2_fl", 0.75, side="l", off0=0.040, bloom=0.05, nrow=5)
    flap_r = curtain(T + "flap_r", D(-98), D(-36), 0.985, lambda f: 0.72 + 0.04 * f, "cloth_white",
                     "cloth_guardian2_fr", 0.75, side="r", off0=0.040, bloom=0.05, nrow=5)
    sn = streamer(T + "streamer_n", [V((-0.16, yc + 0.01, 0.97)), V((-0.26, yc + 0.11, 0.80)),
                                     V((-0.33, yc + 0.15, 0.58)), V((-0.45, yc + 0.14, 0.40)),
                                     V((-0.49, yc + 0.11, 0.24)), V((-0.58, yc + 0.08, 0.10))], 0.090, "cloth_navy",
                  "hips", "cloth_guardian2_sn", top_hold=0.06)

    # ------------------------------------------------------------ register
    alines = join(T + "arm_lines", alines)
    llines = join(T + "leg_lines", llines)
    hlines = join(T + "head_lines", hlines)
    blines = join(T + "belly_lines", blines)
    cuffs = join(T + "wrist_cuffs", cuffs)
    fcuffs = join(T + "ankle_cuffs", fcuffs)

    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_guardian2_wraps", "head", "underclothes", nm(head, hlines), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("neck_guardian2_hood", "neck", "cloak", nm(hood, lining, neckw, drp, sw), ["neck"]),
        ("torso_guardian2_chest", "torso", "underclothes", nm(chest, blines, sash, cords), ["torso"]),
        ("arms_guardian2_wraps", "arms", "underclothes", nm(arms, alines, cuffs), ["upper_arms", "forearms"]),
        ("hands_guardian2_wraps", "hands", "underclothes", nm(hands), ["hands"]),
        ("legs_guardian2_wraps", "legs", "underclothes", nm(legs, llines), ["legs"]),
        ("feet_guardian2_wraps", "feet", "underclothes", nm(feet, fcuffs), ["feet"]),
        ("skirt_guardian2_loin", "skirt", "cloak", nm(loin, flap_l, flap_r, back, sn), []),
    ]
    PIECES.extend(pieces)
    OUTFITS["guardian2"] = {"pieces": [p[0] for p in pieces], "default_build": {"lean": 0.8, "narrow_waist": 0.3},
                            "scale": 1.15}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_guardian2_wraps": nm(head), "neck_guardian2_hood": nm(neckw, drp),
        "torso_guardian2_chest": nm(chest, blines, sash, cords), "arms_guardian2_wraps": nm(arms, alines),
        "hands_guardian2_wraps": nm(hands), "legs_guardian2_wraps": nm(legs, llines),
        "feet_guardian2_wraps": nm(feet)})
    log("guardian2 tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_guardian2_build()
