extends RefCounted
## Height in a clan's camp: the fighting step behind its timber, stone and iron-bound walls, the stairs up to it, and the steps
## up the watchtower. All of it is solids (solids.gd), so whoever is in the camp, its people or raiders who have got in,
## climbs it with the land's own movement; the rules already know of height (war_rules.gd FIGHT `up`: a sword does not
## reach someone that far above, an arrow does). Nothing here changes a rule, a price or what a raid takes; camp_sim.gd
## posts a camp's bowman on the step by the gate (war_rules.gd CAMP `post`), so high that chest and bow show over the wall.
## overworld_build.gd asks for `solids` and `parts` of a piece; "in" is toward the camp's banner.

const Solids := preload("res://scripts/solids.gd")
## The walk's top over the wall's foot, and how many stairs lead up to it. The wall stands 0.3 m higher and its
## tiled ridge, as drawn, waist high over the walk: a parapet.
const WALK := {"palisade": [2.9, 2], "rampart": [3.7, 3], "bastion": [4.5, 4]}
const HALF := {"palisade": 0.2, "rampart": 0.45, "bastion": 0.6}
const DEEP := 1.2
const TREAD := Vector2(0.85, 0.9)
const CELL := 4.0
## Which stretch of a side has the stairs (the gate is the third of five).
const STAIR_AT := 1


## Toward the nearest banner, across the wall (or along x or z for a tower): ZERO when there is none.
static func _in(b: Variant, p: Array, edge: bool) -> Vector2:
	var c: Vector2 = b.centre(p)
	var best := Vector2.ZERO
	var near := INF
	for at: Vector2 in b.banners:
		if at.distance_to(c) < near:
			near = at.distance_to(c)
			best = at - c
	if best == Vector2.ZERO:
		return best
	if edge:
		return Vector2(0, signf(best.y)) if int(p[3]) == 0 else Vector2(signf(best.x), 0)
	return Vector2(signf(best.x), 0) if absf(best.x) >= absf(best.y) else Vector2(0, signf(best.y))


## What stands of a piece's walk: {} when it has none, else {top, deck (its middle), yaw, along, steps: [[place, top]]}.
static func _plan(b: Variant, p: Array) -> Dictionary:
	if p[0] != "watch" and not WALK.has(p[0]):
		return {}
	var c: Vector2 = b.centre(p)
	var base: float = b._base(p)
	var whole: float = b._whole(p)
	if whole <= 0.0:
		return {}
	if p[0] == "watch":
		var way := _in(b, p, false)
		if way == Vector2.ZERO:
			return {}
		var side := Vector2(way.y, way.x)
		var deck: float = base + b._keep().DECK * whole + 0.1
		var steps: Array = []
		for i in 3:
			steps.append([c + way * 1.5 + side * (i - 1) * 0.7, base + (deck - base) * (i + 1) / 4.0, Vector2(0.7, 0.8)])
		return {"steps": steps, "yaw": 0.0 if way.y != 0.0 else PI * 0.5}
	if not WALK.has(p[0]):
		return {}
	var inn := _in(b, p, true)
	var top: float = base + WALK[p[0]][0]
	if inn == Vector2.ZERO or base + b._high(p) * whole < top:
		return {}  # no banner to be behind, or the wall has come down past its walk
	var along := Vector2(1, 0) if int(p[3]) == 0 else Vector2(0, 1)
	var out := {"top": top, "deck": c + inn * (HALF[p[0]] + DEEP * 0.5), "yaw": 0.0 if int(p[3]) == 0 else PI * 0.5, "along": along, "inn": inn, "steps": []}
	if posmod(int(p[1] if int(p[3]) == 0 else p[2]), 5) == STAIR_AT:
		var n: int = WALK[p[0]][1]
		for i in n:
			out.steps.append([c + inn * (HALF[p[0]] + DEEP + TREAD.y * 0.5) + along * (-CELL * 0.5 + TREAD.x * (i + 0.5)), base + WALK[p[0]][0] * (i + 1) / (n + 1), TREAD])
	return out


static func solids(b: Variant, p: Array) -> Array:
	var w := _plan(b, p)
	var out: Array = []
	if w.is_empty():
		return out
	if w.has("top"):
		# A deck on posts: walked on, and walked under.
		out.append(Solids.box(w.deck.x, w.deck.y, w.yaw, CELL, DEEP, w.top - 0.2, w.top))
	for s: Array in w.steps:
		out.append(Solids.box(s[0].x, s[0].y, w.yaw, s[2].x, s[2].y, -INF, s[1]))
	return out


## The same as boxes to draw: [material key, Transform3D] each (overworld_build.gd `boxes`).
static func parts(b: Variant, p: Array) -> Array:
	var w := _plan(b, p)
	var out: Array = []
	if w.is_empty():
		return out
	var rot := Basis(Vector3.UP, w.yaw)
	var add := func(mat: String, at: Vector3, size: Vector3) -> void:
		out.append([mat, Transform3D(rot * Basis.from_scale(size), at)])
	if w.has("top"):
		add.call("plank", Vector3(w.deck.x, w.top - 0.1, w.deck.y), Vector3(CELL, 0.2, DEEP))
		for e in [-1.0, 1.0]:
			var at: Vector2 = w.deck + w.inn * (DEEP * 0.5 - 0.12) + w.along * e * (CELL * 0.5 - 0.15)
			var low := Land.height(at.x, at.y) - 0.3
			add.call("wood", Vector3(at.x, (low + w.top - 0.2) * 0.5, at.y), Vector3(0.2, w.top - 0.2 - low, 0.2))
	for i in w.steps.size():
		var s: Array = w.steps[i]
		var low2 := Land.height(s[0].x, s[0].y) - 0.3
		add.call("wood", Vector3(s[0].x, (low2 + s[1] - 0.08) * 0.5, s[0].y), Vector3(s[2].x - 0.06, s[1] - 0.08 - low2, s[2].y - 0.06))
		add.call("plank", Vector3(s[0].x, s[1] - 0.04, s[0].y), Vector3(s[2].x, 0.08, s[2].y))
		if i == w.steps.size() - 1:
			# Vermilion cord: the mark of a way up.
			add.call("cord", Vector3(s[0].x, s[1] - 0.3, s[0].y), Vector3(s[2].x + 0.04, 0.12, s[2].y + 0.04))
	return out
