extends Node

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")

const DIRS := {"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP}

var d: Duel
var _bot_decided := false
var _heavy_set := false
var _slam_set := false
var _press_at := 0.0
## `--botmiss=<0..1>` (tools/midgame.js): that share of the foe's wind-ups the bot ignores, parry or dodge, as a person misses some.
var _miss := -1.0
## `--botpace=<seconds>`: the least time between two of its cuts, as a hand has one (without it, as fast as the blade allows).
var _pace := 0.0
var _cut_at := -9.0
var _miss_in := false
var _miss_last := 0.0
var _miss_skip := false
var _side_guard := false

## Golden Shots (tools/shots.js): `--golden=duel-mid` / `duel-hud` play a fixed fresh-save duel at a
## slowed pace (fine time steps on a slow machine), then stop time at the same moment of the
## enemy's first attack and print "GOLDEN ready <name>". duel-mid hides the HUD, duel-hud shows it
## with the bars part way down.
var golden := ""
var _gname := ""
var _g_set := false
var _mash_at := 0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	if Run.args_ask(["--acts="]):
		_mount_acts.call_deferred()


## A boss's own trick (docs/BOSS_ACTS.md) in a duel with no land round it: its pack is fetched here, since nothing else asks.
func _mount_acts() -> void:
	while not ResourceLoader.exists("res://scripts/boss_acts.gd"):
		(load("res://scripts/overworld_terrain.gd") as GDScript).call(&"east")
		await d.get_tree().create_timer(0.2).timeout
	if d.started:
		d._boss_acts()


## Presses in a clash at `rate` a second by the clock, not one every few frames: a headless browser draws about eight
## frames a second, and a bot that pressed every other frame lost clashes a player's hand wins (duel-lock missed).
## With no window (tools/group_sim.js) the fight runs many times faster than the clock, so there it goes by the fight's.
func _mash(rate: float) -> void:
	var now := roundi(d.stats.time * 1000.0) if DisplayServer.get_name() == "headless" else Time.get_ticks_msec()
	var gap := int(1000.0 / rate)
	_mash_at = maxi(_mash_at, now - 400)
	while _mash_at <= now and d.lock >= 0.0:
		_mash_at += gap
		d.input_lock_push()


func _pvp_bot() -> void:
	var clash_test := Run.args_ask(["--clash"])
	if d.lock >= 0.0:
		# A clash: mash, the decider faster than the other.
		_mash(12.0 if d.pvp_net._cl_decider else 8.0)
		return
	if Time.get_ticks_msec() < d.pvp_exec_until and d.pvp_net._pvp_cool <= 0.0 and d.p_state == Duel.PState.READY:
		# The other player's posture is broken: execute, whatever the turn.
		d.pvp_net._pvp_attack(d.pick(["L", "R", "D", "U"]))
	elif d.pvp_turn == "attack" and d.pvp_net._pvp_cool <= 0.0 and d.pvp_left > 0 and d.p_state == Duel.PState.READY and d.e_state != Duel.EState.WINDUP:
		# Test aid (pvp-clash): overheads only, so a perfect parry binds the blades.
		d.pvp_net._pvp_attack("D" if clash_test else d.pick(["L", "R", "D", "U"]))
	elif clash_test and d.e_state == Duel.EState.WINDUP and d.p_state == Duel.PState.READY and not _bot_decided and d.e_timer <= d.window() * 0.6:
		# Lands the parry inside the perfect window, as the solo "perfect" bot does (frames are slow headless).
		_bot_decided = true
		d.e_timer = minf(d.e_timer, d.perfect_window() * 0.5)
		d.input_swipe(Vector2(0, -1))
	elif d.e_state == Duel.EState.WINDUP and d.e_timer <= d.window() * 0.6 and d.p_state == Duel.PState.READY and not _bot_decided:
		_bot_decided = true
		if randf() < 0.45 and d.cur_attack.dir != AttackDef.Dir.THRUST:
			d.input_swipe([Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)][d.cur_attack.dir])
	if d.e_state != Duel.EState.WINDUP:
		_bot_decided = false


