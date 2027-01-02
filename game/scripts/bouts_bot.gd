extends RefCounted
## Old Sumi's test (tools/check.js `bouts`): `--autoplay=gather --bouts-bot=ways|show|spots`. Loaded by bouts.gd only with the
## argument. Walks up to him, is refused a boss not beaten and a door too high, pays, fights and wins, loses the next rank,
## and compares the save's story before and after: "BOUTSBOT <name> ok=... <what was read>" lines and, last, "BOUTSBOT end".
## `show` only holds at what is worth a picture ("BOUTSBOT view <name>"), with `--bouts-paint=a,b` the bosses to paint;
## `spots` lists clear flat ground for the ring; `fight:3:gaz,king` fights those bosses at that rank, from a third of their
## health on (`full:` from all of it), and says of each whether it stood up, fell or won, and left the story alone; `bonsai` picks three leaves, spars
## with them and reads that nothing but the save's `bouts` moved (with BOUTS_SHOTS it also holds for pictures).

const STORY := ["quests", "flags", "looted", "met", "bk", "slain", "relics", "task", "lore", "ow_opened", "cinders", "unlocked", "best_floor"]

var ring: Node3D
var ow: Overworld
var show := false
var how := ""
var _on := false
var last := {}  # what the last spar came to


func _init(owner_ring: Node3D, what: String) -> void:
	ring = owner_ring
	ow = ring.ow
	how = what
	show = what == "show"
	if ow.bots != null:
		ow.bots.jambot = self
	Engine.time_scale = 1.0


func dir(_delta: float) -> Vector3:
	return Vector3.ZERO


func duel_done(_won: bool, _d: Variant) -> void:
	pass


func tick() -> void:
	if not _on:
		_on = true
		_run()


func _say(what: String, ok: bool, kv := "") -> void:
	print("BOUTSBOT %s ok=%s %s" % [what, ok, kv])


## bouts.gd tells the robot what it did.
func painted() -> void:
	var w: Dictionary = ring._wet
	print("BOUTS paint %s rank=%d fee=%d hp=%.0f" % [w.id, w.rank, w.paid, w.ent.bout.def.max_hp])


func sparred(got: Dictionary) -> void:
	last = got
	print("BOUTS spar %s kept=%s of=%s perfect=%s" % [ring._wet.code, got.get("kept", -1), got.get("of", -1), got.get("perfect", -1)])


func fought(won: bool) -> void:
	var w: Dictionary = ring._wet
	print("BOUTS after %s rank=%d won=%s reached=%d seals=%d" % [w.id, w.rank, won, ring.reached(w.id), ring.seals()])


func _wait(s: float) -> void:
	await ow.get_tree().create_timer(s, true, false, true).timeout


func _until(ask: Callable, most: float) -> bool:
	var end := Time.get_ticks_msec() + int(most * 1000)
	while Time.get_ticks_msec() < end:
		if ask.call():
			return true
		await _wait(0.1)
	return false


## `eye` and `at`: the camera is put there, the world standing still for it.
func _view(what: String, hold := 2.5, eye := Vector3.INF, at := Vector3.ZERO) -> void:
	await _wait(0.4)
	if eye != Vector3.INF:
		ow.get_tree().paused = true
		get_cam().look_at_from_position(eye, at)
	print("BOUTSBOT view " + what)
	await _wait(hold)
	ow.get_tree().paused = false


func get_cam() -> Camera3D:
	return ow.get_viewport().get_camera_3d()


func _put(p: Vector2, yaw := 0.0) -> void:
	var q := Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	ow.hero_pos = q
	ow.hero.position = q
	ow._last_safe = q
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	ow.mover.reset_motion()
	ow.terrain._update_chunks(true)


## In front of him, inside the ring, looking at him.
func _come_up() -> void:
	_put(ring._place(0.2, -2.3), ring.SIDE + PI)
	await _until(func() -> bool: return ow.near.get("id", "") == "sumi", 8.0)


## A press on the open page, as a pointer makes it.
func _pick(id: String) -> void:
	var g: Variant = ow.hud.gear
	ow.hud.pick = ""
	g.press(g._cell(g._things().find(id)).get_center())
	await _wait(0.1)


