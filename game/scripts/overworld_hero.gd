extends Node

const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Look := preload("res://scripts/look.gd")  # art-direction looks (--look=a Cinderlight); off without the argument

## ---- World agility (docs/COMBAT_RULES.md section 6). Every number a phone playtest may want
## to change is in this block. Units: u (world units), seconds, degrees.
## Speeds at full stick, before the road bonus and the agility skill.
const WALK_SPEED := 5.5
const RUN_SPEED := 9.5
const SPRINT_SPEED := 12.5
## Stick length (0-1) for running, and for starting a sprint. Below RUN_STICK a sprint is lost.
const RUN_STICK := 0.8
const SPRINT_STICK := 0.95
## Seconds to build up to a run, and to drop from a run back to a walk.
const RUN_BUILD := 0.25
const RUN_EASE := 0.2
## Sprint: seconds of running at SPRINT_STICK before it starts, seconds to build, seconds to
## drop. It is lost by a stick turn over SPRINT_TURN_LOSS degrees inside SPRINT_TURN_WINDOW s.
const SPRINT_AFTER := 1.0
const SPRINT_BUILD := 0.4
const SPRINT_EASE := 0.2
const SPRINT_TURN_LOSS := 90.0
const SPRINT_TURN_WINDOW := 0.25
## Speed change, units per second squared.
const ACCEL_UP := 40.0
const ACCEL_DOWN := 60.0
## How fast the hero turns, degrees per second. Below TURN_SNAP_SPEED (about standing still)
## the hero faces the stick at once.
const TURN_WALK := 720.0
const TURN_RUN := 540.0
const TURN_SPRINT := 300.0
const TURN_SNAP_SPEED := 0.6
## On a road (distance from its centre line, in units): speed multiplier bonus, road half-width,
## and how fast the bonus fades in and out (per second) so crossing the edge is smooth.
const ROAD_BONUS := 1.2
const ROAD_WIDTH := 2.0
const ROAD_BLEND := 6.0
## Dash: distance, duration, pips spent, lockout from the start of a dash, i-frames from the start.
## A dash ends early when a slice of it is cut short to less than DASH_STOP_FRAC of its length
## (any contact: "stops at obstacles").
const DASH_DIST := 4.5
const DASH_TIME := 0.22
const DASH_COST := 1.0
const DASH_LOCK := 0.35
const DASH_IFRAMES := 0.18
const DASH_STOP_FRAC := 0.98
## Agility XP: AGILITY_XP for every AGILITY_XP_DIST units walked, but no more distance than
## XP_SPEED_CAP units per second counts (the old build's run speed off-road), whatever the sprint or
## the road bonus. A dash earns nothing.
const AGILITY_XP := 8
const AGILITY_XP_DIST := 40.0
const XP_SPEED_CAP := 8.5
## Camera: look-ahead (seconds of velocity, max units, ease per second), follow rate (per second)
## at a walk and extra added at a full run, distance and field of view (walking, sprinting, and the
## dash kick with seconds in and seconds out).
const LOOK_TIME := 0.25
const LOOK_MAX := 2.5
const LOOK_EASE := 4.0
const CAM_FOLLOW := 8.0
const CAM_FOLLOW_RUN := 4.0
## Ground this much above the hero's feet, between them and the camera, is a cliff the camera does not go into or over.
const CAM_CLIFF := 4.5
const CAM_DIST := 6.6
const CAM_DIST_SPRINT := 7.4
const FOV := 60.0
const FOV_SPRINT := 66.0
const FOV_DASH := 70.0
const FOV_DASH_IN := 0.15
const FOV_DASH_OUT := 0.4
## Movement is stepped in slices no longer than this, so a slow frame cannot jump an obstacle.
const MAX_STEP := 1.0 / 30.0
## A frame longer than this (seconds) is cut to it before slicing.
const MAX_FRAME := 0.25
## Every move is made in pieces no longer than this (units), so no speed or frame rate can pass
## through a thin obstacle. A dash that moved less than DASH_MIN_MOVE gives its pip back.
const SUBSTEP := 0.25
const DASH_MIN_MOVE := 0.5
## When a step is mostly blocked (moved under this fraction of it) the speed bleeds away at
## BLOCK_DECEL (u/s squared). A step that slides along a wall keeps its speed.
const SLIDE_BLOCK_FRAC := 0.3
const BLOCK_DECEL := 120.0
## Getting out of blocked space: search rings of FREE_STEP out to FREE_MAX units, FREE_DIRS points
## per ring. A saved last safe spot is used first if it is no further than LAST_SAFE_MAX.
const FREE_MAX := 8.0
const FREE_STEP := 0.5
const FREE_DIRS := 16
const LAST_SAFE_MAX := 20.0
## The manual Unstuck: shortest move, cooldown, and how long after a fight or with a foe closer
## than UNSTUCK_CHASE it is refused (seconds, seconds, units).
const UNSTUCK_MIN := 2.0
const UNSTUCK_COOL := 10.0
const UNSTUCK_FIGHT := 10.0
const UNSTUCK_CHASE := 11.0
## How fast the camera's sprint widening (field of view, distance) follows, per second.
const CAM_SPRINT_EASE := 8.0
## Jump. The height (feet above the ground at take-off, units) grows with the speed at take-off:
## JUMP_STAND standing, JUMP_RUN at RUN_SPEED, JUMP_TOP at SPRINT_SPEED (a full run-up). The
## tallest tree is about 8.6 u, so a sprint jump clears every tree. JUMP_GRAVITY in u/s squared.
const JUMP_STAND := 1.2
const JUMP_RUN := 3.0
const JUMP_TOP := 11.0
const JUMP_GRAVITY := 32.0
## In the air, with the stick held, the hero keeps the take-off speed (at least AIR_MIN, so a jump up a wall carries onto
## it) and turns at most JUMP_TURN degrees per second. Letting go, or pulling back, slows the flight by AIR_BRAKE
## (u/s squared), to land where one means to.
const JUMP_TURN := 120.0
const AIR_MIN := 4.0
const AIR_GAIN := 30.0
const AIR_BRAKE := 14.0
## With the feet at least JUMP_CLEAR units above the ground, low obstacles (trees, rocks, walls,
## chests, stations: radius under JUMP_TALL_R) no longer block. Buildings, walls and rocks are solids (solids.gd): they
## block up to their own height and hold the hero on top. Water does not stop a jump: a good one clears the river, a short
## one falls in (SINK_TIME). The tower ground and the edge of the map always block.
const JUMP_CLEAR := 1.6
const JUMP_TALL_R := 2.5
## Stepping off something higher than this over what is below is a fall, not a step down.
const DROP := 0.6
## In the water: seconds going under, before the hero is back on the bank they left.
const SINK_TIME := 0.55
const SINK_SPEED := 2.6
## Kindness at an edge (a person's press only, press_jump; the robots' try_jump is exact). A jump pressed this long after the
## feet left an edge is still a jump from it; one pressed this long before they touch down is made as they do.
const COYOTE := 0.12
const EARLY := 0.15
## Pulling oneself up: in the air with the stick held at a solid whose top is no more than HAUL over the feet, the hero takes
## hold of it and is on top HAUL_TIME seconds later, HAUL_IN units in from the edge.
const HAUL := 1.35
const HAUL_TIME := 0.26
const HAUL_IN := 0.45
## Not while still going up faster than this: the jump is let run first.
const HAUL_VY := 5.0
## A heavy landing (HEAVY_FALL) at a run goes into a roll and keeps its speed; standing, the knees take it: this much of the
## speed is left. The view dips by DIP units for each unit a second of the landing's speed, at most DIP_MAX.
const HEAVY_KEEP := 0.35
const ROLL_SPEED := 7.0
const DIP := 0.022
const DIP_MAX := 0.55
## Camera while airborne: extra distance back per unit of height, and its cap.
const CAM_AIR_BACK := 0.25
const CAM_AIR_MAX := 3.0

