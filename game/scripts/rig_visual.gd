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

const Looks := preload("res://scripts/look.gd")
const Clips := preload("res://scripts/rig_clips.gd")
const RigLooks := preload("res://scripts/rig_looks.gd")
const BladeTrail := preload("res://scripts/blade_trail.gd")
const DIR := "res://assets/rig/"
const CHEST_YAW := 20.0
const HIT_YAW := 16.0

## The Cinderlight fighter shader (docs/ART_BIBLE.md section 4, docs/FIDELITY.md 2.1 item 4): one shader and one atlas for
## every skin. The atlas alpha is a class per swatch (tools/pack_characters.py CLASS_CODES): emissive 20, skin 60, cloth 120,
## leather 170, keep 190, bone 210, mail 235, plate 255. Plate and mail take `metal`, cloth takes `cloth`, bone takes `bone`,
## leather is pulled into the soot range, keep is the colour as painted, skin is `skin_c` (a fighter's is in the dark, a
## villager's is one of the art bible's four tones), an emissive swatch is `fire` times its grey
## (an eye-line, a coal, a seam). Roughness and metallic are constants per class: no maps. The ember edge is the engine's
## rim term, which only shows where a light falls. `detail` (Full quality only) is the tiling grain map
## (packed/detail: R steel plate, G chainmail, B gambeson, A cloth), read through the second UV set, a box projection
## of the rest pose, so it does not swim; `bump` turns the same grain into relief from its screen-space slope, which
## needs no tangents and no second texture. `sway` moves a cloak by its height. `sil` draws the figure black (the
## silhouette measure of tools/proof_shots.py sil).
const CINDER_SHADER := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float detail_k = 0.0;
uniform float bump = 0.0;
uniform vec4 metal : source_color = vec4(0.27, 0.26, 0.29, 1.0);
uniform vec4 cloth : source_color = vec4(0.35, 0.12, 0.07, 1.0);
uniform vec4 bone : source_color = vec4(0.45, 0.43, 0.39, 1.0);
uniform vec4 fire : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float fire_k = 3.0;
uniform float lift = 0.42;
uniform vec4 skin_c : source_color = vec4(0.115, 0.09, 0.07, 1.0);
uniform float rim_amount = 1.0;
uniform float sway = 0.0;
uniform float sil = 0.0;
uniform vec4 flash : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 tell : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void vertex() {
	if (sway > 0.0) {
		float w = clamp((0.3 - VERTEX.y) * 0.85, 0.0, 1.0);
		w *= w;
		VERTEX.z -= (0.5 + 0.5 * sin(TIME * 1.7 + VERTEX.x * 3.0)) * 0.12 * w * sway;
		VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 4.0) * 0.035 * w * sway;
	}
}
void fragment() {
	vec4 t = texture(atlas, UV);
	float a = t.a;
	float emi = 1.0 - step(0.157, a);
	float skin = step(0.157, a) * (1.0 - step(0.35, a));
	float clo = step(0.35, a) * (1.0 - step(0.57, a));
	float lea = step(0.57, a) * (1.0 - step(0.71, a));
	float kee = step(0.71, a) * (1.0 - step(0.78, a));
	float bon = step(0.78, a) * (1.0 - step(0.87, a));
	float mai = step(0.87, a) * (1.0 - step(0.96, a));
	float pla = step(0.96, a);
	vec3 c = t.rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float met = pla + mai;
	vec3 alb = c * kee;
	alb += metal.rgb * clamp(lum / 0.36, 0.35, 1.25) * (pla + mai * 0.75);
	alb += cloth.rgb * clamp(lum / 0.3, 0.45, 1.3) * clo;
	alb += bone.rgb * clamp(lum / 0.7, 0.35, 1.2) * bon;
	alb += mix(vec3(lum), c, 0.3) * 0.45 * lea;
	alb += skin_c.rgb * (lum / 0.6) * skin;
	if (detail_k > 0.0) {
		vec4 g = texture(detail, UV2 * 2.0);
		float gv = g.r * pla + g.g * mai + g.b * (clo + lea) + g.a * bon + 0.5 * (kee + skin + emi);
		alb *= mix(1.0, 0.5 + gv, detail_k);
		if (bump > 0.0) {
			// Relief from the grain's slope across the screen (no tangents: Mikkelsen's surface-gradient bump).
			vec3 dpx = dFdx(VERTEX);
			vec3 dpy = dFdy(VERTEX);
			vec3 r1 = cross(dpy, NORMAL);
			vec3 r2 = cross(NORMAL, dpx);
			float det = dot(dpx, r1);
			vec3 grad = sign(det) * (dFdx(gv) * r1 + dFdy(gv) * r2);
			NORMAL = normalize(abs(det) * NORMAL - bump * grad);
		}
	}
	// A bare face is plain (docs/ART_BIBLE.md section 1): KayKit's brows, mouth and cheeks are shapes in the mesh, so
	// they showed faintly in the shading. Skin is lit as one plane that faces the viewer, and takes no edge light.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.0, 1.0), skin * 0.92));
	ALBEDO = alb;
	METALLIC = 0.1 + 0.12 * met;
	ROUGHNESS = 0.85 - 0.13 * pla - 0.05 * mai + 0.1 * clo;
	EMISSION = alb * lift * (1.0 - 0.85 * skin) + fire.rgb * lum * fire_k * emi + flash.rgb + tell.rgb * 2.5;
	RIM = rim_amount * (1.0 - emi) * (1.0 - skin);
	RIM_TINT = 0.75;
	if (sil > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0);
		RIM = 0.0;
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
	}
}
"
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
var _owed := 0.0  # time skipped while hidden or off screen
## The head bone's scale: rig.json gives it per figure (the heir 0.68).
var _head_scale := 0.85
var _rig: Node3D
var _sk: Skeleton3D
var _ap: AnimationPlayer
var _skinned: Array[GeometryInstance3D] = []
var _rigid: Array[GeometryInstance3D] = []
var _weapon: GeometryInstance3D
var _body_mat: ShaderMaterial
var _weapon_mat: ShaderMaterial
var _tip: Node3D
var _head_bone := -1
var _rig_kind := "hero"
var _lvl := 0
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
var _clash := 1.4
var _idle: StringName = Clips.IDLE
var _chest_off := Quaternion.IDENTITY  # the chest yaw last added on top of the clip (undone before the next advance)
var _chest_bone := -1
var _hand_bone := -1
var _segs: Array = []
var _seg: Dictionary = {}
var _seg_left := 0.0
var _action := &"idle"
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
var _flash_tw: Tween
var _tell_tw: Tween
var _trail: BladeTrail
var _trail_time := 0.0
var _trail_color := Color(1, 0.9, 0.7)


