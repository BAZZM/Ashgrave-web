extends "res://probe.gd"
## `play_probe.py campaign`: one continuous run from an empty save (or the save an earlier run ended with), with the keys and
## taps of probe.gd alone. Nothing is granted: no start, gear, garlic, level, health or position is set, and the save is the
## game's own, written when the game writes it. What to do next is read from where a player reads it, the ember trail's goal.
## Every milestone is one line, CAMPROW {json}, printed as it happens, so that a crash keeps what came before it.

const Recap := preload("res://scripts/duel_recap.gd")
const Tiers_ := preload("res://scripts/tiers.gd")
const HEAD := 8.0
const LONG := 3.0     # seconds in one place while walking that count as stuck
const TRIES := 6      # rounds on one objective with nothing moved on before it is a hard stop
const KEPT := ["gold", "potions", "cinders", "mats", "inventory", "equipped", "upgrades", "tools", "relics", "quests", "bloodline", "floor", "unlocked"]

var base := 0.0       # the campaign's clock when this part began
var until := 900.0
## [t, words, seconds it had waited, those of them with the screen free to show it, seconds it then stood where it could be read]
var _rows: Array = [] # the rows of `shown` that are the caption on the screen now
var _told: Array = []  # the lines on the story's slip, and the row of each
var _told_row := {}
var shown: Array = [] # the captions the land and the tower showed
var let_go_of: Array = [] # [t, words, seconds it had waited, those with the screen free] of the captions that left the queue and never showed
var _queued := {}     # a caption waiting its turn -> when it came
var _freely := {}     # and -> seconds of it with the HUD in sight, no page open and no film
var _us := 0
var _screening := false
var deepest := 0      # the most that waited at once
var _last_words := ""
var lost_once := false
var beaten_by := {}   # the first defeat: {names, at, level}
var falls := {}       # quest step -> defeats on it
var won_on := {}      # quest step -> fights won on it
var held_up := {}     # a side errand that stood before the story's next quest -> that quest
var _result := {}
var stalls: Array = []
var swings: Array = []  # where the trail, worked out again, was suddenly longer than it had been half a second before: it turned about
var _over := false
var picking := false
var walked := 0.0     # how far the hero has gone on foot, and the seconds of it
var walk_s := 0.0
var _foot := Vector2.INF
var _foot_in: Node = null
var _dt := 0.0
var blank := 0.0      # seconds on end with nothing to read about what to do next
var _blank_at := ""
var blanks: Array = []
var films: Array = [] # every cutscene: its shots and lines as they were shown, and how it ended
var acts: Array = []  # the boundaries of the story already passed
var _act_from := {}
## [a name, the quest that ends it]
const ACTS := [["a prologue", "oath"], ["Act 1", "a1_stair"], ["Act 2", "a2_letter"], ["the fall of the Regent", "a3_court"], ["Act 3", "a3_after"]]


## Stands where the HUD stands while duel_recap.gd draws, and keeps its words: what the result says, from the code that says it.
class Words extends RefCounted:
	var duel: Node
	var said: Array = []
	var _font: Font
	var _h: Node
	func _init(d: Node) -> void:
		duel = d
		_h = d.hud
		_font = _h._font
	func draw_rect(_a: Variant, _b: Variant) -> void: pass
	func draw_circle(_a: Variant, _b: Variant, _c: Variant) -> void: pass
	func draw_string(_f: Variant, _p: Variant, s: String, _a := 0, _w := 0.0, _px := 0, _c := Color.WHITE) -> void: said.append(s)
	func _face(s: String, px: int) -> Font: return _h._face(s, px)
	func _body_size(px: int) -> int: return _h._body_size(px)
	func _desk() -> bool: return _h._desk()
	func _text(s: String, _p: Vector2, _px: int, _c: Color, _m := true, _z := 1.0) -> void: said.append(s)


func _ready() -> void:
	super()
	campaign.call_deferred()


func _process(delta: float) -> void:
	super(delta)
	# A cutscene or a boss card runs by the real clock, this run by frames many times as fast: count it as long as it lasts.
	var us := Time.get_ticks_usec()
	if Engine.get_process_frames() % 8 == 0:
		_screening = _film()
	if _screening:
		clock += (us - _us) / 1000000.0 - delta
	_us = us
	var w := ow()
	_dt = delta
	_follow()
	deepest = maxi(deepest, Run.captions.size() + Run.tale.size())
	# The story's slip (world_hud.gd `told`) keeps its lines in Run.tale until they have been read: one that is on it waits no more.
	_told = _told.filter(func(c: String) -> bool: return Run.tale.has(c))
	var waiting: Array = Run.captions + Run.tale.filter(func(c: String) -> bool: return not _told.has(c))
	for c in waiting:
		if not _queued.has(c):
			_queued[c] = clock
			_freely[c] = 0.0
	var free: bool = w != null and "hud" in w and w.hud != null and w.hud.is_visible_in_tree() and w.hud.screen == "" and not _screening and not get_tree().paused
	if free:
		for c in waiting:
			_freely[c] += delta
		for c: String in w.hud.told():
			if not _told.has(c):
				_told.append(c)
				_told_row[c] = [snappedf(base + clock, 0.1), c, snappedf(clock - float(_queued[c]), 0.1), snappedf(_freely[c], 0.1), 0.0, "story"]
				shown.append(_told_row[c])
				_queued.erase(c)
				_freely.erase(c)
			_told_row[c][4] = snappedf(_told_row[c][4] + delta, 0.001)
	if w != null and "hud" in w and w.hud != null and "_caption" in w.hud and w.hud._caption != _last_words:
		_last_words = w.hud._caption
		if _last_words != "":
			_rows.clear()
			for w2: String in (_last_words.split("  ") if not _queued.has(_last_words) and not _last_words.begins_with("Level up") else PackedStringArray([_last_words])):  # a scene's lines in one box
				shown.append([snappedf(base + clock, 0.1), w2, snappedf(clock - float(_queued.get(w2, clock)), 0.1), snappedf(_freely.get(w2, 0.0), 0.1), 0.0])
				_queued.erase(w2)
				_freely.erase(w2)
				_rows.append(shown[-1])
	for c in _queued.keys():
		if not Run.captions.has(c) and not Run.tale.has(c):  # taken back, or let go as old news
			let_go_of.append([snappedf(base + clock, 0.1), c, snappedf(clock - float(_queued[c]), 0.1), snappedf(_freely.get(c, 0.0), 0.1)])
			_queued.erase(c)
	if free and _last_words != "":
		for r in _rows:
			r[4] = snappedf(r[4] + delta, 0.001)
	if clock > until + 240.0 and not _over:
		_stop("the robot itself hung past its time")


