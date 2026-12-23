extends RefCounted
## Jamsheed, the RPG Slayer: the land's rare roaming boss (the owner's brief, section 5, "Jamsheed, the rare roaming
## boss"). Everything that can be tuned is data: foes.json `roaming.jamsheed` (docs/CONTENT_DATA.md, "Roaming bosses").
##
## The beat: the hero enters one of his regions (spawn.regions) with combat level spawn.min_combat or more, and one time in
## 1 / spawn.chance he is there, waiting in the top of the tallest pine near the hero (or, with no pine about, on the ground
## a way off). After spawn.perch seconds he leaps: a red warning circle (leap.radius) is drawn where the hero stood,
## leap.warn seconds before he lands on it (time to sprint, dash or jump clear); the landing is a shockwave, and a hero
## still in the circle starts the duel down leap.slam_damage of their health. Then the duel, on the game's own duel and
## boss rules (Duel, kind "guardian"); his music is Music's "jamsheed" track. Won: he laughs and goes up the trees; lost:
## the hero wakes by the hearth. His reward is reward() below (Run.on_win sends a Jamsheed encounter here).
##
## Local only: nothing here goes over the relay. Not a node (an extra node would change the scenes the `pin` check
## compares): overworld.gd holds one in `jam` while he is about and ticks it after the hero's surroundings.
##
## Test hooks: `--jamsheed=now` puts him in the nearest pine as soon as the land is up (any region), `--jamsheed=always`
## makes every roll in his regions come up (at any level), `--jamsheed=off` stops the random spawn; `--jam-hold=SECONDS` (screenshots) all but stops time for that long at each beat and says "JAM shot
## <beat>". With a bot running it prints "JAM ..." lines (tools/check.js `jamsheed`).

const Loot := preload("res://scripts/loot.gd")
const Fx := preload("res://scripts/jamsheed_fx.gd")  # the slam warning and impact (fx.gd's in the cel look)
const ID := "jamsheed"
## A pine of the land is the "pine" mesh (overworld_kit.gd, 6.6 u at size 1) and stands in the obstacle list as a circle of
## radius 0.55 * size (overworld_terrain.gd _place).
const PINE_H := 6.6
const PINE_R := 0.55
## How far into the crown his feet sit, so he crouches among the top boughs rather than balancing on the point.
const IN_CROWN := 1.3

## Game time (Time.get_ticks_msec) before which he does not come back; shared by every land scene of the run.
static var _back_at := 0

var ow: Overworld
var state := ""  # "perched", "air", "landed", "duel", "leaving", "gone"
var fig: FighterVisual
var _t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _hit := false
var _shake := 0.0
var _say := false
var _hold := 0.0
var _shots := {}
var _in_tree := false
var _clock := 0.0


static func data() -> Dictionary:
	return Content.dict("foes", "roaming")[ID]


## Entering region `b`: one roll. Returns a new Jamsheed when he is there, else null.
static func roll(world: Overworld, b: String) -> RefCounted:
	var sp: Dictionary = data().spawn
	var always := asked("always")  # test: every roll in his regions comes up, at any level
	if b not in (sp.regions as Array) or Time.get_ticks_msec() < _back_at or not Run.respawn_due(ID):
		return null
	# After his last duel on the tower road (a3_ledger) he hunts no more heirs.
	if not always and str(Run.data.flags.get("jam", "")) != "":
		return null
	if not always and (Run.combat_level() < int(sp.min_combat) or randf() >= float(sp.chance)):
		return null
	# Never in a test run (bots, shots, pins) unless asked for with --jamsheed=.
	if asked("off") or (Run.args_ask(Music.QUIET_ARGS) and not Run.args_ask(["--jamsheed="])):
		return null
	var j: RefCounted = (load("res://scripts/jamsheed.gd") as GDScript).new(world)
	return j if j.get("state") == "perched" else null


## The forced one (`--jamsheed=now`): made when the land starts, he appears once its chunks are built.
static func forced(world: Overworld) -> RefCounted:
	if asked("now"):
		var j: RefCounted = (load("res://scripts/jamsheed.gd") as GDScript).new(world, true)
		return j
	return null


## True when `--jamsheed=<v>` is a game argument or, on the web, `?jamsheed=<v>` is in the page's address (so a player
## can ask for him with a link; the desktop's settings screen passes the argument).
static var _url := "?"
static func asked(v: String) -> bool:
	if ("--jamsheed=" + v) in OS.get_cmdline_user_args():
		return true
	if _url == "?":
		_url = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('jamsheed') || ''", true)) if OS.has_feature("web") else ""
	return _url == v


func _init(world: Overworld, wait := false) -> void:
	ow = world
	_say = ow._bot != ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jam-hold="):
			_hold = float(a.trim_prefix("--jam-hold="))
	if not wait:
		_spawn()


