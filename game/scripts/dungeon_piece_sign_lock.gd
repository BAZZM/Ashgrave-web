extends "res://scripts/dungeon_piece_verb.gd"
## A sealed door: blank charms, one for each brush stroke, cut in their order with the four swipes. Stand it at the door,
## its face to +z at yaw 0; the door waits on "piece:<id>". Data:
##   order   the strokes, 3 to 6 of L R U D. With the clue "foe" it may be left out: it is then the order of the law
##           "form" of the guard's room, or the longest combo of the guard's own that has no thrust
##   clue    where the order is read:
##             "shown"     painted faintly on the charms (to teach the door)
##             "lanterns"  `lanterns`: [[dx, dz], ...] of this room, in the order they gutter; each bears its stroke
##             "statues"   `statues`: [[dx, dz], ...] from left to right; each holds its sword the way of its stroke
##             "foe"       `foe`: the id of the guard; the order is its attack form (put the law "form" on its room). With
##                         the guard gone and two strokes wrong, the order shows itself faintly, as in "shown"
##             "both"      the first strokes on `lanterns`, the rest on `statues`. A place may lie in the next room: offsets are
##                         from this room's centre and may pass its walls
##             "bells"     `bells`: the id of a bell pack whose data has `signs`; with the pack down and two strokes wrong, as "foe"
##             "stones"    `stones`: the id of a ring of stones whose data has `marks`; after two wrong strokes, as "foe"
##   lanterns_yaw, statues_yaw   which way they face, when not as the sign does
##   mirror  true: the statues hold their swords the other way round, to be read in the water at their feet
##   needs, needs_count   facts, so many of which must be on before it can be cut (none: at once)
##   secret  true: the robot only cuts it if it came into the room for something else
##   beat    seconds from one lantern's guttering to the next (0.8)
##   tries   wrong strokes until the ambush (3): the fact "ambush:<id>" is set once (dungeon_piece_sleeper.gd)
## A wrong stroke flares the seal and the strokes begin again.

const PITCH := 0.62
const ROOM := 0.6
var order := ""
var _n := 0
var _charms: Array = []
var _strokes: Array = []
var _board: Node3D
var _solid := {}
var _orbs: Array = []
var _t := 0.0
var _bad := 0.0
var _last := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	order = _order()
	if order == "":
		push_error("Hall %s: sign_lock %s has no order" % [dg.id, id])
	_clue()
	if solved():
		return
	_board = Node3D.new()
	_board.position.y = 0.35
	add_child(_board)
	var w := order.length() * PITCH + 0.3
	# Room to swing in: nobody stands in the charms.
	var side := absf(sin(rotation.y)) > 0.7
	var foot := Vector2(ROOM * 2.0, w) if side else Vector2(w, ROOM * 2.0)
	_solid = {"id": id, "rect": Rect2(Vector2(position.x, position.z) - foot * 0.5, foot), "y": position.y, "h": 2.5, "on": true}
	dg.plan.solids.append(_solid)
	boxes(_board, [[Vector3(w, 0.16, 0.16), Vector3(0, 2.45, 0)], [Vector3(w, 0.1, 0.12), Vector3(0, 1.25, 0)]], dg.build.mat("wood"))
	var slips_: Array = []
	for i in order.length():
		slips_.append([Vector3(PITCH - 0.1, 1.0, 0.03), Vector3(_x(i), 1.86, 0.07)])
	boxes(_board, slips_, paper())
	for i in order.length():
		var s := stroke(_board, order[i], Vector3(_x(i), 1.86, 0.1), 0.46, ink())
		s.transparency = 0.45
		s.visible = _shown()
		_strokes.append(s)
	var knots: Array = []
	for i in order.length():
		knots.append([Vector3(0.12, 0.12, 0.05), Vector3(_x(i), 2.32, 0.09), 45.0])
	boxes(_board, knots, dg.build.mat("seal"))


func _x(i: int) -> float:
	return (i - (order.length() - 1) * 0.5) * PITCH


func _shown() -> bool:
	if str(data.get("clue", "shown")) == "shown":
		return true
	if str(data.clue) in ["bells", "stones"]:
		return tries >= 2 and dg.has_fact("piece:" + str(data.get("bells", ""))) if data.clue == "bells" else tries >= 2 and _open()
	# A dead foe shows nothing: once its guard is gone and two answers were wrong, what it knew stands on the charms.
	return str(data.clue) == "foe" and tries >= 2 and dg.has_fact("foe:" + str(data.get("foe", "")))


