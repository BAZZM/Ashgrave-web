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

const InkLine := preload("res://scripts/ink_line.gd")
const Mats := preload("res://scripts/mats.gd")
const Clips := preload("res://scripts/rig_clips.gd")
const Looks := preload("res://scripts/look.gd")
const DIR := "models/"
const FIGURES := {"hero": "char_heir", "jamsheed": "char_jamsheed", "thrall": "foe_thrall", "bandit": "foe_bandit",
	"wight": "foe_wight", "brute": "foe_brute", "keeper": "foe_keeper", "poacher": "foe_poacher", "hexer": "foe_hexer",
	"seer": "foe_seer", "pyre": "foe_pyre", "guardian1": "boss_cinder_warden", "guardian2": "boss_duelist", "guardian5": "boss_regent"}
## The weapon each figure holds while the flag is on (`--mjweapon=NAME` changes the hero's): models/wpn_NAME.glb, its grip
## and blade axis in models/weapons.json (made from the batch's meta).
const WEAPONS := {"char_heir": "pyre_greatsword", "char_jamsheed": "warden_bell_mace"}
const HANDS := ["hand.r", "hand.l", "handslot.r", "handslot.l"]

static var _flag := -1
## `?figures=slim`: the game's own figures on a slim, adult-proportioned body (models/base_slim.glb, a CC0 mannequin on
## KayKit's skeleton) with their gear re-hung on it and the clips refitted to it (models/anims_slim.glb).
static var _slim := false
## `?figures=heir`: the slim body wearing its own clothes (models/heir_slim.glb, docs/art-to-3d/heirclothes): only
## what the hands hold is re-hung; each cloth keeps its own flat colour.
static var _dressed := false
const DRESSED := {"hero": "heir_slim"}
## `?figures=mod`: the modular figure (docs/art-to-3d/modular): models/mod_body.glb, one body with build sliders (blend
## shapes), wearing pieces by slot (models/mod_<piece>.glb, listed in models/mod_manifest.json), each skinned to the same
## bones and carrying the same sliders. `?outfit=NAME` (OUTFITS) picks the pieces, `?build=bulk:1.5,lean:0.5` sets sliders.
static var _mod := false
static var _outfit := "heir"
static var _build := {}
## `?outfit=` named one of OUTFITS: it is worn whatever is equipped (testing).
static var _outfit_forced := false
## `--mjlevels=blade:99,guard:50` (`?mjlevels=`): skill levels to show instead of the save's, for pictures.
static var _fake_levels := {}
## While one figure's pieces get their materials: material name ("skin" for every skin surface) -> [colour, weight].
static var _tint := {}
## The build sliders run 0..1 from the hero's skills, times this. The body's shapes are subtle today (useful to about
## 2.5); when the asset makes 1.0 the full shape, set this to 1.0.
const BUILD_GAIN := 1.0
const SLAY_TRIM := Color(0.42, 0.02, 0.02)
const WARM_SKIN := Color(0.5, 0.2, 0.1)
const SHAPES := ["bulk", "lean", "broad", "thick_arms", "heavy", "narrow_waist"]
## Every rig kind asks for the modular body; the figure itself then reads the manifest and, for a kind that is not the
## hero and has no outfit there, takes itself away and leaves the KayKit figure as it was (_decide).
const Lineage := preload("res://scripts/heir_lineage.gd")
const MOD_BODY := "mod_body"
var _try_on := 0
## The manifest's `outfits` (name -> pieces, default_build, scale), once read. A foe wears the outfit named for its rig
## kind, so a new outfit in the manifest needs no change here. `_man_pieces`: piece -> its manifest row (slot,
## hides_regions, hides_slots).
static var _man_outfits := {}
static var _man_pieces := {}
static var _man_read := false
const OUTFITS := {
	"heir": ["head_heir_hood", "neck_heir_scarf", "torso_heir_shirt", "arms_heir_wraps", "hands_heir_gloves", "legs_heir_trousers", "feet_heir_boots", "skirt_heir_tabard", "shoulder_l_heir_pauldron"],
	"plate": ["head_helm_test", "neck_heir_scarf", "torso_plate_test", "arms_heir_wraps", "hands_heir_gloves", "legs_heir_trousers", "feet_heir_boots", "skirt_heir_tabard", "shoulder_l_heir_pauldron"],
	"bare": [],
}
## The dressed figures' flat colours, before mjcel reads them. It draws four greys by the brightness of the colour as
## stored (ink below 0.05, deep to 0.16, ash to 0.5, bone above) and sunlight lifts each, so a colour as the artist
## painted it comes out a band or two too pale. _toned() multiplies it by a factor read from this curve at its own
## brightness ([brightness, factor], straight lines between): darks a little over half (leather and navy stay in deep,
## the shadow inside a hood falls to ink), mid-darks most (slate, dusk skin, indigo: deep), mids and lights about half
## (every skin tone, grey cloth and steel: ash), and from 0.84 nothing (bone and white cloth stay bone).
const TONE := [[0.0, 0.55], [0.25, 0.55], [0.34, 0.42], [0.40, 0.39], [0.77, 0.6], [0.79, 0.6], [0.84, 1.0]]
const SLIM := {"hero": "base_slim"}
const SLIM_BODY := Color(0.11, 0.105, 0.1)
static var _waiting := {}  # file -> callables waiting for it
static var _bytes := {}  # id -> PackedByteArray (empty: missing)
static var _lib_mj: AnimationLibrary  # models/anims_mj.glb as the game's clip library, once read (null: not there)
static var _lib_tried := false
## The gaits handed to the RigVisual (rig_gait.gd): each loop's planted-foot speed, slowest first.
## anims_mj.glb, in KayKit's units (as before the table; not measured again by the planted foot).
const MJ_GAITS := [{"clip": "Walking_A", "natural": 0.54}, {"clip": "Running_A", "natural": 1.9}]
## anims_slim.glb's loops in the slim body's metres (times _fit for the figure's own units), and where the left foot
## touches down in the cycle (its anims_slim.json and REPORT.md, "Added: Jog_A and Sprint_A"). Sprint_A is the top
## gait, not Running_A: both plant the foot at about 6.8 m/s, but Running_A does it in a 0.8 s cycle (2.7 m a step,
## the foot down 17% of the time) and Sprint_A in 0.53 s (1.8 m a step), which is a person's sprint.
const SLIM_GAITS := [{"clip": "Walking_A", "natural": 1.3}, {"clip": "Jog_A", "natural": 3.0, "touch": 0.962}, {"clip": "Sprint_A", "natural": 6.8, "touch": 0.971}]
## Loops a library may have beyond KayKit's clip names: they are taken too (gaits).
const LOOPS_MORE := ["Jog_A", "Sprint_A", "Sprint_B"]
## A copy of anims_slim.glb from before Jog_A and Sprint_A (a cached file): its two loops at their true speeds.
const SLIM_GAITS_OLD := [{"clip": "Walking_A", "natural": 1.3}, {"clip": "Running_A", "natural": 6.9}]
## Above the top gait: `over` is full at this many times its top, and the lean then. Sprint_A already leans 12 degrees more than
## the jog and the heir stoops, so little is added.
const SLIM_OVER_FULL := 2.0
const SLIM_LEAN := 3.0


static func _lib_file() -> String:
	return "anims_slim.glb" if _slim else "anims_mj.glb"

var _rv: Node3D  # the RigVisual
var _kk: Skeleton3D
var _id := ""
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
var _hero := false
var _mine := false  # the player's own hero (RigVisual._me)
## The outfit's `scale` (manifest; 1 without) times `--mjscale=`: the whole figure and what it holds, about its feet.
var _scale := 1.0
## Phone-light (Run.quality_level() is "safe"): no spring bones (cloth follows its parent bones), and no ink hull on a
## modular figure that is not the hero.
var _light := false
## Every tier (16 Dec 2026): the build is baked into the joined mesh and a dressed outfit is kept ready-made (_made), so
## figures in one outfit share one mesh with no shapes. Before, only the phone tier did; on desktop each figure held its
## own mesh with six build shapes (seven times the vertex data). `--mjshapes`: as before, to compare.
static var _lean := true
## Modular: the outfit is on and the KayKit figure has been taken over (_worn).
var _taken := false
var _lib_in := false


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
		if want == "":
			# The modular figures are the default on both tiers (owner, 11 Dec; the phone tier wears them light: mj_figure.gd).
			# `?figures=kaykit` keeps the KayKit figures.
			want = "mod"
		_flag = 1 if want in ["mj", "slim", "heir", "mod"] else 0
		_slim = want in ["slim", "heir", "mod"]
		_dressed = want in ["heir", "mod"]
		_mod = want == "mod"
		if _mod:
			var o := _arg("outfit")
			_outfit_forced = o != ""
			_outfit = o if o != "" else "heir"
			for kv in _arg("mjlevels").split(",", false):
				var lv := kv.split(":")
				if lv.size() == 2:
					_fake_levels[lv[0]] = lv[1].to_int()
			for kv in _arg("build").split(",", false):
				var two := kv.split(":")
				if two.size() == 2:
					_build[two[0]] = two[1].to_float()
	if _mod:
		return MOD_BODY
	if _slim:
		return (DRESSED if _dressed else SLIM).get(rig_kind, "")
	if _flag == 1 and not FIGURES.has(rig_kind):
		print("MJ figure: none for rig kind %s" % rig_kind)
	return FIGURES.get(rig_kind, "") if _flag == 1 else ""


## A game argument `--NAME=value`, or on the web the page address's `?NAME=value`.
static func _arg(name_: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name_):
			return a.trim_prefix("--%s=" % name_)
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s') || ''" % name_, true))
	return ""


func setup(rv: Node3D, kk: Skeleton3D, id: String) -> void:
	_rv = rv
	_mine = rv.get(&"_me") == true
	_try_on = int(rv.get_meta(&"lineage_try", 0)) if _mine else 0
	_kk = kk
	_id = id
	name = "MJ_" + id
	if _mod:
		# Nothing of the KayKit figure is touched until the manifest says this kind has an outfit and the outfit is on
		# (but it is hidden meanwhile: _veil).
		visible = false
		_veil()
		if Run.quality_level() == "safe" and not _low_read:
			_fetch_file("low/index.json", _low_in)
		else:
			_fetch_file("mod_manifest.json", _decide)
		return
	_fetch_file(_id + ".glb", _ready_bytes)
	if "--mjkaykit" not in OS.get_cmdline_user_args():
		_fetch_file(_lib_file(), _anims_ready)


## Modular figure, the manifest in: the hero always goes modular; any other kind only when the manifest has an outfit
## named for it. Without one this node goes and the RigVisual forgets it: its KayKit figure, gear, clips and gaits were
## never changed.
## No pack figure first (16 Dec 2026): a figure that is going to be dressed hides its KayKit body until the outfit is
## on. Foes keep a moving silhouette instead: a land foe can engage at any time and is still the same node in a duel.
## For the rest, desktop: every figure. Phone tier: only
## the fighters of a duel (a crowd there can wait seconds for its turn, and a town of nobody reads worse than the pack
## figures). If the outfit is not on within VEIL_MS (a file missing, a slow fetch), the KayKit body shows again
## (sync). `--mjnoveil`: as before.
const VEIL_MS := 6000
const VEIL_LAND_MS := 20000  # on the land nobody waits for it, and a pack figure among the drawn ones looks wrong
## The atlas alpha for cloth is 0.35–0.57 in both Cinder looks. While a
## foe loads, paint its existing rig with one ink swatch. Keep the normal
## shader so flashes, attack tells and the lit outline remain readable.
static var _ink: ImageTexture
var _restore_ink: Array = []
var _veiled: Array = []
var _veil_t := 0
func _veil() -> void:
	if _veil_t != 0 or _taken or not is_instance_valid(_kk) or "--mjnoveil" in OS.get_cmdline_user_args():
		return
	# Before the manifest is read nobody knows whether this kind has an outfit: hidden meanwhile, and _decide shows a
	# kind without one again.
	var kind := str(_rv.get(&"_rig_kind"))
	if _man_read and kind != "hero" and not _man_outfits.has(kind):
		return
	if kind != "hero" and not kind.begins_with("npc_"):
		# As in _turn_of. Each rig already has its own materials, including the blade that will change hands.
		_veil_t = -1
		if "--proof-sil" not in OS.get_cmdline_user_args():
			if _ink == null:
				var tile := Image.create(1, 1, false, Image.FORMAT_RGBA8)
				tile.fill(Color(0.42, 0.42, 0.42, 0.45))
				_ink = ImageTexture.create_from_image(tile)
			for m in _rv.get(&"_mats"):
				_restore_ink.append([m, m.get_shader_parameter("atlas"), m.get_shader_parameter("cloth")])
				m.set_shader_parameter("atlas", _ink)
				m.set_shader_parameter("cloth", Color("#43384f"))
		return
	if Run.quality_level() == "safe" and not _in_duel():
		return
	_veil_t = Time.get_ticks_msec()
	for g in _kk.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).visible:
			(g as GeometryInstance3D).visible = false
			_veiled.append(g)
	if not _veiled.is_empty():
		_hidden[get_instance_id()] = true


func _in_duel() -> bool:
	var up: Node = self
	while up != null and not Run.is_duel(up):
		up = up.get_parent()
	return up != null


func _unveil() -> void:
	_shade_off()
	if _veil_t == -1:
		for entry in _restore_ink:
			entry[0].set_shader_parameter("atlas", entry[1])
			entry[0].set_shader_parameter("cloth", entry[2])
		_restore_ink.clear()
		return
	for g in _veiled:
		if is_instance_valid(g):
			(g as GeometryInstance3D).visible = true
	_veiled.clear()
	_hidden.erase(get_instance_id())


## A foe whose clothes are not made yet stands as a shade: its own slim body (the one its clothes go on, so nothing changes
## size) in an ink wash that drifts off as mist at the feet, a paper charm over the face (Mats.INKSHADE). Dressed, the wash is
## drawn off it stroke by stroke and the charm flies up (_reveal). Only a foe that has to wait is one; before the body itself
## is here (the first second of a session) the pack figure stands in flat ink (_veil).
static var _shade_mesh: ArrayMesh  # every shade's body, one surface and no build shapes; let go with the pieces (_sweep)
static var _charm_mat: Material
var _shade: MeshInstance3D
var _shaded := false
var _charm: MeshInstance3D
var _shade_hid: Array = []
func _shade_up() -> void:
	if _restore_ink.is_empty() or _shaded or Run.quality_level() == "safe":  # no memory for one on the phone tier: flat ink there (_veil)
		return
	for mi: MeshInstance3D in _msk.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta(&"mj_mesh"):
			continue
		mi.layers = 0
		if _shade_mesh == null:
			var st := SurfaceTool.new()
			var body: ArrayMesh = mi.get_meta(&"mj_mesh")
			for si in body.get_surface_count():
				st.append_from(body, si, Transform3D.IDENTITY)
			_shade_mesh = st.commit()
		_shade = MeshInstance3D.new()
		_shade.mesh = _shade_mesh
		_shade.material_override = Mats.shaded("inkshade")
		_msk.add_child(_shade)
		_shade.skin = mi.skin
		_shade.skeleton = ^".."
	_shaded = true
	if _charm_mat == null:
		var img := Image.create(9, 18, false, Image.FORMAT_RGB8)
		img.fill(Mats.CEL_BONE)
		img.fill_rect(Rect2i(2, 2, 5, 4), Mats.CEL_BLOOD)  # the seal, and three strokes of the brush
		for r in [Rect2i(3, 8, 1, 8), Rect2i(2, 9, 6, 1), Rect2i(5, 12, 2, 3)]:
			img.fill_rect(r, Mats.CEL_INK)
		_charm_mat = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "cull_mode": BaseMaterial3D.CULL_DISABLED,
			"texture_filter": BaseMaterial3D.TEXTURE_FILTER_NEAREST, "albedo_texture": ImageTexture.create_from_image(img)})
	var head := BoneAttachment3D.new()
	_msk.add_child(head)
	head.bone_name = "head"
	_charm = MeshInstance3D.new()
	_charm.mesh = QuadMesh.new()
	_charm.mesh.size = Vector2(0.15, 0.3)
	_charm.material_override = _charm_mat
	_charm.position = Vector3(0, 0.1, 0.15)
	head.add_child(_charm)
	for g: GeometryInstance3D in _kk.find_children("*", "GeometryInstance3D", true, false):
		if g.visible:
			g.visible = false
			_shade_hid.append(g)
	visible = true


