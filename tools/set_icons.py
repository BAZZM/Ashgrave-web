#!/usr/bin/env python3
"""The menu pictures of the tier IV and V armour and of the dungeon halls' gear, drawn from the models the hero wears (tools/parts/oni/*.glb).

Each piece is turned to a three-quarter view, shaded in flat steps with one light, given an ink line where it ends or
folds, and saved as the 96 px WebP the game reads (game/scripts/art.gd). Needs numpy and Pillow only.

  python3 tools/set_icons.py [--out=DIR] [id ...]     game/art/icon_<id>.webp, or into DIR for a look first
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PARTS = ROOT / "tools/parts/oni"
BIG = 768        # drawn at this size, saved at SIZE
SIZE = 96
INK = np.array([13, 15, 26]) / 255.0
BONE = np.array([239, 233, 220]) / 255.0

BODY = ["torso_%s", "shoulder_l_%s", "shoulder_r_%s", "skirt_%s"]
SET_ICONS = {}   # item id: (model names, turn, tilt, roll) in degrees
for name, helm, armour, shield in [("ronin", "kabuto", "plate", "tate"), ("shogun", "kabuto", "plate", "tate"),
                                   ("fox", "mask", "wraps", "fan"), ("raven", "mask", "shroud", "fan")]:
    SET_ICONS[f"{name}_{helm}"] = (["head_" + name], 32, 8, 0)
    SET_ICONS[f"{name}_{armour}"] = ([p % name for p in BODY], 26, 8, 0)
    SET_ICONS[f"{name}_{shield}"] = (["shield_" + name], 24, 8, -14 if shield == "tate" else 20)
SET_ICONS.update({
    "neilseal_hood": (["head_neilseal"], 32, 8, 0),
    "macs_spares": (["mod_face_mac_specs"], 24, 10, -8),
    "neilseal_armour": (["torso_brute_do", "shoulder_l_neilseal", "shoulder_r_neilseal", "skirt_oni_kusazuri"], 26, 8, 0),
    "neilseal_shield": (["shield_neilseal"], 24, 8, 0),
})
# The dungeon halls' gear, Still Water first, in the colours the hero wears it in (models/mod_wear.json `item_dyes`).
SET_ICONS.update({
    "heron_blade": (["wpn_still_water_longsword"], 12, 0, -45),
    "reed_cutters": (["wpn_still_water_twin"], 12, 0, -45),
    "weir_breaker": (["wpn_still_water_greatsword"], 12, 0, -45),
    "heron_kasa": (["head_hs_heron"], 32, 14, 0),
    "heron_robe": (["torso_hs_heron", "shoulder_l_hs_heron", "shoulder_r_hs_heron", "sleeves_kitsune_sode", "skirt_kitsune_hakama"], 26, 8, 0),
    "heron_lily": (["shield_hs_heron"], 24, 8, 20),
    # The Lantern Vault, the Paper Keep and the Twelve Below.
    "wick_trimmer": (["wpn_lantern_vault_longsword"], 12, 0, -45),
    "moth_sickles": (["wpn_lantern_vault_twin"], 12, 0, -45),
    "long_lamp": (["wpn_lantern_vault_greatsword"], 12, 0, -45),
    "wickkeepers_hood": (["head_hs_wick"], 32, 8, 0),
    "soot_robe": (["torso_hs_wick", "shoulder_l_hs_wick", "shoulder_r_hs_wick", "back_hs_wick", "sleeves_seer_sode", "skirt_seer_robe"], 26, 8, 0),
    "brazier_lid": (["shield_hs_wick"], 24, 8, 0),
    "unwritten_pair": (["wpn_paper_keep_twin"], 12, 0, -45),
    "red_margin": (["wpn_paper_keep_longsword"], 12, 0, -45),
    "last_word": (["wpn_paper_keep_greatsword"], 12, 0, -45),
    "page_mask": (["head_hs_paper"], 32, 8, 0),
    "folded_robe": (["torso_hs_paper", "shoulder_l_hs_paper", "shoulder_r_hs_paper", "sleeves_widow_sode", "skirt_widow_robe"], 26, 8, 0),
    "writ_fan": (["shield_hs_paper"], 24, 8, 20),
    "grit_club": (["wpn_twelve_longsword"], 12, 0, -45),
    "quarry_picks": (["wpn_twelve_twin"], 12, 0, -45),
    "capstone": (["wpn_twelve_greatsword"], 12, 0, -45),
    "antler_helm": (["head_hs_cairn"], 32, 8, 0),
    "cairn_plate": (["torso_hs_cairn", "shoulder_l_hs_cairn", "shoulder_r_hs_cairn", "skirt_emperor_kusazuri"], 26, 8, 0),
    "kerbstone": (["shield_hs_cairn"], 24, 8, -14),
    # The Court of the Old Pine, the Hollow Drum and the Glass Kiln.
    "graft_knife": (["wpn_root_court_longsword"], 12, 0, -45),
    "pine_shears": (["wpn_root_court_twin"], 12, 0, -45),
    "root_maul": (["wpn_root_court_greatsword"], 12, 0, -45),
    "moss_kasa": (["head_hs_moss"], 32, 14, 0),
    "bark_coat": (["torso_hs_moss", "shoulder_l_hs_moss", "shoulder_r_hs_moss", "sleeves_poacher_short", "skirt_poacher_hakama"], 26, 8, 0),
    "knot_board": (["shield_hs_moss"], 24, 8, -14),
    "hide_knife": (["wpn_hollow_drum_longsword"], 12, 0, -45),
    "thunder_sticks": (["wpn_hollow_drum_twin"], 12, 0, -45),
    "thunder_mallet": (["wpn_hollow_drum_greatsword"], 12, 0, -45),
    "drummers_jingasa": (["head_hs_drum"], 32, 8, 0),
    "drum_coat": (["torso_hs_drum", "shoulder_l_hs_drum", "shoulder_r_hs_drum", "back_hs_drum", "skirt_oni_kusazuri"], 26, 8, 0),
    "drumhead": (["shield_hs_drum"], 24, 8, 0),
    "kiln_edge": (["wpn_glass_kiln_longsword"], 12, 0, -45),
    "glass_fangs": (["wpn_glass_kiln_twin"], 12, 0, -45),
    "gathering_iron": (["wpn_glass_kiln_greatsword"], 12, 0, -45),
    "blowers_mask": (["head_hs_glass"], 32, 8, 0),
    "annealed_coat": (["torso_hs_glass", "shoulder_l_hs_glass", "shoulder_r_hs_glass", "skirt_pyre_kusazuri"], 26, 8, 0),
    "the_pane": (["shield_hs_glass"], 24, 8, -14),
    # The polearms, chain-sickles and staffs (three more weapon families, 23 Dec).
    # The halls' own polearms, chains and staffs.
    "wading_spear": (["wpn_still_water_polearm"], 12, 0, -45),
    "eel_line": (["wpn_still_water_chain"], 75, 0, -40),
    "reed_staff": (["wpn_still_water_staff"], 12, 0, -45),
    "pruning_pole": (["wpn_root_court_polearm"], 12, 0, -45),
    "ivy_snare": (["wpn_root_court_chain"], 75, 0, -40),
    "rooted_staff": (["wpn_root_court_staff"], 12, 0, -45),
    "long_snuffer": (["wpn_lantern_vault_polearm"], 12, 0, -45),
    "censer_chain": (["wpn_lantern_vault_chain"], 75, 0, -40),
    "taper_staff": (["wpn_lantern_vault_staff"], 12, 0, -45),
    "bearers_pole": (["wpn_hollow_drum_polearm"], 12, 0, -45),
    "rattle_chain": (["wpn_hollow_drum_chain"], 75, 0, -40),
    "storm_baton": (["wpn_hollow_drum_staff"], 12, 0, -45),
    "ruling_pen": (["wpn_paper_keep_polearm"], 12, 0, -45),
    "red_ribbon": (["wpn_paper_keep_chain"], 55, 0, -40),
    "brush_staff": (["wpn_paper_keep_staff"], 12, 0, -45),
    "menhir_pike": (["wpn_twelve_polearm"], 12, 0, -45),
    "plumb_line": (["wpn_twelve_chain"], 75, 0, -40),
    "dowsing_staff": (["wpn_twelve_staff"], 12, 0, -45),
    "blowpipe": (["wpn_glass_kiln_polearm"], 12, 0, -45),
    "glass_thread": (["wpn_glass_kiln_chain"], 75, 0, -40),
    "punty_rod": (["wpn_glass_kiln_staff"], 12, 0, -45),
    # Old Sumi's set.
    "tall_hat": (["head_hexer_eboshi"], 32, 8, 0),
    "good_smock": (["torso_abbess_robe", "sleeves_abbess_sode", "mod_skirt_town_shop"], 26, 8, 0),
    "wet_paint": (["wpn_sumi_longsword"], 12, 0, -45),
    "dot_and_cross": (["wpn_sumi_twin"], 12, 0, -45),
    "the_blot": (["wpn_sumi_greatsword"], 12, 0, -45),
    "reet_big_brush": (["wpn_sumi_brush"], 20, 0, -45),
    "long_downstroke": (["wpn_sumi_polearm"], 12, 0, -45),
    "run_on_sentence": (["wpn_sumi_chain"], 75, 0, -40),
    "see_me_after": (["wpn_sumi_staff"], 12, 0, -45),
    "crossing_out": (["wpn_sumi_scythe"], 80, 0, -45),
    "unfinished_scroll": (["wpn_shield_sumi"], 24, 8, -14),
    # The one-off quest weapons (tools/odd_weapons.py).
    "nans_pin": (["wpn_rolling_pin"], 20, 0, -45),
    "prize_leek": (["wpn_prize_leek"], 20, 0, -45),
    "saltcote_rock": (["wpn_saltcote_rock"], 20, 0, -45),
    "watch_glaive": (["wpn_naginata+"], 80, 0, -45),
    "moon_reaper": (["wpn_moon_reaper+"], 80, 0, -45),
    "pine_splitter": (["wpn_pine_splitter+"], 80, 0, -45),
    "hook_and_chain": (["wpn_kusarigama"], 20, 0, -40),
    "kingfisher_leash": (["wpn_kingfisher_leash+"], 80, 0, -45),
    "shadow_tether": (["wpn_shadow_tether+"], 80, 0, -45),
    "charm_staff": (["wpn_charm_staff"], 80, 0, -45),
    "bell_staff": (["wpn_bell_staff"], 80, 0, -45),
    "jade_seal_staff": (["wpn_jade_seal_staff+"], 80, 0, -45),
    "hay_reaper": (["wpn_scythe"], 80, 0, -45),
    "crow_moon": (["wpn_crow_moon"], 12, 0, -40),
    # The land's named weapons that used to borrow another's picture (the rest keep their paintings).
    **{w: (["wpn_" + w], 12, 0, -45) for w in ("gravecutter", "oathkeeper", "rook_talons", "choir_needles", "barrow_cleaver", "ashen_headsman")},
})
FAT = {"wpn_katana": (1.9, -9), "wpn_naginata": (2.0, .55), "wpn_nodachi": (1.9, -9), "wpn_wakizashi": (1.7, -9), "wpn_tanto": (1.5, -9), "wpn_lantern_crook": (1.5, .3), "wpn_kanabo": (1.4, -9), "wpn_pole_axe": (1.6, -9), "wpn_charm_staff": (1.8, -9), "wpn_bell_staff": (1.8, -9)}  # long blades: drawn this much thicker, from this height up
WIRE = {"mod_face_mac_specs"}  # all thin lines: ink round it only, or nothing else is left of it
WHOLE = 1.7     # how much thicker a pole drawn whole is
# A hall's own blades (tools/hall_blades.py) are a few flat colours: saved lighter, which is what keeps the core pack in its limit.
# Old Sumi's black set would be a blot in ink: it is drawn on a cut of paper instead (the rim), its folds thin, its lacquer a shade up.
PAPER = np.array([232, 223, 200]) / 255.0
PAINTED = ("tall_hat", "good_smock")
SUMI = {"steel_dark": "2E3450", "iron_dark": "2E3450", "leather": "4A4E66", "blood_dark": "FF3A24"}
HALL_WORDS = ("still", "root", "lantern", "hollow", "paper", "twelve", "glass", "sumi")
DYES = json.loads((ROOT / "models/mod_wear.json").read_text())["item_dyes"]


def load(name, dyes={}):
    """Triangles (n, 3, 3), corner normals (n, 3, 3) and colours (n, 3; sRGB) of one part."""
    whole = name.endswith("+")  # "wpn_naginata+": the whole pole, not only the blade (a glaive must not read as a knife)
    name = name.rstrip("+")
    at = PARTS / (name + ".glb")
    b = (at if at.exists() else ROOT / "models" / (name + ".glb")).read_bytes()  # a hall's own blade (tools/hall_blades.py) is made straight into models/
    size = struct.unpack("<I", b[12:16])[0]
    j, blob = json.loads(b[20:20 + size]), b[28 + size:]

    def read(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        kind = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", 0) or wide * np.dtype(kind).itemsize
        raw = np.ndarray((a["count"], wide), kind, blob, at, (step, np.dtype(kind).itemsize))
        return raw[:, 0] if wide == 1 else raw

    tris, normals, colours = [], [], []
    for mesh in j["meshes"]:
        for p in mesh["primitives"]:
            idx = read(p["indices"]).astype(int).reshape(-1, 3)
            tris.append(read(p["attributes"]["POSITION"])[idx])
            normals.append(read(p["attributes"]["NORMAL"])[idx])
            lin = np.array(j["materials"][p["material"]].get("pbrMetallicRoughness", {}).get("baseColorFactor", [1, 1, 1, 1])[:3])
            srgb = np.where(lin < 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
            dye = dyes.get(j["materials"][p["material"]]["name"])
            if dye:
                srgb = np.array([int(dye[i:i + 2], 16) / 255 for i in (0, 2, 4)])
            colours.append(np.repeat([srgb], len(idx), 0))
    tris, normals, colours = np.concatenate(tris), np.concatenate(normals), np.concatenate(colours)
    if name in FAT:
        thick, low = FAT[name] if not whole else (WHOLE, -9)
        keep = tris[..., 1].min(1) > low
        tris, normals, colours = tris[keep] * [thick, 1, thick], normals[keep], colours[keep]
    return tris, normals, colours


def turned(turn, tilt, roll):
    y, x, z = np.radians([turn, tilt, roll])
    ry = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    rx = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]])
    rz = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]])
    return rz @ rx @ ry


def draw(names, turn, tilt, roll, dyes={}, sumi=False):
    parts = [load(n, dyes) for n in names]
    tris, normals, colours = (np.concatenate([p[i] for p in parts]) for i in range(3))
    m = turned(turn, tilt, roll)
    tris, normals = tris @ m.T, normals @ m.T
    lo, hi = tris.reshape(-1, 3).min(0), tris.reshape(-1, 3).max(0)
    k = BIG * 0.9 / max(hi[0] - lo[0], hi[1] - lo[1])
    mid = (lo + hi) / 2
    px = np.stack([(tris[..., 0] - mid[0]) * k + BIG / 2, BIG / 2 - (tris[..., 1] - mid[1]) * k, tris[..., 2]], -1)

    depth = np.full((BIG, BIG), -1e9)
    face = np.zeros((BIG, BIG, 3))
    base = np.zeros((BIG, BIG, 3))
    for t, n, c in zip(px, normals, colours):
        x0, y0 = np.maximum(np.floor(t[:, :2].min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(t[:, :2].max(0)).astype(int) + 1, BIG)
        (ax, ay, _), (bx, by, _), (cx, cy, _) = t
        area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if abs(area) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        w1 = ((gx - ax) * (cy - ay) - (gy - ay) * (cx - ax)) / area
        w2 = ((bx - ax) * (gy - ay) - (by - ay) * (gx - ax)) / area
        w0 = 1 - w1 - w2
        z = w0 * t[0, 2] + w1 * t[1, 2] + w2 * t[2, 2]
        hit = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (z > depth[y0:y1, x0:x1])
        depth[y0:y1, x0:x1][hit] = z[hit]
        nn = w0[..., None] * n[0] + w1[..., None] * n[1] + w2[..., None] * n[2]
        face[y0:y1, x0:x1][hit] = nn[hit]
        base[y0:y1, x0:x1][hit] = c
    there = depth > -1e8
    face /= np.maximum(np.linalg.norm(face, axis=-1, keepdims=True), 1e-6)
    face[face[..., 2] < 0] *= -1  # the inside of an open piece

    # Flat steps, the darks lifted so a piece reads at 48 px on red cloth, bone where the light falls full on it.
    light = np.array([-0.55, 0.62, 0.56])
    lit = face @ (light / np.linalg.norm(light))
    tone = np.select([lit > 0.5, lit > 0.05], [1.0, 0.68], 0.4)[..., None]
    col = np.clip((base ** 0.95) * 1.25 * tone, 0, 1)
    shine = (lit > 0.86)[..., None]
    col = np.where(shine, col * 0.35 + BONE * 0.65, col)

    # Ink: the outline, and every step in depth or sharp fold inside it.
    size = hi.max() - lo.min()
    line = np.zeros((BIG, BIG), bool)
    for ax in (0, 1):
        jump = np.abs(np.diff(np.where(there, depth, -9), axis=ax)) > 0.035 * min(1.0, k ** -1 * BIG)
        fold = (np.take(face, range(1, BIG), ax) * np.take(face, range(0, BIG - 1), ax)).sum(-1) < 0.45
        both = np.take(there, range(1, BIG), ax) & np.take(there, range(0, BIG - 1), ax)
        edge = jump | (fold & both)
        line |= np.pad(edge, [(0, 1), (0, 0)] if ax == 0 else [(0, 0), (0, 1)])
    fat = lambda a, n: np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(n))) > 127
    inner, rim = (line, fat(there, 29)) if sumi else (line & False, fat(there, 15)) if WIRE & set(names) else (fat(line, 7), fat(there, 23))
    col = np.where((inner | ~there)[..., None], INK, col)
    if sumi:
        col = np.where((~there)[..., None], PAPER, col)
    rgba = np.dstack([col, rim]) * 255
    return Image.fromarray(rgba.astype(np.uint8), "RGBA").resize((SIZE, SIZE), Image.LANCZOS)


def main():
    out, ids = ROOT / "game/art", []
    for a in sys.argv[1:]:
        if a.startswith("--out="):
            out = Path(a[6:])
        else:
            ids.append(a)
    out.mkdir(parents=True, exist_ok=True)
    for i in ids or SET_ICONS:
        draw(*SET_ICONS[i], SUMI if "sumi" in SET_ICONS[i][0][0] else {**DYES.get(i, {}), **SUMI} if i in PAINTED else DYES.get(i, {}), "sumi" in SET_ICONS[i][0][0] or i in PAINTED).save(out / f"icon_{i}.webp", quality=28 if "_" in SET_ICONS[i][0][0][4:] and SET_ICONS[i][0][0].split("_")[1] in HALL_WORDS else 40, alpha_quality=0 if SET_ICONS[i][0][0].endswith("_chain") else 60, method=6)  # the halls' chains: a hard rim, which is what fits the core pack
        print(i, (out / f"icon_{i}.webp").stat().st_size)


if __name__ == "__main__":
    main()
