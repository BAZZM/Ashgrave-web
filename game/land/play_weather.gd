extends RefCounted
## Each region's own weather (docs/WEATHER.md): a blossom wind, a fox's wedding, a mist with somebody walking in it, and so
## on. Which, when and which way the wind blows come from the clock on the wall, so two players in one region have the same.
## One of play.gd's kinds. What it is drawn with is weather_parts.gd. It is hidden in a fight and while a page is open.
## `--weather=ID` (or ID:0.7, how far through) holds one for a picture or a test.

const Play := preload("res://land/play.gd")
const Parts := preload("res://land/weather_parts.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")

## The time is cut into SLOTs; each may have a weather, which begins with it and lasts LONG of its seconds.
const SLOT := 200.0
const LONG := 105.0
## Of a hundred slots, how many have one.
const OFTEN := 62
## What each region has; one written twice comes twice as often. `aurora` is for the night, and by day another of the list comes.
const LANDS := {
	"village": ["rain", "petals"], "meadow": ["petals", "petals", "rain"], "forest": ["fox", "fox", "rain"], "marsh": ["mist", "mist", "rain"],
	"quarry": ["devils"], "ruins": ["charms"], "ashlands": ["aurora", "embers"], "spa": ["petals", "rain"], "dale": ["rain", "petals", "fox"],
	"strid": ["fox", "rain"], "edge": ["pages", "bells"], "nab": ["snow"], "brim": ["devils", "rain"], "cove": ["hail"], "moor": ["bells", "bells", "rain"],
}
## name: the banner as it comes. says: one line, the first time ever. air: the fog's colour, how far to it, how much thicker,
## how far the sky goes the same way, and the light (1 is as it was). wind: metres a second, and how fast things fall.
const KINDS := {
	"rain": {"name": "Rain", "air": ["#59646B", 0.35, 0.002, 0.3, 0.9], "wind": [1.5, 0.0],
		"says": "Rain. The fish can't tell where the river stops, and bite at owt."},
	"petals": {"name": "A blossom wind", "air": ["#E3B9C6", 0.28, 0.001, 0.25, 1.04], "wind": [7.5, -0.7],
		"says": "A blossom wind. There isn't a cherry tree for miles. Best not to ask."},
	"fox": {"name": "A fox's wedding", "air": ["#F0C987", 0.5, 0.001, 0.5, 1.14], "wind": [2.0, 0.0],
		"says": "Rain and sun at once: somewhere a fox is getting wed. Watch all you like. Don't go up to them."},
	"mist": {"name": "The walking mist", "air": ["#A9BFC6", 0.7, 0.02, 0.75, 0.95], "wind": [1.1, 0.0],
		"says": "You can't see your own feet. Nobody else can see the rest of you either, from any way off."},
	"devils": {"name": "Stone devils", "air": ["#C9B48A", 0.35, 0.002, 0.3, 0.97], "wind": [4.5, 0.3],
		"says": "Stone devils. They pick up whatever's lying about, and they've never once put it back where it was."},
	"embers": {"name": "A warm wind off the tower", "air": ["#6B3E6E", 0.4, 0.002, 0.35, 0.95], "wind": [3.0, 1.4],
		"says": "A warm wind off the tower. It smells of somebody else's supper."},
	"charms": {"name": "Loose charms", "air": ["#8E8FC4", 0.35, 0.001, 0.3, 0.95], "wind": [6.5, -0.25],
		"says": "Every charm in Kingsrubble has come unstuck at once. Whatever they were holding shut is having a lovely time."},
	"pages": {"name": "Loose pages", "air": ["#A9A6B8", 0.3, 0.001, 0.3, 0.95], "wind": [7.0, -0.25],
		"says": "Somebody at the Parsonage has left a window open. That's chapter nine. That's most of chapter ten."},
	"bells": {"name": "The bell wind", "air": ["#C2A9CE", 0.3, 0.001, 0.3, 1.0], "wind": [10.0, -0.5],
		"says": "The bell wind. It has everybody's hat off in the end. Go the way the bells point and you'll find where it puts them."},
	"snow": {"name": "Snow-light", "air": ["#DCE6F2", 0.5, 0.003, 0.5, 1.12], "wind": [1.2, -1.1],
		"says": "Snow-light. Every flake is cut out by hand. Nobody knows whose, and nobody's been paid."},
	"hail": {"name": "Drumming hail", "air": ["#4A5674", 0.45, 0.002, 0.45, 0.82], "wind": [5.0, -26.0],
		"says": "Drumming hail. He took it up as a hobby. His mother had hoped for the flute."},
	"aurora": {"name": "The jade lights", "air": ["#1E4A52", 0.3, 0.0, 0.12, 1.05], "wind": [0.6, 0.9],
		"says": "The jade lights. It's only magic, leaking. It's very pretty, for a leak."},
}
## What may be found in one: [when it comes out (how far through), garlic, its name on the prompt, what is said].
const GIFTS := {
	"petals": [0.8, 60, "The gold blossom", "One in ten thousand comes down gold. This one had %d garlic stuck to it. Lucky, or sticky."],
	"fox": [0.86, 90, "A wedding favour", "A rice cake in a leaf and %d garlic, left out for a guest with manners."],
	"devils": [0.84, 70, "What it put down", "A left boot, a spoon and %d garlic. It kept the right boot."],
	"charms": [0.3, 65, "One that got away", "You have it by the corner. It pays you %d garlic to say no more about it."],
	"pages": [0.3, 65, "Chapter nine", "\"...and then he was sorry, and it was too late, and it rained.\" %d garlic for its safe return."],
	"bells": [0.1, 80, "Where the hats go", "Eleven flat caps in a heap, and %d garlic in the lining of the ninth."],
	"snow": [0.45, 60, "A perfect one", "Not one arm out of true. It melts on your palm and leaves %d garlic, which snow does not usually do."],
	"hail": [0.84, 55, "A stone the size of a turnip", "It is a turnip. There's %d garlic for getting it off the road."],
}
const GIFT_LASTS := 75.0
const REACH := 62.0
## How near the hero may come to the wedding before the lamps are blown out.
const SHY := 12.0
## Fishing in the rain: this much quicker.
const BITE := 0.6

