extends Node3D
## The Unseen Flock (docs/CITIES.md, "The Unseen Flock"): Marigold Tupp's sheep trial, on the level ground north of Hawton's Tup
## Mart. Her five sheep are trained in the Way and stand about their field in disguises that would not fool a hedge. The bell by the
## pen begins a trial: the disguises go up in smoke and the hero, a borrowed crook on the back and at a shepherd's pace, has LIMIT
## seconds to herd all five into the pen. Two of them are awkward: Mildred vanishes, Gladys will only be moved from behind.
##
## A node overworld_hcity.gd adds to the land once; in the east's pack. While a trial runs the overworld's metas "racing" (no foe
## comes), "laden" (the hero goes slower: overworld_hero.gd) and "race_lines" (the clock: world_hud_explore.gd) are set, as nab_race.gd
## sets them. Save key `flock`; three quests in data/quests_city.json ask for its feats. Test: flock_bot.gd (check `flock`).

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Mats := preload("res://scripts/mats.gd")
const Board := preload("res://scripts/south_board.gd")

## The field (x, z). The scatter keeps off it: overworld_edge.gd and overworld_nab.gd `open`, the same ground two metres wider.
const FIELD := Rect2(479, 259, 32, 19)
const PEN := Rect2(493.5, 278, 6, 4.2)   # its open side is on the field's south line
const WING := 4.0                        # hurdles along that line, either side of the opening
const BELL := Vector2(506.0, 280.4)
const MOUTH := Vector2(496.5, 278.0)
const NEAR := 75.0
const FAR := 18.0                        # further from the field than this and the trial is off

const LIMIT := 120.0
## Best times that pay, once each: [seconds, what it is called, garlic].
const PRIZES := [[LIMIT, "the Wooden Crook", 80], [75.0, "the Brass Crook", 160], [45.0, "the Golden Crook", 350]]
const XP := 150

## [id, name, where a trial finds it, where it hides otherwise, size]
const FLOCK := [["mildred", "Mildred", Vector2(482.5, 263.5), Vector2(488.5, 264.5), 0.95], ["gladys", "Gladys", Vector2(495.5, 262), Vector2(494, 268.5), 1.28],
	["ethel", "Ethel", Vector2(484, 274), Vector2(502.5, 271.0), 0.9], ["mabel", "Mabel", Vector2(507.5, 273), Vector2(507.0, 265.5), 0.98], ["beryl", "Beryl", Vector2(506.5, 262), Vector2(484.0, 271.5), 0.9]]
const SLOTS := [Vector2(494.6, 281.1), Vector2(496.5, 281.2), Vector2(498.4, 281.1), Vector2(495.5, 279.6), Vector2(497.6, 279.6)]
const BODY := 0.55
const TOGETHER := 8.0        # sheep further off than this are nothing to do with it
const TOP := 6.4             # a frightened sheep, metres a second; the hero with the crook runs 5.9 and sprints 7.8
const SPRINT := 6.9          # a hero faster than this and close by scatters them
const MOUTH_PULL := 5.5      # nearer the opening than this, a sheep on the move makes for it: it is where the others are

const VANISH_TELL := 0.9
const VANISHES := 3
const WATCHED := 2.6         # nearer than this while she winds up, and Mildred is too embarrassed

const PEN_SAYS := {
	"mildred": "Mildred is in. She says you never saw her go in. She is told that you did.",
	"gladys": "Gladys is in. She would like it known that she was going there anyway.",
	"ethel": "Ethel is in, and has forgotten why.",
	"mabel": "Mabel is in. She bows. Nobody taught her that.",
	"beryl": "Beryl is in, backwards, for tactical reasons.",
}

var ow: Node3D
var city: GDScript               # overworld_hcity.gd, whose sheep these are
var _hers := false            # the quest that wants Mildred in first is on its way
var _told := false
var running := false
var board: Node3D               # the best times (south_board.gd)
var bleats := 0                  # how many have been heard, for the robot
var _hush := 0.0                 # seconds before another may
var manual := false              # the robot steps the clock itself
var t := 0.0
var order: Array = []            # who is in the pen, first to last
var last := {}                   # how the last trial went, for the robot
var sheep: Array = []
var _root: Node3D
var _lamps: Array = []
var _puffs: Array = []           # [node, time left]
var _crook: Node3D
var _look := 0.0
var _home := -1.0                # seconds until they are back in their disguises
var _was := Vector2.INF
var _pace := 0.0                 # the hero's, metres a second
var _rng := RandomNumberGenerator.new()


static func save() -> Dictionary:
	if not (Run.data.get("flock") is Dictionary):
		Run.data["flock"] = {"best": 0.0, "paid": 0}
	return Run.data["flock"]


func _ready() -> void:
	_rng.randomize()


func _exit_tree() -> void:
	if running and is_instance_valid(ow):
		_clear()


func _hero() -> Vector2:
	return Vector2(ow.hero_pos.x, ow.hero_pos.z)


static func _off(p: Vector2) -> float:
	return p.distance_to(p.clamp(FIELD.position, FIELD.end))


func _process(delta: float) -> void:
	var away := _off(_hero())
	if away > NEAR:
		if running:
			stop("")
		if _root != null and away > NEAR + 15.0:
			_root.queue_free()
			_root = null
			sheep.clear()
			_lamps.clear()
			_puffs.clear()
		return
	if _root == null:
		_build()
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_solid()
	board.tick(delta)
	if not manual:
		tick(delta)
	_pose(delta)


## A bleat, quieter further off, and one at a time: five at once is a din. Gladys has a voice of her own.
func _baa(s: Dictionary, db := 0.0) -> void:
	if _hush > 0.0 or ow.sfx == null:
		return
	_hush = 0.9
	bleats += 1
	ow.sfx.play("baa_low" if s.id == "gladys" else "baa", -9.0 + db - clampf((s.p as Vector2).distance_to(_hero()) - 4.0, 0.0, 26.0) * 0.6, 0.05, 1.0 if s.id == "gladys" else 0.96 / float(s.size) + 0.02)


