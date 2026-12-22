extends RefCounted
## ---- Clan test (tools/check.js scenario `clan`): `--autoplay=gather --clan-test`. Asks how much of the land may be
## claimed, plants a banner through overworld_clan.gd, then checks the camp (fence, gate, vault), the vault's rules, a save
## round trip and giving the land up. Prints "CLAN <name> ok=" per check and "CLAN done" ("CLAN fail ..." when no land is found).

const Clan := preload("res://scripts/clan.gd")

var bots
var ow


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("CLAN %s ok=%s %s" % [name, ok, kv])


func _walk(from: Vector3, d: Vector3, secs: float) -> void:
	bots._ar_put(from, atan2(-d.x, -d.z))
	await bots._ar_ready(from)
	bots._ar_step(1.0 / 60.0, Vector2.ZERO, true)
	var t := 0.0
	while t < secs:
		bots._ar_step(1.0 / 60.0, Vector2(0, -1), true)
		t += 1.0 / 60.0


## The rules alone, on a dictionary of their own: no world, no save.
func _rules() -> void:
	var s := {}
	var f := {"do": "found", "by": "a", "by_name": "A", "name": "  Low   Moon!! ", "mask": "fox", "cord": "pine", "square": [1, 2], "gate": 1, "vault_at": [25, 45]}
	var short := f.duplicate()
	short.name = "x"
	var no_name: String = Clan.act(s, short, 100)
	var founded: String = Clan.act(s, f, 100)
	var twice: String = Clan.act(s, f, 101)
	s.members.b = {"name": "B", "rank": "member", "take": false}
	var put: String = Clan.act(s, {"do": "put", "by": "b", "id": "oak_log", "n": 30}, 102)
	var full: String = Clan.act(s, {"do": "put", "by": "b", "id": "oak_log", "n": 171}, 103)
	var held: String = Clan.act(s, {"do": "take", "by": "b", "id": "oak_log", "n": 5}, 104)
	var stranger: String = Clan.act(s, {"do": "take", "by": "c", "id": "oak_log", "n": 5}, 105)
	var less: String = Clan.act(s, {"do": "take", "by": "a", "id": "oak_log", "n": -5}, 106)
	var took: String = Clan.act(s, {"do": "take", "by": "a", "id": "oak_log", "n": 30}, 107)
	var not_yours: String = Clan.act(s, {"do": "leave", "by": "b"}, 108)
	_say("rules", no_name != "" and founded == "" and twice != "" and s.name == "Low Moon" and put == "" and full != "" and held != "" and stranger != "" and less != ""
		and took == "" and s.vault.items.is_empty() and s.log.size() == 2 and not_yours != "" and s.safe_until == 100 + Clan.SAFE, "name='%s' log=%s" % [s.name, s.log])


