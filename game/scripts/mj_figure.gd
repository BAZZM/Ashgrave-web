extends Node3D
## A figure made from the Midjourney art (image-to-3D, docs/ART_TO_3D.md) worn over a KayKit fighter (rig_visual.gd).
## Test flag only: `?figures=mj` on the page URL (`--figures=mj` as a game argument). Loaded with load() by
## rig_visual.gd only when the flag is on, so the game without it never compiles this script.
##
## The model is a glTF file outside the pack (site root `models/<id>.glb`), streamed like the cutscene stills and read
## at run time by GLTFDocument, so no editor import is needed and the pack does not grow. Its skeleton has KayKit's 41
## bone names and rest rotations (tools on the laptop: rig_fit.py), so each frame copies the KayKit skeleton's bone
## rotations onto it, plus the hips' movement scaled by the two figures' hip heights. The KayKit body and its gear are
## hidden once the model is in; the hand bones' attachments (weapon, shield, the trail's tip) move onto the model's
## hands, so weapons stay separate pieces held in the hand.

const Mats := preload("res://scripts/mats.gd")
const Looks := preload("res://scripts/look.gd")
const DIR := "models/"
const FIGURES := {"hero": "char_heir", "jamsheed": "char_jamsheed"}
const HANDS := ["hand.r", "hand.l", "handslot.r", "handslot.l"]

static var _flag := -1
static var _bytes := {}  # id -> PackedByteArray (empty: missing)

var _rv: Node3D  # the RigVisual
var _kk: Skeleton3D
var _id := ""
var _http: HTTPRequest
var _msk: Skeleton3D
var _pairs: PackedInt32Array = []
var _hm := -1
var _hk := -1
var _ratio := 1.0
var _arms: PackedInt32Array = []  # upperarm.l, lowerarm.l, upperarm.r, lowerarm.r on the model
var _dbg := 0
var _fit := 1.0  # model skeleton units -> KayKit skeleton units
var _mrest := Vector3.ZERO
var _krest := Vector3.ZERO


## The model to wear for this rig kind, or "" (flag off, or no model for it).
static func wanted(rig_kind: String) -> String:
	if _flag < 0:
		_flag = 0
		var want := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--figures="):
				want = a.trim_prefix("--figures=")
		if want == "" and OS.has_feature("web"):
			want = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('figures') || ''", true))
		_flag = 1 if want == "mj" else 0
	if _flag == 1 and not FIGURES.has(rig_kind):
		print("MJ figure: none for rig kind %s" % rig_kind)
	return FIGURES.get(rig_kind, "") if _flag == 1 else ""


