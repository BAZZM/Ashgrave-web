extends RefCounted
## ---- Raid test (tools/check.js scenario `raid`): `--autoplay=gather --start=raid --raid-test`. Runs raids on the test
## start's camp through raid.gd: one with nobody home (the wall falls, the vault is emptied, the banner goes, the clan may
## plant again), one where the cannon is spiked, one fought by a bot in the hero's place, and the hero's own feet and
## blows. Prints "RAID <name> ok=" per check and "RAID done".

const Clan := preload("res://scripts/clan.gd")

var bots
var ow
var raid


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("RAID %s ok=%s %s" % [name, ok, kv])


func _camp() -> void:
	(load("res://scripts/test_start.gd") as GDScript)._camp(Run.data)
	ow.clan.load_saved()


## Ticks of the raid, a few hundred to a frame, until it is over or `stop` says so. Returns the events' names in order.
func _run(most: int, stop := Callable()) -> void:
	for i in most:
		if not raid.on() or (stop.is_valid() and stop.call()):
			return
		raid.tick()
		if i % 60 == 59:
			raid._show(0.1) if raid.on() else null
			await ow.get_tree().process_frame


func run() -> void:
	Engine.time_scale = 1.0
	raid = ow.raid
	if raid == null or not ow.clan.has():
		print("RAID fail no camp")
		ow.get_tree().quit()
		return
	raid.calls = false
	var st: Dictionary = Run.data.clan
	var held: int = Clan.stored(st)
	_say("camp", st.stage == 1 and held == 204 and ow.clan.site_why(st.claims[0]) == "" and ow.build.camp.size() == 22, "stage=%d vault=%d site='%s'" % [st.stage, held, ow.clan.site_why(st.claims[0])])

	# Nobody home.
	bots._ar_put(Land.START, 0.0)
	await bots._ar_ready(Land.START)
	raid.strength = 3
	var t0 := Time.get_ticks_msec()
	raid.begin(7)
	var ms := Time.get_ticks_msec() - t0
	await _run(2500)
	var r: Dictionary = raid.report
	var lost := 0
	for m in r.get("lost", {}):
		lost += int(r.lost[m])
	_say("empty", not raid.on() and r.broke == ["timber"] and r.banner and lost == held and r.falls == 0 and st.is_empty() and not ow.clan.has(), "ms=%d secs=%d shots=%d lost=%d from=%s" % [ms, r.secs, r.shots, lost, r.from])
	print("RAID text %s" % " | ".join(raid.lines()))
	raid._close_report()
	_say("again", ow.clan.planting and ow.clan.draft.name == "Night Herons" and raid.report.is_empty() and raid.strength == 3)
	ow.clan.cancel()
	_camp()

	# The cannon spiked with one raider left, off balance beside it.
	raid.begin(8)
	await _run(900, func() -> bool: return raid.rules.phase == "siege")
	for id in raid.rules.crew.keys().slice(1):
		raid.rules._drop(id)
	var only: Dictionary = raid.sim.players[raid.rules.crew.keys()[0]]
	only.act = "stag"
	only.a1 = raid.sim.tick + 60
	var gun: Vector3 = raid._spot(raid.rules._gun_at()) + Vector3(1.6, 0, 0)
	bots._ar_put(gun, 0.0)
	await bots._ar_ready(gun)
	raid.tick()
	var asked: String = raid.prompt()
	raid.interact()
	await _run(1500)
	r = raid.report
	_say("spike", asked == "SPIKE" and r.spiked and (r.lost as Dictionary).is_empty() and not r.banner and Clan.stored(Run.data.clan) == held and raid.strength == 4, "prompt=%s spiked=%s lost=%s" % [asked, r.spiked, r.lost])
	raid._close_report()

	# The hero's own feet: the rules follow them, a blow holds them, and a raider is hurt by it.
	_camp()
	raid.strength = 1
	raid.begin(9)
	await _run(260)
	var foe: Dictionary = raid.sim.players[raid.rules.crew.keys()[0]]
	var by: Vector3 = ow.mover.free_near(raid._spot(Vector2i(foe.x, foe.z)) + Vector3(2.4, 0, 0))
	bots._ar_put(by, 0.0)
	await bots._ar_ready(by)
	raid.tick()
	var p: Dictionary = raid.sim.players["me"]
	var follows: bool = Vector2(p.x * 0.01 - ow.hero_pos.x, p.z * 0.01 - ow.hero_pos.z).length() < 0.6
	var hp: int = foe.hp
	var held_feet := false
	for i in 40:
		raid.fight.swing("light")
		raid.tick()
		held_feet = held_feet or raid.pace() == 0.0
		if foe.hp < hp:
			break
	_say("feet", follows and held_feet and foe.hp < hp, "follows=%s held=%s foe=%d" % [follows, held_feet, foe.hp])
	# The hero has more health than the raiders, who keep the war's own.
	var mine: Dictionary = raid.sim.players[raid.ME]
	_say("health", raid.sim.full(mine) == int(raid.Rules.RAID.hero_hp) and raid.sim.full(foe) == int(raid.Rules.HP_MAX) and raid.sim.full(mine) > raid.sim.full(foe), "hero=%d raider=%d" % [raid.sim.full(mine), raid.sim.full(foe)])

	# A bot in the hero's place, against one raider: it wins one of three.
	var won := false
	var tries := 0
	while raid.on() and not won and tries < 3:
		tries += 1
		raid.auto = true
		p.erase("hx")
		p.erase("hz")
		var hand: RefCounted = (load("res://scripts/war_bot.gd") as GDScript).new(raid.sim, "me", {})
		hand.way = raid.rules._way
		hand.skill = 80
		for i in 3000:
			if not raid.on():
				break
			hand.prey = raid.rules.crew.keys()[0] if not raid.rules.crew.is_empty() else ""
			hand.think()
			raid.tick()
			if i % 60 == 59:
				await ow.get_tree().process_frame
		won = raid.report.downed == 1 and not raid.report.banner
		if not won and tries < 3:
			raid._close_report()
			ow.clan.cancel()
			_camp()
			raid.begin(20 + tries)
			p = raid.sim.players["me"]
	raid.auto = false
	_say("fight", won, "tries=%d downed=%d falls=%d" % [tries, raid.report.downed, raid.report.falls])
	raid.report = {}

	# Short of power, with outer land: a raider stakes the edge of it; the band's own losses let the hero take it back.
	_camp()
	Run.data.rival = {}
	var c = ow.clan
	var had: Array = Run.data.clan.claims.duplicate(true)
	var bad: Array = had.slice(1).filter(func(q): return c.land.ground(q) != "")
	var room := Clan.room(Run.data.clan)
	raid.strength = 2
	bots._ar_put(Land.START, 0.0)
	await bots._ar_ready(Land.START)
	raid.begin(31)
	await _run(900, func() -> bool: return raid.rules.phase == "siege")
	var safe: int = Run.data.clan.claims.size()
	raid.rules._downed({"p": "me", "by": "r0", "x": 0, "z": 0})
	await _run(900, func() -> bool: return raid.rules.rep.land > 0 or raid.rules.clan.is_empty())
	var lost_sq: Array = Run.data.rival.claims.duplicate(true)
	print("RAID stake begun=%s at %d s phase=%s" % [had, raid.sim.tick / 10 if raid.on() else -1, raid.rules.phase if raid.on() else "over"])
	var sq_ok: bool = safe == had.size() and lost_sq.size() == 1 and lost_sq[0] in had and Run.data.clan.claims.size() == had.size() - 1
	if not sq_ok:
		_say("stake", false, "claims=%s" % [Run.data.clan.get("claims", [])])
		print("RAID done")
		return
	for id in raid.rules.crew.keys():
		raid.rules._gone(id)
	raid.tick()
	raid.report = {}
	for i in 4:
		Clan.act(Run.data.rival, {"do": "died", "by": "band"}, 0)
	Clan.act(Run.data.clan, {"do": "rest", "by": c.me(), "n": 100}, 0)
	var on := Vector3(lost_sq[0][0] * 20.0 + 10.0, 0, lost_sq[0][1] * 20.0 + 10.0)
	bots._ar_put(on, 0.0)
	await bots._ar_ready(on)
	c.land.start()
	c.tick()
	var said: String = c.prompt()
	ow.interact()
	_say("stake", bad.is_empty() and had.size() == 3 and room == 800 and sq_ok and said == "TAKE BACK" and Run.data.rival.claims.is_empty() and Run.data.clan.claims.size() == 3, "bad=%s lost=%s said=%s why=%s" % [bad, lost_sq, said, c.why])
	c.cancel()

	await _away()

	# The robbery in the clan's log, through a save.
	_camp()
	Clan.act(Run.data.clan, {"do": "rob", "by": "r0", "by_name": "Hollow Reed", "goods": {"hide": 5}}, 10)
	Clan.act(Run.data.clan, {"do": "rob", "by": "r0", "by_name": "Hollow Reed", "goods": {"hide": 500}}, 12)
	Run.data.clan = JSON.parse_string(JSON.stringify(Run.data.clan))
	ow.clan.load_saved()
	_say("log", (Run.data.clan.log as Array)[-1] == [10, "Hollow Reed", "robbed", "hide", 18] and not (Run.data.clan.vault.items as Dictionary).has("hide"), "last=%s" % [Run.data.clan.log[-1]])
	_tales()
	print("RAID done")