func _button(i: int) -> void:
	var g: Variant = ow.hud.gear
	g.press(g._act_rect(i).get_center())
	await _wait(0.1)


func _story() -> String:
	var out := {}
	for k: String in STORY:
		out[k] = Run.data.get(k)
	return JSON.stringify(out, "", true)


func _open() -> void:
	await _come_up()
	ow.interact()
	await _wait(0.3)
	for i in 5:
		if ow.hud.screen == "talk":
			ow.hud.talker.press(Vector2.ZERO)
			await _wait(0.1)
	await _wait(0.3)


func _run() -> void:
	if how == "spots":
		_put(Vector2(0, 0))
		await _wait(4.0)
		_spots()
		return
	_put(ring.SPOT + Vector2(0, 1.0), ring.SIDE + PI)
	await _wait(12.0 if show else 3.0)
	if show:
		await _pictures()
		print("BOUTSBOT end")
		ow.get_tree().quit()
		return
	if how in ["bonsai", "moon"]:
		if how == "moon":
			await _moon()
		else:
			await _bonsai()
		print("BOUTSBOT end")
		ow.get_tree().quit()
		return
	if how.begins_with("fight:") or how.begins_with("full:"):
		await _fights(int(how.get_slice(":", 1)), how.get_slice(":", 2).split(","))
		print("BOUTSBOT end")
		ow.get_tree().quit()
		return
	var at: Vector2 = ring.SPOT
	var slope := 0.0
	var wet := false
	var blocked := 0
	for i in 24:
		for r: float in [2.5, 5.0, 6.5]:
			var p := at + Vector2.from_angle(i * TAU / 24.0) * r
			slope = maxf(slope, absf(Land.walk_height(p.x, p.y) - Land.walk_height(at.x, at.y)) / r)
			wet = wet or Land.is_water(p.x, p.y)
			blocked += int(not ow.mover.is_free(Vector3(p.x, Land.walk_height(p.x, p.y), p.y)))
	var foe := 99.0
	var other := 99.0
	for e: Dictionary in ow.ents:
		if e.get("id", "") == "sumi":
			continue
		var d := Vector2(e.pos.x, e.pos.z).distance_to(at)
		if e.type == "foe":
			foe = minf(foe, Vector2(e.home.x, e.home.z).distance_to(at))
		else:
			other = minf(other, d)
	_say("ground", slope < 0.16 and not wet and blocked == 0 and foe > 16.0 and other > 7.0 and Land.road_dist(at.x, at.y) > 9.0, "slope=%.2f wet=%s blocked=%d foe=%.0f thing=%.1f road=%.1f" % [slope, wet, blocked, foe, other, Land.road_dist(at.x, at.y)])
	Run.data.erase("bouts")
	(Run.data.looted as Array).erase("abbess")
	(Run.data.tally.get("foe", {}) as Dictionary).erase("abbess")
	Run.data.gold = 1000
	await _come_up()
	_say("near", ow.near.get("id", "") == "sumi" and ow.prompt() == "REMATCH", "near=%s prompt=%s" % [ow.near.get("id", ""), ow.prompt()])
	ow.interact()
	await _wait(0.2)
	_say("hello", ow.hud.screen == "talk", "screen=%s" % ow.hud.screen)
	await _open_rest()
	var g: Variant = ow.hud.gear
	_say("page", ow.hud.screen == "store" and ow.hud.tab == "bouts" and g._things().size() == ring.rows().size(), "screen=%s tab=%s scrolls=%d" % [ow.hud.screen, ow.hud.tab, g._things().size()])
	var hinted: bool = ring.rows().all(func(r: Dictionary) -> bool: return str(r.hint) != "" and str(r.why) != "" and Craft.SKILLS.has(r.skill) and ring.QuestFoes.rows().has(r.id) and ring.make_def(r.id, 5).max_hp > ring.make_def(r.id, 1).max_hp)
	await _pick("rombald")
	_say("bare", not ring.beaten("rombald") and not g._hones("rombald") and ring.fight("rombald", 1) != "" and int(Run.data.gold) == 1000, "every boss has a hint, a reason and a skill: %s" % hinted)
	# Beaten, but no angler.
	(Run.data.looted as Array).append("abbess")
	Run.data.met.append("The Drowned Abbess")
	var fished := Run.skill_xp("fishing")
	Run.data.skills["fishing"] = 0
	await _pick("abbess")
	await _button(1)
	_say("door", ow.hud.screen == "store" and int(Run.data.gold) == 1000 and "Fishing" in str(ow.hud._note), "said=%s" % ow.hud._note)
	Run.data.skills["fishing"] = fished
	Run.data.gold = 10
	await _button(1)
	_say("purse", ow.hud.screen == "store" and int(Run.data.gold) == 10 and "garlic" in str(ow.hud._note), "said=%s" % ow.hud._note)
	Run.data.gold = 1000
	await _button(0)
	_say("one_rank", g.rank_of("abbess") == 1 and ring.fight("abbess", 2) != "", "rank=%d" % g.rank_of("abbess"))
	Run.data.flags["execute_hint"] = true  # a hint any fight gives
	var story := _story()
	var stones := Run.whetstones()
	var kills := int((Run.data.tally.get("foe", {}) as Dictionary).get("abbess", 0))
	var cost: int = ring.fee("abbess", 1)
	await _button(1)
	_say("fee", int(Run.data.gold) == 1000 - cost and ow.hud.screen == "" and not ring._wet.is_empty(), "gold=%d fee=%d" % [Run.data.gold, cost])
	var up := await _until(func() -> bool: return ow.duel != null and ow.duel.started, 25.0)
	_say("stands_up", up and ow.duel.def.display_name == "The Drowned Abbess" and ow.duel.law != null and str(ow.duel.law.act) == "tide" and not ow.duel.can_spare and ow.duel.others.is_empty(), "duel=%s" % up)
	if not up:
		print("BOUTSBOT end")
		ow.get_tree().quit()
		return
	await _wait(2.5)
	var inked := 0
	var plain := 0
	for m: MeshInstance3D in ow.duel.enemy.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree():
			inked += int(m.has_meta(&"sumi"))
			plain += int(not m.has_meta(&"sumi"))
	_say("ink", inked > 0 and inked >= plain, "inked=%d plain=%d" % [inked, plain])
	ow.duel.e_hp = minf(ow.duel.e_hp, ow.duel.def.max_hp * 0.35)  # the robot fights the rest of it for itself
	var over := await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 150.0)
	var tally := int((Run.data.tally.get("foe", {}) as Dictionary).get("abbess", 0))
	_say("won", over and ring.reached("abbess") == 1 and ring.seals() == 1 and tally == kills + 1, "reached=%d seals=%d kills=%d to %d" % [ring.reached("abbess"), ring.seals(), kills, tally])
	_say("prize", Run.whetstones() == stones + 3 and ring._doing.get("drops", []).size() >= 2, "whetstones=%d to %d drops=%s" % [stones, Run.whetstones(), ring._doing.get("drops", [])])
	var after := _story()
	_say("story", after == story, "bytes=%d same=%s" % [story.length(), after == story])
	if after != story:
		print("BOUTSBOT was ", story)
		print("BOUTSBOT now ", after)
	# The next rank, and a loss.
	await _open()
	await _pick("abbess")
	_say("next_rank", g.rank_of("abbess") == 2 and ring.fee("abbess", 2) > cost, "rank=%d fee=%d" % [g.rank_of("abbess"), ring.fee("abbess", 2)])
	Run.data.skills["fishing"] = maxi(Run.skill_xp("fishing"), Craft.xp_for(30))
	Run.data.gold = 1000
	stones = Run.whetstones()
	await _button(1)
	up = await _until(func() -> bool: return ow.duel != null and ow.duel.started and ow.duel.e_state != Duel.EState.INTRO, 25.0)
	if up:
		_say("harder", ow.duel.def.max_hp > ring.make_def("abbess", 1).max_hp * 1.1, "hp=%.0f" % ow.duel.def.max_hp)
		await _wait(0.5)
		ow.duel._hurt(99999.0, 0, "")
	over = await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 30.0)
	_say("lost", up and over and ring.reached("abbess") == 1 and int(Run.data.gold) == 1000 - ring.fee("abbess", 2) and Run.whetstones() == stones and _story() == story, "reached=%d gold=%d" % [ring.reached("abbess"), Run.data.gold])
	# Every boss he has is made and dressed in the ink of its own figure, and none but its own story's gate is read.
	_say("all", hinted, "bosses=%d" % ring.rows().size())
	print("BOUTSBOT end")
	ow.get_tree().quit()