func _shade_off() -> void:
	if _shade == null:
		return
	_shade.queue_free()
	_shade = null
	for g: Variant in _shade_hid:
		if is_instance_valid(g):
			g.visible = true
	_shade_hid.clear()
	visible = _taken
	if not _taken:
		_charm.queue_free()


## Dressed in front of somebody: the clothes come out of the ink.
func _reveal() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(_charm, "position:y", 0.8, 0.5)
	tw.tween_property(_charm, "rotation:y", TAU, 0.5)
	tw.tween_property(_charm, "scale", Vector3.ONE * 0.05, 0.5)
	tw.finished.connect(_charm.queue_free)
	for mi: MeshInstance3D in _mod_meshes:
		mi.layers = 1
		if mi.name == &"MJMerged":
			mi.material_overlay = Mats.fresh_shaded("inkshade", {"gone": 0.0})
			tw.tween_property(mi.material_overlay, "shader_parameter/gone", 1.0, 0.5)
			tw.finished.connect(mi.set.bind(&"material_overlay", null))


## The figures hidden just now until their outfit is on (_veil), by instance id.
static var _hidden := {}
## True while a figure under `root` is still hidden waiting for its outfit: a duel holds its opening for it
## (duel_enemy.gd), so the foe never attacks before both fighters are on screen.
static func hidden_under(root: Node) -> bool:
	for id in _hidden.keys():
		var f := instance_from_id(id) as Node
		if f == null or not is_instance_valid(f) or (f.get(&"_taken") == true):
			_hidden.erase(id)
		elif root.is_ancestor_of(f):
			return true
	return false


## The fight being fought (duel.gd asks fight_loading through its opening). A fighter still hidden, a piece of a
## fighter still to dress or a join in flight is a fight still loading: its foe does not attack yet. And while the fight
## lasts the crowd behind it is not dressed (_pump): one figure's dressing can take a frame long enough to hide a blow.
static var _fight: WeakRef
static func fight_loading(duel: Node) -> bool:
	_fight = weakref(duel)
	_fighters_first(duel)
	var loading := hidden_under(duel) or not _jobs_first.is_empty() or _joining > 0
	for f in _fighters(duel):
		var fig: Variant = f.get(&"_mj")
		if fig != null and is_instance_valid(fig) and fig.get(&"_taken") != true:
			loading = true
	if loading:
		_held = Engine.get_process_frames()
	return loading


## The frame a fight last said it was held for its fighters. A held fight shows nothing moving and its clock stands
## still, so the dressing takes most of each frame (_budget) and the wait is short: at a few milliseconds a frame a slow
## machine ran out the whole wait (Duel.LOAD_WAIT_MS) and the foe was fought as its bare blocks.
const HELD_MS := 40
const HELD_MOST := 250
static var _held := -9
static func _budget(usual: int) -> int:
	if _held < Engine.get_process_frames() - 1:
		return usual
	var frame := (Engine.get_main_loop() as SceneTree).root.get_process_delta_time() * 1000.0
	return clampi(int(frame * 0.5), HELD_MS, HELD_MOST)


## The same for a fight with flanks (duel_group.gd): every one of the party counts until it wears its outfit, seen or not,
## since its outfit is what says its role. A foe of the land that was still waiting among the crowd when the fight began
## goes to the front of the queue, for the crowd's jobs stand still through a fight.
static func party_loading(duel: Node) -> bool:
	for i in range(_jobs.size() - 1, -1, -1):
		var who := _jobs[i].get_object() as Node if _jobs[i].is_valid() else null
		if who != null and duel.is_ancestor_of(who):
			_jobs_first.push_front(_jobs[i])
			_jobs.remove_at(i)
	var loading := fight_loading(duel) or (duel.get(&"foes") as Array).any(func(f: Dictionary) -> bool:
		var mj: Variant = f.node.get(&"_mj") if is_instance_valid(f.node) else null
		return mj != null and is_instance_valid(mj) and mj.get(&"_taken") != true)
	if loading:
		_held = Engine.get_process_frames()
	return loading


## The hero, the foe and the foes waiting their turn. On the land and in the tower they are the world's own figures,
## not the duel's children.
static func _fighters(duel: Node) -> Array[Node]:
	var out: Array[Node] = []
	for f: Variant in [duel.get(&"player"), duel.get(&"enemy")]:
		if f is Node and is_instance_valid(f):
			out.append(f)
	var more: Variant = duel.get(&"others")
	if more is Array:
		for o: Variant in more:
			var n: Variant = o.get("node") if o is Dictionary else null
			if n is Node and is_instance_valid(n):
				out.append(n)
	return out


## A fighter's jobs queued with the crowd (it stood on the land before the fight) go to the front: the crowd waits
## for the fight's end, and the foe in front of the player must not wait with it (it was fought as bare blocks).
## So does a fighter waiting its turn in the crowd's line (_line: the crowd's jobs stand still through a fight, so the line
## never moved and Big Gaz was fought as blocks to the end), and so does the figure of the crowd that is making the very
## outfit a fighter waits for (_making). The fighters are marked `dress_first`, which _comes_first reads: whatever they
## queue from now on goes to the front too, and their outfit does not join the line.
static func _fighters_first(duel: Node) -> void:
	var keys := {}
	for f in _fighters(duel):
		f.set_meta(&"dress_first", true)
		var fig: Variant = f.get(&"_mj")
		if fig == null or not is_instance_valid(fig) or fig.get(&"_taken") == true:
			continue
		if duel.get(&"started") == true and Time.get_ticks_msec() > int(duel.get(&"_load_wait")):
			fig.call(&"_shade_off")  # the fight would not wait longer: its blows are told on the pack figure
		if fig.get(&"_maker") != true and _making.has(fig.get(&"_made_key")):
			keys[fig.get(&"_made_key")] = true
	if not _line.is_empty():
		var later: Array[Callable] = []
		for job in _line:
			if job.is_valid() and _comes_first(job.get_object()):
				_jobs_first.append(job)
			else:
				later.append(job)
		_line = later
	if _jobs.is_empty():
		return
	var rest: Array[Callable] = []
	for job in _jobs:
		var o: Object = job.get_object() if job.is_valid() else null
		if o != null and (_comes_first(o) or (o.get(&"_maker") == true and keys.has(o.get(&"_made_key")))):
			_jobs_first.append(job)
		else:
			rest.append(job)
	_jobs = rest


## True while a fight is on: the crowd's jobs wait for its end.
static func _crowd_waits() -> bool:
	var f: Variant = _fight.get_ref() if _fight != null else null
	if f == null or not (f as Node).is_inside_tree() or String((f as Node).get(&"result")) != "":
		_fight = null
		return false
	_fighters_first(f as Node)
	return true


func _decide() -> void:
	if not is_instance_valid(_rv) or not is_instance_valid(_kk):
		return
	_read_manifest()
	var kind := str(_rv.get(&"_rig_kind"))
	_hero = kind == "hero"
	if not _hero and not _man_outfits.has(kind):
		print("MJ modular: no outfit for rig kind %s; its KayKit figure stays" % kind)
		_unveil()
		if _rv.get(&"_mj") == self:
			_rv.set(&"_mj", null)
		queue_free()
		return
	_veil()
	var o: Variant = _man_outfit(_outfit_name())
	_take_dyes(o)
	_scale = clampf(float(o.get("scale", 1.0)), 0.2, 5.0) if o is Dictionary else 1.0
	var more := _arg("mjscale")
	if more.is_valid_float() and more.to_float() > 0.0:
		_scale *= more.to_float()
	_light = Run.quality_level() == "safe"
	_lean = _light or "--mjshapes" not in OS.get_cmdline_user_args()
	_fetch_file(_id + ".glb", _ready_bytes)
	if "--mjkaykit" not in OS.get_cmdline_user_args():
		_fetch_file(_lib_file(), _anims_ready)
	if o is Dictionary and str(o.get("weapon", "")) != "":  # on its way with the clothes, so the hand never swaps it in view
		_fetch_file("weapons.json", func() -> void: pass)
		_fetch_file("wpn_%s.glb" % o.weapon, func() -> void: pass)


## Swatches belong to the outfit, never to a shared glTF material. The ready-made mesh key already includes _look_tint(),
## including on Safe.
func _take_dyes(o: Variant) -> void:
	if o is Dictionary and o.get("dyes") is Dictionary:
		for swatch in o.dyes:
			var hex := str(o.dyes[swatch])
			if hex.length() == 6 and Color.html_is_valid(hex):
				_outfit_dyes[swatch] = [Color.html(hex), 1.0]


## The browser fetches the whole outfit into its own cache (none of it comes into the game's memory). Asked for as a figure's turn
## to dress comes and for the one after it, so that the files are there as they are read: four at a time as each was read, a cold
## outfit took most of its time waiting. Once a session; does nothing outside a browser.
static var _sent := {}
func _send_for() -> void:
	var outfit := _outfit_name()
	if not OS.has_feature("web") or _sent.has(outfit) or not _man_outfits.has(outfit):
		return
	_sent[outfit] = true
	var o: Dictionary = _man_outfit(outfit)
	var list: Array = _as_list(o.get("pieces", [])).map(func(pc: String) -> String: return _from("mod_%s.glb" % pc))
	for hand in [o.get("weapon"), o.get("offhand")]:
		if hand:
			list.append(_from("wpn_%s.glb" % hand))
	JavaScriptBridge.eval("%s.forEach(f=>fetch(f).then(r=>r.body.pipeTo(new WritableStream())).catch(()=>{}))" % JSON.stringify(list), true)


## Outfits made before anyone wears them (the desktop tier): a chunk of the land that comes in as the hero walks hands in its
## foes, 80 units or more ahead, where a foe's figure comes only at 60 (overworld_terrain.gd), and the tower the foes of its next
## floor. Each outfit takes its turn in the line by where its foe stands, is joined on a body nobody sees, kept ready-made
## and let go of if nobody comes (_trim). A phone has no memory for that: its browser fetches the files (_send_for), no more.
class Nobody extends Node3D:
	var _rig_kind := ""


static func ahead(root: Node, foes: Array) -> void:
	for e: Dictionary in foes:
		if e.type != "foe" or not _man_outfits.has(e.wild) or root.has_node("Ahead_" + e.wild):
			continue
		var f: Node3D = new()
		f.name = "Ahead_" + e.wild
		f._rv = Nobody.new()
		f._rv._rig_kind = e.wild
		f.add_child(f._rv)
		f.position = e.pos
		root.add_child(f)
		_line.append(f._dress_nobody)
		_start_pump()


func _dress_nobody() -> void:
	_id = MOD_BODY
	_take_dyes(_man_outfit(_outfit_name()))
	_pinned[_id + ".glb"] = true
	var body := _scene(_id + ".glb") if Run.quality_level() != "safe" else null
	if body == null:
		queue_free()
		return
	add_child(body)
	visible = false
	_msk = body.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in _msk.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta(&"mj_mesh", mi.mesh)
		mi.mesh = null
	_wear()


## The phone tier's lighter clothes: the pieces that have a light copy at models/low/ (tools/low_figures.mjs lists them in
## low/index.json), read before the first piece is asked for. Without the list a phone wears what the desktop wears.
static var _low: PackedInt64Array = []  # their names' hashes, in order (the names are 0.1 MB)
static var _low_read := false
## A method of the figure, not a lambda in a static function: _later puts a duel's fighters first by whose call it is.
func _low_in() -> void:
	var b: PackedByteArray = _bytes.get("low/index.json", PackedByteArray())
	var list: Variant = JSON.parse_string(b.get_string_from_utf8()) if not b.is_empty() and not _low_read else null
	_low_read = true  # each figure that waited comes by here; the first finds the list
	if list is Dictionary:
		for f: String in list:
			if list[f].low:
				_low.append(f.hash())
		_low.sort()
		_bytes["low/index.json"] = PackedByteArray()
	_fetch_file("mod_manifest.json", _decide)


## An outfit of the manifest, or null. They are kept as text and read when a figure dresses: ninety of them as
## dictionaries were half a megabyte, at every stop of the phone tier.
static func _man_outfit(outfit: String) -> Variant:
	return JSON.parse_string((_man_outfits[outfit] as PackedByteArray).get_string_from_utf8()) if _man_outfits.has(outfit) else null


static func _read_manifest() -> void:
	if _man_read:
		return
	var b: PackedByteArray = _bytes.get("mod_manifest.json", PackedByteArray())
	var man: Variant = JSON.parse_string(b.get_string_from_utf8()) if not b.is_empty() else null
	if not (man is Dictionary):
		push_warning("MJ modular: no manifest; only the hero goes modular, in the built-in outfit")
		_man_read = _bytes.has("mod_manifest.json")  # a request that failed is asked again by the next figure (_get)
		return
	# Hundreds of pieces and a few dozen different rows: alike ones share a row (a dictionary each was 0.8 MB).
	var rows := {}
	for pc in (man as Dictionary).get("pieces", []):
		if pc is Dictionary:
			var file := str(pc.get("file", ""))
			pc.erase("file")
			var alike := JSON.stringify(pc)
			if not rows.has(alike):
				rows[alike] = pc
			_man_pieces[file.trim_suffix(".glb")] = rows[alike]
	if (man as Dictionary).get("outfits") is Dictionary:
		for o: String in man.outfits:
			if man.outfits[o] is Dictionary and not (Run.quality_level() == "safe" and (o.begins_with("npc_home_") or "@at_" in o)):  # they never come to a phone (homecoming.gd, _place_of)
				_man_outfits[o] = JSON.stringify(man.outfits[o], "", false, true).to_utf8_buffer()
	_man_read = true
	_bytes["mod_manifest.json"] = PackedByteArray()  # read


## The manifest outfit this figure answers to: `?outfit=` when given, else the one named for its rig kind (the hero
## without `?outfit=` has none: it wears the wear table).
func _outfit_name() -> String:
	var kind := str(_rv.get(&"_rig_kind"))
	if kind == "hero":
		return _outfit if _outfit_forced else ""  # `?outfit=` dresses the hero only
	# A foe met in a dungeon hall wears that hall's version of its clothes, where the manifest has one.
	var there := "%s@%s" % [kind, Run.hall()]
	if _man_outfits.has(there):
		return there
	if _place == "?":
		_place = _place_of(_rv)
	there = "%s@at_%s" % [kind, _place]
	return there if _man_outfits.has(there) else kind


## The place whose dress this figure wears (tools/tailor_places.py), picked once, when it dresses: a figure that crosses a
## border keeps its clothes. Desktop tier, the open land alone. `--mjplace=salt` tells it, for pictures.
var _place := "?"
static func _place_of(who: Node3D) -> String:
	var told := _arg("mjplace")
	if told != "" or Run.quality_level() == "safe" or not who.is_inside_tree():
		return told
	if who.get(&"_rig_kind") == &"guardian5" and Run.data.get("flags", {}).has("throne"):
		return "throne"  # the Usurper King (enemy_def.gd)
	var scene := who.get_tree().current_scene
	if scene == null or scene.scene_file_path != "res://scenes/overworld.tscn":
		return ""
	var at := Vector2(who.global_position.x, who.global_position.z)
	for town in [["salt", Land.SALT, 56.0], ["spa", Land.SPA, 70.0]]:  # with their newer quarters, which Land.biome calls the dale
		if at.distance_to(town[1]) < town[2]:
			return town[0]
	return Land.biome(at.x, at.y)