var ow: Overworld
var ents: Array = []
## What is going on: its id ("" for nothing), how far through (0 to 1), how much of it there is, and how much its air has come.
var id := ""
var u := 0.0
var much := 0.0
var air := 0.0
var wind := Vector3(1, 0, 0)
var root: Node3D
var gift := {}
## The wedding was seen off.
var spoilt := false
var _on := false
var _held := ""
var _held_u := 0.5
var _slot := -1
var _for := ""
var _clock := 0.0
var _gone := Vector3.ZERO
var _mats: Array = []  # the moving materials
var _line := {}  # who walks past: {node, mm, n, from, dir, pace, at, size}
var _pool := {}  # what lies or bounces on the ground: {mm, life, r, i, size, kind}
var _whirls: Array = []
var _sky: Node3D  # goes with the camera: the drummer, the lights
var _bells: Array = []
var _beat := 0.0
var _given := -9
var _way_end := Vector3.ZERO
var _fought := false


## Hides the weather in a fight and behind a page, when play.gd does not ask this kind for a frame, and lays the weather's
## air over the light the land has just been given.
class Roof extends Node3D:
	var w: RefCounted

	func _process(_delta: float) -> void:
		w.after()


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	_on = Play.live(ow, "weather")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weather="):
			var p := a.trim_prefix("--weather=").split(":")
			hold(p[0], float(p[1]) if p.size() > 1 else 0.5)
			_on = true


## Keep one weather at one moment of it ("" lets the clock have it back).
func hold(what: String, at := 0.5) -> void:
	if what != _held:
		_given = -9
	_held = what
	_held_u = at


## What the clock gives region `b` at the time `now` (seconds): {id, u, slot, wind} ("" for a slot with none).
static func due(b: String, now: float, night: bool) -> Dictionary:
	var s := int(floor(now / SLOT))
	var h := absi(hash("%s|%d" % [b, s]))
	var t := fmod(now, SLOT) / LONG
	var all: Array = LANDS.get(b, [])
	var out := {"id": "", "u": t, "slot": s, "wind": TAU * float(h / 7 % 360) / 360.0}
	if t >= 1.0 or all.is_empty() or h % 100 >= OFTEN:
		return out
	out.id = all[h / 100 % all.size()]
	if (out.id == "aurora") != night and "aurora" in all:
		out.id = "aurora" if night else all.filter(func(k: String) -> bool: return k != "aurora")[0]
	return out