## The hurdles stop a body and the bell can be rung: put into the land's chunks when they are built (or built again).
func _solid() -> void:
	var fresh := false
	for k: Vector2i in ow._chunks:
		var c: Dictionary = ow._chunks[k]
		var rect := Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK)
		if c.has("flock") or not rect.intersects(FIELD.grow(6.0)):
			continue
		c.flock = true
		for w: Array in walls():
			var mid: Vector2 = (w[0] + w[1]) * 0.5
			if rect.has_point(mid):
				var d: Vector2 = w[1] - w[0]
				c.solids.append(Solids.box(mid.x, mid.y, atan2(-d.y, d.x), d.length() + 0.1, 0.1, -INF, Land.height(mid.x, mid.y) + 1.25))
		fresh = Board.solid(c, rect, "flock", func() -> Variant: return board) or fresh
		if rect.has_point(BELL):
			c.obstacles.append(Vector3(BELL.x, BELL.y, 0.35))
			c.ents.append({"id": "flock_bell", "type": "spot", "pos": Toff._at(BELL.x, BELL.y - 0.9), "label": "The Unseen Flock", "verb": _verb(), "height": 1.6, "node": null, "use": ring})
			fresh = true
	if fresh:
		ow._collect_ents()


static func walls() -> Array:
	var a := PEN.position
	var b := Vector2(PEN.end.x, PEN.position.y)
	return [[a, Vector2(a.x, PEN.end.y)], [Vector2(a.x, PEN.end.y), PEN.end], [b, PEN.end], [a - Vector2(WING, 0), a], [b, b + Vector2(WING, 0)]]


func _verb() -> String:
	return "GIVE UP" if running else "HERD"


func _ask() -> void:
	for e: Dictionary in ow.ents:
		if e.get("id", "") == "flock_bell":
			e.verb = _verb()


# ---------------------------------------------------------------- the trial

## The bell is pressed: a trial begins, or the one on is given up.
func ring() -> void:
	if running:
		stop("You ring it again. The flock takes it as a win, and is gone before you turn round.")
		return
	if ow.get_meta("racing", false):
		Run.captions.append("One thing at a time. You are already against a clock.")
		return
	if _root == null:
		_build()
	running = true
	t = 0.0
	order = []
	_home = -1.0
	_was = Vector2.INF
	_pace = 0.0
	for i in sheep.size():
		var s: Dictionary = sheep[i]
		_puff(s.p)
		_fresh(s, FLOCK[i][2])
		_puff(s.p)
	ow.set_meta("racing", true)
	ow.set_meta("laden", true)
	_told = false
	_hers = Quests.active("city_flock_first") and str(Quests.step("city_flock_first").get("feat", "")) == "flock_first"
	_crook_on()
	_light()
	_ask()
	Sfx.ui("bell")
	var best := float(save().best)
	Run.captions.append("The bushes stand up. Five sheep to the pen in two minutes: get behind them and go gently. %s" % ("They scatter from a sprint." if best <= 0.0 else "Your best: %s." % _time(best)))
	_read_out()
	print("FLOCK start")


## The trial is over without a result: walked off, given up, interrupted.
func stop(why: String) -> void:
	last = {"why": "stop", "t": t, "in": order.size()}
	if why != "":
		Run.captions.append(why)
	print("FLOCK stop t=%.1f in=%d" % [t, order.size()])
	_end(0.6)


func _lose() -> void:
	last = {"why": "late", "t": t, "in": order.size()}
	Run.captions.append("Time. %s \"They've had more practice at this than thee,\" calls Marigold." % ("%d of five in the pen." % order.size() if not order.is_empty() else "Not one in the pen."))
	Sfx.ui("tell")
	print("FLOCK late in=%d" % order.size())
	_end(2.0)


func _win() -> void:
	var sv := save()
	var best := float(sv.best)
	last = {"why": "won", "t": t, "in": 5, "first": order[0]}
	if best <= 0.0 or t < best:
		sv.best = snappedf(t, 0.01)
	Run.train("agility", XP)
	Run.captions.append("All five in, in %s. %s" % [_time(t), "Your best yet." if best <= 0.0 or t < best else "Your best is %s." % _time(best)])
	var lines := ["It is wood. So is the sheep on it, she says.", "The bell on it only rings when nobody is listening.", "One of the flock has already hidden it. It is behind you."]
	while int(sv.paid) < PRIZES.size() and t <= float(PRIZES[int(sv.paid)][0]):
		var p: Array = PRIZES[int(sv.paid)]
		Run.captions.append("You win %s and %d garlic. %s" % [p[1], p[2], lines[int(sv.paid)]])
		sv.paid = int(sv.paid) + 1
		Run.data.gold += int(p[2])
	Sfx.ui("quest")
	print("FLOCK won t=%.1f first=%s paid=%d" % [t, order[0], int(sv.paid)])
	_end(9.0)
	_feat("flock_pen")
	if order[0] == "mildred":
		_feat("flock_first")
	if t <= float(PRIZES[1][0]):
		_feat("flock_show")
	Run.save()


## A deed a quest asks for. The save keeps it, so that one done before it was asked for counts.
func _feat(id: String) -> void:
	var had: Array = Run.data.get("feats", [])
	if not had.has(id):
		had.append(id)
	Run.data["feats"] = had
	Quests.step_event("feat", id)


func _end(home: float) -> void:
	running = false
	_home = home
	_clear()
	_ask()


func _clear() -> void:
	ow.remove_meta("racing")
	ow.remove_meta("laden")
	ow.set_meta("race_lines", [])
	if is_instance_valid(_crook):
		_crook.queue_free()
	_crook = null


static func _time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]


func _read_out() -> void:
	var left := maxi(ceili(LIMIT - t), 0)
	var worth := "Still worth it. The pen is under the lanterns"
	for i in [2, 1]:
		if t < float(PRIZES[i][0]):
			worth = "%s: %d s more" % [str(PRIZES[i][1]).capitalize(), ceili(float(PRIZES[i][0]) - t)]
			break
	ow.set_meta("race_lines", ["%d:%02d left   %d of 5 in the pen" % [left / 60, left % 60, order.size()], worth])


