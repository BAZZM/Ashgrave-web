extends RefCounted

## What the bows with a trick do at full draw (items.json `ranged`, `trick`; docs/RANGED.md, "Bows"). Called by
## overworld_shots.gd (`s`), which loads this only when such a bow is loosed.

const Look := preload("res://scripts/look.gd")
const Rules := preload("res://scripts/combat_rules.gd")

const TINT := {"split": Color("#8FA3D9"), "bell": Color("#D9A441"), "fire": Color("#FF7A1F"), "swap": Color("#7FD6B8")}
const FAN := 0.075       # radians between the three crows
const FAN_DMG := 0.45    # what each of them does of the whole shot
const THROUGH := 2       # how many foes the heron's arrow goes through, and what is left of it after each
const THROUGH_DMG := 0.75
const FIRE := 0.6        # a burn, as a share of the shot, over FIRE_SECS
const FIRE_SECS := 4.0
const FIRE_NEAR := 2.8
const BELL := 20.0       # how far a bell is heard, and for how long they look
const BELL_SECS := 7.0
const SWAP := 34.0


static func loosed(s: Variant, row: Dictionary) -> void:
	if TINT.has(row.trick):
		row.tint = TINT[row.trick]
	if row.trick != "split":
		return
	row.dmg *= FAN_DMG
	for a in [-FAN, FAN]:
		s._launch({"kind": "arrow", "p": row.from, "v": (row.v as Vector3).rotated(Vector3.UP, a), "g": row.g, "dmg": row.dmg, "full": true, "el": "",
			"by": {}, "from": row.from, "tint": row.tint, "spare": true})


## A foe is hit (its wound is dealt). True: the arrow flies on.
static func hit(s: Variant, row: Dictionary, e: Dictionary) -> bool:
	match row.trick:
		"pierce":
			var met: Array = row.get("through", [])
			met.append(e.id)
			row.through = met
			row.dmg *= THROUGH_DMG
			return met.size() <= THROUGH
		"fire":
			_burn(s, row, e)
			landed(s, row, e)
		"bell":
			landed(s, row)
		"swap":
			_swap(s, e)
	return false


## The arrow is down, in the ground or in somebody.
static func landed(s: Variant, row: Dictionary, but := {}) -> void:
	var p: Vector3 = row.p
	match row.trick:
		"fire":
			_ring(s, p, FIRE_NEAR, TINT.fire, 0.6)
			for e in s.ow.ents:
				if e.type == "foe" and e.node != null and not is_same(e, but) and (e.pos as Vector3).distance_to(p) < FIRE_NEAR:
					_burn(s, row, e)
					s.provoke(e, s.HUNT_HIT)
		"bell":
			s._sound("clang", -2.0)
			for i in 3:
				_ring(s, p, BELL * 0.4, TINT.bell, 1.2, i * 0.5)
			for e in s.ow.ents:
				if e.type == "foe" and e.node != null and not s.hunts(e) and (e.pos as Vector3).distance_to(p) < BELL:
					e.lure = {"p": p, "until": s.ow._t + BELL_SECS}
					e.erase("draw")
					s._say(e.pos + Vector3(0, s._tall(e) + 0.5, 0), "?", TINT.bell)


## A foe that heard a bell goes and looks at it, its back to whoever rang it. -1: it has seen enough.
static func lured(s: Variant, e: Dictionary, v: Node3D, d: float, delta: float, hunt: bool) -> float:
	var to: Vector3 = e.lure.p - e.pos
	if hunt or s.ow._t > float(e.lure.until) or d < 3.0:
		e.erase("lure")
		return -1.0
	e.seen = false
	to.y = 0.0
	if to.length() < 1.4:
		s._face(v, to, delta)
		return 0.0
	var way: Vector3 = s.ow.terrain.steer(e, e.lure.p, 3.4 * delta)
	if way != Vector3.ZERO:
		s._face(v, way, delta)
	return 0.7


