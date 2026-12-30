extends "res://scripts/nab_bot.gd"
## ---- Loose things (game/land/play_loose.gd; docs/PLAYTHINGS.md), loaded by delf_bot.gd: `--autoplay=gather --delf-test
## --play=loose`. Walks, runs, dashes and drops the real hero into them and plays the hen at football, badly and well,
## printing "PLAY <check> ok=..." and "PLAY done: N". `--play-shot=N` holds picture N (LOOSE_PICS), `--play-only=goal` one part.

## [camera, looking at (heights over the ground), hero, hero's turn, what is done first]
const LOOSE_PICS := [
	[Vector3(0.2, 2.7, 34.6), Vector3(3.0, 1.1, 49.6), Vector2(1.6, 40.0), 200.0, ""],
	[Vector3(-3.4, 1.9, 40.6), Vector3(-6.6, 0.8, 46.4), Vector2(-4.2, 45.2), 100.0, "stack"],
	[Vector3(0.4, 1.9, -1.4), Vector3(4.0, 0.6, -4.6), Vector2(2.4, -5.2), 285.0, "pots"],
	[Vector3(13.6, 2.4, -65.4), Vector3(7.8, 0.3, -69.0), Vector2(10.9, -68.6), 90.0, "skittles"],
	[Vector3(-51.0, 1.7, 4.4), Vector3(-54.4, 0.4, 0.6), Vector2(-56.4, 1.2), 280.0, ""],
	[Vector3(398.4, 2.2, 63.0), Vector3(394.6, 0.5, 58.0), Vector2(395.6, 59.6), 20.0, ""],
	[Vector3(3.6, 1.3, 45.6), Vector3(3.0, 0.8, 49.6), Vector2(-1.0, 46.6), 200.0, ""],
	[Vector3(63.0, 2.6, -5.4), Vector3(66.6, 0.4, -10.4), Vector2(64.6, -8.4), 300.0, ""],
	[Vector3(5.6, 1.7, 37.6), Vector3(5.6, 0.4, 42.6), Vector2(1.8, 41.6), 250.0, "line"],
	[Vector3(-7.4, 1.9, 12.6), Vector3(-10.6, 0.5, 8.4), Vector2(-8.6, 8.4), 60.0, ""],
	[Vector3(263.6, 2.0, 65.0), Vector3(258.8, 0.5, 60.8), Vector2(261.6, 62.6), 60.0, ""],
	[Vector3(412.0, 2.2, -24.6), Vector3(409.6, 0.5, -28.4), Vector2(407.4, -26.6), 300.0, ""],
	[Vector3(451.0, 2.0, -38.4), Vector3(446.6, 0.4, -34.8), Vector2(448.6, -34.4), 60.0, ""],
	[Vector3(86.6, 2.4, 107.0), Vector3(90.4, 0.3, 112.0), Vector2(88.6, 110.2), 200.0, ""],
	[Vector3(14.6, 1.7, -64.4), Vector3(13.0, 0.9, -69.0), Vector2(17.0, -69.4), 90.0, "bowl"],
	[Vector3(8.0, 13.0, 6.0), Vector3(8.4, 0.4, -5.0), Vector2(7.4, -4.8), 250.0, ""],
]

var play: RefCounted
var loose: RefCounted
var n := 0


