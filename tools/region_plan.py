#!/usr/bin/env python3
"""Where the regions' own pieces stand: turns the wishes below into game/land/regions.json, which game/land/regions.gd reads.

    python3 tools/region_plan.py            writes it, and says how far each group had to move from its wish
    python3 tools/region_plan.py --map OUT.png   also draws the land with every group on it

A group goes to the nearest spot to its wish where all of it is on dry, fairly level ground of its own region, off the roads and
clear of everything else that has a place there: every pair of numbers in the land's scripts and data that could be a spot is
taken for one. The land's own rules are read from game/scripts/land.gd (turned into Python here), so run it again when the land
changes. Needs Python 3 and region_parts.py's NumPy (Pillow for the map)."""
import json
import math
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / "game"
OUT = GAME / "land" / "regions.json"

# piece: [how far it reaches from its middle, how much the ground may differ under it]
SIZE = {"farm": (5.6, .9), "paddy": (6.6, .42), "hayrack": (3.0, .6), "scarecrow": (1.0, 1), "mill": (4.4, 1.3), "cedar": (3.4, 1.2), "kiln": (4.8, .8),
        "fox": (.9, .5), "lodge": (4.4, 1.0), "stilts": (4.2, 1.0), "walk": (2.2, .8), "boat": (2.8, .4), "fishrack": (2.1, .5), "smelter": (5.6, 1.0),
        "colossus": (5.4, 1.1), "cutstone": (2.3, .5), "bastion": (5.6, 1.4), "pagoda": (5.2, 1.0), "oldwall": (4.4, .8), "oldhead": (2.8, .8),
        "greatsword": (4.6, 1.2), "seal": (3.6, .9), "basalt": (3.6, 1.4), "banner": (.8, 1), "teahouse": (4.9, .9), "beacon": (2.6, 1.0)}

