#!/usr/bin/env python3
"""Check the content data files (game/data/*.json) without running the game.

    python3 tools/content_lint.py

Exit 1 with one line per problem: a file that is not JSON, a "$float" list that is not a list of keys, an id that
points at nothing (a recipe's material, a foe's drop, a quest's giver), a malformed attack. It does not replace
`node tools/check.js pin-content`, which compares what the game actually reads; it catches slips sooner.
The files and their conventions are described in docs/CONTENT_DATA.md.
"""
import json
import sys
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "game" / "data"
FILES = ["items", "crafting", "skills", "foes", "quests", "quests_core", "quests_act1", "quests_act2", "quests_side", "rig"]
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
    roaming(foes, mats, items, n_arch)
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
    want = list(foes["wild"]) + list(foes.get("roaming", {})) + ["%s%d" % (k, t) for k in ("guardian", "elite", "lesser") for t in range(1, 6)] + ["npc_" + n for n in RIG_NPCS]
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


def roaming(foes, mats, items, n_arch):
    """foes.json `roaming` (the rare roaming bosses, jamsheed.gd): archetype, combos, drop, spawn regions (biomes of
    land.gd), leap numbers, the drop table (ids that exist, or marked `new` for items not in the game yet) and barks."""
    import re
    src = (Path(__file__).resolve().parent.parent / "game" / "scripts" / "land.gd").read_text()
    biomes = set(re.findall(r'^\t"(\w+)": \{"name"', src, re.M))
    known = set(mats) | set(items["weapons"]) | set(items["armour"])
    for rid, f in foes.get("roaming", {}).items():
        at = "foes: roaming %s" % rid
        if not 1 <= f.get("arche", 0) <= n_arch:
            err("%s: arche %r is not an archetype" % (at, f.get("arche")))
        if f.get("drop", "") not in ("", *mats):
            err("%s drops %r, which is not a material" % (at, f.get("drop")))
        for k in ("name", "title", "style"):
            if not isinstance(f.get(k), str):
                err("%s has no %s" % (at, k))
        for k in ("hp", "dmg", "level", "scale", "damage", "gold"):
            if not isinstance(f.get(k), (int, float)):
                err("%s has no number %s" % (at, k))
        combos(f.get("combos"), "roaming.%s.combos" % rid)
        combos(f.get("enraged"), "roaming.%s.enraged" % rid)
        sp = f.get("spawn", {})
        for b in sp.get("regions", []):
            if b not in biomes:
                err("%s: spawn region %r is not a biome of land.gd" % (at, b))
        if not 0.0 <= sp.get("chance", -1) <= 1.0:
            err("%s: spawn.chance must be from 0 to 1" % at)
        for k in ("min_combat", "cooldown", "perch", "tree_near", "tree_far", "leave"):
            if not isinstance(sp.get(k), (int, float)):
                err("%s: spawn has no number %s" % (at, k))
        for k in ("warn", "radius", "arc", "slam_damage", "settle"):
            if not isinstance(f.get("leap", {}).get(k), (int, float)):
                err("%s: leap has no number %s" % (at, k))
        if f.get("leap", {}).get("warn", 0) < 1.0:
            err("%s: leap.warn under 1 s leaves no fair time to dodge" % at)
        for i, row in enumerate(f.get("drops", [])):
            ids = row.get("item") if isinstance(row.get("item"), list) else [row.get("item")]
            ch = row.get("chance")
            if not (ch == "first kill" or (isinstance(ch, (int, float)) and 0.0 <= ch <= 1.0)):
                err("%s: drops[%d].chance is a number from 0 to 1 or \"first kill\"" % (at, i))
            if row.get("rarity") not in ("common", "uncommon", "rare", "legendary"):
                err("%s: drops[%d].rarity %r" % (at, i, row.get("rarity")))
            for iid in ids:
                if iid not in known and not row.get("new") and not row.get("lore"):
                    err("%s: drops[%d]: %r is not an item or material (mark it new or lore)" % (at, i, iid))
        for k in ("intro", "leap", "death", "kills"):
            if not isinstance(f.get("barks", {}).get(k), str):
                err("%s: barks has no %s" % (at, k))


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
