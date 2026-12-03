#!/usr/bin/env python3
"""Markdown tables from tools/audit/perf_survey.js output (docs/audit/PERF.md, docs/audit/ENGINE_UPGRADE.md).

    python3 tools/audit/perf_report.py survey FILE.json [FILE.json ...]     per size/quality: one row per phase (median of runs)
    python3 tools/audit/perf_report.py idle FILE.json [...]                 baselines (median of runs per size)
    python3 tools/audit/perf_report.py load FILE.json [...]                 cold load: ready and first frames, each run
    python3 tools/audit/perf_report.py sizes FILE.json                      download sizes
MB here is 1,048,576 bytes.
"""
import json
import statistics
import sys

MB = 1048576.0


def med(xs):
    xs = [x for x in xs if isinstance(x, (int, float)) and x >= 0]
    return statistics.median(xs) if xs else None


def f(v, scale=MB, nd=1):
    if v is None:
        return "-"
    return ("%%.%df" % nd) % (v / scale)


def view(v):
    return "%dx%d@%g" % (v["w"], v["h"], v["dpr"])


def survey(files):
    groups = {}
    for fn in files:
        d = json.load(open(fn))
        for r in d["runs"]:
            k = (view(r["view"]), r["quality"])
            g = groups.setdefault(k, {"rows": {}, "n": 0, "errors": [], "warnings": set()})
            g["n"] += 1
            g["errors"] += r.get("errors", [])
            g["warnings"] |= set(r.get("warnings", []))
            for row in r["rows"]:
                g["rows"].setdefault(row["phase"], []).append(row)
    for (v, q), g in groups.items():
        print("\n#### %s, %s (%d run%s; median)\n" % (v, q, g["n"], "s" if g["n"] > 1 else ""))
        print("| phase | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | audio | JS | renderer | GPU proc | draws | objects | prims | nodes |")
        print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
        for ph, rows in g["rows"].items():
            m = lambda k: med([x.get(k) for x in rows])
            glbr = med([(x.get("glBuf") or 0) + (x.get("glRb") or 0) for x in rows])
            print("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
                ph, f(m("heap"), nd=0), f(m("mused")), f(m("tex")), f(m("buf")), f(m("vid")), f(m("glTex")), f(glbr), f(m("drawbuf")),
                f(m("audioLive")), f(m("js")), f(m("renderer_main") or m("renderer"), nd=0), f(m("gpu"), nd=0),
                f(m("draw"), 1, 0), f(m("obj"), 1, 0), f(m("prim"), 1000, 0) + "k", f(m("nodes"), 1, 0)))
        if g["errors"]:
            print("\nerrors: " + " | ".join(sorted(set(g["errors"])))[:600])
        if g["warnings"]:
            print("\nconsole warnings/errors: " + " | ".join(sorted(g["warnings"]))[:1500])


def idle(files):
    groups = {}
    for fn in files:
        d = json.load(open(fn))
        for r in d["runs"]:
            groups.setdefault((d["site"].rstrip("/").split("/")[-1], view(r["view"])), []).append(r["rows"][0])
    print("| site | size | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | JS | renderer | wasm mem (res.) | wasm bytes | code | other anon | files | GPU proc | browser | draws | n |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for (s, v), rows in groups.items():
        m = lambda k: med([x.get(k) for x in rows])
        glbr = med([(x.get("glBuf") or 0) + (x.get("glRb") or 0) for x in rows])
        print("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %d |" % (
            s, v, f(m("heap"), nd=0), f(m("mused")), f(m("tex")), f(m("buf")), f(m("vid")), f(m("glTex")), f(glbr), f(m("drawbuf")), f(m("js")),
            f(m("renderer_main") or m("renderer"), nd=0), f(m("r_wasm_mem")), f(m("r_wasm_bytes")), f(m("r_code")), f(m("r_anon")), f(m("r_file")),
            f(m("gpu"), nd=0), f(m("browser"), nd=0), f(m("draw"), 1, 0), len(rows)))


def load(files):
    print("| site | run | engine ready (ms) | 3 frames after (ms) | wasm heap at title | malloc in use |")
    print("|---|---|---|---|---|---|")
    for fn in files:
        d = json.load(open(fn))
        s = d["site"].rstrip("/").split("/")[-1]
        rs = []
        for i, r in enumerate(d["runs"]):
            h = r.get("heap_at_title") or {}
            rs.append((r["ready_ms"], r["frames_ms"]))
            print("| %s | %d | %.0f | %.0f | %s | %s |" % (s, i + 1, r["ready_ms"], r["frames_ms"], f(h.get("heap"), nd=0), f(h.get("mused"))))
        print("| %s | median | %.0f | %.0f | | |" % (s, statistics.median([x[0] for x in rs]), statistics.median([x[1] for x in rs])))


def sizes(files):
    for fn in files:
        d = json.load(open(fn))
        print("| file | raw | gzip -6 | brotli -11 |")
        print("|---|---|---|---|")
        t = [0, 0, 0]
        for x in d["files"]:
            print("| %s | %s | %s | %s |" % (x["file"], f(x["raw"], nd=2), f(x["gzip"], nd=2), f(x["brotli"], nd=2)))
            t[0] += x["raw"]; t[1] += x["gzip"]; t[2] += x["brotli"]
        print("| **total** | **%s** | **%s** | **%s** |" % (f(t[0], nd=2), f(t[1], nd=2), f(t[2], nd=2)))


def compare(files):
    """Engines side by side: LABEL=FILE.json pairs (survey files of the same sizes/quality), selected phases."""
    data = {}
    labels = []
    for arg in files:
        lab, fn = arg.split("=", 1)
        labels.append(lab)
        for r in json.load(open(fn))["runs"]:
            for x in r["rows"]:
                data.setdefault((view(r["view"]), r["quality"], x["phase"], lab), []).append(x)
    keys = sorted({(k[0], k[1]) for k in data})
    cols = [("mused", 1, "malloc in use"), ("vid", 1, "Godot video"), ("glTex", 1, "GL tex"), ("renderer_main", 0, "renderer"),
            ("gpu", 0, "GPU proc"), ("draw", None, "draws"), ("worklets", None, "audio worklets made")]
    for v, q in keys:
        print("\n#### %s, %s: %s\n" % (v, q, " / ".join(labels)))
        print("| phase | " + " | ".join(c[2] for c in cols) + " |")
        print("|---|" + "---|" * len(cols))
        for ph in ["title", "land-village", "land-forest", "land-ruins", "duel-solo", "tower", "duel-pack"]:
            cells = []
            for k, nd, _ in cols:
                vals = []
                for lab in labels:
                    m = med([x.get(k) for x in data.get((v, q, ph, lab), [])])
                    vals.append("-" if m is None else ("%.0f" % m if nd is None else f(m, nd=nd)))
                cells.append(" / ".join(vals))
            print("| %s | %s |" % (ph, " | ".join(cells)))


if __name__ == "__main__":
    {"survey": survey, "idle": idle, "load": load, "sizes": sizes, "compare": compare}[sys.argv[1]](sys.argv[2:])
