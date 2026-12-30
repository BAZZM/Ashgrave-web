#!/usr/bin/env python3
"""Pack the map pieces drawn in Blender (plain meshes, flat colours, metres, foot on the ground) for
game/scripts/overworld_spots.gd, which draws them on the desktop tier:

  tools/parts/rocks/*.glb  the land's gates, pines, rocks and wayside things  -> game/land/land_parts.bin
  tools/parts/town/*.glb   Ballusbag's houses, walls and bridges              -> game/land/town_parts.bin
  tools/parts/gags/*.glb   the odd things the cities' quests talk about       -> game/land/gag_parts.bin (game/land/gags.gd)

The first line of a file is JSON, {piece: {"at": where its bytes start after that line, "v": corners, "t": triangles,
"col": [colour name, triangles, its colour in the part], in order}} (and "k": steps to a centimetre, where a small piece wants
finer ones than whole centimetres). A piece's bytes, laid out so that the download's
gzip makes them small (a third of the plain layout): the corners in the order the triangles first use them; x of every
corner, then y, then z, in whole centimetres, each as its step from the corner before, zigzag (0 -1 1 -2 .. = 0 1 2 3 ..),
all low bytes before all high bytes; normals and ink directions (x of all, y, z, int8, 100 = 1); then each triangle corner
as (the next corner not used yet) - (the corner it uses), again low bytes before high bytes.
"Ink" is one direction for each place, the mean of the faces that meet there, so the ink line stays closed round hard
edges. Run it when a part changes, then tools/build.py. Python 3 + NumPy."""
import json
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "game" / "land"


def shown(linear):
    """A glTF colour (linear) as the hex the game's colours are written in."""
    c = np.array(linear[:3])
    c = np.where(c <= .0031308, c*12.92, 1.055*np.power(c, 1/2.4)-.055)
    return "".join(f"{round(float(v)*255):02X}" for v in np.clip(c, 0, 1))


def halves(numbers):
    b = np.asarray(numbers).astype("<u2").tobytes()
    return b[::2]+b[1::2]


def pack(path, k=1):
    """`path`: a .glb, or its [(material, points, normals, triangles)] (tools/region_parts.py draws its own)."""
    if not isinstance(path, list):
        from tailor_import import plain  # reads every figure's part, so only where a .glb is asked for
        path = plain(path)
    rows, tri, col, base = [], [], [], 0
    for mat, p, n, t in path:
        row = np.concatenate([np.round(p*100*k), np.round(n*100)], 1).astype(int)
        row, at = np.unique(row, axis=0, return_inverse=True)
        t = at.reshape(-1)[t]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        rows.append(row)
        tri.append(t+base)
        col.append([mat["name"], len(t), shown(mat["pbrMetallicRoughness"]["baseColorFactor"])])
        base += len(row)
    rows, tri = np.concatenate(rows), np.concatenate(tri)
    _, place = np.unique(rows[:, :3], axis=0, return_inverse=True)
    place = place.reshape(-1)
    # Each face counts once at a place whatever its size, or a wall would outweigh the window frame that meets it.
    ink = np.zeros((place.max()+1, 3))
    a, b, c = (rows[tri[:, i], :3].astype(float) for i in range(3))
    face = np.cross(b-a, c-a)
    face /= np.maximum(np.linalg.norm(face, axis=1), 1e-9)[:, None]
    seen = set()
    for i in range(3):
        for f, q in zip(face, place[tri[:, i]]):
            key = (int(q), *np.round(f, 1))
            if key not in seen:
                seen.add(key)
                ink[q] += f
    size = np.linalg.norm(ink, axis=1)
    ink = (ink/np.maximum(size, 1e-9)[:, None])[place]
    flat = size[place] < .05  # a sheet seen from both sides: along its own normal
    ink[flat] = rows[flat, 3:]/100
    assert len(rows) < 65536, path
    ink = np.round(ink*100).astype(int)
    _, first = np.unique(tri.ravel(), return_index=True)
    order = tri.ravel()[np.sort(first)]
    new = np.zeros(len(rows), int)
    new[order] = np.arange(len(order))
    rows, ink, tri = rows[order], ink[order], new[tri].ravel()
    step = np.diff(rows[:, :3], axis=0, prepend=np.zeros((1, 3), int)).T
    assert abs(step).max() < 32768, path
    following = np.concatenate([[0], np.maximum.accumulate(tri)[:-1]+1])
    data = (halves((step << 1) ^ (step >> 63))+rows[:, 3:].astype("i1").T.tobytes()+ink.astype("i1").T.tobytes()
            + halves(following-tri))
    return dict(v=len(rows), t=len(tri)//3, col=col, **(dict(k=k) if k != 1 else {})), data


if __name__ == "__main__":
    for folder, name, k in (("rocks", "land_parts", 1), ("town", "town_parts", 1), ("gags", "gag_parts", 5)):
        table, body = {}, b""
        for p in sorted((HERE / "parts" / folder).glob("*.glb")):
            row, data = pack(p, k)
            table[p.stem] = dict(at=len(body), **row)
            body += data
        out = OUT / f"{name}.bin"
        out.write_bytes(json.dumps(table, separators=(",", ":")).encode()+b"\n"+body)
        print(name, {k: v["t"] for k, v in table.items()}, out.stat().st_size, "bytes")
