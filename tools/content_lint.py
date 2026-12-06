#!/usr/bin/env python3
"""Check the content data files (game/data/*.json) without running the game.

    python3 tools/content_lint.py

Exit 1 with one line per problem: a file that is not JSON, a "$float" list that is not a list of keys, an id that
points at nothing (a recipe's material, a foe's drop, a quest's giver), a malformed attack. It does not replace
`node tools/check.js pin-content`, which compares what the game actually reads; it catches slips sooner.
The files and their conventions are described in docs/CONTENT_DATA.md.
"""
import json
import re
import sys
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "game" / "data"
FILES = ["items", "crafting", "skills", "foes", "quests", "quests_core", "quests_act1", "quests_act2", "quests_side", "rig", "art", "loot"]
RIG_SLOTS = {"weapon", "offhand", "shield", "helm", "mantle", "back", "cloak", "coal", "belt", "focus"}  # rig_looks.gd CINDER_AT
RIG_NPCS = ["elder", "alchemist", "fisher", "ranger", "nan", "oswin", "villager0", "villager1", "villager2", "smith", "store", "task"]
STEP_KINDS = {"talk", "bring", "kill", "reach", "choose", "find", "win"}
STATS = {"max_hp", "speed", "idle_gap", "winded_time", "stagger_time", "break_time", "break_max", "break_per_parry"}
bad = []


def err(msg):
    bad.append(msg)


def walk(v, where, f):
    """Tagged values are well formed and no other key starts with "$"."""
    if isinstance(v, dict):
        if "$color" in v:
            c = v["$color"]
            ok = len(v) == 1 and ((isinstance(c, str) and c.startswith("#") and len(c) in (7, 9))
                                  or (isinstance(c, list) and len(c) in (3, 4) and all(isinstance(x, (int, float)) for x in c)))
            if not ok:
                err("%s: %s: bad $color %r" % (f, where, v))
            return
        if "$vec2" in v:
            if len(v) != 1 or not (isinstance(v["$vec2"], list) and len(v["$vec2"]) == 2):
                err("%s: %s: bad $vec2 %r" % (f, where, v))
            return
        for k, x in v.items():
            if k.startswith("$"):
                err("%s: %s: unknown key %s" % (f, where, k))
            walk(x, "%s.%s" % (where, k), f)
    elif isinstance(v, list):
        for i, x in enumerate(v):
            walk(x, "%s[%d]" % (where, i), f)


def combos(spec, where):
    if not isinstance(spec, list):
        return err("foes: %s is not a list of combos" % where)
    for i, combo in enumerate(spec):
        if not isinstance(combo, list) or not combo:
            err("foes: %s[%d] is not a list of attacks" % (where, i))
            continue
        for a in combo:
            ok = (isinstance(a, list) and len(a) in (3, 4) and a[0] in ("L", "R", "O", "T") and all(isinstance(x, (int, float)) and x > 0 for x in a[1:3])
                  and (len(a) == 3 or (isinstance(a[3], str) and set(a[3]) <= set("hf"))))
            if not ok:
                err("foes: %s[%d]: bad attack %r (want [L|R|O|T, windup, damage multiple, optional flags of h and f])" % (where, i, a))