## models/anims_mj.glb: the game's 27 clips under KayKit's names on KayKit's skeleton, made from motion-captured clips for
## real proportions and timed to the same key seconds (rig_clips.gd). When it is there it replaces the KayKit library on
## this figure's player, so the fight code runs unchanged; the arm correction is then off. `--mjkaykit`: KayKit's clips.
func _anims_ready() -> void:
	if not is_instance_valid(_rv):
		return
	if not _lib_tried:
		if not _bytes.has(_lib_file()):
			return  # the request failed and the next figure asks again (_get): this one keeps KayKit's clips
		_lib_tried = true
		_lib_mj = _read_lib()
		if _lib_mj != null:
			print("MJ clips: %d from %s" % [_lib_mj.get_animation_list().size(), _lib_file()])
	_lib_in = true
	_apply_lib()


## The library goes on this figure's player; a modular figure waits until it has taken over (its KayKit body, still
## showing while the pieces load, keeps KayKit's clips and gaits).
func _apply_lib() -> void:
	if not _lib_in or (_mod and not _taken) or not is_instance_valid(_rv):
		return
	var ap: AnimationPlayer = _rv.get(&"_ap")
	if _lib_mj == null or ap == null:
		return
	ap.stop(true)  # or the new clip is blended in from nothing, and the figure gets up off the ground as its clothes appear
	ap.remove_animation_library(&"")
	ap.add_animation_library(&"", _lib_mj)
	_give_gaits()
	var seg: Dictionary = _rv.get(&"_seg")
	if not seg.is_empty():
		_rv.call(&"_start", seg)


## The clips of anims_mj.glb with their tracks pointed where the KayKit library's point, and the same loop modes.
## Tell the RigVisual its gaits for this library: each loop's natural speed in the figure's own units (so again when
## the model arrives and _fit is known).
func _give_gaits() -> void:
	var ap: AnimationPlayer = _rv.get(&"_ap") if is_instance_valid(_rv) else null
	if _lib_mj == null or ap == null or not ap.has_animation_library(&"") or ap.get_animation_library(&"") != _lib_mj:
		return
	var Gait: GDScript = load("res://scripts/rig_gait.gd")
	if not _slim:
		_rv.call(&"set_gaits", Gait.call(&"gaits", MJ_GAITS, -1.0, 6.0, 12.0))
		return
	var rows: Array = []
	var has_new := _lib_mj.has_animation(&"Sprint_A") and _lib_mj.has_animation(&"Jog_A")
	var top_run := _arg("mjgait") == "run"  # debug, to compare: Running_A as the top gait in place of Sprint_A
	for g in (SLIM_GAITS if has_new else SLIM_GAITS_OLD):
		var r: Dictionary = g.duplicate()
		if top_run and g.clip == "Sprint_A":
			r = SLIM_GAITS_OLD[1].duplicate()
		# Sprint_B: the same sprint held more upright (60% of the lean, head level); `--mjgait=a` keeps Sprint_A to compare.
		if g.clip == "Sprint_A" and not top_run and _arg("mjgait") != "a" and _lib_mj.has_animation(&"Sprint_B"):
			r.clip = "Sprint_B"
			r.touch = 0.938
		r.natural = float(g.natural) * _fit
		rows.append(r)
	_rv.call(&"set_gaits", Gait.call(&"gaits", rows, -1.0, SLIM_OVER_FULL, SLIM_LEAN))


static func _read_lib() -> AnimationLibrary:
	var scene := _scene(_lib_file())
	_packed.erase(_lib_file())  # read once into the library below
	_bytes[_lib_file()] = PackedByteArray()
	_pinned[_lib_file()] = true  # never fetched again
	if scene == null:
		return null
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		scene.free()
		return null
	var src := (players[0] as AnimationPlayer).get_animation_library(&"")
	var kk: AnimationLibrary = (load("res://scripts/rig_visual.gd") as GDScript).call(&"library")
	var base := ""
	for n in kk.get_animation_list():
		var a := kk.get_animation(n)
		if a.get_track_count() > 0:
			base = String(a.track_get_path(0)).get_slice(":", 0)
			break
	var out := AnimationLibrary.new()
	for n in src.get_animation_list():
		var gait_loop := String(n) in LOOPS_MORE
		var extra := String(n) in Clips.EXTRA
		if not kk.has_animation(n) and not gait_loop and not extra:
			continue
		var a := src.get_animation(n).duplicate(true) as Animation
		# A figure here follows the clips' rotations and the hips' movement only (sync): the other bones' position and
		# scale tracks, two thirds of the keys, are left out of memory.
		for t in range(a.get_track_count() - 1, -1, -1):
			var bone := String(a.track_get_path(t)).get_slice(":", 1)
			var kind := a.track_get_type(t)
			if kind == Animation.TYPE_SCALE_3D or (kind == Animation.TYPE_POSITION_3D and bone not in ["hips", "root"]):
				a.remove_track(t)
		for t in a.get_track_count():
			var path := String(a.track_get_path(t))
			a.track_set_path(t, NodePath(base + ":" + path.get_slice(":", 1)))
		a.loop_mode = Animation.LOOP_LINEAR if gait_loop else (Animation.LOOP_NONE if extra else kk.get_animation(n).loop_mode)
		out.add_animation(n, a)
	var scene_rests := {}
	for sk: Skeleton3D in scene.find_children("*", "Skeleton3D", true, false):
		for b in sk.get_bone_count():
			scene_rests[sk.get_bone_name(b)] = sk.get_bone_rest(b).basis.get_rotation_quaternion()
	scene.free()
	var missing := 0
	for n in kk.get_animation_list():
		if not out.has_animation(n):
			missing += 1
	if missing > 0:  # a clip anims_mj.glb lacks: KayKit's own
		for n in kk.get_animation_list():
			if not out.has_animation(n):
				out.add_animation(n, kk.get_animation(n).duplicate(true))  # its own: _rest_keys adds to it
		print("MJ clips: %d taken from KayKit" % missing)
	_rest_keys(out, scene_rests)
	return out


## The glTF reader leaves out a bone's track where the clip holds it at rest, and a bone without a track keeps whatever
## the last clip gave it. The spinning killing blows (2H_Melee_Attack_Spin, 2H_Melee_Attack_Spinning) alone turn `root`,
## so one cut short by the victory pose left the hero turned round for good. Every clip here gets a rest key for each
## bone that another clip turns, so any clip, the walk above all, puts the whole figure straight.
static func _rest_keys(lib: AnimationLibrary, rests: Dictionary) -> void:
	var turned := {}
	for n in lib.get_animation_list():
		var a := lib.get_animation(n)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				turned[a.track_get_path(t)] = true
	for n in lib.get_animation_list():
		var a := lib.get_animation(n)
		for path: NodePath in turned:
			var bone := String(path).get_slice(":", 1)
			if rests.has(bone) and a.find_track(path, Animation.TYPE_ROTATION_3D) < 0:
				var t := a.add_track(Animation.TYPE_ROTATION_3D)
				a.track_set_path(t, path)
				a.rotation_track_insert_key(t, 0.0, rests[bone])


static func _from(file: String) -> String:
	var at := _low.bsearch(file.hash())
	return DIR + ("low/" if at < _low.size() and _low[at] == file.hash() else "") + file


## The bytes of `file` (under DIR at the site root), then `done` is called (empty bytes: missing). Cached for the session.
## A request that fails is not kept: `done` finds no bytes, and the next figure to want the file asks again, until it
## has failed FAIL_MAX times (then it is missing for the session, so a file that is not there is not asked for forever).
## Static, and its callbacks too: a figure freed while a file is on its way (a duel's configure, a kind without an
## outfit) must not take the request's own callback with it, or the file would never arrive for the others.
static func _fetch_file(file: String, done: Callable) -> void:
	var from := _from(file)
	if _bytes.has(file):
		_later(done)
		return
	if not OS.has_feature("web"):
		# The desktop build packs the files at res://models/ (tools/desktop.py); a run from the repo reads them beside game/.
		var f := FileAccess.open("res://" + from, FileAccess.READ)
		if f == null:
			f = FileAccess.open("res://../" + from, FileAccess.READ)
		_bytes[file] = f.get_buffer(f.get_length()) if f != null else PackedByteArray()
		_later(done)
		return
	if _waiting.has(file):
		(_waiting[file] as Array).append(done)
		return
	_waiting[file] = [done]
	var http := HTTPRequest.new()
	http.accept_gzip = false  # a host that gzips (GitHub Pages): the browser has already unpacked the body, and unpacking it again fails
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(http)  # the root may be busy adding children (a scene being set up)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		_got(file, body, result == HTTPRequest.RESULT_SUCCESS and code == 200))
	var url := str(JavaScriptBridge.eval("new URL(%s, document.baseURI).href" % JSON.stringify(from), true))
	(func() -> void:
		if http.request(url) != OK:
			http.queue_free()
			_got(file, PackedByteArray(), false)).call_deferred()


const FAIL_MAX := 3
static var _failed := {}  # file -> requests that failed
static func _got(file: String, body: PackedByteArray, ok: bool) -> void:
	if ok:
		_failed.erase(file)
		_bytes[file] = body
	else:
		_failed[file] = int(_failed.get(file, 0)) + 1
		if int(_failed[file]) >= FAIL_MAX:
			_bytes[file] = PackedByteArray()
	_arrived(file)


static func _arrived(file: String) -> void:
	var cbs: Array = _waiting.get(file, [])
	_waiting.erase(file)
	for cb in cbs:
		_later(cb)


## Work for a later frame (a file's bytes are in, a figure is ready to dress): queued, and each frame runs jobs only
## until JOB_MS is spent, so a town of figures dressing, or a foe dressing in a duel, never holds a frame for long.
## A figure freed meanwhile is skipped.
const JOB_MS := 5
const JOB_MS_FIRST := 12
static var _jobs: Array[Callable] = []
static var _jobs_first: Array[Callable] = []
static var _pumping := false
## Whether this figure dresses before the crowd.
var _ahead := false  # a boss whose turn in the line has come (_next_in_line)
static func _comes_first(who: Object) -> bool:
	var first: bool = who != null and (who.get(&"_mine") == true or who.get(&"_ahead") == true)  # the player's own hero dresses before the crowd
	var up: Node = who as Node
	while not first and up != null:  # and so do the fighters of a duel: the foe in front of the player, not the town behind
		first = Run.is_duel(up) or up.has_meta(&"dress_first")  # (rig_proof.gd's line of figures too)
		up = up.get_parent()
	return first


static func _later(done: Callable) -> void:
	if _comes_first(done.get_object()):
		_jobs_first.append(done)
	else:
		_jobs.append(done)
	_start_pump()


static func _start_pump() -> void:
	if not _pumping:
		_pumping = true
		(Engine.get_main_loop() as SceneTree).process_frame.connect(_pump)


## Whether any figure is still waiting for a file or for its turn to dress (rig_cycle.gd waits for this to clear).
static func busy() -> bool:
	return _joining > 0 or not (_jobs.is_empty() and _jobs_first.is_empty() and _waiting.is_empty() and _line.is_empty())


## The crowd dresses one outfit at a time (every tier since 23 Dec 2026: the desktop town held 47 MB of buffers doing it, 42 after). All at once, every outfit's files and raw pieces (each with its six
## build shapes) were in memory together: at the title 12 MB of malloc and 7 MB of video over what the dressed town
## keeps. The next in line starts when no outfit is being made, and the files of the last one's pieces are let go first.
static var _line: Array[Callable] = []
const LINE_SWEEP := 64
static func _next_in_line() -> void:
	if _line.is_empty() or not _making.is_empty() or not _jobs.is_empty() or not _waiting.is_empty():
		return
	for file in _bytes.keys():
		if (file as String).begins_with("mod_") and (file as String).ends_with(".glb") and not _pinned.has(file):
			_bytes.erase(file)
	_flat_mats.clear()
	_line = _line.filter(func(c: Callable) -> bool: return c.is_valid())
	if _line.is_empty():
		return
	var cam := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	var turns := _line.map(func(c: Callable) -> Array: return [_turn_of(c.get_object() as Node3D, eye), c])
	turns.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_line.assign(turns.map(func(t: Array) -> Callable: return t[1]))
	var next: Callable = _line.pop_front()
	next.get_object().call(&"_send_for")
	if not _line.is_empty():
		_line[0].get_object().call(&"_send_for")
	# A boss's jobs take the larger share of a frame (JOB_MS_FIRST), and so do those of a foe near enough to be looked at.
	var who := next.get_object() as Node3D
	if _marked(who, &"boss") or who.get(&"_veil_t") == -1 and who.global_position.distance_to(eye) < 30.0:
		who.set(&"_ahead", true)
	_later(next)


## Whose turn comes next in the line: the nearest to the camera, where a foe counts as nearer than a townsman at the same
## distance and a boss (marked `boss` by quest_foes.gd and jamsheed.gd) as nearer still. First come, first served left Big
## Gaz as blocks until the whole crowd behind him was dressed. It is still one outfit at a time, so it costs no memory.
const TURN_FOE := 0.35
const TURN_BOSS := 0.2
static func _turn_of(fig: Node3D, eye: Vector3) -> float:
	if fig == null or not fig.is_inside_tree():
		return INF
	var far := fig.global_position.distance_to(eye)
	if _marked(fig, &"boss"):
		return far * TURN_BOSS
	var rv: Variant = fig.get(&"_rv")
	var kind := str((rv as Node).get(&"_rig_kind")) if is_instance_valid(rv) else ""
	return far if kind == "hero" or kind.begins_with("npc_") else far * TURN_FOE


static func _marked(who: Node, mark: StringName) -> bool:
	while who != null and not who.has_meta(mark):
		who = who.get_parent()
	return who != null


## A join in flight (_merge) takes its frames alone: the pump starts nothing else until it is done.
const JOIN_MS := 6
static var _joining := 0
var _in_join := false
static func _pump() -> void:
	if _joining > 0:
		return
	_next_in_line()
	var t0 := Time.get_ticks_msec()
	var first_only := _crowd_waits()
	while not (_jobs_first.is_empty() and (first_only or _jobs.is_empty())):
		var ms := _budget(JOB_MS_FIRST if not _jobs_first.is_empty() else JOB_MS)  # the figure in front of the player may take more of a frame
		var job: Callable = _jobs_first.pop_front() if not _jobs_first.is_empty() else _jobs.pop_front()
		if job.is_valid():
			var t1 := Time.get_ticks_msec()
			job.call()
			if Time.get_ticks_msec() - t1 > 25 and "--mjdebug" in OS.get_cmdline_user_args():
				print("MJ slow job %s %d ms" % [job.get_method(), Time.get_ticks_msec() - t1])
		if Time.get_ticks_msec() - t0 >= ms or _joining > 0:
			break
	# A weapon request can outlive the last outfit. A one-shot sweep posted by
	# that outfit would return while the weapon was still in flight, keeping
	# the whole town's raw pieces until another figure finished dressing.
	if not busy():
		_sweep()
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_pump)
		_pumping = false


## A glTF from the cache as a scene, or null.
## Read once per file: the glTF is parsed, its meshes get their calm normals (_smooth), and the scene is kept packed, so
## every later figure (each duel builds its figures anew) only instantiates it and shares the meshes.
static var _ms := 0
static var _packed := {}
static func _scene(file: String) -> Node3D:
	if _packed.has(file):
		return (_packed[file] as PackedScene).instantiate() as Node3D
	var b: PackedByteArray = _bytes.get(file, PackedByteArray())
	if b.is_empty():
		return null
	var t0 := Time.get_ticks_msec()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_buffer(b, "", st) != OK:
		return null
	var out := doc.generate_scene(st) as Node3D
	if out == null:
		return null
	if "--mjsharp" not in OS.get_cmdline_user_args():
		for mi in out.find_children("*", "MeshInstance3D", true, false):
			_smooth(mi)
	# Only the body is kept read; a piece is read for the figure that wears it and let go (its bytes stay until no
	# figure is waiting, _sweep), so read pieces never pile up in memory. Every tier since 16 Dec 2026: a read piece
	# kept packed held its meshes, with their six build shapes, in video memory for the whole session.
	if not _pinned.has(file):
		_ms += Time.get_ticks_msec() - t0
		return out
	var ps := PackedScene.new()
	if ps.pack(out) == OK:
		_packed[file] = ps
		_bytes[file] = PackedByteArray()  # read: only the packed scene is kept (_sweep drops both, and the file is fetched again)
	_ms += Time.get_ticks_msec() - t0
	return out


