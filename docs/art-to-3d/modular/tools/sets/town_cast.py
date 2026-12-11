"""The new town cast (batch 5, part 3): six NPCs dressed mostly from the civilian kit (civ.py) plus face_hair pieces.
Exec'd inside make_modular.py's globals after civ.py and face_hair.py: run `MOD_SETS=civ,face_hair,plate,town,town_cast`. (Named town_cast.py, not cast.py: sets run in file-name order and
"cast" would sort before civ.py and face_hair.py, whose functions this file calls.).
Outfit names are the game's rig kinds. Objects are prefixed `cast_`; pieces only this set builds:
  hair_cast_plaits    hair.cloak     Kayleigh: cropped cap + two plaits over the shoulders, blood-red ties
  neck_cast_scarf     neck.armour    Kayleigh: blood-red scarf with ember edges and a hanging tail (over her cloak)
  skirt_cast_sash     skirt.armour   Ketch: ember cord round the waist, a tail riding the left thigh (over the robe)
  neck_cast_collar    neck.cloak     Dunn: stiff bone stand-up collar, open at the throat
  torso_cast_ledger   torso.armour   Dunn: tally chain across the chest to a chained ledger at the hip, satchel strap
  mask_cast_hush      mask.underclothes  Tyler: the hush cloth over mouth and nose
  skirt_cast_pedlar   skirt.armour   Daz: belt with pouches, a pack on the back with straps, patches on the vest
Everything else is civ_* (shared .glb per colour). New material: grave_mud #8A7E6C (dried grave dirt on Hobb's coat hem, mid band).
"""
import math as _km

import bmesh as _kbm

_kV = Vector


def _cast_mat(n, hexc):
    m_ = bpy.data.materials.get(n)
    if m_ is None:
        m_ = bpy.data.materials.new(n)
        m_.diffuse_color = ns["lin"](hexc)
        m_.use_nodes = True
        b_ = m_.node_tree.nodes.get("Principled BSDF")
        if b_:
            b_.inputs["Base Color"].default_value = ns["lin"](hexc)
            b_.inputs["Roughness"].default_value = 0.9
    MAT[n] = m_
    if n not in MNAMES:
        MNAMES.append(n)
    return n


def _cast_closed(name, verts, faces, mats):
    """A closed mesh (tube / box) with outward normals (recalculated)."""
    b_ = _kbm.new()
    vs = [b_.verts.new(_kV(v)) for v in verts]
    for f, mt in zip(faces, mats):
        try:
            bf = b_.faces.new([vs[i] for i in f])
        except ValueError:
            continue
        bf.material_index = MNAMES.index(mt)
        bf.smooth = True
    _kbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
    me = bpy.data.meshes.new(name)
    b_.to_mesh(me); b_.free()
    for mn in MNAMES:
        me.materials.append(MAT[mn])
    return ns["new_obj"](name, me)


def _cast_tube(name, pts, rad_of, mat_of, nside=6, twist=0.0):
    """A capped tube along pts; rad_of(k) radius at point k; mat_of(k) material of segment k."""
    n = len(pts)
    verts, faces, mats = [], [], []
    up = _kV((0, 0, 1))
    for k, p_ in enumerate(pts):
        tg = (pts[min(k + 1, n - 1)] - pts[max(k - 1, 0)]).normalized()
        u = tg.cross(up if abs(tg.z) < 0.95 else _kV((1, 0, 0))).normalized()
        w = tg.cross(u)
        for j in range(nside):
            an = 2 * _km.pi * j / nside + twist * k
            verts.append(p_ + (u * _km.cos(an) + w * _km.sin(an)) * rad_of(k))
    for k in range(n - 1):
        for j in range(nside):
            j1 = (j + 1) % nside
            faces.append((k * nside + j, k * nside + j1, (k + 1) * nside + j1, (k + 1) * nside + j))
            mats.append(mat_of(k))
    faces.append(tuple(range(nside))); mats.append(mat_of(0))
    faces.append(tuple((n - 1) * nside + j for j in range(nside))); mats.append(mat_of(n - 2))
    return _cast_closed(name, verts, faces, mats)


