class_name Overworld
extends Node3D

const Look := preload("res://scripts/look.gd")  # debug art-direction looks (--look=a|b|c); off without the argument



var is_land := true
var theme := {"name": "Ballusbag", "special": "open"}
var tier := 0
var hero: FighterVisual
var _hero_rev := 0
var _appearance_rev := 0
var hero_pos := Vector3.ZERO
var hero_yaw := 0.0
var cam: Camera3D
var cam_yaw := 0.0
var look_cool := 0.0
var stick := Vector2.ZERO
var ents: Array = []
var near := {}
var hud: WorldHud
var started := false
var gather_progress := -1.0
var gather_label := ""
var duel = null  # a Duel (duel.gd), untyped so the duel's scripts compile at the first fight, not at the title (10 Dec)
var _walkers: Array = []
## The entrances of the dungeon halls (dungeon_gate.gd), as entries of `ents`.
var halls: Array = []
var _remote := {}


var _chunks := {}
var _gather := {}
var _biome := ""
var _save_t := 0.0
var _last_safe := Vector3.ZERO
var _leaving := false
var _show_light: OmniLight3D
var _t := 0.0
var _bot := ""
var _stuck := 0.0
var _shot_path := ""
var _shot_when := ""
var _assettest: Variant = null  # debug: "--assettest" or "--assettest=SECONDS" (freeze the pose there)
var _assettest_anim: AnimationPlayer
var _looktest: Variant = null  # debug: "--looktest=MODE" (wide|close|compare|swing|empty), "--looktest-seek=SECONDS"
var _looktest_seek := -1.0
var _looktest_hide := ""

var terrain: Node
var places: Node
var sky: Node
var mover: Node
## The states (clan.gd) of the clans whose land is near and keeps strangers out (ward.gd). Empty until there are other clans.
var wards: Array = []
var interaction: Node
var remotes: Node
var duels: Node
## The test robots (overworld_bot.gd), or null. A player's session has no arguments, so the script is never compiled
## there; every use of `bots` outside a branch that an argument of BOT_ARGS opens asks `bots != null` first.
var bots: Node
const BOT_ARGS := ["--autoplay=", "--golden=", "--questbot=", "--agility", "--shot=", "--g3duel=", "--build-test", "--clan-test", "--delf-test", "--ward-test", "--raid-test", "--feud-test", "--war-bot=", "--region-test=", "--view-test=", "--cleanse-test", "--map-test", "--hints-test", "--shots-test"]
var travel: Node
## Home building (overworld_build.gd): loaded only when the save holds pieces or the player first builds (builder),
## so a player who never builds pays nothing for it in memory.
var build: RefCounted
## The clan (overworld_clan.gd), loaded the same way: when the save holds one or its page is first opened (clans).
var clan: RefCounted
var booky: RefCounted
var slips: RefCounted
var _booky_t := 0.0
## Compile the pickup pool along with its first drop. An empty landscape
## needs neither the scene nodes nor the code for dressing and pooling them.
var loot: Variant
## The scene's effects (footsteps and the like, from mover).
var sfx: Sfx
## Jamsheed (jamsheed.gd) while he is about, else null. Not a node: loaded on a region change's roll or by --jamsheed=now.
var jam: RefCounted
## Neil the Seal (neil.gd, in the east's pack) while he has something to do, else null (what he holds goes; the engine keeps the script), and
## `neil_rest` says when to load it again: at the time `until`, with the hero within `near` of `at`, or once a quest has
## moved (`rev`: one may want him on the map).
var neil: RefCounted
var neil_rest := {"until": 0.0, "at": Vector2.INF, "near": 0.0, "told": -1, "rev": -1}
## War mode (war.gd), or null in the story. Its scripts are loaded only when War is picked on the title (war_pick) or
## by `--autoplay=war`; the scene is loaded again for it, with a fresh character and the story save left alone.
var war: RefCounted
## Raids on the clan's camp and visits to the rival's (raid.gd), or null while the save holds no clan. In the story feud.gd brings them, once the
## east's pack is here; `--start=raid` is their quick test save. Not for the test robots, unless `--feud` asks.
var raid: RefCounted
static var war_next := false
static var war_left := false
## The ember trail along the main story (overworld_guide.gd): made when the land begins, never in War mode.
var guide: RefCounted
## One-time guidance (overworld_hints.gd): loaded once the land is played, unless it is turned off.
var hints: RefCounted
var lantern: Node  # lantern_gate.gd: the Lantern House's button, and the house while the hero is in it
## Shots on the land and slipping out of a duel (overworld_shots.gd, in the east's pack), or null until that is here.
var shots: RefCounted
## The trees by the roads that are lit with magic (elflamps.gd, in the east's pack), once the land is played and the pack is here.
var elflamps: RefCounted
## The land's playthings (game/land/play.gd, in the land's pack: desktop tier only): things that roll, bounce, sink or carry.
var play: RefCounted
## The mapmaker's white posts (survey.gd), the same way.
var survey: RefCounted
## Harry the tradesman (harry.gd, in the east's pack), once the hero comes near his cart or uses a thing he sold.
var harry: Node3D
## The Tally Post and the marked (hunting()).
var hunts: RefCounted


