"""Tower lesser foes: lesser1..lesser5 (outfit name = rig kind). Cheap: shared pieces by name + a few small new ones.

  lesser1  Ash Thrall      thrall pieces; neck_tl_ashscarf = the thrall scarf/mouth-wrap recoloured navy -> cloth_ash
  lesser2  Cistern Lurker  wight head/arms/hands/trousers, soot tunic, poacher loin rags, thrall feet;
                           neck_tl_collar = bare pale neck + a heavy iron ring on the shoulders, hasp, broken chain
  lesser3  Forge Hand      soot tunic/trousers, leather apron, pyre braces + gauntlets, boots;
                           head_tl_flue = bucket helm with a chimney stack (ember in the flue, ember eyes in the slit)
                           neck_tl_brazier = gorget + a brazier cage on the shoulders (two rings, bars, ember bed)
  lesser4  Rook Sentry     charcoal tunic/sleeves, poacher leggings, boots, heir gloves;
                           head_tl_rook = black helm with a bone beak, feather crest, ember eyes
                           neck_tl_feathers = cowl + two tiers of black feathers + a feather cloak down the back
  lesser5  Pyre Guard      pyre helm, gorget, pauldrons, tabard, gauntlets, sabatons over soot cloth (no new piece)

Needs (MOD_SETS): face_hair, civ, thrall (objects, for the recolour), and for the QC assemblies pyre, poacher, wight.
NOTE: sets run in sorted file order, so this file runs after thrall.py but BEFORE town*.py and wight.py; wight pieces
are only listed by name. civ pieces are made through civ.py's functions (cached in CIV_BUILT, so nothing is built twice).
"""
import math as _tm

import bmesh as _tbm

_tV = Vector
_TL = "tl_"


def _tl_mat(n, hexc):
    """Get-or-create (an existing name keeps its colour) and make it usable by shell/grid_obj."""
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


for _n_, _h_ in (("iron_black", "#1D1E23"), ("iron_dark", "#666D7A"), ("iron_grey", "#8E949E"), ("iron_pyre", "#414856"),
                 ("bone_ivory", "#E8E0CA"), ("antler_dark", "#24262B"), ("cloth_ash", "#B4B2AC"),
                 ("skin_pale", "#A2AEBC"), ("cloth_soot", "#4A5560")):
    _tl_mat(_n_, _h_)


def _tl_mk(name, polys, weld=1e-4):
    """polys: [(points, material, outward hint or None)] -> object (flat shaded, welded, all MNAMES slots)."""
    b_ = _tbm.new()
    for pts, mt, h in polys:
        try:
            f = b_.faces.new([b_.verts.new(_tV(p)) for p in pts])
        except ValueError:
            continue
        f.material_index = MNAMES.index(mt)
        f.normal_update()
        if h is not None and f.normal.dot(h) < 0:
            f.normal_flip()
    _tbm.ops.remove_doubles(b_, verts=b_.verts[:], dist=weld)
    me = bpy.data.meshes.new(name)
    b_.to_mesh(me)
    b_.free()
    for mn in MNAMES:
        me.materials.append(MAT[mn])
    return ns["new_obj"](name, me)


def _tl_rigid(o, bone):
    o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    for p_ in o.data.polygons:
        p_.use_smooth = False
    return o


def _tl_skinw(o):
    for v in o.data.vertices:
        bw = ns["body_weights"](v.co)
        for j in np.nonzero(bw > 1e-3)[0]:
            o.vertex_groups[GN[j]].add([v.index], float(bw[j]), "REPLACE")
    return o


def _tl_faces(*regs):
    return [i for i in range(nF) if REGION[i] in regs]


def _tl_box(c, sx, sy, sz, mat):
    c = _tV(c)
    out = []
    for ax, s_ in ((0, sx), (1, sy), (2, sz)):
        for sg in (-1, 1):
            n_ = _tV((0, 0, 0)); n_[ax] = sg
            u_, w_ = [_tV(((0, 1, 0), (0, 0, 1), (1, 0, 0))[ax]), _tV(((0, 0, 1), (1, 0, 0), (0, 1, 0))[ax])]
            du, dw = (sy, sz, sx)[ax] / 2, (sz, sx, sy)[ax] / 2
            p0 = c + n_ * (s_ / 2)
            out.append(([p0 - u_ * du - w_ * dw, p0 + u_ * du - w_ * dw, p0 + u_ * du + w_ * dw, p0 - u_ * du + w_ * dw],
                        mat, n_))
    return out


