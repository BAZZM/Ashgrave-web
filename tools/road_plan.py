#!/usr/bin/env python3
"""The roads' own things (docs/ROADS.md): where each region's threshold, each fingerpost, milestone, puddle and far mark stands. Writes
game/land/borders.json, which game/land/borders.gd reads.

    python3 tools/road_plan.py                 writes it and says where everything went, and what found no room
    python3 tools/road_plan.py --map OUT.png   also draws the roads with all of it on them

Every distance is worked out along Land.ROADS and every arm points the way the road sets off. What already stands beside the roads is read from
tools/road_survey.txt, which the robot writes off the built land (run it again after building beside a road):
    python3 tools/land_native.py run --until="PLAY done" --timeout=400 -- --autoplay=gather --delf-test --play=roads --no-borders | grep ^OBS | sort -u > tools/road_survey.txt
The land's rules are region_plan.py's reading of land.gd."""
import json
import math
import sys
from pathlib import Path

import region_plan
from region_plan import GAME, V

OUT = GAME / "land" / "borders.json"
SURVEY = Path(__file__).resolve().parent / "road_survey.txt"
L = region_plan.land()

# region: [half the way between its posts' middles, how thick they are, how far it reaches along the road]; the pieces are land/border_parts.gd's.
GATE = {"meadow": (3.0, .3, 1), "forest": (3.1, .45, 1), "marsh": (2.9, .3, 1.6), "quarry": (3.3, .5, 1.2), "ruins": (3.4, .9, 1.2), "ashlands": (3.5, .4, 3.4), "moor": (3.0, .45, 1.2), "cove": (3.4, 1.0, 1.2),
        "brim": (3.4, .85, 1), "edge": (3.1, .6, .8), "nab": (3.1, .5, 1), "spa": (3.0, .35, 1.2), "salt": (3.1, .5, .8), "dale": (3.2, .25, .8), "strid": (3.1, .6, .8)}
SHORT = 20.0    # a region the road is in for less than this, with another beyond, is not one it enters
BARE = [(0, "meadow", -60)]  # [road, region, past this z]: the north road out of Ballusbag begins the Pale Acres with its own torii and field fence
TOWN = ("village",)  # Ballusbag has its own gates in its wall

# Where the arms can point: key: [what the arm says, a spot on or by a road].
GOAL = {"ballusbag": ("Ballusbag", 0, 20), "ashgrave": ("The Ashgrave", 0, -210), "delf": ("The Delf", 126, -14), "ruins": ("Kingsrubble", 124, -170), "wood": ("Gibbet Wood", -150, -10), "mire": ("Mirefen", -90, 140),
        "lake": ("The Lake", 89, 114), "toffley": ("Toffley", 330, 62), "altar": ("Verbeia's Altar", 328, -28), "saltcote": ("Saltcote", 406, -22), "priory": ("Boltby Priory", 292, -114), "barden": ("Barden Tower", 262, -168),
        "desolation": ("Desolation", 322, -160), "cow": ("The Cow and Calf", 390, 128), "stones": ("The Gobshites", 343, 172), "howarth": ("Howarth", 300, 300), "hawton": ("Hawton", 524, 302), "quay": ("Robbin' Hood's Quay", 638, 268),
        "brim": ("Brimstone Rocks", 498, -2), "springs": ("The Springs", 536, 28), "cove": ("Malhollow", 450, -166), "scar": ("Gordle Scar", 560, -128), "pavement": ("The Pavement", 450, -191), "mart": ("Tup Mart", 500.5, 305.5),
        "wharf": ("The Wharf", 26, 85.8), "lock": ("The Lock", -70, 64), "strid": ("The Strid", 254, -92)}