func _ready() -> void:
	# Debug only: `--looktest=tex` replaces the world with the texture look-test scene (docs/TEXTURE_LOOK.md).
	if "--looktest=tex" in OS.get_cmdline_user_args():
		add_child((load("res://scripts/tex_looktest.gd") as GDScript).new())
		return
	terrain = (load("res://scripts/overworld_terrain.gd") as GDScript).new(self)
	places = (load("res://scripts/overworld_places.gd") as GDScript).new(self)
	sky = (load("res://scripts/overworld_sky.gd") as GDScript).new(self)
	mover = (load("res://scripts/overworld_hero.gd") as GDScript).new(self)
	interaction = (load("res://scripts/overworld_interact.gd") as GDScript).new(self)
	remotes = (load("res://scripts/overworld_remote.gd") as GDScript).new(self)
	duels = (load("res://scripts/overworld_duels.gd") as GDScript).new(self)
	if Run.args_ask(BOT_ARGS):
		bots = (load("res://scripts/overworld_bot.gd") as GDScript).new(self)
	travel = (load("res://scripts/overworld_travel.gd") as GDScript).new(self)
	for part: Node in [terrain, places, sky, mover, interaction, remotes, duels, bots, travel]:
		if part != null:
			add_child(part)
	Run.ensure_loaded()
	if Run.hall_boot():
		get_tree().change_scene_to_file.call_deferred(Run.home_scene())
		return
	var war_on := war_next or "--autoplay=war" in OS.get_cmdline_user_args()
	war_next = false
	if war_left:
		war_left = false
		Run.title_seen = false
		Run.resumed = false
	if war_on:
		Run.no_save = true
		Run.data = Run.defaults()
		Run.data.skills_seeded = true
		Run.data.tutorial_done = true
		Run.title_seen = true
		Run.resumed = false
	var at := ""
	var direct_duel := false
	for a in OS.get_cmdline_user_args():
		if a == "--autoplay=war":
			pass
		elif a.begins_with("--autoplay="):
			_bot = a.trim_prefix("--autoplay=")
			direct_duel = _bot not in ["tour", "gather", "pvp_a", "pvp_b"]
			if not Run.title_seen and not direct_duel:
				Run.no_save = true
				Run.data = Run.defaults()
				Run.data.skills_seeded = true
				Run.data.tutorial_done = true
				Run.title_seen = true
				if Run.test_start != "":
					Run.test_seed()  # a bot on a test start (--start=act2) plays that save, unsaved
				if _bot.begins_with("pvp"):
					Run.data.gold = 500
				if _bot == "tour":
					for sk in Craft.COMBAT:
						Run.data.skills[sk] = Craft.xp_for(45)
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			Run.no_save = true
		elif a.begins_with("--shot-when="):
			_shot_when = a.trim_prefix("--shot-when=")
		elif a.begins_with("--assettest"):
			_assettest = a.trim_prefix("--assettest").trim_prefix("=")
			Run.no_save = true
			Run.title_seen = true
		elif a.begins_with("--looktest-hide="):
			_looktest_hide = a.trim_prefix("--looktest-hide=")
		elif a.begins_with("--looktest-seek="):
			_looktest_seek = float(a.trim_prefix("--looktest-seek="))
		elif a.begins_with("--looktest"):
			_looktest = a.trim_prefix("--looktest").trim_prefix("=")
			if str(_looktest) == "":
				_looktest = "wide"
			Run.no_save = true
			Run.title_seen = true
		elif a.begins_with("--at="):
			at = a.trim_prefix("--at=")
		elif a.begins_with("--golden="):
			bots.golden_begin(a.trim_prefix("--golden="))
		elif a.begins_with("--skills=") and not Run.title_seen:
			for sk in Craft.SKILLS:
				Run.data.skills[sk] = Craft.xp_for(int(a.trim_prefix("--skills=")))
		elif a.begins_with("--finish="):
			Run.data.settings["finish"] = a.trim_prefix("--finish=")
		elif a.begins_with("--forge"):
			Run.forge_arg(a)
		elif a.begins_with("--equip=") and not Run.title_seen:
			for id in a.trim_prefix("--equip=").split(","):
				Run.data.inventory.append(id)
				Run.equip(id)
	if direct_duel or _shot_when in ["windup", "open", "result", "tutorial"] or _shot_when.begins_with("grade"):
		while Run.args_ask(["--forge-wear="]) and Run.wear() == null:
			await get_tree().process_frame
		get_tree().change_scene_to_file.call_deferred("res://scenes/duel.tscn")
		return
	var tower_shot := _shot_when in ["world", "shop", "bag", "towermap"]
	if tower_shot or (Run.data.in_tower and at == ""):
		if tower_shot:
			Run.data.in_tower = true
		get_tree().change_scene_to_file.call_deferred("res://scenes/world.tscn")
		return
	if _shot_path != "" and _shot_when != "title":
		Run.title_seen = true
		Run.data.gold = 500
		for m in ["copper_ore", "iron_ore", "oak_log", "pine_log", "trout", "marigold", "hide"]:
			Run.data.mats[m] = 6
	Engine.time_scale = 4.0 if _bot in ["tour", "gather"] else 1.0
	AudioServer.set_bus_mute(0, not Run.data.sound)
	if Run.test_start == "war":
		Online.enabled = false  # the war's own server says who is there
	if not war_on:
		Online.start()
		Online.message.connect(duels._net_message)
	Run.apply_web_settings(get_viewport())
	Run.encounter = {}

	hero_pos = Vector3(float(Run.data.ow_x), 0, float(Run.data.ow_z))
	if at != "":
		var parts := at.split(",")
		hero_pos = Vector3(float(parts[0]), 0, float(parts[1]))
		if parts.size() > 2:
			cam_yaw = float(parts[2])
			hero_yaw = cam_yaw
	if war_on:
		war = (load("res://scripts/war.gd") as GDScript).new(self)
		hero_pos = war.start()
	if not Land.in_bounds(hero_pos.x, hero_pos.z) or Land.is_water(hero_pos.x, hero_pos.z):
		hero_pos = Land.START
	hero_pos.y = Land.walk_height(hero_pos.x, hero_pos.z)
	_last_safe = hero_pos
	booky = (load("res://scripts/overworld_booky.gd") as GDScript).new(self)
	booky.refresh(true)
	sky._build_sky()
	places._build_tower()
	if war == null:
		halls = (load("res://scripts/dungeon_gate.gd") as GDScript).call(&"stand", self)
	if not (Run.data.get("builds", []) as Array).is_empty():
		builder()
	if not (Run.data.get("clan", {}) as Dictionary).is_empty():
		clans()
		if Run.test_start == "raid":
			raid = (load("res://scripts/raid.gd") as GDScript).new(self)
	if Run.test_start == "war":
		clans()
		raid = (load("res://scripts/war_online.gd") as GDScript).new(self)

	hero = FighterVisual.make_hero()
	FighterVisual.add_hero(self, hero)
	hero.position = hero_pos
	_hero_rev = Run.quality_rev
	_appearance_rev = Run.appearance_rev
	FighterVisual.debug_cycle(self)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	_show_light = OmniLight3D.new()
	_show_light.position = Vector3(-0.6, 0.6, 0.2)
	_show_light.light_energy = 3.0
	_show_light.omni_range = 7.0
	_show_light.visible = false
	cam.add_child(_show_light)
	sfx = Sfx.new()
	add_child(sfx)

	hud = WorldHud.attach(self)
	if war == null:
		places._spawn_walkers()
	sky._build_rain()
	Look.fx(self)  # debug art-direction looks (--look=)
	started = Run.title_seen
	if started:
		Music.set_region(Music.place(Land.biome(hero_pos.x, hero_pos.z), hero_pos))
	else:
		Music.title(Music.place(Land.biome(hero_pos.x, hero_pos.z), hero_pos))
	if Run.resumed:
		Run.resumed = false
		Run.captions.append("Picked up where you left off.")

	terrain._update_chunks(true)
	# A saved spot can lie in a tree or a house (all chunks around it are built just above).
	if (bots == null or bots.golden == "") and _assettest == null and _shot_path == "" and war == null:
		mover.settle_position("load")
		Run.data.ow_x = hero_pos.x
		Run.data.ow_z = hero_pos.z
	mover.reset_motion()
	mover._update_camera(1.0)
	if _assettest != null:
		_assettest_setup()
	if _looktest != null:
		_looktest_setup()
	if Run.args_ask(["--cutscene="]):
		Run.cutscene().call(&"play_asked", self)  # --cutscene=<id>,...: a test or a preview; nothing without the argument
	# --jamsheed=now, or ?jamsheed=now in the page's address (asked here so his script loads only when wanted).
	if Run.args_ask(["--jamsheed=now"]) or (OS.has_feature("web") and str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('jamsheed') || ''", true)) == "now"):
		jam = (load("res://scripts/jamsheed.gd") as GDScript).call(&"forced", self)
	if _bot != "":
		print("LAND at=%d,%d combat=%d gold=%d hero=%s" % [hero_pos.x, hero_pos.z, Run.combat_level(), Run.data.gold, "primitive" if FighterVisual.is_placeholder(hero) else "rig"])


func _assettest_setup() -> void:
	var path := "res://assets/test/assettest.glb"
	print("ASSETTEST exists=%s" % ResourceLoader.exists(path))
	var model: Node3D = (load(path) as PackedScene).instantiate()
	var fwd := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	model.position = hero_pos - fwd * 2.2 + fwd.cross(Vector3.UP) * 1.6
	model.position.y = Land.walk_height(model.position.x, model.position.z)
	model.scale = Vector3.ONE * 1.5
	add_child(model)
	_assettest_anim = model.find_children("*", "AnimationPlayer")[0]
	var anims := _assettest_anim.get_animation_list()
	_assettest_anim.play(anims[0])
	if str(_assettest) != "":
		_assettest_anim.seek(float(_assettest), true)
		_assettest_anim.pause()
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D")[0]
	var mat: StandardMaterial3D = (model.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).get_active_material(0)
	var img: Image = mat.albedo_texture.get_image()
	print("ASSETTEST anims=%s loop=%s bones=%d tex=%s %dx%d fmt=%d mips=%s" % [anims, _assettest_anim.get_animation(anims[0]).loop_mode, sk.get_bone_count(), mat.albedo_texture.get_class(), img.get_width(), img.get_height(), img.get_format(), img.has_mipmaps()])
	get_tree().create_timer(4.0).timeout.connect(_assettest_report)


func _assettest_report() -> void:
	var vp := get_viewport()
	print("ASSETTEST renderer method=%s driver=%s setting=%s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	print("ASSETTEST adapter=%s vendor=%s driver_info=%s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(), OS.get_video_adapter_driver_info()])
	print("ASSETTEST window=%s visible_rect=%s scale3d=%s msaa=%s shadow_atlas=%s" % [DisplayServer.window_get_size(), vp.get_visible_rect().size, vp.scaling_3d_scale, vp.msaa_3d, vp.positional_shadow_atlas_size])
	print("ASSETTEST anim_pos=%.3f playing=%s" % [_assettest_anim.current_animation_position, _assettest_anim.is_playing()])