def _cast_box(name, cen, ax_out, size, mat, up=None):
    up = up or _kV((0, 0, 1))
    side = up.cross(ax_out).normalized()
    up = ax_out.cross(side).normalized()
    verts = []
    for sz in (-0.5, 0.5):
        for sy in (-0.5, 0.5):
            for sx in (-0.5, 0.5):
                verts.append(cen + side * sx * size[0] + ax_out * sy * size[1] + up * sz * size[2])
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return _cast_closed(name, verts, faces, [mat] * 6)


def _cast_dir(deg):
    a = _km.radians(deg)
    return _kV((_km.sin(a), -_km.cos(a), 0.0))


def _cast_trunk_pt(deg, z):
    d = _cast_dir(deg)
    h_, _, _, _ = BODY_BVH.ray_cast(_kV((0, _civ_yc, z)) + d * 0.6, -d)
    return (h_ if h_ is not None else _kV((0, _civ_yc, z)) + d * 0.15), d


def _cast_front_pt(x, z):
    h_, _, _, _ = BODY_BVH.ray_cast(_kV((x, -0.6, z)), _kV((0, 1, 0)))
    return h_ if h_ is not None else _kV((x, -0.12, z))


def _cast_strap_path(x0, z0, x1, z1, n=14):
    """Bandolier from the shoulder top (x0, z0) over the shoulder to the hip (x1, z1), front and back (bandit.py)."""
    side = []
    for front in (True, False):
        pts = []
        for k in range(n + 1):
            t = k / n
            x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
            a_ = (_km.pi / 2) * min(1.0, t / 0.2)
            d = _kV((0.0, (-1 if front else 1) * _km.sin(a_), _km.cos(a_)))
            tgt = _kV((x, _civ_yc, z))
            hit, _, _, _ = BODY_BVH.ray_cast(tgt + d * 0.6, -d)
            pts.append(hit if hit is not None else tgt + d * 0.12)
        side.append(pts)
    return list(reversed(side[1]))[:-1] + side[0]


def _cast_reg(fname, slot, layer, objs, hides, extra=None, fitted=None):
    for o in objs:
        o.data.update()
    PIECES.append((fname, slot, layer, [o.name for o in objs], hides, extra or {}))
    if fitted:
        globals().setdefault("FITTED_EXTRA", {})[fname] = [o.name for o in fitted]
    log(f"cast {fname}: {sum(tri_count(o) for o in objs)} tris")
    return fname


# ================================================================ Kayleigh: plaits, scarf
def cast_plaits():
    fn = "hair_cast_plaits"
    crop = civ_hair("crop", "hair")  # builds/reuses the cropped cap; its object joins this piece too
    cap = bpy.data.objects["civ_crop_dark_cap"]
    _civ_mats("hair", "blood_dark")
    objs = [cap]
    for sg, sd in ((1, "l"), (-1, "r")):
        p0 = _civ_head_pt(1.640, sg * 104, 0.024)
        p1 = _kV((sg * 0.112, -0.010, 1.560))
        p2 = _kV((sg * 0.110, -0.100, 1.300))
        pts = []
        n = 12
        for k in range(n + 1):
            t = k / n
            q = p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t
            need = 0.024 if q.z > 1.60 else 0.088 - 0.06 * _civ_cl((q.z - 1.56) / 0.04)
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < need:
                q = loc + nrm * need
            pts.append(q)
        rad = lambda k: (0.015 + 0.005 * abs(_km.sin(k * _km.pi / 2))) * (1.0 if k < n - 1 else 0.6)
        mat = lambda k: "blood_dark" if k == n - 2 else "hair"
        o = _cast_tube(f"cast_plait_{sd}", pts, rad, mat, nside=6, twist=0.5)
        co = np.array([v.co[:] for v in o.data.vertices])
        wh = np.clip((co[:, 2] - 1.48) / 0.14, 0, 1)
        _civ_setw(o, {"head": wh, "chest": 1 - wh})
        objs.append(o)
    return _cast_reg(fn, "hair", "cloak", objs, ["head_top"], fitted=[cap])