def main():
    d = {}
    for name in FILES:
        path = DATA / (name + ".json")
        try:
            d[name] = json.loads(path.read_text())
        except (OSError, ValueError) as e:
            err("%s.json: %s" % (name, e))
            continue
        fl = d[name].pop("$float", [])
        if not (isinstance(fl, list) and all(isinstance(k, str) for k in fl)):
            err("%s.json: \"$float\" must be a list of key names" % name)
        walk(d[name], "", name)
    for p in sorted(DATA.glob("*.json")):
        if p.stem not in FILES:
            err("%s: not a file tools/content_lint.py knows; add it to FILES" % p.name)
    if bad:
        return report()

    items, craft, skills, foes, quests = d["items"], d["crafting"], d["skills"], d["foes"], d["quests"]
    tables = ["weapons", "armour", "ranged", "spells"]
    all_items = {}
    for t in tables:
        for iid, row in items[t].items():
            if iid in all_items:
                err("items: %s is in both %s and %s" % (iid, all_items[iid], t))
            all_items[iid] = t
            slot = "weapon" if t == "weapons" else row.get("slot")
            if slot not in items["slots"]:
                err("items: %s has slot %r, not one of slots" % (iid, slot))
            if "name" not in row:
                err("items: %s has no name" % iid)
            if row.get("set", "") not in ("", *items["sets"]):
                err("items: %s is of set %r, which is not in sets" % (iid, row["set"]))
    for iid, row in items["weapons"].items():
        if row.get("family") not in items["families"]:
            err("items: weapon %s has family %r, not in families" % (iid, row.get("family")))
        if row.get("element", "") not in ("", *items["element_colors"]):
            err("items: weapon %s has element %r, not in element_colors" % (iid, row.get("element")))
    for slot, iid in items["starting"].items():
        if slot not in items["slots"] or (iid != "" and iid not in all_items):
            err("items: starting %s: %r is not a slot and an item" % (slot, iid))
    hl = items["hero_look"]
    for iid, row in hl["items"].items():
        if iid not in all_items:
            err("items: hero_look.items has %s, which is not an item" % iid)
        for k, v in row.get("over", {}).items():
            if isinstance(v, str) and v.startswith("@") and v[1:] not in items["element_colors"]:
                err("items: hero_look.items.%s.%s: %s is not an element" % (iid, k, v))
    for slot in hl["slots"]:
        if slot not in items["slots"]:
            err("items: hero_look.slots has %s, which is not a slot" % slot)

    mats = craft["materials"]
    for i, r in enumerate(craft["recipes"]):
        at = "crafting: recipe %d (%s)" % (i, r.get("name"))
        if r.get("skill") not in skills["skills"]:
            err("%s: skill %r is not in skills.json" % (at, r.get("skill")))
        for m in r.get("in", {}):
            if m not in mats:
                err("%s: input %s is not a material" % (at, m))
        out = r.get("out", {})
        if "item" in out and out["item"] not in all_items:
            err("%s: makes %s, which is not an item" % (at, out["item"]))
        if "mat" in out and out["mat"] not in mats:
            err("%s: makes %s, which is not a material" % (at, out["mat"]))
        if not ({"item", "mat", "tool", "flask"} & set(out)):
            err("%s: makes nothing (out needs item, mat, tool or flask)" % at)
    for s in skills["combat"]:
        if s not in skills["skills"]:
            err("skills: combat has %s, which is not a skill" % s)
    for pid, p in skills["perks"].items():
        if p.get("needs", "") not in ("", *skills["perks"]):
            err("skills: perk %s needs %r, which is not a perk" % (pid, p.get("needs")))

    tower = foes["tower"]
    n_arch = len(tower["archetypes"])
    for i, a in enumerate(tower["archetypes"]):
        at = "tower.archetypes[%d]" % i
        for k in ("name", "title", "weak", "resist", "stats", "look", "damage", "combos", "enraged"):
            if k not in a:
                err("foes: %s has no %s" % (at, k))
        for k in a.get("stats", {}):
            if k not in STATS:
                err("foes: %s.stats.%s is not a stat of enemy_def.gd" % (at, k))
        combos(a.get("combos"), at + ".combos")
        combos(a.get("enraged"), at + ".enraged")
        if not a.get("combos"):
            err("foes: %s has no combos" % at)
    for kind in ("elite", "lesser"):
        row = tower[kind]
        if not (len(row["archetype"]) == len(row["names"]) and all(1 <= x <= n_arch for x in row["archetype"])):
            err("foes: tower.%s: archetype and names must be one per tier, archetypes from 1 to %d" % (kind, n_arch))
    if len(tower["lesser"]["styles"]) != len(tower["lesser"]["names"]):
        err("foes: tower.lesser: styles must be one per tier")
    for fid, f in foes["wild"].items():
        if not 1 <= f.get("arche", 0) <= n_arch:
            err("foes: wild %s: arche %r is not an archetype" % (fid, f.get("arche")))
        if f.get("drop", "") not in ("", *mats):
            err("foes: wild %s drops %r, which is not a material" % (fid, f.get("drop")))
        if f.get("ranged", "") not in ("", *foes["ranged"]):
            err("foes: wild %s is ranged %r, which is not in ranged" % (fid, f.get("ranged")))
    for rid, r in foes["ranged"].items():
        combos(r.get("combos"), "ranged.%s.combos" % rid)
        combos(r.get("enraged"), "ranged.%s.enraged" % rid)

    all_quests = {}
    lore = set()
    for name in FILES[5:9]:
        for qid in d[name]["quests"]:
            if qid in all_quests:
                err("%s: quest %s is also in %s" % (name, qid, all_quests[qid]))
            all_quests[qid] = name
        lore |= set(d[name].get("lore", {}))
    npcs = quests["npcs"]
    for qid in quests["main"]:
        if qid not in all_quests:
            err("quests: main has %s, which is not a quest" % qid)
    for name in FILES[5:9]:
        for qid, q in d[name]["quests"].items():
            at = "%s: %s" % (name, qid)
            if q.get("giver") not in npcs:
                err("%s: giver %r is not in quests.json npcs" % (at, q.get("giver")))
            for req in q.get("requires", []):
                r = req.lstrip("!")
                if r.startswith("quest:") and r[6:] not in all_quests:
                    err("%s: requires %s, which is not a quest" % (at, req))
            if not q.get("steps"):
                err("%s: no steps" % at)
            for i, s in enumerate(q.get("steps", [])):
                st = "%s step %d" % (at, i)
                if s.get("do") not in STEP_KINDS:
                    err("%s: do %r is not one of %s" % (st, s.get("do"), sorted(STEP_KINDS)))
                if "to" in s and s["to"] not in npcs:
                    err("%s: to %r is not an npc" % (st, s["to"]))
                for m in s.get("mats", {}):
                    if m not in mats:
                        err("%s: %s is not a material" % (st, m))
                for f in s.get("foes", []):
                    if f not in foes["wild"]:
                        err("%s: %s is not a wild foe" % (st, f))
                for c in s.get("choices", []):
                    if not (isinstance(c, list) and len(c) == 2):
                        err("%s: a choice is [label, value]: %r" % (st, c))
            rw = q.get("reward", {})
            for sk in rw.get("xp", {}):
                if sk not in skills["skills"]:
                    err("%s: reward xp in %s, which is not a skill" % (at, sk))
            if "item" in rw and rw["item"] not in all_items:
                err("%s: reward item %s is not an item" % (at, rw["item"]))
            for m in rw.get("mats", {}):
                if m not in mats:
                    err("%s: reward material %s is not a material" % (at, m))
            for lid in rw.get("lore", []):
                if lid not in lore:
                    err("%s: reward lore %s is in no lore table" % (at, lid))
    rig(d["rig"], items, foes)
    art(d["art"], all_items, mats)
    loot(d["loot"], all_items, mats, d["art"], foes)
    return report(len(all_items), len(craft["recipes"]), len(foes["wild"]) + n_arch, len(all_quests))