func _log(s: String) -> void:
	if _say:
		print("JAM %s" % s)


# ---------------------------------------------------------------- appearing

func _spawn() -> bool:
	var sp: Dictionary = data().spawn
	var perch := _find_pine(float(sp.tree_near), float(sp.tree_far))
	_in_tree = not perch.is_empty()
	var at: Vector3
	if _in_tree:
		at = perch.top
	else:
		var g: Variant = _find_ground(float(sp.tree_near) + 4.0)
		if g == null:
			state = "gone"
			return false
		at = g
	var j := data()
	fig = FighterVisual.add_foe(ow, ID, look())
	fig.set_meta(&"boss", true)  # it dresses before the crowd (mj_figure.gd _turn_of)
	fig.position = at
	_face_hero()
	fig.play(&"taunt")
	state = "perched"
	_t = 0.0
	Run.captions.append(String(j.barks.perched))
	_log("spawn in_tree=%s at=%.1f,%.1f,%.1f hero=%.1f,%.1f dist=%.1f" % [_in_tree, at.x, at.y, at.z, ow.hero_pos.x, ow.hero_pos.z,
		Vector2(at.x - ow.hero_pos.x, at.z - ow.hero_pos.z).length()])
	return true


static func look() -> Dictionary:
	var j := data()
	return {"style": j.style, "scale": float(j.scale), "body": j.body, "accent": j.accent}


## The tallest pine between `near` and `far` of the hero, in front of the camera when one is.
func _find_pine(near: float, far: float) -> Dictionary:
	var best := {}
	var best_s := -INF
	var fwd := Vector2(-sin(ow.cam_yaw), -cos(ow.cam_yaw))
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for k in ow._chunks:
		for o: Vector3 in ow._chunks[k].obstacles:
			var p := Vector2(o.x, o.y)
			var d := p.distance_to(hero)
			if d < near or d > far or o.z < PINE_R * 0.75 or o.z > PINE_R * 1.35:
				continue
			if Land.tree_at(p.x, p.y) != "pine" or Land.biome(p.x, p.y) == "village":
				continue
			var size := o.z / PINE_R
			var s := size * 6.0 + fwd.dot((p - hero) / d) * 2.0 - absf(d - 15.0) * 0.08
			if s > best_s:
				best_s = s
				best = {"top": Vector3(p.x, Land.height(p.x, p.y) - 0.05 + PINE_H * size - IN_CROWN, p.y), "size": size}
	return best


## No pine about: open ground `dist` away, in front of the camera if it can be.
func _find_ground(dist: float) -> Variant:
	for k in 12:
		var a := ow.cam_yaw + PI + (k / 2) * 0.5 * (1.0 if k % 2 == 0 else -1.0)
		var p := ow.hero_pos + Vector3(sin(a), 0, cos(a)) * -dist
		if Land.in_bounds(p.x, p.z) and not Land.is_water(p.x, p.z) and not ow.terrain._blocked(p):
			p.y = Land.walk_height(p.x, p.z)
			return p
	return null


func _face_hero() -> void:
	var to := ow.hero_pos - fig.position
	fig.rotation.y = atan2(-to.x, -to.z)


# ---------------------------------------------------------------- each frame (overworld.gd, after the surroundings)

func tick(delta: float) -> void:
	_clock += delta
	if state == "":
		if ow.started and _clock > 1.5 and ow.mover.chunks_ready(ow.hero_pos):
			_spawn()
		return
	if fig != null and not is_instance_valid(fig):
		fig = null
		state = "gone"
	match state:
		"perched":
			_t += delta
			_face_hero()
			_shot("perched", 0.6)
			var sp: Dictionary = data().spawn
			var d := Vector2(fig.position.x - ow.hero_pos.x, fig.position.z - ow.hero_pos.z).length()
			if d > float(sp.leave):
				_log("lost the hero")
				_vanish(true)
			elif _t >= float(sp.perch):
				_leap()
		"air":
			_air(delta)
		"landed":
			_t += delta
			_shot("impact", 0.1)
			if _t >= float(data().leap.settle):
				_start_duel()
		"leaving":
			_t += delta
			if _t >= 1.4:
				_vanish(false)
	_tick_shake(delta)
	if _hold > 0.0 and Engine.time_scale < 0.01 and fig != null:
		_frame_shot()


