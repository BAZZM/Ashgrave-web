extends RefCounted
## ---- The clan war in the story's own save (feud.gd; tools/check.js scenario `clan-feud`): `--autoplay=gather --feud --feud-test`.
## Founds a clan as a player does and runs the war's clock by hand: when raids come, what the first one spares, a cannon won
## and one cast, the band's camp found, grown and brought down, the next band, a raid cut off by leaving, an old save, and
## Dunn's quests along the way. Prints "FEUD <name> ok=" per check and "FEUD done". With `--feud-survey` it looks for spots
## for the band's camp instead (feud.gd HOMES).

const Clan := preload("res://scripts/clan.gd")

var bots
var ow
var raid
var feud


func _init(owner_bots, owner_world) -> void:
	bots = owner_bots
	ow = owner_world


func _say(name: String, ok: bool, kv := "") -> void:
	print("FEUD %s ok=%s %s" % [name, ok, kv])


func _put(at: Vector3) -> void:
	bots._ar_put(at, 0.0)
	await bots._ar_ready(at)


func _survey() -> void:
	var camp: GDScript = load("res://scripts/camp_sim.gd")
	var n := 0
	for x in range(-15, 22):
		for z in range(-11, 18):
			var mid := (Vector2(x, z) + Vector2(0.5, 0.5)) * Clan.SQUARE
			if not Land.in_bounds(mid.x, mid.y) or Land.road_dist(mid.x, mid.y) < 32.0 or mid.distance_to(Vector2.ZERO) > 330.0:
				continue
			if Land.PLACES.any(func(pl: Dictionary) -> bool: return (pl.pos as Vector2).distance_to(mid) < 40.0):
				continue
			if ow.clans().site_why([x, z]) != "":
				continue
			await _put(Vector3(mid.x, 0, mid.y))
			if ow.clans().site_why([x, z]) != "":
				continue
			var v: Array = ow.clans()._vault_at([x, z])
			var gates: Array = []
			for g in 4:
				var s: Dictionary = Clan.band("Survey", "fox", "indigo", 0)
				Clan.settle(s, [x, z], g, v, 1, {"oak_log": 1})
				var rules: RefCounted = camp.new(s, {"bank": {"x": 0, "z": 0, "r": 1}, "gear": {}, "town": {"x": 0, "z": 0, "r": 1}}, func(a: int, b: int) -> bool: return ow.terrain._blocked(Vector3(a * 0.01, 0, b * 0.01)), func() -> void: pass, 0, 1, 0)
				var out: Vector2 = rules.SIDES[g]
				var far: Vector2i = rules._mid + Vector2i((out * 3600.0).round())
				var near: Vector2i = rules._mid + Vector2i((out * 1400.0).round())
				var a: Vector2i = rules._free_cell(far)
				var b: Vector2i = rules._free_cell(near)
				if a != rules.NONE and b != rules.NONE:
					var way: Array = rules._grid.get_id_path(a, b)
					if not way.is_empty() and way.size() < 18:
						gates.append([g, way.size()])
			n += 1
			print("FEUD spot %d,%d vault=%s gates=%s biome=%s road=%d" % [x, z, v, gates, Land.biome(mid.x, mid.y), Land.road_dist(mid.x, mid.y)])
	print("FEUD done spots=%d" % n)
	ow.get_tree().quit()


## Seconds of the war's clock, the hero on the move all the while.
func _pass(secs: float) -> void:
	for i in int(secs):
		if raid.on():
			return
		feud._was = Vector3.INF
		feud.frame(1.0)


func _run(most: int, stop := Callable()) -> void:
	for i in most:
		if not raid.on() or (stop.is_valid() and stop.call()):
			return
		raid.tick()
		if i % 60 == 59:
			raid._show(0.1) if raid.on() else null
			await ow.get_tree().process_frame


func _done(id: String) -> bool:
	return bool(Run.data.quests.get(id, {}).get("done", false))