func golden_begin(shot_name: String) -> void:
	golden = shot_name
	_gname = shot_name
	Run.no_save = true
	Run.title_seen = true
	Run.data = Run.defaults()
	Run.data.tutorial_done = true
	Run.encounter = {"id": "test", "wild": "thrall"}
	d._base_time = 0.5
	seed(7)


func _golden_tick() -> void:
	if not d.started or d.cinematic > 0.0:
		return
	if not _g_set:
		_g_set = true
		if golden == "duel-hud":
			d.p_hp = d.player_max_hp * 0.7
			d.shield = d.shield_max * 0.8
			d.e_hp = d.def.max_hp * 0.55
			d.e_posture = 30.0
	if d.e_state == Duel.EState.WINDUP and d.e_timer <= d.windup_total * 0.4:
		d.hud.visible = _gname == "duel-hud"
		Engine.time_scale = 0.0
		golden = ""
		for i in 8:
			await RenderingServer.frame_post_draw
		print("GOLDEN ready ", _gname)


## The camera fit's tour (tools/check.js `duel-fit`; `--fit-tour=abbess,king,guardian3`, with `--autoplay=idle`): the
## fight is held and each foe is faced in turn (a land or quest foe's id, "jamsheed", or a tower kind and tier). Once it
## is dressed and the camera has settled, "FITCHECK" says where the real camera draws its head and feet and the panel's
## bottom, and the fit waits `--fit-hold=SECONDS` for a picture. The last foe stays; a resized window is checked again.
var _fit_hold := 0.3
## `--fit-close=a,b`: these foes in the closer shots too (a camera punch, the blade lock, the push-in, the finisher).
var _fit_close := PackedStringArray()


func fit_tour(list: String) -> void:
	Run.title_seen = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fit-close="):
			_fit_close = a.trim_prefix("--fit-close=").split(",", false)
		if a.begins_with("--fit-hold="):
			_fit_hold = a.trim_prefix("--fit-hold=").to_float()
	_fit_run(list.split(",", false))


func _fit_wait(seconds: float) -> void:
	await d.get_tree().create_timer(seconds, true, false, true).timeout


func _fit_run(keys: PackedStringArray) -> void:
	while d == null or not d.is_inside_tree() or not d.started:
		await (Engine.get_main_loop() as SceneTree).process_frame
	d._hold_until = Time.get_ticks_msec() + 3600000
	for i in keys.size():
		var key := keys[i]
		# The first key names the foe the duel started with (--wild=), so its own way in is checked too.
		if i > 0:
			_fit_face(key)
		var mj: Variant = d.enemy.get(&"_mj")
		while mj != null and is_instance_valid(mj) and not mj.get(&"_taken"):
			await _fit_wait(0.1)
		await _fit_wait(2.0)
		_fit_say(key)
		await _fit_wait(_fit_hold)
		if key in _fit_close:
			await _fit_close_shots(key)
	print("FITTOUR done")
	var size := d.get_viewport().get_visible_rect().size
	while d.get_viewport().get_visible_rect().size == size:
		await _fit_wait(0.2)
	await _fit_wait(3.0)
	_fit_say(keys[keys.size() - 1])
	print("FITTOUR resized")


## The shots are the duel's own calls, so what is checked is what a fight draws.
func _fit_close_shots(key: String) -> void:
	d.fx._punch(float(Tune.B1.perfect_fov))
	_fit_say(key, "punch")
	await _fit_wait(0.8)
	d._lock_start(false)
	await _fit_wait(1.0)
	_fit_say(key, "lock")
	await _fit_wait(_fit_hold)
	d.lock = -1.0
	d.e_state = Duel.EState.IDLE
	d.open_reason = ""
	d.fx._push_in()
	await _fit_wait(1.0)
	_fit_say(key, "push")
	await _fit_wait(_fit_hold)
	d.fx._finisher_cam()
	await _fit_wait(1.0)
	_fit_say(key, "execute")
	await _fit_wait(_fit_hold)
	d.cinematic = 1.0
	d.fx._finisher_cam()
	await _fit_wait(1.0)
	_fit_say(key, "finisher")
	await _fit_wait(_fit_hold)
	d.cinematic = 0.0
	d.fx._cam_release(0.1)
	await _fit_wait(0.8)


