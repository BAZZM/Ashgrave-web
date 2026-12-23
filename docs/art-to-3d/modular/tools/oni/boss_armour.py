"""Shoulder and chest armour for the other bosses (batch 12), from the same patterns as Gravemaul's, each with its own idea."""


def _oni_boss_armour():
    sin, cos, pi = _sm.sin, _sm.cos, _sm.pi
    V = _sV

    def pair(who, cols, **k):
        sg_paint({"shadow": "121317", **cols})
        extra = k.pop("extra", None)
        for sg, sd in ((1, "l"), (-1, "r")):
            o, surf = sg_sode(f"a{who}_", sg, **k)
            if extra:
                o += extra(surf, sg)
            sg_plain(f"shoulder_{sd}_{who}_sode", o)

    # Warden: the light of the furnace shows between the plates; a grate in the belly
    C = {"iron_black": "3E424B", "iron_dark": "6A6460", "ember": "FFB347", "robe_charcoal": "33343C", "iron_grey": "8B7B66"}
    pair("furnace", C, main="iron_black", trim="iron_dark", cord="ember", n=4, size=1.04)
    o = sg_do("dfur_", "iron_black", "iron_dark", "robe_charcoal")
    fy = sg_trunk(0, 1.150, .052)[0].y
    c0 = V((0, fy, 1.150))
    g_ = [[c0 + V((sin(2 * pi * j / 18) * r, y + .055 * (sin(2 * pi * j / 18) * r / .1) ** 2, cos(2 * pi * j / 18) * r)) for j in range(18)] for y, r in
          ((.002, .002), (.000, .066), (-.016, .070), (-.022, .084), (-.012, .096), (.030, .098))]
    o.append(sg_grid("dfur_gate", g_, lambda r, c: "ember" if r == 0 else "iron_dark" if r < 4 else "iron_grey", closed=True, hint=lambda p: p - c0 - V((0, .06, 0))))
    for x in (-.040, 0, .040):
        L = _sm.sqrt(.078 ** 2 - x * x)
        o.append(sg_sweep(f"dfur_bar{x}", [c0 + V((x, -.010 + 5.5 * x * x, z)) for z in (-L, 0, L)], .0105, "iron_black", 6, up=V((0, -1, 0))))
    o.append(sg_studs("dfur_nails", [(c0 + V((sin(q) * .088, -.016 + .055 * (sin(q) * .88) ** 2, cos(q) * .088)), V((sin(q) * .3, -1, cos(q) * .3))) for q in np.linspace(0, 2 * pi, 9)[:-1]], .012, .009, "iron_grey"))
    sg_plain("torso_furnace_do", o)

    # Duelist: a light close chest of narrow rows, and the big vermilion sash
    sg_paint({"cloth_slate": "566079", "iron_grey": "8D8778", "cloth_navy": "2E3446", "blood_dark": "C23A2C"})
    o = sg_do("dkit_", "cloth_slate", "iron_grey", "cloth_navy", lames=5, top=1.290, swell=.014)
    path = [sg_trunk(2 * pi * i / 24, 1.010 + .012 * cos(2 * pi * i / 24), .046)[0] for i in range(25)]
    rows = [[p + V((0, 0, z)) + (p - V((0, SG_YC, p.z))).normalized() * d for p in path[:-1]] for z, d in ((-.052, -.012), (-.046, .010), (-.016, .016), (-.012, .008), (.012, .008), (.016, .016), (.046, .010), (.052, -.012))]
    o.append(sg_grid("dkit_sash", rows, "blood_dark", closed=True, hint=lambda p: p - V((0, SG_YC, p.z))))
    k0 = sg_trunk(_sR(-128), 1.010, .066)[0]
    o.append(sg_ball("dkit_knot", k0, .042, "blood_dark", 10, 6, (1, 1, .9)))
    out_ = (k0 - V((0, SG_YC, k0.z))).normalized()
    sd = V((out_.y, -out_.x, 0))
    for sg in (1, -1):  # a bow of two fat loops and two broad ends
        o.append(sg_sweep(f"dkit_loop{sg}", sg_curve([k0, k0 + sd * sg * .070 + V((0, 0, .046)) + out_ * .02, k0 + sd * sg * .130 + V((0, 0, .010)) + out_ * .02, k0 + sd * sg * .075 + V((0, 0, -.026)) + out_ * .015, k0], 9),
                          [.014, .020, .024, .026, .026, .024, .022, .018, .015, .013], "blood_dark", 6, up=lambda p: out_, flat=.55))
        o.append(sg_sweep(f"dkit_end{sg}", sg_curve([k0, k0 + sd * sg * .030 + V((0, 0, -.100)) + out_ * .022, k0 + sd * sg * .052 + V((0, 0, -.230)) + out_ * .030], 5), [.018, .026, .032, .036, .038, .036], "blood_dark", 6, up=lambda p: out_, flat=.32))
    sg_plain("torso_kitsune_do", o)

    # Regent: lacquer rows with a bone rim; ribs raised on the chest under a small gold sun
    C = {"iron_dark": "4B4458", "iron_grey": "857B6C", "bone_ivory": "D6CBB0", "ember": "E3AE45", "robe_charcoal": "322E3E", "leather": "8A7448"}
    pair("regent", C, main="iron_dark", trim="iron_grey", cord="leather", n=6, size=.94, length=.240)
    o = sg_do("dreg_", "iron_dark", "iron_grey", "robe_charcoal", lames=3, top=1.170)
    for k, z in enumerate((1.375, 1.325, 1.275, 1.225)):
        for sg in (1, -1):
            pts = [sg_trunk(_sR(sg * a), z - .030 * (a / 80) ** 1.5 + .010 * sin(pi * a / 80), .064 - .012 * (a / 80))[0] for a in (9, 28, 48, 66, 80)]
            o.append(sg_sweep(f"dreg_rib{k}{sg}", sg_curve(pts, 6), [.013, .0155, .016, .0155, .014, .012, .007], "bone_ivory", 6, up=lambda p: p - V((0, SG_YC, p.z)), flat=.8))
    o.append(sg_sweep("dreg_breastbone", [sg_trunk(0, z, .062)[0] for z in (1.405, 1.36, 1.30, 1.24, 1.195)], [.012, .019, .017, .016, .009], "bone_ivory", 7, up=V((0, -1, 0)), flat=.8))
    c0 = sg_trunk(0, 1.372, .082)[0]
    o.append(sg_ball("dreg_sun", c0, .030, "ember", 12, 6, (1, .5, 1)))
    sg_plain("torso_regent_do", o)

    # King: scalloped shell rows with barnacles
    C = {"iron_black": "3B4550", "iron_grey": "7F8878", "verdigris": "4F8578", "bone_ivory": "C3BCA6"}

    def barn(surf, sg):
        sp = [surf(s, u) for s, u in ((.14, .30), (.10, .44), (.30, .36), (.36, .70), (.56, .28), (.20, .62))]
        o_ = [sg_ball(f"aking_b{sg}{k}", p + d * .012, r, lambda t, a: "bone_ivory" if t > .25 else "shadow", 8, 6, (1, 1, 1)) for k, ((p, d), r) in enumerate(zip(sp, (.026, .020, .017, .022, .018, .016)))]
        return o_
    pair("emperor", C, main="iron_black", trim="verdigris", cord="iron_grey", n=4, size=1.06, scallop=.030, knots=False, extra=barn)

    # Gaz: one round pot-lid pauldron on his left, a bull's boss in the middle
    sg_paint({"iron_dark": "5C5A5E", "leather": "4A3A34", "iron_grey": "8F7A52", "bone_ivory": "CDBD9C"})
    ax = V((.80, -.10, .60)).normalized()
    c0 = V((.235, .060, 1.500))
    up = (V((0, 0, 1)) - ax * ax.z).normalized(); sd = ax.cross(up)
    prof = [(.012, .092), (.050, .086), (.056, .076), (.095, .064), (.128, .040), (.134, .046), (.158, .026), (.166, .004), (.158, -.010), (.120, .014), (.012, .050)]
    rows = [[c0 + (up * cos(2 * pi * j / 20) + sd * sin(2 * pi * j / 20)) * r + ax * h for j in range(20)] for r, h in prof]
    o = [sg_grid("agaz_lid", rows, lambda r, c: ("iron_grey", "leather", "iron_dark", "iron_dark", "leather", "iron_grey", "iron_grey", "iron_grey", "shadow", "shadow")[r], closed=True,
                 hint=lambda p: (p - (c0 - ax * .10)) if (p - c0).dot(ax) > .092 - .55 * ((p - c0) - ax * (p - c0).dot(ax)).length - .012 else (c0 - ax * .10 - p))]
    b_ = _sbm.new(); b_.from_mesh(o[0].data); _sbm.ops.remove_doubles(b_, verts=b_.verts[:], dist=1e-5); _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:]); b_.to_mesh(o[0].data); b_.free()
    o.append(sg_studs("agaz_nails", [(c0 + (up * cos(q) + sd * sin(q)) * .146 + ax * .036, ax) for q in np.linspace(0, 2 * pi, 13)[:-1]], .012, .012, "bone_ivory"))
    o.append(sg_ball("agaz_boss", c0 + ax * .092, .034, "iron_grey", 10, 6))
    # a stuffed leather pad under the lid, sitting on the joint
    o.append(sg_ball("agaz_pad", V((.205, .062, 1.452)), .098, "leather", 12, 7, (1.1, 1, .95)))
    sg_plain("shoulder_l_gaz_lid", o)


_oni_boss_armour()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
