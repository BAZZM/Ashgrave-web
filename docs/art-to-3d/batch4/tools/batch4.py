"""Batch 4 (foes + Jamsheed, A-pose; seeds from inputs4/manifest4.json, outputs ID_s<seed> in out/batch4). Derived from batch2.py.
Overnight TRELLIS batch: manifest -> out/raw, out/hi, out/web, out/meta, LEDGER.md, REPORT.md.

Runs the TRELLIS pipeline directly (no API server; stop the server first so VRAM is free),
half precision, seed 1. Resumable: an item whose out/web/ID.glb and out/meta/ID.json exist is skipped.
One generation per item, then three texture bakes from it:
  raw: TRELLIS default export (simplify 0.95, 1024 texture)
  hi:  ~30k triangles, 2048 texture
  web: ~6k triangles / 512 texture (figures) or ~1.5k / 256 (gear)
Post-processing (trimesh): QC, scale (figures 1.8 m tall, gear longest side 1 m), feet on y=0,
centred on x/z, facing +Z (TRELLIS front view ends up facing +Z after its z-up -> y-up rotation).

Run with the app's venv python, from app/code:
  ..\code\venv\Scripts\python.exe ..\..\batch.py
"""
import datetime
import gc
import json
import os
import sys
import time
import traceback

ROOT = os.path.dirname(os.path.abspath(__file__))
CODE = os.path.join(ROOT, "app", "code")
os.chdir(CODE)
sys.path.insert(0, CODE)
os.environ.setdefault("ATTN_BACKEND", "xformers")
os.environ.setdefault("SPCONV_ALGO", "native")
os.environ["HF_HOME"] = os.path.join(ROOT, "cache", "huggingface")
os.environ["TORCH_HOME"] = os.path.join(ROOT, "cache", "torch")
os.environ["HF_HUB_DISABLE_XET"] = "1"
os.environ["PYTHONNOUSERSITE"] = "1"

import numpy as np
import torch
import trimesh
from PIL import Image

OUT = os.path.join(ROOT, "out", "batch4")
for d in ("raw", "hi", "web", "meta", "preview"):
    os.makedirs(os.path.join(OUT, d), exist_ok=True)
MANIFEST = os.path.join(ROOT, "inputs4", "manifest4.json")
LEDGER = os.path.join(OUT, "LEDGER.md")
INPUTS = ROOT
FIGURES = {"character", "enemy", "boss"}


def log(msg):
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def ratio_for(raw_faces, target):
    # TRELLIS's simplify + hole filling lands ~25% under the requested count, so aim higher
    return float(min(0.995, max(0.0, 1.0 - 1.3 * target / max(raw_faces, 1))))


def single_mesh(glb_path):
    s = trimesh.load(glb_path, force="scene")
    return s.dump(concatenate=True) if len(s.geometry) > 1 else list(s.geometry.values())[0]


def place(mesh, figure):
    """Scale, put feet on y=0, centre x/z. Returns the scale used."""
    b = mesh.bounds
    size = b[1] - b[0]
    scale = (1.8 / size[1]) if figure else (1.0 / max(size))
    mesh.apply_scale(scale)
    b = mesh.bounds
    mesh.apply_translation([-(b[0][0] + b[1][0]) / 2, -b[0][1], -(b[0][2] + b[1][2]) / 2])
    return scale


def qc(mesh):
    reasons = []
    vis = mesh.visual
    mesh = mesh.copy()
    mesh.merge_vertices(merge_tex=True, merge_norm=True)  # undo UV-seam splits before topology checks
    parts = mesh.split(only_watertight=False)
    n = len(mesh.faces)
    big = [p for p in parts if len(p.faces) >= 0.01 * n]
    loose = [p for p in parts if len(p.faces) < 0.01 * n]
    if len(big) > 6:
        reasons.append(f"{len(big)} large separate pieces")
    if loose:
        reasons.append(f"{len(loose)} loose bits under 1% of faces ({sum(len(p.faces) for p in loose)} faces)")
    edges = trimesh.grouping.group_rows(mesh.edges_sorted, require_count=1)
    open_frac = len(edges) / max(len(mesh.edges_unique), 1)
    if open_frac > 0.02:
        reasons.append(f"not manifold: {open_frac:.1%} open edges")
    has_uv = getattr(vis, "uv", None) is not None and len(vis.uv) > 0
    tex = getattr(getattr(vis, "material", None), "baseColorTexture", None)
    if not has_uv:
        reasons.append("no UVs")
    if tex is None:
        reasons.append("no texture")
    stats = {"pieces": len(parts), "loose_bits": len(loose), "open_edge_fraction": round(open_frac, 4),
             "uvs": bool(has_uv), "texture": None if tex is None else list(tex.size)}
    # Loose bits and some open edges are warnings; missing UV/texture or shattered meshes fail.
    hard = [r for r in reasons if r.startswith(("no ", "not manifold")) or "large separate" in r]
    return (len(hard) == 0), reasons, stats