## A second band: comes once the war has gone on a while, camps apart from the first, raids in its turn, is the one in play when
## the hero is at its camp, and falls out with the other.
func _two() -> void:
	var was: Dictionary = Run.data.rival.duplicate(true)
	var bk: Dictionary = feud.book()
	var old: Dictionary = bk.duplicate(true)
	bk.left = 1500.0
	Run.data.rival.members.band.power = 400
	await _put(Land.START)
	feud.pairs = true
	_pass(3)
	feud.pairs = false
	var a: Dictionary = Run.data.rival
	var o: Dictionary = Run.data.get("rival2", {})
	var both: bool = feud._camped(a) and feud._camped(o)
	_say("second", both and a.name != o.name and a.claims[0] != o.claims[0] and ow.wards.size() == 2 and ow.clan.land.rivals().size() == 2, "%s at %s, %s at %s" % [a.get("name"), a.get("claims"), o.get("name"), o.get("claims")])
	if not both:
		return
	var out: Vector2 = raid.Raid.SIDES[int(o.gate)]
	var by: Vector2 = feud._mid(o) + out * 40.0
	await _put(ow.mover.free_near(Vector3(by.x, 0, by.y)))
	feud._face()
	raid.visit(5)
	raid.tick()
	var here: bool = raid.on() and raid.away and raid.rival().name == o.name and is_same(raid.rules.clan, o) and Run.data.rival2.name == a.name
	by = feud._mid(o) + out * 85.0
	await _put(ow.mover.free_near(Vector3(by.x, 0, by.y)))
	raid.tick()
	_say("face", here and not raid.on() and o.seen, "in play=%s" % raid.rival().name)

	await _put(Land.START)
	var came := {}
	for i in 40:
		feud._who_comes()
		came[bk.by] = int(came.get(bk.by, 0)) + 1
	o.members.band.power = 0
	a.members.band.power = 400
	var weak := true
	for i in 8:
		feud._who_comes()
		weak = weak and bk.by == a.name
	feud.swap()  # as if the other camp was visited between the horn and the raid
	Run.data.clan.vault.items = {"oak_log": 60, "copper_ore": 40}
	feud._begin()
	var right: bool = raid.on() and raid.rival().name == a.name and is_same(raid.rules.rival, a)
	for id in raid.rules.crew.keys() if raid.on() else []:
		raid.rules._downed({"p": id, "by": "me", "x": 0, "z": 0})
	await _run(5)
	raid._close_report()
	_say("turns", came.size() == 2 and weak and right, "came=%s weak=%s right=%s" % [came, weak, right])

	var had := [Clan.stored(a), Clan.stored(o)]
	o.members.band.power = 400
	bk.spat = 1.0
	bk.left = 1500.0
	_pass(2)
	var hit: Dictionary = a if feud._open(a) else o
	var won: Dictionary = o if feud._open(a) else a
	var moved: int = had[0] - Clan.stored(a) if is_same(hit, a) else had[1] - Clan.stored(o)
	_say("spat", feud._open(hit) and not feud._open(won) and moved == feud.LOOT and Clan.stored(a) + Clan.stored(o) == had[0] + had[1] and hit.down.size() == 2 and bk.spat > 500.0, "%s hit %s for %d" % [won.name, hit.name, moved])
	for i in 3:
		feud.grow(hit)
	var whole: bool = not feud._open(hit)
	Run.data = Run.whole(JSON.parse_string(JSON.stringify(Run.data)))
	ow.clan.load_saved()
	_say("two_saved", whole and Run.data.rival2.claims[0][0] is int and ow.wards.size() == 2, "mended=%s" % whole)
	Run.data.rival2 = {}
	Run.data.rival = was
	Run.data.feud = old
	ow.clan.load_saved()


## The hired guards: who can be had and for what, a raid with only them at home, and their wages after it.
func _hired() -> void:
	var st: Dictionary = Run.data.clan
	var b: Dictionary = feud.book()
	Run.data.gold = 100
	st.stage = 1
	var poor: String = feud.hire()
	Run.data.gold = 1000
	var no: Array = [feud.hire(), feud.hire()]
	var full: String = feud.hire()
	_say("hire", poor != "" and no == ["", ""] and full != "" and Run.data.gold == 700 and b.guards.size() == 2 and not feud.can_hire(), "poor='%s' full='%s'" % [poor, full])
	await _put(Vector3(feud._mid(st).x + 9.0, 0, feud._mid(st).y))
	feud._watch()
	var seen: int = feud._yard.size()
	await _put(Land.START)
	feud._watch()
	_say("watch", seen == 2 and feud._yard.is_empty(), "seen=%d" % seen)
	await _alone(2, 1)
	var r: Dictionary = raid.report
	print("FEUD text %s" % " | ".join(raid.lines()))
	var hurt: int = b.guards.filter(func(g: Dictionary) -> bool: return g.hurt > 0.0).size()
	_say("guards", String(r.hired).contains("Wages: 60") and Run.data.gold == 640 and r.falls == 0 and (r.downed > 0 or hurt > 0) and raid._figs.is_empty(), "downed=%d hurt=%d" % [r.downed, hurt])
	raid._close_report()
	# Nothing left to pay them with.
	Run.data.gold = 40
	for g: Dictionary in b.guards:
		g.hurt = 0.0
	await _alone(2, 2)
	_say("unpaid", b.guards.size() == 1 and Run.data.gold == 10 and String(raid.report.hired).contains("not paid"), raid.report.hired)
	raid._close_report()
	b.guards = []


