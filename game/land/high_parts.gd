extends RefCounted
## Who lives at the top of the climbs, modelled (tools/high_parts.py packs land/high.bin): scripts/overworld_high.gd asks
## for one here before it draws its own from round shapes, which stay for when this pack has not come. Every node that
## moves, and where it turns, is that script's own; what glows, and Geoff's line, are still made with its shapes.

const Mats := preload("res://scripts/mats.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Squeezed := preload("res://land/squeezed.gd")

## who -> [piece, the piece it hangs on ("" for the creature itself), where].
const PIECES := {
	"brenda": [["body", "", Vector3(-0.05, 0.5, 0)], ["head", "body", Vector3(0, 0.36, 0.3)]],
	"hoots": [["body", "", Vector3(0, 1.36, 0)], ["head", "body", Vector3(0, 0.46, 0.02)]],
	"gary": [["head", "", Vector3(0, 1.02, 0.14)]],
	"cock": [["card", "", Vector3(0, 1.22, 0)], ["spin", "", Vector3(0, 1.72, 0)]],
	"geoff": [["neck", "", Vector3(0, 1.09, 0.3)], ["head", "neck", Vector3(0, 0.7, 0.07)]],
	"whistle": [["pot", "", Vector3(0, 0.64, 0)], ["lid", "pot", Vector3(0, 0.25, 0)]],
	"daisy": [["body", "", Vector3(0, 0.42, -0.1)], ["head", "body", Vector3(0, 0.44, 0.98)], ["jaw", "head", Vector3(0, -0.24, 0.26)], ["tail", "body", Vector3(0, 0.2, -0.78)]],
	"billy": [["body", "", Vector3(0, 0.2, 0)], ["head", "body", Vector3(0, 0.1, 0.58)]],
	"reg": [["body", "", Vector3.ZERO], ["stalks", "body", Vector3(0, 0.22, 0.34)]],
}

static func _hang(key: String, on: Node3D, at := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Squeezed.mesh("high", key)
	mi.position = at
	mi.material_override = Kit.mat("high_paint", Color.WHITE, 0.86, 0.0, true)   # overworld_high.gd `_bake`: not the trees' own
	mi.material_overlay = _ink()
	on.add_child(mi)


## A finer line than the land's own, for things this small.
static func _ink() -> Material:
	return Mats.shaded("celhull", {"width": 0.011, "far_k": 3.5}, "high|ink") if Mats.cel() else null


## `high`: the node of overworld_high.gd; `n`: the creature's own node. What moves on it, as that script's `_move` wants it.
static func make(high: Node3D, id: String, n: Node3D) -> Dictionary:
	var parts := {"n": n}
	_hang(id + "_n", n)
	for p: Array in PIECES[id]:
		parts[p[0]] = high._sub(n if p[1] == "" else parts[p[1]], p[2])
		_hang(id + "_" + str(p[0]), parts[p[0]])
	match id:
		"gary":
			for s in [-1.0, 1.0]:
				high._b(parts.head, Vector3(s * 0.142, 0.03, 0.322), Vector3(0.075, 0.05, 0.05), high._mat("ember_eye", high.EMBER, 0.4, 1.1))
			parts["drip"] = high._b(n, Vector3(0, 0.84, 0.66), Vector3(0.05, 0.08, 0.05), high._mat("water", high.WATER, 0.2, 0.3))
		"cock":
			(parts.card as Node3D).rotation.y = -n.rotation.y   # north stays north
			high._cock_at = -PI * 0.125 - n.rotation.y
			high._cock_to = high._cock_at
			(parts.spin as Node3D).rotation.y = high._cock_at
		"geoff":
			var rod: Node3D = high._sub(n, Vector3(0.2, 0.95, 0.1))
			rod.rotation_degrees = Vector3(-24, 6, 0)
			var line: Node3D = high._sub(rod, Vector3(0, 0, 3.0))
			line.rotation_degrees = Vector3(24, 0, 0)
			high._k(line, Vector3(0, -7.4, 0), Vector3(0.014, 14.8, 0.014), high.BONE)
			high._b(line, Vector3(0, -14.6, 0), Vector3(0.12, 0.09, 0.12), high.RED)
			high._b(line, Vector3(0, -14.55, 0), Vector3(0.1, 0.12, 0.1), high.BONE)
			parts["line"] = line
		"whistle":
			high._d(n, Vector3(0, 0.385, 0), Vector3(0.4, 0.03, 0.4), high._mat("glow", high.EMBER, 0.6, 1.4))
			for i in (6 if Quests.cond("quest:high_table") else 2):
				_hang("whistle_cup", n, Vector3(-0.6 + (i % 3) * 0.2, 0.335, 0.3 if i < 3 else -0.28))
			var steam: Array = []
			for i in 3:
				steam.append(high._b(n, Vector3(0.55, 0.9, 0), Vector3.ONE * 0.1, high._mat("steam", high.STEAM, 1.0, 0.4)))
				(steam[i] as MeshInstance3D).material_overlay = _ink()
			parts["steam"] = steam
	high._bake()
	return parts
