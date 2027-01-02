class_name World
extends Node3D

const Look := preload("res://scripts/look.gd")  # art-direction looks (--look=a Cinderlight); off without the argument
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there
const SPEED := 4.6
const Kit := preload("res://scripts/overworld_kit.gd")
## The test robots are loaded where an argument asks for one, so a player's session never compiles them.
const WALL_BOT := "res://scripts/world_bot.gd"
## Longest single move test (units): about one 60 fps walking step (4.6 / 60), so a long
## frame moves the hero as that many short frames would. That is well under the thinnest
## blocked strip between walkable areas (0.5, on tier 2), so a long frame cannot carry the
## hero across a wall or stop them a whole long step short of one. At 60 fps it is one test.
const SUB_STEP := 0.08
## Spacing (units) at which room edges are sampled to lay the walls.
const WALL_RES := 0.05
## Game seconds pushed without moving before the safety net checks for a way out.
const STUCK_AFTER := 0.5
## Art Bible section 4, Tower column (G1). Ambient is the tier's flat colour (Tiers.THEMES amb).
const LIGHT_AMBIENT := 0.4
const LIGHT_FOG_DENSITY := 0.03
const LIGHT_MOON := 0.35
const LIGHT_MOON_OPEN := 0.6  # the Unsent Roost, which is open to the sky
const LIGHT_SHADOW_DISTANCE := 24.0
const LIGHT_TORCH_ENERGY := 2.8
const LIGHT_TORCH_RANGE := 7.0
const PROMPTS := {"chest": "OPEN", "smith": "TRADE", "brazier": "REST", "relic": "TAKE", "exit": "ASCEND", "entry": "DESCEND"}

var is_land := false
## The scene's effects (footsteps).
var sfx: Sfx
var gather_progress := -1.0
var gather_label := ""
var duel = null  # a Duel (duel.gd), untyped: Run.new_duel() (10 Dec, phone tier)
var _duel_ents: Array = []
var _pub_t := 0.0
var tier := 1
var theme: Dictionary
var rects: Array = []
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

var _bot := ""
var _shot_path := ""
var _shot_when := ""
var _t := 0.0
var _last_safe := Vector3.ZERO
var _leaving := false
var _stone: StandardMaterial3D
var _hall: GDScript  # draws the halls on the desktop tier (land/hall.gd); null: the plain shapes below
var _show_light: OmniLight3D
## Tower wall test bot (`--towerbot=walls`, see world_bot.gd); null in normal play.
var _wbot: RefCounted
var quest_run := false
var _stuck_t := 0.0
## Recent safe spots the hero walked through on this tier (oldest first), for unstuck().
var _trail: Array = []
## Where the hero stood when the current duel began (walkable), for putting them back after.
var _pre_duel := Vector3.ZERO
## Times the safety net or unstuck() moved the hero (the test bot reads it).
var unstuck_count := 0


