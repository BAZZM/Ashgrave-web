"""Delete stray geometry from a GLB inside a box (headless Blender), keep everything else (texture included).

    blender -b --factory-startup -P trim_mesh.py -- IN.glb OUT.glb --absx 0.30 --z 0.28 0.47

Box in fractions of the model's height H (Blender axes, z up): |x| > absx*H and z0*H < z - zmin < z1*H.
Used for the brute's chains hanging from both wrists (they stuck out as a rod in the T-pose).
"""
import json
import os
import sys

import bmesh
import bpy

a = sys.argv[sys.argv.index("--") + 1:]
IN, OUT = [os.path.abspath(p) for p in a[:2]]
AX = float(a[a.index("--absx") + 1])
Z0, Z1 = float(a[a.index("--z") + 1]), float(a[a.index("--z") + 2])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=IN)
M = next(o for o in bpy.context.scene.objects if o.type == "MESH")
mw = M.matrix_world
zs = [(mw @ v.co).z for v in M.data.vertices]
zmin, H = min(zs), max(zs) - min(zs)
bm = bmesh.new(); bm.from_mesh(M.data)
dead = [v for v in bm.verts if abs((mw @ v.co).x) > AX * H and Z0 * H < (mw @ v.co).z - zmin < Z1 * H]
n0 = len(bm.verts)
bmesh.ops.delete(bm, geom=dead, context="VERTS")
bm.to_mesh(M.data); bm.free()
bpy.ops.object.select_all(action="DESELECT")
M.select_set(True)
bpy.context.view_layer.objects.active = M
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True,
                          export_animations=False, export_image_format="AUTO")
rep = {"in": IN, "box": {"abs_x_gt": AX, "z_between": [Z0, Z1]}, "vertices_in": n0, "deleted": len(dead),
       "tris_out": sum(len(p.vertices) - 2 for p in M.data.polygons)}
json.dump(rep, open(OUT + ".trim.json", "w"), indent=1)
print("[trim_mesh]", rep)