def rig(r, items, foes):
    """rig.json: who wears what on the rigged figures (docs/CONTENT_DATA.md). Every item, foe and villager has an entry,
    and every piece named is one tools/make_gear.py writes."""
    import re
    src = (Path(__file__).resolve().parent / "make_gear.py").read_text()
    pieces = set(re.findall(r'^    "(\w+)": \(', src, re.M))
    for stem in re.findall(r'\*\*\{"(\w+)%d" % i:', src):
        pieces |= {"%s%d" % (stem, i) for i in range(3)}

    def part(p, where):
        if not (isinstance(p, list) and len(p) in (2, 3) and p[0] in pieces and p[1] in RIG_SLOTS and (len(p) == 2 or isinstance(p[2], (int, float)))):
            err("rig: %s: %r is not [piece of make_gear.py, slot, optional scale]" % (where, p))

    h = r["hero"]
    if h["body"].get("base") not in r["bases"]:
        err("rig: hero.body.base is not one of bases")
    for iid in items["weapons"]:
        stem = h["weapons"].get(iid)
        if isinstance(stem, list):  # one piece at every level: ["Maul"]
            if not (len(stem) == 1 and stem[0] in pieces):
                err("rig: hero.weapons.%s: %r is not [a piece of make_gear.py]" % (iid, stem))
            continue
        if stem is None or any("%s%d" % (stem, i) not in pieces for i in range(items["upgrade_max"] + 1)):
            err("rig: hero.weapons has no piece at every upgrade level for %s" % iid)
    for iid, row in items["armour"].items():
        table = {"helm": "helms", "shield": "shields", "armour": "armour"}.get(row["slot"])
        if table is None:
            continue
        got = h[table].get(iid)
        if got is None:
            err("rig: hero.%s has no entry for %s" % (table, iid))
        elif table == "armour":
            for k in ("mantle", "cloak"):
                if got.get(k) not in pieces:
                    err("rig: hero.armour.%s.%s is not a piece" % (iid, k))
        elif got not in pieces:
            err("rig: hero.%s.%s: %s is not a piece" % (table, iid, got))
    for iid in items["ranged"]:
        part(h["ranged"].get(iid), "hero.ranged." + iid)
    for k in ("back_blade", "spell", "coal"):
        part(h.get(k), "hero." + k)
    want = list(foes["wild"]) + ["%s%d" % (k, t) for k in ("guardian", "elite", "lesser") for t in range(1, 6)] + ["npc_" + n for n in RIG_NPCS]
    for key in want:
        if key not in r["figures"]:
            err("rig: figures has no row for %s" % key)
    for key, row in r["figures"].items():
        if key not in want:
            err("rig: figures.%s is nobody in the game" % key)
        if row.get("base") not in r["bases"]:
            err("rig: figures.%s: base %r is not one of bases" % (key, row.get("base")))
        for k in ("head", "bulk", "tall", "hunch", "arm", "clash"):
            if not isinstance(row.get(k), (int, float)):
                err("rig: figures.%s has no number %s" % (key, k))
        if row.get("fire", "eye") not in ("eye", "accent", "none"):
            err("rig: figures.%s: fire is eye, accent or none" % key)
        for p in row.get("parts", []):
            part(p, "figures." + key)
        if key.startswith("npc_") and any(p[1] == "weapon" and p[0] not in ("WalkStaff", "Hammer", "Rod") for p in row.get("parts", [])):
            err("rig: figures.%s carries a weapon; the people of the vale carry tools only" % key)