## Free the four static caches (clips, meshes, gear, atlas and shader). Call it when quality drops to Safe, once the rigs are
## gone (a rig that is still alive keeps what it uses until it is freed): the game then holds no rig resource.
static func release() -> void:
	_lib = null
	_cinder_mat = null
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
		var sh := Shader.new()
		sh.code = CINDER_SHADER
		loads += 2
		_cinder_mat = ShaderMaterial.new()
		_cinder_mat.shader = sh
		_cinder_mat.set_shader_parameter("atlas", load(DIR + "atlas.png"))
		for k in ["flash", "tell"]:
			_cinder_mat.set_shader_parameter(k, Color.BLACK)
	return _cinder_mat


## The tiling grain (0.33 MB with its mipmaps): loaded at Full quality only and dropped again at Safe.
static func _detail_tex() -> Texture2D:
	if not Run.quality_allows("textures") or "--proof-nodetail" in OS.get_cmdline_user_args():
		_detail = null
	elif _detail == null and ResourceLoader.exists(DETAIL):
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
		_own[name_] = mi.mesh if mi != null else null
	return _own[name_]


static func _own_close() -> void:
	if _own_src != null:
		_own_src.free()
		_own_src = null


## A base with KayKit's own swords, shields, helmet and cape taken off, kept as a figure to copy and not as the file's
## scene: the Cinderlight figures wear none of them, and held in the scene their meshes would sit in video memory.
static func _bare(name_: String) -> Node:
	if not _bare_of.has(name_):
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
	_build_trail()
	_chest_off = Quaternion.IDENTITY
	_spine_off = Quaternion.IDENTITY
	_segs.clear()
	_seg = {}
	_action = &""
	play(&"idle")
	tick(0.0)


