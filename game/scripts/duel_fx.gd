extends Node

const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const Fit := preload("res://scripts/duel_fit.gd")
const Fx := preload("res://scripts/fx.gd")  # the cel look's effects; the other looks keep the sparks alone

## The ink-and-cel look: cuts, blood, parries, spells and deaths draw Fx's effects too.
var cel := false

var d: Duel

## Camera. The position is tweened here (not on the Camera3D) so it can be kept
## above the ground on the open land before it is applied.
var fov_base := 55.0
## How far the camera stands back just now for a foe in the air (_update_camera).
var _leap := 0.0
var _cam_tw: Tween
var _cam_pos := Vector3.ZERO
var _cam_driven := false
var _clamp_ground := false
var _kick := Vector2.ZERO
var _recoil_tw: Tween
var _shove_tw: Tween

## Time scale: a freeze (hit-stop) and a slow motion can both be running. The
## stronger one wins, and when a freeze ends the slow motion it interrupted resumes.
const FREEZE_SCALE := 0.05
var _freeze_end := 0
var _slow_end := 0
var _slow_scale := 1.0

## Contact (docs/p09/combat.md; measured by tools/contact_probe.py): what is seen and heard of a blow comes when the
## picture shows the blade arrive. The score and the fight's clock never wait for it.
## LEAD: a foe's strike takes this long to its contact (rig_clips.gd STRIKE_TIME), so it sets off this long before the
## blow counts; STEP: it begins to step in this long before; CROSS: how long the blades stay crossed on a parry.
const LEAD := 0.05
const STEP := 0.16
const CROSS := 0.03
## Seconds of game time until the blow now being scored is seen to land (0: now). `at_contact` reads it.
var land_in := 0.0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	cel = Mats.cel()


# ---------------------------------------------------------------- camera

func _cam_to(pos: Vector3, look: Vector3, t: float, fov := 55.0) -> void:
	if not _cam_driven:
		_cam_pos = d.cam.position
		_cam_driven = true
	if _cam_tw:
		_cam_tw.kill()
	_cam_tw = d.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cam_tw.tween_property(self, "_cam_pos", pos, t)
	_cam_tw.tween_property(d, "_look", look, t)
	_cam_tw.tween_property(self, "fov_base", fov, t)


## A closer shot, moved back as far as a tall foe needs (duel_fit.gd).
func _cam_near(pos: Vector3, look: Vector3, t: float, fov: float) -> void:
	var at := Fit.shot(d, pos, look, fov)
	_cam_to(at[0], at[1], t, fov)


## A sudden zoom that eases back by itself (_update_camera): never so far that the foe's top goes under the panel.
func _punch(fov: float) -> void:
	var want: float = Look.fov(fov, d.get_viewport().get_visible_rect().size)
	d.cam.fov = maxf(want, minf(d.cam.fov, Fit.least_fov(d)))


## The low side shot used when a foe waits to be finished or executed. The side
## is the one away from any other foes; the camera stays above the ground.
func _finisher_cam() -> void:
	var side := _free_side()
	if d.group != null:
		d.stage.part(side)
	# A side-on two-shot: back from the line between the fighters by at least fin_x, more when they stand apart.
	var pp := d.to_local(d.player.global_position)
	var ep := d.to_local(d.enemy.global_position)
	var mid := (pp + ep) * 0.5
	var line := Vector3(ep.x - pp.x, 0.0, ep.z - pp.z)
	var across := Vector3(-line.z, 0.0, line.x).normalized() if line.length() > 0.01 else Vector3.RIGHT
	var back := maxf(float(Tune.B1.fin_x), line.length() * 1.3)
	var pos := mid + across * side * back + Vector3(0.0, float(Tune.B1.fin_y) - mid.y, 0.0)
	_clamp_ground = true
	# _look is in this node's space; the clash point is in world space. Both fighters in frame, the foe nearer the middle.
	_cam_near(pos, _fight_look(), float(Tune.B1.fin_time), float(Tune.B1.fin_fov))


