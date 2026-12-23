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

	# The robbery in the clan's log, through a save.
	_camp()
	Clan.act(Run.data.clan, {"do": "rob", "by": "r0", "by_name": "Hollow Reed", "goods": {"hide": 5}}, 10)
	Clan.act(Run.data.clan, {"do": "rob", "by": "r0", "by_name": "Hollow Reed", "goods": {"hide": 500}}, 12)
	Run.data.clan = JSON.parse_string(JSON.stringify(Run.data.clan))
	ow.clan.load_saved()
	_say("log", (Run.data.clan.log as Array)[-1] == [10, "Hollow Reed", "robbed", "hide", 18] and not (Run.data.clan.vault.items as Dictionary).has("hide"), "last=%s" % [Run.data.clan.log[-1]])
	print("RAID done")