# ---- debug only: --looktest[=wide|close|skeleton|compare|swing|empty] [--looktest-seek=SECONDS] ----
# --looktest=rig|rig-check|rig-shots|rig-heads|rig-gear|rig18|rig-perf=N|ph-perf=N: RigVisual scenes in rig_looktest.gd
# (in a `tools/build.py --looktest` pack only: the release pack leaves the rig out).
# KayKit adventurer vs skeleton in the duel framing (duel.gd CAM_POS/CAM_LOOK, fov 55, 2.5 apart),
# a short dungeon wall with floor and a lit torch behind. Local frame as in a duel: the player at the
# origin facing -Z, the enemy 2.5 further along -Z facing +Z (offset sideways so the chunky knight does not hide it). `empty` builds only the camera (baseline).
const LT_DIR := "res://assets/kaykit/"
const LT_SWORD := "1H_Sword"
const LT_SHIELD := "Badge_Shield"


func _lt_aabb(root: Node3D, skip: Array = []) -> AABB:
	var box := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name in skip or mi.mesh == null:
			continue
		var b: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _lt_load(file: String, parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = (load(LT_DIR + file) as PackedScene).instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n


func _lt_actor(file: String, parent: Node3D, pos: Vector3, facing_z: float, keep: Array, clip: String) -> Node3D:
	# glTF fronts face +Z; the duel player faces -Z.
	var m := _lt_load(file, parent, pos, 0.0 if facing_z > 0.0 else PI)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D")[0]
	var weapons: Array = []
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var par := n.get_parent()
		if par is BoneAttachment3D:
			weapons.append("%s on %s" % [n.name, (par as BoneAttachment3D).bone_name])
			n.visible = n.name in keep
	for n in m.find_children("*", "MeshInstance3D", true, false):
		if _looktest_hide != "" and n.name in _looktest_hide.split(","):
			n.visible = false
	if _looktest_hide == "list":
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var mi2 := n as MeshInstance3D
			print("LOOKTEST mesh %s surfaces=%d mat0=%s visible=%s aabb=%s" % [n.name, mi2.mesh.get_surface_count(), mi2.get_active_material(0).resource_name, mi2.visible, mi2.mesh.get_aabb()])
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer")[0]
	var anim := ap.get_animation(clip)
	anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(clip)
	if _looktest_seek >= 0.0:
		ap.seek(_looktest_seek, true)
		ap.pause()
	var h := _lt_aabb(m, ["Knight_Cape"])
	var mats := {}
	var tris := 0
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mats[mi.get_active_material(i)] = true
		if mi.visible:
			for i in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_len(i) / 3 if mi.mesh.surface_get_array_index_len(i) == 0 else mi.mesh.surface_get_array_index_len(i) / 3
	print("LOOKTEST %s bones=%d skeleton=%s clips=%d clip=%s len=%.2f aabb_y=%.3f..%.3f size=%s materials=%d visible_tris=%d weapons=%s" % [file, sk.get_bone_count(), sk.name, ap.get_animation_list().size(), clip, anim.length, h.position.y, h.end.y, h.size, mats.size(), tris, weapons])
	return m


func _looktest_setup() -> void:
	var mode := str(_looktest)
	var root := Node3D.new()
	root.name = "LookTest"
	add_child(root)
	# A spot near the start with no world entity (chest, node, foe) close by.
	_collect_ents()
	var best := -1.0
	root.position = hero_pos + Vector3(0, 0, -10)
	for off in [Vector2(0, -10), Vector2(10, -6), Vector2(-10, -6), Vector2(6, 10), Vector2(-6, 10), Vector2(14, 0), Vector2(-14, 0), Vector2(0, -16), Vector2(12, -14), Vector2(-12, -14), Vector2(18, 8), Vector2(-18, 8)]:
		var c := hero_pos + Vector3(off.x, 0, off.y)
		var nearest := 1e9
		for e in ents:
			if e.has("pos"):
				nearest = minf(nearest, Vector2(e.pos.x - c.x, e.pos.z - c.z).length())
		if nearest > best:
			best = nearest
			root.position = c
	print("LOOKTEST site=%s nearest_entity=%.1f" % [root.position, best])
	root.position.y = Land.walk_height(root.position.x, root.position.z)
	hud.visible = false
	var cam2 := Camera3D.new()
	cam2.fov = 55.0
	cam2.far = 260.0
	root.add_child(cam2)
	var cpos := Vector3(0.55, 1.9, 4.4)
	var clook := Vector3(0.2, 1.8, -0.8)
	if mode == "close":
		cpos = Vector3(-2.3, 1.45, -1.8)
		clook = Vector3(-0.45, 1.25, -0.1)
	elif mode == "skeleton":
		cpos = Vector3(2.6, 1.6, -1.2)
		clook = Vector3(0.2, 1.2, -2.5)
	cam2.position = cpos
	cam2.look_at(root.to_global(clook))
	cam2.make_current()
	var hbox := _lt_aabb(hero)
	print("LOOKTEST code hero height=%.3f aabb_y=%.3f..%.3f width=%.3f" % [hbox.size.y, hbox.position.y, hbox.end.y, hbox.size.x])
	for n in hero.find_children("*", "MeshInstance3D", true, false):
		var mb: AABB = (hero.global_transform.affine_inverse() * (n as MeshInstance3D).global_transform) * (n as MeshInstance3D).mesh.get_aabb()
		if mb.position.y < -0.3:
			print("LOOKTEST hero mesh below ground: %s y=%.2f..%.2f size=%s" % [n.name, mb.position.y, mb.end.y, mb.size])
	if mode != "compare":
		hero.visible = false
	if mode.begins_with("proof"):
		# The Stage 3 proof's scenes (docs/CHAR_PROOF.md): `--looktest=proof-NAME --rig --look=a`, in a `tools/build.py --rig` pack.
		if not FighterVisual.proof() or not ResourceLoader.exists("res://scripts/rig_proof.gd"):
			push_warning("LOOKTEST proof: needs --rig --look=a and a pack built with tools/build.py --rig")
			return
		var pr: Node3D = load("res://scripts/rig_proof.gd").new()
		root.add_child(pr)
		pr.call("setup", mode, _looktest_seek)
		return
	if mode.begins_with("rig") or mode.begins_with("ph-perf"):
		# RigVisual (docs/RIG_PLAN.md R1): loaded only here, so a normal start never touches it.
		if not ResourceLoader.exists("res://scripts/rig_looktest.gd"):
			push_warning("LOOKTEST rig: not in this pack (build with tools/build.py --looktest)")
			return
		var lt: Node3D = load("res://scripts/rig_looktest.gd").new()
		root.add_child(lt)
		lt.call("setup", mode, _looktest_seek)
		get_tree().create_timer(6.0).timeout.connect(_looktest_report)
		return
	if mode != "empty":
		var knight := _lt_actor("knight.glb", root, Vector3(-0.45, 0, 0), -1.0, [LT_SWORD, LT_SHIELD, "Knight_Helmet", "Knight_Cape", "Knight_Body", "Knight_Head", "Knight_ArmLeft", "Knight_ArmRight", "Knight_LegLeft", "Knight_LegRight"], "1H_Melee_Attack_Slice_Diagonal" if mode == "swing" else "Idle")
		_lt_actor("skeleton_warrior.glb", root, Vector3(0.2, 0, -2.5), 1.0, ["Skeleton_Warrior_Helmet"], "1H_Melee_Attack_Slice_Horizontal" if mode == "swing" else "Idle_Combat")
		if mode == "compare":
			hero_pos = root.position + Vector3(-1.7, 0, 0)  # the mover keeps placing the hero at hero_pos
			hero_yaw = 0.0
			hero.visible = true
			knight.position = Vector3(-0.1, 0, 0)
		# Dungeon (4 x 4 grid pieces): floor tiles, a wall of five pieces with the doorway in the middle,
		# two pillars, a barrel, a lit torch on the floor with a warm light.
		var wz := -2.5 - 1.7
		for i in range(-2, 3):
			for z in [2.0, -2.0]:
				_lt_load("d_floor_tile_large.glb", root, Vector3(i * 4.0, -0.05, z))
			_lt_load("d_wall_doorway.glb" if i == 0 else "d_wall.glb", root, Vector3(i * 4.0, 0, wz))
		for x in [-2.0, 2.0]:
			_lt_load("d_pillar.glb", root, Vector3(x, 0, wz + 0.9))
		_lt_load("d_torch_lit.glb", root, Vector3(-1.4, 0.395, wz + 1.0))
		_lt_load("d_barrel_large.glb", root, Vector3(3.4, 0, wz + 1.0))
		var tl := OmniLight3D.new()
		tl.position = Vector3(-1.4, 1.4, wz + 1.2)
		tl.light_color = Color(1.0, 0.62, 0.28)
		tl.light_energy = 2.2
		tl.omni_range = 7.0
		root.add_child(tl)
	get_tree().create_timer(6.0).timeout.connect(_looktest_report)


func _looktest_report() -> void:
	print("LOOKTEST stats mode=%s draw_calls=%d objects=%d primitives=%d nodes=%d tex_mem=%d vid_mem=%d" % [str(_looktest),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))])