def cast_scarf():
    fn = "neck_cast_scarf"
    _civ_mats("blood_dark", "ember")
    nf = _civ_faces("neck")
    zs = [FC[i][2] for i in nf]
    zlo, zhi = min(zs), max(zs)

    def mat(fi):
        z = FC[fi][2]
        return "ember" if (z > zhi - 0.012 or z < zlo + 0.014) else "blood_dark"

    ring = shell("cast_scarf_ring", nf, 0.060, mat, smooth=3, clear=0.054)
    # the tail: from the knot at the left of the throat down the chest, ember fringe at its end
    pts = [ns["wrap_out"](_cast_front_pt(0.045 + 0.03 * t, 1.47 - 0.24 * t), 0.0) for t in np.linspace(0, 1, 7)]
    tail = _civ_ribbon("cast_scarf_tail", pts, 0.060, 0.030, "blood_dark")
    fpts = [ns["wrap_out"](_cast_front_pt(0.075 + 0.006 * t, 1.232 - 0.035 * t), 0.0) for t in np.linspace(0, 1, 3)]
    fringe = _civ_ribbon("cast_scarf_fringe", fpts, 0.062, 0.031, "ember")
    return _cast_reg(fn, "neck", "armour", [ring, tail, fringe], [], fitted=[ring])


# ================================================================ Ketch: ember cord
def cast_sash():
    fn = "skirt_cast_sash"
    _civ_mats("ember", "blood_dark")
    cord = _civ_ribbon("cast_sash_cord", _civ_ring_trunk(lambda an: 1.000 - 0.010 * _km.cos(an), 22), 0.024, 0.044,
                       "ember", closed=True)
    tail = _civ_panel("cast_sash_tail", _km.radians(14), _km.radians(26), 0.985, lambda u: 0.64,
                      lambda t, c, n: "blood_dark" if t > 0.86 else "ember", "cloth_cast_sash", side="l", leg=0.85,
                      off0=0.052, bloom=0.118, nrow=6, step=6.0, wave=0.002, seed=4)
    h_, d = _cast_trunk_pt(20, 0.99)
    knot = _cast_box("cast_sash_knot", h_ + d * 0.060, d, (0.040, 0.026, 0.036), "ember")
    _civ_rigid(knot, "hips")
    return _cast_reg(fn, "skirt", "armour", [cord, tail, knot], [])



# ================================================================ Dunn: collar, chain + ledger + satchel
def cast_collar():
    fn = "neck_cast_collar"
    _civ_mats("bone_ivory")
    ths = list(range(50, 311, 13))
    rows = []
    for z, off in ((1.492, 0.044), (1.520, 0.046), (1.555, 0.052), (1.590, 0.064), (1.625, 0.080)):
        row = []
        for th in ths:
            q = _civ_head_pt(z, th if th <= 180 else th - 360, off)
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < off - 0.004:
                q = loc + nrm * (off - 0.004)
            row.append(q)
        rows.append(row)
    o = grid_obj("cast_collar", rows, lambda r, c: "bone_ivory")
    # an inner face so the collar reads from inside too (two-sided in game anyway): thicken by a second shell
    co = np.array([v.co[:] for v in o.data.vertices])
    wh = 0.5 * np.clip((co[:, 2] - 1.50) / 0.10, 0, 1)
    _civ_setw(o, {"chest": 1 - wh, "head": wh})
    return _cast_reg(fn, "neck", "cloak", [o], [], fitted=[o])