## One step of the clock and the flock. The robot, which walks faster than the frames come, calls it itself (`manual`).
func tick(delta: float) -> void:
	if _root == null:
		return
	if running:
		if ow.duel != null or ow._leaving:
			stop("The trial is off. The flock approves of the distraction.")
		elif _off(_hero()) > FAR:
			stop("You wander off. Behind you, five bushes high-hoof each other.")
	if running and ow.hud != null and ow.hud.screen != "":
		return  # a page is open: the hero stands still, and so do they
	if _home >= 0.0:
		_home -= delta
		if _home < 0.0:
			for i in sheep.size():
				_puff(sheep[i].p)
				_fresh(sheep[i], FLOCK[i][3])
				_puff(sheep[i].p)
			order = []
			_light()
	if not running:
		_was = Vector2.INF
		for s: Dictionary in sheep:
			if s.penned:
				_settle(s, delta)
			else:
				_lurk(s, delta)
		return
	t += delta
	var h := _hero()
	if _was != Vector2.INF and delta > 0.0:
		_pace = lerpf(_pace, minf(h.distance_to(_was) / delta, 12.0), clampf(delta * 10.0, 0.0, 1.0))
	_was = h
	var n := clampi(ceili(delta / 0.05), 1, 6)
	for i in n:
		_flock(minf(delta / n, 0.05), h)
	_read_out()
	if order.size() == sheep.size():
		_win()
	elif t >= LIMIT:
		_lose()


# ---------------------------------------------------------------- how a sheep thinks

func _fresh(s: Dictionary, p: Vector2) -> void:
	s.merge({"p": p, "v": Vector2.ZERO, "yaw": _rng.randf_range(0.9, 2.2), "fear": 0.0, "penned": false, "slot": 0, "goad": 0.0, "bolt": 0.0, "side": 1.0 if _rng.randf() < 0.5 else -1.0,
		"tell": 0.0, "next": 2.0, "sway": _rng.randf() * TAU, "left": VANISHES, "wait": _rng.randf_range(1.0, 5.0), "goal": p, "from": p, "shy": 0.0}, true)


## Which way it faces, and turning it: `yaw` is an angle in the ground's plane, 0 along +x.
static func _dir(s: Dictionary) -> Vector2:
	return Vector2.from_angle(s.yaw)


static func _turn(s: Dictionary, to: Vector2, dt: float, rate := 9.0) -> void:
	if to.length_squared() > 0.0001:
		s.yaw = lerp_angle(s.yaw, to.angle(), clampf(dt * rate, 0.0, 1.0))


func _flock(dt: float, h: Vector2) -> void:
	# How far a hero is felt: a little when they stand, twice that when they walk, further at a run.
	var reach := 3.4 + clampf(_pace / 7.8, 0.0, 1.0) * 4.6
	for s: Dictionary in sheep:
		if s.penned:
			_settle(s, dt)
			continue
		var p: Vector2 = s.p
		var to_me := p - h
		var d := maxf(to_me.length(), 0.01)
		var away := to_me / d
		var press := clampf((reach - d) / reach * 1.9, 0.0, 1.0)
		if press > 0.55 and float(s.fear) <= 0.3:
			_baa(s)
		s.fear = move_toward(s.fear, press, dt * (7.0 if press > float(s.fear) else 0.8))
		if s.id == "mildred" and _vanishing(s, press, d, h, dt):
			continue
		if s.id == "gladys" and _planted(s, press, d, away, dt):
			continue
		# Someone comes at them at a sprint: each goes its own way for a moment.
		s.bolt = maxf(float(s.bolt) - dt, 0.0)
		if _pace > SPRINT and d < 3.6 and float(s.bolt) <= 0.0:
			s.bolt = 0.9
			s.side = -float(s.side)
		var fear: float = s.fear
		# No two run quite straight from the same shepherd.
		s.sway = float(s.sway) + dt * (0.9 + 0.23 * float(s.size) * 4.0)
		var want := away.rotated(0.42 * sin(s.sway)) * press * 1.25
		var mid := Vector2.ZERO
		var n := 0
		var go := Vector2.ZERO
		for o: Dictionary in sheep:
			if o.id == s.id:
				continue
			var off: Vector2 = p - (o.p as Vector2)
			var gap := maxf(off.length(), 0.01)
			if gap < 1.45:
				want += off / gap * (1.45 - gap) * 1.6
			if not o.penned and gap < TOGETHER and not (o.id == "gladys" and float(o.goad) <= 0.0):
				mid += o.p
				go += o.v
				n += 1
		if n > 0 and float(s.bolt) <= 0.0:
			var gather := mid / n - p
			if gather.length() > 1.6:
				want += gather.normalized() * (0.12 + 0.5 * fear)
			want += go / n / TOP * 0.35
		if float(s.bolt) > 0.0:
			want = away.rotated(0.95 * float(s.side)) * 1.4
		# Near the opening it can see where the rest are, and would rather be there than here.
		var beside := absf(p.x - MOUTH.x) > PEN.size.x * 0.5 - 0.8
		var gate := MOUTH + (Vector2(signf(p.x - MOUTH.x) * 1.4, -1.2) if beside else Vector2(0, 1.4)) - p
		# While Mildred is asked for first, the rest feel no pull to it and stop on its line (_step) till she is in: a flock that keeps wandering in ahead of her is no fun.
		var hers: bool = _hers and order.is_empty() and s.id != "mildred"
		if gate.length() < MOUTH_PULL and fear > 0.08 and not hers:
			want += gate.normalized() * (1.0 - gate.length() / MOUTH_PULL) * (1.0 if fear > 0.3 else 0.6)
		# The line of stones is the edge of the world. They were told so once.
		var edge := Vector2.ZERO
		edge.x = maxf(0.0, FIELD.position.x + 1.6 - p.x) - maxf(0.0, p.x - FIELD.end.x + 1.6)
		edge.y = maxf(0.0, FIELD.position.y + 1.6 - p.y)
		if absf(p.x - MOUTH.x) > PEN.size.x * 0.5 - 0.4:
			edge.y -= maxf(0.0, p.y - FIELD.end.y + 1.2) * 0.8
		want += edge * 0.9
		var speed := 0.0
		if fear > 0.06:
			speed = lerpf(1.0, TOP, fear) * (1.12 if float(s.bolt) > 0.0 else 1.0)
		elif n > 0 and (mid / n - p).length() > 4.0:
			speed = 0.8  # left alone, it drifts back to the others
		elif float(s.wait) > 0.0:
			s.wait = float(s.wait) - dt
			if float(s.wait) <= 0.0:
				s.goal = p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.0, 2.6)
		elif p.distance_to(s.goal) > 0.3 and float(s.wait) > -4.0:
			# Or finds a better bit of grass.
			s.wait = float(s.wait) - dt
			want = (s.goal - p).normalized() + edge
			speed = 0.9
		else:
			s.wait = _rng.randf_range(1.5, 5.0)
		if not beside and p.y > MOUTH.y - (0.6 if hers else 2.0) and h.y < p.y:
			# In the opening with a hero at its back: in it goes.
			want = Vector2(clampf(MOUTH.x - p.x, -0.4, 0.4), 1.0)
			speed = maxf(speed, 2.2)
		var v := want.limit_length(1.0) * speed if want.length() > 0.08 else Vector2.ZERO
		s.v = (s.v as Vector2).lerp(v, clampf(dt * (7.0 if fear > 0.4 else 4.0), 0.0, 1.0))
		_step(s, dt, h)


