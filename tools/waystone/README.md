# Ashgrave road waystone

Run Blender 5.1 with `blender -b --factory-startup -P build.py` to regenerate waystone.json and proof.png beside the script. The proof uses studio lighting and a ground plane, excluded from the game data.

Godot 4 coordinates in meters, +Y up, +Z front, ground-centered origin. Dimensions 0.832 x 2.600 x 0.832 m. No rotation or scale conversion needed.

Read vertices as [x,y,z]. Faces are [i,j,k,p] with zero-based indices and clockwise front faces as viewed from outside. Use flat normals (c - a).cross(b - a).normalized() for positions a,b,c or call SurfaceTool.generate_normals() on the expanded triangles. Keep backface culling on. The ribbon tails have explicit reverse triangles.

Use palette[p] as an sRGB hex color. Index 8 and 9 are amber emitters with emission strength 2.2 in the proof. Light center is (0,1.805,0) if adding a point light.