def art(a, all_items, mats):
    """art.json: every item, material and the flask has an icon row; a row's icon is an icon_ id and its rarity one of
    `rarities`; every file in game/art/ is a .webp that some row, a rarity frame or the logo names."""
    rar = a.get("rarities", [])
    if rar != ["common", "uncommon", "rare", "legendary"]:
        err("art: rarities must be common, uncommon, rare, legendary (one frame_<rarity> each)")
    icons = a.get("icons", {})
    keys = set(all_items) | set(mats) | {"flask"}
    for k in sorted(keys - set(icons)):
        err("art: icons has no row for %s (every item, material and \"flask\" needs one)" % k)
    for k, row in icons.items():
        if k not in keys:
            err("art: icons.%s is not an item, a material or \"flask\"" % k)
            continue
        if not (isinstance(row, dict) and set(row) == {"icon", "rarity"}):
            err("art: icons.%s must be {\"icon\": ..., \"rarity\": ...}" % k)
            continue
        if not (isinstance(row["icon"], str) and re.fullmatch(r"icon_[a-z0-9_]+", row["icon"])):
            err("art: icons.%s: icon %r is not an icon_ id" % (k, row["icon"]))
        if row["rarity"] not in rar:
            err("art: icons.%s: rarity %r is not one of rarities" % (k, row["rarity"]))
    known = {r["icon"] for r in icons.values() if isinstance(r, dict) and "icon" in r} | {"frame_" + r for r in rar} | {"ui_logo"}
    art_dir = DATA.parent / "art"
    for f in sorted(art_dir.iterdir()) if art_dir.is_dir() else []:
        if f.suffix != ".webp":
            err("art: game/art/%s: only .webp files from tools/art_prep.py go there" % f.name)
        elif f.stem not in known:
            err("art: game/art/%s: no row of art.json, frame or logo names it (a typo in the id?)" % f.name)