## Walking speed of the old bots (tour, gather), which still move the old way.
const SPEED := 5.0

var ow: Overworld
var _walked := 0.0
var _pace := 1.0
var _road := 0.0
var _bog_said := 0.0
var _on_road := 0.0
var _run := 0.0
var _sprint := 0.0
var _sprinting := false
var _run_t := 0.0
var _spd := 0.0
var _vel := Vector2.ZERO
var _clock := 0.0
var _in_hist: Array = []
var _agi := 1.0
var _last_t := -99.0
var _end_xz := Vector2(1e9, 1e9)
var _amount := 0.0
var _in_dir := Vector3.ZERO
var _f_moved := 0.0
var _f_want := 0.0
var _look := Vector2.ZERO
var _cam_done := false
## Asked for each frame by a fight in the land (war_fight.gd) while a foe is locked: the view swings to the hero's right
## and up a little, so the foe in front is not behind the hero's back.
var aside := false
var _aside := 0.0
const ASIDE_TURN := 0.42
const ASIDE_UP := 0.5
## Dash state: _dash_t is seconds into the dash, or -1 when not dashing.
var _dash_t := -1.0
var _dash_dir := Vector3.ZERO
var _dash_age := 99.0
var _lock := 0.0
var _pips := -1.0
var _pip_max := 3.0
var _regen := 0.6
var _stat_t := 0.0
var dash_count := 0
var dash_stopped := false
var dash_refunded := false
var unstuck_count := 0
var _dash_moved := 0.0
## Distance that has counted toward Agility XP (for tests).
var xp_dist := 0.0
var _cam_sprint := 0.0
var _unstuck_at := -99.0
## Jump state: _air is true from take-off to landing; _air_y is the feet height (world y), _vy the
## vertical speed. jump_count and jump_peak (highest feet height above the ground, last jump) are for tests.
var _air := false
var _air_y := 0.0
var _vy := 0.0
var jump_count := 0
var jump_peak := 0.0
## Double jump: one more jump in the air, rising the take-off height of the first jump again (_jump_h) from
## wherever the hero is. _air_jumps counts the air jumps since take-off (at most AIR_JUMPS).
const AIR_JUMPS := 1
var _jump_h := 0.0
var _air_spd := 0.0
var _air_jumps := 0
## Standing: the height of the feet (world y), and whether a solid holds them (a roof, a wall, a rock) and not the ground.
var _feet := 0.0
var _on := false
## Seconds left under water, and the last dry ground the hero stood on.
var _sink := 0.0
var _bank := Vector3.INF
var dunk_count := 0
var air_jump_count := 0
var land_nudges := 0
## Highest feet height (world y) of the jump in progress, for the landing sound; a fall longer than
## HEAVY_FALL units lands heavy (a sprint jump does, a run jump does not).
var _fall_top := 0.0
## A clan's ward turned the hero back: when it may show itself again, and how often it has (for tests).
const WARD_AGAIN := 1.5
var _ward_next := 0.0
var ward_count := 0
var _from_y := 0.0  # the height the jump or the fall began at
const HEAVY_FALL := 5.0
## What the hero's feet do, for things in the land that answer to them (game/land/play.gd). fell: units come down; speed: along the ground.
signal landed(fell: float, speed: float)
signal dashed(dir: Vector3)
signal jumped(again: bool)
## Something that carries the hero (a rope slid down, a thing ridden): an object with `carry(mover, dt) -> bool`, asked every
## slice instead of the hero's own steps, which sets ow.hero_pos and ow.hero_yaw itself; false: it lets go. take() and
## let_go() begin and end it.
var carrier: Object
var _since_edge := 99.0
var _wish := 99.0  # seconds since a jump was asked for that could not be made
var _haul_t := -1.0
var _haul_from := Vector3.ZERO
var _haul_to := Vector3.ZERO
var _dip := 0.0
var _dip_v := 0.0
var _told := 0.0
var haul_count := 0
var roll_count := 0


func _init(owner_world: Overworld) -> void:
	ow = owner_world


## True during the first DASH_IFRAMES seconds of a dash. Spec: no foe can start a duel then.
## overworld_interact.gd must ask this before starting one (a follow-up: it is not in this lane).
func dash_iframes() -> bool:
	return _dash_t >= 0.0 and _dash_t < DASH_IFRAMES


func dashing() -> bool:
	return _dash_t >= 0.0


func dash_pips() -> float:
	return maxf(_pips, 0.0)


func dash_pip_max() -> float:
	return _pip_max


func dash_ready() -> bool:
	return _dash_t < 0.0 and _lock <= 0.0 and _pips >= DASH_COST and _can_move() and not _air


func airborne() -> bool:
	return _air


## Feet height above the ground under the hero (0 on the ground), in the air or on a roof.
func lift() -> float:
	if not _air and not _on:
		return 0.0
	return maxf((_air_y if _air else _feet) - ow.walk_y(ow.hero_pos.x, ow.hero_pos.z), 0.0)


## High enough that low obstacles and foes are passed over (no duel starts, no prompt shows).
func aloft() -> bool:
	return lift() >= JUMP_CLEAR


## Standing on a solid and not on the ground.
func on_top() -> bool:
	return _on and not _air


## Before a fight: down off a roof or out of the air to the nearest free ground, where both sides can stand.
func step_down() -> void:
	if not _on and not _air:
		return
	var q: Variant = find_free(ow.hero_pos)
	_relocate(q if q != null else _free_target(ow.hero_pos), "fight")


func jump_ready() -> bool:
	return not _air and _dash_t < 0.0 and _haul_t < 0.0 and carrier == null and _can_move() and ow._gather.is_empty()


## A second jump can start: in the air, the air jump not yet used.
func air_jump_ready() -> bool:
	return _air and _sink <= 0.0 and _haul_t < 0.0 and carrier == null and _air_jumps < AIR_JUMPS and _can_move() and knows_second()


## The second step in the air is learnt: from the scroll on the Proving Ground's deck (overworld_prove.gd), or worked out by
## oneself at SECOND_AGILITY. Saves from before 29 Dec 2026 know it (run.gd), and so do War and the robots.
const SECOND_AGILITY := 10
func knows_second() -> bool:
	return int((Run.data.get("feet", {}) as Dictionary).get("second", 1)) > 0 or Run.skill("agility") >= SECOND_AGILITY or ow.war != null or ow.bots != null and not Run.args_ask(["--no-second"])


## The take-off height for a speed (units per second).
func jump_height(spd: float) -> float:
	if spd <= RUN_SPEED:
		return lerpf(JUMP_STAND, JUMP_RUN, clampf(spd / RUN_SPEED, 0.0, 1.0))
	return lerpf(JUMP_RUN, JUMP_TOP, clampf((spd - RUN_SPEED) / (SPRINT_SPEED - RUN_SPEED), 0.0, 1.0))


