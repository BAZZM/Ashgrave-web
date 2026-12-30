extends Node
## Behaviour pins for the Stage 4 refactors (debug; tools/check.js `pin-content`, `pin-figures`, `pin-scenes`; loaded by
## perf.gd only when a `--pin=` argument is given, so a normal session never compiles this script).
##
##   --pin=content   every content table (items, quests, skills, materials, recipes, shop prices, land foes, tower themes,
##                   combat tuning, story text) and every enemy the game can build (EnemyDef.make_for, make_encounter and
##                   make_wild, per tier, kind and wild id), as one canonical text.
##   --pin=figures   PlaceholderVisual: for every figure the game configures (the hero in each piece of gear, each wild
##                   foe, each tower foe, each villager), its nodes by class, meshes, materials and a set of poses.
##   --pin=hud       the land's and the tower's HUD (world_hud.gd) on a stand-in world: every screen drawn at two sizes
##                   (and with and without thumb controls in Cinderlight) as a hash of its pixels, and what a tap on a
##                   grid of points, the keys and the thumb stick do on each screen.
##   --pin=scene     the scene on screen (with `--golden=NAME`: a fixed place and time of day): nodes by class, and every
##                   drawn surface by mesh and by material, plus the draw calls of the frame.
##
## Each pin has two parts. `look` is what must not change: check.js compares it with tools/pins/NAME.json letter for
## letter. `cost` is what a refactor is meant to bring down (how many separate material and mesh objects exist, draw
## calls): it may fall, never rise. A material is written as its class and every stored property that differs from a
## new material of that class, so two materials that draw alike have the same text however many objects they are.
## The text is handed to the page (window.__pin) and the line "PIN done NAME" says it is there.

const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const CONTENT_SCRIPTS := ["items", "craft", "land", "tiers", "story", "combat_tune", "quests", "run", "overworld_places", "placeholder_visual"]
## Tables that have moved out of a script's constants keep their place in the pin: name them here ("items": ["WEAPONS"])
## and they are read with script.get(NAME), so the text stays the same when a table becomes data loaded at run time.
## (Lane E1: these are now read from game/data/*.json through Content and handed out by the same scripts.)
const MOVED := {
	"items": ["SLOTS", "STARTING", "WEAPONS", "ARMOUR", "RANGED", "SPELLS", "SETS", "ELEMENT_COLORS", "UPGRADE_MAX", "FLASK_PRICE", "MAX_FLASKS"],
	"craft": ["SKILLS", "COMBAT", "MAX_LEVEL", "PERKS", "MATS", "RECIPES", "TOOL_NAMES"],
	"land": ["FOES"],
	"tiers": ["LESSER_NAMES"],
	"quests": ["NPCS", "MAIN", "SMALL_TALK", "NPC_SHOW", "OWNED_PAYS"],
	"story": ["ENDINGS"],
}
## Scripts that are gone, their tables now whole data files: pinned script name -> {pinned constant: [file, key]},
## read with Content. (The four quest files' QUESTS were never pinned here: they are pinned merged, as "quests".)
const GONE := {
	"quest_data_core": {},
	"quest_data_act1": {"LORE": ["quests_act1", "lore"], "BARKS": ["quests_act1", "barks"], "IDLE": ["quests_act1", "idle"]},
	"quest_data_act2": {"LORE": ["quests_act2", "lore"], "BARKS": ["quests_act2", "barks"], "IDLE": ["quests_act2", "idle"]},
	"quest_data_side": {"LORE": ["quests_side", "lore"], "BARKS": ["quests_side", "barks"], "IDLE": ["quests_side", "idle"]},
}
## Actions PlaceholderVisual.play() knows, with the directions that change the pose.
const ACTIONS := [[&"idle", 0], [&"taunt", 0], [&"windup", 0], [&"windup", 1], [&"windup", 2], [&"windup", 3], [&"feint", 0], [&"strike", 0],
	[&"strike", 1], [&"strike", 2], [&"strike", 3], [&"stagger", 0], [&"broken", 0], [&"hit", 0], [&"guard", 0], [&"slash", 0], [&"slash", 1],
	[&"parry", 0], [&"parry", 1], [&"parry", 2], [&"block", 0], [&"dodge", 1], [&"dodge", -1], [&"death", 0], [&"victory", 0]]

var _modes: PackedStringArray
var _frames := 0
var _scene_id := 0
var _done := false
var _settled := 0
var _mat_sig := {}
var _mesh_sig := {}
var _defaults := {}
var _legend := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pin="):
			_modes = a.trim_prefix("--pin=").split(",")
	Run.no_save = true
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _done:
		return
	var sc := get_tree().current_scene
	if sc == null:
		return
	if sc.get_instance_id() != _scene_id:
		_scene_id = sc.get_instance_id()
		_frames = 0
	_frames += 1
	if "scene" in _modes:
		# The land is ready when its golden shot says so (chunks built); the tower a second after it loads.
		var ready := false
		if sc is Overworld:
			ready = (sc as Overworld).bots != null and (sc as Overworld).bots._g_said
		elif sc is World:
			ready = (sc as World).hero != null and _frames > 60
		_settled = _settled + 1 if ready else 0
		if _settled < 20:
			return
		_done = true
		_run_scene(sc)
		return
	if _frames < 20:
		return
	# Act 3's quests are in the east's pack and join late in a game (quests.gd `act3`): the pin holds them all, so it waits.
	if "content" in _modes and not Quests.act3(true) and _frames < 900:
		return
	_done = true
	if "content" in _modes:
		_send("content", _j(_content(), ""), "{}")
	if "hud" in _modes:
		await _hud_pin()
	if "figures" in _modes:
		var f := _figures()
		# The library's unload hook (mats.gd): with every figure gone (the parts a figure rebuilt go when the frame ends),
		# a sweep leaves what the scene behind was using before the first figure was built, and nothing of the figures'.
		await get_tree().process_frame
		var held: int = Mats.count()
		var swept: int = Mats.sweep()
		f.cost["shared_materials_figures_leave_after_sweep"] = Mats.count() - _keys_before
		print("PIN sweep: %d keys before the figures, %d with them, %d swept, %d left, %s" % [_keys_before, held, swept, Mats.count(), Mats.stats()])
		_send("figures", _j(f.look, ""), _j(f.cost, ""))
	print("PIN finished")


