extends "res://scripts/dungeon_piece.gd"
## TEST ONLY (hall `test_log`): strokes in an order, there to prove wrong first tries in the balance log.

var _n := 0
var _try := 1


func setup(_dungeon, _data: Dictionary) -> void:
	dg.build.box(self, Vector3(1, 1.4, 0.2), Vector3(0, 0.7, 0), "gold")


func near_prompt() -> String:
	return "" if solved() else "CUT"


func interact() -> void:
	_n = 0
	dg.grab(self)
	dg.ui.strokes(id, data.strokes, 0)


func on_swipe(letter: String) -> void:
	if letter != str(data.strokes)[_n]:
		print("HALL piece=%s type=%s try=%d ok=0 at=%d" % [id, data.type, _try, _n + 1])
		_try += 1
		on_cancel()
		dg.failed(self)
		return
	_n += 1
	dg.ui.strokes(id, data.strokes, _n)
	if _n == str(data.strokes).length():
		print("HALL piece=%s type=%s try=%d ok=1" % [id, data.type, _try])
		on_cancel()
		solve()


func on_cancel() -> void:
	dg.ui.clear(id)
	dg.release(self)


func bot_hint() -> Dictionary:
	if solved():
		return {}
	return {"do": "swipe", "dir": str(data.strokes)[_n]} if dg.grabbed() == self else {"do": "use"}
