#!/usr/bin/env python3
"""Pack the clan camp's modelled pieces (docs/art-to-3d/modular/oni/camp_*.glb, keep_*.glb and clan_*.glb) into two files the game reads
straight into meshes (overworld_clan_pieces.gd): game/land/clan_pieces.bin, and game/data/clan_pieces_low.bin for the phone tier (*_low.glb).
Run it again when a GLB changes, then tools/build.py.

Each file: a little-endian u32 length, that much JSON ({piece: {"at", "verts", "index", "runs": [[colour name, "rrggbb",
vertices], ...]}}), then for each piece at byte `at`: its positions in 1/512 m (every x, then every y, then every z), its
normals in 1/64 (one signed byte each, same order) and its indices. Positions and indices are kept as the step from the one
before, 16 bits, all the low bytes and then all the high ones: that way the lot gzips to a third of plain floats.
Vertices are in the order of the runs, so a colour is a stretch of them and can be swapped (a clan's cord)."""
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs/art-to-3d/modular/oni"
OUT = ROOT / "game/data"
SIZE = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
WIDE = {"SCALAR": 1, "VEC3": 3}


def srgb(linear: float) -> int:
    v = linear * 12.92 if linear <= 0.0031308 else 1.055 * linear ** (1 / 2.4) - 0.055
    return round(max(0.0, min(1.0, v)) * 255)


def read(path: Path) -> tuple:
    raw = path.read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20 : 20 + n])
    blob = raw[28 + n :]

    def values(i: int) -> list:
        acc = doc["accessors"][i]
        view = doc["bufferViews"][acc["bufferView"]]
        kind, size = SIZE[acc["componentType"]]
        wide = WIDE[acc["type"]]
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        step = view.get("byteStride", size * wide)
        return [struct.unpack_from("<%d%s" % (wide, kind), blob, start + k * step) for k in range(acc["count"])]

    for node in doc["nodes"]:
        assert not {"translation", "rotation", "scale", "matrix"} & set(node), "%s: a node is moved" % path.name
    pos, nor, idx, runs = [], [], [], []
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            mat = doc["materials"][prim["material"]]
            p, m = values(prim["attributes"]["POSITION"]), values(prim["attributes"]["NORMAL"])
            seen, first = {}, len(pos)
            order = [i[0] for i in values(prim["indices"])]
            for k in range(0, len(order), 3):
                # glTF winds its front faces the other way round from Godot.
                for i in (order[k], order[k + 2], order[k + 1]):
                    # Rounded to 2 mm, so the file packs small.
                    v = tuple(round(x * 512) / 512 for x in p[i]) + tuple(round(x * 64) / 64 for x in m[i])
                    if v not in seen:
                        seen[v] = len(pos)
                        pos.append(v[:3])
                        nor.append(v[3:])
                    idx.append(seen[v])
            colour = mat["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1])[:3]
            runs.append([mat["name"], "%02x%02x%02x" % tuple(srgb(c) for c in colour), len(pos) - first])
    return pos, nor, idx, runs


def steps(rows: list) -> bytes:
    """Each row as 16-bit steps from the value before (the first from 0), low bytes first."""
    d = [v - w for row in rows for v, w in zip(row, [0] + row[:-1])]
    raw = struct.pack("<%dh" % len(d), *d)
    return raw[::2] + raw[1::2]


def pack(out: Path, paths: list) -> None:
    head, blob = {}, b""
    for path in paths:
        pos, nor, idx, runs = read(path)
        head[path.stem.removeprefix("camp_").removesuffix("_low")] = {"at": len(blob), "verts": len(pos), "index": len(idx), "runs": runs}
        blob += steps([[round(v[k] * 512) for v in pos] for k in range(3)])
        blob += struct.pack("<%db" % (len(nor) * 3), *[round(v[k] * 64) for k in range(3) for v in nor]) + steps([idx])
        print("%-24s %5d triangles %5d vertices" % (path.stem, len(idx) // 3, len(pos)))
    text = json.dumps(head, separators=(",", ":")).encode()
    out.write_bytes(struct.pack("<I", len(text)) + text + blob)
    print("%s  %d bytes" % (out.relative_to(ROOT), out.stat().st_size))


def main() -> None:
    every = sorted([*SRC.glob("camp_*.glb"), *SRC.glob("keep_*.glb"), *SRC.glob("clan_*.glb")])
    pack(ROOT / "game/land/clan_pieces.bin", [p for p in every if not p.stem.endswith("_low")])
    pack(OUT / "clan_pieces_low.bin", [p for p in every if p.stem.endswith("_low")])


if __name__ == "__main__":
    sys.exit(main())