## The body stays read; every piece read is let go once no figure is waiting (_sweep), so pieces (and
## their build shapes) sit in memory only while a figure is being dressed. A dressed outfit is kept ready-made (_made).
static var _pinned := {}
static func _sweep() -> void:
	if busy():
		return
	if "--mjdebug" in OS.get_cmdline_user_args():
		var kb := 0
		for file in _bytes:
			kb += (_bytes[file] as PackedByteArray).size() / 1024
		print("MJ sweep: %d files' bytes held (%d KB), %d read scenes, %d ready-made outfits, %d shared materials" % [_bytes.size(), kb, _packed.size(), _made.size(), _flat_mats.size()])
	# The merged meshes point at _paint_mats. Weapons and any unmerged
	# surfaces retain their own references to the source materials.
	_flat_mats.clear()
	_wanted.clear()
	_shade_mesh = null
	_trim()
	for file in _packed.keys():
		if not _pinned.has(file):
			_packed.erase(file)
	for file in _bytes.keys():
		if (file as String).ends_with(".glb") and not _pinned.has(file) and not _packed.has(file):
			_bytes.erase(file)


## The cel material for one of these models' meshes (their texture read through the mjcel shader, ink contour).
static func _cel(m: MeshInstance3D, hull := true) -> void:
	_cel_mats(m, hull)  # the calm normals are on the mesh since _scene


## `col` as the cel shader should read it (TONE): mid and dark colours pulled down, near-white kept.
static func _toned(col: Color) -> Color:
	var v := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	var k: float = TONE[-1][1]
	for i in range(1, TONE.size()):
		if v < TONE[i][0]:
			k = lerpf(TONE[i - 1][1], TONE[i][1], inverse_lerp(TONE[i - 1][0], TONE[i][0], v))
			break
	return Color(col.r * k, col.g * k, col.b * k, col.a)


static var _flat_mats := {}
static var _paint_mats := {}

# The finished outfit stores flat colours in its vertices. One draw per ink
# treatment (plain or glowing, outlined or not), regardless of the dye count.
static func _paint(hull: bool, ember: bool) -> ShaderMaterial:
	var key := int(hull) * 2 + int(ember)
	if not _paint_mats.has(key):
		var mat := Mats.fresh_shaded("mjcel", {"painted": true, "glow": 1.2 if ember else 0.0})
		if hull:
			mat.next_pass = Looks.hull(0.0)
		_paint_mats[key] = mat
	return _paint_mats[key]



static func _cel_mats(m: MeshInstance3D, edged := true) -> void:
	var n := m.mesh.get_surface_count() if m.mesh != null else 0
	for si in maxi(n, 1):
		var src := m.get_active_material(si) as BaseMaterial3D
		var tex: Texture2D = src.albedo_texture if src != null else null
		var flat_col := Color(0, 0, 0, -1.0)
		var ember := false
		if tex == null or (_slim and not _dressed):  # a plain colour (the bare slim body is the clothes' dark under the gear)
			var col: Color = SLIM_BODY if _slim and not _dressed else (src.albedo_color if src != null else Color.GRAY)
			if _dressed and src != null:  # mjcel bands by brightness, and sunlight lifts each band: keep the art's dark cloth dark
				ember = src.resource_name.begins_with("ember")  # ember eyes and trim keep their colour and glow (MJCEL glow)
				var tn := "skin" if src.resource_name.begins_with("skin") or src.resource_name.begins_with("hide_") else ("ember" if ember else src.resource_name)
				if ember and _tint.has("matte_trim"):
					ember = false
				if _tint.has(tn):  # the wearer's stats (_look_tint)
					col = col.lerp(_tint[tn][0], _tint[tn][1])
				if "--mjtone" in OS.get_cmdline_user_args():  # debug: each material's colour and the band it lands in
					var v := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
					print("MJ tone %s %s -> %.3f %s" % [src.resource_name, src.albedo_color, v, "ink" if v < 0.05 else ("deep" if v < 0.16 else ("ash" if v < 0.5 else "bone"))])
			flat_col = Color(col.r, col.g, col.b, 1.0)
			tex = null
		var mat: ShaderMaterial = null
		var shared := ""
		var hull := edged and not (src != null and src.resource_name.begins_with("fine_"))  # Mac's face and spectacles: finer than the line
		if flat_col.a >= 0.0:  # a flat colour: one material for every surface of that colour (and hull or none)
			shared = "%s|%s|%s" % [flat_col.to_html(), hull, ember]
			mat = _flat_mats.get(shared)
		if mat == null:
			if tex == null:
				var img1 := Image.create(1, 1, false, Image.FORMAT_RGB8)
				img1.fill(flat_col)
				tex = ImageTexture.create_from_image(img1)
			mat = Mats.fresh_shaded("mjcel", {"tex": tex})
			if ember:
				mat.set_shader_parameter("glow", 1.2)
			if Mats.cel() and hull:
				mat.next_pass = Looks.hull(0.0)
			if shared != "":
				mat.set_meta(&"mj_rgb", flat_col)
				mat.set_meta(&"mj_ember", ember)
				_flat_mats[shared] = mat
		if n <= 1:
			m.material_override = mat
		else:
			m.set_surface_override_material(si, mat)


func _ready_bytes() -> void:
	if not is_instance_valid(_kk):
		return
	_pinned[_id + ".glb"] = true
	var scene := _scene(_id + ".glb")
	if scene == null:
		push_warning("MJ figure: no model %s; the KayKit figure stays" % _id)
		return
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
	if _slim:  # anims_slim's hips move in the slim body's own metres
		_krest = _mrest
		_ratio = 1.0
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
	_fit = (HEIGHT / mh if mh > 0.01 else 1.0 / _ratio) * _scale
	_give_gaits()
	transform = _kk_rel() * Transform3D(Basis.from_scale(Vector3.ONE * _fit), Vector3.ZERO) * rel.affine_inverse()
	# The KayKit figure is raised for legs its build lengthens (rig_visual.gd _shape_from); this body's legs are its own
	# length, so it would hover by that much: it stands on the ground instead.
	var rig := _rv.get(&"_rig") as Node3D
	if rig != null:
		position.y -= rig.position.y
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		_tint = _look_tint() if _mod else {}
		_cel(mi, _hull())
		_tint = {}
	if _mod:
		# Hidden, the KayKit figure still whole, until the pieces are on (_worn).
		if _lean:
			# The body's mesh waits outside the scene: a mesh with build shapes in the scene costs each figure its own
			# copy of the vertex data, and on the phone tier a crowd may wait a while to be dressed.
			for mi in scene.find_children("*", "MeshInstance3D", true, false):
				mi.set_meta(&"mj_mesh", mi.mesh)
				mi.mesh = null
		_fetch_file("mod_wear.json", _wear)
	else:
		_take_over()
		_springs()
	sync()
	if WEAPONS.has(_id) and is_instance_valid(_rv.get(&"_weapon")):
		_fetch_file("weapons.json", _weapon_table)
	elif WEAPONS.has(_id):
		# No game weapon in the hand (Jamsheed's gear is built by his dress script): a stand-in where the game puts one.
		var att := BoneAttachment3D.new()
		att.name = "MJHand"
		_msk.add_child(att)
		att.bone_name = "handslot.r" if _msk.find_bone("handslot.r") >= 0 else "hand.r"
		var holder := Node3D.new()
		holder.scale = Vector3.ONE / _fit
		att.add_child(holder)
		var stand := MeshInstance3D.new()
		stand.name = "MJStandIn"
		var box := BoxMesh.new()
		box.size = Vector3(0.05, STAND_IN_LEN, 0.05)
		stand.mesh = box
		stand.visible = false
		stand.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0333, 0))
		holder.add_child(stand)
		_stand_in = stand
		_fetch_file("weapons.json", _weapon_table)
	if ("--mjstage" in OS.get_cmdline_user_args() and _id == "char_heir") or ("--mjstage=" + _id) in OS.get_cmdline_user_args():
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
		if c is BoneAttachment3D and ((c as BoneAttachment3D).bone_name in HANDS or (_slim and not _dressed)):
			var att := c as BoneAttachment3D
			var holder := Node3D.new()
			holder.name = "Scale"
			holder.scale = Vector3.ONE * _gear_k(att) * _scale / _fit
			for k in att.get_children():
				moved.append(k)
				# The art's figures carry no shield: the off hand's shield is left hidden. A foe on the modular body keeps
				# what its off hand holds (a bandit's shield, a thrall's claw): its gear is what tells it apart.
				if (not _slim or _dressed) and not (_mod and not _hero) and att.bone_name.ends_with(".l") and k != _rv.get(&"_weapon") and k is GeometryInstance3D:
					(k as GeometryInstance3D).visible = false
				att.remove_child(k)
				holder.add_child(k)
			var na := BoneAttachment3D.new()
			na.name = att.name
			_msk.add_child(na)
			na.bone_name = att.bone_name
			na.add_child(holder)
			if _slim and att.bone_name == "chest":
				_seat(holder)
			if "--mjdebug" in OS.get_cmdline_user_args():
				for k in holder.get_children():
					print("MJ gear on %s: %s k=%.2f" % [att.bone_name, k.name, holder.scale.x * _fit])
	var hung: Array = _rv.get(&"_hung")
	for i in range(hung.size() - 1, -1, -1):
		if hung[i][0] in moved:
			hung.remove_at(i)
	for g in _kk.find_children("*", "GeometryInstance3D", true, false):
		if not (_slim and moved.has(g)):
			(g as GeometryInstance3D).visible = false
			# A hidden skinned mesh still holds a bent copy of itself in video memory, and no tier has it to spare.
			if g is MeshInstance3D and (g as MeshInstance3D).skin != null:
				(g as MeshInstance3D).mesh = null
				# Nor does it follow the bones any more: while anything does, the renderer is sent this skeleton's every pose, a
				# texture a figure a frame, beside the slim skeleton's own (docs/PERF_BUDGET.md, "What a desktop frame costs").
				(g as MeshInstance3D).skeleton = NodePath()


