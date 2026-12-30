extends "res://scripts/delf_bot.gd"
## ---- The feel of the feet (overworld_hero.gd, game/land/play_feel.gd; docs/PLAYTHINGS.md), loaded by delf_bot.gd:
## `--play=feet`. Works on the Proving Ground's posts and decks. Prints "PLAY <check> ok=..." and "PLAY done: N";
## `--play-shot=0` holds a picture of a leap with its ring, `=1` a landing's dust.

var n := 0


func _play(name: String, ok: bool, kv := "") -> void:
	n += 1
	print("PLAY %s ok=%s %s" % [name, ok, kv])


## Steps with the stick held at `s` until `done`, or 4 s. Returns the highest the feet were over the ground level.
func _fly(s: float, done: Callable) -> float:
	var top := -99.0
	var t := 0.0
	while t < 4.0 and not done.call():
		bots._ar_step(DT, Vector2(0, -s))
		top = maxf(top, (ow.mover._air_y if ow.mover.airborne() else ow.mover._feet) - base)
		t += DT
	return top


func _down() -> bool:
	return not ow.mover.airborne()


func run() -> void:
	middle = Land.PROVE
	base = Land.PROVE_Y
	bots._ar_put(_at(Vector2(-6, 15)))
	await bots._ar_ready(_at(Vector2(-6, 15)))
	for k in 1200:
		if ow.play != null:
			break
		await bots._ar_frame()
	for e in ow.ents.duplicate():
		if e.type == "foe":
			ow.ents.erase(e)
	var m = ow.mover
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-shot="):
			await _pic(int(a.trim_prefix("--play-shot=")))
			return
	# Off the deck (3.6 up) and a jump 0.1 s later: made, and higher than the deck. 0.2 s later: the second jump instead.
	for late: float in [0.08, 0.2]:
		_put(Vector2(9.4, 8.6), 3.6, Vector2(0, 1))
		_fly(0.7, m.airborne)
		var t := 0.0
		while t < late:
			bots._ar_step(DT, Vector2(0, -0.7))
			t += DT
		var was: int = m.air_jump_count
		m.press_jump()
		var top := _fly(0.7, _down)
		if late < 0.1:
			_play("just_off_the_edge", m.air_jump_count == was and top > 4.4, "top=%.2f" % top)
		else:
			_play("too_late_is_the_second", m.air_jump_count == was + 1, "top=%.2f" % top)
	# Pressed just before landing, with the second jump spent: it goes on landing. Pressed long before: it does not.
	for early: float in [0.1, 0.4]:
		_put(Vector2(-6, 16), 0.0, Vector2(0, 1))
		m.press_jump()
		m.press_jump()
		var jumps: int = m.jump_count
		while m.airborne() and not (m._vy < 0.0 and m._air_y - ow.walk_y(ow.hero_pos.x, ow.hero_pos.z) < -m._vy * early):
			bots._ar_step(DT, Vector2.ZERO)
		m.press_jump()
		for i in 40:
			bots._ar_step(DT, Vector2.ZERO)
		_play("pressed_early_%d" % int(early * 100), (m.jump_count > jumps) == (early < 0.15), "jumps=%d" % (m.jump_count - jumps))
	# Space tapped, let go at once, by the keyboard's own way in: the jump is as high as the robots' exact one, and so is a
	# second tap in the air.
	for twice: bool in [false, true]:
		var tops: Array = []
		for tapped: bool in [false, true]:
			_put(Vector2(-6, 16), 0.0, Vector2(0, 1))
			for n in 2 if twice else 1:
				if tapped:
					for down: bool in [true, false]:
						var k := InputEventKey.new()
						k.keycode = KEY_SPACE
						k.physical_keycode = KEY_SPACE
						k.pressed = down
						Input.parse_input_event(k)
						Input.flush_buffered_events()
				else:
					m.try_jump()
				if n == 0:
					for i in 8:
						bots._ar_step(DT, Vector2.ZERO)
			tops.append(_fly(0.0, _down))
		_play("tapped_twice" if twice else "tapped", tops[1] > 1.0 and absf(tops[1] - tops[0]) < 0.02, "robot=%.2f tap=%.2f" % tops)
	# From standing (1.2 up) at the second posts, 2.0 high: hauled up. At the deck, 3.6: not.
	_put(Vector2(-12.0, 9.8), 0.0, Vector2(0, -1))
	var hauls: int = m.haul_count
	m.press_jump()
	_fly(0.8, _down)
	_play("hauled_up", m.haul_count == hauls + 1 and absf(m._feet - base - 2.0) < 0.1 and m.on_top() and not ow.terrain._blocked(ow.hero_pos, 0.0, m._feet), "feet=%.2f" % (m._feet - base))
	_put(Vector2(-4.0, 9.8), 0.0, Vector2(0, -1))
	hauls = m.haul_count
	m.press_jump()
	_fly(0.8, _down)
	_play("too_high", m.haul_count == hauls and not m.on_top(), "feet=%.2f" % (m._feet - base))
	# A stick let go does not haul: one may drop past an edge.
	_put(Vector2(-12.0, 9.4), 0.0, Vector2(0, -1))
	m.press_jump()
	_fly(0.0, _down)
	_play("no_stick_no_haul", m.haul_count == hauls and not m.on_top())
	# Down from the tree's deck (8.6) at a run: a roll, and the speed is kept. Dropped standing: stopped, no roll.
	for run_: bool in [true, false]:
		_put(Vector2(-0.5, -7.0) if run_ else Vector2(-0.95, -7.0), 8.6, Vector2(-1, 0))
		var rolls: int = m.roll_count
		ow.play.parts.feel.bits = []
		if run_:
			m._spd = 9.0
			_fly(1.0, m.airborne)
			_fly(1.0, _down)
		else:
			_fly(0.3, m.airborne)
			_fly(0.0, _down)
		if run_:
			_play("rolls", m.roll_count == rolls + 1 and m.speed() > 6.0, "speed=%.1f" % m.speed())
			_play("dust", ow.play.parts.feel.bits.size() >= 5, "bits=%d" % ow.play.parts.feel.bits.size())
		else:
			_play("stands_heavy", m.roll_count == rolls and m.speed() < 2.0, "speed=%.1f" % m.speed())
	# The ring lies on what is below: the deck, then the ground.
	_put(Vector2(2.5, -7.0), 8.6, Vector2(-1, 0))
	m.launch(9.0)
	for i in 12:
		bots._ar_step(DT, Vector2.ZERO)
	ow.play.parts.feel.frame(DT)
	var r: MeshInstance3D = ow.play.parts.feel.ring
	_play("ring_on_the_deck", r != null and r.visible and absf(r.position.y - base - 8.66) < 0.05, "y=%.2f" % (r.position.y - base if r != null else -1.0))
	_fly(0.0, _down)
	ow.play.parts.feel.frame(DT)
	_play("ring_goes", not r.visible)
	# The second jump: a new hero has none until the scroll is read, and an older save, with no such key, has it.
	_play("old_save_knows", m.knows_second())
	var bots_were = ow.bots
	Run.data["feet"] = {"second": 0}
	Run.data.skills["agility"] = 0
	ow.bots = null
	_play("new_hero_does_not", not m.knows_second() and not m.air_jump_ready())
	Run.data.skills["agility"] = Craft.xp_for(m.SECOND_AGILITY)
	_play("agility_teaches_it", m.knows_second())
	Run.data.skills["agility"] = 0
	ow.bots = bots_were
	var s: Vector3 = (load("res://scripts/overworld_prove.gd") as GDScript).SCROLL
	_put(Vector2(s.x - 0.8, s.z + 1.0), s.y, Vector2(1, -1))
	bots._ar_step(DT, Vector2.ZERO, true)
	ow._collect_ents()
	ow.interaction._check_surroundings(DT)
	var near: String = ow.near.get("id", "")
	if near == "second_step":
		_play("scroll_prompt", ow.prompt() == "READ", ow.prompt())
		ow.bots = null  # (a robot knows it already)
		ow.interact()
		ow.bots = bots_were
	else:
		_play("scroll_prompt", false, "near=%s" % near)
	_play("scroll_teaches_it", int(Run.data.feet.second) == 1)
	print("PLAY done: %d" % n)
	ow.get_tree().quit()