## Moves it, and keeps it out of the hurdles, off the hero's toes and inside the stones.
func _step(s: Dictionary, dt: float, h: Vector2) -> void:
	var p: Vector2 = (s.p as Vector2) + (s.v as Vector2) * dt
	for w: Array in walls():
		var c := Geometry2D.get_closest_point_to_segment(p, w[0], w[1])
		var off := p - c
		if off.length() < BODY and off.length() > 0.001:
			p = c + off.normalized() * BODY
			var n := off.normalized()
			s.v = (s.v as Vector2) - n * minf((s.v as Vector2).dot(n), 0.0)
	var from := p - h
	if from.length() < 0.75 and from.length() > 0.001:
		p = h + from.normalized() * 0.75
	var open := absf(p.x - MOUTH.x) < PEN.size.x * 0.5
	p.x = clampf(p.x, FIELD.position.x + 0.4, FIELD.end.x - 0.4)
	var shut: bool = _hers and order.is_empty() and s.id != "mildred"
	p.y = clampf(p.y, FIELD.position.y + 0.4, PEN.end.y - BODY if open and not shut else FIELD.end.y - BODY)
	if open and shut and p.y > FIELD.end.y - BODY - 0.05 and not _told:
		_told = true
		Run.captions.append("%s stops at the opening and stands aside. Nobody goes in before Mildred." % s.name)
	s.p = p
	if (s.v as Vector2).length() > 0.35:
		_turn(s, s.v, dt)
	if open and p.y > PEN.position.y + 0.55:
		_in(s)


func _in(s: Dictionary) -> void:
	s.penned = true
	s.slot = order.size()
	s.fear = 0.0
	order.append(s.id)
	_light()
	_hush = 0.0
	_baa(s)
	Sfx.ui("bell" if order.size() == sheep.size() else "coin")
	if order.size() < sheep.size() and Run.captions.size() < 2:
		Run.captions.append(PEN_SAYS[s.id])
	print("FLOCK in %s %d t=%.1f" % [s.id, order.size(), t])


## In the pen: it goes to its place, turns round and looks pleased with itself.
func _settle(s: Dictionary, dt: float) -> void:
	var to: Vector2 = SLOTS[s.slot] - (s.p as Vector2)
	if to.length() > 0.12:
		s.v = to.limit_length(1.0) * 2.6
		s.p = (s.p as Vector2) + (s.v as Vector2) * minf(dt, 0.05)
		_turn(s, to, dt)
	else:
		s.v = Vector2.ZERO
		_turn(s, Vector2(0.35 * (float(s.slot) - 2.0), -1.0), dt, 4.0)


## Mildred. Bothered for long enough she crouches, shakes and is gone in a puff, to turn up some metres off: true while she is at
## it. Not by the opening, not for ever, and not with somebody stood over her.
func _vanishing(s: Dictionary, press: float, d: float, h: Vector2, dt: float) -> bool:
	if float(s.tell) > 0.0:
		s.v = Vector2.ZERO
		if d < WATCHED:
			s.tell = 0.0
			s.next = 5.0
			if Run.captions.size() < 2:
				Run.captions.append("Mildred cannot do it with somebody watching.")
			return false
		s.tell = float(s.tell) - dt
		if float(s.tell) <= 0.0:
			var best := Vector2.INF
			for i in 14:
				var q: Vector2 = (s.p as Vector2) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(4.0, 6.5)
				if FIELD.grow(-1.8).has_point(q) and q.distance_to(h) > 4.0 and q.distance_to(MOUTH) > 5.5:
					best = q
					break
			s.next = 6.0
			if best == Vector2.INF:
				return false
			s.left = int(s.left) - 1
			_puff(s.p)
			_puff(best)
			s.p = best
			s.fear = 0.0
			if ow.sfx != null:
				ow.sfx.play("whoosh", -8.0)
			print("FLOCK vanish t=%.1f" % t)
		return true
	if press > 0.1:
		s.next = float(s.next) - dt
	if float(s.next) <= 0.0 and int(s.left) > 0 and d > WATCHED + 0.6 and (s.p as Vector2).distance_to(MOUTH) > 5.0:
		s.tell = VANISH_TELL
		if ow.sfx != null:
			ow.sfx.play("tell", -14.0, 0.05, 1.5)
		return true
	return false


## Gladys. She stands, whoever shouts, until somebody comes at her from behind; then she goes, for as long as it lasts. True while
## she stands.
func _planted(s: Dictionary, press: float, d: float, away: Vector2, dt: float) -> bool:
	s.goad = maxf(float(s.goad) - dt, 0.0)
	var behind := _dir(s).dot(away) > (-0.1 if float(s.goad) > 0.0 else 0.35)
	if behind and press > 0.0 and d < 6.0:
		if float(s.goad) <= 0.0:
			_puff(s.p, 0.5)
		s.goad = 2.6
	if float(s.goad) > 0.0:
		s.shy = 0.0
		return false
	s.v = (s.v as Vector2).lerp(Vector2.ZERO, clampf(dt * 8.0, 0.0, 1.0))
	s.p = (s.p as Vector2) + (s.v as Vector2) * dt
	if d < 3.5:
		s.shy = float(s.shy) + dt
		if float(s.shy) > 1.6 and float(s.shy) < 50.0:
			s.shy = 60.0  # said once a stand
			if Run.captions.size() < 2:
				Run.captions.append("Gladys looks at you. Gladys has all day. Try the other end of her.")
	return true


