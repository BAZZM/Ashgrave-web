extends RefCounted
## ---- Home building test (tools/check.js scenario `build`): `--autoplay=gather --build-test`. Builds a one-cell house
## (floor, two timber walls, a stone wall, a doorway, a thatch roof, a campfire) on open land through overworld_build.gd's
## own rules, then checks costs, the rules that refuse, blocking, walking in through the door, taking pieces down and a
## save round trip. Prints "BUILD <name> k=v" per check and "BUILD done" ("BUILD fail ..." when no site is found).

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("BUILD %s ok=%s %s" % [name, ok, kv])


func _mats() -> Dictionary:
	return {"oak_log": Run.mat("oak_log"), "copper_ore": Run.mat("copper_ore"), "marigold": Run.mat("marigold")}


## Walk with the stick forward along d for secs (game time), from where the hero stands.
func _walk(from: Vector3, d: Vector3, secs: float) -> void:
	bots._ar_put(from, atan2(-d.x, -d.z))
	await bots._ar_ready(from)
	bots._ar_step(1.0 / 60.0, Vector2.ZERO, true)
	var t := 0.0
	while t < secs:
		bots._ar_step(1.0 / 60.0, Vector2(0, -1), true)
		t += 1.0 / 60.0


func run() -> void:
	Engine.time_scale = 1.0
	var b = ow.builder()
	Run.data.builds = []
	b.load_saved()
	for m in ["oak_log", "copper_ore", "marigold", "hide"]:
		Run.data.mats[m] = 40
	# A site: a cell whose floor, four edges and the step outside the door are all allowed.
	var site := Vector2i(999, 999)
	ow.hero_pos = Vector3(0, 0, -400)
	for r in range(16, 40):
		for k in 16:
			var a := TAU * k / 16.0
			var cx := floori(cos(a) * r)
			var cz := floori(sin(a) * r) - 2
			var ok: bool = b.why_not(["floor", cx, cz, 0]) == "" and b.why_not(["wall", cx, cz, 0]) == "" and b.why_not(["wall", cx, cz + 1, 0]) == "" \
				and b.why_not(["wall", cx, cz, 1]) == "" and b.why_not(["wall", cx + 1, cz, 1]) == "" and b.why_not(["floor", cx - 1, cz, 0]) == ""
			if ok:
				site = Vector2i(cx, cz)
				break
		if site.x != 999:
			break
	if site.x == 999:
		print("BUILD fail no site")
		ow.get_tree().quit()
		return
	var cx := site.x
	var cz := site.y
	_say("site", true, "cell=%d,%d at=%.0f,%.0f biome=%s" % [cx, cz, cx * 4 + 2, cz * 4 + 2, Land.biome(cx * 4 + 2, cz * 4 + 2)])
	var m0 := _mats()
	var pieces := [["floor", cx, cz, 0], ["wall", cx, cz, 0], ["stone", cx, cz + 1, 0], ["door", cx, cz, 1], ["wall", cx + 1, cz, 1],
		["roof", cx, cz, 0], ["fire", cx * 4 + 3, cz * 4 + 3, 0]]
	var whys: Array = []
	for p in pieces:
		whys.append(b.add(p))
	var all_ok := whys.all(func(w): return w == "")
	_say("place", all_ok and (Run.data.builds as Array).size() == 7, "whys=%s" % [whys])
	var m1 := _mats()
	# floor 3 + walls 3+3 + door 2 + roof 2 + fire 2 = 15 oak; stone 4 copper; roof 2 marigold.
	_say("cost", m0.oak_log - m1.oak_log == 15 and m0.copper_ore - m1.copper_ore == 4 and m0.marigold - m1.marigold == 2, "spent=%s" % [[m0.oak_log - m1.oak_log, m0.copper_ore - m1.copper_ore, m0.marigold - m1.marigold]])
	var twice: String = b.add(["wall", cx, cz, 0])
	var town: String = b.why_not(["floor", 0, 4, 0])
	var bare: String = b.why_not(["roof", cx + 5, cz + 5, 0])
	Run.data.mats.oak_log = 0
	var poor: String = b.why_not(["wall", cx + 3, cz + 3, 0])
	Run.data.mats.oak_log = 40
	_say("refuse", twice != "" and town != "" and bare != "" and poor.begins_with("Needs"), "twice='%s' town='%s' bare_roof='%s' poor='%s'" % [twice, town, bare, poor])
	var nx := cx * 4.0 + 2.0
	var nz := cz * 4.0
	var blocked_wall: bool = ow.terrain._blocked(Vector3(nx, 0, nz))
	var open_door: bool = not ow.terrain._blocked(Vector3(cx * 4.0, 0, cz * 4.0 + 2.0))
	var top: float = b.floor_top(nx, nz + 2.0)
	_say("block", blocked_wall and open_door, "wall=%s door_open=%s" % [blocked_wall, open_door])
	var station := false
	for e in ow.ents:
		if String(e.id).begins_with("build_") and e.skill == "cooking":
			station = true
	_say("station", station)
	# In through the doorway (west), then on into the north wall: inside, on the floor, and stopped by the wall.
	await _walk(Vector3(cx * 4.0 - 3.0, 0, cz * 4.0 + 2.0), Vector3(1, 0, 0), 1.2)
	var inside: bool = ow.hero_pos.x > cx * 4.0 + 0.8
	var on_floor: bool = absf(ow.hero_pos.y - top) < 0.15
	_say("door", inside and on_floor, "x=%.2f past=%.2f y=%.2f floor=%.2f" % [ow.hero_pos.x, cx * 4.0 + 0.8, ow.hero_pos.y, top])
	await _walk(Vector3(cx * 4.0 + 1.2, 0, cz * 4.0 + 1.5), Vector3(0, 0, -1), 1.5)
	_say("wall", ow.hero_pos.z > cz * 4.0 + 0.2, "z=%.2f wall=%.2f" % [ow.hero_pos.z, cz * 4.0])
	# The save: through JSON and back, the same pieces and the same blocking.
	var before := JSON.stringify(Run.data.builds)
	Run.data.builds = JSON.parse_string(before)
	b.load_saved()
	_say("save", JSON.stringify(Run.data.builds) == before and ow.terrain._blocked(Vector3(nx, 0, nz)), "pieces=%d" % (Run.data.builds as Array).size())
	# Taking down: walls go while the roof keeps two; the last two wait for the roof; everything pays back in full.
	var list: Array = Run.data.builds
	var m2 := _mats()
	var w1: String = b.take(list.find(["wall", cx, cz, 0]))
	var w2: String = b.take(list.find(["stone", cx, cz + 1, 0]))
	var held: String = b.take(list.find(["door", cx, cz, 1]))
	var roof_gone: String = b.take(list.find(["roof", cx, cz, 0]))
	var door_gone: String = b.take(list.find(["door", cx, cz, 1]))
	var m3 := _mats()
	_say("take", w1 == "" and w2 == "" and held != "" and roof_gone == "" and door_gone == "" and m3.oak_log - m2.oak_log == 7 and m3.copper_ore - m2.copper_ore == 4
		and m3.marigold - m2.marigold == 2 and not ow.terrain._blocked(Vector3(nx, 0, nz)) and (Run.data.builds as Array).size() == 3,
		"held='%s' back=%s left=%d" % [held, [m3.oak_log - m2.oak_log, m3.copper_ore - m2.copper_ore, m3.marigold - m2.marigold], (Run.data.builds as Array).size()])
	print("BUILD done")
