extends "res://scripts/dungeon_piece.gd"
## A lever: pull it once and it is solved. Data: nothing of its own. The smallest whole piece; copy it to start another.

var _arm: Node3D


func setup(_dungeon, _data: Dictionary) -> void:
	if not dg.build.models(self, [["hall_lever_base", Transform3D.IDENTITY]]):
		dg.build.box(self, Vector3(0.6, 0.5, 0.6), Vector3(0, 0.25, 0), "stone")
	_arm = Node3D.new()
	_arm.position.y = 0.5
	add_child(_arm)
	if not dg.build.models(_arm, [["hall_lever_arm", Transform3D.IDENTITY]]):
		dg.build.box(_arm, Vector3(0.1, 0.9, 0.1), Vector3(0, 0.45, 0), "wood")
		dg.build.box(_arm, Vector3(0.2, 0.2, 0.2), Vector3(0, 0.95, 0), "seal")
	_arm.rotation.z = 0.0 if solved() else 0.7


func near_prompt() -> String:
	return "" if solved() else "PULL"


func interact() -> void:
	create_tween().tween_property(_arm, "rotation:z", 0.0, 0.25)
	dg.sfx.play("block", -8.0, 0.04, 0.7)
	solve()


func bot_hint() -> Dictionary:
	return {} if solved() else {"do": "use"}