func _send(pin: String, look: String, cost: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__pin=window.__pin||{};window.__pin[%s]={look:%s,cost:%s}" % [JSON.stringify(pin), JSON.stringify(look), JSON.stringify(cost)], true)
	print("PIN done %s look=%d bytes md5=%s cost=%s" % [pin, look.length(), look.md5_text().left(12), cost.replace("\n", " ").left(300)])


# ---------------------------------------------------------------- canonical text

static func _f(v: float) -> String:
	if is_nan(v) or is_inf(v):
		return '"%s"' % str(v)
	var s := String.num(v, 5)
	if s == "-0" or s == "-0.0":
		s = "0"
	return s if "." in s else s + ".0"


static func _vec(v: Variant) -> String:
	match typeof(v):
		TYPE_COLOR:
			return "Color(%s, %s, %s, %s)" % [String.num(v.r, 4), String.num(v.g, 4), String.num(v.b, 4), String.num(v.a, 4)]
		TYPE_VECTOR2:
			return "Vector2(%s, %s)" % [_f(v.x), _f(v.y)]
		TYPE_VECTOR3:
			return "Vector3(%s, %s, %s)" % [_f(v.x), _f(v.y), _f(v.z)]
		TYPE_RECT2:
			return "Rect2(%s, %s, %s, %s)" % [_f(v.position.x), _f(v.position.y), _f(v.size.x), _f(v.size.y)]
		TYPE_AABB:
			return "AABB(%s, %s, %s; %s, %s, %s)" % [String.num(v.position.x, 2), String.num(v.position.y, 2), String.num(v.position.z, 2),
				String.num(v.size.x, 2), String.num(v.size.y, 2), String.num(v.size.z, 2)]
	return str(v)


## JSON with sorted keys, one entry a line, whole numbers and fractions kept apart (3 against 3.0), colours and vectors as
## text. Keys that are not text (tier numbers) become text.
static func _j(v: Variant, ind: String) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true" if v else "false"
		TYPE_INT:
			return str(v)
		TYPE_FLOAT:
			return _f(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return JSON.stringify(str(v))
		TYPE_DICTIONARY:
			if (v as Dictionary).is_empty():
				return "{}"
			var keys := {}
			for k in v:
				keys[k if k is String else (_f(k) if k is float else (_vec(k) if not (k is int) else str(k)))] = k
			var names := keys.keys()
			names.sort()
			var rows: PackedStringArray = []
			for n in names:
				rows.append("%s %s: %s" % [ind, JSON.stringify(n), _j(v[keys[n]], ind + " ")])
			return "{\n" + ",\n".join(rows) + "\n" + ind + "}"
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY:
			if v.is_empty():
				return "[]"
			var parts: PackedStringArray = []
			var flat := true
			for x in v:
				if typeof(x) in [TYPE_DICTIONARY, TYPE_ARRAY, TYPE_OBJECT]:
					flat = false
				parts.append(_j(x, ind + " "))
			if flat and ", ".join(parts).length() < 110:
				return "[" + ", ".join(parts) + "]"
			return "[\n" + ind + " " + (",\n" + ind + " ").join(parts) + "\n" + ind + "]"
		TYPE_OBJECT:
			if v is AttackDef:
				# One line an attack: direction, windup, damage, recover, then h(eavy) and f(eint).
				return JSON.stringify("%s windup=%s damage=%s recover=%s%s%s" % [["LEFT", "RIGHT", "OVER", "THRUST"][v.dir], _f(v.windup), _f(v.damage), _f(v.recover),
					" heavy" if v.heavy else "", " feint" if v.feint else ""])
			if v is EnemyDef:
				return _j(_enemy(v), ind)
			return JSON.stringify("<%s>" % (v as Object).get_class()) if v != null else "null"
	return JSON.stringify(_vec(v))


static func _enemy(e: EnemyDef) -> Dictionary:
	return {"display_name": e.display_name, "title": e.title, "max_hp": e.max_hp, "speed": e.speed, "idle_gap": e.idle_gap, "winded_time": e.winded_time,
		"stagger_time": e.stagger_time, "break_time": e.break_time, "break_max": e.break_max, "break_per_parry": e.break_per_parry, "weak": e.weak,
		"resist": e.resist, "kind": e.kind, "ranged": e.ranged, "side_damage": e.side_damage, "combos": e.combos, "enraged_combos": e.enraged_combos,
		"look": e.look}


# ---------------------------------------------------------------- content

static func _is_data(v: Variant) -> bool:
	return typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_RECT2,
		TYPE_PACKED_STRING_ARRAY]


func _content() -> Dictionary:
	var out := {}
	# 1. The tables as the scripts hold them: every constant that is data (not a preloaded script).
	var tables := {}
	for s in CONTENT_SCRIPTS:
		var scr: GDScript = load("res://scripts/%s.gd" % s)
		var t := {}
		var consts := scr.get_script_constant_map()
		for k in consts:
			if _is_data(consts[k]) and not (s == "run" and k == "BUILD"):  # the build number changes every release
				t[k] = consts[k]
		for k in MOVED.get(s, []):
			t[k] = scr.get(k)
		tables[s] = t
	for s in GONE:
		var t := {}
		for k in GONE[s]:
			t[k] = Content.file(GONE[s][k][0])[GONE[s][k][1]]
		tables[s] = t
	# Act 3's file is pinned once it is there (the game runs without it; Quests.opt gives empty tables for what it lacks).
	if FileAccess.file_exists(Content.DIR + Quests.ACT3 + ".json"):
		tables["quest_data_act3"] = {"LORE": Quests.opt(Quests.ACT3, "lore"), "BARKS": Quests.opt(Quests.ACT3, "barks"),
			"IDLE": Quests.opt(Quests.ACT3, "idle"), "ENDINGS": Quests.opt(Quests.ACT3, "endings")}
	out["tables"] = tables
	# 2. What the game reads through its own functions (this part must survive any move of the tables).
	var items := {}
	var stock: Array = []
	for table in [Items.WEAPONS, Items.ARMOUR, Items.RANGED, Items.SPELLS]:
		for id in table:
			var info := Items.info(id)
			var eq: Dictionary = Items.STARTING.duplicate()
			var slot := Items.slot_of(id)
			eq[slot] = id
			var row := {"info": info, "slot": slot, "describe": Items.describe(id), "exists": Items.exists(id), "hero_look": Items.hero_look(eq),
				"hero_look_upgraded": Items.hero_look(eq, {id: Items.UPGRADE_MAX})}
			if info.has("price"):
				row["upgrade_price"] = range(Items.UPGRADE_MAX).map(func(l): return Items.upgrade_price(id, l))
				# The smith lists every item of the open tab (world_hud.gd); buying costs the price, selling pays 40% of it.
				stock.append({"id": id, "tab": slot, "buy": int(info.price), "sell": int(int(info.price) * 0.4), "starting": Items.STARTING.values().has(id)})
			items[id] = row
	out["items"] = items
	out["items_by_slot"] = Items.SLOTS.map(func(s): return [s, Items.for_slot(s)])
	out["shop"] = {"stock": stock, "flask_price": Items.FLASK_PRICE, "max_flasks": Items.MAX_FLASKS,
		"materials_sell": Craft.MATS.keys().map(func(m): return [m, int(Craft.MATS[m].price)])}
	out["new_save"] = Run.defaults()
	# The drop tables (loot.json) and, for each table, ten seeded rolls (first kill, then not): what the rolls make of them.
	var loot: GDScript = load("res://scripts/loot.gd")
	var rolls := {}
	for t in Content.dict("loot", "tables"):
		loot.reseed(44)
		rolls[t] = range(10).map(func(i): return loot.roll(t, i == 0))
	out["loot"] = {"data": Content.file("loot"), "rolls": rolls}
	out["hero_look_start"] = Items.hero_look(Items.STARTING)
	var skills := {}
	for sk in Craft.SKILLS:
		skills[sk] = Craft.recipes_for(sk).map(func(r): return {"name": Craft.label(r), "inputs": Craft.inputs_text(r), "recipe": r})
	out["recipes_by_skill"] = skills
	out["xp_for_level"] = range(1, Craft.MAX_LEVEL + 1).map(func(l): return Craft.xp_for(l))
	out["level_for_xp"] = [0, 1, 82, 83, 100, 1000, 10000, 100000, 1000000, 20000000].map(func(x): return [x, Craft.level_for(x)])
	# Quests as the game runs them (the four data files merged), in the order the game lists them.
	out["quests"] = Quests.QUESTS
	out["quest_order"] = Quests.ids()
	out["story"] = {"inscriptions": range(1, Run.FLOORS + 1).map(func(t): return range(1, 4).map(func(b): return Story.inscription(t, b))),
		"heir_letters": range(1, 9).map(func(b): return Story.heir_letter(b))}
	# Every enemy the game can build.
	var foes := {}
	for fl in range(1, Run.FLOORS + 2):
		for loop in 3:
			foes["make_for floor=%d loop=%d" % [fl, loop]] = EnemyDef.make_for(fl, loop)
	var flags: Dictionary = Run.data.get("flags", {})
	var had := flags.has("throne")
	flags["throne"] = true
	Run.data["flags"] = flags
	foes["make_for floor=%d loop=0 flag=throne" % Run.FLOORS] = EnemyDef.make_for(Run.FLOORS, 0)
	if not had:
		flags.erase("throne")
	for tier in range(1, Run.FLOORS + 1):
		for kind in ["guardian", "elite", "lesser"]:
			for loop in 2:
				foes["make_encounter %s tier=%d loop=%d" % [kind, tier, loop]] = EnemyDef.make_encounter(kind, tier, loop)
	for id in Land.FOES:
		foes["make_wild %s" % id] = EnemyDef.make_wild(id)
	out["foes"] = foes
	var land := {}
	for b in Land.BIOMES:
		land[b] = range(10).map(func(i): return Land.foe_for(b, 0.05 + 0.1 * i))
	out["land_foe_by_roll"] = land
	out["land_region_of_foe"] = Land.FOES.keys().map(func(id): return [id, Land.region_of(id)])
	var tiers := {}
	for tier in range(1, Run.FLOORS + 1):
		tiers[tier] = {"mirror": Tiers.mirror(tier), "rects": Tiers.rects(tier), "entities": Tiers.entities(tier)}
	out["tiers"] = tiers
	return out


# ---------------------------------------------------------------- materials and meshes as text

func _default_of(cls: String) -> Object:
	if not _defaults.has(cls):
		_defaults[cls] = ClassDB.instantiate(cls)
	return _defaults[cls]


static func _val(v: Variant) -> String:
	if v is Texture2D:
		return "<%s %dx%d %s>" % [v.get_class(), v.get_width(), v.get_height(), (v as Resource).resource_path.get_file()]
	if v is Object:
		return "<%s>" % v.get_class()
	if v is float:
		return String.num(v, 4)
	if v is Color or v is Vector2 or v is Vector3 or v is AABB:
		return _vec(v)
	return str(v)


## Class and every stored property that differs from a new object of the class.
func _props(o: Object, skip: Array = []) -> String:
	var d := _default_of(o.get_class())
	var parts: PackedStringArray = []
	for p in o.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_STORAGE) or p.name in skip or p.name in ["resource_local_to_scene", "resource_name", "resource_path", "script", "resource_scene_unique_id"]:
			continue
		var a: Variant = o.get(p.name)
		var b: Variant = d.get(p.name) if d != null else null
		if typeof(a) != typeof(b) or a != b:
			parts.append("%s=%s" % [p.name, _val(a)])
	return "%s{%s}" % [o.get_class(), " ".join(parts)]


