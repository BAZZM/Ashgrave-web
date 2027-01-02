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
FILES = ["items", "crafting", "skills", "foes", "quests", "quests_core", "quests_act1", "quests_act2", "quests_side", "quests_cast", "quests_toff", "quests_strid", "quests_salt", "quests_brim", "quests_cove", "quests_edge", "quests_nab", "quests_high", "quests_road", "quests_odd", "quests_city", "quests_butts", "quests_sea", "quests_neil", "quests_elf", "quests_harry", "quests_feud", "rig", "art", "cutscenes", "loot", "groups", "dungeons", "neil", "boss_acts", "mac", "harry", "bouts", "bonsai", "faces", "scroll", "homecoming", "famous", "hunts", "finds"]
# Act 3 (docs/story/ACT3_PLAN.md): its quest file is read when it is there (the game runs without it), and until it is,
# the Act 3 ids of quests.json `main` point at nothing yet.
ACT3 = "quests_act3"
ACT3_MAIN = {"a2_bell", "a3_taken", "a3_raid", "a3_glass", "a3_rite", "a3_ledger", "a3_sluice", "a3_court", "a3_after"}
RIG_SLOTS = {"weapon", "offhand", "shield", "helm", "mantle", "back", "cloak", "coal", "belt", "focus"}  # rig_looks.gd CINDER_AT
RIG_NPCS = ["gaz_npc", "elder", "alchemist", "fisher", "ranger", "nan", "oswin", "villager0", "villager1", "villager2", "smith", "store", "task",
            "hobb", "ketch", "dunn", "tyler", "kayleigh", "daz",
            "hetty", "maryjane", "butterfield", "wesley", "missus", "prior", "agnes", "kyle", "titus", "nell", "baz", "scrawl", "nipper", "shipton", "shep", "jenny", "tup", "currer", "ellis", "acton", "branwell", "cath",
            "tick", "dot", "bob", "joss",
            "ada", "sensei", "winnie", "gideon", "enoch", "pegg", "silas", "ottoline", "eddie", "tupp", "harry", "sumi", "inkpen", "bran", "olive", "horace", "mordant", "bywater"]
