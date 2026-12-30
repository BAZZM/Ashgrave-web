extends RefCounted
## What a hall floor looks like: the air and light, the ground, walls, doors, lamps and the plain things (chest, shrine,
## stairs, exit), built in code from the hall's `theme` and the plan (dungeon_plan.gd). Pieces build their own shapes
## with box(), mesh() and mat(). How things are shaped is dungeon_dress.gd's (three kits: water, vault, paper; docs/DUNGEONS.md,
## "Look and content"), and the meshes and shaders are dungeon_look.gd's.
##
## Draws: everything of a floor that stands still is one mesh in up to five draws (solid, ink, water, mist, glow); a door,
## a chest or a shrine is two or three. In the cel look a lamp lights nothing, so its pool is drawn by the solid shader:
## pool() adds, moves or takes away one.

const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const Mesher := preload("res://scripts/dungeon_look.gd")
const Dress := preload("res://scripts/dungeon_dress.gd")
const MAX_LAMPS := 8
## Spacing at which a surface's edges are sampled for walls, and the longest wall piece on a slope.
const WALL_RES := 0.1
const SLOPE_RUN := 10

## The colours a hall's `theme` may set, over its kit's (dungeon_dress.gd KITS).
const THEME := {"kit": "plain", "gold": Color("#D9A441"), "light": Color("#FFB347"), "seal": Color("#3FE0B0"), "paper": Color("#EFE7D2"), "ink": Color("#14151F"),
	"red": Color("#E2402E"), "pine": Color("#54805F"), "moon": Color("#A9C2F2"), "amb": Color(0.36, 0.36, 0.52), "wall": 4.5}

## Metres: past two open rooms a door is not made out.
const DOOR_SEEN := 40.0

var dg: Node3D
var theme := {}
var _env: Environment
var _mats := {}
var _doors := {}
var _dress: Dress
var _lean := false
## Rooms that lie under another (the under-floors).
var _under := {}
## key -> [Vector3, reach, Color]: the pools of light on this floor, the first Mesher.MAX_POOLS of them drawn.
var _pools := {}


func _init(dungeon: Node3D) -> void:
	dg = dungeon


func make_theme(from: Dictionary) -> Dictionary:
	theme = THEME.duplicate()
	theme.merge(Dress.KITS.get(from.get("kit", "plain"), Dress.KITS.plain), true)
	theme.merge(from, true)
	theme.merge(Dress.TINTS.get(str(theme.get("tint", "")), {}), true)
	_lean = Look.lean()
	theme["name"] = dg.place_name()
	theme["special"] = ""
	return theme


## A material of this hall by the name of its colour in the theme: "stone", "floor", "wood", "gold", "seal", "moon"
## and "light" (these glow), "paper", "ink", "red", "pine", "dark" (flat, unlit). One of each, shared by the floor: a piece that changes one takes Mats.copy.
## The cel look turns every colour made in Mats to its greys; a hall keeps its own (indigo, amber, jade).
func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var c: Color = theme.get(key, theme.sky_top if key == "dark" else theme.stone)
	var m: StandardMaterial3D
	if key == "dark":
		m = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": c, "cull_mode": BaseMaterial3D.CULL_DISABLED})
		m.albedo_color = c
	elif key in ["seal", "light", "moon"]:
		m = Mats.fresh({"albedo_color": Color.BLACK, "roughness": 1.0})
		m.emission_enabled = true
		m.emission = c
	else:
		m = Mats.fresh({"albedo_color": c, "roughness": 0.9})
		m.albedo_color = c if Look.cel() else c.darkened(0.45)
	_mats[key] = m
	return m


