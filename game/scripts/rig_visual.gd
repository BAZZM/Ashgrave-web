extends FighterVisual
## A fighter built on KayKit's shared 41-joint skeleton (docs/RIG_PLAN.md, docs/CHAR_PROOF.md): a KayKit body under
## Ashgrave's own gear, in Cinderlight. Since Build 22 this is every figure of the game in the default look.
## Same contract as PlaceholderVisual (fighter_visual.gd): the duel code decides everything and
## calls play() with its own durations; this only shows it, landing each key pose when asked.
## No class_name: FighterVisual loads it (the classic look never does).
##
## Shared by every instance: the AnimationLibrary (anims.glb, loaded once), the bodies, the gear meshes in use, the
## atlas and the shader. Per instance: small ShaderMaterials made from the shared one (body and gear; weapon: tell;
## cloak; spell focus). Not instance uniforms: on the web renderer their buffer ran out (4096 slots, the
## rig check hit "Too many instances using shader instance variables"). Also per instance: the skeleton and its
## AnimationPlayer, which runs in manual mode and is advanced by tick() from _process.
##
## Nothing here uses physics (Build 19 stops the physics servers). The older KayKit-geared look of stages R1 and R2
## (its shader, its gear table and gear.glb) was dropped with Build 22.

const InkLine := preload("res://scripts/ink_line.gd")
const Looks := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there
const Clips := preload("res://scripts/rig_clips.gd")
const RigLooks := preload("res://scripts/rig_looks.gd")
const Gait := preload("res://scripts/rig_gait.gd")  # walk, run and faster than the run clip: the numbers and the sums
const DIR := "res://assets/rig/"
const CHEST_YAW := 20.0
const HIT_YAW := 16.0

## The Cinderlight fighter shader (docs/ART_BIBLE.md section 4): its source and what its uniforms mean are in mats.gd, `CINDER`.
const OWN_GEAR := "ashgrave.glb"
const RELIEF := 0.02  # the relief finish: how hard the grain bends the light
const DETAIL := "res://assets/textures/packed/detail.png"

static var _lib: AnimationLibrary
static var _cinder_mat: ShaderMaterial
static var _own := {}
static var _bare_of := {}  # base name -> a figure never in the tree (_bare)
static var _own_src: Node  # ashgrave.glb, open for the rest of this frame (_own_mesh)
static var _merged_cache := {}
static var _detail: Texture2D
static var _shed_rev := 0  # Run.quality_rev when shed() last went through the caches
static var loads := 0  # resources loaded by the static caches (the rig check proves it stays flat)

@export var has_shield := false
var style := "hero"
var body_color := Color(0.5, 0.53, 0.6)
var accent_color := Color(0.85, 0.35, 0.12)
## Debug (look test, rig-contract check): when true, _process does not advance; the caller calls tick().
var manual_clock := false

var _over := {}
var _gear := {}
var _eq := {}
var _speed := 0.0  # measured ground speed (u/s) of this node
var _gp := Vector3.INF
var _unseen := 0.0  # seconds since this figure was last drawn
var _owed := 0.0  # time skipped while hidden or off screen
## The head bone's scale: rig.json gives it per figure (the heir 0.68).
var _head_scale := 0.85
var _rig: Node3D
var _sk: Skeleton3D
var _ap: AnimationPlayer
var _skinned: Array[GeometryInstance3D] = []
var _rigid: Array[GeometryInstance3D] = []
var _me := false  # the player's own hero (FighterVisual.hero_cfg); mj_figure.gd reads it
var _mj: Node3D  # the Midjourney-art figure worn over this one (`?figures=mj`, mj_figure.gd), or null
## The gait table (rig_gait.gd): KayKit's walk and run, or what set_gaits() gave (mj_figure.gd, for its own clips).
var _gait: Dictionary = Gait.kaykit()
var _weapon: GeometryInstance3D
var _body_mat: ShaderMaterial
var _weapon_mat: ShaderMaterial
var _tip: Node3D
var _head_bone := -1
var _rig_kind := "hero"
var _base := ""  # the KayKit body under it
var _lvl := 0
var _tartan := false  # the weapon wears Harry's tartan paint (cfg `tartan`; harry.gd): mj_figure.gd _steel
var _edge := 0  # the weapon's honed edge, 0 to Tune.HONE.most (cfg `edge`): its steel's bright line (mj_figure.gd _steel)
var _cloak_mat: ShaderMaterial
var _mats: Array = []  # every material of this figure (body, weapon, cloak, focus)
var _q_rev := -1  # Run.quality_rev when the grain was last set (_apply_grain)
var _focus_mat: ShaderMaterial
var _odd := 0  # which of every two frames a far figure animates on
var _spine_bone := -1
var _spine_off := Quaternion.IDENTITY
var _hunch := 0.0
var _arm := 1.0
var _arm_bones: Array[int] = []
## A figure's own build (rig.json "shape"): [bone index, scale] set on top of every clip, so a foe's arms, legs and
## trunk can be longer, thicker or thinner than the KayKit body's. Empty for the heir and the people of the vale.
var _shape: Array = []
## On a reshaped figure, the gear hung on its bones: [node, its place on the attachment, bone index]. A bone scaled
## unevenly (a long thin arm) shears what hangs below it as the joints turn; _unshear() keeps these pieces rigid.
var _hung: Array = []
var _rig_y := 0.0  # how high the body stands above this node (_shape_from)
var _clash := 1.4
var _idle: StringName = Clips.IDLE
## The body and the weapon moved on top of a clip (rig_clips.gd MOVESETS, "Motion on top"): channel -> [from, at contact,
## following through, at the end], the seconds since the cut began, to contact, and after it.
var _sway := {}
var _sway_t := 0.0
var _sway_hit := 0.1
var _sway_after := 0.3
var _gather := {}  # a cut's channels as they stand drawn back, before it goes (_gathered)
var _hold_node: Node3D  # what the weapon hangs on in the hand (mj_figure.gd): turned by `whirl` and `roll`
var _chest_off := Quaternion.IDENTITY  # the chest yaw last added on top of the clip (undone before the next advance)
var _chest_bone := -1
var _hand_bone := -1
var _segs: Array = []
var _seg: Dictionary = {}
var _seg_left := 0.0
var _action := &"idle"
var _dir := 0
var _key := {}
var _since := 0.0
var _yaw_from := 0.0
var _yaw_to := 0.0
var _yaw_t := 0.0
var _yaw_dur := 0.0
var _yaw_back := -1.0
var _walk := 0.0
var _pace := 1.0
var _loco := &""
## Locomotion (rig_gait.gd): the eased speed that chooses the gait; how far past the run clip's top speed the figure is
## (0 to 1, eased: it sets the lean, the bob and the stride); what those changed on the bones, to put back before the
## next advance ([bone, rotation] and the hips' place); the hips' mean height; the lean's axis in the skeleton's frame.
var _gv := 0.0
var _over_k := 0.0
var _over_want := 0.0
var _gait_rot: Array = []
var _gait_hips := Vector3.INF
var _hip_y := INF
var _lean_axis := Vector3.ZERO
var _hips_bone := -1
var _leg_bones: Array = []
## Debug (`--runtest=N`, rig_runtest.gd): a ground speed (u/s) to run at on the spot, or -1.
var _test_v := -1.0
static var _runtest := -2.0
var _flash_tw: Tween
var _tell_tw: Tween
var _trail: Variant  # blade_trail.gd, allocated only when needed on Safe
var _trail_time := 0.0
var _trail_color := Color(1, 0.9, 0.7)


## Free the four static caches (clips, meshes, gear, atlas and shader). Call it when quality drops to Safe, once the rigs are
## gone (a rig that is still alive keeps what it uses until it is freed): the game then holds no rig resource.
static func release() -> void:
	_lib = null
	Gait.forget()
	_cinder_mat = null
	Mats.sweep("rig|")  # and the shader, once no rig's material uses it
	_detail = null
	_own.clear()
	_own_close()
	for k in _bare_of:
		(_bare_of[k] as Node).free()
	_bare_of.clear()
	_merged_cache.clear()


static func library() -> AnimationLibrary:
	if _lib == null:
		loads += 1
		var src: Node = (load(DIR + "anims.glb") as PackedScene).instantiate()
		_lib = (src.find_children("*", "AnimationPlayer")[0] as AnimationPlayer).get_animation_library("")
		src.free()
		for n in _lib.get_animation_list():
			_lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR if StringName(n) in Clips.LOOPS else Animation.LOOP_NONE
	return _lib


## The Cinderlight material every rig copies. The detail grain is set per rig (Full quality only), not here.
static func cinder_material() -> ShaderMaterial:
	if _cinder_mat == null:
		loads += 2
		_cinder_mat = Mats.fresh_shaded("cinder", {"atlas": load(DIR + "atlas.png"), "flash": Color.BLACK, "tell": Color.BLACK})
		if Mats.cel():
			_cinder_mat.next_pass = Looks.hull()  # the ink contour (docs/ART_BIBLE_CEL.md); every copy carries it
	return _cinder_mat


## The tiling grain (0.33 MB with its mipmaps): loaded at Full quality only and dropped again at Safe.
static func _detail_tex() -> Texture2D:
	if not Run.quality_allows("textures") or "--proof-nodetail" in OS.get_cmdline_user_args() or Mats.cel():
		_detail = null
	elif _detail == null:
		# Mount the add-on if the page fetched it; the file decides (a --looktest pack holds the grain in the core pack).
		Run.Quality.addon()
		if ResourceLoader.exists(DETAIL):
			loads += 1
			_detail = load(DETAIL)
	return _detail


## A piece of Ashgrave's own gear (ashgrave.glb, tools/make_gear.py).
## Only the pieces somebody wears are kept: the file holds 73 and a scene shows a dozen, and every mesh that is kept
## sits in video memory (0.9 MB for the lot, which Safe's allowance has no room for). The file is opened again for a
## piece not seen before, and stays open until the frame ends so one figure's pieces cost one read.
static func _own_mesh(name_: String) -> Mesh:
	if not _own.has(name_):
		if _own_src == null:
			loads += 1
			_own_src = (load(DIR + OWN_GEAR) as PackedScene).instantiate()
			var pf := (Engine.get_main_loop() as SceneTree).process_frame
			if not pf.is_connected(_own_close):  # release() may have closed it earlier in this frame
				pf.connect(_own_close, CONNECT_ONE_SHOT)
		var mi := _own_src.find_child(name_, true, false) as MeshInstance3D
		_own[name_] = _ink_normals(mi.mesh as ArrayMesh) if mi != null and mi.mesh is ArrayMesh else (mi.mesh if mi != null else null)
		if mi == null:
			# A piece rig.json names but the imported gear file lacks draws nothing (Jamsheed's maul, Dec 2026): say so loudly.
			push_error("RigVisual: no piece %s in %s" % [name_, OWN_GEAR])
	return _own[name_]


static func _own_close() -> void:
	if _own_src != null:
		_own_src.free()
		_own_src = null


## A base with KayKit's own swords, shields, helmet and cape taken off, kept as a figure to copy and not as the file's
## scene: the Cinderlight figures wear none of them, and held in the scene their meshes would sit in video memory.
## Whether `?figures=mj` / `--figures=mj` is on (read once; mj_figure.gd is loaded only then).
static var _mj_flag := -1
static func _mj_on() -> bool:
	if _mj_flag < 0:
		var want := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--figures="):
				want = a.trim_prefix("--figures=")
		if want == "" and OS.has_feature("web"):
			want = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('figures') || ''", true))
		if want == "":
			# The modular figures are the default on both tiers (owner, 11 Dec; the phone tier wears them light: mj_figure.gd).
			# `?figures=kaykit` keeps the KayKit figures.
			want = "mod"
		_mj_flag = 1 if want in ["mj", "slim", "heir", "mod"] else 0
	return _mj_flag == 1