func frame(delta: float) -> void:
	if not _on:
		return
	ow.sky._weather_t = 1e9  # the land's one rain no longer comes and goes by itself
	var b := Land.biome(ow.hero_pos.x, ow.hero_pos.z)
	var night := sin(ow.sky._day * TAU) * 1.3 + 0.5 < 0.25
	var d := due(b, Time.get_unix_time_from_system(), night)
	if _held != "":
		d = {"id": _held, "u": _held_u, "slot": -2, "wind": float(d.wind) if b == _for else 0.6}
	if id != "" and (d.id != id or d.slot != _slot):
		much = move_toward(much, 0.0, delta * 0.5)  # over the border, or done: what there is thins out first
		air = move_toward(air, 0.0, delta * 0.5)
		if much <= 0.0 and air <= 0.0:
			clear()
	elif d.id != "":
		if id == "":
			_begin(d.id, d.slot, b, d.wind)
		u = d.u
		air = move_toward(air, smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.9, 1.0, u)), delta * 0.4)
		much = move_toward(much, smoothstep(0.05, 0.22, u) * (1.0 - smoothstep(0.84, 0.98, u)), delta * 0.4)
	_tick_gift(delta)
	if id == "":
		return
	_clock += delta
	var gust := 0.8 + 0.3 * sin(_clock * 0.7) + 0.2 * sin(_clock * 1.9)
	_gone += wind * gust * delta + Vector3.UP * float(KINDS[id].wind[1]) * delta
	var eye: Vector3 = ow.cam.global_position
	var look: Vector3 = -ow.cam.global_basis.z
	look.y = 0.0
	look = look.normalized()
	for row: Array in _mats:  # [material, its box's depth ahead, its box's height]
		var m: ShaderMaterial = row[0]
		m.set_shader_parameter("clock", _clock)
		m.set_shader_parameter("much", much)
		m.set_shader_parameter("gone", _gone)
		if row[2] > 0.0:
			m.set_shader_parameter("at", Vector3(eye.x + look.x * row[1], ow.hero_pos.y + row[2], eye.z + look.z * row[1]))
	if not _line.is_empty():
		_tick_line(delta)
	if not _pool.is_empty():
		_tick_pool()
	for w: Array in _whirls:
		_tick_whirl(w)
	if _sky != null:
		_sky.global_position = Vector3(eye.x, 0, eye.z)
	_special(delta, b)


func _special(delta: float, b: String) -> void:
	match id:
		"rain", "fox":
			if id == "rain":
				ow.sky._raining = much > 0.3
				ow.sky._rain.emitting = ow.sky._raining
			var g: Dictionary = ow._gather
			if much > 0.3 and not g.is_empty() and g.t > 0.0 and Land.NODES[g.e.node_id].skill == "fishing":
				g.t += delta * BITE
		"mist":
			if much > 0.5 and b == _for:
				ow.set_meta("hid", true)
			elif ow.has_meta("hid"):
				ow.remove_meta("hid")
		"hail", "bells":
			_beat -= delta
			if _beat <= 0.0 and much > 0.2:
				_beat = 0.785 if id == "hail" else randf_range(1.6, 4.0)
				if id == "hail":
					Sfx.ui("land_heavy", -21.0)
				else:
					Sfx.ui("bell", -24.0)
			for n: Node3D in _bells:
				n.scale.y = maxf(smoothstep(0.02, 0.1, u) * minf(air * 3.0, 1.0), 0.01)
				(n.get_child(0) as Node3D).rotation.z = 0.2 + 0.25 * sin(_clock * 6.0 + n.position.x)


func _begin(what: String, slot: int, b: String, way: float) -> void:
	id = what
	_slot = slot
	_for = b
	u = 0.0
	much = 0.0
	air = 0.0
	spoilt = false
	_clock = 0.0
	_beat = 0.0
	_gone = Vector3.ZERO
	var row: Dictionary = KINDS[what]
	wind = Vector3(cos(way), 0, sin(way)) * float(row.wind[0])
	if root == null:
		var r := Roof.new()
		r.w = self
		root = r
		ow.add_child(root)
	call("_make_" + what)
	if _held == "":
		ow.hud.announce(row.name)
		var seen: Dictionary = Run.data.get("weather", {})
		if not seen.has(what):
			seen[what] = true
			Run.data["weather"] = seen
			Run.captions.append(row.says)


## Everything of this weather down (what was left to be picked up stays its time).
func clear() -> void:
	id = ""
	if root != null:
		for n in root.get_children():
			n.queue_free()
	_mats = []
	_line = {}
	_pool = {}
	_whirls = []
	_bells = []
	_sky = null
	ow.sky._raining = false
	ow.sky._rain.emitting = false
	if ow.has_meta("hid"):
		ow.remove_meta("hid")