func _bag(kinds: Dictionary) -> int:
	var n := 0
	for m in kinds:
		n += int(Run.data.mats.get(m, 0))
	return n


func _hero(p: Vector3) -> void:
	bots._ar_put(p, 0.0)
	await bots._ar_ready(p)
	raid.tick() if raid.on() else null


## The rival's own camp: every spot it may stand on is free; its ward and walls keep the hero out; a guard sees them; the
## cannon opens the wall; goods taken are lost when downed and kept once away; without its banner the band has no camp.
func _away() -> void:
	_camp()
	Run.data.rival = {}
	raid.report = {}
	var homes: Array = raid.Rules.CAMP.homes
	var bad: Array = []
	for i in homes.size():
		Run.data.rival = {}
		ow.clan._show()
		var q: Array = homes[i][0]
		await _hero(Vector3(q[0] * 20.0 + 10.0, 0, q[1] * 20.0 + 10.0))
		var why: String = ow.clan.site_why(q)
		if why != "":
			bad.append([q, why])
			continue
		raid.settle(i)
		var v: Array = homes[i][2]
		if not Clan.edge(Run.data.rival).size() == 20 or not ow.wards.size() == 1 or not raid._land(v[0] * 100, v[1] * 100):
			bad.append([q, "camp"])
	_say("homes", bad.is_empty(), "bad=%s" % [bad])

	# On foot from outside: seen by the guards, and not through the wall.
	Run.data.rival = {}
	raid.settle(1)
	var r: Dictionary = Run.data.rival
	var out: Vector2 = raid.Raid.SIDES[int(r.gate)]
	var mid := Vector3(r.claims[0][0] * 20.0 + 10.0, 0, r.claims[0][1] * 20.0 + 10.0)
	var by: Vector3 = ow.mover.free_near(mid + Vector3(out.x, 0, out.y) * 26.0)
	await _hero(by)
	var t0 := Time.get_ticks_msec()
	raid.visit(5)
	var ms := Time.get_ticks_msec() - t0
	var guards: int = raid.rules.crew.size()
	await _run(300, func() -> bool: return raid.rules.phase == "alarm")
	var seen: bool = raid.on() and raid.rules.phase == "alarm"
	var closest := func() -> float: return raid.rules.crew.keys().map(func(id): return Vector2(raid.sim.players[id].x * 0.01 - ow.hero_pos.x, raid.sim.players[id].z * 0.01 - ow.hero_pos.z).length()).min()
	await _run(200, func() -> bool: return closest.call() < 4.0)
	var near: float = closest.call()
	var gate_in := mid + Vector3(out.x, 0, out.y) * 8.0
	ow.hero_pos = mid + Vector3(out.x, 0, out.y) * 11.0
	var kept: bool = not ow.mover.is_free(gate_in)
	_say("guards", guards == 3 and seen and near < 4.0 and kept and r.seen, "guards=%d seen=%s nearest=%.1f ward=%s ms=%d" % [guards, seen, near, kept, ms])

	# Their bowman keeps the fighting step by the gate: up on it, behind the wall, out of a sword's reach from the ground.
	var posted := func() -> Array: return raid.rules.crew.keys().filter(func(id): return int(raid.sim.players[id].get("up", 0)) > 0)
	await _run(400, func() -> bool: return not posted.call().is_empty())
	var up_there: Array = posted.call()
	var post: Dictionary = raid.rules._post()
	var bowman: Dictionary = raid.sim.players[up_there[0]] if up_there.size() == 1 else {}
	var off := Vector2(bowman.x - post.at.x, bowman.z - post.at.y).length() if not bowman.is_empty() and not post.is_empty() else -1.0
	var lifted: float = (raid._figs[up_there[0]] as Node3D).get_meta("lift", 0.0) if up_there.size() == 1 and raid._figs.has(up_there[0]) else -1.0
	_say("post", up_there.size() == 1 and raid.rules.crew[up_there[0]].bow and int(bowman.up) == 290 and int(bowman.up) > int(raid.Rules.FIGHT.up) and off >= 0.0 and off <= 200.0
		and Vector2(post.at - raid.rules._mid).length() < 1000.0 and lifted > 0.0, "up=%s off=%.0f drawn=%.1f" % [bowman.get("up", -1), off, lifted])

	# The cannon, with the guards gone.
	for id in raid.rules.crew.keys():
		raid.rules._downed({"p": id, "by": "me", "x": 0, "z": 0})
	var power: int = Clan.power(r)
	var p: Dictionary = raid.sim.players["me"]
	p.act = ""
	p.hp = 100
	await _hero(by)
	Run.data.clan.gun = [roundi(by.x * 100.0), roundi(by.z * 100.0)]
	var asked: String = raid.prompt()
	var shots := 0
	var key: String = raid.rules.target(raid.cannon.at())
	while shots < 12 and key != "" and int(Clan.wall(r, key)[1]) > 0:
		raid.interact()
		raid.cannon.frame(3.0)
		raid.cannon.frame(3.0)
		shots += 1
		await _run(30)
	var c: Vector2i = raid.rules._mid_of(key) if key != "" else Vector2i.ZERO
	var gap := Vector3(c.x * 0.01, 0, c.y * 0.01)
	var side := Vector3(signf(gap.x - mid.x), 0, 0) if absf(gap.x - mid.x) > 9.0 else Vector3(0, 0, signf(gap.z - mid.z))
	await _hero(gap - side * 3.0)  # the land within is whole before it is asked
	ow.hero_pos = gap + side * 1.5
	var open: bool = ow.mover.is_free(gap) and ow.mover.is_free(gap - side)
	_say("cannon", asked == "FIRE" and shots >= 1 and shots < 12 and open, "prompt=%s shots=%d open=%s power=%d" % [asked, shots, open, power])

	# The vault: lost when downed, kept when away.
	var had: int = Clan.stored(r)
	var kinds: Dictionary = r.vault.items.duplicate()
	var bag := _bag(kinds)
	var at := Vector3(r.vault.at[0], 0, r.vault.at[1])
	var stand := at
	for i in 16:
		var o := at + Vector3(cos(i * PI / 8.0), 0, sin(i * PI / 8.0)) * 2.0
		if not ow.terrain._blocked(o):
			stand = o
			break
	await _hero(stand)
	asked = raid.prompt()
	raid.interact()
	await _run(25)
	var took: int = had - Clan.stored(r)
	raid.rules._downed({"p": "me", "by": "x", "x": 0, "z": 0})
	var back: bool = took > 0 and Clan.stored(r) == had and raid.rules.carry.is_empty()
	raid.interact()
	await _run(400, func() -> bool: return Clan.stored(r) == 0)
	var pull := mid
	for i in 16:
		var o := mid + Vector3(cos(i * PI / 8.0), 0, sin(i * PI / 8.0)) * 1.8
		if not ow.terrain._blocked(o):
			pull = o
			break
	if raid.on():
		await _hero(mid + Vector3(out.x, 0, out.y) * 80.0)
	var kept_goods: int = _bag(kinds) - bag
	_say("vault", asked == "ROB" and back and kept_goods == had and not raid.on(), "prompt=%s took=%d back=%s kept=%d of %d" % [asked, took, back, kept_goods, had])

	await _hero(pull)
	raid.visit(6)
	raid.tick()
	var few: int = raid.rules.crew.size()
	asked = raid.prompt()
	raid.interact()
	await _run(400)
	_say("banner", few == 0 and asked == "PULL DOWN" and not raid.on() and Run.data.rival.band and Run.data.rival.claims.is_empty() and Clan.power(Run.data.rival) == 0 and ow.wards.is_empty(), "guards=%d prompt=%s band=%s" % [few, asked, Run.data.rival.band])


