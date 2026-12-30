extends RefCounted

## War's fighting as the player sees and plays it (war.gd holds it as `fight`; the rules are war_sim.gd's alone).
## Turns keys and gestures into the fight's commands, plays the figures' swings, guards, dodges and hits from the
## rules' events, flies the arrows, and draws the health bars, the soft lock, the ink tell over whoever is winding up
## at the hero (duel_read.gd's brush and palette, loaded at the first blow) and the parry flash, which only this
## player sees and which stops nothing.
##
## Keys: J light swing, K heavy swing, L slam (a heavy weapon), F held guards, Q deflects, Shift dodges the way the
## hero is walking (else away from the foe), R shoots. Touch and mouse, on the right half of the screen while a
## hostile player is locked: a swipe sideways is a light swing, down a heavy one (a slam with a heavy weapon), up a
## deflect; a still press held guards; a tap dodges to that side.

const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
const Tune := preload("res://scripts/combat_tune.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Look := preload("res://scripts/look.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const SWIPE_MIN := 60.0
## Health bars and tells are drawn this near the hero, in metres.
const NEAR := 26.0
## The rules' events this file answers, and the ones the `war-fight` check reads as `WARF` lines.
const EVENTS := ["swing", "aim", "block", "dodge", "deflect", "struck", "blocked", "parried", "dodged", "whiffed", "shot", "shot_hit",
	"deflected", "shot_end", "downed"]
const LOGGED := ["swing", "parried", "dodged", "shot", "deflected", "downed"]

var war: RefCounted
var ow: Overworld
var sim: RefCounted
var me := ""
## The hero's soft lock: the nearest hostile player in reach, or "".
var lock := ""
## What the fight scenario counts for its report (`WAR fight`).
var stats := {"swings": 0, "struck": 0, "blocked": 0, "parried": 0, "perfect": 0, "dodged": 0, "slams": 0, "slam_dodged": 0, "whiffed": 0,
	"shots": 0, "deflected": 0, "shot_hit": 0, "downed": 0}

var _gest := {}
var _holding := false
var _flash := 0.0
var _flash_col := Color.WHITE
var _open_key := ""
var _open_flash := 0.0
var _arrows := {}
var _acts := {}
var _face := {}
var _dirs := {}
var _read: GDScript
## war_fight_read.gd, once two or more strike at the hero, and the tick each last did.
var _guide: GDScript
var _struck_at := {}
var _clock := 0.0


func _init(owner_war: RefCounted, hero_id: String) -> void:
	war = owner_war
	ow = war.ow
	sim = war.sim
	me = hero_id


## duel_read.gd, for its brush and its palette: loaded at the first blow, not with War.
func _ink() -> GDScript:
	if _read == null:
		_read = load("res://scripts/duel_read.gd")
	return _read


func _fig(id: String) -> FighterVisual:
	if id == me:
		return ow.hero
	if war.has_method("figure"):
		return war.figure(id) if id != "" else null  # a raid on the story's land (raid.gd) keeps its own figures
	return ow._remote[id].node if id != "" and ow._remote.has(id) and ow._remote[id].type == "player" else null


# ---------------------------------------------------------------- the hero's commands

func swing(k: String) -> void:
	if sim.players.has(me) and k == "slam" and not bool(sim.weapon_of(sim.players[me]).heavy):
		k = "heavy"
	war.act({"c": "swing", "k": k, "at": lock})


func hold(on: bool) -> void:
	_holding = on
	war.act({"c": "block", "on": on, "touch": Look.touch()})


func deflect() -> void:
	war.act({"c": "deflect", "touch": Look.touch()})


func shoot() -> void:
	war.act({"c": "shoot"})


## Dodge along a direction on the ground (the rules' x and z).
func dodge(dir: Vector2) -> void:
	if dir.length() > 0.01:
		war.act({"c": "dodge", "dx": roundi(dir.normalized().x * 1000.0), "dz": roundi(dir.normalized().y * 1000.0)})


## The camera's right on the ground: a tap on the right of the screen dodges this way.
func _right() -> Vector2:
	return Vector2(cos(ow.cam_yaw), -sin(ow.cam_yaw))


## The way the hero is walking, else away from the locked player, else back toward the camera.
func _dodge_free() -> void:
	var p: Dictionary = sim.players.get(me, {})
	if p.is_empty():
		return
	if p.dx != 0 or p.dz != 0:
		dodge(Vector2(p.dx, p.dz))
	elif lock != "":
		dodge(Vector2(p.x - sim.players[lock].x, p.z - sim.players[lock].z))
	else:
		dodge(Vector2(sin(ow.cam_yaw), cos(ow.cam_yaw)))


## From the HUD, before it reads the event itself. True when the fight took it.
func input(h: WorldHud, event: InputEvent) -> bool:
	if event is InputEventKey:
		if event.echo:
			return false
		if not event.pressed:
			if event.keycode == KEY_F and _holding:
				hold(false)
				return true
			return false
		match event.keycode:
			KEY_J: swing("light")
			KEY_K: swing("heavy")
			KEY_L: swing("slam")
			KEY_F: hold(true)
			KEY_Q: deflect()
			KEY_R: shoot()
			KEY_SHIFT: _dodge_free()
			_: return false
		return true
	if event is InputEventScreenTouch:
		if event.pressed:
			if lock == "" or not _zone(h, event.position):
				return false
			_gest[event.index] = {"at": event.position, "ms": Time.get_ticks_msec(), "moved": false, "mode": ""}
			return true
		if not _gest.has(event.index):
			return false
		var g: Dictionary = _gest[event.index]
		_gest.erase(event.index)
		if g.mode == "block":
			hold(false)
		elif g.mode == "" and not g.moved:
			dodge(_right() * (-1.0 if (g.at as Vector2).x < h.size.x * 0.75 else 1.0))
		return true
	if event is InputEventScreenDrag and _gest.has(event.index):
		var g: Dictionary = _gest[event.index]
		var v: Vector2 = event.position - (g.at as Vector2)
		if v.length() >= float(Tune.READ.tap_move):
			g.moved = true
		if g.mode == "" and v.length() >= SWIPE_MIN:
			g.mode = "swipe"
			if absf(v.y) > absf(v.x):
				if v.y < 0.0:
					deflect()
				else:
					swing("slam")
			else:
				swing("light")
		return true
	return false


## The part of the screen the fight's gestures own while a player is locked: the right half, less the HUD's buttons.
func _zone(h: WorldHud, pos: Vector2) -> bool:
	if pos.x < h.size.x * 0.5 or pos.y < 170.0:
		return false
	var b := h._buttons()
	return not ((b.act as Rect2).has_point(pos) and ow.prompt() != "")


# ---------------------------------------------------------------- once a tick

## Before the rules' step: the lock, and a guard that is held but was refused is asked for again.
func tick() -> void:
	lock = sim.lock_of(me)
	if not sim.players.has(me):
		return
	var p: Dictionary = sim.players[me]
	if _holding and ow.hud.screen != "":
		hold(false)
	if _holding and int(p.bt) < 0 and sim.can_act(p):
		war.act({"c": "block", "on": true, "touch": Look.touch()})
	var th := _threats()
	if th.is_empty():
		_open_key = ""
	else:
		# The "ting" as the window opens on the blow that lands first.
		var first: Dictionary = th[0]
		if int(first.lands) - sim.tick + 1 <= int(first.win) and _open_key != first.key and first.kind != "slam":
			_open_key = first.key
			_open_flash = 1.0
			if not war.auto:
				ow.sfx.play(String(Tune.READ.ting_sound), float(Tune.READ.ting_db), 0.0, float(Tune.READ.ting_pitch))
				if Look.touch():
					Input.vibrate_handheld(int(Tune.READ.ting_buzz))


## After the step: who faces whom, and a figure whose stagger is over stands up straight.
func after() -> void:
	for id: String in sim.players:
		var p: Dictionary = sim.players[id]
		if _acts.get(id, "") == "stag" and p.act != "stag" and _fig(id) != null:
			_fig(id).play(&"idle")
		_acts[id] = p.act
		var to := ""
		if p.act != "" and p.act != "stag":
			to = p.tg
		elif int(p.bt) >= 0 or (id == me and lock != "" and p.dx == 0 and p.dz == 0 and not p.going):
			to = lock if id == me else sim.lock_of(id)
		_face[id] = to
	for id: String in _acts.keys():
		if not sim.players.has(id):
			_acts.erase(id)
			_face.erase(id)


## What is coming at the hero, soonest first: [{key, kind, lands, lead, win, from}].
func _threats() -> Array:
	var out: Array = []
	if not sim.players.has(me):
		return out
	var touch: bool = Look.touch()
	for id: String in sim.players:
		var o: Dictionary = sim.players[id]
		if o.tg == me and sim.BLOWS.has(o.act):
			var lead := int(o.a1) - int(o.a0)
			out.append({"key": "%s %d" % [id, o.a0], "kind": o.act, "lands": int(o.a1), "lead": lead, "win": sim.window_ticks(lead, touch), "from": id})
	for s: Dictionary in sim.shots:
		if s.p == me:
			out.append({"key": "shot %d" % s.id, "kind": "shot", "lands": int(s.lands), "lead": int(s.fly), "win": sim.window_ticks(int(s.fly), touch),
				"from": String(s.by), "id": int(s.id)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.lands < b.lands or (a.lands == b.lands and a.key < b.key))
	return out


# ---------------------------------------------------------------- the rules' events

func event(e: Dictionary) -> void:
	if not EVENTS.has(e.e):
		return
	if war.auto and war.fight_mode:
		_log(e)
	var who := String(e.get("p", ""))
	var by := String(e.get("by", ""))
	var d := _fig(who)
	var a := _fig(by)
	var mine := who == me
	var loud: bool = (mine or by == me) and not war.auto
	match e.e:
		"swing":
			var dir: int = AttackDef.Dir.OVER if e.k != "light" else (AttackDef.Dir.LEFT if int(e.lands) % 2 == 0 else AttackDef.Dir.RIGHT)
			_dirs[who] = dir
			if d != null:
				d.swings = str(Items.info(Items.stand_in(sim.players[who].w)).get("family", ""))
				d.play(&"leap" if e.k == "slam" else &"windup", dir, int(e.w) * Sim.TICK)
				d.set_tell(_ink().BLOOD if e.k == "slam" else (_ink().EMBER if e.k == "heavy" else _ink().BONE), int(e.w) * Sim.TICK * 0.7)
		"aim":
			if d != null:
				d.play(&"aim", 0, int(e.w) * Sim.TICK)
		"block":
			if d != null:
				d.play(&"block" if e.on else &"idle")
		"dodge":
			if d != null:
				# To the figure's own left or right, or back when that is more the way.
				var facing := Vector2(-sin(d.rotation.y), -cos(d.rotation.y))
				var way := Vector2(e.dx, e.dz).normalized()
				d.play(&"dodge", -2 if way.dot(facing) < -0.7 else (1 if facing.cross(way) > 0.0 else -1))
			if mine and loud:
				ow.sfx.play("dash", -6.0)
		"deflect":
			if d != null:
				d.play(&"slash", 2, 0.12)
		"struck", "blocked", "parried", "dodged", "whiffed":
			var slam_open: bool = e.e == "dodged" and e.k == "slam"
			if a != null:
				a.set_tell(Color.BLACK, 0.1)
				if e.e == "parried" or slam_open:
					a.play(&"stagger")
				elif e.k != "slam":
					a.play(&"strike", int(_dirs.get(by, AttackDef.Dir.OVER)), 0.2)
			if d != null:
				match e.e:
					"struck":
						d.play(&"hit", 1, 0.2)
						d.flash(Color(1.0, 0.2, 0.15))
					"blocked":
						d.play(&"guard")
					"parried":
						d.play(&"parry", 1)
			if mine and e.e == "parried":
				_flash_now(Tune.READ.panel_red if e.perfect else _ink().BONE)
			if loud:
				ow.sfx.play({"struck": "slam" if e.k == "slam" else "hit", "blocked": "block", "parried": "clang", "dodged": "whoosh", "whiffed": "whoosh"}[e.e],
					-3.0)
				if mine and e.e == "struck":
					ow.sfx.play("hurt", -4.0)
		"shot":
			if a != null:
				a.play(&"shoot", 0, 0.05)
			if loud:
				ow.sfx.play("bow_loose", -5.0)
			_arrow(e)
		"shot_hit":
			_arrow_gone(int(e.id))
			if d != null:
				d.play(&"hit", 1, 0.2)
				d.flash(Color(1.0, 0.2, 0.15))
			if mine and not war.auto:
				ow.sfx.play("hurt", -4.0)
				Run.xp_log.append("An arrow: -%d health" % e.dmg)
		"deflected":
			_arrow_gone(int(e.id))
			if d != null:
				d.play(&"parry", 1)
			if mine:
				_flash_now(Tune.READ.panel_red if e.perfect else _ink().BONE)
				if not war.auto:
					ow.sfx.play("clang", -3.0)
		"shot_end":
			_arrow_gone(int(e.id))
		"downed":
			if d != null:
				d.play(&"idle")
				d.set_tell(Color.BLACK, 0.1)
			if mine:
				_holding = false
				_gest.clear()
				ow.hud.announce("YOU WENT DOWN", 2500)
				ow.hud._caption = ""  # what was being said gives way to it
				Run.captions.push_front("You are down. %s You come round %s." % ["Nothing was lost." if e.sack == "" else "Your %s lie in a grave sack where you fell." % (
					"bag, your garlic and your gear" if e.zone == "full" else "bag and your garlic"), "at your clan's banner" if e.to == "banner" else "in Ballusbag"])
			elif by == me:
				Run.xp_log.append("%s is down" % sim.players[who].name)


func _flash_now(col: Color) -> void:
	_flash = float(Tune.READ.panel_time)
	_flash_col = col


## The fight scenario's counts and its tick log, from the events alone.
func _log(e: Dictionary) -> void:
	match e.e:
		"swing":
			stats.swings += 1
			if e.k == "slam":
				stats.slams += 1
		"struck", "blocked", "whiffed", "shot_hit", "downed":
			stats[e.e] += 1
		"parried", "deflected":
			stats[e.e] += 1
			if e.e == "parried" and e.perfect:
				stats.perfect += 1
		"dodged":
			stats.dodged += 1
			if e.k == "slam":
				stats.slam_dodged += 1
		"shot":
			stats.shots += 1
	if LOGGED.has(e.e):
		var parts: Array = ["WARF", str(e.t), e.e]
		for k: String in e:
			if k != "t" and k != "e":
				parts.append("%s=%s" % [k, e[k]])
		print(" ".join(parts))


# ---------------------------------------------------------------- the picture

func _arrow(e: Dictionary) -> void:
	var from := Vector3.ZERO
	if e.by != "":
		if _fig(e.by) == null:
			return
		from = _fig(e.by).position + Vector3(0, 1.4, 0)
	elif e.has("from"):
		from = war._spot(Vector2i(int(e.from[0]), int(e.from[1]))) + Vector3(0, 4.8, 0)
	elif sim.forts.has(e.clan) and sim.forts[e.clan].pieces.has(e.n):
		var at: Dictionary = Sim.piece_at(sim.forts[e.clan], sim.forts[e.clan].pieces[e.n])
		from = war._spot(Vector2i(at.x, at.z)) + Vector3(0, 3.4, 0)
	else:
		return
	if from.distance_to(ow.hero_pos) > war.HIDE:
		return
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, 0.8)
	var node := Kit._part(ow, box, from, Kit.mat("war_arrow", Color(0.85, 0.8, 0.7)))
	_arrows[int(e.id)] = {"node": node, "from": from, "p": e.p, "t0": int(e.t), "lands": int(e.lands)}


func _arrow_gone(id: int) -> void:
	if _arrows.has(id):
		(_arrows[id].node as Node).queue_free()
		_arrows.erase(id)


func _where(id: String) -> Vector3:
	if war.has_method("where"):
		return war.where(id)
	return ow.hero_pos if id == me else (ow._remote[id].pos if ow._remote.has(id) else war._spot(Vector2i(sim.players[id].x, sim.players[id].z)))


## Once a frame, after the figures were put in their places.
func frame(delta: float) -> void:
	_clock += delta
	_flash = maxf(_flash - delta, 0.0)
	_open_flash = maxf(_open_flash - delta * 4.0, 0.0)
	ow.mover.aside = lock != ""
	for id: String in _face:
		var to: String = _face[id]
		if to == "" or not sim.players.has(to) or not sim.players.has(id):
			continue
		var v := _where(to) - _where(id)
		var yaw := atan2(-v.x, -v.z)
		if id == me:
			ow.hero_yaw = lerp_angle(ow.hero_yaw, yaw, minf(delta * 12.0, 1.0))
			ow.hero.rotation.y = ow.hero_yaw
			# The soft lock turns the camera too, slowly, unless the player has just turned it by hand.
			ow.look_cool -= delta
			if ow.look_cool <= 0.0:
				ow.cam_yaw = lerp_angle(ow.cam_yaw, yaw, minf(delta * 1.4, 1.0))
		elif _fig(id) != null:
			_fig(id).rotation.y = lerp_angle(_fig(id).rotation.y, yaw, minf(delta * 12.0, 1.0))
	var now: float = sim.tick + war.tick_part()
	for id: int in _arrows.keys():
		var a: Dictionary = _arrows[id]
		if not sim.players.has(a.p) or now > float(a.lands) + 3.0:
			_arrow_gone(id)
			continue
		var k := clampf((now - float(a.t0)) / maxf(float(a.lands - a.t0), 1.0), 0.0, 1.0)
		var to := _where(a.p) + Vector3(0, 1.2, 0)
		var node: Node3D = a.node
		node.position = (a.from as Vector3).lerp(to, k) + Vector3(0, sin(k * PI) * 0.8, 0)
		if node.position.distance_to(to) > 0.2:
			node.look_at(to)
	if not war.auto:
		var held := int(float(Tune.READ.hold_time) * 1000.0)
		for index in _gest:
			var g: Dictionary = _gest[index]
			if g.mode == "" and not g.moved and Time.get_ticks_msec() - int(g.ms) >= held:
				g.mode = "block"
				hold(true)


## Over the land, under the HUD's own buttons: health, the lock, the tells and the flash.
func draw(h: WorldHud) -> void:
	if not sim.players.has(me):
		return
	var s := h.size
	for id: String in sim.players:
		var p: Dictionary = sim.players[id]
		var busy: bool = p.act != "" or int(p.bt) >= 0 or id == lock or (id == me and lock != "")
		if int(p.hp) >= sim.full(p) and not busy:
			continue
		var wp := _where(id) + Vector3(0, 2.25, 0)
		if wp.distance_to(ow.hero_pos) > NEAR or ow.cam.is_position_behind(wp):
			continue
		var c := ow.cam.unproject_position(wp)
		var frac := clampf(float(p.hp) / sim.full(p), 0.0, 1.0)
		h.draw_rect(Rect2(c.x - 27, c.y - 4, 54, 8), Color(0, 0, 0, 0.6))
		h.draw_rect(Rect2(c.x - 25, c.y - 2, 50.0 * frac, 4), Color(0.9, 0.25, 0.2) if frac < 0.34 else (Color(0.5, 0.9, 0.5) if id == me else Color(0.95, 0.8, 0.3)))
		if p.act == "stag":
			h._text("OPEN", c + Vector2(0, -8), 16, Color(1, 1, 1, 0.9))
		elif id == lock:
			h._diamond(c + Vector2(0, -14), 6.0, Color(1.0, 0.48, 0.12))
	var ths := _threats()
	for th: Dictionary in ths:
		_struck_at[th.from] = sim.tick
	var many: bool = _struck_at.values().filter(func(t: int) -> bool: return sim.tick - t < 50).size() > 1
	if many and _guide == null:
		_guide = load("res://scripts/war_fight_read.gd")
	var guided: bool = many and Run.data.assist
	if guided:
		_guide.strip(h, s, ths, sim.tick + war.tick_part())
	for i in mini(ths.size(), 4 if many else 3):
		_tell(h, ths[i], i + 1 if guided else 0)
	if _flash > 0.0:
		var k := _flash / float(Tune.READ.panel_time)
		# Reduce flashing (save key `calm`): a pale edge, no red.
		var col := Color(1, 1, 1, 0.12 * k) if bool(Run.data.get("calm", false)) else Color(_flash_col, 0.4 * k)
		h.draw_rect(Rect2(Vector2.ZERO, s), col)
	if lock != "":
		var keys := "Swipe: strike     Hold: guard     Tap: dodge     Swipe up: deflect" if Look.touch() else "RT strike     RB heavy     LB guard     B dodge     LT deflect" if Look.pad() else "J strike     K heavy     F guard     Shift dodge     Q deflect"
		_line(h, keys, 220.0 if war.has_method("figure") else 232.0)


## A line of keys on a brush stroke, so it reads against any sky.
func _line(h: WorldHud, words: String, y: float, col := Color.WHITE) -> void:
	var w := ceilf((h.text_width(words, 17) + 70.0) / 40.0) * 40.0  # in steps: each width is a shape kept
	if Look.cel():
		InkUi.stroke(h, Rect2((h.size.x - w) * 0.5, y - 22.0, w, 32), InkUi.INK, 5, 0.78, "keys ")
	else:
		h.draw_rect(Rect2((h.size.x - w) * 0.5, y - 20.0, w, 28), Color(0, 0, 0, 0.55))
	h._text(words, Vector2(h.size.x * 0.5, y), 17, col)


## The ink tell over whoever is winding up at the hero (or over the hero for an arrow): the stroke fills through the
## windup and is full, pale and pulsing while the parry window is open, with a blood core on the perfect tick.
## `order` is its place among the blows on their way when several strike, else 0.
func _tell(h: WorldHud, th: Dictionary, order := 0) -> void:
	var R := _ink()
	var from := String(th.from)
	var wp := ow.hero_pos + Vector3(0, 2.9, 0)
	if th.kind != "shot" and sim.players.has(from):
		wp = _where(from) + Vector3(0, 1.5, 0)
	if wp.distance_to(ow.hero_pos) > NEAR:
		return
	var hid: bool = ow.cam.is_position_behind(wp)
	var c := Vector2.ZERO if hid else ow.cam.unproject_position(wp)
	if hid or not Rect2(Vector2.ZERO, h.size).has_point(c):
		if order == 0:
			return
		c = _guide.edge(ow.cam, h.size, wp)
	if order > 0:
		_guide.number(h, order, c + Vector2(46.0, -30.0), 13.0, order == 1)
	var length: float = R.LENGTH * 0.55
	var width: float = R.WIDTH * 0.6
	var left: int = int(th.lands) - sim.tick + 1
	var left_f: float = float(left) - float(war.tick_part())
	var lead := float(th.lead)
	var win := float(th.win)
	if th.kind == "slam":
		var k := clampf(1.0 - left_f / maxf(lead, 1.0), 0.0, 1.0)
		for side: float in [-1.0, 1.0]:
			R.brush(h, c + Vector2(side * 34.0, 0), c + Vector2(side * (70.0 + 50.0 * k), 0), width, Color(R.BLOOD, 0.55 + 0.45 * k))
		h._text("SLAM: DODGE", c + Vector2(0, 52), 22, R.BLOOD)
		return
	var d := Vector2.UP if th.kind != "light" else (Vector2.LEFT if int(th.lands) % 2 == 0 else Vector2.RIGHT)
	var tail := c - d * length * 0.5
	var tip := c + d * length * 0.5
	var base: Color = R.EMBER if th.kind == "heavy" else R.BONE
	if left > int(th.win):
		var fill := clampf((lead - left_f) / maxf(lead - win, 1.0), 0.0, 1.0)
		R.brush(h, tail, tip, width, Color(R.INK, 0.35), 0.0)
		R.brush(h, tail, tail.lerp(tip, maxf(fill, 0.08)), width * 0.8, Color(base, 0.45 + 0.4 * fill))
	else:
		var pulse := 0.5 + 0.5 * sin(_clock * 30.0)
		var col: Color = base.lerp(Color.WHITE if th.kind != "heavy" else R.BONE, 0.5 * pulse)
		R.brush(h, tail - d * 8.0 * _open_flash, tip + d * 20.0 * _open_flash, width * (1.15 + 0.25 * _open_flash), col)
		if left <= 1:
			R.brush(h, tail.lerp(tip, 0.15), tail.lerp(tip, 0.8), width * 0.35, R.BLOOD, 0.0)
		if _open_flash > 0.0:
			h.draw_arc(c, 26.0 + 80.0 * (1.0 - _open_flash), 0, TAU, 40, Color(R.BONE, _open_flash), 3.0, true)
	if th.kind == "shot":
		h._text("DEFLECT", c + Vector2(0, 48), 20, R.BONE)
	elif th.kind == "heavy":
		h._text("NO BLOCK", c + Vector2(0, 48), 20, R.EMBER)