func _ready() -> void:
	Run.ensure_loaded()
	Online.start()
	Run.data.in_tower = true
	var direct_duel := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay="):
			_bot = a.trim_prefix("--autoplay=")
			direct_duel = _bot != "tour"
			if _bot == "tour" and not Run.title_seen:
				Run.no_save = true
				Run.data = Run.defaults()
				Run.data.tutorial_done = true
				Run.title_seen = true
		elif a.begins_with("--floor=") and not Run.title_seen:
			Run.data.floor = int(a.trim_prefix("--floor="))
			Run.data.unlocked = maxi(int(Run.data.unlocked), int(Run.data.floor))
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			Run.no_save = true
		elif a.begins_with("--equip=") and not Run.title_seen:
			for id in a.trim_prefix("--equip=").split(","):
				Run.data.inventory.append(id)
				Run.equip(id)
				if Items.WEAPONS.has(id):
					Run.data.upgrades[id] = 2
		elif a.begins_with("--shot-when="):
			_shot_when = a.trim_prefix("--shot-when=")
		elif a.begins_with("--golden="):
			(load("res://scripts/overworld_bot.gd") as GDScript).call(&"golden_world", self, a.trim_prefix("--golden="))
		elif a.begins_with("--towerbot="):
			_wbot = (load(WALL_BOT) as GDScript).new(self, a.trim_prefix("--towerbot="))
		elif a.begins_with("--questbot=") and a.trim_prefix("--questbot=") == "save":
			# A save made inside the tower: report it (world_bot.gd, mode save) and stop.
			_wbot = (load(WALL_BOT) as GDScript).new(self, "save")
			direct_duel = false
		elif a.begins_with("--questbot=") and a.trim_prefix("--questbot=") == "act1":
			# The quest bot (world_bot.gd, mode act1) drives the tower with the tour bot's movement.
			_wbot = (load(WALL_BOT) as GDScript).new(self, "act1")
			direct_duel = false
			quest_run = true
	if quest_run:
		direct_duel = false
		_bot = "tour"
	if direct_duel or _shot_when in ["windup", "open", "result", "tutorial"]:
		get_tree().change_scene_to_file.call_deferred("res://scenes/duel.tscn")
		return
	if _shot_path != "" and _shot_when != "title":
		Run.title_seen = true
		Run.data.gold = 700
	Engine.time_scale = 4.0 if _bot == "tour" else 1.0
	AudioServer.set_bus_mute(0, not Run.data.sound)
	Run.apply_web_settings(get_viewport())

	tier = int(Run.data.floor)
	theme = Look.theme(Tiers.THEMES[tier], tier)
	rects = Tiers.rects(tier)
	if Look.lean():
		Kit.shed()
		# The land's gear nobody here wears, and the land's HUD shapes: this tier's own HUD makes what it draws.
		(load("res://scripts/rig_visual.gd") as GDScript).call(&"shed_idle")
		(load("res://scripts/ink_ui.gd") as GDScript).call(&"release", "")
	_build_env()
	_build_geometry()
	var built := get_children()
	_spawn_entities()

	hero = FighterVisual.make_hero()
	FighterVisual.add_hero(self, hero)
	_hero_rev = Run.quality_rev
	_appearance_rev = Run.appearance_rev
	FighterVisual.debug_cycle(self)
	if Run.spawn is Vector3:
		hero_pos = _settle(Run.spawn)
	elif Run.spawn == "exit":
		hero_pos = Tiers.EXIT + Vector3(0, 0, 4.0)
		hero_yaw = PI
		cam_yaw = PI
	else:
		hero_pos = Tiers.ENTRANCE
	if _shot_path != "" and _shot_when == "world":
		hero_pos = Vector3(0, 0, -4.0)
	_last_safe = hero_pos
	hero.position = hero_pos
	hero.rotation.y = hero_yaw

	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0, 2.6, 0.6)
	lantern.light_color = Color(1.0, 0.92, 0.8)
	lantern.light_energy = 1.3
	lantern.omni_range = 7.0
	Look.coal(lantern)
	hero.add_child(lantern)

	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	Look.indoors(self, cam, get_meta("look_env") if has_meta("look_env") else null, theme.special == "open", theme.special in ["forge", "throne"])

	if _hall:
		for n in built:
			if n is MeshInstance3D and (n as MeshInstance3D).mesh is BoxMesh:
				continue  # the floor's slab
			Kit.dress().thin_near(n)
	_show_light = OmniLight3D.new()
	_show_light.position = Vector3(-0.6, 0.6, 0.2)
	_show_light.light_color = Color(1.0, 0.95, 0.88)
	_show_light.light_energy = 3.0
	_show_light.omni_range = 7.0
	_show_light.visible = false
	cam.add_child(_show_light)
	sfx = Sfx.new()
	add_child(sfx)

	hud = WorldHud.attach(self)
	hud.forget_glyphs(true)  # the land's, as overworld.gd does with the title's
	started = Run.title_seen
	if started:
		Music.set_region("tower")
	else:
		Music.title("tower")
	_update_camera(1.0)
	if _bot == "tour":
		print("WORLD tier=%d loop=%d bloodline=%d combat=%d gold=%d hero=%s" % [tier, Run.data.loop, Run.data.bloodline, Run.combat_level(), Run.data.gold, "primitive" if FighterVisual.is_placeholder(hero) else "rig"])
		if int(Run.data.loop) >= 1:
			print("TOUR DONE")
			get_tree().quit()


func place_name() -> String:
	return theme.name


func begin() -> void:
	if started:
		return
	started = true
	Run.title_seen = true
	Music.set_region("tower")
	Run.captions.append(Story.inscription(tier, int(Run.data.bloodline)))
	Story.read_inscription(tier, int(Run.data.bloodline))
	Run.save()


func _build_env() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = theme.sky_top
	sky_mat.sky_horizon_color = theme.sky_low
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.03)
	sky_mat.ground_horizon_color = (theme.sky_low as Color).darkened(0.3)
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	Run.quality_tune_sky(sky)
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = theme.amb
	env.ambient_light_energy = LIGHT_AMBIENT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not OS.has_feature("web")
	env.fog_enabled = true
	env.fog_light_color = theme.fog
	env.fog_density = LIGHT_FOG_DENSITY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if Look.on():
		set_meta("look_env", env)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, 140, 0)
	moon.light_color = Color(0.7, 0.78, 1.0)
	moon.light_energy = LIGHT_MOON if theme.special != "open" else LIGHT_MOON_OPEN
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = LIGHT_SHADOW_DISTANCE
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	Run.quality_tune_light(moon)
	add_child(moon)


