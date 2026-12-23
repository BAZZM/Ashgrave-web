extends "res://scripts/dungeon_piece_verb.gd"
## A statue that looses bolts at whoever stands on a marked stone, with an archer's rhythm and tell. Each is answered as
## in a duel: a swipe up, inside the same window. Every stone lines up with one target. A perfect deflect sends the bolt
## into it; a plain one falls short; a miss hurts; stepping off the stone lets the bolt go by. Stands where the statue
## is. Data (places are [dx, dz] from the room's centre, a target's third number its height, 1.6):
##   spots     the stones
##   targets   one for each stone, in the same order
##   look      "gong" (default) or "charm" (paper, which burns)
##   order     which target first, second, ...: indices into `targets`; marked on them in strokes. None: any order
##   within    seconds from the first hit to have them all (0: no limit)
##   volley    1 to 3 (1): bolts in a volley, wound up as the archer's combo of that length (foes.json `ranged`)
##   interval  seconds between volleys (a foe's own idle gap, 1.1)
##   flame     id of a lantern (dungeon_piece_lantern.gd): only a bolt turned by a blade that carries its flame counts.
##             A bolt that lands puts the flame out
##   dmg       times the harm of a land archer's arrow (1)

const STAND := 0.62
## duel_enemy.gd _begin_attack: a shot's tell.
const TELL := [-14.0, 0.02, 1.28]
## duel_fx.gd shot_flies.
const FLIGHT := 0.18

var _spots: Array = []
var _goals: Array = []
var _faces: Array = []
var _lit: Array = []
var _order: Array = []
var _volley: Array = []
var _eye: MeshInstance3D
## The stone stood on, -1 for none.
var _on := -1
var _i := 0
## Of the bolt winding up: seconds left and in all, its windows; 0 left: none.
var _left := 0.0
var _span := 1.0
var _win := 0.3
var _perf := 0.1
var _rung := false
var _rest := 0.0
var _lock := 0.0
var _limit := 0.0
var _hit_at := -10.0
var _counts := {"perfect": 0, "plain": 0, "missed": 0, "early": 0}
var _word := ""
var _word_t := 0.0
## The robot's plan for its next bolt: "" (perfect), "plain", "miss" (--hallmiss).
var _plan := ""


func setup(_dungeon, _data: Dictionary) -> void:
	steers = true
	_order = (data.get("order", []) as Array).map(func(v): return int(v))
	for combo: Array in Content.dict("foes", "ranged").archer.combos:
		if _volley.is_empty() or combo.size() == int(data.get("volley", 1)):
			_volley = combo.map(func(a): return float(a[1]))
	var carved: bool = dg.build.models(self, [["hall_statue_archer", Transform3D.IDENTITY]])
	if not carved:
		boxes(self, [[Vector3(1.0, 0.4, 1.0), Vector3(0, 0.2, 0)], [Vector3(0.6, 1.1, 0.5), Vector3(0, 0.95, 0)], [Vector3(0.95, 0.35, 0.5), Vector3(0, 1.55, 0)],
		[Vector3(0.4, 0.42, 0.4), Vector3(0, 1.95, 0)]], dg.build.mat("stone"))
	dg.plan.solids.append({"id": id, "rect": Rect2(position.x - 0.5, position.z - 0.5, 1.0, 1.0), "y": position.y, "h": 2.2, "on": true})
	if carved:
		_eye = dg.build.mesh(dg.build.shape("hall_statue_eye"), self, Vector3.ZERO, dg.build.mat("gold"))
	else:
		_eye = dg.build.box(self, Vector3(0.24, 0.12, 0.44), Vector3(0, 1.97, 0), "gold")
		boxes(self, [[Vector3(1.3, 0.09, 0.09), Vector3(0, 1.5, 0.42)], [Vector3(0.1, 0.1, 0.7), Vector3(0, 1.5, 0.55)]], dg.build.mat("wood"))
	var stones: Array = []
	var lines: Array = []
	for i in (data.spots as Array).size():
		var p := spot(data.spots[i])
		var tv: Array = data.targets[i]
		var g := spot([tv[0], tv[1], tv[2] if tv.size() > 2 else 1.6])
		_spots.append(p)
		_goals.append(g)
		_lit.append(solved())
		var flat := Vector3(g.x - p.x, 0, g.z - p.z)
		stones.append([Vector3(1.05, 0.05, 1.05), p + Vector3(0, 0.025, 0)])
		lines.append([Vector3(0.07, 0.02, maxf(flat.length() - 1.2, 0.2)), p + flat * 0.5 + Vector3(0, 0.012, 0), 0.0, rad_to_deg(atan2(flat.x, flat.z))])
		_faces.append(_target(i, p, g))
	# The stones, and the line on the floor from each to its target.
	var floor_ := node_at(Vector3.ZERO)
	boxes(floor_, stones, dg.build.mat("gold"))
	boxes(floor_, lines, dg.build.mat("wood"))
	_paint()