func _fit_face(key: String) -> void:
	var tower := key.rstrip("12345")
	var def: EnemyDef
	var enc := {"id": "test"}
	if tower in ["guardian", "elite", "lesser"]:
		var tier := int(key.trim_prefix(tower))
		def = EnemyDef.make_encounter(tower, tier, 0)
		enc["kind"] = tower
		Run.data.floor = tier
		key = FighterVisual.tower_key(tower, tier)
	else:
		def = EnemyDef.make_wild(key)
		enc["wild"] = key
	var old := d.enemy
	var node := FighterVisual.add_foe(d, key, def.look)
	d.stage._face({"node": node, "def": def, "enc": enc}, 0.0)
	old.queue_free()


func _fit_say(key: String, shot := "home") -> void:
	if _fit_hold > 1.0 and shot != "home" and shot != "punch":
		print("FITVIEW foe=%s shot=%s" % [key, shot])
	var h := d.get_viewport().get_visible_rect().size.y
	var foot := d.to_global(d.DuelFit.feet(d))
	var top := d.cam.unproject_position(foot + Vector3(0.0, d.foe_height, 0.0)).y
	print("FITCHECK foe=%s shot=%s top_px=%d panel_px=%d feet_px=%d screen_px=%d cam_tall=%.3f height=%.2f" % [key, shot,
		roundi(top), roundi(h * 0.1 if d.cinematic >= 0.5 else Hud.panel_bottom()), roundi(d.cam.unproject_position(foot).y), roundi(h), d.cam_tall, d.foe_height])


## Effects on show (fx.gd; tools/fx_shots.js): `--fxshow=cut` (or heavy, hurt, parry, perfect, break, slam,
## death, bolt, frost, ward, hush, loot) holds the fight after its opening and plays the effect again 1.5 s after each stop;
## play n stops time FXSTEP * (n - 1) s into the effect and prints "FXSHOW hold <n>": tools/fx_shots.js takes a strip.
const Fx := preload("res://scripts/fx.gd")
const FXSTEP := 0.05
var fxshow := ""
var _fx_next := 0
var _fx_n := 0


func fxshow_begin(what: String) -> void:
	golden_begin("")
	golden = ""
	fxshow = what
	d._base_time = 1.0


func _fxshow_tick() -> void:
	if not d.started or d.cinematic > 0.0 or d.e_state == Duel.EState.INTRO:
		return
	var now := Time.get_ticks_msec()
	d._hold_until = now + 60000
	if now < _fx_next:
		return
	_fx_next = now + 600000
	_fx_n += 1
	d.hud.visible = false
	Fx.clear()
	d.fx._restore_time()
	d._base_time = 0.05
	Engine.time_scale = 0.05
	var foe := d.enemy.get_clash_point()
	var hero := d.player.get_clash_point()
	# Frame n stops time FXSTEP * (n - 1) seconds of game time after the effect starts and prints "FXSHOW hold n".
	var n := _fx_n
	var step: float = {"death": 0.14, "frost": 0.08, "ward": 0.08, "loot": 0.2, "slam": 0.07}.get(fxshow, FXSTEP)
	d.get_tree().create_timer(step * float(n - 1) + 0.001).timeout.connect(func():
		Engine.time_scale = 0.0
		_fx_next = Time.get_ticks_msec() + 1500
		print("FXSHOW hold ", n))
	print("FXSHOW go ", _fx_n)
	match fxshow:
		"cut", "heavy":
			var v := Vector2(1, -0.35) if _fx_n % 2 == 1 else Vector2(-1, -0.2)
			d.player.play(&"slash", 1 if v.x > 0 else -1, 0.1)
			d.enemy.play(&"hit", 1, 0.12)
			d.fx.cel_cut(foe, v, fxshow == "heavy")
		"hurt":
			d.enemy.play(&"slash", 1, 0.1)
			d.player.play(&"hit", 1, 0.15)
			d.fx.cel_cut(hero, Vector2(-1, 0.25), false, true)
		"parry", "perfect":
			d.player.play(&"parry", 1)
			Fx.parry(d, hero.lerp(foe, 0.6), fxshow == "perfect")
			if fxshow == "perfect":
				Fx.shockwave(d, d.fx.cel_feet(d.player).lerp(d.fx.cel_feet(d.enemy), 0.6), 1.6)
		"break":
			Fx.shockwave(d, d.fx.cel_feet(d.enemy), 2.2)
			Fx.land_dust(d, d.fx.cel_feet(d.enemy), 0.8)
		"slam":
			var at: Vector3 = d.fx.cel_feet(d.enemy).lerp(d.fx.cel_feet(d.player), 0.5)
			Fx.slam_warning(d, at, 1.6, 0.21)
			d.get_tree().create_timer(0.21).timeout.connect(func(): Fx.slam_impact(d, at, 1.6))
		"death":
			d.fx.cel_cut(foe, Vector2(1, -0.3), true)
			d.get_tree().create_timer(0.05).timeout.connect(func(): Fx.death_ash(d, d.fx.cel_feet(d.enemy)))
		"bolt":
			Fx.ember_bolt(d, hero + Vector3(0, 0.2, 0), foe)
		"frost":
			Fx.frost_bind(d, d.fx.cel_feet(d.enemy), 0.4)
		"ward":
			Fx.ward(d, d.fx.cel_feet(d.player), true)
			d.get_tree().create_timer(0.3).timeout.connect(func(): Fx.ward(d, d.fx.cel_feet(d.player), false))
		"hush":
			Fx.hush(d, d.fx.cel_feet(d.enemy), 2.2)
		"loot":
			if _fx_n == 1:
				var base: Vector3 = d.fx.cel_feet(d.enemy) + Vector3(0.6, 0, 0.9)
				var i := 0
				for r in ["common", "uncommon", "rare", "legendary"]:
					Fx.loot_beam(d, base + Vector3(0.9 * i, 0, -0.5 * i), r)
					i += 1