## A person's press of the jump button. A tap makes the whole jump: letting go changes nothing (owner, 30 Dec 2026).
func press_jump() -> bool:
	if carrier != null:
		let_go(6.0)
		return true
	if ow.play != null and ow.play.press():
		return true  # one of the land's playthings took it (a drum's beat)
	if _air and _since_edge <= COYOTE and _haul_t < 0.0 and _sink <= 0.0 and _can_move():
		# Just off the edge: the jump that was meant, from the height that was left.
		_since_edge = 99.0
		_air = false
		_on = true
		_feet = maxf(_from_y, _air_y)
	var ok := try_jump()
	if not ok and _air and _vy < 0.0 and _clock > _told and not knows_second() and _air_y - ow.walk_y(ow.hero_pos.x, ow.hero_pos.z) > 1.5:
		_told = _clock + 90.0
		Run.captions.append("Your feet reach for a second step in the air and find none. The Proving Ground, by the Tower Road, used to teach it.")
	_wish = 99.0 if ok else 0.0
	return ok


## Thrown up from where the hero is (a drum, a gust): vy units a second, along the way they face at `spd` (their own speed
## if less than 0). The second jump is there to be used after it.
func launch(vy: float, spd := -1.0) -> void:
	if not _air:
		_air_y = _feet
	_air = true
	_on = false
	_dash_t = -1.0
	_haul_t = -1.0
	_from_y = _air_y
	_fall_top = _air_y
	_vy = vy
	_jump_h = maxf(jump_height(_spd / maxf(_agi, 0.01)), JUMP_STAND)
	if spd >= 0.0:
		_spd = spd
	_air_spd = maxf(_spd, AIR_MIN)
	_air_jumps = 0
	_since_edge = 99.0
	jump_peak = 0.0
	ow.hero.play(&"jump")


## `by` carries the hero from now on (see `carrier`). They count as in the air, so nothing starts a duel or a prompt.
func take(by: Object) -> void:
	if not _air:
		_air_y = _feet
		_from_y = _feet
	_air = true
	_on = false
	_dash_t = -1.0
	_haul_t = -1.0
	_vy = 0.0
	carrier = by
	ow.hero.play(&"jump")


## The carrier is done, or the hero lets go: into the air at `vy`, at the speed _spd was last given.
func let_go(vy := 0.0) -> void:
	carrier = null
	launch(vy)


func hauling() -> bool:
	return _haul_t >= 0.0


## Jump: higher the faster the hero is going (a full sprint clears the trees). Returns whether it started.
## In the air it is the double jump: up the same height as the first jump again, from where the hero is.
func try_jump() -> bool:
	if air_jump_ready():
		_air_jumps += 1
		air_jump_count += 1
		_vy = sqrt(2.0 * JUMP_GRAVITY * _jump_h)
		ow.hero.play(&"jump")
		if ow.sfx != null:
			ow.sfx.act("jump")
		jumped.emit(true)
		return true
	if not jump_ready():
		return false
	var h := jump_height(_spd / maxf(_agi, 0.01))
	_jump_h = h
	_air_spd = _spd
	_air_jumps = 0
	_air = true
	_air_y = _feet if _on else maxf(ow.hero_pos.y, ow.walk_y(ow.hero_pos.x, ow.hero_pos.z))
	_from_y = _air_y
	_on = false
	_vy = sqrt(2.0 * JUMP_GRAVITY * h)
	jump_count += 1
	jump_peak = 0.0
	_fall_top = _air_y
	_since_edge = 99.0
	ow.hero.play(&"jump")
	if ow.sfx != null:
		ow.sfx.act("jump")
	jumped.emit(false)
	return true


func sprinting() -> bool:
	return _sprinting


func speed() -> float:
	return _spd


func _can_move() -> bool:
	return ow.started and ow.hud != null and ow.hud.screen == "" and not ow._leaving and ow.duel == null and ow.war == null


## Stop all motion and states built up by moving (after a pause, a duel or a jump).
func reset_motion() -> void:
	_spd = 0.0
	_vel = Vector2.ZERO
	_run = 0.0
	_sprint = 0.0
	_sprinting = false
	_run_t = 0.0
	_dash_t = -1.0
	_dash_age = 99.0
	_in_hist.clear()
	_look = Vector2.ZERO
	_amount = 0.0
	_pace = 1.0
	_dash_moved = 0.0
	_air = false
	_vy = 0.0
	_sink = 0.0
	carrier = null
	_haul_t = -1.0
	_wish = 99.0
	_since_edge = 99.0


## ---- Blocked space. The land builds its obstacles chunk by chunk, so a test against a chunk that
## is not built yet would see nothing there. Every test below first asks whether the chunks the
## point depends on exist (_blocked looks one chunk around), and does nothing if they do not.
func chunks_ready(p: Vector3) -> bool:
	var c: Vector2i = ow.terrain._chunk_of(p)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if not ow._chunks.has(c + Vector2i(dx, dz)):
				return false
	return true


func is_free(p: Vector3) -> bool:
	return chunks_ready(p) and not ow.terrain._blocked(p) and not _warded(p)


## Whether a clan's ward keeps the hero from going to p, at any height (ward.gd). seen: it shows itself, now and then.
func _warded(p: Vector3, seen := false) -> bool:
	for s in ow.wards:
		var ward: GDScript = load("res://scripts/ward.gd")
		var key: String = ward.bars(s, Run.data.pid, Vector2(ow.hero_pos.x, ow.hero_pos.z), Vector2(p.x, p.z))
		if key == "":
			continue
		if seen and _clock >= _ward_next:
			_ward_next = _clock + WARD_AGAIN
			ward_count += 1
			ward.answer(ow, key, _air_y if _air else _feet)
			if _air:
				Run.captions.append("The ward turns you back. Break a wall and go in that way.")
		return true
	return false


## The nearest free point from min_r out to FREE_MAX, or null.
func find_free(from: Vector3, min_r := 0.0) -> Variant:
	var r := maxf(min_r, 0.0)
	while r <= FREE_MAX + 0.001:
		for i in FREE_DIRS:
			var a := TAU * float(i) / FREE_DIRS + r * 0.7
			var q := Vector3(from.x + cos(a) * r, 0, from.z + sin(a) * r)
			if is_free(q):
				return q
		r += FREE_STEP
	return null


## Move the hero to q (clearing motion). why is for the console line.
func _relocate(q: Vector3, why: String) -> void:
	var from := ow.hero_pos
	q.y = ow.walk_y(q.x, q.z)
	ow.hero_pos = q
	ow.hero.position = q
	ow._last_safe = q
	ow._stuck = 0.0
	ow._gather = {}
	ow.gather_progress = -1.0
	reset_motion()
	_on = false
	_feet = q.y
	_end_xz = Vector2(q.x, q.z)
	unstuck_count += 1
	_camera(1.0)
	print("UNSTUCK land from=%.1f,%.1f to=%.1f,%.1f why=%s" % [from.x, from.z, q.x, q.z, why])


## Where to put a hero that is in blocked space: the last safe spot if near and free, else the
## nearest free point on the rings, else that spot at any distance, else the start.
func _free_target(here: Vector3, min_r := 0.0) -> Vector3:
	var ls: Vector3 = ow._last_safe
	if is_free(ls) and Vector2(ls.x - here.x, ls.z - here.z).length() <= LAST_SAFE_MAX and Vector2(ls.x - here.x, ls.z - here.z).length() >= min_r:
		return ls
	var q: Variant = find_free(here, min_r)
	if q != null:
		return q
	if is_free(ls):
		return ls
	return Land.START


## Per frame: a hero in blocked space (or water, or out of bounds) is moved out. Not in the air:
## a jump passes over low obstacles, and its landing moves the hero off one (_land_clear).
func _safety_net() -> void:
	if ow.duel != null or _air or not chunks_ready(ow.hero_pos):
		return
	if _hit(ow.hero_pos):
		_relocate(_free_target(ow.hero_pos), "auto")


