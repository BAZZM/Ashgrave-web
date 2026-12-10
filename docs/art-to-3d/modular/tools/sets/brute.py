"""Outfit set `brute` (docs/art-to-3d/inputs4/foe_brute_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a hulking stone golem bound in black chains. A pale stone mask-helm with a pointed crest and ember eyes; a
high grey stone collar; a slab of mid-grey stone over the chest (carved, blood-spattered); two huge pale boulders on the
shoulders; pale stone blocks on the upper arms and forearms with dark navy wraps at the elbows and wrists; navy
gauntlets; a black chain round the waist with a swag in front, chains wound round the forearms, one hanging from each
fist; a kilt of stone tassets (pale shards in front, grey at the sides and back); thick grey stone legs flaring like
pillars to the ankle, pale blocks at the knees, a navy wrap under the left knee, chains round the left thigh and the
right shin; blocky grey stone feet. Palette: pale stone, mid-grey stone, navy, black iron, ember eyes, dark blood.

Pieces (all objects prefixed brute_):
  head_brute_helm        armour  stone mask-helm (rigid head), eye sockets, ember eyes   (hides hair, face)
  neck_brute_collar      armour  high stone collar
  torso_brute_slab       armour  grey chest slab with blood, waist chain + front swag
  shoulder_l/r_brute_boulder armour  pale boulder (rigid upper arm)
  arms_brute_stone       armour  pale upper-arm / forearm blocks, navy wraps, forearm chains, hanging chains (cloth)
  hands_brute_gauntlets  underclothes  navy gauntlets
  legs_brute_pillars     armour  grey stone legs flaring to the ankle, navy knee wrap, pale knee blocks, leg chains
  feet_brute_stone       armour  blocky grey stone feet
  skirt_brute_tassets    armour  stone tassets on cloth chains
"""