## Between the fighters, nearer the foe (Tune.B1.fin_look): what the finishing shots look at.
func _fight_look() -> Vector3:
	return d.to_local(d.player.get_clash_point().lerp(d.enemy.get_clash_point(), float(Tune.B1.fin_look)))


## On the deciding swipe: push in toward the foe.
## A short push, never into the foe's body (owner, 17 Dec: it "zooms in and looks shit"): the camera keeps
## Tune.B1.push_min_dist from the foe and keeps both fighters in frame.
func _push_in() -> void:
	var look := _fight_look()
	var foe := d.to_local(d.enemy.get_clash_point())
	var pos := _cam_pos.lerp(look, float(Tune.B1.push_frac))
	var away := pos - foe
	var keep := float(Tune.B1.push_min_dist)
	if away.length() < keep:
		pos = foe + (away.normalized() if away.length() > 0.01 else (_cam_pos - foe).normalized()) * keep
	_cam_near(pos, look, float(Tune.B1.push_time), float(Tune.B1.push_fov))


## Ease back to the normal camera.
func _cam_release(t := -1.0) -> void:
	if t < 0.0:
		t = float(Tune.B1.ease_back)
	if d.group != null:
		d.stage.settle()
	_cam_to(d.cam_home(), d.cam_look(), t)
	_cam_tw.chain().tween_callback(func(): _clamp_ground = false)


## +1 or -1: the x side of the foe with fewer other foes on it (+1 when equal).
func _free_side() -> float:
	var n := 0.0
	for o in d.others:
		n += float(o.side)
	return -1.0 if n > 0.0 else 1.0


func _update_camera(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	d._shake = move_toward(d._shake, 0.0, real * 2.2)
	_kick = _kick.move_toward(Vector2.ZERO, real * float(Tune.B1.cut_kick) / float(Tune.B1.cut_kick_time))
	# A slam's leap: the camera stands back with it, quickly up and slowly home, so the foe stays whole on screen.
	var leap := 0.0
	if d.e_state == Duel.EState.WINDUP and d.cur_attack != null and d.cur_attack.slam and not _clamp_ground and d.lock < 0.0:
		leap = Fit.follow(d)
	_leap = move_toward(_leap, leap, real * (6.0 if leap > _leap else 2.5))
	if _cam_driven:
		var p := _cam_pos + Fit.BACK * _leap
		if _clamp_ground and d.host != null:
			var wp := d.to_global(p)
			var floor_y: float = d.stage._ground(wp) + float(Tune.B1.fin_ground_clear)
			if wp.y < floor_y:
				p.y += floor_y - wp.y
		d.cam.position = p
	var sway := Vector3.ZERO
	if not d.started:
		sway = Vector3(sin(d._t * 0.25) * 0.5, sin(d._t * 0.4) * 0.08, 0)
	d.cam.look_at(d.to_global(d._look + sway + Fit.UP * _leap))
	d.cam.h_offset = d._cam_offset_x + _kick.x + randf_range(-1, 1) * d._shake * 0.12
	d.cam.v_offset = _kick.y + randf_range(-1, 1) * d._shake * 0.12
	d.cam.fov = move_toward(d.cam.fov, Look.fov(fov_base, d.get_viewport().get_visible_rect().size), real * 30.0)


## A short camera push toward the swipe direction (v in screen terms).
func _kick_toward(v: Vector2) -> void:
	var dir := v.normalized()
	_kick = Vector2(dir.x, -dir.y) * float(Tune.B1.cut_kick)


# ---------------------------------------------------------------- sparks and buzz

func _make_sparks(color := Color(1.0, 0.85, 0.5), size := 0.05, amount := 28) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.5
	p.gravity = Vector3(0, -9, 0)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	if cel:
		q.size = Vector2(size, size) * 2.6
		q.material = Fx.dot_material(1.0)
		p.color = Mats.CEL_GOLD if color.b > 0.6 else Mats.CEL_EMBER
		p.mesh = q
		return p
	q.material = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "billboard_mode": BaseMaterial3D.BILLBOARD_PARTICLES, "albedo_color": color})
	p.mesh = q
	return p


