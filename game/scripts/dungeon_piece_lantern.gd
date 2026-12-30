extends "res://scripts/dungeon_piece_verb.gd"
## A lantern line: light the blade at the lit lantern (this piece's place), carry the flame to the dark ones before it
## gutters. A hit or a fall puts it out. An ember blade (or an ember oil) burns of itself: it needs no lantern and never
## gutters. Data (places are [dx, dz] from the room's centre):
##   dark     the dark lanterns
##   order    which is lit first, second, ...: indices into `dark`; marked on them in strokes. None: any order
##   burn     seconds the flame lasts (6: the burn of the Ember Bolt, duel.gd input_spell)
## Running makes it gutter HASTE times as fast: a little further on one flame, and nothing left for a mistake.
##   needs    facts that must be on before the lit lantern gives its flame, e.g. ["foe:keeper"]: until then it is shuttered
##            (dark), so a flame is never carried into a fight. None: lit from the start
##   relight  true: each lantern lit feeds the flame back to full (false)
##   tally_on a fact: until it is on, the lanterns do not show their order (a gong that tells it, say)
##   lights   true: once all are lit, the room's law `dark` is off
##   `dark` may be empty: a flame for something else to use (a statue's bolts: `flame` of dungeon_piece_deflect.gd)
## Out of order, the wrong lantern spits and every one goes dark. A flame that dies leaves the lit ones lit, unless
## `keep` is false.

const BURN := 6.0
const HASTE := 1.5

var _spots: Array = []
var _orbs: Array = []
var _ents: Array = []
var _lit: Array = []
var _order: Array = []
var _flame := 0.0
var _fire: Node3D
var _fire_on := false
var _harm := 0.0
var _born := false
var _lamp: MeshInstance3D
var _open := true
var _tallies: Array = []


## One dark lantern: its own entity, so that it has its own prompt. Not in dg.pieces.
class Dark extends "res://scripts/dungeon_piece.gd":
	var line
	var i := 0

	func near_prompt() -> String:
		return line.dark_prompt(i)

	func interact() -> void:
		line.light(i)


func setup(_dungeon, _data: Dictionary) -> void:
	_order = (data.get("order", []) as Array).map(func(v): return int(v))
	_open = _ready_now()
	_lamp = dg.build.mesh(_orb(), _post(self, true), Vector3(0, 1.75, 0), dg.build.mat("light") if _open else ink())
	for i in (data.dark as Array).size():
		var p := spot(data.dark[i])
		var n := node_at(p, rotation.y)
		_post(n, false)
		if not _order.is_empty():
			_tallies.append(tally(n, _order.find(i) + 1, Vector3(0, 1.15, 0.14)))
			_tallies[-1].visible = _told()
		_spots.append(p)
		_orbs.append(dg.build.mesh(_orb(), n, Vector3(0, 1.75, 0), ink()))
		_lit.append(solved())
		var d := Dark.new()
		d.dg = dg
		d.data = data
		d.id = "%s:%d" % [id, i]
		d.room = room
		d.line = self
		d.i = i
		add_child(d)
		d.ent = {"id": d.id, "type": "piece", "pos": p, "label": "", "height": 2.3, "piece": d}
		_ents.append(d.ent)
		dg.ents.append(d.ent)
	_paint()
	if solved():
		_lighten()


## The order is known: from the start, or once the fact `tally_on` is on.
func _told() -> bool:
	return not data.has("tally_on") or dg.has_fact(str(data.tally_on))


func _lighten() -> void:
	if data.get("lights", false):
		dg.plan.rooms[room].laws.erase("dark")
		for i in _spots.size():
			dg.build.pool("%s:%d" % [id, i], (_spots[i] as Vector3) + Vector3(0, 1.4, 0), 7.0)


## The flame is used up by something else, and not lost.
func spend() -> void:
	_flame = 0.0
	dg.ui.clear(id)
	_show_fire(_own_fire())


func _post(n: Node3D, first: bool) -> Node3D:
	if dg.build.models(n, [["hall_lantern_post", Transform3D(Basis.from_scale(Vector3(1.15, 1, 1.15) if first else Vector3.ONE), Vector3.ZERO)]], false):
		return n
	boxes(n, [[Vector3(0.12, 1.5, 0.12), Vector3(0, 0.75, 0)], [Vector3(0.5, 0.06, 0.5), Vector3(0, 1.5, 0)], [Vector3(0.56, 0.08, 0.56), Vector3(0, 2.06, 0)],
		[Vector3(0.7 if first else 0.4, 0.14, 0.7 if first else 0.4), Vector3(0, 0.07, 0)]], dg.build.mat("wood"))
	return n