## Space out the old opening tips. The first goal is the only instruction on arrival.
var _village_advice := 0


func _advise() -> void:
	if hud._caption != "" or not Run.captions.is_empty() or hud.screen != "" or not near.is_empty() or get_meta("racing", false):
		return
	var distance := Vector2(hero_pos.x, hero_pos.z).distance_to(Land.VILLAGE)
	if _village_advice == 1 and distance > 14.0 and not Run.data.quests.is_empty():
		Run.captions.append("Chop, mine, fish and forage out in the land. Forge and cook in the village. Every skill grows as you use it.")
		_village_advice = 2
	elif _village_advice == 2 and distance > Land.VILLAGE_R:
		Run.captions.append("The tower stands north of Ballusbag. You will need to be far stronger before you climb it.")
		_village_advice = 0


func begin() -> void:
	if started:
		return
	started = true
	hud.forget_glyphs()  # the title's
	Run.title_seen = true
	Music.set_region(Music.place(Land.biome(hero_pos.x, hero_pos.z), hero_pos))
	if Run.data.quests.is_empty() and int(Run.data.bloodline) == 1:
		Run.cutscene().call(&"event", "new_game")  # the prologue's waking, once, for a new save
	if Run.test_start != "":
		Run.captions.append("Test save: %s, combat %d. Your own save is untouched." % [Run.test_script().call(&"title", Run.test_start), Run.combat_level()])
	if Run.test_start == "" and Run.total_level() <= Craft.SKILLS.size() + 2 and Run.data.quests.is_empty() and Vector2(hero_pos.x, hero_pos.z).distance_to(Land.VILLAGE) < Land.VILLAGE_R:
		var talk := "Tap TALK" if Look.touch() else Look.keyed("Press {E}")
		Run.captions.append("Follow the embers to Elder Maren by the hearth. %s to talk." % talk)
		_village_advice = 1
	Run.save()


