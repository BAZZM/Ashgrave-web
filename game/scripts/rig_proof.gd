extends Node3D
## Debug only: the scenes of the Stage 3 proof (docs/CHAR_PROOF.md), loaded by overworld.gd's look test for
## `--looktest=proof-NAME` together with `--rig --look=a`. Only in a `tools/build.py --rig` (or --looktest) pack.
##   proof-sets     the heir in the starting set and in the Warden set, side by side. `--proof-yaw=DEG` turns both.
##   proof-hero     the heir close. `--proof-set=start|warden`; `--proof-bump` adds relief from the grain,
##                  `--proof-nodetail` drops the grain (owner question 3 of docs/FIDELITY.md).
##   proof-brand    the Warden's Brand at upgrade levels 0, 1 and 2, blades raised.
##   proof-cast     the heir beside the Field Thrall.
##   proof-sil      one figure alone against white, for the silhouette measure (tools/proof_shots.py sil), drawn black
##                  with `--proof-sil`. `--proof-fig=start|warden|brand0|brand1|brand2|thrall`, or
##                  `mann-start`, `mann-warden`, `mann-thrall` for today's mannequin of the same look (its triangles),
##                  `--proof-view=land|duel|foe` (the land camera behind an idle figure; the duel camera with the figure
##                  where the heir stands; the duel camera with the figure where the foe stands),
##                  `--proof-pose=idle|over|right|left|thrust` (a wind-up held at its end), `--proof-part=Brand`
##                  (only the meshes whose name starts so: a weapon alone).
## Every scene prints `PROOF ready NAME` when its picture can be taken, and `PROOF tris ...` with what is drawn.

const RigVisual := preload("res://scripts/rig_visual.gd")
const Look := preload("res://scripts/look.gd")
const SUB := 1.0 / 60.0
const WARDEN := {"weapon": "wardens_brand", "helm": "watchers_helm", "armour": "wardens_plate", "shield": "tower_shield", "ring": "", "ranged": "", "spell": ""}
## The duel's own numbers (duel.gd CAM_POS, CAM_LOOK, 55 degrees; duel_stage.gd PLAYER_STAND, FOE_STAND) and the land
## camera's (overworld_hero.gd: 6.6 behind, 3.3 up less Look.cam_drop, aimed 1.6 up plus Look.cam_lift, 60 degrees).
const DUEL_CAM := Vector3(0.55, 1.9, 4.4)
const DUEL_LOOK := Vector3(0.2, 1.8, -0.8)
const PLAYER_STAND := Vector3(-1.2, 0, 2.0)
const FOE_STAND := Vector3(0, 0, -0.75)

var rigs: Array = []
var _args := {}
var _cam: Camera3D
var _name := ""
var _frames := 0


static func fig(which: String) -> Dictionary:
	if which == "thrall":
		var c: Dictionary = (EnemyDef.make_wild("thrall").look as Dictionary).duplicate()
		c["rig"] = "thrall"
		return c
	var eq: Dictionary = Items.STARTING.duplicate()
	var lvl := 0
	if which != "start":
		eq = WARDEN.duplicate()
	if which.begins_with("brand"):
		lvl = int(which.trim_prefix("brand"))
	var c2 := Items.hero_look(eq, {eq.weapon: lvl})
	c2["eq"] = eq
	c2["lvl"] = lvl
	c2["shield"] = true
	c2["rig"] = "hero"
	return c2