# [junction x, z, [arms: a goal, or (goal, the words somebody has crossed out first)], the small board under them, what is read out after the arms]
POST = [
    [0, 20, ["ashgrave", "delf", "wood", "mire"], "YOU ARE HERE", "Underneath, in another hand: Speak for yourself."],
    [-20, 63.5, ["ballusbag", "mire", ("lock", "SHIPS")], "", "Somebody has crossed out SHIPS. There was one once, and it was a barge."],
    [46, 80, ["ballusbag", "lake", "wharf"], "FISH THIS WAY", "The fish have not been consulted."],
    [126, -14, ["ballusbag", "ruins", ("toffley", "TEA")], "", "Somebody has crossed out TEA and written the name of the town. It comes to the same."],
    [330, 62, ["delf", "altar", "cow", "stones"], "NO HAWKERS", "Underneath: No hats either, past the moor gate."],
    [328, -28, ["toffley", "priory", "saltcote"], "", "It has been straightened once, by somebody shorter."],
    [292, -114, ["toffley", "barden", "desolation"], "WHY", "It does not say why. It asks."],
    [436, -22, ["saltcote", "brim", ("cove", "NOWHERE")], "", "Somebody has crossed out NOWHERE and written Malhollow. Somebody from Malhollow."],
    [446, -130, ["saltcote", "cove", "scar", "pavement"], "ALL UPHILL", "All four of them. You have been told."],
    [498, -2, ["saltcote", "springs"], "MIND THE ROCKS", "The rocks have been asked to mind you back."],
    [322, 330, ["howarth", ("hawton", "NOT FAR")], "", "Somebody has crossed out NOT FAR. They had walked it."],
    [500, 315.385, ["hawton", "mart", "howarth"], "SHEEP FIRST", "There is a hoof mark by it, as a signature."],
    [524, 302, ["howarth", "quay"], "SEA (WET)", "Nobody has complained since they added that."],
]


# ---------------------------------------------------------------- the roads as a net

def near(a, b, p):
    d = b - a
    t = min(1, max(0, (p - a).dot(d) / d.length_squared()))
    return a + d * t, t


class Net:
    def __init__(self):
        self.p, self.to = [], []
        R = L.ROADS
        for i, r in enumerate(R):
            cuts = []
            for k in range(len(r) - 1):
                a, b = r[k], r[k + 1]
                on = [(0, a), (1, b)]
                for j, o in enumerate(R):
                    if j == i:
                        continue
                    for q in o:  # another road's corner or end on this one
                        s, t = near(a, b, q)
                        if s.distance_to(q) < 1.7:
                            on.append((t, s))
                    for m in range(len(o) - 1):  # or across it
                        c, d = o[m], o[m + 1]
                        u, v = b - a, d - c
                        det = u.x * v.y - u.y * v.x
                        if abs(det) > 1e-6:
                            w = c - a
                            t, z = (w.x * v.y - w.y * v.x) / det, (w.x * u.y - w.y * u.x) / det
                            if 0 <= t <= 1 and 0 <= z <= 1:
                                on.append((t, a + u * t))
                cuts += [q for _, q in sorted(on, key=lambda e: e[0])]
            ids = [self.node(q) for q in cuts]
            for a, b in zip(ids, ids[1:]):
                self.link(a, b)
        for a, b in (((0, 20), (0, 24)), ((0, 24), (8, 30)), ((8, 30), (17, 36.6)), ((292, -114), (284, -122)), ((292, -114), (298, -128))):  # a square, a cloister: walked across
            self.link(self.node(V(*a)), self.node(V(*b)))

    def node(self, q):
        for i, o in enumerate(self.p):
            if o.distance_to(q) < 1.75:
                return i
        self.p.append(q)
        self.to.append(set())
        return len(self.p) - 1

    def link(self, a, b):
        if a != b:
            self.to[a].add(b)
            self.to[b].add(a)

    def at(self, q):
        """A spot on the net nearest q: [[node, how far], [node, how far]] and how far off the road q is."""
        best = None
        for a in range(len(self.p)):
            for b in self.to[a]:
                if a < b:
                    s, _ = near(self.p[a], self.p[b], q)
                    d = s.distance_to(q)
                    if best is None or d < best[0]:
                        best = (d, s, a, b)
        d, s, a, b = best
        return [(a, s.distance_to(self.p[a])), (b, s.distance_to(self.p[b]))], s, d

    def field(self, q):
        """How far every node is from q by road."""
        ends, _, _ = self.at(q)
        far = {n: d for n, d in ends}
        todo = set(far)
        while todo:
            u = min(todo, key=lambda n: far[n])
            todo.remove(u)
            for v in self.to[u]:
                n = far[u] + self.p[u].distance_to(self.p[v])
                if n < far.get(v, 1e9) - 1e-6:
                    far[v] = n
                    todo.add(v)
        return far


NET = Net()