## The title's War button.
func war_pick() -> void:
	war_next = true
	get_tree().reload_current_scene()


func place_name() -> String:
	return Land.BIOMES[_biome].name if _biome != "" else "Ballusbag"


## The luck of Jamsheed's roll, thrown before his script is loaded (jamsheed.gd `roll` asks the rest): the engine keeps a
## script for good once it is loaded, and his two are half a megabyte that most walks never need.
func _jam_due() -> bool:
	if Run.args_ask(["--jamsheed=always"]):
		return true
	if Run.args_ask(Music.QUIET_ARGS) and not Run.args_ask(["--jamsheed="]):
		return false
	if OS.has_feature("web") and str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('jamsheed') || ''", true)) == "always":
		return true
	var sp: Dictionary = Content.dict("foes", "roaming").jamsheed.spawn
	return Run.combat_level() >= int(sp.min_combat) and randf() < float(sp.chance)


func _collect_ents() -> void:
	ents = []
	if war != null:
		ents.append_array(_remote.values())
		return
	ents.append_array(_walkers)
	ents.append_array(halls)
	ents.append_array(_remote.values())
	for k in _chunks:
		ents.append_array(_chunks[k].ents)
	if build != null:
		ents.append_array(build.ents)
	if elflamps != null:
		ents.append_array(elflamps.ents)
	if survey != null:
		ents.append_array(survey.ents)
	if play != null:
		ents.append_array(play.ents)
	if clan != null:
		ents = ents.filter(clan.keep)
		ents.append_array(clan.ents)


