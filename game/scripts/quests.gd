class_name Quests
extends RefCounted

## Quests as data. The tables are JSON files in game/data/, read through Content: quests_core.json (the five
## that shipped first), quests_act1.json (Act 1, from docs/story/ACT1.md), quests_act2.json (Act 2 part one,
## docs/story/ACT2.md), quests_act3.json (Act 3, docs/story/ACT3_PLAN.md; the game runs without the file),
## quests_side.json (side quests, docs/story/SIDE_QUESTS.md) and quests_cast.json (the
## new cast of the lore brief, docs/story/CAST.md) quests_toff.json (Toffley and Baht'at Moor, docs/TOFFLEY.md) quests_strid.json (the Strid Woods, docs/STRID.md) quests_salt.json (Saltcote, docs/SALTCOTE.md) quests_brim.json (Brimstone Rocks, docs/BRIMSTONE_CONTENT.md) quests_cove.json (Malhollow, docs/MALHOLLOW_CONTENT.md) quests_edge.json (Howarth Edge, docs/HOWARTH_CONTENT.md) quests_nab.json (The Three Nabs, docs/NABS_CONTENT.md) and quests_road.json (the walked-out: the main story's strand through the east, docs/story/ROAD_EAST.md); quests.json holds the
## NPC names, the main line, the villagers' small talk and `npc_show` (who stands in the world, by condition).
## The schema is docs/STORY_BIBLE.md section 9; what Act 3 added to it is listed in docs/story/ACT3_PLAN.md
## section 4 and above the functions here (opt, all, step_to, npc_shown). This file only runs them.
## A quest's save entry stays {step, count, done}.



static var NPCS: Dictionary = Content.dict("quests", "npcs")

const ACT_NAMES := {1: "The Thirty-First", 2: "Send No One", 3: "A Keeper", 4: "THE UNDER-HALLS"}  # 4 is no act: the dungeon halls' own quests

## Act 3's file. It is written by another lane and may be absent, empty or without some of its tables: read it
## only through opt(), which then gives an empty table and reports no error. (Static vars, not constants, and
## above QUESTS: pin-content holds this script's constants, and _build() below reads ACT3.)
static var ACT3 := "quests_act3"
## What an item reward pays when the heir already holds the item and a spare is of no use (`give`; OWNER_QUESTIONS (a)6).
static var OWNED_PAYS := 200

const ROAD := "quests_road"
const NEIL := "quests_neil"
## The east land's quest files, all in the east's pack (tools/build.py EAST_FILES): see road().
const EAST := ["quests_toff", "quests_strid", "quests_salt", "quests_brim", "quests_cove", "quests_edge", "quests_nab", ROAD, "quests_city", "quests_butts", "quests_harry", "quests_feud"]
const ELF := "quests_elf"
## Steps the save itself answers: they pass at once when it already says so.
const CHECKED := ["find", "win", "clear", "open", "race", "elf", "feat", "feud"]
static var QUESTS: Dictionary = _build()
static var _sorted: Array = []
## Bumped whenever quest state changes; the HUD rebuilds its cached journal and tracker text on it.
static var rev := 0
## Quests that advanced this session, latest first (the tracker shows these first).
static var recent: Array = []
## The main line: shown ahead of side quests when nothing has advanced yet (after a reload).
static var MAIN: Array = Content.list("quests", "main")
static var SMALL_TALK: Array = Content.list("quests", "small_talk")
static var NPC_SHOW: Dictionary = opt("quests", "npc_show")


static func _build() -> Dictionary:
	var merged := {}
	for f in ["quests_core", "quests_act1", "quests_act2", "quests_side", "quests_cast"]:
		merged.merge(Content.dict(f, "quests"))
	return merged


## The table KEY of data/NAME.json, or an empty one when the file or the table is not there (Content.dict
## reports an error for either, which is right for the files the game cannot run without).
static func opt(name: String, key: String) -> Dictionary:
	if not FileAccess.file_exists(Content.DIR + name + ".json"):
		return {}
	var v: Variant = Content.file(name).get(key)
	return v if v is Dictionary else {}


