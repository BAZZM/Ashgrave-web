extends RefCounted
## Rumours: what townsfolk say, once each, of who lives at the top of a climb (scripts/overworld_high.gd). The rows are
## data, game/data/quests_high.json `rumours`: id -> {"land": a Land.BIOMES id, "by": [the people who tell it], "line": what
## they say, "say": its short title (35 letters), "more": a line of it for the scroll (75 letters), "who": the creature
## it is about, "chest": the chest of that climb, "until": a condition (Quests.all) after which nobody need tell it}.
##
## Quests.talk asks `tell(npc)` when that person has nothing else to say: an unheard rumour of theirs comes before their
## own idle line, is marked heard (the save's flag `heard_<id>`, and the scroll's tally "heard" once it is there), and
## pins the place on the map if the player's own pin is not out. `heard(land)` is what the scroll's page of a land
## lists: the rumours heard and not yet followed up.
##
## In the land's pack, with the creatures' words: the desktop tier only. No state of its own.

const HIGH := "res://scripts/overworld_high.gd"
const MINI := "res://scripts/world_hud_mini.gd"


static func rows() -> Dictionary:
	return Content.dict("quests_high", "rumours")


static func known(id: String) -> bool:
	return str(Run.data.flags.get("heard_" + id, "")) == "1"


## Whether there is still a point in it: not once the player has met the creature it is about.
static func open(id: String) -> bool:
	var r: Dictionary = rows().get(id, {})
	return not r.is_empty() and not Quests.all(r.get("until", []))


static func where(id: String) -> Vector2:
	var at: Vector3 = (load(HIGH) as GDScript).call(&"spot", str(rows()[id].who))
	return Vector2(at.x, at.z)


## What this person says of the heights, if they have a rumour left to tell: one a talk, and then it is heard.
static func tell(npc: String) -> Array:
	var all: Dictionary = rows()
	for id: String in all:
		var r: Dictionary = all[id]
		if not (r.by as Array).has(npc) or known(id) or not open(id):
			continue
		Run.data.flags["heard_" + id] = "1"
		var run := load("res://scripts/run.gd") as GDScript
		if run.get_script_method_list().any(func(m): return m.name == "tally"):
			run.call(&"tally", "heard", id, 1)
		var pinned := false
		if ResourceLoader.exists(MINI):
			var mini := load(MINI) as GDScript
			if mini.get("pin") == Vector2.INF:
				mini.set("pin", where(id))
				pinned = true
		Run.captions.append("Heard: %s.%s" % [r.say, " Pinned on your map." if pinned else ""])
		return [str(r.line)]
	return []


## The rumours of one land that were heard and are still worth following, for the scroll: [{id, say, more, spot, chest}].
static func heard(land: String) -> Array:
	var out: Array = []
	var all: Dictionary = rows()
	for id: String in all:
		var r: Dictionary = all[id]
		if str(r.land) == land and known(id) and open(id):
			out.append({"id": id, "say": str(r.say), "more": str(r.more), "spot": where(id), "chest": str(r.get("chest", ""))})
	return out