static func _bare(name_: String) -> Node:
	if not _bare_of.has(name_):
		# Templates never enter the tree. Free them before the renderer
		# closes, even if the player has never switched quality levels.
		var window := (Engine.get_main_loop() as SceneTree).root
		if not window.tree_exiting.is_connected(release):
			window.tree_exiting.connect(release, CONNECT_ONE_SHOT)
		loads += 1
		var rig: Node = (load(DIR + name_ + ".glb") as PackedScene).instantiate()
		rig.scene_file_path = ""
		var sk: Node = rig.find_children("*", "Skeleton3D")[0]
		for c in sk.get_parent().get_children():
			if c != sk and c.get_child_count() == 0 and not (c is MeshInstance3D):
				c.free()
		for c in sk.get_children():
			if c is BoneAttachment3D:
				c.free()
		_bare_of[name_] = rig
	return _bare_of[name_]


func _ready() -> void:
	_build()


func configure(cfg: Dictionary) -> void:
	style = cfg.get("style", style)
	body_color = cfg.get("body", body_color)
	accent_color = cfg.get("accent", accent_color)
	_over = cfg.get("over", {})
	has_shield = cfg.get("shield", has_shield)
	_gear = cfg.get("gear", {})
	_eq = cfg.get("eq", {})
	_head_scale = cfg.get("head", _head_scale)
	_rig_kind = cfg.get("rig", "hero" if style == "hero" else _rig_kind)
	_lvl = int(cfg.get("lvl", 0))
	_edge = int(cfg.get("edge", 0))
	_tartan = cfg.get("tartan", false) == true
	_me = cfg.get("me", false) == true
	var s: float = cfg.get("scale", absf(scale.y))
	scale = Vector3(signf(scale.x) * s, s, signf(scale.z) * s)
	if is_inside_tree():
		_build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_kill_tweens()


func _kill_tweens() -> void:
	for tw in [_flash_tw, _tell_tw]:
		if tw != null and tw.is_valid():
			tw.kill()
	_flash_tw = null
	_tell_tw = null


func _build() -> void:
	_kill_tweens()
	# Only the parts this visual made (a caller may hang its own nodes on it: world.gd hangs the hero's lantern). Freed at
	# once, not queued, so a rebuild leaves nothing behind for a frame and the leak check can count exactly.
	for c in [_rig, _trail]:
		if c != null and is_instance_valid(c):
			remove_child(c)
			c.free()
	_rig = null
	_trail = null
	_aim = 0.0  # the tween that brings it back goes with the old rig (new clothes at a duel's end): the hero would stay turned
	_skinned.clear()
	_rigid.clear()
	_weapon = null
	_tip = null
	_cloak_mat = null
	_focus_mat = null
	_odd = int(get_instance_id() % 2)
	_build_cinder()


func _start_player() -> void:
	_ap = AnimationPlayer.new()
	_ap.name = "Anim"
	_rig.add_child(_ap)
	_ap.root_node = NodePath("..")
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_ap.add_animation_library(&"", library())
	# Reconfiguring a moving heir replaces the modular library with the
	# stock one until the new figure streams in. Reset the matching gait
	# table too, so this player never requests a modular-only Jog_A.
	set_gaits({})
	# A roaming Safe figure has no streak to draw. Idle frames clear the
	# trail history, so the first swing can start with a fresh mesh.
	_trail_time = 0.0
	if not Looks.lean():
		_build_trail()
	_chest_off = Quaternion.IDENTITY
	_spine_off = Quaternion.IDENTITY
	_gait_rot.clear()
	_gait_hips = Vector3.INF
	_hip_y = INF
	_lean_axis = Vector3.ZERO
	_over_k = 0.0
	_hips_bone = _sk.find_bone("hips")
	_leg_bones.clear()
	for bn in ["upperleg.l", "upperleg.r"]:
		var b := _sk.find_bone(bn)
		if b >= 0:
			_leg_bones.append([b, _sk.get_bone_rest(b).basis.get_rotation_quaternion()])
	_segs.clear()
	_seg = {}
	_sway = {}
	_hold_node = null
	_action = &""
	play(&"idle")
	tick(0.0)
	if _rig_kind == "hero" and _runtest_speed() > 0.0:
		_runtest = -1.0  # the first hero only
		var rt: Node = (load("res://scripts/rig_runtest.gd") as GDScript).new()
		add_child(rt)
		rt.call(&"setup", self)


## The Cinderlight figure (docs/CHAR_PROOF.md): a KayKit body with every KayKit gear piece taken off and Ashgrave's own
## hung on the bones, in materials that share one shader and one atlas (body and gear; weapon; cloak; a spell focus).
## Pieces that hang from one bone in one material are drawn as one mesh, so a figure is at most eight draws.
func _build_cinder() -> void:
	var look: Dictionary = RigLooks.cinder({"rig": _rig_kind, "over": _over, "eq": _eq, "body": body_color, "accent": accent_color, "lvl": _lvl}, has_shield)
	look.merge(_gear, true)
	_base = look.base
	_rig = _bare(look.base).duplicate(DUPLICATE_SIGNALS | DUPLICATE_GROUPS | DUPLICATE_SCRIPTS)
	_rig.rotation.y = PI
	add_child(_rig)
	_sk = _rig.find_children("*", "Skeleton3D", true, false)[0]
	# Their own: `flash` lights the body material and `set_tell` the weapon's, one figure at a time.
	_body_mat = Mats.copy(cinder_material()) as ShaderMaterial
	_weapon_mat = Mats.copy(cinder_material()) as ShaderMaterial
	var mats: Array = [_body_mat, _weapon_mat]
	for n in _sk.get_children():
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.name == "Head" and not look.own_head:
				mi.free()  # under a closed helm: not drawn, not skinned
				continue
			mi.material_override = _body_mat
			_skinned.append(mi)
	_head_bone = _sk.find_bone("head")
	_chest_bone = _sk.find_bone("chest")
	_hand_bone = _sk.find_bone("hand.r")
	_spine_bone = _sk.find_bone("spine")
	_arm_bones = [_sk.find_bone("upperarm.l"), _sk.find_bone("upperarm.r")]
	var atts := {}
	var groups := {}
	var order: Array = []
	for part in look.parts:
		var at: Array = RigLooks.CINDER_AT[part[1]]
		var xf: Transform3D = at[1]
		if (part as Array).size() > 2:
			xf = xf * Transform3D(Basis.from_scale(Vector3.ONE * float(part[2])), Vector3.ZERO)
		if not atts.has(at[0]):
			atts[at[0]] = _on_bone(at[0], "Own_" + str(at[0]).replace(".", "_"))
		if part[1] == "weapon":
			var mesh := _own_mesh(part[0])
			if mesh == null:
				continue
			var wm := MeshInstance3D.new()
			wm.name = part[0]
			wm.mesh = mesh
			wm.transform = xf
			wm.material_override = _weapon_mat
			(atts[at[0]] as Node3D).add_child(wm)
			_rigid.append(wm)
			_weapon = wm
			_tip = Node3D.new()
			_tip.position = xf * Vector3(0, mesh.get_aabb().end.y, 0)
			(atts[at[0]] as Node3D).add_child(_tip)
			continue
		var key := "%s|%s" % [at[0], at[2]]
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		(groups[key] as Array).append([part[0], xf])
	for key in order:
		var bone: String = (key as String).get_slice("|", 0)
		var kind: String = (key as String).get_slice("|", 1)
		var list: Array = groups[key]
		var mi2 := MeshInstance3D.new()
		mi2.name = str(list[0][0]) if list.size() == 1 else "Own_%s_%s" % [bone.replace(".", "_"), kind]
		if list.size() == 1:
			mi2.mesh = _own_mesh(list[0][0])
			mi2.transform = list[0][1]
		else:
			mi2.mesh = _merged(list)
		if mi2.mesh == null:
			mi2.free()
			continue
		mi2.material_override = _body_mat
		match kind:
			"offhand":
				mi2.material_override = _weapon_mat
			"cloak":
				_cloak_mat = Mats.copy(cinder_material()) as ShaderMaterial
				_cloak_mat.set_shader_parameter("sway", 1.0)
				if Mats.cel():
					_cloak_mat.next_pass = Looks.hull(1.0)
				mats.append(_cloak_mat)
				mi2.material_override = _cloak_mat
				mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"focus":
				_focus_mat = Mats.copy(cinder_material()) as ShaderMaterial
				mats.append(_focus_mat)
				mi2.material_override = _focus_mat
				mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if bone == "hips":
			mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(atts[bone] as Node3D).add_child(mi2)
		_rigid.append(mi2)
	_mats = mats
	var sil := 1.0 if "--proof-sil" in OS.get_cmdline_user_args() else 0.0
	for m in mats:
		m.set_shader_parameter("metal", look.metal)
		m.set_shader_parameter("cloth", look.cloth)
		m.set_shader_parameter("bone", look.bone)
		m.set_shader_parameter("skin_c", look.skin)
		m.set_shader_parameter("fire", look.fire)
		m.set_shader_parameter("fire_k", look.fire_k)
		m.set_shader_parameter("sil", sil)
		if look.has("rim"):
			m.set_shader_parameter("rim_c", look.rim)
	_apply_grain()
	_weapon_mat.set_shader_parameter("fire_k", look.get("weapon_fire_k", look.fire_k))
	if look.get("weapon_fire") != null:
		_weapon_mat.set_shader_parameter("fire", look.weapon_fire)
	_weapon_mat.set_shader_parameter("w_tier", float(look.get("weapon_tier", 0)))
	_weapon_mat.set_shader_parameter("w_plus", float(look.get("weapon_plus", 0)))
	var wr: Dictionary = look.get("weapon_rar", {})
	if not wr.is_empty():
		_weapon_mat.set_shader_parameter("rar", float(wr.rar))
		_weapon_mat.set_shader_parameter("rar_a", wr.a)
		_weapon_mat.set_shader_parameter("rar_b", wr.b)
		_weapon_mat.set_shader_parameter("rar_c", wr.c)
		_weapon_mat.set_shader_parameter("rar_glow", wr.glow)
		_weapon_mat.set_shader_parameter("rar_span", wr.span)
	if _focus_mat != null:
		_focus_mat.set_shader_parameter("fire", look.get("focus_fire", look.fire))
		_focus_mat.set_shader_parameter("fire_k", 1.6)
	_head_scale = float(look.head)
	_hunch = float(look.hunch)
	_arm = float(look.arm)
	_clash = float(look.clash)
	_idle = Clips.IDLE
	_rig.scale = Vector3(float(look.bulk), float(look.tall), float(look.bulk))
	if String(look.get("dress", "")) != "":
		# A figure whose own gear is built in code (rig.json `dress`: game/scripts/<dress>_look.gd), hung on this body's bones
		# in its body material, so it takes the same shading, colours, flash and ink contour as the rest of it.
		(load("res://scripts/%s_look.gd" % look.dress) as GDScript).call(&"dress", self, _sk, _body_mat)
	_shape_from(look.get("shape", {}))
	_hung.clear()
	if not _shape.is_empty():
		for att in atts.values():
			var b := _sk.find_bone((att as BoneAttachment3D).bone_name)
			for c in (att as Node3D).get_children():
				_hung.append([c, (c as Node3D).transform, b])
	_mj = null
	var mj_id := ""
	if _mj_on():
		mj_id = (load("res://scripts/mj_figure.gd") as GDScript).call(&"wanted", _rig_kind)
	if mj_id != "":
		_mj = (load("res://scripts/mj_figure.gd") as GDScript).new()
		_rig.add_child(_mj)
		_mj.call(&"setup", self, _sk, mj_id)
	_start_player()
	# Debug (`--aura=LEVEL`, `--aura=auto`): the sorcery aura on the hero (mod_aura.gd, loaded only then). A rebuild
	# replaces the one it has.
	# With `?figures=` on, the hero wears the aura of the save's sorcery level (`auto`); the page's `?aura=` also sets it.
	# The player's own figure only (`_me`): another player's, a PvP opponent's and War's figures are "hero" rigs too, and
	# the level is this save's.
	if _rig_kind == "hero" and _me:
		var aura := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--aura="):
				aura = a.trim_prefix("--aura=")
		if aura == "" and _mj_on():
			aura = "auto"
			if OS.has_feature("web"):
				var q := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('aura') || ''", true))
				aura = q if q != "" else aura
		if aura != "":
			(load("res://scripts/mod_aura.gd") as GDScript).call(&"attach_arg", self, aura, _clash * 2.4)