func _process(delta: float) -> void:
	if hero == null:
		return
	Look.tick(self)  # debug art-direction looks (--look=); does nothing without the argument
	if war == null:
		remotes._publish(delta)
	if duel != null:
		if build != null:
			build.clear_fight(duel)
		if shots != null:
			shots.in_duel(duel)
		return
	if war == null:
		remotes._tick_remote(delta)
	hero_follow_quality()
	_t += delta
	sky._day = fmod(sky._day + delta / 480.0, 1.0)
	if bots != null:
		bots._take_shot_if_due()
	terrain._update_chunks()
	sky._apply_light(clampf(delta * 0.8, 0.0, 1.0))
	if war != null:
		war.frame(delta)
		mover._update_camera(delta)
		sky._tick_weather(delta)
		return
	# The Lantern House's button is made as the hero first walks free in Ballusbag, not for every scene on the land.
	if lantern == null and started and hud.visible and hud.screen == "" and Vector2(hero_pos.x, hero_pos.z).distance_to(Land.VILLAGE) < Land.VILLAGE_R:
		lantern = load("res://scripts/lantern_gate.gd").new(self)
		# Share the HUD canvas. As its sibling, the house stays interactive
		# when the HUD is hidden and the land is paused for a hand.
		hud.get_parent().add_child(lantern)
	if elflamps != null:
		elflamps.frame(delta)
		survey.frame(delta)
	elif started and terrain.east() and ResourceLoader.exists("res://scripts/elflamps.gd"):
		elflamps = load("res://scripts/elflamps.gd").new(self)
		survey = load("res://scripts/survey.gd").new(self)
	if not started or hud.screen != "" or _leaving:
		hero.set_walk(0.0)
		if bots != null:
			bots.golden_pose()
		mover._update_camera(delta)
		if hud.screen in ["bag", "shop"]:
			hud.show_gear(hero, cam, cam_yaw, _t)
		if raid != null and raid.online:
			raid.frame(delta)  # others do not wait for a page to be closed
		return
	mover._move_hero(delta)
	mover._update_camera(delta)
	if build != null:
		build.tick()
	if clan != null:
		clan.tick()
	if raid != null:
		raid.frame(delta)
	elif clan != null and clan.has() and Engine.get_process_frames() % 30 == 0 and (bots == null or Run.args_ask(["--feud"])) and terrain.east() and ResourceLoader.exists("res://scripts/feud.gd"):
		raid = (load("res://scripts/feud.gd") as GDScript).call(&"start", self)
	if shots != null:
		shots.tick(delta)
	elif Engine.get_process_frames() % 30 == 0 and terrain.east() and ResourceLoader.exists("res://scripts/overworld_shots.gd"):
		shots = (load("res://scripts/overworld_shots.gd") as GDScript).new(self)
	if play != null:
		play.frame(delta)
	elif Run.Quality.land() and ResourceLoader.exists("res://land/play.gd"):
		play = (load("res://land/play.gd") as GDScript).new(self)
	interaction._tick_gather(delta)
	interaction._check_surroundings(delta)
	if jam != null and duel == null:
		jam.tick(delta)
		if jam.get("state") == "gone":
			jam = null
	if loot != null:
		loot.tick(delta)
	if guide == null:
		guide = (load("res://scripts/overworld_guide.gd") as GDScript).new(self)
	# Not during a duel: the trail's route search every half second cost the fight frames (bosses check, 19 Dec).
	if duel == null:
		guide.tick(delta)
	if _village_advice != 0:
		_advise()
	if hints != null:
		hints.tick(delta)
	elif not Run.data.settings.get("hints_off", false) and (bots == null or Run.args_ask(["--hints"])):
		hints = (load("res://scripts/overworld_hints.gd") as GDScript).new(self)
	var b := Land.biome(hero_pos.x, hero_pos.z)
	if b != _biome:
		if loot != null:
			loot.clear(true)
		var arriving := _biome != "" or b != "village"
		_biome = b
		Run.tally("been", b)
		theme.name = place_name()
		if arriving:
			hud.announce(theme.name)
		Music.set_region(b)
		if jam == null and (raid == null or raid.feud != null and not raid.on()) and b in (Content.dict("foes", "roaming").jamsheed.spawn.regions as Array) and _jam_due():
			jam = (load("res://scripts/jamsheed.gd") as GDScript).call(&"roll", self, b)
	places._tick_walkers(delta)
	sky._tick_weather(delta)

	_booky_t += delta
	if _booky_t > 1.0:
		_booky_t = 0.0
		Music.here(b, hero_pos, sky._day)
		booky.refresh()
		if slips != null:
			if duel == null:
				slips.look()
		elif not Look.lean() and hud._scroll_here() and Run.Quality.land():  # the phone tier has no memory to spare for it
			slips = (load("res://scripts/scroll_slips.gd") as GDScript).new(self)
		if neil != null:
			if not neil.tick():
				neil = null
		elif (Time.get_unix_time_from_system() >= neil_rest.until or (neil_rest.rev != Quests.rev and Run.data.quests.has("neil_lump")) or neil_rest.at.distance_to(Vector2(hero_pos.x, hero_pos.z)) < neil_rest.near) and terrain.east() and ResourceLoader.exists("res://scripts/neil.gd"):
			neil = load("res://scripts/neil.gd").new(self)
	_save_t += delta
	if _save_t > 5.0:
		_save_t = 0.0
		Run.data.ow_x = _last_safe.x
		Run.data.ow_z = _last_safe.z
		Run.save()