## How far the hero walks, and for how long the screen says nothing about what comes next.
func _follow() -> void:
	if not ready_scene() or _screening or ow().duel != null or not ow().started:
		_foot = Vector2.INF
		return
	var p := Vector2(ow().hero_pos.x, ow().hero_pos.z)
	var d := p.distance_to(_foot) if _foot != Vector2.INF and _foot_in == ow() else 0.0
	if d > 0.001 and d < 3.0:
		walked += d
		walk_s += _dt
	_foot = p
	_foot_in = ow()
	if Engine.get_process_frames() % 15 == 0 and ow().hud.screen == "":
		var a := asked()
		if a.trail == "" and (a.tracker as Array).is_empty():
			if blank == 0.0:
				_blank_at = "%s at %s, %s" % [clock_face(), here(), step_now()]
			blank += _dt * 15.0
		else:
			if blank > 3.0:
				blanks.append([snappedf(blank, 0.1), _blank_at])
			blank = 0.0


func clock_face() -> String:
	return "%d:%02d" % [int(base + clock) / 60, int(base + clock) % 60]


## A row for each boundary of the story as it is passed: the road since the last one, and what the hero wears.
func boundaries() -> void:
	for a in ACTS:
		if acts.has(a[1]) or not Quests.cond("quest:" + a[1]):
			continue
		acts.append(a[1])
		row("act", "the end of %s" % a[0], {"walked": roundi(walked - float(_act_from.get("walked", 0.0))), "walk_seconds": roundi(walk_s - float(_act_from.get("walk_s", 0.0))),
			"seconds": roundi(base + clock - float(_act_from.get("t", 0.0))), "changed": Run.data.equipped.keys().filter(func(k): return Run.data.equipped[k] != (_act_from.get("worn", {}) as Dictionary).get(k, "")), "damage": snappedf(Run.stats().damage, 0.1), "defence": snappedf(Run.stats().defence, 0.1)})
		_act_from = {"walked": walked, "walk_s": walk_s, "t": base + clock, "worn": Run.data.equipped.duplicate()}


func land() -> bool:
	return ow() != null and "guide" in ow()


func ready_scene() -> bool:
	var w := ow()
	return w != null and "hero_pos" in w and "hud" in w and w.hud != null and not w._leaving


# ---------------------------------------------------------------- every key and click, for the input trace

func key(code: int, down: bool) -> void:
	if held.get(code, false) != down:
		print("CAMPKEY %.2f %s %s %s" % [base + clock, "down" if down else "up", OS.get_keycode_string(code), here() if ow() != null and "hero_pos" in ow() else ""])
	super(code, down)


func click(at: Vector2) -> void:
	print("CAMPKEY %.2f click %d,%d" % [base + clock, at.x, at.y])
	# (through Input, as a mouse's own events come: the land's HUD hears a click as the touch the engine makes of it)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_final_transform() * at  # (the window of a run without one is 64 dots wide)
		e.global_position = e.position
		Input.parse_input_event(e)
		await tick()
		await tick()


# ---------------------------------------------------------------- what is written down

## What a player can read at this moment about what to do next.
func asked() -> Dictionary:
	var out := {"trail": "", "tracker": []}
	if ready_scene():
		out.tracker = ow().hud.tracker_lines()
		if land() and ow().guide != null:
			out.trail = ow().guide.line()
	return out


func step_now() -> String:
	var g: GDScript = load("res://scripts/overworld_guide.gd")
	var id := str(g.call(&"quest"))
	return "%s:%s" % [id, int(Quests.state(id).get("step", 0)) if Quests.started(id) else "offered"] if id != "" else ""


func row(kind: String, what: String, more := {}) -> void:
	var d: Dictionary = Run.data
	var r := {"t": snappedf(base + clock, 0.1), "kind": kind, "what": what, "level": Run.combat_level(), "garlic": int(d.gold), "flasks": int(d.potions),
		"health": roundi(Run.stats().max_hp), "at": here(), "in_tower": bool(d.in_tower), "step": step_now(), "quests": quests(), "captions_waiting": Run.captions.size(), "walked": roundi(walked), "walk_s": roundi(walk_s), "worn": Run.data.equipped.duplicate()}
	r.merge(asked())
	r.merge(more, true)
	print("CAMPROW ", JSON.stringify(r))
	say("%s: %s | %s | %s" % [kind.to_upper(), what, purse(), r.trail if r.trail != "" else r.tracker])


func kept() -> Dictionary:
	var out := {}
	for k in KEPT:
		if Run.data.has(k):
			out[k] = Run.data[k].duplicate(true) if Run.data[k] is Dictionary or Run.data[k] is Array else Run.data[k]
	return out


## What is less, gone or other than it was: {} when nothing was lost. (More is no loss, and is left out.)
func less(was: Dictionary) -> Dictionary:
	var out := {}
	var now := kept()
	for k in was:
		if was[k] is Dictionary:
			for i in was[k]:
				var a: Variant = was[k][i]
				var b: Variant = now[k].get(i)
				if b == null or (a is float or a is int) and float(b) < float(a) or a is String and a != "" and b != a:
					out["%s.%s" % [k, i]] = [a, b]
		elif was[k] is Array:
			for i in was[k]:
				if not now[k].has(i):
					out["%s.%s" % [k, i]] = ["held", "gone"]
		elif k == "bloodline" and now[k] != was[k] or float(now[k]) < float(was[k]):
			out[k] = [was[k], now[k]]
	return out


func _stop(why: String) -> void:
	if _over:
		return
	_over = true
	let_go()
	row("hard stop", why, {"about": about(Vector2(ow().hero_pos.x, ow().hero_pos.z)) if land() else ""})
	_end("FAILED: " + why)


func _end(how: String) -> void:
	_over = true
	print("CAMPDATA ", JSON.stringify(Run.data))
	print("CAMPEND ", JSON.stringify({"how": how, "t": snappedf(base + clock, 0.1), "lost_once": lost_once, "beaten_by": beaten_by, "falls": falls, "fights": fights,
		"blanks": blanks, "films": films, "acts": acts, "act_from": _act_from, "walked": roundi(walked), "walk_s": roundi(walk_s), "asked": asked(), "stalls": stalls, "swings": swings, "held_up": held_up, "worn": Run.data.equipped, "captions": shown, "captions_let_go": let_go_of, "captions_still": Run.captions.duplicate(), "captions_deepest": deepest, "level": Run.combat_level(), "garlic": int(Run.data.gold), "at": here(), "in_tower": bool(Run.data.in_tower), "step": step_now(), "user_dir": OS.get_user_data_dir()}))
	done(how)