func _material(m: Material) -> String:
	if m == null:
		return "none"
	var id := m.get_instance_id()
	if not _mat_sig.has(id):
		var text := ""
		if m is ShaderMaterial:
			var sh: Shader = m.shader
			var parts: PackedStringArray = []
			if sh != null:
				var names: Array = sh.get_shader_uniform_list().map(func(u): return str(u.name))
				names.sort()
				for n in names:
					parts.append("%s=%s" % [n, _val(m.get_shader_parameter(n))])
			text = "ShaderMaterial{shader=%s %s}" % [sh.code.md5_text().left(8) if sh != null else "none", " ".join(parts)]
		else:
			text = _props(m)
		if m.next_pass != null:
			text += " next=" + _material(m.next_pass)
		_mat_sig[id] = _name(text)
	return _mat_sig[id]


func _mesh(m: Mesh) -> String:
	if m == null:
		return "none"
	var id := m.get_instance_id()
	if not _mesh_sig.has(id):
		var text := ""
		if m is PrimitiveMesh:
			text = _props(m, ["material"])
		else:
			var parts: PackedStringArray = []
			for i in m.get_surface_count():
				var idx := 0
				var verts := 0
				if m is ArrayMesh:
					verts = (m as ArrayMesh).surface_get_array_len(i)
					idx = (m as ArrayMesh).surface_get_array_index_len(i)
				parts.append("v%d i%d" % [verts, idx])
			text = "%s{%s %s}" % [m.get_class(), " | ".join(parts), _vec(m.get_aabb())]
		_mesh_sig[id] = _name(text)
	return _mesh_sig[id]


## A short name for a long description; the legend maps names back.
func _name(text: String) -> String:
	var n := text.md5_text().left(8)
	_legend[n] = text
	return n


static func _add(d: Dictionary, k: String, n := 1) -> void:
	d[k] = int(d.get(k, 0)) + n