STEP_KINDS = {"talk", "bring", "kill", "reach", "choose", "find", "win", "clear", "open", "lamps", "escort", "race", "sea", "neil", "elf", "feat", "feud"}
# The chests a step `open` may name: the caches on the high places (land.gd HEIGHTS).
CACHES = {"prove_cache", "delf_cache", "canopy_cache", "mire_cache", "crown_cache", "cinder_cache", "brim_eagle_chest", "brim_needle_chest"}
STATS = {"max_hp", "speed", "idle_gap", "winded_time", "stagger_time", "break_time", "break_max", "break_per_parry"}
READS = {"parry", "dodge", "block", "cut"}
ROLES = ("striker", "archer", "healer", "hexer", "captain")  # docs/GROUP_FIGHTS.md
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
                  and (len(a) == 3 or (isinstance(a[3], str) and set(a[3]) <= set("hfs"))))
            if not ok:
                err("foes: %s[%d]: bad attack %r (want [L|R|O|T, windup, damage multiple, optional flags of h, f and s])" % (where, i, a))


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
    quest_files = [f for f in FILES if f.startswith("quests_")]
    if (DATA / (ACT3 + ".json")).exists():
        quest_files = quest_files + [ACT3]
        try:
            d[ACT3] = json.loads((DATA / (ACT3 + ".json")).read_text())
            d[ACT3].pop("$float", None)
            walk(d[ACT3], "", ACT3)
            if not isinstance(d[ACT3].get("quests"), dict):
                err("%s.json: no table \"quests\"" % ACT3)
        except (OSError, ValueError) as e:
            err("%s.json: %s" % (ACT3, e))
    for p in sorted(DATA.glob("*.json")):
        if p.stem not in FILES and p.stem not in (ACT3, "waystone"):  # waystone.json is a mesh (tools/waystone/build.py)
            err("%s: not a file tools/content_lint.py knows; add it to FILES" % p.name)
    if bad:
        return report()
    # Neil the Seal (neil.gd) puts his own row and table in with these when he is met; his body is neil_figure.gd, not the rig's.
    # He has no place of his own, so the check of places is given one.
    d["foes"]["quest"]["neil"] = dict(d["neil"]["foe"], place=next(iter(d["foes"]["quest"].values()))["place"])
    d["loot"]["tables"]["neil"] = d["neil"]["table"]
    # And so does Mac (mac.gd), who drops nothing, since nobody beats him.
    d["foes"]["quest"]["mac"] = dict(d["mac"]["foe"], place=next(iter(d["foes"]["quest"].values()))["place"])
    d["loot"]["tables"]["mac"] = d["neil"]["table"]

    # The tally's pictures (tools/tally_faces.py): the ones named are there. A foe with none is only drawn as a mask.
    for f in d["faces"]["faces"]:
        if not (DATA.parent.parent / "art" / ("face_%s.webp" % f)).is_file():
            err("faces: no art/face_%s.webp (python3 tools/tally_faces.py %s)" % (f, f))

    # The scroll's page of lands (world_hud_lands.gd): each line has its land's picture, each rumour its hall.
    for b in d["scroll"]["lands"]:
        if not (DATA.parent.parent / "art" / ("land_%s.webp" % b)).is_file():
            err("scroll: no art/land_%s.webp (python3 tools/land_pictures.py %s)" % (b, b))
    for hid in d["scroll"]["halls"]:
        if hid not in d["dungeons"]["halls"]:
            err("scroll: a rumour of a hall that is not there: %s" % hid)

    outfits = json.loads((DATA.parent.parent / "models" / "mod_manifest.json").read_text())["outfits"]
    if set(d["homecoming"]["people"]) != set(d["homecoming"]["banners"]):
        err("homecoming: every land has somebody and a banner, or neither")
    for b, p in d["homecoming"]["people"].items():
        if "npc_home_" + b not in outfits:
            err("homecoming: no outfit npc_home_%s in models/mod_manifest.json (tools/tailor_import.py TOWN)" % b)
        for m in p["gift"]:
            if m not in d["crafting"]["materials"]:
                err("homecoming: %s brings %s, which is not a material" % (p["name"], m))
        for line in sum(p["say"], []):
            if len(line) > 185:
                err("homecoming: a line of %s is too long for the talk box" % p["name"])

    # The scroll's page of famous things (world_hud_famous.gd): each has its picture, a quest that is there, and words that fit.
    famed = {q for f in FILES if f.startswith("quests") for q in (d[f].get("quests") or {})} | set((d.get(ACT3) or {}).get("quests") or {})
    for t in d["famous"]["things"]:
        pic = "face_" + t["face"] if "face" in t else t.get("pic", "famous_" + t["id"])
        if not (DATA.parent.parent / "art" / (pic + ".webp")).is_file():
            err("famous: no art/%s.webp" % pic)
        if t["quest"] not in famed and not (t["quest"] == "" and "seen" in t):
            err("famous: %s asks for a quest that is not there: %s" % (t["id"], t["quest"]))
        for k in ("rumour", "tale"):
            if len(t[k]) > 150:
                err("famous: the %s of %s is too long for its four rows" % (k, t["id"]))

    hunts(d)
    boss_acts(d["boss_acts"], [d["foes"], d["neil"]["foe"], d["quests_sea"].get("foe")])
    items, craft, skills, foes, quests = d["items"], d["crafting"], d["skills"], d["foes"], d["quests"]
    # The sea's own quest foe and her loot, which game/sea/sea.gd adds to these tables when the ship is stood up.
    foes["quest"].update(d["quests_sea"].get("foe", {}))
    d["loot"]["tables"].update(d["quests_sea"].get("loot", {}))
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
    # A dungeon hall's gear (docs/GEAR_EFFECTS.md): an effect the fight knows, a theme that is a hall, a door that asks
    # for real skills.
    tune = (DATA.parent / "scripts/combat_tune.gd").read_text()
    effects = re.findall(r"^\t(\w+) = \[", tune.split("const EFFECTS := {")[1].split("\n}")[0], re.M)
    halls = json.loads((DATA / "dungeons.json").read_text())["halls"]
    for iid, row in {**items["weapons"], **items["armour"]}.items():
        if row.get("effect", "") not in ("", *effects):
            err("items: %s has effect %r, not in Tune.EFFECTS" % (iid, row["effect"]))
        if row.get("theme", "") not in ("", "sumi", *halls):  # sumi: no hall's, Old Sumi's ring drops it
            err("items: %s has theme %r, not a hall of dungeons.json" % (iid, row["theme"]))
        if "theme" in row and "effect" not in row:
            err("items: %s has a theme and no effect" % iid)
    for hid, hall in halls.items():
        for sk in hall.get("needs", {}):
            if sk not in skills["skills"]:
                err("dungeons: %s needs %r, not a skill" % (hid, sk))
        for k, v in hall.get("drops", {}).items():
            if k not in ("foe", "elite", "chest", "clear", "second") or not (isinstance(v, (int, float)) and 0 <= v <= 1):
                err("dungeons: %s drops.%s: a chance from 0 to 1 for foe, elite, chest, clear or second" % (hid, k))
        if hall.get("strikes", "") not in ("", *items["element_colors"]):
            err("dungeons: %s strikes with %r, not an element" % (hid, hall["strikes"]))
    for group in ("wild", "quest"):
        for fid, row in foes[group].items():
            if row.get("strikes", "") not in ("", *items["element_colors"]):
                err("foes: %s strikes with %r, not an element" % (fid, row["strikes"]))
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
    for m, r in mats.items():  # game/scripts/making.gd
        if "meal" in r or "charm" in r:
            if not r.get("does") or not ("fights" in r or "day" in r or "once" in r):
                err("crafting: %s is a meal or a charm and says neither what it does nor for how long" % m)
            for k in r.get("boost", {}):
                if k not in ("dodge", "shield", "cut", "break", "window", "surge", "surge_rate", "mending", "steady"):
                    err("crafting: %s: making.gd knows no boost %r" % (m, k))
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
        if not ({"item", "mat", "tool", "flask", "oil", "whetstone"} & set(out)):
            err("%s: makes nothing (out needs item, mat, tool, flask, oil or whetstone)" % at)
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
    for kind, row in tower["top"].items():
        if kind not in ("guardian", "elite", "lesser") or not set(row) <= {"level", "hp", "dmg", "exec_share"}:
            err("foes: tower.top.%s: a tower kind, with level, hp, dmg and exec_share only" % kind)
    for kind in ("elite", "lesser"):
        row = tower[kind]
        if not (len(row["archetype"]) == len(row["names"]) and all(1 <= x <= n_arch for x in row["archetype"])):
            err("foes: tower.%s: archetype and names must be one per tier, archetypes from 1 to %d" % (kind, n_arch))
        if not (len(row["reads"]) == len(row["names"]) and all(set(x) <= READS for x in row["reads"])):
            err("foes: tower.%s: reads must be one list per tier, of %s" % (kind, ", ".join(sorted(READS))))
    if len(tower["lesser"]["styles"]) != len(tower["lesser"]["names"]):
        err("foes: tower.lesser: styles must be one per tier")
    for fid, f in foes["wild"].items():
        if not 1 <= f.get("arche", 0) <= n_arch:
            err("foes: wild %s: arche %r is not an archetype" % (fid, f.get("arche")))
        if "combos" in f:
            combos(f["combos"], "wild.%s.combos" % fid)
            combos(f.get("enraged", []), "wild.%s.enraged" % fid)
            if not f["combos"]:
                err("foes: wild %s has an empty combos" % fid)
        if not set(f.get("reads", [])) <= READS or (f.get("reads") and f["level"] < 16):
            err("foes: wild %s: reads are of %s, for foes of level 16 and up (docs/FOE_READS.md)" % (fid, ", ".join(sorted(READS))))
        if f.get("drop", "") not in ("", *mats):
            err("foes: wild %s drops %r, which is not a material" % (fid, f.get("drop")))
        if f.get("ranged", "") not in ("", *foes["ranged"]):
            err("foes: wild %s is ranged %r, which is not in ranged" % (fid, f.get("ranged")))
        if f.get("role", "") not in ("", *ROLES):
            err("foes: wild %s: role %r is not a group role (docs/GROUP_FIGHTS.md)" % (fid, f.get("role")))
    roaming(foes, mats, items, n_arch)
    quest_foes(foes, mats, d["loot"])
    for rid, r in foes["ranged"].items():
        combos(r.get("combos"), "ranged.%s.combos" % rid)
        combos(r.get("enraged"), "ranged.%s.enraged" % rid)

    all_quests = {}
    lore = set()
    for name in quest_files:
        for qid in d[name]["quests"]:
            if qid in all_quests:
                err("%s: quest %s is also in %s" % (name, qid, all_quests[qid]))
            all_quests[qid] = name
        lore |= set(d[name].get("lore", {}))
    npcs = {**quests["npcs"], **d["quests_road"].get("npcs", {}), **d["quests_sea"].get("npcs", {}), **d["quests_high"].get("npcs", {}), **d["quests_butts"].get("npcs", {}), **d["quests_harry"]["npcs"]}  # the last two come with the east's pack
    # The rumours of the heights (game/land/rumours.gd): told by someone there is, about someone up there, short enough for the scroll.
    # The Assizes' counts (docs/ASSIZES.md): every flag they add up must be a choice somebody can make.
    picks = {"%s=%s" % (qid, c[1]) for n in quest_files for qid, q in d[n]["quests"].items() for s in q.get("steps", []) for o in [s] + [a[1] for a in s.get("alt", [])] for c in o.get("choices", [])}
    for key, conds in d["quests_high"].get("record", {}).items():
        for c in conds:
            if not (c.startswith("quest:") and c[6:] in all_quests or c.startswith("flag:") and c[5:] in picks):
                err("quests_high: record %s: %s is no quest or choice" % (key, c))
    for c in set(re.findall(r'"!?flag:((?!harry|jam|gaz|heard)[a-z]+_?\w*=\w+)"', json.dumps({k: d["quests_high"][k] for k in ("quests", "idle")}))):
        if c not in picks:
            err("quests_high: flag %s is no choice" % c)
    for rid, r in d["quests_high"].get("rumours", {}).items():
        for who in r.get("by", []) or [None]:
            if who not in npcs:
                err("quests_high: rumour %s is told by %r, who is not an npc" % (rid, who))
        if r.get("who") not in d["quests_high"]["npcs"]:
            err("quests_high: rumour %s is about %r, who does not live up there" % (rid, r.get("who")))
        if len(r.get("say", "")) > 35 or len(r.get("more", "")) > 75 or not r.get("say") or not r.get("more") or not r.get("line"):
            err("quests_high: rumour %s wants a line, a say of at most 35 letters and a more of at most 75" % rid)
    for who in quests.get("npc_show", {}):
        if who not in npcs:
            err("quests: npc_show names %s, which is not in npcs" % who)
    for qid in quests["main"]:
        if qid not in all_quests and not (qid in ACT3_MAIN and ACT3 not in quest_files):
            err("quests: main has %s, which is not a quest" % qid)
    land_places = set(re.findall(r'^\t\{"id": "(\w+)"', (DATA.parent / "scripts" / "land.gd").read_text(), re.M))
    for name in quest_files:
        for qid, q in d[name]["quests"].items():
            at = "%s: %s" % (name, qid)
            if q.get("giver") not in npcs:
                err("%s: giver %r is not in quests.json npcs" % (at, q.get("giver")))
            reqs = q.get("requires", [])
            # A list inside the list is "any one of these" (quests.gd all()).
            for req in [c for r0 in ([reqs] if isinstance(reqs, str) else reqs) for c in (r0 if isinstance(r0, list) else [r0])]:
                if not isinstance(req, str):
                    err("%s: requires holds %r, which is not a condition" % (at, req))
                    continue
                r = req.lstrip("!")
                if r.startswith("quest:") and r[6:] not in all_quests:
                    err("%s: requires %s, which is not a quest" % (at, req))
            if not q.get("steps"):
                err("%s: no steps" % at)
            # A step's `alt` lays other fields over it for another past (quests.gd step()): each is checked as the step it makes.
            steps = []
            for i, s in enumerate(q.get("steps", [])):
                steps.append((i, s))
                for a in s.get("alt", []):
                    if not (isinstance(a, list) and len(a) == 2 and isinstance(a[1], dict) and a[1].get("text") and len(a[1].get("track", "")) in range(1, 35)):
                        err("%s step %d: alt wants [conditions, {fields}] with a text and a track of at most 34 letters: %r" % (at, i, a))
                    else:
                        steps.append((i, {**s, **a[1]}))
            for i, s in steps:
                st = "%s step %d" % (at, i)
                if s.get("do") not in STEP_KINDS:
                    err("%s: do %r is not one of %s" % (st, s.get("do"), sorted(STEP_KINDS)))
                hall = s.get("hall") if s.get("do") == "clear" else s.get("place", "")[5:] if s.get("place", "").startswith("hall_") else None
                if hall is not None and hall not in d["dungeons"]["halls"]:
                    err("%s: %r is not a hall" % (st, hall))
                elif s.get("do") == "clear":  # the player is told what the door asks for before the walk to it
                    for sk, lv in d["dungeons"]["halls"][hall].get("needs", {}).items():
                        if "%s %d" % (sk.capitalize(), lv) not in s.get("text", ""):
                            err("%s: does not say that the door asks for %s %d" % (st, sk.capitalize(), lv))
                if s.get("do") == "lamps" and not (type(s.get("n")) is int and 1 <= s["n"] <= 10):
                    err("%s: lamps wants n, a whole number from 1 to 10" % st)
                if s.get("do") == "elf" and not (type(s.get("n")) is int and s["n"] >= 1 and (s.get("way") in ("seed", "paid") or '["%s", "The ' % s.get("way") in (DATA.parent / "scripts" / "elflamps.gd").read_text())):
                    err("%s: elf wants n and way, a road of elflamps.gd WAYS, seed or paid" % st)
                if s.get("do") == "escort" and s.get("place") not in land_places:
                    err("%s: escort: place %r is not a place of land.gd" % (st, s.get("place")))
                if s.get("do") == "sea" and s.get("what") not in ("note", "griffins", "landed", "herring", "fed", "rings", "perched", "racks", "boarded", "tide", "knit"):
                    err("%s: sea: %r is not something game/sea/ says has happened" % (st, s.get("what")))
                if s.get("do") == "feud" and (s.get("what") not in ("clan", "stored", "walls", "raids", "held", "found", "gun", "wall", "home", "banner") or type(s.get("n")) is not int or s["n"] < 1):
                    err("%s: feud wants n and what, one of the counts feud.gd keeps" % st)
                if s.get("do") == "race" and s.get("rival") not in ("dot", "bob", "joss", "long_dot", "long_bob", "long_joss"):
                    err("%s: race: rival %r is not one of dot, bob, joss" % (st, s.get("rival")))
                if s.get("do") == "open" and s.get("chest") not in CACHES:
                    err("%s: chest %r is not a cache on a high place" % (st, s.get("chest")))
                if s.get("do") == "reach" and name == "quests_high" and s.get("place") not in land_places:
                    err("%s: reach: place %r is not a place of land.gd" % (st, s.get("place")))
                if "to" in s and s["to"] not in npcs:
                    err("%s: to %r is not an npc" % (st, s["to"]))
                for pair in s.get("to_if", []):
                    if not (isinstance(pair, list) and len(pair) == 2 and pair[1] in npcs):
                        err("%s: to_if wants [conditions, npc]: %r" % (st, pair))
                for m in s.get("mats", {}):
                    if m not in mats:
                        err("%s: %s is not a material" % (st, m))
                for f in s.get("foes", []):
                    if f not in foes["wild"] and f not in foes.get("quest", {}):
                        err("%s: %s is not a wild foe or a quest foe" % (st, f))
                for c in s.get("choices", []):
                    if not (isinstance(c, list) and len(c) in (2, 3) and all(isinstance(x, str) for x in c[:2])):
                        err("%s: a choice is [label, value] or [label, value, conditions]: %r" % (st, c))
                for k, pay in s.get("pay", {}).items():
                    if k not in [c[1] for c in s.get("choices", [])] or set(pay) - {"gold", "mats", "say"} or any(m not in mats for m in pay.get("mats", {})):
                        err("%s: pay is {choice's value: {gold, mats, say}}: %r" % (st, k))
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
    rig(d["rig"], items, foes, d["quests_sea"].get("foe", {}))
    art(d["art"], all_items, mats, cutscene_art(d["cutscenes"]))
    cutscenes(d["cutscenes"], all_quests, foes)
    loot(d["loot"], all_items, mats, d["art"], foes)
    groups(d["groups"], foes)
    dungeons(d["dungeons"], all_items, mats, foes)
    return report(len(all_items), len(craft["recipes"]), len(foes["wild"]) + n_arch, len(all_quests))


