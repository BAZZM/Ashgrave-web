extends "res://scripts/nab_bot.gd"
## ---- Happenings (game/land/play_doings.gd, doing.gd; docs/DOINGS.md), loaded by delf_bot.gd: `--autoplay=gather --delf-test
## --play=doings --live=doings`. Each of the seven with the real movement code: let go by (and what is left of it), done wrong, done
## right, done right again, and what stands there after the save has been written and read. Then what each is of use for.
## Prints "PLAY <check> ok=..." and "PLAY done: N". `--play-only=fox` does one. `--play-shot=NAME` holds a picture (DOING_PICS).

## name: [which, what ("on", "on2", "0", "1", "2"), camera from the place (height over the ground), looking at, hero from the place, hour, what first]
const DOING_PICS := {
	"cart": ["cart", "on", Vector3(5.5, 2.6, 8.5), Vector3(-1, 1.0, 0), Vector2(2.4, 3.4), 0.25, ""],
	"cart_hold": ["cart", "on", Vector3(3.8, 2.0, 5.8), Vector3(-0.3, 0.9, 0), Vector2(0, 1.55), 0.25, "hold"],
	"cart0": ["cart", "0", Vector3(4, 2.4, 6), Vector3(0, 0.3, 0), Vector2(3, 3), 0.25, ""],
	"cart1": ["cart", "1", Vector3(4.5, 2.6, 8.0), Vector3(0, 1.1, 0), Vector2(2.6, 3.6), 0.3, ""],
	"cart2": ["cart", "2", Vector3(4.5, 2.7, 9.0), Vector3(0, 1.6, 0), Vector2(-3.4, 3.8), 0.6, ""],
	"boats": ["boats", "on", Vector3(-9.5, 4.6, 11.0), Vector3(0.5, -0.4, -4), Vector2(-2.25, -0.4), 0.62, "fleet"],
	"boats1": ["boats", "1", Vector3(-9.5, 4.6, 11.0), Vector3(0, 0, -3), Vector2(-6.9, -1.6), 0.6, ""],
	"boats2": ["boats", "2", Vector3(3.0, 3.6, 12.5), Vector3(-5.5, 0.8, 0), Vector2(-6, 0.5), 0.7, ""],
	"fire": ["fire", "on", Vector3(-1, 3.6, 9), Vector3(-12, 3.6, -6), Vector2(-4, 1), 0.6, ""],
	"fire_near": ["fire", "on", Vector3(37, 3.0, 137), Vector3(44, 3.0, 122), Vector2(41.5, 129.0), 0.6, "bucket"],
	"fire1": ["fire", "1", Vector3(3.5, 2.4, 7.5), Vector3(0, 1.4, 0), Vector2(-2.4, 2.6), 0.3, ""],
	"fire2": ["fire", "2", Vector3(5.5, 3.2, 14), Vector3(0, 4.2, 0), Vector2(-2.4, 3.6), 0.6, ""],
	"troupe": ["troupe", "on", Vector3(3, 3.4, 13), Vector3(1.5, 1.6, 0), Vector2(6.4, 7.0), 0.3, "lift"],
	"troupe1": ["troupe", "1", Vector3(2.5, 2.2, 7), Vector3(0, 1.5, 0), Vector2(-1.5, 4.2), 0.6, ""],
	"troupe2": ["troupe", "2", Vector3(3.5, 2.8, 9.5), Vector3(0, 2.2, 0), Vector2(-3.0, 4.6), 0.66, ""],
	"toll": ["toll", "on", Vector3(-3.5, 3.8, 13), Vector3(0, 0.5, 1), Vector2(0.2, 2.2), 0.25, "planks"],
	"toll0": ["toll", "0", Vector3(3, 2.2, 10), Vector3(0, 1.0, 5), Vector2(2, 7.4), 0.25, ""],
	"toll1": ["toll", "1", Vector3(8, 3.6, 11), Vector3(0, 0.8, 0), Vector2(0, 1.0), 0.3, ""],
	"toll2": ["toll", "2", Vector3(8, 3.6, 12), Vector3(0, 1.4, 1), Vector2(0, 2.0), 0.6, ""],
	"fox": ["fox", "on", Vector3(4, 2.6, 8), Vector3(-1, 0.7, -1), Vector2(1.6, 2.6), 0.6, ""],
	"fox_den": ["fox", "on", Vector3(-10, 2.4, -7.5), Vector3(-15, 0.6, -15), Vector2(-12.6, -11.8), 0.6, "prints"],
	"fox0": ["fox", "0", Vector3(3, 2.0, 5), Vector3(0, 0.6, 0), Vector2(1.8, 2.6), 0.3, ""],
	"fox1": ["fox", "1", Vector3(3, 2.0, 6), Vector3(0, 0.9, 0), Vector2(2.8, 1.2), 0.3, ""],
	"fox2": ["fox", "2", Vector3(4.5, 2.6, 9.5), Vector3(0, 1.7, 0), Vector2(3.4, 3.0), 0.6, ""],
	"parade": ["parade", "on", Vector3(2.4, 1.7, 6.5), Vector3(0, 0.6, 1.2), Vector2(3.4, 1.6), 0.75, ""],
	"parade_go": ["parade", "2", Vector3(-112, 2.2, 5.5), Vector3(-118, 0.8, -4), Vector2(-116.0, 0.4), 0.72, "march"],
	"parade2": ["parade", "2", Vector3(3.5, 2.4, 7), Vector3(0, 1.0, 0), Vector2(-2.0, 3.6), 0.75, ""],
	"rope": ["rope", "on", Vector3(5.5, 2.8, 8.0), Vector3(-0.3, 0.9, -1), Vector2(0, 2.4), 0.3, "tug"],
	"rope2": ["rope", "2", Vector3(-3.5, 3.0, 9.0), Vector3(1.5, 0.9, -1), Vector2(-0.5, 3.0), 0.6, ""],
	"cheese": ["cheese", "on", Vector3(4.0, 3.4, 14.0), Vector3(0, 0.7, 1), Vector2(0, 9.0), 0.3, ""],
	"cheese1": ["cheese", "1", Vector3(1.5, 2.6, 7.5), Vector3(1.3, 1.0, 0), Vector2(-1.5, 2.6), 0.3, ""],
	"cheese2": ["cheese", "2", Vector3(-2.5, 3.0, 11.0), Vector3(1.6, 2.2, 0), Vector2(-2.2, 3.0), 0.6, ""],
	"sky": ["troupe", "on", Vector3(22, 4, 60), Vector3(2, 9, 0), Vector2(20, 52), 0.25, ""],
	"sky_fire": ["fire", "on", Vector3(20, 4, 60), Vector3(-8, 9, 0), Vector2(18, 52), 0.25, ""],
}