## Every material object a census has met, kept alive so each is counted once: over all the figures (a material two
## figures share is one here and two in `material_objects`, which is summed figure by figure), or over a scene.
var _seen_mats := {}
var _keys_before := 0  # shared materials in the library before the figures pin built its first figure


## `--pin-dups`: print the materials that draw alike and are separate objects (what is left to share).
func _print_dups() -> void:
	if "--pin-dups" not in OS.get_cmdline_user_args():
		return
	var by_text := {}
	for m in _seen_mats:
		by_text[_seen_mats[m]] = int(by_text.get(_seen_mats[m], 0)) + 1
	for k in by_text:
		if int(by_text[k]) > 1:
			print("PIN dup x%d %s" % [by_text[k], str(_legend.get(k, k)).left(700)])


## Everything drawn under `root`: nodes by class, surfaces by mesh and by material, counts of separate objects.
func _census(root: Node) -> Dictionary:
	var nodes := {}
	var mats := {}
	var meshes := {}
	var mat_objs := {}
	var mesh_objs := {}
	var surfaces := 0
	var instances := 0
	var lights := {}
	var stack: Array = [root]
	var total := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n == root:
			continue
		total += 1
		_add(nodes, n.get_class())
		if n is MeshInstance3D and n.mesh != null:
			mesh_objs[n.mesh.get_instance_id()] = true
			_add(meshes, _mesh(n.mesh))
			for i in n.mesh.get_surface_count():
				var m: Material = n.get_active_material(i)
				surfaces += 1
				_add(mats, _material(m))
				if m != null:
					mat_objs[m.get_instance_id()] = true
					_seen_mats[m] = _material(m)
			if n.material_overlay != null:
				_add(mats, "overlay " + _material(n.material_overlay))
		elif n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null:
			var mm: MultiMesh = n.multimesh
			var count := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			mesh_objs[mm.mesh.get_instance_id()] = true
			_add(meshes, "x " + _mesh(mm.mesh))
			instances += count
			for i in mm.mesh.get_surface_count():
				var m2: Material = n.material_override if n.material_override != null else mm.mesh.surface_get_material(i)
				surfaces += 1
				_add(mats, "x " + _material(m2))
				if m2 != null:
					mat_objs[m2.get_instance_id()] = true
					_seen_mats[m2] = _material(m2)
		elif n is CPUParticles3D:
			_add(meshes, "p " + _mesh(n.mesh))
			_add(mats, "p " + _material(n.material_override))
		elif n is Light3D:
			_add(lights, "%s shadow=%s" % [n.get_class(), n.shadow_enabled])
	return {"look": {"nodes": nodes, "surfaces": surfaces, "meshes": meshes, "materials": mats, "lights": lights},
		"cost": {"nodes": total, "material_objects": mat_objs.size(), "mesh_objects": mesh_objs.size()}, "instances": instances}


# ---------------------------------------------------------------- figures

func _figure_list() -> Array:
	var out: Array = [["default (no configure, shield)", {}, true, false]]
	out.append(["hero start", Items.hero_look(Items.STARTING), true, true])
	for table in [Items.WEAPONS, Items.ARMOUR, Items.RANGED, Items.SPELLS]:
		for id in table:
			if Items.STARTING.values().has(id):
				continue
			var eq: Dictionary = Items.STARTING.duplicate()
			eq[Items.slot_of(id)] = id
			out.append(["hero + " + id, Items.hero_look(eq, {id: Items.UPGRADE_MAX} if Items.WEAPONS.has(id) else {}), true, true])
	for id in Land.FOES:
		out.append(["wild " + id, EnemyDef.make_wild(id).look, false, true])
	for tier in range(1, Run.FLOORS + 1):
		for kind in ["guardian", "elite", "lesser"]:
			out.append(["tower %s tier %d" % [kind, tier], EnemyDef.make_encounter(kind, tier, 0).look, false, true])
	var places: GDScript = load("res://scripts/overworld_places.gd")
	var looks: Dictionary = places.get_script_constant_map().get("NPC_LOOKS", {})
	for id in looks:
		out.append(["npc " + id, looks[id], false, true])
	return out


func _settle(v: PlaceholderVisual, t: float) -> void:
	for tw in [v._tw, v._glow_tw, v._flash_tw, v._fall_tw]:
		if tw != null and (tw as Tween).is_valid():
			(tw as Tween).custom_step(t)


## Where every part of the figure is, in the figure's own space (to 0.01), as a short hash, with the blade tip in clear.
func _pose_of(v: PlaceholderVisual) -> String:
	v._breath = 0.0
	v._process(0.0)
	var inv := v.global_transform.affine_inverse()
	var text := ""
	var stack: Array = [v]
	var n_parts := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var kids := n.get_children()
		kids.reverse()
		for c in kids:
			stack.append(c)
		if n == v or not (n is Node3D) or n == v._trail:
			continue
		var t: Transform3D = inv * (n as Node3D).global_transform
		n_parts += 1
		text += "%.2f,%.2f,%.2f/%.2f,%.2f,%.2f/%.2f,%.2f,%.2f;" % [t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z]
	var tip: Vector3 = inv * v._tip.global_position
	return "%s %d parts, tip %.2f %.2f %.2f" % [text.replace("-0.00", "0.00").md5_text().left(8), n_parts, tip.x, tip.y, tip.z]