# ---------------------------------------------------------------- the fights

func due_to_lose() -> bool:
	return not lost_once and str(args.get("probe-lose", "1")) == "1" and Quests.started("oath") and int(Quests.state("oath").get("step", 0)) >= 1


func fight(d: Node) -> Dictionary:
	var was := kept()
	var stood := here()
	var tower: bool = not land()
	var on := step_now()
	var goal0 := asked()
	var meant := due_to_lose()
	hands.plan = "idle" if meant else "win"
	hands["spare"] = args.get("probe-finish", "") == "spare"
	var flasks0 := int(Run.data.potions)
	_result = {}
	_watch(d)
	var t0 := clock
	var rec: Dictionary = await super(d)
	hands.plan = "win"
	if tower:
		await wait(1.2)
		while is_instance_valid(d):
			await tap(KEY_ENTER)
			await wait(0.3)
	while not ready_scene():
		await tick()
	if not rec.has("won"):
		row("fight", "left unfinished", {"seconds": snappedf(clock - t0, 0.1)})
		return rec
	var names: Array = _result.get("names", [rec.foe])
	var more := {"foe": ", ".join(names), "foe_level": _result.get("level", 0), "result": "won" if rec.won else "lost", "seconds": snappedf(rec.time, 0.1), "hits": rec.hits, "hp_left": _result.get("hp", 0),
		"hp_max": _result.get("hp_max", 0), "parries": rec.parries, "flasks_used": flasks0 - int(Run.data.potions), "health_lost": snappedf(rec.lost, 0.01), "lesson": _result.get("lesson", false), "lesson_over": bool(Run.data.tutorial_done), "lost_on_purpose": meant and not rec.won, "drops": rec.drops, "said": _result.get("said", []), "fought_at": stood, "level_before": _result.get("combat", 0)}
	row("fight", "%s %s lvl %d" % ["beat" if rec.won else ("lost on purpose to" if meant else "lost to"), more.foe, more.foe_level], more)
	if rec.won:
		won_on[on] = int(won_on.get(on, 0)) + 1
		if land():
			await pick_up()
		return rec
	falls[on] = int(falls.get(on, 0)) + 1
	var t1 := base + clock
	await wait(12.0)  # read what is said
	var said := shown.filter(func(c: Array) -> bool: return c[0] >= t1 - 1.0).map(func(c: Array) -> String: return c[1])
	var page: Array = await journal()
	var now := asked()
	row("defeat", "stands at %s" % here(), {"result_page": more.said, "captions": said, "lost": less(was), "objective_before": goal0.trail, "objective_after": now.trail, "same_objective": step_now() == on,
		"trail_on": ow().guide.on if land() else false, "journal": page, "first": not lost_once, "on_purpose": meant})
	if not lost_once:
		lost_once = true
		beaten_by = {"names": names, "level": more.foe_level, "at": stood, "tower": tower}
		hands["recover"] = true
	return rec


## Walk over what the foe let fall, as the result page says.
func pick_up() -> void:
	var loot: Variant = ow().loot
	if loot == null or picking:
		return
	picking = true
	var tried: Array = []
	var bag := [Run.data.mats.duplicate(), Run.data.inventory.size()]
	for i in 12:
		var best := {}
		for k in loot.live:
			if not tried.has(k.pos) and k.pos.distance_to(ow().hero_pos) < 12.0 and (best.is_empty() or k.pos.distance_squared_to(ow().hero_pos) < best.pos.distance_squared_to(ow().hero_pos)):
				best = k
		if best.is_empty():
			break
		var p3: Vector3 = best.pos
		var p := Vector2(p3.x, p3.z)
		tried.append(p3)
		# (It is in the bag from 1.5 m off, overworld_loot.gd PICK_R: nobody walks on to where it lay.)
		await go(func(): return p, func(): return not land() or not loot.live.any(func(k: Dictionary) -> bool: return k.pos == p3), "the drop", 8.0)
		if not land():
			break
	picking = false
	var got: Array = []
	for m in Run.data.mats:
		if int(Run.data.mats[m]) > int(bag[0].get(m, 0)):
			got.append("%s +%d" % [m, int(Run.data.mats[m]) - int(bag[0].get(m, 0))])
	got.append_array(Run.data.inventory.slice(bag[1]))
	if not got.is_empty():
		row("loot", "picked up %s" % ", ".join(got))


func _watch(d: Node) -> void:
	while is_instance_valid(d) and not d.started:
		await tick()
	if not is_instance_valid(d):
		return
	_result.names = d.foes.map(func(f): return f.def.display_name) if not d.foes.is_empty() else [d.def.display_name]
	_result.lesson = d.tutorial
	_result.level = roundi(d.foe_level())
	_result.combat = Run.combat_level()
	_result.hp_max = roundi(d.player_max_hp)
	while is_instance_valid(d) and d.result in ["", "pending"]:
		_result.hp = maxi(roundi(d.p_hp), 0)
		await tick()
	if is_instance_valid(d) and d.result == "win" and d._ending != "" and args.has("probe-quit"):
		row("quits", "at the result of the last fight, before its film")
		_end("OK")
		return
	if is_instance_valid(d) and d.result in ["win", "lose"]:
		var ear := Words.new(d)
		Recap.new().draw(ear, Vector2(1280, 720), d.result == "win", 5.0)
		_result.said = ear.said


## Open the scroll with J, read its first cards, close it.
func journal() -> Array:
	var out: Array = []
	if not land():
		return out
	await tap(KEY_J)
	await wait(0.4)
	var hud: Control = ow().hud
	if hud.screen != "quests":
		return ["J opened '%s'" % hud.screen]
	hud.journal._refresh()
	for i in hud.journal._pages[0]:
		var e: Dictionary = hud.journal._entries[i]
		if e.has("head"):
			out.append("[%s]" % e.head)
		elif e.has("quest"):
			out.append("%s: %s%s" % [Quests.QUESTS[e.quest].name, Quests.progress(e.quest), " (the embers lead here)" if e.quest == hud.journal._trail else ""])
	await wait(1.5)
	await tap(KEY_ESCAPE)
	await wait(0.3)
	return out


# ---------------------------------------------------------------- on foot