## The Cinderlight figure (docs/CHAR_PROOF.md): a KayKit body with every KayKit gear piece taken off and Ashgrave's own
## hung on the bones, in materials that share one shader and one atlas (body and gear; weapon; cloak; a spell focus).
## Pieces that hang from one bone in one material are drawn as one mesh, so a figure is at most eight draws.
func _build_cinder() -> void:
	var look: Dictionary = RigLooks.cinder({"rig": _rig_kind, "over": _over, "eq": _eq, "body": body_color, "accent": accent_color, "lvl": _lvl}, has_shield)
	look.merge(_gear, true)
	_rig = _bare(look.base).duplicate(DUPLICATE_SIGNALS | DUPLICATE_GROUPS | DUPLICATE_SCRIPTS)
	_rig.rotation.y = PI
	add_child(_rig)
	_sk = _rig.find_children("*", "Skeleton3D", true, false)[0]
	_body_mat = cinder_material().duplicate() as ShaderMaterial
	_weapon_mat = cinder_material().duplicate() as ShaderMaterial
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
				_cloak_mat = cinder_material().duplicate() as ShaderMaterial
				_cloak_mat.set_shader_parameter("sway", 1.0)
				mats.append(_cloak_mat)
				mi2.material_override = _cloak_mat
				mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"focus":
				_focus_mat = cinder_material().duplicate() as ShaderMaterial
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
	_apply_grain()
	_weapon_mat.set_shader_parameter("fire_k", look.get("weapon_fire_k", look.fire_k))
	if look.get("weapon_fire") != null:
		_weapon_mat.set_shader_parameter("fire", look.weapon_fire)
	if _focus_mat != null:
		_focus_mat.set_shader_parameter("fire", look.get("focus_fire", look.fire))
		_focus_mat.set_shader_parameter("fire_k", 1.6)
	_head_scale = float(look.head)
	_hunch = float(look.hunch)
	_arm = float(look.arm)
	_clash = float(look.clash)
	_idle = Clips.IDLE
	_rig.scale = Vector3(float(look.bulk), float(look.tall), float(look.bulk))
	_start_player()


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
	var n := 0
	for cache in [_own, _merged_cache]:
		for k in cache.keys():
			var m: Mesh = cache[k]
			# 2: the cache's reference and `m`
			if m == null or m.get_reference_count() <= 2:
				cache.erase(k)
				n += 1
	if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--qswitch=")):  # debug (perf.gd)
		print("RIG shed dropped=%d kept=%d grain=%s" % [n, _own.size() + _merged_cache.size(), _detail != null])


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
				st.append_from(m, 0, p[1])
				any = true
		loads += 1
		_merged_cache[key] = st.commit() if any else null
	return _merged_cache[key]


# ---------------------------------------------------------------- distant figures (docs/FIDELITY.md 1.6, docs/CHAR_PROOF.md 6)
# Every Cinderlight rig on screen reports its distance to the camera each frame. From last frame's list: the nearest
# NEAR animate every frame and the rest every second frame (with the time they skipped, so nothing runs slow); beyond
# the nearest MOST a figure is not drawn. Full: 6 and 18. Safe: 4 (the heir and a pack of three) and 12.
const NEAR := {true: 6, false: 4}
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
	var drawn := d2 <= _cut_most
	if _rig.visible != drawn:
		_rig.visible = drawn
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
	_trail = BladeTrail.new()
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
		_start(_hold_of(_seg.clip, _seg.b))
		return
	_start(_segs.pop_front())


func _start(s: Dictionary) -> void:
	_seg = s
	# A chain that has reached its idle loop is over: locomotion may take the legs again (without this a hero that
	# slashed, or shot, and then walked off would glide: _action never came back to idle).
	if s.loop and s.clip == _idle:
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
	_locomotion()
	_offsets(dt)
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


## Take the last chest yaw off again, so a clip without a chest track (stripped as constant on import)
## does not pile yaw up frame after frame.
func _undo_offsets() -> void:
	if _chest_off != Quaternion.IDENTITY:
		_sk.set_bone_pose_rotation(_chest_bone, _chest_off.inverse() * _sk.get_bone_pose_rotation(_chest_bone))
		_chest_off = Quaternion.IDENTITY
	if _spine_off != Quaternion.IDENTITY:
		_sk.set_bone_pose_rotation(_spine_bone, _spine_off.inverse() * _sk.get_bone_pose_rotation(_spine_bone))
		_spine_off = Quaternion.IDENTITY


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