def _brute_build():
    import math as _m
    import random as _r

    import bmesh as _bm
    from mathutils.bvhtree import BVHTree as _BVH

    T = "brute_"
    rng = _r.Random(7)
    lin, new_obj = ns["lin"], ns["new_obj"]
    wrap_out, body_weights = ns["wrap_out"], ns["body_weights"]
    V, Dg = Vector, _m.radians
    yc = float(BV["spine"].y)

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

    getmat("stone_pale", "#E4E0D8")   # the pale stone blocks (near white band)
    getmat("stone_grey", "#868991")   # chest slab, legs, feet (mid grey band)
    getmat("cloth_indigo", "#2E3A55")  # wraps and gauntlets (shared with bandit)
    getmat("iron_black", "#1D1E23")   # the chains (very dark)
    getmat("blood_dark", "#7A1A14")   # blood spatter on the slab (red accent)

    def faces_in(*regs, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regs and pred(i)]

    def set_weights(o, final):
        for k, w in final.items():
            g_ = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
            for vi in np.nonzero(w > 0.003)[0]:
                g_.add([int(vi)], float(w[vi]), "REPLACE")

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        return o

    def smooth_(o):  # smooth normals on fitted shells (flat facets of a body copy read as quilting)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    def flat(o):
        for p_ in o.data.polygons:
            p_.use_smooth = False
        return o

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

    def planar(o, ang):
        """Planar dissolve (keeps material borders): stone reads as flat facets, and far fewer tris."""
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.dissolve_limit(b_, angle_limit=Dg(ang), verts=b_.verts[:], edges=b_.edges[:],
                               delimit={"MATERIAL"})
        b_.to_mesh(o.data); b_.free()
        return o

    def mesh(name, verts, faces, mats):
        b_ = _bm.new()
        vs = [b_.verts.new(V(v)) for v in verts]
        for f, mt in zip(faces, mats):
            bf = b_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(mt)
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for mn in MNAMES:
            me.materials.append(MAT[mn])
        return new_obj(name, me)

    def rock(name, cen, radii, mat, sub=1, jit=0.12, keep=None, seed=0):
        """A lumpy faceted rock: an icosphere scaled to radii, jittered; keep(dir) drops faces (open side)."""
        rr = _r.Random(seed)
        b_ = _bm.new()
        _bm.ops.create_icosphere(b_, subdivisions=sub, radius=1.0)
        for v in b_.verts:
            d = v.co.normalized()
            s_ = 1.0 + rr.uniform(-jit, jit)
            v.co = cen + V((d.x * radii[0], d.y * radii[1], d.z * radii[2])) * s_
        if keep:
            kill = [f for f in b_.faces if not keep((f.calc_center_median() - cen).normalized())]
            _bm.ops.delete(b_, geom=kill, context="FACES")
            _bm.ops.delete(b_, geom=[v for v in b_.verts if not v.link_faces], context="VERTS")
        for f in b_.faces:
            f.material_index = MNAMES.index(mat)
            f.smooth = False
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for mn in MNAMES:
            me.materials.append(MAT[mn])
        return new_obj(name, me)

    # ------------------------------------------------------------ chain links
    def chain(name, path, L=0.084, W=0.044, t=0.009, pitch=0.068, wfun=None, closed=False):
        """Interlocking links along path [(point, normal)] (points already at the wanted standoff). Each link is a
        hexagonal loop with a triangular section (36 tris); every other link stands up. wfun(centre) -> {bone: w}."""
        pts = [p_ for p_, _ in path]
        nrs = [n_ for _, n_ in path]
        if closed:
            pts, nrs = pts + [pts[0]], nrs + [nrs[0]]
        seg = [(pts[i + 1] - pts[i]).length for i in range(len(pts) - 1)]
        tot = sum(seg)
        nl = max(2, int(tot / pitch)) if closed else max(2, int(tot / pitch) + 1)
        step = tot / nl if closed else tot / max(nl - 1, 1)
        verts, faces, groups = [], [], []
        for k in range(nl):
            s_ = k * step
            i = 0
            while i < len(seg) - 1 and s_ > seg[i]:
                s_ -= seg[i]; i += 1
            u = min(1.0, s_ / max(seg[i], 1e-9))
            c_ = pts[i].lerp(pts[i + 1], u)
            d = (pts[i + 1] - pts[i]).normalized()
            n_ = nrs[i].lerp(nrs[i + 1], u)
            n_ = (n_ - d * n_.dot(d)).normalized()
            pn = n_ if k % 2 == 0 else d.cross(n_).normalized()  # plane normal of the link
            e = pn.cross(d).normalized()
            if k % 2:
                c_ = c_ + n_ * (W * 0.25)
            loop = [d * (L / 2), d * (L / 4) + e * (W / 2), -d * (L / 4) + e * (W / 2), -d * (L / 2),
                    -d * (L / 4) - e * (W / 2), d * (L / 4) - e * (W / 2)]
            base = len(verts)
            for q in loop:
                rd = q.normalized()
                for a_ in range(3):
                    an = 2 * _m.pi * a_ / 3
                    verts.append(c_ + q * (1 - t / q.length) + (rd * _m.cos(an) + pn * _m.sin(an)) * t)
            for j in range(6):
                j1 = (j + 1) % 6
                for a_ in range(3):
                    a1 = (a_ + 1) % 3
                    faces.append((base + j * 3 + a_, base + j1 * 3 + a_, base + j1 * 3 + a1, base + j * 3 + a1))
            groups.append((range(base, base + 18), (wfun or (lambda c: None))(c_), c_))
        o = mesh(name, verts, faces, ["iron_black"] * len(faces))
        for p_ in o.data.polygons:
            p_.use_smooth = True
        for idx, w, c_ in groups:
            if w is None:
                bw = body_weights(c_)
                w = {GN[j]: float(bw[j]) for j in np.nonzero(bw > 2e-3)[0]}
            for bn, wt in w.items():
                g_ = o.vertex_groups.get(bn) or o.vertex_groups.new(name=bn)
                g_.add(list(idx), wt, "REPLACE")
        return o

    def limb_pt(a, b, t, ang):
        d = (b - a).normalized()
        u = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0))).normalized()
        v = d.cross(u)
        c_ = a + (b - a) * t
        r = u * _m.cos(ang) + v * _m.sin(ang)
        loc, _, _, _ = BODY_BVH.ray_cast(c_, r, 0.3)  # from the axis outward: its own skin, never the other limb
        return (loc if loc is not None else c_ + r * 0.05), r

    def helix_path(a, b, t0, t1, turns, off_fn, n=40, ang0=0.0):
        out = []
        for k in range(n + 1):
            t = t0 + (t1 - t0) * k / n
            p_, r = limb_pt(a, b, t, ang0 + 2 * _m.pi * turns * k / n)
            out.append((p_ + r * off_fn(t), r))
        return out

    def ring_path(z_of_ang, off_of_ang, n=28, a0=0.0, a1=2 * _m.pi, closed=True):
        out = []
        cnt = n if closed else n + 1
        for k in range(cnt):
            an = a0 + (a1 - a0) * k / n
            d = V((_m.sin(an), -_m.cos(an), 0.0))
            z = z_of_ang(an)
            hit, nrm, _, _ = BODY_BVH.ray_cast(V((0, yc, z)) + d * 0.6, -d)
            if hit is None:
                hit, nrm = V((0, yc, z)) + d * 0.15, d
            nrm = (nrm + d).normalized()
            out.append((hit + nrm * off_of_ang(an), nrm))
        return out

    objs = {}

    # ------------------------------------------------------------ head: stone mask-helm
    def helm_push(co, s_):
        x, y, z = co
        co.z += 0.045 * max(0.0, 1.0 - abs(x) / 0.07) * max(0.0, (z - 1.70) / 0.09) ** 1.3  # the crest
        co.y -= 0.022 * max(0.0, 1.0 - abs(x) / 0.05) * max(0.0, (z - 1.60) / 0.15) * (y < 0)  # a ridged brow/nose
        co.x *= 1.0 + 0.10 * max(0.0, 1.0 - abs(z - 1.62) / 0.12)  # a broad jaw
        return co

    helm = shell(T + "helm", faces_in("head_top", "face_upper", "face_lower"), 0.026, "stone_pale", rigid="head",
                 push=helm_push, smooth=6, clear=0.022)
    planar(helm, 14)
    flat(helm)
    hb = _BVH.FromObject(helm, bpy.context.evaluated_depsgraph_get())
    eye_v, eye_f, eye_m = [], [], []
    for sg in (1, -1):
        hit, _, _, _ = hb.ray_cast(V((sg * 0.032, -0.6, 1.700)), V((0, 1, 0)))
        c_ = (hit or V((sg * 0.032, -0.14, 1.70))) + V((0, -0.004, 0))
        for (w, h, dy, mt) in ((0.030, 0.020, 0.0, "shadow"), (0.020, 0.008, -0.003, "ember")):
            k = len(eye_v)
            eye_v += [c_ + V((-w / 2, dy, h / 2 - sg * 0.003)), c_ + V((w / 2, dy, h / 2 + sg * 0.003)),
                      c_ + V((w / 2, dy, -h / 2 + sg * 0.003)), c_ + V((-w / 2, dy, -h / 2 - sg * 0.003))]
            eye_f.append((k + 3, k + 2, k + 1, k))
            eye_m.append(mt)
    eyes = rigid(mesh(T + "eyes", eye_v, eye_f, eye_m), "head")
    objs["head"] = [helm, eyes]

    # ------------------------------------------------------------ neck: high stone collar
    def collar_off(s_):
        return 0.034 + 0.03 * float(np.clip((1.60 - P[s_][2]) / 0.08, 0, 1))

    collar = shell(T + "collar", faces_in("neck"), collar_off, "stone_grey", smooth=2, clear=0.030)
    planar(collar, 10)
    smooth_(collar)
    objs["neck"] = [collar]

    # ------------------------------------------------------------ torso: chest slab, blood, waist chain
    blood = set()
    for i in faces_in("torso"):
        x, y, z = FC[i]
        v = _m.sin(x * 47 + 1.1) * _m.sin(z * 39 + 0.3) + 0.5 * _m.sin(x * 13 - z * 21)
        if y < yc - 0.04 and 1.18 < z < 1.42 and -0.10 < x < 0.06 and v > 0.55:
            blood.add(i)

    def slab_off(s_):
        x, y, z = P[s_]
        front = max(0.0, -NRM[s_][1])
        return 0.030 + 0.016 * front * float(np.clip(1 - abs(z - 1.33) / 0.14, 0, 1))

    slab = shell(T + "slab", faces_in("torso"), slab_off, lambda fi: "blood_dark" if fi in blood else "stone_grey",
                 smooth=14, clear=0.026)
    planar(slab, 16)
    reclear(slab, 0.026)
    smooth_(slab)
    # the carved breast slab: a flattened faceted block on the chest (rigid chest), a few blood-dark facets
    hit, _, _, _ = BODY_BVH.ray_cast(V((0, -0.6, 1.32)), V((0, 1, 0)))
    breast = rock(T + "breast", hit + V((0, 0.035, 0.0)), (0.215, 0.085, 0.165), "stone_grey", sub=3, jit=0.05,
                  keep=lambda d: d.y < 0.25, seed=21)
    for p_ in breast.data.polygons:
        c_ = p_.center
        if -0.11 < c_.x < 0.05 and c_.z > 1.24 and (hash((round(c_.x, 3), round(c_.z, 3))) % 7 == 0):
            p_.material_index = MNAMES.index("blood_dark")
    reclear(breast, 0.034)
    planar(breast, 10)
    flat(rigid(breast, "chest"))
    waist = chain(T + "waist_chain", ring_path(lambda an: 1.055 + 0.03 * _m.sin(an), lambda an: 0.050), closed=True)
    swag = chain(T + "swag_chain", ring_path(lambda an: 1.04 - 0.09 * _m.cos(an * 1.25) ** 2,
                                              lambda an: 0.056 + 0.03 * _m.cos(an * 1.25) ** 2,
                                              n=14, a0=Dg(-72), a1=Dg(72), closed=False))
    objs["torso"] = [slab, breast, waist, swag]

    # ------------------------------------------------------------ shoulders: boulders (rigid upper arm)
    for s_, sg in (("l", 1), ("r", -1)):
        J = BV[f"upperarm.{s_}"]
        cen = J + V((sg * 0.07, 0.0, 0.055))

        def keep(d, sg=sg):
            return sg * d.x > -0.45 and not (d.z < -0.25 and sg * d.x < 0.6)

        b_ = rock(T + f"boulder_{s_}", cen, (0.185, 0.175, 0.165), "stone_pale", sub=2, jit=0.17, keep=keep,
                  seed=3 if s_ == "l" else 11)
        reclear(b_, 0.034)
        planar(b_, 9)
        flat(b_)
        objs[f"shoulder_{s_}"] = [rigid(b_, f"upperarm.{s_}")]

    # ------------------------------------------------------------ arms: stone blocks, navy wraps, chains
    el_x, wr_x = abs(BV["lowerarm.l"].x), abs(BV["wrist.l"].x)

    def arm_mat(fi):
        return "stone_pale" if abs(FC[fi][0]) < 0.29 else "cloth_indigo"  # navy wraps under the stone blocks

    arms = shell(T + "arms", faces_in("upper_arms", "forearms"), 0.024, arm_mat, smooth=4, clear=0.022)
    planar(arms, 14)
    reclear(arms, 0.022)
    smooth_(arms)
    arm_chains = []
    blocks = []

    def axis_rock(name, a, b, t0, t1, r0, r1, mat, bone, seed, sides=7, flat_in=0.0):
        """A rough stone sleeve round the limb segment a->b from t0 to t1: a jittered prism (radius r0 at t0, r1 at
        t1), its end rings pulled in to bevel it. Rigid on `bone`. flat_in: squash the side facing the body's
        midline (+-x) by that fraction (the shins, so they do not knock)."""
        rr = _r.Random(seed)
        d = (b - a).normalized()
        u = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((0, -1, 0))).normalized()
        w = d.cross(u)
        rings = [(t0, 0.72), (t0 + 0.04, 1.0), ((t0 + t1) / 2, 1.0), (t1 - 0.03, 1.0), (t1, 0.75)]
        ph = rr.uniform(0, 1)
        verts = []
        for t, k in rings:
            c_ = a.lerp(b, t)
            rad = r0 + (r1 - r0) * (t - t0) / (t1 - t0)
            for j in range(sides):
                an = 2 * _m.pi * (j + ph) / sides
                rd = u * _m.cos(an) + w * _m.sin(an)
                if flat_in and rd.x * (1 if a.x > 0 else -1) < -0.3:
                    rd = rd * (1 - flat_in)
                verts.append(c_ + rd * rad * k * rr.uniform(0.88, 1.12) + d * rr.uniform(-0.01, 0.01))
        faces = []
        nr = len(rings)
        for i in range(nr - 1):
            for j in range(sides):
                j1 = (j + 1) % sides
                faces.append((i * sides + j, i * sides + j1, (i + 1) * sides + j1, (i + 1) * sides + j))
        faces.append(tuple(range(sides))[::-1])
        faces.append(tuple((nr - 1) * sides + j for j in range(sides)))
        o = mesh(name, verts, faces, [mat] * len(faces))
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        b_.to_mesh(o.data); b_.free()
        reclear(o, 0.030)
        return flat(rigid(o, bone))

    for s_, sg in (("l", 1), ("r", -1)):
        a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        ua = BV[f"upperarm.{s_}"]
        blocks.append(axis_rock(T + f"bicep_{s_}", ua, a, 0.48, 0.90, 0.098, 0.090, "stone_pale",
                                f"upperarm.{s_}", 31 if s_ == "l" else 37))
        blocks.append(axis_rock(T + f"forearm_{s_}", a, b, 0.12, 0.74, 0.100, 0.112, "stone_pale",
                                f"lowerarm.{s_}", 41 if s_ == "l" else 43))
        arm_chains.append(chain(T + f"arm_chain_{s_}",
                                helix_path(a, b, 0.74, 0.98, 1.1 * sg, lambda t: 0.040, n=24, ang0=0.6)))
        # a chain hanging from the fist: laid out along the arm at rest (so it hangs down when the arm is down),
        # in front of the hand, on cloth bones
        h = BV[f"hand.{s_}"]
        p0 = V((b.x + sg * 0.02, h.y - 0.075, h.z - 0.01))
        p1 = V((h.x + sg * 0.30, h.y - 0.080, h.z - 0.02))
        js = [p0.lerp(p1, k / 3) for k in range(4)]
        ch = add_chain(f"cloth_brute_chain_{s_}", js, f"wrist.{s_}")
        L1 = (p1 - p0).length

        def wf(c, p0=p0, p1=p1, ch=ch, L1=L1, s_=s_):
            u = (c - p0).dot((p1 - p0).normalized()) / L1 * 3
            j = int(np.clip(u, 0, 2.999))
            return {ch[j]: 1.0} if u > 0.15 else {f"wrist.{s_}": 1.0}

        path = [(p0.lerp(p1, k / 6), V((0, -1, 0))) for k in range(7)]
        arm_chains.append(chain(T + f"hang_chain_{s_}", path, wfun=wf))
    objs["arms"] = [arms] + blocks + arm_chains

    # ------------------------------------------------------------ hands: navy gauntlets
    gaunt = shell(T + "gauntlets", faces_in("hands"), 0.011, "cloth_indigo", smooth=1, clear=0.008)
    planar(gaunt, 4)
    decimate(gaunt, 320)
    reclear(gaunt, 0.008)
    objs["hands"] = [gaunt]

    # ------------------------------------------------------------ legs: stone pillars, knee blocks, wraps, chains
    kz = float(BV["lowerleg.l"].z)

    def leg_off(s_):
        x, y, z = P[s_]
        side = 1 if x > 0 else -1
        inner = max(0.0, -NRM[s_][0] * side)
        return 0.026 + 0.010 * (1 - inner) * float(np.clip((z - 0.20) / 0.2, 0, 1))

    def leg_mat(fi):
        x, y, z = FC[fi]
        if x > 0 and kz - 0.12 < z < kz - 0.04:
            return "cloth_indigo"
        return "stone_grey"

    legs = shell(T + "legs", faces_in("legs"), leg_off, leg_mat, smooth=5, clear=0.024)
    planar(legs, 14)
    reclear(legs, 0.024)
    smooth_(legs)
    knees = []
    for s_ in "lr":  # the pillar: a big grey rock round each shin, wider at the foot (rigid lower leg)
        a, b = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        knees.append(axis_rock(T + f"shin_{s_}", a, b, 0.26, 0.97, 0.090, 0.128, "stone_grey", f"lowerleg.{s_}",
                               51 if s_ == "l" else 53, sides=8, flat_in=0.35))
    for s_, sg in (("l", 1), ("r", -1)):
        kx = float(BV[f"lowerleg.{s_}"].x)
        hit, _, _, _ = BODY_BVH.ray_cast(V((kx, -0.6, kz - 0.02)), V((0, 1, 0)))
        cen = hit + V((0, -0.020, 0.0))
        k_ = rock(T + f"knee_{s_}", cen, (0.092, 0.060, 0.088), "stone_pale", sub=2, jit=0.15,
                  keep=lambda d: d.y < 0.35, seed=5 if s_ == "l" else 9)
        reclear(k_, 0.034)
        knees.append(flat(rigid(k_, f"lowerleg.{s_}")))
    leg_chains = [
        chain(T + "thigh_chain_l", helix_path(BV["upperleg.l"], BV["lowerleg.l"], 0.40, 0.92, -0.55, lambda t: 0.052,
                                            n=36, ang0=0.5)),
        chain(T + "thigh_chain_r", helix_path(BV["upperleg.r"], BV["lowerleg.r"], 0.30, 0.78, 0.55, lambda t: 0.052,
                                           n=36, ang0=-0.5)),
    ]
    objs["legs"] = [legs] + knees + leg_chains

    # ------------------------------------------------------------ feet: blocky stone
    feet = shell(T + "feet", faces_in("feet"), lambda s_: 0.004 if NRM[s_][2] < -0.6 else 0.024, "stone_grey",
                 smooth=1, clear=0.004)
    planar(feet, 10)
    smooth_(feet)
    objs["feet"] = [feet]

    # ------------------------------------------------------------ skirt: stone tassets on cloth chains
    Z0 = 1.005

    def tasset(name, a0, a1, hem_z, mat, chain_n, leg_share, cols=2, nrow=3, base_off=0.036):
        hem = [hem_z + rng.uniform(-0.03, 0.03) for _ in range(cols + 1)]
        hem[cols // 2] -= 0.06  # a shard point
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
                g = 0.30 * _m.sin(an_) ** 2 + 0.20 * _m.cos(an_) ** 2
                row.append(V((h_.x, h_.y, z)) + d * (base_off + g * (Z0 - z)))
            rows.append(row)
        o = grid_obj(name, rows, lambda r, c: mat)
        flat(o)
        mid = cols // 2
        js = [rows[0][mid].copy(), rows[nrow][mid].copy()]
        js.insert(1, js[0].lerp(js[1], 0.5))
        ch = add_chain(chain_n, js, "hips")
        co = np.array([v.co[:] for v in o.data.vertices])
        u = np.clip((Z0 - co[:, 2]) / max(Z0 - min(hem), 1e-3), 0, 1)
        hipw = np.clip(1 - (Z0 - co[:, 2]) / 0.06, 0, 1)
        final = {"hips": hipw}
        legw = np.zeros(len(co))
        for sd in "lr":
            sw = np.clip(0.5 + (co[:, 0] if sd == "l" else -co[:, 0]) / 0.10, 0, 1)
            w = sw * leg_share * np.clip((Z0 - co[:, 2]) / 0.12, 0, 1) * (1 - hipw)
            final[f"upperleg.{sd}"] = w
            legw += w
        rest = (1 - hipw) * (1 - legw / np.maximum(1 - hipw, 1e-9))
        rest = np.clip((1 - hipw) - legw, 0, 1)
        final[ch[0]] = rest * np.clip(1 - u * 2, 0, 1)
        final[ch[1]] = rest * (1 - np.clip(1 - u * 2, 0, 1))
        s_ = sum(final.values())
        set_weights(o, {k: w / np.maximum(s_, 1e-9) for k, w in final.items()})
        return o

    tas = []
    spec = [(-40, -6, 0.60, "stone_pale", "f_r", 0.7), (6, 40, 0.62, "stone_pale", "f_l", 0.7),
            (-86, -46, 0.72, "stone_grey", "s_r", 0.6), (46, 86, 0.71, "stone_grey", "s_l", 0.6),
            (-150, -94, 0.74, "stone_grey", "b_r", 0.55), (94, 150, 0.75, "stone_grey", "b_l", 0.55),
            (156, 204, 0.72, "stone_grey", "b_c", 0.5)]
    for a0, a1, hz, mt, tag, ls in spec:
        tas.append(tasset(T + f"tasset_{tag}", Dg(a0), Dg(a1), hz, mt, f"cloth_brute_{tag}", ls))
    objs["skirt"] = tas

    # ------------------------------------------------------------ register
    for os_ in objs.values():
        for o in os_:
            o.data.update()
    nm = lambda k: [o.name for o in objs[k]]
    PIECES.extend([
        ("head_brute_helm", "head", "armour", nm("head"), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair", "face"]}),
        ("neck_brute_collar", "neck", "armour", nm("neck"), ["neck"]),
        ("torso_brute_slab", "torso", "armour", nm("torso"), ["torso"]),
        ("shoulder_l_brute_boulder", "shoulder_l", "armour", nm("shoulder_l"), []),
        ("shoulder_r_brute_boulder", "shoulder_r", "armour", nm("shoulder_r"), []),
        ("arms_brute_stone", "arms", "armour", nm("arms"), ["upper_arms", "forearms"]),
        ("hands_brute_gauntlets", "hands", "underclothes", nm("hands"), ["hands"]),
        ("legs_brute_pillars", "legs", "armour", nm("legs"), ["legs"]),
        ("feet_brute_stone", "feet", "armour", nm("feet"), ["feet"]),
        ("skirt_brute_tassets", "skirt", "armour", nm("skirt"), []),
    ])
    OUTFITS["brute"] = {"pieces": ["head_brute_helm", "neck_brute_collar", "torso_brute_slab",
                                   "shoulder_l_brute_boulder", "shoulder_r_brute_boulder", "arms_brute_stone",
                                   "hands_brute_gauntlets", "legs_brute_pillars", "feet_brute_stone",
                                   "skirt_brute_tassets"],
                        "default_build": {"bulk": 1.4, "heavy": 1.0, "broad": 1.3, "thick_arms": 1.2},
                        "scale": 1.1}  # a golem: the game scales the whole figure
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({"head_brute_helm": [helm.name], "neck_brute_collar": [collar.name],
               "torso_brute_slab": [slab.name], "arms_brute_stone": [arms.name],
               "hands_brute_gauntlets": [gaunt.name], "legs_brute_pillars": [legs.name],
               "feet_brute_stone": [feet.name]})
    tot = 0
    for k, os_ in objs.items():
        n_ = sum(tri_count(o) for o in os_)
        tot += n_
        log(f"brute {k}: {n_} tris")
    rep = {}
    for os_ in objs.values():
        for o in os_:
            sd = []
            for v in o.data.vertices:
                loc, nrm, _, _ = BODY_BVH.find_nearest(v.co)
                sd.append((v.co - loc).dot(nrm))
            rep[o.name] = (round(min(sd) * 1000, 1), sum(1 for d_ in sd if d_ < 0))
    log("brute clearance " + str(rep))
    log(f"brute total {tot} tris; elbow x {el_x:.3f} wrist x {wr_x:.3f} knee z {kz:.3f}")


_brute_build()
