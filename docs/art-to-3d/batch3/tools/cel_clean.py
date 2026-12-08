"""Clean a TRELLIS GLB for the cel look (headless Blender).

    blender -b --factory-startup -P cel_clean.py -- IN.glb CLEAN.glb CEL.glb --tris 8000 [--smooth] [--figure]

1. join meshes, merge by distance (UVs are per face corner, so they survive)
2. --smooth: Laplacian smooth (2 iterations, volume-preserving) to take out TRELLIS's shard noise
3. decimate (collapse, keeps UVs) to about --tris triangles
4. --figure: re-place at 1.8 m tall, feet on the ground, centred (the smoothing shrinks a little)
5. CLEAN.glb: the cleaned mesh with its original texture
6. CEL.glb: same mesh, albedo posterized: k-means to 5 colours (seeded near-black, dark ash, light ash,
   bone, blood red; the centres then move to the art's own colours), 5 px mode filter so regions are flat,
   512 px PNG packed in the GLB.
Writes CEL.glb.json with triangle counts and the 5 colours.
"""
import json
import os
import sys

import bmesh
import bpy
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
IN, CLEAN, CEL = [os.path.abspath(p) for p in a[:3]]
TRIS = int(a[a.index("--tris") + 1]) if "--tris" in a else 8000
SMOOTH, FIGURE = "--smooth" in a, "--figure" in a
SEED = np.array([[20, 20, 24], [62, 62, 68], [140, 138, 134], [214, 204, 182], [140, 26, 22]], float) / 255
rep = {"in": IN}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=IN)
ms = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in ms:
    o.select_set(True)
bpy.context.view_layer.objects.active = ms[0]
for o in ms:
    if o.parent:
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
if len(ms) > 1:
    bpy.ops.object.join()
M = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o is not M:
        bpy.data.objects.remove(o, do_unlink=True)


def tris():
    return sum(len(p.vertices) - 2 for p in M.data.polygons)


rep["tris_in"] = tris()
bm = bmesh.new(); bm.from_mesh(M.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.to_mesh(M.data); bm.free()
if SMOOTH:
    md = M.modifiers.new("smooth", "LAPLACIANSMOOTH")
    md.iterations, md.lambda_factor, md.lambda_border = 2, 0.5, 0.0
    md.use_volume_preserve = True
    bpy.ops.object.modifier_apply(modifier=md.name)
if tris() > TRIS:
    md = M.modifiers.new("dec", "DECIMATE")
    md.decimate_type = "COLLAPSE"
    md.ratio = TRIS / tris()
    bpy.ops.object.modifier_apply(modifier=md.name)
rep["tris_out"] = tris()
if FIGURE:
    v = np.array([x.co[:] for x in M.data.vertices])
    lo, hi = v.min(0), v.max(0)
    s = 1.8 / (hi[2] - lo[2])
    M.data.transform(__import__("mathutils").Matrix.Diagonal((s, s, s, 1)))
    v = np.array([x.co[:] for x in M.data.vertices])
    lo, hi = v.min(0), v.max(0)
    M.data.transform(__import__("mathutils").Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))


def export(path):
    bpy.ops.object.select_all(action="DESELECT")
    M.select_set(True)
    bpy.context.view_layer.objects.active = M
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_animations=False, export_image_format="AUTO")


export(CLEAN)

# posterize the base colour texture
mat = M.active_material
tex = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image)
img = tex.image
w, h = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
if w != 512:  # nearest-neighbour downsample is enough before a mode filter
    yi = (np.arange(512) * h / 512).astype(int); xi = (np.arange(512) * w / 512).astype(int)
    px = px[yi][:, xi]
rgb = px[..., :3].reshape(-1, 3)
alpha = px[..., 3].reshape(-1)
used = rgb[alpha > 0.5] if (alpha > 0.5).sum() > 100 else rgb
sample = used[np.random.default_rng(0).choice(len(used), min(60000, len(used)), replace=False)]
C = SEED.copy()
for _ in range(25):
    lab = np.argmin(((sample[:, None, :] - C[None]) ** 2).sum(-1), 1)
    for k in range(5):
        if (lab == k).any():
            C[k] = sample[lab == k].mean(0)
lab = np.argmin(((rgb[:, None, :] - C[None]) ** 2).sum(-1), 1).reshape(512, 512)
# 5 px mode filter: per-label box counts via summed-area tables
cnt = np.zeros((5, 512, 512))
for k in range(5):
    one = np.pad((lab == k).astype(np.int32), 2, mode="edge")
    sat = np.pad(one.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
    cnt[k] = sat[5:, 5:] - sat[:-5, 5:] - sat[5:, :-5] + sat[:-5, :-5]
lab = cnt.argmax(0)
out = np.concatenate([C[lab], np.ones((512, 512, 1))], -1).astype(np.float32)
new = bpy.data.images.new(os.path.basename(CEL)[:-4] + "_albedo", 512, 512, alpha=False)
new.pixels[:] = out.ravel()
new.file_format = "PNG"
new.pack()
tex.image = new
tex.interpolation = "Closest"
export(CEL)
rep["colours_rgb"] = [[int(round(x * 255)) for x in c] for c in C]
rep["texture"] = "512 px PNG, 5 colours, 5 px mode filter"
json.dump(rep, open(CEL + ".json", "w"), indent=1)
print("[cel_clean]", rep)