func _take_shot_if_due() -> void:
	if fxshow != "":
		_fxshow_tick()
		return
	if golden != "":
		_golden_tick()
		return
	if d._shot_path == "":
		return
	if d._shot_when in ["tell", "panel", "riposte"] or d._shot_when.begins_with("grade"):
		_read_shot()
		return
	var due := false
	match d._shot_when:
		"title": due = d._t > 1.0
		"open": due = d.e_state == Duel.EState.OPEN and d.hit_combo >= 2
		"result": due = (d.result == "win" or d.result == "lose") and d.hud._result_age > 1.6
		_: due = d.e_state == Duel.EState.WINDUP and d.e_timer <= 0.6
	if d._shot_when == "open" and d.e_state == Duel.EState.WINDUP and d.e_timer < 0.15:
		d.input_swipe([Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2.ZERO][d.cur_attack.dir])
	if d._shot_when == "open" and d.e_state == Duel.EState.OPEN:
		d.input_swipe(Vector2([-1, 1][d.hit_combo % 2], 0))
	if d._shot_when == "result" and d.result == "":
		d._damage_enemy(9999.0)
		if d.e_state == Duel.EState.FINISHER:
			d._finish()
	if due:
		var path := d._shot_path
		d._shot_path = ""
		if "--g3empty" in OS.get_cmdline_user_args():
			# Lane G3 (tools/g3_shots.js): freeze, say "G3SHOT full" for the picture, wait for the page to ask, hide both fighters
			# (and so their shadows) and say "G3SHOT empty": the same frame without them, to measure the ground behind them.
			Engine.time_scale = 0.0
			d.hud.visible = "--g3hud" in OS.get_cmdline_user_args()  # debug (lane B1): keep the HUD in the frozen frame
			for i in 3:
				await RenderingServer.frame_post_draw
			print("G3SHOT full")
			var guard := 0
			while guard < 6000 and OS.has_feature("web") and int(JavaScriptBridge.eval("window.__g3_hide ? 1 : 0", true)) == 0:
				guard += 1
				await RenderingServer.frame_post_draw
			d.player.visible = false
			for f in d.foes:
				f.node.visible = false
			for i in 4:
				await RenderingServer.frame_post_draw
			print("G3SHOT empty")
			return
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		d.get_viewport().get_texture().get_image().save_png(path)
		d.get_tree().quit()