## No trial on: they hide in plain sight, and shuffle a little when nobody is looking.
func _lurk(s: Dictionary, dt: float) -> void:
	var to := (s.p as Vector2) - _hero()
	var seen := to.length() < 6.0 or to.length() < 32.0 and to.normalized().dot(Vector2(-sin(ow.cam_yaw), -cos(ow.cam_yaw))) > 0.55
	s.v = Vector2.ZERO
	if seen:
		# A bush that is looked at does not move. It has, now and then, been known to say something.
		s.itch = float(s.get("itch", _rng.randf_range(4.0, 14.0))) - dt
		if float(s.itch) <= 0.0 and to.length() < 9.0:
			s.itch = _rng.randf_range(12.0, 30.0)
			_baa(s, -5.0)
		return
	s.wait = float(s.wait) - dt
	if float(s.wait) <= 0.0:
		s.wait = _rng.randf_range(2.0, 6.0)
		s.goal = (s.from as Vector2) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, 2.0)
	var way: Vector2 = s.goal - s.p
	if way.length() > 0.2:
		s.v = way.normalized() * 1.1
		s.p = (s.p as Vector2) + (s.v as Vector2) * minf(dt, 0.05)
		_turn(s, way, dt, 4.0)


# ---------------------------------------------------------------- the picture

func _pose(delta: float) -> void:
	_hush = maxf(_hush - delta, 0.0)
	for s: Dictionary in sheep:
		var v: float = (s.v as Vector2).length()
		s.gait = fposmod(float(s.gait) + delta * (1.6 + v * 0.42) if v > 0.15 else lerpf(float(s.gait), roundf(float(s.gait)), clampf(delta * 10.0, 0.0, 1.0)), 1000.0)
		var k := clampf(v / TOP, 0.0, 1.0)
		var beat := absf(sin(float(s.gait) * PI))
		var p: Vector2 = s.p
		var y := Land.height(p.x, p.y) + beat * (0.06 + 0.42 * k) * float(v > 0.15)
		var node: Node3D = s.node
		var shake := sin(t * 70.0) * 0.05 if float(s.tell) > 0.0 else 0.0
		node.position = Vector3(p.x + shake, y, p.y)
		node.rotation = Vector3(0.0, -float(s.yaw), cos(float(s.gait) * PI) * 0.2 * k * signf(sin(float(s.gait) * PI)))
		var low := 0.72 if float(s.tell) > 0.0 else 1.0 - 0.1 * (1.0 - beat) * k
		var size: float = s.size
		node.scale = node.scale.lerp(Vector3(size * (2.0 - low), size * low, size * (2.0 - low)), clampf(delta * 14.0, 0.0, 1.0))
		if s.legs[0] != null:
			var swing := sin(float(s.gait) * PI) * (0.25 + 0.65 * k) * float(v > 0.15)
			(s.legs[0] as Node3D).rotation.z = swing
			(s.legs[1] as Node3D).rotation.z = -swing
		(s.hide as Node3D).visible = not running and not s.penned and _home < 0.0
		if running and k > 0.35 and int(s.gait) != int(s.hoof) and ow.sfx != null and p.distance_to(_hero()) < 14.0:
			ow.sfx.play("step_grass", -20.0, 0.1, 1.25)
		s.hoof = s.gait
	for f: Array in _puffs:
		if f[1] > 0.0:
			f[1] = maxf(float(f[1]) - delta, 0.0)
			var a := 1.0 - float(f[1]) / PUFF
			var n: Node3D = f[0]
			n.visible = f[1] > 0.0
			var r: float = float(f[2]) * (0.45 + 0.75 * sqrt(a)) * (1.0 if a < 0.55 else (1.0 - a) / 0.45)
			n.scale = Vector3.ONE * maxf(r, 0.01)
			n.position.y = float(f[3]) + a * 0.7
			n.rotation.y = a * 1.2


const PUFF := 0.75

func _puff(p: Vector2, size := 1.0) -> void:
	var best: Array = _puffs[0]
	for f: Array in _puffs:
		if float(f[1]) < float(best[1]):
			best = f
	best[1] = PUFF
	best[2] = size
	best[3] = Land.height(p.x, p.y) + 0.5
	(best[0] as Node3D).position = Vector3(p.x, best[3], p.y)


func _light() -> void:
	for i in _lamps.size():
		(_lamps[i] as Node3D).visible = i < order.size()


## A mesh out of toff_kit.gd's arrays, to be shared by several nodes.
static func _mesh(o: Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o[0]
	arr[Mesh.ARRAY_NORMAL] = o[1]
	arr[Mesh.ARRAY_COLOR] = o[2]
	var flags := 0
	if Kit.dressed():
		arr[Mesh.ARRAY_CUSTOM0] = (o[3] as PackedVector3Array).to_byte_array().to_float32_array()
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	return m


func _show(parent: Node3D, m: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Kit.mat("flock_paint", Color.WHITE, 0.88, 0.0, true)
	if Kit.dressed():
		mi.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	mi.position = at
	parent.add_child(mi)
	return mi


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Field"
	add_child(_root)
	board = Board.put(_root, "flock")
	Sfx.want(["baa", "baa_low"])
	var fine: bool = Kit.dressed()
	var o := Toff._new()
	_furniture(o)
	Board.wood(o, "flock")
	Toff._commit({"root": _root}, o, Kit.mat("flock_paint", Color.WHITE, 0.88, 0.0, true), true)
	# The lanterns' light, one for each sheep that is in.
	o = Toff._new()
	Toff._lathe(o, Vector3.ZERO, [[0.12, 0.0], [0.23, 0.12], [0.23, 0.4], [0.12, 0.5]], 8 if fine else 5, [Color("#F6C877")])
	var glow := _mesh(o)
	for i in 5:
		var l := MeshInstance3D.new()
		l.mesh = glow
		l.material_override = Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.position = _lamp_at(i)
		l.scale = Vector3.ONE * 1.12
		_root.add_child(l)
		_lamps.append(l)
	# Ink smoke: a few round lumps, seen only while it goes up.
	o = Toff._new()
	for q: Array in [[0, 0.1, 0, 0.62], [0.55, 0, 0.2, 0.42], [-0.5, 0.05, 0.3, 0.45], [0.1, 0.0, -0.6, 0.42], [-0.35, 0.5, -0.2, 0.36], [0.3, 0.55, 0.15, 0.34]]:
		city._egg(o, Transform3D(Basis.IDENTITY, Vector3(q[0], q[1], q[2])), Vector3.ONE * float(q[3]), Toff.INK.lerp(Toff.INDIGO, 0.25 + 0.5 * float(q[1])))
	var smoke := _mesh(o)
	for i in 10:
		var n := _show(_root, smoke)
		n.visible = false
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_puffs.append([n, 0.0, 1.0, 0.0])
	# The five: one body between them (its legs apart from it on the desktop tier), a red headband for Mildred, a collar for Gladys.
	o = Toff._new()
	city._sheep(o, Vector3.ZERO, 0.0, 1.0, 2, not fine)
	var body := _mesh(o)
	var legs: ArrayMesh = null
	if fine:
		o = Toff._new()
		for z: float in [0.19, -0.19]:
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, -0.6, z)), 0.1, 0.62, 0.1, city.FACE)
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0.02, -0.62, z)), 0.15, 0.1, 0.13, Toff.INK)
		legs = _mesh(o)
	for i in FLOCK.size():
		var f: Array = FLOCK[i]
		var node := Node3D.new()
		node.scale = Vector3.ONE * float(f[4])
		_root.add_child(node)
		_show(node, body)
		var pair := [null, null]
		if fine:
			for k in 2:
				pair[k] = _show(node, legs, Vector3(0.36 - 0.72 * k, 0.6, 0))
		if i < 2:
			o = Toff._new()
			_mark(o, i)
			_show(node, _mesh(o))
		var hide := Node3D.new()
		node.add_child(hide)
		o = Toff._new()
		_disguise(o, f[0])
		_show(hide, _mesh(o))
		var s := {"id": f[0], "name": f[1], "size": f[4], "node": node, "legs": pair, "hide": hide, "gait": 0.0, "hoof": 0.0}
		_fresh(s, f[3])
		sheep.append(s)
	if fine:
		Kit.dress().thin_near(_root)  # nothing so near the lens that it fills the view, as with all else on the land
	_light()