## Walk to where `aim` says (asked again as it goes, so a foe that moves is followed) until `ok`. In the tower the way goes from room
## to room. False when the time is up, the place cannot be reached, a fight was lost or the scene changed.
func go(aim: Callable, ok: Callable, what: String, most := 150.0) -> bool:
	var end := clock + most
	var w := ow()
	var fell := falls.values().reduce(func(a, b): return a + b, 0) as int if not falls.is_empty() else 0
	var mark := Vector2.INF
	var mark_t := clock
	var was_to := Vector2.INF
	var way_to := Vector2.INF
	var way := PackedVector2Array()
	var way_t := 0.0
	var film_t := 0.0
	var side_t := 0.0
	var stuck_at := Vector2.INF
	var fresh := INF
	var least := INF  # the shortest the way ahead has been: walking up and down before a thing is no headway
	var sides := 0
	var stuck_by := ""
	var steps: Array = []  # where the hero was, every 4 seconds, and how far the trail said it was
	var step_t := 0.0
	while clock < end and not _over:
		if ow() != w or not ready_scene():
			let_go()
			while not ready_scene():
				await tick()
			return ok.call()
		if w.duel != null:
			let_go()
			var was_clock := clock
			if stuck_at != Vector2.INF and clock - mark_t > LONG:
				_stuck(stuck_at, clock - mark_t, what, "a fight began", stuck_by)
			await fight(w.duel)
			var now_fell := falls.values().reduce(func(a, b): return a + b, 0) as int if not falls.is_empty() else 0
			if now_fell > fell or ow() != w:
				return false
			mark = Vector2.INF
			stuck_at = Vector2.INF
			end += clock - was_clock
			continue
		if clock >= film_t:
			film_t = clock + 0.5
			if _film():
				let_go()
				await watch_film()
				mark = Vector2.INF
				continue
		if w.hud.screen != "":
			let_go()
			await tap(KEY_ESCAPE)
			continue
		if ok.call():
			let_go()
			return true
		var p := Vector2(w.hero_pos.x, w.hero_pos.z)
		var to: Vector2 = aim.call()
		if clock >= way_t:
			way_t = clock + 0.5
			var was_left := _left(way, p) if way.size() > 1 else INF
			way = w.guide.route(p, to) if land() and w.guide != null else rooms(p, to)
			if to.distance_to(way_to) < 1.0 and _left(way, p) > was_left + 6.0:
				swings.append({"t": snappedf(base + clock, 0.1), "at": [snappedf(p.x, 0.1), snappedf(p.y, 0.1)], "on_the_way_to": what, "left": [roundi(was_left), roundi(_left(way, p))], "now_to": [roundi(_ahead(way, p).x), roundi(_ahead(way, p).y)]})
			way_to = to
		var left := _left(way, p)
		# Stuck is no headway along the way for LONG seconds; walking up and down before a thing is none. It is over when the hero
		# has since come HEAD units on from where a step aside left off.
		if mark == Vector2.INF or to.distance_to(was_to) > 4.0 or left < least - 1.5:
			if stuck_at == Vector2.INF or mark == Vector2.INF or left < fresh - HEAD:
				if stuck_at != Vector2.INF and clock - mark_t > LONG:
					_stuck(stuck_at, clock - mark_t, what, "got free", stuck_by)
				stuck_at = Vector2.INF
				mark_t = clock
				sides = 0
			mark = p
			least = left
			was_to = to
			side_t = clock + 1.2
		elif clock > side_t:
			if stuck_at == Vector2.INF:
				stuck_at = p
				stuck_by = about(p) if land() else ""
			sides += 1
			if args.has("probe-trace"):
				say("held at %.2f,%.2f y=%.2f left=%.0f least=%.0f way=%s by=%s" % [p.x, p.y, w.hero_pos.y, left, least, way.slice(0, 5), stuck_by])
			await sidestep(_ahead(way, p) - p, mini(sides, 4))
			if ow() == w and ready_scene():
				p = Vector2(w.hero_pos.x, w.hero_pos.z)
				way_t = 0.0
				least = INF
				fresh = _left(way, p)
			side_t = clock + 1.6
			continue
		if clock >= step_t:
			step_t = clock + 4.0
			steps.append([roundi(p.x), roundi(p.y), roundi(left), way.size(), roundi(_ahead(way, p).x), roundi(_ahead(way, p).y)])
		steer(_ahead(way, p) - p)
		if args.has("probe-trace") and Engine.get_process_frames() % 12 == 0:
			say("step %.2f,%.2f aim %.1f,%.1f yaw=%.2f spd=%.1f keys=%s" % [p.x, p.y, _ahead(way, p).x, _ahead(way, p).y, w.cam_yaw, w.mover._spd if land() else 0.0, held.keys().filter(func(k): return held[k]).map(func(k): return OS.get_keycode_string(k))])
		await tick()
	let_go()
	if stuck_at != Vector2.INF and clock - mark_t > LONG:
		_stuck(stuck_at, clock - mark_t, what, "never got free", stuck_by)
	if not _over:
		stalls.append({"t": snappedf(base + clock, 0.1), "at": here(), "seconds": roundi(most), "on_the_way_to": what, "how": "walked the whole time and did not arrive", "steps": steps.slice(-20)})
		row("not reached", "%s after %.0f s of walking" % [what, most], {"steps": steps})
	return false


func _left(way: PackedVector2Array, p: Vector2) -> float:
	var next := _ahead(way, p)
	var d := p.distance_to(next)
	for i in range(maxi(way.find(next), 0), way.size() - 1):
		d += way[i].distance_to(way[i + 1])
	return d


## The next point of the way from where the hero is on it now: what has been run past since it was worked out is behind, and
## nobody turns back for it.
func _ahead(way: PackedVector2Array, p: Vector2) -> Vector2:
	if way.size() < 2:
		return p
	var at := 0
	var best := INF
	for i in mini(way.size() - 1, 6):
		var d := Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1]).distance_to(p)
		if d < best - 0.01:
			best = d
			at = i
	for i in range(at + 1, way.size()):
		if p.distance_to(way[i]) > 0.9:
			return way[i]
	return way[way.size() - 1]


func _stuck(p: Vector2, secs: float, what: String, how: String, by: String) -> void:
	stalls.append({"t": snappedf(base + clock, 0.1), "at": "%.1f,%.1f" % [p.x, p.y], "seconds": snappedf(secs, 0.1), "on_the_way_to": what, "how": how, "by": by})
	row("snag", "%.1f s at %.1f,%.1f on the way to %s, %s" % [secs, p.x, p.y, what, how], {"seconds": snappedf(secs, 0.1), "by": by})


## A step aside, longer each time it has to be done again.
func sidestep(d: Vector2, n := 1) -> void:
	var w := ow()
	var side := d.orthogonal().normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	var to := clock + rng.randf_range(0.5, 1.2) * n
	while clock < to and ow() == w and w.duel == null and not w._leaving:
		steer(side - d.normalized() * 0.3)
		await tick()