def rig(r, items, foes, sea):
    """rig.json: who wears what on the rigged figures (docs/CONTENT_DATA.md). Every item, foe and villager has an entry,
    and every piece named is one tools/make_gear.py writes."""
    import re
    src = (Path(__file__).resolve().parent / "make_gear.py").read_text()
    for extra in sorted((Path(__file__).resolve().parent).glob("gear_*.py")):  # make_gear.extra_pieces
        src += "\n" + extra.read_text()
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
        if isinstance(stem, list):  # one piece at every level: ["TSwornMaul"]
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
    want = list(foes["wild"]) + list(foes.get("roaming", {})) + [f.get("rig", k) for k, f in foes.get("quest", {}).items() if "as" not in f and k not in sea and k != "neil" and "figure" not in f] + ["%s%d" % (k, t) for k in ("guardian", "elite", "lesser") for t in range(1, 6)] + ["npc_" + n for n in RIG_NPCS]
    for key in want:
        if key not in r["figures"]:
            err("rig: figures has no row for %s" % key)
    kits = r.get("kits", {})

    def resolve(row):  # rig_looks.gd figure(): kits in order, then the row
        out, shape, parts = {}, {}, []
        for layer in [kits.get(k, {}) for k in row.get("kits", [])] + [row]:
            for k, v in layer.items():
                if k == "shape":
                    shape.update(v)
                elif k == "parts":
                    slots = {p[1] for p in v if isinstance(p, list) and len(p) > 1}
                    parts = [q for q in parts if q[1] not in slots] + list(v)
                elif k != "kits":
                    out[k] = v
        out["shape"], out["parts"] = shape, parts
        return out
    for name, kit in kits.items():
        if "kits" in kit:
            err("rig: kits.%s: a kit does not wear other kits" % name)
        for p in kit.get("parts", []):
            part(p, "kits." + name)
    for key, raw in r["figures"].items():
        for k in raw.get("kits", []):
            if k not in kits:
                err("rig: figures.%s wears kit %r, which kits does not have" % (key, k))
        row = resolve(raw)
        if key not in want:
            err("rig: figures.%s is nobody in the game" % key)
        if row.get("base") not in r["bases"]:
            err("rig: figures.%s: base %r is not one of bases" % (key, row.get("base")))
        for k in ("head", "bulk", "tall", "hunch", "arm", "clash"):
            if not isinstance(row.get(k), (int, float)):
                err("rig: figures.%s has no number %s" % (key, k))
        sh = row.get("shape", {})
        if not isinstance(sh, dict) or any(not (isinstance(v, (int, float)) or (isinstance(v, list) and len(v) == 3 and all(isinstance(x, (int, float)) for x in v))) for v in sh.values()):
            err("rig: figures.%s: shape maps a bone to a number or [x, y, z]" % key)
        if row.get("fire", "eye") not in ("eye", "accent", "none"):
            err("rig: figures.%s: fire is eye, accent or none" % key)
        for p in row.get("parts", []):
            part(p, "figures." + key)
        if key.startswith("npc_") and any(p[1] == "weapon" and p[0] not in ("WalkStaff", "Hammer", "Rod") for p in row.get("parts", [])):
            err("rig: figures.%s carries a weapon; the people of the vale carry tools only" % key)