func _burst(pos: Vector3, amount: int) -> void:
	d.sparks.global_position = pos
	d.sparks.initial_velocity_max = 3.0 + amount * 0.14
	d.sparks.restart()
	d.sparks.emitting = true


## The second emitter: larger, hotter sparks for chain enders, perfect parries and executions.
func _burst2(pos: Vector3, amount: int) -> void:
	d.sparks2.global_position = pos
	d.sparks2.initial_velocity_max = 4.0 + amount * 0.14
	d.sparks2.restart()
	d.sparks2.emitting = true


## The cel look's effects. Positions are in world space; the swipe `v` in screen axes.
func cel_cut(at: Vector3, v: Vector2, heavy: bool, on_hero := false) -> void:
	if not cel:
		return
	Fx.slash(d, at, v, heavy, on_hero)
	var b := d.cam.global_basis
	var n := v.normalized()
	Fx.blood(d, at, (b.x * n.x - b.y * n.y + b.z * 0.4).normalized(), 2.0 if heavy else 1.0)


func cel_feet(n: Node3D) -> Vector3:
	var p := n.global_position
	p.y = d.stage._ground(p)
	return p


func _buzz(ms: int) -> void:
	Input.vibrate_handheld(ms)


# ---------------------------------------------------------------- time

func _restore_time() -> void:
	d._time_token += 1
	_freeze_end = 0
	_slow_end = 0
	d._tutorial_slowed = false
	Engine.time_scale = d._base_time


## Work out the time scale from the freeze and slow motion now running, and
## schedule the next change. Timers ignore time scale.
func _set_scale() -> void:
	var now := Time.get_ticks_msec()
	var f := 1.0
	var until := 0
	if now < _freeze_end:
		f = FREEZE_SCALE
		until = _freeze_end
	elif now < _slow_end:
		f = _slow_scale
		until = _slow_end
	Engine.time_scale = d._base_time * f
	d._time_token += 1
	if until > 0:
		var token: int = d._time_token
		d.get_tree().create_timer(maxf(float(until - now) / 1000.0, 0.001), true, false, true).timeout.connect(func():
			if token == d._time_token:
				_set_scale())


## Slow motion at `scale_f` for `real_seconds`. Begins after a freeze that is running.
func _slow(scale_f: float, real_seconds: float) -> void:
	var now := Time.get_ticks_msec()
	_slow_scale = scale_f
	_slow_end = maxi(now, _freeze_end) + int(real_seconds * 1000.0)
	_set_scale()


## Hit-stop: a near-total freeze for `real_seconds`, even inside slow motion.
func _hitstop(real_seconds: float) -> void:
	_freeze_end = maxi(_freeze_end, Time.get_ticks_msec() + int(real_seconds * 1000.0))
	_set_scale()


# ---------------------------------------------------------------- recoil

## Push the foe's body 0.12 along the cut and let it settle back. `letter` is
## the swipe: L, R, U (thrust, away from the player) or D (down).
func _recoil(letter: String, heft := 1.0) -> void:
	var off := Vector3.ZERO
	match letter:
		"L": off = Vector3(-1, 0, 0)
		"R": off = Vector3(1, 0, 0)
		"U": off = Vector3(0, 0, -1)
		"D": off = Vector3(0, -0.6, -0.4)
	_recoil_cancel()
	var node: Node3D = d.enemy
	var base := node.position
	_recoil_tw = d.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_recoil_tw.tween_property(node, "position", base + off * float(Tune.B1.cut_recoil) * heft, float(Tune.B1.cut_recoil_out))
	_recoil_tw.tween_property(node, "position", base, float(Tune.B1.cut_recoil_back) * heft)


## Stop a recoil in flight (the fighter is about to be placed somewhere).
func _recoil_cancel() -> void:
	if _recoil_tw:
		_recoil_tw.kill()
		_recoil_tw = null


# ---------------------------------------------------------------- contact

## True where the picture's timing may be moved to the blade: solo, in the cel look, with a figure that swings.
func timed() -> bool:
	return cel and d.pvp.is_empty() and d.player.has_method(&"step_to_cut")