## For entry points that place the hero (a duel's end, a load, a jump): builds the land there if
## it is not yet built, then moves the hero out of blocked space. Returns whether it moved.
func settle_position(why: String) -> bool:
	if _on and Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(_end_xz) < 0.5:
		return false  # up on a roof, where nothing moved the hero
	if not chunks_ready(ow.hero_pos):
		ow.terrain._update_chunks(true)
	if not chunks_ready(ow.hero_pos) or not ow.terrain._blocked(ow.hero_pos):
		return false
	var q := _free_target(ow.hero_pos)
	if not chunks_ready(q):
		ow.hero_pos = q
		ow.terrain._update_chunks(true)
		ow.hero_pos = q
	_relocate(q, why)
	return true


## A free point near p for a position that is about to be saved (null-safe: returns p when unknown).
func free_near(p: Vector3) -> Vector3:
	if not chunks_ready(p) or not ow.terrain._blocked(p):
		return p
	var q: Variant = find_free(p)
	return q if q != null else Land.START


## The Unstuck entry of the map screen. Returns {"ok": bool, "msg": String}. Always moves the hero
## when it is allowed: to the last safe spot, else the nearest free point at least UNSTUCK_MIN away.
func manual_unstuck() -> Dictionary:
	if ow.duel != null:
		return {"ok": false, "msg": ""}
	if ow._t - _unstuck_at < UNSTUCK_COOL:
		return {"ok": false, "msg": "Unstuck again in %d seconds." % ceili(UNSTUCK_COOL - (ow._t - _unstuck_at))}
	if ow.duels._pvp_pending != "":
		return {"ok": false, "msg": "Not with a challenge pending."}
	if ow._t - float(ow.duels.last_fight_t) < UNSTUCK_FIGHT:
		return {"ok": false, "msg": "Not so soon after a fight."}
	for e in ow.ents:
		if e.type == "foe" and e.node != null and Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length() < UNSTUCK_CHASE:
			return {"ok": false, "msg": "Not with an enemy this close."}
	if not chunks_ready(ow.hero_pos):
		ow.terrain._update_chunks(true)
	var q := _free_target(ow.hero_pos, UNSTUCK_MIN)
	if Vector2(q.x - ow.hero_pos.x, q.z - ow.hero_pos.z).length() < 0.5:
		q = Land.START
	_unstuck_at = ow._t
	_relocate(q, "manual")
	return {"ok": true, "msg": "You free yourself."}


## Start a dash along the stick (or the way the hero faces). Returns whether it started.
func try_dash() -> bool:
	if not dash_ready():
		return false
	_pips -= DASH_COST
	_lock = DASH_LOCK
	_dash_t = 0.0
	_dash_age = 0.0
	dash_count += 1
	dash_stopped = false
	dash_refunded = false
	_dash_moved = 0.0
	_dash_dir = _in_dir if _amount > 0.05 else Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	ow.hero_yaw = atan2(-_dash_dir.x, -_dash_dir.z)
	ow.hero.play(&"dodge", 2, DASH_TIME + 0.1)
	ow._gather = {}
	ow.gather_progress = -1.0
	if ow.sfx != null:
		ow.sfx.act("dash")
	dashed.emit(_dash_dir)
	return true


func _refresh_stats(delta: float) -> void:
	_stat_t -= delta
	if _stat_t > 0.0 and _pips >= 0.0:
		return
	_stat_t = 1.0
	var st := Run.stats()
	_pip_max = float(st.dodge_max)
	_regen = float(st.dodge_regen)
	if _pips < 0.0:
		_pips = _pip_max
	_pips = minf(_pips, _pip_max)
	_agi = 1.0 + 0.0035 * (Run.skill("agility") - 1)


func _move_hero(delta: float) -> void:
	if ow.bots != null and ow.bots.agreal_intercept(delta):
		return
	var raw := delta
	_safety_net()
	var scripted: bool = ow.bots != null and ow.bots.agility_active()
	if ow._bot != "" and not scripted:
		_move_bot(delta)  # the old bots keep the whole frame, as they always did
		return
	delta = minf(delta, MAX_FRAME)
	var put := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(_end_xz) > 0.5
	if ow._t - _last_t > raw * 1.5 + 0.05 or put:
		put = put or _air
		reset_motion()
	if put:
		_on = false
		_feet = ow.walk_y(ow.hero_pos.x, ow.hero_pos.z)
	_refresh_stats(delta)
	var keys := Vector2.ZERO
	if not scripted:
		keys = WorldHud.move_keys(ow.stick)
		if ow.raid != null:
			keys *= ow.raid.pace()
		if ow.shots != null:
			keys *= ow.shots.pace()
		if ow.elflamps != null and not ow.elflamps.at.is_empty():
			keys = Vector2.ZERO  # drawing a sign
	_f_moved = 0.0
	_f_want = 0.0
	var n := clampi(ceili(delta / (1.0 / 60.0 if scripted else MAX_STEP)), 1, 120)
	var dt := delta / n
	for i in n:
		var stick := keys
		if scripted:
			stick = ow.bots.agility_input(dt)
		_step(dt, stick)
		if scripted:
			_camera(dt)
	_cam_done = scripted
	if _amount > 0.05:
		ow.look_cool -= delta
		if ow.look_cool <= 0.0:
			ow.cam_yaw = cam_follow(ow.cam_yaw, ow.hero_yaw, delta)
		ow._stuck = ow._stuck + delta if _f_moved < _f_want * 0.3 else 0.0
	if _air:
		ow.hero_pos.y = _air_y
	else:
		ow.hero_pos.y = lerpf(ow.hero_pos.y, _feet, clampf(delta * 12.0, 0.0, 1.0))
	ow.hero.set_walk(1.0 if _dash_t >= 0.0 else clampf(_spd / WALK_SPEED, 0.0, 1.0))
	ow.hero.set_pace(_pace)
	ow.hero.position = ow.hero_pos
	ow.hero.rotation.y = ow.hero_yaw
	_last_t = ow._t
	_end_xz = Vector2(ow.hero_pos.x, ow.hero_pos.z)