func ground_y(p: Vector3) -> float:
	return walk_y(p.x, p.z)


## What stands near `at` and can hide a fighter, for the group fight's camera (duel_fit.gd `blocks`): the chunks'
## obstacles as [place, radius, height, and for a tree its trunk's radius]. An obstacle holds only its girth, so the rest is a guess: a thin one is a tree
## (its crown is some three times its trunk), a middling one a rock or a ruin's wall, a wide one a building.
func sight_blocks(at: Vector3) -> Array:
	var out: Array = []
	for k in _chunks:
		for o: Vector3 in _chunks[k].obstacles:
			if Vector2(o.x - at.x, o.y - at.z).length() < 18.0:
				var p := Vector3(o.x, walk_y(o.x, o.y), o.y)
				out.append([p, o.z * 3.2, 7.0, o.z] if o.z < 0.95 else [p, o.z, 2.2 if o.z < 2.0 else 8.0])
	return out


## The home building part, loaded on first use.
func builder() -> Variant:
	if build == null:
		build = (load("res://scripts/overworld_build.gd") as GDScript).new(self)
		build.load_saved()
	return build


## The clan's land and camp (overworld_clan.gd), loaded on first use.
func clans() -> Variant:
	if clan == null:
		clan = (load("res://scripts/overworld_clan.gd") as GDScript).new(self)
		clan.load_saved()
	return clan


