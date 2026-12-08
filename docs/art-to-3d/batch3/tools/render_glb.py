"""Workbench render of GLBs side by side: blender -b --factory-startup -P render_glb.py -- OUT.png A.glb [B.glb ...]
Front (facing -Y in Blender) and back for each; studio light, texture colours, ortho."""
import math, os, sys, bpy, numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
OUT, FILES = os.path.abspath(a[0]), [os.path.abspath(x) for x in a[1:]]
T = (400, 560)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"; sh = sc.display.shading
sh.light = "STUDIO"; sh.color_type = "TEXTURE"; sh.background_type = "VIEWPORT"; sh.background_color = (0.16, 0.16, 0.17)
sc.render.resolution_x, sc.render.resolution_y = T
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"
tiles = []; tmp = OUT + "_t.png"
for f in FILES:
    for o in list(sc.objects):
        if o is not cam: bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=f)
    vs = [o.matrix_world @ v.co for o in sc.objects if o.type == "MESH" for v in o.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
    c = (lo + hi) / 2; cam.data.ortho_scale = max(hi - lo) * 1.15
    for yaw in (0, 180):
        r = math.radians(yaw)
        cam.location = c + Vector((math.sin(r) * 10, -math.cos(r) * 10, 0))
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(tmp); tiles.append(np.array(im.pixels[:]).reshape(T[1], T[0], 4)); bpy.data.images.remove(im)
os.remove(tmp)
sheet = np.concatenate(tiles, 1)
out = bpy.data.images.new("s", sheet.shape[1], sheet.shape[0], alpha=True); out.pixels[:] = sheet.ravel()
out.filepath_raw = OUT; out.file_format = "PNG"; out.save()