## Do `c` when the blow being scored is seen to land. Dropped if the foe before the hero has changed meanwhile.
func at_contact(c: Callable) -> void:
	if land_in <= 0.0:
		c.call()
		return
	var target := d.enemy
	var tw := d.create_tween()
	tw.tween_interval(land_in + 0.004)  # the figure's own frame first
	tw.tween_callback(func():
		if is_instance_valid(target) and d.enemy == target:
			c.call())


## A foe steps in on the hero and is there in `sec`, drawn only: as far as its blade falls short of the body (it stood
## still and cut the air a metre in front of it), STRIDE at most. REACH: how far out the blade is at contact, a unit of
## the figure's size, for each AttackDef.Dir. (step_to_cut stops 1.95 of its own units short of the point it is given.)
const STRIDE := 1.2
const REACH := [1.2, 1.25, 0.9, 0.6]
func step_in(who: Node3D, dir: int, sec: float) -> void:
	if not cel or not who.has_method(&"step_to_cut"):
		return
	var to := d.player.global_position - who.global_position
	to.y = 0.0
	var size := absf(who.global_basis.get_scale().x)
	var step := clampf(to.length() - 0.35 - float(REACH[clampi(dir, 0, 3)]) * size, 0.0, STRIDE)
	who.call(&"step_to_cut", who.global_position + to.normalized() * (1.95 * size + step), maxf(sec, 0.01), "")


## A parry: both blades are brought to where they meet before the freeze, and stay there CROSS seconds (duel.gd `_parry`).
func blades_meet(side: int, dir: int, shot: bool) -> void:
	d.player.play(&"parry", side)
	if not timed():
		return
	d.player.call(&"tick", 0.06)
	if not shot and d.enemy.has_method(&"step_to_cut"):
		step_in(d.enemy, dir, 0.01)
		d.enemy.play(&"strike", dir, 0.1)
		d.enemy.call(&"tick", LEAD * 0.9)
	land_in = CROSS


# ---------------------------------------------------------------- feel packages

## A cut lands on an open foe.
func cut_landed(v: Vector2, letter: String, ender: bool) -> void:
	# A heavy blade stops longer, shakes more and shoves farther, a chain's last cut above all (it was one size for all).
	var wf: Dictionary = d._wf()
	_recoil(letter, float(wf.freeze) * (1.7 if ender else 1.0) if d.pvp.is_empty() else 1.0)
	_kick_toward(v)
	d.hud.slash_streak(v, ender)
	cel_cut(d.enemy.get_clash_point(), v, ender)
	if ender:
		d._shake = maxf(d._shake, float(Tune.B1.ender_shake) * float(wf.shake))
		_punch(float(Tune.B1.ender_fov))
		d.enemy.flash(Tune.B1.ender_flash)
		d.sfx.layer("L2")
		_burst(d.enemy.get_clash_point(), 8)
		_burst2(d.enemy.get_clash_point(), int(Tune.B1.ender_sparks))
		_hitstop(float(Tune.B1.ender_freeze) * float(wf.freeze))
		_buzz(int(45 * float(wf.freeze)))
	else:
		d._shake = maxf(d._shake, float(Tune.B1.cut_shake) * float(wf.shake))
		d.sfx.layer("L1")
		_burst(d.enemy.get_clash_point(), 8)
		_hitstop(float(Tune.B1.cut_freeze) * float(wf.freeze))
		_buzz(15)


## A parry. The perfect one is a different event: freeze, then a long slow, a
## smaller field of view, a gold edge, a second spark burst and a layered chime.
func parried(perfect: bool, mid: Vector3) -> void:
	d._shake = maxf(d._shake, float(Tune.B1.parry_shake))
	_buzz(40)
	if cel:
		Fx.parry(d, mid, perfect)
		if perfect:
			Fx.shockwave(d, cel_feet(d.player).lerp(cel_feet(d.enemy), 0.6), 1.6)
	if perfect:
		_punch(float(Tune.B1.perfect_fov))
		d.sfx.layer("L3")
		_burst(mid, 28)
		_burst2(mid, int(Tune.B1.perfect_sparks))
		_hitstop(float(Tune.B1.perfect_freeze))
		_slow(float(Tune.B1.perfect_slow), float(Tune.B1.perfect_slow_time))
		d.hud.posture_pulse()
		d.show_panel(mid)
		if d.pvp.is_empty():
			_hitstop(Tick.q(float(Tune.READ.panel_freeze)))
	else:
		_punch(float(Tune.B1.parry_fov))
		d.sfx.play("clang", 0.0, 0.08, 1.16 if cel else 1.0)
		_burst(mid, 28)
		_slow(float(Tune.B1.parry_slow), float(Tune.B1.parry_slow_time))