## Walk or run, with the clip's rate set from the real ground speed so the planted foot stays put on the ground. No cap on
## the rate (owner decision, 13 Nov). The speed is the node's own movement; a caller that only calls set_walk and set_pace
## (nothing moves it) gets the speed those two imply (walk x pace x the game's walk speed).
func _locomotion() -> void:
	var moving := _walk > 0.05 and _action == &"idle"
	var v := _speed if _speed > 0.3 else _walk * _pace * Clips.WALK_REF
	# In this rig's own units. A figure's bulk also scales its stride (the body is scaled along its facing too), so a
	# broad figure takes fewer steps for the same ground: without it the heir's feet slid 20% (the rig check's gait rows).
	var vs := v / maxf(absf(scale.y) * (absf(_rig.scale.z) if _rig != null else 1.0), 0.1)
	var want: StringName = &""
	if moving:
		want = Clips.RUN if vs >= Clips.RUN_AT * (0.85 if _loco == Clips.RUN else 1.0) else Clips.WALK
	if want != _loco:
		_loco = want
		if want == &"":
			_ap.speed_scale = 1.0
			_start(_loop_of(_idle, 1.0, 0.2))
		else:
			_start(_loop_of(want, 1.0, 0.2))
	if want == Clips.WALK:
		_ap.speed_scale = clampf(vs / Clips.WALK_NATURAL, 0.1, 12.0)
	elif want == Clips.RUN:
		_ap.speed_scale = clampf(vs / Clips.RUN_NATURAL, 0.1, 12.0)


# ---------------------------------------------------------------- the contract