def cast_ledger():
    fn = "torso_cast_ledger"
    _cast_mat("plate_pale", "#D9DCDF"); _cast_mat("iron_grey", "#8E949E")
    _civ_mats("leather", "leather_brown", "paper_bone")
    # the tally chain: sagging across the chest from the left breast, then down to the ledger on the right hip
    path = []
    for t in np.linspace(0, 1, 9):
        x = 0.105 - 0.205 * t
        path.append((x, 1.385 - 0.075 * _km.sin(_km.pi * t * 0.8)))
    for t in np.linspace(0, 1, 7)[1:]:
        path.append((-0.100 - 0.03 * t, 1.34 - 0.32 * t))
    pts = [ns["wrap_out"](_cast_front_pt(x, z), 0.0) for x, z in path]
    rows = []
    for i, p_ in enumerate(pts):
        a_, b_ = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        tg = (b_ - a_).normalized()
        _, nrm, _, _ = BODY_BVH.find_nearest(p_)
        sd = tg.cross(nrm).normalized()
        rows.append([ns["wrap_out"](p_ + sd * 0.013, 0.026), ns["wrap_out"](p_ - sd * 0.013, 0.026)])
    # subdivide rows so links alternate quickly
    fine = []
    for i in range(len(rows) - 1):
        for t in (0.0, 0.5):
            fine.append([rows[i][j].lerp(rows[i + 1][j], t) for j in range(2)])
    fine.append(rows[-1])
    fine = [[ns["wrap_out"](q, 0.026) for q in r] for r in fine]
    chain = grid_obj("cast_ledger_chain", fine, lambda r, c: "plate_pale" if r % 2 else "iron_grey")
    _civ_skinw(chain)
    # the ledger on the right hip (rigid to hips): leather boards round bone pages
    h_, d = _cast_trunk_pt(-62, 0.965)
    book = _cast_box("cast_ledger_book", h_ + d * 0.058, d, (0.092, 0.036, 0.118), "leather")
    pages = _cast_box("cast_ledger_pages", h_ + d * 0.058 + _kV((0, 0, 0.0)), d, (0.098, 0.026, 0.108), "paper_bone")
    _civ_rigid(book, "hips"); _civ_rigid(pages, "hips")
    # satchel strap: left shoulder to the right hip at the back, satchel behind the right hip
    strap = _civ_ribbon("cast_ledger_strap", _cast_strap_path(0.120, 1.47, -0.15, 1.00), 0.030, 0.030, "leather_brown")
    h2, d2 = _cast_trunk_pt(-130, 0.97)
    bag = _cast_box("cast_ledger_bag", h2 + d2 * 0.072, d2, (0.150, 0.056, 0.130), "leather_brown")
    flap = _cast_box("cast_ledger_bagflap", h2 + d2 * 0.102 + _kV((0, 0, 0.032)), d2, (0.156, 0.010, 0.070),
                     "leather")
    _civ_rigid(bag, "hips"); _civ_rigid(flap, "hips")
    objs = [chain, book, pages, strap, bag, flap]
    return _cast_reg(fn, "torso", "armour", objs, [], fitted=[chain, strap])


# ================================================================ Tyler: hush cloth
def cast_hush():
    fn = "mask_cast_hush"
    _civ_mats("blood_dark")
    fl = [i for i in range(nF) if REGION[i] == "face_lower" and FC[i][2] < 1.690]
    m_ = shell("cast_hush", fl, lambda s_: 0.020 + 0.010 * float(np.clip((1.66 - P[s_][2]) / 0.08, 0, 1)),
               "blood_dark", smooth=8, clear=0.016, flat_top=1.676)
    _civ_rigid(m_, "head")
    return _cast_reg(fn, "mask", "underclothes", [m_], [], fitted=[m_])