## What tells two of them apart from the rest: Mildred's red headband with its tails, Gladys's plaited collar and bow-legged stubbornness.
func _mark(o: Array, who: int) -> void:
	if who == 0:
		var f := Transform3D(Basis(Vector3.BACK, -0.45), Vector3(0.71, 1.12, 0))
		Toff._block(o, f, 0.12, 0.09, 0.37, Toff.RED)
		for z: float in [-0.09, 0.1]:
			Toff._bar(o, Vector3(0.62, 1.2, z), Vector3(0.2, 1.36, z * 2.6), 0.075, Toff.RED)
			Toff._bar(o, Vector3(0.2, 1.36, z * 2.6), Vector3(-0.08, 1.24, z * 3.4), 0.06, Toff.RED)
		return
	# A roll of straw round her neck, and the last wisp of it in her mouth.
	for k in 8:
		var a := k * TAU / 8.0
		var b := (k + 1) * TAU / 8.0
		Toff._bar(o, Vector3(0.5 + 0.1 * cos(a), 1.02 + 0.3 * cos(a), 0.31 * sin(a)), Vector3(0.5 + 0.1 * cos(b), 1.02 + 0.3 * cos(b), 0.31 * sin(b)), 0.12, city.STRAW.darkened(0.12 * (k % 2)))
	Toff._bar(o, Vector3(1.0, 0.94, -0.04), Vector3(1.12, 0.9, 0.3), 0.035, city.STRAW.lightened(0.1))


## What each hides behind when no trial is on.
func _disguise(o: Array, who: String) -> void:
	var leaf := Toff.PINE
	match who:
		"mildred":
			# The painted screen: a sheet on two sticks with grass on it, a good deal smaller than she is.
			var x := 1.25
			for z: float in [-0.62, 0.62]:
				Toff._bar(o, Vector3(x, -0.1, z), Vector3(x, 1.18, z), 0.07, city.STRAW.darkened(0.35))
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(x, 0.22, 0)), 0.05, 0.85, 1.2, Toff.PAPER)
			for k in 9:
				var z := -0.5 + 0.125 * k
				Toff._bar(o, Vector3(x + 0.04, 0.26, z), Vector3(x + 0.04, 0.55 + 0.16 * absf(sin(k * 2.1)), z + 0.07 * sin(k * 1.7)), 0.045, leaf)
			city._egg(o, Transform3D(Basis.IDENTITY, Vector3(x + 0.03, 0.88, 0.32)), Vector3(0.03, 0.09, 0.09), Toff.INDIGO.lightened(0.15))
		"gladys":
			# One twig, held in front of her. She fills the field behind it.
			Toff._bar(o, Vector3(1.24, -0.1, 0.02), Vector3(1.2, 1.55, 0.0), 0.06, Color("#5A4030"))
			for q: Array in [[0.8, 0.3], [1.1, -0.28], [1.35, 0.2]]:
				Toff._bar(o, Vector3(1.21, q[0], 0.0), Vector3(1.21, float(q[0]) + 0.2, q[1]), 0.04, Color("#5A4030"))
				city._egg(o, Transform3D(Basis.IDENTITY, Vector3(1.21, float(q[0]) + 0.24, q[1])), Vector3(0.05, 0.1, 0.12), leaf.lightened(0.1))
		"ethel":
			# Fern: a fan of it over her back and one frond in the mouth.
			for k in 9:
				var a := -1.25 + 0.31 * k
				var root := Vector3(-0.1 + 0.05 * (k % 3), 1.05, 0.0)
				var mid := root + Vector3(0.12 * cos(k * 2.0), 0.5, sin(a) * 0.45)
				var tip := mid + Vector3(0.2 * cos(k * 2.0), 0.18 - 0.3 * absf(sin(a)), sin(a) * 0.5)
				_frond(o, root, mid, tip, leaf.lightened(0.05 * (k % 3)))
			_frond(o, Vector3(1.0, 0.95, 0.0), Vector3(1.15, 1.1, 0.25), Vector3(1.2, 1.0, 0.6), leaf.lightened(0.12))
		"mabel":
			# A rock, of papier-mâché, with a lid of moss.
			Toff._lathe(o, Vector3(-0.12, 0.34, 0), [[0.86, 0.0], [0.94, 0.35], [0.72, 0.8], [0.34, 1.05], [0.0, 1.1]], 7, [Toff.SLATE, Toff.SLATE.lightened(0.08), Toff.GRIT_LIT, leaf], 0.8)
			Toff._block(o, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.2, 1.36, 0.1)), 0.7, 0.14, 0.6, leaf, 0.6)
		"beryl":
			# A bush, worn.
			for q: Array in [[-0.1, 1.05, 0.0, 0.62], [-0.55, 0.85, 0.25, 0.42], [-0.5, 0.9, -0.3, 0.42], [0.35, 1.0, 0.32, 0.4], [0.3, 1.05, -0.34, 0.4], [-0.1, 1.5, 0.05, 0.4], [0.0, 0.72, 0.52, 0.34], [-0.1, 0.7, -0.52, 0.34]]:
				city._egg(o, Transform3D(Basis(Vector3.UP, float(q[0]) * 5.0), Vector3(q[0], q[1], q[2])), Vector3(q[3], float(q[3]) * 0.82, q[3]), leaf.darkened(0.12 * absf(sin(float(q[2]) * 9.0))))
			for q: Array in [[0.1, 1.72, 0.3], [-0.55, 1.2, 0.5], [0.45, 1.32, -0.45]]:
				city._egg(o, Transform3D(Basis.IDENTITY, Vector3(q[0], q[1], q[2])), Vector3.ONE * 0.08, Toff.PAPER)