## One slice of movement. stick is the stick or keys (x right, y down), before the dead zone.
func _step(dt: float, stick: Vector2) -> void:
	_clock += dt
	_pips = minf(_pips + dt * _regen, _pip_max)
	_lock = maxf(_lock - dt, 0.0)
	_dash_age += dt
	_wish += dt
	_since_edge += dt
	var stick_len := 0.0
	var want_dir := Vector3.ZERO
	if stick.length() > 0.12:
		stick = stick.limit_length(1.0)
		stick_len = stick.length()
		var f := Vector3(-sin(ow.cam_yaw), 0, -cos(ow.cam_yaw))
		var r := Vector3(cos(ow.cam_yaw), 0, -sin(ow.cam_yaw))
		want_dir = (r * stick.x - f * stick.y).normalized()
	var has_input := stick_len > 0.05
	_amount = stick_len
	if has_input:
		_in_dir = want_dir
	if _dash_t >= 0.0:
		_step_dash(dt)
		return
	if carrier != null:
		if not is_instance_valid(carrier):
			let_go()
		elif not carrier.carry(self, dt):
			if carrier != null:
				let_go()
		else:
			_air_y = ow.hero_pos.y
			_feet = _air_y
			_fall_top = _air_y
			_from_y = _air_y
		return
	if _haul_t >= 0.0:
		_step_haul(dt)
		return
	if _air:
		_step_air(dt, has_input, want_dir)
		return
	if has_input:
		ow._gather = {}
		ow.gather_progress = -1.0
	elif not ow._gather.is_empty():
		_spd = 0.0
		_vel = Vector2.ZERO
		_run = 0.0
		_pace = 1.0
		return
	# Run and sprint states.
	var running := stick_len >= RUN_STICK
	_run = move_toward(_run, 1.0 if running else 0.0, dt / (RUN_BUILD if running else RUN_EASE))
	if not running:
		_sprinting = false
		_run_t = 0.0
	elif stick_len >= SPRINT_STICK:
		_run_t += dt
		if _run_t >= SPRINT_AFTER:
			_sprinting = true
	elif not _sprinting:
		_run_t = 0.0
	var want_yaw := ow.hero_yaw
	if has_input:
		want_yaw = atan2(-want_dir.x, -want_dir.z)
		_in_hist.append([_clock, want_yaw])
		while not _in_hist.is_empty() and _clock - float(_in_hist[0][0]) > SPRINT_TURN_WINDOW:
			_in_hist.pop_front()
		if _sprinting:
			for h in _in_hist:
				if absf(angle_difference(float(h[1]), want_yaw)) > deg_to_rad(SPRINT_TURN_LOSS):
					_sprinting = false
					_run_t = 0.0
					break
	else:
		_in_hist.clear()
	_sprint = move_toward(_sprint, 1.0 if _sprinting else 0.0, dt / (SPRINT_BUILD if _sprinting else SPRINT_EASE))
	_bog_said = maxf(0.0, _bog_said - dt)
	_on_road = 1.0 if Land.road_dist(ow.hero_pos.x, ow.hero_pos.z) < ROAD_WIDTH else 0.0
	_road = move_toward(_road, _on_road, dt * ROAD_BLEND)
	var base := lerpf(lerpf(WALK_SPEED, RUN_SPEED, _run), SPRINT_SPEED, _sprint)
	if ow.hero_pos.x > Land.EDGE_X and Land.in_bog(ow.hero_pos.x, ow.hero_pos.z):
		base *= 0.55  # the Three Nabs' bogs: knee-deep peat
		if _bog_said <= 0.0:
			Run.captions.append("Bog. Knee-deep peat: half your pace until you are out of it. Go round the dark ground.")
		_bog_said = 20.0
	if ow.get_meta("laden", false):
		base *= 0.62  # the Long Round's sack of coal (nab_race.gd)
	var road_mult := 1.0 + (ROAD_BONUS - 1.0) * _road
	var target := base * stick_len * road_mult * _agi if has_input else 0.0
	_spd = move_toward(_spd, target, (ACCEL_UP if target > _spd else ACCEL_DOWN) * dt)
	# Heading.
	if has_input:
		if _spd < TURN_SNAP_SPEED:
			ow.hero_yaw = want_yaw
		else:
			var rate := lerpf(lerpf(TURN_WALK, TURN_RUN, _run), TURN_SPRINT, _sprint)
			ow.hero_yaw += clampf(angle_difference(ow.hero_yaw, want_yaw), -deg_to_rad(rate) * dt, deg_to_rad(rate) * dt)
	# Move along the heading.
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	var step := fwd * _spd * dt
	var moved := _try_move(step)
	_stand()
	_f_want += target * dt
	_f_moved += moved
	if ow.sfx != null and ow.sfx.stride(moved, _spd):
		ow.sfx.step(surface(), _spd)
	if step.length() > 0.0001 and moved < step.length() * SLIDE_BLOCK_FRAC:
		# Mostly blocked: bleed the speed (by time, not by frame), and lose a sprint.
		_spd = move_toward(_spd, moved / dt, BLOCK_DECEL * dt)
		if _sprinting:
			_sprinting = false
			_run_t = 0.0
	_vel = Vector2(fwd.x, fwd.z) * _spd
	var rel := _spd / WALK_SPEED / _agi
	_pace = clampf(rel, 1.0, 2.5)
	var counted := minf(moved, XP_SPEED_CAP * dt)
	_walked += counted
	xp_dist += counted
	if _walked >= AGILITY_XP_DIST:
		_walked = 0.0
		Run.train("agility", AGILITY_XP)


## Move by step with the obstacle test on each axis. Returns the distance moved.
## It goes in pieces of at most SUBSTEP units, whatever the speed or the frame rate. A piece that
## is blocked is tried again at a half, a quarter and an eighth, so the hero ends up at the
## obstacle and not up to a piece short of it.
func _try_move(step: Vector3, stop_on_block := false) -> float:
	var before := ow.hero_pos
	var n := clampi(ceili(Vector2(step.x, step.z).length() / SUBSTEP), 1, 64)
	var piece := step / n
	for i in n:
		if not stop_on_block and _hit(ow.hero_pos + piece):
			# Along a building's side the step turns with the wall, whichever way the building stands.
			var v: Vector3 = ow.terrain.slide(ow.hero_pos, piece, _air_y if _air else _feet)
			if v != Vector3.ZERO and not _hit(ow.hero_pos + v):
				ow.hero_pos += v
				continue
		var a := _advance(Vector3(piece.x, 0, 0))
		var b := _advance(Vector3(0, 0, piece.z))
		if (not a and not b) or (stop_on_block and (not a or not b)):
			break
	return Vector2(ow.hero_pos.x - before.x, ow.hero_pos.z - before.z).length()


## Move along one axis by v, or as far as halving gets. Returns whether the whole of v was made.
func _advance(v: Vector3) -> bool:
	if v == Vector3.ZERO:
		return true
	if not _hit(ow.hero_pos + v):
		ow.hero_pos += v
		return true
	var h := v * 0.5
	for k in 3:
		if not _hit(ow.hero_pos + h):
			ow.hero_pos += h
		h *= 0.5
	return false


## Whether the hero may not be at p, at the height the feet are now. JUMP_CLEAR or more above the ground at p, only what
## is higher than the feet stops them, and the map's edges.
func _hit(p: Vector3) -> bool:
	if _warded(p, true) or _in_boss(p):
		return true
	if not _air and not _on:
		return ow.terrain._blocked(p)
	var y := _air_y if _air else _feet
	var high := y - ow.walk_y(p.x, p.z) >= JUMP_CLEAR
	return ow.terrain._blocked(p, JUMP_TALL_R if high else 0.0, y, _air or high)


## A quest's boss standing on the land (Big Gaz) is walked round, not through. A step away from him is always free, so
## nobody who begins inside him is held.
func _in_boss(p: Vector3) -> bool:
	var v: Variant = ow.near.get("node") if ow.near.get("type", "") == "qfoe" else null
	if v == null or not is_instance_valid(v):
		return false
	var at: Vector3 = ow.near.pos
	var was := Vector2(ow.hero_pos.x - at.x, ow.hero_pos.z - at.z).length()
	var now := Vector2(p.x - at.x, p.z - at.z).length()
	return now < 0.6 * absf((v as Node3D).scale.y) + 0.3 and now < was


## After a step on foot: what holds the hero now. Off the edge of a roof, a wall or a rock, a fall begins; the double jump
## is still there to be used.
func _stand() -> void:
	var x := ow.hero_pos.x
	var z := ow.hero_pos.z
	var ground := ow.walk_y(x, z)
	var top: float = ow.terrain.top_under(x, z, _feet if _on else ground)
	if _on and maxf(ground, top) < _feet - DROP:
		_on = false
		_air = true
		_air_y = _feet
		_from_y = _feet
		_vy = 0.0
		_dash_t = -1.0
		_air_jumps = 0
		_since_edge = 0.0
		_jump_h = jump_height(_spd / maxf(_agi, 0.01))
		_air_spd = _spd
		_fall_top = _air_y
		jump_peak = 0.0
		ow.hero.play(&"jump")
		return
	_on = top > ground
	_feet = maxf(ground, top)
	if not _on:
		_bank = Vector3(x, ground, z)