func _mesh(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	(parent if parent else self).add_child(mi)
	return mi


func _glow_mat(c: Color, energy := 3.0) -> StandardMaterial3D:
	c = Look.glow(c)
	return Mats.std({"albedo_color": c, "emission_enabled": true, "emission": c, "emission_energy_multiplier": energy})


const COLUMNS := [Vector3(-5, 0, -4), Vector3(5, 0, -4), Vector3(-5, 0, 4), Vector3(5, 0, 4),
	Vector3(-7, 0, -33), Vector3(7, 0, -33), Vector3(-7, 0, -43), Vector3(7, 0, -43)]
## One MultiMeshInstance3D drawing `mesh` at each of `at` (lane O1: the columns, one batch per room).
func _batch(mesh: Mesh, at: Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi


## Torches: a MeshInstance3D each for the post and the orb (one mesh of each shared by all), and a light each. Not
## batched (lane O1): one batch spanning the tower lit the posts differently (a few levels darker in the tower-hall
## golden shot; most likely the renderer's limit of 8 lights per object against the tower's 11), and the orbs are
## 4,000 triangles each, best culled one by one.
func _torches(spots: Array) -> void:
	var post := MeshKit.lathe([[0.12, 0.0], [0.05, 0.1], [0.045, 1.9], [0.16, 2.0], [0.2, 2.15]], 8)
	var orb := SphereMesh.new()
	orb.radius = 0.14
	orb.height = 0.28
	var glow := _glow_mat(theme.light)
	for p: Vector3 in spots:
		if _hall:
			_hall.lamp(self, p)
			_torch_light(p)
			continue
		_mesh(post, p, _stone)
		_mesh(orb, p + Vector3(0, 2.25, 0), glow)
		_torch_light(p)


func _torch_light(pos: Vector3, energy := LIGHT_TORCH_ENERGY, rng := LIGHT_TORCH_RANGE) -> void:
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 2.5, 0)
	l.light_color = theme.light
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)