## Whether its `needs` are met.
func _open() -> bool:
	var need: Array = data.get("needs", [])
	return need.filter(func(f): return dg.has_fact(str(f))).size() >= int(data.get("needs_count", need.size()))


func _order() -> String:
	if data.has("order"):
		return str(data.order)
	for e: Dictionary in dg.floor_data.get("ents", []):
		if str(e.id) != str(data.get("foe", "")):
			continue
		var form: Dictionary = dg.plan.rooms[str(e.room)].laws.get("form", {})
		# A guard that keeps stands (duel_laws.gd): the form of its last one.
		for row: Variant in dg.plan.rooms[str(e.room)].laws.get("stands", {}).get("order", []):
			for law: Variant in (row if row is Array else [row]):
				if law is Dictionary and str(law.get("law", "")) == "form":
					form = law
		if form.has("order"):
			return str(form.order)
		var best := ""
		for combo: Array in dg.foe_def(e).combos:
			var s := ""
			for a: AttackDef in combo:
				s += "LRU-"[a.dir]
			if s.length() > best.length() and not s.contains("-"):
				best = s
		return best
	return ""


## What the room shows of the order.
func _clue() -> void:
	var turned := float(data.get("yaw", 0.0))
	var kind := str(data.get("clue", "shown"))
	var lit := 0
	if kind in ["lanterns", "both"]:
		var posts: Array = []
		var papers: Array = []
		lit = mini(order.length(), (data.lanterns as Array).size())
		var faced := float(data.get("lanterns_yaw", turned))
		for i in lit:
			var n := node_at(spot(data.lanterns[i]), deg_to_rad(faced))
			posts.append([Vector3(0.12, 1.7, 0.12), n.transform * Vector3(0, 0.85, 0), 0.0, faced])
			posts.append([Vector3(0.6, 0.06, 0.4), n.transform * Vector3(0, 2.15, 0), 0.0, faced])
			_orbs.append(dg.build.box(n, Vector3(0.36, 0.4, 0.3), Vector3(0, 1.9, 0), "light"))
			papers.append([Vector3(0.56, 0.62, 0.03), n.transform * Vector3(0, 1.3, 0.1), 0.0, faced])
			stroke(n, order[i], Vector3(0, 1.3, 0.13), 0.5, ink())
		var all_ := node_at(Vector3.ZERO)
		boxes(all_, posts, dg.build.mat("wood"))
		boxes(all_, papers, paper())
	if kind in ["statues", "both"]:
		for i in mini(order.length() - lit, (data.statues as Array).size()):
			var held := order[lit + i]
			if data.get("mirror", false):
				held = {"L": "R", "R": "L"}.get(held, held)
			_statue(node_at(spot(data.statues[i]), deg_to_rad(float(data.get("statues_yaw", turned)))), held)


## A stone swordsman facing +z, the blade held out the way of the stroke as it is seen from in front.
func _statue(n: Node3D, letter: String) -> void:
	var d: Vector2 = DIRS[letter]
	var out := Vector3(d.x, -d.y, 0)
	var grip := Vector3(0, 1.4, 0.32) + out * (0.3 if letter in ["L", "R"] else (0.75 if letter == "U" else 0.1))
	if dg.build.models(n, [["hall_statue_guard", Transform3D.IDENTITY], ["hall_statue_sword", Transform3D(Basis(Quaternion(Vector3.UP, out) if letter != "D" else Quaternion(Vector3.BACK, PI)), grip)]]):
		return
	boxes(n, [[Vector3(0.8, 0.3, 0.7), Vector3(0, 0.15, 0)], [Vector3(0.5, 0.9, 0.36), Vector3(0, 0.75, 0)], [Vector3(0.62, 0.55, 0.4), Vector3(0, 1.4, 0)],
		[Vector3(0.3, 0.32, 0.3), Vector3(0, 1.85, 0)], [Vector3(0.62, 0.08, 0.5), Vector3(0, 2.02, 0)]], dg.build.mat("stone"))
	var turn := 0.0 if letter in ["U", "D"] else 90.0
	boxes(n, [[Vector3(0.09, 1.15, 0.05), grip + out * 0.6, turn], [Vector3(0.34, 0.07, 0.1), grip, turn]], dg.build.mat("gold"))