def far_from(q, field, goal):
    ends, s, _ = NET.at(q)
    e2, s2, _ = NET.at(goal)
    if {n for n, _ in ends} == {n for n, _ in e2}:
        return s.distance_to(s2)
    return min(field[n] + d for n, d in ends)


def way(q, field, goal, ahead):
    """The spot `ahead` metres along the road from q toward the goal."""
    at = q
    ends, s, _ = NET.at(q)
    n = next((n for n, d in ends if d < .01), None)
    if n is None:
        n = min(ends, key=lambda e: field[e[0]] + e[1])[0]
        step = NET.p[n]
    else:
        step = None
    left = ahead
    for _ in range(40):
        if step is None:
            n2 = min(NET.to[n], key=lambda v: field[v] + NET.p[n].distance_to(NET.p[v]))
            goal_ends, gs, _ = NET.at(goal)
            g = {a for a, _ in goal_ends}
            if n in g and gs.distance_to(NET.p[n]) <= field[n] + .01:
                step = gs
                n2 = None
            else:
                step = NET.p[n2]
            n = n2
        d = at.distance_to(step)
        if d >= left:
            return at + (step - at) * (left / d)
        left -= d
        at = step
        if n is None:
            return at
        step = None
    return at


# ---------------------------------------------------------------- what is beside them

class Things:
    def __init__(self):
        self.discs, self.boxes = [], []
        for line in SURVEY.read_text().splitlines():
            f = line.split()
            x, z, a, b, yaw = map(float, f[2:7])
            if f[1] == "box":
                self.boxes.append((x, z, a, b, math.cos(yaw), math.sin(yaw)))
            else:
                self.discs.append((x, z, max(a, .5) if f[1] == "disc" else 1.3))
        import re
        src = (GAME / "scripts/elflamps.gd").read_text()
        for m in re.finditer(r"\[(-?[\d.]+), (-?[\d.]+), -?\d+\]", src[src.index("const WAYS"):src.index("const SEED :=")]):
            self.discs.append((float(m[1]), float(m[2]), 1.5))
        for q in L.PLACES:
            self.discs.append((q["pos"].x, q["pos"].y, min(q["r"], 3.0)))
        for m in re.finditer(r'\["\w+", (-?[\d.]+), (-?[\d.]+), -?\d+\]', (GAME / "scripts/survey.gd").read_text()):
            self.discs.append((float(m[1]), float(m[2]), 3.0))
        for r in json.loads((GAME / "land/regions.json").read_text())["rows"]:
            self.discs.append((r[1], r[2], region_plan.SIZE[r[0]][0] * r[4]))

    def room(self, x, z):
        """How far (x, z) is from the nearest of them."""
        best = min((math.hypot(x - a, z - b) - r for a, b, r in self.discs), default=99)
        for a, b, w, d, c, s in self.boxes:
            dx, dz = x - a, z - b
            lx, lz = abs(dx * c - dz * s) - w, abs(dx * s + dz * c) - d
            best = min(best, math.hypot(max(lx, 0), max(lz, 0)) if max(lx, lz) > 0 else max(lx, lz))
        return best


THINGS = Things()
TORII = [(float(m[1]), float(m[2])) for m in region_plan.re.finditer(r'\["gate_torii\w*", (-?[\d.]+), (-?[\d.]+)', (GAME / "scripts/overworld_spots.gd").read_text())] + [(381.6, -22.0)]  # the last: Saltcote's own, overworld_salt.gd


def dry(x, z, more=.6):
    return not any(L.is_water(x + dx, z + dz) for dx in (-more, 0, more) for dz in (-more, 0, more)) and not L.on_bridge(x, z)


def place(x, z):
    """The region of a spot, with Saltcote for one of its own."""
    b = L.biome(x, z)
    return "salt" if b == "dale" and math.hypot(x - L.SALT.x, z - L.SALT.y) < L.SALT_R else b


def along(r, step=.5):
    """(x, z, way x, way z, how far from its start) down a road."""
    s = 0
    for a, b in zip(r, r[1:]):
        n = a.distance_to(b)
        u = (b - a) * (1 / n)
        for k in range(int(n / step)):
            yield a.x + u.x * k * step, a.y + u.y * k * step, u.x, u.y, s + k * step
        s += n