# [name, region, x, z, [[piece, dx, dz, turn in degrees (0: front to the south, +z), scale]]]
WISH = [
    # the Pale Acres: farmed land
    ["harrow farm", "meadow", 44, 104, [["farm", 0, 0, 20], ["paddy", -13, 3, 20], ["paddy", -9, 15.5, 20], ["scarecrow", -1.5, 10.5, 40], ["hayrack", 9.5, 4, -60]]],
    ["lake rice", "meadow", 184, 104, [["farm", 0, 0, -80], ["paddy", -13, 4, 10], ["paddy", -13, 12.2, 10], ["hayrack", 2, 10, 20], ["scarecrow", -5.6, 14, -40]]],
    ["east bank farm", "meadow", 132, 186, [["farm", 0, 0, 30], ["paddy", 13.5, 2, 30], ["hayrack", -9, 4, 60]]],
    ["mill", "meadow", 66, 30, [["mill", 0, 0, 0], ["hayrack", 9, 4, 30], ["boat", -5, 8, 70]]],
    ["hill tea", "meadow", 196, 160, [["teahouse", 0, 0, 0], ["banner", -7.5, 3, 0], ["cedar", 8, -7, 0, .8]]],
    ["south farm", "meadow", 44, 160, [["farm", 0, 0, 160], ["paddy", 14, -4, 70], ["hayrack", -9, -4, 80], ["fox", 6.5, -8, 180], ["scarecrow", 5.5, 3, 200]]],
    ["tea by the lake", "meadow", 74, 132, [["teahouse", 0, 0, -60], ["banner", -8, 3, -60], ["cedar", 9, 8, 0, .8]]],
    # Gibbet Wood
    ["great cedar", "forest", -170, -25, [["cedar", 0, 0, 0, 1.15], ["fox", -1.8, 6.5, 0], ["fox", 1.8, 6.5, 0], ["lodge", 13, 2, -50]]],
    ["burners", "forest", -92, -40, [["kiln", 0, 0, 30], ["kiln", 11, 4, -20], ["lodge", 3, -13, 10], ["cedar", -11, -8, 40, .85]]],
    ["west lodge", "forest", -192, 34, [["lodge", 0, 0, 80], ["kiln", 3, 12, 150], ["cedar", -9, -8, 0, .95]]],
    ["fox path", "forest", -128, 38, [["fox", -1.9, 0, 90], ["fox", -1.9, 3.8, 90], ["fox", 3, 0, 90], ["fox", 3, 3.8, 90], ["cedar", -9, 2, 90, 1.05]]],
    ["north burners", "forest", -160, -150, [["kiln", 0, 0, -30], ["lodge", -12, 3, 40], ["cedar", 8, -10, 0, 1.0]]],
    ["wood by the ash", "forest", -112, -128, [["cedar", 0, 0, 10, 1.1], ["fox", 1.6, 6, 0], ["fox", -1.9, 5.8, 0], ["beacon", 13, -4, 0]]],
    # Mirefen
    ["stilt village", "marsh", -112, 100, [["stilts", 0, 0, 10], ["stilts", 11, 6, -60], ["stilts", -4, 14, 170], ["walk", 5, 8, 80], ["walk", 4.3, 12, 80], ["fishrack", -9, 4, 60], ["boat", 9, 15, 25]]],
    ["fen landing", "marsh", -30, 160, [["stilts", 0, 0, 100], ["walk", 6.5, 2, 0], ["walk", 10.5, 2, 0], ["boat", 10, 5, 10], ["fishrack", -1, 9, 0]]],
    ["far fen", "marsh", -190, 96, [["stilts", 0, 0, -40], ["stilts", 10, -5, 40], ["fishrack", 4, 8, 20], ["boat", -8, 5, 100]]],
    ["south fen", "marsh", -128, 184, [["stilts", 0, 0, 180], ["walk", 0, -6.5, 90], ["walk", 0, -10.5, 90], ["fishrack", 8, -3, -20], ["fox", -3, -13, 180]]],
    ["fen rice", "marsh", -56, 144, [["paddy", 0, 0, 0], ["paddy", 0, 8.2, 0], ["scarecrow", 7, 4, 90], ["hayrack", -9, 6, 80]]],
    # the Delf
    ["the carving", "quarry", 122, -58, [["colossus", 0, 0, 90], ["cutstone", 5, 9, 30], ["cutstone", 8, -7, -20]]],
    ["the smelters", "quarry", 162, 40, [["smelter", 0, 0, 30], ["cutstone", 9, 5, 110], ["beacon", -10, 7, 0], ["lodge", 2, -13, 10]]],
    ["delf works", "quarry", 200, 6, [["smelter", 0, 0, -60], ["cutstone", 4, 10, 0], ["lodge", 13, 3, -80]]],
    ["old carving", "quarry", 186, -100, [["colossus", 0, 0, 10], ["cutstone", 8.5, 7, 60]]],
    # Kingsrubble
    ["fallen corner", "ruins", 150, -190, [["bastion", 0, 0, 20], ["oldwall", 12, -2, 10], ["oldhead", 3, 14, -20]]],
    ["leaning pagoda", "ruins", 202, -150, [["pagoda", 0, 0, 20], ["oldwall", -12, 4, 80], ["oldwall", 3, 13, 200]]],
    ["south wall", "ruins", 158, -150, [["oldwall", 0, 0, 0], ["oldwall", 10, 2, 188], ["oldhead", 4, -8, 160]]],
    ["old gatehouse", "ruins", 148, -238, [["bastion", 0, 0, 200], ["oldwall", -12, 2, 12], ["pagoda", 12, 10, -30]]],
    # the Ashlands
    ["giant's sword", "ashlands", -40, -170, [["greatsword", 0, 0, 25, 1.25], ["banner", 7, 7, 20], ["banner", -7, 8, -10], ["banner", 10, -4, 70]]],
    ["sealed ring", "ashlands", 30, -160, [["seal", 0, 0, 0, 1.2], ["basalt", 11, -5, 20], ["basalt", -10, -7, 80, .8]]],
    ["black columns", "ashlands", -72, -224, [["basalt", 0, 0, 0, 1.3], ["basalt", 8, 5, 50], ["basalt", -7, 6, 110, .8], ["banner", 3, 11, 10]]],
    ["swords in the ash", "ashlands", 74, -236, [["greatsword", 0, 0, -30], ["greatsword", 12, 6, 60, .8], ["basalt", -11, -3, 0]]],
    ["south seal", "ashlands", -80, -150, [["seal", 0, 0, 40], ["banner", 6, 6, 40], ["basalt", -9, 3, 0, .9]]],
    # the east's wild land
    ["dale farm", "dale", 244, 2, [["farm", 0, 0, 30], ["paddy", 13, 5, 30], ["hayrack", -9, 5, 60], ["scarecrow", 5, 11, 10]]],
    ["dale mill", "dale", 330, 20, [["mill", 0, 0, 180], ["paddy", 12, 4, 0], ["hayrack", 4, 11, 0]]],
    ["dale tea", "dale", 352, 86, [["teahouse", 0, 0, 0], ["banner", -7.5, 3, 0], ["cedar", 8, -9, 0, .85]]],
    ["strid shrine", "strid", 256, -168, [["cedar", 0, 0, 0, 1.1], ["fox", -1.8, 6.4, 0], ["fox", 1.8, 6.4, 0]]],
    ["strid lodge", "strid", 360, -180, [["lodge", 0, 0, 40], ["kiln", 11, 5, 0], ["cedar", -9, -6, 0, .9]]],
    ["moor beacon", "moor", 300, 160, [["beacon", 0, 0, 20], ["banner", 5, 4, 0], ["banner", -5, 4, 0]]],
    ["moor tea", "moor", 390, 150, [["teahouse", 0, 0, 30], ["banner", 7.5, 4, 0]]],
    ["moor stones", "moor", 250, 176, [["seal", 0, 0, 0], ["fox", 6, 6, 40]]],
    ["brim columns", "brim", 520, 80, [["basalt", 0, 0, 0, 1.3], ["basalt", 9, 4, 70, .9], ["beacon", -9, 6, 0]]],
    ["brim camp", "brim", 480, -90, [["lodge", 0, 0, 0], ["cutstone", 8, 4, 30], ["banner", -6, 4, 0]]],
    ["cove watch", "cove", 560, -150, [["beacon", 0, 0, 0], ["banner", 5, 3, 0]]],
    ["edge farm", "edge", 330, 260, [["farm", 0, 0, 200], ["hayrack", 9, 2, 80], ["scarecrow", -7, -6, 200]]],
    ["edge shrine", "edge", 250, 316, [["cedar", 0, 0, 0, .9], ["fox", 1.8, 6, 0], ["fox", -1.8, 6, 0]]],
    ["nab tea", "nab", 530, 250, [["teahouse", 0, 0, -20], ["banner", -7.5, 3, -20]]],
    ["nab beacon", "nab", 566, 216, [["beacon", 0, 0, 0], ["banner", 4, 4, 0]]],
    ["nab farm", "nab", 480, 238, [["farm", 0, 0, 90], ["hayrack", 2, 9, 0], ["hayrack", 7, -8, 40]]],
]
# What the scan cannot see: [x, z, radius].
KEEP = [(168, -28, 48), (-140, -60, 45), (180, -220, 47), (-180, 140, 46), (48, -200, 38), (26, -62, 34), (-32, -73, 40), (560, -160, 28)]  # the last: Gordle Scar, whose ledges are written as steps from Land.SCAR


