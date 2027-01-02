extends "res://scripts/nab_bot.gd"
## ---- The Quiet Lot's hideouts (game/land/play_hidden.gd; docs/HIDDEN.md), loaded by delf_bot.gd: `--autoplay=gather --delf-test
## --play=hidden --live=hidden`. At each of the twelve the real hero first goes about it wrong, then right, walks in, reads the page,
## is paid once, walks out; then the table. Prints "PLAY <check> ok=..." and "PLAY done: N". `--play-only=meadow,cove` some of them.
## `--hidden-pic=<region|party>,<1: found>,<hour>,cx,cy,cz,lx,ly,lz[,hx,hz]` holds a picture, in the site's own metres, and says
## "HIDDEN ready"; several with "/" between, each with a name at its end, are saved as /tmp/<name>.png.

var hid: RefCounted
var said := 0


func _ok(name: String, good: bool, kv := "") -> void:
	said += 1
	print("PLAY %s ok=%s %s" % [name, good, kv])


func _w(x: float, z: float) -> Vector3:
	return hid.root.transform * Vector3(x, 0, z)


## The hero at a spot of the site, facing another.
func _stand(x: float, z: float, tx := 0.0, tz := 0.0) -> void:
	var p := _w(x, z)
	var d := _w(tx, tz) - p
	bots._ar_put(p, atan2(-d.x, -d.z))
	ow.mover._refresh_stats(9.0)
	_step(Vector2.ZERO, 3)


func _step(stick: Vector2, steps: int, until := Callable()) -> bool:
	for i in steps:
		bots._ar_step(DT, stick)
		hid.frame(DT)
		if until.is_valid() and until.call():
			return true
	return false


func _walk(x: float, z: float, how := 1.0, limit := 6.0) -> bool:
	for i in int(limit / DT):
		var d: Vector3 = _w(x, z) - ow.hero_pos
		if Vector2(d.x, d.z).length() < 0.35:
			return true
		ow.cam_yaw = atan2(-d.x, -d.z)
		_step(Vector2(0, -how), 1)
	return false


## Round (x, z), at r metres, for so many turns or until it is found.
func _round(x: float, z: float, r: float, turns: float, how := 1.0, limit := 30.0) -> void:
	var gone := 0.0
	var h: Vector3 = hid._h()
	var last := atan2(h.x - x, h.z - z)
	var used := 0.0
	while gone < turns * TAU and not hid.open and used < limit:
		var a := last + 0.45
		var d: Vector3 = _w(x + sin(a) * r, z + cos(a) * r) - ow.hero_pos
		ow.cam_yaw = atan2(-d.x, -d.z)
		_step(Vector2(0, -how), 1)
		used += DT
		h = hid._h()
		var now := atan2(h.x - x, h.z - z)
		gone += angle_difference(last, now)
		last = now


func _press(id: String) -> bool:
	for e: Dictionary in hid.ents:
		if e.id == id:
			(e.use as Callable).call()
			return true
	return false


func _heard(words: String) -> bool:
	return Run.captions.any(func(c: Variant) -> bool: return str(c).contains(words))


func _day(at: float) -> void:
	ow.sky._day = at


