extends "res://scripts/delf_bot.gd"
## ---- Height in a clan's camp (tools/check.js scenario `walk`): `--autoplay=gather --delf-test --walk`. Puts up a camp
## of stone walls with a watchtower on level land and climbs it with the real movement code: the stairs, the fighting
## step, the wall's top, the tower's steps, the way under the step, and what is left when a wall comes down. Prints
## "WALK <name> ok=..." per check and "WALK done". `--walk-shot=N` holds picture N; `--walk-wall=bastion` builds in iron.

const Walk := preload("res://scripts/overworld_clan_walk.gd")
const Rules := preload("res://scripts/war_rules.gd")
const VIEWS := [
	[Vector3(5.5, 5.2, 7.5), Vector3(-3, 2.0, -9), Vector2(-4.5, -8.6), 3.0, 90.0],
	[Vector3(-9, 9, 9), Vector3(1, 2, -3), Vector2(-4.7, -7.9), 2.0, 0.0],
	[Vector3(-2, 3.2, 3), Vector3(5, 2.4, 0), Vector2(3.5, 0), 0.0, -90.0],
	[Vector3(-8, 7, -19), Vector3(-3, 2.5, -8), Vector2(-4, -10), 4.0, 0.0],
]

var kind := "rampart"


## A square of the claim grid on level, dry land clear of the town: [x, z] or [].
func _square() -> Array:
	var best: Array = []
	var least := 0.5
	for x in range(-6, 7):
		for z in range(-6, 7):
			var o := Vector2(x * 20.0 + 10.0, z * 20.0 + 10.0)
			if o.distance_to(Land.VILLAGE) < Land.WALL_R + 40.0:
				continue
			var lo := INF
			var hi := -INF
			var wet := false
			for i in 7:
				for j in 7:
					var at := o + Vector2(i - 3, j - 3) * 5.0
					lo = minf(lo, Land.height(at.x, at.y))
					hi = maxf(hi, Land.height(at.x, at.y))
					wet = wet or Land.walk_height(at.x, at.y) > Land.height(at.x, at.y) + 0.01 or Land.is_water(at.x, at.y)
			if not wet and hi - lo < least:
				least = hi - lo
				best = [x, z]
	return best


func _bare() -> void:
	for ch in ow._chunks.values():
		ch.obstacles.clear()
		ch.solids.clear()


func _camp(q: Array) -> Array:
	var x0: int = q[0] * 5
	var z0: int = q[1] * 5
	var out: Array = []
	for i in 5:
		out.append([kind, x0 + i, z0, 0])
		out.append([kind, x0 + i, z0 + 5, 0])
		out.append([kind, x0, z0 + i, 1])
		out.append([kind, x0 + 5, z0 + i, 1])
	out.append(["standard", q[0] * 20 + 10, q[1] * 20 + 10, 0])
	out.append(["watch", q[0] * 20 + 15, q[1] * 20 + 10, 0])
	return out


func run() -> void:
	word = "WALK"
	shots = VIEWS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--walk-wall="):
			kind = a.trim_prefix("--walk-wall=")
	var q := _square()
	if q.is_empty():
		print("WALK fail no level square")
		return
	middle = Vector2(q[0] * 20.0 + 10.0, q[1] * 20.0 + 10.0)
	base = Land.height(middle.x, middle.y)
	bots._ar_put(_at(Vector2.ZERO))
	await bots._ar_ready(_at(Vector2.ZERO))
	_bare()
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	var b = ow.builder()
	b.camp = _camp(q)
	b._rebuild()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--walk-shot="):
			await _shot(int(a.trim_prefix("--walk-shot=")))
			return
	var decks := 0
	var treads := 0
	for p in b.camp:
		for s: Array in Walk.solids(b, p):
			if s[6] == -INF:
				treads += 1
			else:
				decks += 1
	var n: int = Walk.WALK[kind][1]
	_say("built", decks == 20 and treads == 4 * n + 3, "decks=%d treads=%d" % [decks, treads])
	# The north wall's stairs: the second stretch from the west. Heights are from that stretch's own foot.
	var p: Array = [kind, q[0] * 5 + 1, q[1] * 5, 0]
	var c: Vector2 = b.centre(p)
	var mid := middle
	middle = c
	base = b._base(p)
	var top: float = Walk.WALK[kind][0]
	var out: float = Walk.HALF[kind] + Walk.DEEP + Walk.TREAD.y * 0.5
	var x := -2.0 - 0.9
	var was := 0.0
	for i in n:
		var want: float = top * (i + 1) / (n + 1)
		_climb("stair_%d" % (i + 1), Vector2(x, out), was, Vector2(1, 0), 0.0 if i > 0 else 0.3, false, want)
		x = -2.0 + Walk.TREAD.x * (i + 0.5)
		was = want
	_climb("step", Vector2(x, out), was, Vector2(0, -1), 0.0, false, top)
	bots._ar_step(DT, Vector2.ZERO)
	var up := roundi(ow.mover.lift() * 100.0)
	_say("out_of_reach", up > int(Rules.FIGHT.up), "up=%d sword=%d" % [up, int(Rules.FIGHT.up)])
	_climb("wall_top", Vector2(x, Walk.HALF[kind] + Walk.DEEP * 0.5), top, Vector2(0, -1), 0.0, false, b._high(p))
	# Under the step, along the wall, on the ground.
	_put(Vector2(-5.5, Walk.HALF[kind] + Walk.DEEP * 0.5 + 0.1), 0.0, Vector2(1, 0))
	var t := 0.0
	while ow.hero_pos.x - middle.x < -2.6 and t < 4.0:
		bots._ar_step(DT, Vector2(0, -1))
		t += DT
	_say("under", ow.hero_pos.x - middle.x >= -2.6 and not ow.mover.on_top(), "x=%.1f t=%.1f" % [ow.hero_pos.x - middle.x, t])
	# The watchtower: three steps on the banner's side, then its deck.
	var w: Array = b.camp[-1]
	middle = b.centre(w)
	base = b._base(w)
	var deck: float = b._keep().DECK + 0.1
	_climb("tower_1", Vector2(-1.5, 1.7), 0.0, Vector2(0, -1), 0.0, false, deck * 0.25)
	_climb("tower_2", Vector2(-1.5, 0.7), deck * 0.25, Vector2(0, -1), 0.0, false, deck * 0.5)
	_climb("tower_3", Vector2(-1.5, 0.0), deck * 0.5, Vector2(0, -1), 0.0, false, deck * 0.75)
	_climb("tower_deck", Vector2(-1.5, -0.7), deck * 0.75, Vector2(1, 0), 0.0, false, deck)
	# A wall broken low loses its step; one that is down keeps nothing.
	b.wear[b.slot(p)] = 0.3
	var low: int = Walk.solids(b, p).size()
	b.wear[b.slot(p)] = 0.0
	_say("falls_with_wall", low == 0 and Walk.solids(b, p).is_empty() and Walk.parts(b, p).is_empty(), "low=%d" % low)
	b.wear.erase(b.slot(p))
	middle = mid
	print("WALK done")
	ow.get_tree().quit()