class V:
    def __init__(self, x=0.0, y=0.0):
        self.x, self.y = float(x), float(y)
    def __add__(self, o): return V(self.x + o.x, self.y + o.y)
    def __sub__(self, o): return V(self.x - o.x, self.y - o.y)
    def __mul__(self, k): return V(self.x * k, self.y * k)
    def __truediv__(self, k): return V(self.x / k.x, self.y / k.y) if isinstance(k, V) else V(self.x / k, self.y / k)
    def dot(self, o): return self.x * o.x + self.y * o.y
    def length_squared(self): return self.dot(self)
    def length(self): return math.hypot(self.x, self.y)
    def distance_to(self, o): return math.hypot(self.x - o.x, self.y - o.y)


class R:
    def __init__(self, *a):
        self.x, self.y, self.w, self.h = (a[0].x, a[0].y, a[1].x, a[1].y) if len(a) == 2 else a
        self.position, self.size = V(self.x, self.y), V(self.w, self.h)
    def has_point(self, p): return self.x <= p.x < self.x + self.w and self.y <= p.y < self.y + self.h


class No(dict):
    def has(self, _): return False
    flags = property(lambda s: s)


def smoothstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def land():
    """land.gd's constants and the rules of its ground, as Python."""
    src = re.sub(r"(?m)(^|\s)#(?![0-9A-Fa-f]{6}).*$", r"\1", (GAME / "scripts/land.gd").read_text())
    want = ("river_x river_dist lake_dist canal_dist wharr_dist moor_lift water_dist bridge_at on_bridge is_water road_dist biome height height_in shore deck "
            "in_bounds nab_lift edge_drop scar_off stair_off cove_edge").split()
    names = dict(Vector2=V, Rect2=R, sin=math.sin, cos=math.cos, atan2=math.atan2, absf=abs, minf=min, maxf=max, pow=pow, sqrt=math.sqrt, smoothstep=smoothstep, PI=math.pi, TAU=math.tau,
                 lerpf=lambda a, b, t: a + (b - a) * t, clampf=lambda x, a, b: min(b, max(a, x)), true=True, false=False, Run=type("Run", (), {"data": No()}), Vector3=lambda *a: a, floori=math.floor, exp=math.exp, INF=math.inf, Color=lambda *a: a, deg_to_rad=math.radians)
    for m in re.finditer(r"(?ms)^const (\w+)(?:\s*:\s*[\w\[\]]+)?\s*:?=\s*(.*?)(?=^(?:const|static|var|func|enum|extends|class)\b|\Z)", src):
        try:
            names[m[1]] = eval(m[2].strip(), names)
        except (NameError, TypeError):
            pass  # not one the ground asks for
    for fn in want:
        m = re.search(r"(?ms)^static func %s\((.*?)\)[^\n]*:\n(.*?)(?=^\S|\Z)" % fn, src)
        body = m[2].replace("\t", "    ")
        body = re.sub(r"\bvar (\w+)(?:\s*:\s*[\w\[\]]+)?\s*:?=", r"\1 =", body)
        body = re.sub(r"for (\w+)\s*:\s*\w+ in", r"for \1 in", body)
        body = re.sub(r"for (\w+) in ([\w.\[\]]+)\.size\(\)( - 1)?:", r"for \1 in range(len(\2)\3):", body)
        body = re.sub(r"\(([\w\[\]]+) as \w+\)", r"\1", body).replace("float(", "float(")
        exec("def %s(%s):\n%s" % (fn, re.sub(r":\s*\w+", "", m[1]), body), names)
    return type("Land", (), {k: staticmethod(v) if callable(v) else v for k, v in names.items() if not k.startswith("__")})