def preview(mesh, path, res=256):
    """Front (+Z looking -Z) and back orthographic point-splat previews, side by side."""
    try:
        pts, fi = trimesh.sample.sample_surface(mesh, 120000)
        uv = mesh.visual.uv
        tex = np.asarray(mesh.visual.material.baseColorTexture.convert("RGB"))
        bary = trimesh.triangles.points_to_barycentric(mesh.triangles[fi], pts)
        puv = (uv[mesh.faces[fi]] * bary[:, :, None]).sum(1)
        h, w = tex.shape[:2]
        cols = tex[np.clip(((1 - puv[:, 1]) * (h - 1)).astype(int), 0, h - 1),
                   np.clip((puv[:, 0] * (w - 1)).astype(int), 0, w - 1)]
        b = mesh.bounds
        span = (b[1] - b[0]).max()
        img = np.full((res, res * 2, 3), 40, np.uint8)
        for k, sign in enumerate((1, -1)):
            x = (sign * (pts[:, 0] - (b[0][0] + b[1][0]) / 2) / span + 0.5) * (res - 1)
            y = (1 - (pts[:, 1] - b[0][1]) / span) * (res - 1)
            depth = sign * pts[:, 2]
            order = np.argsort(depth)  # far first, near last overwrites
            xi, yi = x[order].astype(int), y[order].astype(int)
            ok = (xi >= 0) & (xi < res) & (yi >= 0) & (yi < res)
            img[yi[ok], xi[ok] + k * res] = cols[order][ok]
        Image.fromarray(img).save(path)
    except Exception as e:
        log(f"preview failed: {e}")


BLENDER = os.path.join(ROOT, "blender", "blender-5.2.5-windows-x64", "blender.exe")


def blender_qc(glb):
    import subprocess
    tmp, rep = glb + ".bq.glb", glb + ".bq.json"
    try:
        subprocess.run([BLENDER, "-b", "--factory-startup", "--python", os.path.join(ROOT, "blender_qc.py"),
                        "--", glb, tmp, rep], capture_output=True, timeout=600)
        r = json.load(open(rep))
        os.replace(tmp, glb)
        os.remove(rep)
        return r
    except Exception as e:
        return {"qc": "fail", "reasons": [f"blender QC error: {e}"]}


def expand(items):
    out = []
    for it in items:
        for sd in it.get("seeds", [1]):
            e = dict(it); e["base_id"] = it["id"]; e["id"] = f"{it['id']}_s{sd}"; e["seed"] = sd
            out.append(e)
    return out


def export(mesh, path):
    mesh.export(path)
    return len(mesh.faces)