func mesh(m: Mesh, parent: Node3D, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi


func box(parent: Node3D, size: Vector3, pos: Vector3, material: String) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(b, parent, pos, mat(material))


## Modelled pieces (docs/DUNGEONS.md) as one mesh under `parent`: `files` is [[file, transform], ...]. False on the phone
## tier, or when one is not there; the caller then builds its boxes. The ink line is a draw call of its own: `ink` false for
## what stands many times in a view. `posts` are plain boxes in the wood's colour, [[size, at], ...], in the same mesh.
func models(parent: Node3D, files: Array, ink := true, posts: Array = []) -> bool:
	var m := _mesher()
	var d := Dress.new(m, theme, _lean)
	for f: Array in files:
		if not d.put(str(f[0]), f[1], ink):
			return false
	for b: Array in posts:
		m.box(b[0], b[1], Dress.shade(theme.wood, 1.25), ink)
	m.commit(parent, _look_mats())
	return true


## One modelled part that is lit or put out by its material (an eye, a gong, a flame), or null.
func shape(file: String) -> Mesh:
	return Mesher.shape(file) if Run.quality_allows("models") else null


# ---------------------------------------------------------------- the air

## The tower's (world.gd _build_env), in this hall's colours.
func environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = theme.sky_top
	sky_mat.sky_horizon_color = theme.sky_low
	sky_mat.ground_bottom_color = theme.sky_top
	sky_mat.ground_horizon_color = (theme.sky_low as Color).darkened(0.3)
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	Run.quality_tune_sky(sky)
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = theme.amb
	env.ambient_light_energy = 0.4
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = theme.fog
	env.fog_density = 0.03
	var we := WorldEnvironment.new()
	we.environment = env
	dg.add_child(we)
	_env = env
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, 140, 0)
	moon.light_color = Color(0.7, 0.78, 1.0)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 24.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	Run.quality_tune_light(moon)
	dg.add_child(moon)