func _figures() -> Dictionary:
	var holder := Node3D.new()
	holder.visible = false
	add_child(holder)
	var look := {}
	var cost := {"nodes": 0, "material_objects": 0, "mesh_objects": 0}
	Mats.sweep()
	_keys_before = Mats.count()
	for spec in _figure_list():
		var v := PlaceholderVisual.new()
		v.has_shield = spec[2]
		holder.add_child(v)
		if spec[3]:
			v.configure(spec[1])
		_mat_sig.clear()
		var c := _census(v)
		var fig: Dictionary = c.look
		fig["scale"] = _f(absf(v.scale.y))
		var poses := {}
		for a in ACTIONS:
			v.play(&"idle")
			_settle(v, 10.0)
			v.set_walk(0.0)
			v.play(a[0], a[1], 0.3)
			_settle(v, 0.15)
			var mid := _pose_of(v)
			_settle(v, 10.0)
			poses["%s %d" % [a[0], a[1]]] = [mid, _pose_of(v)]
		v.play(&"idle")
		_settle(v, 10.0)
		for w in [[1.0, 1.0, 1.0], [1.0, 1.73, 2.5], [0.5, 1.0, 4.0]]:
			v.set_walk(w[0])
			v.set_pace(w[1])
			v._walk_phase = w[2]
			poses["walk %s pace %s phase %s" % [_f(w[0]), _f(w[1]), _f(w[2])]] = [_pose_of(v)]
		v.set_walk(0.0)
		v.set_pace(1.0)
		fig["poses"] = poses
		# What flash() and set_tell() change (the armour's and the blade's glow), and that they change this figure only.
		var twin := PlaceholderVisual.new()
		twin.has_shield = spec[2]
		holder.add_child(twin)
		if spec[3]:
			twin.configure(spec[1])
		var rest := [twin._armour.emission, twin._blade_mat.emission]
		v.flash(Color(1.0, 0.2, 0.1))
		v.set_tell(Color(0.2, 1.0, 0.3), 0.2)
		var lit := [v._armour.emission, v._armour.emission_enabled]
		_settle(v, 10.0)
		fig["glow"] = {"flash_starts_at": _vec(lit[0]), "flash_ends_at": _vec(v._armour.emission), "tell_ends_at": _vec(v._blade_mat.emission),
			"a_second_figure_is_untouched": twin._armour.emission == rest[0] and twin._blade_mat.emission == rest[1],
			"own_armour_and_blade_materials": v._armour != twin._armour and v._blade_mat != twin._blade_mat}
		look[spec[0]] = fig
		for k in cost:
			cost[k] += int(c.cost[k])
		holder.remove_child(v)
		v.free()
		holder.remove_child(twin)
		twin.free()
	holder.queue_free()
	cost["material_objects_all_figures"] = _seen_mats.size()
	_print_dups()
	_seen_mats.clear()
	_mat_sig.clear()
	return {"look": {"figures": look, "legend": _legend}, "cost": cost}


# ---------------------------------------------------------------- scene

func _run_scene(sc: Node) -> void:
	var sum := [0, 0, 0]
	for i in 8:
		await get_tree().process_frame
		sum[0] += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		sum[1] += int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		sum[2] += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var c := _census(sc)
	_print_dups()
	var look: Dictionary = c.look
	look["multimesh_instances"] = c.instances
	look["legend"] = _legend
	var cost: Dictionary = c.cost
	cost["draw_calls"] = sum[0] / 8
	cost["objects_drawn"] = sum[1] / 8
	cost["primitives"] = sum[2] / 8
	var name := "scene"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--golden="):
			name = "scene-" + a.trim_prefix("--golden=")
	_send(name, _j(look, ""), _j(cost, ""))
	print("PIN finished")


# ---------------------------------------------------------------- hud

## The world the HUD is handed: what world_hud.gd reads of the land (Overworld) and the tower (World), fixed. Every call
## the HUD makes into it is written down.
class HudMover extends RefCounted:
	var calls: Array
	func _init(log: Array) -> void:
		calls = log
	func manual_unstuck() -> Dictionary:
		calls.append("mover.manual_unstuck")
		return {"msg": "Pinned: unstuck."}
	func try_dash() -> void:
		calls.append("mover.try_dash")
	func dash_pips() -> float:
		return 1.4
	func dash_pip_max() -> int:
		return 3
	func dash_ready() -> bool:
		return true
	func dashing() -> bool:
		return false
	func try_jump() -> bool:
		calls.append("mover.try_jump")
		return true
	func press_jump(_keyed := false) -> bool:
		return try_jump()
	func jump_ready() -> bool:
		return true
	func air_jump_ready() -> bool:
		return false
	func airborne() -> bool:
		return false


class HudTravel extends RefCounted:
	var calls: Array
	func _init(log: Array) -> void:
		calls = log
	func markers() -> Array:
		return [{"id": "hearth", "label": "Hearthvale", "pos": Vector2(0, 20), "ok": false}, {"id": "shrine", "label": "The Shrine", "pos": Vector2(-120, 60), "ok": true},
			{"id": "watch", "label": "The Watch", "pos": Vector2(140, -40), "ok": true}]
	func request(id: String) -> String:
		calls.append("travel.request " + id)
		return "Pinned: no travel to %s." % id


class HudWorld extends Node3D:
	var calls: Array = []
	var duel: Variant = null
	var stick := Vector2.ZERO
	var cam_yaw := 0.0
	var look_cool := 0.0
	var started := true
	var is_land := true
	var mover: HudMover
	var travel: HudTravel
	var gather_progress := -1.0
	var gather_label := ""
	var ents: Array = []
	var hero_pos := Vector3(0, 0, 20)
	var cam: Camera3D
	var tier := 3
	var rects: Array = [Rect2(-6, -6, 12, 12), Rect2(-3, 6, 6, 18), Rect2(-10, 24, 20, 14)]
	var prompt_text := ""
	func _init() -> void:
		mover = HudMover.new(calls)
		travel = HudTravel.new(calls)
	func begin() -> void:
		calls.append("begin")
	func interact() -> void:
		calls.append("interact")
	func prompt() -> String:
		return prompt_text
	func place_name() -> String:
		return "Hearthvale" if is_land else "The Ember Halls"
	func refresh_hero() -> void:
		calls.append("refresh_hero")
	func pvp_answer(action: String) -> void:
		calls.append("pvp_answer " + action)
	func unstuck() -> void:
		calls.append("unstuck")


const HUD_SIZES := [Vector2i(1280, 720), Vector2i(960, 540)]
## Screens drawn, by name (see _hud_case).
const HUD_CASES := ["title", "explore", "explore-busy", "explore-sealed", "explore-gather", "explore-stick", "explore-tower", "explore-tower-busy",
	"talk", "talk-choices", "bag", "bag-armour", "bag-ring", "bag-note", "shop", "shop-sell", "shop-supplies", "craft", "craft-more", "craft-other",
	"store", "store-empty", "skills", "perks", "perks-note", "quests", "quests-next", "players-off", "players-joining", "players-on",
	"players-alone", "map", "map-tower", "boons"]
## Screens tapped on a grid of points.
const HUD_TAPS := ["title", "explore", "explore-busy", "explore-tower", "talk", "talk-choices", "bag", "shop", "shop-sell", "shop-supplies", "craft",
	"craft-more", "store", "skills", "perks", "quests", "players-on", "map", "map-tower", "boons"]
const HUD_KEYS := [KEY_E, KEY_SPACE, KEY_ENTER, KEY_SHIFT, KEY_I, KEY_M, KEY_K, KEY_J, KEY_ESCAPE, KEY_A]
const HUD_ALPHABET := "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

var _hud_base := {}
var _hud_legend := {}