HALL_ENTS = {"foe", "chest", "shrine", "stairs", "exit"}


def nums(v, n):
    return isinstance(v, list) and len(v) == n and all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in v)


def dweller(en, e, rooms, f, waits, all_mats):
    """One who lives in a hall (docs/DUNGEONS.md, "Dwellers"): what it says, asks and gives."""
    ask = e.get("ask", {})
    said = e.get("lines", []) + e.get("wait", []) + e.get("after", []) + [ask.get("say", "")] + [e[k] for k in ("early", "fail", "mercy", "idle", "again") if k in e]
    if not (e.get("lines") and e.get("wait") and e.get("after") and ask.get("say")):
        err("%s: a dweller wants lines, wait, after and ask.say" % en)
    for line in said:
        if len(line) > 90 or "\u2014" in line:
            err("%s: a line is 90 letters at most, with no long dash: %r" % (en, line))
    kind = ask.get("kind")
    if kind == "fact":
        facts = [x for x in ask.get("facts", []) if not x.startswith(("spared:", "paid:"))]
        if not ask.get("facts") or not 1 <= ask.get("count", 1) <= len(ask["facts"]):
            err("%s: a fact ask wants facts, and a count no larger than their number" % en)
        waits.append((en, {"opens_on": facts}))
    elif kind == "quiet":
        if ask.get("room") not in rooms:
            err("%s: ask.room %r is not on the floor" % (en, ask.get("room")))
    elif kind == "unhurt":
        if "foe" in ask and ask["foe"] not in [x.get("id") for x in f.get("ents", []) if x.get("type") == "foe"]:
            err("%s: ask.foe %r is not a foe of the floor" % (en, ask["foe"]))
    else:
        err("%s: ask.kind is fact, unhurt or quiet, not %r" % (en, kind))
    for m in e.get("reward", {}).get("mats", {}):
        if m not in all_mats:
            err("%s: %s is not a material" % (en, m))
    made = e.get("reward", {}).get("forge")
    if made is not None and not (isinstance(made.get("seed"), int) and isinstance(made.get("level"), int)):
        err("%s: reward.forge wants a seed and a level" % en)


