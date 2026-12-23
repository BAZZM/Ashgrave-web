extends "res://scripts/dungeon_piece_verb.gd"
## A counterweight gate: a clash against a weight. The hero takes the chain and mashes, with the blade lock's balance and
## numbers (Tune.READ lock_*): each press lifts lock_push, the weight pulls back lock_drain a second, and it is settled
## at the top, at the bottom, or by which half it stands in after lock_time. Stand it beside the door it lifts; the door
## waits on "piece:<id>". Data:
##   link     the link whose door rises with the chain
##   weight   times lock_drain (1): a foe's own speed in a lock
##   rank     "guardian": the pull grows by up to lock_rage as it nears the top, as a dying guardian's does
##   swing    seconds of the weight's swing (0: it hangs still). Taken as it rings at the bottom, inside the parry
##            window, the clash starts from lock_perfect instead of lock_start, as after a perfect parry
## Lost: it drops, and the fact "noise:<id>" is set (dungeon_piece_sleeper.gd wakes on it). Won: it holds.

## The share of the pull each lost lift takes off the next (to 0.6 of it).
const EASE := 0.08

## The balance, as Duel.lock: -1 when nobody holds the chain.
var _lock := -1.0
var _time := 0.0
var _low := 1.0
var _presses := 0
var _swing := 0.0
var _rung := false
var _weight: Node3D
var _spark := 0.0
var _press_t := 0.0
var _from := 0.5


func setup(_dungeon, _data: Dictionary) -> void:
	if not dg.build.models(self, [["hall_counterweight_frame", Transform3D.IDENTITY]], false):
		boxes(self, [[Vector3(0.22, 3.2, 0.22), Vector3(-0.6, 1.6, 0)], [Vector3(0.22, 3.2, 0.22), Vector3(0.6, 1.6, 0)], [Vector3(1.7, 0.2, 0.3), Vector3(0, 3.2, 0)]], dg.build.mat("wood"))
	_weight = Node3D.new()
	add_child(_weight)
	if not dg.build.models(_weight, [["hall_counterweight", Transform3D.IDENTITY]]):
		boxes(_weight, [[Vector3(0.75, 0.7, 0.5), Vector3.ZERO]], dg.build.mat("stone"))
		boxes(_weight, [[Vector3(0.05, 3.0, 0.05), Vector3(0, 1.85, 0)], [Vector3(0.8, 0.08, 0.55), Vector3(0, 0.12, 0)]], dg.build.mat("gold"))
	_hang(1.0 if solved() else 0.0)


## The weight sinks as the gate rises: `k` 0 (shut) to 1 (open).
func _hang(k: float) -> void:
	_weight.position.y = lerpf(2.3, 0.45, clampf(k, 0.0, 1.0))
	var link: Dictionary = dg.plan.links.get(str(data.get("link", "")), {})
	if not solved() and not link.is_empty():
		dg.build.door_lift(link.id, clampf(k, 0.0, 1.0))


func near_prompt() -> String:
	return "" if solved() or _lock >= 0.0 else "LIFT"


func _swing_time() -> float:
	return float(data.get("swing", 0.0))


func interact() -> void:
	var r: Dictionary = Tune.READ
	begin_clock()
	var left := _swing_time() - _swing
	var perfect: bool = _swing_time() > 0.0 and left <= windows(_swing_time())[0]
	if _swing_time() > 0.0:
		answers.append(roundi(left * 1000.0))
	_lock = float(r.lock_perfect if perfect else r.lock_start)
	_from = _lock
	_low = _lock
	_time = float(r.lock_time)
	_presses = 0
	dg.grab(self)
	face(global_position, 1.0)
	dg.hero.play(&"block")
	dg.sfx.layer("L3")
	dg.ui.help(id, "MASH!  TAP TAP TAP" if Look.touch() else "MASH!  CLICK OR SPACE")
	_show()


func _show() -> void:
	dg.ui.bar(id, _lock, {"label": "LIFT", "color": Read.BONE, "lo": 0.5, "hi": 1.0})
	_hang(_lock)