## The bone scales of rig.json's "shape" (docs/CONTENT_DATA.md): a bone named without its side (`upperleg`) is both
## sides. A scale is one number or [x, y, z] in the bone's own frame (y runs along the bone). A child bone inherits it,
## so `upperleg` [1, 1.3, 1] makes the whole leg longer. The figure is then raised by what longer legs add (or lowered
## by what shorter ones take), measured in the rest pose, so its feet stay on the ground.
func _shape_from(shape: Dictionary) -> void:
	_shape.clear()
	_rig_y = 0.0
	_rig.position.y = 0.0
	if shape.is_empty():
		return
	for name_ in shape:
		var v: Variant = shape[name_]
		var sc := Vector3(v[0], v[1], v[2]) if v is Array else Vector3.ONE * float(v)
		for side in ["", ".l", ".r"]:
			var b := _sk.find_bone(String(name_) + side)
			if b >= 0 and (side != "" or _sk.find_bone(String(name_) + ".l") < 0):
				_shape.append([b, sc])
	var toe := _sk.find_bone("toes.l")
	if toe < 0:
		return
	_sk.reset_bone_poses()
	var y0 := _sk.get_bone_global_pose(toe).origin.y
	for s in _shape:
		_sk.set_bone_pose_scale(s[0], s[1])
	var y1 := _sk.get_bone_global_pose(toe).origin.y
	_sk.reset_bone_poses()
	_rig_y = (y0 - y1) * _rig.scale.y
	_rig.position.y = _rig_y


## Gear on a reshaped figure stays rigid: each hung piece is given the part of its bone's frame that is not a rotation
## and one even scale (the shear that uneven bone and body scales make as the joints turn) taken off again. The figure's
## own scale (bulk, tall) is counted in, so in the world the piece only turns and moves with the bone.
func _unshear() -> void:
	if _hung.is_empty():
		return
	for h in _hung:
		var n: Node3D = h[0]
		if not is_instance_valid(n):
			continue
		var m: Basis = _rig.basis * _sk.get_bone_global_pose(h[2]).basis
		var k := pow(absf(m.determinant()), 1.0 / 3.0)
		var fix := m.inverse() * m.orthonormalized().scaled(Vector3.ONE * k)
		n.transform = Transform3D(fix, Vector3.ZERO) * (h[1] as Transform3D)


## The grain and the relief finish on this figure's materials, by the quality in force: when it is built, and again from
## _process when the level has changed, so a drop to Safe takes the grain off the figures that are standing there (and
## the texture goes once the last of them has) without waiting for the next scene.
## The relief (the owner's sign-off of 3 Dec 2026): on a desktop at Full quality only. Full is where the grain is;
## a hand-held device gets the grain without the relief. `--proof-nobump` is for the side-by-side picture.
func _apply_grain() -> void:
	_q_rev = Run.quality_rev
	var det := _detail_tex()
	var relief: bool = det != null and not Looks.handheld() and "--proof-nobump" not in OS.get_cmdline_user_args()
	for m in _mats:
		m.set_shader_parameter("detail", det)
		m.set_shader_parameter("detail_k", 0.3 if det != null else 0.0)
		m.set_shader_parameter("bump", RELIEF if relief else 0.0)


## Quality is Safe (FighterVisual.release_rig): drop the grain and, once for each change of level, the gear meshes and
## merged sets that no figure wears now (each sits in video memory; a later figure that wants one opens the file
## again). What a standing figure wears is kept, so nothing is ever held twice.
static func shed() -> void:
	_detail_tex()
	if _shed_rev == Run.quality_rev:
		return
	_shed_rev = Run.quality_rev
	var n := shed_idle()
	if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--qswitch=")):  # debug (perf.gd)
		print("RIG shed dropped=%d kept=%d grain=%s" % [n, _own.size() + _merged_cache.size(), _detail != null])


## Lets go of the gear meshes and merged sets no figure wears now, and says how many. Also called as the tower opens on a
## phone (world.gd): what the land's people wore was 0.7 MB of video memory there.
static func shed_idle() -> int:
	var n := 0
	for cache in [_own, _merged_cache]:
		for k in cache.keys():
			var m: Mesh = cache[k]
			# 2: the cache's reference and `m`
			if m == null or m.get_reference_count() <= 2:
				cache.erase(k)
				n += 1
	return n


## Several pieces of Ashgrave's gear, each with its place on the bone, as one mesh (kept: a set is merged once).
static func _merged(list: Array) -> Mesh:
	var key := ""
	for p in list:
		key += "%s@%s;" % [p[0], str(p[1])]
	if not _merged_cache.has(key):
		var st := SurfaceTool.new()
		var any := false
		for p in list:
			var m := _own_mesh(p[0])
			if m != null:
				# A piece already carries its ink normals in CUSTOM0 as signed bytes (_ink_normals), which SurfaceTool
				# cannot read back ("Extracting Byte/Half formats is not supported"): merge a copy without them. The
				# merged mesh gets its own below, worked out after each piece is in its place.
				var arr := m.surface_get_arrays(0)
				arr[Mesh.ARRAY_CUSTOM0] = null
				var plain := ArrayMesh.new()
				plain.add_surface_from_arrays(m.surface_get_primitive_type(0), arr)
				st.append_from(plain, 0, p[1])
				any = true
		loads += 1
		_merged_cache[key] = _ink_normals(st.commit()) if any else null
	return _merged_cache[key]