func after_camera() -> void:
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0, 2.6, 0.6)
	lantern.light_color = Color(1.0, 0.92, 0.8)
	lantern.light_energy = 1.3
	lantern.omni_range = 7.0
	Look.coal(lantern)
	dg.hero.add_child(lantern)
	Look.indoors(dg, dg.cam, _env if Look.on() else null, false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hall-cam="):
			# Pictures: a camera of its own at x,y,z looking yaw,pitch degrees (tools: check.js --probe ... --shots=DIR).
			var v := a.trim_prefix("--hall-cam=").split_floats(",")
			var c := Camera3D.new()
			c.fov = 65.0
			dg.add_child(c)
			c.position = Vector3(v[0], v[1], v[2])
			c.rotation_degrees = Vector3(v[4], v[3], 0)
			c.make_current()
			dg.set_meta("hall_cam", c)


# ---------------------------------------------------------------- the ground and the walls

func geometry() -> void:
	var plan: RefCounted = dg.plan
	var l := _mesher()
	_dress = Dress.new(l, theme, _lean)
	var under := _under
	for a: Dictionary in plan.rooms.values():
		for b: Dictionary in plan.rooms.values():
			if a != b and float(a.y) < float(b.y) - 2.0 and (a.rect as Rect2).intersects(b.rect):
				under[a.id] = true
	var part := 0
	for s: Dictionary in plan.surfs:
		var rd: Dictionary = plan.rooms[s.room].data if s.room != "" else {}
		l.dim = _dim(s.room)
		if s.room == "":
			part += 1
		_slab(s, 0.0 if s.room != "" else 0.012 + 0.004 * (part % 3))
		if not (s.beam or (s.room != "" and not bool(rd.get("floor", true)))):
			_walls(s)
	for link: Dictionary in plan.links.values():
		if link.kind == "way":
			_portals(link)
		if not (link.door as Dictionary).is_empty():
			_door(link)
	for room: Dictionary in plan.rooms.values():
		l.dim = _dim(room.id)
		_room(room, under.has(room.id))
		if not under.has(room.id) and room.data.get("floor", true) and float(room.data.get("wall", theme.wall)) > 5.6 and minf(room.rect.size.x, room.rect.size.y) >= 13.0:
			_dress.inlay(room.rect, float(room.y))
	l.dim = 1.0
	for i in plan.posts.size():
		_dress.pillar(plan.posts[i][0], plan.posts[i][1], plan.posts[i][2], i, plan.POST)
	_lamps()
	l.commit(dg, _look_mats())
	for p: Array in _dress.pools:
		_pools["d%d" % _pools.size()] = p
	_show_pools()
	_dress = null


## A dark room (the law, or `"dark": true` in its data) is built in deeper colours and hung with no lanterns.
func _is_dark(room: String) -> bool:
	return room != "" and (dg.plan.rooms[room].laws.has("dark") or bool(dg.plan.rooms[room].data.get("dark", false)))


func _dim(room: String) -> float:
	return 0.62 if _is_dark(room) else 1.0


func _mesher() -> Mesher:
	var l := Mesher.new()
	l.inked = Look.cel() and not _lean
	return l


## The dressed meshes' materials, one of each for the floor.
func _look_mats() -> Dictionary:
	if not _mats.has("~solid"):
		for k in ["solid", "glow", "mist", "water"]:
			_mats["~" + k] = Mesher.material(k)
		_mats["~hull"] = Mesher.material("hull")
		(_mats["~hull"] as ShaderMaterial).set_shader_parameter("width", 0.022)
		(_mats["~hull"] as ShaderMaterial).set_shader_parameter("far_k", 3.2)
		(_mats["~mist"] as ShaderMaterial).set_shader_parameter("tint", (theme.fog as Color).lightened(0.32))
		(_mats["~water"] as ShaderMaterial).set_shader_parameter("sheen", theme.wall_c)
	return {"solid": _mats["~solid"], "glow": _mats["~glow"], "mist": _mats["~mist"], "water": _mats["~water"], "hull": _mats["~hull"]}


## A pool of light on the floor and walls round a place, in two flat bands: a lantern lit, a moving flame. Call it again
## with the same key to move it; unpool() puts it out. (The floor's own lamps are keyed "lamp0", "lamp1", ...)
func pool(key: String, at: Vector3, reach := 4.5, color: Color = theme.light) -> void:
	_pools[key] = [at, reach, color]
	_show_pools()


func unpool(key: String) -> void:
	if _pools.erase(key):
		_show_pools()


func _show_pools() -> void:
	var at := PackedVector4Array()
	var col := PackedColorArray()
	var most := Mesher.MAX_POOLS if not _lean else 9
	# What a piece lit comes first, then the stands, then what hangs.
	var keys := _pools.keys()
	keys.sort_custom(func(a, b): return _rank(a) < _rank(b))
	for k in keys:
		if at.size() >= most:
			break
		var p: Array = _pools[k]
		at.append(Vector4(p[0].x, p[0].y, p[0].z, p[1]))
		col.append(p[2])
	var n := at.size()
	at.resize(Mesher.MAX_POOLS)
	col.resize(Mesher.MAX_POOLS)
	for m in ["solid", "water"]:
		var sm: ShaderMaterial = _look_mats()[m]
		sm.set_shader_parameter("n_pool", n)
		sm.set_shader_parameter("pool_at", at)
		sm.set_shader_parameter("pool_col", col)


## What hides the hero from the camera is not drawn (dungeon_look.gd CUT); `on` 0: all of it is, for a duel's own camera.
func see_through(hero: Vector3, eye: Vector3, back: Vector3, cuts: Dictionary, on: float) -> void:
	for m in ["solid", "hull"]:
		var sm: ShaderMaterial = _look_mats()[m]
		# The wall's own dress (posts, scrolls, a rail) stands a little out from its face.
		sm.set_shader_parameter("cut_a", Vector4(cuts.x[0], 0.0, cuts.x[0] * cuts.x[1] - 0.3, cuts.x[2] * on))
		sm.set_shader_parameter("cut_b", Vector4(0.0, cuts.z[0], cuts.z[0] * cuts.z[1] - 0.3, cuts.z[2] * on))
		sm.set_shader_parameter("cut_hero", Vector4(hero.x, hero.y, hero.z, on))
		sm.set_shader_parameter("cut_eye", eye)
		sm.set_shader_parameter("cut_back", Vector2(back.x, back.z))
	if on > 0.0:
		_out_of_sight()


## The same for a duel's own camera: the posts and lintels on its line to the foe it looks at, and all that stands nearer
## to it than the hero does.
func see_duel(foe: Vector3, eye: Vector3, hero: Vector3) -> void:
	var n := Vector2(eye.x - hero.x, eye.z - hero.z).normalized()
	for m in ["solid", "hull"]:
		var sm: ShaderMaterial = _look_mats()[m]
		sm.set_shader_parameter("cut_a", Vector4(n.x, n.y, n.dot(Vector2(hero.x, hero.z)) + 0.7, 1.0))
		sm.set_shader_parameter("cut_b", Vector4(0.0, 1.0, 0.0, 0.0))
		sm.set_shader_parameter("cut_hero", Vector4(foe.x, minf(foe.y, hero.y), foe.z, 1.0))
		sm.set_shader_parameter("cut_eye", eye)
		sm.set_shader_parameter("cut_back", n)


## Doors and pieces of rooms behind shut doors, or further than FAR from the hero in another room, are not drawn: the rule
## dungeon.gd has for figures (_in_sight), for the fittings. Asked again every few frames.
const FAR := 32.0
var _sight_n := 0
var _unseen := {}


func _out_of_sight() -> void:
	_sight_n += 1
	if _sight_n % 4 != 1:
		return
	var shown: Dictionary = dg._in_sight()
	for id: String in _doors:
		var l: Dictionary = dg.plan.links[id]
		_seen_if(_doors[id], l.a == dg.room or l.b == dg.room or ((shown.has(l.a) or shown.has(l.b)) and (_doors[id] as Node3D).position.distance_to(dg.hero_pos) < FAR))
	for p: Node3D in dg.pieces.values():
		_seen_if(p, p.room == dg.room or (shown.has(p.room) and p.position.distance_to(dg.hero_pos) < FAR))


## Hidden here is shown again here; what something else has hidden (door_hide) stays so.
func _seen_if(n: Node3D, on: bool) -> void:
	if on and _unseen.has(n):
		_unseen.erase(n)
		n.visible = true
	elif not on and n.visible:
		_unseen[n] = true
		n.visible = false


func _rank(key: String) -> int:
	return 2 if key.begins_with("d") and key.substr(1).is_valid_int() else (1 if key.begins_with("lamp") else 0)


## What stands or hangs in a room: beams, lanterns, charms, water, mist, and what its data names (`water` a depth, `moon`
## [dx, dz, radius], `pines` [[dx, dz, yaw, size], ...], `open` true for no beams).
func _room(room: Dictionary, under: bool) -> void:
	var d: Dictionary = room.data
	var r: Rect2 = room.rect
	var y := float(room.y)
	var walk: bool = not bool(d.get("floor", true))
	if d.has("water"):
		_dress.l.water(r, y + float(d.water))
		if not _is_dark(room.id):
			_dress.lilies(r, y + float(d.water))
	elif under:
		_dress.l.mist(r, y + 0.4, 0.34)
		if not _lean:
			_dress.l.mist(r, y + 0.85, 0.2)
	if under:
		return
	_dress.overhead(room.id, r, y, float(theme.wall) if walk else float(d.get("wall", theme.wall)), _is_dark(room.id), bool(d.get("open", false)))
	if d.has("moon"):
		var c := r.get_center() + Vector2(float(d.moon[0]), float(d.moon[1]))
		var low: float = dg.plan.ground(c, y)
		if low == -INF:
			low = y
		_dress.moon(Vector3(c.x, low, c.y), float(d.moon[2]), y + float(theme.wall) - low + 1.0)
	for p: Array in d.get("pines", []):
		var c := r.get_center() + Vector2(float(p[0]), float(p[1]))
		_dress.pine(Vector3(c.x, y, c.y), Vector3.BACK.rotated(Vector3.UP, deg_to_rad(float(p[2]))), float(p[3]))


## What a surface is made of: its own `look`, or what the kit lays there.
func look_of(s: Dictionary) -> String:
	var look := str(s.look)
	if look != "":
		return look
	var r: Rect2 = s.rect
	if s.beam and minf(r.size.x, r.size.y) <= 0.95:
		return "log"
	if s.beam or (s.room != "" and not bool(dg.plan.rooms[s.room].data.get("floor", true))):
		return "deck"
	if _under.has(s.room) or theme.kit in ["vault", "moor", "glass"]:
		return "stone"
	return "tatami" if theme.kit == "paper" and s.room != "" else "plank"


## What a step on it sounds of (sfx.gd step).
func step_sound(s: Dictionary) -> String:
	if s.is_empty():
		return "stone"
	if not s.beam and s.room != "" and dg.plan.rooms[s.room].data.has("water"):
		return "stone"
	return "wood" if look_of(s) in ["log", "deck", "plank", "wood", "paper", "tatami", "none"] else "stone"


func _slab(s: Dictionary, sink: float) -> void:
	var plan: RefCounted = dg.plan
	var r: Rect2 = s.rect
	var rd: Dictionary = plan.rooms[s.room].data if s.room != "" else {}
	var strip: bool = s.room != "" and not bool(rd.get("floor", true))
	var look := look_of(s)
	if look == "none":
		return  # drawn by a piece (a floor that tears)
	if s.axis != "":
		_dress.stairs(s)
	else:
		_dress.ground(r, s.y - sink, look, strip or s.beam)
	if strip or s.beam:
		var c := r.get_center()
		var low: float = plan.ground(c, float(s.y) - 1.0)
		if look != "log" and s.axis == "" and low != plan.NONE:
			_dress.piles(r, s.y, low)
	if s.rail and s.axis == "":
		_dress.rail(r, s.y)


## The frames at both ends of a passage: where its first and last floors meet the rooms.
func _portals(link: Dictionary) -> void:
	var plan: RefCounted = dg.plan
	var parts: Array = link.data.get("floors", [link.data] if link.data.has("rect") else [])
	for p: Dictionary in parts:
		var r: Rect2 = plan.rect_of(p.rect)
		for room: String in [link.a, link.b]:
			var rr: Rect2 = plan.rooms[room].rect
			var ry := float(plan.rooms[room].y)
			if not r.grow(0.02).intersects(rr):
				continue
			var cut := r.intersection(rr)
			var along_x := cut.size.x > cut.size.y
			var c := r.get_center()
			var at := Vector2(c.x, rr.position.y if c.y < rr.get_center().y else rr.end.y) if along_x else Vector2(rr.position.x if c.x < rr.get_center().x else rr.end.x, c.y)
			if absf(plan.ground(at, ry + 0.4) - ry) > 0.5:
				continue
			var tall := float(plan.rooms[room].data.get("wall", theme.wall))
			_dress.l.dim = _dim(room)
			_dress.portal(Vector3(at.x, ry, at.y), along_x, r.size.x if along_x else r.size.y, minf(tall, float(theme.wall)), not (link.door as Dictionary).is_empty(), plan.door_h)
	_dress.l.dim = 1.0


func _edge_point(r: Rect2, edge: int, along: float, out: float) -> Vector2:
	match edge:
		0: return Vector2(r.position.x + along, r.position.y - out)
		1: return Vector2(r.position.x + along, r.end.y + out)
		2: return Vector2(r.position.x - out, r.position.y + along)
	return Vector2(r.end.x + out, r.position.y + along)


## The walls of a surface, where the plan stops a body: along an edge with nothing beyond it, a wall of the room's
## height; with only a higher surface beyond, the face of that; with a lower one, nothing (an open ledge).
func _walls(s: Dictionary) -> void:
	var plan: RefCounted = dg.plan
	var tall := float(theme.wall)
	if s.room != "":
		tall = float(plan.rooms[s.room].data.get("wall", tall))
	for edge in 4:
		var r: Rect2 = s.rect
		var length := r.size.x if edge < 2 else r.size.y
		var n := int(ceil(length / WALL_RES))
		var h := length / n
		var start := -1
		var was := 0.0
		for k in n + 1:
			var top := 0.0
			if k < n:
				top = _wall_top(s, _edge_point(r, edge, (k + 0.5) * h, 0.01), plan.height(s, _edge_point(r, edge, (k + 0.5) * h, -0.01)), tall)
			var cut: bool = s.axis != "" and start >= 0 and k - start >= SLOPE_RUN
			if start >= 0 and (absf(top - was) > (0.6 if s.axis != "" else 0.01) or cut):
				_wall_piece(s, edge, start * h, k * h, was, tall)
				start = -1
			if start < 0 and top != 0.0:
				start = k
				was = top


## The height (world y) a wall at `q` rises to, 0 for none. (A wall that would end at exactly 0 is told as 0.001.)
func _wall_top(s: Dictionary, q: Vector2, y: float, tall: float) -> float:
	var plan: RefCounted = dg.plan
	if plan.ground(q, y) != plan.NONE:
		return 0.0
	var above: float = plan.ceiling(q, y)
	var top := y + tall if above == INF else above - 0.26
	return top if absf(top) > 0.001 else 0.001


func _wall_piece(s: Dictionary, edge: int, a0: float, a1: float, top: float, tall: float) -> void:
	var plan: RefCounted = dg.plan
	var r: Rect2 = s.rect
	var low := minf(plan.height(s, _edge_point(r, edge, a0, 0.0)), plan.height(s, _edge_point(r, edge, a1, 0.0)))
	var thick := 0.7
	for i in range(1, 8):
		for a in [a0 + 0.02, (a0 + a1) * 0.5, a1 - 0.02]:
			for o: Dictionary in plan.surfs:
				if o != s and absf(plan.height(o, (o.rect as Rect2).get_center()) - low) < 3.0 and (o.rect as Rect2).has_point(_edge_point(r, edge, a, i * 0.1)):
					thick = minf(thick, maxf(i * 0.1 - 0.05, 0.05))
	if top - low < 0.05:
		return
	var p := _edge_point(r, edge, a0, 0.0)
	var along := Vector3.RIGHT if edge < 2 else Vector3.BACK
	var out: Vector3 = [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT][edge]
	_dress.wall(Vector3(p.x, low, p.y), along, out, a1 - a0, top - low, thick, minf(tall, float(theme.wall)))


# ---------------------------------------------------------------- doors and lamps

## A door: two leaves that slide apart into the walls, held by a jade seal; or, with `"look": "gate"`, a lattice of timbers
## that is drawn up into the lintel.
func _door(l: Dictionary) -> void:
	var r: Rect2 = l.door.rect
	var h := float(l.door.h)
	var wide_x := r.size.x > r.size.y
	var w := maxf(r.size.x, r.size.y)
	var node := Node3D.new()
	node.position = Vector3(r.get_center().x, l.door.y, r.get_center().y)
	if not wide_x:
		node.rotation.y = PI * 0.5
	dg.add_child(node)
	_doors[l.id] = node
	if str(l.data.door.get("look", "")) == "gate":
		var g := _mesher()
		var gate := Node3D.new()
		gate.name = "Gate"
		gate.position.y = h
		node.add_child(gate)
		if models(gate, [["hall_gate", Transform3D(Basis.from_scale(Vector3(w / 2.4, h / 3.2, 1)), Vector3.ZERO)]]):
			return
		var n := maxi(3, int(round(w / 0.42)))
		for i in n + 1:
			g.box(Vector3(0.15, h, 0.15), Vector3((float(i) / n - 0.5) * (w - 0.2), -h * 0.5, 0), theme.wood)
		for y in 4:
			g.box(Vector3(w, 0.17, 0.2), Vector3(0, -h * (0.1 + y * 0.26), 0), Dress.shade(theme.wood, 0.8))
		g.box(Vector3(w, 0.3, 0.26), Vector3(0, -h + 0.15, 0), Dress.shade(theme.gold, 0.6))
		g.commit(gate, _look_mats())
		return
	for s: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.name = "L" if s < 0.0 else "R"
		node.add_child(leaf)
		# The kits of stone keep their solid leaves. The right leaf is the left one turned round.
		if not theme.kit in ["vault", "moor", "glass"]:
			var size := Basis.from_scale(Vector3(w / 2.4, h / 3.2, 1))
			if models(leaf, [["hall_door_l", Transform3D(size if s < 0.0 else size * Basis(Vector3.UP, PI), Vector3.ZERO)]]):
				continue
		var m := _mesher()
		var hw := w * 0.5
		var c: Color = theme.trim if not theme.kit in ["vault", "moor", "glass"] else theme.wood
		m.box(Vector3(hw - 0.02, h, 0.1), Vector3(s * hw * 0.5, h * 0.5, 0), c)
		for f: float in [-1.0, 1.0]:
			var out: Vector3 = Vector3.BACK * f
			var right := Vector3.RIGHT * f
			if theme.kit in ["vault", "moor", "glass"]:
				for y in [0.45, 1.6, 2.75]:
					m.box(Vector3(hw - 0.06, 0.14, 0.05), Vector3(s * hw * 0.5, y, f * 0.07), Dress.shade(theme.gold, 0.7), false)
			else:
				m.quad(Vector3(s * hw * 0.5, h * 0.56, 0) + out * 0.055, right * (hw * 0.5 - 0.14), Vector3.UP * (h * 0.38), theme.paper if theme.kit != "water" else Color("#93A9D8"), 0.4)
				for i in (3 if not _lean else 1):
					m.box(Vector3(0.03, h * 0.76, 0.04), Vector3(s * hw * (0.25 + 0.25 * i), h * 0.56, f * 0.06), c, false)
					m.box(Vector3(hw - 0.28, 0.03, 0.04), Vector3(s * hw * 0.5, h * (0.36 + 0.2 * i), f * 0.06), c, false)
		m.commit(leaf, _look_mats())
	var seal := Node3D.new()
	seal.name = "Seal"
	seal.position.y = h * 0.52
	var big := clampf(h / 3.2, 1.0, 1.5)
	node.add_child(seal)
	if models(seal, [["hall_door_seal", Transform3D(Basis.from_scale(Vector3(big, big, 1)), Vector3.ZERO)]]):
		return
	var sm := _mesher()
	var d := Dress.new(sm, theme, _lean)
	for f: float in [-1.0, 1.0]:
		var o: Vector3 = Vector3.BACK * f * 0.09
		sm.box(Vector3(0.44, 1.15, 0.02), o, theme.paper, true, 0.35)
		d.seal(o * 1.25, Vector3.RIGHT * f, 0.3)
	sm.commit(seal, _look_mats())


## A door opens or shuts: its leaves slide, or its gate is drawn up.
func door_moves(link: String, open: bool, at_once: bool) -> void:
	var node: Node3D = _doors.get(link)
	if node == null:
		return
	var tw: Tween = null if at_once else dg.create_tween().set_trans(Tween.TRANS_QUAD).set_parallel()
	var move := func(n: Node3D, prop: String, v: Variant) -> void:
		if tw == null:
			n.set_indexed(prop, v)
		else:
			tw.tween_property(n, prop, v, 0.5)
	if node.has_node("Gate"):
		move.call(node.get_node("Gate"), "scale:y", 0.09 if open else 1.0)
		return
	var r: Rect2 = dg.plan.links[link].door.rect
	var hw := maxf(r.size.x, r.size.y) * 0.5
	move.call(node.get_node("L"), "position:x", -hw + 0.06 if open else 0.0)
	move.call(node.get_node("R"), "position:x", hw - 0.06 if open else 0.0)
	move.call(node.get_node("Seal"), "scale", Vector3.ONE * (0.001 if open else 1.0))


## Only the doors of the rooms in sight (dungeon.gd _in_sight) and within DOOR_SEEN of the hero are drawn; a seal that is
## broken is not.
func doors_seen(rooms: Dictionary) -> void:
	for link: String in _doors:
		var l: Dictionary = dg.plan.links[link]
		var node: Node3D = _doors[link]
		node.visible = (rooms.has(l.a) or rooms.has(l.b)) and node.position.distance_to(dg.hero_pos) < DOOR_SEEN and not node.has_meta("hidden")
		if node.has_node("Seal"):
			(node.get_node("Seal") as Node3D).visible = node.get_node("Seal").scale.x > 0.01


## A door held part way up, `k` 0 (shut) to 1 (drawn up): a gate on a chain (dungeon_piece_gate.gd). Its facts open it for good.
func door_lift(link: String, k: float) -> void:
	var node: Node3D = _doors.get(link)
	if node == null:
		return
	if node.has_node("Gate"):
		(node.get_node("Gate") as Node3D).scale.y = lerpf(1.0, 0.09, k)
	else:
		node.position.y = float(dg.plan.links[link].door.y) + (float(dg.plan.links[link].door.h) + 0.3) * 0.9 * k


## A piece stands in this doorway in place of the door's own leaves (rubble, roots).
func door_hide(link: String) -> void:
	if _doors.has(link):
		(_doors[link] as Node3D).visible = false
		(_doors[link] as Node3D).set_meta("hidden", true)


## Lamps: a room's `lamps` ([dx, dz] each), or one in its corner. The first MAX_LAMPS of the floor are lit.
func _lamps() -> void:
	var n := 0
	for room: Dictionary in dg.plan.rooms.values():
		var spots: Array = room.data.get("lamps", [])
		if not room.data.has("lamps") and room.data.get("floor", true) and not _is_dark(room.id):
			spots = [[-(room.rect as Rect2).size.x * 0.5 + 0.7, -(room.rect as Rect2).size.y * 0.5 + 0.7]]
		for at: Array in spots:
			if n >= MAX_LAMPS:
				push_warning("Hall %s: more than %d lamps on floor %d" % [dg.id, MAX_LAMPS, dg.floor_n])
				return
			var p: Vector3 = dg.plan.spot(room.id, at)
			var grand: bool = float(theme.wall) > 5.6
			_dress.stand(p, 1.35 if grand else 1.0)
			_pools["lamp%d" % n] = [p + Vector3(0, 1.9 if grand else 1.4, 0), 7.5 if grand else 5.2, theme.light]
			n += 1
			if not Look.cel():
				var l := OmniLight3D.new()
				l.position = p + Vector3(0, 2.0, 0)
				l.light_color = theme.light
				l.light_energy = 2.8
				l.omni_range = 8.0
				dg.add_child(l)


func _boxed_chest(l: Mesher, d: Dress, body: Color, vault: bool) -> void:
	l.box(Vector3(1.1, 0.5, 0.7), Vector3(0, 0.33, 0), body)
	l.box(Vector3(1.18, 0.2, 0.78), Vector3(0, 0.68, 0), Dress.shade(body, 1.3))
	for x in [-0.42, 0.42]:
		l.box(Vector3(0.1, 0.72, 0.8), Vector3(x, 0.4, 0), theme.gold, false)
	if vault:
		d.seal(Vector3(0, 0.5, 0.41), Vector3.RIGHT, 0.2)
	else:
		l.box(Vector3(0.2, 0.2, 0.06), Vector3(0, 0.55, 0.38), theme.gold, false)


# ---------------------------------------------------------------- chest, shrine, stairs, exit

## The figure of an entity that is not a foe; sets its label and height.
func entity(e: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.position = e.pos
	node.rotation.y = deg_to_rad(float(e.data.get("yaw", 0.0)))
	dg.add_child(node)
	var name_ := ""
	var l := _mesher()
	var d := Dress.new(l, theme, _lean)
	match e.type:
		"chest":
			var vault: bool = e.data.get("vault", false)
			name_ = "Vault" if vault else "Chest"
			e.height = 1.4
			var body: Color = theme.trim if vault else theme.wood
			if d.put("hall_chest") and d.put("hall_chest_lid", Transform3D(Basis.IDENTITY, Vector3(0, 0.575, -0.37))):
				if vault:
					d.seal(Vector3(0, 0.36, 0.41), Vector3.RIGHT, 0.2)
			else:
				_boxed_chest(l, d, body, vault)
		"shrine":
			name_ = "Shrine"
			e.height = 2.4
			l.box(Vector3(1.5, 0.22, 1.1), Vector3(0, 0.11, 0), theme.stone)
			l.box(Vector3(1.1, 0.3, 0.8), Vector3(0, 0.37, 0), Dress.shade(theme.stone, 0.85))
			l.box(Vector3(0.72, 0.85, 0.5), Vector3(0, 0.95, -0.05), Dress.shade(theme.wood, 1.1))
			l.box(Vector3(0.44, 0.6, 0.03), Vector3(0, 0.95, 0.21), theme.ink, false)
			d.seal(Vector3(0, 0.98, 0.235), Vector3.RIGHT, 0.19)
			for s: float in [-1.0, 1.0]:
				l.box(Vector3(0.09, 0.95, 0.09), Vector3(s * 0.42, 0.98, 0.3), Dress.RED)
				l.box(Vector3(0.75, 0.09, 1.05), Vector3(s * 0.32, 1.56, 0), Dress.shade(theme.trim, 1.3), true, 0.0, Basis(Vector3.BACK, -s * 0.5))
				d.lantern(Vector3(s * 0.62, 0.95, 0.35), 0.7, true, 0.35)
			l.box(Vector3(0.14, 0.14, 1.2), Vector3(0, 1.76, 0), Dress.RED)
			d.charms(Vector3(-0.44, 1.38, 0.37), Vector3(0.44, 1.38, 0.37))
		"stairs", "exit":
			name_ = "Stairs" if e.type == "stairs" else "Way out"
			var tall := 1.0 if float(theme.wall) < 5.6 else 1.4
			node.scale = Vector3.ONE * tall
			e.height = 3.2 * tall
			for s: float in [-1.0, 1.0]:
				l.turned(Transform3D(Basis(Vector3.BACK, s * 0.04), Vector3(s * 1.25, 0, 0)), [[0.2, 0.0], [0.2, 0.3], [0.16, 0.31], [0.14, 3.1]], 8, [theme.ink, theme.ink, Dress.RED])
				l.box(Vector3(1.1, 0.24, 0.36), Vector3(s * 1.35, 3.27, 0), theme.ink, true, 0.0, Basis(Vector3.BACK, s * 0.13))
			l.box(Vector3(2.0, 0.24, 0.36), Vector3(0, 3.22, 0), theme.ink)
			l.box(Vector3(2.9, 0.18, 0.2), Vector3(0, 2.68, 0), Dress.RED)
			if not _lean:
				d.charms(Vector3(-1.1, 2.6, 0.12), Vector3(1.1, 2.6, 0.12))
			if e.type == "stairs":
				# Steps going down into the dark, drawn on the air: each lower and darker than the last.
				for i in 6:
					var k := i / 6.0
					l.quad(Vector3(0, 0.05 + 0.36 * i, 0.02 - 0.03 * i), Vector3(1.02 - k * 0.3, 0, 0), Vector3(0, 0.21, 0), (theme.ink as Color).lerp(theme.stone, 0.5 * (1.0 - k) * (1.0 - k)), 1.0)
				l.quad(Vector3(0, 1.3, -0.2), Vector3(1.1, 0, 0), Vector3(0, 1.32, 0), theme.ink, 1.0)
				l.quad(Vector3(0, 1.3, -0.22), Vector3(-1.1, 0, 0), Vector3(0, 1.32, 0), theme.ink, 1.0)
			else:
				for f: float in [-1.0, 1.0]:
					l.quad(Vector3(0, 1.3, f * 0.02), Vector3(f * 1.1, 0, 0), Vector3(0, 1.32, 0), theme.moon, 1.0)
					l.poly(Vector3(0.35 * f, 1.9, f * 0.03), Vector3(f, 0, 0), Vector3.UP, range(12).map(func(i): return Vector2.from_angle(TAU * i / 12.0) * 0.36), theme.paper, 1.0)
	l.commit(node, _look_mats())
	if e.label == "":
		e.label = name_
	return node