func _build_geometry() -> void:
	_stone = Mats.std({"albedo_color": theme.stone, "roughness": 0.92})
	var floor_mat := Mats.std({"albedo_color": (theme.stone as Color).lightened(0.08), "roughness": 0.85})
	var wall_h: float = theme.wall
	if Kit.dressed():
		_hall = load("res://land/hall.gd")
		floor_mat = Kit.mat("hall_gap", Color("#1B1D2E"))
	var wall_xf: Array = []
	for i in rects.size():
		var r: Rect2 = rects[i]
		var slab := BoxMesh.new()
		slab.size = Vector3(r.size.x, 0.5, r.size.y)
		_mesh(slab, Vector3(r.get_center().x, (-0.27 if _hall else -0.25) - i * 0.003, r.get_center().y), floor_mat)

	var spans: Array = []
	var layout := _wall_layout(spans)
	if _hall:
		_hall.build(self, spans)
		layout.clear()
	for piece in layout:
		var fp: Rect2 = piece
		var c := fp.get_center()
		wall_xf.append(Transform3D(Basis.from_scale(Vector3(fp.size.x, 1, fp.size.y)), Vector3(c.x, wall_h * 0.5, c.y)))
	var wall := BoxMesh.new()
	wall.size = Vector3(1.0, wall_h, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = wall
	mm.instance_count = wall_xf.size()
	for i in wall_xf.size():
		mm.set_instance_transform(i, wall_xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _stone
	add_child(mmi)

	var m := Tiers.mirror(tier)

	if theme.special != "open" and not _hall:
		var col := MeshKit.lathe([[0.55, 0.0], [0.5, 0.25], [0.36, 0.4], [0.33, wall_h - 0.5], [0.5, wall_h - 0.2], [0.55, wall_h]], 10)
		# Two batches, the hall's four and the far room's four, so each is still culled with its room.
		_batch(col, COLUMNS.slice(0, 4), _stone)
		_batch(col, COLUMNS.slice(4), _stone)
	_torches([Vector3(-6, 0, 0), Vector3(6, 0, -3), Vector3(-4.5, 0, -21.5), Vector3(4.5, 0, -14.5), Vector3(-8, 0, -38), Vector3(8, 0, -38), Vector3(-15 * m, 0, -15)])
	match theme.special:
		"water":
			var water := Mats.std({"albedo_color": Color(0.1, 0.4, 0.42, 0.45), "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "metallic": 0.6, "roughness": 0.08})
			for r2 in [rects[2], rects[8]]:
				var pm := PlaneMesh.new()
				pm.size = (r2 as Rect2).size
				_mesh(pm, Vector3(r2.get_center().x, 0.06, r2.get_center().y), water)
		"forge":
			var lava := _glow_mat(Color(1.0, 0.35, 0.05), 2.5)
			for z in [-10.0, -27.0]:
				for sx in [-1.0, 1.0]:
					var strip := BoxMesh.new()
					strip.size = Vector3(0.35, 0.06, 8.0)
					_mesh(strip, Vector3(1.6 * sx, 0.02, z), lava)
			var anvil := BoxMesh.new()
			anvil.size = Vector3(1.4, 0.9, 0.7)
			_mesh(anvil, Vector3(14 * m, 0.45, -21.5), _stone)
		"throne" when not _hall:
			var seat := BoxMesh.new()
			seat.size = Vector3(2.6, 1.0, 1.6)
			_mesh(seat, Vector3(6.5, 0.5, -43.5), _stone)
			var back := BoxMesh.new()
			back.size = Vector3(2.6, 5.0, 0.5)
			_mesh(back, Vector3(6.5, 2.5, -44.4), _stone)
			var pyre := SphereMesh.new()
			pyre.radius = 1.1
			pyre.height = 2.6
			_mesh(pyre, Vector3(-6.5, 1.0, -43.5), _glow_mat(Color(1.0, 0.45, 0.1), 4.0))
			var fl := OmniLight3D.new()
			fl.position = Vector3(-6.5, 3.0, -43)
			fl.light_color = Color(1.0, 0.5, 0.15)
			fl.light_energy = 5.0
			fl.omni_range = 16.0
			add_child(fl)


## Point on edge `edge` (0 top, 1 bottom, 2 left, 3 right) of r, `along` from its start,
## moved `out` along the edge's outward normal.
func _edge_point(r: Rect2, edge: int, along: float, out: float) -> Vector2:
	match edge:
		0: return Vector2(r.position.x + along, r.position.y - out)
		1: return Vector2(r.position.x + along, r.end.y + out)
		2: return Vector2(r.position.x - out, r.position.y + along)
	return Vector2(r.end.x + out, r.position.y + along)


## Footprints (x, z) of the wall pieces: along every room edge, a wall covers exactly the
## stretches the hero cannot walk across (sampled every WALL_RES), so what is drawn is what
## blocks; it stands outside the edge, up to 0.7 thick, thinner where another room is near.
func _wall_layout(spans := []) -> Array:
	var out: Array = []
	for r: Rect2 in rects:
		for edge in 4:
			var length := r.size.x if edge < 2 else r.size.y
			var n := int(ceil(length / WALL_RES))
			var h := length / n
			var run := -1
			for k in n + 1:
				var p := _edge_point(r, edge, (k + 0.5) * h, -0.01) if k < n else Vector2.ZERO
				var closed := k < n and not _walkable(Vector3(p.x, 0, p.y))
				if closed and run < 0:
					run = k
				elif not closed and run >= 0:
					out.append(_wall_piece(r, edge, run * h, k * h))
					spans.append([r, edge, run * h, k * h])
					run = -1
	return out


func _wall_piece(r: Rect2, edge: int, a0: float, a1: float) -> Rect2:
	var thick := 0.7
	for i in range(1, 8):
		var s := i * 0.1
		for a in [a0 + 0.02, (a0 + a1) * 0.5, a1 - 0.02]:
			if _inside(_edge_point(r, edge, a, s)):
				thick = minf(thick, maxf(s - 0.05, 0.05))
	var p0 := _edge_point(r, edge, a0, 0.0)
	var p1 := _edge_point(r, edge, a1, thick)
	return Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs())


func _gate(pos: Vector3, sealed: bool) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	add_child(g)
	if _hall:
		_hall.gate(self, g)
	else:
		var post := BoxMesh.new()
		post.size = Vector3(0.7, 4.2, 0.7)
		_mesh(post, Vector3(-1.7, 2.1, 0), _stone, g)
		_mesh(post, Vector3(1.7, 2.1, 0), _stone, g)
		var lintel := BoxMesh.new()
		lintel.size = Vector3(4.6, 0.7, 0.9)
		_mesh(lintel, Vector3(0, 4.3, 0), _stone, g)
	var veil := Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"albedo_color": Color(1.0, 0.15, 0.1, 0.55) if sealed else Color(1.0, 0.85, 0.5, 0.3), "cull_mode": BaseMaterial3D.CULL_DISABLED})
	var q := QuadMesh.new()
	q.size = Vector2(2.7, 3.9)
	_mesh(q, Vector3(0, 1.95, 0), veil, g)
	return g


func _spawn_entities() -> void:
	var gold := Mats.std({"albedo_color": Look.tint(Color(0.9, 0.7, 0.3), "prop"), "metallic": 0.9, "roughness": 0.3})
	var wood := Mats.std({"albedo_color": Look.tint(Color(0.3, 0.19, 0.1), "bark")})
	for src in Tiers.entities(tier):
		var e: Dictionary = src.duplicate()
		var node: Node3D = null
		match e.type:
			"foe":
				if Run.is_slain(e.id):
					continue
				var def := EnemyDef.make_encounter(e.kind, tier, int(Run.data.loop))
				var v := FighterVisual.add_foe(self, FighterVisual.tower_key(e.kind, tier), def.look)
				v.rotation.y = PI
				node = v
				e.label = def.display_name
				e.height = 2.1 * float(def.look.scale)
			"smith":
				var s := FighterVisual.add_foe(self, "npc_smith", {"style": "knight", "scale": 1.0, "body": Color(0.45, 0.32, 0.2), "accent": Color(0.9, 0.7, 0.3)})
				s.rotation.y = PI * 0.5 * Tiers.mirror(tier)
				node = s
				e.label = "The Smith"
				e.height = 2.3
			"brazier":
				node = Node3D.new()
				add_child(node)
				if not _hall or not _hall.thing(self, "brazier", node):
					_mesh(MeshKit.lathe([[0.35, 0.0], [0.12, 0.15], [0.1, 0.8], [0.45, 1.0], [0.5, 1.15], [0.0, 1.05]], 12), Vector3.ZERO, _stone, node)
					var fire := SphereMesh.new()
					fire.radius = 0.3
					fire.height = 0.7
					_mesh(fire, Vector3(0, 1.35, 0), _glow_mat(Color(1.0, 0.6, 0.2), 4.0), node)
				var l := OmniLight3D.new()
				l.position = Vector3(0, 1.8, 0)
				l.light_color = Color(1.0, 0.6, 0.25)
				l.light_energy = 2.5
				l.omni_range = 8.0
				node.add_child(l)
				e.label = "Brazier"
				e.height = 2.0
			"chest":
				if Run.data.opened.has(e.id):
					continue
				node = Node3D.new()
				add_child(node)
				if not _hall or not _hall.thing(self, "chest", node):
					var box := BoxMesh.new()
					box.size = Vector3(1.1, 0.6, 0.7)
					_mesh(box, Vector3(0, 0.3, 0), wood, node)
					_mesh(MeshKit.lathe([[0.0, -0.56], [0.36, -0.55], [0.36, 0.55], [0.0, 0.56]], 10), Vector3(0, 0.6, 0), wood, node, Vector3(0, 0, 90))
					var band := BoxMesh.new()
					band.size = Vector3(0.12, 0.98, 0.76)
					_mesh(band, Vector3(0, 0.48, 0), gold, node)
				e.label = "Chest"
				e.height = 1.4
			"relic":
				if Run.data.relics.has(float(tier)) or Run.data.relics.has(tier):
					continue
				node = Node3D.new()
				add_child(node)
				if not _hall or not _hall.thing(self, "relic", node):
					_mesh(MeshKit.lathe([[0.0, -0.3], [0.18, 0.0], [0.0, 0.3]], 4), Vector3(0, 1.2, 0), _glow_mat(Color(0.7, 0.9, 1.0), 3.0), node)
					_mesh(MeshKit.lathe([[0.4, 0.0], [0.3, 0.1], [0.25, 0.7], [0.32, 0.8]], 8), Vector3.ZERO, _stone, node)
				var rl := OmniLight3D.new()
				rl.position = Vector3(0, 1.4, 0)
				rl.light_color = Look.glow(Color(0.6, 0.85, 1.0))
				rl.light_energy = 1.6
				rl.omni_range = 6.0
				node.add_child(rl)
				e.label = "Relic"
				e.height = 2.0
			"exit":
				node = _gate(e.pos + Vector3(0, 0, -0.7), _top() <= tier)
				e.label = "Gate to " + (Tiers.THEMES[tier + 1].name if tier < Run.FLOORS else "the summit")
				e.height = 3.0
				if tier >= Run.FLOORS:
					node.queue_free()
					continue
			"entry":
				node = _gate(e.pos + Vector3(0, 0, 0.2), false)
				e.label = "Gate to " + (Tiers.THEMES[tier - 1].name if tier > 1 else "the land outside")
				e.height = 3.0
		if e.type != "exit" and e.type != "entry":
			node.position = e.pos
		e.node = node
		ents.append(e)
	if tier < Run.FLOORS and ResourceLoader.has_cached("res://scripts/mj_figure.gd"):  # the next floor's clothes
		(load("res://scripts/mj_figure.gd") as GDScript).call(&"ahead", self, ["lesser", "elite", "guardian"].map(func(k: String) -> Dictionary: return {"type": "foe", "wild": FighterVisual.tower_key(k, tier + 1), "pos": Vector3(0, 0, -99)}))


func _inside(p: Vector2) -> bool:
	for r in rects:
		if (r as Rect2).has_point(p):
			return true
	return false


func _walkable(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	var count := 0
	for r in rects:
		if (r as Rect2).grow(-0.45).has_point(q):
			return true
		if (r as Rect2).has_point(q):
			count += 1
	if count < 2:
		return false
	return true


## The level changed: at Safe the figures let go of what Safe does not draw (FighterVisual.release_rig).
func _hero_follow_quality() -> void:
	_hero_rev = FighterVisual.follow_quality(_hero_rev)
	if _appearance_rev != Run.appearance_rev and is_instance_valid(hero):
		_appearance_rev = Run.appearance_rev
		if not FighterVisual.is_placeholder(hero):
			hero.configure(FighterVisual.hero_cfg())


func _process(delta: float) -> void:
	if hero == null:
		return
	_hero_follow_quality()
	if _wbot != null:
		_wbot.tick(delta)
	_pub_t -= delta
	if _pub_t <= 0.0:
		_pub_t = 3.0
		Online.publish_state({"cl": Run.combat_level(), "w": Run.data.pvp_w, "l": Run.data.pvp_l, "tw": true})
	if duel != null:
		return
	_t += delta
	_take_shot_if_due()
	if not started or hud.screen != "" or _leaving:
		hero.set_walk(0.0)

		_update_camera(delta)
		if hud.screen in ["bag", "shop"]:
			hud.show_gear(hero, cam, cam_yaw, _t)
		return
	var input := WorldHud.move_keys(stick)
	var dir := Vector3.ZERO
	if _bot == "tour":
		dir = _bot_dir()
	elif input.length() > 0.12:
		input = input.limit_length(1.0)
		var f := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var r := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		dir = r * input.x - f * input.y
	var amount := minf(dir.length(), 1.0)
	var was := hero_pos
	if amount > 0.05:
		_move_hero(dir, delta)
		hero_yaw = lerp_angle(hero_yaw, atan2(-dir.x, -dir.z), minf(delta * 10.0, 1.0))
		look_cool -= delta
		if look_cool <= 0.0:
			cam_yaw = World.cam_follow(cam_yaw, hero_yaw, delta)
	_guard(delta, amount > 0.05, was)
	var walked := Vector2(hero_pos.x - was.x, hero_pos.z - was.z).length()
	if sfx.stride(walked, walked / maxf(delta, 0.001)):
		sfx.step("stone", walked / maxf(delta, 0.001))
	hero.set_walk(amount)
	hero.position = hero_pos
	hero.rotation.y = hero_yaw
	_update_camera(delta)
	_check_surroundings()


## The camera eases round behind the hero as it moves, but not while the hero runs back towards it (17 Dec 2026): with S
## the camera swung round after the hero, which turned what S means with it, so the hero ran in circles seen side on and
## the view spun (the owner's "running sideways"). Full follow up to FOLLOW_FULL degrees between the view and the heading,
## none from FOLLOW_NONE, eased between; turning with A or D (90 degrees) still steers the view.
const FOLLOW_FULL := 100.0
const FOLLOW_NONE := 140.0
static func cam_follow(cam: float, hero: float, delta: float) -> float:
	var off := rad_to_deg(absf(angle_difference(cam, hero)))
	var k := 1.0 - smoothstep(FOLLOW_FULL, FOLLOW_NONE, off)
	return lerp_angle(cam, hero, minf(delta * 1.1 * k, 1.0))


## One frame of walking: each axis separately (so the hero slides along a wall), in
## sub-steps of at most SUB_STEP so a long frame behaves like several short ones.
func _move_hero(dir: Vector3, delta: float, speed := SPEED) -> void:
	var step := dir.limit_length(1.0) * speed * delta
	var n := maxi(1, int(ceil(step.length() / SUB_STEP)))
	var part := step / n
	for i in n:
		if _walkable(hero_pos + Vector3(part.x, 0, 0)):
			hero_pos.x += part.x
		if _walkable(hero_pos + Vector3(0, 0, part.z)):
			hero_pos.z += part.z


## The nearest walkable point to p (p itself if it is walkable), searched outward in rings
## up to 3 units; failing that the last safe spot, failing that p.
func _settle(p: Vector3) -> Vector3:
	p.y = 0.0
	if _walkable(p):
		return p
	var r := 0.1
	while r <= 3.0:
		for k in 32:
			var q := p + Vector3(sin(TAU * k / 32.0), 0, cos(TAU * k / 32.0)) * r
			if _walkable(q):
				return q
		r += 0.1
	return _last_safe if _walkable(_last_safe) else p


## Where to put a hero who stood at `from` (walkable) and was moved to `to` (a duel's stand
## point): the last walkable point on the straight line from `from` toward `to`, so they
## never end up across a wall or in another room. Only if `from` is not walkable, the
## nearest walkable point to `to`.
func _settle_from(from: Vector3, to: Vector3) -> Vector3:
	from.y = 0.0
	to.y = 0.0
	if not _walkable(from):
		return _settle(to)
	var n := int(ceil(from.distance_to(to) / 0.05))
	var last := from
	for i in range(1, n + 1):
		var q := from.lerp(to, float(i) / n)
		if not _walkable(q):
			break
		last = q
	return last


func _can_move() -> bool:
	for k in 8:
		var d := Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0)) * 0.1
		if _walkable(hero_pos + Vector3(d.x, 0, 0)) or _walkable(hero_pos + Vector3(0, 0, d.z)):
			return true
	return false