func _ok(name: String, good: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


## Steps of the hero and of the things together, by the robot's clock.
func _step(stick: Vector2, steps: int, until := Callable()) -> void:
	for i in steps:
		bots._ar_step(DT, stick)
		loose.frame(DT)
		if until.is_valid() and until.call():
			return


func _stand(p: Vector2, to: Vector2) -> void:
	var d := (to - p).normalized()
	bots._ar_put(Vector3(p.x, 0, p.y), atan2(-d.x, -d.y))
	ow.mover._refresh_stats(9.0)
	loose._last_hero = ow.hero_pos
	loose._look = 0
	loose.frame(0.001)


func _flat(a: Vector3) -> Vector2:
	return Vector2(a.x, a.z)


func _one(cluster: String, kind: String, k := 0) -> Object:
	for a: Object in loose.all.get(cluster, []):
		if a.kind == kind:
			if k == 0:
				return a
			k -= 1
	return null


func _fresh(cluster: String) -> void:
	for a: Object in loose.all[cluster]:
		a.put_back()
	loose._lay_out()


func _to(p: Vector2) -> void:
	await _go(p)
	await _wait(6)
	_no_foes()
	loose._look = 0
	loose.frame(0.001)


func _only(part: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-only="):
			return a.trim_prefix("--play-only=") == part
	return true


func run() -> void:
	while ow.play == null or not ow.play.parts.has("loose"):
		await ow.get_tree().process_frame
	play = ow.play
	loose = play.parts.loose
	seed(44)
	Run.data.erase("loose")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			await _picture(int(a.trim_prefix("--play-shot=")))
			return
	if _only("feel"):
		await _feel()
	if _only("goal") or _only("kicks"):
		await _goal()
	if _only("land"):
		await _rolling()
	if _only("places"):
		await _places()
	if _only("bowl"):
		await _bowling()
	await ow.get_tree().create_timer(1.5, true, false, true).timeout  # the last sound out before the page's audio is closed
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


## On the green and in the market: nudged, kicked, hopped, broken.
func _feel() -> void:
	await _to(Vector2(4, 38))
	var temari: Object = loose.ball
	var idle := Time.get_ticks_usec()
	for i in 200:
		loose.frame(DT)
	_ok("asleep_is_cheap", not temari.awake and loose.things.size() >= 10, "us_a_frame=%d things=%d" % [(Time.get_ticks_usec() - idle) / 200, loose.things.size()])
	var at := _flat(temari.home)
	# Walked past an arm's length off: nothing. Walked into: it goes ahead of the hero. Run into: much further.
	_stand(at + Vector2(-1.2, -4), at + Vector2(-1.2, 4))
	_step(Vector2(0, -0.5), 120)
	_ok("passed_by", not temari.awake and temari.pos == temari.home)
	var far := []
	for hard in [false, true]:
		_fresh("green")
		_stand(at + Vector2(9, 0), at)
		_step(Vector2(0, -0.5 if not hard else -1.0), 400, func() -> bool: return temari.awake)
		var top: float = temari.v.length()
		_step(Vector2.ZERO, 600, func() -> bool: return not temari.awake)
		far.append(at.distance_to(_flat(temari.pos)))
		_ok("kicked" if hard else "nudged", not temari.awake and top > (10.0 if hard else 2.0) and top < (22.0 if hard else 6.0) and temari.pos.x < temari.home.x - 0.5, "speed=%.1f far=%.1f" % [top, far[-1]])
	_ok("harder_is_further", far[1] > far[0] * 2.0)
	# A small landing beside a straw ball: it hops, and so do those by it. The stack comes down once.
	_fresh("green")
	var top_one: Object = _one("green", "straw", 5)
	var high: float = top_one.pos.y
	_stand(_flat(top_one.pos) + Vector2(0, -7), _flat(top_one.pos))
	_step(Vector2(0, -1), 90)
	_step(Vector2.ZERO, 900, func() -> bool: return not loose._busy)
	_ok("stack_falls", high - top_one.pos.y > 0.6 and not loose._busy, "from=%.2f to=%.2f busy=%s" % [high, top_one.pos.y, loose._busy])
	# None left inside another or in the ground.
	var worst := 0.0
	for a: Object in loose.all.green:
		worst = maxf(worst, Land.walk_height(a.pos.x, a.pos.z) - (a.pos.y - a.low()))
		for b: Object in loose.all.green:
			if a != b:
				worst = maxf(worst, float(a.k.r) + float(b.k.r) - a.pos.distance_to(b.pos))
	_ok("none_inside_another", worst < 0.12, "worst=%.2f" % worst)
	_fresh("green")
	_stand(at + Vector2(0.9, 0), at)
	ow.mover.try_jump()
	_step(Vector2.ZERO, 200, func() -> bool: return not ow.mover.airborne())
	_ok("hops", temari.v.y > 0.8 or temari.pos.y > temari.home.y + 0.02, "vy=%.1f" % temari.v.y)
	# The market's pots: a run pushes them, a dash breaks them, a drop from a run's jump breaks a turnip, a hop does not.
	await _to(Vector2(6, -1))
	var pots: Object = _one("market", "pots")
	var pa := _flat(pots.home)
	_stand(pa + Vector2(0, 5), pa)
	_step(Vector2(0, -1), 60)
	_ok("pots_hold", not pots.broken and pots.pos.distance_to(pots.home) > 0.2, "moved=%.2f" % pots.pos.distance_to(pots.home))
	_fresh("market")
	_stand(pa + Vector2(0, 2.4), pa)
	ow.mover.try_dash()
	_step(Vector2.ZERO, 20)
	_ok("dash_breaks", pots.broken and loose._bits.size() > 8, "bits=%d" % loose._bits.size())
	await _wait(3)
	_ok("not_drawn_broken", not loose._slot.has(pots))
	var turnip: Object = _one("market", "turnip")
	for fell: float in [1.2, 3.4]:
		_fresh("market")
		loose.landed(turnip.pos + Vector3(0.4, -turnip.low(), 0), fell, 0.0)
		_ok("small_hop_spares" if fell < 2.0 else "drop_breaks", turnip.broken == (fell > 2.0), "fell=%.1f" % fell)
	_fresh("market")
	var lantern: Object = _one("market", "lantern")
	_ok("arrow_in_the_air", not play.struck(lantern.pos + Vector3(0, 3, 0), Vector3(0, 0, -1)) and not lantern.broken)
	_ok("arrow_breaks", play.struck(lantern.pos, Vector3(0, 0, -1)) and lantern.broken)
	var barrel: Object = _one("market", "barrel")
	_ok("arrow_moves_barrel", play.struck(barrel.pos, Vector3(1, 0, 0)) and barrel.awake and barrel.v.x > 2.0 and not barrel.broken)
	_step(Vector2.ZERO, 600, func() -> bool: return not loose._busy)
	_ok("barrel_lies", absf(barrel.axis.y) < 0.1 and not barrel.awake, "axis_y=%.2f far=%.1f" % [barrel.axis.y, barrel.pos.distance_to(barrel.home)])
	_fresh("market")
	var ba := _flat(barrel.home)
	_stand(ba + Vector2(-4.4, 0), ba)
	_step(Vector2(0, -1), 60, func() -> bool: return barrel.awake)
	_step(Vector2.ZERO, 40)
	_ok("run_topples_barrel", absf(barrel.axis.y) < 0.1 and barrel.pos.x > barrel.home.x + 1.0, "far=%.1f" % barrel.pos.distance_to(barrel.home))
	# Garlic in the bits, and no farm.
	var gold := int(Run.data.gold)
	for i in 400:
		loose._find()
	_ok("no_garlic_farm", int(Run.data.gold) - gold > 0 and int(loose.store().got) == loose.DAY_MOST and int(Run.data.gold) - gold <= loose.DAY_MOST, "garlic=%d" % (int(Run.data.gold) - gold))
	# Back in place, whole, when the hero has been gone.
	await _to(Vector2(6, -84))
	_ok("gone_not_live", not loose.live.has("market"))
	await _to(Vector2(6, -1))
	_ok("put_back", not lantern.broken and barrel.pos == barrel.home and loose._slot.has(lantern))


## First to three against the hen.
func _goal() -> void:
	await _to(Vector2(5, 38))
	var gold := int(Run.data.gold)
	var ball: Object = loose.ball
	for want: String in ["hen", "you", "you"]:
		var before := int(loose.store().get("won", 0))
		var lost := int(loose.store().get("lost", 0))
		for go in 60:
			await _try(want == "you")
			if int(loose.store().get("lost" if want == "hen" else "won", 0)) > (lost if want == "hen" else before):
				break  # she wins some of the others too
		if want == "hen":
			_ok("hen_wins", int(loose.store().get("lost", 0)) == lost + 1 and int(loose.store().get("won", 0)) == before and int(Run.data.gold) == gold, "goals_and_saves=%d" % loose.shots)
		else:
			_ok("you_win" if before == 0 else "no_second_prize", int(loose.store().get("won", 0)) == before + 1 and int(Run.data.gold) - gold == loose.PRIZE, "gold=+%d" % (int(Run.data.gold) - gold))
	# Wide: nobody's.
	var had: int = loose.shots
	_stand(loose.SPOT - Vector2(0, 7), loose.SPOT)
	_fresh("green")
	loose._back = -1.0
	_step(Vector2.ZERO, 30)
	_stand(loose.SPOT - Vector2(4.6, 6.0).normalized() * 7.0, loose.SPOT)
	_step(Vector2(0, -1), 300, func() -> bool: return ball.awake)
	_step(Vector2.ZERO, 200, func() -> bool: return loose._back > 0.0)
	_ok("wide", loose.shots == had and loose._back > 0.0, "ball=%s v=%s" % [ball.pos, ball.v])
	_step(Vector2.ZERO, 300, func() -> bool: return loose._back < 0.0 and not ball.awake)
	_ok("ball_comes_back", _flat(ball.pos).distance_to(loose.SPOT) < 1.0, "off=%.2f" % _flat(ball.pos).distance_to(loose.SPOT))
	# The post stands.
	_ok("post_stops", ow.terrain._blocked(Vector3(loose.GOAL.x + loose.GOAL_HALF + 0.35, 0, loose.GOAL.y)) and not ow.terrain._blocked(Vector3(loose.GOAL.x, 0, loose.GOAL.y)))
	await _wait(20)
	var there: Array = ow.ents.filter(func(e: Dictionary) -> bool: return e.id == "loose_hen")
	_ok("hen_talks", there.size() == 1)
	if there.size() == 1:
		(there[0].use as Callable).call()
	_ok("save_keeps_it", Run.data.loose is Dictionary and int(Run.data.loose.won) == 2)


## One kick from a run up: at a corner she is not near, or walked gently at her.
func _try(good: bool) -> void:
	_stand(loose.SPOT - Vector2(0, 7), loose.SPOT)  # not where the ball is put down
	loose.ball.put_back()
	loose._back = -1.0
	loose._shot = false
	_step(Vector2.ZERO, 30)
	var corner: float = loose.GOAL.x + (1.9 if loose.hen_x < loose.GOAL.x else -1.9) if good else loose.hen_x
	var dir: Vector2 = (Vector2(corner, loose.GOAL.y) - loose.SPOT).normalized()
	_stand(loose.SPOT - dir * (7.5 if good else 3.0), loose.SPOT)
	var had: int = loose.shots
	_step(Vector2(0, -1 if good else -0.75), 400, func() -> bool: return loose.ball.awake)
	_step(Vector2.ZERO if good else Vector2(0, -0.75), 260, func() -> bool: return loose.shots > had or loose._back > 0.0)
	if "--play-only=kicks" in OS.get_cmdline_user_args():
		print("KICK good=%s hen=%.1f ball=%.1f,%.1f v=%s shots=%d you=%d hen=%d back=%.1f awake=%s" % [good, loose.hen_x, loose.ball.pos.x, loose.ball.pos.z, loose.ball.v, loose.shots, loose.you, loose.hen, loose._back, loose.ball.awake])
	await bots._ar_frame()


## The land: skittles, walls, slopes and water.
func _rolling() -> void:
	await _to(Land.PROVE + Vector2(-10, -6))
	var straw: Object = _one("prove", "straw")
	var head := _flat(_one("prove", "barrel").home)
	straw.pos = Vector3(head.x + 5.0, straw.pos.y, head.y)
	_stand(head + Vector2(12.0, 0), head)
	_step(Vector2(0, -1), 300, func() -> bool: return straw.awake)
	_step(Vector2.ZERO, 900, func() -> bool: return not loose._busy)
	_ok("skittles", loose._down >= 2 and not loose._busy, "down=%d busy=%s" % [loose._down, loose._busy])
	# Against the wall of the house at the market's end, hard: it comes back and is never in the wall.
	await _to(Vector2(8, -6))
	var ball: Object = _one("market", "bucket")
	ball.pos = Vector3(9.0, ball.home.y, -4.0)
	loose.wake(ball)
	ball.v = Vector3(16.0, 2.0, 0.0)
	var back := 0.0
	var inside := 0
	for i in 200:
		_step(Vector2.ZERO, 1)
		back = minf(back, ball.v.x)
		inside += int(ow.terrain._blocked(Vector3(ball.pos.x, 0, ball.pos.z), 0.0, ball.pos.y - ball.low(), true))
	_ok("off_the_wall", back < -1.0 and inside == 0, "back=%.1f inside=%d x=%.1f" % [back, inside, ball.pos.x])
	# The river's bank by Harry's: a barrel set going rolls down it, goes in, floats and drifts off.
	await _to(Vector2(68, -12))
	var barrel: Object = _one("harry", "barrel", 1)
	loose.wake(barrel)
	loose._topple(barrel, Vector3(1, 0, 0))
	barrel.v = Vector3(5.0, 0, 0)
	_step(Vector2.ZERO, 900, func() -> bool: return barrel.wet)
	var in_at: Vector3 = barrel.pos
	_step(Vector2.ZERO, 360)
	_ok("floats_and_drifts", barrel.wet and barrel.pos.y > Land.WATER_Y - 0.1 and barrel.pos.y < Land.WATER_Y + 0.45 and barrel.pos.distance_to(in_at) > 2.0, "y=%.2f drift=%.1f in=%s now=%s wet=%s" % [barrel.pos.y, barrel.pos.distance_to(in_at), in_at, barrel.pos, barrel.wet])
	# On under the Delf road's bridge, not up onto it. How long that takes hangs on where it went in: half a minute at most.
	var peak := [barrel.pos.y]
	_step(Vector2.ZERO, 1800, func() -> bool:
		peak[0] = maxf(peak[0], barrel.pos.y)
		return barrel.pos.z > 1.0)
	_ok("under_the_bridge", barrel.wet and barrel.pos.z > 1.0 and peak[0] < Land.WATER_Y + 0.45, "at=%s highest=%.2f in=%s" % [barrel.pos, peak[0], in_at])
	# Down a hill: let go with no push where the ground is steep, it ends lower.
	await _to(Land.NABS[0][0] + Vector2(12, 0))
	if not loose.all.has("green"):
		loose._make("green")
		loose._strike_goal()
	var temari: Object = loose.ball  # far from its own cluster: moved by hand
	temari.put_back()
	var top: Vector2 = Land.NABS[0][0] + Vector2(10, 0)
	temari.pos = Vector3(top.x, Land.walk_height(top.x, top.y) + 0.3, top.y)
	loose.wake(temari)
	var y0: float = temari.pos.y
	for i in 240:
		loose.t += DT
		loose._move(temari, DT)
	_ok("rolls_downhill", temari.pos.y < y0 - 3.0, "from=%.1f to=%.1f" % [y0, temari.pos.y])
	# What a dozen awake at once cost.
	await _to(Vector2(24, -64))
	for a: Object in loose.all.prove:
		loose.wake(a)
		a.v = Vector3(6, 3, 0).rotated(Vector3.UP, randf() * TAU)
	var spent := Time.get_ticks_usec()
	for i in 60:
		loose.frame(DT)
	_ok("awake_cost", true, "us_a_frame=%d awake=%d" % [(Time.get_ticks_usec() - spent) / 60, loose.all.prove.size()])


## A foe of the robot's own: its land has them away.
func _thrall(at: Vector3) -> Dictionary:
	var e := {"type": "foe", "kind": "wild", "id": "bowl_foe", "wild": "thrall", "pos": at, "home": at, "node": null, "biome": "meadow", "label": "Thrall"}
	ow._chunks[ow.terrain._chunk_of(at)].ents.append(e)
	ow._collect_ents()
	e.node = FighterVisual.add_foe(ow, e.wild, EnemyDef.make_wild(e.wild).look)
	e.node.position = at
	return e


## A barrel run into takes a foe's legs, and the fight then opens with it off balance; a slow barrel does nothing. The last
## part: it ends in a fight.
func _bowling() -> void:
	await _to(Land.PROVE + Vector2(-4, -6))
	var head := _flat(_one("prove", "barrel").home)
	var stood := Vector3(head.x + 3.5, 0, head.y)
	stood.y = Land.walk_height(stood.x, stood.z)
	var e := _thrall(stood)
	var at := head + Vector2(3.5, 0)
	var barrel: Object = _one("prove", "barrel")
	_one("prove", "straw").pos.z += 6.0  # out of the run-up
	for speed: float in [3.0, 0.0]:
		barrel.put_back()
		barrel.pos = Vector3(at.x + 4.5, Land.walk_height(at.x + 4.5, at.y) + barrel.low(), at.y)
		e.pos = Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
		e.node.position = e.pos
		var had: int = loose.bowled
		_stand(at + Vector2(12.0, 0), at)
		if speed > 0.0:
			barrel.pos.x = at.x + 1.4
			loose.wake(barrel)
			barrel.v = Vector3(-speed, 0, 0)
			_step(Vector2.ZERO, 90)
			_ok("slow_does_nothing", loose.bowled == had and not e.has("reel"), "bowled=%d" % loose.bowled)
			continue
		_step(Vector2(0, -1), 300, func() -> bool: return loose.bowled > had)
		_ok("bowled", loose.bowled == had + 1 and float(e.get("reel", 0.0)) > ow._t and _flat(ow.hero_pos).distance_to(at) > 2.5, "from=%.1f v=%s" % [_flat(ow.hero_pos).distance_to(at), barrel.v])
		_step(Vector2.ZERO, 60)
		_ok("knocked_back", e.pos.x < at.x - 0.6 and not ow.terrain._blocked(e.pos), "by=%.1f" % (at.x - e.pos.x))
		_ok("once_only", loose.bowled == had + 1)
	_ok("dazed", loose._dazed.has(e))
	var until: float = e.reel
	e.reel = ow._t
	loose.frame(DT)
	_ok("comes_round", loose._dazed.is_empty() and until > ow._t)
	e.reel = ow._t + 60.0  # this robot's clock runs ahead of the land's
	ow.duels._start_duel(e)
	for i in 900:
		await ow.get_tree().process_frame
		if ow.duel != null and ow.duel.e_posture > 0.0:
			break
	var d: Node = ow.duel
	_ok("fight_opens_reeling", d != null and absf(d.e_posture / d.def.break_max - float(d.Tune.BOWL.share)) < 0.08 and not e.has("reel"), "share=%.2f" % (d.e_posture / d.def.break_max if d != null else -1.0))


## Every one stands on dry free ground, off the roads, clear of people and of what can be used.
func _places() -> void:
	var count := 0
	for name: String in loose.CLUSTERS:
		await _to(loose.CLUSTERS[name][0])
		await _wait(20)
		var bad := []
		for a: Object in loose.all[name]:
			count += 1
			var p: Vector3 = a.home
			var why := ""
			if ow.terrain._blocked(Vector3(p.x, 0, p.z)):
				why = "blocked"
			elif Land.is_water(p.x, p.z):
				why = "water"
			elif Land.road_dist(p.x, p.z) < 2.2:
				why = "road"
			for q: Dictionary in Land.PLACES:
				if (q.pos as Vector2).distance_to(_flat(p)) < 1.7:
					why = str(q.id)
			for e: Dictionary in ow.ents:
				if e.type != "foe" and e.id != "loose_hen" and _flat(e.pos).distance_to(_flat(p)) < 1.3:
					why = str(e.id)
			if why != "":
				bad.append("%s %.1f,%.1f %s" % [a.kind, p.x, p.z, why])
		_ok("stand_" + name, bad.is_empty(), "; ".join(bad))
	_ok("how_many", count >= 40 and count <= 75, "things=%d" % count)


func _picture(i: int) -> void:
	var s: Array = LOOSE_PICS[i]
	var from: Vector3 = s[0]
	var to: Vector3 = s[1]
	await _go(s[2], deg_to_rad(s[3]))
	await _wait(20)
	_no_foes()
	loose._look = 0
	loose.frame(DT)
	match s[4]:
		"line":
			var x := 8.6
			var row: Array = []
			for kind: String in loose.KINDS:
				for l: Array in loose.live.values():
					for a: Object in l:
						if a.kind == kind and row.filter(func(b: Object) -> bool: return b.kind == kind).is_empty():
							row.append(a)
			for a: Object in row:
				a.pos = Vector3(x, Land.walk_height(x, 42.6) + a.low(), 42.6)
				x -= 1.1
			loose._lay_out()
	var who := _thrall(Vector3(12.6, Land.walk_height(12.6, -69.0), -69.0)) if s[4] == "bowl" else {}
	from.y += Land.walk_height(from.x, from.z)
	to.y += Land.walk_height(to.x, to.z)
	ow.hud.visible = false
	var t := 0.0
	while true:
		if t > (1.0 if s[4] == "pots" else 3.0):
			t = 0.0
			match s[4]:
				"stack":
					_fresh("green")
					var a: Object = _one("green", "straw", 2)
					loose.wake(a)
					a.v = Vector3(-7, 2, 0.6)
				"pots":
					_fresh("market")
					loose.smash(_one("market", "pots"), Vector3(5, 0, 1))
				"skittles":
					_fresh("prove")
					var b: Object = _one("prove", "straw")
					b.pos = Vector3(11.4, b.pos.y, -69.0)
					loose.wake(b)
					b.v = Vector3(-13, 0, 0)
				"bowl":
					_fresh("prove")
					var c: Object = _one("prove", "barrel")
					c.pos = Vector3(15.6, who.home.y + 0.4, -69.0)
					loose.wake(c)
					loose._topple(c, Vector3.LEFT)
					c.v = Vector3(-10, 0, 0)
					who.pos = who.home
					who.node.position = who.home
					who.node.rotation.y = -PI * 0.5
					who.node.play(&"idle")
					who.erase("bowled_at")
					_one("prove", "straw").pos.z += 6.0
		t += DT * 3.0
		ow.sky._day = 0.25
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		await bots._ar_frame()