var d: RefCounted
var n := 0


func _ok(name: String, good: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


func _frames(steps: int, stick := Vector2.ZERO, until := Callable()) -> bool:
	for i in steps:
		bots._ar_step(DT, stick)
		d.frame(DT)
		if i % 60 == 59:
			await bots._ar_frame()
		if until.is_valid() and until.call():
			return true
	return false


func _flat(a: Vector3) -> Vector2:
	return Vector2(a.x, a.z)


## The hero on foot to `p` (the land), at a run or as slow as `hard` says.
func _walk(p: Vector2, hard := 0.9, near := 0.4, most := 900, until := Callable()) -> bool:
	for i in most:
		var to := p - _flat(ow.hero_pos)
		if to.length() < near or until.is_valid() and until.call():
			return true
		ow.cam_yaw = atan2(-to.x, -to.y)
		bots._ar_step(DT, Vector2(0, -minf(hard, 0.3 + to.length() * 0.3)))
		d.frame(DT)
		if i % 60 == 59:
			await bots._ar_frame()
	return false


func _put(p: Vector2, to := Vector2.INF) -> void:
	var v := (to - p).normalized() if to != Vector2.INF else Vector2(0, 1)
	bots._ar_put(Vector3(p.x, 0, p.y), atan2(-v.x, -v.y))
	ow.mover._refresh_stats(9.0)
	d.frame(0.001)


func _site() -> Node3D:
	return d.places.get(d.up)


func _l(id: String, p: Vector2) -> Vector2:
	var s: Array = d.SITES[id]
	return (s[0] as Vector2) + p.rotated(-deg_to_rad(s[1]))


## Begins `id` with the hero close by, and the place made.
func _begin(id: String, at := Vector2(0, 5)) -> Node3D:
	await _go(_l(id, at))
	_no_foes()
	d.begin(id)
	d._look = 0.0
	await _frames(30)
	_no_foes()
	return d.places.get(id)


func _only(id: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-only="):
			return id in a.trim_prefix("--play-only=").split(",")
	return true


func run() -> void:
	while ow.play == null or not ow.play.parts.has("doings"):
		await ow.get_tree().process_frame
	d = ow.play.parts.doings
	seed(44)
	Run.data.erase("doings")
	Run.data.tutorial_done = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			await _picture(a.trim_prefix("--play-shot="))
			return
	if _only("clock"):
		await _clock()
	for id: String in d.SITES:
		if _only(id):
			await _ground(id)
			await _ignored(id)
			for go in 2:
				var gold := int(Run.data.gold)
				await call("_do_" + id, go)
				_ok("%s_right%d" % [id, go + 1], d.stage(id) == go + 1 and d.up == "" and int(Run.data.gold) - gold >= 150, "stage=%d gold=+%d" % [d.stage(id), int(Run.data.gold) - gold])
				await _lasting(id, go + 1)
				await call("_use_" + id, go + 1)
	_ok("all_done", not _only("clock") or d.SITES.keys().all(func(id: String) -> bool: return not d.ready(id)))
	await ow.get_tree().create_timer(1.5, true, false, true).timeout
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


## Nothing for the first six minutes, nor before the lesson is over; then the nearest by a road the hero comes by, told once; the night's own only by night.
func _clock() -> void:
	await _go(Vector2(265, 57))
	d.wait = d.FIRST
	Run.data.tutorial_done = false
	d.frame(0.1)
	_ok("not_in_the_lesson", d.wait == d.FIRST)
	Run.data.tutorial_done = true
	for i in 3590:
		d.frame(0.1)
	_ok("six_minutes", d.up == "")
	for i in 30:
		d.frame(0.1)
	_ok("then_one", d.up == "cart" and not d.told and d.places.cart.what == "on", d.up)
	ow.sky._day = 0.25
	_ok("night_only", not d.ready("parade"))
	ow.sky._day = 0.75
	_ok("by_night", d.ready("parade"))
	d.up = ""
	d.wait = 99.0
	d.frame(0.3)
	_ok("gone_with_it", d.places.is_empty() and d.ents.is_empty())
	Run.data.erase("doings")


## The place stands on dry, free ground off the road, and can be walked up to.
func _ground(id: String) -> void:
	var by := _by(id)
	await _go(by)
	var at: Vector2 = d.SITES[id][0]
	var bad := ""
	if not ow.mover.is_free(Vector3(by.x, 0, by.y)):
		bad += " shut"
	if d.SITES[id][2] > 0.0 and (Land.road_dist(at.x, at.y) < 6.0 or Land.is_water(at.x, at.y)):
		bad += " road_or_water"
	for e: Dictionary in ow.ents:
		if _flat(e.pos).distance_to(at) < 3.0 and not str(e.id).begins_with("doing_"):
			bad += " " + str(e.id)
	_ok(id + "_ground", bad == "", bad)


## Where a hero stands before it: the boats have the river there.
func _by(id: String) -> Vector2:
	return _l(id, Vector2(-9.4, 4.5) if id == "boats" else Vector2(0, 7))


func _ignored(id: String) -> void:
	var was: int = Run.captions.size()
	await _begin(id)
	_ok(id + "_told", d.told and Run.captions.size() > was and d.places[id].full and d.places[id]._sign_n != null and not d.ents.is_empty(), str(Run.captions[-1]).left(40))
	d.ents[-1].use.call()
	d.age = d.PATIENCE + 1.0
	await _frames(3)
	var r: Dictionary = Run.data.doings[id]
	_ok(id + "_let_go", d.up == "" and int(r.stage) == 0 and int(r.n) == 1 and d.places[id].what == "0" and d.places[id].get_child_count() > 0 and not d.ready(id) and d.wait >= d.EVERY[0])
	r.last = 0
	ow.sky._day = 0.75
	_ok(id + "_comes_again", d.ready(id))


## The save is written and read, the place taken down and put up again.
func _lasting(id: String, stage: int) -> void:
	Run.data = JSON.parse_string(JSON.stringify(Run.data))
	await _go(Vector2(-20, -130))
	d.frame(0.3)
	var gone: bool = not d.places.has(id)
	await _go(_by(id))
	d._look = 0.0
	d.frame(0.01)
	var p: Node3D = d.places.get(id)
	_ok("%s_lasts%d" % [id, stage], gone and p != null and p.what == str(stage) and p.full and (id == "parade" or p.solids.size() > 0), "children=%d solids=%d" % [p.get_child_count(), p.solids.size()] if p != null else "")
	_ok("%s_walk%d" % [id, stage], not ow.terrain._blocked(Vector3(_by(id).x, 0, _by(id).y)))
	for e: Dictionary in d.ents:
		if e.verb in ["TALK"]:
			e.use.call()
			_ok("%s_says%d" % [id, stage], str(Run.captions[-1]).length() > 20)


func _press(verb: String) -> String:
	for e: Dictionary in d.ents:
		if e.verb == verb:
			Run.captions.clear()
			e.use.call()
			return str(Run.captions[-1]) if not Run.captions.is_empty() else ""
	return ""


# ---------------------------------------------------------------- each of them

func _do_cart(go: int) -> void:
	var p := await _begin("cart")
	await _walk(_l("cart", p.WHEEL), 0.9, 1.0)
	_ok("cart_wheel%d" % go, p.carry != null)
	await _walk(_l("cart", Vector2(0, 1.9)), 0.9, 0.3)
	_ok("cart_fitted%d" % go, p.step_n == 1 and p.carry == null)
	await _walk(_l("cart", Vector2(0, 1.55)), 0.5, 0.25)
	await _frames(120)
	var held: float = p.clock
	await _walk(_l("cart", Vector2(0, 5)), 0.9)
	_ok("cart_dropped%d" % go, held > 1.0 and p.clock == 0.0 and d.up == "cart", "held=%.1f" % held)
	await _walk(_l("cart", Vector2(0, 1.55)), 0.5, 0.25)
	await _frames(900, Vector2.ZERO, func() -> bool: return d.up == "")


func _use_cart(stage: int) -> void:
	Run.data.gold = int(Run.data.gold) + 100
	var gold := int(Run.data.gold)
	var mats := str(Run.data.mats)
	_press("BUY")
	_ok("cart_bag%d" % stage, int(Run.data.gold) == gold - 30 and str(Run.data.mats) != mats, str(Run.captions[-1]).left(60))
	_press("BUY")
	_ok("cart_one_a_day%d" % stage, int(Run.data.gold) == gold - 30)
	Run.data.doings.cart.day = 0


func _do_boats(go: int) -> void:
	var p := await _begin("boats", Vector2(-9, 3))
	# From the bank none can be had.
	await _frames(60 * 56, Vector2.ZERO, func() -> bool: return p.clock < -4.2)
	_ok("boats_missed%d" % go, p.step_n == 0 and d.up == "boats" and p.clock < 0.0)
	# The stones: over by jumps, and back for good.
	_put(_l("boats", Vector2(-6.4, 0.5)), _l("boats", Vector2(0, 0.5)))
	var over := 0
	for s: Vector2 in p.STONES:
		over += int(await _hop(_l("boats", s)))
	_ok("boats_stones%d" % go, over == p.STONES.size(), "on=%d at=%s" % [over, p.transform.affine_inverse() * ow.hero_pos])
	for k in 120 * 60:
		if d.up == "":
			break
		var best := -1
		var when := 1e9
		for i in p._rows.size():  # the next to come by
			var z: float = -19.0 + (p.clock - i * 3.4) * float(p.KNOTS[p.hard])
			if p._rows[i][1] == 0 and z < 0.8 and (0.8 - z) < when:
				when = 0.8 - z
				best = i
		if best >= 0:
			var x: float = p.DRIFTS[best]
			var near := 0
			for i in p.STONES.size():
				if absf(p.STONES[i].x - x) < absf(p.STONES[near].x - x):
					near = i
			var to := _l("boats", p.STONES[near])
			if _flat(ow.hero_pos).distance_to(to) > 0.8 and not ow.mover.airborne():
				var at := 0
				for i in p.STONES.size():
					if _flat(ow.hero_pos).distance_to(_l("boats", p.STONES[i])) < _flat(ow.hero_pos).distance_to(_l("boats", p.STONES[at])):
						at = i
				await _hop(_l("boats", p.STONES[at + signi(near - at)]) if near != at else to)
				continue
		bots._ar_step(DT, Vector2.ZERO)
		d.frame(DT)
		if k % 60 == 0:
			await bots._ar_frame()


## One jump to a stone.
func _hop(to: Vector2) -> bool:
	var v := to - _flat(ow.hero_pos)
	ow.hero_yaw = atan2(-v.x, -v.y)
	ow.cam_yaw = ow.hero_yaw
	if v.length() < 0.5:
		return true
	ow.mover.reset_motion()
	ow.mover.try_jump()
	for i in 120:
		v = to - _flat(ow.hero_pos)
		ow.cam_yaw = atan2(-v.x, -v.y)
		bots._ar_step(DT, Vector2(0, -1) if v.length() > 0.35 else Vector2.ZERO)
		d.frame(DT)
		if not ow.mover.airborne():
			break
	return v.length() < 1.0 and ow.hero_pos.y > -0.5


func _use_boats(stage: int) -> void:
	_put(_l("boats", Vector2(-6.4, 0.5)) if stage == 1 else _l("boats", Vector2(-10.2, 0.5)), _l("boats", Vector2(0, 0.5)))
	if stage == 2:
		await _walk(_l("boats", Vector2(-5.2, 0.5)), 0.7, 0.3)
		_ok("boats_jetty", absf(ow.hero_pos.y - 0.68) < 0.1, "y=%.2f" % ow.hero_pos.y)
	var p: Node3D = d.places.boats
	for s: Vector2 in p.STONES:
		await _hop(_l("boats", s))
	await _hop(_l("boats", Vector2(6.9, 0.5)))
	_ok("boats_over%d" % stage, ow.hero_pos.x > _l("boats", Vector2(6.2, 0)).x and ow.mover.is_free(ow.hero_pos), "x=%.1f" % ow.hero_pos.x)


func _do_fire(go: int) -> void:
	var p := await _begin("fire")
	var side := _flat(p._farm(Vector3(-8.6, 0, 1.6)))
	var lit: int = p.burning()
	_ok("fire_lit%d" % go, lit == (3 if go == 0 else 5), "lit=%d" % lit)
	_put(_flat(p._farm(Vector3(0, 0, 7.5))))
	await _frames(int(p.SPREAD[go] * 60) + 60)
	_ok("fire_spreads%d" % go, p.burning() > lit or go == 1, "lit=%d" % p.burning())
	# Spilt: by a jump.
	await _walk(side, 0.9)
	_ok("fire_dipped%d" % go, p.carry != null)
	ow.mover.try_jump()
	await _frames(60)
	_ok("fire_spilt%d" % go, p.carry == null or p.clock >= 0.0)
	for round_ in 16:
		if d.up == "":
			break
		if p.carry == null:
			for c in [Vector3(-6.6, 0, 5.4), Vector3(-8.6, 0, 1.6)]:
				await _walk(_flat(p._farm(c)), 0.9, 0.6, 900, func() -> bool: return p.carry != null)
		var best := -1
		for k in [0, 4, 1, 3, 2]:
			if best < 0 and p._rows[k][1]:
				best = k
		var way: Array = [[Vector3(-3.0, 0, 5.6)], [Vector3(2.6, 0, 5.6)], [Vector3(3.0, 0, 5.8), Vector3(6.0, 0, 2.4)], [Vector3(-6.4, 0, -4.4), Vector3(0.6, 0, -5.6)], [Vector3(-6.4, 0, 0), Vector3(-4.4, 0, -5.0)]][best]
		for c: Vector3 in way:
			await _walk(_flat(p._farm(c)), 0.9, 0.6, 600, func() -> bool: return d.up == "" or p.carry == null)
		if d.up != "" and best in [3, 4]:
			await _walk(_flat(p._farm(Vector3(-6.6, 0, -3.0))), 0.9, 0.8, 600)


func _use_fire(stage: int) -> void:
	d.up = ""
	Run.data.doings["fox"] = {"stage": 0, "n": 0, "last": 0}
	d.wait = 500.0
	var said := _press("RING")
	_ok("fire_rings%d" % stage, d.wait == 0.0 and said.contains("Try"), said)
	_ok("fire_once%d" % stage, not _press("RING").contains("Try"))
	Run.data.doings.erase("fox")
	Run.data.doings.fire.day = 0
	d.wait = 900.0
	d.up = ""


func _do_troupe(go: int) -> void:
	var p := await _begin("troupe")
	# Stood under, never jumped: nothing is had.
	await _walk(_l("troupe", p.CLOTHS[0]), 0.9, 1.0)
	await _frames(240)
	_ok("troupe_no_jump%d" % go, p.step_n == 0 and d.up == "troupe")
	for k in 40:
		if d.up == "":
			break
		for r: Array in p._rows:
			if r[3] == -2.0 or d.up == "":
				continue
			if r[3] >= 0.0:
				await _frames(60 * 5, Vector2.ZERO, func() -> bool: return r[3] < 0.0)
			var at := _l("troupe", r[1])
			await _walk(at + (_flat(ow.hero_pos) - at).normalized() * 4.5, 0.9, 0.5)
			# A run at it, and up as it rises.
			await _walk(at, 1.0, 1.7 if go == 1 else 0.6, 300)
			ow.mover.try_jump()
			await _frames(30, Vector2(0, -0.6), func() -> bool: return r[3] == -2.0)
			if r[3] != -2.0:
				ow.mover.try_jump()
			await _frames(70)


func _use_troupe(stage: int) -> void:
	ow.sky._day = 0.6
	_put(_l("troupe", Vector2(0, 4.9 if stage == 1 else 5.4)))
	var had := str(Run.data.skills)
	Run.captions.clear()
	await _frames(60 * 26)
	_ok("troupe_plays%d" % stage, Run.captions.any(func(c: Variant) -> bool: return str(c).begins_with("The end.")) and str(Run.data.skills) != had and d.places.troupe._parts.worm.visible, str(Run.captions).left(80))
	ow.sky._day = 0.3
	await _frames(3)
	_ok("troupe_by_day%d" % stage, not d.places.troupe._parts.worm.visible)
	Run.data.doings.troupe.day = 0


func _do_toll(go: int) -> void:
	var p := await _begin("toll", Vector2(0, 7))
	var pile := _l("toll", p.PILE)
	await _walk(pile, 0.9, 1.2)
	_ok("toll_plank%d" % go, p.carry != null)
	_put(_l("toll", Vector2(-4, 8.6)))
	ow.mover.try_jump()
	await _frames(60, Vector2(0, -0.3))
	_ok("toll_no_jump%d" % go, p.carry == null and p._rows.size() == (5 if go == 0 else 3))
	for k in 6:
		if d.up == "":
			break
		await _walk(pile, 0.9, 1.2)
		await _walk(_l("toll", Vector2(0, 6.4)), 0.9, 0.4)
		await _walk(_l("toll", Vector2(0, -4.0)), 0.7, 0.4, 500, func() -> bool: return p.carry == null or d.up == "")
		if d.up != "":
			await _walk(_l("toll", Vector2(0, 6.6)), 0.9, 0.4)


func _use_toll(stage: int) -> void:
	_put(_l("toll", Vector2(0, 7)), _l("toll", Vector2(0, 0)))
	await _walk(_l("toll", Vector2(0, -8)), 0.9, 0.5)
	var there := _flat(ow.hero_pos).distance_to(_l("toll", Vector2(0, -8)))
	await _walk(_l("toll", Vector2(0, 7)), 0.9, 0.5)
	_ok("toll_crossed%d" % stage, there < 0.6 and _flat(ow.hero_pos).distance_to(_l("toll", Vector2(0, 7))) < 0.6, "there=%.1f back=%s y=%.2f" % [there, d.places.toll.transform.affine_inverse() * ow.hero_pos, ow.hero_pos.y])
	var gold := int(Run.data.gold)
	_press("TAKE")
	_press("TAKE")
	_ok("toll_share%d" % stage, int(Run.data.gold) - gold == 25 * stage)
	Run.data.doings.toll.day = 0


func _do_fox(go: int) -> void:
	var p := await _begin("fox")
	# Run straight at it: it goes.
	var from := Vector2(0, 1.2).lerp(p.DENS[0], 0.25)
	await _walk(_l("fox", from), 0.9, 0.5)
	_ok("fox_prints%d" % go, p._rows.any(func(r: Array) -> bool: return r[0].visible))
	await _walk(_l("fox", p.DENS[0] * 0.55), 0.9, 0.5)
	p.clock = 0.0
	await _walk(_l("fox", p.DENS[0] * 0.55), 0.9, 0.5)
	var bolted := false
	for k in 300:
		var to := _l("fox", p.DENS[0]) - _flat(ow.hero_pos)
		ow.cam_yaw = atan2(-to.x, -to.y)
		bots._ar_step(DT, Vector2(0, -0.25 if to.length() < 9.0 else -0.9))
		d.frame(DT)
		if p.step_n != 0:
			bolted = true
			break
	_ok("fox_bolts%d" % go, bolted and p.carry == null)
	for k in 60 * 60:
		if p.carry != null:
			break
		var to := Vector2((p.transform * p._spot).x, (p.transform * p._spot).z) - _flat(ow.hero_pos)
		ow.cam_yaw = atan2(-to.x, -to.y)
		var at := fmod(p.clock, float(p.LOOKS[go][0]) + float(p.LOOKS[go][1]))
		bots._ar_step(DT, Vector2(0, -0.9) if to.length() > 10.5 or at > 0.4 and at < float(p.LOOKS[go][0]) - 0.25 else Vector2.ZERO)
		d.frame(DT)
		if k % 60 == 0:
			await bots._ar_frame()
	_ok("fox_touched%d" % go, p.carry != null)
	await _walk(_l("fox", Vector2(1.0, 2.0)), 0.75, 0.5, 1500, func() -> bool: return d.up == "")
	await _frames(300, Vector2.ZERO, func() -> bool: return d.up == "")


func _use_fox(stage: int) -> void:
	var mats := str(Run.data.mats)
	_press("LOOK")
	_ok("fox_gift%d" % stage, str(Run.data.mats) != mats, str(Run.captions[-1]).left(60))
	mats = str(Run.data.mats)
	_press("LOOK")
	_ok("fox_one_gift%d" % stage, str(Run.data.mats) == mats)
	Run.data.doings.fox.day = 0


func _do_parade(go: int) -> void:
	var p := await _begin("parade")
	var c := _l("parade", p.CANDLE)
	await _walk(c, 0.9, 1.1)
	_ok("parade_light%d" % go, p.carry != null)
	ow.mover.try_jump()
	await _frames(60)
	var out: bool = p.carry == null or p.clock < 1.0
	_ok("parade_out%d" % go, out)
	await _walk(c, 0.9, 1.1)
	await _frames(int((p.TAPER + 1.0) * 60), Vector2.ZERO, func() -> bool: return p.clock > p.TAPER - 2.0 * go - 0.5)
	_put(_l("parade", p.CANDLE * 0.6))
	await _frames(60)
	_ok("parade_burnt%d" % go, p.carry == null and d.up == "parade")
	await _walk(c, 0.9, 1.1)
	await _walk(_l("parade", Vector2(-0.9, 2.6)), 0.9, 0.5, 900, func() -> bool: return d.up == "")


func _use_parade(stage: int) -> void:
	ow.sky._day = 0.25
	var p: Node3D = d.places.parade
	await _frames(30)
	var by_day: int = p._rows.filter(func(r: Array) -> bool: return r[0].visible).size()
	ow.sky._day = 0.7
	p.clock = 24.0
	await _frames(5)
	ow.sky._day = 0.7
	var seen: int = p._rows.filter(func(r: Array) -> bool: return r[0].visible).size()
	_ok("parade_by_night%d" % stage, by_day == 0 and seen == p._rows.size(), "day=%d night=%d" % [by_day, seen])
	var gold := int(Run.data.gold)
	var at := Land.road_dist((p.transform * p._rows[0][0].position).x, (p.transform * p._rows[0][0].position).z)
	for k in 60 * 12:
		var w := _flat(p.transform * p._rows[0][0].position)
		var to := w + Vector2(0, 2.0) - _flat(ow.hero_pos)
		if k == 0:
			_put(w + Vector2(0, 2.0))
			continue
		ow.sky._day = 0.7
		ow.cam_yaw = atan2(-to.x, -to.y)
		bots._ar_step(DT, Vector2(0, -clampf(to.length(), 0.0, 0.5)))
		d.frame(DT)
		if k % 60 == 0:
			_no_foes()
			await bots._ar_frame()
	_ok("parade_walked_with%d" % stage, int(Run.data.gold) - gold == 30 * stage and at < 2.0, "gold=+%d road=%.1f" % [int(Run.data.gold) - gold, at])
	Run.data.doings.parade.day = 0
	p._wait = 0.0


# ---------------------------------------------------------------- pictures

func _picture(name: String) -> void:
	var s: Array = DOING_PICS[name]
	var id: String = s[0]
	var world: bool = s[2].length() > 90.0 or s[2].x > 30.0 and id == "fire"
	var hero: Vector2 = s[4] if world else _l(id, s[4])
	var from := Vector2(s[2].x, s[2].z)
	var to := Vector2(s[3].x, s[3].z)
	if not world:
		from = _l(id, from)
		to = _l(id, to)
	await _go(hero, atan2(-(to - hero).x, -(to - hero).y))
	_no_foes()
	ow.sky._day = s[5]
	if str(s[1]).begins_with("on"):
		d.begin(id)
	else:
		Run.data["doings"] = {id: {"stage": int(s[1]), "n": 1, "last": 0}}
	d._look = 0.0
	for i in 40:
		d.frame(DT)
	_no_foes()
	var p: Node3D = d.places[id]
	match s[6]:
		"hold":
			p.step_n = 1
			p._parts.wheel.transform = Transform3D(Basis.IDENTITY, p._on(1.5, 1.3) + Vector3(0, 0.5, 0))
		"fleet":
			p.clock = 12.0
			ow.mover._on = true
			ow.mover._feet = -0.18
			ow.hero_pos.y = -0.18
		"tug":
			p._hold()
			p.clock = 0.4
		"planks":
			for k in 2:
				p._plank(p._rows.pop_front())
		"bucket":
			p.carry = null
		"prints":
			p.clock = 0.0
			for r: Array in p._rows:
				r[0].visible = r[1] == 0
		"march":
			p.clock = 25.0
	var k := 0
	var base := 6.0 if id == "boats" else 0.0
	while true:
		k += 1
		if k == 30:
			print("PICTURE ready ", name)
		bots._ar_step(DT, Vector2.ZERO)  # or the hero would stay in mid stride
		ow.hud.visible = false
		ow.sky._day = s[5]
		if s[6] == "march":
			p.clock = minf(p.clock, 26.5)
		if s[6] == "lift" and p._rows[0][3] > 1.6:
			p._rows[0][3] = 1.6
		if s[6] == "prints":
			p.clock = minf(p.clock, 0.4)
		ow.mover._cam_done = true
		ow.cam.position = Vector3(from.x, maxf(Land.walk_height(from.x, from.y), 0.0) + s[2].y, from.y)
		ow.cam.look_at(Vector3(to.x, maxf(Land.walk_height(to.x, to.y), 0.0) + s[3].y, to.y))
		ow.cam.fov = 60.0
		await bots._ar_frame()


func _do_rope(go: int) -> void:
	var p := await _begin("rope", Vector2(0, 1.2))
	_press("TAKE HOLD")
	await _frames(20)
	# Stood still through the slack, then walking when it is tight: it goes.
	await _frames(300, Vector2.ZERO, func() -> bool: return p.clock > float(p.SLACK[p.hard]) + 0.6)
	await _walk(_l("rope", Vector2(0, 9)), 0.9, 0.4, 60, func() -> bool: return p.carry == null)
	_ok("rope_slipped%d" % go, p.carry == null and p.step_n == 0 and d.up == "rope")
	await _walk(_l("rope", Vector2(0, 1.2)), 0.9)
	_press("TAKE HOLD")
	await _walk(_l("rope", Vector2(0, 12)), 1.0, 0.4, 200, func() -> bool: return p.carry == null)
	_ok("rope_ran_off%d" % go, p.carry == null and p.step_n == 0 and d.up == "rope")
	await _walk(_l("rope", Vector2(0, 1.2)), 0.9)
	_press("TAKE HOLD")
	for k in 60 * 40:
		if d.up == "":
			break
		var cycle: float = float(p.SLACK[p.hard]) + p.TIGHT
		if fmod(p.clock, cycle) < float(p.SLACK[p.hard]) and p._spoke == 1:
			await _walk(_l("rope", Vector2(0, 14)), 0.5, 0.3, 90, func() -> bool: return d.up == "" or p._spoke == 2 or p.carry == null)
		bots._ar_step(DT, Vector2.ZERO)
		d.frame(DT)
		if k % 60 == 0:
			await bots._ar_frame()


func _use_rope(stage: int) -> void:
	var gold := int(Run.data.gold)
	_press("PULL")
	_press("PULL")
	_ok("rope_sock%d" % stage, int(Run.data.gold) == gold + 30 * stage, str(int(Run.data.gold) - gold))
	Run.data.doings.rope.day = 0


func _do_cheese(go: int) -> void:
	var p := await _begin("cheese", Vector2(0, 4))
	# Stood in its road, nobody stops it.
	await _walk(_l("cheese", Vector2(0, p.ROUND)), 0.9, 0.2)
	await _frames(60 * 20, Vector2.ZERO, func() -> bool: return p._spoke == 1)
	_ok("cheese_saw%d" % go, p._spoke == 1 and d.up == "cheese", "stops=%d" % int(p.step_n))
	for k in 30:
		if d.up == "":
			break
		await _walk(_l("cheese", Vector2(0, p.ROUND - 2.0)), 0.9, 0.3)
		var due := func() -> bool:
			var to: float = angle_difference(float(p._parts.a), PI * 0.5) * float(p._parts.way)
			return float(p._parts.cool) <= 0.0 and to > 0.0 and to * p.ROUND < 5.5
		await _frames(60 * 20, Vector2.ZERO, due)
		var n0: int = p.step_n
		await _walk(_l("cheese", Vector2(0, p.ROUND)), 1.0, 0.2, 60)
		await _frames(70, Vector2.ZERO, func() -> bool: return d.up == "" or p.step_n > n0)


func _use_cheese(stage: int) -> void:
	var had := int(Run.data.mats.get("meal_pie", 0))
	_press("TAKE")
	_press("TAKE")
	_ok("cheese_pie%d" % stage, int(Run.data.mats.get("meal_pie", 0)) == had + stage)
	Run.data.doings.cheese.day = 0