## Pictures of the readable parry (7 Dec): `--shot=x --shot-when=tell|panel|riposte` against a plain attack. tell: the
## arrow just after the window opens; panel: a perfect parry's red panel, held; riposte: the counter arrow after it.
## Prints DUELSHOT <when> and freezes the duel, for the page to take the picture.
func _read_shot() -> void:
	var w := d._shot_when
	if "--calm" in OS.get_cmdline_user_args():
		Run.data["calm"] = true
	if w.begins_with("grade"):
		# The ghost of the perfect swipe (duel_read.gd `grade`), pinned: grade-early (before the window), grade-good (in
		# it, off line, short of perfect), grade-wrong (the wrong way) and grade-none (hit with no swipe).
		var need := d.parry_need() if d.cur_attack != null else ""
		if d.grade.has("ms") and (_bot_decided or d.grade.kind == "none") and w != "grade-none" or (w == "grade-none" and d.grade.get("kind", "") == "none"):
			# Swipes wait for their tick (duel.gd `_late`): pin the grade once it is there.
			d.grade.pin = true
			_freeze_for_shot(w)
		elif _bot_decided or w == "grade-none" or d.e_state != Duel.EState.WINDUP or need == "" or d.cur_attack.feint or d.p_state != Duel.PState.READY:
			pass
		elif w == "grade-early" and d.e_timer <= d.window() * 1.45 and d.e_timer > d.window():
			_bot_decided = true
			d.input_swipe((DIRS[need] as Vector2).rotated(-0.2) * 100.0)
		elif w == "grade-good" and d.e_timer <= d.window() * 0.9:
			_bot_decided = true
			d.e_timer = maxf(d.e_timer, d.perfect_window() * 1.6)
			d.input_swipe((DIRS[need] as Vector2).rotated(0.3) * 100.0)
		elif w == "grade-wrong" and d.e_timer <= d.window() * 0.8:
			_bot_decided = true
			d.input_swipe(-(DIRS[need] as Vector2) * 100.0)
		return
	if d.e_state == Duel.EState.WINDUP and (d.cur_attack.dir != AttackDef.Dir.THRUST or d.shot() != "") and not d.cur_attack.feint:
		if w == "tell" and d.e_timer <= d.window() * 0.92:
			_freeze_for_shot(w)
		elif w != "tell" and d.e_timer <= d.window() and d.p_state == Duel.PState.READY:
			d.e_timer = minf(d.e_timer, d.perfect_window() * 0.5)
			d.input_swipe((Vector2(0, -1) if d.shot() != "" else [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)][d.cur_attack.dir]) * 100.0)
			if w == "panel" and d.panel != null and d.panel.on:
				d.panel._token += 1  # keep it up
				_freeze_for_shot(w)
	elif w == "riposte" and d.riposte != "" and (d.panel == null or not d.panel.on) and d.e_state == Duel.EState.OPEN:
		_freeze_for_shot(w)


func _freeze_for_shot(w: String) -> void:
	d._shot_path = ""
	d._hold_until = Time.get_ticks_msec() + 60000
	d.fx._restore_time()
	Engine.time_scale = 0.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	print("DUELSHOT " + w)


## Test aid for looking at a moment in screenshots: `--hold=exec,fin,stun,push` stops the
## game's logic for 5 s of real time when the posture bar fills, when the killing blow
## lands and (push) freezes everything just after the deciding swipe. Prints DUELHOLD <what>.
func _hold_check() -> void:
	if d._hold_for.is_empty():
		return
	var now := Time.get_ticks_msec()
	if "exec" in d._hold_for and d.e_state == Duel.EState.OPEN and d.open_reason == "posture":
		d._hold_for.remove_at(d._hold_for.find("exec"))
		d._hold_until = now + 9000
		print("DUELHOLD exec")
	elif "fin" in d._hold_for and d.e_state == Duel.EState.FINISHER:
		d._hold_for.remove_at(d._hold_for.find("fin"))
		d._hold_until = now + 9000
		print("DUELHOLD fin")
	elif "push" in d._hold_for and d.e_state == Duel.EState.DEAD:
		d._hold_for.remove_at(d._hold_for.find("push"))
		d.get_tree().create_timer(0.7, true, false, true).timeout.connect(func():
			d.fx._restore_time()
			Engine.time_scale = 0.0
			print("DUELHOLD push"))