def dungeons(dn, all_items, mats, foes):
    """dungeons.json (docs/DUNGEONS.md, "Technical contract"): every id a hall names is there (rooms of links, entities
    and pieces, foes, items, piece scripts, room laws, the facts doors wait on), and every room can be walked to."""
    scripts = DATA.parent / "scripts"
    law_src = (scripts / "duel_laws.gd").read_text()
    laws = set(re.findall(r'^\t"(\w+)": \[', law_src[law_src.index("const LAWS"):], re.M))
    places = set(re.findall(r'"id": "(\w+)"', (scripts / "overworld_places.gd").read_text()))
    # The halls are a pack of their own (tools/build.py HALL_FILES): a core script that preloads one breaks the start of the game.
    for f in sorted(scripts.glob("*.gd")):
        if not f.name.startswith("dungeon") or f.name.startswith("dungeon_gate"):
            for m in re.finditer(r'preload\("res://(scripts/(?:dungeon|duel_laws)[^"]*|scenes/hall\.tscn)"', f.read_text()):
                if f.name != "duel_laws.gd" and not m.group(1).startswith("scripts/dungeon_gate"):
                    err("%s preloads %s, which is in the halls' pack: load() it once Run.halls_here()" % (f.name, m.group(1)))
    # The Lantern House too (LANTERN_FILES): only its own scripts may preload each other.
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from build import LANTERN_FILES
    house = set(LANTERN_FILES)
    for f in sorted(scripts.glob("*.gd")):
        if "scripts/" + f.name not in house:
            for m in re.finditer(r'preload\("res://([^"]+)"', f.read_text()):
                if m.group(1) in house:
                    err("%s preloads %s, which is in the Lantern House's pack: load() it behind lantern_gate.gd's door" % (f.name, m.group(1)))
    for kind in dn.get("lessons", {}):
        if kind != "weights" and not (scripts / ("dungeon_piece_%s.gd" % kind)).exists():
            err("dungeons: lessons: no piece is called %s" % kind)
    # The halls walk as the land walks: dungeon.gd has its own copy of the numbers.
    land, hall = ({k: float(v) for k, v in re.findall(r"^const (\w+) := ([\d.]+)$", (scripts / f).read_text(), re.M)} for f in ("overworld_hero.gd", "dungeon.gd"))
    for mine, theirs in (("SPEED", "WALK_SPEED"), ("RUN_SPEED",) * 2, ("RUN_STICK",) * 2, ("RUN_BUILD",) * 2, ("RUN_EASE",) * 2, ("ACCEL_UP",) * 2, ("ACCEL_DOWN",) * 2,
                         ("TURN_WALK",) * 2, ("TURN_RUN",) * 2, ("JUMP_STAND",) * 2, ("JUMP_RUN",) * 2, ("GRAVITY", "JUMP_GRAVITY")):
        if hall.get(mine) != land.get(theirs):
            err("dungeon.gd %s is %s, the land's %s (overworld_hero.gd) is %s: a hall moves as the land does" % (mine, hall.get(mine), theirs, land.get(theirs)))
    for hid, h in dn.get("halls", {}).items():
        if "leads" in h and h["leads"].get("to") not in dn["halls"]:
            err("dungeons: %s leads to %r, which is not a hall" % (hid, h["leads"].get("to")))
        at = "dungeons: %s" % hid
        for k in ("name", "floors"):
            if not h.get(k):
                err("%s has no %s" % (at, k))
        gate = h.get("entrance", {})
        if gate and not (nums(gate.get("at"), 2) or "place" in gate):
            err("%s: entrance wants at [x, z] or a place" % at)
        if gate.get("place", "") not in ("", gate.get("needs_place"), *places):  # needs_place: it may come with another build of the land
            err("%s: entrance place %r is not one of overworld_places.gd" % (at, gate["place"]))
        gift = h.get("reward", {})
        if gift.get("item", "") not in ("", *all_items):
            err("%s: reward item %r is not an item" % (at, gift["item"]))
        # Rows of the record, facts and `gone` are kept by id alone, so an id is used once in a whole hall.
        for law in h.get("return", []):
            if law not in laws:
                err("%s: return law %r is not in duel_laws.gd LAWS" % (at, law))
        rooms_all, ids_all, facts, waits, exits = set(), set(), set(), [], 0
        for n, f in enumerate(h.get("floors", []), 1):
            fl = "%s floor %d" % (at, n)
            rooms = {}
            for r in f.get("rooms", []):
                if r.get("id") in rooms_all:
                    err("%s: room %s is there twice (an id is used once in a hall)" % (fl, r["id"]))
                rooms[r.get("id")] = r
                rooms_all.add(r.get("id"))
                facts.add("room:%s" % r.get("id"))
                if not nums(r.get("rect"), 4):
                    err("%s: room %s: rect is [centre x, centre z, width, depth]" % (fl, r.get("id")))
                if r.get("floor") is False and not r.get("strips") and f.get("start", {}).get("room") == r.get("id"):
                    err("%s: room %s has no floor to start on" % (fl, r.get("id")))
                for s in r.get("strips", []):
                    if not nums(s.get("rect"), 4):
                        err("%s: room %s: a strip's rect is [centre x, centre z, width, depth]" % (fl, r.get("id")))
                for law in r.get("laws", []):
                    name = law.get("law") if isinstance(law, dict) else law
                    if name not in laws:
                        err("%s: room %s: law %r is not in duel_laws.gd LAWS" % (fl, r.get("id"), name))
            if sum(len(r["lamps"]) if "lamps" in r else int(r.get("floor") is not False) for r in rooms.values()) > 8:
                err("%s: more than 8 lamps, counting one for a room that names none (the renderer's limit on one object)" % fl)
            start = f.get("start", {})
            if start.get("room") not in rooms:
                err("%s: start room %r is not on the floor" % (fl, start.get("room")))
            ways = []
            for l in f.get("links", []):
                lk = "%s: link %s" % (fl, l.get("id"))
                if l.get("id") in ids_all:
                    err("%s: the id is used twice" % lk)
                ids_all.add(l.get("id"))
                for end in ("a", "b"):
                    if l.get(end) not in rooms:
                        err("%s: %s %r is not a room of the floor" % (lk, end, l.get(end)))
                if l.get("kind", "way") not in ("way", "fall"):
                    err("%s: kind is way or fall" % lk)
                ways.append((l.get("a"), l.get("b")))
                if l.get("kind") == "fall":
                    if not nums(l.get("at"), 2):
                        err("%s: a fall wants at [x, z], a point past the edge" % lk)
                else:
                    ways.append((l.get("b"), l.get("a")))
                    for p in l.get("floors", [l]):
                        if "rect" in p and not nums(p["rect"], 4):
                            err("%s: rect is [centre x, centre z, width, depth]" % lk)
                    if "door" in l:
                        facts.add("door:%s" % l.get("id"))
                        waits.append((lk, l["door"]))
                        if "rect" not in l and not l.get("floors"):
                            err("%s: a door needs the link's rect or floors" % lk)
            seen, todo = set(), [start.get("room")]
            while todo:
                r = todo.pop()
                if r not in seen:
                    seen.add(r)
                    todo += [b for a, b in ways if a == r]
            for r in rooms:
                if r not in seen:
                    err("%s: no link leads to room %s" % (fl, r))
            onward = 0
            for e in f.get("ents", []) + f.get("pieces", []):
                en = "%s: %s" % (fl, e.get("id"))
                if not e.get("id") or e["id"] in ids_all:
                    err("%s: no id, or one used twice" % en)
                ids_all.add(e.get("id"))
                if e.get("room") not in rooms:
                    err("%s: room %r is not on the floor" % (en, e.get("room")))
                elif nums(e.get("pos", [0, 0]), 2):
                    rc = rooms[e["room"]].get("rect", [0, 0, 0, 0])
                    if abs(e.get("pos", [0, 0])[0]) > rc[2] / 2 or abs(e.get("pos", [0, 0])[1]) > rc[3] / 2:
                        err("%s: pos is outside its room (it is counted from the room's centre)" % en)
                else:
                    err("%s: pos is [x, z] from the room's centre" % en)
                waits.append((en, e))
                if e in f.get("pieces", []):
                    facts.add("piece:%s" % e.get("id"))
                    if "wants" in e and not isinstance((e["wants"] or {}).get("type") if isinstance(e["wants"], dict) else None, str):
                        err("%s: wants names the type of the piece this one stands in for" % en)
                    if not (scripts / ("dungeon_piece_%s.gd" % e.get("type"))).exists():
                        err("%s: no script game/scripts/dungeon_piece_%s.gd" % (en, e.get("type")))
                    if e.get("type") == "dweller":
                        dweller(en, e, rooms, f, waits, all_mats=mats)
                    continue
                t = e.get("type")
                if t not in HALL_ENTS:
                    err("%s: type %r is not one of %s" % (en, t, sorted(HALL_ENTS)))
                if t == "foe":
                    facts.add("foe:%s" % e.get("id"))
                    if e.get("kind") not in foes["wild"] and e.get("kind") not in foes.get("quest", {}):
                        err("%s: kind %r is not a wild foe or a quest foe" % (en, e.get("kind")))
                    if e.get("rank", "lesser") not in ("lesser", "elite", "guardian"):
                        err("%s: rank is lesser, elite or guardian" % en)
                elif t == "chest":
                    facts.add("chest:%s" % e.get("id"))
                    if e.get("item", "") not in ("", *all_items):
                        err("%s: item %r is not an item" % (en, e["item"]))
                    for m in e.get("mats", {}):
                        if m not in mats:
                            err("%s: %s is not a material" % (en, m))
                elif t == "stairs":
                    onward += 1
                    if not (isinstance(e.get("to"), int) and 1 <= e["to"] <= len(h["floors"])):
                        err("%s: stairs lead to floor %r, which is not there" % (en, e.get("to")))
                elif t == "exit":
                    onward += 1
                    exits += e.get("clear", True)
            if n == 1 and not any(e.get("type") == "exit" and not e.get("clear", True) for e in f.get("ents", [])):
                err("%s: no way back out (an exit with \"clear\": false)" % fl)
            if not onward:
                err("%s: no stairs and no exit" % fl)
        if not exits:
            err("%s: no exit that clears the hall" % at)
        # A fact with one of the core's names must have its source; any other name is one a piece makes up.
        for where, d in waits:
            if "count" in d and not 1 <= d["count"] <= len(d.get("opens_on", [])):
                err("%s: count is from 1 to the length of opens_on" % where)
            for fact in d.get("opens_on", []) + d.get("needs", []):
                if not isinstance(fact, str) or (fact.split(":")[0] in ("piece", "foe", "chest", "room", "door") and fact not in facts):
                    err("%s: opens_on or needs %r, which nothing in the hall turns on" % (where, fact))