## A raid of n with nobody but the guards at home, the walls and the vault as new.
func _alone(n: int, seed_: int) -> void:
	var st: Dictionary = Run.data.clan
	st.harm = {}
	st.vault.items = {"oak_log": 70, "copper_ore": 50}
	for k in Clan.edge(st):
		st.walls[k] = [1, 300, 300]
	Run.data.rival.members.band.power = 400
	ow.clan._show()
	raid._seed = seed_
	feud.book().crew = n
	feud.book().raids = maxi(int(feud.book().raids), 1)
	feud._begin()
	raid.rules.leaves = 0  # the banner stays up, for the next one
	for i in 4300:
		if not raid.on():
			return
		raid.tick()
		if i % 400 == 399:
			await ow.get_tree().process_frame


## `--feud-trial`: how such raids end, by raiders and guards.
func _trial() -> void:
	Run.data.clan.stage = 2
	for n in [2, 3, 4]:
		for g in 4:
			var said: Array = []
			for seed_ in 6:
				var b: Dictionary = feud.book()
				Run.data.gold = 5000
				b.guards = range(g).map(func(k: int) -> Dictionary: return {"k": k, "hurt": 0.0})
				await _alone(n, seed_ + 1)
				var lost := 0
				for m in raid.report.lost:
					lost += int(raid.report.lost[m])
				said.append("%d/%d lost %d hurt %d" % [raid.report.downed, raid.report.raiders, lost, b.guards.filter(func(o: Dictionary) -> bool: return o.hurt > 0.0).size()])
				raid._close_report()
			print("FEUD trial raiders=%d guards=%d: %s" % [n, g, "; ".join(said)])


## The clan's own banner falls: the prizes go with it, and come back with the banner of whoever took them.
func _lost_prizes() -> void:
	var st: Dictionary = Run.data.clan
	var b: Dictionary = feud.book()
	b.raids = 1
	b.prizes = [["Ashen Kite", "fox", "indigo"], ["Crow's Wedding", "crow", "paper"]]
	feud.hang()
	var stood: bool = feud._hung != null and feud._hung.get_child_count() == 2
	Run.data.rival = Clan.band("Salt Moths", "reed", "brass", 0)
	Run.data.rival.members.band.power = 400
	st.vault.items = {"oak_log": 90, "copper_ore": 40}
	b.left = 1.0
	_pass(2)
	var on: bool = raid.on()
	if on:
		raid.rules._take_banner("")
		for id in raid.rules.crew.keys():
			raid.rules._downed({"p": id, "by": "me", "x": 0, "z": 0})
		await _run(3000)
	var told: bool = raid.lines().any(func(l: String) -> bool: return l.contains("prizes"))
	_say("prizes_lost", stood and on and told and not ow.clan.has() and b.prizes.is_empty() and feud._hung == null and Run.data.rival.get("prizes", []).size() == 2, "rival=%s" % [Run.data.rival.get("prizes")])
	feud._take_prizes()
	_say("prizes_back", b.prizes.size() == 3 and b.prizes[2][0] == "Salt Moths", "%s" % [b.prizes])