func play(action: StringName, dir: int = 0, duration: float = 0.3) -> void:
	if _ap == null:
		return
	var known := true
	match action:
		&"idle", &"recover":
			action = &"idle"  # `recover` is dead (docs/RIG_PLAN.md section 1) but must not leave _action on a name nothing resets
			var t := maxf(duration, 0.25)
			_yaw(0.0, t)
			_run([_loop_of(_idle, 1.0, t)])
			_key = {"clip": _idle, "t": 0.0, "at": t, "moving": true, "speed": 1.0}
		&"taunt":
			_one_shot(Clips.TAUNT, 0.0, Clips.KEY[&"taunt"], Clips.AT[&"taunt"], Clips.BLEND, false)
		&"windup":
			var at: Dictionary = Clips.ATTACK.get(dir, Clips.ATTACK[3])
			var w: Array = at.w
			var t2: float = duration * Clips.WINDUP_SHARE
			var sp := absf(w[1] - w[0]) / maxf(t2, 0.01)
			var yaw := 0.0
			if dir == AttackDef.Dir.LEFT:
				yaw = -CHEST_YAW
			elif dir == AttackDef.Dir.RIGHT:
				yaw = CHEST_YAW
			_yaw(yaw, t2)
			_run([_seg_of(at.clip, w[0], w[1], sp, Clips.BLEND_FAST if _from_attack() else Clips.BLEND)])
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
			_key = {"clip": s.clip, "t": now + Clips.FEINT_NUDGE * sign_, "at": half, "yaw": _yaw_to}
			action = &"windup"  # the windup goes on after the feint
		&"strike":
			var at2: Dictionary = Clips.ATTACK.get(dir, Clips.ATTACK[3])
			var s2: Array = at2.s
			var r2: Array = at2.r
			var t3: float = Clips.STRIKE_TIME  # plan section 3: S in 0.05 s whatever `duration` says
			var cont: bool = _action == &"windup" and _seg.get("clip") == at2.clip
			var y0 := _yaw_now()
			_yaw(0.0, t3 + 0.2)
			_swing_trail(Color(1.0, 0.45, 0.2))
			_glow_tell(Color.BLACK, 0.3)
			_run([_seg_of(at2.clip, s2[0], s2[1], absf(s2[1] - s2[0]) / t3, 0.0 if cont else Clips.BLEND_FAST),
				_seg_of(at2.clip, r2[0], r2[1], 1.0, 0.0), _loop_of(_idle, 1.0, 0.2)])
			_key = {"clip": at2.clip, "t": s2[1], "at": t3, "yaw": y0 * (1.0 - t3 / (t3 + 0.2))}
		&"slash":
			var d2: int = Clips.SLASH.get(dir, 1)
			var at3: Dictionary = Clips.ATTACK[d2]
			var s3: Array = at3.s
			var r3: Array = at3.r
			var t4 := maxf(duration, 0.01)
			_yaw(0.0, 0.1)
			_swing_trail(Color(1.0, 0.95, 0.8))
			_run([_seg_of(at3.clip, s3[0], s3[1], absf(s3[1] - s3[0]) / t4, Clips.BLEND_FAST),
				_seg_of(at3.clip, r3[0], r3[1], 1.4, 0.0), _loop_of(_idle, 1.0, 0.2)])
			_key = {"clip": at3.clip, "t": s3[1], "at": t4, "yaw": 0.0}
		&"parry":
			var p := 1 if dir >= 0 else -1
			var t5: float = Clips.AT[&"parry"]
			_swing_trail(Color(1.0, 1.0, 0.9), 0.12)
			_yaw(0.0, 0.1)
			var a: float = 0.30 - t5 if p > 0 else 0.255
			var b: float = 0.30 if p > 0 else 0.20
			_run([_seg_of(Clips.SLICE, a, b, absf(b - a) / t5, Clips.BLEND_FAST), _timed_hold(Clips.SLICE, b, Clips.PARRY_HOLD),
				_loop_of(_idle, 1.0, 0.15)])
			_key = {"clip": Clips.SLICE, "t": b, "at": t5, "yaw": 0.0}
		&"block":
			var t6: float = Clips.AT[&"block"]
			_yaw(0.0, t6)
			_run([_loop_of(Clips.BLOCKING, 1.0, t6)])
			_key = {"clip": Clips.BLOCKING, "t": 0.0, "at": t6, "moving": true, "speed": 1.0}
		&"guard":
			var k: float = Clips.KEY[&"guard"]
			var t7: float = Clips.AT[&"guard"]
			_yaw(0.0, t7)
			_run([_seg_of(Clips.BLOCK_HIT, 0.0, k, k / t7, Clips.BLEND_FAST), _seg_of(Clips.BLOCK_HIT, k, 0.35, 1.5, 0.0),
				_loop_of(_idle, 1.0, 0.2)])
			_key = {"clip": Clips.BLOCK_HIT, "t": k, "at": t7, "yaw": 0.0}
		&"hit":
			var k2: float = Clips.KEY[&"hit"]
			var t8 := maxf(duration, 0.01)
			var hy := HIT_YAW * (1.0 if dir >= 0 else -1.0)
			_yaw(hy, t8, 0.15)
			_run([_seg_of(Clips.HIT, 0.0, k2, k2 / t8, Clips.BLEND_FAST), _seg_of(Clips.HIT, k2, 0.667, 1.5, 0.0),
				_loop_of(_idle, 1.0, 0.2)])
			_key = {"clip": Clips.HIT, "t": k2, "at": t8, "yaw": hy}
		&"stagger":
			_glow_tell(Color.BLACK, 0.1)
			_one_shot(Clips.HIT_HEAVY, 0.0, Clips.KEY[&"stagger"], Clips.AT[&"stagger"], Clips.BLEND_FAST, true)
		&"broken":
			_glow_tell(Color.BLACK, 0.1)
			_one_shot(Clips.PICKUP, 0.0, Clips.KEY[&"broken"], Clips.AT[&"broken"], Clips.BLEND, true)
		&"dodge":
			var clip := Clips.DODGE_R if dir > 0 else Clips.DODGE_L
			var sp2: float = 0.4 / Clips.DODGE_TIME
			_yaw(0.0, 0.1)
			_run([_seg_of(clip, 0.0, 0.4, sp2, Clips.BLEND_FAST), _loop_of(_idle, 1.0, 0.15)])
			_key = {"clip": clip, "t": Clips.AT[&"dodge"] * sp2, "at": Clips.AT[&"dodge"], "yaw": 0.0}
		&"death":
			_glow_tell(Color.BLACK, 0.1)
			_one_shot(Clips.DEATH, 0.0, Clips.KEY[&"death"], Clips.AT[&"death"], Clips.BLEND, true)
		&"jump":
			# Held until "land" (overworld_hero.gd).
			_yaw(0.0, 0.1)
			var pose := _hold_of(Clips.RUN, Clips.JUMP_POSE)
			pose.blend = 0.12
			_run([pose])
			_key = {"clip": Clips.RUN, "t": Clips.JUMP_POSE, "at": 0.12, "yaw": 0.0}
		&"land":
			_run([_seg_of(Clips.PICKUP, Clips.LAND_FROM, 0.0, Clips.LAND_FROM / 0.22, Clips.BLEND_FAST), _loop_of(_idle, 1.0, 0.15)])
			_key = {"clip": Clips.PICKUP, "t": Clips.LAND_FROM, "at": 0.0, "yaw": 0.0}
		&"victory":
			_one_shot(Clips.CHEER, 0.0, Clips.KEY[&"victory"], Clips.AT[&"victory"], Clips.BLEND, true)
			var pump := _seg_of(Clips.CHEER, Clips.KEY[&"victory"], 1.0, 1.0, 0.0)
			pump.repeat = true
			_segs = [pump]
		_:
			known = false
	if known:
		_action = action
		_since = 0.0
		_loco = &""
		_ap.speed_scale = 1.0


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
		segs.append(_loop_of(_idle, 1.0, 0.25))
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


func _swing_trail(color: Color, t := 0.22) -> void:
	_trail_color = color
	_trail_time = t


func _update_trail(delta: float) -> void:
	if _tip == null or _trail == null:
		return
	var swinging := _trail_time > 0.0
	if swinging:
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
