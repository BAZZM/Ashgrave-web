extends RefCounted
## ---- The check of who comes to live in Ballusbag (homecoming.gd; tools/check.js scenario `home`): `--autoplay=gather --home-test`.
## Nobody and no banner in a fresh land, somebody at LESS BOOKY, the banner at the top, each told of once; everyone has free ground
## and a figure; a talk is theirs, moves on the next time, and gives its gift once. Prints "HOME <name> ok=" lines and "HOME done".

const Booky := preload("res://scripts/overworld_booky.gd")
const LAMPS := [Vector2(40, 7.5), Vector2(-5, 15)]  # where Nora's lamp may be planted (elflamps.gd SEED_AT): nobody stands in its way

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("HOME %s ok=%s %s" % [name, ok, kv])


func _frames(n: int) -> void:
	for i in n:
		await ow.get_tree().process_frame


func run() -> void:
	for i in 900:
		if ow.hud._scroll_here() and ow.slips != null and ow.slips.home != null:
			break
		await ow.get_tree().process_frame
	if ow.slips == null or ow.slips.home == null:
		_say("here", false)
		print("HOME done")
		return
	var home: Node3D = ow.slips.home
	home.look()
	_say("fresh", home.ents.is_empty() and home.flags.is_empty(), "%d %d" % [home.ents.size(), home.flags.size()])
	Run.captions.clear()
	Run.data.bk["forest"] = [0, 6]
	home.look()
	home.look()
	_say("comes", home.ents.keys() == ["forest"] and home.flags.is_empty() and Run.captions.size() == 1, str(Run.captions))
	Run.captions.clear()
	Run.data.bk["forest"] = [0, 12]
	home.look()
	home.look()
	_say("banner", home.flags.keys() == ["forest"] and Run.captions.size() == 1, str(Run.captions))
	Run.data.cinders = 1
	for b in Booky.REGIONS:
		Run.data.bk[b] = [0, 12]
	bots._ag_place(Vector3(4, 0, 24), Vector3(0, 0, -1))
	await _frames(20)
	home.look()
	_say("all", home.ents.size() == Booky.REGIONS.size() and home.flags.size() == Booky.REGIONS.size())
	var bad := PackedStringArray()
	for b: String in home.ents:
		var p := Vector2(home.ents[b].pos.x, home.ents[b].pos.z)
		for a in 9:
			var q := p + (Vector2.ZERO if a == 8 else Vector2.from_angle(TAU * a / 8.0) * 0.9)
			if ow.terrain._blocked(Vector3(q.x, Land.walk_height(q.x, q.y), q.y)):
				bad.append("%s is in something" % b)
				break
		for l: Vector2 in LAMPS:
			if p.distance_to(l) < 5.0:
				bad.append("%s is where a lamp may go" % b)
		for pl in Land.PLACES:
			if p.distance_to(pl.pos) < 3.0:
				bad.append("%s stands on %s" % [b, pl.get("id", pl.type)])
	_say("ground", bad.is_empty(), ", ".join(bad))
	for i in 14:
		home.look()
		await _frames(2)
	_say("figures", home.ents.values().all(func(e: Dictionary) -> bool: return e.node.get_child_count() == 1 and FighterVisual.foe_is_rig("npc_" + str(e.id))))
	# A talk: walk up, press, read to the end; again; the gift once.
	var row: Dictionary = home.rows().forest
	var gift: String = row.gift.keys()[0]
	var had := Run.mat(gift)
	var heard: Array = []
	for turn in 2:
		bots._ag_place(Vector3(row.at[0] + 1.6, 0, row.at[1]), Vector3(-1, 0, 0))
		await _frames(12)
		bots._ar_surr = true  # the robot has the hero: only now may the land say who is in reach
		ow.interaction._check_surroundings(0.0)
		bots._ar_surr = false
		ow.interact()
		await _frames(3)
		if ow.hud.screen == "talk":
			heard.append([ow.hud._talk.name, ow.hud._talk.lines[0]])
			ow.hud._close()
		await _frames(3)
	_say("talk", heard.size() == 2 and heard[0] == [row.name, row.say[0][0]] and heard[1] == [row.name, row.say[1][0]], str(heard))
	_say("gift", Run.mat(gift) == had + int(row.gift[gift]) and Run.data.flags.has("home_forest"), "%d to %d" % [had, Run.mat(gift)])
	print("HOME done")