# The effect shapes game/scripts/fx.gd draws (tools/fx_prep.py makes them); no data row names them.
FX_ART = {"fx_hit_slash", "fx_heavy_slash", "fx_blood", "fx_parry", "fx_ember_bolt"}


def art(a, all_items, mats, extra=frozenset()):
    """art.json: every item, material and the flask has an icon row; a row's icon is an icon_ id and its rarity one of
    `rarities`; every file in game/art/ is a .webp that some row, a rarity frame, the logo or FX_ART names."""
    rar = a.get("rarities", [])
    if rar != ["common", "uncommon", "rare", "legendary"]:
        err("art: rarities must be common, uncommon, rare, legendary (one frame_<rarity> each)")
    icons = a.get("icons", {})
    keys = set(all_items) | set(mats) | {"flask", "whetstone", "axe1", "axe2", "pick1", "pick2"}  # the tools by tier
    for k in sorted(keys - set(icons)):
        err("art: icons has no row for %s (every item, material, tool and \"flask\" needs one)" % k)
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
    known = {r["icon"] for r in icons.values() if isinstance(r, dict) and "icon" in r} | {"frame_" + r for r in rar} | {"ui_logo", "ui_title_backdrop"} | FX_ART | set(extra)
    art_dir = DATA.parent / "art"
    for f in sorted(art_dir.iterdir()) if art_dir.is_dir() else []:
        if f.suffix != ".webp":
            err("art: game/art/%s: only .webp files from tools/art_prep.py go there" % f.name)
        elif f.stem not in known:
            err("art: game/art/%s: no row of art.json, frame or logo names it (a typo in the id?)" % f.name)
SFX = Path(__file__).resolve().parent.parent / "game" / "audio" / "sfx"
MUSIC = Path(__file__).resolve().parent.parent / "audio" / "music"


def cutscene_art(c):
    """The picture ids cutscenes.json names (stills, the card, portraits): what may sit in game/art/ or art/ for it."""
    ids = {sh.get("image") for sq in c.get("sequences", {}).values() for sh in sq.get("shots", [])}
    cards = c.get("cards", {})
    ids |= {cards.get("card")} | {r.get("portrait") for r in cards.get("bosses", {}).values()}
    return {i for i in ids if isinstance(i, str)}


