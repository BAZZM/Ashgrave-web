#!/usr/bin/env python3
"""Turn a Midjourney picture into a file the game shows (docs/ASSET_PIPELINE.md, "2D art from Midjourney").

Midjourney cannot draw transparency: its pictures stand on a plain white or grey ground. This tool takes that ground
away, trims, fits the subject to the size the brief asks for, and writes a lossy WebP with alpha that the game reads
at run time with `Art.tex()` (game/scripts/art.gd). No Godot editor or import step is involved: the file goes into
game/art/, which tools/build.py packs as it is.

    python3 -I tools/art_prep.py PICK.png [PICK.png ...]        # the id is the file name: icon_iron_longsword.png
    python3 -I tools/art_prep.py PICK.png --id icon_ember_ring   # or give it
    python3 -I tools/art_prep.py sheet SHEET.png --grid 4x2 --ids copper_ore,iron_ore,...   # cut a sheet into icons
    options: --tol N (how far from the ground colour still counts as ground, 0-255, default 38),
             --holes / --no-holes (also remove ground colour enclosed by the outline: the logo's letter counters;
             on by default for ui_logo only), --out DIR (write there instead of game/ and the page's loading/ folder: for trying things out),
             --quality N (WebP quality, default 85), --px N (icon and frame side, default 256; the game ships 128,
             the size Art.ICON_PX decodes them at, so a bigger file only costs download)

What each kind of id gets (from its prefix; brief section 1, 6.5 and 6.7):

    icon_*      ground removed, trimmed, fitted inside 224 px and centred on 256 x 256 (16 px margin)  -> game/art/
    frame_*     ground removed outside AND inside the border (the centre must be clear), 256 x 256        -> game/art/
    ui_logo     ground removed, trimmed, kept in proportion, at most 1024 wide                          -> game/art/ and loading/
    ui_title_backdrop  as ui_logo, but to game/art/ only (the title's backdrop; the words are drawn in-engine)
    ui_splash   nothing removed (opaque), cropped to 16:9 from the centre, 1920 x 1080                   -> loading/ only
    anything else is refused.

The ground is taken away by a flood fill from the picture's border (and for frames from its centre too): only
ground colour that touches the border goes, so white or bone inside the ink outline (a blade's shine, a page) stays.
An outline with a gap lets the fill in: lower --tol, or close the gap in the picture. Ground colour enclosed by the
subject (the hole of a ring) stays too, unless --holes is given (the logo's default: the inside of an A must clear). The edge is softened over
1-2 px: pixels near the removed ground fade by how close they are to the ground colour, and their colour has the
ground taken out of it, so no white rim is left. Colours are bled into the clear pixels (and kept: WebP `exact`) so a
filtered texture has no dark or light halo.
"""
import argparse
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
GAME_ART = ROOT / "game" / "art"
PAGE_ART = ROOT / "loading"

ICON = 256
MARGIN = 16
LOGO_MAX_W = 1024
SPLASH = (1920, 1080)


def kind_of(art_id: str) -> str:
    if art_id.startswith("icon_"):
        return "icon"
    if art_id.startswith("frame_"):
        return "frame"
    if art_id in ("ui_logo", "ui_splash"):
        return art_id[3:]
    if art_id == "ui_title_backdrop":
        return "logo"  # cut out like the logo (holes cleared), but only for the game: the page has its own splash
    raise SystemExit("%s: unknown kind of id (want icon_*, frame_*, ui_logo, ui_title_backdrop or ui_splash)" % art_id)


def ground_colour(rgb: np.ndarray) -> np.ndarray:
    """The ground: the median colour of the outermost two pixels all round."""
    edge = np.concatenate([rgb[:2].reshape(-1, 3), rgb[-2:].reshape(-1, 3), rgb[:, :2].reshape(-1, 3), rgb[:, -2:].reshape(-1, 3)])
    return np.median(edge, axis=0)