## Slim body: how much a piece of gear hung on `att`'s bone shrinks from KayKit's chibi body to the slim one (KayKit's
## head and chest are big, its limbs short), from the slim body's sizes in metres (docs/art-to-3d/basebody/REPORT.md):
## a helm about 1.3 heads tall, a mantle or cloak as wide as the shoulders, a belt as wide as the hips. Hands keep their
## size (a weapon is a weapon).
func _gear_k(att: BoneAttachment3D) -> float:
	if not _slim or att.bone_name in HANDS:
		return 1.0
	var box := AABB()
	var first := true
	for g in att.find_children("*", "GeometryInstance3D", true, false):
		var b := (g as GeometryInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return 1.0
	var want := 0.0  # metres on the slim body
	var have := 0.0  # the piece's own size, KayKit skeleton units
	match String(att.bone_name).trim_suffix(".l").trim_suffix(".r"):
		"head":
			want = 0.243 * 1.3
			have = box.size.y
		"chest", "spine":
			want = 0.50
			have = box.size.x
		"hips":  # a lantern or a pouch at the hip: about a forearm long
			want = 0.24
			have = maxf(box.size.x, maxf(box.size.y, box.size.z))
		_:
			return 0.75
	if have < 0.01:
		return 1.0
	return clampf(want * _fit / have, 0.25, 1.5)


## Copy KayKit's pose onto the model: every bone's rotation, and the hips' movement scaled to the model.
static var _twos := -1
var _held_t := 0
func sync() -> void:
	if not _veiled.is_empty() and not _taken and Time.get_ticks_msec() - _veil_t > (VEIL_MS if _in_duel() else VEIL_LAND_MS):
		_unveil()
	if _msk == null:
		return
	# Held poses (a trial, `?anim=twos` / `--anim=twos`): while the rig plays an action (a windup, a strike, a hit) the
	# figure takes a new pose 12 times a second, as drawn animation does; standing and walking stay smooth. Only the
	# picture is held: the rig's own clock, and so every contact and parry time, runs as before.
	if _twos < 0:
		_twos = 1 if _arg("anim") == "twos" else 0
	if _twos == 1 and _rv.get(&"_action") != &"idle":
		var now := Time.get_ticks_msec()
		if now - _held_t < 83:
			return
		_held_t = now
	for p in range(0, _pairs.size(), 2):
		_msk.set_bone_pose_rotation(_pairs[p], _kk.get_bone_pose_rotation(_pairs[p + 1]))
	_msk.set_bone_pose_position(_hm, _mrest + (_kk.get_bone_pose_position(_hk) - _krest) * _ratio)
	if _mod:
		_stand()
		_gaze()
		_both_hands()
	if not _arms.has(-1) and _lib_mj == null:
		_arms_in()


## A wide or crouched stance of KayKit's short legs puts longer ones through the ground: the hips rise by as much as the
## lower foot is under where it stands at rest. A foot in the air is left alone.
var _feet: Array = []  # [left bone, right bone, their height at rest]
func _stand() -> void:
	if _feet.is_empty():
		_feet = [_msk.find_bone("foot.l"), _msk.find_bone("foot.r"), 0.0]
		if _feet[0] >= 0 and _feet[1] >= 0:
			_feet[2] = _msk.get_bone_global_rest(_feet[0]).origin.y
	if _feet[0] < 0 or _feet[1] < 0:
		return
	var under: float = _feet[2] - minf(_msk.get_bone_global_pose(_feet[0]).origin.y, _msk.get_bone_global_pose(_feet[1]).origin.y)
	if under > 0.0:
		_msk.set_bone_pose_position(_hm, _msk.get_bone_pose_position(_hm) + Vector3(0, under, 0))


## A fighter looks at who stands before it. The clips let the head go down with a bent back, so in a stance or a cut the eyes
## over the mask were turned to the floor: past GAZE_FREE degrees off straight ahead the head is turned back, by GAZE_MOST at
## most. Not in what throws the head about on purpose, nor while the whole body spins.
const GAZE_FREE := 10.0
const GAZE_MOST := 44.0
const GAZE_NOT := [&"", &"death", &"broken", &"stagger", &"hit", &"victory", &"dodge", &"jump", &"taunt"]
var _gaze_k := 0.0
var _gaze_ms := 0
var _hb := -2
func _gaze() -> void:
	if _hb == -2:
		_hb = _msk.find_bone("head")
	if _hb < 0 or not (_msk.is_inside_tree() and _rv.is_inside_tree()):
		return
	var now := Time.get_ticks_msec()
	_gaze_k = move_toward(_gaze_k, 0.0 if _rv.get(&"_action") in GAZE_NOT else 1.0, clampf((now - _gaze_ms) / 160.0, 0.0, 1.0))
	_gaze_ms = now
	if _gaze_k <= 0.0:
		return
	var head := _msk.get_bone_global_pose(_hb).basis.orthonormalized()
	var face := (head * _msk.get_bone_global_rest(_hb).basis.orthonormalized().inverse()) * Vector3(0, 0, 1)
	var ahead := (_msk.global_basis.orthonormalized().inverse() * -_rv.global_basis.z.normalized()).normalized()
	var off := rad_to_deg(face.angle_to(ahead))
	var axis := face.cross(ahead)
	if off <= GAZE_FREE or axis.length_squared() < 1e-6:
		return
	var turn := minf(off - GAZE_FREE, GAZE_MOST) * _gaze_k * clampf((140.0 - off) / 50.0, 0.0, 1.0)
	var neck := _msk.get_bone_global_pose(_msk.get_bone_parent(_hb)).basis.orthonormalized()
	_msk.set_bone_pose_rotation(_hb, (neck.inverse() * Basis(axis.normalized(), deg_to_rad(turn)) * head).get_rotation_quaternion())


## A weapon held in both hands: the clips are a wider body's, and on this one the left hand hung a hand's length or two beside
## the haft. The arm is bent until the hand is on it, ahead of the right one; behind it on a greatsword's hilt. Let go while the
## weapon spins in the right hand, and in what `_gaze` leaves alone.
var _left: Array = []
func _both_hands() -> void:
	var hold := _rv.get(&"_hold_node") as Node3D
	var fam := str(_rv.get(&"moveset")) if str(_rv.get(&"moveset")) != "" else str(_rv.get(&"swings"))
	if _gaze_k <= 0.0 or hold == null or not fam in ["greatsword", "polearm", "scythe", "staff"]:
		return
	var k := _gaze_k * clampf(1.5 - absf(wrapf(float(_rv.call(&"_sway_at", "whirl")), -180.0, 180.0)) / 40.0, 0.0, 1.0)
	var wpn := hold.get_node_or_null(^"MJWeapon") as Node3D
	if wpn == null or k <= 0.0:
		return
	if _left.is_empty():
		_left = ["upperarm.l", "lowerarm.l", "hand.l", "hand.r"].map(func(n: String) -> int: return _msk.find_bone(n))
	var b := _msk.get_bone_global_pose(_left[1]).origin
	var h := _msk.get_bone_global_pose(_left[2]).origin
	var low := b.distance_to(h)
	var at := _msk.get_bone_global_pose(_left[3]) * hold.transform * wpn.transform
	var g := at * _at(_wrow.grip)
	var ax := (at.basis * _at(_wrow.axis)).normalized()
	var butt := (at.basis * _at(_wrow.axis)).length() * float(_wrow.butt)
	var on := g + ax * (-minf(low * 0.5, butt * 0.8) if fam == "greatsword" else clampf((h - g).dot(ax), low * 0.9, low * 3.0))
	on += (b - on).normalized() * low * 0.25  # the palm is on it, not the wrist
	_rv.call(&"reach", _msk, _left, h.lerp(on, k))


## KayKit's clips hold the arms well out from a wide chibi body; on the model's slim one they float. Each upper arm is
## turned in, in the front plane, by what its angle from straight down exceeds ARM_OUT (up to ARM_MAX), so an arm already
## by the side is left alone and a raised arm (a swing, a cast) is only trimmed.
const ARM_OUT := 18.0
const ARM_MAX := 38.0
const ARM_MAX_OF := {"char_jamsheed": 40.0}  # a figure whose art holds its hands wider
func _arms_in() -> void:
	for side in 2:
		var ua := _arms[side * 2]
		var la := _arms[side * 2 + 1]
		var a := _msk.get_bone_global_pose(ua).origin
		var d := _msk.get_bone_global_pose(la).origin - a
		var out := rad_to_deg(atan2(absf(d.x), -d.y))  # 0: hanging straight down; 90: straight out
		if _dbg % 120 == 0 and side == 0 and "--mjdebug" in OS.get_cmdline_user_args():
			print("MJ arms %s out=%.1f d=%s" % [_id, out, d])
		var turn := clampf(out - ARM_OUT, 0.0, float(ARM_MAX_OF.get(_id, ARM_MAX)))
		if turn <= 0.0 or d.y > 0.0 or "--mjnoarm" in OS.get_cmdline_user_args():
			continue
		var sgn := -signf(d.x)  # towards the body
		var parent := _msk.get_bone_parent(ua)
		var pb := _msk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
		var r := Basis(Vector3(0, 0, 1), deg_to_rad(turn) * sgn)
		var local := Basis(_msk.get_bone_pose_rotation(ua))
		_msk.set_bone_pose_rotation(ua, (pb.inverse() * r * pb * local).get_rotation_quaternion())
	_dbg += 1


## Debug (`--mjstage`, or `--mjstage=ID` for another figure such as foe_bandit): a camera in front of the hero, for side-by-side pictures (check.js --probe --shots). With
## `--mjwalk` the figure walks on the spot.
func _stage() -> void:
	var cam := Camera3D.new()
	cam.name = "MJStage"
	cam.fov = 35.0 if _id == "char_heir" else 45.0
	_rv.add_child(cam)
	var d := 7.0 if _id == "char_heir" else 5.0  # a foe in the duel ring: walls and pillars a few metres behind
	cam.position = Vector3(0, 1.3, -d) if "--mjback" not in OS.get_cmdline_user_args() else Vector3(0, 1.3, d)
	cam.look_at(_rv.to_global(Vector3(0, 0.9 if _id == "char_heir" else 1.1, 0)))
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


## The modular heir's blade (19 Dec): models/wpn_<family>_t<tier>.glb for the weapon equipped, one outline a tier.
var _wname := ""
func _tier_blade() -> void:
	var eq: Dictionary = _rv.get(&"_eq") if _rv.get(&"_eq") is Dictionary else {}
	var wid := str(eq.get("weapon", ""))
	if not Items.WEAPONS.has(wid) or not is_instance_valid(_rv.get(&"_weapon")):
		return
	# The item's own `model` first (a forged weapon carries one), then the wear table's, then its family's blade of its tier.
	_wname = str(Items.WEAPONS[wid].get("model", _wear_row("weapons").get(wid, "%s_t%d" % [Items.WEAPONS[wid].family, Items.tier(wid)])))
	_fetch_file("weapons.json", _weapon_table)


## A part of the hero's wear table (models/mod_wear.json), {} without it.
func _wear_row(part: String) -> Dictionary:
	var t: Variant = JSON.parse_string((_bytes.get("mod_wear.json", PackedByteArray()) as PackedByteArray).get_string_from_utf8())
	return t.get(part, {}) if t is Dictionary else {}


## An item's own colours (a weapon's `dyes`, else the wear table's `item_dyes`: swatch to hex), as _cel takes them.
func _item_dyes(id: String) -> Dictionary:
	var out := {}
	var row: Dictionary = Items.info(id).get("dyes", _wear_row("item_dyes").get(id, {}))
	for swatch: String in row:
		out[swatch] = [Color.html(str(row[swatch])), 1.0]
	return out


func _weapon_name() -> String:
	if _wname != "":
		return _wname
	if _id == "char_heir":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--mjweapon="):
				return a.trim_prefix("--mjweapon=")
	return WEAPONS[_id]


func _weapon_table() -> void:
	if "--mjdebug" in OS.get_cmdline_user_args():
		print("MJ weapon table for %s" % _id)
	var b: PackedByteArray = _bytes.get("weapons.json", PackedByteArray())
	var t: Variant = JSON.parse_string(b.get_string_from_utf8()) if not b.is_empty() else null
	if not (t is Dictionary) or not (t as Dictionary).has(_weapon_name()):
		print("MJ weapon table: %d bytes, no row for %s" % [b.size(), _weapon_name()])
		return
	_wrow = t[_weapon_name()]
	_fetch_file("wpn_%s.glb" % _weapon_name(), _weapon_model)


var _wrow := {}
var _stand_in: MeshInstance3D
## How tall a model stands, in KayKit skeleton units (the hero in its gear), before rig.json's per-figure scales.
const HEIGHT := 2.2
const DRAWN_MOST := 1.3  # a drawn weapon's largest scale, and its smallest
const DRAWN_LEAST := 1.0
const DRAWN_BIG := {"kusarigama": 1.75}  # short in the hand and long below it: drawn larger, or the body hides the sickle
const Tune := preload("res://scripts/combat_tune.gd")
const FOE_SIZE := 1.2  # a foe's drawn weapon: larger too, but its blow must read as its own size (the hero's: Tune.SIZE)
const WEAPON_SIZE := 0.65  # the art's weapons against the game's own blade length
const STAND_IN_LEN := 1.3  # KayKit units: a big two-hander for a stand-in


## The game's own weapon is hidden and the model takes its place in the hand: its grip on the old weapon's origin, its
## blade along the old one's (+Y), as long as the old blade.
func _weapon_model() -> void:
	var old := _rv.get(&"_weapon") as MeshInstance3D
	if old == null:
		old = _stand_in
	var scene := _scene("wpn_%s.glb" % _weapon_name())
	if scene == null or not is_instance_valid(old):
		print("MJ weapon %s: model %s, hand %s" % [_weapon_name(), scene != null, is_instance_valid(old)])
		return
	var g := Vector3(_wrow.grip[0], _wrow.grip[1], _wrow.grip[2])
	var ax := Vector3(_wrow.axis[0], _wrow.axis[1], _wrow.axis[2]).normalized()
	var k := WEAPON_SIZE * old.mesh.get_aabb().end.y / maxf(float(_wrow.tip) + float(_wrow.butt), 0.01)
	var rot := Basis(Quaternion(ax, Vector3.UP))
	var holder := Node3D.new()
	holder.name = "MJWeapon"
	# Fit the striking edge from the palm out. A long pommel must never
	# shorten a tier blade. Keep the hilt narrower than the length gain.
	var fitted := rot.scaled(Vector3.ONE * k)
	var held := str((_rv.get(&"_eq") as Dictionary).get("weapon", "")) if _hero and _rv.get(&"_eq") is Dictionary else ""
	var item: Dictionary = Items.WEAPONS.get(held, {})
	var family := str(item.get("family", ""))
	if family in ["longsword", "twin"]:
		g -= ax * float(_wrow.butt) * 0.35  # the fist closes on the wrapped hilt: these rows' grip is the guard itself
	var big := (float(Tune.SIZE.get(family, 1.0)) * float(item.get("size", 1.0))) if _hero else FOE_SIZE
	if _mod and _hero and _wname.length() > 3 and _wname.substr(_wname.length() - 3, 2) == "_t":
		var reach := 0.83 if _wname.begins_with("greatsword") else (0.88 if _wname.begins_with("twin") else 0.80)
		var length_scale := old.mesh.get_aabb().end.y * reach / maxf(0.01, float(_wrow.tip))
		fitted = rot.scaled(Vector3(k * 1.24, length_scale, k * 1.24))
		k = length_scale
	elif _mod and _wname != "":
		k = _drawn_size(old, _wrow)  # drawn as one thing: its own proportions, the old reach
		fitted = rot.scaled(Vector3.ONE * k)
	if _mod:
		k *= big
		fitted = fitted.scaled(Vector3.ONE * big)
	holder.transform = old.transform * Transform3D(fitted, -(fitted * g))
	old.get_parent().add_child(holder)
	holder.add_child(scene)
	_tint = _look_tint().duplicate() if _mod else {}
	if _hero:
		_tint.merge(_item_dyes(str((_rv.get(&"_eq") as Dictionary).get("weapon", ""))) if _rv.get(&"_eq") is Dictionary else {}, true)
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		# Keep the body silhouette on Safe. The blade's fine inlays and
		# studs need no extra back-face pass at phone resolution.
		_cel(mi, not _light)
		if _wrow.has("point"):
			var root := _at(_wrow.root)
			_steel(mi as MeshInstance3D, scene, root, (_at(_wrow.point) - root).normalized(), root.distance_to(_at(_wrow.point)))
		else:
			_steel(mi as MeshInstance3D, scene, g, ax, float(_wrow.tip))
	# Each combine at the smith (the rig's weapon level) sets one lit ember stud into the blade above the guard.
	var plus := int(_rv.get(&"_lvl")) if _wname != "" else 0
	var len_ := float(_wrow.tip)
	for i in plus:
		var stud := MeshInstance3D.new()
		stud.name = "Stud%d" % i
		var bm := SphereMesh.new()  # round, like every stud (ART_BIBLE_CEL.md section 10)
		bm.radius = len_ * 0.028
		bm.height = bm.radius * 2.0
		bm.radial_segments = 8
		bm.rings = 4
		stud.mesh = bm
		var sm := Mats.fresh({"albedo_color": Color(1.0, 0.42, 0.1)})
		sm.resource_name = "ember_stud"
		stud.material_override = sm
		stud.transform = Transform3D(rot.inverse(), g + ax * len_ * (0.2 + 0.085 * i))
		scene.add_child(stud)
		_cel(stud, false)
	if _mod:
		_rv.set(&"_hold_node", old.get_parent())
	if _mod and _hero:
		var tip := _rv.get(&"_tip") as Node3D
		if tip != null and tip.get_parent() == old.get_parent():
			# A scythe's point is off its snath's line and has a row of its own.
			tip.position = holder.transform * (_at(_wrow.point) if _wrow.has("point") else g + ax * len_)
		if family == "twin":
			# The pair's second blade, in the other hand; the shield is not drawn with it (_shield).
			var other := _offhand_old(true)
			if other != null:
				var two := holder.duplicate() as Node3D
				two.name = "MJSecond"
				other.get_parent().add_child(two)
				two.transform = holder.transform
	old.visible = false
	print("MJ weapon %s in %s's hand (x%.2f)" % [_weapon_name(), _id, k])


static func _at(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


## A weapon's steel surfaces drawn as a blade (Mats.MJBLADE): the item's own steel colour lifted to metal, its element's
## fire and the edge the smith honed (the rig's `_edge`, 0 to Tune.HONE.most; docs/GEAR_EFFECTS.md "How a blade shows it").
func _steel(mi: MeshInstance3D, scene: Node3D, grip: Vector3, ax: Vector3, len_: float) -> void:
	var wid := str((_rv.get(&"_eq") as Dictionary).get("weapon", "")) if _rv.get(&"_eq") is Dictionary else ""
	var fire := Color(0, 0, 0, 0)
	if Items.WEAPONS.has(wid) and str(Items.WEAPONS[wid].element) != "":
		fire = Color(Items.ELEMENT_COLORS.get(Items.WEAPONS[wid].element, Color.WHITE), 1.0)
	var to_mesh := (scene.global_transform.affine_inverse() * mi.global_transform).affine_inverse() if mi.is_inside_tree() else Transform3D()
	if mi.mesh == null:
		return
	var metal := func(m: Material) -> bool: return m != null and (m.resource_name.begins_with("steel") or m.resource_name == "edge")
	# Tartan paint goes on the steel, or all over a thing that has none (a staff, a leek).
	var tartan: bool = _rv.get(&"_tartan") == true
	var whole := tartan and not range(mi.mesh.get_surface_count()).any(func(i: int) -> bool: return metal.call(mi.mesh.surface_get_material(i)))
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si) as BaseMaterial3D
		if src == null or not (whole or metal.call(src)):
			continue
		var col := src.albedo_color
		if _tint.has(src.resource_name):
			col = col.lerp(_tint[src.resource_name][0], _tint[src.resource_name][1])
		if src.resource_name != "steel_dark" and col.get_luminance() < 0.5:
			col = col.lerp(Color(0.72, 0.75, 0.8), 0.55)
		var most := float(Tune.HONE.most)
		var mat := Mats.fresh_shaded("mjblade", {"steel": Color(col.r, col.g, col.b), "fire": fire, "keen": clampf(float(int(_rv.get(&"_edge"))) / most, 0.0, 1.0),
			"along": (to_mesh.basis * ax).normalized(), "base": to_mesh * grip, "len": maxf(len_ * (to_mesh.basis * ax).length(), 0.01), "tartan": 1.0 if tartan else 0.0})
		var one := mi.mesh.get_surface_count() <= 1
		var old := mi.material_override if one else mi.get_surface_override_material(si)
		if old != null and old.next_pass != null:
			mat.next_pass = old.next_pass
		if one:
			mi.material_override = mat
		else:
			mi.set_surface_override_material(si, mat)


## What the other hand holds from the figure's old kit; `hide` puts it away.
func _offhand_old(hide_it: bool) -> MeshInstance3D:
	var old: MeshInstance3D = null
	for n in find_children("*", "BoneAttachment3D", true, false):
		if (n as BoneAttachment3D).bone_name == "handslot.l":
			for c in n.find_children("*", "MeshInstance3D", true, false):
				old = c as MeshInstance3D if old == null else old
				if hide_it:
					(c as MeshInstance3D).visible = false
	return old


## The hero's shield, when the wear table names a model for it (`shields`); the older shields are not drawn on this body.
func _shield() -> void:
	var eq: Dictionary = _rv.get(&"_eq") if _rv.get(&"_eq") is Dictionary else {}
	var what := str(_wear_row("shields").get(Items.stand_in(str(eq.get("shield", ""))), ""))
	if what != "" and str((Items.WEAPONS.get(str(eq.get("weapon", "")), {}) as Dictionary).get("family", "")) != "twin":  # both hands are full
		_fetch_file("weapons.json", _offhand_file.bind(what))


## Not a lambda: one that uses its figure keeps a bare pointer to it, and asking it is_valid() once the figure is freed (_pump)
## reads memory that is no longer the figure's ("slot >= slot_max"; the long memory check stopped on it). A bound method is safe.
func _offhand_file(what: String) -> void:
	_fetch_file("wpn_%s.glb" % what, _offhand_model.bind(what))


## The same for what the outfit names for the other hand: it takes the place of the old one held there.
func _offhand_model(what: String) -> void:
	var t: Variant = JSON.parse_string((_bytes.get("weapons.json", PackedByteArray()) as PackedByteArray).get_string_from_utf8())
	var old := _offhand_old(false)
	var scene := _scene("wpn_%s.glb" % what)
	if old == null or old.mesh == null or scene == null or not (t is Dictionary) or not (t as Dictionary).has(what):
		return
	var holder := Node3D.new()
	holder.name = "MJOffhand"
	_rv.set(&"off_hand", true)
	var k := _drawn_size(old, t[what])
	holder.transform = old.transform * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
	old.get_parent().add_child(holder)
	holder.add_child(scene)
	_tint = _outfit_dyes if _outfit_name().contains("@") else {}  # a hall's foes: shields in its colours too
	if _hero and _rv.get(&"_eq") is Dictionary:
		_tint = _item_dyes(str((_rv.get(&"_eq") as Dictionary).get("shield", "")))
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		_cel(mi, not _light)
	_tint = {}
	old.visible = false


## How large a drawn weapon is held: its tip where the old one's was, within what a hand can hold.
func _drawn_size(old: MeshInstance3D, row: Dictionary) -> float:
	return clampf(old.mesh.get_aabb().end.y / maxf(0.01, float(row.tip)), DRAWN_LEAST, float(DRAWN_BIG.get(_wname, DRAWN_MOST)))


## The generated meshes split their normals at every seam and shard. Here every vertex at one place gets the average
## normal of that place, for the cel light to read. `--mjsharp` keeps the model's own normals, for comparison. The ink
## line's directions (ink_line.gd) are worked out here too, over the whole mesh: a rigid model carries them in CUSTOM0,
## a skinned piece in the mesh's meta `ink` until _merge makes the line its own mesh.
static func _smooth(m: MeshInstance3D) -> void:
	var src := m.mesh as ArrayMesh
	if src == null:
		return
	var out := ArrayMesh.new()
	for bi in src.get_blend_shape_count():  # the build sliders stay (their own normals are left as made)
		out.add_blend_shape(src.get_blend_shape_name(bi))
	out.blend_shape_mode = src.blend_shape_mode
	var all: Array = []
	for si in src.get_surface_count():
		all.append(src.surface_get_arrays(si))
	var inked := Mats.cel()
	for arr in all:
		var np: Variant = arr[Mesh.ARRAY_NORMAL]
		inked = inked and np != null and (np as PackedVector3Array).size() == (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var ink: Array = InkLine.dirs(all) if inked else []
	var bent := false
	for si in src.get_surface_count():
		var arr: Array = all[si]
		var bs := src.surface_get_blend_shape_arrays(si)
		for b in bs:
			(b as Array)[Mesh.ARRAY_TANGENT] = null
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		if nor.size() != pos.size():
			out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr, bs)
			continue
		var sum := {}
		for i in pos.size():
			var k := pos[i].snapped(Vector3.ONE * 0.0005)
			sum[k] = sum.get(k, Vector3.ZERO) + nor[i]
		for i in pos.size():
			var n: Vector3 = sum[pos[i].snapped(Vector3.ONE * 0.0005)]
			nor[i] = n.normalized() if n.length_squared() > 1e-12 else nor[i]
		arr[Mesh.ARRAY_NORMAL] = nor
		arr[Mesh.ARRAY_TANGENT] = null
		var flags := 0
		if arr[Mesh.ARRAY_BONES] != null:
			bent = true
		elif inked:
			arr[Mesh.ARRAY_CUSTOM0] = InkLine.bytes(ink[si])
			flags = Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr, bs, {}, flags)
		out.surface_set_material(si, src.surface_get_material(si))
	if bent and inked:
		out.set_meta(&"ink", ink)
	m.mesh = out