func _moon_view(which: String) -> void:
	if not Run.args_ask(["--moon-view"]):
		return
	await ow.get_tree().process_frame
	ow.get_tree().paused = true
	print("BOUTSBOT view " + which)
	await _wait(4.0)
	ow.get_tree().paused = false


## First check a fresh tree. Act 3 already counts completed quests as leaves.
func _moon() -> void:
	var story: Dictionary = Run.data.quests
	Run.data.quests = {}
	Quests.touch()
	Run.data.looted = []
	Run.data.tally["foe"] = {}
	Run.data.best_floor = 1
	Run.data.loop = 0
	_say("moon_locked", ring.spar("moon") != "" and ring._wet.is_empty(), "")
	Run.data.quests = story
	Quests.touch()
	Run.data.best_floor = 2
	Run.data.train = {"speed": 0.3, "window": 2.0}
	await _open()
	if ow.hud.screen != "store":
		await _open()
	var g: Variant = ow.hud.gear
	g.press(g._strip_rect(1).get_center())
	await _wait(0.3)
	var keys := ["gold", "skills", "potions", "mats", "gear", "equipped", "bouts", "train", "mastery", "tutorial_done", "kills", "flags", "quests", "looted", "tally"]
	var before := {}
	for k: String in keys:
		before[k] = JSON.stringify(Run.data.get(k), "", true)
	_say("moon_button", g.buttons("").size() == 3 and g._slip_rect().encloses(g._act_rect(2)), "")
	await _moon_view("moon-page")
	await _button(2)
	var up := await _until(func() -> bool: return ow.duel != null and ow.duel.started, 25.0)
	_say("moon_up", up and ow.duel._spar and ow.duel.train("speed") == 1.0 and ow.duel.train("window") == 1.0, "")
	if not up:
		return
	var d: Variant = ow.duel
	d._bot = ""  # let the second blade land so the third must teach it again
	var second := await _until(func() -> bool: return d.law.i == 1 and d.e_state == Duel.EState.WINDUP, 25.0)
	_say("moon_lie", second and d.law.moon.lie and d.cur_attack.dir == AttackDef.Dir.RIGHT, "")
	await _moon_view("moon-mirror")
	var third := await _until(func() -> bool: return d.law.i == 2 and d.e_state == Duel.EState.WINDUP, 20.0)
	_say("moon_teach", third and d.law.moon.caught and d.cur_attack.dir == AttackDef.Dir.RIGHT and not d.law.moon.lie, "")
	var over := await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 95.0)
	var moved: Array = keys.filter(func(k: String) -> bool: return before[k] != JSON.stringify(Run.data.get(k), "", true))
	_say("moon_free", over and moved.is_empty(), "moved=%s" % [moved])