def loot(lt, all_items, mats, art, foes):
    """loot.json (docs/CONTENT_DATA.md, "Loot"): rarities and their chances, kinds, pools and tables. Every id is an item or a
    material, every rarity one of `rarities`, every pool a table names exists, and every wild foe has a table or a drop."""
    rar = lt.get("rarities", [])
    if rar != art.get("rarities"):
        err("loot: rarities must be the same list as art.json's")
    for r in rar:
        if not isinstance(lt.get("chances", {}).get(r), float) or not 0.0 < lt["chances"][r] <= 1.0:
            err("loot: chances.%s must be a fraction above 0" % r)
        if r not in lt.get("colors", {}):
            err("loot: colors has no %s" % r)
    kinds = lt.get("kinds", {})
    for k in ("mob", "elite", "boss"):
        if k not in kinds or not isinstance(kinds[k].get("rolls"), int):
            err("loot: kinds.%s needs whole rolls" % k)
    ids = set(all_items) | set(mats)

    def entry(e, where):
        if not (isinstance(e, list) and len(e) in (2, 3) and e[0] in ids and e[1] in rar and (len(e) == 2 or (isinstance(e[2], int) and e[2] > 0))):
            err("loot: %s: %r is not [item or material, rarity, optional whole weight]" % (where, e))

    pools = lt.get("pools", {})
    for pid, pool in pools.items():
        if not pool:
            err("loot: pools.%s is empty" % pid)
        for i, e in enumerate(pool):
            entry(e, "pools.%s[%d]" % (pid, i))
    for tid, t in lt.get("tables", {}).items():
        at = "tables." + tid
        if t.get("kind") not in kinds:
            err("loot: %s: kind %r is not in kinds" % (at, t.get("kind")))
        for p in t.get("pools", []):
            if p not in pools:
                err("loot: %s: pool %r is not in pools" % (at, p))
        if "signature" in t and t.get("kind") != "boss":
            err("loot: %s: only a boss has a signature" % at)
        for i, e in enumerate(t.get("signature", [])):
            entry(e, "%s.signature[%d]" % (at, i))
        if not isinstance(t.get("gold", 0), int):
            err("loot: %s: gold must be whole" % at)
        for i, e in enumerate(t.get("entries", [])):
            w = "%s.entries[%d]" % (at, i)
            one = e.get("one_of", [e.get("id")])
            if not one or any(x not in ids for x in one):
                err("loot: %s: id or one_of must name items or materials" % w)
            if e.get("rarity") not in rar:
                err("loot: %s: rarity %r is not one of rarities" % (w, e.get("rarity")))
            if not e.get("first") and not (isinstance(e.get("chance"), float) and 0.0 < e["chance"] <= 1.0):
                err("loot: %s: needs a chance (a fraction) or first: true" % w)
            if set(e) - {"id", "one_of", "rarity", "chance", "first", "n"}:
                err("loot: %s: unknown keys %s" % (w, sorted(set(e) - {"id", "one_of", "rarity", "chance", "first", "n"})))
        if not (t.get("pools") or t.get("signature") or t.get("entries")):
            err("loot: %s drops nothing" % at)
    for fid, f in foes["wild"].items():
        if fid not in lt.get("tables", {}) and not f.get("drop"):
            err("loot: wild foe %s has no table and no drop" % fid)
    for wid, w in lt.get("weapons", {}).items():
        if wid not in all_items:
            err("loot: weapons.%s is not an item" % wid)
        if w.get("rarity") not in rar:
            err("loot: weapons.%s: rarity %r is not one of rarities" % (wid, w.get("rarity")))
        elif w["rarity"] != art.get("icons", {}).get(wid, {}).get("rarity", w["rarity"]):
            err("loot: weapons.%s is %s, art.json says %s" % (wid, w["rarity"], art["icons"][wid]["rarity"]))
        if w["rarity"] in ("uncommon", "rare", "legendary") and "a" not in w:
            err("loot: weapons.%s: an %s weapon needs its colour a" % (wid, w["rarity"]))
        if w["rarity"] == "legendary" and not all(k in w for k in ("b", "c", "glow")):
            err("loot: weapons.%s: a legendary weapon needs a, b, c and glow" % wid)


def report(*counts):
    for b in bad:
        print("FAIL: " + b)
    if bad:
        print("%d problem(s) in game/data" % len(bad))
        return 1
    print("ok: game/data is consistent (%d items, %d recipes, %d foes, %d quests)" % counts)
    return 0


if __name__ == "__main__":
    sys.exit(main())