# ================================================================ Daz: belt, pouches, pack, patches
def cast_pedlar(vest_obj):
    fn = "skirt_cast_pedlar"
    _civ_mats("leather", "leather_brown", "cloth_bone", "cloth_ash", "brass_dark")
    objs = []
    belt = _civ_ribbon("cast_pedlar_belt", _civ_ring_trunk(lambda an: 1.003 + 0.010 * _km.cos(an), 22), 0.040, 0.047,
                       "leather", closed=True)
    objs.append(belt)
    for k, (deg, z, sz, mt, fl) in enumerate(((78, 0.945, (0.110, 0.056, 0.120), "leather_brown", "leather"),
                                              (-84, 0.950, (0.090, 0.050, 0.100), "leather", "cloth_ash"),
                                              (150, 0.955, (0.090, 0.050, 0.090), "leather_brown", "leather"),
                                              (-150, 0.955, (0.080, 0.046, 0.085), "cloth_bone", "leather"))):
        h_, d = _cast_trunk_pt(deg, z)
        b = _cast_box(f"cast_pedlar_pouch{k}", h_ + d * (0.045 + sz[1] / 2), d, sz, mt)
        f = _cast_box(f"cast_pedlar_flap{k}", h_ + d * (0.047 + sz[1]) + _kV((0, 0, sz[2] * 0.25)), d,
                      (sz[0] * 1.06, 0.010, sz[2] * 0.5), fl)
        objs += [_civ_rigid(b, "hips"), _civ_rigid(f, "hips")]
    # the pack on the back (rigid to chest), a bedroll on top, two shoulder straps
    yb = _civ_back_y(0.0, 1.25)
    pc = _kV((0.0, yb + 0.088, 1.24))
    pack = _cast_box("cast_pedlar_pack", pc, _kV((0, 1, 0)), (0.250, 0.120, 0.250), "leather_brown")
    pflap = _cast_box("cast_pedlar_packflap", pc + _kV((0, 0.062, 0.060)), _kV((0, 1, 0)), (0.256, 0.012, 0.130),
                      "leather")
    roll = _cast_tube("cast_pedlar_roll", [pc + _kV((x, 0.0, 0.160)) for x in np.linspace(-0.15, 0.15, 5)],
                      lambda k: 0.046, lambda k: "cloth_ash" if k in (0, 3) else "cloth_bone", nside=8)
    objs += [_civ_rigid(pack, "chest"), _civ_rigid(pflap, "chest"), _civ_rigid(roll, "chest")]
    for sg, sd in ((1, "l"), (-1, "r")):
        sp = _cast_strap_path(sg * 0.105, 1.47, sg * 0.125, 1.14, 12)
        objs.append(_civ_ribbon(f"cast_pedlar_strap_{sd}", sp, 0.032, 0.040, "leather"))
    # patches sewn on the vest front: placed on the vest's own surface, 7 mm out
    from mathutils.bvhtree import BVHTree as _KBVH
    vo = bpy.data.objects[vest_obj]
    vest_bvh = _KBVH.FromPolygons([v.co.copy() for v in vo.data.vertices], [tuple(p_.vertices) for p_ in vo.data.polygons])

    def _cast_on(bvh, x, z):
        h_, n_, _, _ = bvh.ray_cast(_kV((x, -0.6, z)), _kV((0, 1, 0)))
        if h_ is None:
            return ns["wrap_out"](_cast_front_pt(x, z), 0.050)
        return h_ + _kV((0, -0.007, 0))

    for k, (x, z, w, h, mt) in enumerate(((0.082, 1.250, 0.055, 0.050, "leather_brown"),
                                          (-0.072, 1.100, 0.050, 0.055, "cloth_soot"),
                                          (0.068, 1.060, 0.040, 0.036, "cloth_ash"))):
        rows = [[_cast_on(vest_bvh, x + dx, z + dz) for dx in (-w / 2, 0, w / 2)] for dz in (-h / 2, 0, h / 2)]
        p_ = grid_obj(f"cast_pedlar_patch{k}", rows, lambda r, c, mt=mt: mt)
        objs.append(_civ_skinw(p_))
    return _cast_reg(fn, "skirt", "armour", objs, [], fitted=[belt])


