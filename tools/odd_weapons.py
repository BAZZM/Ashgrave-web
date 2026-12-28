#!/usr/bin/env python3
"""The one-off quest weapons (Nan's rolling pin, Hobb's prize leek, a stick of Saltcote rock) as turned shapes.

Each is a profile turned about the weapon's long axis, a band of the profile per material, written as a plain .glb
into tools/parts/oni/ (where tools/set_icons.py draws icons from) and models/ (what the game fetches), with its row in
models/weapons.json: the hand at the origin, the weapon along +Y. Needs numpy only.

  python3 tools/odd_weapons.py
"""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SIDES = 14
COLOURS = {  # material name: sRGB hex. Names the cast's dyes already know, so item_dyes can recolour them.
    "leather": "8A5A34", "cloth_bone": "EFE7D2", "bone_ivory": "F4EEDC", "verdigris": "43654C", "pine": "6E9A5A",
    "blood_dark": "E0668F", "iron_dark": "3A2A20", "ember": "D23A2A",
}
# name: [(material, [(y, radius), ...]), ...], bottom to top. Metres.
SHAPES = {
    "rolling_pin": [
        ("iron_dark", [(-0.10, 0.0), (-0.10, 0.026), (-0.085, 0.030), (-0.07, 0.022)]),
        ("leather", [(-0.07, 0.022), (0.10, 0.022), (0.115, 0.034)]),
        ("cloth_bone", [(0.115, 0.034), (0.125, 0.074), (0.15, 0.082), (0.62, 0.082), (0.645, 0.074), (0.655, 0.034)]),
        ("leather", [(0.655, 0.034), (0.67, 0.022), (0.80, 0.022)]),
        ("iron_dark", [(0.80, 0.022), (0.815, 0.030), (0.83, 0.026), (0.83, 0.0)]),
    ],
    "prize_leek": [
        ("leather", [(-0.24, 0.0), (-0.24, 0.02), (-0.20, 0.035)]),
        ("bone_ivory", [(-0.20, 0.035), (-0.16, 0.07), (-0.08, 0.075), (0.0, 0.058), (0.42, 0.052)]),
        ("pine", [(0.42, 0.052), (0.66, 0.056), (0.74, 0.07)]),
        ("verdigris", [(0.74, 0.07), (0.95, 0.12), (1.12, 0.15), (1.22, 0.10), (1.30, 0.0)]),
    ],
    "saltcote_rock": [
        ("bone_ivory", [(-0.50, 0.0), (-0.50, 0.05), (-0.42, 0.05)]),
        ("blood_dark", [(-0.42, 0.05), (-0.12, 0.05)]),
        ("cloth_bone", [(-0.12, 0.055), (0.14, 0.055)]),   # the paper wrapper, where it is held
        ("ember", [(0.14, 0.058), (0.17, 0.058)]),          # the twist of red string
        ("blood_dark", [(0.17, 0.05), (0.50, 0.05)]),
        ("bone_ivory", [(0.50, 0.05), (0.58, 0.05)]),
        ("blood_dark", [(0.58, 0.05), (0.90, 0.05)]),
        ("bone_ivory", [(0.90, 0.05), (0.98, 0.05)]),
        ("blood_dark", [(0.98, 0.05), (1.16, 0.05), (1.16, 0.0)]),
    ],
}


def turned(profile):
    """Vertices, normals and triangles of one band."""
    pts = np.array(profile, float)
    ang = np.linspace(0, 2 * np.pi, SIDES, endpoint=False)
    d = np.gradient(pts, axis=0)
    out = np.stack([d[:, 0], -d[:, 1]], 1)  # outward in (radius, y)
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
    pos, nor = [], []
    for (y, r), (nr, ny) in zip(pts, out):
        for a in ang:
            pos.append((r * np.cos(a), y, r * np.sin(a)))
            nor.append((nr * np.cos(a), ny, nr * np.sin(a)))
    tri = []
    for i in range(len(pts) - 1):
        for j in range(SIDES):
            a, b = i * SIDES + j, i * SIDES + (j + 1) % SIDES
            tri += [(a, a + SIDES, b), (b, a + SIDES, b + SIDES)]
    return np.array(pos, "<f4"), np.array(nor, "<f4"), np.array(tri, "<u2")


def glb(shape):
    blob, views, accessors, prims, mats, names = b"", [], [], [], [], []

    def add(arr, target, kind, comp):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, "target": target})
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.size if kind == "SCALAR" else len(arr)), "type": kind}
        if kind == "VEC3" and target == 34962:
            acc["min"], acc["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accessors.append(acc)
        blob += arr.tobytes()
        return len(accessors) - 1

    for name, profile in shape:
        pos, nor, tri = turned(profile)
        if name not in names:
            names.append(name)
            s = np.array([int(COLOURS[name][i:i + 2], 16) / 255 for i in (0, 2, 4)])
            lin = np.where(s <= 0.04045, s / 12.92, ((s + 0.055) / 1.055) ** 2.4)
            mats.append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*lin.round(4).tolist(), 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.9}})
        prims.append({"attributes": {"POSITION": add(pos, 34962, "VEC3", 5126), "NORMAL": add(nor, 34962, "VEC3", 5126)},
                      "indices": add(tri.reshape(-1), 34963, "SCALAR", 5123), "material": names.index(name)})
    blob += b"\0" * (-len(blob) % 4)
    doc = {"asset": {"version": "2.0", "generator": "tools/odd_weapons.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": [{"mesh": 0, "name": "weapon"}], "meshes": [{"name": "weapon", "primitives": prims}], "materials": mats,
           "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": accessors}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    return struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob


def main():
    table_path = ROOT / "models/weapons.json"
    table = json.loads(table_path.read_text())
    for name, shape in SHAPES.items():
        data = glb(shape)
        for folder in ("tools/parts/oni", "models"):
            (ROOT / folder / f"wpn_{name}.glb").write_bytes(data)
        ys = [y for _, profile in shape for y, _ in profile]
        table[name] = dict(grip=[0, 0, 0], axis=[0, 1, 0], tip=round(max(ys), 2), butt=round(-min(ys), 2))
        print(name, len(data))
    table_path.write_text(json.dumps(table, indent=1) + "\n")


if __name__ == "__main__":
    main()