# the head's vertical axis and how far the head reaches from it (for the lathed helms)
_tl_hv = P[(P[:, 2] > 1.60) & (P[:, 2] < 1.80)]
_TL_HX, _TL_HY = 0.0, float((_tl_hv[:, 1].min() + _tl_hv[:, 1].max()) / 2)
_TL_HR = float(np.hypot(_tl_hv[:, 0] - _TL_HX, _tl_hv[:, 1] - _TL_HY).max())
_tl_nv = P[(P[:, 2] > 1.49) & (P[:, 2] < 1.54) & (np.abs(P[:, 0]) < 0.09)]
_TL_NY = float(_tl_nv[:, 1].mean())
log(f"tl head axis y {_TL_HY:.3f} reach {_TL_HR:.3f}; neck y {_TL_NY:.3f}")


def _tl_hp(a_deg, z, r):
    a = _tm.radians(a_deg)
    return _tV((_TL_HX + _tm.sin(a) * r, _TL_HY - _tm.cos(a) * r, z))


def _tl_lathe(prof, n, mat_of):
    """prof: [(z, r)] walked with the outside on the right (up the outside, down an inside); mat_of(k) per band."""
    polys = []
    for k in range(len(prof) - 1):
        (z0, r0), (z1, r1) = prof[k], prof[k + 1]
        for j in range(n):
            a0, a1, am = 360.0 * j / n, 360.0 * (j + 1) / n, _tm.radians(360.0 * (j + 0.5) / n)
            rad = _tV((_tm.sin(am), -_tm.cos(am), 0.0))
            hint = rad * (z1 - z0) + _tV((0, 0, 1)) * (r0 - r1)
            pts = [_tl_hp(a0, z0, r0), _tl_hp(a1, z0, r0), _tl_hp(a1, z1, r1), _tl_hp(a0, z1, r1)]
            if r1 < 1e-5:
                pts = pts[:3]
            elif r0 < 1e-5:
                pts = pts[1:]
            polys.append((pts, mat_of(k), hint))
    return polys


def _tl_patch(a0, a1, z0, z1, r, mat, na=1):
    """A curved patch on a cylinder of radius r about the head axis (angles in deg, 0 = front)."""
    out = []
    for k in range(na):
        b0, b1 = a0 + (a1 - a0) * k / na, a0 + (a1 - a0) * (k + 1) / na
        am = _tm.radians((b0 + b1) / 2)
        out.append(([_tl_hp(b0, z0, r), _tl_hp(b1, z0, r), _tl_hp(b1, z1, r), _tl_hp(b0, z1, r)], mat,
                    _tV((_tm.sin(am), -_tm.cos(am), 0.0))))
    return out


def _tl_lift(p, need):
    """Raise p until it is `need` clear of the body."""
    p = _tV(p)
    for _ in range(40):
        loc, nrm, _, _ = BODY_BVH.find_nearest(p)
        if (p - loc).dot(nrm) >= need:
            break
        p.z += 0.004
    return p


def _tl_ring_pts(rx, ry, n, gap, zmin=1.40):
    """Centre points of a hoop (radii rx, ry about the neck) resting `gap` above the shoulders and chest."""
    xy, zs = [], []
    for j in range(n):
        a = 2 * _tm.pi * j / n
        x, y = _tm.sin(a) * rx, _TL_NY - _tm.cos(a) * ry
        hit = BODY_BVH.ray_cast(_tV((x, y, 1.535)), _tV((0, 0, -1)), 0.20)[0]
        xy.append((x, y)); zs.append(hit.z if hit is not None else None)
    lo_ = max(zmin, min(z for z in zs if z is not None))
    zs = [max(lo_, z) if z is not None else lo_ for z in zs]
    sm = [max(zs[j], (zs[j - 1] + zs[j] + zs[(j + 1) % n]) / 3) for j in range(n)]
    out = [_tl_lift((xy[j][0], xy[j][1], sm[j] + gap), gap * 0.8) for j in range(n)]
    return [_tV((out[j].x, out[j].y, max(out[j].z, out[(n - j) % n].z))) for j in range(n)]  # left = right