def cutscenes(c, all_quests, foes):
    """cutscenes.json: shots are well formed (image, seconds, drift points, caption lines of at most 160 characters,
    a sound that is a game/audio/sfx file); hooks name a sequence and an event the game sends; cards name a boss the game
    shows or one the brief has; every picture named is a file in game/art/ (the pack) or art/ (the site root)."""
    root = DATA.parent.parent
    sfx = {f.stem.rsplit("_", 1)[0] if f.stem.rsplit("_", 1)[-1].isdigit() else f.stem for f in SFX.glob("*.ogg")}
    seqs = c.get("sequences", {})
    for sid, sq in seqs.items():
        if not isinstance(sq.get("title"), str):
            err("cutscenes: %s has no title" % sid)
        if sq.get("sting") and not (MUSIC / (sq["sting"] + ".ogg")).exists():
            err("cutscenes: %s: sting %r is not in audio/music/" % (sid, sq["sting"]))
        shots = sq.get("shots", [])
        if not shots:
            err("cutscenes: %s has no shots" % sid)
        for n, sh in enumerate(shots):
            w = "cutscenes: %s shot %d" % (sid, n)
            if set(sh) - {"image", "seconds", "drift", "sound", "lines"}:
                err("%s: unknown keys %s" % (w, sorted(set(sh) - {"image", "seconds", "drift", "sound", "lines"})))
            if not (isinstance(sh.get("seconds"), (int, float)) and 1.5 <= sh["seconds"] <= 20):
                err("%s: seconds must be 1.5 to 20" % w)
            for k in ("from", "to"):
                pt = sh.get("drift", {}).get(k)
                if not (isinstance(pt, list) and len(pt) == 3 and 0 <= pt[0] <= 1 and 0 <= pt[1] <= 1 and 1 <= pt[2] <= 1.6):
                    err("%s: drift.%s must be [x 0-1, y 0-1, zoom 1-1.6]" % (w, k))
            if sh.get("sound") and sh["sound"] not in sfx:
                err("%s: sound %r is not in game/audio/sfx/" % (w, sh["sound"]))
            for ln in sh.get("lines", []):
                if not (isinstance(ln, dict) and isinstance(ln.get("say"), str) and set(ln) <= {"who", "say"}):
                    err("%s: a line is {\"who\": optional, \"say\": text}" % w)
                elif len(ln["say"]) > 160:
                    err("%s: line over 160 characters: %s..." % (w, ln["say"][:40]))
    for key, sid in c.get("hooks", {}).items():
        if sid not in seqs:
            err("cutscenes: hook %s names no sequence %r" % (key, sid))
        kind, _, rest = key.partition(":")
        if kind == "step" and rest.rsplit(":", 1)[0] not in all_quests:
            err("cutscenes: hook %s: no such quest" % key)
        elif kind not in ("new_game", "step", "before", "beat", "ending") or (kind == "ending" and rest not in ("finish", "spare", "throne", "flood")):
            err("cutscenes: hook %s is not an event the game sends (new_game, step:, before:, beat:, ending:finish|spare|throne|flood)" % key)
    names = {a["name"] for a in foes["tower"]["archetypes"]} | {foes["tower"]["usurper"]["name"]}
    bosses = c.get("cards", {}).get("bosses", {})
    for n in sorted(names - set(bosses)):
        err("cutscenes: cards.bosses has no row for the guardian %s" % n)
    for n, r in bosses.items():
        if set(r) != {"id", "portrait", "name", "title"}:
            err("cutscenes: cards.bosses.%s must have id, portrait, name, title" % n)
    for i in sorted(cutscene_art(c)):
        if not ((root / "game" / "art" / (i + ".webp")).exists() or (root / "art" / (i + ".webp")).exists()):
            err("cutscenes: picture %s is in neither game/art/ nor art/ (tools/cut_prep.py)" % i)
def quest_foes(foes, mats, lt):
    """foes.json `quest` (the foes a quest stands at a place, quest_foes.gd): a place of land.gd, `when` conditions, its
    own numbers and attacks (or `as`, a roaming boss), a loot table under its key, a `ranged` kind that exists."""
    import re
    src = (Path(__file__).resolve().parent.parent / "game" / "scripts" / "land.gd").read_text()
    places = set(re.findall(r'^\t\{"id": "(\w+)"', src, re.M))
    stats = set(re.findall(r'^@export var (\w+)', (Path(__file__).resolve().parent.parent / "game" / "scripts" / "enemy_def.gd").read_text(), re.M))
    for qid, f in foes.get("quest", {}).items():
        at = "foes: quest %s" % qid
        if f.get("place") not in places:
            err("%s: place %r is not a place of land.gd" % (at, f.get("place")))
        w = f.get("when")
        if not (isinstance(w, list) and w and all(isinstance(c, str) for c in w)):
            err("%s: when is a list of conditions" % at)
        if not isinstance(f.get("level"), int) or not isinstance(f.get("count"), int):
            err("%s needs whole level and count" % at)
        if f.get("after", "") not in ("", *foes["quest"]):
            err("%s: after %r is not a quest foe" % (at, f.get("after")))
        if qid not in lt.get("tables", {}):
            err("%s has no table in loot.json (its win is rolled on the table of its own key)" % at)
        if "as" in f:
            if f["as"] not in foes.get("roaming", {}):
                err("%s: as %r is not a roaming boss" % (at, f["as"]))
            continue
        if "like" in f:
            if f["like"] not in foes["wild"]:
                err("%s: like %r is not a wild foe" % (at, f["like"]))
            if not isinstance(f.get("name"), str):
                err("%s has no name" % at)
            continue
        for k in ("name", "style"):
            if not isinstance(f.get(k), str):
                err("%s has no %s" % (at, k))
        for k in ("max_hp", "damage", "scale"):
            if not isinstance(f.get(k), (int, float)):
                err("%s has no number %s" % (at, k))
        if f.get("kind", "wild") not in ("wild", "guardian"):
            err("%s: kind is wild or guardian" % at)
        for k in f.get("stats", {}):
            if k not in stats:
                err("%s.stats.%s is not a stat of enemy_def.gd" % (at, k))
        if f.get("drop", "") not in ("", *mats):
            err("%s drops %r, which is not a material" % (at, f.get("drop")))
        if f.get("ranged", "") not in ("", *foes["ranged"]):
            err("%s is ranged %r, which is not in ranged" % (at, f.get("ranged")))
        if not f.get("combos"):
            err("%s has no combos" % at)
        combos(f.get("combos"), "quest.%s.combos" % qid)
        combos(f.get("enraged", []), "quest.%s.enraged" % qid)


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


# What a play's step may ask of each role (duel_roles.gd _start).
PLAY_DO = {"striker": {"combo", "blow"}, "archer": {"shot"}, "healer": {"mend", "shot"}, "hexer": {"bind", "mire", "veil", "shot"}, "captain": {"combo", "blow"}}


def boss_acts(acts, foes):
    """docs/BOSS_ACTS.md: each row is under a real boss's name, its act is one boss_acts.gd knows, and every line it says is there."""
    names = set()
    def gather(v):
        if isinstance(v, dict):
            if isinstance(v.get("name"), str):
                names.add(v["name"])
            for x in v.values():
                gather(x)
        elif isinstance(v, list):
            for x in v:
                gather(x)
    gather(foes)
    code = (DATA.parent / "scripts" / "boss_acts.gd").read_text()
    for who, r in acts.items():
        if who not in names:
            err("boss_acts.json: no foe is called %s" % who)
        if "_ask_%s(" % r.get("act") not in code and "_rule_%s(" % r.get("act") not in code:
            err("boss_acts.json: %s: boss_acts.gd has no act %s" % (who, r.get("act")))
        for k, v in r.get("say", {}).items():
            if not (isinstance(v, str) and v or isinstance(v, list) and v and all(isinstance(x, str) and x for x in v)):
                err("boss_acts.json: %s: say.%s is not a line or a list of lines" % (who, k))