def gates():
    out, short = [], []
    for ri, r in enumerate(L.ROADS):
        pts = list(along(r))
        runs = []  # [region, first, last]
        for i, p in enumerate(pts):
            b = place(p[0], p[1])
            if runs and runs[-1][0] == b:
                runs[-1][2] = i
            else:
                runs.append([b, i, i])
        runs = [q for k, q in enumerate(runs) if (q[2] - q[1]) * .5 > SHORT or k in (0, len(runs) - 1) and (q[2] - q[1]) * .5 > 3]
        if ri == 10:  # the Delf's ground runs on a little past the line of the east
            runs = [q for q in runs if q[0] != "meadow"]
        k = 1
        while k < len(runs):
            if runs[k][0] == runs[k - 1][0]:
                runs[k - 1][2] = runs[k][2]
                del runs[k]
            else:
                k += 1
        for a, b in zip(runs, runs[1:]):
            for into, seg, sign in ((b, pts[b[1]:b[2] + 1], 1), (a, pts[a[1]:a[2] + 1][::-1], -1)):
                if into[0] in TOWN or any(ri == q[0] and into[0] == q[1] and seg[0][1] > q[2] for q in BARE):
                    continue
                out.append((ri, a, b, into[0], seg, sign))
    done = []
    for ri, a, b, name, seg, sign in out:
        half, thick, deep = GATE[name]
        best = None
        for i, p in enumerate(seg):
            d = i * .5
            if d < 3.5 or d > 36:
                continue
            x, z, ux, uz = p[0], p[1], p[2] * sign, p[3] * sign
            if any(abs(q[2] * sign - ux) + abs(q[3] * sign - uz) > .12 for q in seg[max(0, i - 8):i + 9]):
                continue  # not at a bend
            posts = [(x - uz * half * s, z + ux * half * s) for s in (-1, 1)]
            room = min(THINGS.room(*q) for q in posts) - thick
            if deep > 1.5:
                room = min([room] + [THINGS.room(q[0] + ux * s, q[1] + uz * s) - thick for q in posts for s in (-deep / 2, deep / 2)])
            if room < .35 or not all(dry(*q) for q in posts + [(x, z)]) or any(place(*q) != name for q in posts):
                continue
            hs = [L.height(*q) for q in posts] + [L.height(x, z)]
            if max(hs) - min(hs) > .8 or any(roads_near(q, ri) < 2.3 for q in posts):
                continue
            if any(math.hypot(x - a, z - b) < 9 for a, b in TORII) or any(math.hypot(x - g[1], z - g[2]) < (12 if g[4] != name else 26) for g in done):
                continue
            if any(NET.p[n].distance_to(V(x, z)) < 6.5 for n in range(len(NET.p)) if len(NET.to[n]) > 2):
                continue
            cost = abs(d - 7.5) + max(0, 1.2 - room) * 6 + (max(hs) - min(hs)) * 6
            if best is None or cost < best[0]:
                best = (cost, d, x, z, ux, uz, room)
        at = "road %d %s>%s" % (ri, a[0], b[0]) if sign > 0 else "road %d %s>%s" % (ri, b[0], a[0])
        twin = [g for g in done if g[4] == name and best is None and math.hypot(seg[0][0] - g[1], seg[0][1] - g[2]) < 30]
        if best is None:
            print("NO ROOM " if not twin else "one there", name, at, "near", round(seg[0][0]), round(seg[0][1]))
            continue
        _, d, x, z, ux, uz, room = best
        # Its front (+z) looks back at whoever comes in.
        yaw = math.degrees(math.atan2(-ux, -uz))
        done.append((cost, x, z, yaw, name))
        print("%-9s %-24s %.1f %.1f turn %.0f  %.0f m in, room %.1f" % (name, at, x, z, yaw, d, room))
    return [[g[4], round(g[1], 2), round(g[2], 2), round(g[3], 1)] for g in done]


def roads_near(q, but):
    p = V(*q)
    best = 99
    for i, r in enumerate(L.ROADS):
        if i != but:
            for a, b in zip(r, r[1:]):
                best = min(best, near(a, b, p)[0].distance_to(p))
    return best


def clear_of(x, z, rows, r):
    return all(math.hypot(x - q[1], z - q[2]) > r for q in rows)