func on_mash() -> void:
	if _lock < 0.0:
		return
	_presses += 1
	_lock += float(Tune.READ.lock_push)
	dg.sfx.play("clang", -8.0, 0.04, 0.8 + 0.6 * _lock)
	Input.vibrate_handheld(12)
	if _lock >= 1.0:
		_end(true)


## A drag is a press too, as in a clash.
func on_swipe(_letter: String) -> void:
	on_mash()


func tick(delta: float) -> void:
	if solved():
		return
	if _lock < 0.0:
		_sway(delta)
		return
	var r: Dictionary = Tune.READ
	var pull := float(r.lock_drain) * float(data.get("weight", 1.0))
	if str(data.get("rank", "")) == "guardian":
		pull *= 1.0 + float(r.lock_rage) * clampf(_lock, 0.0, 1.0)
	# A gate is not a lockout: every drop slips the chain a notch.
	_lock -= pull * maxf(1.0 - EASE * tries, 0.6) * delta
	_low = minf(_low, _lock)
	_time -= delta
	_spark -= delta
	if _spark <= 0.0:
		_spark = 0.36
		dg.sfx.play("step_wood", -14.0, 0.1, 0.7)
	if _lock <= 0.0:
		_end(false)
	elif _time <= 0.0:
		_end(_lock >= 0.5)
	else:
		_show()


## The weight at rest, or swinging: it rings when taking it now is taking it well.
func _sway(delta: float) -> void:
	var span := _swing_time()
	if span <= 0.0:
		return
	_swing += delta
	if _swing >= span:
		_swing -= span
		_rung = false
	var near_: bool = Vector2(dg.hero_pos.x - position.x, dg.hero_pos.z - position.z).length() < 4.0
	if not _rung and span - _swing <= windows(span)[0]:
		_rung = true
		if near_:
			ting()
	_weight.rotation.z = 0.22 * cos(TAU * _swing / span)
	_weight.position.y = 2.3 + 0.25 * cos(TAU * _swing / span)


func _end(won: bool) -> void:
	var r: Dictionary = Tune.READ
	var close := _low <= float(r.lock_close) or _time <= float(r.lock_close_time)
	var held := float(r.lock_time) - _time
	_lock = -1.0
	_weight.rotation.z = 0.0
	dg.ui.clear(id)
	dg.release(self)
	dg.hero.play(&"idle")
	var more := {"start": _from, "low": snappedf(_low, 0.01), "held": snappedf(held, 0.01), "rate": snappedf(_presses / maxf(held, 0.05), 0.1), "close": close, "weight": data.get("weight", 1.0)}
	if won:
		dg.sfx.layer("L4")
		if close:
			slow(0.3, 0.6)
		_hang(1.0)
		log_line("solved", more)
		solve()
		return
	dg.sfx.play("slam", 0.0, 0.05)
	if Look.cel():
		Fx.shockwave(dg, global_position, 2.2)
	_hang(0.0)
	wrong()
	log_line("dropped", more)
	dg.set_fact("noise:" + id)


## Let go (ESC, or a foe came): in the upper half it only comes down; in the lower it is lost, as when time runs out.
func on_cancel() -> void:
	if _lock >= 0.5:
		_lock = -1.0
		_hang(0.0)
		dg.ui.clear(id)
		dg.hero.play(&"idle")
		dg.sfx.play("block", -4.0)
	elif _lock >= 0.0:
		_end(false)
	dg.release(self)


## Eight presses a second, as a quick hand; with --hallmiss, none.
func bot_hint() -> Dictionary:
	if solved():
		return {}
	if _lock < 0.0:
		_press_t = clock() + (99.0 if slip_now() else 0.0)
		if _swing_time() > 0.0 and not dg.bot.errs(self) and dg.near.get("id", "") == id and _swing_time() - _swing > 0.2:
			return {"do": "wait"}
		return {"do": "use"}
	if clock() < _press_t:
		return {"do": "wait"}
	_press_t = clock() + dg.bot.mash_time(self)
	dg.input_mash()
	return {"do": "wait"}


## Whether the lift about to begin is to be lost (asked every step, so it is not used up here).
func slip_now() -> bool:
	return tries < slips