## The tower's rooms and the doorways between them, as the plan of the floor has them (tiers.gd).
func rooms(from: Vector2, to: Vector2) -> PackedVector2Array:
	var rs: Array = ow().rects
	var start := -1
	var goal := -1
	for i in rs.size():
		if (rs[i] as Rect2).grow(-0.3).has_point(from) and start < 0:
			start = i
		if (rs[i] as Rect2).grow(0.1).has_point(to) and goal < 0:
			goal = i
	if start < 0 or goal < 0 or start == goal:
		return PackedVector2Array([from, to])
	var came := {start: -1}
	var q := [start]
	while not q.is_empty():
		var u: int = q.pop_front()
		for v in rs.size():
			if not came.has(v) and (rs[u] as Rect2).intersects(rs[v]):
				came[v] = u
				q.append(v)
	if not came.has(goal):
		return PackedVector2Array([from, to])
	var out: Array = [to]
	var at := goal
	while came[at] >= 0:
		out.push_front((rs[at] as Rect2).intersection(rs[came[at]]).get_center())
		at = came[at]
	out.push_front(from)
	return PackedVector2Array(out)


## Watch what plays. An ending's film is left to run by itself to its end, with no key touched; any other is tapped on every 2.5 s.
func watch_film() -> void:
	var t0 := clock
	while _film() and clock < t0 + 240.0:
		var n: Node = get_tree().root.find_children("*", "", true, false).filter(func(x): return x.get_script() != null and str(x.get_script().resource_path).ends_with("cutscene.gd"))[0]
		var f := {"id": n.seq_id, "at": clock_face(), "shots": n._shots.size(), "seen": [], "ended": false, "skipped": false, "in_tower": bool(Run.data.in_tower)}
		var t1 := clock
		var ending: bool = str(n.seq_id).begins_with("end_") and not args.has("probe-hurry")
		n.finished.connect(func():
			f.ended = true
			f.skipped = n._skipped)
		var was := ""
		var tap_t := clock + 2.5
		while is_instance_valid(n) and not f.ended and clock < t0 + 240.0:
			var words := ""
			if n._i >= 0 and n._i < n._shots.size():
				var lines: Array = n._shots[n._i].get("lines", [])
				words = str(lines[mini(n._line, lines.size() - 1)].say) if not lines.is_empty() else ""
				if "%d/%d" % [n._i, n._line] != was:
					was = "%d/%d" % [n._i, n._line]
					f.seen.append({"shot": n._i + 1, "line": n._line + 1, "words": words, "after": snappedf(clock - t1, 0.1), "picture": n._tex != null})
			elif "_on_page" in n and n._on_page and was != "page":
				was = "page"
				f["card"] = {"after": snappedf(clock - t1, 0.1), "words": [n._page.title, "THE END", n._page.end, n._page.land]}
			if clock > tap_t and not ending:
				tap_t = clock + 2.5
				await tap(KEY_ENTER)
			await tick()
		f.seconds = snappedf(clock - t1, 0.1)
		films.append(f)
		row("cutscene", "%s: %d shots, %.0f s, %s" % [f.id, f.seen.map(func(x): return x.shot).max() if not f.seen.is_empty() else 0, f.seconds, ("skipped" if f.skipped else ("to its end" if f.ended else "NEVER ENDED")) + (", the end card" if f.has("card") else "")], {"film": f})
		if ending:
			await wait(1.0)
			row("after the film", "the screen: '%s', the hero is %s, paused %s" % [ow().hud.screen if ready_scene() else "-", "in the tower" if Run.data.in_tower else "on the land", get_tree().paused])
		await wait(0.3)


func _moved(was: String, now: String) -> String:
	var old := was.split(",")
	return " ".join(Array(now.split(",")).filter(func(x): return not x in old))


func stand(ms := 0.4) -> void:
	let_go()
	await wait(ms)


# ---------------------------------------------------------------- what a step asks

func place(id: String) -> Vector2:
	for pl in Land.PLACES:
		if pl.id == id:
			return pl.pos
	return Vector2.INF


func meet(id: String) -> bool:
	var pos := place(id)
	if pos == Vector2.INF:
		return false
	if not await go(func(): return pos, func(): return ow().near.get("id", "") == id and Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(pos) < 2.6, id):
		return false
	await stand(0.7)
	if ow().duel != null or ow().near.get("id", "") != id:
		return false
	await tap(KEY_E)
	await tick()
	var w := ow()
	if w.hud.screen != "talk":
		say("TALK did not open for %s (screen '%s', near %s)" % [id, w.hud.screen, w.near.get("id", "")])
		return false
	var words: Array = []
	while w.hud.screen == "talk":
		var t: Dictionary = w.hud._talk
		var line := str(t.lines[mini(int(t.i), t.lines.size() - 1)])
		if words.is_empty() or words[-1] != line:
			words.append(line)
		if int(t.i) >= (t.lines as Array).size() - 1 and not (t.choices as Array).is_empty():
			words.append("> " + str(t.choices[0][0]))
			await wait(0.8)
		await wait(clampf(line.length() * 0.03, 0.4, 3.0))  # a quick reader
		await tap(KEY_E)
		await wait(0.25)
		if _film():
			await watch_film()
	if w.hud.screen != "":
		await tap(KEY_ESCAPE)
	row("talk", id, {"words": words})
	return true


func hunt(want: Callable, what: String, most := 60.0) -> bool:
	if not land():
		return false
	var best := {}
	var bd := 1e9
	for e in ow().ents:
		# (one the trail does not lead to, because it stands inside a tower of the keep, is nobody to go for)
		if e.type in ["foe", "qfoe"] and want.call(e) and not (e.type == "foe" and ow().guide != null and ow().guide._walled(Vector2(e.pos.x, e.pos.z))):
			var dd := Vector2(e.pos.x - ow().hero_pos.x, e.pos.z - ow().hero_pos.z).length()
			if dd < bd:
				bd = dd
				best = e
	if best.is_empty():
		return false
	say("seeking %s, %.0f away at %.0f,%.0f" % [best.label, bd, best.pos.x, best.pos.z])
	var n0 := fights
	await go(func(): return Vector2(best.pos.x, best.pos.z), func(): return fights > n0 or ow().near == best and best.type == "qfoe", what, most)
	if fights == n0 and land() and ow().near == best:
		await tap(KEY_E)
		await wait(0.5)
		if ow().duel != null:
			await fight(ow().duel)
	return fights > n0


func levels(e: Dictionary) -> int:
	return int(Land.FOES.get(e.get("wild", ""), {}).get("level", 99))


func plain(e: Dictionary) -> bool:
	return not (e.has("band") or e.has("sworn") or e.has("bout") or e.has("marked"))