def groups(gr, foes):
    """groups.json (docs/CONTENT_DATA.md, "Group fights"): plays whose steps the roles can do, and parties of foes that exist."""
    for pid, p in gr.get("plays", {}).items():
        at = "groups: plays.%s" % pid
        for k in ("needs", "level", "weight", "steps"):
            if k not in p:
                err("%s has no %s" % (at, k))
        steps = p.get("steps", [])
        if sorted(s.get("who", "") for s in steps) != sorted(p.get("needs", [])) or not steps:
            err("%s: needs must list the role of each step" % at)
        for i, s in enumerate(steps):
            w = "%s.steps[%d]" % (at, i)
            if s.get("do") not in PLAY_DO.get(s.get("who"), ()):
                err("%s: a %s cannot do %r" % (w, s.get("who"), s.get("do")))
            if i and s.get("after") not in ("prev", "start"):
                err("%s: after is prev or start" % w)
            if not isinstance(s.get("gap", 0.0), (int, float)) or s.get("gap", 0.0) < 0:
                err("%s: gap is seconds, 0 or more" % w)
            if s.get("dir", "sealed") != "sealed" or ("dir" in s and not any(t.get("do") == "bind" for t in steps[:i])):
                err("%s: dir is sealed, after a bind" % w)
            if set(s) - {"who", "do", "after", "gap", "dir", "long"}:
                err("%s: unknown keys %s" % (w, sorted(set(s) - {"who", "do", "after", "gap", "dir", "long"})))
    parties = gr.get("parties", {})
    land = (DATA.parent / "scripts" / "land.gd").read_text()
    at_home = {}  # region -> its foes in land.gd BIOMES
    for m in re.finditer(r'^\t"(\w+)": \{"name": .*"foe": "(\w+)".*\},$', land, re.M):
        at_home[m.group(1)] = {x for x in re.findall(r'"(?:foe|alt|aid)": "(\w+)"', m.group(0))}
    share = {}
    for i, row in enumerate(parties.get("land", [])):
        at = "groups: parties.land[%d]" % i
        if row.get("region") not in at_home:
            err("%s: region %r has no foes in land.gd" % (at, row.get("region")))
            continue
        for f in row.get("lead", []) + row.get("with", []):
            if f not in foes["wild"] or f not in at_home[row["region"]]:
                err("%s: %s is not a foe of %s (land.gd foe, alt or aid)" % (at, f, row["region"]))
        if not row.get("lead") or not 1 <= len(row.get("with", [])) <= 2:
            err("%s: needs a lead and one or two with it (a fight holds three)" % at)
        if not isinstance(row.get("hero"), int) or not 0.0 < row.get("chance", 0) <= 1.0:
            err("%s: needs hero (a combat level) and chance (a fraction)" % at)
        for f in row.get("lead", []):
            share[row["region"], f] = share.get((row["region"], f), 0.0) + row.get("chance", 0)
    for (region, f), c in share.items():
        if c > 1.0:
            err("groups: parties.land: the chances for %s in %s add up to %.2f" % (f, region, c))
    for region, who in at_home.items():
        if not any(r.get("region") == region for r in parties.get("land", [])):
            continue  # a region with no parties yet (the moor, from the Ilkley land)
        if not any(foes["wild"].get(f, {}).get("role") == "healer" for r in parties.get("land", []) if r.get("region") == region for f in r.get("with", [])):
            err("groups: no party of %s has a healer" % region)
    for i, row in enumerate(parties.get("sworn", [])):
        at = "groups: parties.sworn[%d]" % i
        for f in row.get("lead", []):
            if f not in at_home.get(row.get("region"), ()):
                err("%s: %s does not live in %s" % (at, f, row.get("region")))
        for f in row.get("with", []):
            if f not in foes["wild"]:
                err("%s: no such foe %s" % (at, f))
        if len(row.get("with", [])) != 2 or not isinstance(row.get("hero"), int) or row["hero"] < 25 or not 0.0 < row.get("chance", 0) <= 1.0:
            err("%s: needs two with it (the first is the captain), hero (25 or more) and chance (a fraction)" % at)
        for k in ("band", "captain", "cloth", "mon", "crest"):
            if not row.get(k):
                err("%s has no %s" % (at, k))
    for i, row in enumerate(parties.get("tower", [])):
        at = "groups: parties.tower[%d]" % i
        if row.get("tier") not in range(1, 6):
            err("%s: tier is 1 to 5" % at)
        for who, role in row.get("roles", {}).items():
            if role not in ROLES or not re.fullmatch(r"lesser[1-3]|elite", who):
                err("%s: %r: %r is not a tower foe and a role" % (at, who, role))


def report(*counts):
    for b in bad:
        print("FAIL: " + b)
    if bad:
        print("%d problem(s) in game/data" % len(bad))
        return 1
    print("ok: game/data is consistent (%d items, %d recipes, %d foes, %d quests)" % counts)
    return 0


def hunts(d):
    """The Tally Post (hunts.gd), the finds (finds.gd) and the skills' marks (skill_marks.gd); docs/HUNTS.md."""
    mats, wild, h = d["crafting"]["materials"], d["foes"]["wild"], d["hunts"]
    if len(h["marked"]) % 5:
        err("hunts: the marked go in fives (hunts.gd out_on)")
    last = 0
    for m in h["marked"]:
        if m["like"] not in wild:
            err("hunts: %s is like %r, which is no wild foe" % (m["id"], m["like"]))
        if not m["id"].startswith("mk_") or m["id"] in d["foes"]["quest"]:
            err("hunts: %s wants a name of its own that begins with mk_" % m["id"])
        if m["slay"] < last:
            err("hunts: %s asks for less Slaying than the one before it" % m["id"])
        last = m["slay"]
        if len(m["did"]) > 135:
            err("hunts: what %s did is too long for its three rows" % m["id"])
    for w in h["wants"]:
        for m in w["mats"]:
            if m not in mats:
                err("hunts: a prize of %s, which is not a material" % m)
    for skill in ("mining", "woodcutting", "fishing", "foraging"):
        for f in d["finds"][skill]:
            if "mat" in f and f["mat"] not in mats and f["mat"] != "gritstone":  # gritstone: finds.gd passes over it while it has no row
                err("finds: %s gives %s, which is not a material" % (f["id"], f["mat"]))
    marks = d["skills"]["marks"]
    if set(marks["skills"]) != set(d["skills"]["skills"]):
        err("skills: marks for each skill and no other")
    for k, row in marks["skills"].items():
        if len(row["at"]) != len(marks["at"]):
            err("skills: %s has %d marks for %d levels" % (k, len(row["at"]), len(marks["at"])))
        for m in row["at"]:
            if m[1] and m[1] not in marks["say"]:
                err("skills: the mark %r of %s is of no kind" % (m[0], k))


if __name__ == "__main__":
    sys.exit(main())