func _hud_pin() -> void:
	var keep := {"data": Run.data, "captions": Run.captions.duplicate(), "xp_log": Run.xp_log.duplicate(), "recent": Quests.recent.duplicate(),
		"touch": Look._touch, "gpu": Run._gpu_line, "on": [Online.enabled, Online.connected, Online.relay, Online.my_name, Online.players]}
	Online.set_process(false)
	Run._gpu_line = "GPU textures: S3TC ETC2"
	_hud_base = _hud_save()
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var w := HudWorld.new()
	w.cam = Camera3D.new()
	vp.add_child(w.cam)
	w.cam.position = w.hero_pos + Vector3(0, 6, 9)
	w.cam.look_at(w.hero_pos + Vector3(0, 1, 0))
	w.cam.current = true
	var hud := WorldHud.new()
	hud.world = w
	hud.build = 23  # the pins were made on Build 23; the number on the title is not behaviour
	vp.add_child(hud)
	hud.set_process(false)
	# Its own copy of the font with an empty glyph cache: the pixels of text depend on where each glyph sits in the
	# cache, which otherwise depends on what the game drew before the pin (such as the build number on the title).
	if hud._font is FontFile:
		hud._font = hud._font.duplicate()
		hud._font.clear_cache()
	var look := {}
	var touches: Array = [1, 0] if Look.on() else [1]
	var shots := {}
	for sz in HUD_SIZES:
		vp.size = sz
		hud.position = Vector2.ZERO
		hud.size = Vector2(sz)
		for t in touches:
			for c in HUD_CASES:
				_hud_case(hud, w, c, t)
				shots["%dx%d %s %s" % [sz.x, sz.y, "touch" if t == 1 else "desk", c]] = await _hud_shot(vp, hud)
	look["shots"] = shots
	vp.size = HUD_SIZES[0]
	hud.size = Vector2(HUD_SIZES[0])
	look["helpers"] = _hud_helpers(hud, w)
	look["taps"] = _hud_taps(hud, w)
	look["keys"] = _hud_keys(hud, w)
	look["thumbs"] = _hud_thumbs(hud, w)
	look["live"] = await _hud_live(vp, hud, w)
	look["tap_legend"] = _hud_legend.keys()
	vp.queue_free()
	w.free()
	Run.data = keep.data
	Run.captions = keep.captions
	Run.xp_log = keep.xp_log
	Quests.recent = keep.recent
	Quests.touch()
	Look._touch = keep.touch
	Run._gpu_line = keep.gpu
	Online.enabled = keep.on[0]
	Online.connected = keep.on[1]
	Online.relay = keep.on[2]
	Online.my_name = keep.on[3]
	Online.players = keep.on[4]
	Online.set_process(true)
	_send("hud", _j(look, ""), "{}")


## A fixed save to draw: some gear of every slot, gold, materials, skills, a hunt, one quest done and one under way, one
## piece of lore.
func _hud_save() -> Dictionary:
	Run.data = Run.defaults()
	Run._migrate()
	var d: Dictionary = Run.data
	d.gold = 640
	d.potions = 2
	for slot in Items.SLOTS:
		var ids: Array = Items.for_slot(slot)
		for i in mini(2, ids.size()):
			if not d.inventory.has(ids[i]):
				d.inventory.append(ids[i])
	var weapons: Array = Items.for_slot("weapon")
	if weapons.size() > 1:
		d.equipped["weapon"] = weapons[1]
	d.upgrades[d.equipped["weapon"]] = 1
	d.mastery[d.equipped["weapon"]] = 400
	var n := 0
	for m in Craft.MATS:
		d.mats[m] = 3 + n % 7
		n += 1
	n = 0
	for sk in Craft.SKILLS:
		d.skills[sk] = Craft.xp_for(1 + (n * 7) % 23) + 15 * n
		n += 1
	d.skills["smithing"] = Craft.xp_for(16) + 40
	d.tools = {"axe": 1, "pick": 2}
	d.task = {"foe": Land.FOES.keys()[0], "have": 2, "need": 5}
	var qs: Array = Quests.ids()
	d.quests[qs[0]] = {"step": 0, "count": 0, "done": true}
	d.quests[qs[1]] = {"step": 0, "count": 0, "done": false}
	d.lore = ["relic1"]
	d.unlocked = 3
	d.slain = ["t1_guardian"]
	d.relics = [1, 2.0]
	d.pvp_w = 4
	d.pvp_l = 2
	return d.duplicate(true)


func _hud_reset(hud: WorldHud, w: HudWorld) -> void:
	Run.data = _hud_base.duplicate(true)
	Run.captions.clear()
	Run.xp_log.clear()
	Quests.recent = [Quests.ids()[1]]
	Quests.touch()
	Online.enabled = true
	Online.connected = false
	Online.relay = "wss://relay.example:8081/mqtt"
	Online.my_name = "Pinwright"
	Online.players = {}
	w.calls.clear()
	w.duel = null
	w.stick = Vector2.ZERO
	w.cam_yaw = 0.0
	w.look_cool = 0.0
	w.started = true
	w.is_land = true
	w.gather_progress = -1.0
	w.gather_label = ""
	w.tier = 3
	w.prompt_text = ""
	w.ents = _hud_ents(w, true)
	hud.screen = ""
	hud.craft_skill = "smithing"
	hud.page = 0
	hud.tab = "weapon"
	hud.sell_mode = false
	hud._stick_touch = -1
	hud._stick_origin = Vector2.ZERO
	hud._look_touch = -1
	hud._caption = ""
	hud._caption_age = 0.0
	hud._clock = 1.25
	hud._note = ""
	hud._note_age = 9.0
	hud._pops = []
	hud._talk = {}
	hud._banner = ""
	hud._banner_age = 9.0
	hud._unstuck_wait = 0.0
	hud._jr_page = 0


