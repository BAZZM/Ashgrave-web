extends "res://scripts/overworld_shots.gd"

## Shots in the tower and in the halls (docs/RANGED.md, "Under a roof"): the land's own bow, spell and flask, held by the HUD
## (world_hud.gd `roof`), which the tower (world.gd) and a hall (dungeon.gd) share, so that neither has to know of it.
## Under a roof an arrow wounds and never kills, either way: a foe keeps at least FOE_KEEPS of its health and is beaten in a
## duel, so nothing a hall counts (who fell, in which order, a door's skill, a piece solved) can be done from afar. Arrows touch
## no piece, a shut door stops them, a guardian shrugs them off, and no bow swaps places or lures anybody here.
## Nobody shoots first. A foe that is hit comes for the hero, and an archer or a caster shoots as it comes.

const FOE_KEEPS := 0.6
const HERO_KEEPS := 0.4      # as after the worst fall in a hall (dungeon.gd WOUND_MAX)
const WALL := 7.0            # how high a wall of the tower stops an arrow
const COLUMN := 0.6
const COME := 7.2            # a hall's hunting foe (dungeon.gd FOE_WALK), for the tower's
const TRICKS := ["split", "pierce"]  # what is left of the bows' tricks

var _fov := 0.0
var _plan: Variant = null    # a hall's ground (dungeon_plan.gd); null in the tower


func _init(owner_world: Node) -> void:
	super(owner_world)
	_plan = ow.get("plan")


func off() -> bool:
	return false


func _free() -> bool:
	return ow.started and not ow._leaving and ow.duel == null and ow.hud.screen == "" and ow.get("_grab") == null and not ow.get("air") == true


func _drop_work() -> void:
	pass


func _still() -> bool:
	return WorldHud.move_keys(ow.stick).length() < 0.12


func _trick() -> String:
	var t := super()
	if t != "" and not t in TRICKS:
		_tell_once("sulk", "The %s sulks indoors. It shoots straight, and that is all it will do under a ceiling." % Items.info(_ranged()).name)
		return ""
	return t


func _slips_by() -> bool:
	return false


func _narrow(k: float) -> void:
	if _fov == 0.0:
		_fov = ow.cam.fov
	ow.cam.fov = _fov * k


func _gift() -> void:
	pass


# ---------------------------------------------------------------- the walls

func _along(_a: Vector3, _b: Vector3) -> Array:
	return []


func _ground(p: Vector3) -> float:
	return _plan.ground(Vector2(p.x, p.z), p.y + 0.3) if _plan != null else 0.0


func _swallows(_p: Vector3) -> bool:
	return false


func _in(p: Vector3, _near: Array) -> bool:
	var q := Vector2(p.x, p.z)
	if _plan == null:
		if p.y < 0.0:
			return true
		if ow.theme.special == "open":
			return p.y < 0.0 and ow._inside(q)
		return p.y < WALL and not ow._inside(q) or ow.sight_blocks(p).any(func(c: Array) -> bool: return q.distance_to(Vector2(c[0].x, c[0].z)) < COLUMN)
	# A hall: the floor under it, a walkway over it, a wall (no floor at any height), a shut door.
	var rooms: Array = _plan.surfs.filter(func(s: Dictionary) -> bool: return (s.rect as Rect2).has_point(q))
	if rooms.is_empty():
		return true
	for s: Dictionary in rooms:
		if absf(p.y - _plan.height(s, q)) < 0.12:
			return true
	return _plan.solids.any(func(s: Dictionary) -> bool: return s.on and p.y > float(s.y) and p.y < float(s.y) + float(s.h) and (s.rect as Rect2).has_point(q))


# ---------------------------------------------------------------- who is hit

func _tall(e: Dictionary) -> float:
	return float(e.get("height", 2.0)) * 0.95