func rest_at_fire() -> void:
	var was := int(Run.data.potions)
	if await go(func(): return place("hearth"), func(): return ow().near.get("id", "") == "hearth", "the hearth", 60.0):
		await stand()
		await tap(KEY_E)
		await wait(0.4)
		if ow().hud.screen != "":
			await tap(KEY_ESCAPE)
		await wait(2.0)
		row("rest", "the hearth, flasks %d to %d" % [was, int(Run.data.potions)])


## After the first defeat: the hearth, then the foe that won, and if it wins again something nearer the hero's own level.
func recover() -> void:
	hands.recover = false
	if not land():
		return
	await rest_at_fire()
	if beaten_by.tower:
		return  # the story leads back to it by itself
	var at: PackedFloat64Array = str(beaten_by.at).split_floats(",")
	var spot := Vector2(at[0], at[1])
	var name0 := str(beaten_by.names[0])
	var kind := ""
	for k in Land.FOES:
		if Land.FOES[k].name == name0:
			kind = k
	var how := "no rematch"
	for i in 2:
		var n0 := fights
		var k0 := int(Run.data.kills)
		await go(func(): return spot, func(): return fights > n0 and int(Run.data.kills) > k0 or Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(spot) < 6.0, "the foe that won", 120.0)
		if land() and fights == n0:
			await hunt(func(e): return e.get("wild", "") == kind and plain(e), "the foe that won", 60.0)
		if fights == n0:
			row("recovery", "the foe that won is not there")
			break
		var won := int(Run.data.kills) > k0
		how = "won" if won else "lost again"
		row("recovery", "try %d after the defeat: %s" % [i + 1, how])
		if won:
			return
		await rest_at_fire()
	await train("recovery")


## An easier fight near the town, for a hero the road ahead is too hard for.
func train(why: String) -> bool:
	if not land():
		return false
	var k0 := int(Run.data.kills)
	var top := maxi(Run.combat_level() + 1, 2)
	var anchor := Vector2(8, -62)
	await go(func(): return anchor, func(): return int(Run.data.kills) > k0 or Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(anchor) < 12.0, "the Pale Acres", 90.0)
	if int(Run.data.kills) == k0:
		await hunt(func(e): return plain(e) and levels(e) <= top, "an easier fight", 60.0)
	var won := int(Run.data.kills) > k0
	row(why, "an easier fight, level %d or less: %s" % [top, "won" if won else "not won"])
	return won


func tower_step(st: Dictionary) -> void:
	if land():
		if await go(func(): return place("tower"), func(): return ow().near.get("id", "") == "tower" and ow().prompt() == "ENTER", "the tower gate", 200.0):
			await stand()
			await tap(KEY_E)
			await wait(1.0)
			if land() and ow().hud.screen == "talk":  # which stair?
				await wait(0.8)
				while land() and ow().hud.screen == "talk":
					await tap(KEY_E)
					await wait(0.9)
			var end := clock + 10.0
			while (not ready_scene() or land()) and clock < end:
				await tick()
			if not land():
				row("tower", "inside, stair %d" % ow().tier)
		return
	var want := "relic" if st.do == "find" else "guardian"
	var floor_ := int(st.get("relic", st.get("tier", 1)))
	var here_ := int(ow().tier)
	if here_ != floor_:
		await use("exit" if here_ < floor_ else "entry", "")
		return
	if want == "relic":
		await use("relic", "")
		return
	if args.get("probe-finish", "") == "spare" and floor_ >= Run.FLOORS and Run.data.relics.size() < Run.FLOORS:
		await use("relic", "")  # the Regent can be spared only with all five held
		return
	if int(Run.data.potions) < 2:
		await use("brazier", "")
	var n0 := fights
	var g := {}
	for e in ow().ents:
		if e.type == "foe" and e.get("kind", "") == "guardian":
			g = e
	if g.is_empty():
		return
	var p := Vector2(g.pos.x, g.pos.z)
	var k0 := int(Run.data.kills)
	await go(func(): return p, func(): return not Run.data.in_tower or ow().ents.all(func(e): return e.get("kind", "") != "guardian"), "the guardian", 120.0)
	if fights == n0 or int(Run.data.kills) == k0:
		return


## Walk up to the tower's own thing of that type and use it.
func use(type: String, _id: String) -> bool:
	var t := {}
	for e in ow().ents:
		if e.type == type:
			t = e
	if t.is_empty():
		return false
	var p := Vector2(t.pos.x, t.pos.z)
	if not await go(func(): return p, func(): return ow().near.get("type", "") == type, "the " + type, 90.0):
		return false
	await stand()
	await tap(KEY_E)
	await wait(0.6)
	if ready_scene() and ow().hud.screen != "":
		await tap(KEY_ESCAPE)
	while not ready_scene():
		await tick()
	row("tower", {"relic": "took the relic", "brazier": "rested at the brazier", "exit": "up the stair", "entry": "out of the gate" if land() else "down the stair"}.get(type, type))
	return true


func gather(st: Dictionary) -> void:
	for m in st.mats:
		if Run.mat(m) >= int(st.mats[m]):
			continue
		var had := Run.mat(m)
		var t0 := clock
		var g: Dictionary = (load("res://scripts/overworld_guide.gd") as GDScript).call(&"_mat", m, "")
		if g.is_empty():
			return
		var pick := func(e: Dictionary) -> bool: return e.type == "node" and not e.depleted and Land.NODES[e.node_id].mat == m and not e.has("robot_no")
		# A rock the hero has not the skill for is passed by: the trail itself then leads to a foe that carries the stuff.
		var from_node: bool = Land.NODES.values().any(func(n): return n.mat == m and Run.skill(n.skill) >= int(n.level))
		if not from_node or not ow().ents.any(pick):
			await go(func(): return g.pos, func(): return Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(g.pos) < float(g.r) or from_node and ow().ents.any(pick), "%s for %s" % [g.label, m], 200.0)
		if not land():
			return
		if not from_node:
			await hunt(func(e): return e.get("wild", "") != "" and e.get("wild", "") == g.get("foe", "") and plain(e), m)
		for round_ in 6:
			if not from_node or not land() or Run.mat(m) >= int(st.mats[m]) or _over:
				break
			var best := {}
			for e in ow().ents:
				if pick.call(e) and (best.is_empty() or e.pos.distance_squared_to(ow().hero_pos) < best.pos.distance_squared_to(ow().hero_pos)):
					best = e
			if best.is_empty():
				break
			var at := Vector2(best.pos.x, best.pos.z)
			if not await go(func(): return at, func(): return ow().near == best, str(Land.NODES[best.node_id].label), 40.0):
				best["robot_no"] = true  # out of reach: the next one
				continue
			await stand()
			var words := shown.size()
			await tap(KEY_E)
			await wait(0.3)
			if land() and ow()._gather.is_empty() and ow().duel == null:
				row("gather", "%s cannot be worked" % best.label, {"captions": shown.slice(words).map(func(c): return c[1]) + Run.captions.slice(-1)})
				return
			while land() and not ow()._gather.is_empty() and ow().duel == null and Run.mat(m) < int(st.mats[m]):
				await wait(0.2)
		row("gather", "%s %d to %d in %.0f s" % [m, had, Run.mat(m), clock - t0])
		return