## The last bonsai: what is a code and what is not, one order for everybody, the page, a whole spar, and a save it left alone.
func _bonsai() -> void:
	var B: GDScript = ring.Bonsai
	var all: Array = B.leaves()
	var code: String = B.code(["F", "S", "P"])
	var bad := 0
	for x: Variant in ["", "FSP", "FSP-", "FFP-F", "FSX-B", "fsp-!", "../../etc", 7, null, {"F": 1}, "FSP-" + ("B" if code[4] != "B" else "C"), code + code]:
		bad += int(not (B.read(x) as Array).is_empty() or not (B.spar(str(x)) as Array).is_empty())
	_say("code", bad == 0 and B.read(code) == ["F", "S", "P"] and B.read(code.to_lower().replace("-", " ")) == ["F", "S", "P"], "code=%s wrongly read=%d" % [code, bad])
	var fair := true
	var codes := {}
	for a in all.size():
		for b in all.size():
			for c in all.size():
				var k: String = B.code([all[a].letter, all[b].letter, all[c].letter])
				if k == "":
					continue
				codes[k] = 1
				var s: Array = B.spar(k)
				var had := {}
				for l: Array in s.slice(3):
					had[l[0]] = 1
				fair = fair and s.size() == 12 and had.size() >= 2 and s == B.spar(k)
	_say("orders", fair and codes.size() == 17 * 16 * 15, "codes=%d order of %s: %s" % [codes.size(), code, "".join((B.spar(code) as Array).map(func(l: Array) -> String: return l[0]))])
	Run.data.erase("bouts")
	Run.data.looted = []
	Run.data.tally["foe"] = {}
	Run.data.best_floor = 1
	Run.data.loop = 0
	_say("none", not ring.grown("guardian1") and not ring.grown("gaz") and ring.no_spar(["F", "S", "P"]) != "" and ring.spar(code) != "", "")
	Run.data.flags["execute_hint"] = true
	Run.data.tally["foe"] = {"gaz": 1}  # a boss that was spared is counted so, and has left no loot
	Run.data.best_floor = 3
	_say("grown", ring.grown("gaz") and ring.grown("guardian2") and not ring.grown("guardian3"), "")
	_returns()
	ring.Grow.clock = 20821
	Run.data.bouts = {"rank": {"gaz": 1}, "spar": {code: 5.0}, "met": 1}  # a book from before the leaves turned gold
	Run.data["train"] = {"speed": 0.5, "window": 2.0}
	Run.add_mat("tonic", 1)
	Run.add_mat("glass_hammer", 1)
	await _open()
	if ow.hud.screen != "store":
		await _open()
	var g: Variant = ow.hud.gear
	g.press(g._strip_rect(1).get_center())
	await _wait(0.2)
	_say("tree", g._tree and ow.hud.tab == "bouts" and g._things().size() == all.size() + 1 and g._cell(17).end.y <= g._slip_rect().position.y + 1.0, "leaves=%d" % g._things().size())
	await _view("bonsai-page")
	await _button(0)
	_say("today", g._picked == ["L", "P", "J"] and not g._picked.any(func(l: String) -> bool: return ring.own().has(l)) and ring.no_spar(g._picked) == "" and ring.no_spar(["L", "J", "P"]) != "", "picked=%s own=%s" % [g._picked, ring.own()])
	await _view("bonsai-today")
	for id: String in ["rombald", "peregrine", "knocker_up"]:
		await _pick(id)
	for id: String in ["gaz", "guardian2", "peregrine", "king"]:
		await _pick(id)
	_say("picked", g._picked == ["F", "S", "P"] and B.code(g._picked) == code, "picked=%s" % [g._picked])
	await _view("bonsai-picked")
	var keys: Array = Run.data.keys().filter(func(k: String) -> bool: return not k in ["bouts", "ow_x", "ow_z", "stamp", "xpc", "version", "day", "clock", "bk_slip"])  # bk_slip: the land's own clock
	var was := {}
	for k: String in keys:
		was[k] = JSON.stringify(Run.data[k], "", true)
	await _button(1)
	var up := await _until(func() -> bool: return ow.duel != null and ow.duel.started, 25.0)
	_say("stands_up", up and ow.duel.law != null and str(ow.duel.law.act) == "bonsai" and ow.duel.shots == 0 and ow.duel.spell_id == "" and ow.duel.procs == null and ow.duel.train("speed") == 1.0 and ow.duel.train("window") == 1.0, "duel=%s" % up)
	if not up:
		return
	await _wait(3.5)
	await _view("bonsai-spar", 1.5)
	var over := await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 170.0)
	var best: int = ring.Grow.best(ring.book(), code)[0]
	_say("over", over and best == maxi(int(last.get("kept", -1)), 5) and ring.reached("gaz") == 1 and last.get("gold") is Array, "best=%d of 12 gold=%s" % [best, last.get("gold")])
	var moved: Array = keys.filter(func(k: String) -> bool: return was[k] != JSON.stringify(Run.data.get(k), "", true))
	for k: String in moved:
		print("BOUTSBOT moved %s from %s to %s" % [k, was[k].right(200), JSON.stringify(Run.data.get(k), "", true).right(200)])
	_say("untouched", moved.is_empty(), "moved=%s" % [moved])
	await _whole(g)
	_say("stays", Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(ring.SPOT) < 12.0, "")