## The foe as its duel will have it, under its own name: `wild` is what the land's rules look a foe up by.
func _meet(e: Dictionary) -> void:
	if e.type != "foe" or e.has("wild"):
		return
	e.wild = e.id
	var def: EnemyDef = ow.foe_def(e.data) if _plan != null else EnemyDef.make_encounter(e.kind, ow.tier, int(Run.data.loop))
	var over: Dictionary = def.look.get("over", {})
	_defs[e.id] = {"max": def.max_hp, "dmg": (def.combos[0][0] as AttackDef).damage, "weak": def.weak, "resist": def.resist,
		"level": int(Land.FOES.get(e.data.kind, {}).get("level", 2)) if _plan != null else EnemyDef.tower_level(e.kind, int(ow.tier), int(Run.data.loop)),
		"shot": "" if not def.ranged else "bow" if over.get("back_bow", false) else "cast" if over.has("runes") else "", "el": def.strikes,
		"color": Color(0.7, 0.4, 1.0), "boss": def.kind == "guardian"}


func _def(id: String, _sworn := 0) -> Dictionary:
	return _defs[id]


## Whether a hit counts: not on a guardian, and in a hall only within the room the hero stands in (from the doorway a foe would
## be worn down before it could answer).
func _counts(e: Dictionary) -> bool:
	return not _def(e.wild).boss and (_plan == null or e.room == ow.room)


## (`hunt` is a hall's own word for how fast a hunter has come to walk, dungeon.gd.)
func provoke(e: Dictionary, secs: float) -> void:
	e.roused = maxf(float(e.get("roused", 0.0)), ow._t + secs)


func hunts(e: Dictionary) -> bool:
	return float(e.get("roused", 0.0)) > ow._t


func _hit(e: Dictionary, row: Dictionary, head: bool) -> void:
	var v: FighterVisual = e.node
	if not _counts(e):
		_say(e.pos + Vector3(0, _tall(e) + 0.5, 0), "GLANCES OFF", BONE)
		_sound("clang", -4.0)
		return
	var d := _def(e.wild)
	var mult: float = Rules.element_mult(row.el, d.weak, d.resist) if row.el != "" else HEAD if head else 1.0
	var was := float(e.get("left", 1.0))
	e.left = maxf(was - float(row.dmg) * mult / float(d.max), FOE_KEEPS)
	var dmg := (was - float(e.left)) * float(d.max)
	_say(e.pos + Vector3(0, _tall(e) + 0.5, 0), "ONLY A BLADE NOW" if dmg < 0.5 else str(roundi(dmg)) + ("  HEAD" if head and row.el == "" else ""), GOLD if mult > 1.0 else BONE)
	_sound("arrow_hit" if row.kind == "arrow" else "hit", -2.0)
	v.flash(Items.ELEMENT_COLORS.get(row.el, Color(1, 1, 0.85)))
	if Look.cel():
		if row.el != "":
			fx()._burst_at(ow, row.p)
		else:
			fx().blood(ow, row.p, (row.v as Vector3).normalized(), 0.6)
	_hands().hit(e, row, "head" if head and row.el == "" else "hit")
	if row.el == "" and dmg >= 0.5:
		Run.train("archery", 6 + int(dmg * 0.4))
	provoke(e, HUNT_HIT)
	if not e.has("shot_at"):
		e.shot_at = ow._t + 1.0
	# A hall moves its own hunters (dungeon.gd `hunts`); not one that stands on a beam, or that is there to be met alone.
	if _plan != null and not (ow.laws_here() as Dictionary).has("beam") and not e.data.get("alone", false):
		e.hunts = true


## The hero is never shot down here: the fight that is coming settles it.
func _fall() -> void:
	lost = _max * (1.0 - HERO_KEEPS)


# ---------------------------------------------------------------- the foes' answer