## Act 3's file is the largest of the quest files, and nothing of its quests or its idle lines is of use until the
## fourth relic is held (a2_letter asks for it, a3_taken for a2_letter). So they join QUESTS then, or at once on a save
## that already holds one of them or an ending: a phone has that much more room until late in the story. Its three small
## tables (lore, barks, endings) are kept from the start, without the rest of the file. `force`: the test robots.
## The file may be in the core pack or in the east's (tools/build.py EAST_FILES, should the core need its 15 KB): in the
## east's there is nothing of Act 3 until that pack is here, and false is the answer, to be asked again.
static var _a3_in := false
static var _a3_small := {}
static func act3(force := false) -> bool:
	if _a3_in:
		return true
	if not force and not _a3_near():
		return false
	if not _a3_there():
		return false
	_a3_in = true
	_a3_small = {}
	QUESTS.merge(opt(ACT3, "quests"))
	_sorted = []
	rev += 1
	return true


## Whether Act 3's file can be read. When it is not in the core pack, asking is what has the east's pack mounted once
## the page has fetched it.
static func _a3_there() -> bool:
	if FileAccess.file_exists(Content.DIR + ACT3 + ".json"):
		return true
	return bool((load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east")) and FileAccess.file_exists(Content.DIR + ACT3 + ".json")


static func _a3_near() -> bool:
	var d: Dictionary = Run.data
	if cond("relic:4") or (d.get("flags", {}) as Dictionary).has("ending"):
		return true
	for id: String in d.get("quests", {}):
		if id.begins_with("a3_"):
			return true
	return false


## A table of Act 3's file for the game itself: quests and idle only once Act 3 is near, the small ones always.
static func a3(key: String) -> Dictionary:
	if act3():
		return opt(ACT3, key)
	if key == "quests" or key == "idle" or not _a3_there():
		return {}
	if _a3_small.is_empty():
		var all: Dictionary = Content._read(ACT3)
		for k in ["lore", "barks", "endings"]:
			_a3_small[k] = all[k] if all.get(k) is Dictionary else {}
	return _a3_small.get(key, {})


## The walked-out (quests_road.json, docs/story/ROAD_EAST.md) is in the east's pack, not the core one, which is full
## (tools/build.py EAST_FILES): its quests join QUESTS once that pack is here and the first stair is done, which is when
## the first of them can be taken. Until then a save that holds one keeps it, and it is neither tracked nor offered.
## `force` (the test robots): do not wait for the first stair. True once they are in.
static var _road := false
static var _elf := false
static func road(force := false) -> bool:
	if _road:
		return true
	if not _elf and bool((load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east")):
		_elf = true  # the elflamps' two quests (docs/ELFLAMPS.md): from the start, as the first is for a new player
		QUESTS.merge(opt(ELF, "quests"))
		_sorted = []
		rev += 1
	if not force and not cond("quest:a1_stair"):
		return false
	if not bool((load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east")) or not FileAccess.file_exists(Content.DIR + ROAD + ".json"):
		return false
	_road = true
	for f: String in EAST + ["quests_sea"]:
		QUESTS.merge(opt(f, "quests"))
		NPCS = NPCS.merged(opt(f, "npcs"))
	QUESTS.merge(opt(NEIL, "quests"))  # Neil the Seal's own story (docs/story/NEIL.md), in the same pack
	# The one-off weapons' quests (quests_odd.json, docs/WEAPON_FAMILIES.md): in the core pack, read here with the rest.
	QUESTS.merge(opt("quests_odd", "quests"))
	_sorted = []
	rev += 1
	return true


## Who lives at the top of each climb, and their quests (quests_high.json; overworld_high.gd draws them: both in
## the land's pack, so a phone never has them). Asked until the east's pack is here.
static var _high := 0
static func high() -> bool:
	if _high != 0:
		return _high == 1
	if Run.quality_level() != "full":
		_high = -1
		return false
	if not bool((load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east")):
		return false
	if not Run.Quality.land() or not FileAccess.file_exists(Content.DIR + "quests_high.json"):
		_high = -1  # no land pack (it holds their words), so nobody is up there
		return false
	_high = 1
	QUESTS.merge(Content.dict("quests_high", "quests"))
	NPCS = NPCS.merged(Content.dict("quests_high", "npcs"))
	_sorted = []
	rev += 1
	return true


## Quest ids in play order (the `order` field, default 100).
static func ids() -> Array:
	road()
	act3()
	high()
	if _sorted.is_empty():
		_sorted = QUESTS.keys()
		_sorted.sort_custom(func(a, b): return int(QUESTS[a].get("order", 100)) < int(QUESTS[b].get("order", 100)))
	return _sorted


static func touch() -> void:
	rev += 1


static func _recent(id: String) -> void:
	recent.erase(id)
	recent.push_front(id)


## Up to three open quests for the tracker: the one followed (overworld_guide.gd), the ones that advanced this session (latest first), then the
## main line in order, then the rest in the defined order.
static func tracker_ids() -> Array:
	var out: Array = []
	var pools: Array = [[str(Run.data.settings.get("follow", ""))], recent, MAIN, ids()]
	for pool in pools:
		for id in pool:
			if active(id) and not out.has(id):
				out.append(id)
				if out.size() >= 3:
					return out
	return out


# ---------------------------------------------------------------- conditions and variants

static func _cmp(a: int, op: String, b: int) -> bool:
	match op:
		">=": return a >= b
		"<=": return a <= b
		">": return a > b
		"<": return a < b
	return a == b


## "name OP n" with OP one of >= <= > < =; returns [name, op, n] or an empty array.
static func _split_cmp(s: String) -> Array:
	for op in [">=", "<=", ">", "<", "="]:
		var at := s.find(op)
		if at > 0:
			return [s.substr(0, at), op, int(s.substr(at + op.length()))]
	return []


## One condition from the schema: quest:id (done), active:id, started:id (active or done), flag:id=value,
## feud:what>=N (the clan war's own counts, feud.gd), relic:N, tier:N (beaten), loop>=N, bloodline>=N, skill:id>=N, item:id, mat:id[>=N], cleared:hall, gate:hall (its entrance stands on this land),
## count:list>=N (how many of quests_high.json `record` LIST hold; docs/ASSIZES.md); a leading ! negates.
static func cond(c: String) -> bool:
	if c.begins_with("!"):
		return not cond(c.substr(1))
	var d: Dictionary = Run.data
	if not c.contains(":"):
		var p := _split_cmp(c)
		if p.is_empty():
			return false
		return _cmp(int(d.get(p[0], 0)), p[1], p[2])
	var kind := c.get_slice(":", 0)
	var rest := c.substr(kind.length() + 1)
	match kind:
		"quest": return d.quests.has(rest) and bool(d.quests[rest].get("done", false))
		"active": return active(rest)
		"started": return d.quests.has(rest)
		"flag":
			var kv := rest.split("=", true, 1)
			return str(d.flags.get(kv[0], "")) == (kv[1] if kv.size() > 1 else "")
		"relic": return d.relics.has(int(rest)) or d.relics.has(float(int(rest)))
		"tier": return int(d.best_floor) > int(rest)
		"cleared": return int(_hall_done(rest).get("clears", 0)) > 0  # a dungeon hall (docs/DUNGEONS.md)
		"opened": return rest in d.ow_opened  # a chest on the land, by its id: the caches on the high places
		"gate": return (load("res://scripts/dungeon_gate.gd") as GDScript).call(&"stands", rest)
		"item": return d.inventory.has(rest)
		"feud":
			var f := _split_cmp(rest)
			return not f.is_empty() and _cmp(int(d.get("feud", {}).get(f[0], 0)), f[1], f[2])
		"count":
			var n := _split_cmp(rest)
			return not n.is_empty() and _cmp((opt("quests_high", "record").get(n[0], []) as Array).filter(cond).size(), n[1], n[2])
		"skill":
			var s := _split_cmp(rest)
			return not s.is_empty() and _cmp(Run.skill(s[0]), s[1], s[2])
		"mat":
			var m := _split_cmp(rest)
			if m.is_empty():
				return Run.mat(rest) >= 1
			return _cmp(Run.mat(m[0]), m[1], m[2])
	return false


static func _hall_done(id: String) -> Dictionary:
	var h: Variant = Run.data.get("halls")
	return h.get("done", {}).get(id, {}) if h is Dictionary else {}


## A line, a list of lines or a variant {"if": [[condition, value], ...], "else": value}, as a flat
## list of non-empty strings. The first matching condition wins; a condition may be a list (see all()).
static func lines(v: Variant) -> Array:
	var out: Array = []
	if v is String:
		if v != "":
			out.append(v)
	elif v is Array:
		for x in v:
			out.append_array(lines(x))
	elif v is Dictionary:
		for pair in v.get("if", []):
			if all(pair[0]):
				return lines(pair[1])
		return lines(v.get("else", ""))
	return out


## A condition or a list of them, all of which must hold. A list inside the list is a choice: any one of its
## members is enough (["quest:a", ["flag:x=1", "flag:x=2"]] is a and (x=1 or x=2)). Nothing asked is true.
static func all(v: Variant, any := false) -> bool:
	if v is String:
		return cond(v)
	if v is Array:
		for c in v:
			var ok: bool = all(c, not any) if c is Array else all(c)
			if ok == any:
				return any
		return not any
	return true


## Who a step is for. `to` is the NPC; `to_if` ([[condition, npc], ...], first match wins) names another while
## its condition holds, for a step whose NPC may be gone from the world (see npc_shown).
static func step_to(st: Dictionary) -> String:
	for pair in st.get("to_if", []):
		if all(pair[0]):
			return str(pair[1])
	return str(st.get("to", ""))


## Whether an NPC stands in the world: quests.json `npc_show` = {npc: conditions (as all() reads them)}.
## An NPC with no entry always does. One that does not is not drawn, carries no mark and cannot be talked to.
static func npc_shown(npc: String) -> bool:
	if not NPC_SHOW.has(npc):
		return true
	return all(NPC_SHOW[npc])


## npc_shown for an entity of the land, hiding or showing its figure to match. The land asks every frame for
## the NPCs near the hero (overworld_interact.gd), so a flag that changes mid-walk takes effect at once.
static func npc_seen(e: Dictionary) -> bool:
	var on := npc_shown(str(e.get("id", "")))
	if bool(e.get("hidden", false)) == on:
		# Changed: the figure goes or comes back, and so does the name the HUD writes over it.
		e["hidden"] = not on
		var n: Variant = e.get("node")
		if n is Node3D and is_instance_valid(n):
			(n as Node3D).visible = on
			if on and e.has("build"):
				# Kept away when its chunk was built (overworld_places.gd _add_place): its figure is made now.
				(e["build"] as Callable).call()
				e.erase("build")
		if on:
			e["label"] = e.get("label_kept", e.get("label", ""))
		else:
			e["label_kept"] = e.get("label", "")
			e["label"] = ""
	return on


static func requires_met(q: Dictionary) -> bool:
	return all(q.get("requires", []))


# ---------------------------------------------------------------- state

static func state(id: String) -> Dictionary:
	return Run.data.quests.get(id, {})


static func started(id: String) -> bool:
	return QUESTS.has(id) and Run.data.quests.has(id)


static func active(id: String) -> bool:
	return QUESTS.has(id) and Run.data.quests.has(id) and not state(id).get("done", false)


## The step a quest is on. `alt` ([[conditions, {fields}], ...], first match wins) lays other fields over it, so that one
## step can be another errand for another past.
static func step(id: String) -> Dictionary:
	var steps: Array = QUESTS[id].steps
	var st: Dictionary = steps[clampi(int(state(id).get("step", 0)), 0, steps.size() - 1)]
	for a: Array in st.get("alt", []):
		if all(a[0]):
			return st.merged(a[1], true)
	return st


## What the Assizes made of the hero, once the verdict is written down (docs/ASSIZES.md): "clear" (quests pay a tenth more),
## "work" (foes on the land pay a tenth more), "paid" (flasks a fifth cheaper), "tried" (foes notice late); "" before it.
static func standing() -> String:
	if not cond("quest:high_verdict"):
		return ""
	return str(Run.data.flags.get("high_verdict", Run.data.flags.get("high_hearing", "")))


static func flask() -> int:
	return Items.FLASK_PRICE * 4 / 5 if standing() == "paid" else Items.FLASK_PRICE


## Not started, open to start (its conditions hold) and offered by an NPC rather than starting itself.
static func offerable(id: String) -> bool:
	var q: Dictionary = QUESTS[id]
	return not started(id) and not q.get("auto", false) and requires_met(q)


static func _lit(st: Dictionary) -> int:
	return (Run.data.get("elflamps", {}).get(st.way, []) as Array).size()


static func progress(id: String) -> String:
	if state(id).get("done", false):
		return "Complete"
	var st := step(id)
	var text: String = st.text
	if st.do == "kill":
		text += "  (%d of %d)" % [int(state(id).get("count", 0)), st.need]
	elif st.do == "lamps":
		text += "  (%d of %d)" % [mini((Run.data.get("edge_lamps", []) as Array).size(), int(st.n)), int(st.n)]
	elif st.do == "elf" and int(st.n) > 1:
		text += "  (%d of %d)" % [_lit(st), int(st.n)]
	return text


## The tracker line: quest name and the step's `track` text (the full text where a step has none).
static func track_text(id: String) -> String:
	var st := step(id)
	var t: String = st.get("track", st.text)
	if st.do == "kill" and int(st.need) > 1:
		t += " (%d of %d)" % [int(state(id).get("count", 0)), st.need]
	elif st.do == "lamps":
		t += " (%d of %d)" % [mini((Run.data.get("edge_lamps", []) as Array).size(), int(st.n)), int(st.n)]
	elif st.do == "elf" and int(st.n) > 1:
		t += " (%d of %d)" % [_lit(st), int(st.n)]
	# No embers lead through the tower: say where the way on begins, for a step that is done outside it.
	if Run.data.in_tower and not st.do in ["find", "win"]:
		t = "Down the stairs. " + t
	return "%s: %s" % [QUESTS[id].name, t]


## The journal text for a finished quest: its closing entry, or its first closing line.
static func journal_text(id: String) -> String:
	var q: Dictionary = QUESTS[id]
	if q.has("journal"):
		var j := lines(q.journal)
		if not j.is_empty():
			return j[0]
	var f := lines(q.get("finish", []))
	return f[0] if not f.is_empty() else "Complete"


static func marker(npc: String) -> String:
	if not npc_shown(npc):
		return ""
	for id in ids():
		var q: Dictionary = QUESTS[id]
		if not started(id):
			if q.giver == npc and offerable(id):
				return "!"
		elif active(id) and step_to(step(id)) == npc:
			return "!"
	return ""


## The highest stair of the tower the hero may climb. The last one stays shut until "A Keeper" (a3_court) sends the hero up it, so
## that the Regent is not beaten before the story reaches him; it stands open to a save that has beaten him before.
static func top_stair() -> int:
	var won := int(Run.data.unlocked)
	return Run.FLOORS - 1 if won >= Run.FLOORS and int(Run.data.loop) == 0 and not Run.data.quests.has("a3_court") else won


## Why the last stair is shut and what opens it, for whoever stands before it: the nearest open quest on the way to a3_court.
static func shut_says() -> Array:
	var out := ["The last stair is shut. The Hollow Regent opens it only when your story sends you up: the quest A Keeper."]
	for id: String in ["a1_stair", "a2_letter", "a3_taken", "a3_raid", "a3_glass", "a3_rite"] + MAIN:
		if id.begins_with("rd_") or id.begins_with("fd_") or not QUESTS.has(id):
			continue
		var q: Dictionary = QUESTS[id]
		if active(id):
			out.append("What comes first is %s. %s" % [q.name, progress(id)])
			return out
		if offerable(id):
			out.append("What comes first is %s: ask %s." % [q.name, NPCS.get(q.giver, q.giver)])
			return out
	return out


static func _has_mats(mats: Dictionary) -> bool:
	for m in mats:
		if Run.mat(m) < int(mats[m]):
			return false
	return true


static func _state_ok(st: Dictionary, qs := {}) -> bool:
	match st.do:
		"find": return cond("relic:%d" % int(st.relic))
		# The last guardian must fall after the quest began: `loop` (runs finished) counts his defeats, and _begin kept it.
		"win": return int(Run.data.loop) > int(qs.loop) if qs.has("loop") else cond("tier:%d" % int(st.tier))
		"clear": return cond("cleared:" + str(st.hall))
		"open": return cond("opened:" + str(st.chest))
		# The clock only sends the next runner not yet beaten (nab_race.gd), so one beaten before the quest counts.
		# A road of elflamps (elflamps.gd): `n` of `way` lit, or all that stand; "paid" counts whole roads.
		"elf": return _lit(st) >= int(st.n) or st.way in Run.data.get("elflamps", {}).get("paid", [])
		"race": return (Run.data.get("nab_race", {}).get("beat", []) as Array).has(st.rival)
		"feud": return int(Run.data.get("feud", {}).get(st.what, 0)) >= int(st.n)
		"feat": return (Run.data.get("feats", []) as Array).has(st.feat)
	return false


static func _begin(id: String) -> void:
	Run.data.quests[id] = {"step": 0, "count": 0, "done": false}
	if (QUESTS[id].steps as Array).any(func(st): return st.do == "win" and int(st.tier) >= Run.FLOORS):
		Run.data.quests[id]["loop"] = int(Run.data.loop)
	Run.captions.append("Quest started: %s." % QUESTS[id].name)
	if id == "oath" and not Run.data.tutorial_done:
		Run.captions.append("Want a first fight? Open Quests and choose First Blade to track a level 2 Field Thrall.")
	_recent(id)
	touch()
	Run.save()


## Steps that are state checks (find a relic, beat a tier) pass at once if the save already says so,
## and quests that start themselves start when their conditions hold. Safe to call at any time.
static func sync() -> void:
	for id in ids():
		var q: Dictionary = QUESTS[id]
		if q.get("auto", false) and not started(id) and requires_met(q):
			_begin(id)
			_announce_step(id)
		if active(id) and step(id).do in CHECKED and _state_ok(step(id), state(id)):
			_go_on(id)


## Keep the HUD's queue of strings intact. A live main objective takes the
## next free slot, then quest lines in order, then routine notices. Remember
## only pending story text, since the HUD or a quick hand-in can remove it.
static var _story_pending := {}  # the line -> 0 for an objective, else the number of the scene it belongs to
static var _scene := 0
static var _shown := ""  # the line on the screen, when it is one of them: it stays one until it has been read


static func _queue_story(id: String, words: Array, objective := false) -> void:
	if words.is_empty():
		return
	objective = objective and MAIN.has(id)  # a side quest's lines go after the main story's, ahead of routine notices
	var pending := {}
	var at := 0
	for i in Run.captions.size():
		var line: String = Run.captions[i]
		if _story_pending.has(line):
			pending[line] = _story_pending[line]
			# Two quests can open together. Keep their objectives in quest order.
			if not objective or pending[line] == 0:
				at = i + 1
	_scene += 1
	for line in words:
		pending[line] = 0 if objective else _scene
		Run.captions.insert(at, line)
		at += 1
	if _story_pending.has(_shown) and not pending.has(_shown):
		pending[_shown] = _story_pending[_shown]
	_story_pending = pending


## Does a caption wait that must not be kept long? Then how long the one on the screen, `line`, may stay, else `dwell`: an objective is
## on the tracker too, and a notice has been seen.
static func hurry(line: String, dwell: float) -> float:
	if Run.captions.is_empty() or not _story_pending.has(Run.captions[0]):
		return dwell
	return minf(dwell, maxf(2.4, 1.0 + line.length() * (0.05 if _story_pending.get(line, 0) else 0.03)) if _story_pending.has(line) else 2.0)


static func _announce_step(id: String) -> void:
	var line := "%s: %s" % [QUESTS[id].name, step(id).text]
	if not Run.captions.has(line):
		_queue_story(id, [line], true)


## _advance can start a new quest via sync. Keep its objective ahead of
## the closing lines, even when the old quest has no further step.
static func _go_on(id: String) -> void:
	_queue_story(id, _advance(id))
	if active(id):
		_announce_step(id)


## Finish the current step. Returns what is said: the step's `say` lines (for a choice, the `reply` to it),
## then, if that was the last step, the quest's closing lines.
static func _advance(id: String, choice := "") -> Array:
	var st := step(id)
	# A quick hand-in can overtake the caption that sent us here. Remove
	# that exact instruction, not dialogue, reward lines or other quests.
	if st.has("text"):
		Run.captions.erase("%s: %s" % [QUESTS[id].name, st.text])
	Run.cutscene().call(&"event", "step:%s:%d" % [id, int(state(id).step)])  # a story beat with a cutscene (cutscenes.json hooks)
	var said: Array
	if st.do == "choose":
		said = lines(st.get("reply", {}).get(choice, []))
	else:
		said = lines(st.get("say", []))
	var qs := state(id)
	qs.step = int(qs.step) + 1
	qs.count = 0
	_recent(id)
	touch()
	if int(qs.step) >= QUESTS[id].steps.size():
		return said + _complete(id)
	Run.save()
	if step(id).do in CHECKED and _state_ok(step(id), qs):
		said.append_array(_advance(id))
	return said


static func _complete(id: String) -> Array:
	var q: Dictionary = QUESTS[id]
	state(id).done = true
	Sfx.ui("quest")
	var r: Dictionary = q.reward
	var got: Array = []
	if r.has("gold"):
		var pay := int(r.gold) * 11 / 10 if standing() == "clear" else int(r.gold)
		Run.data.gold += pay
		got.append("%d garlic" % pay)
	for sk in r.get("xp", {}):
		Run.train(sk, int(r.xp[sk]))
	if r.has("cinders"):
		Run.data.cinders += int(r.cinders)
		got.append("%d cinder%s" % [int(r.cinders), "" if int(r.cinders) == 1 else "s"])
	if r.has("item"):
		got.append(give(r.item))
	if r.has("tools"):
		Run.data.tools.axe = maxi(int(Run.data.tools.axe), int(r.tools))
		Run.data.tools.pick = maxi(int(Run.data.tools.pick), int(r.tools))
		got.append("copper axe and pick")
	for m in r.get("mats", {}):
		Run.add_mat(m, int(r.mats[m]))
		got.append("%d %s" % [int(r.mats[m]), str(Craft.MATS[m].name).to_lower()])
	for lid in r.get("lore", []):
		if Story.found(lid):
			got.append(Story.lore_entry(lid).name)
	for k in r.get("flags", {}):
		Run.data.flags[k] = r.flags[k]
	Run.captions.append("Quest complete: %s.%s" % [q.name, ("  Received " + ", ".join(got) + ".") if not got.is_empty() else ""])
	touch()
	Run.save()
	var out := lines(q.finish)
	sync()
	return out


## A piece given for a quest, and what to call it. One the heir already holds (bought, forged or found first) is a spare to
## fuse into it at the smith; where that is of no use, garlic. The caller saves.
static func give(id: String) -> String:
	var called := str(Items.info(id).name)
	if not Run.data.inventory.has(id):
		Run.add_item(id)
		return called
	if Run.Loot._wanted(id):
		Run.add_spare(id)
		return "a spare %s, to fuse into yours at the smith" % called
	Run.data.gold += OWNED_PAYS
	return "%d garlic (you already hold the %s)" % [OWNED_PAYS, called]


static func talk(npc: String) -> Dictionary:
	sync()
	var out := {"name": NPCS.get(npc, npc), "lines": [], "choices": []}
	# 1. An active step addressed to this NPC comes before any new offer.
	var reminder: Array = []
	for id in ids():
		if not active(id):
			continue
		var st := step(id)
		if step_to(st) != npc:
			continue
		match st.do:
			"bring":
				if _has_mats(st.mats):
					for m in st.mats:
						Run.add_mat(m, -int(st.mats[m]))
					out.lines = _advance(id)
					return out
				if reminder.is_empty():
					reminder = [st.text]
			"talk":
				out.lines = _advance(id)
				return out
			"choose":
				out.lines = lines(st.say)
				# A choice is [text, value] or [text, value, conditions]; the third is offered only while they hold.
				for c in st.choices:
					if c.size() < 3 or all(c[2]):
						out.choices.append([c[0], "choose:%s:%s" % [id, c[1]]])
				return out
	if not reminder.is_empty():
		out.lines = reminder
		return out
	# 2. New offers from this giver, in `order`.
	for id in ids():
		var q: Dictionary = QUESTS[id]
		if q.giver == npc and offerable(id):
			out.lines = lines(q.offer)
			out.choices = [[q.get("accept", "I will do it."), "accept:" + id], [q.get("decline", "Not now."), "bye"]]
			return out
	# 3. A quest this NPC gave and the player is still working on.
	for id in ids():
		if active(id) and QUESTS[id].giver == npc:
			out.lines = [progress(id)]
			return out
	# 4. Nothing asked: a rumour of the heights if they have one left (land/rumours.gd), an idle line from data, then
	# the villagers' small talk.
	if _high == 1:
		out.lines = (load("res://land/rumours.gd") as GDScript).call(&"tell", npc)
	if out.lines.is_empty():
		out.lines = idle_lines(npc)
		var first := _first(npc)
		if first != "":
			out.lines = out.lines + ["(They have work for you, once you have helped somebody in %s.)" % first]
	if out.lines.is_empty() and npc == "villager":
		out.lines = [SMALL_TALK[randi() % SMALL_TALK.size()]]
	return out


## Where a stranger must first have done a good turn before `npc` asks for one, or "": a quest of theirs held back by nothing but
## its "any one of these" condition (the east's villages, which want one of Toffley's quests, or one of Brimstone's, done).
static func _first(npc: String) -> String:
	for id in ids():
		var q: Dictionary = QUESTS[id]
		if q.giver != npc or started(id):
			continue
		var shut: Array = q.get("requires", []).filter(func(r): return not all([r]))
		if shut.size() == 1 and shut[0] is Array:
			var by := str(shut[0][0])
			return "Toffley" if by.begins_with("quest:toff_") else "Brimstone Rocks" if by.begins_with("quest:brim_") else ""
	return ""


## What an NPC says with nothing asked: the first of Act 3's, Act 2's and the side quests' idle variants that
## matches, else Act 1's (an empty result falls through to the villagers' small talk).
static func idle_lines(npc: String) -> Array:
	var l3 := lines(a3("idle").get(npc, ""))
	if not l3.is_empty():
		return l3
	if _high == 1:
		var lh := lines(Content.dict("quests_high", "idle").get(npc, ""))
		if not lh.is_empty():
			return lh
	for f in ["quests_act2", "quests_side", "quests_cast"] + EAST + ["quests_sea"]:
		var l := lines(opt(f, "idle").get(npc, ""))
		if not l.is_empty():
			return l
	return lines(Content.dict("quests_act1", "idle").get(npc, ""))


static func act(action: String) -> Array:
	var parts := action.split(":")
	match parts[0]:
		"accept":
			_begin(parts[1])
			var id := parts[1]
			var first: Array = [step(id).text]
			# A veteran already holds the relic or has beaten the tier: those steps pass at once, and what they
			# say goes to the captions, not into Maren's mouth. The box shows the step the player is now on.
			while active(id) and step(id).do in CHECKED and _state_ok(step(id)):
				_queue_story(id, _advance(id))
				first = [step(id).text] if active(id) else []
			return first
		"choose":
			var id := parts[1]
			Run.data.flags[id] = parts[2]
			var pay: Dictionary = step(id).get("pay", {}).get(parts[2], {})  # what this choice pays, over the quest's reward
			Run.data.gold += int(pay.get("gold", 0))
			for m: String in pay.get("mats", {}):
				Run.add_mat(m, int(pay.mats[m]))
			if pay.has("say"):
				Run.captions.append(pay.say)
			match action:
				"choose:poach:tally":
					Run.add_mat("arrow", 30)
					Run.captions.append("Isolde gives you 30 arrows and %s." % give("hunters_bow"))
				"choose:poach:bribe":
					Run.data.gold += 300
					Run.captions.append("You keep the poachers' 300 garlic. Isolde says nothing.")
				"choose:brim_well:paid":
					Run.data.gold -= 150
					Run.add_mat("ember_glass", 1)
					Run.captions.append("Mam Shipton bites all 150 garlic, one by one, and hands you a lump of ember glass.")
				"choose:cove_foss:paid":
					Run.data.gold -= 200
					Run.add_mat("wolf_pelt", 1)
					Run.captions.append("Queen Jenny vanishes your 200 garlic up her sleeve and slings you a wolf pelt.")
				"choose:edge_bull:paid":
					Run.data.gold -= 200
					Run.add_mat("ember_glass", 1)
					Run.captions.append("Branwell's slate gets 200 garlic lighter. He coughs up a lump of ember glass.")
				"choose:edge_ghost:in":
					Run.add_mat("ember_glass", 2)
					Run.captions.append("Cath warms her hands, and leaves two lumps of ember glass on the sill.")
				"choose:edge_ghost:glass":
					Run.data.gold += 300
					Run.captions.append("Currer pays you 300 garlic for keeping the draught and the dead outside.")
				"choose:nab_tea:shared":
					Run.add_mat("tonic", 2)
					Run.captions.append("Dot bottles what's left of the pot: two tonics, still twitching.")
				"choose:nab_tea:sold":
					Run.data.gold += 250
					Run.captions.append("Walkers will pay owt for a hot mug. Your cut is 250 garlic.")
				"choose:salt_ale:grass":
					Run.data.gold += 200
					Run.captions.append("Titus Brass counts you out 200 garlic extra, and prays over every one.")
				"choose:salt_ale:quiet":
					Run.add_mat("tonic", 2)
					Run.captions.append("Baz slips you two tonics on your way past. You didn't see owt.")
			return _advance(id, parts[2])
	return []


static func on_kill(foe: String) -> void:
	for id in ids():
		if active(id) and step(id).do == "kill" and foe in step(id).foes:
			state(id).count = int(state(id).get("count", 0)) + 1
			_recent(id)
			touch()
			if int(state(id).count) >= int(step(id).need):
				_go_on(id)
	sync()


static func on_reach(place: String) -> void:
	for id in ids():
		if active(id) and step(id).do == "reach" and step(id).place == place:
			_go_on(id)
	sync()


## Howarth Edge's two step kinds, completed by the land's own code: step_event("lamps", how many of the moor's
## lanterns are lit, all told) and step_event("escort", the place's id Cath has been walked to). The Three Nabs' one:
## step_event("race", the rival beaten round the fell race). The high places' one: step_event("feat", its id), a small
## deed only overworld_high.gd can see (kept in the save's `feats`). The Nowt Sea's: step_event("sea", what was done aboard). Neil the Seal's: step_event("neil", true), the hero beside him asleep (neil.gd).
static func step_event(kind: String, value: Variant) -> void:
	for id in ids():
		if not active(id) or step(id).do != kind:
			continue
		var st := step(id)
		if (kind == "lamps" and int(value) >= int(st.n)) or (kind == "escort" and st.place == str(value)) or (kind == "race" and str(st.rival) == str(value)) or (kind == "feat" and str(st.feat) == str(value)) or (kind == "sea" and st.what == value) or kind == "neil":
			_go_on(id)
	sync()
