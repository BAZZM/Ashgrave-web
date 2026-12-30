extends Node3D
## The hero's sidearm to be seen in a duel: the bow comes up drawn, looses and is put away again; a throwing knife leaves the hand
## and turns over on its way to the foe. Looks alone: when a shot counts, and for how much, is duel.gd's (`input_ranged`).
## In the east's pack, made by duel.gd as a fight begins with a sidearm in the bag; docs/RANGED.md, "In a duel".

const Shots := preload("res://scripts/overworld_shots.gd")
const Bows := preload("res://scripts/bow_models.gd")
const MJ := preload("res://scripts/mj_figure.gd")
const LOOSE := 0.12  # seconds from the press to the shot, as duel.gd's `play(&"shoot")` has it
const HELD := 0.4  # and until the blade is back in the hand
const FLIGHT := 0.16  # a knife's way to the foe
const KNIFE := "wpn_throwing_knives.glb"

var d: Node  # the duel
var _row := {}
var _knife := false
var _t := -1.0  # since the press; below 0: put away
var _from := Vector3.ZERO  # where a knife left the hand
var _hid: Array = []
var _sk: Skeleton3D
var _bow: Node3D
var _strings: Array = []
var _arrow: Node3D
var _blade: Node3D


## `id`: the sidearm (items.json `ranged`). The model is fetched here, so that it is there for the first shot.
func setup(duel: Node, id: String) -> void:
	d = duel
	_row = Items.info(id)
	_knife = not Items.is_bow(id)
	visible = false
	top_level = true
	process_priority = 20  # after the figure has its pose
	if "--sidearm-show" in OS.get_cmdline_user_args():
		_show()
	if _knife:
		MJ._fetch_file(KNIFE, _knife_here)
		return
	_bow = Node3D.new()
	add_child(_bow)
	Shots._part(_bow, Shots._bow_mesh(_row), Shots._baked())
	var file := "wpn_%s.glb" % id
	var plain: Array = _bow.get_children().map(func(n: Node) -> int: return n.get_instance_id())
	MJ._fetch_file(file, _bow_here.bind(plain, file))  # asked for by a child of the duel: other files wait until the fight is over
	_arrow = Shots._part(_bow, Shots.model("arrow"), Shots._baked())
	for i in 2:
		_strings.append(Shots._part(_bow, Shots.model("trail"), Shots._glow("string", Shots.BONE)))


## `--sidearm-show` (debug): shot after shot, each held drawn and again just loosed, for a picture (docs/RANGED.md).
func _show() -> void:
	while is_inside_tree():
		await get_tree().create_timer(3.0, true, false, true).timeout
		Engine.time_scale = 0.03
		d.player.play(&"shoot", 1 if _knife else 0, LOOSE)
		shot()
		for at: float in [LOOSE * 0.6, LOOSE + (0.09 if _knife else 0.07)]:
			while _t >= 0.0 and _t < at:
				await get_tree().process_frame
			Engine.time_scale = 0.001
			print("SIDEARM held at %.2f" % _t)
			await get_tree().create_timer(4.0, true, false, true).timeout
			Engine.time_scale = 0.03
		Engine.time_scale = 1.0


func _bow_here(plain: Array, file: String) -> void:
	Bows._arrived(_bow.get_instance_id(), plain, file)


func _knife_here() -> void:
	_blade = MJ._scene(KNIFE)
	if _blade != null:
		Bows.dress(_blade)
		add_child(_blade)


func shot() -> void:
	_put_away()
	_t = 0.0
	_sk = null
	for a: Node in d.player.find_children("*", "BoneAttachment3D", true, false):
		if a.get_parent() is Skeleton3D and (a as BoneAttachment3D).bone_name in ["handslot.r", "handslot.l"]:
			_sk = a.get_parent()
			if (a as Node3D).visible and (not _knife or (a as BoneAttachment3D).bone_name == "handslot.r"):
				(a as Node3D).visible = false
				_hid.append(a)
	if _sk == null:
		_put_away()


func _put_away() -> void:
	_t = -1.0
	visible = false
	for a: Variant in _hid:
		if is_instance_valid(a):
			(a as Node3D).visible = true
	_hid.clear()


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	# A blow, a guard or a dodge asked for before the bow is down takes the blade up at once.
	if _t > HELD or not is_instance_valid(_sk) or (_t > 0.3 and d.p_state != d.PState.READY) or d.blocking:
		_put_away()
		return
	visible = true
	var right := _hand("hand.r")
	var left := _hand("hand.l")
	var to: Vector3 = d.enemy.get_clash_point()
	if _knife:
		_throw(right, to)
		return
	var way := (to - left).normalized()
	_bow.look_at_from_position(left, left + way, Vector3.UP)
	_bow.rotate_object_local(Vector3.FORWARD, 0.35)  # leaned over, so that it is seen past the shoulder
	var k := _sk.global_basis.get_scale().y
	_bow.scale = Vector3.ONE * k
	_arrow.visible = _t < LOOSE
	var pull := clampf(_bow.to_local(right).z, 0.3, 0.85) if _t < LOOSE else 0.14
	for i in 2:
		var tip := Shots._limb(1.0, 1.0 if i == 0 else -1.0, _row)
		var line := Vector3(0, 0, pull) - tip
		var up := line.normalized()
		(_strings[i] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT * 0.3, up * line.length(), Vector3.RIGHT.cross(up) * 0.3), tip)
	_arrow.position = Vector3(0, 0, pull - 0.5)


func _throw(hand: Vector3, to: Vector3) -> void:
	if _blade == null:
		return
	if _t < LOOSE:
		_from = hand
	var k := clampf((_t - LOOSE) / FLIGHT, 0.0, 1.0)
	_blade.visible = k < 1.0
	_blade.look_at_from_position(_from.lerp(to, k), to + (to - _from), Vector3.UP)
	_blade.rotate_object_local(Vector3.RIGHT, -TAU * 1.5 * k)
	_blade.scale = Vector3.ONE * _sk.global_basis.get_scale().y * lerpf(1.0, 1.7, minf(k * 4.0, 1.0))  # larger in the air: it is there for a few frames


func _hand(bone: String) -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone(bone)).origin


func _exit_tree() -> void:
	_put_away()