static var _orb_mesh: Mesh


func _orb() -> Mesh:
	if _orb_mesh == null:
		_orb_mesh = dg.build.shape("hall_lantern_light")
	if _orb_mesh == null:
		_orb_mesh = BoxMesh.new()
		_orb_mesh.size = Vector3(0.36, 0.44, 0.36)
	return _orb_mesh


func _paint() -> void:
	for i in _orbs.size():
		(_orbs[i] as MeshInstance3D).material_override = dg.build.mat("light") if _lit[i] else ink()


func _burn() -> float:
	return float(data.get("burn", BURN))


func _own_fire() -> bool:
	return element() == "ember"


func burning() -> bool:
	return _flame > 0.0 or _own_fire()


func _ready_now() -> bool:
	return (data.get("needs", []) as Array).all(func(f): return dg.has_fact(str(f)))


func near_prompt() -> String:
	if not _open:
		return "" if solved() else "SHUTTERED"
	return "" if solved() or _own_fire() or _flame > _burn() - 1.0 else "TAKE FLAME"


func interact() -> void:
	if not _open:
		dg.say("Its shutter is held down. Whoever keeps this room keeps the flame.")
		return
	begin_clock()
	_flame = _burn()
	_harm = _hurts()
	_show_fire(true)
	dg.hero.play(&"slash", 1, 0.2)
	dg.sfx.play("spell_fire", -8.0, 0.04)


func dark_prompt(i: int) -> String:
	return "LIGHT" if not solved() and not _lit[i] and burning() else ""


func light(i: int) -> void:
	begin_clock()
	dg.hero.play(&"slash", 2, float(Tune.WEAPON.longsword.swing))
	if not _order.is_empty() and _order[_lit.count(true)] != i:
		_gutter("order", true)
		return
	_lit[i] = true
	if data.has("snuff"):
		dg.build.pool("%s:%d" % [id, i], (_spots[i] as Vector3) + Vector3(0, 1.4, 0), 7.0)
	answers.append(roundi(_flame * 1000.0))
	dg.sfx.play("spell_fire", -6.0, 0.04, 1.2)
	_paint()
	if bool(data.get("relight", false)) and not _own_fire():
		_flame = _burn()
	if _lit.count(false) > 0:
		store()
		return
	log_line("solved", {"burn": _burn(), "ember": _own_fire(), "lanterns": _lit.size()})
	_flame = 0.0
	_show_fire(false)
	dg.ui.clear(id)
	_lighten()
	solve()


## What has been done to the hero in this hall so far: it rises with a hit or a fall, in a fight or out of one.
func _hurts() -> float:
	var sum := 0.0
	for r: Dictionary in dg.run.rows:
		sum += float(r.dmg) + float(r.falls)
	return sum


func tick(delta: float) -> void:
	_snuffing(delta)
	_place_fire()
	if not _open and _ready_now():
		_open = true
		_lamp.material_override = dg.build.mat("light")
		dg.sfx.play("spell_fire", -4.0, 0.04)
	if solved() or not _open:
		return
	if _own_fire() != _born:
		_born = _own_fire()
		_show_fire(_born)
	if _flame <= 0.0:
		return
	_flame -= delta * (HASTE if dg.running() and not _own_fire() else 1.0)
	if _own_fire():
		return
	dg.ui.bar(id, _flame / _burn(), {"label": "FLAME", "color": Color(1.0, 0.35, 0.15) if dg.running() else Color(1.0, 0.6, 0.25)})
	if tries < 2:
		dg.ui.help(id, "RUNNING EATS THE FLAME" if Look.touch() else "RUNNING EATS THE FLAME. SHIFT TO WALK")
	if _flame <= 0.0:
		_gutter("time", not bool(data.get("keep", true)))
	elif _hurts() > _harm:
		_gutter("hit", not bool(data.get("keep", true)))


## The flame is out; `all`: and every lantern with it.
func _gutter(why: String, all: bool) -> void:
	_flame = 0.0
	dg.ui.clear(id)
	_show_fire(_own_fire())
	if all:
		for i in _lit.size():
			_lit[i] = false
		_paint()
	dg.sfx.play("spell_hush", -4.0)
	wrong()
	log_line("out", {"why": why, "lit": _lit.count(true)})
	store()