## Safety net, every walking frame: a hero standing in blocked space is moved to the nearest
## free spot at once; one pushed for STUCK_AFTER seconds without moving, with no direction
## open, is walked back along the trail. Neither can pass a sealed gate or an unbeaten
## guardian: the gate only opens by interaction, and the trail holds only places already
## walked, away from foes. Not reached during a duel (_process returns before this).
func _guard(delta: float, pushed: bool, was: Vector3) -> void:
	if not _walkable(hero_pos):
		_free("inside")
		return
	if not pushed or hero_pos.distance_squared_to(was) > 1e-8:
		_stuck_t = 0.0
		return
	_stuck_t += delta
	if _stuck_t >= STUCK_AFTER:
		_stuck_t = 0.0
		if not _can_move():
			_free("boxed")


func _trail_back(from: Vector3) -> Vector3:
	for i in range(_trail.size() - 1, -1, -1):
		var p: Vector3 = _trail[i]
		if p.distance_to(from) >= 1.0 and _walkable(p):
			return p
	if _last_safe.distance_to(from) >= 1.0 and _walkable(_last_safe):
		return _last_safe
	return from


func _free(why: String) -> bool:
	var from := hero_pos
	var to := _settle(from)
	if to.distance_to(from) < 0.001:
		to = _trail_back(from)
	if to.distance_to(from) < 0.001:
		return false
	hero_pos = to
	hero.position = to
	_stuck_t = 0.0
	unstuck_count += 1
	print("UNSTUCK tier=%d from=(%.2f,%.2f) to=(%.2f,%.2f) why=%s" % [tier, from.x, from.z, to.x, to.z, why])
	return true


