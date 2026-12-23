"""The Cow and Calf rocks for the Ilkley moor: gritstone in thick rounded beds, split by upright joints, turf on the flat tops.
Metres, true size, origin on the ground in the middle; the ground side is open and runs 0.6 m below 0."""
import random as _rnd


def _oni_rocks():
    V = _sV
    sg_paint({"iron_grey": "77746C", "iron_dark": "56565A", "shadow": "2A2B31", "verdigris": "5C6B4B", "cloth_bone": "9A9483"})

    def slab(bm, c, size, rot, seed, round_=.30):
        """One rounded block: a cube pushed toward an ellipsoid, slightly uneven."""
        rr = _rnd.Random(seed)
        t = _sbm.new(); _sbm.ops.create_cube(t, size=2.0)
        _sbm.ops.subdivide_edges(t, edges=t.edges[:], cuts=7, use_grid_fill=True)
        ph = [rr.uniform(0, 6.28) for _ in range(6)]
        M = _sm_rot(rot)
        for v in t.verts:
            p = v.co.copy()
            q = p / max((abs(p.x) ** 5 + abs(p.y) ** 5 + abs(p.z) ** 5) ** (1 / 5), 1e-6)
            q = p.lerp(q, 1.0)
            q *= 1 + .035 * _sm.sin(2.1 * q.x + ph[0]) + .035 * _sm.sin(2.3 * q.y + ph[1]) + .03 * _sm.sin(2.7 * q.z + ph[2])
            v.co = M @ V((q.x * size[0], q.y * size[1], q.z * size[2])) + V(c)
        me = bpy.data.meshes.new("t"); t.to_mesh(me); t.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)

    from mathutils import Euler

    def _sm_rot(r):
        return Euler([_sR(a) for a in r]).to_matrix()

    def rock(name, slabs, voxel, tris, turf, dip=0.0):
        bm = _sbm.new()
        for k, (c, s, r) in enumerate(slabs):
            slab(bm, c, s, r, k * 7 + len(name))
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        for q in bpy.context.selected_objects:
            q.select_set(False)
        o.select_set(True)
        m = o.modifiers.new("v", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel
        m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 3
        bpy.ops.object.modifier_apply(modifier="v"); bpy.ops.object.modifier_apply(modifier="s")
        bm = _sbm.new(); bm.from_mesh(o.data)
        for v in bm.verts:  # the beds dip to one side
            v.co.z += dip * v.co.x * min(max(v.co.z / 3, 0), 1)
        _sbm.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -.6), plane_no=(0, 0, -1), clear_outer=True)
        bm.to_mesh(o.data); bm.free()
        n = sum(len(p.vertices) - 2 for p in o.data.polygons)
        m = o.modifiers.new("d", "DECIMATE"); m.ratio = tris / n; m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
        names = ["iron_grey", "iron_dark", "verdigris", "cloth_bone"]
        o.data.materials.clear()
        tmp = sg_ball(name + "_m", V((0, 0, -50)), .01, "iron_grey", 4, 3)
        for q in tmp.data.materials:
            o.data.materials.append(q)
        ix = {q.name: k for k, q in enumerate(tmp.data.materials)}
        bpy.data.objects.remove(tmp)
        for p in o.data.polygons:
            p.use_smooth = True
            z, nz = p.center.z, p.normal.z
            p.material_index = ix[names[2 if nz > .86 and z > turf else 1 if nz < -.60 else 0]]
        o.data.set_sharp_from_angle(angle=_sR(38))
        return o

    # the Cow: a long crag, sheer to the front (-Y here, +Z in the file), its top leaning out, stepped back into the hill behind
    cow = []
    r_ = _rnd.Random(44)
    for x, w, h, y, lean in ((-9.2, 2.6, 7.2, 1.2, 4), (-4.6, 2.7, 10.6, .2, 3), (.4, 2.9, 12.8, -.6, 5), (5.4, 2.7, 11.0, .3, 2), (9.9, 2.4, 7.6, 1.5, -3)):
        z = -1.0
        k = 0
        while z < h - .6:
            t = min(r_.uniform(2.0, 3.2), h - z)
            out = -.55 * (z / 12) + r_.uniform(-.35, .35)
            cow.append(((x + r_.uniform(-.25, .25), y + out, z + t / 2), (w * r_.uniform(.94, 1.06), 3.6 - .06 * z, t / 2 * 1.06), (r_.uniform(-3, 1), lean * .6, r_.uniform(-6, 6))))
            z += t; k += 1
    cow += [((-2.5, 4.6, 2.6), (6.5, 3.2, 3.4), (6, 0, 4)), ((5.0, 5.0, 2.2), (5.5, 3.0, 3.0), (5, 2, -5)), ((1.4, 4.0, 6.2), (4.0, 2.6, 2.4), (4, 0, 2)),
            ((-7.4, -4.4, .5), (1.8, 1.4, 1.3), (8, 12, 20)), ((7.6, -4.2, .3), (1.5, 1.7, 1.1), (-6, 10, -14)), ((3.0, -5.0, .1), (1.1, .9, .8), (4, 20, 40))]
    sg_plain("rock_cow", [rock("rock_cow", cow, .24, 3000, 3.0, .10)])

    # the Calf: one great fallen block tipped on its corner, with a smaller one wedged beneath it
    calf = [((0, 0, 2.7), (3.1, 2.5, 1.45), (14, -11, 12)), ((.25, .1, 4.55), (2.5, 2.1, .95), (15, -13, 9)), ((-.5, .2, 1.0), (2.5, 2.1, 1.1), (3, 5, -8)),
            ((2.7, -1.2, .45), (1.2, 1.0, .85), (10, 14, 30)), ((-3.0, -1.0, .2), (.9, 1.1, .7), (-8, 9, 10))]
    sg_plain("rock_calf", [rock("rock_calf", calf, .13, 1500, 4.6)])
    # loose boulders to scatter round them
    for k, (s, r) in enumerate((((1.2, .9, .75), (8, 6, 0)), ((.8, 1.0, .55), (-6, 12, 20)), ((1.7, 1.2, .6), (3, -5, 10)))):
        sg_plain(f"rock_grit_{k + 1}", [rock(f"rock_grit_{k + 1}", [((0, 0, s[2] * .55), s, r), ((s[0] * .5, -s[1] * .5, s[2] * .15), (s[0] * .5, s[1] * .5, s[2] * .5), (0, 10, 25))], .07, 320, .5)])


_oni_rocks()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