static func _burn(s: Variant, row: Dictionary, e: Dictionary) -> void:
	if e.node == null or float(e.get("left", 1.0)) <= 0.0:
		return
	var d: Dictionary = s._def(e.wild, int(e.get("sworn", 0)))
	e.burn = {"until": s.ow._t + FIRE_SECS, "next": s.ow._t + 0.5, "dmg": float(row.dmg) * FIRE * 0.5 / FIRE_SECS * Rules.element_mult("ember", d.weak, d.resist)}
	_count(s)


## The hero and the foe stand where the other stood. It has to look for them; its friends do not.
static func _swap(s: Variant, e: Dictionary) -> void:
	var ow: Variant = s.ow
	var there: Vector3 = e.pos
	var here: Vector3 = ow.hero_pos
	if e.node == null or here.distance_to(there) > SWAP or ow.mover.aloft() or ow.mover.on_top() or not ow.mover.is_free(there) or ow.clan != null and ow.clan.home(here):
		return
	s._forget(e)
	e.pos = Vector3(here.x, Land.walk_height(here.x, here.z), here.z)
	(e.node as Node3D).position = e.pos
	e.rest = ow._t + 1.6
	e.mend = ow._t + 10.0  # (calm and far off, it would be whole again at once)
	ow.hero_pos = Vector3(there.x, Land.walk_height(there.x, there.z), there.z)
	ow.hero.position = ow.hero_pos
	ow.hero_yaw += PI
	ow.cam_yaw += PI
	ow.hero.rotation.y = ow.hero_yaw
	ow.mover.settle_position("swap")
	ow._last_safe = ow.hero_pos
	ow.mover.reset_motion()
	ow.mover._update_camera(1.0)
	s._sound("spell_ward", -4.0)
	for p in [ow.hero_pos, e.pos]:
		_ring(s, p + Vector3(0, 0.2, 0), 2.2, TINT.swap, 0.7)
		if Look.cel():
			s.fx().land_dust(ow, p, 1.6)
	s._say(ow.hero_pos + Vector3(0, 2.4, 0), "CHANGED PLACES", TINT.swap)


static func _ring(s: Variant, p: Vector3, r: float, c: Color, secs: float, after := 0.0) -> void:
	s.rings.append({"p": p, "r": r, "c": c, "secs": secs, "t": -after})
	_count(s)


static func _count(s: Variant) -> void:
	s.marks = s.rings.size() + s.ow.ents.filter(func(e): return e.has("burn")).size()


static func tick(s: Variant, delta: float) -> void:
	for r in s.rings:
		r.t += delta
	s.rings = s.rings.filter(func(r): return r.t < r.secs)
	for e in s.ow.ents.duplicate():
		if not e.has("burn"):
			continue
		if e.node == null or s.ow._t > float(e.burn.until):
			e.erase("burn")
		elif s.ow._t >= float(e.burn.next):
			e.burn.next = s.ow._t + 0.5
			e.left = float(e.get("left", 1.0)) - float(e.burn.dmg) / float(s._def(e.wild, int(e.get("sworn", 0))).max)
			s._say(e.pos + Vector3(0, s._tall(e) + 0.4, 0), str(maxi(roundi(float(e.burn.dmg)), 1)), TINT.fire)
			e.node.flash(TINT.fire)
			if e.left <= 0.0:
				e.erase("burn")
				s._slay(e)
	_count(s)


## The rings on the ground, as brush strokes, and a flame over whoever burns.
static func draw(s: Variant, h: Control) -> void:
	var cam: Camera3D = s.ow.cam
	for r in s.rings:
		if r.t < 0.0:
			continue
		var k: float = r.t / r.secs
		var line := PackedVector2Array()
		for i in 33:
			var q: Vector3 = r.p + Vector3(cos(i * TAU / 32.0), 0, sin(i * TAU / 32.0)) * r.r * sqrt(k)
			q.y = maxf(Land.height(q.x, q.z), r.p.y - 0.5) + 0.1
			if cam.is_position_behind(q):
				line.clear()
				break
			line.append(cam.unproject_position(q))
		if line.size() > 2:
			h.draw_polyline(line, Color(0.09, 0.07, 0.09, 0.7 * (1.0 - k)), 7.0, true)
			h.draw_polyline(line, Color(r.c, 1.0 - k), 3.5, true)