def spots(L):
    """Every pair of numbers that could be a place on the land."""
    out = [(q[0], q[1], q[2]) for q in KEEP]
    files = [p for p in (GAME / "scripts").glob("*.gd") if not p.name.endswith("_bot.gd") and not re.match(r"dungeon|duel|rig_|mj_|world_hud|ink_|land_map|toff_plan$", p.name)]
    files += [p for p in (GAME / "land").glob("*.gd") if p.name not in ("hall.gd", "regions.gd", "folk.gd")] + [GAME / "land/bands.json"] + sorted((GAME / "data").glob("*.json"))
    num = r"(-?\d+(?:\.\d+)?)"
    for f in files:
        s = f.read_text()
        for m in re.finditer(r"(?:Vector2\(|\[(?:\"[^\"]*\",\s*)?)" + num + r",\s*" + num + r"(?=\s*[,)\]])", s):
            out.append((float(m[1]), float(m[2]), 5.0))
        for m in re.finditer(r"Vector3\(" + num + r",\s*(?:-?[\d.]+|NAN),\s*" + num + r"\)", s):
            out.append((float(m[1]), float(m[2]), 5.0))
        for m in re.finditer(r"Rect2\(" + r",\s*".join([num] * 4) + r"\)", s):
            x, z, w, d = (float(m[i]) for i in range(1, 5))
            if abs(w) < 60 and abs(d) < 60:
                out.append((x + w / 2, z + d / 2, math.hypot(w, d) / 2 + 2))
    for p in L.PLACES:
        out.append((p["pos"].x, p["pos"].y, p["r"] + 5))
    # Small numbers are sizes and offsets, not places, except round Ballusbag, where nothing of ours goes.
    return sorted({q for q in out if abs(q[0]) + abs(q[1]) > 45 and L.X_MIN < q[0] < 640 and L.Z_MIN < q[1] < L.Z_FAR})


