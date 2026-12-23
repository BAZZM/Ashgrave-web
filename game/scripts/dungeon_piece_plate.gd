extends "res://scripts/dungeon_piece.gd"
## A weight plate: solved while somebody stands on it. Data:
##   size   [width, depth], default [1.6, 1.6]
##   who    "any" (default), "hero", "foe" (a foe or a spared one)
##   hold   false (default): one step is enough. true: it counts only while the weight is on, so a spared foe can
##          hold what the hero cannot; the door it opens then needs "latch": false to shut again.

var _slab: Node3D
var _down := false


func setup(_dungeon, _data: Dictionary) -> void:
	var size: Array = data.get("size", [1.6, 1.6])
	_slab = Node3D.new()
	add_child(_slab)
	if not dg.build.models(_slab, [["hall_plate", Transform3D(Basis.from_scale(Vector3(float(size[0]) / 1.6, 1, float(size[1]) / 1.6)), Vector3(0, -0.08, 0))]]):
		_slab.queue_free()
		_slab = dg.build.box(self, Vector3(float(size[0]), 0.16, float(size[1])), Vector3(0, 0.08, 0), "seal")
	_down = solved()
	_slab.position.y = 0.0 if _down else 0.08


func _weighed() -> bool:
	var size: Array = data.get("size", [1.6, 1.6])
	var who := str(data.get("who", "any"))
	for b: Dictionary in dg.bodies():
		if who != "any" and (b.who == "hero") != (who == "hero"):
			continue
		var p: Vector3 = b.pos - position
		if absf(p.x) <= float(size[0]) * 0.5 and absf(p.z) <= float(size[1]) * 0.5 and absf(p.y) < 0.5:
			return true
	return false


func tick(_delta: float) -> void:
	var hold: bool = data.get("hold", false)
	if _down and not hold:
		return
	var now := _weighed()
	if now == _down:
		return
	_down = now
	create_tween().tween_property(_slab, "position:y", 0.0 if now else 0.08, 0.15)
	dg.sfx.play("slam", -14.0, 0.04, 1.3)
	if now:
		solve()
	else:
		dg.set_fact("piece:" + id, false)


func bot_hint() -> Dictionary:
	if solved() or str(data.get("who", "any")) == "foe":
		return {}
	return {"do": "go", "at": position}