func run() -> void:
	Engine.time_scale = 1.0
	if "--feud-survey" in OS.get_cmdline_user_args():
		await _survey()
		return
	var spot: Dictionary = (load("res://scripts/test_start.gd") as GDScript).get_script_constant_map().CAMP
	Run.data.quests["a1_stair"] = {"step": 0, "count": 0, "done": true}
	var dunn := false
	for i in 1200:
		dunn = Quests.road(true)
		if dunn:
			break
		await ow.get_tree().process_frame
	var c: RefCounted = ow.clans()
	_say("none", dunn and ow.raid == null and Run.test_start == "" and not Run.data.has("feud") and Quests.offerable("fd_ground"), "east=%s" % dunn)

	# A clan founded as a player does, with the first quest open.
	Quests._begin("fd_ground")
	await _put(Vector3(70, 0, 30))
	c.start("Night Herons", "crow", "vermilion")
	c.tick()
	var no: String = c.plant()
	for i in 400:
		if ow.raid != null:
			break
		await ow.get_tree().process_frame
	raid = ow.raid
	if raid == null or raid.feud == null:
		print("FEUD fail no feud (%s)" % no)
		ow.get_tree().quit()
		return
	feud = raid.feud
	raid.calls = false
	feud.pairs = false
	var b: Dictionary = feud.book()
	var st: Dictionary = Run.data.clan
	_pass(2)
	_say("begins", no == "" and raid.rival().is_empty() and not raid.on() and raid.apart() == 1.5 and feud.due() < 0.0 and b.told and Quests.state("fd_ground").step == 1, "left=%d step=%s" % [b.left, Quests.state("fd_ground")])

	# An empty vault is not worth a raid, however long; one left standing is not raided either.
	_pass(1500)
	var poor: bool = not raid.on() and feud.due() < 0.0
	st.vault.items = {"oak_log": 60, "copper_ore": 40}
	b.left = 1000.0
	for i in 200:
		feud.frame(1.0)
	_say("clock", poor and absf(1000.0 - b.left - feud.IDLE) < 3.0, "poor=%s left=%.0f" % [poor, b.left])
	Quests.talk("dunn")
	var one := _done("fd_ground")

	# The walls, the first raid soon after, and nobody home: half the vault goes, the banner and the land stay.
	Quests._begin("fd_audit")
	c.raise_all()
	for k in Clan.edge(st):
		Clan.act(st, {"do": "work", "by": c.me(), "key": k, "n": 9999}, 0)
	st.vault.items = {"oak_log": 70, "copper_ore": 50}
	b.left = 1000.0
	_pass(3)
	var soon: float = b.left
	_pass(110)
	var warned: float = feud.due()
	await _put(Land.START)
	_pass(150)
	var came: bool = raid.on() and b.open and raid.rules.crew.size() == feud.CREW and raid.apart() == 90.0
	await _run(3000)
	var r: Dictionary = raid.report
	var lost := 0
	for m in r.get("lost", {}):
		lost += int(r.lost[m])
	_say("first", came and soon <= feud.SOON and warned > 100.0 and not raid.on() and not r.banner and lost > 0 and Clan.stored(st) >= 54 and int(r.land) == 0 and b.raids == 1 and b.lost == 1 and not b.open and b.left >= feud.GAP_LEAST,
		"soon=%d warned=%d lost=%d left=%d crew=%d next=%d" % [soon, warned, lost, Clan.stored(st), r.raiders, b.left])
	print("FEUD text %s" % " | ".join(raid.lines()))
	raid._close_report()

	# The band settles with what it stole, on free land of its own.
	Quests.talk("dunn")
	var two := _done("fd_audit")
	Quests._begin("fd_ruts")
	_pass(2)
	var s: Dictionary = Run.data.rival
	var at: Array = s.claims[0] if not s.claims.is_empty() else []
	_say("settles", raid._settled() and Clan.stored(s) == 203 + lost and feud._off(at, st.claims[0]) >= feud.CLEAR and ow.wards.size() == 1 and not s.seen, "at=%s vault=%d" % [at, Clan.stored(s)])
	var bad: Array = []
	for o: Array in feud.HOMES:
		var q := Vector2(o[0][0] * 20.0 + 10.0, o[0][1] * 20.0 + 10.0)
		if Land.road_dist(q.x, q.y) < 36.0 or not Land.in_bounds(q.x, q.y) or o[0] != Clan.square_at(o[2][0], o[2][1]) or Vector2(o[2][0], o[2][1]).distance_to(q) > 8.0 or Land.PLACES.any(func(pl: Dictionary) -> bool: return q.distance_to(pl.pos) < 24.0):
			bad.append(o[0])
	_say("homes", bad.is_empty() and feud.HOMES.size() >= 8, "bad=%s" % [bad])

	# Left alone it mends its walls and turns them to stone, from its own vault, and its hoard has an end.
	var g: Dictionary = s.duplicate(true)
	var broke: String = Clan.edge(g)[3]
	Clan.hit(g, broke, 999)
	feud.grow(g)
	var mended: bool = Clan.wall(g, broke)[1] == 300
	var mins := 1
	while int(Clan.stage_of(g)) < feud.TOP and mins < 90:
		feud.grow(g)
		mins += 1
	for i in 200:
		feud.grow(g)
	_say("grows", mended and mins > 5 and mins < 60 and Clan.stage_of(g) == 2 and Clan.stored(g) < feud.HOARD + 20, "mins=%d vault=%d" % [mins, Clan.stored(g)])

	# Found on foot; its walls and guards are what the slip says.
	var out: Vector2 = raid.Raid.SIDES[int(s.gate)]
	var mid := Vector3(at[0] * 20.0 + 10.0, 0, at[1] * 20.0 + 10.0)
	await _put(ow.mover.free_near(mid + Vector3(out.x, 0, out.y) * 40.0))
	raid.visit(5)
	raid.tick()
	_say("found", raid.on() and raid.away and raid.rules.crew.size() == 3 and s.seen and b.found == 1, "guards=%d" % raid.rules.crew.size())
	await _put(ow.mover.free_near(mid + Vector3(out.x, 0, out.y) * 85.0))
	raid.tick()
	Quests.talk("dunn")
	var three := _done("fd_ruts")
	Quests._begin("fd_cannon")

	# Every raider down beside a cannon that still works: it is the hero's. A second one is parts. One more comes next time.
	await _put(Land.START)
	s.members.band.power = 400
	b.left = 1.0
	raid.calls = true  # by the land's own frames this once
	for i in 300:
		if raid.on():
			break
		await ow.get_tree().process_frame
	raid.calls = false
	var n: int = raid.rules.crew.size() if raid.on() else 0
	for id in raid.rules.crew.keys() if raid.on() else []:
		raid.rules._downed({"p": id, "by": "me", "x": 0, "z": 0})
	await _run(5)
	var won: bool = st.get("gun") is Array and raid.report.has("won") and b.gun == 1 and b.held == 1
	raid.cannon.frame(0.1)
	var stands: bool = raid.cannon.node != null
	raid._close_report()
	s.members.band.power = 400
	b.left = 1.0
	var iron: int = int(st.vault.items.get("iron_ore", 0))
	_pass(2)
	var more: int = raid.rules.crew.size() if raid.on() else 0
	for id in raid.rules.crew.keys() if raid.on() else []:
		raid.rules._downed({"p": id, "by": "me", "x": 0, "z": 0})
	await _run(5)
	_say("won", won and stands and more == n + 1 and int(st.vault.items.iron_ore) == iron + 12 and raid.report.has("won"), "crew=%d then %d gun=%s" % [n, more, st.get("gun")])
	raid._close_report()

	# Cast: not behind a fence, not twice, not on credit; paid from the vault.
	var twice: String = feud.cast()
	st.erase("gun")
	st.vault.items = {"iron_ore": 30, "oak_log": 30}
	var short: String = feud.cast()
	st.vault.items["copper_ore"] = 10
	var paid: String = feud.cast()
	_say("cast", twice != "" and short.contains("Copper") or short.contains("copper") and paid == "" and st.gun is Array and Clan.stored(st) < 40, "twice='%s' short='%s' paid='%s' left=%s" % [twice, short, paid, st.vault.items])

	# Their wall down to the cannon, the vault robbed and got away with, the banner down.
	await _put(ow.mover.free_near(mid + Vector3(out.x, 0, out.y) * 34.0))
	raid.visit(6)
	for id in raid.rules.crew.keys():
		raid.rules._downed({"p": id, "by": "me", "x": 0, "z": 0})
	var gun := raid._cm(mid + Vector3(out.x, 0, out.y) * 28.0) as Vector2i
	for i in 12:
		if b.wall > 0:
			break
		raid.rules.fire(gun)
		await _run(12)
	raid.rules.carry = s.vault.items.duplicate()
	s.vault.items.clear()
	await _put(ow.mover.free_near(mid + Vector3(out.x, 0, out.y) * 85.0))
	raid.tick()
	Quests.talk("dunn")
	var four := _done("fd_cannon")
	Quests._begin("fd_banner")
	var pull := mid
	for i in 16:
		pull = mid + Vector3(cos(i * PI / 8.0), 0, sin(i * PI / 8.0)) * 1.8
		if not ow.terrain._blocked(pull):
			break
	await _put(pull)
	raid.visit(7)
	raid.tick()
	raid.interact()
	await _run(400)
	var next: Dictionary = Run.data.rival
	_say("falls", b.wall == 1 and b.home >= 20 and b.banner == 1 and b.era == 1 and next.name != "Ashen Kite" and next.band and Clan.power(next) == 0 and not raid.on(), "wall=%d home=%d banner=%d next=%s" % [b.wall, b.home, b.banner, next.name])
	feud.hang()
	_say("prize", b.prizes == [["Ashen Kite", "fox", "indigo"]] and feud._hung != null and feud._hung.get_child_count() == 1, "%s" % [b.prizes])
	Quests.talk("dunn")
	_say("quests", one and two and three and four and _done("fd_banner"), "%s" % [[one, two, three, four, _done("fd_banner")]])

	# The next band has more to its name, and pitches its camp somewhere else.
	next.members.band.power = 150
	b.left = 1000.0
	_pass(2)
	_say("next", raid._settled() and next.claims[0] != at and Clan.stored(next) == 203 + 38, "at=%s vault=%d" % [next.claims, Clan.stored(next)])

	if "--feud-trial" in OS.get_cmdline_user_args():
		await _trial()
		print("FEUD done")
		return
	await _two()
	b = feud.book()
	st = Run.data.clan
	var kept := [Run.data.gold, b.raids, b.crew, st.get("gun")]
	await _hired()
	Run.data.gold = kept[0]
	b.raids = kept[1]
	b.crew = kept[2]
	st["gun"] = kept[3]

	# Left in the middle of a raid: it is back after the horn's time. The save is whole again after a round trip.
	b.open = true
	Run.data = Run.whole(JSON.parse_string(JSON.stringify(Run.data)))
	ow.clan.load_saved()
	var back: RefCounted = feud.get_script().start(ow)
	var bk: Dictionary = back.feud.book()
	_say("cut", bk.left == feud.WARN + 1.0 and not bk.open and bk.raids == 3 and Run.data.clan.gun is Array, "left=%s raids=%s" % [bk.left, bk.raids])
	# A save from before all this: a clan and no war yet.
	Run.data.erase("feud")
	Run.data.rival = {}
	var old: RefCounted = feud.get_script().start(ow)
	_say("old", old.feud.book().left == feud.FIRST and old.feud.due() < 0.0 and old.feud.book().crew == feud.CREW)
	# Nothing holds itself in memory once the land is left.
	var gone := weakref(back)
	back.let_go()
	back = null
	_say("lets_go", gone.get_ref() == null)
	if not "--feud-show" in OS.get_cmdline_user_args():
		await _lost_prizes()
	else:
		Run.data.erase("feud")
		ow.raid = old
		old.calls = false
		for k in ["raids", "held", "banner"]:
			old.feud.book()[k] = 2
		old.feud.book().prizes = [["Ashen Kite", "fox", "indigo"], ["The Quiet Kettle", "helm", "pine"], ["Crow's Wedding", "crow", "paper"]]
		st = Run.data.clan
		st.erase("gun")
		st.vault.items = {"iron_ore": 40, "oak_log": 90, "copper_ore": 30}
		Run.data.rival = Clan.band("Salt Moths", "reed", "brass", 0)
		old.feud._settle()
		Run.data.rival.seen = true
		old.feud._second()
		old.feud.swap()
		old.feud._settle()
		old.feud.swap()
		await _put(Vector3(70, 0, 42))
		old.feud.hang()
		st.stage = 2
		old.feud.book().guards = [{"k": 0, "hurt": 0.0}, {"k": 1, "hurt": 0.0}] if not "--feud-yard" in OS.get_cmdline_user_args() else [{"k": 0, "hurt": 0.0}, {"k": 1, "hurt": 0.0}, {"k": 2, "hurt": 0.0}]
		if "--feud-guards" in OS.get_cmdline_user_args():
			var o: Vector2 = raid.Raid.SIDES[int(st.gate)]
			var by: Vector2 = feud._mid(st) + o * 15.0 + o.rotated(PI * 0.5) * 1.6
			await _put(Vector3(by.x, 0, by.y))
			old.feud._watch()
			ow.cam_yaw = atan2(o.x, o.y)
			await ow.get_tree().create_timer(30.0).timeout  # their clothes come a piece at a time
		elif "--feud-yard" in OS.get_cmdline_user_args():
			var way: Vector2 = raid.Raid.SIDES[int(st.gate)]
			var gate: Vector2 = feud._mid(st) + way * 21.0
			await _put(Vector3(gate.x, 0, gate.y))
			ow.cam_yaw = atan2(way.x, way.y)
		else:
			ow.hud.screen = "clan"
		print("FEUD shown")
		return
	print("FEUD done")