func setup(rv: Node3D, kk: Skeleton3D, id: String) -> void:
	_rv = rv
	_kk = kk
	_id = id
	name = "MJ_" + id
	if _bytes.has(_id):
		_ready_bytes.call_deferred()
		return
	if not OS.has_feature("web"):
		var f := FileAccess.open("res://../" + DIR + _id + ".glb", FileAccess.READ)
		_bytes[_id] = f.get_buffer(f.get_length()) if f != null else PackedByteArray()
		_ready_bytes.call_deferred()
		return
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_fetched)
	var url := str(JavaScriptBridge.eval("new URL(%s, document.baseURI).href" % JSON.stringify(DIR + _id + ".glb"), true))
	if _http.request(url) != OK:
		_fetched(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _fetched(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_bytes[_id] = body if result == HTTPRequest.RESULT_SUCCESS and code == 200 else PackedByteArray()
	_http.queue_free()
	_http = null
	_ready_bytes()


func _ready_bytes() -> void:
	var b: PackedByteArray = _bytes.get(_id, PackedByteArray())
	if b.is_empty() or not is_instance_valid(_kk):
		push_warning("MJ figure: no model %s; the KayKit figure stays" % _id)
		return
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_buffer(b, "", st) != OK:
		push_warning("MJ figure: %s is not a readable glTF" % _id)
		return
	var scene := doc.generate_scene(st) as Node3D
	var found := scene.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		scene.free()
		return
	_msk = found[0]
	_hm = _msk.find_bone("hips")
	_hk = _kk.find_bone("hips")
	if _hm < 0 or _hk < 0:
		scene.free()
		return
	for i in _msk.get_bone_count():
		var j := _kk.find_bone(_msk.get_bone_name(i))
		if j >= 0:
			_pairs.append(i)
			_pairs.append(j)
	for bn in ["upperarm.l", "lowerarm.l", "upperarm.r", "lowerarm.r"]:
		_arms.append(_msk.find_bone(bn))
	_mrest = _msk.get_bone_rest(_hm).origin
	_krest = _kk.get_bone_rest(_hk).origin
	_ratio = _mrest.y / maxf(_krest.y, 0.001)  # hips movement: KayKit's skeleton units to the model's
	# The model's skeleton sits where KayKit's does, scaled so the two hips are the same height.
	var rel := Transform3D.IDENTITY
	var n: Node = _msk
	while n != scene and n is Node3D:
		rel = (n as Node3D).transform * rel
		n = n.get_parent()
	add_child(scene)
	# Scaled so the model stands as tall as the KayKit figure it replaces (KayKit's big head and short legs put its hips
	# far lower, so the hips alone would make the model too small).
	var mh := _height(scene, rel.affine_inverse())
	var kh := _height(_kk, Transform3D.IDENTITY)
	_fit = kh / mh if mh > 0.01 and kh > 0.01 else 1.0 / _ratio
	transform = _kk_rel() * Transform3D(Basis.from_scale(Vector3.ONE * _fit), Vector3.ZERO) * rel.affine_inverse()
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var src := m.get_active_material(0) as BaseMaterial3D
		var tex: Texture2D = src.albedo_texture if src != null else null
		var mat := Mats.fresh_shaded("mjcel", {"tex": tex})
		if Mats.cel():
			mat.next_pass = Looks.hull(0.0)
		m.material_override = mat
	_take_over()
	sync()
	if "--mjstage" in OS.get_cmdline_user_args() and _id == "char_heir":
		_stage()
	print("MJ figure on %s: %d bones copied, hip ratio %.2f, fit %.3f" % [_id, _pairs.size() / 2, _ratio, _fit])



## The height of the meshes under `root` (their rest shape), in the frame `xf` * root's.
func _height(root: Node, xf: Transform3D) -> float:
	var lo := INF
	var hi := -INF
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var t := xf
		var n: Node = mi
		var chain := Transform3D.IDENTITY
		while n != root and n is Node3D:
			chain = (n as Node3D).transform * chain
			n = n.get_parent()
		var box: AABB = (t * chain) * (mi as MeshInstance3D).get_aabb()
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
	return hi - lo if hi > lo else 0.0


## KayKit's skeleton relative to this node's parent (the rig root).
func _kk_rel() -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = _kk
	while n != get_parent() and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Hide the KayKit body and gear; move what the hands hold onto the model's hands.
func _take_over() -> void:
	var moved: Array = []
	for c in _kk.get_children():
		if c is BoneAttachment3D and (c as BoneAttachment3D).bone_name in HANDS:
			var att := c as BoneAttachment3D
			var holder := Node3D.new()
			holder.name = "Scale"
			holder.scale = Vector3.ONE / _fit
			for k in att.get_children():
				moved.append(k)
				att.remove_child(k)
				holder.add_child(k)
			var na := BoneAttachment3D.new()
			na.name = att.name
			_msk.add_child(na)
			na.bone_name = att.bone_name
			na.add_child(holder)
	var hung: Array = _rv.get(&"_hung")
	for i in range(hung.size() - 1, -1, -1):
		if hung[i][0] in moved:
			hung.remove_at(i)
	for g in _kk.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visible = false


## Copy KayKit's pose onto the model: every bone's rotation, and the hips' movement scaled to the model.
func sync() -> void:
	if _msk == null:
		return
	for p in range(0, _pairs.size(), 2):
		_msk.set_bone_pose_rotation(_pairs[p], _kk.get_bone_pose_rotation(_pairs[p + 1]))
	_msk.set_bone_pose_position(_hm, _mrest + (_kk.get_bone_pose_position(_hk) - _krest) * _ratio)
	if not _arms.has(-1):
		_arms_in()


## KayKit's clips hold the arms well out from a wide chibi body; on the model's slim one they float. Each upper arm is
## turned in, in the front plane, by what its angle from straight down exceeds ARM_OUT (up to ARM_MAX), so an arm already
## by the side is left alone and a raised arm (a swing, a cast) is only trimmed.
const ARM_OUT := 18.0
const ARM_MAX := 38.0
func _arms_in() -> void:
	for side in 2:
		var ua := _arms[side * 2]
		var la := _arms[side * 2 + 1]
		var a := _msk.get_bone_global_pose(ua).origin
		var d := _msk.get_bone_global_pose(la).origin - a
		var out := rad_to_deg(atan2(absf(d.x), -d.y))  # 0: hanging straight down; 90: straight out
		if _dbg % 120 == 0 and side == 0 and "--mjdebug" in OS.get_cmdline_user_args():
			print("MJ arms %s out=%.1f d=%s" % [_id, out, d])
		var turn := clampf(out - ARM_OUT, 0.0, ARM_MAX)
		if turn <= 0.0 or d.y > 0.0 or "--mjnoarm" in OS.get_cmdline_user_args():
			continue
		var sgn := -signf(d.x)  # towards the body
		var parent := _msk.get_bone_parent(ua)
		var pb := _msk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
		var r := Basis(Vector3(0, 0, 1), deg_to_rad(turn) * sgn)
		var local := Basis(_msk.get_bone_pose_rotation(ua))
		_msk.set_bone_pose_rotation(ua, (pb.inverse() * r * pb * local).get_rotation_quaternion())
	_dbg += 1


## Debug (`--mjstage`): a camera in front of the hero, for side-by-side pictures (check.js --probe --shots). With
## `--mjwalk` the figure walks on the spot.
func _stage() -> void:
	var cam := Camera3D.new()
	cam.name = "MJStage"
	cam.fov = 35.0
	_rv.add_child(cam)
	cam.position = Vector3(0, 1.1, -4.2) if "--mjback" not in OS.get_cmdline_user_args() else Vector3(0, 1.1, 4.2)
	cam.look_at(_rv.to_global(Vector3(0, 0.9, 0)))
	cam.make_current()
	if "--mjwalk" in OS.get_cmdline_user_args():
		_rv.call(&"set_walk", 1.0)
	var t := Timer.new()
	t.wait_time = 0.2
	t.autostart = true
	add_child(t)
	t.timeout.connect(func() -> void:
		if is_instance_valid(cam):
			cam.make_current()
			if "--mjwalk" in OS.get_cmdline_user_args():
				_rv.call(&"set_walk", 1.0))