## Called at the moment something happens that a test may want to look at.
func hold_now(what: String) -> void:
	if what in d._hold_for:
		d._hold_for.remove_at(d._hold_for.find(what))
		d._hold_until = Time.get_ticks_msec() + 9000
		print("DUELHOLD ", what)


## How close to the blow the bot dodges: under tick combat (docs/TICK_COMBAT.md) never less than one tick.
func _soon() -> float:
	return maxf(0.12, Tick.TICK) if Tick.on else maxf(0.12, _frame(0.3))


## A little more than one frame of fight time, `most` at most. The bot acts once a frame, so a blow less than a frame
## away is its last chance at it: a headless browser can take a quarter of a second over a frame of a fight on the land,
## and a bot that waited for the last 0.12 s was struck in the frame that skipped them (bosses missed).
func _frame(most: float) -> float:
	return minf(d.get_process_delta_time() * 1.3, most)


## `--botswitch=<seconds>`: in a group fight, turn to the first flank this often.
var _switch_every := 0.0
var _switch_at := 0.0
var _beat_id := -1
var _beat_skip := false
## `--botheal=<0..1>`: the share of the healers' chants the bot goes to break (0.6 without it): with the sidearm when it
## has a shot, else by turning on the healer. `--botseal=<0..1>`: the share of the seals it fails to cut (0).
## `--botforget`: it swipes at blows from a side Bind has sealed, as a player who forgets (the swipe is refused).
var _heal_share := 0.6
var _seal_share := 0.0
var _forget := false
## `--botspend`: once mired it dodges at nothing, so that a dodge is missing which must not come back.
var _spend := false
## `--revive=<i>`: foe i of the party stands up again once, the first time it has fallen (duel_group.gd `revive`).
var _revive := -1
## The chant already thought about (its length left when last seen), and whether to break it.
var _chant_left := 0.0
var _chant_go := false