## Manual way out, for a HUD button: frees a hero in blocked space to the nearest free spot,
## otherwise returns them to the latest safe spot on this tier at least 1 unit back along
## where they walked (never further: with no such spot they stay put). Returns whether the
## hero moved. Refuses (false, nothing moves) before the tier has started, during a duel or
## when a foe is close enough to start one, while a screen is open, or while leaving.
func unstuck() -> bool:
	if hero == null or not started or duel != null or _leaving or (hud != null and hud.screen != ""):
		return false
	for e in ents:
		if e.type == "foe" and (e.pos as Vector3).distance_to(hero_pos) < 2.6:
			return false
	return _free("manual")


## How far from the hero along `back` (a level direction) the camera can stand, up to `far`: short of the first wall, with
## room for the lens, and in front of a column.
func _clear_back(back: Vector3, far: float) -> float:
	if theme.special == "open":
		return far
	var side := Vector2(back.z, -back.x) * 0.25
	var at := Vector2(hero_pos.x, hero_pos.z)
	var dir := Vector2(back.x, back.z)
	var d := 0.0
	while d < far:
		var p := at + dir * (d + 0.35)
		if not (_inside(p) and _inside(p + side) and _inside(p - side)):
			break
		d += 0.1
	d = minf(d, far)
	for c: Vector3 in COLUMNS:
		var to := Vector2(c.x, c.z) - at
		var along := to.dot(dir)
		if along > 0.0 and absf(to.cross(dir)) < 0.6:
			d = minf(d, maxf(along - 0.8, 0.0))
	return maxf(d, 0.15)


