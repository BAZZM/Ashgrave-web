#!/usr/bin/env python3
"""The halls' entrances and the parts of the bosses' grounds (tools/region_more/gates.py and arenas.py), packed for game/land/gate_look.gd.

    python3 tools/gate_parts.py                         writes game/land/gates.bin
    python3 tools/gate_parts.py --sheet OUT.png [name ...]   a picture of them, as tools/region_parts.py makes

A file of their own because it holds a third of what region_parts.bin does for the same drawing: each corner once (2 cm steps) and
the faces' corners, nothing else; the game works out the normals and the ink line's directions as it makes the mesh.
One line of JSON {name: {a: first byte, v: corners, p: faces, i: the faces' corners, c: [[colour, faces] ...]}}, then for each: x, y, z of
the corners (each less the one before, zigzag, low bytes then high bytes), a byte a face with its number of corners, and for each
corner of a face how far back from the newest corner it is, a byte."""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent / "region_more"))
import region_parts  # noqa: E402
import gates  # noqa: E402
import arenas  # noqa: E402
from land_parts import halves  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "game/land/gates.bin"
STEP = .02


class Faces(region_parts.Piece):
    """Keeps whole faces where the plain piece keeps triangles."""
    def __init__(self):
        super().__init__()
        self.many = []  # [colour, corners]

    def tri(self, col, a, b, c, n=None):
        m, o = self.at[-1]
        q = [tuple(int(v) for v in np.round((np.array(x, float) @ m.T + o) / STEP)) for x in (a, b, c)]
        if len(set(q)) < 3:
            return
        if self.many and self.many[-1][0] == col:
            f = self.many[-1][1]
            if f[0] == q[0] and len(f) < 16:
                if f[-1] == q[1] and q[2] not in f:
                    f.append(q[2])
                    return
                if f[1] == q[2] and q[1] not in f:
                    f.insert(1, q[1])
                    return
        self.many.append([col, q])

    def poly(self, col, pts, both=False):
        super().poly(col, pts)
        if both:
            super().poly(col, pts[::-1])


def pack(fn):
    p = Faces()
    fn(p)
    p.many.sort(key=lambda f: f[0])
    at, spots, sizes, back, cols = {}, [], [], [], []
    for col, f in p.many:
        if not cols or cols[-1][0] != region_parts.HUE[col] or col == "ember":
            if not (cols and cols[-1][0] == "ember" and col == "ember"):
                cols.append(["ember" if col == "ember" else region_parts.HUE[col], 0])
        cols[-1][1] += 1
        sizes.append(len(f))
        for q in f:
            # Only the newest 250 are looked at, so that "how far back" is a byte; one that is older is written again.
            if q not in at or len(spots) - at[q] > 250:
                at[q] = len(spots)
                spots.append(q)
                back.append(0)
            else:
                back.append(len(spots) - at[q])
    v = np.array(spots)
    d = np.diff(v, axis=0, prepend=np.zeros((1, 3), int)).T
    body = b"".join(halves((row << 1) ^ (row >> 63)) for row in d) + bytes(sizes) + bytes(back)
    return dict(v=len(v), p=len(sizes), i=len(back), c=cols), body, sum(s - 2 for s in sizes)


if __name__ == "__main__":
    drawn = gates.DRAWN + arenas.DRAWN
    if "--sheet" in sys.argv:
        i = sys.argv.index("--sheet")
        region_parts.PIECES = drawn
        region_parts.sheet(sys.argv[i + 1], sys.argv[i + 2:])
        sys.exit()
    table, body, tris = {}, b"", {}
    for fn in drawn:
        row, data, tris[fn.__name__] = pack(fn)
        table[fn.__name__] = dict(a=len(body), **row)
        body += data
    OUT.write_bytes(json.dumps(table, separators=(",", ":")).encode() + b"\n" + body)
    print(tris, sum(tris.values()), "triangles", OUT.stat().st_size, "bytes")
