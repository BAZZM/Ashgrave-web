extends RefCounted

## War mode's map for the rules (war_sim.gd): where the bank and the gather nodes are on the story's land, what ground
## cannot be walked, and a way round the town wall. Everything here comes from Land and the seed, so every run and
## a later server get the same world.

const REGIONS := ["meadow", "forest", "quarry", "marsh", "ruins", "ashlands"]
const PER_REGION := 10
## War's playfield is the land as it was before it grew east (Land.X_MAX): the seeded spots must not move.
const HALF_W := 220.0
## And only the roads of that time count for them (the first ten of Land.ROADS; the east land's come after).
const OLD_ROADS := 10
const BANK := Vector2(0, -6)
const BANK_R := 8.0
const SPACING := 12.0
const REGISTRY := Vector2(7, -4)
const REGISTRY_R := 6.0
const Rules := preload("res://scripts/war_rules.gd")
const Geo := preload("res://scripts/build_geo.gd")


static func make(world_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var mats: Dictionary = Content.dict("crafting", "materials")
	var nodes: Array = []
	var spots: Array = []
	for region: String in REGIONS:
		var made := 0
		for attempt in 600:
			if made >= PER_REGION:
				break
			var p := Vector2(rng.randf_range(-HALF_W, HALF_W), rng.randf_range(Land.Z_MIN, Land.Z_MAX))
			if region == "meadow":
				# The Pale Acres' nodes stay within a walk of the town.
				p = Land.VILLAGE + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(Land.WALL_R + 8.0, Land.WALL_R + 60.0)
			if Land.biome(p.x, p.y) != region or not _open(p):
				continue
			var crowded := false
			for q: Vector2 in spots:
				if q.distance_to(p) < SPACING:
					crowded = true
			if crowded:
				continue
			var kind: String = Land.tree_at(p.x, p.y) if made % 2 == 0 else Land.rock_at(p.x, p.y)
			var mat: String = Land.NODES[kind].mat
			var label := String(mats[mat].name)
			if region == "quarry" and made % 4 == 1:
				# Every other rock of The Delf is building stone.
				kind = "stone"
				mat = "stone"
				label = Rules.MATS.stone
			spots.append(p)
			nodes.append({"id": "%s%d" % [region, made], "x": roundi(p.x * 100.0), "z": roundi(p.y * 100.0), "mat": mat, "kind": kind,
				"label": label})
			made += 1
	# War's own spots (Rules.FINDS), from a second run of numbers so the trees and rocks above stay where they were.
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = world_seed * 31 + 4
	for find: Dictionary in Rules.FINDS:
		var mat := String(find.mat)
		for region: String in find.regions:
			var made := 0
			for attempt in 900:
				if made >= int(find.per):
					break
				var p := Vector2(rng2.randf_range(-HALF_W, HALF_W), rng2.randf_range(Land.Z_MIN, Land.Z_MAX))
				if Land.biome(p.x, p.y) != region or not _open(p):
					continue
				var crowded := false
				for q: Vector2 in spots:
					if q.distance_to(p) < SPACING:
						crowded = true
				if crowded:
					continue
				spots.append(p)
				nodes.append({"id": "%s_%s%d" % [find.kind, region, made], "x": roundi(p.x * 100.0), "z": roundi(p.y * 100.0), "mat": mat,
					"kind": String(find.kind), "label": String(Rules.MATS[mat] if Rules.MATS.has(mat) else mats[mat].name)})
				made += 1
	return {"seed": world_seed, "bank": {"x": roundi(BANK.x * 100.0), "z": roundi(BANK.y * 100.0), "r": roundi(BANK_R * 100.0)}, "nodes": nodes,
		"registry": {"x": roundi(REGISTRY.x * 100.0), "z": roundi(REGISTRY.y * 100.0), "r": roundi(REGISTRY_R * 100.0)},
		"town": {"x": roundi(Land.VILLAGE.x * 100.0), "z": roundi(Land.VILLAGE.y * 100.0), "r": roundi(Land.WALL_R * 100.0)},
		"gear": gear()}


## For war_sim.gd's `gear`: what the weapons of game/data/items.json do in the war, in whole percent. A greatsword is
## a heavy weapon (it slams).
static func gear() -> Dictionary:
	var out := {}
	var weapons: Dictionary = Content.dict("items", "weapons")
	for id: String in weapons:
		out[id] = {"dmg": roundi(float(weapons[id].damage) * 100.0), "heavy": weapons[id].family == "greatsword"}
	var ranged: Dictionary = Content.dict("items", "ranged")
	for id: String in ranged:
		out[id] = {"power": roundi(float(ranged[id].power) * 100.0)}
	return out


## Where the fighting bots gather: open ground outside the town's first gate, in centimetres.
static func muster() -> Vector2i:
	return Vector2i(((Land.VILLAGE + Vector2.from_angle(Land.GATES[0]) * (Land.WALL_R + 14.0)) * 100.0).round())


static func _open(p: Vector2) -> bool:
	if not Land.in_bounds(p.x, p.y) or absf(p.x) > HALF_W - 6.0 or Land.water_dist(p.x, p.y) < 8.0 or Land.lake_dist(p.x, p.y) < Land.LAKE_R + 6.0:
		return false
	if _road_dist(p) < 4.0 or p.distance_to(Land.VILLAGE) < Land.WALL_R + 6.0 or p.distance_to(Land.TOWER) < 30.0:
		return false
	for pl in Land.PLACES:
		if p.distance_to(pl.pos) < float(pl.r) + 3.0:
			return false
	return true


static func _road_dist(p: Vector2) -> float:
	var best := 9999.0
	for road: Array in Land.ROADS.slice(0, OLD_ROADS):
		for i in road.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1]).distance_to(p))
	return best