## One round on what the trail asks for.
func act_on(g: Dictionary) -> void:
	var id := str(g.quest)
	if not Quests.started(id):
		var giver := str(Quests.QUESTS[id].giver)
		# Somebody who waits for goods asks for nothing else until they have them (Quests.talk): their errand first.
		for other in Quests.ids():
			if Quests.active(other) and Quests.step(other).do == "bring" and Quests.step_to(Quests.step(other)) == giver:
				if not held_up.has(other):
					held_up[other] = id
					row("held up", "%s offers %s only after %s" % [Quests.NPCS.get(giver, giver), Quests.QUESTS[id].name, Quests.QUESTS[other].name])
				if Quests._has_mats(Quests.step(other).mats):
					await meet(giver)
				else:
					await gather(Quests.step(other))
				return
		await meet(giver)
		return
	var st := Quests.step(id)
	if not land() and not st.do in ["find", "win"]:
		await use("entry", "")
		return
	match str(st.do):
		"talk", "choose":
			await meet(Quests.step_to(st))
		"bring":
			if Quests._has_mats(st.mats):
				await meet(Quests.step_to(st))
			else:
				await gather(st)
		"reach":
			var q := quests()
			await go(func(): return g.pos, func(): return quests() != q, str(g.label), 200.0)
		"find", "win":
			await tower_step(st)
		"kill":
			await go(func(): return g.pos, func(): return Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(g.pos) < float(g.r), str(g.label), 200.0)
			await hunt(func(e): return e.get("wild", e.get("quest", "")) in st.foes or e.get("quest", "") in st.foes, str(g.label))
		_:
			_stop("the robot has no way to do '%s' (%s)" % [st.do, id])


# ---------------------------------------------------------------- what is worn and bought

## What a player reads on a piece: a weapon's damage (the robot keeps to the long blades it knows), a piece of armour's defence and health.
func worth(id: String) -> float:
	var i := Items.info(id)
	if Items.slot_of(id) == "weapon":
		if str(i.family) != "longsword":
			return 0.0
		return float(Run.stats_with(id).damage)
	return float(i.get("def", 0)) + float(i.get("hp", 0)) / 5.0


## [slot, id] of the better pieces already in the bag, or on sale at the smith for what is in the purse (one a slot, the best).
func better(sale: bool) -> Array:
	var out: Array = []
	for slot in ["weapon", "armour", "helm", "shield"]:
		var on := str(Run.data.equipped.get(slot, ""))
		var best := on
		var pool: Array = Run.data.inventory.duplicate()
		if sale:
			pool = Items.for_slot(slot)
			if slot == "weapon":
				pool = pool + Run.arms().today()
			elif Run.wear() != null:
				pool = pool + Run.wear().today()
		for id: String in pool:
			if Items.slot_of(id) != slot or not Run.can_use(id) or sale and (Run.data.inventory.has(id) or Items.info(id).get("loot", false) or int(Items.info(id).price) > int(Run.data.gold)):
				continue
			if worth(id) > worth(best) * 1.05:
				best = id
		if best != on:
			out.append([slot, best])
	return out


## Lay the pointer's click on a thing of the cloth until it is worn: one to read it, one to put it on (and one more to say yes to the price).
func take(slot: String, id: String, strip: int) -> bool:
	var hud: Control = ow().hud
	var bag: Object = hud.gear
	if not bag.has_method("_strip_rect"):
		return false
	await click(at_of(hud, bag._strip_rect(strip).get_center()))
	await wait(0.3)
	if args.has("probe-trace"):
		say("cloth: win %s vp %s strip %s tab %s pick %s page %s at %d of %d cell %s" % [get_window().size, get_viewport().get_visible_rect().size, bag._strip_rect(strip), hud.tab, hud.pick, hud.page, bag._things().find(id), bag._things().size(), bag._cell(0)])
	for turn in 8:
		var per: int = bag._across() * bag._down()
		var at: int = bag._things().find(id)
		if at < 0:
			return false
		if at / per == hud.page:
			for i in 4:
				await click(at_of(hud, bag._cell(at % per).get_center()))
				await wait(0.5)
				if str(Run.data.equipped.get(slot, "")) == id:
					return true
				at = bag._things().find(id)
				if at < 0:
					return false
			return false
		await click(at_of(hud, bag._turn_at(1)))
		await wait(0.3)
	return false


## Put on what the bag holds that is better than what is worn (I).
func dress() -> void:
	if not land() or args.get("probe-shop", "1") == "0":
		return
	var want := better(false)
	if want.is_empty():
		return
	await stand()
	await tap(KEY_I)
	await wait(0.4)
	for w in want:
		var was := str(Run.data.equipped.get(w[0], ""))
		var ok := await take(w[0], w[1], 1 if w[0] == "weapon" else 2)
		row("worn", "%s: %s in place of %s%s" % [w[0], Items.info(w[1]).name, Items.info(was).name if was != "" else "nothing", "" if ok else " COULD NOT BE PUT ON"], {"note": ow().hud._note})
	await tap(KEY_ESCAPE)
	await wait(0.2)