func tick(delta: float) -> void:
	_t += delta
	if not _orbs.is_empty() and not solved():
		# One after another they go out, in order; then all burn for a while, so the first is known.
		var beat := float(data.get("beat", 0.8))
		var at := fmod(_t, beat * (_orbs.size() + 2.5)) - beat * 1.5
		for i in _orbs.size():
			var out := at >= i * beat and at < (i + 0.8) * beat
			(_orbs[i] as MeshInstance3D).material_override = ink() if out else dg.build.mat("light")
	if _bad > 0.0:
		_bad -= delta
		if _bad <= 0.0:
			_paint()


func near_prompt() -> String:
	return "" if solved() or _bad > 0.0 or not _open() else "CUT"


func reach() -> float:
	return 2.2


func interact() -> void:
	_n = 0
	begin_clock()
	_last = clock()
	dg.grab(self)
	face(to_global(Vector3(0, 0, -3.0)), 1.0)
	_paint()
	dg.ui.help(id, "ARROWS OR DRAG: CUT THE STROKES IN THEIR ORDER" if not Look.touch() else "SWIPE THE STROKES IN THEIR ORDER")


## The charms as they stand: cut ones jade, the rest blank (or faint, when shown).
func _paint(bad := "") -> void:
	for i in _strokes.size():
		var s: MeshInstance3D = _strokes[i]
		var is_cut := i < _n
		s.visible = _shown() or is_cut or (bad != "" and i == _n)
		s.transparency = 0.0 if is_cut or bad != "" else 0.45
		s.material_override = red() if bad != "" and i <= _n else (dg.build.mat("seal") if is_cut else ink())
		s.rotation.z = {"U": 0.0, "L": PI * 0.5, "D": PI, "R": -PI * 0.5}[bad if bad != "" and i == _n else order[i]]
	if dg.grabbed() == self:
		var made := order.substr(0, _n) + bad
		dg.ui.strokes(id, made if made != "" else [], _n, {"bad": bad != ""})


func on_swipe(letter: String) -> void:
	if _bad > 0.0:
		return
	answers.append(roundi((clock() - _last) * 1000.0))
	_last = clock()
	var p: Vector3 = _board.to_global(Vector3(_x(_n), 1.86, 0.2))
	if letter != order[_n]:
		_wrong(letter, p)
		return
	_n += 1
	cut_at(p, letter, _n == order.length())
	_paint()
	if _n < order.length():
		return
	log_line("solved", {"clue": data.get("clue", "shown"), "order": order})
	_let_go()
	_solid.on = false
	var tw := create_tween()
	tw.tween_property(_board, "position:y", 3.6, 0.5).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_board.hide)
	solve()


func _wrong(letter: String, p: Vector3) -> void:
	wrong()
	dg.hero.play(&"slash", SWING[letter], 0.14)
	dg.sfx.layer("L4")
	if Look.cel():
		Fx.shockwave(dg, dg.hero_pos, 1.6)
		Fx.parry(dg, p, false)
	_bad = 0.6
	_paint(letter)
	_n = 0
	if tries == int(data.get("tries", 3)):
		log_line("ambush", {"clue": data.get("clue", "shown"), "order": order})
		_let_go()
		dg.set_fact("ambush:" + id)


func _let_go() -> void:
	dg.ui.clear(id)
	dg.release(self)


func on_cancel() -> void:
	_let_go()
	_n = 0
	_paint()


func save_state() -> Variant:
	return {"tries": tries}


func load_state(state: Variant) -> void:
	tries = int((state as Dictionary).get("tries", 0))


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name == "piece_failed" and args.id == id:
		store()


func bot_hint() -> Dictionary:
	if solved() or not _open() or (data.get("secret", false) and dg.room != room):
		return {}
	if dg.grabbed() != self:
		return {"do": "use"} if _bad <= 0.0 else {"do": "wait"}
	if _bad > 0.0 or clock() - _last < 0.3:
		return {"do": "wait"}
	if slip():
		return {"do": "swipe", "dir": "D" if order[_n] != "D" else "U"}
	# A stroke is remembered, not timed: the player may have it wrong (dungeon_bot.gd _puzzle).
	return {"do": "swipe", "dir": order[_n], "puzzle": true}