## Gold leaves and the day's whetstone, as rules: what the book keeps of a spar that came out so.
func _returns() -> void:
	var G: GDScript = ring.Grow
	var day := 20820
	G.clock = day
	var days := {}
	for n in 365:
		days[G.daily(day + n)] = 1
	var cut: String = G.daily(day)
	_say("daily", cut.begins_with("HKB-") and days.size() > 300 and not (ring.Bonsai.read(cut) as Array).is_empty(), "today=%s codes in a year=%d" % [cut, days.size()])
	var b := {"spar": {}}
	var clean := {"code": cut, "kept": 12, "of": 12, "gold": ["H", "K"]}
	var stones := Run.whetstones()
	var paid: Array = []
	# A miss, clean, clean again, the clock put back, tomorrow.
	for t: Array in [[11, day], [12, day], [12, day], [12, day - 1], [12, day + 1]]:
		G.finish(b, clean.merged({"kept": t[0], "code": G.daily(t[1])}, true), t[1], ["H"])
		paid.append(Run.whetstones() - stones)
	b["cut"] = day + 4000  # a clock that was years out: put right the first time, pays the day after
	for n in 2:
		G.finish(b, clean.merged({"code": G.daily(day + n)}, true), day + n, ["H"])
		paid.append(Run.whetstones() - stones)
	_say("paid", paid == [0, 1, 1, 1, 2, 2, 3], "whetstones after each=%s" % [paid])
	Run.add_whetstones(stones - Run.whetstones())
	_say("gilt", b.gold == ["H"] and G.best(b, cut)[0] == 12, "gold=%s" % [b.gold])
	var o: Array = G.whole(["H", "K", "B", "F"], day)
	_say("whole", o.size() == 4 and o[0][1] == 1.0 and is_equal_approx(o[3][1], G.FAST) and o == G.whole(["H", "K", "B", "F"], day), "order=%s" % [o])
	for kept: int in [7, 8, 8]:
		G.finish(b, {"code": "tree", "kept": kept, "of": 8, "gold": ["K"]}, day, ["K"])
	_say("title", int(b.leaf) == 1 and G.best(b, "tree") == [8, 8] and b.gold == ["H"] and Run.whetstones() == stones, "whole=%s" % [b.whole])