## Debug pictures (--jam-hold): while a beat is held, a camera that shows it (him in the tree, the circle, the landing).
func _frame_shot() -> void:
	var v := Vector3(fig.position.x - ow.hero_pos.x, 0, fig.position.z - ow.hero_pos.z)
	if state != "perched":
		v = Vector3(_to.x - _from.x, 0, _to.z - _from.z)
	v = v.normalized() if v.length() > 0.1 else Vector3.FORWARD
	var side := v.cross(Vector3.UP)
	var eye: Vector3
	var aim: Vector3
	match state:
		"perched":
			eye = fig.position - v * 9.0 + side * 2.5 + Vector3(0, 0.6, 0)
			aim = fig.position + Vector3(0, 0.2, 0)
		"air":
			eye = _to + v * 9.0 + side * 7.0 + Vector3(0, 7.5, 0)
			aim = _to.lerp(fig.position, 0.4)
		_:
			eye = _to + v * 7.0 + side * 6.0 + Vector3(0, 10.0, 0)
			aim = _to + Vector3(0, 1.0, 0)
	eye.y = maxf(eye.y, Land.height(eye.x, eye.z) + 1.5)
	ow.cam.global_position = eye
	ow.cam.look_at(aim)


func _leap() -> void:
	var lp: Dictionary = data().leap
	state = "air"
	_t = 0.0
	_from = fig.position
	_to = ow.hero_pos
	_to.y = Land.walk_height(_to.x, _to.z)
	_face_hero()
	fig.play(&"leap", 0, float(lp.warn))  # the leap-and-slam clip (rig_clips.gd Clips.LEAP): its slam lands as he does
	Fx.slam_warning(ow, _to, float(lp.radius), float(lp.warn))
	ow.hud.announce("JAMSHEED")
	_say_now(String(data().barks.leap))
	if ow.sfx != null:
		ow.sfx.play("leap", -3.0)
	Music.engage("boss_intro", ID)
	_log("warn t=%.2f at=%.1f,%.1f r=%.1f warn=%.2f from_y=%.1f" % [ow._t, _to.x, _to.z, float(lp.radius), float(lp.warn), _from.y])


func _air(delta: float) -> void:
	var lp: Dictionary = data().leap
	var warn := float(lp.warn)
	_t += delta
	var k := clampf(_t / warn, 0.0, 1.0)
	var p := _from.lerp(_to, k)
	p.y = lerpf(_from.y, _to.y, k * k) + float(lp.arc) * 4.0 * k * (1.0 - k)
	fig.position = p
	_shot("warn", warn * 0.45)
	if k >= 1.0:
		_impact()


func _impact() -> void:
	var lp: Dictionary = data().leap
	var r := float(lp.radius)
	state = "landed"
	_t = 0.0
	fig.position = _to
	fig.play(&"strike", AttackDef.Dir.OVER)
	Fx.slam_impact(ow, _to, r)
	_shake = 0.45
	if ow.sfx != null:
		ow.sfx.play("slam", 0.0)
	var d := Vector2(ow.hero_pos.x - _to.x, ow.hero_pos.z - _to.z).length()
	# A dash's own i-frames, or the hero's feet well off the ground (a jump), carry them through it.
	_hit = d < r + 0.3 and not ow.mover.dash_iframes() and not ow.mover.aloft()
	if _hit:
		ow.hero.play(&"stagger")
		_say_now(String(data().barks.slammed))
	else:
		_say_now(String(data().barks.dodged))
	_log("impact t=%.2f hit=%s dist=%.2f aloft=%s" % [ow._t, _hit, d, ow.mover.aloft()])


## A line that cannot wait its turn: it replaces the caption on screen (world_hud.gd shows one at a time).
func _say_now(line: String) -> void:
	ow.hud._caption = line
	ow.hud._caption_age = 0.0


func _tick_shake(delta: float) -> void:
	if _shake <= 0.0 or ow.cam == null:
		return
	_shake = maxf(_shake - delta, 0.0)
	var a := _shake * 0.5
	ow.cam.position += Vector3(randf_range(-a, a), randf_range(-a, a) * 0.6, randf_range(-a, a))


# ---------------------------------------------------------------- the duel

static func make_def() -> EnemyDef:
	var j := data()
	var e := EnemyDef.make_for(int(j.arche), 0)
	e.display_name = j.name
	e.title = j.title
	e.kind = "guardian"  # boss rules: a broken guard takes a share of his health, the finisher shows (duel_posture.gd, hud.gd)
	e.max_hp *= float(j.hp)
	var dmg := float(j.damage) * float(j.dmg)
	e.combos = EnemyDef._combos(j.combos, dmg)
	e.enraged_combos = EnemyDef._combos(j.enraged, dmg)
	e.look = look()
	return e