func _target(i: int, p: Vector3, g: Vector3) -> MeshInstance3D:
	var n := node_at(g, atan2(p.x - g.x, p.z - g.z))
	var h: float = g.y - p.y
	var face_: MeshInstance3D
	if str(data.get("look", "gong")) == "charm":
		boxes(n, [[Vector3(0.05, 0.5, 0.05), Vector3(0, 0.75, 0)]], dg.build.mat("wood"))
		var slip_ := BoxMesh.new()
		slip_.size = Vector3(0.5, 1.0, 0.03)
		face_ = dg.build.mesh(slip_, n, Vector3.ZERO, paper())
		stroke(face_, "D", Vector3(0, 0, 0.03), 0.7, dg.build.mat("seal"))
	else:
		# The modelled frame stands 0.97 under the gong's middle; a higher one is on two posts.
		var gong: Mesh = dg.build.shape("hall_gong")
		var posts := [] if h <= 1.0 else [[Vector3(0.14, h - 0.9, 0.14), Vector3(-0.72, -0.9 - (h - 0.9) * 0.5, 0)], [Vector3(0.14, h - 0.9, 0.14), Vector3(0.72, -0.9 - (h - 0.9) * 0.5, 0)]]
		if gong != null and dg.build.models(n, [["hall_gong_frame", Transform3D(Basis.from_scale(Vector3(1, minf(h / 0.97, 1.0), 1)), Vector3.ZERO)]], false, posts):
			face_ = dg.build.mesh(gong, n, Vector3.ZERO, dg.build.mat("gold"))
			if not _order.is_empty():
				tally(n, _order.find(i) + 1, Vector3(0, -0.95 if h > 1.2 else 1.0, 0.1))
			return face_
		boxes(n, [[Vector3(0.1, h + 0.7, 0.1), Vector3(-0.62, 0.35 - h * 0.5, 0)], [Vector3(0.1, h + 0.7, 0.1), Vector3(0.62, 0.35 - h * 0.5, 0)],
			[Vector3(1.5, 0.1, 0.12), Vector3(0, 0.7, 0)]], dg.build.mat("wood"))
		var disc := CylinderMesh.new()
		disc.top_radius = 0.48
		disc.bottom_radius = 0.48
		disc.height = 0.08
		disc.radial_segments = 20
		disc.rings = 0
		face_ = dg.build.mesh(disc, n, Vector3.ZERO, dg.build.mat("gold"))
		face_.rotation.x = PI * 0.5
	if not _order.is_empty():
		tally(n, _order.find(i) + 1, Vector3(0, -0.95 if h > 1.2 else 1.0, 0.1))
	return face_


func _paint() -> void:
	var charm := str(data.get("look", "gong")) == "charm"
	for i in _faces.size():
		if charm:
			_faces[i].visible = not _lit[i]
		else:
			_faces[i].material_override = dg.build.mat("light" if _lit[i] else "gold")


func _done() -> int:
	return _lit.count(true)


## Arrow keys are swipes here, not steps (WASD and the stick walk); standing on a stone faces the statue.
func steer(dir: Vector3, _delta: float) -> Vector3:
	if _on < 0 or dg.bot != null:
		return dir
	for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		if Input.is_key_pressed(k):
			return dir
	for k in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
		if Input.is_key_pressed(k):
			return Vector3.ZERO
	return dir


func _stood_on() -> int:
	if dg.air or solved():
		return -1
	for i in _spots.size():
		var d: Vector3 = dg.hero_pos - _spots[i]
		if absf(d.y) < 0.6 and Vector2(d.x, d.z).length() < STAND:
			return i
	return -1