## Land.walk_height, or the top of a built floor where that is higher.
func walk_y(x: float, z: float) -> float:
	var h := Land.walk_height(x, z)
	return h if build == null else maxf(h, float(build.floor_top(x, z)))


func in_zone() -> bool:
	return _biome == "ashlands"


func prompt() -> String:
	if war != null:
		return war.prompt()
	if raid != null and raid.prompt() != "":
		return raid.prompt()
	if build != null and build.active:
		return build.prompt()
	if clan != null and clan.planting:
		return clan.prompt()
	if elflamps != null and not elflamps.at.is_empty():
		return ""
	return interaction.prompt()


func interact() -> void:
	if war != null:
		war.interact()
		return
	if raid != null and raid.prompt() != "":
		raid.interact()
		return
	if build != null and build.active:
		build.place()
		return
	if clan != null and clan.planting:
		clan.plant()
		return
	interaction.interact()


func pvp_answer(action: String, card := {}) -> void:
	duels.pvp_answer(action, card)


## Lay a kill's loot (loot.gd drops) on the ground around `at`.
func lay_loot(at: Vector3, drops: Array) -> void:
	if loot == null:
		loot = (load("res://scripts/overworld_loot.gd") as GDScript).new(self)
	loot.drop(at, drops)


func duel_done(won: bool, d) -> void:
	duels.duel_done(won, d)


## The level changed: at Safe the figures let go of what Safe does not draw (FighterVisual.release_rig).
func hero_follow_quality() -> void:
	_hero_rev = FighterVisual.follow_quality(_hero_rev)
	# A quest reward can change the heir's model in mid-conversation.
	# Apply it after the last line so a new weapon cannot appear between speakers.
	if hud != null and hud.screen == "talk":
		return
	if _appearance_rev != Run.appearance_rev and is_instance_valid(hero):
		_appearance_rev = Run.appearance_rev
		if not FighterVisual.is_placeholder(hero):
			hero.configure(FighterVisual.hero_cfg())


func _exit_tree() -> void:
	if raid != null:
		raid.let_go()
		raid = null
	# Each RefCounted helper points back to the owner. Drop the owner’s
	# references while its shared meshes still have a live renderer.
	if clan != null:
		clan.harm = null
		clan.land = null
		clan.plans = null
		clan = null
	if build != null:
		build.wheel = null
		build = null


## The Tally Post's hunts and the marked foes (hunts.gd, in the east's pack; docs/HUNTS.md), or null until the pack is here.
func hunting() -> RefCounted:
	if hunts == null and terrain.east() and ResourceLoader.exists("res://scripts/hunts.gd"):
		hunts = (load("res://scripts/hunts.gd") as GDScript).new(self)
	return hunts


func tradesman() -> Node3D:
	if harry == null and terrain.east() and ResourceLoader.exists("res://scripts/harry.gd"):
		harry = (load("res://scripts/harry.gd") as GDScript).new(self)
	return harry


func refresh_hero() -> void:
	FighterVisual.redress(hero)