## The gear is built with flat facets (make_gear.py), so each face has its own normals, and an ink line pushed along them
## would split at every edge. CUSTOM0 gets the directions of ink_line.gd; the facets' own shading is untouched.
## Done in place (the mesh's old buffers go, so no second copy waits for the gear file to close); a mesh that already has
## CUSTOM0 is left as it is.
static func _ink_normals(m: ArrayMesh) -> ArrayMesh:
	var n_s := m.get_surface_count()
	if n_s == 0 or m.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0:
		return m
	var surfs := []
	for si in n_s:
		surfs.append([m.surface_get_primitive_type(si), m.surface_get_arrays(si), m.surface_get_material(si), m.surface_get_name(si)])
	var whole := surfs.all(func(q: Array) -> bool:
		return q[0] == Mesh.PRIMITIVE_TRIANGLES and q[1][Mesh.ARRAY_NORMAL] != null and not (q[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty())
	var dirs: Array = InkLine.dirs(surfs.map(func(q: Array) -> Array: return q[1])) if whole else []
	m.clear_surfaces()
	for si in n_s:
		var arr: Array = surfs[si][1]
		var flags := 0
		if whole:
			arr[Mesh.ARRAY_CUSTOM0] = InkLine.bytes(dirs[si])
			flags |= Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		m.add_surface_from_arrays(surfs[si][0], arr, [], {}, flags)
		m.surface_set_material(si, surfs[si][2])
		m.surface_set_name(si, surfs[si][3])
	return m


# ---------------------------------------------------------------- distant figures (docs/FIDELITY.md 1.6, docs/CHAR_PROOF.md 6)
# Every Cinderlight rig on screen reports its distance to the camera each frame. From last frame's list: the nearest
# NEAR animate every frame and the rest every second frame (with the time they skipped, so nothing runs slow); beyond
# the nearest MOST a figure is not drawn. Full: 6 and 18. Safe: 4 (the heir and a pack of three) and 12.
const NEAR := {true: 6, false: 4}
## Safe (the phone tier) draws nobody further than this from the camera: a figure that far is a few pixels on a phone, and
## each one drawn holds a bent copy of its meshes in video memory (the land's quarry stop read over its 20 MB with nine).
const SAFE_FAR := 36.0
const MOST := {true: 18, false: 12}
static var _rank_frame := -1
static var _rank_now: Array = []
static var _cut_near := INF
static var _cut_most := INF
static var half_rate := true  # debug: `--proof-fullrate` turns it off (the crowded-land measure compares)
static var stat := {"ticks": 0, "skips": 0, "hidden": 0}


static func _rank(d2: float) -> void:
	var f := Engine.get_process_frames()
	if f != _rank_frame:
		_rank_frame = f
		_rank_now.sort()
		var full := Run.quality_allows("models")
		var n: int = NEAR[full]
		var most: int = MOST[full]
		_cut_near = _rank_now[n - 1] if _rank_now.size() > n else INF
		_cut_most = _rank_now[most - 1] if _rank_now.size() > most else INF
		_rank_now.clear()
	_rank_now.append(d2)


## False when this frame is one the figure sits out (too far to draw, or a far figure's off frame).
func _lod(delta: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not half_rate:
		return true
	var d2 := global_position.distance_squared_to(cam.global_position)
	_rank(d2)
	if is_instance_valid(_mj) and not _me:
		_mj.call(&"street_lod", d2 / maxf(scale.y * scale.y, 1.0))  # a big foe keeps its ink line for longer
	var drawn := d2 <= _cut_most and not _at_lens(cam) and (d2 <= SAFE_FAR * SAFE_FAR or _me or Run.quality_allows("models"))
	if _rig.visible != drawn:
		_rig.visible = drawn
	_seen(drawn, delta)
	if not drawn:
		stat.hidden += 1
		_owed = minf(_owed + delta, 0.5)
		return false
	if d2 > _cut_near and (Engine.get_process_frames() + _odd) % 2 == 0:
		stat.skips += 1
		_owed = minf(_owed + delta, 0.5)
		return false
	stat.ticks += 1
	return true


## Whether the camera behind a walking hero stands in or right behind this figure (walking past Big Gaz put it inside him):
## then it is not drawn. `walks` is the frame such a camera last moved (overworld_hero.gd, world.gd); a fight's camera has none.
func _at_lens(cam: Camera3D) -> bool:
	if _me or int(cam.get_meta(&"walks", -9)) < Engine.get_process_frames() - 2:
		return false
	var off := cam.global_position - global_position
	var k := absf(scale.y)
	if off.y > 2.8 * k:
		return false
	var away := Vector2(off.x, off.z).length()
	if away < 0.8 * k + 0.9:
		return true
	# A little further on, only square in front of it, over the hero.
	var ahead := -cam.global_basis.z
	return away < 1.4 * k + 1.4 and absf(off.x * ahead.z - off.z * ahead.x) < 0.4 * k and off.x * ahead.x + off.z * ahead.z < 0.0


## A figure not drawn for a second gives its bent meshes' video memory back, and has them again the frame it is seen
## (mj_figure.gd `rest`).
func _seen(drawn: bool, delta: float) -> void:
	_unseen = 0.0 if drawn else _unseen + delta
	if is_instance_valid(_mj):
		_mj.call(&"rest", _unseen > 1.0)


## Past this a figure off the screen rests: nearer, its shadow may still fall into view, and a turn of the head finds it.
const REST_FAR := 25.0


## The duel's sparks, numbers and camera aim here. A KayKit figure's head is the top half of it, so the base formula
## (1.4 up) lands in the face: the Cinderlight rows give a chest height per body.
func get_clash_point() -> Vector3:
	return global_position + Vector3(0, _clash * scale.y, 0)


func _on_bone(bone: String, name_: String) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.name = name_
	att.bone_name = bone
	_sk.add_child(att)
	return att


func _build_trail() -> void:
	_trail = (load("res://scripts/blade_trail.gd") as GDScript).new()
	add_child(_trail)


func _process(delta: float) -> void:
	if _q_rev != Run.quality_rev and _body_mat != null:
		_apply_grain()
	if manual_clock or _ap == null:
		return
	# Hidden or off screen: nothing to see, so no pose is computed. The time is owed (a windup that began off screen still
	# ends on time) and the speed reading starts again.
	if not is_visible_in_tree() or not _on_screen():
		_owed = minf(_owed + delta, 0.5)
		_gp = Vector3.INF
		var cam := get_viewport().get_camera_3d()
		if cam != null and global_position.distance_squared_to(cam.global_position) > REST_FAR * REST_FAR:
			_seen(false, delta)
		return
	if not _lod(delta):
		return
	tick(delta + _owed)
	_owed = 0.0


func _on_screen() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var k := absf(scale.y)
	var p := global_position
	if p.distance_to(cam.global_position) < 4.0 * k:
		return true
	for h in [0.0, 1.0, 2.2]:
		if cam.is_position_in_frustum(p + Vector3(0, h * k, 0)):
			return true
	return false


# ---------------------------------------------------------------- playback

## One section of one clip: from `a` to `b` in clip seconds (b < a plays it backwards) at `speed`
## clip seconds per second. `hold` freezes on `a`; `loop` repeats the clip (a native loop).
func _seg_of(clip: StringName, a: float, b: float, speed: float, blend := -1.0) -> Dictionary:
	return {"clip": clip, "a": a, "b": b, "speed": maxf(speed, 0.001), "blend": blend, "hold": false, "loop": false}


func _hold_of(clip: StringName, t: float) -> Dictionary:
	return {"clip": clip, "a": t, "b": t, "speed": 0.0, "blend": 0.0, "hold": true, "loop": false}


func _loop_of(clip: StringName, rate: float, blend: float) -> Dictionary:
	return {"clip": clip, "a": 0.0, "b": 0.0, "speed": rate, "blend": blend, "hold": false, "loop": true}


## Standing: the idle clip, or in a fight the stance of the weapon's family (Clips.STANCES), a short stretch of a clip
## played to and fro.
## Set for a foe in a duel (mj_figure.gd `_fit_duel`): between its blows it stands on guard, not at attention.
var on_guard := false:
	set(v):
		on_guard = v
		_heavy = v and is_instance_valid(_mj) and Clips.HAFTS.has(_mj.get(&"_wname")) and not _rig_kind in Clips.SHIELDED
		if _heavy:
			swings = Clips.HAFTS[_mj.get(&"_wname")]  # where its left hand goes (mj_figure.gd `_both_hands`)
		_moveset_set()
## A duel's foe with both hands on a big weapon: its blows are Clips.HEAVY.
var _heavy := false
func _two() -> bool:
	return _heavy and _ap.has_animation(Clips.GREAT_STAB)  # the library comes after the clothes


func _stance() -> Dictionary:
	return Clips.STANCES.get(("foe_heavy" if _two() else "foe") if on_guard and moveset == "" else moveset, {})


func _rest(blend: float) -> Dictionary:
	var st := _stance()
	if st.is_empty() or not _ap.has_animation(st.clip):
		return _loop_of(_idle, 1.0, blend)
	if not st.has("a"):
		return _loop_of(st.clip, st.get("rate", 1.0), blend)
	var s := _seg_of(st.clip, st.a, st.b, absf(st.b - st.a) / float(st.t), blend)
	s.fro = true
	return s


func _moveset_set() -> void:
	if _ap != null and _action == &"idle" and _loco == &"":
		_run([_rest(0.25)])


func _run(segs: Array) -> void:
	_segs = segs
	_next()


func _next() -> void:
	if _segs.is_empty():
		if _seg.is_empty():
			return
		if _seg.get("repeat", false):
			_start(_seg)
			return
		if _seg.get("fro", false):
			var back := _seg_of(_seg.clip, _seg.b, _seg.a, _seg.speed, 0.0)
			back.fro = true
			_start(back)
			return
		_start(_hold_of(_seg.clip, _seg.b))
		return
	_start(_segs.pop_front())


func _start(s: Dictionary) -> void:
	_seg = s
	# A chain that has reached its idle loop is over: locomotion may take the legs again (without this a hero that
	# slashed, or shot, and then walked off would glide: _action never came back to idle).
	if (s.loop and s.clip in [_idle, _stance().get("clip")]) or s.has("fro"):
		_action = &"idle"
	var blend: float = s.blend if s.blend >= 0.0 else Clips.BLEND
	if s.loop:
		_ap.play_section(s.clip, -1, -1, blend, s.speed)
		_seg_left = INF
	elif s.hold:
		_ap.play_section(s.clip, -1, -1, blend, 0.0)
		_ap.seek(s.a, false)
		_seg_left = INF
	else:
		var rev: bool = s.b < s.a
		_ap.play_section(s.clip, minf(s.a, s.b), maxf(s.a, s.b), blend, -s.speed if rev else s.speed, rev)
		_ap.seek(s.a, false)
		_seg_left = absf(s.b - s.a) / s.speed


## Advance by `dt` seconds: sections change exactly on their boundaries whatever the frame rate.
func tick(dt: float) -> void:
	if _ap == null:
		return
	_since += dt
	_track_speed(dt)
	_undo_offsets()
	var left := dt
	for _guard in 16:
		if _seg_left > left:
			_ap.advance(left)
			_seg_left -= left
			break
		_ap.advance(_seg_left)
		left -= _seg_left
		_next()
	_locomotion(dt)
	_offsets(dt)
	_unshear()
	if _mj != null:
		_mj.call(&"sync")
	_update_trail(dt)


func _offsets(dt: float) -> void:
	_yaw_t += dt
	if _yaw_back >= 0.0 and _yaw_t >= _yaw_dur + _yaw_back:
		_yaw_from = _yaw_to
		_yaw_to = 0.0
		_yaw_t -= _yaw_dur + _yaw_back
		_yaw_dur = 0.25
		_yaw_back = -1.0
	var k := clampf(_yaw_t / _yaw_dur, 0.0, 1.0) if _yaw_dur > 0.0 else 1.0
	var yaw := lerpf(_yaw_from, _yaw_to, k)
	_undo_offsets()
	# A stance with a `turn` stands side on; it is given up faster than a cut lands.
	var side := float(_stance().get("turn", 0.0)) if _action == &"idle" and _loco == &"" else 0.0
	var was := _side
	_side = move_toward(_side, side, dt * (90.0 if side != 0.0 else 420.0))
	if not _sway.is_empty() or _side != was or _aim != _aimed:
		_aimed = _aim  # once more when it is back at 0, however long the last frame was
		_swayed(dt)
	if absf(yaw) > 0.01:
		_chest_off = Quaternion(Vector3.UP, deg_to_rad(yaw))
		_sk.set_bone_pose_rotation(_chest_bone, _chest_off * _sk.get_bone_pose_rotation(_chest_bone))
	if _head_scale != 1.0:
		_sk.set_bone_pose_scale(_head_bone, Vector3.ONE * _head_scale)
	if _hunch != 0.0 and _spine_bone >= 0:
		_spine_off = Quaternion(Vector3.RIGHT, deg_to_rad(_hunch))
		_sk.set_bone_pose_rotation(_spine_bone, _spine_off * _sk.get_bone_pose_rotation(_spine_bone))
	if _arm != 1.0:
		for b in _arm_bones:
			_sk.set_bone_pose_scale(b, Vector3.ONE * _arm)
	for s in _shape:
		var b: int = s[0]
		_sk.set_bone_pose_scale(b, s[1] * (_arm if b in _arm_bones else 1.0) * (_head_scale if b == _head_bone else 1.0))
	_over_k = lerpf(_over_k, _over_want, 1.0 - exp(-dt / Gait.OVER_EASE)) if dt > 0.0 else _over_k
	if _over_k < 0.002 and _over_want <= 0.0:
		_over_k = 0.0
	if _over_k > 0.0 and _hips_bone >= 0:
		_gait_offsets(dt)
	if _mj != null and (not _sway.is_empty() or _calm_k > 0.0 or on_guard or moveset != ""):
		_body(dt)


## The body behind the blade (rig_clips.gd BODY): the hips go down, aside or ahead over feet that stay where the clip has
## them, and the trunk bends, twists and tips, by the channels of the motion on top; between blows by the fighter's
## own way of standing and breathing (CALM).
var off_hand := false  # a drawn thing in the other hand (mj_figure.gd `_offhand_model`)
var _tuck := 0.0
var _calm_k := 0.0
var _calm_t := 0.0
func _body(dt: float) -> void:
	var rest := _action == &"idle" and _loco == &"" and (on_guard or moveset != "")
	_calm_k = move_toward(_calm_k, 1.0 if rest else 0.0, dt * (3.0 if rest else 9.0))
	_calm_t += dt
	var v := {}
	var any := false
	for c: String in Clips.BODY_IN:
		v[c] = _sway_at(c)
	if _calm_k > 0.0:
		var calm: Dictionary = Clips.CALM[_calm()]
		var stand: Dictionary = _stance().get("body", {})
		var k := smoothstep(0.0, 1.0, _calm_k)
		for c: String in v:
			var b: Array = calm.get(c, [0.0, 0.0])
			# The weight goes from foot to foot half as often as the chest fills.
			v[c] += k * (float(b[0]) + float(stand.get(c, 0.0)) + float(b[1]) * sin(_calm_t * TAU / float(calm.t) * (0.5 if c in ["shift", "twist"] else 1.0)))
	for c: String in v:
		any = any or absf(v[c]) > 0.001
	if not any or _hips_bone < 0 or _spine_bone < 0:
		return
	var feet: Array = []
	for side: String in ["l", "r"]:
		var leg := ["upperleg.", "lowerleg.", "foot."].map(func(n: String) -> int: return _sk.find_bone(n + side))
		if not leg.has(-1):
			feet.append([leg, _sk.get_bone_global_pose(leg[2])])
			for b: int in leg:
				_gait_rot.append([b, _sk.get_bone_pose_rotation(b)])
	var hp := _sk.get_bone_pose_position(_hips_bone)
	if _gait_hips.x > 1e8:
		_gait_hips = hp
	# The skeleton faces +Z with its right at -X.
	var over := _sk.get_bone_global_pose(_sk.get_bone_parent(_hips_bone)).basis.inverse() if _sk.get_bone_parent(_hips_bone) >= 0 else Basis.IDENTITY
	_sk.set_bone_pose_position(_hips_bone, hp + over * Vector3(-v.shift, -v.dip, v.drive))
	for f: Array in feet:
		reach(_sk, f[0], (f[1] as Transform3D).origin + Vector3(absf(v.wide), 0.0, v.wide) * (1.0 if f == feet[0] else -1.0))
		var par := _sk.get_bone_global_pose(f[0][1]).basis.orthonormalized()
		_sk.set_bone_pose_rotation(f[0][2], (par.inverse() * (f[1] as Transform3D).basis.orthonormalized()).get_rotation_quaternion())
	var trunk := Basis(Vector3.UP, deg_to_rad(v.twist * 0.5)) * Basis(Vector3.BACK, deg_to_rad(v.tip * 0.5)) * Basis(Vector3.RIGHT, deg_to_rad(v.bend * 0.5))
	for b: int in [_spine_bone, _chest_bone]:
		_gait_rot.append([b, _sk.get_bone_pose_rotation(b)])
		_turned(_sk, b, trunk)
	if absf(v.arm) + absf(v.cross) > 0.01:
		_gait_rot.append([_arm_bones[1], _sk.get_bone_pose_rotation(_arm_bones[1])])
		_turned(_sk, _arm_bones[1], Basis(Vector3.BACK, deg_to_rad(-v.cross)) * Basis(Vector3.RIGHT, deg_to_rad(-v.arm)))
	# What a foe's other hand holds stays by its ribs while the blow is told and struck: the eye is to follow the one that falls.
	_tuck = move_toward(_tuck, 1.0 if off_hand and on_guard and _action in [&"windup", &"strike"] else 0.0, dt * 7.0)
	if _tuck > 0.0:
		var left := ["upperarm.l", "lowerarm.l", "hand.l"].map(func(n: String) -> int: return _sk.find_bone(n))
		for b: int in left:
			_gait_rot.append([b, _sk.get_bone_pose_rotation(b)])
		var ribs := _sk.get_bone_global_pose(_chest_bone)
		reach(_sk, left, _sk.get_bone_global_pose(left[2]).origin.lerp(ribs.origin + ribs.basis.orthonormalized() * Clips.TUCK, smoothstep(0.0, 1.0, _tuck)))


func _calm() -> String:
	if moveset != "":
		return Clips.CALM_OF.get(moveset, "fighter")
	return Clips.CALM_OF.get(_rig_kind, "heavy" if _two() else Clips.CALM_OF.get(_base, "fighter"))


## How hard a blow or a shock moves this body: its weapon's weight in its own blows, its own build in another's.
func _heft() -> float:
	return Clips.HEFT.get(_calm(), 1.0) if on_guard and moveset == "" else 1.0


static func _turned(sk: Skeleton3D, b: int, by: Basis) -> void:
	var par := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.orthonormalized()
	sk.set_bone_pose_rotation(b, (par.inverse() * by * par * Basis(sk.get_bone_pose_rotation(b))).get_rotation_quaternion())


## Bend a limb (`limb`: its three bones from the trunk out) until the end of it is at `on`, in the skeleton's own space.
static func reach(sk: Skeleton3D, limb: Array, on: Vector3) -> void:
	var a := sk.get_bone_global_pose(limb[0]).origin
	var b := sk.get_bone_global_pose(limb[1]).origin
	var h := sk.get_bone_global_pose(limb[2]).origin
	var up := a.distance_to(b)
	var low := b.distance_to(h)
	var way := (on - a).normalized()
	var r := clampf(a.distance_to(on), absf(up - low) + 0.001, up + low - 0.001)
	var out := (b - a) - way * (b - a).dot(way)
	var c := clampf((up * up + r * r - low * low) / (2.0 * up * r), -1.0, 1.0)
	var mid := a + way * up * c + out.normalized() * up * sqrt(1.0 - c * c)
	_turned(sk, limb[0], Basis(Quaternion((b - a).normalized(), (mid - a).normalized())))
	_turned(sk, limb[1], Basis(Quaternion((sk.get_bone_global_pose(limb[2]).origin - sk.get_bone_global_pose(limb[1]).origin).normalized(), (a + way * r - mid).normalized())))


## The duel this figure fights in, or null.
func _duel() -> Node:
	var up := get_parent()
	while up != null and not Run.is_duel(up):
		up = up.get_parent()
	return up


## The hero's cut meets a foe who is not open: it is turned aside.
func _parried() -> bool:
	var d := _duel()
	return d != null and _mj != null and _mj.get(&"_taken") == true and d.get(&"player") == self and (d.pvp as Dictionary).is_empty() and int(d.e_state) in [1, 3]


## The channels of `table` ([at contact, following] or [the windup, at contact, following], from `at`) added to a cut's row.
func _bodied(row: Dictionary, table: Dictionary, at := 0, k := 1.0) -> Dictionary:
	if _mj == null or _mj.get(&"_taken") != true:  # the drawn figures' only: the plain body keeps the clip's own pose (the rig check)
		return row
	var out := row.duplicate()
	table = table.merged(row.get("body", {}), true)
	for c: String in table:
		var t: Array = (table[c] as Array).map(func(x: float) -> float: return x * k)
		out[c] = [t[at], t[mini(at + 1, t.size() - 1)]]
	return out


## The stroke of a cut, `a` to `b` of its clip in `secs`, with a gather in front of it on the drawn figures: body and blade are
## drawn back first (Clips.GATHER of the time; `row.gather`, out of the windup's own tables), then go the whole way in what is left.
func _gathered(row: Dictionary, cut: Dictionary, way: int, clip: StringName, a: float, b: float, secs: float) -> Array:
	if _mj == null or _mj.get(&"_taken") != true:
		return [_seg_of(clip, a, b, absf(b - a) / secs, Clips.BLEND_FAST)]
	row.gather = _bodied(_wound(cut, 0.0).merged({"body": cut.get("body", {})}), Clips.BODY[way], 0, Clips.GATHER_K)
	row.gather.erase("cross")
	var on := lerpf(a, b, 0.12)
	var early := secs * Clips.GATHER
	return [_seg_of(clip, a, on, absf(on - a) / early, Clips.BLEND_FAST), _seg_of(clip, on, b, absf(b - on) / (secs - early), 0.0)]


## A blow taken: `table` of Clips.FLINCH by the way it came (the one who gave it knows), mirrored for the other side.
func _flinch(dir: int) -> Array:
	var d := _duel()
	var way := 0 if dir < 0 else 1
	var k := 1.0 / _heft()
	if d != null and is_instance_valid(d.get(&"enemy")) and is_instance_valid(d.get(&"player")):
		if self == d.player:
			way = int((d.enemy as Node).get(&"_dir"))
			k *= 1.5 if d.cur_attack != null and d.cur_attack.heavy else 1.0
		elif self == d.enemy:
			var cut := int((d.player as Node).get(&"_dir"))
			way = Clips.SLASH[cut] if absi(cut) > 1 else way
			k *= Clips.HEFT.get(d.player.moveset, 1.0)
	return [way, _mirror(Clips.FLINCH[mini(maxi(way, 1), 3)], way == 0), clampf(k, 0.45, 1.7)]


static func _mirror(table: Dictionary, over: bool) -> Dictionary:
	var out := table.duplicate()
	if over:
		for c: String in ["shift", "twist", "tip"]:
			if out.has(c):
				out[c] = (out[c] as Array).map(func(x: float) -> float: return -x)
	return out


## Faster than the run clip goes (rig_gait.gd): lean forward at the hips and the spine, a higher rise and fall of the hips,
## a wider swing of the thighs, all by _over_k. Done on the bones after the clip, and put back by _undo_offsets().
func _gait_offsets(dt: float) -> void:
	var k := _over_k
	if _lean_axis == Vector3.ZERO:
		# This node's right (it faces -Z), in the skeleton's frame.
		_lean_axis = (_sk.global_transform.basis.inverse() * global_transform.basis * Vector3.RIGHT).normalized()
	if Gait.STRIDE_ON:
		for lb in _leg_bones:
			var q := _sk.get_bone_pose_rotation(lb[0])
			var d: Quaternion = (lb[1] as Quaternion).inverse() * q
			if d.w < 0.0:
				d = -d
			var ang := d.get_angle()
			if ang > 0.001:
				_gait_rot.append([lb[0], q])
				_sk.set_bone_pose_rotation(lb[0], (lb[1] as Quaternion) * Quaternion(d.get_axis().normalized(), ang * (1.0 + (Gait.STRIDE - 1.0) * k)))
	var lean := deg_to_rad(_lean_max()) * k
	var hq := _sk.get_bone_pose_rotation(_hips_bone)
	var hp := _sk.get_bone_pose_position(_hips_bone)
	_gait_rot.append([_hips_bone, hq])
	_gait_hips = hp
	_hip_y = hp.y if _hip_y > 1.0e8 else lerpf(_hip_y, hp.y, 1.0 - exp(-dt / 0.4))
	_sk.set_bone_pose_position(_hips_bone, Vector3(hp.x, _hip_y + (hp.y - _hip_y) * (1.0 + Gait.BOB * k), hp.z))
	_sk.set_bone_pose_rotation(_hips_bone, _leaned(_hips_bone, hq, lean * Gait.LEAN_HIPS))
	if _spine_bone >= 0:
		var sq := _sk.get_bone_pose_rotation(_spine_bone)
		_gait_rot.append([_spine_bone, sq])
		_sk.set_bone_pose_rotation(_spine_bone, _leaned(_spine_bone, sq, lean * (1.0 - Gait.LEAN_HIPS)))


func _lean_max() -> float:
	return _gait.lean


## Another clip library's gaits (a table from Gait.gaits()); an empty one for KayKit's again.
func set_gaits(table: Dictionary) -> void:
	_gait = table if not table.is_empty() else Gait.kaykit()
	if _loco != &"":  # walking now: the next tick picks its gait again from the new table
		_loco = &""


## Bone `b`'s rotation `q` with a forward lean of `by` radians added in the skeleton's frame.
func _leaned(b: int, q: Quaternion, by: float) -> Quaternion:
	var par := _sk.get_bone_parent(b)
	var pb := _sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	return (pb.inverse() * Basis(_lean_axis, -by) * pb * Basis(q)).get_rotation_quaternion()


## Take the last chest yaw off again, so a clip without a chest track (stripped as constant on import)
## does not pile yaw up frame after frame.
func _undo_offsets() -> void:
	if not _gait_rot.is_empty():
		for i in range(_gait_rot.size() - 1, -1, -1):
			_sk.set_bone_pose_rotation(_gait_rot[i][0], _gait_rot[i][1])
		_gait_rot.clear()
		if _gait_hips.x < 1e8:
			_sk.set_bone_pose_position(_hips_bone, _gait_hips)
		_gait_hips = Vector3.INF
	if _chest_off != Quaternion.IDENTITY:
		_sk.set_bone_pose_rotation(_chest_bone, _chest_off.inverse() * _sk.get_bone_pose_rotation(_chest_bone))
		_chest_off = Quaternion.IDENTITY
	if _spine_off != Quaternion.IDENTITY:
		_sk.set_bone_pose_rotation(_spine_bone, _spine_off.inverse() * _sk.get_bone_pose_rotation(_spine_bone))
		_spine_off = Quaternion.IDENTITY


## Begin the motion of a cut (`row`, of Clips.MOVESETS or FINISHERS) that lands in `hit` seconds; {} brings the figure
## back to plain standing. Each channel goes on from where it is, so a cut can break into the one before.
func _sway_to(row: Dictionary, hit: float) -> void:
	var on := {}
	for c: String in Clips.SWAY + Clips.BODY_IN:
		var from := _sway_at(c)
		if c in ["turn", "whirl", "roll"]:
			from = wrapf(from, -180.0, 180.0)
		var to: Array = row.get(c, [])
		if not to.is_empty():
			on[c] = [from, to[0], to[1], to[2] if to.size() > 2 else 0.0]
		elif absf(from) > 0.001:
			on[c] = [from, 0.0, 0.0, 0.0]
	var back: Dictionary = row.get("gather", {})
	_gather = {}
	for c: String in on:
		if back.has(c):
			_gather[c] = float(back[c][0])
		elif not c in ["whirl", "roll", "hop"]:
			_gather[c] = on[c][0]
	if back.is_empty():
		_gather = {}
	_sway = on
	_sway_t = 0.0
	_sway_hit = maxf(hit, 0.01)
	_sway_after = float(row.get("after", 0.3))


func _sway_at(c: String) -> float:
	if not _sway.has(c):
		return 0.0
	var k: Array = _sway[c]
	if _sway_t < _sway_hit:
		var t := _sway_t / _sway_hit
		if _gather.has(c):
			var g := t / Clips.GATHER
			return lerpf(k[0], _gather[c], g * (2.0 - g)) if g < 1.0 else lerpf(_gather[c], k[1], (t - Clips.GATHER) / (1.0 - Clips.GATHER))
		return lerpf(k[0], k[1], t * (2.0 - t) if _action == &"windup" else t)
	var u := (_sway_t - _sway_hit) / _sway_after
	return lerpf(k[1], k[2], u / 0.4) if u < 0.4 else lerpf(k[2], k[3], smoothstep(0.4, 1.0, u))


var _side := 0.0
func _swayed(dt: float) -> void:
	_sway_t += dt
	if _sway_t >= _sway_hit + _sway_after:
		_sway = {}
	var lean := deg_to_rad(_sway_at("lean"))
	_rig.rotation = Vector3(lean, PI + deg_to_rad(_sway_at("turn") + _side + _aim), 0.0)
	_rig.position.y = _rig_y + _sway_at("hop")
	if is_instance_valid(_hold_node):
		_hold_node.rotation = Vector3(deg_to_rad(_sway_at("whirl")), deg_to_rad(_sway_at("roll")), 0.0)


func _yaw(to: float, over: float, back := -1.0) -> void:
	_yaw_from = _yaw_now()
	_yaw_to = to
	_yaw_t = 0.0
	_yaw_dur = maxf(over, 0.001)
	_yaw_back = back


## Ground speed of this node (u/s), read from how far it moved since the last tick; a jump (teleport, reparent) is ignored.
func _track_speed(dt: float) -> void:
	var p := global_position
	if dt > 0.0001 and _gp.x < 1.0e8:
		var v := Vector2(p.x - _gp.x, p.z - _gp.z).length() / dt
		if v < 60.0:
			_speed = lerpf(_speed, v, 1.0 - exp(-dt * 20.0))
	_gp = p


## Walk or run, with the clip's rate set from the real ground speed so the planted foot stays put on the ground. The speed
## is the node's own movement; a caller that only calls set_walk and set_pace (nothing moves it) gets the speed those two
## imply (walk x pace x the game's walk speed). The gait is chosen from that speed eased (so it does not flicker where
## one gait hands over to the next) and one gait fades into the other at the same point of the step. The fastest gait's
## clip follows the ground up to its top speed (rig_gait.gd; for the default figures the game's sprint, as the owner decided on 13 Nov);
## faster than that the step rate is held back and the figure leans, bobs and strides out instead (_gait_offsets).
func _locomotion(dt := 0.0) -> void:
	var moving := (_walk > 0.05 or _test_v >= 0.0) and _action == &"idle"
	var v := _speed if _speed > 0.3 else _walk * _pace * Clips.WALK_REF
	if _test_v >= 0.0:
		v = _test_v
	# In this rig's own units. A figure's bulk also scales its stride (the body is scaled along its facing too), so a
	# broad figure takes fewer steps for the same ground: without it the heir's feet slid 20% (the rig check's gait rows).
	var vs := v / maxf(absf(scale.y) * (absf(_rig.scale.z) if _rig != null else 1.0), 0.1)
	var rows: Array = _gait.rows
	var now := -1
	for i in rows.size():
		if rows[i].clip == _loco:
			now = i
	_gv = vs if _loco == &"" or not moving else lerpf(_gv, vs, 1.0 - exp(-dt / Gait.EASE))
	var to := Gait.pick(_gait, now, _gv) if moving else -1
	var want: StringName = rows[to].clip if to >= 0 else &""
	if want != _loco:
		# One gait to another: the new clip starts where the old one is in its step.
		var at := -1.0
		if to >= 0 and now >= 0 and _ap.current_animation == _loco and _ap.has_animation(want):
			var shift := Gait.shift(_ap.get_animation_library(&""), _gait, now, to)
			at = fposmod(_ap.current_animation_position / _ap.current_animation_length + shift, 1.0) * _ap.get_animation(want).length
		_loco = want
		if want == &"":
			_ap.speed_scale = 1.0
			_start(_rest(0.2))
		else:
			_start(_loop_of(want, 1.0, 0.2 if at < 0.0 else Gait.XFADE))
			if at >= 0.0:
				_ap.seek(at, false)
	_over_want = 0.0
	if to >= 0:
		var r := Gait.rate(_gait, to, vs)
		_ap.speed_scale = clampf(r[0], 0.1, 12.0)
		_over_want = r[1]


## Whether `--runtest=N` was given (N times the game's run speed), read once: N, or -1.
static func _runtest_speed() -> float:
	if _runtest < -1.5:
		_runtest = -1.0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--runtest="):
				_runtest = a.trim_prefix("--runtest=").to_float()
	return _runtest


## Debug (rig_runtest.gd): the gait as it is now.
func debug_gait() -> Dictionary:
	var k := maxf(absf(scale.y) * (absf(_rig.scale.z) if _rig != null else 1.0), 0.1)
	var natural := 0.0
	for r in _gait.rows:
		if r.clip == _loco:
			natural = r.natural
	return {"gait": _loco, "rate": _ap.speed_scale, "over": _over_k, "lean": _lean_max() * _over_k, "speed": _speed, "own": (_test_v if _test_v >= 0.0 else _speed) / k,
		"natural": natural, "table": _gait, "own_table": _gait != Gait.kaykit(), "clip_len": _ap.current_animation_length if _ap.current_animation != "" else 0.0}


# ---------------------------------------------------------------- the contract

func play(action: StringName, dir: int = 0, duration: float = 0.3) -> void:
	if _ap == null:
		return
	if action == &"idle" and not _segs.is_empty() and ((_action == &"slash" and Clips.SETTLE.has(moveset) and moveset != "") or (_action == &"strike" and _two())):
		return  # a heavy weapon comes back in its own time (its cut ends in the stance); any other action still breaks in
	var known := true
	var row := {}  # the motion on top (_sway_to), landing in `hit` seconds
	var hit := 0.12
	match action:
		&"idle", &"recover":
			action = &"idle"  # `recover` is dead (docs/RIG_PLAN.md section 1) but must not leave _action on a name nothing resets
			var t := maxf(duration, 0.25)
			_yaw(0.0, t)
			_run([_rest(t)])
			_key = {"clip": _idle, "t": 0.0, "at": t, "moving": true, "speed": 1.0}
		&"taunt":
			_one_shot(Clips.TAUNT, 0.0, Clips.KEY[&"taunt"], Clips.AT[&"taunt"], Clips.BLEND, false)
		&"windup":
			var at := _swing_row(dir)
			row = at
			at = at.get("back", at)
			var w: Array = at.w
			var t2: float = duration * Clips.WINDUP_SHARE
			hit = duration * Clips.TELL_SHARE
			row = _bodied(_wound(row, duration - hit), (Clips.BODY[dir] as Dictionary).merged(row.get("body", {}), true))
			var sp := absf(w[1] - w[0]) / maxf(t2, 0.01)
			var yaw := 0.0
			if dir == AttackDef.Dir.LEFT:
				yaw = -CHEST_YAW
			elif dir == AttackDef.Dir.RIGHT:
				yaw = CHEST_YAW
			_yaw(yaw, t2)
			# Most of the way in the first third, so that the blow can be read at once; the rest drawn out to the moment it always was.
			var near := lerpf(w[0], w[1], 0.7)
			_run([_seg_of(at.clip, w[0], near, sp * 1.75, Clips.BLEND_FAST if _from_attack() else Clips.BLEND), _seg_of(at.clip, near, w[1], sp * 0.5, 0.0)])
			_key = {"clip": at.clip, "t": w[1], "at": t2, "yaw": yaw}
		&"feint":
			var s := _seg.duplicate()
			var now := _ap.current_animation_position
			var sign_ := 1.0 if s.b >= s.a else -1.0
			var half := maxf(duration * 0.5, 0.01)
			var rest: Array = []
			rest.append(_seg_of(s.clip, now, now + Clips.FEINT_NUDGE * sign_, Clips.FEINT_NUDGE / half, 0.0))
			rest.append(_seg_of(s.clip, now + Clips.FEINT_NUDGE * sign_, now, Clips.FEINT_NUDGE / half, 0.0))
			if not s.hold and not s.loop and absf(s.b - now) > 0.0005:
				rest.append(_seg_of(s.clip, now, s.b, s.speed, 0.0))
			_run(rest)
			_sway_after += duration  # the tell stands through the feint
			_key = {"clip": s.clip, "t": now + Clips.FEINT_NUDGE * sign_, "at": half, "yaw": _yaw_to}
			action = &"windup"  # the windup goes on after the feint
		&"strike":
			var at2 := _swing_row(dir)
			var s2: Array = at2.s
			var r2: Array = at2.r
			var t3: float = Clips.STRIKE_TIME  # plan section 3: S in 0.05 s whatever `duration` says
			var cont: bool = _action == &"windup" and _seg.get("clip") == at2.clip
			var y0 := _yaw_now()
			_yaw(0.0, t3 + 0.2)
			_swing_trail(Color(1.0, 0.45, 0.2))
			_glow_tell(Color.BLACK, 0.3)
			var fam := _own_swings()
			if fam and cont:
				s2 = [at2.w[1], s2[1]]  # on from where the windup stood: a cut's own `s` may begin before it
			var blow: Array = [_seg_of(at2.clip, s2[0], s2[1], absf(s2[1] - s2[0]) / t3, 0.0 if cont else Clips.BLEND_FAST)]
			if fam or at2.has("whirl"):
				row = _unwound(at2)
				hit = t3
				for again: Array in at2.get("again", []):
					blow.append(_seg_of(at2.clip, again[0], again[1], absf(again[1] - again[0]) / float(again[2]), 0.0))
				if swings == "chain" and dir < 2:
					chain_lash(to_global(Vector3(0.0, 1.2, -2.2)), t3)
			row = _bodied(row, Clips.BODY[dir], 1)
			hit = t3
			if row.has("bend") and not _two():  # one who stands tall and straight stoops to it, or its blade goes over the head
				var stoop := clampf((_clash - 1.05) * 45.0 - _hunch, 0.0, 16.0)
				row.bend[0] += stoop
				row.get_or_add("arm", [0.0, 0.0])[0] -= stoop
			_run(blow + [_seg_of(at2.clip, r2[0], r2[1], float(at2.get("rest", 1.0)), 0.0), _rest(0.2)])
			_key = {"clip": at2.clip, "t": s2[1], "at": t3, "yaw": y0 * (1.0 - t3 / (t3 + 0.2))}
		&"slash":
			var d2: int = Clips.SLASH.get(dir, 1)
			var at3: Dictionary = Clips.ATTACK[d2]
			var own: Dictionary = (Clips.MOVESETS.get(moveset, {}) as Dictionary).get(d2, {})
			if not own.is_empty() and _ap.has_animation(own.clip):
				at3 = own
			var s3: Array = at3.s
			var r3: Array = at3.r
			var t4 := maxf(duration, 0.01)
			_yaw(0.0, 0.1)
			_swing_trail(Color(1.0, 0.95, 0.8), t4 + float(at3.get("trail", 0.12)))
			row = _bodied(at3, Clips.BODY[d2], 1, Clips.HEFT.get(moveset, 1.0))
			hit = t4
			var cut: Array = _gathered(row, at3, d2, at3.clip, s3[0], s3[1], t4)
			if _parried():  # the blade springs back the way it came
				var off := _mirror(Clips.THROWN, d2 == 0)
				for c: String in off:
					row[c] = [(row.get(c, [0.0]) as Array)[0], off[c][0] * (0.4 if c == "arm" else 1.0)]
				row.turn = [(row.get("turn", [0.0]) as Array)[0], 0.0]
				var away := lerpf(s3[1], s3[0], 0.7)
				cut += [_seg_of(at3.clip, s3[1], away, absf(away - s3[1]) / 0.1, 0.0), _timed_hold(at3.clip, away, 0.06)]
			else:
				for again: Array in at3.get("again", []):  # a second stroke in the same cut: [from, to, seconds]
					cut.append(_seg_of(at3.clip, again[0], again[1], absf(again[1] - again[0]) / float(again[2]), 0.0))
				cut.append(_seg_of(at3.clip, r3[0], r3[1], float(at3.get("rest", 1.4)), 0.0))
			_run(cut + [_rest(0.2)])
			_key = {"clip": at3.clip, "t": s3[1], "at": t4, "yaw": 0.0}
		&"finisher":
			# The killing blow (duel.gd _finish): the family's own clip to its contact in `duration`, then the rest of it.
			var fin: Dictionary = Clips.FINISHERS.get(moveset, Clips.FINISHERS.longsword)
			if not _ap.has_animation(fin.clip):
				play(&"slash", dir, duration)
				return
			var tf := maxf(duration, 0.05)
			var len_f: float = _ap.get_animation(fin.clip).length
			_yaw(0.0, 0.1)
			_swing_trail(Color(1.0, 0.95, 0.8), tf + 0.2)
			row = _bodied(fin, Clips.BODY[2], 1, 1.2)
			hit = tf
			_run(_gathered(row, fin, 2, fin.clip, fin.from, fin.key, tf) + [_seg_of(fin.clip, fin.key, len_f, fin.rest, 0.0), _rest(0.25)])
			_key = {"clip": fin.clip, "t": fin.key, "at": tf, "yaw": 0.0}
		&"parry":
			var p := 1 if dir >= 0 else -1
			row = _bodied({"after": 0.3}, _mirror(Clips.PARRIED, p > 0))
			hit = Clips.AT[&"parry"]
			var t5: float = Clips.AT[&"parry"]
			_swing_trail(Color(1.0, 1.0, 0.9), 0.12)
			_yaw(0.0, 0.1)
			var a: float = 0.30 - t5 if p > 0 else 0.36
			var b: float = 0.30
			var pc := Clips.SLICE
			if (moveset if moveset != "" else swings) in Clips.TWO_HANDED and _ap.has_animation(Clips.GREAT_SLICE):
				pc = Clips.GREAT_SLICE
				a = Clips.PARRY_2H[p][0]
				b = Clips.PARRY_2H[p][1]
			_run([_seg_of(pc, a, b, absf(b - a) / t5, Clips.BLEND_FAST), _timed_hold(pc, b, Clips.PARRY_HOLD),
				_rest(0.15)])
			_key = {"clip": pc, "t": b, "at": t5, "yaw": 0.0}
		&"block":
			var t6: float = Clips.AT[&"block"]
			_yaw(0.0, t6)
			_run([_loop_of(Clips.BLOCKING, 1.0, t6)])
			_key = {"clip": Clips.BLOCKING, "t": 0.0, "at": t6, "moving": true, "speed": 1.0}
		&"guard":
			var k: float = Clips.KEY[&"guard"]
			var t7: float = Clips.AT[&"guard"]
			_yaw(0.0, t7)
			row = _bodied({"after": 0.35}, Clips.BRACE, 0, 1.0 / _heft())
			hit = t7
			_run([_seg_of(Clips.BLOCK_HIT, 0.0, k, k / t7, Clips.BLEND_FAST), _seg_of(Clips.BLOCK_HIT, k, 0.35, 1.5, 0.0),
				_rest(0.2)])
			_key = {"clip": Clips.BLOCK_HIT, "t": k, "at": t7, "yaw": 0.0}
		&"hit":
			var k2: float = Clips.KEY[&"hit"]
			var t8 := maxf(duration, 0.01)
			var how := _flinch(dir)
			row = _bodied({"after": 0.45}, how[1], 0, how[2])
			hit = t8
			var hy := HIT_YAW * (0.0 if how[0] > 1 else 1.0 if how[0] == 1 else -1.0)
			_yaw(hy, t8, 0.15)
			_run([_seg_of(Clips.HIT, 0.0, k2, k2 / t8, Clips.BLEND_FAST), _seg_of(Clips.HIT, k2, 0.667, 1.5, 0.0),
				_rest(0.2)])
			_key = {"clip": Clips.HIT, "t": k2, "at": t8, "yaw": hy}
		&"stagger":
			_glow_tell(Color.BLACK, 0.1)
			var open := _duel()
			if open != null and open.get(&"open_reason") == "parry":  # the blade is thrown back the way it came
				row = _bodied({"after": 0.8}, _mirror(Clips.THROWN, _dir == 0), 0, clampf(1.0 / _heft(), 0.7, 1.2))
				hit = 0.09
			_one_shot(Clips.HIT_HEAVY, 0.0, Clips.KEY[&"stagger"], Clips.AT[&"stagger"], Clips.BLEND_FAST, true)
		&"broken":
			_glow_tell(Color.BLACK, 0.1)
			_one_shot(Clips.PICKUP, 0.0, Clips.KEY[&"broken"], Clips.AT[&"broken"], Clips.BLEND, true)
		&"dodge":
			# dir: -1 left, 1 right (the duel's side steps), 2 forward (the overworld dash), -2 back.
			var clip := Clips.DODGE_F if dir == 2 else (Clips.DODGE_B if dir == -2 else (Clips.DODGE_R if dir > 0 else Clips.DODGE_L))
			var sp2: float = 0.4 / (Clips.DODGE_TIME if absi(dir) < 2 else maxf(duration, 0.1))
			_yaw(0.0, 0.1)
			_run([_seg_of(clip, 0.0, 0.4, sp2, Clips.BLEND_FAST), _rest(0.15)])
			_key = {"clip": clip, "t": Clips.AT[&"dodge"] * sp2, "at": Clips.AT[&"dodge"], "yaw": 0.0}
		&"death":
			_glow_tell(Color.BLACK, 0.1)
			_one_shot(Clips.DEATH, 0.0, Clips.KEY[&"death"], Clips.AT[&"death"], Clips.BLEND, true)
		&"jump":
			# The take-off, then the air loop until "land" (overworld_hero.gd).
			_yaw(0.0, 0.1)
			var up: float = Clips.JUMP_TO - Clips.JUMP_FROM
			_run([_seg_of(Clips.JUMP_START, Clips.JUMP_FROM, Clips.JUMP_TO, up / 0.12, Clips.BLEND_FAST), _loop_of(Clips.JUMP_AIR, 1.0, 0.15)])
			_key = {"clip": Clips.JUMP_START, "t": Clips.JUMP_TO, "at": 0.12, "yaw": 0.0}
		&"land":
			var down: float = Clips.LAND_TO - Clips.LAND_FROM
			_run([_seg_of(Clips.JUMP_LAND, Clips.LAND_FROM, Clips.LAND_TO, down / 0.22, Clips.BLEND_FAST), _rest(0.15)])
			_key = {"clip": Clips.JUMP_LAND, "t": Clips.LAND_TO, "at": 0.22, "yaw": 0.0}
		&"leap":
			# Jamsheed's leap-and-slam: the blade and the feet come down `duration` seconds from now (the whole run-up of
			# the clip, crouch and arc, is fitted into it), then the clip's own recovery at 1x and idle.
			var tl := maxf(duration, 0.2)
			_yaw(0.0, 0.1)
			_glow_tell(Color.BLACK, 0.2)
			_leap_to(tl)
			var len_l: float = library().get_animation(Clips.LEAP).length
			_run([_seg_of(Clips.LEAP, 0.0, Clips.LEAP_IMPACT, Clips.LEAP_IMPACT / tl, Clips.BLEND),
				_seg_of(Clips.LEAP, Clips.LEAP_IMPACT, len_l, 1.0, 0.0), _rest(0.25)])
			_key = {"clip": Clips.LEAP, "t": Clips.LEAP_IMPACT, "at": tl, "yaw": 0.0}
		&"aim":
			# Draw the bow over `duration` and hold it drawn until "shoot" (or anything else).
			var ta := maxf(duration, 0.05)
			_yaw(0.0, 0.1)
			var drawn := _hold_of(Clips.AIM, Clips.AIM_DRAWN)
			_run([_seg_of(Clips.AIM, 0.0, Clips.AIM_DRAWN, Clips.AIM_DRAWN / ta, Clips.BLEND), drawn])
			_key = {"clip": Clips.AIM, "t": Clips.AIM_DRAWN, "at": ta, "yaw": 0.0}
		&"shoot":
			# dir 0: loose an arrow (from the drawn bow, or draw-and-loose); dir 1: throw a knife. The shot leaves `duration`
			# seconds from now.
			var ts := maxf(duration, 0.02)
			_yaw(0.0, 0.1)
			var c2: StringName = Clips.THROW if dir == 1 else Clips.SHOOT
			var k3: float = Clips.THROW_KEY if dir == 1 else Clips.SHOOT_KEY
			var f3: float = Clips.THROW_FROM if dir == 1 else 0.0
			if dir != 1 and _action == &"aim":
				f3 = Clips.SHOOT_KEY - 0.02  # already drawn: just the release
			_run([_seg_of(c2, f3, k3, (k3 - f3) / ts, Clips.BLEND_FAST),
				_seg_of(c2, k3, library().get_animation(c2).length, 1.4, 0.0), _rest(0.2)])
			_key = {"clip": c2, "t": k3, "at": ts, "yaw": 0.0}
		&"cast":
			# dir 0: a bolt thrown from the hand (it leaves `duration` seconds from now); dir 1: a hand raised overhead (a
			# ward, a rune held up), up in `duration`, held a beat, then lowered.
			var tc := maxf(duration, 0.02)
			_yaw(0.0, 0.1)
			if dir == 1:
				_run([_seg_of(Clips.RAISE, 0.0, Clips.RAISE_KEY, Clips.RAISE_KEY / tc, Clips.BLEND_FAST),
					_seg_of(Clips.RAISE, Clips.RAISE_KEY, Clips.RAISE_DOWN, 2.5, 0.0),
					_seg_of(Clips.RAISE, Clips.RAISE_DOWN, library().get_animation(Clips.RAISE).length, 1.4, 0.0), _rest(0.2)])
				_key = {"clip": Clips.RAISE, "t": Clips.RAISE_KEY, "at": tc, "yaw": 0.0}
			else:
				_run([_seg_of(Clips.CAST, 0.0, Clips.CAST_KEY, Clips.CAST_KEY / tc, Clips.BLEND_FAST),
					_seg_of(Clips.CAST, Clips.CAST_KEY, library().get_animation(Clips.CAST).length, 1.2, 0.0), _rest(0.2)])
				_key = {"clip": Clips.CAST, "t": Clips.CAST_KEY, "at": tc, "yaw": 0.0}
		&"victory":
			_one_shot(Clips.CHEER, 0.0, Clips.KEY[&"victory"], Clips.AT[&"victory"], Clips.BLEND, true)
			var pump := _seg_of(Clips.CHEER, Clips.KEY[&"victory"], 1.0, 1.0, 0.0)
			pump.repeat = true
			_segs = [pump]
		_:
			known = false
	if known:
		_dir = dir
		_hits = row.get("hits", []) if action in [&"slash", &"finisher"] else []
		var was := _action
		_action = action
		if (not row.is_empty() or not _sway.is_empty()) and not (action == was and action == &"windup" and row.is_empty()):
			_sway_to(row, hit)
		_since = 0.0
		_loco = &""
		_ap.speed_scale = 1.0


## Whether a windup and a blow are the weapon's own (`swings`: War and the raids) and not the plain ones of a duel's foe.
func _own_swings() -> bool:
	return _two() or Clips.MOVESETS.has(swings) and _ap.has_animation(Clips.MOVESETS[swings][0].clip)


func _swing_row(dir: int) -> Dictionary:
	if _two():
		return Clips.HEAVY.get(dir, Clips.HEAVY[3])
	var plain: Dictionary = Clips.ATTACK.get(dir, Clips.ATTACK[3])
	var own: Dictionary = (Clips.MOVESETS.get(swings, {}) as Dictionary).get(dir, {})
	return own if not own.is_empty() and _ap.has_animation(own.clip) else plain


## The motion on top of a windup, out of the cut's own row: the body turned back against the way it will go and leaning
## away, the blade rolled as the cut holds it. It stands so for `still` seconds until the blow, and eases off if none comes.
func _wound(at: Dictionary, still: float) -> Dictionary:
	var out := {"after": (still + 0.15) / 0.4}
	var back: Dictionary = at.get("back", {})
	for c: String in ["turn", "lean", "roll"]:
		if at.has(c) and not (c == "roll" and at.has("whirl")):  # the wrist of a thrust is turned in the blow itself
			var to: float = at[c][0] if c == "roll" else float(back.get(c, clampf(-0.6 * float(at[c][1]), -Clips.WOUND[c], Clips.WOUND[c])))
			out[c] = [to, to]
	return out


## A cut's motion for the 0.05 s of a blow: whole turns before contact are left out.
func _unwound(at: Dictionary) -> Dictionary:
	var out := at.duplicate()
	if at.has("whirl"):
		var turns := 360.0 * floorf(float(at.whirl[0]) / 360.0)
		out.whirl = (at.whirl as Array).map(func(v: float) -> float: return v - turns)
	return out


func _timed_hold(clip: StringName, t: float, secs: float) -> Dictionary:
	return {"clip": clip, "a": t, "b": t + 0.0001, "speed": 0.0001 / secs, "blend": 0.0, "hold": false, "loop": false}


## Play `clip` from `from` so that clip time `key` lands `at` seconds from now; then hold there
## (`hold`) or play on at 1x and return to idle.
func _one_shot(clip: StringName, from: float, key: float, at: float, blend: float, hold: bool) -> void:
	_yaw(0.0, minf(at, 0.2))
	var segs: Array = [_seg_of(clip, from, key, absf(key - from) / maxf(at, 0.01), blend)]
	if not hold:
		var len_: float = library().get_animation(clip).length
		segs.append(_seg_of(clip, key, len_, 1.0, 0.0))
		segs.append(_rest(0.25))
	_run(segs)
	_key = {"clip": clip, "t": key, "at": at, "yaw": 0.0}


func _from_attack() -> bool:
	return _action in [&"strike", &"slash", &"windup"]


func _yaw_now() -> float:
	var k := clampf(_yaw_t / _yaw_dur, 0.0, 1.0) if _yaw_dur > 0.0 else 1.0
	return lerpf(_yaw_from, _yaw_to, k)


func set_walk(amount: float) -> void:
	_walk = clampf(amount, 0.0, 1.0)


func set_pace(mult: float) -> void:
	_pace = clampf(mult, 1.0, 2.5)


func set_tell(color: Color, t: float) -> void:
	_glow_tell(color, t)


func _glow_tell(color: Color, t: float) -> void:
	if _weapon == null:
		return
	if _tell_tw:
		_tell_tw.kill()
	var from: Color = _weapon_mat.get_shader_parameter("tell") if _weapon.material_override == _weapon_mat else Color.BLACK
	if _weapon.material_override != _weapon_mat:
		var bm := _weapon.material_override as StandardMaterial3D
		bm.emission_enabled = true
		_tell_tw = create_tween()
		_tell_tw.tween_property(bm, "emission", color, maxf(t, 0.01))
		return
	_tell_tw = create_tween()
	_tell_tw.tween_method(func(c: Color) -> void: _weapon_mat.set_shader_parameter("tell", c), from, color, maxf(t, 0.01))


func flash(color: Color) -> void:
	if _flash_tw:
		_flash_tw.kill()
	_flash_tw = create_tween()
	_flash_tw.tween_method(_set_flash, color, Color.BLACK, 0.18)


func _set_flash(c: Color) -> void:
	_body_mat.set_shader_parameter("flash", c)


# Move the drawn body inside the combatant. Never change the duel anchor,
# hit tests, dodge lane or the positions shared by multiplayer.
## The chain and sickle's side cut: the chain runs out from the hand to `target` in `contact` seconds, stays a moment
## and is gone. Drawn only; the cut is scored by the duel.
func chain_lash(target: Vector3, contact: float) -> void:
	if _tip == null or not is_inside_tree():
		return
	var from := (_tip.get_parent() as Node3D).global_position
	var line := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.045, 0.045, 1.0)
	line.mesh = box
	line.material_override = Mats.std({"albedo_color": Color("#20222E"), "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "chain_lash")
	get_tree().current_scene.add_child(line)
	var span := target - from
	var grow := func(t: float) -> void:
		if not is_instance_valid(line) or span.length() < 0.2:
			return
		line.global_position = from + span * t * 0.5
		line.look_at(from + span, Vector3.UP)
		line.scale = Vector3(1, 1, maxf(0.01, span.length() * t))
	grow.call(0.05)
	var tw := line.create_tween()
	tw.tween_method(grow, 0.05, 1.0, maxf(contact, 0.03))
	tw.tween_interval(0.09)
	tw.tween_callback(line.queue_free)


var _step_tw: Tween
var _aim := 0.0  # degrees the drawn figure is turned, + to its left, so that this cut's blade meets its mark
var _aimed := 0.0  # `_aim` as last drawn
var _hits: Array = []  # the playing cut's own `hits` (rig_clips.gd), [] for none
## Step and turn so that the blade is on `target` in `contact` seconds: the point of the blade that lands (`hits`: to the
## right, ahead) is brought onto it. A heavy weapon stays in its blow longer and comes back slower (Clips.SETTLE).
func step_to_cut(target: Vector3, contact: float, family: String) -> void:
	if not is_instance_valid(_mj) or not is_instance_valid(_rig):
		return
	if _step_tw != null and _step_tw.is_valid():
		_step_tw.kill()
	var delta := to_local(target)
	delta.y = 0
	var hits := _hits
	if family == "" and _action == &"windup":
		hits = _swing_row(_dir).get("hits", [])  # a foe steps in before it swings; how far is the duel's to say
	var reach_ := 1.95 if hits.is_empty() or family == "" else Vector2(hits[0], hits[1]).length()
	var least := 0.0
	if family == "" and _two():  # a long weapon's own reach, to the hero itself: half a pace back if it stands too near for the head to land
		var up := _duel()
		if up != null and is_instance_valid(up.get(&"player")):
			delta = to_local((up.get(&"player") as Node3D).global_position)
			delta.y = 0
			least = -0.35
	var step := delta.normalized() * clampf(delta.length() - reach_, least, 1.55)
	var turn := 0.0
	if not hits.is_empty() and delta.z < 0.0:
		turn = clampf(rad_to_deg(atan2(hits[0], hits[1]) - atan2(delta.x, -delta.z)), -Clips.AIM_MOST, Clips.AIM_MOST)
	var settle: Array = Clips.SETTLE.get(swings if _two() else family, Clips.SETTLE[""])
	_step_tw = _rig.create_tween().set_parallel()
	for to: Array in [[_rig, "position:x", step.x], [_rig, "position:z", step.z], [self, "_aim", turn]]:
		_step_tw.tween_property(to[0], to[1], to[2], contact).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if family == "" else Tween.EASE_IN_OUT)
		_step_tw.tween_property(to[0], to[1], 0.0, settle[1]).set_delay(contact + settle[0]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## A leaping slam comes down by the hero, where its ring is drawn (duel_enemy.gd `_slam_at`), and the body goes back after.
func _leap_to(sec: float) -> void:
	var d := _duel()
	if d == null or not is_instance_valid(d.get(&"player")) or not is_instance_valid(_mj):
		return
	var to := to_local((d.player as Node3D).global_position)
	to.y = 0.0
	var step := to.normalized() * clampf(to.length() - Clips.LEAP_REACH, 0.0, 1.6)
	if _step_tw != null and _step_tw.is_valid():
		_step_tw.kill()
	_step_tw = _rig.create_tween().set_parallel()
	for to_: Array in [[_rig, "position:x", step.x], [_rig, "position:z", step.z], [self, "_aim", 14.0 if _two() else 0.0]]:
		_step_tw.tween_property(to_[0], to_[1], to_[2], sec * 0.45).set_delay(sec * 0.5)
		_step_tw.tween_property(to_[0], to_[1], 0.0, 0.5).set_delay(sec + 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _swing_trail(color: Color, t := 0.22) -> void:
	# A blade with an element swings in its colour.
	var el := str(Items.WEAPONS[_eq.weapon].element) if Items.WEAPONS.has(_eq.get("weapon", "")) else ""
	if el != "":
		color = color.lerp(Color(Items.ELEMENT_COLORS.get(el, color)), 0.65)
	_trail_color = color
	_trail_time = t


func _update_trail(delta: float) -> void:
	if _tip == null:
		return
	var swinging := _trail_time > 0.0 and (_gather.is_empty() or _sway_t >= _sway_hit * Clips.GATHER)  # no ink for the drawing back
	if _trail == null:
		if _trail_time <= 0.0:
			return
		_build_trail()
	if _trail_time > 0.0:
		_trail_time -= delta
	_trail.color = _trail_color
	_trail.feed((_tip.get_parent() as Node3D).global_position, _tip.global_position, swinging, delta)


# ---------------------------------------------------------------- debug (look test and rig-contract only)

## What the last play() promised: clip, clip time of the key pose, seconds until it lands, chest yaw.
func debug_key() -> Dictionary:
	return _key


func debug_state() -> Dictionary:
	return {"action": _action, "clip": _ap.current_animation, "pos": _ap.current_animation_position, "segs": _segs.size(), "seg": _seg.duplicate()}


## Bone position in this visual's own frame divided by its scale (so moving, turning, reparenting
## or scaling the node does not change it).
func debug_bone(bone: String) -> Vector3:
	var i := _sk.find_bone(bone)
	var g := _sk.global_transform * _sk.get_bone_global_pose(i)
	return (global_transform.affine_inverse() * g.origin)


func debug_tip() -> Vector3:
	return global_transform.affine_inverse() * debug_tip_global()


## The weapon tip from the bone pose itself (a BoneAttachment3D only moves at the end of the frame).
func debug_tip_global() -> Vector3:
	if _tip == null:
		return global_position
	var att := _tip.get_parent() as BoneAttachment3D
	var i := _sk.find_bone(att.bone_name)
	return _sk.global_transform * _sk.get_bone_global_pose(i) * _tip.position


## Debug (the rig check's bases_agree): this figure with its proportions taken off, so two bodies can be compared bone for bone.
func debug_plain() -> void:
	_undo_offsets()
	_head_scale = 1.0
	_hunch = 0.0
	_arm = 1.0
	for s in _shape:
		_sk.set_bone_pose_scale(s[0], Vector3.ONE)
	_shape.clear()
	for h in _hung:
		if is_instance_valid(h[0]):
			(h[0] as Node3D).transform = h[1]
	_hung.clear()
	_rig.position.y = 0.0
	_rig.scale = Vector3.ONE
	if _head_bone >= 0:
		_sk.set_bone_pose_scale(_head_bone, Vector3.ONE)
	for b in _arm_bones:
		if b >= 0:
			_sk.set_bone_pose_scale(b, Vector3.ONE)


## Move the bone attachments now (they follow the skeleton once per frame on their own).
func debug_sync_attachments() -> void:
	for n in _sk.get_children():
		if n is BoneAttachment3D:
			(n as BoneAttachment3D).on_skeleton_update()


## Pose this (reference) rig at one clip time with a chest yaw, with no blending.
func debug_pose(clip: StringName, t: float, yaw := 0.0) -> void:
	_undo_offsets()
	_segs.clear()
	_ap.play(clip, 0.0, 0.0)
	_ap.seek(t, true)
	_seg = _hold_of(clip, t)
	_seg_left = INF
	_yaw_from = yaw
	_yaw_to = yaw
	_yaw_dur = 0.0
	_yaw_back = -1.0
	_offsets(0.0)