func _only(part: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-only="):
			return part in a.trim_prefix("--play-only=").split(",")
	return true


func _to(id: String) -> void:
	var c: Vector3 = hid.circle(id)
	await _go(Vector2(c.x, c.y))
	if hid.here != id:
		if hid.here != "":
			hid._down()
		hid._up(id)
	await _wait(8)
	_no_foes()
	Run.captions.clear()


func run() -> void:
	while ow.play == null or not ow.play.parts.has("hidden"):
		await ow.get_tree().process_frame
	hid = ow.play.parts.hidden
	seed(12)
	Run.data.erase("hidden")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hidden-pic="):
			var all := a.trim_prefix("--hidden-pic=").split("/")
			if all.size() == 1:
				await _picture(all[0].split(","))
			for p: String in all:  # a whole round of them in one go, each saved where its last field says
				var f := p.split(",")
				await _picture(f.slice(0, -1), "/tmp/" + f[-1] + ".png")
			print("HIDDEN ready")
			return
	_ok("old_save", hid.store()["in"].is_empty() and hid.store().read.is_empty() and not hid.all_read())
	_ok("one_in_each", hid.SITES.keys().all(func(id: String) -> bool: return Land.biome(hid.SITES[id][0].x, hid.SITES[id][0].y) == id) and hid.SITES.size() == 12)
	if _only("party"):
		await _to("party")
		var gold := int(Run.data.gold)
		_press("hidden_table")
		_ok("table_before", not hid.open and int(Run.data.gold) == gold and _heard("RESERVED"))
	for id: String in hid.SITES:
		if _only(id):
			await _site(id)
	if _only("party"):
		await _table()
	print("PLAY done: %d" % said)
	ow.get_tree().quit()


func _site(id: String) -> void:
	_day(0.25)
	await _to(id)
	_ok(id + "_there", hid.here == id and not hid.open and hid.ents.all(func(e: Dictionary) -> bool: return e.id != "hidden_den"))
	# Nothing the land has put there stands in the den or before it.
	var in_way := 0
	for c: Dictionary in ow._chunks.values():
		for o: Vector3 in c.obstacles:
			if (hid.root.transform.affine_inverse() * Vector3(o.x, 0, o.y) * Vector3(1, 0, 1)).length() < 6.0 + o.z:
				in_way += 1
	_ok(id + "_clear", in_way == 0, "in_way=%d" % in_way)
	var words: String = hid.WRONG[id]
	await call("_" + id, false)
	_ok(id + "_wrong", not hid.open and _heard(words.left(24)), "heard=%s" % str(Run.captions).left(60))
	Run.captions.clear()
	await call("_" + id, true)
	_ok(id + "_right", hid.open and id in Run.data.hidden["in"] and _heard(str(hid.SITES[id][4]).left(20)), "at=%s" % hid._h())
	_step(Vector2.ZERO, 70)
	# In at the front, to the chest, and out again.
	var s := -1.0 if id == "ruins" else 1.0
	if id == "strid":  # wherever it stopped
		var d: Vector3 = hid.n.boulder.basis * Vector3(0, 0, 1)
		_stand(d.x * 5.0, d.z * 5.0)
		_walk(d.x * 0.9, d.z * 0.9)
	elif id == "marsh":
		_step(Vector2.ZERO, 5)
		_walk(0.3, 0.9)
	elif id == "edge" or id == "ruins":
		_step(Vector2.ZERO, 5)
	else:
		_stand(2.2, 6.2)
		_walk(1.2, 2.8)
		_walk(0.3, 1.0)
	var near: float = hid._h().length()
	_step(Vector2.ZERO, 20)
	for i in 16:
		ow.play.frame(0.001)
	bots._ar_step(DT, Vector2.ZERO, true)
	_ok(id + "_in", near < 1.6 and ow.near.get("id", "") == "hidden_den", "at=%s near=%s" % [hid._h(), ow.near.get("id", "")])
	Run.captions.clear()
	var gold := int(Run.data.gold)
	hid.read()
	var k: int = Run.data.hidden.read.size()
	_ok(id + "_page", int(Run.data.gold) - gold == int(hid.SITES[id][2]) and _heard(hid.PAGES[k - 1]) and (_heard("On the back: '") or k == 12), "page=%d" % k)
	hid.read()
	_ok(id + "_paid_once", int(Run.data.gold) - gold == int(hid.SITES[id][2]) and Run.data.hidden.read.size() == k)
	_press("hidden_own")
	_ok(id + "_own", _heard(hid.OWN[id][2]) and hid.n.own != null and int(Run.data.gold) - gold == int(hid.SITES[id][2]))
	if id == "strid":
		var d: Vector3 = hid.n.boulder.basis * Vector3(0, 0, 1)
		_walk(d.x * 6.0, d.z * 6.0)
	elif id == "marsh":
		for p: Vector2 in [Vector2(0.4, 2.2), Vector2(0.4, 2.9), Vector2(-1.5, 3.7), Vector2(-1.5, 5.3), Vector2(1.4, 6.4), Vector2(1.4, 9.6)]:
			_walk(p.x, p.y, 0.6)
	elif id == "edge":
		_walk(-2.6, 2.6)
		_walk(-3.0, 7.0)
	elif id == "forest" or id == "ashlands" or id == "nab" or id == "brim":
		_walk(0.5, 3.2)
		_walk(2.5, 7.0)
	elif id == "cove":
		_walk(0.9, 3.2)
		_walk(0.9, 7.0)
	elif id == "moor":  # out past the end of the screen
		_walk(1.5, 1.7)
		_walk(3.3, 1.8)
		_walk(3.5, 6.0)
	else:
		_walk(0.5, 3.2 * s)
		_walk(0.5, 7.0 * s)
	for i in 600:
		if ow.mover.chunks_ready(ow.hero_pos):
			break
		await bots._ar_frame()  # a slow machine is still building the ground there
	_ok(id + "_out", hid._h().length() > 5.5 and ow.mover.is_free(ow.hero_pos), "at=%s" % hid._h())
	# Gone and come back to, out of the save as it is written.
	Run.data.hidden = JSON.parse_string(JSON.stringify(Run.data.hidden))
	hid._down()
	hid._up(id)
	_ok(id + "_kept", hid.open and hid.ents.any(func(e: Dictionary) -> bool: return e.id == "hidden_den" and e.verb == "READ"))


func _meadow(right: bool) -> void:
	var c: Vector3 = hid.SCARE
	_stand(c.x + 2.0, c.z, c.x + 2.0, c.z - 3.0)
	_round(c.x, c.z, 2.0, 4.0 if right else 1.4)
	if not right:
		_walk(c.x + 3.0, c.z + 7.0)


func _forest(right: bool) -> void:
	_stand(-1.8, 7.4) if not right else _stand(hid.LAP.x, hid.LAP.z)
	_step(Vector2.ZERO, 200)


func _marsh(right: bool) -> void:
	_stand(1.4, 9.3, 1.4, 8.0)
	if not right:
		_walk(0.0, 3.2, 0.8, 2.0)
		_step(Vector2.ZERO, 60)
		_ok("marsh_back_on_the_bank", hid._h().z > 7.0 and ow.mover.dunk_count > 0, "at=%s" % hid._h())
		_stand(0.0, 9.6, 0.0, 0.0)  # and over the top in one jump: no good either
		ow.mover._spd = 9.5
		hid._told = false
		_marsh_jump()
		return
	for p: Vector2 in [Vector2(1.4, 6.4), Vector2(-1.5, 5.3), Vector2(-1.5, 3.7), Vector2(0.4, 2.9), Vector2(0.4, 2.0)]:
		_walk(p.x, p.y, 0.6)


func _marsh_jump() -> void:
	_step(Vector2(0, -1), 20)
	ow.mover.try_jump()
	_step(Vector2(0, -1), 20)
	ow.mover.try_jump()
	_step(Vector2(0, -1), 90)


func _quarry(right: bool) -> void:
	_stand(0.5, 6.0)
	if not right:
		_walk(0.0, 0.0, 0.7, 2.0)
		return
	_stand(0.3, 5.2)
	ow.mover.try_dash()
	hid.dashed(ow.hero_pos, ow.mover._dash_dir)
	_step(Vector2.ZERO, 20)


func _ruins(right: bool) -> void:
	var x: float = hid.PANELS[2 if right else 0]
	_stand(x, 4.5, x, 0.0)
	_step(Vector2(0, -0.8), 150, func() -> bool: return hid.open)
	if right:
		_step(Vector2.ZERO, 40)
		_ok("ruins_through", hid._h().z < 1.4, "at=%s" % hid._h())
		_stand(2.15, 0.4, 2.15, 4.0)
		_step(Vector2(0, -0.8), 80, func() -> bool: return hid._h().z > 2.3)
		_ok("ruins_and_back", hid._h().z > 2.3, "at=%s" % hid._h())
		_stand(1.0, 0.0)


func _ashlands(right: bool) -> void:
	_stand(-3.8, 6.2)
	for k in 9:
		_press("hidden_lantern")
		if right:
			_step(Vector2.ZERO, 300, func() -> bool: return hid.turning <= 0.0 or absf(angle_difference(hid.n.lantern.get_parent().rotation.y, hid._lamp_at(0))) < 0.2)
			if hid.turning > 0.0:
				_press("hidden_lantern")
				return
		else:
			_step(Vector2.ZERO, 300, func() -> bool: return hid.turning <= 0.0)


func _moor(right: bool) -> void:
	_day(0.75 if right else 0.25)
	_step(Vector2.ZERO, 3)
	_stand(0.3, 5.5)
	_step(Vector2(0, -0.6), 200, func() -> bool: return hid.open)
	if not right:
		_ok("moor_solid_by_day", hid._h().z > 2.5, "z=%.1f" % hid._h().z)


func _strid(right: bool) -> void:
	_stand(0.0, 4.4, 4.0, 4.4)
	_step(Vector2.ZERO, 200)
	_round(0, 0, 4.4, 1.0 if not right else 6.0, 0.55 if not right else 1.0)


func _brim(right: bool) -> void:
	_stand(-4.0, 6.4)
	_press("hidden_bell")
	for k in 3:
		_step(Vector2.ZERO, int((0.8 if not right else 1.6 + 0.1 * k) / DT))
		_press("hidden_bell")
	_step(Vector2.ZERO, 120)


func _cove(right: bool) -> void:
	_stand(0.0, 9.5)
	if not right:
		_press("hidden_fox%d" % ((hid.pick + 1) % 5))
		_step(Vector2.ZERO, 10)
		_ok("cove_all_shut", range(5).all(func(k: int) -> bool: return not hid.n["eyes%d" % k].visible))
		_step(Vector2.ZERO, 200)
		return
	# As somebody watching would: the one whose eyes go.
	var who := -1
	for i in 300:
		_step(Vector2.ZERO, 1)
		for k in 5:
			if not hid.n["eyes%d" % k].visible:
				who = k
	_stand(-3.6 + 1.8 * who, 5.9, -3.6 + 1.8 * who, 0.0)
	_ok("cove_struck", ow.play.struck(hid.root.transform * (hid._g(-3.6 + 1.8 * who, 4.6) + Vector3(0, 1.2, 0)), Vector3.FORWARD))


func _edge(right: bool) -> void:
	_stand(0.0, 7.4, 0.0, 4.8)
	if not right:
		_walk(0.0, 4.8, 0.5, 1.0)
		_step(Vector2.ZERO, 200)
		return
	_step(Vector2(0, -0.7), 20)
	ow.mover.try_jump()
	var near := func() -> bool: return Vector2(hid._h().x, hid._h().z - 4.8).length() < 0.6
	_step(Vector2(0, -0.7), 90, func() -> bool: return hid.open or near.call() or not ow.mover.airborne())
	_step(Vector2.ZERO, 60, func() -> bool: return hid.open)
	if not hid.open:  # on the rim: a step further
		_walk(0.0, 4.8, 0.4, 1.0)


func _nab(right: bool) -> void:
	var c: Vector3 = hid.CROW
	_stand(c.x + 1.2, c.z + 1.0)
	_ok("nab_pole_is_no_crow" if not right else "nab_hit", ow.play.struck(hid.root.transform * (c + (Vector3.UP * 0.3 if right else Vector3.DOWN * 2.5)), Vector3.FORWARD) == right)
	_step(Vector2.ZERO, 120)


func _table() -> void:
	for id: String in hid.SITES:  # with --play-only some have not been read
		if not id in hid.store().read:
			hid.store().read.append(id)
	_ok("told", hid.all_read())
	await _to("party")
	_ok("table_after", hid.open and hid.n.has("lot9"))
	var gold := int(Run.data.gold)
	for i in 9:
		_press("hidden_table")
	_ok("rent", int(Run.data.gold) - gold == hid.RENT and int(Run.data.hidden.rent) == 1 and _heard("the bush"), "gold=+%d" % (int(Run.data.gold) - gold))
	_stand(0, 12)
	_step(Vector2.ZERO, 5)
	_stand(0, 6)
	_step(Vector2.ZERO, 10)
	_ok("shy", not hid.n.eyes3.visible)
	_step(Vector2.ZERO, 200, func() -> bool: return hid.n.eyes3.visible)
	_ok("and_then_not", hid.n.eyes3.visible)
	# A clan takes the ground a hideout is on: it goes, and comes back with the ground.
	Run.data.builds.append([0, hid.SITES.brim[0].x, hid.SITES.brim[0].y])
	hid._near()
	_ok("claimed_hidden", hid._held("brim") and not hid._held("cove"))
	Run.data.builds.pop_back()


func _picture(a: PackedStringArray, out := "") -> void:
	Run.data.erase("hidden")
	if int(a[1]) == 1:
		hid.store()["in"].append(a[0])
		if a[0] == "party":
			hid.store().read = hid.SITES.keys()
	_day(0.25)
	if hid.here != "":
		hid._down()
	await _to(a[0])
	var v := PackedFloat64Array()
	for i in range(3, a.size()):
		v.append(float(a[i]))
	var from: Vector3 = hid.root.transform * Vector3(v[0], v[1], v[2])
	var to: Vector3 = hid.root.transform * Vector3(v[3], v[4], v[5])
	if v.size() > 7:
		_stand(v[6], v[7])
	else:
		_stand(v[0], v[2] + 3.0)
	ow.hud.visible = false
	_day(float(a[2]))
	hid.frame(DT)
	ow.sky._apply_light(1.0)
	if out == "":
		print("HIDDEN ready")
	for i in (1 << 30 if out == "" else 8):
		if a[0] == "party":  # over their fright
			hid._was_near = true
			hid._shy = 0.0
			hid.frame(DT)
		_day(float(a[2]))
		_no_foes()
		ow.mover._cam_done = true
		ow.cam.position = from
		ow.cam.look_at(to)
		ow.cam.fov = 62.0
		if out == "" or i < 7:
			await bots._ar_frame()
	await RenderingServer.frame_post_draw
	ow.get_viewport().get_texture().get_image().save_png(out)