## Cloth chains (bones cloth_<panel>_1..4 under the hips, laid in by the rigging step) swing on Godot's spring bones, kept
## off the legs by a capsule on each leg bone. `--mjnospring`: the panels follow the hips stiffly.
const CLOTH_PANELS := ["back", "front", "left", "right", "mantle", "scarf", "cloak_l", "cloak_r"]
func _springs() -> void:
	if _light or "--mjnospring" in OS.get_cmdline_user_args():
		return
	var sim := SpringBoneSimulator3D.new()
	var n := 0
	for p in CLOTH_PANELS:
		var root := "cloth_%s_1" % p
		if _msk.find_bone(root) < 0:
			continue
		var last := 1
		while _msk.find_bone("cloth_%s_%d" % [p, last + 1]) >= 0:
			last += 1
		sim.setting_count = n + 1
		sim.set_root_bone_name(n, root)
		sim.set_end_bone_name(n, "cloth_%s_%d" % [p, last])
		sim.set_extend_end_bone(n, true)
		sim.set_end_bone_length(n, 0.08)
		sim.set_stiffness(n, 1.2)
		sim.set_drag(n, 0.5)
		sim.set_gravity(n, 1.5)
		sim.set_radius(n, 0.03)
		n += 1
	if n == 0:
		sim.free()
		return
	for leg in ["upperleg.l", "upperleg.r", "lowerleg.l", "lowerleg.r"]:
		var b := _msk.find_bone(leg)
		if b < 0:
			continue
		var len := 0.4
		for c in _msk.get_bone_children(b):
			len = _msk.get_bone_rest(c).origin.length()
			break
		var cap := SpringBoneCollisionCapsule3D.new()
		cap.bone_name = leg
		cap.radius = len * 0.22
		cap.height = len + cap.radius * 2.0
		cap.position_offset = Vector3(0, len * 0.5, 0)
		sim.add_child(cap)
	_msk.add_child(sim)
	if _dbg > 0 or "--mjdebug" in OS.get_cmdline_user_args():
		print("MJ springs on %s: %d cloth chains" % [_id, n])


## Slim body: KayKit's chest bone is long (its chest and neck are big), so a mantle or cloak hung there sits up around
## the helm on the slim body. Each is moved down its bone until its top is at the neck (the head bone's root).
func _seat(holder: Node3D) -> void:
	var hb := _msk.find_bone("head")
	if hb < 0:
		return
	var neck := _msk.get_bone_rest(hb).origin.y  # model units, along the chest bone
	var top := -INF
	for k in holder.get_children():
		if k is GeometryInstance3D:
			var b := (k as Node3D).transform * (k as GeometryInstance3D).get_aabb()
			top = maxf(top, b.end.y)
	if top == -INF:
		return
	holder.position.y = neck + 0.02 - top * holder.scale.y




## Modular figure: the outfit's pieces, each from its own file, put on the body's skeleton; the body's skin under them is
## dropped; the build sliders are set on the body and on every piece; then the cloth chains get their springs.
var _mod_left := 0
var _mod_hide := {}
var _mod_lost := false  # a piece did not arrive: the body's skin stays under it, and the outfit is not kept ready-made
var _mod_meshes: Array = []
func _hull() -> bool:
	return _hero or not _light


# At street distances the ink line is left out. Hysteresis keeps
# a villager standing at the threshold from switching on every frame.
var _far_coat := false
func street_lod(distance_sq: float) -> void:
	if not _taken or _light or not _mod or not Mats.cel():
		return
	var far_now := distance_sq > (225.0 if _far_coat else 324.0)
	if far_now == _far_coat:
		return
	_far_coat = far_now
	for mi: MeshInstance3D in _mod_meshes:
		var ink := mi.get_node_or_null(^"MJInk") as MeshInstance3D
		if ink != null:
			ink.visible = not far_now
			_put_by(ink, far_now or _resting)


## The renderer keeps a bent copy of its vertices for every skinned mesh in the scene, drawn or not. A figure that has not
## been drawn for a while (rig_visual.gd `_lod`: the crowd past the nearest MOST) and an ink line left out at a distance
## give theirs back: the mesh leaves the figure, and returns with it (docs/PERF_BUDGET.md, "Figures nobody sees").
var _resting := false
func rest(on: bool) -> void:
	if on == _resting or not _taken:
		return
	_resting = on
	for mi: MeshInstance3D in _mod_meshes:
		if is_instance_valid(mi):
			_put_by(mi, on)
			for c in mi.get_children():  # its ink line, and a wild foe's ink shadow and lit mask (game/land/heal.gd)
				if c is MeshInstance3D:
					_put_by(c, on or (_far_coat and c.name == &"MJInk"))


static func _put_by(mi: MeshInstance3D, away: bool) -> void:
	if away == mi.has_meta(&"put_by"):
		return
	if away:
		if not (mi.mesh is ArrayMesh) or mi.get_blend_shape_count() > 0:
			return  # nothing to give, or a build held in its sliders, which leave with the mesh
		var coats: Array = []
		for i in mi.mesh.get_surface_count():
			coats.append(mi.get_surface_override_material(i))
		mi.set_meta(&"put_by", [mi.mesh, coats])
		mi.mesh = null
		return
	var kept: Array = mi.get_meta(&"put_by")
	mi.remove_meta(&"put_by")
	mi.mesh = kept[0]
	for i in (kept[1] as Array).size():
		mi.set_surface_override_material(i, kept[1][i])


## Phone-light: a dressed figure's joined mesh (the build baked in), its skin, materials and the bones its pieces added,
## by what it wears. The next figure in the same outfit (the hero in every duel, a pack of one kind) takes it ready-made:
## no piece is fetched, read or joined, and they share the one mesh. Of those nobody wears now the last MADE_SPARE are kept (each holds its mesh in video memory).
const MADE_SPARE := 1
const MADE_SPARE_DESK := 6
static var _made := {}
static var _made_order: Array = []
## The hero's own among them, oldest first. Every level gained changes the hero's build and so makes another, and the old
## ones are never worn again: only the last two stay (what is worn, and what a change of gear came from).
static var _made_me: Array = []
var _made_key := ""
var _maker := false
static var _making := {}
var _bones0 := 0


## The figures waiting on this one's outfit go on: with its ready-made mesh, or (it was freed first, or its outfit
## could not be joined) the first of them dresses in full.
func _made_done() -> void:
	if not _maker:
		return
	_maker = false
	var waiting: Array = _making.get(_made_key, [])
	_making.erase(_made_key)
	for cb in waiting:
		_later(cb)


## A join in flight waits for this, sent every frame, and once more when the figure is freed: a function left waiting by
## a freed object is never let go by the engine (Godot 4.5), with every mesh and array it holds (docs/PERF_BUDGET.md).
signal _join_step
var _gone := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_hidden.erase(get_instance_id())
		if _in_join:  # freed in the middle of a join: it goes on once more to its end, below
			_gone = true
			_join_step.emit()
		_made_done()


func _keep_made() -> void:
	_keep_made_now()
	_made_done()


func _keep_made_now() -> void:
	if _mod_lost:
		return  # a piece is missing: the next figure in this outfit dresses in full, and asks for the piece again
	var mi: MeshInstance3D = null
	for m_ in _mod_meshes:
		if (m_ as Node).name == &"MJMerged":
			mi = m_
		elif (m_ as MeshInstance3D).visible:
			return  # a piece that could not be joined: this outfit is dressed in full each time
	if _made_key == "" or mi == null:
		return
	var bones: Array = []
	for b in range(_bones0, _msk.get_bone_count()):
		var par := _msk.get_bone_parent(b)
		bones.append([_msk.get_bone_name(b), _msk.get_bone_name(par) if par >= 0 else "", _msk.get_bone_rest(b)])
	var mats: Array = []
	for si in mi.mesh.get_surface_count():
		mats.append(mi.get_surface_override_material(si))
	var ink := mi.get_node_or_null(^"MJInk") as MeshInstance3D
	_made[_made_key] = {"mesh": mi.mesh, "ink": ink.mesh if ink != null else null, "skin": mi.skin, "mats": mats, "bones": bones}
	_made_order.erase(_made_key)
	_made_order.append(_made_key)
	if _is_me():
		_made_me.erase(_made_key)
		_made_me.append(_made_key)
		if _made_me.size() > 2:
			var old: String = _made_me.pop_front()
			_made.erase(old)
			_made_order.erase(old)
	_trim()


## Let go of the oldest ready-made outfits that nobody wears, all but the last few of them (`whole`: none). One that is worn costs nothing to keep
## here (the figure holds its mesh, or `put_by` at rest), so a whole street or a pack shares theirs however many they are. On
## the desktop the hero's two looks stay warm across scenes.
static func _trim(whole := false) -> void:
	var idle: Array = []
	var phone := Run.quality_level() == "safe"
	for key in _made_order:
		var mesh: ArrayMesh = _made[key].mesh
		if mesh.get_reference_count() <= 2 and (phone and not whole or not key in _made_me) and not _making.has(key):  # the cache's and this one
			idle.append(key)
	for i in idle.size() - (0 if whole else (MADE_SPARE if phone else MADE_SPARE_DESK)):
		_made.erase(idle[i])
		_made_order.erase(idle[i])


## A phone entering the tower won't meet the street crowd again on that
## floor. Preserve the Heir and every live or in-progress outfit. Only drop
## the ready-made copy when the cache is the sole remaining owner.
static func shed_land_outfits() -> void:
	_trim(true)