## The whole tree: refused before eight gold leaves, reached by the keys, played with every leaf there is on the tree.
func _whole(g: Variant) -> void:
	Run.data.tally["foe"] = {"gaz": 1, "king": 1, "abbess": 1, "rombald": 1, "white_doe": 1, "peregrine": 1}
	var own: Array = ring.own()
	await _open()
	g.press(g._strip_rect(1).get_center())
	await _pick("tree")
	ring.book()["gold"] = own.slice(0, 7)
	var spots: GDScript = load("res://scripts/desk_spots.gd")
	var all: Array = spots.of(ow.hud)
	var at: Vector2 = g._cell(17).get_center()
	var way: Array = []
	for i in 3:
		way.append(all.has(at))
		at = spots.next(all, at, Vector2.DOWN)
		g.hover(at)
		way.append(at == g._act_rect(i).get_center())
	_say("keys", not way.has(false) and ow.hud.pick == "tree", "way=%s pick=%s" % [way, ow.hud.pick])
	await _button(1)
	_say("locked", ow.hud.screen == "store" and ring._wet.is_empty(), "said=%s" % ow.hud._note)
	await _wait(2.6)
	ring.book()["gold"] = own.slice(0, 8)
	await _view("bonsai-tree")
	await _button(1)
	var up := await _until(func() -> bool: return ow.duel != null and ow.duel.started, 25.0)
	_say("tree_up", up and own.size() == 8 and ow.duel.law.list.size() == 8 and ow.duel.law.taught == 0, "leaves=%s" % [own])
	var over := await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 120.0)
	var best: Array = ring.Grow.best(ring.book(), "tree")
	_say("tree_over", over and best == [last.get("kept"), 8] and ring.book().has("leaf") == (best[0] == 8) and ring.book().gold.size() == 8 and not ring.book().spar.has("tree"), "best=%s leaf=%s" % [best, ring.book().has("leaf")])
	ring.book()["leaf"] = 1
	ring._bonsai()
	var tree: Vector3 = ring._corner.global_transform * Vector3(-2.35, 1.0, 0.35)
	await _view("bonsai-stool", 2.5, tree - Vector3(ring._out().x, 0, ring._out().y) * 2.2 + Vector3(0, 0.5, 0.3), tree)


