extends RefCounted
## What a hall writes in the save (docs/DUNGEONS.md, "Technical contract", section 6): the one key `halls` of Run.data.
##   halls = {"here": "<hall id>" or "",            the hall the hero stands in
##            "runs": {<hall id>: run},             a hall entered and not yet cleared: it goes on where it was left
##            "done": {<hall id>: {"clears", "best" (seconds), "seals": [...], "last": record of the last clear}}}
##   run = {"law" (a hall cleared before: the law it keeps this time, one of its data's `return`), "floor", "at" (the shrine rested at, "" for the floor's start), "t" (seconds), "facts": {name: true},
##          "gone": [ids of fallen foes and opened chests], "spared": [foe ids], "pieces": {piece id: its state}, "rows": [row]}
##   row = {"floor", "room", "at" (run time on first entering), "t", "dmg", "falls", "tries", "flasks"}
## Static functions only; loaded with the hall. Everything read back from a save goes through int() or float(): JSON
## makes every number a float.

const HALLS := "dungeons"


static func table() -> Dictionary:
	return Content.dict(HALLS, "halls")


static func _sub(key: String) -> Dictionary:
	var h := Run.halls()
	if not (h.get(key) is Dictionary):
		h[key] = {}
	return h[key]


static func new_run() -> Dictionary:
	return {"floor": 1, "at": "", "t": 0.0, "facts": {}, "gone": [], "spared": [], "pieces": {}, "rows": []}


## The run going on in a hall, made if there is none.
static func run_of(id: String) -> Dictionary:
	var runs := _sub("runs")
	var r: Variant = runs.get(id)
	var fresh := new_run()
	if not (r is Dictionary):
		# A hall cleared before keeps one more law, the next of its list each time.
		var again: Array = table()[id].get("return", [])
		var clears := int(done(id).get("clears", 0))
		if clears > 0 and not again.is_empty():
			fresh["law"] = str(again[(clears - 1) % again.size()])
		runs[id] = fresh
		return fresh
	for k in fresh:
		if typeof(r.get(k)) != typeof(fresh[k]) and not (fresh[k] is int and r.get(k) is float):
			r[k] = fresh[k]
	r.floor = clampi(int(r.floor), 1, maxi((table()[id].floors as Array).size(), 1))
	return r


static func done(id: String) -> Dictionary:
	var d: Variant = _sub("done").get(id)
	return d if d is Dictionary else {}


static func enter(id: String) -> void:
	Run.halls()["here"] = id
	run_of(id)
	Run.save()


static func leave() -> void:
	Run.halls()["here"] = ""
	Run.save()


## The record of a hall's rooms: the run going on, or the last clear when there is none. {"id", "t", "cleared", "rows"}.
static func record(id: String) -> Dictionary:
	var r: Variant = _sub("runs").get(id)
	if r is Dictionary:
		return {"id": id, "t": float(r.get("t", 0.0)), "law": str(r.get("law", "")), "cleared": false, "rows": (r.get("rows", []) as Array).duplicate(true)}
	var last: Variant = done(id).get("last")
	return (last as Dictionary).duplicate(true) if last is Dictionary else {"id": id, "t": 0.0, "cleared": false, "rows": []}


## The mastery seals this run earns: "time" (within the hall's `par` seconds), "falls", "flasks" (none of either) and
## "vaults" (every chest marked `vault` opened; a hall with none does not give it).
static func seals(id: String, r: Dictionary) -> Array:
	var hall: Dictionary = table()[id]
	var falls := 0
	var flasks := 0
	for row: Dictionary in r.rows:
		falls += int(row.falls)
		flasks += int(row.flasks)
	var out: Array = []
	if hall.has("par") and float(r.t) <= float(hall.par):
		out.append("time")
	if falls == 0:
		out.append("falls")
	if flasks == 0:
		out.append("flasks")
	var vaults := 0
	var opened := 0
	for f: Dictionary in hall.floors:
		for e: Dictionary in f.get("ents", []):
			if e.get("vault", false):
				vaults += 1
				opened += int(r.gone.has(str(e.id)))
	if vaults > 0 and opened == vaults:
		out.append("vaults")
	return out


## The hall is cleared: its run becomes the record of the clear. Returns {"first": bool, "best": bool, "seals": [new ones]}.
static func clear(id: String) -> Dictionary:
	var r := run_of(id)
	var d := done(id).duplicate(true)
	var t := float(r.t)
	var out := {"law": str(r.get("law", "")), "first": int(d.get("clears", 0)) == 0, "best": t < float(d.get("best", INF)), "seals": []}
	var held: Array = d.get("seals", [])
	for s in seals(id, r):
		if not held.has(s):
			held.append(s)
			out.seals.append(s)
	var last := record(id)
	last.cleared = true
	_sub("done")[id] = {"clears": int(d.get("clears", 0)) + 1, "best": minf(t, float(d.get("best", INF))), "seals": held, "last": last}
	_sub("runs").erase(id)
	Run.halls()["here"] = ""
	return out


## A test boot (`--hall=<id>`, with `--hall-floor=N`): the hall is entered at that floor before the land is built. With a
## bot the save is a made one and is never written.
static func boot() -> void:
	var id := ""
	var floor_n := 0
	var bot := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hall="):
			id = a.trim_prefix("--hall=")
		elif a.begins_with("--hall-floor="):
			floor_n = int(a.trim_prefix("--hall-floor="))
		elif a.begins_with("--autoplay="):
			bot = true
	if not table().has(id):
		print("HALL FAILED no hall called %s" % id)
		return
	if bot:
		Run.no_save = true
		Run.data = Run.defaults()
		Run.data.skills_seeded = true
		if Run.test_start != "":
			Run.test_seed()
	Run.data.tutorial_done = true
	Run.data.in_tower = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hall-level="):  # a hero of that level (0 or a word: the hall's own), skills and gear
			var lv := int(a.trim_prefix("--hall-level="))
			(load("res://scripts/dungeon_bot.gd") as GDScript).call(&"outfit", lv if lv > 0 else int(table()[id].get("level", 1)))
		if a.begins_with("--skills="):
			for sk in Craft.SKILLS:
				Run.data.skills[sk] = Craft.xp_for(int(a.trim_prefix("--skills=")))
		elif a.begins_with("--equip="):
			for it in a.trim_prefix("--equip=").split(","):
				Run.data.inventory.append(it)
				Run.equip(it)
		elif a.begins_with("--hall-return="):  # as if it had been cleared that many times
			_sub("done")[id] = {"clears": int(a.trim_prefix("--hall-return=")), "best": 9999.0, "seals": [], "last": {}}
			_sub("runs").erase(id)
	Run.title_seen = true
	enter(id)
	if floor_n > 0:
		var r := run_of(id)
		r.floor = clampi(floor_n, 1, (table()[id].floors as Array).size())
		r.at = ""
