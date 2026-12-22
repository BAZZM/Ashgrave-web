extends "res://scripts/dungeon_piece.gd"
## TEST ONLY (hall `test_log`): a beat to press on, there to prove the balance log. A weight swings past every `period` s;
## `hits` presses in a row must each land within `window` s of it, before or after. A miss is a failed try. It prints
## each press the way a timed piece should: early (+) or late (-) of the moment, in ms. `own`: the robot's presses come
## from here (dg.bot.hand) and not from the hint, as a balance log's do.

var _t := 0.0
var _n := 0
var _try := 1
var _held := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	dg.build.box(self, Vector3(0.5, 1.2, 0.5), Vector3(0, 0.6, 0), "seal")


func near_prompt() -> String:
	return "" if solved() else "WATCH"


func interact() -> void:
	_t = 0.0
	_n = 0
	_held = 0.0
	dg.grab(self)


func _period() -> float:
	return float(data.get("period", 1.6))


func tick(delta: float) -> void:
	if dg.grabbed() != self:
		return
	_t += delta
	_held += delta
	dg.ui.bar(id, fmod(_t, _period()) / _period(), {"mark": true})
	if dg.bot != null and data.get("own", false) and _period() - _t <= dg.bot.hand(self, 0.025, _n):
		on_mash()
	elif _t > _period() + float(data.window):
		_miss("no_answer")


func _miss(why: String) -> void:
	print("HALL piece=%s type=%s try=%d ok=0 why=%s hits=%d" % [id, data.type, _try, why, _n])
	_try += 1
	on_cancel()
	dg.failed(self)


func on_mash() -> void:
	var early := _period() - _t
	var ms := int(round(early * 1000.0))
	var ok := absf(early) <= float(data.window)
	print("HALL piece=%s type=%s press=%d margin=%d window=%d in=%d" % [id, data.type, _n + 1, ms, int(float(data.window) * 1000.0), int(ok)])
	if not ok:
		_miss("early" if early > 0.0 else "late")
		return
	_n += 1
	_t = -early
	if _n >= int(data.get("hits", 3)):
		print("HALL piece=%s type=%s try=%d ok=1 time=%.1f" % [id, data.type, _try, _held])
		on_cancel()
		solve()


func on_cancel() -> void:
	dg.ui.clear(id)
	dg.release(self)


func bot_hint() -> Dictionary:
	if solved():
		return {}
	if dg.grabbed() == self and data.get("own", false):
		return {"do": "wait"}
	return {"do": "mash", "in": maxf(_period() - _t, 0.0)} if dg.grabbed() == self else {"do": "use"}