static func _frond(o: Array, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	Toff._bar(o, a, b, 0.05, col.darkened(0.2))
	Toff._bar(o, b, c, 0.04, col.darkened(0.2))
	var side := (c - a).cross(Vector3.RIGHT).normalized()
	if side.length() < 0.5:
		side = Vector3.UP
	for k in 6:
		var u := (k + 1) / 7.0
		var p := a.lerp(b, u * 2.0) if u < 0.5 else b.lerp(c, u * 2.0 - 1.0)
		for s: float in [-1.0, 1.0]:
			var q := p + Vector3(0.2 * s, 0.02, 0) * (1.15 - u) + (c - a) * 0.08
			Toff._tri(o, p - (c - a) * 0.04, p + (c - a) * 0.06, q, Vector3.UP + side * 0.3, col, p + Vector3.DOWN * 0.3)
			Toff._tri(o, p - (c - a) * 0.04, p + (c - a) * 0.06, q, Vector3.DOWN - side * 0.3, col.darkened(0.15), p + Vector3.UP * 0.3)


static func _lamp_at(i: int) -> Vector3:
	var x := PEN.position.x + 0.6 + (PEN.size.x - 1.2) * i / 4.0
	return Vector3(x, Land.height(x, PEN.end.y) + 1.86, PEN.end.y + 0.02)


func _furniture(o: Array) -> void:
	var fine: bool = Kit.dressed()
	var oak := Color("#5A4030")
	var pale := Color("#8A6A4A")
	for w: Array in walls():
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var n := maxi(1, int(round(a.distance_to(b) / 2.0)))
		for i in n + 1:
			var q := a.lerp(b, float(i) / n)
			Toff._block(o, Transform3D(Basis.IDENTITY, Toff._at(q.x, q.y) - Vector3.UP * 0.25), 0.15, 1.5 + 0.08 * (i % 2), 0.15, oak, 0.85, Toff.PAPER.darkened(0.2))
		for i in n:
			var pa := a.lerp(b, float(i) / n)
			var pb := a.lerp(b, float(i + 1) / n)
			var ga := Toff._at(pa.x, pa.y)
			var gb := Toff._at(pb.x, pb.y)
			for y: float in ([0.24, 0.54, 0.84, 1.12] if fine else [0.3, 0.7, 1.1]):
				Toff._bar(o, ga + Vector3.UP * y, gb + Vector3.UP * (y + 0.03 * sin(y * 9.0 + i)), 0.085, pale.darkened(0.06 * fposmod(y * 10.0, 3.0)))
			if fine:
				Toff._bar(o, ga.lerp(gb, 0.08) + Vector3.UP * 0.2, ga.lerp(gb, 0.92) + Vector3.UP * 1.12, 0.06, pale)
	# The opening: two tall posts with curled heads and an indigo cloth tied to each, so it is seen from the far side of the field.
	for s: float in [-1.0, 1.0]:
		var q := Toff._at(MOUTH.x + s * PEN.size.x * 0.5, MOUTH.y)
		Toff._block(o, Transform3D(Basis.IDENTITY, q - Vector3.UP * 0.3), 0.24, 3.1, 0.24, Toff.INK, 0.8)
		Toff._block(o, Transform3D(Basis.IDENTITY, q - Vector3.UP * 0.2), 0.5, 0.6, 0.5, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		Toff._bar(o, q + Vector3(-0.1 * s, 2.7, 0), q + Vector3(1.2 * s, 3.0, 0), 0.14, Toff.INK)
		var c := q + Vector3(0.62 * s, 2.86, 0)
		for n: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			# A paper banner with a sheep on it, dark on light: the mart behind is dark.
			Toff._quad(o, c + Vector3(-0.42, 0, 0) + n * 0.02, c + Vector3(0.42, 0.0, 0) + n * 0.02, c + Vector3(0.42, -1.5, 0) + n * 0.02, c + Vector3(-0.42, -1.5, 0) + n * 0.02, n, Toff.PAPER, c - Vector3.UP * 0.75 - n * 0.3)
			city._egg(o, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.66, 0) + n * 0.03), Vector3(0.27, 0.19, 0.02), Toff.INDIGO)
			city._egg(o, Transform3D(Basis.IDENTITY, c + Vector3(-0.24 * s, -0.54, 0) + n * 0.035), Vector3(0.11, 0.1, 0.02), Toff.INK)
			for x: float in [-0.13, 0.13]:
				Toff._box(o, c + Vector3(x, -1.02, 0) + n * 0.03, Vector3(0.06, 0.24, 0.02), Toff.INK)
	# A lantern for each of the flock, on a rail over the back of the pen.
	var l0 := _lamp_at(0)
	var l4 := _lamp_at(4)
	Toff._bar(o, l0 + Vector3(-0.7, 0.78, 0), l4 + Vector3(0.7, 0.78, 0), 0.13, Toff.INK)
	for x: float in [PEN.position.x, PEN.end.x]:
		Toff._block(o, Transform3D(Basis.IDENTITY, Toff._at(x, PEN.end.y) - Vector3.UP * 0.2), 0.18, 2.95, 0.18, Toff.INK, 0.85)
	for i in 5:
		var at := _lamp_at(i)
		Toff._lathe(o, at, [[0.12, 0.0], [0.23, 0.12], [0.23, 0.4], [0.12, 0.5]], 8 if fine else 5, [Toff.PAPER.darkened(0.42)])
		for y: float in [-0.05, 0.5]:
			Toff._box(o, at + Vector3.UP * y, Vector3(0.26, 0.07, 0.26), Toff.INK)
		Toff._bar(o, at + Vector3.UP * 0.55, at + Vector3.UP * 0.78, 0.03, Toff.INK)
	city._straw(o, MOUTH.x, 280.3, 2.0, 5)
	# The edge of the world: whitewashed stones, and a stake with a tuft of dyed fleece every few metres.
	var dyes := [Toff.PAPER, Toff.INDIGO.lightened(0.16), Toff.SLATE.lightened(0.1)]
	var ring := [FIELD.position, Vector2(FIELD.end.x, FIELD.position.y), FIELD.end, Vector2(FIELD.position.x, FIELD.end.y)]
	var count := 0
	for side in 4:
		var a: Vector2 = ring[side]
		var b: Vector2 = ring[(side + 1) % 4]
		var n := int(a.distance_to(b) / (1.6 if fine else 3.2))
		for i in n:
			var q := a.lerp(b, float(i) / n)
			count += 1
			if side == 2 and absf(q.x - MOUTH.x) < PEN.size.x * 0.5 + WING + 0.4:
				continue
			if i % (4 if fine else 2) == 0:
				var g := Toff._at(q.x, q.y)
				Toff._bar(o, g - Vector3.UP * 0.2, g + Vector3.UP * 1.05, 0.1, oak)
				city._egg(o, Transform3D(Basis.IDENTITY, g + Vector3.UP * 1.1), Vector3(0.2, 0.17, 0.2), dyes[count % 3])
			else:
				var j := q + Vector2(0.18 * sin(count * 2.3), 0.18 * sin(count * 3.1))
				Toff._rock(o, Toff._at(j.x, j.y) - Vector3.UP * 0.08, Vector3(0.5 + 0.12 * sin(count * 1.7), 0.3, 0.42), count * 1.3, Toff.PAPER.darkened(0.12), count)
	_bell_stand(o)