var _shopped := -999.0
## At the smith's, when the town is near and the purse holds the price of something better: a flask first, then the dearest gain.
func shop() -> void:
	if not land() or args.get("probe-shop", "1") == "0" or clock < _shopped + 120.0 or not Quests.cond("quest:oath"):
		return
	var at := place("smith")
	if Vector2(ow().hero_pos.x, ow().hero_pos.z).distance_to(at) > 60.0:
		return
	var flasks: bool = int(Run.data.potions) < Items.MAX_FLASKS and int(Run.data.gold) >= Items.FLASK_PRICE * 2
	if better(true).is_empty() and not flasks:
		return
	_shopped = clock
	if not await go(func(): return at, func(): return ow().near.get("type", "") == "smith", "the smith", 60.0):
		return
	await stand(0.7)
	var hud: Control = ow().hud
	for i in 12:
		if hud.screen == "shop" or ow().duel != null:
			break
		if hud.screen == "talk":  # he has something to say, and his wares are the last thing he offers
			var t: Dictionary = hud._talk
			if int(t.i) >= (t.lines as Array).size() - 1 and not (t.choices as Array).is_empty() and str(t.choices[-1][1]) == "shop":
				for k in (t.choices as Array).size() - 1:
					await tap(KEY_DOWN)
		await tap(KEY_E)
		await wait(0.9)
	if hud.screen != "shop":
		row("shop", "the smith's wares did not open (screen '%s')" % hud.screen)
		if hud.screen != "":
			await tap(KEY_ESCAPE)
		return
	var gold := int(Run.data.gold)
	var bought: Array = []
	if flasks:
		await click(at_of(hud, hud.gear._strip_rect(3).get_center()))
		await wait(0.3)
		var i0: int = hud.gear._things().find("flask")
		for i in 2 + Items.MAX_FLASKS:
			if int(Run.data.potions) >= Items.MAX_FLASKS or int(Run.data.gold) < Items.FLASK_PRICE or i0 < 0:
				break
			var had := int(Run.data.potions)
			await click(at_of(hud, hud.gear._cell(i0).get_center()))
			await wait(0.4)
			if int(Run.data.potions) > had:
				bought.append("flask")
	for i in 4:
		var want := better(true)
		if want.is_empty():
			break
		want.sort_custom(func(a, b): return worth(a[1]) / maxf(worth(str(Run.data.equipped[a[0]])), 1.0) > worth(b[1]) / maxf(worth(str(Run.data.equipped[b[0]])), 1.0))
		var w: Array = want[0]
		if not await take(w[0], w[1], 0 if w[0] == "weapon" else 1):
			row("shop", "%s could not be bought" % Items.info(w[1]).name, {"note": hud._note})
			break
		bought.append("%s %s (%d)" % [w[0], Items.info(w[1]).name, int(Items.info(w[1]).price)])
	await tap(KEY_ESCAPE)
	await wait(0.3)
	row("shop", "spent %d: %s" % [gold - int(Run.data.gold), ", ".join(bought)], {"worn": Run.data.equipped.duplicate(), "damage": snappedf(Run.stats().damage, 0.1), "defence": Run.stats().defence, "for_sale_left": better(true)})


## The voluntary first fight, asked for on the quest page as a player asks for it.
func blade() -> void:
	var guide: Variant = ow().guide
	var prior := step_now()
	if not await blade_toggle() or guide.job != "blade":
		return _stop("First Blade could not be chosen in the scroll")
	row("first blade", "asked for in the scroll")
	var n0 := fights
	await go(func(): return guide.current().get("target", guide.current().get("pos", Vector2.ZERO)), func(): return fights > n0 or guide.job != "blade", "First Blade", 150.0)
	await wait(1.0)
	row("first blade", "%s, the trail is %s" % ["fought" if fights > n0 else "NO FIGHT CAME", "back on the story" if guide.job == "" and step_now() == prior else "NOT back on the story"])
	if guide.job == "blade":
		await blade_toggle()


# ---------------------------------------------------------------- the run

func campaign() -> void:
	until = float(args.get("probe-minutes", "15")) * 60.0
	base = float(args.get("probe-base", "0"))
	lost_once = args.get("probe-lost", "0") == "1"
	hands["fumble"] = args.has("probe-fumble")
	while not ready_scene():
		await tick()
	await wait(1.0)
	var resumed: bool = args.has("probe-base")
	var fresh: bool = Run.data.quests.is_empty() and int(Run.data.kills) == 0
	print("CAMPTHEN ", JSON.stringify(Run.data))
	var start: String = args.get("probe-start", "")
	acts = ACTS.map(func(a): return a[1]).filter(func(q): return Quests.cond("quest:" + q))
	_act_from = {"t": base, "worn": Run.data.equipped.duplicate()}
	row("title", "resumed from a save" if resumed else "an empty save", {"xp_rate": float((load("res://scripts/craft.gd") as GDScript).get(&"XP_RATE")), "test_start": Run.test_start, "user_dir": OS.get_user_data_dir(), "seed": rng.seed, "miss": hands.miss})
	if resumed == fresh and start == "" or Run.test_start != start:
		return _stop("the save is not what was asked for")
	await tap(KEY_ENTER)
	var guard := clock + 90.0
	while (not ow().started or get_tree().paused or _film()) and clock < guard:
		await tap(KEY_ENTER)
		await wait(0.5)
	await wait(1.5)
	row("begins", "the hero can walk", {"captions": shown.map(func(c): return c[1])})
	if start != "":
		lost_once = true
	var bladed := not args.has("probe-blade") or resumed
	var at := ""
	var tries := 0
	while clock < until and not _over:
		if hands.get("recover", false):
			await recover()
			continue
		if not bladed and Quests.active("oath") and land():
			bladed = true
			await blade()
			continue
		# Nobody has beaten the hero by the time The First Oath is sworn: look for somebody who will.
		if due_to_lose() and not Quests.active("oath") and land():
			if not await hunt(plain, "a fight to lose", 60.0):
				await train("a fight to lose")
			if not lost_once:
				tries += 1
				if tries > TRIES:
					return _stop("no fight could be lost")
			continue
		var g: Dictionary = (load("res://scripts/overworld_guide.gd") as GDScript).call(&"goal")
		if g.is_empty():
			await wait(3.0)
			if ((load("res://scripts/overworld_guide.gd") as GDScript).call(&"goal") as Dictionary).is_empty():
				return _stop("no objective: the trail leads nowhere (%s)" % step_now())
			continue
		boundaries()
		await dress()
		await shop()
		var q := quests()
		var s := step_now()
		var in0: bool = Run.data.in_tower
		var mats0: Dictionary = Run.data.mats.duplicate()
		await act_on(g)
		await wait(0.4)
		if _over:
			return
		if quests() != q or Run.data.in_tower != in0 or Run.data.mats != mats0:
			tries = 0
			if quests() != q:
				row("step", "%s is done; next %s" % [s, step_now()] if step_now() != s else "moved on: %s" % _moved(q, quests()))
			continue
		tries += 1
		if int(falls.get(s, 0)) >= 2 and int(falls.get(s, 0)) % 2 == 0 and land() and not hands.get("recover", false):
			row("wall", "beaten %d times on %s: an easier fight first" % [falls[s], s])
			await rest_at_fire()
			for i in 2:
				await train("training")
		elif land() and int(falls.get(s, 0)) > 0 and int(Run.data.potions) < 2:
			await rest_at_fire()
		if tries >= TRIES * (2 if int(falls.get(s, 0)) > 0 else 1):
			return _stop("%d rounds on %s and nothing moved" % [tries, s])
	if _over:
		return
	row("time", "the time is up")
	_end("OK")