## After the land's own frame.
func after() -> void:
	var fight: bool = ow.duel != null
	root.visible = not fight and ow.hud.screen == ""
	if fight:
		if not _fought:
			_fought = true
			ow.sky._apply_light(0.0)  # the fight has the region's own light and air
		return
	_fought = false
	if id == "" or air <= 0.0:
		return
	var e: Environment = ow.sky._env
	var row: Array = KINDS[id].air
	var k := air
	# At night a pale air would glow: it takes the dark of the fog that is there.
	var to := Color(row[0]) * clampf(e.fog_light_color.get_luminance() / 0.5, 0.25, 1.0) if id != "aurora" else Color(row[0])
	e.fog_light_color = e.fog_light_color.lerp(Color(to, 1.0), float(row[1]) * k)
	e.fog_density += float(row[2]) * k
	e.fog_sky_affect = lerpf(e.fog_sky_affect, 1.0, float(row[3]) * k)
	e.ambient_light_energy *= lerpf(1.0, float(row[4]), k)
	ow.sky._sun.light_energy *= lerpf(1.0, float(row[4]), k)


# ---------------------------------------------------------------- the layers

func _mat(kind: int, more := {}, far := false, ahead := 0.0, up := 0.0) -> ShaderMaterial:
	var p := {"kind": kind, "wind": wind}
	p.merge(more)
	var m := Mats.fresh_shaded("weatherfar" if far else "weather", p)
	_mats.append([m, ahead, up])
	return m


func _node(mesh: Mesh, m: Material, on: Node3D = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 260, 800))
	(root if on == null else on).add_child(n)
	return n


func _many(mesh: Mesh, n: int, m: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 400, 4000))
	root.add_child(i)
	for k in n:
		mm.set_instance_transform(k, Transform3D.IDENTITY)
	return mm


## `n` of a shape adrift in a box. `cols` are dealt round; `bands`: gathered into that many streams, as wind gathers them.
func _drift(shape: String, n: int, cols: Array, box: Vector3, size := 1.0, spin := 1.6, bands := 0, kind := 0) -> void:
	var fall := wind if kind == 0 else wind + Vector3.UP * (-24.0 if id != "hail" else -26.0)
	var mm := _many(Parts.shape(shape), n, _mat(kind, {"box": box, "spin": spin, "wind": fall, "back": Vector3(0.92, 0.76, 0.84) if id == "petals" else Vector3(0.74, 0.76, 0.86)}, false, box.x * 0.3, box.y * 0.5 - 0.6))
	var side := Vector3(-wind.z, 0, wind.x).normalized()
	for i in n:
		var p := Vector3(randf(), randf(), randf())
		if bands > 0 and i % 4:
			# Along the wind anywhere, across it close to one of the streams' middles.
			var b := i % bands
			var q := wind.normalized() * randf() * box.x + side * ((b + 0.5) / bands - 0.5 + randfn(0.0, 0.035)) * box.x + Vector3.UP * (0.2 + 0.6 * fmod(b * 0.62, 1.0) + randfn(0.0, 0.06)) * box.y
			p = q / box
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(p.x, p.y, p.z, (i + randf()) / n))
		mm.set_instance_color(i, Color(cols[i % cols.size()]))


## The wind itself, as a brush would put it: it is there from the first moment, before anything has come down it.
func _strokes(n: int, col := Color(0.97, 0.95, 0.88, 0.75), high := 7.0) -> void:
	var mm := _many(Parts.shape("wind"), n, _mat(2, {"box": Vector3(34, high, 34)}, false, 14.0, 0.4))
	for i in n:
		mm.set_instance_custom_data(i, Color(float(i) / n, randf(), randf(), randf()))
		mm.set_instance_color(i, col)


## Things on the ground about the hero, laid down again elsewhere as they go. life: seconds, between two figures. grow and
## fade: what part of its life it takes to come and where it begins to go. kind 3 bounces, 4 lies.
func _ground(shape: String, n: int, cols: Array, life: Vector2, r: float, size: Vector2, kind := 4, grow := 0.1, fade := 0.8) -> void:
	var mm := _many(Parts.shape(shape), n, _mat(kind))
	_pool = {"mm": mm, "life": life, "r": r, "i": 0, "size": size, "kind": kind, "grow": grow, "fade": fade, "until": PackedFloat32Array(), "at": PackedVector2Array()}
	for i in n:
		mm.set_instance_custom_data(i, Color(1e6, 1, 1, 1))
		mm.set_instance_color(i, Color(cols[i % cols.size()]))
		_pool.until.append(0.0)
		_pool.at.append(Vector2.ZERO)