func _start_duel() -> void:
	if ow.duel != null:
		return
	state = "duel"
	if ow.hud.screen != "":
		ow.hud._close()
	ow._gather = {}
	ow.gather_progress = -1.0
	ow.stick = Vector2.ZERO
	ow.hero.set_walk(0.0)
	ow.mover.step_down()
	ow.mover.reset_motion()
	ow.duels.last_fight_t = ow._t
	ow.duels._duel_ents = []
	fig.set_walk(0.0)
	Run.data.ow_x = ow._last_safe.x
	Run.data.ow_z = ow._last_safe.z
	Run.save()
	ow.duel = Run.new_duel()
	ow.duel.host = ow
	ow.duel.player = ow.hero
	ow.duel.foes = [{"node": fig, "def": make_def(), "enc": {"id": ID, "kind": ID}}]
	ow.hud.visible = false
	ow.add_child(ow.duel)
	if ow.bots != null and ow.bots.get("jambot") != null:
		ow.bots.jambot.on_duel(ow.duel)
	if _hit:
		ow.duel.p_hp = maxf(1.0, ow.duel.p_hp * (1.0 - float(data().leap.slam_damage)))
	_log("duel hp=%.0f max=%.0f foe_hp=%.0f hit=%s" % [ow.duel.p_hp, ow.duel.player_max_hp, ow.duel.e_hp, _hit])
	if _hold > 0.0:
		ow.get_tree().create_timer(2.5, true, false, true).timeout.connect(func():
			if ow.duel != null:
				print("JAM shot duel"))


## overworld_duels.gd duel_done, after its own clean-up (the hero is back in the land, the figure back under it).
func duel_done(won: bool, _d) -> void:
	if state != "duel":
		# Some other fight broke in while he was coming down: he is gone for now.
		if state in ["air", "landed"]:
			_vanish(true)
		return
	_back_at = Time.get_ticks_msec() + int(data().spawn.cooldown) * 1000
	# The cooldown is kept in the save too, so a reload does not bring him back early.
	Run.set_respawn(ID, int(data().spawn.cooldown) * 1000)
	if won:
		Run.captions.append(String(data().barks.leaves))
		state = "leaving"
		_t = 0.0
		if is_instance_valid(fig):
			fig.play(&"taunt")
			var up := fig.position + Vector3(0, 14.0, 0) + (fig.position - ow.hero_pos).normalized() * 6.0
			var tw := fig.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_interval(0.6)
			tw.tween_property(fig, "position", up, 0.8)
	else:
		Run.captions.push_front(String(data().barks.kills))
		_vanish(false)
	_log("after won=%s state=%s hero=%.1f,%.1f hud=%s duel=%s" % [won, state, ow.hero_pos.x, ow.hero_pos.z, ow.hud.visible, ow.duel != null])


func _vanish(quiet: bool) -> void:
	if is_instance_valid(fig):
		fig.queue_free()
	fig = null
	if state in ["air", "landed"] or (quiet and state != "perched"):
		Music.disengage()
	state = "gone"
	_back_at = maxi(_back_at, Time.get_ticks_msec() + int(data().spawn.cooldown) * 1000)
	_log("gone")


# ---------------------------------------------------------------- the reward (Run.on_win)

## His kill is rolled on his table as any foe's is (loot.json `tables.jamsheed`, loot.gd: the 500 garlic, the first
## kill's tally page, the weapon from his belt, Ballad-Breaker, the cinder vial) and goes straight into the bag
## (Loot.grant: a weapon owned already is tempered or sold). The first kill also says his ledger line. foes.json's
## `gold` and `drops` are the brief's table as written; only the `gold` is read here, when the table is missing.
## Returns what Run.on_win returns.
static func reward(bonus_gold: int) -> Dictionary:
	var j := data()
	var out := {"gold": bonus_gold, "cleared": false, "kind": "wild", "drops": []}
	var wins := int(String(Run.data.flags.get("jamsheed_beaten", "0")))
	# A save that beat him before his table was rolled has had its first kill.
	if wins > 0 and Loot.has_table(ID) and Loot.first_kill(ID):
		(Run.data.looted as Array).append(ID)
	if wins == 0:
		Run.captions.append(String(j.barks.first_kill))
	if Loot.has_table(ID):
		var l: Dictionary = Loot.roll_kill(ID)
		out.gold += int(l.gold)
		for d: Dictionary in l.drops:
			out.drops.append(Loot.label(d))
			Loot.grant(d)
	else:
		out.gold += int(j.gold)
	Run.data.flags["jamsheed_beaten"] = str(wins + 1)
	Run.data.gold += int(out.gold)
	Run.data.kills += 1
	Run.save()
	return out


# ---------------------------------------------------------------- screenshots (--jam-hold=SECONDS)

## At a beat, all but stop time for _hold real seconds and say so, so a picture can be taken of it.
func _shot(beat: String, after: float) -> void:
	if _hold <= 0.0 or _shots.has(beat) or _t < after:
		return
	_shots[beat] = true
	var was := Engine.time_scale
	Engine.time_scale = 0.001
	print("JAM shot %s" % beat)
	ow.get_tree().create_timer(_hold, true, false, true).timeout.connect(func(): Engine.time_scale = was)