## A group fight (duel_group.gd): answer the soonest beat when it is a flank's, as a player reads it. True: nothing else
## this step (answered, or waiting with the blade free); false: the mark is the one to deal with.
func _group_bot() -> bool:
	if _switch_every > 0.0 and d.stats.time - _switch_at >= _switch_every and not d.others.is_empty():
		_switch_at = d.stats.time
		d.switch_target(0)
	_break_chant()
	if _spend and d.p_state == Duel.PState.READY and d.dodge_charges >= d.dodge_max and d.group.statuses().any(func(s): return s.id == "mire"):
		d.input_dodge(1)
		return true
	if _revive >= 0 and d.group.revive(_revive, 0.3):
		print("REVIVED %d" % _revive)
		_revive = -1
	var list: Array = d.group.beats().filter(func(b): return b.kind != "mend")
	if list.is_empty() or list[0].mark or d.group.frozen():
		return false
	var b: Dictionary = list[0]
	if b.id != _beat_id:
		_beat_id = b.id
		_beat_skip = (_miss > 0.0 and d.roll(0.0, 1.0) < _miss) or (b.kind == "hex" and _seal_share > 0.0 and d.roll(0.0, 1.0) < _seal_share)
	if _beat_skip:
		return false
	var dodge: bool = b.need == "" or d._bot == "dodge" or _sealed(b.need)
	# A frame's margin, as for the mark's blows: a long frame must not carry the bot past its last chance (_frame).
	var at: float = _soon() if dodge else (float(b.window) if d._bot == "perfect" else maxf(b.window * 0.6, 0.0 if Tick.on else _frame(b.window)))
	# The step's own time, not the smoothed one of the picture: a long frame plays several ticks.
	var left := float(b.row.beat.left)
	if left > at + 0.001:
		# Not yet; with it this near, no cut that would still be swinging when it comes.
		return d.e_state == Duel.EState.OPEN and left <= at + d.slash_lock
	if d.p_state != Duel.PState.READY:
		return true
	if dodge:
		d.input_dodge(1)
	else:
		if d._bot == "perfect":
			b.row.beat.left = Tick.q(minf(b.row.beat.left, b.perfect * 0.5))
		d.input_swipe({"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP, "D": Vector2.DOWN}[b.need])
	return true


## A parry the bot knows is sealed (Bind, or a room's ban): it dodges the blow instead.
func _sealed(need: String) -> bool:
	return d.group != null and need != "" and not _forget and d.group.banned(need)


## A healer chants (duel_roles.gd): decide once, and act when a person would have seen it.
func _break_chant() -> void:
	var m: Dictionary = d.group.mend()
	if m.is_empty():
		_chant_left = 0.0
		return
	if float(m.left) > _chant_left:
		_chant_go = d.roll(0.0, 1.0) < _heal_share
	_chant_left = float(m.left)
	if not _chant_go or _chant_left > float(m.total) * 0.7 or is_same(m.from, d.group.mark):
		return
	if d.shots > 0:
		if d.p_state == Duel.PState.READY:
			d.input_ranged()
		return
	for i in d.others.size():
		if is_same(d.others[i], m.from):
			d.switch_target(i)
			return


## A hall's robot (dungeon_bot.gd) misses that share of the side foes' blows too, one roll a blow; every other bot sees all.
func _side_seen(o: Dictionary) -> bool:
	if d._bot != "dungeon" or _miss <= 0.0:
		return true
	if float(o.tell) > float(o.get("bot_tell", 0.0)) + 0.05:
		o.bot_seen = randf() >= _miss
	o.bot_tell = o.tell
	return o.get("bot_seen", true)


## `--bothabit=parry|dodge|block|cut` (docs/FOE_READS.md): a player with one trick. parry: by the rhythm of the wind-up, blind to
## feints; dodge and block: every blow; cut: every cut from the left. The first three open with a left cut whatever is said.
var _habit := "-"
var _beat_at := -1.0
var _beat_of: AttackDef


## The blow winding up, answered by habit. False: as the plain robot would (a thrust cannot be parried).
func _by_habit() -> bool:
	match _habit:
		"block":
			if not d.blocking and d.e_timer <= 0.4:
				d.input_block(true)
			return true
		"dodge":
			if d.e_timer <= _soon() and d._feint_hold <= 0.0:
				d.input_dodge(1 if d.cur_attack.dir == AttackDef.Dir.LEFT else -1)
			return true
		"parry":
			if d.cur_attack.dir == AttackDef.Dir.THRUST and d.shot() == "":
				return false
			if _beat_of != d.cur_attack or d.stats.time > _beat_at + 2.0:
				_beat_of = d.cur_attack
				_beat_at = d.stats.time + d.e_timer - d.parry_window * 0.6
			if d.stats.time >= _beat_at:
				_beat_at = INF
				d.input_swipe(Vector2.UP if d.shot() != "" else [Vector2.LEFT, Vector2.RIGHT, Vector2.UP][d.cur_attack.dir])
			return true
	return false


func _tick_bot() -> void:
	if d.lock < 0.0:
		_press_at = d.stats.time
	if d._bot == "idle" or not d.pvp.is_empty():
		return
	if not _heavy_set and "--heavy" in OS.get_cmdline_user_args():
		# Test aid (duel-lock): the foe only swings heavy overheads, so a blade lock comes every time.
		_heavy_set = true
		d.def.combos = [[AttackDef.make(AttackDef.Dir.OVER, 1.2, 15.0, "h")]]
	if not _slam_set and "--slam" in OS.get_cmdline_user_args():
		# Test aid (duel-slam): the foe only leaps and slams, so the bot must dodge every blow.
		_slam_set = true
		d.def.combos = [[AttackDef.make(AttackDef.Dir.THRUST, 1.4, 15.0, "hs")]]
		d.def.enraged_combos = []
	if d.p_hp < d.player_max_hp * 0.4:
		d.input_potion()
	if d.mana >= 100.0:
		d.input_spell()
	# `--botshoot`: an arrow for whatever blow comes, not for a thrust alone (docs/RANGED.md, "In a duel").
	if d.shots > 0 and d.e_state == Duel.EState.WINDUP and (d.cur_attack.dir == AttackDef.Dir.THRUST or "--botshoot" in OS.get_cmdline_user_args()) and d.e_timer < 0.4:
		d.input_ranged()
	if _habit == "-":
		_habit = ""
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--bothabit="):
				_habit = arg.trim_prefix("--bothabit=")
	if d._bot == "block":
		if not d.blocking:
			d.input_block(true)
		return
	if d.super_meter >= 100.0:
		if "--botsore" in OS.get_cmdline_user_args():  # hurt as the surge is pressed, so that the staff's has something to heal
			d.p_hp = minf(d.p_hp, d.player_max_hp * 0.5)
		d.input_super()
	if _miss < 0.0:
		_miss = 0.0
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--botmiss="):
				_miss = float(arg.trim_prefix("--botmiss="))
			elif arg.begins_with("--botpace="):
				_pace = float(arg.trim_prefix("--botpace="))
			elif arg.begins_with("--botswitch="):
				_switch_every = float(arg.trim_prefix("--botswitch="))
			elif arg.begins_with("--botheal="):
				_heal_share = float(arg.trim_prefix("--botheal="))
			elif arg.begins_with("--botseal="):
				_seal_share = float(arg.trim_prefix("--botseal="))
			elif arg.begins_with("--revive="):
				_revive = int(arg.trim_prefix("--revive="))
			elif arg == "--botspend":
				_spend = true
			elif arg == "--botforget":
				_forget = true
	if d.group != null and _group_bot():
		return
	if _miss > 0.0:
		if d.e_state == Duel.EState.WINDUP:
			if not _miss_in or d.e_timer > _miss_last + 0.05:
				_miss_skip = d.roll(0.0, 1.0) < _miss  # the fight's own dice, so that a tick seed repeats the fight
			_miss_in = true
			_miss_last = d.e_timer
			if _miss_skip:
				return
		else:
			_miss_in = false
	if _habit != "" and d.e_state == Duel.EState.WINDUP and _by_habit():
		return
	if (d.law != null or _habit != "") and d.blocking and d.e_state != Duel.EState.WINDUP:
		d.input_block(false)
	match d.e_state:
		Duel.EState.WINDUP:
			var dd := d.cur_attack.dir
			if d.law != null and d.law.call(&"has", "no_dodge") and dd == AttackDef.Dir.THRUST and d.shot() == "":
				# A room with no dodge (duel_laws.gd): a thrust is blocked, and the guard dropped after it.
				if d.e_timer <= _soon() + 0.1 and d._feint_hold <= 0.0 and not d.blocking:
					d.input_block(true)
				return
			if d._bot == "perfect" and d.shot() != "" and not _sealed("U") and d.e_timer <= d.window() and d._feint_hold <= 0.0 and d.p_state == Duel.PState.READY:
				# Test bot: sends every shot back (a swipe up inside the perfect window).
				d.e_timer = minf(d.e_timer, d.perfect_window() * 0.5)
				d.input_swipe(Vector2(0, -1))
			elif d._bot == "dodge" or dd == AttackDef.Dir.THRUST or _sealed(d.parry_need()):
				if d.e_timer <= _soon() and d._feint_hold <= 0.0:
					d.input_dodge(1 if dd == AttackDef.Dir.LEFT else -1)
			elif d._bot == "perfect" and d.e_timer <= d.window() and d._feint_hold <= 0.0 and d.p_state == Duel.PState.READY:
				# Test bot: lands every parry inside the perfect window (the plain bot almost never does).
				d.e_timer = minf(d.e_timer, d.perfect_window() * 0.5)
				d.input_swipe([Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)][dd])
			elif d._bot != "perfect" and d.e_timer <= maxf(d.window() * 0.6, 0.0 if Tick.on else _frame(d.window())) and d._feint_hold <= 0.0 and d.p_state == Duel.PState.READY:
				d.input_swipe([Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)][dd])
		Duel.EState.OPEN, Duel.EState.FINISHER:
			# A clash: mash with presses (the tap/click/SPACE path), ten a second of the fight's time, so that a slow
			# machine's frames do not lose it.
			if d.lock >= 0.0:
				while _press_at <= d.stats.time and d.lock >= 0.0:
					_press_at += 0.1
					d.input_lock_push()
			elif d.p_state == Duel.PState.READY and d.stats.time - _cut_at >= _pace - 0.001:
				_cut_at = d.stats.time
				# Left, then right and left; it goes round a guard it has been told of, unless it is all habit.
				var right: bool = _habit != "cut" and (d.hit_combo % 2 == 1) != (_habit == "" and d.law != null and d.law.call(&"has", "guards_L") == true)
				d.input_swipe(Vector2(1 if right else -1, 0.2))