func _tick_pool() -> void:
	var mm: MultiMesh = _pool.mm
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var n := mm.instance_count
	var laid := 0
	for k in 24:  # so many looked at a frame, two laid
		_pool.i = (int(_pool.i) + 1) % n
		var i: int = _pool.i
		if _pool.until[i] > _clock and here.distance_to(_pool.at[i]) < float(_pool.r) * 1.3:
			continue
		if much < (i + 1.0) / n or laid >= 2:
			continue
		laid += 1
		var look := Vector2(-sin(ow.cam_yaw), -cos(ow.cam_yaw))
		var p := here + look * float(_pool.r) * 0.35 + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * float(_pool.r)
		var long := lerpf(_pool.life.x, _pool.life.y, randf())
		_pool.until[i] = _clock + long
		_pool.at[i] = p
		var y := Land.walk_height(p.x, p.y)
		var s := lerpf(_pool.size.x, _pool.size.y, randf())
		if int(_pool.kind) == 3:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, y, p.y)))
			mm.set_instance_custom_data(i, Color(_clock, long, s, 0))
			continue
		if Land.is_water(p.x, p.y) and _pool.has("dry"):
			continue
		var up := Vector3(y - Land.walk_height(p.x + 0.5, p.y), 0.5, y - Land.walk_height(p.x, p.y + 0.5)).normalized()
		var f := up.cross(Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(up.cross(f), f, up) * s, Vector3(p.x, y, p.y) + up * (0.05 + 0.02 * (i % 4))))
		mm.set_instance_custom_data(i, Color(_clock, long, _pool.grow, _pool.fade))


## Somebody goes by: `n` of a figure in a line, `off` metres from where the hero was, across the view.
func _walk(mesh: Mesh, n: int, off: float, gap: float, pace: float, size: float, sway: float) -> MultiMesh:
	var mm := _many(mesh, n, _mat(6, {"spin": sway, "box": Vector3(off * 0.3, 1, 1)}))
	var look := Vector3(-sin(ow.cam_yaw), 0, -cos(ow.cam_yaw))
	var dir := Vector3(-look.z, 0, look.x) * (1.0 if wind.dot(Vector3(-look.z, 0, look.x)) >= 0.0 else -1.0)
	_mats[-1][0].set_shader_parameter("wind", dir)
	_line = {"mm": mm, "n": n, "dir": dir, "pace": pace, "gap": gap, "size": size, "from": ow.hero_pos + look * off, "out": PackedFloat32Array(), "y": PackedFloat32Array(), "t": 0}
	for i in n:
		_line.out.append(0.0)
		_line.y.append(NAN)
		mm.set_instance_color(i, Color.WHITE)
	return mm


## Where the i-th of them is: half way through the weather the middle of the line is before where the hero stood.
func _walker(i: int) -> Vector3:
	var n: int = _line.n
	var along: float = (u - 0.5) * LONG * float(_line.pace) - (i - (n - 1) * 0.5) * float(_line.gap)
	var p: Vector3 = _line.from + _line.dir * along
	return p + Vector3(-_line.dir.z, 0, _line.dir.x) * sin(along * 0.09) * float(_line.gap) * 0.9


func _tick_line(delta: float) -> void:
	_line.t += 1
	var near := 1e9
	for i in int(_line.n):
		var p := _walker(i)
		if is_nan(_line.y[i]) or (_line.t + i) % 9 == 0:
			_line.y[i] = Land.walk_height(p.x, p.z)
		var was: Transform3D = _line.mm.get_instance_transform(i)
		p.y = lerpf(was.origin.y, _line.y[i], minf(delta * 5.0, 1.0)) if was.origin != Vector3.ZERO else float(_line.y[i])
		near = minf(near, Vector2(p.x - ow.hero_pos.x, p.z - ow.hero_pos.z).length())
		if spoilt:
			_line.out[i] = move_toward(_line.out[i], 1.0, delta / (0.25 + 0.16 * i))
		_line.mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(_line.size)), p))
		_line.mm.set_instance_custom_data(i, Color(fmod(i * 0.37, 1.0), _line.out[i], 0, 0))
		if i == int(_line.n) / 2 and _line.has("bride"):
			(_line.bride as Node3D).transform = Transform3D(Basis.from_scale(Vector3.ONE * float(_line.size) * (1.0 - _line.out[i] * 0.99)), p)
			_line.mm.set_instance_custom_data(i, Color(0, 1, 0, 0))
	if id == "fox" and not spoilt and near < SHY and much > 0.2:
		spoilt = true
		Sfx.ui("leap", -16.0)
		Run.captions.append("Every lamp goes out at once. There's a smell of fox, and of being talked about.")