## The brass bell under its little roof, a crook leant on the post and a stool for a shepherd who is not there. Or is.
func _bell_stand(o: Array) -> void:
	var g := Toff._at(BELL.x, BELL.y)
	var fine: bool = Kit.dressed()
	for x: float in [-0.62, 0.62]:
		Toff._block(o, Transform3D(Basis.IDENTITY, g + Vector3(x, -0.3, 0)), 0.17, 2.5, 0.17, Toff.INK, 0.9)
		Toff._block(o, Transform3D(Basis.IDENTITY, g + Vector3(x, -0.2, 0)), 0.38, 0.5, 0.38, Toff.SLATE, 0.8, Toff.GRIT_LIT)
	Toff._bar(o, g + Vector3(-0.85, 1.95, 0), g + Vector3(0.85, 1.95, 0), 0.15, Toff.INK)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			# A roof in three tilts a side, flatter as it comes down.
			var a := Vector3(0.0 + 0.36 * k * s, 2.72 - 0.26 * k + 0.05 * k * k, 0)
			var b := Vector3(0.36 * (k + 1) * s, 2.72 - 0.26 * (k + 1) + 0.05 * (k + 1) * (k + 1), 0)
			var y := (b - a).normalized()
			Toff._block(o, Transform3D(Basis(y.cross(Vector3.BACK).normalized(), y, Vector3.BACK), g + a), 0.1, a.distance_to(b) + 0.02, 1.0, Toff.TILE.lightened(0.05 * k))
	Toff._bar(o, g + Vector3(0, 2.76, -0.58), g + Vector3(0, 2.76, 0.58), 0.13, Color("#5A6896"))
	Toff._lathe(o, g + Vector3(0, 1.28, 0), [[0.0, 0.06], [0.26, 0.05], [0.34, 0.0], [0.3, 0.1], [0.24, 0.4], [0.13, 0.54], [0.0, 0.57]], 10 if fine else 6, [Toff.INK, Toff.BRASS, Toff.BRASS, Toff.BRASS, Toff.BRASS.lightened(0.12), Toff.BRASS])
	Toff._bar(o, g + Vector3(0, 1.82, 0), g + Vector3(0, 1.95, 0), 0.05, Toff.INK)
	Toff._bar(o, g + Vector3(0, 1.34, 0), g + Vector3(0.02, 0.86, 0.02), 0.035, city.STRAW)
	city._egg(o, Transform3D(Basis.IDENTITY, g + Vector3(0.02, 0.82, 0.02)), Vector3(0.07, 0.1, 0.07), Toff.PAPER)
	_crook_shape(o, Transform3D(Basis(Vector3.BACK, 0.2), g + Vector3(1.05, 0.0, 0.1)))
	var st := Toff._at(BELL.x - 1.5, BELL.y + 0.25)
	Toff._lathe(o, st + Vector3.UP * 0.38, [[0.3, 0.0], [0.32, 0.09], [0.0, 0.1]], 8, [Color("#8A6A4A")])
	for k in 3:
		var u := Vector3(cos(k * 2.1), 0, sin(k * 2.1))
		Toff._bar(o, st + u * 0.28 - Vector3.UP * 0.05, st + u * 0.16 + Vector3.UP * 0.4, 0.07, Color("#5A4030"))


static func _crook_shape(o: Array, f: Transform3D) -> void:
	var wood := Color("#8A6A4A")
	Toff._bar(o, f * Vector3(0, 0, 0), f * Vector3(0, 1.62, 0), 0.06, wood)
	var was := f * Vector3(0, 1.6, 0)
	for k in 6:
		var a := PI - (k + 1) * 0.68
		var p := f * Vector3(0.17 + 0.17 * cos(a), 1.64 + 0.2 * sin(a), 0)
		Toff._bar(o, was, p, 0.06, Toff.PAPER.darkened(0.12))
		was = p


## The borrowed crook, slung across the hero's back.
func _crook_on() -> void:
	if is_instance_valid(_crook) or ow.hero == null:
		return
	var o := Toff._new()
	_crook_shape(o, Transform3D.IDENTITY)
	_crook = _show(ow.hero, _mesh(o), Vector3(-0.42, 0.45, 0.42))
	_crook.name = "Crook"
	_crook.rotation = Vector3(0.0, 0.0, -0.45)