## For war_sim.gd's `blocked`: water, the town wall outside its gates, and the edge of the land.
static func blocked(x: int, z: int) -> bool:
	var fx := x * 0.01
	var fz := z * 0.01
	return not Land.in_bounds(fx, fz) or Land.is_water(fx, fz) or Land.wall_hit(fx, fz)


## For war_sim.gd's `zone_at`: the land's region at a spot, a key of Rules.ZONES.
static func region(x: int, z: int) -> String:
	return Land.biome(x * 0.01, z * 0.01)


## For war_sim.gd's `buildable`: the ground rules home building has.
static func buildable(x: int, z: int) -> bool:
	return Geo.ground_why(Vector2(x * 0.01, z * 0.01)) == ""


static func clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(ceili(Vector2(a).distance_to(Vector2(b)) / 50.0), 1)
	for i in n + 1:
		var q := Vector2(a).lerp(Vector2(b), float(i) / n)
		if blocked(roundi(q.x), roundi(q.y)):
			return false
	return true


## The points to walk through from a to b (centimetres), b last: straight when nothing is in the way, else through
## a town gate. Empty when neither works.
static func route(a: Vector2i, b: Vector2i) -> Array:
	if clear(a, b):
		return [b]
	var centre := Land.VILLAGE * 100.0
	var a_in := Vector2(a).distance_to(centre) < Land.WALL_R * 100.0
	if a_in == (Vector2(b).distance_to(centre) < Land.WALL_R * 100.0):
		return []
	var best: Array = []
	var best_d := INF
	for g: float in Land.GATES:
		var dir := Vector2.from_angle(g)
		var inner := Vector2i((centre + dir * (Land.WALL_R - 4.0) * 100.0).round())
		var outer := Vector2i((centre + dir * (Land.WALL_R + 4.0) * 100.0).round())
		var first := inner if a_in else outer
		var second := outer if a_in else inner
		if not (clear(a, first) and clear(first, second) and clear(second, b)):
			continue
		var d := Vector2(a).distance_to(Vector2(first)) + Vector2(second).distance_to(Vector2(b))
		if d < best_d:
			best_d = d
			best = [first, second, b]
	return best