func _tick_whirl(w: Array) -> void:  # [node, where about, its own number]
	var n: Node3D = w[0]
	var at: Vector3 = w[1]
	if at.distance_to(ow.hero_pos) > 80.0:
		var a: float = ow.cam_yaw + PI + (w[2] - 1) * 0.5
		at = ow.hero_pos + Vector3(sin(a), 0, cos(a)) * (22.0 + 9.0 * w[2])
		w[1] = at
	var t: float = _clock * 0.22 + w[2] * 2.1
	at += Vector3(sin(t) * 8.0 + sin(t * 2.3) * 3.0, 0, cos(t * 0.8) * 8.0)
	at.y = lerpf(n.position.y, Land.walk_height(at.x, at.z), 0.1) if n.position != Vector3.ZERO else Land.walk_height(at.x, at.z)
	n.position = at


# ---------------------------------------------------------------- the weathers

func _make_rain() -> void:
	_ground("ring", 70, [Color(0.86, 0.92, 1.0, 0.75)], Vector2(0.5, 0.8), 13.0, Vector2(0.6, 1.3), 4, 0.8, 0.5)


func _make_petals() -> void:
	_strokes(8)
	_drift("petal", 900, [Parts.PINK, Parts.PAPER, Parts.PINK, "#E58FA4", "#F8DDE0"], Vector3(34, 10, 34), 1.5, 2.2, 4)
	_drift("blossom", 26, [Parts.PAPER, Parts.PINK], Vector3(30, 8, 30), 1.1, 1.6, 5)
	_ground("petal", 260, [Parts.PINK, "#F8DDE0", Parts.PAPER, "#E58FA4"], Vector2(40, 90), 15.0, Vector2(1.0, 1.7), 4, 0.01, 0.95)


func _make_fox() -> void:
	_drift("streak", 300, [Color("#FFF1C9", 0.85), Color("#FFFFFF", 0.7), Color("#F2C877", 0.85)], Vector3(26, 14, 26), 1.0, 1.0, 0, 1)
	_ground("ring", 50, [Color("#FFF1C9", 0.7)], Vector2(0.5, 0.8), 13.0, Vector2(0.6, 1.2), 4, 0.8, 0.5)
	_walk(Parts.fox(0), 13, 21.0, 2.3, 0.55, 1.3, 3.4)
	_line["bride"] = _node(Parts.fox(1), _mats[-1][0])
	_sky = Node3D.new()
	root.add_child(_sky)
	var b := _node(Parts.bow(), _mat(8, {"wind": Vector3.ZERO}, true), _sky)
	var a: float = ow.cam_yaw + 0.3
	b.position = Vector3(-sin(a), 0, -cos(a)) * 120.0 + Vector3.DOWN * 16.0
	b.rotation.y = a


func _make_mist() -> void:
	var box := Vector3(90, 9, 90)
	for k in 2:
		var mm := _many(Parts.mist(k), 12, _mat(9, {"box": box}, false, 20.0, 3.2))
		for i in 12:
			mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), (i + randf()) / 12.0))
			mm.set_instance_color(i, Color.WHITE)
	_walk(Parts.strider(), 4, 46.0, 21.0, 0.9, 1.0, 1.15)


func _make_devils() -> void:
	_strokes(6, Color("#F3E3BE", 0.8), 5.0)
	_drift("chip", 60, ["#B9A57C", Parts.SLATE, "#D9C79C"], Vector3(34, 5, 34), 0.8, 5.0, 3)
	_funnels([Parts.funnel(Color("#D6C6A0"), Parts.INK.lerp(Color("#6B5A3C"), 0.55)), Parts.funnel(Color("#B9B3A4"), Parts.INK.lerp(Parts.DEEP, 0.5), 10.0)])


func _make_embers() -> void:
	_strokes(5, Color("#F0A860", 0.6))
	_drift("ember", 240, [Parts.AMBER, "#FF7A3C", Parts.AMBER, Parts.RED], Vector3(34, 11, 34), 1.2, 2.5, 4)
	_funnels([Parts.funnel(Color("#F08A3C"), Parts.INK.lerp(Color("#5B2440"), 0.5))])