## In the water: the hero goes under where they fell, then stands on the bank they left.
func _splash() -> void:
	_sink = SINK_TIME
	_spd = 0.0
	_vel = Vector2.ZERO
	_vy = 0.0
	dunk_count += 1
	if ow.sfx != null:
		ow.sfx.act("land_heavy")
	Run.captions.append("Into the drink. You haul yourself back to the bank.")


func _climb_out() -> void:
	var q := _bank
	if q == Vector3.INF or not is_free(q):
		q = _free_target(q if q != Vector3.INF else ow.hero_pos)
	q.y = ow.walk_y(q.x, q.z)
	ow.hero_pos = q
	reset_motion()
	_on = false
	_feet = q.y
	_end_xz = Vector2(q.x, q.z)
	ow.hero.play(&"land")


## One slice in the air: keep the take-off speed, turn a little toward the stick, fall, land.
func _step_air(dt: float, has_input: bool, want_dir: Vector3) -> void:
	if _sink > 0.0:
		_sink -= dt
		_air_y -= SINK_SPEED * dt
		if _sink <= 0.0:
			_climb_out()
		return
	if has_input:
		var want_yaw := atan2(-want_dir.x, -want_dir.z)
		var r := deg_to_rad(JUMP_TURN) * dt
		var off := angle_difference(ow.hero_yaw, want_yaw)
		if absf(off) > deg_to_rad(110.0) and _spd > TURN_SNAP_SPEED:
			_spd = move_toward(_spd, 0.0, AIR_BRAKE * dt)
		elif _spd <= TURN_SNAP_SPEED:
			ow.hero_yaw = want_yaw
			_spd = move_toward(_spd, AIR_MIN, AIR_GAIN * dt)
			_air_spd = AIR_MIN
		else:
			ow.hero_yaw += clampf(off, -r, r)
			_spd = move_toward(_spd, maxf(_air_spd, AIR_MIN), AIR_GAIN * dt)
	else:
		_spd = move_toward(_spd, 0.0, AIR_BRAKE * dt)
	var fwd := Vector3(-sin(ow.hero_yaw), 0, -cos(ow.hero_yaw))
	var step := fwd * _spd * dt
	var moved := _try_move(step)
	if step.length() > 0.0001 and moved < step.length() * SLIDE_BLOCK_FRAC:
		if has_input and _vy < HAUL_VY and _haul(fwd):
			return
		_spd = move_toward(_spd, moved / dt, BLOCK_DECEL * dt)
	_f_want += moved
	_f_moved += moved
	_vel = Vector2(fwd.x, fwd.z) * _spd
	var counted := minf(moved, XP_SPEED_CAP * dt)
	_walked += counted
	xp_dist += counted
	_vy -= JUMP_GRAVITY * dt
	var x := ow.hero_pos.x
	var z := ow.hero_pos.z
	if _vy > 0.0 and _air_y + _vy * dt + Solids.HEAD > ow.terrain.ceiling(x, z, _air_y):
		_vy = 0.0  # the head meets a roof from inside
	# What can hold the hero is judged from where the feet were, so a fast fall does not pass through a roof.
	var under := ow.walk_y(x, z)
	var top: float = ow.terrain.top_under(x, z, _air_y)
	var ground := maxf(under, top)
	_air_y += _vy * dt
	_fall_top = maxf(_fall_top, _air_y)
	jump_peak = maxf(jump_peak, _air_y - ground)
	if _air_y <= ground:
		_air_y = ground
		if _vy <= 0.0:
			if top <= under and Land.is_water(x, z):
				_splash()
			else:
				_on = top > under
				_feet = ground
				_land()
	elif _air_y - ground < JUMP_CLEAR:
		_land_clear()
	ow.hero_pos.y = _air_y


## The top the hero could take hold of ahead of them, or nothing: a solid's, higher than a step and no more than HAUL over
## the feet, with room to stand on it. Begins the climb and returns whether it did.
func _haul(fwd: Vector3) -> bool:
	for r: float in [0.25, HAUL_IN]:
		var q := ow.hero_pos + fwd * r
		var top: float = ow.terrain.top_under(q.x, q.z, _air_y + HAUL - Solids.STEP)
		if top <= _air_y + 0.05 or top <= ow.walk_y(q.x, q.z):
			continue
		var to := ow.hero_pos + fwd * maxf(r, HAUL_IN)
		if ow.terrain.top_under(to.x, to.z, top) < top - 0.3:
			to = q
		if _warded(to) or not Land.in_bounds(to.x, to.z) or ow.terrain._blocked(to, JUMP_TALL_R, top, true):
			continue
		_haul_from = Vector3(ow.hero_pos.x, _air_y, ow.hero_pos.z)
		_haul_to = Vector3(to.x, maxf(ow.terrain.top_under(to.x, to.z, top), top - 0.3), to.z)
		_haul_t = 0.0
		_vy = 0.0
		haul_count += 1
		ow.hero.play(&"land")
		if ow.sfx != null:
			ow.sfx.act("land")
		return true
	return false


## Up first, then over the edge.
func _step_haul(dt: float) -> void:
	_haul_t += dt
	var u := clampf(_haul_t / HAUL_TIME, 0.0, 1.0)
	_air_y = lerpf(_haul_from.y, _haul_to.y, minf(u * 1.5, 1.0))
	var over := smoothstep(0.45, 1.0, u)
	ow.hero_pos.x = lerpf(_haul_from.x, _haul_to.x, over)
	ow.hero_pos.z = lerpf(_haul_from.z, _haul_to.z, over)
	ow.hero_pos.y = _air_y
	if u < 1.0:
		return
	_haul_t = -1.0
	_air = false
	_vy = 0.0
	_on = true
	_feet = _haul_to.y
	_spd = minf(_spd, WALK_SPEED)
	landed.emit(0.0, _spd)
	if _wish <= EARLY:
		press_jump()


## Coming down below JUMP_CLEAR inside a low obstacle (a tree trunk, a rock): step off it to the
## nearest free point (a short move: these are at most about 2 units across).
func _land_clear() -> void:
	if not chunks_ready(ow.hero_pos) or not ow.terrain._blocked(ow.hero_pos, 0.0, _air_y, true):
		return
	var q: Variant = find_free(ow.hero_pos)
	if q == null:
		return
	ow.hero_pos.x = q.x
	ow.hero_pos.z = q.z
	land_nudges += 1


func _land() -> void:
	var fell := _fall_top - _air_y
	_dip_v -= minf(-_vy * DIP, DIP_MAX) * 14.0
	_air = false
	_vy = 0.0
	ow.hero_pos.y = _air_y
	if not _on:
		_land_clear()
		_feet = ow.walk_y(ow.hero_pos.x, ow.hero_pos.z)
	if fell > HEAVY_FALL and _spd >= ROLL_SPEED and _amount > 0.05:
		roll_count += 1
		ow.hero.play(&"dodge", 2, 0.36)
	else:
		ow.hero.play(&"land")
		if fell > HEAVY_FALL:
			_spd *= HEAVY_KEEP
	if ow.sfx != null:
		ow.sfx.act("land_heavy" if fell > HEAVY_FALL else "land")
	landed.emit(fell, _spd)
	if not _on:
		ow.interaction.drop_attack(_from_y - _feet)
	if _wish <= EARLY and not _air and carrier == null:
		press_jump()