def _tl_ring(cs, w, h, mat):
    """A square-section hoop through the centre points cs (w radial, h tall)."""
    n = len(cs)
    ds = []
    for j in range(n):
        d = _tV((cs[j].x, cs[j].y - _TL_NY, 0.0)).normalized()
        ds.append(d)
    up = _tV((0, 0, 1))
    polys = []
    for j in range(n):
        k = (j + 1) % n
        A = [cs[j] + ds[j] * sw * w / 2 + up * sh * h / 2 for sw, sh in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        B = [cs[k] + ds[k] * sw * w / 2 + up * sh * h / 2 for sw, sh in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        dm = (ds[j] + ds[k]).normalized()
        for e, hint in ((0, -up), (1, dm), (2, up), (3, -dm)):
            e2 = (e + 1) % 4
            polys.append(([A[e], A[e2], B[e2], B[e]], mat, hint))
    return polys


def _tl_mantle(name, mat, nrow, drop, rad, off0, off1, phase=0, ncol=28, z0=1.565, saw=0.6):
    """A capelet round the shoulders (civ_shawl's lay-out) whose hem is a saw of points (feathers / rags).
    drop, rad = (front, side, back)."""
    rows = []
    for r in range(nrow + 1):
        row = []
        for c in range(ncol + 1):
            t = r / nrow
            if r == nrow and (c + phase) % 2:
                t = (nrow - saw) / nrow
            th = 2 * _tm.pi * c / ncol
            fr, bk, sd = max(0.0, _tm.cos(th)), max(0.0, -_tm.cos(th)), _tm.sin(th) ** 2
            dz = drop[0] * fr ** 2 + drop[1] * sd + drop[2] * bk ** 2
            rr = 0.085 + t * (rad[0] * fr + rad[1] * sd + rad[2] * bk)
            p_ = _tV((_tm.sin(th) * rr, -_tm.cos(th) * rr * 0.95 + 0.012, z0 - t * dz))
            row.append(ns["wrap_out"](p_, off0 + (off1 - off0) * t))
        rows.append(row)
    o = grid_obj(name, rows, lambda r, c: mat)
    _civ_weld(o)
    for p_ in o.data.polygons:
        p_.use_smooth = False
    return _tl_skinw(o)


def _tl_recolour(names, remap, prefix):
    """Copies of already-built objects with materials renamed through `remap` -> the new objects."""
    out = []
    for n in names:
        src = bpy.data.objects[n]
        o = src.copy()
        o.data = src.data.copy()
        o.name = prefix + n
        sc.collection.objects.link(o) if o.name not in sc.collection.objects else None
        for i, m_ in enumerate(o.data.materials):
            if m_ is not None and m_.name in remap:
                o.data.materials[i] = MAT[remap[m_.name]]
        out.append(o)
    return out


def _tl_reg(fname, slot, layer, objs, hides, extra=None, fitted=None):
    for o in objs:
        o.data.update()
    PIECES.append((fname, slot, layer, [o.name for o in objs], hides, extra or {}))
    if fitted:
        globals().setdefault("FITTED_EXTRA", {})[fname] = [o.name for o in fitted]
    log(f"tl {fname}: {sum(tri_count(o) for o in objs)} tris")
    return fname


def _tower_lesser_build():
    up = _tV((0, 0, 1))

    # ============================================================ lesser1: the thrall scarf in ash
    _th_scarf = [p for p in PIECES if p[0] == "neck_thrall_scarf"][0]
    ash = _tl_recolour(_th_scarf[3], {"cloth_navy": "cloth_ash"}, _TL + "ash_")
    _tl_reg("neck_tl_ashscarf", "neck", "cloak", ash, list(_th_scarf[4]))

    # ============================================================ lesser2: iron collar ring
    nk = shell(_TL + "collar_neck", _tl_faces("neck"), 0.008, "skin_pale", smooth=1, clear=0.005)
    cs = _tl_ring_pts(0.158, 0.128, 16, 0.040)
    polys = _tl_ring(cs, 0.036, 0.046, "iron_black")
    f0 = cs[0]
    polys += _tl_box(f0 + _tV((0, -0.018, -0.004)), 0.050, 0.020, 0.056, "iron_grey")   # the hasp
    for k in range(3):                                                             # a broken chain down the chest
        c_ = _tl_lift(f0 + _tV((0.004 * (k % 2), 0.0, -0.050 - 0.036 * k)), 0.0)
        loc, nrm, _, _ = BODY_BVH.find_nearest(c_)
        c_ = _tV((c_.x, min(c_.y, loc.y - 0.026), c_.z))
        polys += _tl_box(c_, 0.024 if k % 2 == 0 else 0.012, 0.012 if k % 2 == 0 else 0.022, 0.040, "iron_dark")
    ring = _tl_rigid(_tl_mk(_TL + "collar_ring", polys), "chest")
    _tl_reg("neck_tl_collar", "neck", "armour", [nk, ring], ["neck"], fitted=[nk])

    # ============================================================ lesser3: forge-flue helm
    R = max(0.120, _TL_HR + 0.010)
    prof = [(1.555, R - 0.004), (1.585, R), (1.745, R), (1.790, R - 0.020), (1.815, 0.064), (1.825, 0.050),
            (1.930, 0.045), (1.940, 0.058), (1.962, 0.058), (1.962, 0.040), (1.935, 0.040), (1.935, 0.0)]
    fm = ["iron_grey", "iron_pyre", "iron_pyre", "iron_pyre", "iron_black", "iron_black", "iron_grey", "iron_grey",
          "iron_grey", "shadow", "ember"]
    polys = _tl_lathe(prof, 14, lambda k: fm[k])
    polys += _tl_patch(-46, 46, 1.688, 1.722, R + 0.004, "shadow", 6)                # the visor slit
    for sg in (-1, 1):                                                               # two ember eyes
        polys += _tl_patch(sg * 12, sg * 26, 1.696, 1.714, R + 0.007, "ember", 1)
    for k in range(3):                                                               # breath holes
        polys += _tl_patch(-3, 3, 1.600 + 0.024 * k, 1.612 + 0.024 * k, R + 0.004, "shadow", 1)
    flue = _tl_rigid(_tl_mk(_TL + "flue", polys), "head")
    _tl_reg("head_tl_flue", "head", "armour", [flue], ["head_top", "face_upper", "face_lower"],
            {"hides_slots": ["hair"]})

    # ============================================================ lesser3: brazier cage on the shoulders
    gor = shell(_TL + "brazier_gorget", _tl_faces("neck"), 0.040, "iron_black", smooth=3, clear=0.032)
    n = 14
    lo = _tl_ring_pts(0.168, 0.136, n, 0.032)
    zl = max(p.z for p in lo)
    lo = [_tV((p.x, p.y, max(p.z, zl - 0.030))) for p in lo]
    hi = [_tV((p.x * 1.12, _TL_NY + (p.y - _TL_NY) * 1.12, p.z + 0.072)) for p in lo]
    polys = _tl_ring(lo, 0.024, 0.024, "iron_dark") + _tl_ring(hi, 0.016, 0.016, "iron_dark")
    for j in range(n):                                                               # the bars
        a, b = lo[j], hi[j]
        d = _tV((a.x, a.y - _TL_NY, 0)).normalized()
        tg = up.cross(d).normalized() * 0.007
        for (p0, p1), h in ((((-1, 0), (1, 0)), d), (((1, 0), (0, -1)), -d + tg), (((0, -1), (-1, 0)), -d - tg)):
            q = lambda base, s_: base + tg * s_[0] + d * (0.010 * s_[1] + 0.004)
            polys.append(([q(a, p0), q(a, p1), q(b, p1), q(b, p0)], "iron_black", h))
    inn = []                                                                         # the ember bed
    for p in lo:
        q = _tV((p.x * 0.5, _TL_NY + (p.y - _TL_NY) * 0.5, p.z + 0.004))
        loc, nrm, _, _ = BODY_BVH.find_nearest(q)
        inn.append(q if (q - loc).dot(nrm) >= 0.024 else loc + nrm * 0.024)
    for j in range(n):
        k = (j + 1) % n
        polys.append(([inn[j], inn[k], lo[k] + up * 0.006, lo[j] + up * 0.006], "ember", up))
    cage = _tl_rigid(_tl_mk(_TL + "brazier_cage", polys), "chest")
    _tl_reg("neck_tl_brazier", "neck", "armour", [gor, cage], ["neck"], fitted=[gor])

    # ============================================================ lesser4: rook helm
    R = max(0.116, _TL_HR + 0.008)
    prof = [(1.572, R - 0.016), (1.61, R - 0.003), (1.70, R), (1.755, R - 0.012), (1.795, R - 0.045), (1.818, 0.040),
            (1.826, 0.0)]
    polys = _tl_lathe(prof, 14, lambda k: "iron_black")
    top, bot, tip = _tl_hp(0, 1.712, R + 0.004), _tl_hp(0, 1.598, R - 0.004), _tV((0, _TL_HY - R - 0.165, 1.578))
    mid = _tV((0, _TL_HY - R - 0.085, 1.668))
    for sg in (-1, 1):                                                               # the beak
        sd = _tl_hp(sg * 30, 1.652, R - 0.002)
        ch = _tV((sg, -0.2, 0))
        polys += [([top, mid, sd], "bone_ivory", ch + up), ([mid, tip, sd], "bone_ivory", ch + up * 0.5),
                  ([sd, tip, bot], "bone_ivory", ch - up)]
        polys += _tl_patch(sg * 22, sg * 52, 1.682, 1.722, R + 0.004, "shadow", 2)   # eye socket
        polys += _tl_patch(sg * 30, sg * 44, 1.692, 1.712, R + 0.007, "ember", 1)    # ember eye
    for k, (y0, zt, ln) in enumerate(((-0.02, 1.80, 0.11), (0.03, 1.795, 0.13), (0.07, 1.765, 0.12))):  # crest
        b0 = _tV((0, _TL_HY + y0 - 0.035, zt - 0.006 * k))
        b1 = _tV((0, _TL_HY + y0 + 0.030, zt - 0.02 - 0.012 * k))
        tp = _tV((0, _TL_HY + y0 + 0.06 + ln * 0.75, zt + 0.045 - 0.03 * k + ln * 0.25))
        for sg in (-1, 1):
            w_ = _tV((sg * 0.012, 0, 0))
            polys.append(([b0 + w_, b1 + w_, tp], "antler_dark", _tV((sg, 0, 0))))
        polys.append(([b0 - _tV((0.012, 0, 0)), b0 + _tV((0.012, 0, 0)), tp], "antler_dark", up))
    rook = _tl_rigid(_tl_mk(_TL + "rook", polys), "head")
    _tl_reg("head_tl_rook", "head", "armour", [rook], ["head_top", "face_upper", "face_lower"],
            {"hides_slots": ["hair"]})

    # ============================================================ lesser4: feather mantle + feather cloak
    cowl = shell(_TL + "feather_cowl", _tl_faces("neck"), 0.036, "antler_dark", smooth=3, clear=0.028)
    lowt = _tl_mantle(_TL + "feather_low", "antler_dark", 3, (0.17, 0.10, 0.16), (0.10, 0.20, 0.11), 0.046, 0.066)
    upt = _tl_mantle(_TL + "feather_up", "iron_black", 2, (0.09, 0.05, 0.09), (0.07, 0.13, 0.08), 0.060, 0.082,
                     phase=1)
    hit = BODY_BVH.ray_cast(_tV((0, -0.6, 1.455)), _tV((0, 1, 0)))[0]
    cc = hit + _tV((0, -0.082, 0))
    clasp = _tl_rigid(_tl_mk(_TL + "feather_clasp", [([cc + _tV((-0.02, 0, 0)), cc + _tV((0, 0, -0.03)),
                                                       cc + _tV((0.02, 0, 0)), cc + _tV((0, 0, 0.022))],
                                                      "bone_ivory", _tV((0, -1, 0)))]), "chest")
    # the cloak: one sheet from the shoulder blades to the knee, saw-toothed feather hem, on one cloth chain
    cols, nrow, ztop, zhem, off = 8, 7, 1.44, 0.60, 0.064
    rows = []
    for r in range(nrow + 1):
        row = []
        for c in range(cols + 1):
            u = c / cols * 2 - 1
            t = r / nrow
            hz = zhem + 0.10 * u * u + (0.13 if c % 2 else 0.0)
            x0 = u * 0.165
            z = ztop + (hz - ztop) * t
            x = x0 * (1 + 0.55 * t ** 1.2)
            y = _civ_back_y(x0, z) + off + 0.10 * t ** 1.4 - 0.07 * abs(u) ** 2.2 * (0.35 + 0.65 * t)
            q = _tV((x, y, z))
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < off - 0.01:
                q = loc + nrm * (off - 0.01)
            row.append(q)
        rows.append(row)
    cloak = grid_obj(_TL + "feather_cloak", rows, lambda r, c: "antler_dark" if (r // 2) % 2 == 0 else "iron_black")
    for p_ in cloak.data.polygons:
        p_.use_smooth = False
    mc = cols // 2
    js = []
    for j in range(4):
        z = ztop - 0.04 + (zhem + 0.10 - ztop + 0.04) * j / 3
        rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mc].z - z))
        js.append(_tV((rows[rr_][mc].x, rows[rr_][mc].y, z)))
    chn = add_chain("cloth_tl_feather", js, "chest")
    co = np.array([v.co[:] for v in cloak.data.vertices])
    topw = np.clip(1 - (ztop - co[:, 2]) / 0.10, 0, 1)
    hipw = 0.45 * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1) * (1 - topw)
    final = {"chest": topw, "hips": hipw}
    for k, w in _civ_chain_w(co, chn, ztop, zhem + 0.06).items():
        final[k] = w * (1 - topw - hipw)
    _civ_setw(cloak, final)
    _tl_reg("neck_tl_feathers", "neck", "cloak", [cowl, lowt, upt, clasp, cloak], ["neck"], fitted=[cowl])

    # ============================================================ outfits (civ pieces through civ.py: cached)
    tunic_soot, trous_soot, boots = civ_tunic("cloth_soot"), civ_trousers("cloth_soot"), civ_boots("leather")
    OUTFITS["lesser1"] = {"pieces": ["head_thrall_skull", "neck_tl_ashscarf", "torso_thrall_tunic", "arms_thrall_bare",
                                     "hands_thrall_bare", "legs_thrall_shorts", "feet_thrall_bare"],
                          "default_build": {"lean": 0.9}}
    OUTFITS["lesser2"] = {"pieces": ["head_wight_head", "neck_tl_collar", tunic_soot, "arms_wight_bare",
                                     "hands_wight_bare", "legs_wight_trousers", "feet_thrall_bare",
                                     "skirt_poacher_loin"],
                          "default_build": {"lean": 1.0, "narrow_waist": 0.4}}
    OUTFITS["lesser3"] = {"pieces": ["head_tl_flue", "neck_tl_brazier", tunic_soot, civ_apron("leather", bib=True, hem=0.40),
                                     "arms_pyre_braces", "hands_pyre_gauntlets", trous_soot, boots],
                          "default_build": {"broad": 0.9, "thick_arms": 0.7, "bulk": 0.4, "narrow_waist": 0.5}}
    OUTFITS["lesser4"] = {"pieces": ["head_tl_rook", "neck_tl_feathers", civ_tunic("robe_charcoal"),
                                     civ_sleeves("robe_charcoal"), "hands_heir_gloves", "legs_poacher_leggings", boots],
                          "default_build": {"lean": 0.5, "broad": 0.2}}
    OUTFITS["lesser5"] = {"pieces": ["head_pyre_helm", "neck_pyre_gorget", "shoulder_l_pyre_pauldron",
                                     "shoulder_r_pyre_pauldron", "skirt_pyre_tabard", "hands_pyre_gauntlets",
                                     "feet_pyre_sabatons", tunic_soot, civ_sleeves("cloth_soot"), trous_soot],
                          "default_build": {"bulk": 0.3, "broad": 0.3}, "scale": 0.9}


_tower_lesser_build()