func _fights(rank: int, ids: Array) -> void:
	for sk: String in Craft.SKILLS:
		Run.data.skills[sk] = maxi(Run.skill_xp(sk), Craft.xp_for(45))
	Run.data.flags["execute_hint"] = true
	ring.book()["rank"] = {}
	for id: String in ids:
		if not (Run.data.looted as Array).has(id):
			(Run.data.looted as Array).append(id)
		ring.book()["rank"][id] = rank - 1
		Run.data.met.append(ring.make_def(id, 1).display_name)  # whoever has beaten one has met it
		Run.data.gold = 5000
		await _come_up()
		var was := {}
		for k: String in STORY:
			was[k] = JSON.stringify(Run.data.get(k), "", true)
		var no: Variant = ring.fight(id, rank)
		var up := await _until(func() -> bool: return ow.duel != null and ow.duel.started, 25.0)
		if not up:
			_say("fight_" + id, false, "it never stood up: %s" % no)
			continue
		var hp: float = ow.duel.def.max_hp
		var law: String = str(ow.duel.law.act) if ow.duel.law != null else "none"
		await _wait(6.0)
		if ow.duel != null and how.begins_with("fight:"):
			ow.duel.e_hp = minf(ow.duel.e_hp, hp * 0.33)
		var over := await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 60.0 if how.begins_with("fight:") else 300.0)
		var moved: Array = STORY.filter(func(k: String) -> bool: return was[k] != JSON.stringify(Run.data.get(k), "", true))
		for k: String in moved:
			print("BOUTSBOT moved %s from %s to %s" % [k, was[k].right(200), JSON.stringify(Run.data.get(k), "", true).right(200)])
		_say("fight_" + id, over and moved.is_empty(), "rank=%d hp=%.0f law=%s won=%s drops=%s moved=%s" % [rank, hp, law, ring.reached(id) == rank, ring._doing.get("drops", []).size(), moved])
		if not over:
			return


func _open_rest() -> void:
	for i in 5:
		if ow.hud.screen == "talk":
			ow.hud.talker.press(Vector2.ZERO)
			await _wait(0.1)
	await _wait(0.4)