func _pic(i: int) -> void:
	var m = ow.mover
	_put(Vector2(2.5, -5.6) if i == 0 else Vector2(-6, 14), 8.6 if i == 0 else 0.0, Vector2(0, -1) if i == 0 else Vector2(0, 1))
	ow.hero.play(&"jump" if i == 0 else &"land")
	print("PLAY picture")
	var feel: RefCounted = ow.play.parts.feel
	var at: Vector3 = ow.hero_pos
	for k in 6000:  # held at that moment, as real time runs on
		ow.hero_pos = at
		ow.hero.position = at
		if i == 0:
			m._air = true
			m._on = false
			m._vy = 0.0
			m._air_y = base + 8.6 + 2.4
			ow.hero_pos.y = m._air_y
			ow.hero.position.y = m._air_y
			feel.frame(DT)
		else:
			feel.bits = []
			feel.landed(at, 7.0, 0.0)
			for j in 10:
				feel.frame(DT)
		ow.cam.position = ow.hero_pos + (Vector3(4.5, 1.6, 5.0) if i == 0 else Vector3(3.5, 2.2, 4.5))
		ow.cam.look_at(ow.hero_pos + Vector3(0, -0.4 if i == 0 else 0.6, 0))
		m._cam_done = true
		await bots._ar_frame()