def plan():
    L = land()
    taken, rows, put = spots(L), [], []
    built = [(L.VILLAGE, L.VILLAGE_R + 6), (L.TOWER, 40), (L.SPA, L.SPA_R + 2), (L.SALT, L.SALT_R + 6), (L.PRIORY, L.PRIORY_R + 4), (L.HAWTON, L.HAWTON_R + 6), (L.WITHENS, L.WITHENS_R),
             (L.BRIM, L.BRIM_R + 8)] + [(p[0], p[1] + 2) for p in L.PADS + L.SOUTH_PADS]

    def fits(region, x, z, members):
        for m in members:
            px, pz, s = x + m[1], z + m[2], m[4] if len(m) > 4 else 1
            r, lean = SIZE[m[0]][0] * s, SIZE[m[0]][1]
            if not L.in_bounds(px, pz) or not (L.X_MIN + r + 3 < px < 612 and L.Z_MIN + r + 3 < pz) or L.biome(px, pz) != region or L.road_dist(px, pz) < r + 3.4:
                return False
            if any(math.hypot(px - q.x, pz - q.y) < r + k for q, k in built) or any(abs(px - a) < r + k and math.hypot(px - a, pz - b) < r + k for a, b, k in taken):
                return False
            if any(math.hypot(px - a, pz - b) < r + k + 6 for a, b, k in put):
                return False
            hs = [L.height(px + math.cos(t) * r * f, pz + math.sin(t) * r * f) for t in (i * math.tau / 8 for i in range(8)) for f in (.5, .9)]
            wet = [L.is_water(px + math.cos(t) * r, pz + math.sin(t) * r) for t in (i * math.tau / 8 for i in range(8))]
            if any(wet) or max(hs) - min(hs) > lean or L.water_dist(px, pz) < 9 + r * .5 or L.lake_dist(px, pz) < L.LAKE_R + r + 2:
                return False
        return True

    ring = sorted(((dx, dz) for dx in range(-60, 61, 2) for dz in range(-60, 61, 2)), key=lambda d: math.hypot(*d))
    for name, region, x, z, members in WISH:
        at = next(((x + dx, z + dz) for dx, dz in ring if math.hypot(dx, dz) <= 60 and fits(region, x + dx, z + dz, members)), None)
        if at is None:
            print("NO ROOM  ", name)
            continue
        print(f"{name:18} {at[0]:5} {at[1]:5}  moved {math.hypot(at[0] - x, at[1] - z):.0f} m")
        for m in members:
            s = m[4] if len(m) > 4 else 1
            rows.append([m[0], round(at[0] + m[1], 1), round(at[1] + m[2], 1), m[3], s])
        put += [(r[1], r[2], SIZE[r[0]][0] * r[4]) for r in rows[-len(members):]]
    return L, taken, rows


if __name__ == "__main__":
    L, taken, rows = plan()
    OUT.write_text(json.dumps({"rows": rows}, separators=(",", ":")).replace("],[", "],\n[") + "\n")
    print(len(rows), "pieces")
    if "--map" in sys.argv:
        from PIL import Image, ImageDraw
        k = 2
        img = Image.new("RGB", (840 * k, 602 * k))
        d = ImageDraw.Draw(img)
        hue = dict(meadow="#86a860", forest="#4a7050", marsh="#6f8a80", quarry="#9a9a9a", ruins="#a89a80", ashlands="#6a5a78", village="#d8c8a0")
        for x in range(-220, 620, 3):
            for z in range(-262, 340, 3):
                d.rectangle([(x + 220) * k, (z + 262) * k, (x + 223) * k, (z + 265) * k], fill="#4a86a0" if L.is_water(x, z) else hue.get(L.biome(x, z), "#8a9078"))
        for road in L.ROADS:
            d.line([((p.x + 220) * k, (p.y + 262) * k) for p in road], fill="#e8dcb8", width=5)
        for a, b, r in taken:
            d.ellipse([(a - r + 220) * k, (b - r + 262) * k, (a + r + 220) * k, (b + r + 262) * k], outline="#803030")
        for p, a, b, _, s in rows:
            r = SIZE[p][0] * s
            d.ellipse([(a - r + 220) * k, (b - r + 262) * k, (a + r + 220) * k, (b + r + 262) * k], fill="#101018")
        img.save(sys.argv[sys.argv.index("--map") + 1])
