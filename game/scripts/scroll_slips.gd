extends RefCounted

## Slips in play: a line at the foot of the screen when the scroll (world_hud_journal.gd) has something new to tell. The
## first step into a land says what it is known for (data/scroll.json); a foe or a boss beaten often enough, or a thing
## gathered often enough, says what its page of THE TALLY shows now. overworld.gd asks it once a second, never in a duel.
## What stood in the save when it was made is not told of again. Not on the phone tier (memory).

const FOES := {10: "The tally (J) now says what they carry.", 50: "The tally (J) now says how often they drop it.", 200: "They have started telling their young about you."}
const BOSSES := {1: "Their page in the tally (J) is written.", 3: "The tally (J) now says how often they drop things.", 10: "At this point it is a friendship."}
const GATHERED := {50: "A tidy pile. It is in the tally (J).", 250: "The land has noticed.", 1000: "Leave some for the rest of us."}

var _was := {}
var home: Node3D  # homecoming.gd: who has come to live in the town, and its banners; null until the land's pack is here
var _ow: Overworld
var _famous_at: Array = []
var _famous_seen: Variant = null  # ids of the famous things seen (world_hud_famous.gd); null before the first look


func _init(ow: Overworld) -> void:
	_ow = ow
	_was = Run.data.tally.duplicate(true)


func look() -> void:
	if home != null:
		home.look()
		_famous_look()
	elif ResourceLoader.exists("res://scripts/homecoming.gd"):  # and with it, in the same pack, the famous things
		home = (load("res://scripts/homecoming.gd") as GDScript).new(_ow)
	var now: Dictionary = Run.data.tally
	if now == _was:
		return
	for id: String in now.get("been", {}):
		if _n("been", id) == 0 and id != "village":
			var line := str((Content.file("scroll").lands as Dictionary).get(id, ""))
			if line != "":
				Run.captions.append(line)
	for id: String in now.get("foe", {}):
		var boss := _boss(id)
		var who := str(boss.get("name", Land.FOES.get(id, {}).get("name", "")))
		if who != "":
			_tell("foe", id, BOSSES if not boss.is_empty() else FOES, who)
	for id: String in now.get("got", {}):
		if Craft.MATS.has(id):
			_tell("got", id, GATHERED, str(Craft.MATS[id].name))
	_was = now.duplicate(true)


## A famous thing seen for the first time (quests done or a foe beaten: asked for only once one of them has moved).
func _famous_look() -> void:
	var stamp := [Quests.rev, (Run.data.tally.get("foe", {}) as Dictionary).size()]
	if stamp == _famous_at:
		return
	_famous_at = stamp
	var page: GDScript = load("res://scripts/world_hud_famous.gd")
	var now: Array = page.call(&"seen")
	for t: Dictionary in now if _famous_seen != null else []:
		if not t.id in _famous_seen:
			Run.captions.append("%s: seen. That is %d of the %d famous things in your scroll (J)." % [t.name, now.size(), page.call(&"things").size()])
	_famous_seen = now.map(func(t: Dictionary) -> String: return t.id)


func _n(kind: String, id: String) -> int:
	return int((_was.get(kind, {}) as Dictionary).get(id, 0))


func _tell(kind: String, id: String, marks: Dictionary, who: String) -> void:
	var n := int(Run.data.tally[kind][id])
	for m: int in marks:
		if _n(kind, id) < m and n >= m:
			Run.captions.append("%s: %d. %s" % [who, m, marks[m]])


## A boss's row in foes.json, or {}: a tower guardian, a quest's boss or one that roams.
static func _boss(id: String) -> Dictionary:
	if id.begins_with("guardian"):
		var a: Array = Content.dict("foes", "tower").archetypes
		return a[(int(id.trim_prefix("guardian")) - 1) % a.size()]
	var row: Dictionary = Content.dict("foes", "roaming").get(id, {})
	if row.is_empty():
		row = Content.dict("foes", "quest").get(id, {})
		if row.get("kind", "") != "guardian":
			return {}
	return row