# ================================================================ the outfits
def _cast_build():
    _cast_mat("grave_mud", "#8A7E6C")
    face = "head_face_base"
    O = {}
    # Old Hobb, the Gravekeeper: white fringe round a bald crown, grey stubble, ash shawl, a mud-brown coat (vest +
    # long skirts) whose hem is caked in grave dirt, soot shirt and sleeves
    O["npc_hobb"] = ([civ_face_beard("hair_grey", 0.0), civ_hair("balding", "hair_white"), civ_shawl("cloth_ash"),
                      civ_tunic("cloth_soot"), civ_vest("leather_brown"), civ_sleeves("cloth_soot"),
                      civ_trousers("cloth_soot"), civ_boots("leather"),
                      civ_gown("leather_brown", hem=0.16, trim="grave_mud")], {"lean": 0.8}, None)
    # Kayleigh, a lit child: dark plaits, blood-red scarf with ember edges over a short charcoal cloak, ash dress, bone sleeves
    O["npc_kayleigh"] = ([face, cast_plaits(), cast_scarf(),
                          civ_cape("robe_charcoal", hem=0.80, torn=False), civ_tunic("cloth_ash"),
                          civ_sleeves("cloth_bone"), civ_trousers("cloth_soot"), civ_boots("leather"),
                          civ_gown("cloth_ash", hem=0.22)], {"lean": 0.3, "narrow_waist": 0.2}, 0.78)
    # Brother Ketch, Ember Warden: tonsured, charcoal monk's robe, ragged ash mantle-cape, an ember cord
    O["npc_ketch"] = ([face, civ_hair("balding", "hair"), civ_cape("cloth_ash", hem=0.50, torn=True, mantle=True),
                       civ_tunic("robe_charcoal"), civ_sleeves("robe_charcoal"), civ_trousers("cloth_soot"),
                       civ_boots("leather"), civ_gown("robe_charcoal"), cast_sash()], {"lean": 0.4, "broad": 0.2},
                      None)
    # Ledger Dunn, Head Tallyman: tall and thin, black wide hat, long black coat, stiff bone collar, tally chain to a
    # chained ledger, satchel
    O["npc_dunn"] = ([face, civ_hair("crop", "hair"), civ_hat("cloth_navy", band="bone_ivory"), cast_collar(), cast_ledger(),
                      civ_tunic("cloth_navy"), civ_sleeves("cloth_navy"), civ_trousers("cloth_soot"),
                      civ_boots("leather"), civ_gown("cloth_navy", hem=0.20)], {"lean": 0.7, "narrow_waist": 0.4},
                     1.06)
    # Tyler, the Hush-Boy: black open hood and rag cape over a pale bone choir smock, a blood-red hush cloth
    O["npc_tyler"] = ([face, civ_hood("cloth_navy"), cast_hush(), civ_cape("cloth_navy", hem=0.55, torn=True),
                       civ_tunic("cloth_bone"), civ_sleeves("cloth_bone"), civ_trousers("cloth_soot"),
                       civ_boots("leather", wraps="cloth_ash"), civ_gown("cloth_bone", hem=0.56)], {"lean": 0.6},
                      0.9)
    # Daz the Pedlar: big, bearded, brown felt cap, patched bone vest over a slate shirt, bags on the belt and a pack on his back
    O["npc_daz"] = ([civ_face_beard("hair", 0.04), civ_hair("crop", "hair"), civ_cap("leather_brown"),
                     civ_tunic("cloth_slate"), civ_vest("cloth_bone"), civ_sleeves("cloth_slate", rolled=True),
                     civ_trousers("cloth_soot"), civ_boots("leather"), cast_pedlar("civ_vest_bone")],
                    {"bulk": 0.9, "heavy": 0.8, "broad": 0.3}, None)
    for k, (pcs, build, scale) in O.items():
        OUTFITS[k] = {"pieces": pcs, "default_build": build}
        if scale:
            OUTFITS[k]["scale"] = scale
    log("cast outfits: " + ", ".join(O))


_cast_build()