def posts(gate_rows):
    out = []
    for jx, jz, arms, board, said in POST:
        j = V(jx, jz)
        rows = []
        for arm in arms:
            key, old = arm if isinstance(arm, tuple) else (arm, "")
            words, gx, gz = GOAL[key]
            goal = V(gx, gz)
            f = NET.field(goal)
            far = far_from(j, f, goal)
            to = way(j, f, goal, 9.0) - j
            rows.append([words, round(far / 5) * 5 if far < 100 else round(far / 10) * 10, round(math.degrees(math.atan2(to.x, to.y)), 1), old, gx, gz])
        best = None
        for i in range(-16, 17):
            for k in range(-16, 17):
                x, z = jx + i * .5, jz + k * .5
                d = L.road_dist(x, z)
                if not 2.4 < d < 5.5 or not dry(x, z) or not clear_of(x, z, gate_rows, 5):
                    continue
                room = THINGS.room(x, z)
                if room < .7:
                    continue
                cost = math.hypot(x - jx, z - jz) + abs(d - 2.8) + max(0, 1.6 - room) * 2
                if best is None or cost < best[0]:
                    best = (cost, x, z, room)
        if best is None:
            print("NO ROOM for the post at", jx, jz)
            continue
        print("post %.0f %.0f at %.1f %.1f room %.1f:" % (jx, jz, best[1], best[2], best[3]), ", ".join("%s %d (%.0f)" % (r[0], r[1], r[2]) for r in rows))
        out.append([round(best[1], 2), round(best[2], 2), jx, jz, rows, board, said])
    return out


def miles(gate_rows, post_rows):
    """A stone every so often on the country roads; it says how far Ballusbag's hearth is."""
    home = V(0, 20)
    f = NET.field(home)
    out = []
    for ri, r in enumerate(L.ROADS):
        left = 34.0
        n = 0
        for x, z, ux, uz, s in along(r):
            if s < left:
                continue
            b = place(x, z)
            n += 1
            side = 1 if n // 1 % 2 else -1
            for t in (side, -side):
                px, pz = x - uz * 2.9 * t, z + ux * 2.9 * t
                if b in ("village", "spa", "salt") or THINGS.room(px, pz) < .9 or not dry(px, pz, 1) or roads_near((px, pz), ri) < 3.4 or not clear_of(px, pz, gate_rows, 7) or not clear_of(px, pz, out, 48) or \
                        any(math.hypot(px - q[0], pz - q[1]) < 12 for q in post_rows):
                    continue
                far = far_from(V(x, z), f, home)
                face = math.degrees(math.atan2(uz * t, -ux * t))  # to the road
                out.append([round(far / 5) * 5, round(px, 2), round(pz, 2), round(face, 1)])
                left = s + 62
                break
    print(len(out), "milestones:", " ".join("%d" % q[0] for q in out))
    return out


def soft(gate_rows):
    """Puddles in the soft ground's roads, and flags to cross the worst of them by: [piece, x, z, turn, size]."""
    out = []
    import random
    rnd = random.Random(44)
    for ri, r in enumerate(L.ROADS):
        left = rnd.uniform(6, 16)
        for x, z, ux, uz, s in along(r):
            if s < left or place(x, z) not in ("marsh", "moor", "edge", "strid", "nab"):
                continue
            off = rnd.uniform(-1.1, 1.1)
            px, pz = x - uz * off, z + ux * off
            flat = [L.height(px + dx, pz + dz) for dx in (-1.3, 0, 1.3) for dz in (-1.3, 0, 1.3)]
            if max(flat) - min(flat) > .3 or not dry(px, pz, 2) or not clear_of(px, pz, gate_rows, 3.5):
                continue
            wet = place(x, z) == "marsh" and rnd.random() < .5
            out.append(["flags" if wet else "puddle", round(px if not wet else x, 2), round(pz if not wet else z, 2), round(math.degrees(math.atan2(ux, uz)), 1), round(rnd.uniform(.5, .85), 2) if not wet else 1])
            left = s + (rnd.uniform(14, 30) if place(x, z) == "marsh" else rnd.uniform(26, 60))
    print(len(out), "puddles and flags")
    return out