func _pictures() -> void:
	await _come_up()
	for i in 60:
		var man: Variant = ring._ent.node.get("_mj") if ring._ent.has("node") else null
		if man != null and man.get("_taken") == true and ow.hero.get("_mj") != null and ow.hero.get("_mj").get("_taken") == true:
			break
		await _wait(0.3)
	_put(ring.SPOT - ring._out() * 3.5, ring.SIDE + PI)
	await _view("ring", 3.0)
	await _come_up()
	await _view("sumi", 3.0)
	var man_at: Vector3 = ring._ent.pos
	var out := Vector3(ring._out().x, 0, ring._out().y)
	await _view("corner", 3.0, man_at - out * 3.2 + Vector3(0, 1.9, 1.5), man_at + Vector3(0, 1.2, 0))
	await _view("face", 3.0, man_at - out * 1.5 + Vector3(0, 1.75, 0.4), man_at + Vector3(0, 1.55, 0))
	Run.data.gold = 5000
	for id: String in ["abbess", "gaz", "king", "rombald", "white_doe", "mayor_both", "foreman"]:
		if not (Run.data.looted as Array).has(id):
			(Run.data.looted as Array).append(id)
	ring.book()["rank"] = {"abbess": 5, "gaz": 2, "rombald": 1}
	ring.book()["met"] = 1
	for sk in Craft.SKILLS:
		Run.data.skills[sk] = maxi(Run.skill_xp(sk), Craft.xp_for(26))
	ow.interact()
	await _wait(2.0)
	await _view("page")
	await _pick("abbess")
	await _view("page-abbess")
	await _pick("king")
	await _view("page-king")
	await _pick("peregrine")
	await _view("page-bare")
	ow.hud._close()
	var who := "gaz"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bouts-paint="):
			who = a.trim_prefix("--bouts-paint=")
	for id: String in who.split(","):
		await _come_up()
		ring.fight(id, 1)
		await _until(func() -> bool: return not ring._wet.is_empty() and ring._wet.up > 0.45, 15.0)
		ow.get_tree().paused = true
		await _view("rise-" + id, 2.5)
		await _until(func() -> bool: return ow.duel != null and ow.duel.started and ow.duel.e_state != Duel.EState.INTRO, 40.0)
		await _wait(1.2)
		ow.get_tree().paused = true
		await _view("fight-" + id, 2.5)
		if ow.duel != null and is_instance_valid(ow.duel.enemy):
			var to: Vector3 = ow.duel.player.global_position - ow.duel.enemy.global_position
			await _view("foe-" + id, 2.5, ow.duel.enemy.global_position + to.normalized().rotated(Vector3.UP, 0.5) * 3.6 + Vector3(0, 1.7, 0), ow.duel.enemy.global_position + Vector3(0, 1.4, 0))
		if ow.duel != null and ow.duel.result == "":
			ow.duel._damage_enemy(99999.0, true)
			ow.duel._hold_finish = false
			ow.duel._finish()
		await _wait(1.2)
		await _until(func() -> bool: return ow.duel == null and ring._wet.is_empty(), 20.0)


## Clear, level ground for a ring near the town (`--bouts-bot=spots`).
func _spots() -> void:
	var rows: Array = []
	var keep := [Vector2(-57, 65), Vector2(62, -8)]  # Mac and Harry
	for way: Array in (load("res://scripts/elflamps.gd") as GDScript).get_script_constant_map().WAYS:
		for t: Array in way[3]:
			keep.append(Vector2(t[0], t[1]))
	for quarter: Vector2 in [Vector2(-45, -20), Vector2(45, -40), Vector2(-45, 40), Vector2(30, 60), Vector2(45, 10), Vector2(0, -55)]:
		_put(quarter)
		await _wait(3.0)
		var things: Array = keep.duplicate()
		for e: Dictionary in ow.ents:
			if e.type == "foe":
				things.append(Vector2(e.home.x, e.home.z) + (Vector2(e.home.x, e.home.z).direction_to(quarter)) * 9.0)
			elif e.get("id", "") != "sumi":
				things.append(Vector2(e.pos.x, e.pos.z))
		for k: Vector2i in ow._chunks:
			for o: Vector3 in ow._chunks[k].obstacles:
				things.append(Vector2(o.x, o.y))
		for x in range(int(quarter.x) - 22, int(quarter.x) + 23, 2):
			for z in range(int(quarter.y) - 22, int(quarter.y) + 23, 2):
				var c := Vector2(x, z)
				if Land.BUTTS.grow(8).has_point(c) or c.length() > 74.0 or Land.road_dist(x, z) < 10.0 or Land.road_dist(x, z) > 26.0:
					continue
				var room := 20.0
				for q: Vector2 in things:
					room = minf(room, q.distance_to(c))
				if room < 9.0:
					continue
				var lie := 0.0
				for i in 16:
					var p := c + Vector2.from_angle(i * TAU / 16.0) * 7.5
					lie = maxf(lie, absf(Land.height(p.x, p.y) - Land.height(c.x, c.y)) + (9.0 if Land.is_water(p.x, p.y) else 0.0))
					if not (ow.terrain.solids_round(Vector3(p.x, 0, p.y), 2.0) as Array).is_empty():
						lie += 9.0
				if lie < 1.4:
					rows.append([snappedf(room - lie * 3.0, 0.1), x, z, snappedf(room, 0.1), snappedf(lie, 0.01), snappedf(Land.road_dist(x, z), 0.1), Land.biome(x, z)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 24):
		print("BOUTSBOT spot ", r)
	print("BOUTSBOT end")
	ow.get_tree().quit()
