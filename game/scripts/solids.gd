extends RefCounted

## Solid shapes on the land: what stops a body, and what it can stand on (overworld_terrain.gd holds a chunk's in
## chunk.solids, overworld_build.gd a homestead's). A solid is an Array of floats, read only here:
## [x, z, cos, sin of its turn, half width, half depth (0: round), bottom, top, rise, reach]. Heights are world heights. A
## rise is a gable (the ridge runs along the width) or a boulder's crown, over `top`. Sizes include BODY, the hero's half
## width, so the edge that blocks from beside is the edge that holds from above, with no gap to fall into between them.
## Chunk obstacles (Vector3(x, z, radius)) stay for what nobody stands on: trees, stations, people.

const BODY := 0.3
## A top no higher than this over the feet is stepped onto instead of stopping the hero.
const STEP := 0.4
## Room a body needs: a solid whose bottom is this far over the feet is walked under.
const HEAD := 1.8


## A box standing at (x, z), turned `yaw` about the upright (as Basis(UP, yaw)), w by d.
static func box(x: float, z: float, yaw: float, w: float, d: float, bottom: float, top: float, rise := 0.0) -> Array:
	var hw := w * 0.5 + BODY
	var hd := d * 0.5 + BODY
	return [x, z, cos(yaw), sin(yaw), hw, hd, bottom, top, rise, sqrt(hw * hw + hd * hd)]


static func boulder(x: float, z: float, r: float, ground: float, height: float) -> Array:
	return [x, z, 1.0, 0.0, r + BODY, 0.0, -INF, ground + height * 0.5, height * 0.5, r + BODY]


## The height of s's top over (x, z), or -INF outside it.
static func top_at(s: Array, x: float, z: float) -> float:
	var dx: float = x - s[0]
	var dz: float = z - s[1]
	if absf(dx) > s[9] or absf(dz) > s[9]:
		return -INF
	if s[5] == 0.0:
		var d := sqrt(dx * dx + dz * dz)
		return -INF if d > s[4] else s[7] + s[8] * (1.0 - d / s[4])
	var lx: float = absf(dx * s[2] - dz * s[3])
	var lz: float = absf(dx * s[3] + dz * s[2])
	if lx > s[4] or lz > s[5]:
		return -INF
	return s[7] + s[8] * (1.0 - lz / s[5])


## The part of the step v that runs along the side of s a body at (x, z) is against: what is left of it when it slides.
static func along(s: Array, x: float, z: float, v: Vector3) -> Vector3:
	var t := Vector3(z - s[1], 0, s[0] - x).normalized()
	if s[5] != 0.0:
		var lx: float = absf((x - s[0]) * s[2] - (z - s[1]) * s[3])
		t = Vector3(s[3], 0, s[2]) if lx > s[4] else Vector3(s[2], 0, -s[3])
	return t * v.dot(t)


## Whether s stops a body whose feet are at `feet` from being at (x, z).
static func stops(s: Array, x: float, z: float, feet: float) -> bool:
	return s[6] < feet + HEAD and top_at(s, x, z) > feet + STEP


## How far along from a to b (0 to 1) the line enters s, seen from above; 2 when it misses or starts inside. `more` is added
## to every side of s.
static func enter(s: Array, a: Vector2, b: Vector2, more := 0.0) -> float:
	if s[5] == 0.0:
		return 2.0
	var o := Vector2((a.x - s[0]) * s[2] - (a.y - s[1]) * s[3], (a.x - s[0]) * s[3] + (a.y - s[1]) * s[2])
	var v := Vector2((b.x - a.x) * s[2] - (b.y - a.y) * s[3], (b.x - a.x) * s[3] + (b.y - a.y) * s[2])
	var t0 := -INF
	var t1 := INF
	for i in 2:
		var h: float = s[4 + i] + more
		if absf(v[i]) < 0.0001:
			if absf(o[i]) > h:
				return 2.0
			continue
		var p: float = (-h - o[i]) / v[i]
		var q: float = (h - o[i]) / v[i]
		t0 = maxf(t0, minf(p, q))
		t1 = minf(t1, maxf(p, q))
	return t0 if t0 > 0.0 and t0 < t1 and t0 < 1.0 else 2.0