func _hud_ents(w: HudWorld, land: bool) -> Array:
	var h := w.hero_pos
	if not land:
		return [{"type": "foe", "kind": "guardian", "label": "The Warden", "id": "t3_guardian", "pos": h + Vector3(2, 0, -6)},
			{"type": "foe", "kind": "elite", "label": "Ash Knight", "id": "e1", "pos": h + Vector3(-4, 0, -3)},
			{"type": "foe", "kind": "lesser", "label": "Cinder Rat", "id": "l1", "pos": h + Vector3(3, 0, 2)},
			{"type": "smith", "label": "Smith", "id": "smith", "pos": h + Vector3(-2, 0, 3)},
			{"type": "chest", "label": "Chest", "id": "c1", "pos": h + Vector3(5, 0, -1)},
			{"type": "relic", "label": "Relic", "id": "r1", "pos": h + Vector3(-6, 0, 1)},
			{"type": "brazier", "label": "Brazier", "id": "b1", "pos": h + Vector3(1, 0, 5)},
			{"type": "exit", "label": "Stairs", "id": "exit", "pos": h + Vector3(0, 0, -9)},
			{"type": "entry", "label": "Door", "id": "entry", "pos": h + Vector3(0, 0, 8)}]
	var npcs: Array = Quests.NPCS.keys()
	var wilds: Array = Land.FOES.keys()
	return [{"type": "npc", "label": "Old Maren", "id": npcs[0], "pos": h + Vector3(-3, 0, -4)},
		{"type": "npc", "label": "Bram", "id": npcs[1], "pos": h + Vector3(4, 0, -2), "height": 2.4},
		{"type": "smith", "label": "Smith", "id": "smith", "pos": h + Vector3(1, 0, -8)},
		{"type": "foe", "kind": "wild", "wild": wilds[0], "label": "Wild one", "id": "w0", "pos": h + Vector3(-8, 0, -12)},
		{"type": "foe", "kind": "wild", "wild": wilds[wilds.size() - 1], "label": "Wild two", "id": "w1", "pos": h + Vector3(9, 0, -14)},
		{"type": "player", "label": "Other", "id": "p1", "pos": h + Vector3(2, 0, -18)},
		{"type": "tree", "label": "Oak", "id": "t1", "pos": h + Vector3(-1, 0, -20)},
		{"type": "npc", "label": "Behind", "id": npcs[2], "pos": h + Vector3(0, 0, 12)},
		{"type": "npc", "label": "Far", "id": npcs[3], "pos": h + Vector3(0, 0, -40)}]


func _hud_case(hud: WorldHud, w: HudWorld, c: String, t: int) -> void:
	_hud_reset(hud, w)
	Look._touch = t
	match c:
		"title":
			w.started = false
		"explore":
			pass
		"explore-busy", "explore-tower-busy":
			if c == "explore-tower-busy":
				w.is_land = false
				w.ents = _hud_ents(w, false)
			w.prompt_text = "TALK"
			hud._pops = [{"text": "+40 Woodcutting XP", "age": 0.4}, {"text": "+12 Blade XP", "age": 0.1}, {"text": "waiting", "age": -0.2}]
			hud._banner = "THE MEADOWS"
			hud._banner_age = 1.0
			hud._caption = "A long caption that wraps over more than one line of the screen, so the box has to grow to hold it all."
			hud._caption_age = 0.2
			Online.connected = true
			Online.players = {"a": {"n": "Ash"}, "b": {"n": "Bee"}}
		"explore-sealed":
			w.prompt_text = "SEALED"
		"explore-gather":
			w.gather_progress = 0.45
			w.gather_label = "CHOPPING"
		"explore-stick":
			hud._stick_touch = 2
			hud._stick_origin = Vector2(200, hud.size.y - 150)
			w.stick = Vector2(0.5, -0.3)
			Online.enabled = false
		"explore-tower":
			w.is_land = false
			w.ents = _hud_ents(w, false)
			w.prompt_text = "OPEN"
		"talk", "talk-choices":
			hud.talk({"name": "Old Maren", "lines": ["The first line is short.", "The second line is a good deal longer and has to wrap when the choices stand beside it, which they do.",
				"Last."], "choices": [["Show me your wares", "shop"], ["Duel me", "pvp:accept"], ["Farewell", "bye"]] if c == "talk-choices" else []})
			if c == "talk-choices":
				hud._talk.i = 2
		"bag", "bag-armour", "bag-ring", "bag-note":
			hud.open("bag")
			hud.tab = {"bag": "weapon", "bag-armour": "armour", "bag-ring": "ring", "bag-note": "weapon"}[c]
			if c == "bag-note":
				hud._say("Equipped.")
			if c == "bag-ring":
				Run.data.inventory = Run.data.inventory.filter(func(id): return Items.slot_of(id) != "ring")
				Run.data.equipped["ring"] = ""
		"shop", "shop-sell", "shop-supplies":
			hud.open("shop")
			hud.sell_mode = c == "shop-sell"
			if c == "shop-supplies":
				hud.tab = "supplies"
		"craft", "craft-more", "craft-other":
			hud.open_craft("smithing" if c != "craft-other" else _hud_other_craft())
			if c == "craft-more":
				hud.page = 1
		"store", "store-empty":
			hud.open("store")
			if c == "store-empty":
				Run.data.mats = {}
		"skills":
			hud.open("skills")
		"perks", "perks-note":
			hud.open("perks")
			if c == "perks-note":
				hud._say("Learn a thing first.")
		"boons":
			Run.data.cinders = 3
			Run.data.boons = {"edge": 1}
			hud.open("boons")
		"quests", "quests-next":
			hud.open("quests")
			if c == "quests-next":
				hud._jr_page = 1
		"players-off", "players-joining", "players-on", "players-alone":
			hud.open("players")
			Online.enabled = c != "players-off"
			Online.connected = c in ["players-on", "players-alone"]
			if c == "players-on":
				Online.players = {"a": {"n": "Ashwalker", "cl": 31, "w": 3, "l": 1, "x": -100.0, "z": 60.0}, "b": {"n": "A very long name indeed", "cl": 7, "tw": true},
					"c": {"n": "Fighter", "cl": 12, "x": 140.0, "z": -40.0, "d": true}, "d": {}}
		"map":
			hud.open("map")
		"map-tower":
			w.is_land = false
			w.ents = _hud_ents(w, false)
			hud.open("map")


## A crafting skill other than smithing that has recipes (the first in the table).
func _hud_other_craft() -> String:
	for sk in Craft.SKILLS:
		if sk != "smithing" and not Craft.recipes_for(sk).is_empty():
			return sk
	return "smithing"


func _hud_shot(vp: SubViewport, hud: WorldHud) -> String:
	hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_MD5)
	hc.update(img.get_data())
	return "%dx%d %s" % [img.get_width(), img.get_height(), hc.finish().hex_encode()]


## What the HUD did: its screen and the state of that screen, what the save gained or lost, and the calls into the world.
## A stick put down where the tap was reads "@tap", so a tap grid's codes stay few.
func _hud_outcome(hud: WorldHud, w: HudWorld, at := Vector2(-1, -1)) -> String:
	var lines: Array = hud._talk.get("lines", [""])
	var parts: PackedStringArray = [hud.screen, hud.tab, str(hud.page), "sell" if hud.sell_mode else "", hud.craft_skill, str(hud._jr_page),
		hud._note if hud._note_age < 2.5 else "", str(hud._stick_touch), str(hud._look_touch), "@tap" if hud._stick_origin == at else _vec(hud._stick_origin), "cap" + _f(hud._caption_age),
		str(hud._talk.get("i", "")), str(lines[0]).left(12), _vec(w.stick), _f(w.cam_yaw), _f(w.look_cool), _f(hud._unstuck_wait)]
	if Run.data.hash() != _hud_base.hash():
		for k in Run.data:
			if str(Run.data[k]) != str(_hud_base.get(k)):
				parts.append("%s=%s" % [k, str(Run.data[k]).left(160)])
	parts.append(",".join(PackedStringArray(w.calls)))
	parts.append(",".join(PackedStringArray(Run.captions)))
	parts.append("online" if Online.enabled else "offline")
	return "|".join(parts)