func tick(delta: float) -> void:
	_word_t -= delta
	_lock -= delta
	var now := _stood_on()
	if now != _on:
		_step_on(now)
	if solved():
		return
	if _limit > 0.0:
		_limit -= delta
		dg.ui.bar(id, _limit / float(data.within), {"label": "THE CHARMS KNIT" if str(data.get("look", "gong")) == "charm" else "THE GONGS FADE"})
		if _limit <= 0.0:
			_reset("time")
	if _on < 0:
		return
	face(global_position, delta)
	if _left > 0.0:
		_left -= delta
		if not _rung and _left <= _win:
			_rung = true
			ting()
		if _left <= 0.0:
			_struck_hero()
		return
	_rest -= delta
	if _rest <= 0.0:
		_loose()


func _step_on(i: int) -> void:
	_on = i
	_left = 0.0
	_i = 0
	_eye.material_override = dg.build.mat("gold")
	if i >= 0:
		begin_clock()
		_rest = _gap()
		dg.grab(self, {"walk": true})
		dg.ui.help(id, "SWIPE UP AT THE BOLT, AS LATE AS YOU DARE" if Look.touch() else "UP ARROW OR DRAG UP AT THE BOLT, AS LATE AS YOU DARE")
		over_on(true)
	else:
		over_on(false)
		dg.ui.help(id, "")
		dg.release(self)


func _gap() -> float:
	return float(data.get("interval", 1.1))


## The next bolt of the volley is drawn.
func _loose() -> void:
	_span = _volley[_i]
	_left = _span
	var w := windows(_span)
	_win = w[0]
	_perf = w[1]
	_rung = false
	if dg.bot != null and _plan != "wrong":
		_plan = ["wrong", "miss", "plain"][slips % 3] if slip() else ""
	_eye.material_override = dg.build.mat("light")
	dg.sfx.play("tell", TELL[0], TELL[1], TELL[2])


func _next() -> void:
	_left = 0.0
	_eye.material_override = dg.build.mat("gold")
	_i += 1
	if _i < _volley.size():
		_rest = 0.35  # a foe's own recovery between the blows of a combo (duel_enemy.gd _resolve_strike)
	else:
		_i = 0
		_rest = _gap()


func _say(word: String) -> void:
	_word = word
	_word_t = float(Tune.READ.grade_time)


func on_swipe(letter: String) -> void:
	if _lock > 0.0:
		return
	if _left <= 0.0 and clock() - _hit_at < 0.45:
		answers.append(-roundi((clock() - _hit_at) * 1000.0))
		_say("%.2fs LATE" % (clock() - _hit_at))
	if _left > 0.0 and _left <= _win and letter == "U":
		_deflect(_left <= _perf)
		return
	if _left > 0.0:
		_counts.early += 1
		answers.append(roundi(_left * 1000.0))
		_say(("%.2fs TOO EARLY" % (_left - _win)) if letter == "U" else "WRONG WAY")
	_lock = Duel.WHIFF_LOCK
	dg.hero.play(&"slash", SWING[letter], 0.14)
	dg.sfx.play("whoosh", -8.0)


func _deflect(perfect: bool) -> void:
	answers.append(roundi(_left * 1000.0))
	_counts["perfect" if perfect else "plain"] += 1
	_say("PERFECT" if perfect else "%.2fs BEFORE PERFECT: IT FALLS SHORT" % (_left - _perf))
	_lock = 0.1
	var at := hero_clash()
	dg.hero.play(&"parry", 1)
	if Look.cel():
		Fx.parry(dg, at, perfect)
	if perfect:
		dg.sfx.layer("L3")
		slow(float(Tune.B1.perfect_slow), float(Tune.B1.perfect_slow_time))
	else:
		dg.sfx.play("clang", 0.0, 0.08, 1.16)
		slow(float(Tune.B1.parry_slow), float(Tune.B1.parry_slow_time))
	var i := _on
	var to: Vector3 = _goals[i] if perfect else at.lerp(_goals[i], 0.5) * Vector3(1, 0, 1) + Vector3(0, _spots[i].y + 0.1, 0)
	if perfect and not _flaming():
		_say("A COLD BOLT. IT WANTS A FLAME")
	_fly(at, to, (func(): _struck(i)) if perfect and _flaming() else Callable())
	_next()


