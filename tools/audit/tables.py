#!/usr/bin/env python3
"""Markdown tables from docs/audit/memory_matrix.csv, for docs/audit/MEMORY.md.

    python3 tools/audit/tables.py [csv] [window] [quality]     # one table;  window: small|hd|phone, quality: full|safe
    python3 tools/audit/tables.py [csv] all                     # every window and quality

Megabytes are bytes / 1,048,576, one decimal. Columns: wasm heap (memory size / bytes in use), Godot's own texture, buffer and
video monitors, the page-side WebGL reading of textures and of vertex+index buffers, audio (decoded AudioBuffers), draws, prims, nodes.
"""
import csv
import sys

MB = 1048576.0
ORDER = ["empty", "empty3d", "settings", "tuned", "scripts", "title", "village", "meadow", "forest", "marsh", "quarry", "ruins", "ashlands",
         "tower", "duel_land", "duel_tower", "arena"]


def f(v, d=1):
    try:
        return ("%." + str(d) + "f") % (float(v) / MB)
    except (ValueError, TypeError):
        return "-"


def n(v):
    try:
        return "%d" % round(float(v))
    except (ValueError, TypeError):
        return "-"


def table(rows, window, quality):
    sel = [r for r in rows if r["window"] == window and (r["quality"] == quality or r["cell"] in ("empty", "empty3d", "settings", "tuned", "scripts"))]
    sel.sort(key=lambda r: ORDER.index(r["cell"]) if r["cell"] in ORDER else 99)
    out = ["| Spot | heap | in use | tex (Godot) | tex (GL) | bufs (Godot) | mesh+idx (GL) | video (Godot) | audio | draws | obj | prims | nodes | shadow draws / prims | renderer Pss | GPU proc Pss |",
           "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in sel:
        mesh = float(r["gl_vertex_static"] or 0) + float(r["gl_index"] or 0)
        sh = "-"
        if r["shadow_draw_on"]:
            sh = "%d / %dk" % (float(r["shadow_draw_on"]) - float(r["shadow_draw_off"]), (float(r["shadow_prim_on"]) - float(r["shadow_prim_off"])) / 1000)
        out.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
            r["cell"], f(r["wasm_heap"]), f(r["wasm_used"]), f(r["godot_tex"]), f(r["gl_tex_calls"]), f(r["godot_buf"]), f(mesh), f(r["godot_vid"]),
            f(r["audio_bytes"]), n(r["draw"]), n(r["obj"]), n(r["prim"]), n(r["nodes"]), sh, f(r["pss_renderer"], 0), f(r["pss_gpu"], 0)))
    return "\n".join(out)


def main():
    args = sys.argv[1:]
    path = args[0] if args and args[0].endswith(".csv") else "docs/audit/memory_matrix.csv"
    rest = [a for a in args if not a.endswith(".csv")]
    rows = list(csv.DictReader(open(path)))
    if not rest or rest[0] == "all":
        for w in ("small", "hd", "phone"):
            for q in ("full", "safe"):
                print("\n#### window %s, quality %s\n" % (w, q))
                print(table(rows, w, q))
    else:
        print(table(rows, rest[0], rest[1] if len(rest) > 1 else "full"))


if __name__ == "__main__":
    main()
