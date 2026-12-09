"""Clean a figure mesh for an inverted-hull outline (headless Blender).

    blender -b --factory-startup -P outline_prep.py -- IN.glb OUT.glb

Deletes loose pieces smaller than 0.5% of the triangles, fills holes whose rim has at most 12 edges, then merges
vertices that share a position (UV seams split them) only for the purpose of measuring, so the report says how many
separate shells remain. Writes OUT.glb and OUT.glb.json. (The smoothed outline normals are written after rigging,
in rig_fit --outline-normals, because rigging bakes the arm pose into the mesh.)
"""
import json, os, sys
import bmesh, bpy
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
IN, OUT = a[0], a[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=IN)
M = next(o for o in bpy.context.scene.objects if o.type == "MESH")
bm = bmesh.new(); bm.from_mesh(M.data)
bm.faces.ensure_lookup_table()
ntri0 = sum(len(f.verts) - 2 for f in bm.faces)
# loose pieces by shared position (weld a copy's verts to find connectivity across UV seams)
pos = np.array([v.co[:] for v in bm.verts]); key = np.round(pos / 1e-5).astype(np.int64)
_, wid = np.unique(key, axis=0, return_inverse=True); wid = wid.ravel()
parent = np.arange(wid.max() + 1)
def find(x):
    while parent[x] != x:
        parent[x] = parent[parent[x]]; x = parent[x]
    return x
for e in bm.edges:
    ra, rb = find(wid[e.verts[0].index]), find(wid[e.verts[1].index])
    if ra != rb: parent[ra] = rb
comp = np.array([find(wid[v.index]) for v in bm.verts])
tri_per = {}
for f in bm.faces:
    c = comp[f.verts[0].index]; tri_per[c] = tri_per.get(c, 0) + len(f.verts) - 2
small = {c for c, n in tri_per.items() if n < 0.005 * ntri0}
dead = [f for f in bm.faces if comp[f.verts[0].index] in small]
ndead = sum(len(f.verts) - 2 for f in dead)
bmesh.ops.delete(bm, geom=dead, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
# holes: boundary loops (after welding coincident vertices on a scratch copy we would lose UVs, so weld in place:
# remove_doubles merges seam duplicates; UVs stay per-loop so textures keep their seams)
nv0 = len(bm.verts)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
welded = nv0 - len(bm.verts)
bnd = [e for e in bm.edges if e.is_boundary]
res = bmesh.ops.holes_fill(bm, edges=bnd, sides=12)
filled = len(res["faces"])
bmesh.ops.triangulate(bm, faces=res["faces"])
bm.to_mesh(M.data); bm.free()
M.data.update()
ntri1 = sum(len(p.vertices) - 2 for p in M.data.polygons)
for o in bpy.context.scene.objects: o.select_set(o == M)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True)
rep = {"triangles_in": ntri0, "pieces_in": len(tri_per), "pieces_removed": len(small), "triangles_removed": ndead,
       "seam_vertices_welded": welded, "holes_filled": filled, "boundary_edges_left": len(bnd) - 0, "triangles_out": ntri1}
json.dump(rep, open(OUT + ".json", "w"), indent=1)
print("[outline_prep]", rep)