func _wear_made(made: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	for b in made.bones:
		if _msk.find_bone(b[0]) < 0:
			_msk.add_bone(b[0])
	for b in made.bones:
		var nb := _msk.find_bone(b[0])
		_msk.set_bone_parent(nb, _msk.find_bone(b[1]) if b[1] != "" else -1)
		_msk.set_bone_rest(nb, b[2])
		_msk.reset_bone_pose(nb)
	# The body's own mesh is in the joined one (what the pieces leave of it); what the hands hold stays.
	for mi_ in _msk.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_ as MeshInstance3D
		var m0 := (mi.mesh as ArrayMesh).surface_get_material(0) if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0 else null
		if mi.has_meta(&"mj_mesh") or (m0 != null and m0.resource_name.begins_with("hide_")):
			mi.get_parent().remove_child(mi)
			mi.free()
	var joined := MeshInstance3D.new()
	joined.name = "MJMerged"
	joined.mesh = made.mesh
	for si in (made.mats as Array).size():
		joined.set_surface_override_material(si, made.mats[si])
	_msk.add_child(joined)
	joined.skin = made.skin
	joined.skeleton = joined.get_path_to(_msk)
	if made.ink != null:
		_ink_on(joined, made.ink)
	_mod_meshes.append(joined)
	_wear_src += ", ready-made"
	_made_order.erase(_made_key)
	_made_order.append(_made_key)
	_finish(t0)


func _wear() -> void:
	if not is_instance_valid(_msk):
		return
	var pieces := _hide_slots(_outfit_pieces())
	_bones0 = _msk.get_bone_count()
	if _lean and "--mjnomerge" not in OS.get_cmdline_user_args():
		_made_key = "%s|%s|%s|%s" % [",".join(PackedStringArray(pieces)), _stat_build(), [_look_tint(), _dyed], _hull()]
		if _made.has(_made_key):
			_wear_made(_made[_made_key])
			return
		_shade_up()
		if _making.has(_made_key):  # another figure is dressing in this very outfit: wait for its mesh
			(_making[_made_key] as Array).append(_wear)
			return
		if not _making.is_empty() and not _comes_first(self):
			if _line.size() >= LINE_SWEEP:  # those freed while they waited: a hero crossing the land leaves many
				_line = _line.filter(func(c: Callable) -> bool: return c.is_valid())
			_line.append(_wear)
			return
		_making[_made_key] = []
		_maker = true
	_mod_left = pieces.size()
	_to_fetch.clear()
	for pc in pieces:
		var file := "mod_%s.glb" % pc
		_to_fetch.append(file)
		_wanted[file] = int(_wanted.get(file, 0)) + 1
	for i in mini(4, _to_fetch.size()):
		_next_piece()
	if pieces.is_empty():
		_worn()


## A worn piece's `hides_slots` (manifest) takes the pieces of those slots off the list: hair under a hood or a helm, the
## face under a hood that has its own.
func _hide_slots(pieces: Array) -> Array:
	var gone := {}
	for pc in pieces:
		var row: Dictionary = _man_pieces.get(pc, {})
		for sl in _as_list(row.get("hides_slots", [])):
			if str(sl) != str(row.get("slot", "")):
				gone[str(sl)] = true
	var out: Array = []
	for pc in pieces:
		if gone.has(str((_man_pieces.get(pc, {}) as Dictionary).get("slot", ""))):
			if "--mjdebug" in OS.get_cmdline_user_args():
				print("MJ modular %s: %s hidden by a worn piece" % [_id, pc])
			continue
		out.append(pc)
	return out


## The pieces to wear. models/mod_wear.json (outside the pack, like the manifest) gives a default piece list for each
## body slot, then what the equipped items change, slot by slot: `kinds` rows first (an item slot whose id holds one of
## `id_has`, or whose look has one of the `look` values, as Items.hero_look gives `helm: great`), then `items` rows by
## exact id. `?outfit=NAME`, or no table, wears OUTFITS instead.
var _outfit_dyes := {}
## The hero's pieces an item with its own colours brought: piece to item id.
var _dyed := {}
var _wear_src := ""
func _outfit_pieces() -> Array:
	_wear_src = "outfit " + _outfit
	if (_outfit_forced and _hero) or not _hero:
		var name_ := _outfit_name()
		_wear_src = "outfit " + name_
		if _man_outfits.has(name_):
			return _as_list(_man_outfit(name_).get("pieces", []))
		return OUTFITS.get(name_, OUTFITS.heir)
	var t: Variant = JSON.parse_string((_bytes.get("mod_wear.json", PackedByteArray()) as PackedByteArray).get_string_from_utf8())
	if not (t is Dictionary) or not ((t as Dictionary).get("default") is Dictionary):
		return OUTFITS[_outfit]
	var by_slot := {}
	for sl in t.default:
		by_slot[sl] = _as_list(t.default[sl])
	var eq: Dictionary = _rv.get(&"_eq") if _rv.get(&"_eq") is Dictionary else {}
	var worn := eq
	eq = eq.duplicate()
	# Generated armour is drawn as the piece it is like, in its own dyes.
	for item_slot in eq:
		eq[item_slot] = Items.stand_in(str(eq[item_slot]))
	var over: Dictionary = _rv.get(&"_over") if _rv.get(&"_over") is Dictionary else {}
	var why: PackedStringArray = []
	for row_ in t.get("kinds", []):
		if not (row_ is Dictionary):
			continue
		var row := row_ as Dictionary
		var id := str(eq.get(str(row.get("slot", "")), ""))
		var hit := false
		for part in _as_list(row.get("id_has", [])):
			hit = hit or (id != "" and id.contains(str(part)))
		var looks: Variant = row.get("look", {})
		if looks is Dictionary:
			for k in looks:
				hit = hit or (over.has(k) and str(over[k]) in _as_list(looks[k]))
		if hit and row.get("wear") is Dictionary:
			for sl in row.wear:
				by_slot[sl] = _as_list(row.wear[sl])
			why.append("%s kind" % row.get("slot", "?"))
	_dyed = {}
	var own: Dictionary = t.get("item_dyes", {})
	var items: Variant = t.get("items", {})
	# A finish (`finishes` in the table: a name, the items it shows on) is a dye an armour is given, earned in the clan war.
	var fin := str(Run.data.settings.get("finish", "") if _is_me() else eq.get("finish", ""))
	if items is Dictionary:
		for item_slot in eq:
			var w: Variant = (items as Dictionary).get(str(eq[item_slot]))
			if w is Dictionary:
				var dye := fin if str(worn[item_slot]) in t.get("finishes", {}).get(fin, []) else str(worn[item_slot])
				for sl in w:
					by_slot[sl] = _as_list(w[sl])
					if own.has(dye) or Items.info(dye).has("dyes"):
						for pc in by_slot[sl]:
							_dyed[pc] = dye
				why.append(str(eq[item_slot]))
	if _is_me():
		Lineage.dress(by_slot, eq, _try_on)
		if worn.get("armour", "") != eq.get("armour", ""):
			for pc in by_slot.get("cloak", []) + by_slot.get("skirt", []):
				_dyed[pc] = str(worn.armour)
	var out: Array = []
	for sl in by_slot:
		for pc in by_slot[sl]:
			if not out.has(pc):
				out.append(pc)
	_wear_src = "wear table (%s)" % (", ".join(why) if not why.is_empty() else "defaults")
	return out


static func _as_list(v: Variant) -> Array:
	if v is Array:
		return v
	return [] if v == null or str(v) == "" else [v]


## The build sliders for this figure: `?build=` as given (testing); else, for the player's own hero, from the skill
## levels (Run.skill, or `--mjlevels=`), each as 0..1 of the way from level 1 to the top level:
##   thick_arms = blade, heavy = guard, broad = (blade + guard) / 2, lean = 0.6 archery + 0.4 agility, bulk = vitality,
##   narrow_waist = agility; each held to 0..1, then times BUILD_GAIN.
## Any other figure on this body (another player in the land) has no levels here and stays at rest.
func _stat_build() -> Dictionary:
	if not _build.is_empty():
		return _build
	var out := {}
	if not _is_me():
		# A foe, or a forced outfit on someone else: the outfit's own build.
		var o: Variant = _man_outfit(_outfit_name())
		return o.get("default_build", {}) if o is Dictionary else out
	var top := maxi(Craft.MAX_LEVEL, 2)
	var lv := {}
	for sk in ["blade", "guard", "archery", "vitality", "agility"]:
		var level: int = int(_fake_levels[sk]) if _fake_levels.has(sk) else Run.skill(sk)
		lv[sk] = clampf(float(level - 1) / float(top - 1), 0.0, 1.0)
	var raw := {
		"thick_arms": lv.blade,
		"heavy": lv.guard,
		"broad": 0.5 * lv.blade + 0.5 * lv.guard,
		"lean": 0.6 * lv.archery + 0.4 * lv.agility,
		"bulk": lv.vitality,
		"narrow_waist": lv.agility,
	}
	for k in SHAPES:
		out[k] = snappedf(clampf(float(raw[k]), 0.0, 1.0) * BUILD_GAIN, 0.001)
	return out


## Whether this figure is the player's own hero: FighterVisual.hero_cfg says so ("me"), the rig keeps it.
func _is_me() -> bool:
	return str(_rv.get(&"_rig_kind")) == "hero" and _rv.get(&"_me") == true


## One skill of the player's as 0..1 of the way from level 1 to the top level (`--mjlevels=` first).
static func _level01(sk: String) -> float:
	var level: int = int(_fake_levels[sk]) if _fake_levels.has(sk) else Run.skill(sk)
	return clampf(float(level - 1) / float(maxi(Craft.MAX_LEVEL, 2) - 1), 0.0, 1.0)


## What the stats without a build slider do to the player's own colours: slaying turns the bone trim blood red,
## vitality warms the skin. Other outfits use fixed dyes from the manifest.
func _look_tint() -> Dictionary:
	if not _is_me():
		return _outfit_dyes
	var out := Lineage.HOLLOW_LIFT.duplicate() if Lineage.rank_for(Lineage.preview_level(_try_on)) == 5 else {}
	out.merge({
		"cloth_bone": [SLAY_TRIM, 0.9 * _level01("slaying")],
		"skin": [WARM_SKIN, 0.4 * _level01("vitality")],
		"ember": [glow_colour(_try_on), 1.0],
	})
	return out


## What glows on the player's own hero (every surface whose material name starts `ember`: the lit eye, the cracks, a
## blade's inlay and studs) takes its colour from the combat level (owner, 19 Dec). `?glow=N` shows a level's colour.
const GLOW_LADDER := [[1, Color(1.0, 0.42, 0.1)], [10, Color(1.0, 0.78, 0.2)], [25, Color(1.0, 0.12, 0.15)],
	[45, Color(0.7, 0.35, 1.0)], [70, Color(0.35, 0.9, 1.0)], [90, Color(1.0, 0.97, 0.9)]]
static func glow_colour(preview := 0) -> Color:
	var lv := int(_arg("glow")) if _arg("glow") != "" else Lineage.preview_level(preview)
	var c: Color = GLOW_LADDER[0][1]
	for row in GLOW_LADDER:
		if lv >= int(row[0]):
			c = row[1]
	return c


## How many figures being dressed have yet to read a piece's file. The last of them lets the bytes go (the
## browser keeps the download); an outfit's files are up to 2 MB, and were held until the whole crowd was dressed. A
## figure freed meanwhile leaves its count standing: that file goes with the others, as before (_sweep).
static var _wanted := {}
## The outfit's pieces not asked for yet: four are asked for at a time, the next as each is read.
var _to_fetch: PackedStringArray = []
func _next_piece() -> void:
	if not _to_fetch.is_empty():
		var file := _to_fetch[0]
		_to_fetch.remove_at(0)
		_fetch_file(file, _piece.bind(file))


func _piece(file: String) -> void:
	_wanted[file] = int(_wanted.get(file, 1)) - 1
	if not is_instance_valid(_msk):
		return
	_next_piece()
	var scene := _scene(file)
	if scene != null and int(_wanted[file]) <= 0 and not _pinned.has(file):
		_bytes.erase(file)
	if scene == null:
		push_warning("MJ figure: no piece %s" % file)
		_mod_lost = true
	else:
		# The body's skin under this piece is left out (_worn) only now that the piece is here.
		for r in (_man_pieces.get(file.trim_prefix("mod_").trim_suffix(".glb"), {}) as Dictionary).get("hides_regions", []):
			_mod_hide["hide_" + str(r)] = true
		var from: Skeleton3D = null
		for sk in scene.find_children("*", "Skeleton3D", true, false):
			from = sk
		for mi_ in scene.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_ as MeshInstance3D
			if from == null or mi.skin == null:
				continue
			# The piece's own bones by name: any the body lacks (its cloth chains) are added, parent first.
			var added: PackedInt32Array = []
			for b in from.get_bone_count():
				if _msk.find_bone(from.get_bone_name(b)) < 0:
					_msk.add_bone(from.get_bone_name(b))
					added.append(b)
			for b in added:
				var nb := _msk.find_bone(from.get_bone_name(b))
				var par := from.get_bone_parent(b)
				_msk.set_bone_parent(nb, _msk.find_bone(from.get_bone_name(par)) if par >= 0 else -1)
				_msk.set_bone_rest(nb, from.get_bone_rest(b))
				_msk.reset_bone_pose(nb)
				if "--mjdebug" in OS.get_cmdline_user_args():
					print("MJ bone + %s under %s" % [from.get_bone_name(b), from.get_bone_name(par) if par >= 0 else "-"])
			var skin := Skin.new()
			for i in mi.skin.get_bind_count():
				var bn2 := mi.skin.get_bind_name(i)
				if bn2 == &"":
					bn2 = from.get_bone_name(mi.skin.get_bind_bone(i))
				skin.add_named_bind(bn2, mi.skin.get_bind_pose(i))
			mi.get_parent().remove_child(mi)
			mi.owner = null
			_msk.add_child(mi)
			if _shade != null:
				mi.layers = 0
			mi.transform = Transform3D.IDENTITY
			mi.skin = skin
			mi.skeleton = mi.get_path_to(_msk)
			_tint = _look_tint().duplicate() if _mod else {}
			# Dye the heir's clothes only. Leave the whites of the eyes, face
			# markings and blade inlay alone even where the swatches are shared.
			if _mod and _is_me() and not file.begins_with("mod_head_") and not file.begins_with("mod_face_"):
				_tint["bone_ivory"] = [Color("#735844") if file.begins_with("mod_feet_") else Color("#696468"), 1.0]
				if file == "mod_legs_heir_trousers.glb":
					_tint["steel"] = [Color("#48454a"), 1.0]
				if file.begins_with("mod_arms_") or file.begins_with("mod_neck_"):
					_tint["ember"] = [Color("#946449").lerp(glow_colour(_try_on), 0.18), 1.0]
					_tint["matte_trim"] = true
			var of := str(_dyed.get(file.trim_prefix("mod_").trim_suffix(".glb"), ""))
			if of != "":
				_tint.merge(_item_dyes(of), true)
			_cel(mi, _hull())
			_tint = {}
			_mod_meshes.append(mi)
		scene.free()
	_mod_left -= 1
	if _mod_left <= 0:
		_later(_worn)


func _worn() -> void:
	var t_worn := Time.get_ticks_msec()
	for mi_ in _msk.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_ as MeshInstance3D
		if mi.has_meta(&"mj_mesh"):
			mi.mesh = mi.get_meta(&"mj_mesh")
			mi.remove_meta(&"mj_mesh")
			if mi.has_meta(&"mj_bones"):
				mi.skeleton = mi.get_meta(&"mj_bones")
				mi.remove_meta(&"mj_bones")
		if mi in _mod_meshes or not (mi.mesh is ArrayMesh):
			continue
		# The body: its surfaces are named for the regions (hide_<region>); those under a piece are left out.
		var src := mi.mesh as ArrayMesh
		var m0 := src.surface_get_material(0) if src.get_surface_count() > 0 else null
		if m0 == null or not m0.resource_name.begins_with("hide_"):
			continue  # what the hands hold
		var out := ArrayMesh.new()
		for bi in src.get_blend_shape_count():
			out.add_blend_shape(src.get_blend_shape_name(bi))
		out.blend_shape_mode = src.blend_shape_mode
		var kept := 0
		for si in src.get_surface_count():
			var mat := src.surface_get_material(si)
			if mat != null and _mod_hide.has(mat.resource_name):
				continue
			out.add_surface_from_arrays(src.surface_get_primitive_type(si), src.surface_get_arrays(si), src.surface_get_blend_shape_arrays(si))
			out.surface_set_material(kept, mat)
			kept += 1
		mi.visible = kept > 0
		if kept == 0:
			# All of it is under the clothes. A hidden skinned mesh still holds a bent copy of itself in video memory
			# (66 KB a figure, and as much again for its own): it is put by, and comes back when the figure next dresses.
			mi.set_meta(&"mj_mesh", src)
			mi.mesh = null
			mi.set_meta(&"mj_bones", mi.skeleton)
			mi.skeleton = NodePath()  # nor is the renderer sent its bones each frame (as for the KayKit body above)
		if kept > 0:
			mi.material_override = null
			for si in src.get_surface_count():
				mi.set_surface_override_material(si, null)
			mi.mesh = out
			_tint = _look_tint() if _mod else {}
			_cel_mats(mi, _hull())
			_tint = {}
		_mod_meshes.append(mi)
	if "--mjnomerge" not in OS.get_cmdline_user_args():
		_in_join = true
		_joining += 1
		var frame := (Engine.get_main_loop() as SceneTree).process_frame
		frame.connect(_join_step.emit)
		await _merge()
		frame.disconnect(_join_step.emit)
		_in_join = false
		_joining -= 1
		if _gone or not is_instance_valid(_msk):
			return
	_keep_made()
	_finish(t_worn)


## Dressed (just now, or from a ready-made mesh): the build goes on, and only now does this figure take the KayKit
## one's place, its hands' gear and its clips.
func _finish(t_worn: int) -> void:
	if _rv is Nobody:  # made ahead: kept, and that is all
		queue_free()
		return
	var build := _stat_build()
	for mi_ in _mod_meshes:
		var mi := mi_ as MeshInstance3D
		for k in build:
			var bi := mi.find_blend_shape_by_name(k)
			if bi >= 0:
				mi.set_blend_shape_value(bi, build[k])
	_springs()
	# Only now, dressed, does this figure take the KayKit one's place, its hands' gear and its clips.
	var shade := _shade != null
	_unveil()  # what the hands hold shows again; _take_over hides the body itself
	_take_over()
	if _hero:
		_tier_blade()
		_shield()
	elif _man_outfits.has(_outfit_name()) and is_instance_valid(_rv.get(&"_weapon")):
		# A foe's outfit may name the weapon drawn for it (models/wpn_<name>.glb, tools/tailor_import.py).
		_wname = str(_man_outfit(_outfit_name()).get("weapon", ""))
		if _wname != "":
			if _bytes.get("wpn_%s.glb" % _wname, PackedByteArray()):  # here already: a frame or two with an empty hand, not another blade
				(_rv.get(&"_weapon") as Node3D).visible = false
			_fetch_file("weapons.json", _weapon_table)
		var other: Variant = _man_outfit(_outfit_name()).get("offhand")
		if other is String and other == "":
			_offhand_old(true)
		elif other is String:
			_fetch_file("weapons.json", _offhand_file.bind(other))
	_taken = true
	visible = true
	if shade:
		_reveal()
	if not _mine:
		_fit_duel()
	_apply_lib()
	sync()
	if "--mjdebug" in OS.get_cmdline_user_args():
		print("MJ mode %s (%s): %s, scale %.2f" % [_id, _rv.get(&"_rig_kind"), ("phone-light (no spring bones%s)" % ("" if _hull() else ", no ink hull")) if _light else "full (spring bones, ink hull)", _scale])
	# _pump releases unused pieces at the end of the last queued job.
	print("MJ modular %s: %s, %d meshes, build %s; glTF read %d ms so far, dressing %d ms" % [_id, _wear_src, _mod_meshes.size(), build, _ms, Time.get_ticks_msec() - t_worn])


## A foe in a duel, now dressed: the camera is fitted to its height (duel.gd fit_camera).
func _fit_duel() -> void:
	var up: Node = get_parent()
	while up != null and not Run.is_duel(up):
		up = up.get_parent()
	if up != null:
		_rv.set(&"on_guard", true)
		up.call(&"fit_camera")


## One mesh for the whole dressed figure: every worn piece and what is left of the body, joined into one ArrayMesh with
## a surface for each final material, on one Skin, so
## the figure draws a surface (and its ink hull) per material, not per piece and material. The build sliders are kept:
## each shape's arrays are joined in the same order. A mesh whose shapes differ from the first one's, or that is not
## plain skinned triangles, is left as it was. `--mjnomerge`: no joining, to compare.
## Spread over frames (17 Dec 2026): after each mesh gathered and each surface built, once JOIN_MS of a frame is used,
## the join waits for the next frame (`--mjjoinwhole`: all in one frame, as before). The figure is hidden meanwhile.
func _merge() -> void:
	var dbg := "--mjdebug" in OS.get_cmdline_user_args()
	var whole := "--mjjoinwhole" in OS.get_cmdline_user_args()
	var t_slice := Time.get_ticks_msec()
	var frames := 1
	var longest := 0
	var wide := 4  # bone weights a vertex: 8 if any mesh has 8
	var before := 0
	for mi_ in _mod_meshes:
		var mi := mi_ as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		before += mi.mesh.get_surface_count()
		for si in mi.mesh.get_surface_count():
			if (mi.mesh as ArrayMesh).surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
				wide = 8
	var shapes: PackedStringArray = []
	var mode := -1
	var groups := {}  # key -> the joined arrays of one surface
	var binds: Array = []  # [bone name, bind pose]
	var bind_at := {}  # bone name -> indices into binds
	var taken: Array = []
	for mi_ in _mod_meshes:
		var mi := mi_ as MeshInstance3D
		var src := mi.mesh as ArrayMesh
		if not mi.visible or src == null or src.get_surface_count() == 0:
			continue
		var names: PackedStringArray = []
		for bi in src.get_blend_shape_count():
			names.append(src.get_blend_shape_name(bi))
		if mode < 0:
			shapes = names
			mode = src.blend_shape_mode
		var parts := _merge_parts(mi, src) if names == shapes and src.blend_shape_mode == mode and mi.skin != null else []
		if parts.is_empty():
			if dbg:
				print("MJ merge: %s left out (shapes %s)" % [mi.name, names])
			continue
		# This mesh's binds in the joined Skin: a bone met before with the same bind pose is the same bind.
		var remap: PackedInt32Array = []
		for i in mi.skin.get_bind_count():
			var bn := mi.skin.get_bind_name(i)
			if bn == &"":
				bn = _msk.get_bone_name(mi.skin.get_bind_bone(i))
			var pose := mi.skin.get_bind_pose(i)
			var at := -1
			for c in bind_at.get(bn, []):
				if (binds[c][1] as Transform3D).is_equal_approx(pose):
					at = c
			if at < 0:
				at = binds.size()
				binds.append([bn, pose])
				bind_at[bn] = (bind_at.get(bn, []) as Array) + [at]
			remap.append(at)
		for part in parts:
			var key: int = part[0]
			var arr: Array = part[2]
			var bs: Array = part[3]
			if not groups.has(key):
				var blank: Array = []
				for s in shapes.size():
					blank.append([PackedVector3Array(), PackedVector3Array()])
				groups[key] = {"mat": part[1], "pos": PackedVector3Array(), "nor": PackedVector3Array(), "ink": PackedVector3Array(), "inked": part[5], "uv": PackedVector2Array(),
					"paint": PackedColorArray(), "has_uv": false, "bones": PackedInt32Array(), "w": PackedFloat32Array(), "idx": PackedInt32Array(), "bs": blank}
			var g: Dictionary = groups[key]
			var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var n := pos.size()
			var base: int = (g.pos as PackedVector3Array).size()
			var gp: PackedVector3Array = g.pos
			gp.append_array(pos)
			g.pos = gp
			var gn: PackedVector3Array = g.nor
			gn.append_array(nor)
			g.nor = gn
			var gk: PackedVector3Array = g.ink
			gk.append_array(part[4])
			g.ink = gk
			if arr[Mesh.ARRAY_COLOR] != null:
				var colors: PackedColorArray = g.paint
				colors.append_array(arr[Mesh.ARRAY_COLOR])
				g.paint = colors
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			if uv.size() == n:
				g.has_uv = true
			else:
				uv = PackedVector2Array()
				uv.resize(n)
			var gu: PackedVector2Array = g.uv
			gu.append_array(uv)
			g.uv = gu
			var bones: PackedInt32Array = PackedInt32Array(arr[Mesh.ARRAY_BONES])
			var weights: PackedFloat32Array = PackedFloat32Array(arr[Mesh.ARRAY_WEIGHTS])
			var per := bones.size() / n
			var ob := PackedInt32Array()
			var ow := PackedFloat32Array()
			ob.resize(n * wide)
			ow.resize(n * wide)
			for v in n:
				for j in per:
					var wt := weights[v * per + j]
					ob[v * wide + j] = remap[bones[v * per + j]] if wt > 0.0 else 0
					ow[v * wide + j] = wt
			var gb: PackedInt32Array = g.bones
			gb.append_array(ob)
			g.bones = gb
			var gw: PackedFloat32Array = g.w
			gw.append_array(ow)
			g.w = gw
			var gi: PackedInt32Array = g.idx
			if arr[Mesh.ARRAY_INDEX] != null:
				for ix in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
					gi.append(ix + base)
			else:
				for ix in n:
					gi.append(ix + base)
			g.idx = gi
			for s in shapes.size():
				var sp: PackedVector3Array = g.bs[s][0]
				sp.append_array(bs[s][Mesh.ARRAY_VERTEX])
				g.bs[s][0] = sp
				var sn: PackedVector3Array = g.bs[s][1]
				sn.append_array(bs[s][Mesh.ARRAY_NORMAL])
				g.bs[s][1] = sn
		taken.append(mi)
		if not whole and Time.get_ticks_msec() - t_slice >= _budget(JOIN_MS):
			longest = maxi(longest, Time.get_ticks_msec() - t_slice)
			await _join_step
			if _gone or not is_instance_valid(_msk):
				return
			t_slice = Time.get_ticks_msec()
			frames += 1
	if taken.size() < 2:
		if dbg:
			print("MJ merge: nothing to join (%d meshes fit)" % taken.size())
		return
	# Phone-light: the build is baked into the joined mesh, which then carries no shapes (a seventh of the vertex data).
	var bake := _lean
	var build_now := _stat_build() if bake else {}
	var out := ArrayMesh.new()
	if not bake:
		for sn in shapes:
			out.add_blend_shape(sn)
		out.blend_shape_mode = mode as Mesh.BlendShapeMode
	var joined := MeshInstance3D.new()
	joined.name = "MJMerged"
	var mats: Array = []
	var line := {}  # the ink line's own mesh, gathered from every surface that has one
	for key in groups:
		var g: Dictionary = groups[key]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.pos
		arr[Mesh.ARRAY_NORMAL] = g.nor
		if not (g.paint as PackedColorArray).is_empty():
			arr[Mesh.ARRAY_COLOR] = g.paint
		if g.has_uv:
			arr[Mesh.ARRAY_TEX_UV] = g.uv
		arr[Mesh.ARRAY_BONES] = g.bones
		arr[Mesh.ARRAY_WEIGHTS] = g.w
		arr[Mesh.ARRAY_INDEX] = g.idx
		var bs: Array = []
		if bake:
			var p0: PackedVector3Array = g.pos
			var n0: PackedVector3Array = g.nor
			var p1 := p0.duplicate()
			var n1 := n0.duplicate()
			var moved := false
			for s in shapes.size():
				var wt := float(build_now.get(shapes[s], 0.0))
				var sp: PackedVector3Array = g.bs[s][0]
				var sn2: PackedVector3Array = g.bs[s][1]
				if is_zero_approx(wt) or sp.size() != p0.size():
					continue
				moved = true
				var rel := mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
				for v in p0.size():
					p1[v] += (sp[v] if rel else sp[v] - p0[v]) * wt
					if sn2.size() == n0.size():
						n1[v] += (sn2[v] if rel else sn2[v] - n0[v]) * wt
			if moved:
				for v in n1.size():
					n1[v] = n1[v].normalized() if n1[v].length_squared() > 1e-12 else n0[v]
				arr[Mesh.ARRAY_VERTEX] = p1
				arr[Mesh.ARRAY_NORMAL] = n1
		else:
			for s in shapes.size():
				var one: Array = []
				one.resize(Mesh.ARRAY_MAX)
				one[Mesh.ARRAY_VERTEX] = g.bs[s][0]
				one[Mesh.ARRAY_NORMAL] = g.bs[s][1]
				bs.append(one)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, bs, {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if wide == 8 else 0)
		out.surface_set_material(mats.size(), g.mat)
		if g.inked:
			InkLine.gather(line, arr, g.ink, wide)
		mats.append(g.mat)
		if not whole and Time.get_ticks_msec() - t_slice >= _budget(JOIN_MS):
			longest = maxi(longest, Time.get_ticks_msec() - t_slice)
			await _join_step
			if _gone or not is_instance_valid(_msk):
				joined.free()
				return
			t_slice = Time.get_ticks_msec()
			frames += 1
	var skin := Skin.new()
	for b in binds:
		skin.add_named_bind(b[0], b[1])
	joined.mesh = out
	for si in mats.size():
		joined.set_surface_override_material(si, mats[si])
	_msk.add_child(joined)
	joined.skin = skin
	joined.skeleton = joined.get_path_to(_msk)
	if not line.is_empty():
		_ink_on(joined, InkLine.mesh(line, wide))
	var left := 0
	for mi in taken:
		_mod_meshes.erase(mi)
		(mi as Node).get_parent().remove_child(mi)
		(mi as Node).free()
	for mi_ in _mod_meshes:
		if (mi_ as MeshInstance3D).visible and (mi_ as MeshInstance3D).mesh != null:
			left += (mi_ as MeshInstance3D).mesh.get_surface_count()
	_mod_meshes.append(joined)
	if dbg:
		print("MJ merge %s: %d meshes joined over %d frames (longest part %d ms), surfaces %d -> %d (each drawn twice with the ink hull: %d -> %d draws), %d binds, %d weights a vertex" % [
			_id, taken.size(), frames, maxi(longest, Time.get_ticks_msec() - t_slice), before, out.get_surface_count() + left, before * 2, (out.get_surface_count() + left) * 2, binds.size(), wide])


## The ink line of a joined figure: a mesh of its own, bent by the same skeleton (Mats.FIGHULL pushes it out along its
## normals, which are ink_line.gd's directions). One draw for the whole figure, however many colours it wears.
static func _ink_on(joined: MeshInstance3D, mesh: ArrayMesh) -> void:
	var ink := MeshInstance3D.new()
	ink.name = "MJInk"
	ink.mesh = mesh
	ink.material_override = Looks.hull(0.0)
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	joined.add_child(ink)
	ink.skin = joined.skin
	ink.skeleton = ink.get_path_to(joined.get_node(joined.skeleton))


## A textured material's twin for a joined figure, whose ink line is a mesh of its own.
static var _joined_mats := {}
static func _joined_look(mat: Material) -> Material:
	var id := mat.get_instance_id()
	if not _joined_mats.has(id):
		var twin := Mats.copy(mat)
		twin.next_pass = null
		_joined_mats[id] = [mat, twin]
	return _joined_mats[id][1]


## One mesh's surfaces for _merge, each as [key, the material it is drawn with, arrays, shape arrays, the ink line's
## directions, whether it has an ink line];
## empty when the mesh cannot be joined (not triangles, no bones, or a shape without its own points and normals).
func _merge_parts(mi: MeshInstance3D, src: ArrayMesh) -> Array:
	var parts: Array = []
	for si in src.get_surface_count():
		if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			return []
		var arr := src.surface_get_arrays(si)
		var bs := src.surface_get_blend_shape_arrays(si)
		var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if n == 0 or arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null or arr[Mesh.ARRAY_NORMAL] == null:
			return []
		if (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() != n or bs.size() != src.get_blend_shape_count():
			return []
		for b in bs:
			if (b as Array)[Mesh.ARRAY_VERTEX] == null or ((b as Array)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != n:
				return []
			if (b as Array)[Mesh.ARRAY_NORMAL] == null or ((b as Array)[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() != n:
				return []
		var active := mi.get_active_material(si)
		if active == null:
			return []
		var inked := active.next_pass != null
		# Preserve textures and their UVs. Each imported material already has
		# separate vertices along its boundaries, so dyes cannot bleed.
		if active.has_meta(&"mj_rgb"):
			var paint := PackedColorArray()
			paint.resize(n)
			paint.fill(active.get_meta(&"mj_rgb"))
			arr[Mesh.ARRAY_COLOR] = paint
			active = _paint(active.next_pass != null and not _lean, active.get_meta(&"mj_ember"))
		elif inked and _lean:
			active = _joined_look(active)
		parts.append([active.get_instance_id() * (1 if inked else -1), active, arr, bs, src.get_meta(&"ink")[si] if src.has_meta(&"ink") else arr[Mesh.ARRAY_NORMAL], inked and _lean])
	return parts