func _fly(from: Vector3, to: Vector3, then := Callable()) -> void:
	if Look.cel():
		Fx.ember_bolt(dg, from, to, FLIGHT)
	else:
		var b: MeshInstance3D = dg.build.box(node_at(from), Vector3(0.1, 0.1, 0.5), Vector3.ZERO, "light")
		var tw0 := create_tween()
		tw0.tween_property(b.get_parent(), "position", to, FLIGHT)
		tw0.tween_callback(b.get_parent().queue_free)
	if then.is_valid():
		var tw := create_tween()
		tw.tween_interval(FLIGHT)
		tw.tween_callback(then)


func _flaming() -> bool:
	return not data.has("flame") or dg.piece(str(data.flame)).burning()


## Nobody turned it: the bolt lands.
func _struck_hero() -> void:
	_counts.missed += 1
	_hit_at = clock()
	_fly(to_global(Vector3(0, 1.5, 0.9)), hero_clash())
	# An arrow of the land's archers (foes.json wild_rules.ranged_damage) as a share of the hero's health.
	dg.hurt(float(Content.dict("foes", "wild_rules").ranged_damage) * float(data.get("dmg", 1.0)) / float(Run.stats().max_hp))
	dg.hero.play(&"hit", 1, 0.15)
	_say("NO DEFLECT")
	wrong()
	_next()


func _struck(i: int) -> void:
	if solved():
		return
	Sfx.ui("bell")
	_plan = ""
	if _lit[i]:
		return
	if not _order.is_empty() and _order[_done()] != i:
		_reset("order")
		return
	_lit[i] = true
	if _done() == 1 and float(data.get("within", 0.0)) > 0.0:
		_limit = float(data.within)
	_paint()
	if _done() < _lit.size():
		return
	_limit = 0.0
	log_line("solved", _numbers())
	dg.ui.clear(id)
	if data.has("flame"):
		dg.piece(str(data.flame)).spend()
	solve()


## All dark again: out of order, or too slow.
func _reset(why: String) -> void:
	_limit = 0.0
	dg.ui.clear(id)
	for i in _lit.size():
		_lit[i] = false
	_paint()
	dg.sfx.layer("L4")
	_say("ALL OF THEM ARE WHOLE AGAIN" if str(data.get("look", "gong")) == "charm" else "THE GONGS GO STILL")
	wrong()
	log_line("reset", {"why": why})


func _numbers() -> Dictionary:
	return {"win": roundi(_win * 1000.0), "perf": roundi(_perf * 1000.0), "perfect": _counts.perfect, "plain": _counts.plain, "missed": _counts.missed, "early": _counts.early,
		"volley": _volley.size(), "gap": _gap()}


func draw_over(ci: Control, s: Vector2) -> void:
	if _left > 0.0:
		draw_tell(ci, s, to_global(Vector3(0, 1.5, 0)), "U", _left, _span, _win, _perf, "DEFLECT")
	if _word_t > 0.0:
		ci.call(&"words", _word, Vector2(s.x * 0.5, s.y * 0.62), 20, Color(Read.BONE, minf(_word_t * 3.0, 1.0)))


func on_event(event_name: String, _args: Dictionary) -> void:
	# A duel took the hands (or gave them back): the stone is stepped on afresh.
	if event_name in ["duel", "duel_won", "duel_lost", "fell"] and _on >= 0:
		_step_on(-1)


func on_cancel() -> void:
	pass  # the stone is left on foot


## The robot: to the stone of the next target, and a swipe in the perfect part. With --hallmiss its first answers are, in
## turn, a plain deflect, no answer, and the wrong target.
func bot_hint() -> Dictionary:
	if solved():
		return {}
	if _left <= 0.0 and not _flaming():
		var lamp: Node3D = dg.piece(str(data.flame))
		if not lamp._ready_now():
			return {}
		if dg.near.get("id", "") == lamp.id:
			dg.interact()
			return {"do": "wait"}
		return {"do": "go", "at": lamp.position, "near": 0.9, "nav": true}
	var want := -1
	for i in (_order if not _order.is_empty() else range(_lit.size())):
		if not _lit[i]:
			want = i
			break
	if want < 0:
		return {"do": "wait"}
	if not _order.is_empty() and (_plan == "wrong" or dg.bot.errs(self)):
		want = _order[-1]
	if _on != want:
		return {"do": "go", "at": _spots[want], "nav": data.has("flame")}
	if _left <= 0.0:
		return {"do": "wait"}
	if _plan == "miss" or _left > _win:
		return {"do": "wait"}
	return {"do": "swipe", "dir": "U", "in": _left - (_perf * 0.5 if _plan != "plain" else _win)}