func setup(mode: String, _seek: float) -> void:
	_name = mode
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proof-") and a.contains("="):
			_args[a.get_slice("=", 0).trim_prefix("--proof-")] = a.get_slice("=", 1)
	_cam = get_viewport().get_camera_3d()
	var yaw := deg_to_rad(float(_args.get("yaw", "0")))
	match mode:
		"proof-sets":
			_add("start", Vector3(-0.95, 0, 0), PI + 0.3 + yaw)
			_add("warden", Vector3(0.95, 0, 0), PI - 0.3 + yaw)
			_aim(Vector3(0, 1.5, 5.6), Vector3(0, 1.05, 0), 36.0)
		"proof-hero":
			_add(String(_args.get("set", "start")), Vector3.ZERO, PI + 0.45 + yaw)
			var wide := String(_args.get("set", "start")) != "start"
			_aim(Vector3(0.3, 1.5, 5.4 if wide else 4.3), Vector3(0, 1.05, 0), 36.0)
		"proof-brand":
			for i in 3:
				var r := _add("brand%d" % i, Vector3(-2.7 + 2.7 * i, 0, 0), PI + 0.15 + yaw)
				_pose(r, "over")
			_aim(Vector3(0, 1.9, 10.5), Vector3(0, 1.45, 0), 36.0)
		"proof-cast":
			_add("start", Vector3(-1.0, 0, 0), PI + 0.3 + yaw)
			var t := _add("thrall", Vector3(1.0, 0, 0), PI - 0.3 + yaw)
			t.scale = Vector3.ONE * 1.1
			_aim(Vector3(0, 1.5, 5.8), Vector3(0, 1.1, 0), 36.0)
		"proof-sil":
			var which := String(_args.get("fig", "start"))
			var view := String(_args.get("view", "land"))
			var at := Vector3.ZERO
			var face := 0.0
			if view == "duel":
				at = PLAYER_STAND
			elif view == "foe":
				at = FOE_STAND
				face = PI
			var r2 := _add(which, at, face)
			if which.ends_with("thrall"):
				r2.scale = Vector3.ONE * 1.1
			_pose(r2, String(_args.get("pose", "idle")))
			var part := String(_args.get("part", ""))
			var black: StandardMaterial3D = null
			if which.begins_with("mann-") and "--proof-sil" in OS.get_cmdline_user_args():
				black = StandardMaterial3D.new()
				black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				black.albedo_color = Color.BLACK
				black.disable_fog = true
			for mi in r2.find_children("*", "MeshInstance3D", true, false):
				if part != "" and not String(mi.name).begins_with(part):
					(mi as MeshInstance3D).visible = false
				if black != null:
					(mi as MeshInstance3D).material_override = black
			if view == "land":
				_aim(Vector3(0, 3.3 - Look.cam_drop(), 6.6), Vector3(0, 1.6 + Look.cam_lift(), 0), 60.0)
			else:
				_aim(DUEL_CAM, DUEL_LOOK, Look.fov(55.0, get_viewport().get_visible_rect().size))
			_backdrop(at)
	var ow := get_parent().get_parent()
	if not rigs.is_empty() and ow != null and "hero_pos" in ow:
		ow.hero_pos = (rigs[0] as Node3D).global_position  # the coal's light rides with the hidden hero: put it at the heir
	var tris := 0
	var draws := 0
	for r3 in rigs:
		var own := 0
		var own_draws := 0
		for mi in (r3 as Node).find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).mesh
			if m != null and (mi as MeshInstance3D).is_visible_in_tree():
				own_draws += 1
				own += m.get_faces().size() / 3
		print("PROOF figure %s triangles=%d meshes=%d" % [(r3 as Node).get_meta("fig", "?"), own, own_draws])
		tris += own
		draws += own_draws
	print("PROOF tris scene=%s figures=%d triangles=%d meshes=%d" % [mode, rigs.size(), tris, draws])


func _add(which: String, pos: Vector3, yaw: float) -> Node3D:
	var mann := which.begins_with("mann-")
	var r: FighterVisual = PlaceholderVisual.new() if mann else RigVisual.new()
	r.set_meta("fig", which)
	r.set("manual_clock", true)
	if mann:  # the mannequin builds itself on entering the tree
		r.set("has_shield", true)
		add_child(r)
	r.configure(fig(which.trim_prefix("mann-")))
	if not mann:
		add_child(r)
	r.position = pos
	r.rotation.y = yaw
	rigs.append(r)
	_tick(r, 0.5)
	return r


func _pose(r: Node3D, pose: String) -> void:
	var dirs := {"left": AttackDef.Dir.LEFT, "right": AttackDef.Dir.RIGHT, "over": AttackDef.Dir.OVER, "thrust": AttackDef.Dir.THRUST}
	if dirs.has(pose) and r.has_method("tick"):
		r.call("play", &"windup", dirs[pose], 1.0)
		_tick(r, 0.7)


func _tick(r: Node3D, t: float) -> void:
	if not r.has_method("tick"):
		return
	var left := t
	while left > 1e-6:
		var h := minf(SUB, left)
		r.call("tick", h)
		left -= h


func _aim(pos: Vector3, look: Vector3, fov: float) -> void:
	_cam.position = pos
	_cam.look_at(get_parent().to_global(look))
	_cam.fov = fov


## White behind and under the figure, unlit and unfogged, so a threshold finds the outline.
func _backdrop(at: Vector3) -> void:
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color.WHITE
	white.disable_fog = true
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	var floor_ := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(60, 60)
	floor_.mesh = q
	floor_.material_override = white
	floor_.rotation.x = -PI / 2
	floor_.position = at + Vector3(0, 0.01, 0)
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_)
	var wall := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(80, 40)
	wall.mesh = q2
	wall.material_override = white
	wall.position = at + Vector3(0, 10, -12)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 12:
		print("PROOF ready %s" % _name)