func _funnels(cuts: Array) -> void:
	var m := _mat(5)
	for i in 3:
		_whirls.append([_node(cuts[i % cuts.size()], m), Vector3(1e6, 0, 0), i])


func _make_charms() -> void:
	_strokes(7, Color(0.93, 0.91, 0.98, 0.7))
	_drift("charm", 150, [Parts.PAPER, Parts.PAPER, "#DCCFA8", Parts.PAPER, "#A9F0D6"], Vector3(36, 10, 36), 1.25, 1.8, 4)


func _make_pages() -> void:
	_strokes(8, Color(0.93, 0.91, 0.96, 0.7))
	_drift("page", 130, [Parts.PAPER, Parts.PAPER, "#DCD6C4"], Vector3(36, 10, 36), 1.15, 1.8, 4)


func _make_bells() -> void:
	_strokes(12)
	_drift("sprig", 260, ["#FFFFFF"], Vector3(36, 8, 36), 1.1, 2.6, 4)
	_drift("cap", 26, ["#FFFFFF", "#E8CFA4", "#B9CCF0"], Vector3(30, 7, 30), 1.6, 1.3, 4)
	_bell_way()


func _make_snow() -> void:
	_drift("snow", 210, ["#FFFFFF", Parts.PAPER, "#DDE8FF"], Vector3(32, 11, 32), 0.42, 0.8)
	_ground("snow", 44, ["#FFFFFF", "#DDE8FF"], Vector2(16, 30), 13.0, Vector2(1.0, 2.6), 4, 0.25, 0.9)
	_pool["dry"] = true


func _make_hail() -> void:
	_strokes(4, Color(0.8, 0.86, 0.96, 0.6))
	_drift("streak", 190, [Color("#FFFFFF", 0.9), Color("#C4D2E8", 0.9)], Vector3(30, 15, 30), 1.0, 1.0, 0, 1)
	_ground("ball", 150, ["#FFFFFF"], Vector2(0.9, 1.5), 12.0, Vector2(0.7, 1.5), 3)
	_sky = Node3D.new()
	root.add_child(_sky)
	var d := _node(Parts.drummer(), _mat(6, {"spin": 8.0, "face": 0.0, "box": Vector3(1, 1, 1)}, true), _sky)
	# Over the land the hero faces as it begins, and there he stays.
	d.position = Vector3(-sin(ow.cam_yaw + 0.35), 0, -cos(ow.cam_yaw + 0.35)) * 88.0 + Vector3.UP * 20.0


func _make_aurora() -> void:
	_drift("ember", 90, [Parts.JADE, Parts.AMBER, Parts.JADE], Vector3(34, 11, 34), 0.9, 1.2)
	_sky = Node3D.new()
	root.add_child(_sky)
	for i in 3:
		var c := _node(Parts.curtain([Parts.JADE, Color("#4FC7D9"), Color("#7BE6A6")][i]), _mat(7, {}, true), _sky)
		var a: float = ow.cam_yaw + [-0.25, 0.75, -1.2][i]
		c.position = Vector3(-sin(a), 0, -cos(a)) * [150.0, 190.0, 180.0][i] + Vector3.UP * [34.0, 46.0, 40.0][i]
		c.rotation.y = a + [0.3, -0.25, 0.2][i]


# ---------------------------------------------------------------- the bells, and what is found