func _answer(e: Dictionary, delta: float) -> void:
	var v: FighterVisual = e.node
	var to: Vector3 = ow.hero_pos - e.pos
	var d := Vector2(to.x, to.z).length()
	if not hunts(e):
		e.erase("draw")
		if _plan == null:
			v.set_walk(0.0)
		e.erase("roused")
		return
	var kind: String = _def(e.wild).shot
	if e.has("draw"):
		if kind == "bow":
			_hold(v, ow.hero_pos + Vector3(0, 1.2, 0))
		if ow._t >= float(e.draw):
			e.erase("draw")
			e.shot_at = ow._t + float(FOE[kind][4])
			_foe_looses(e, v, kind)
		return
	if kind != "" and d > NEAR and ow._t >= float(e.shot_at) and ow._t >= _next and open(e.pos + Vector3(0, 1.5, 0), ow.hero_pos + Vector3(0, 1.2, 0)):
		_next = ow._t + BETWEEN
		var secs := float(FOE[kind][3])
		e.draw = ow._t + secs
		v.set_walk(0.0)
		v.play(&"cast" if kind == "cast" else &"aim", 1 if kind == "cast" else 0, secs)
		v.set_tell(_def(e.wild).color if kind == "cast" else RED, secs * 0.6)
		_sound("tell", -9.0)
		return
	if _plan == null and d > 2.2:
		# Along the walls, as the hero slides.
		var step := Vector3(to.x, 0, to.z).normalized() * COME * minf(delta, 0.05)
		var was: Vector3 = e.pos
		for by: Vector3 in [Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
			if ow._walkable(e.pos + by):
				e.pos += by
		v.position = e.pos
		v.set_walk(1.0 if was.distance_to(e.pos) > 0.001 else 0.0)


func _foe_looses(e: Dictionary, v: FighterVisual, kind: String) -> void:
	var row: Array = FOE[kind]
	var def := _def(e.wild)
	var yaw := v.rotation.y
	var from: Vector3 = e.pos + Vector3(0, _tall(e) * 0.7, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.6
	var at: Vector3 = ow.hero_pos + Vector3(randf_range(-0.3, 0.3), 1.1, randf_range(-0.3, 0.3))
	var t := maxf(Vector2(at.x - from.x, at.z - from.z).length() / float(row[1]), 0.05)
	v.play(&"cast" if kind == "cast" else &"shoot", 0, 0.05)
	v.set_tell(Color.BLACK, 0.1)
	_sound("spell_fire" if kind == "cast" else "bow_loose", -8.0)
	_launch({"kind": "bolt" if kind == "cast" else "arrow", "p": from, "v": Vector3((at.x - from.x) / t, (at.y - from.y) / t + float(row[2]) * t * 0.5, (at.z - from.z) / t),
		"g": float(row[2]), "dmg": float(def.dmg) * float(row[0]), "el": def.el if kind == "cast" else "", "color": def.color, "by": e, "from": from, "full": false})


# ---------------------------------------------------------------- each frame, and the duel

func tick(delta: float) -> void:
	if ow.duel != null:
		if _duel == 0:
			_into(ow.duel)
		return
	if _duel != 0:
		_duel = 0
		lost = 0.0
		for e: Dictionary in ow.ents:
			for k in ["left", "roused", "draw", "shot_at"]:
				e.erase(k)
	if not ow.started or ow.hero == null:
		return
	if _fov == 0.0:
		_fov = ow.cam.fov
	for e: Dictionary in ow.ents:
		_meet(e)
		if e.type == "foe" and e.has("roused") and ow.hud.screen == "" and is_instance_valid(e.node):
			_answer(e, delta)
	super(delta)


## The wounds of both sides go into the duel.
func _into(d: Node) -> void:
	_duel = d.get_instance_id()
	_lower()
	_narrow(1.0)
	_side = 0.0
	clear()
	_put_away()
	d.p_hp = minf(d.p_hp, d.player_max_hp * (1.0 - share()))
	if warded:
		warded = false
		d.warded = true
	for e: Dictionary in ow._duel_ents:
		(e.node as FighterVisual).set_tell(Color.BLACK, 0.1)
		var left := float(e.get("left", 1.0))
		if e.node == d.enemy:
			d.e_hp = d.def.max_hp * left
		for o in d.others:
			if o.node == e.node:
				o.hp = o.def.max_hp * left


## What cannot be seen cannot be aimed at or hit: a hall hides the figures of rooms behind a shut door.
func _meets(row: Dictionary) -> String:
	var hidden: Array = ow.ents.filter(func(e: Dictionary) -> bool: return e.type == "foe" and is_instance_valid(e.node) and not (e.node as Node3D).visible)
	for e: Dictionary in hidden:
		e.type = "unseen"
	var met := super(row)
	for e: Dictionary in hidden:
		e.type = "foe"
	return met