## The bands' voices and the hero's war name (war_tales.gd): every band is whole, they spoke in the raids above, goods got
## home make a name, the banner's loss takes it, and a band that lost its camp makes way for the next.
func _tales() -> void:
	if not (ow.terrain.east() and ResourceLoader.exists("res://scripts/war_tales.gd")):
		_say("tales", false, "no war_tales.gd")
		return
	var t: GDScript = load("res://scripts/war_tales.gd")
	var bad: Array = []
	for name: String in t.BANDS:
		var b: Dictionary = t.BANDS[name]
		if not b.mask in Clan.MASKS or not Clan.CORDS.has(b.cord) or b.folk.size() < 5:
			bad.append(name)
		for i in b.arms.size():  # about as hard-hitting as the kit it takes the place of
			var kit: String = raid.Rules.RAID.kits[i].w
			if Items.exists(b.arms[i]) and absf(float(Items.info(b.arms[i]).damage) - float(Items.info(kit).damage)) > 0.36:
				bad.append("%s arms %d" % [name, i])
		for k in ["begun", "gun", "wall", "vault", "robbed", "banner", "spiked", "down", "leaving", "seen", "awall", "took", "fallen"]:
			if (b.get(k, []) as Array).size() < 2:
				bad.append("%s %s" % [name, k])
	var spoke: bool = raid.has_meta(&"spoke")
	Run.data.erase("war_name")
	t.heard(raid, {"e": "home", "n": 150})
	var got: String = raid.said
	t.heard(raid, {"e": "raid_fallen"})
	var was: String = Run.data.rival.name
	var word: String = raid._tale({"e": "moved"})
	_say("tales", bad.is_empty() and spoke and got == "Footpad" and int(Run.data.war_name.n) == 0 and raid.said == "" and Run.data.rival.name == t.next(was) and word.contains(Run.data.rival.name) and raid._tale({"e": "say", "band": "Salt Moths", "key": "gun_set"}).contains(": "),
		"bad=%s spoke=%s got=%s now=%s rival=%s" % [bad, spoke, got, Run.data.war_name, Run.data.rival.name])