## Posts that come up out of the heather down the wind, a bell and a streamer on each, as far as the heap of hats.
func _bell_way() -> void:
	var dir := wind.normalized()
	var cloth := _mat(8, {"wind": dir * 1.5})
	var keep := MeshKit.keep_arrays
	MeshKit.keep_arrays = true
	var post := MeshKit.merge([[
		[MeshKit.lathe([[0.07, -0.3], [0.05, 2.5], [0.0, 2.54]], 6), Transform3D.IDENTITY, Parts.DEEP],
		[MeshKit.lathe([[0.035, 0.0], [0.03, 0.62], [0.0, 0.63]], 5), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 2.36, 0)), Parts.DEEP],
		[MeshKit.lathe([[0.0, 2.3], [0.1, 2.32], [0.1, 2.4], [0.0, 2.42]], 7), Transform3D.IDENTITY, Parts.PAPER]]], true)
	var bell := MeshKit.merge([[
		[MeshKit.lathe([[0.21, -0.5], [0.17, -0.42], [0.13, -0.2], [0.07, -0.1], [0.0, -0.08]], 9), Transform3D.IDENTITY, Parts.BRASS],
		[MeshKit.lathe([[0.0, -0.58], [0.05, -0.54], [0.0, -0.46]], 6), Transform3D.IDENTITY, Parts.INK],
		[MeshKit.lathe([[0.012, -0.1], [0.012, 0.0]], 4), Transform3D.IDENTITY, Parts.INK]]], true)
	MeshKit.keep_arrays = keep
	for i in 5:
		var p := ow.hero_pos + dir * (8.0 + 12.0 * i) + Vector3(-dir.z, 0, dir.x) * (1.4 if i % 2 else -1.4)
		_way_end = ow.hero_pos + dir * 66.0
		if Land.is_water(p.x, p.z) or Land.road_dist(p.x, p.z) < 2.5 or not ow.mover.free_near(p).is_equal_approx(p):
			continue
		var n := _node(post, Kit.baked_mat())
		n.position = Vector3(p.x, Land.walk_height(p.x, p.z), p.z)
		n.rotation.y = atan2(-dir.z, dir.x)
		var b := _node(bell, Kit.baked_mat(), n)
		b.position = Vector3(0.52, 2.34, 0)
		var t := _node(Parts.tail(Parts.PAPER, 0.24), cloth, n)
		t.position = Vector3(0, 2.45, 0)
		_bells.append(n)


func _tick_gift(delta: float) -> void:
	if not gift.is_empty():
		gift.left -= delta
		var far: float = (gift.node as Node3D).position.distance_to(ow.hero_pos)
		if gift.left <= 0.0 or far > 130.0:
			_drop_gift()
			return
		gift.age += delta
		(gift.mat as ShaderMaterial).set_shader_parameter("clock", float(gift.age))
		var g: Node3D = gift.glint
		g.scale = Vector3.ONE * (0.5 + 0.35 * absf(sin(float(gift.age) * 2.2))) * (1.0 + far * 0.035) * smoothstep(1.5, 4.0, far)
		return
	if id == "" or not GIFTS.has(id) or u < float(GIFTS[id][0]) or _given == _slot or spoilt or int(Run.data.get("weather", {}).get("got", -9)) == _slot or much <= 0.05:
		return
	_given = _slot
	var at: Vector3
	match id:
		"fox":
			at = _walker(int(_line.n) / 2)
			Run.captions.append("They've left something where they passed.")
		"bells":
			at = _way_end
		"devils":
			at = (_whirls[0][0] as Node3D).position
		_:
			var a := ow.cam_yaw + PI + randf_range(-0.9, 0.9)
			at = ow.hero_pos + Vector3(sin(a), 0, cos(a)) * randf_range(8.0, 13.0)
	_give(at)


func _give(at: Vector3) -> void:
	if Land.is_water(at.x, at.z) or not Land.in_bounds(at.x, at.z):
		at = ow.hero_pos + Vector3(-sin(ow.cam_yaw), 0, -cos(ow.cam_yaw)) * 6.0
	at = ow.mover.free_near(at)
	at.y = Land.walk_height(at.x, at.z)
	var m := Mats.fresh_shaded("weather", {"kind": 6, "face": 0.0, "box": Vector3.ONE})
	var n := _node(Parts.gift(id), m, ow)
	n.position = at
	var g := _node(Parts.shape("glint"), m, n)
	g.position.y = 1.5
	gift = {"node": n, "glint": g, "mat": m, "left": GIFT_LASTS + (60.0 if id == "bells" else 0.0), "age": 0.0, "of": id, "slot": _slot}
	ents = [{"id": "weather_gift", "type": "spot", "verb": "PICK UP", "pos": at, "label": GIFTS[id][2], "height": 1.3, "node": null, "use": take}]


func _drop_gift() -> void:
	(gift.node as Node3D).queue_free()
	gift = {}
	ents = []
	ow._collect_ents()


func take() -> void:
	if gift.is_empty():
		return
	var row: Array = GIFTS[gift.of]
	Run.data.gold = int(Run.data.gold) + int(row[1])
	var w: Dictionary = Run.data.get("weather", {})
	if int(gift.slot) >= 0:
		w["got"] = int(gift.slot)
	Run.data["weather"] = w
	Run.captions.append(str(row[3]) % row[1])
	Sfx.ui("coin")
	_drop_gift()
	Run.save()
