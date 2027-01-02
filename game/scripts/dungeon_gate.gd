extends RefCounted
## The halls' entrances on the land (docs/DUNGEONS.md): overworld.gd asks for them once, as the land starts, and
## overworld_interact.gd sends ENTER here. An entrance is data: a hall's `entrance` in dungeons.json, which build.py copies
## with the hall's name, level and kit into hall_gates.json, the only thing about the halls the land reads. `at` [x, z] on
## the land, or `place` (a Land.PLACES id, whose ground is kept clear of trees) and `at` as an offset from it. One with
## `needs_place` stands only when the land has that place; `"test": true` only with the game argument --hall-gates.

## An entrance's meshes are made when the hero first comes this near (it is seen from 55 m: dungeon_gate_look.gd).
const NEAR := 65.0
## Come this near, a hall is known: it stands on the land's map from then on (`halls.found` in the save).
const SIGHT := 30.0
## This many levels short of a hall, its door says so.
const SHORT := 4
const RED := Color("#d8412f")
const JADE := Color(0.45, 0.9, 0.65)


static func _place(id: String) -> Dictionary:
	for pl: Dictionary in Land.PLACES:
		if pl.id == id:
			return pl
	return {}


static func spot(gate: Dictionary) -> Vector3:
	var at := Vector2.ZERO
	if gate.has("at"):
		at = Vector2(float(gate.at[0]), float(gate.at[1]))
	at += _place(str(gate.get("place", ""))).get("pos", Vector2.ZERO)
	return Vector3(at.x, Land.walk_height(at.x, at.y), at.y)


## Puts each entrance on the land and returns their entries for the land's `ents`.
static func stand(ow: Node3D) -> Array:
	var out: Array = []
	var tests: bool = Run.args_ask(["--hall-gates"])
	var gates := Content.dict("hall_gates", "halls")
	for id in gates:
		var gate: Dictionary = gates[id]
		if (gate.get("test", false) and not tests) or not stands(id):
			continue
		var g := Node3D.new()
		g.position = spot(gate)
		g.rotation.y = deg_to_rad(float(gate.get("yaw", 0.0)))
		ow.add_child(g)
		var e := {"id": "hall_" + str(id), "type": "hall", "hall": str(id), "pos": g.position, "label": door_words(id), "height": 2.9, "node": g}
		var watch := Timer.new()
		watch.wait_time = 0.5
		watch.autostart = true
		watch.timeout.connect(_watch.bind(ow, e))
		g.add_child(watch)
		out.append(e)
	if tests:
		ow.get_tree().create_timer(4.0).timeout.connect(func() -> void: (load("res://scripts/dungeon_gate_look.gd") as GDScript).call(&"report", ow, out))
	return out