## What the feet are on, for the footsteps: the bridge is wood, the village and stony lands are stone,
## a road is dirt, the rest grass or dirt by the land.
func surface() -> String:
	var x := ow.hero_pos.x
	var z := ow.hero_pos.z
	if Land.on_bridge(x, z):
		return "wood"
	var b := Land.biome(x, z)
	if b in ["village", "spa", "quarry", "ruins", "brim", "cove"]:
		return "stone"
	if b in ["forest", "ashlands", "moor", "strid", "edge"] or Land.road_dist(x, z) < ROAD_WIDTH + 0.6:
		return "dirt"
	return "grass"


func _dash_ease(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)


func _step_dash(dt: float) -> void:
	var u0 := clampf(_dash_t / DASH_TIME, 0.0, 1.0)
	_dash_t += dt
	var u1 := clampf(_dash_t / DASH_TIME, 0.0, 1.0)
	var dist := DASH_DIST * (_dash_ease(u1) - _dash_ease(u0))
	var moved := _try_move(_dash_dir * dist, true)
	_stand()
	_dash_moved += moved
	_vel = Vector2(_dash_dir.x, _dash_dir.z) * (dist / dt)
	_pace = 2.5
	if dist > 0.0001 and moved < dist * DASH_STOP_FRAC:
		dash_stopped = true
		_dash_t = -1.0
	elif _dash_t >= DASH_TIME:
		_dash_t = -1.0
	if _dash_t < 0.0:
		if _dash_moved < DASH_MIN_MOVE:
			# A dash that could not go anywhere costs nothing.
			_pips = minf(_pips + DASH_COST, _pip_max)
			_lock = 0.0
			dash_refunded = true
		# Carry on in the dash direction at the speed held before it.
		_vel = Vector2(_dash_dir.x, _dash_dir.z) * _spd


## The old way, kept for the tour and gather bots: instant speed, no sprint, no dash.
func _move_bot(delta: float) -> void:
	var dir: Vector3 = ow.bots._bot_dir(delta)
	var amount := minf(dir.length(), 1.0)
	if amount > 0.05:
		ow._gather = {}
		ow.gather_progress = -1.0
		_pace = 1.0
		var speed := SPEED * (1.0 + 0.0035 * (Run.skill("agility") - 1))
		var step := dir.limit_length(1.0) * speed * delta
		var before := ow.hero_pos
		if not ow.terrain._blocked(ow.hero_pos + Vector3(step.x, 0, 0)):
			ow.hero_pos.x += step.x
		if not ow.terrain._blocked(ow.hero_pos + Vector3(0, 0, step.z)):
			ow.hero_pos.z += step.z
		var moved := Vector2(ow.hero_pos.x - before.x, ow.hero_pos.z - before.z).length()
		ow._stuck = ow._stuck + delta if moved < step.length() * 0.3 else 0.0
		_walked += moved
		if _walked >= 40.0:
			_walked = 0.0
			Run.train("agility", 8)
		ow.hero_yaw = lerp_angle(ow.hero_yaw, atan2(-dir.x, -dir.z), minf(delta * 10.0, 1.0))
		ow.look_cool -= delta
		if ow.look_cool <= 0.0:
			ow.cam_yaw = cam_follow(ow.cam_yaw, ow.hero_yaw, delta)
	else:
		_pace = 1.0
	_spd = 0.0
	_vel = Vector2.ZERO
	_on = false
	_feet = ow.walk_y(ow.hero_pos.x, ow.hero_pos.z)
	ow.hero_pos.y = lerpf(ow.hero_pos.y, ow.walk_y(ow.hero_pos.x, ow.hero_pos.z), clampf(delta * 12.0, 0.0, 1.0))
	ow.hero.set_walk(amount)
	ow.hero.set_pace(_pace)
	ow.hero.position = ow.hero_pos
	ow.hero.rotation.y = ow.hero_yaw


## world.gd cam_follow (why: there), written here so that the land does not load the tower. war.gd asks for it too.
func cam_follow(cam: float, hero: float, delta: float) -> float:
	var off := rad_to_deg(absf(angle_difference(cam, hero)))
	return lerp_angle(cam, hero, minf(delta * 1.1 * (1.0 - smoothstep(100.0, 140.0, off)), 1.0))


func _update_camera(delta: float) -> void:
	if _cam_done:
		_cam_done = false
		return
	_camera(delta)


## The least of the way from the hero to `at` the camera keeps: CAM_LEAST from them, in the wall at their back if it must
## be, where the drawn land thins out round the lens (overworld_dress.gd look_through). The plain land of the phone tier
## does not: 0 there, and the camera comes up as close as it has to.
const CAM_LEAST := 2.9
func _least(at: Vector3) -> float:
	return minf(1.0, CAM_LEAST / maxf(0.01, Vector2(at.x - ow.hero_pos.x, at.z - ow.hero_pos.z).length())) if Kit.dressed() else 0.0


var _talk_shift := Vector3.ZERO
var _talk_angle := 0.0
var _speaker: Node3D
var _rest_yaw := 0.0
var _talk_gear: Array[Node3D] = []
var _talking := false
var _arms_due := 0.0


## Only hide equipped models that were visible when the conversation began.
## Never toggle the invisible stand-in or change the inventory or grip.
func _lower_arms(actor: Node3D) -> void:
	for item in actor.find_children("MJ*", "Node3D", true, false):
		if item.name in [&"MJWeapon", &"MJSecond", &"MJOffhand"] and item.visible:
			_talk_gear.append(item)
			item.hide()


func _end_conversation() -> void:
	for item in _talk_gear:
		if is_instance_valid(item):
			item.show()
	_talk_gear.clear()
	_talking = false


## Frame both speakers above the paper. Leave the player's camera heading alone.
func _conversation(delta: float) -> Vector3:
	var shift := Vector3.ZERO
	var turn := 0.0
	var person: Node3D
	var ease := 1.0 - exp(-8.0 * delta)
	if ow.started and ow.hud != null and ow.hud.screen == "talk" and ow.near.get("type", "") in ["npc", "smith"]:
		var anchor: Node3D = ow.near.get("node")
		var to: Vector3 = ow.near.pos - ow.hero_pos
		to.y = 0.0
		if is_instance_valid(anchor) and anchor.has_meta("speaker") and to.length_squared() > 0.01:
			person = anchor.get_meta("speaker")
			# Keep a clear sight line if the two heads would overlap. Offset only
			# the view, not movement or the player's heading, and use normal wall checks.
			var angle := wrapf(ow.cam_yaw - atan2(-to.x, -to.z), -PI * 0.5, PI * 0.5)
			turn = (-1.0 if angle < 0.0 else 1.0) * maxf(0.0, deg_to_rad(34.0) - absf(angle))
			shift = to.limit_length(4.0) * 0.46 + Vector3.DOWN * 0.62
			ow.hero_yaw = lerp_angle(ow.hero_yaw, atan2(-to.x, -to.z), ease)
			ow.hero.rotation.y = ow.hero_yaw
			if person != _speaker and is_instance_valid(_speaker):
				_speaker.rotation.y = _rest_yaw
				_end_conversation()
			if not _talking:
				_talking = true
				_arms_due = 0.0
			# Again and again: a figure still putting its things on when the talk began takes up the blade in the middle of it.
			_arms_due -= delta
			if _arms_due <= 0.0:
				_arms_due = 0.25
				_lower_arms(ow.hero)
				_lower_arms(person)
			if person != _speaker:
				_rest_yaw = person.rotation.y
			person.rotation.y = lerp_angle(person.rotation.y, atan2(to.x, to.z), ease)
	if person == null and _talking:
		_end_conversation()
	if person == null and is_instance_valid(_speaker):
		_speaker.rotation.y = lerp_angle(_speaker.rotation.y, _rest_yaw, ease)
		if absf(angle_difference(_speaker.rotation.y, _rest_yaw)) > 0.005:
			person = _speaker
		else:
			_speaker.rotation.y = _rest_yaw
	_speaker = person
	_talk_angle = lerpf(_talk_angle, turn, 1.0 - exp(-5.5 * delta))
	_talk_shift = _talk_shift.lerp(shift, ease)
	return _talk_shift