# The tall marks: [piece, region, wished x, z, turn, how many times its drawn size, how far it stops a body, how far round it must be clear].
FAR = [["pine", "forest", -158, 10, 0, 1.6, 1.6, 5], ["frog", "marsh", -104, 130, 90, 1.7, .8, 5], ["stack", "quarry", 150, 6, 0, 1.4, 3.9, 6], ["crown", "ruins", 138, -158, 30, 1.6, 3.9, 6],
       ["tea", "spa", 350, 88, -20, 1.5, 4.6, 6], ["lamp", "edge", 284, 266, -60, 1.7, 2.6, 5], ["sheep", "nab", 540, 318, 0, 1.8, .8, 5], ["brush", "brim", 490, -34, 30, 1.7, 3.2, 6]]


def far_marks(gate_rows, post_rows):
    other = region_plan.spots(L)
    out = []
    for name, region, wx, wz, turn, size, r, free in FAR:
        best = None
        for dx in range(-40, 41, 2):
            for dz in range(-40, 41, 2):
                x, z = wx + dx, wz + dz
                d = math.hypot(dx, dz)
                if best and d >= best[0] or not (L.biome(x, z) == region or region == "spa" and L.biome(x, z) == "dale") or L.road_dist(x, z) < free + 4 or not dry(x, z, 5) or THINGS.room(x, z) < free:
                    continue
                if any(math.hypot(x - a, z - b) < c + free for a, b, c in other) or not clear_of(x, z, gate_rows, 12):
                    continue
                hs = [L.height(x + a, z + b) for a in (-r, 0, r) for b in (-r, 0, r)]
                if max(hs) - min(hs) < 1.4:
                    best = (d, x, z)
        if best is None:
            print("NO ROOM for the far", name)
            continue
        print("far %-6s %d %d  moved %.0f m" % (name, best[1], best[2], best[0]))
        out.append([name, best[1], best[2], turn, r, size])
    return out


if __name__ == "__main__":
    g = gates()
    p = posts(g)
    m = miles(g, p)
    w = soft(g)
    t = far_marks(g, p)
    OUT.write_text("{" + ",\n".join('"%s":[\n%s]' % (k, ",\n".join(json.dumps(q, separators=(",", ":")) for q in v)) for k, v in dict(gates=g, posts=p, miles=m, soft=w, far=t).items()) + "}\n")
    print(len(g), "thresholds,", len(p), "fingerposts,", OUT.stat().st_size, "bytes")
    if "--map" in sys.argv:
        from PIL import Image, ImageDraw
        k = 2
        hue = dict(meadow="#86a860", forest="#4a7050", marsh="#6f8a80", quarry="#9a9a9a", ruins="#a89a80", ashlands="#6a5a78", village="#d8c8a0", salt="#c8a0a0", spa="#d8c8a0", moor="#8a7090", dale="#98b070", strid="#507a58",
                   brim="#a8a078", cove="#a0b0a0", edge="#786a90", nab="#90a870")
        img = Image.new("RGB", (880 * k, 620 * k))
        d = ImageDraw.Draw(img)
        xy = lambda x, z: ((x + 225) * k, (z + 268) * k)
        for x in range(-220, 650, 3):
            for z in range(-262, 345, 3):
                d.rectangle([*xy(x, z), *xy(x + 3, z + 3)], fill="#4a86a0" if L.is_water(x, z) else hue.get(place(x, z), "#8a9078"))
        for road in L.ROADS:
            d.line([xy(q.x, q.y) for q in road], fill="#e8dcb8", width=5)
        for q in g:
            d.ellipse([*xy(q[1] - 4, q[2] - 4), *xy(q[1] + 4, q[2] + 4)], fill="#d23a2a")
            d.text(xy(q[1] + 5, q[2] - 4), q[0], fill="black")
        for q in p:
            d.rectangle([*xy(q[0] - 3, q[1] - 3), *xy(q[0] + 3, q[1] + 3)], fill="#0d0f1a")
        for q in m:
            d.ellipse([*xy(q[1] - 1.5, q[2] - 1.5), *xy(q[1] + 1.5, q[2] + 1.5)], fill="white")
            d.text(xy(q[1] + 2, q[2] - 3), str(q[0]), fill="white")
        for q in t:
            d.ellipse([*xy(q[1] - 5, q[2] - 5), *xy(q[1] + 5, q[2] + 5)], outline="yellow", width=4)
        img.save(sys.argv[sys.argv.index("--map") + 1])