func _hud_code(sig: String) -> String:
	if not _hud_legend.has(sig):
		_hud_legend[sig] = _hud_legend.size()
	var i: int = _hud_legend[sig]
	var n := HUD_ALPHABET.length()
	return HUD_ALPHABET[i / n] + HUD_ALPHABET[i % n] if i < n * n else "##"


## Each screen tapped at a grid of points 40 px apart, each tap on a fresh copy of the screen; two letters a tap, an
## index into tap_legend. The buttons that reach outside the game are left out ("--"): RENAME and ONLINE (players) and
## QUALITY (map).
func _hud_taps(hud: WorldHud, w: HudWorld) -> Dictionary:
	var out := {}
	var s := hud.size
	for c in HUD_TAPS:
		var rows: PackedStringArray = []
		for y in range(20, int(s.y), 40):
			var row := ""
			for x in range(20, int(s.x), 40):
				if c.begins_with("players") and y < 110 and x > s.x - 500:
					row += "--"
					continue
				_hud_case(hud, w, c, 1)
				if c.begins_with("map") and hud._tap(hud.map._quality_rect()).grow(2).has_point(Vector2(x, y)):
					row += "--"
					continue
				hud._press(0, Vector2(x, y))
				row += _hud_code(_hud_outcome(hud, w, Vector2(x, y)))
			rows.append(row)
		out[c] = rows
	return out


func _hud_key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


## Every key the HUD knows (and one it does not) on each screen it can be pressed on; a key while a duel runs; the
## tower's Unstuck twice in a row.
func _hud_keys(hud: WorldHud, w: HudWorld) -> Dictionary:
	var out := {}
	for c in ["title", "explore", "explore-tower", "bag", "map", "skills", "quests", "talk"]:
		var row: Array = []
		for k in HUD_KEYS:
			_hud_case(hud, w, c, 0)
			hud._input(_hud_key(k))
			row.append(_hud_outcome(hud, w))
		out[c] = row
	_hud_case(hud, w, "explore", 0)
	w.duel = w
	hud._input(_hud_key(KEY_I))
	out["in-duel"] = _hud_outcome(hud, w)
	_hud_case(hud, w, "map-tower", 1)
	var unstuck: Vector2 = hud.map._unstuck_rect().get_center()
	hud._press(0, unstuck)
	var first := _hud_outcome(hud, w)
	hud.open("map")
	hud._press(0, unstuck)
	out["unstuck-twice"] = [first, _hud_outcome(hud, w)]
	return out


func _hud_touch(index: int, pressed: bool, pos: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = pos
	return e


func _hud_drag(index: int, pos: Vector2, rel: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	return e


## The thumb stick and the look drag (touch and drag events), in order on one screen.
func _hud_thumbs(hud: WorldHud, w: HudWorld) -> Array:
	_hud_case(hud, w, "explore", 1)
	var out: Array = []
	var evs: Array = [_hud_touch(0, true, Vector2(150, 560)), _hud_drag(0, Vector2(210, 520), Vector2(60, -40)), _hud_touch(1, true, Vector2(900, 300)),
		_hud_drag(1, Vector2(930, 300), Vector2(30, 0)), _hud_drag(0, Vector2(400, 560), Vector2(190, 40)), _hud_touch(0, false, Vector2(400, 560)),
		_hud_touch(1, false, Vector2(930, 300))]
	for e in evs:
		hud._input(e)
		out.append(_hud_outcome(hud, w))
	# A release while a duel runs still lets go of the stick.
	hud._input(_hud_touch(0, true, Vector2(150, 560)))
	w.duel = w
	hud._input(_hud_touch(0, false, Vector2(150, 560)))
	out.append(_hud_outcome(hud, w))
	return out


## What the robots read off the HUD (overworld_bot.gd, world_bot.gd).
func _hud_helpers(hud: WorldHud, w: HudWorld) -> Dictionary:
	_hud_case(hud, w, "talk-choices", 1)
	var out := {}
	out["buttons"] = hud._buttons()
	out["tracker_lines"] = hud.tracker_lines()
	out["journal_check"] = hud.journal_check()
	out["journal_pages"] = hud.journal_pages()
	out["rows_for"] = [hud.rows_for("A line of words that is long enough to wrap at least once in the box.", 22, 300.0), hud.rows_for("Short.", 22, 300.0)]
	out["text_width"] = hud.text_width("ASHGRAVE", 30)
	out["talk_width"] = [hud.talk_width(true), hud.talk_width(false)]
	out["choice_center"] = [hud.choice_center(0), hud.choice_center(2)]
	return out


## The HUD as the game runs it (its own _process): a change made while a screen is open shows on the next frames
## exactly as a fresh drawing of the same state does.
func _hud_live(vp: SubViewport, hud: WorldHud, w: HudWorld) -> Dictionary:
	var out := {}
	for c in ["bag", "shop", "craft", "store", "skills", "perks", "quests", "bag-note"]:
		_hud_case(hud, w, c, 1)
		hud.set_process(true)
		for i in 3:
			await RenderingServer.frame_post_draw
		match c:
			"bag", "shop":
				Run.data.gold = int(Run.data.gold) + 37
				Run.data.potions = 3
			"craft", "store":
				Run.data.mats[Craft.MATS.keys()[0]] = 1
			"skills", "perks":
				Run.data.skills["smithing"] = int(Run.data.skills.get("smithing", 0)) + 5000
				Run.data.perks[Craft.PERKS.keys()[0]] = true
			"quests":
				Run.data.quests[Quests.ids()[2]] = {"step": 0, "count": 0, "done": false}
				Quests.touch()
			"bag-note":
				hud._note_age = 2.4
		var waited := 0
		while (hud._note_age < 2.6 or waited < 4) and waited < 600:
			await RenderingServer.frame_post_draw
			waited += 1
		hud.set_process(false)
		var live := vp.get_texture().get_image()
		var hc := HashingContext.new()
		hc.start(HashingContext.HASH_MD5)
		hc.update(live.get_data())
		var a := hc.finish().hex_encode()
		hud._clock = 1.25
		var b: String = (await _hud_shot(vp, hud)).get_slice(" ", 1)
		out[c] = "same" if a == b else "differs"
	return out