def components_reached(cand: np.ndarray, seeds: np.ndarray, min_area: int = 0) -> np.ndarray:
    """The pixels of `cand` 4-connected to a pixel of `seeds & cand` (and, with min_area, every component of at least
    that many pixels: an enclosed hole big enough to be ground, not a highlight). Labels runs of `cand` row by row and joins runs
    that overlap between neighbouring rows (union-find over runs: a 2048 px picture has a few thousand runs)."""
    h, w = cand.shape
    pad = np.zeros((h, w + 2), np.int8)
    pad[:, 1:-1] = cand
    dif = np.diff(pad, axis=1)
    rs, cs = np.nonzero(dif == 1)  # runs in row order: row, first column
    ce = np.nonzero(dif == -1)[1]  # and the column after the last
    first = np.searchsorted(rs, np.arange(h + 1))
    parent = list(range(len(rs)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for y in range(1, h):
        a0, a1 = first[y - 1], first[y]
        b0, b1 = first[y], first[y + 1]
        i, j = a0, b0
        while i < a1 and j < b1:
            if cs[i] < ce[j] and cs[j] < ce[i]:  # overlap
                ri, rj = find(i), find(j)
                if ri != rj:
                    parent[ri] = rj
            if ce[i] < ce[j]:
                i += 1
            else:
                j += 1
    roots = np.array([find(k) for k in range(len(rs))], dtype=np.int64)
    # which runs hold a seed pixel
    cum = np.zeros((h, w + 1), np.int32)
    np.cumsum(seeds & cand, axis=1, out=cum[:, 1:])
    seeded = cum[rs, ce] - cum[rs, cs] > 0
    keep = np.isin(roots, np.unique(roots[seeded]))
    if min_area > 0:
        area = np.bincount(roots, weights=(ce - cs), minlength=len(rs))
        keep |= area[roots] >= min_area
    out = np.zeros((h, w), bool)
    for k in np.nonzero(keep)[0]:
        out[rs[k], cs[k]:ce[k]] = True
    return out


def remove_ground(img: Image.Image, tol: float, seed_centre: bool, holes: bool = False, holes_min: float = 0.0) -> Image.Image:
    rgba = np.asarray(img.convert("RGBA"), dtype=np.float32)
    rgb = rgba[..., :3]
    bg = ground_colour(rgb)
    dist = np.abs(rgb - bg).max(axis=2)  # the largest channel difference from the ground
    cand = dist <= tol
    h, w = cand.shape
    seeds = np.zeros_like(cand)
    seeds[0, :] = seeds[-1, :] = seeds[:, 0] = seeds[:, -1] = True
    if seed_centre:
        seeds[h // 2 - h // 16: h // 2 + h // 16, w // 2 - w // 16: w // 2 + w // 16] = True
    ground = cand.copy() if holes else components_reached(cand, seeds, round(holes_min * h * w))
    fg = ~ground
    # Soft edge: foreground pixels within 2 px of the ground fade by their distance from the ground colour, between
    # tol and 3 x tol, and lose the ground's share of their colour (colour to alpha).
    near = np.asarray(Image.fromarray((ground * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    edge = fg & near
    a = np.ones((h, w), np.float32)
    a[ground] = 0.0
    a[edge] = np.clip((dist[edge] - tol) / (2.0 * tol), 0.0, 1.0) * 0.85 + 0.15
    # and a 1 px blur of the mask, taken only where it lowers alpha (the inside of the edge, never the ground)
    blur = np.asarray(Image.fromarray((fg * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255.0
    a = np.minimum(a, np.where(edge, np.maximum(blur, 0.35), a))
    out = rgb.copy()
    k = edge & (a > 0.01)
    out[k] = np.clip((rgb[k] - bg * (1.0 - a[k, None])) / a[k, None], 0, 255)
    res = np.dstack([out, a * 255.0]).round().astype(np.uint8)
    return Image.fromarray(res, "RGBA")


def bleed(img: Image.Image, steps: int = 6) -> Image.Image:
    """Spread the colour of the visible pixels into the clear ones (alpha stays 0), so filtering never mixes in
    the ground's colour (Godot's import calls this 'fix alpha border')."""
    arr = np.asarray(img, dtype=np.float32).copy()
    a = arr[..., 3] > 0
    rgb = arr[..., :3] * a[..., None]
    wgt = a.astype(np.float32)
    have = a.copy()
    for _ in range(steps):
        s = np.zeros_like(rgb)
        n = np.zeros_like(wgt)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            s += np.roll(rgb * have[..., None], (dy, dx), (0, 1))
            n += np.roll(have.astype(np.float32), (dy, dx), (0, 1))
        grow = (~have) & (n > 0)
        rgb[grow] = s[grow] / n[grow, None]
        have = have | grow
    arr[..., :3] = np.where(a[..., None], arr[..., :3], rgb)
    return Image.fromarray(arr.round().astype(np.uint8), "RGBA")


def trim(img: Image.Image) -> Image.Image:
    alpha = np.asarray(img)[..., 3]
    ys, xs = np.nonzero(alpha > 8)
    if len(xs) == 0:
        raise SystemExit("nothing left after the ground was removed: lower --tol")
    return img.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))


def resize(img: Image.Image, size) -> Image.Image:
    """Resize with alpha premultiplied, so the clear pixels' colour does not run into the edge."""
    return img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def fit_icon(img: Image.Image) -> Image.Image:
    box = ICON - 2 * MARGIN
    s = box / max(img.size)
    w, h = max(1, round(img.width * s)), max(1, round(img.height * s))
    out = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    out.alpha_composite(resize(img, (w, h)), ((ICON - w) // 2, (ICON - h) // 2))
    return out


def fit_splash(img: Image.Image) -> Image.Image:
    img = img.convert("RGB")
    tw, th = SPLASH
    s = max(tw / img.width, th / img.height)
    w, h = round(img.width * s), round(img.height * s)
    img = img.resize((w, h), Image.LANCZOS)
    x, y = (w - tw) // 2, (h - th) // 2
    return img.crop((x, y, x + tw, y + th))


HOLES_MIN = 0.0  # --holes-min: enclosed ground pieces of at least this share of the picture go too (a ring's hole)


def prep(img: Image.Image, art_id: str, tol: float, holes=None) -> Image.Image:
    kind = kind_of(art_id)
    if kind == "splash":
        return fit_splash(img)
    holes = kind == "logo" if holes is None else holes
    cut = trim(remove_ground(img, tol, seed_centre=(kind == "frame"), holes=holes, holes_min=HOLES_MIN))
    if kind == "icon":
        out = fit_icon(cut)
    elif kind == "frame":
        out = resize(cut, (ICON, ICON))
    else:  # logo
        s = min(1.0, LOGO_MAX_W / cut.width)
        out = resize(cut, (max(1, round(cut.width * s)), max(1, round(cut.height * s)))) if s < 1.0 else cut
    return bleed(out)


def save(img: Image.Image, art_id: str, out_dir, quality: int) -> None:
    kind = kind_of(art_id)
    buf = io.BytesIO()
    if img.mode == "RGBA":
        img.save(buf, "WEBP", quality=quality, method=6, exact=True, alpha_quality=100)
    else:
        img.save(buf, "WEBP", quality=quality, method=6)
    data = buf.getvalue()
    if out_dir is not None:
        dests = [Path(out_dir)]
    else:
        dests = {"icon": [GAME_ART], "frame": [GAME_ART], "logo": [GAME_ART, PAGE_ART], "splash": [PAGE_ART]}[kind]
        if art_id == "ui_title_backdrop":
            dests = [GAME_ART]
    for d in dests:
        d.mkdir(parents=True, exist_ok=True)
        p = d / (art_id + ".webp")
        p.write_bytes(data)
        rel = p.relative_to(ROOT) if p.is_relative_to(ROOT) else p
        print("%-40s %7d bytes  %dx%d" % (rel, len(data), img.width, img.height))


def open_pick(path: str) -> Image.Image:
    img = Image.open(path)
    img.load()
    if img.mode in ("P", "LA", "L", "RGB", "I;16"):
        img = img.convert("RGBA")
    return img


def main() -> int:
    global ICON, MARGIN, HOLES_MIN
    argv = sys.argv[1:]
    sheet = bool(argv) and argv[0] == "sheet"
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("files", nargs="+")
    ap.add_argument("--id")
    ap.add_argument("--ids", help="sheet: ids in grid order, comma separated (icon_ added if missing); '-' skips a cell")
    ap.add_argument("--grid", help="sheet: COLSxROWS, e.g. 4x2")
    ap.add_argument("--tol", type=float, default=38.0)
    ap.add_argument("--holes", action="store_true", default=None, help="remove ground colour everywhere, enclosed or not")
    ap.add_argument("--no-holes", dest="holes", action="store_false", help="keep enclosed ground colour (ui_logo removes it by default)")
    ap.add_argument("--out")
    ap.add_argument("--quality", type=int, default=85)
    ap.add_argument("--px", type=int, default=ICON)
    ap.add_argument("--holes-min", type=float, default=0.0, help="also remove enclosed ground pieces of at least this share of the picture (0.01: a ring's hole, not a highlight)")
    a = ap.parse_args(argv[1:] if sheet else argv)
    HOLES_MIN = a.holes_min
    MARGIN = round(MARGIN * a.px / ICON)
    ICON = a.px
    if sheet:
        if len(a.files) != 1 or not a.grid or not a.ids:
            raise SystemExit("sheet mode: one file, --grid COLSxROWS and --ids")
        cols, rows = (int(x) for x in a.grid.lower().split("x"))
        ids = [i.strip() for i in a.ids.split(",")]
        if len(ids) > cols * rows:
            raise SystemExit("%d ids for %d cells" % (len(ids), cols * rows))
        img = open_pick(a.files[0])
        cw, ch = img.width / cols, img.height / rows
        for n, art_id in enumerate(ids):
            if art_id in ("", "-"):
                continue
            if not art_id.startswith(("icon_", "frame_")):
                art_id = "icon_" + art_id
            c, r = n % cols, n // cols
            cell = img.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)))
            save(prep(cell, art_id, a.tol, a.holes), art_id, a.out, a.quality)
        return 0
    if a.id and len(a.files) > 1:
        raise SystemExit("--id goes with one file")
    for f in a.files:
        art_id = a.id or Path(f).stem
        save(prep(open_pick(f), art_id, a.tol, a.holes), art_id, a.out, a.quality)
    return 0


if __name__ == "__main__":
    sys.exit(main())