## Seconds a shot is in the air. A foe's leaves this long before its blow lands, so that the two meet.
const FLIGHT := 0.2
var _arrows: GDScript


## A shot in flight (`kind` "bow" or "cast"): the ember bolt in the cel look, a streak of sparks in the others.
func shot_flies(from: Vector3, to: Vector3, kind: String) -> void:
	if kind == "bow" and _arrows == null and ResourceLoader.exists("res://scripts/overworld_shots.gd"):
		_arrows = load("res://scripts/overworld_shots.gd")
	if kind == "bow" and _arrows != null:
		_arrows.streak(d, from, to, FLIGHT)
	elif cel and kind == "cast":
		Fx.ember_bolt(d, from, to, 0.18)
	else:
		_burst(to, 10)


## The parry window opens on the attack winding up: a high "ting" and a short buzz, so it can be parried by ear.
func window_open() -> void:
	d.sfx.play(String(Tune.READ.ting_sound), float(Tune.READ.ting_db), 0.02, float(Tune.READ.ting_pitch))
	_buzz(int(Tune.READ.ting_buzz))
	d.hud.window_flash()


## The foe's posture bar fills.
func posture_broken() -> void:
	d.sfx.layer("L4", 0.84 if cel else 1.0)
	d.hud.posture_pulse()
	if cel:
		Fx.shockwave(d, cel_feet(d.enemy), 2.2)
		Fx.land_dust(d, cel_feet(d.enemy), 0.8)
	_hitstop(float(Tune.B1.break_freeze))
	_slow(float(Tune.B1.break_slow), float(Tune.B1.break_slow_time))
	_burst2(d.enemy.get_clash_point(), 20)
	_buzz(60)


## A cut stops on a guard: the blade jars, a heavy one more.
func guard_struck() -> void:
	d.enemy.play(&"guard")
	d.sfx.play("block", -6.0)
	_burst(d.enemy.get_clash_point(), 6)
	if timed():
		_hitstop(0.03 * float(d._wf().freeze))
		_buzz(10)


## The hero is struck, or takes a blow on the guard: a heavy one stops the picture longer and drives the hero back.
func hero_struck(dir: int, heavy: bool, guarded := false) -> void:
	if not d.pvp.is_empty():
		if not guarded:
			_hitstop(0.07)
		return
	_hitstop((0.035 if guarded else 0.07) * (1.7 if heavy else 1.0))
	if not cel or (d._move_tw != null and d._move_tw.is_running()) or d.result != "":
		return
	var node: Node3D = d.player
	var base := node.position
	var off := Vector3([0.5, -0.5, 0.0, 0.0][clampi(dir, 0, 3)], 0.0, 1.0) * (0.2 if heavy else 0.1)
	if _shove_tw:
		if _shove_tw.is_running():
			return
	_shove_tw = d.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shove_tw.tween_property(node, "position", base + off, 0.05)
	_shove_tw.tween_property(node, "position", base, 0.2)


## The killing blow lands: freeze on contact, then the slow wait for the finish.
func killing_blow() -> void:
	_hitstop(float(Tune.B1.fin_freeze))
	_slow(float(Tune.B1.fin_slow), float(Tune.B1.fin_slow_time))
	d.cinematic = 1.0
	_finisher_cam()


## The deciding swipe (a finish or an execution): push in, freeze, slow, then ease back.
func deciding_blow() -> void:
	_push_in()
	at_contact(func():
		_hitstop(float(Tune.B1.push_freeze))
		_slow(float(Tune.B1.push_slow), float(Tune.B1.push_slow_time)))