func run() -> void:
	Engine.time_scale = 1.0
	_rules()
	Run.data.builds = []
	Run.data.clan = {}
	var c = ow.clans()
	# How much of the land may be claimed, and the free square nearest the start.
	var free: Array = []
	var asked := 0
	for x in range(-11, 11):
		for z in range(-13, 10):
			asked += 1
			if c.site_why([x, z]) == "":
				free.append([x, z])
	free.sort_custom(func(a, b): return Vector2(a[0], a[1] - 1).length() < Vector2(b[0], b[1] - 1).length())
	_say("land", free.size() >= 40, "free=%d of %d nearest=%s" % [free.size(), asked, free.slice(0, 3)])
	var sq: Array = []
	var middle := Vector3.ZERO
	for q in free.slice(0, 12):
		middle = Vector3((q[0] + 0.5) * 20.0, 0, (q[1] + 0.5) * 20.0)
		bots._ar_put(middle, 0.0)
		await bots._ar_ready(middle)
		if c.site_why(q) == "":
			sq = q
			break
	if sq.is_empty():
		print("CLAN fail no site")
		ow.get_tree().quit()
		return
	# Town land is refused, and refusing leaves no clan behind.
	bots._ar_put(Vector3(4, 0, 30), 0.0)
	c.start("Low Moon", "fox", "pine")
	var town: String = c.plant()
	_say("refuse", town != "" and not c.has() and c.planting, "town='%s'" % town)
	var wild := {"type": "foe", "home": middle, "node": null}
	var was_wild: bool = c.keep(wild)
	var t0 := Time.get_ticks_msec()
	bots._ar_put(middle, 0.0)
	c.start("Low Moon", "fox", "pine")
	var lit: String = c.prompt()
	var no: String = c.plant()
	var st: Dictionary = Run.data.clan
	_say("found", lit == "PLANT BANNER" and no == "" and c.has() and not c.planting and st.claims == [sq] and ow.build.camp.size() == 22, "why='%s' square=%s gate=%d vault=%s ms=%d" % [no, sq, st.get("gate", -1), st.vault.at, Time.get_ticks_msec() - t0])
	_say("wild", was_wild and not c.keep(wild) and c.keep({"type": "foe", "home": middle + Vector3(40, 0, 0), "node": null}))
	# The gate looks north (yaw 0): the fence stops a walk east, and the gate lets one out.
	var x0: float = sq[0] * 20.0
	var z0: float = sq[1] * 20.0
	var shut := 0
	var pieces: Array = ow.build.camp
	for p in pieces:
		var at: Vector2 = ow.build.centre(p)
		if p[0] == "pale" and ow.terrain._blocked(Vector3(at.x, 0, at.y)):
			shut += 1
	var open: bool = not ow.terrain._blocked(Vector3(x0 + 10.0, 0, z0))
	await _walk(Vector3(x0 + 10.0, 0, z0 + 2.5), Vector3(0, 0, -1), 1.0)
	var out_z: float = ow.hero_pos.z
	_say("camp", shut == 19 and open and out_z < z0 - 1.0, "fence=%d gate_open=%s out_to=%.1f line=%.0f" % [shut, open, out_z, z0])
	# The vault, by its prompt; then goods in and out.
	var ve: Dictionary = c.ents[1] if c.ents[1].type == "clan_vault" else c.ents[0]
	var by: Vector3 = ow.mover.free_near(ve.pos + Vector3(0, 0, 1.9))
	bots._ar_put(by, 0.0)
	await bots._ar_ready(by)
	bots._ar_surr = true  # the bot holds this check off while it drives
	ow.interaction._check_surroundings(0.0)
	bots._ar_surr = false
	var near: String = ow.near.get("type", "")
	Run.data.mats = {"oak_log": 250, "hide": 7}
	var a: String = c.move("hide", 5, true)
	var b: String = c.move("oak_log", 1 << 30, true)
	var full: String = c.move("oak_log", 1, true)
	var kept := [Run.mat("oak_log"), Run.mat("hide"), Clan.stored(st)]
	var d: String = c.move("hide", 2, false)
	_say("vault", near == "clan_vault" and a == "" and b == "" and full != "" and kept == [55, 2, 200] and d == "" and Run.mat("hide") == 4, "near=%s at=%s vault=%s aloft=%s kept=%s full='%s'" % [near, by, ve.pos, ow.mover.aloft(), kept, full])
	# The save: through JSON and back, the same clan and the same fence; a broken one is no clan and no error.
	var before := JSON.stringify(Run.data.clan)
	Run.data.clan = JSON.parse_string(before)
	c.load_saved()
	var same := JSON.stringify(Run.data.clan) == before
	var broken: Dictionary = Clan.clean({"v": 1, "name": "x"})
	_say("save", same and broken.is_empty() and ow.build.camp == pieces and "\"clan\"" in JSON.stringify(Run.data), "bytes=%d" % before.length())
	# The player cannot take the camp apart, nor build over its fence.
	for m in ["oak_log"]:
		Run.data.mats[m] = 60
	var over: String = ow.build.why_not(["fence", sq[0] * 5, sq[1] * 5, 0])
	_say("own", ow.build.take(0) != "" and over == "Something is built there", "over='%s'" % over)
	var logs := Run.mat("oak_log")
	var left: String = c.leave()
	_say("leave", left == "" and not c.has() and c.ents.is_empty() and ow.build.camp.is_empty() and Run.mat("oak_log") == logs + 195 and not ow.terrain._blocked(Vector3(x0 + 2.0, 0, z0)), "logs=%d" % Run.mat("oak_log"))
	print("CLAN done")