func _camera(delta: float) -> void:
	var showcase: bool = ow.hud != null and ow.hud.screen in ["bag", "shop"]
	var moving: bool = ow.started and ow.hud != null and ow.hud.screen == "" and not ow._leaving
	var yaw := ow.cam_yaw + (Look.title_yaw(ow._t) if not ow.started else 0.0)
	_aside = lerpf(_aside, 1.0 if aside else 0.0, clampf(delta * 4.0, 0.0, 1.0))
	aside = false
	var framing := _conversation(delta)
	yaw += _aside * ASIDE_TURN + _talk_angle
	var back := Vector3(sin(yaw), 0, cos(yaw))
	# Look-ahead: the view leans toward where the hero is going.
	var ahead := (_vel * LOOK_TIME).limit_length(LOOK_MAX) if moving and not showcase else Vector2.ZERO
	if delta >= 1.0:
		_look = ahead
	else:
		_look = _look.lerp(ahead, clampf(delta * LOOK_EASE, 0.0, 1.0))
	var lean := Vector3(_look.x, 0, _look.y) + framing
	# The widening follows the sprint only while the view is live: with a screen open or the stick
	# idle it eases back to the base, and a reset (delta of 1 or more) puts it there at once.
	var live: bool = moving and not showcase and _amount > 0.05
	var sprint_want := _sprint if live else 0.0
	if delta >= 1.0:
		_cam_sprint = sprint_want
	else:
		_cam_sprint = lerpf(_cam_sprint, sprint_want, clampf(delta * CAM_SPRINT_EASE, 0.0, 1.0))
	var sprint := _cam_sprint
	var kick := 0.0
	if moving and not showcase and _dash_age < FOV_DASH_IN + FOV_DASH_OUT:
		kick = _dash_age / FOV_DASH_IN if _dash_age < FOV_DASH_IN else 1.0 - (_dash_age - FOV_DASH_IN) / FOV_DASH_OUT
	var d := 3.3 if showcase else lerpf(CAM_DIST, CAM_DIST_SPRINT, sprint) + minf(lift() * CAM_AIR_BACK, CAM_AIR_MAX)
	var want := ow.hero_pos + lean + back * d + Vector3(0, 1.35 if showcase else 3.3 - Look.cam_drop() + _aside * ASIDE_UP, 0)
	var tight := false  # a camp's wall is nearer at the hero's back than the camera comes: it looks through it
	if not showcase:
		# Pulled in before a house or the town wall: nearer but as high, so it looks down over the hero instead of up its back.
		var k: float = ow.terrain.clear_line(ow.hero_pos, want)
		tight = ow.terrain.camp_wall < _least(want)
		# A cliff of real ground behind the hero (Malhollow's plateau, Gordle Scar's walls) is a wall too: the camera would
		# stand inside it, or be lifted to its top and look down through rock. It stays on the hero's side of the rise.
		# (Looked for after the least distance is kept, and stronger than it: nearer than usual beats inside the rock.)
		k = maxf(k, _least(want))
		for i in range(1, 17):
			var f := i / 16.0
			if f > k:
				break
			if Land.height(lerpf(ow.hero_pos.x, want.x, f), lerpf(ow.hero_pos.z, want.z, f)) > ow.hero_pos.y + CAM_CLIFF:
				k = maxf((i - 1) / 16.0, 0.1)
				break
		want = Vector3(ow.hero_pos.x + (want.x - ow.hero_pos.x) * k, want.y, ow.hero_pos.z + (want.z - ow.hero_pos.z) * k)
		if k < 1.0:
			# Brought right up to the hero's back it comes down too: over a shoulder, not straight down on their hair.
			want.y = minf(want.y, ow.hero_pos.y + 1.7 + Vector2(want.x - ow.hero_pos.x, want.z - ow.hero_pos.z).length())
	want.y = maxf(want.y, Land.height(want.x, want.z) + 1.0)
	if _on or _air:
		want.y = maxf(want.y, float(ow.terrain.top_under(want.x, want.z, want.y)) + 1.0)  # not in the roof the hero is on
		if _on:
			# Down one side of a roof with the camera on the other: high enough to see over the ridge between.
			var from := ow.hero_pos + Vector3(0, 0.8, 0)
			var over := want.y
			for k: float in [0.35, 0.55, 0.75, 0.9]:
				var p := from.lerp(want, k)
				var top: float = ow.terrain.top_under(p.x, p.z, want.y)
				if top > p.y - 0.4:
					over = maxf(over, from.y + (top + 0.4 - from.y) / k)
			want.y = minf(over, want.y + 2.2)
	elif not showcase:
		want.y = minf(want.y, maxf(float(ow.terrain.eave_over(want.x, want.z)) - 0.7, ow.hero_pos.y + 1.9))  # beside a house: under its eaves, not in them
	# The cel title: low behind the heir and looking up, so roofs, keep and moon fill the view under the name.
	var up := 0.0
	if not ow.started and Look.cel():
		want.y = maxf(ow.hero_pos.y + 1.5, Land.height(want.x, want.z) + 0.8)
		up = 1.18
	ow.cam.position = ow.cam.position.lerp(want, clampf(delta * (CAM_FOLLOW + CAM_FOLLOW_RUN * _run), 0.0, 1.0))
	if ow.started and not showcase:
		ow.cam.set_meta(&"walks", Engine.get_process_frames())  # who stands at the lens is not drawn (rig_visual.gd)
		# Behind a dash or a landing the camera is still on its way: it may not go there through a house or the town wall.
		var at: Vector3 = ow.cam.position
		var k: float = ow.terrain.clear_line(ow.hero_pos, at, 0.0)
		if Kit.dressed():
			Kit.dress().look_through(tight or k < _least(at))
		k = maxf(k, _least(at))
		if k < 1.0:
			ow.cam.position = Vector3(lerpf(ow.hero_pos.x, at.x, k), at.y, lerpf(ow.hero_pos.z, at.z, k))
	# The knees and the view give a little at a landing, then come back up.
	if delta < 1.0:
		var h := minf(delta, 0.05)
		_dip_v += (-_dip * 180.0 - _dip_v * 20.0) * h
		_dip = clampf(_dip + _dip_v * h, -DIP_MAX, DIP_MAX)
	else:
		_dip = 0.0
		_dip_v = 0.0
	lean.y += _dip
	ow.cam.look_at(ow.hero_pos + lean + Vector3(0, 1.15 if showcase else 1.6 + Look.cam_lift() + up, 0))
	ow.cam.fov = lerpf(lerpf(FOV, FOV_SPRINT, sprint), FOV_DASH, kick)
	ow.cam.h_offset = lerpf(ow.cam.h_offset, 1.45 if showcase else 1.3 if up > 0.0 else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if ow._show_light:
		ow._show_light.visible = showcase