const CAM_LEAST := 2.9
func _update_camera(delta: float) -> void:
	var yaw := cam_yaw + (PI + 0.55 + sin(_t * 0.25) * 0.35 if not started else 0.0)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var showcase: bool = hud != null and hud.screen in ["bag", "shop"]

	var far := 3.3 if showcase else 5.2
	var d := _clear_back(back, far)
	if _hall and not showcase:
		# A drawn hall thins out round the lens (overworld_dress.gd look_through): with the hero's back to a wall the camera
		# keeps CAM_LEAST and looks into the room through it.
		Kit.dress().look_through(d < CAM_LEAST)
		d = maxf(d, CAM_LEAST)
	# In the plain halls it stays in the room then: it rises and looks down past them.
	var near := 1.0 - smoothstep(0.9, 2.0, d)
	cam.position = cam.position.lerp(hero_pos + back * d + Vector3(0, lerpf(1.35 if showcase else 1.7 + d * 0.24, 3.4, near), 0), clampf(delta * 8.0, 0.0, 1.0))
	# On its way there it may not cut through a wall either.
	var off := Vector3(cam.position.x - hero_pos.x, 0, cam.position.z - hero_pos.z)
	var reach := off.length()
	if reach > 0.01:
		off *= minf(1.0, maxf(_clear_back(off / reach, reach), CAM_LEAST if _hall and not showcase else 0.0) / reach)
	cam.position = Vector3(hero_pos.x + off.x, cam.position.y, hero_pos.z + off.z)
	cam.look_at(hero_pos + Vector3(0, 1.15 if showcase else 1.5, 0) - back * near * 0.7)

	cam.h_offset = lerpf(cam.h_offset, 1.45 if showcase else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_show_light.visible = showcase


func _check_surroundings() -> void:
	near = {}
	var best := 2.4
	var foe_close := false
	for e in ents:
		var d: float = (e.pos as Vector3).distance_to(hero_pos)
		if e.type == "foe":
			if d < 14.0:
				var to: Vector3 = hero_pos - e.pos
				(e.node as Node3D).rotation.y = atan2(-to.x, -to.z)
			if d < 6.0:
				foe_close = true
			if d < 2.6:
				_start_duel(e)
				return
		elif d < best:
			best = d
			near = e
	if not foe_close and _walkable(hero_pos):
		_last_safe = hero_pos
		if _trail.is_empty() or (_trail[-1] as Vector3).distance_to(hero_pos) >= 2.0:
			_trail.append(hero_pos)
			if _trail.size() > 8:
				_trail.pop_front()


## The columns, for the group fight's camera (duel_fit.gd `blocks`): [place, radius, height].
func sight_blocks(_at: Vector3) -> Array:
	if theme.special == "open":
		return []
	return COLUMNS.map(func(c: Vector3) -> Array: return [c, 0.6, float(theme.wall)])


func ground_y(_p: Vector3) -> float:
	return 0.0


func _start_duel(e: Dictionary) -> void:
	if duel != null:
		return
	stick = Vector2.ZERO
	hero.set_walk(0.0)
	var group: Array = [e]
	for o in ents:
		if o.type == "foe" and o != e and group.size() < 3 and (o.pos as Vector3).distance_to(e.pos) < 8.0:
			group.append(o)
	var foes: Array = []
	for g in group:
		foes.append({"node": g.node, "def": EnemyDef.make_encounter(g.kind, tier, int(Run.data.loop)), "enc": {"id": g.id, "kind": g.kind},
			"role": _pack_role(g.id) if group.size() > 1 else ""})
	_duel_ents = group
	_pre_duel = hero_pos
	Run.spawn = _last_safe
	duel = Run.new_duel()
	duel.host = self
	duel.player = hero
	duel.foes = foes
	hud.visible = false
	hud.forget_glyphs(true)
	add_child(duel)


## The part a tower foe plays when it fights in a pack (groups.json `parties.tower`); "" for the plain striker.
func _pack_role(id: String) -> String:
	for row in (Content.dict("groups", "parties").tower as Array):
		if int(row.tier) == tier:
			return str(row.roles.get(id.trim_prefix("t%d_" % tier), ""))
	return ""


func duel_done(won: bool, d) -> void:
	duel = null
	Engine.time_scale = 4.0 if _bot == "tour" else 1.0
	var guardian_fell := false
	for rec in d.slain:
		if rec.enc.get("kind", "") == "guardian":
			guardian_fell = true
	if not won:
		_leaving = true
		get_tree().change_scene_to_file.call_deferred("res://scenes/overworld.tscn")
		return
	if guardian_fell:
		_leaving = true
		Run.spawn = _settle_from(_pre_duel, hero.global_position) if not d.reward.get("cleared", false) else "entrance"
		get_tree().reload_current_scene.call_deferred()
		return
	hud.visible = true
	cam.make_current()
	for rec in d.slain:
		for e in _duel_ents:
			if e.node == rec.node:
				(e.node as Node).queue_free()
				ents.erase(e)
	_duel_ents = []
	hero.play(&"idle")
	hero_pos = _settle_from(_pre_duel, hero.global_position)
	hero.position = hero_pos
	hero.rotation = Vector3(0, hero_yaw, 0)
	_last_safe = hero_pos
	# The last stair's guards drink a clumsy hero dry: whoever gets by them short of two flasks finds the rest waiting.
	if tier == Run.FLOORS and int(Run.data.potions) < 2:
		Run.data.potions = 2
		Run.tale.append("Flasks stand on the last step, tied with hearth twine. You go on with two. Nobody waited to be thanked.")
	Run.save()


## The highest stair open to the hero; the test robots climb without the story.
func _top() -> int:
	return Quests.top_stair() if _bot == "" else int(Run.data.unlocked)


func prompt() -> String:
	if near.is_empty():
		return ""
	if near.type == "exit" and _top() <= tier:
		return "SEALED"
	if near.type == "entry" and tier == 1:
		return "LEAVE"
	return PROMPTS.get(near.type, "")


func interact() -> void:
	if near.is_empty() or _leaving:
		return
	var e := near
	match e.type:
		"chest":
			Run.data.opened.append(e.id)
			Run.data.gold += int(e.gold)
			Sfx.ui("coin")
			var msg := "The chest holds %d garlic" % e.gold
			var item: String = e.get("item", "")
			if item != "" and not Run.data.inventory.has(item):
				Run.data.inventory.append(item)
				msg += " and the %s" % Items.info(item).name
			Run.captions.append(msg + ".")
			var arm := Run.Loot.find_arms("chest", int((Items.LADDER.levels as Array)[clampi(int(Run.data.floor), 1, 5) - 1]))
			if arm != "":
				Run.captions.append(arm)
			_remove(e)
		"smith":
			hud.open("shop")
		"brazier":
			if int(Run.data.potions) < 2:
				Run.data.potions = 2
				Run.captions.append("You rest by the fire. Your flasks are refilled.")
			else:
				Run.captions.append("The fire is warm. There is nothing more it can give you.")
			if _bot == "" and (int(Run.data.cinders) > 0 or not (Run.data.boons as Dictionary).is_empty()):
				hud.open("boons")
		"relic":
			Run.data.relics.append(tier)
			Sfx.ui("bell")
			var rel: Dictionary = Story.RELICS[tier]
			Run.captions.append("%s. %s" % [rel.name, rel.text])
			Story.found("relic%d" % tier)
			Quests.sync()
			if Run.data.relics.size() >= Run.FLOORS:
				Run.tale.append(Story.TRUTH)
			_remove(e)
		"exit":
			if _top() > tier:
				_travel(tier + 1, "entrance")
			elif int(Run.data.unlocked) > tier:
				Run.captions.append_array(Quests.shut_says())
			else:
				Run.captions.append("Sealed. The guardian of this tier holds the way.")
		"entry":
			if tier > 1:
				_travel(tier - 1, "exit")
			else:
				_leaving = true
				Run.data.in_tower = false
				Run.save()
				Sfx.ui("door")
				get_tree().change_scene_to_file.call_deferred("res://scenes/overworld.tscn")
				return
	Run.save()


func refresh_hero() -> void:
	FighterVisual.redress(hero)


func _remove(e: Dictionary) -> void:
	(e.node as Node3D).queue_free()
	ents.erase(e)
	near = {}


func _travel(to: int, at: String) -> void:
	_leaving = true
	Run.travel(to, at)
	get_tree().reload_current_scene.call_deferred()


func _bot_dir() -> Vector3:
	if quest_run:
		return _wbot.quest_dir()
	var target := Tiers.EXIT
	if not Run.is_slain("t%d_guardian" % tier):
		target = Vector3(0, 0, -40)
	elif not near.is_empty() and near.type == "exit":
		interact()
		return Vector3.ZERO
	var to := target - hero_pos
	if absf(hero_pos.x) > 0.4 and absf(to.z) > 1.0:
		to = Vector3(-hero_pos.x, 0, 0) + Vector3(0, 0, signf(to.z) * 0.3)
	to.y = 0
	return to.normalized()


func _take_shot_if_due() -> void:
	if _shot_path == "":
		return
	if _shot_when in ["shop", "bag", "map"] and hud.screen == "" and _t > 0.4:
		hud.open(_shot_when)
	if _t < 1.4:
		return
	var path := _shot_path
	_shot_path = ""
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
