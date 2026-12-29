extends Node
## What Mac wears from round to round, on his one joined figure (made by tools/mac_parts.py). Loaded with load() only.
##
##   load("res://scripts/mac_look.gd").stage(visual, n)
##   0, 1  as he comes: jacket, glasses, moustache
##   2     the jacket is off: undershirt and sash
##   3     and the glasses are pushed up into his hair
##   4     the glasses are on again, and the moustache has curled up, its ends lit with jade
##
## Each of those parts hangs on bones of its own, children of the body's, which no clip moves: a bone made tiny puts its
## part away inside the body. So a change costs nothing: no fetch, no second mesh. Call it at any time, also before the
## figure has dressed: this node, a child of the visual, waits for the bones and sets them again if he is dressed anew.

const AWAY := Vector3.ONE * 0.001
const LIFT := 0.3  # seconds the glasses take up or down
const EAR := Vector3(0.0, 0.227, -0.005)  # the head bone's own space: what the glasses turn about
const UP_TURN := deg_to_rad(-37.0)
const UP_MOVE := Vector3(0.0, 0.022, 0.046)

var want := 0
var _done := -1
var _on := 0  # the skeleton that was set
var _up := 0.0  # 0 on his nose, 1 in his hair


static func stage(v: Node3D, n: int) -> void:
	if not is_instance_valid(v):
		return
	var k := v.get_node_or_null(^"MacLook")
	if k == null:
		k = new()
		k.name = "MacLook"
		v.add_child(k)
	k.set(&"want", clampi(n, 0, 4))
	k.call(&"_process", 0.0)


func _process(delta: float) -> void:
	var fig: Variant = get_parent().get(&"_mj") if get_parent() != null else null
	if not (is_instance_valid(fig) and fig is Node) or (fig as Node).get(&"_taken") != true:
		return
	var sk := (fig as Node).get(&"_msk") as Skeleton3D
	if sk == null:
		return
	var fresh := sk.get_instance_id() != _on
	if fresh:
		_on = sk.get_instance_id()
		_up = 1.0 if want == 3 else 0.0
	elif _done == want and _up == float(want == 3):
		return
	if fresh or _done != want:
		_done = want
		for b in sk.get_bone_count():
			var nm := sk.get_bone_name(b)
			if nm.begins_with("mac_j_"):
				_show(sk, b, want < 2)
		_show(sk, sk.find_bone("mac_tint"), want != 3)
		_show(sk, sk.find_bone("mac_lens"), want == 3)
		_show(sk, sk.find_bone("mac_tache"), want != 4)
		_show(sk, sk.find_bone("mac_curl"), want == 4)
	_up = move_toward(_up, float(want == 3), delta / LIFT)
	var specs := sk.find_bone("mac_specs")
	if specs >= 0:
		var e := smoothstep(0.0, 1.0, _up)
		var turn := Basis(Vector3.RIGHT, UP_TURN * e)
		sk.set_bone_pose_rotation(specs, turn.get_rotation_quaternion())
		# out past his brow on the way, so the frame never goes through it
		sk.set_bone_pose_position(specs, EAR - turn * EAR + UP_MOVE * e + Vector3(0, 0, 0.02) * sin(PI * e))


static func _show(sk: Skeleton3D, bone: int, on: bool) -> void:
	if bone >= 0:
		sk.set_bone_pose_scale(bone, Vector3.ONE if on else AWAY)