## The flame the hero carries: a small glow at the blade's tip (beside the hand on a figure with no blade to ask). Shown
## only where it matters: a flame taken from this lamp, or an ember blade in this piece's own room while it is unsolved;
## never in a duel, which borrows the hero's figure (tick, and the "duel" event).
func _show_fire(on: bool) -> void:
	_fire_on = on
	if _fire == null:
		if not on:
			return
		_fire = Node3D.new()
		dg.hero.add_child(_fire)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.055
		cone.height = 0.24
		cone.radial_segments = 6
		cone.rings = 0
		dg.build.mesh(cone, _fire, Vector3(0, 0.1, 0), dg.build.mat("light"))
	_place_fire()


func _place_fire() -> void:
	if _fire == null:
		return
	_fire.visible = _fire_on and dg.duel == null and (_flame > 0.0 or (dg.room == room and not solved()))
	if _fire.visible:
		# The rig's own mark at the blade's tip (rig_visual.gd `_tip`; a frame behind the bone, which a glow may be).
		var tip := dg.hero.get(&"_tip") as Node3D
		_fire.position = dg.hero.to_local(tip.global_position) if tip != null and tip.is_inside_tree() else Vector3(0.4, 1.2, -0.3)


## `snuff`: the id of a foe of several stands (duel_laws.gd): each time it breaks off, it puts out these lanterns and the
## room's own lamps, one after another; lit again, the fact `piece:<id>` keeps the next stand from being fought in the dark.
var _snuff: Array = []
var _snuff_t := 0.0


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name == "duel" and _fire != null:
		_fire.visible = false
	if event_name == "fact" and data.has("tally_on") and args.name == str(data.tally_on):
		for t: Node3D in _tallies:
			t.visible = bool(args.on)
	if event_name != "duel_stand" or str(args.id) != str(data.get("snuff", "")):
		return
	for key: String in dg.build._pools:
		if key.begins_with("lamp") and (dg.plan.rooms[room].rect as Rect2).has_point(Vector2(dg.build._pools[key][0].x, dg.build._pools[key][0].z)):
			_snuff.append(key)
	for i in _lit.size():
		if _lit[i]:
			_lit[i] = false
			_snuff.append("%s:%d" % [id, i])
	_snuff_t = 0.5
	dg.set_fact("piece:" + id, false)
	store()


func _snuffing(delta: float) -> void:
	_snuff_t -= delta
	if _snuff_t > 0.0 or _snuff.is_empty():
		return
	_snuff_t = 0.7
	dg.build.unpool(str(_snuff.pop_front()))
	dg.sfx.play("spell_hush", -2.0, 0.04)
	_paint()


func save_state() -> Variant:
	return {"lit": _lit.duplicate(), "tries": tries}


func load_state(state: Variant) -> void:
	var was: Array = (state as Dictionary).get("lit", [])
	tries = int((state as Dictionary).get("tries", 0))
	for i in mini(was.size(), _lit.size()):
		_lit[i] = bool(was[i]) or solved()
	_paint()


func _next() -> int:
	for i in (_order if not _order.is_empty() else range(_lit.size())):
		if not _lit[i]:
			return i
	return -1


## The robot presses the dark lanterns itself: a hint can only name the piece's own place. With --hallmiss it first
## stands until the flame dies, then goes to the wrong lantern.
func bot_hint() -> Dictionary:
	if solved() or _next() < 0 or not _open or not _told():
		return {}
	if not burning():
		# Back to the flame by the room's own ways: not off a walkway.
		return {"do": "use"} if dg.hero_pos.distance_to(position) < 2.5 else {"do": "go", "at": position, "near": 1.2, "nav": true}
	if slips == 1 and not _own_fire() and tries == 0:
		return {"do": "wait"}
	var i := _next()
	if slips > 1 and not _order.is_empty():
		i = _order[-1]
	elif dg.bot.errs(self):
		# A wrong try: the wrong lantern first, or, where any will do, dawdling until the flame is out.
		# A hero whose own blade burns cannot let it go out: that one makes no such mistake.
		if _order.is_empty():
			if not _own_fire():
				return {"do": "wait"}
		else:
			i = _order[-1]
	if dg.near.get("id", "") == _ents[i].id:
		slips = maxi(slips - 1, 0)
		dg.interact()
		return {"do": "wait"}
	return {"do": "go", "at": _spots[i], "near": 0.9, "nav": true}