def main():
    man = expand(json.load(open(MANIFEST))["items"])
    only = set(sys.argv[1:])
    if only:
        man = [m for m in man if m["id"] in only or m["base_id"] in only]

    # keep the PC awake while this process runs (no admin needed; ends with the process)
    try:
        import ctypes
        ctypes.windll.kernel32.SetThreadExecutionState(0x80000000 | 0x00000001)  # ES_CONTINUOUS | ES_SYSTEM_REQUIRED
    except Exception:
        pass
    from trellis.pipelines import TrellisImageTo3DPipeline
    from trellis.utils import postprocessing_utils as pp
    pipe = TrellisImageTo3DPipeline.from_pretrained("jetx/TRELLIS-image-large")
    pipe.to(torch.float16)
    if "image_cond_model" in pipe.models:
        pipe.models["image_cond_model"].half()

    if not os.path.exists(LEDGER):
        open(LEDGER, "w").write("# TRELLIS batch 4 ledger\n\n")
    t_start = time.time()
    done = failed = skipped = 0
    since = 0
    for idx, it in enumerate(man):
        iid, cat = it["id"], it["category"]
        meta_p = os.path.join(OUT, "meta", iid + ".json")
        web_p = os.path.join(OUT, "web", iid + ".glb")
        if os.path.exists(meta_p) and os.path.exists(web_p):
            skipped += 1
            continue
        figure = cat in FIGURES
        src = os.path.join(INPUTS, it["input"])
        seed = it["seed"]
        meta = {"id": iid, "base_id": it["base_id"], "category": cat, "priority": it.get("priority"), "source_picture": it["input"],
                "original_art": it.get("source"), "source": it.get("source"), "provider": "trellis-local (TRELLIS, MIT)", "credits": 0,
                "licence": "MIT model; output owned by the owner",
                "date": datetime.datetime.now().isoformat(timespec="seconds"), "seed": seed,
                "settings": {"precision": "fp16", "ss_steps": 12, "ss_cfg": 7.5, "slat_steps": 12, "slat_cfg": 3.0}}
        t0 = time.time()
        log(f"[{idx+1}/{len(man)}] {iid} ({cat})")
        try:
            if not os.path.exists(src):
                raise FileNotFoundError(f"input picture missing: {it['input']}")
            img = Image.open(src).convert("RGBA")
            outs = pipe.run(img, seed=seed,
                            sparse_structure_sampler_params={"steps": 12, "cfg_strength": 7.5},
                            slat_sampler_params={"steps": 12, "cfg_strength": 3.0},
                            formats=["mesh", "gaussian"])
            torch.cuda.empty_cache(); gc.collect()
            gs, me = outs["gaussian"][0], outs["mesh"][0]
            raw_faces_full = int(me.faces.shape[0])
            web_t, web_tex = (6000, 512) if figure else (1500, 256)
            tri = {"trellis_mesh_before_simplify": raw_faces_full}
            for name, simp, tex in (("raw", 0.95, 1024),
                                    ("hi", ratio_for(raw_faces_full, 30000), 2048),
                                    ("web", ratio_for(raw_faces_full, web_t), web_tex)):
                m = pp.to_glb(gs, me, simplify=simp, texture_size=tex, verbose=False)
                torch.cuda.empty_cache(); gc.collect()
                if name != "raw":
                    place(m, figure)
                tri[name] = export(m, os.path.join(OUT, name, iid + ".glb"))
                if name == "hi":
                    preview(m, os.path.join(OUT, "preview", iid + ".png"))
            del outs, gs, me
            torch.cuda.empty_cache(); gc.collect()
            bq = {}
            for name in ("hi", "web"):
                bq[name] = blender_qc(os.path.join(OUT, name, iid + ".glb"))
                tri[name] = bq[name].get("faces_out", tri[name])
            ok, reasons, stats = qc(single_mesh(os.path.join(OUT, "hi", iid + ".glb")))
            reasons = [r for r in reasons if "loose bits" not in r]  # only TRELLIS fragments split by UV seams remain
            for name in ("hi", "web"):
                if bq[name].get("qc") != "pass":
                    ok = False
                    reasons += [f"{name}: {x}" for x in bq[name].get("reasons", ["blender QC did not run"])]
            meta.update({"triangles": tri, "qc": "pass" if ok else "fail", "qc_notes": reasons, "qc_stats": stats,
                         "blender_qc": bq,
                         "scale_note": "figures 1.8 m tall" if figure else "gear longest side 1.0 m",
                         "orientation": "Y up, feet on y=0, front faces +Z (check preview/ID.png: left=front, right=back)"})
            done += 1
        except Exception as e:
            meta.update({"qc": "fail", "error": f"{type(e).__name__}: {e}", "trace": traceback.format_exc()[-2000:]})
            log(f"FAILED {iid}: {e}")
            failed += 1
            torch.cuda.empty_cache(); gc.collect()
        meta["seconds"] = round(time.time() - t0, 1)
        json.dump(meta, open(meta_p, "w"), indent=1)
        if "error" in meta:
            # remove partial web output so a resume retries it
            if os.path.exists(web_p):
                os.remove(web_p)
        log(f"  -> {meta['qc']} in {meta['seconds']}s {meta.get('triangles', '')}")
        since += 1
        if since >= 5:
            since = 0
            with open(LEDGER, "a") as f:
                f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} — item {idx+1}/{len(man)}: done {done}, failed {failed}, "
                        f"skipped (already done) {skipped}, elapsed {(time.time()-t_start)/60:.0f} min\n")
    with open(LEDGER, "a") as f:
        f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} — run finished: done {done}, failed {failed}, skipped {skipped}, "
                f"elapsed {(time.time()-t_start)/60:.0f} min\n")
    write_report()


def write_report():
    man = expand(json.load(open(MANIFEST))["items"])
    metas = []
    for it in man:
        p = os.path.join(OUT, "meta", it["id"] + ".json")
        if os.path.exists(p):
            metas.append(json.load(open(p)))
    passed = [m for m in metas if m.get("qc") == "pass"]
    failed = [m for m in metas if m.get("qc") != "pass"]
    total = sum(m.get("seconds", 0) for m in metas)
    L = ["# TRELLIS batch 4 report (9 foes + Jamsheed, A-pose, weapon-free)", "",
         f"Generated {time.strftime('%Y-%m-%d %H:%M')}.", "",
         f"- Items in manifest: {len(man)}", f"- Attempted: {len(metas)}",
         f"- Passed QC: {len(passed)}", f"- Failed / needs attention: {len(failed)}",
         f"- Total generation time: {total/3600:.2f} h (avg {total/max(len(metas),1):.0f} s per item)", "",
         "## Needs manual attention", ""]
    for m in failed:
        why = m.get("error") or "; ".join(m.get("qc_notes", []))
        L.append(f"- **{m['id']}** ({m['category']}): {why}")
    warn = [m for m in passed if m.get("qc_notes")]
    if warn:
        L += ["", "## Passed with warnings", ""]
        for m in warn:
            L.append(f"- {m['id']}: {'; '.join(m['qc_notes'])}")
    L += ["", "## All items", "", "| id | seed | category | QC | seconds | raw | hi | web |", "|---|---|---|---|---|---|---|---|"]
    for m in metas:
        t = m.get("triangles", {})
        L.append(f"| {m['id']} | {m.get('seed')} | {m['category']} | {m.get('qc')} | {m.get('seconds')} | {t.get('raw','')} | {t.get('hi','')} | {t.get('web','')} |")
    open(os.path.join(OUT, "REPORT.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")


if __name__ == "__main__":
    if sys.argv[1:] == ["--report"]:
        write_report()
    else:
        main()