## What the hero still lacks of a hall's `needs` ({skill: level}), in words: ["Agility 3 (you have 1)"]. A hall whose run is
## under way, or that was cleared before, stays open.
static func missing(id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var h: Variant = Run.data.get("halls")
	if h is Dictionary and ((h.get("runs", {}) as Dictionary).has(id) or (h.get("done", {}) as Dictionary).has(id)):
		return out
	var needs: Dictionary = Content.dict("hall_gates", "halls")[id].get("needs", {})
	for sk: String in needs:
		if Run.skill(sk) < int(needs[sk]):
			out.append("%s %d (you have %d)" % [Craft.SKILLS[sk].name, int(needs[sk]), Run.skill(sk)])
	return out


## What the prompt at the door says: ENTER, or the levels still wanted.
static func prompt(id: String) -> String:
	var lacks := missing(id)
	if lacks.is_empty():
		return "ENTER"
	return "NEEDS " + ", ".join(Array(lacks).map(func(l: String) -> String: return l.get_slice(" (", 0).to_upper()))


## Twice a second for each entrance: its meshes are made in time, it is put on the map when seen, and its door warns.
static func _watch(ow: Node3D, e: Dictionary) -> void:
	var d: float = (e.pos as Vector3).distance_to(ow.hero_pos)
	var gate: Dictionary = Content.dict("hall_gates", "halls")[e.hall]
	if d < NEAR and not e.has("built"):
		e.built = true
		var own := "res://land/gate_look.gd"  # on the desktop tier each hall's entrance is its own
		if not (Run.Quality.land() and ResourceLoader.exists(own) and bool((load(own) as GDScript).call(&"build", ow, e))):
			(load("res://scripts/dungeon_gate_look.gd") as GDScript).call(&"build", e.node, str(gate.kit))
	if d < SIGHT:
		e.label = door_words(e.hall)
		if not _kept("found").has(e.hall):
			if not known(e.hall) and not Run.data.quests.is_empty():  # a new game's first words are about Elder Maren
				Run.captions.append("A red gate, off the road. It is marked on your map.")
			find(e.hall)
	var at_door := d < 4.0
	if at_door and not e.get("at_door", false) and int(gate.level) - Run.combat_level() >= SHORT and clears(e.hall) == 0 and missing(e.hall).is_empty():
		Run.captions.append("The charms on this door are old and strong. Combat level %d would be safer; yours is %d." % [int(gate.level), Run.combat_level()])
	e.at_door = at_door


# ---------------------------------------------------------------- what is known of a hall (Quests, the map, the trail)

## Whether the hall has an entrance on this land.
static func stands(id: String) -> bool:
	var gate: Dictionary = Content.dict("hall_gates", "halls").get(id, {})
	return not gate.is_empty() and not (gate.has("needs_place") and _place(str(gate.needs_place)).is_empty())


## Where a hall's entrance is, for the ember trail and the map; `key` is "hall_<id>". {} when it does not stand.
static func place(key: String) -> Dictionary:
	var id := key.trim_prefix("hall_")
	if not stands(id):
		return {}
	var p := spot(Content.dict("hall_gates", "halls")[id])
	return {"id": key, "pos": Vector2(p.x, p.z), "label": str(Content.dict("hall_gates", "halls")[id].name), "r": 3.0}


static func _kept(what: String) -> Dictionary:
	var h: Variant = Run.data.get("halls")
	var d: Variant = h.get(what) if h is Dictionary else null
	return d if d is Dictionary else {}


static func clears(id: String) -> int:
	return int(_kept("done").get(id, {}).get("clears", 0))


## Seen, told of (its quest is open, or another hall's keepsake named it), or cleared.
static func known(id: String) -> bool:
	return _kept("found").has(id) or clears(id) > 0 or Quests.started(str(Content.dict("hall_gates", "halls")[id].get("quest", "")))


static func find(id: String) -> void:
	if not (Run.halls().get("found") is Dictionary):
		Run.halls()["found"] = {}
	Run.halls().found[id] = true


## The words over a door: its name, its level beside the hero's, and once cleared the seals held.
static func door_words(id: String) -> String:
	var gate: Dictionary = Content.dict("hall_gates", "halls")[id]
	var out := "%s  •  level %d, you are %d" % [gate.name, int(gate.level), Run.combat_level()]
	if clears(id) > 0:
		var n: int = (_kept("done")[id].get("seals", []) as Array).size()
		out += "  •  cleared, %s" % ("no seals yet" if n == 0 else "%d of 4 seals" % n)
	return out


## The halls known, on the land's map (world_hud_map.gd): a small red gate each, a jade dot once cleared and a pip for
## each seal, and a ring round the one the embers lead to. `at` turns a spot of the land into one of the screen.
static func draw_marks(h: WorldHud, at: Callable) -> void:
	for id in Content.dict("hall_gates", "halls"):
		if not stands(id) or Content.dict("hall_gates", "halls")[id].get("test", false) or not known(id):
			continue
		var pl := place(id)
		var c: Vector2 = at.call(pl.pos.x, pl.pos.y)
		for pass_n in 2:  # its dark edge, then the gate
			var grow := 2.0 * (1 - pass_n)
			var col := RED if pass_n == 1 else Color(0, 0, 0, 0.8)
			for r: Rect2 in [Rect2(-11, -10, 22, 3.5), Rect2(-8, -4, 16, 2.5), Rect2(-7, -8, 3, 17), Rect2(4, -8, 3, 17)]:
				h.draw_rect(Rect2(c + r.position, r.size).grow(grow), col)
		if clears(id) > 0:
			h.draw_circle(c + Vector2(0, 4), 3.0, JADE)
			var seals: Array = _kept("done")[id].get("seals", [])
			for i in 4:
				h.draw_circle(c + Vector2(-9 + i * 6, 14), 2.6, Color(0, 0, 0, 0.8))
				h.draw_circle(c + Vector2(-9 + i * 6, 14), 1.8, JADE if i < seals.size() else Color(0.45, 0.45, 0.45))
		var gd: Variant = h.world.get("guide")
		if gd != null and gd.hall == pl.id:
			h.draw_arc(c, 17.0, 0.0, TAU, 24, Color(1.0, 0.42, 0.1), 2.5)
		# A hall under a named place (the stone circle) writes its name under its mark: the place's own name is above.
		var row: Dictionary = Content.dict("hall_gates", "halls")[id]
		var under := str(row.get("place", row.get("needs_place", ""))) != ""
		h._text("%s, level %d" % [pl.label, int(row.level)], c + Vector2(0, (30 if clears(id) > 0 else 24) if under else -17), 13, Color(1.0, 0.72, 0.62))


## A tap on a hall's mark sends the ember trail there, and a second one back to the story. True when it was a mark.
static func tap(h: WorldHud, pos: Vector2, at: Callable) -> bool:
	for id in Content.dict("hall_gates", "halls"):
		if stands(id) and known(id) and pos.distance_to(at.call(place(id).pos.x, place(id).pos.y)) < 24.0:
			h.world.guide.lead_to("hall_" + str(id))
			return true
	return false


static func enter(ow: Node3D, e: Dictionary) -> void:
	var lacks := missing(str(e.hall))
	if not lacks.is_empty():
		# Said at once, over whatever was being said, and once however often E is pressed.
		var line := "The charms on this door hold. %s wants %s." % [str(Content.dict("hall_gates", "halls")[e.hall].name), ", ".join(lacks)]
		if ow.hud._caption != line:
			Run.captions.erase(line)
			Run.captions.push_front(line)
			ow.hud._caption = ""
		Sfx.ui("locked")
		return
	ow._leaving = true
	var back: Vector3 = ow.mover.free_near(ow.hero_pos)
	Run.data.ow_x = back.x
	Run.data.ow_z = back.z
	ow.mover.reset_motion()
	Run.halls()["here"] = str(e.hall)
	Run.save()
	Sfx.ui("door")
	ow.get_tree().change_scene_to_file.call_deferred(Run.home_scene())
