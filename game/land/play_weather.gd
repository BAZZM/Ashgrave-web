extends RefCounted
## Each region's own weather (docs/WEATHER.md): a blossom wind, a fox's wedding, a mist with somebody walking in it, and so
## on. Which, when and which way the wind blows come from the clock on the wall, so two players in one region have the same.
## One of play.gd's kinds. What it is drawn with is weather_parts.gd. It is hidden in a fight and while a page is open.
## `--weather=ID` (or ID:0.7, how far through) holds one for a picture or a test.

const Play := preload("res://land/play.gd")
const Parts := preload("res://land/weather_parts.gd")
const Mats := preload("res://scripts/mats.gd")

const INK := Color("#0D0F1A")
const AMBER := Color("#FFB347")
const JADE := Color("#3FE0B0")
const WHITE := Color.WHITE
const PALE := Color("#EFE7D2")

## The time is cut into SLOTs of so many seconds. OFTEN of a hundred have a weather, which begins with the slot and lasts LONG.
const SLOT := 200.0
const LONG := 105.0
const OFTEN := 62
## What each region has; one written twice comes twice as often. `aurora` is for the night alone.
const LANDS := {
	"village": "rain petals", "meadow": "petals petals rain", "forest": "fox fox rain", "marsh": "mist mist rain",
	"quarry": "devils", "ruins": "charms", "ashlands": "aurora devils", "spa": "petals rain", "dale": "rain petals fox",
	"strid": "fox rain", "edge": "bells charms", "nab": "snow", "brim": "devils rain", "cove": "hail", "moor": "bells bells rain",
}
## The banner as it comes; the line said the first time ever; the colour of its air, how far the fog goes to it, how much
## thicker it gets, how far the sky goes the same way, and the light (1: as it was); metres a second down the wind, and up.
const KINDS := {
	"rain": ["Rain", "Rain. The fish can't tell where the river stops, and bite at owt.", "#59646B", 0.35, 0.002, 0.3, 0.92, 1.5, -24.0],
	"petals": ["A blossom wind", "A blossom wind. There isn't a cherry tree for miles. Best not to ask.", "#E3B9C6", 0.28, 0.001, 0.25, 1.04, 7.5, -0.7],
	"fox": ["A fox's wedding", "Rain and sun at once: somewhere a fox is getting wed. Watch all you like. Don't go up to them.", "#F4C9A6", 0.5, 0.001, 0.3, 1.16, 2.5, -22.0],
	"mist": ["The walking mist", "You can't see your own feet. Nobody else can see the rest of you either, from any way off.", "#A9BFC6", 0.7, 0.02, 0.75, 0.95, 1.1, 0.0],
	"devils": ["Dust devils", "Dust devils. They pick up whatever's lying about, and they've never once put it back where it was.", "#C9B48A", 0.35, 0.002, 0.3, 0.97, 4.5, 0.3],
	"charms": ["Loose charms", "Every charm for miles has come unstuck at once. Whatever they were holding shut is having a lovely time.", "#8E8FC4", 0.35, 0.001, 0.3, 0.95, 6.5, -0.25],
	"bells": ["The bell wind", "The bell wind. It has everybody's hat off in the end. Go the way the bells point and you'll find where it puts them.", "#C2A9CE", 0.3, 0.001, 0.3, 1.0, 10.0, -0.5],
	"snow": ["Snow-light", "Snow-light. Every flake is cut out by hand. Nobody knows whose, and nobody's been paid.", "#DCE6F2", 0.5, 0.003, 0.5, 1.12, 1.2, -1.1],
	"hail": ["Drumming hail", "Drumming hail. He took it up as a hobby. His mother had hoped for the flute.", "#4A5674", 0.45, 0.002, 0.45, 0.82, 5.0, -26.0],
	"aurora": ["The jade lights", "The jade lights. It's only magic, leaking. It's very pretty, for a leak.", "#1E4A52", 0.3, 0.0, 0.12, 1.05, 0.6, 0.9],
}
## What may be found in one: how far through it comes out, garlic, its name on the prompt, what is said.
const GIFTS := {
	"petals": [0.8, 60, "The gold blossom", "One in ten thousand comes down gold. This one had %d garlic stuck to it."],
	"fox": [0.84, 90, "A wedding favour", "A rice cake in a leaf and %d garlic, left out for a guest with manners."],
	"bells": [0.1, 80, "Where the hats go", "A heap of flat caps, and %d garlic in the lining of the ninth."],
}
const GIFT_LASTS := 90.0
## How near the hero may come to the wedding before the lamps are blown out.
const SHY := 12.0
## Fishing in the rain: this much quicker.
const BITE := 0.6

var ow: Overworld
var ents: Array = []
## What is going on ("": nothing), how far through (0 to 1), how much of its light and air there is, and how much of itself.
var id := ""
var u := 0.0
var air := 0.0
var much := 0.0
var wind := Vector3.ZERO
var root: Node3D
var gift: Node3D
## The wedding was seen off.
var spoilt := -1.0
var _on := false
var _held := ""
var _held_u := 0.5
var _slot := 0
var _k := 0.0
var _clock := 0.0
var _gone := Vector3.ZERO
var _left := 0.0
var _given := -1
var _beat := 0.0
var _fought := false
var _mats: Array = []  # [material, how high over the hero its box's middle is, how far before the eye]
var _from := Vector3.ZERO  # whoever walks past goes by here, half way through the weather
var _dir := Vector3.ZERO
var _walk: Array = []  # [what is drawn: a MultiMesh, or the bride's node, its place in the line]
var _lie: MultiMesh  # what lies or bounces on the ground
var _lie_as: Array = []  # [seconds, how far about, size, grown by, going from (parts of its life)]
var _lie_n := 0
var _whirls: Array = []
var _sky: Node3D  # goes with the camera: the drummer, the lights, the bow


## Lays the weather's air over the light the land has just been given, and hides the weather in a fight and behind a page,
## when play.gd does not ask for a frame.
class Roof extends Node3D:
	var w: RefCounted

	func _process(_delta: float) -> void:
		w.after()


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	_on = Play.live(ow, "weather")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weather="):
			var p := (a + ":0.5").trim_prefix("--weather=").split(":")
			hold(p[0], float(p[1]))
			_on = true


## Keep one weather at one moment of it ("": the clock has it back).
func hold(what: String, at := 0.5) -> void:
	if what != _held:
		_given = -1
	_held = what
	_held_u = at


## What the clock gives region `b` at the time `now` (seconds): [id or "", how far through, slot, the wind's way].
static func due(b: String, now: float, night: bool) -> Array:
	var h := absi(hash("%s|%d" % [b, now / SLOT]))
	var all := str(LANDS.get(b, "")).split(" ")
	var what := all[h / 100 % all.size()]
	if all[0] == "aurora":
		what = all[0 if night else 1]
	var t := fmod(now, SLOT) / LONG
	return ["" if t >= 1.0 or h % 100 >= OFTEN else what, t, int(now / SLOT), h % 628 * 0.01]


func frame(delta: float) -> void:
	if not _on:
		return
	ow.sky._weather_t = 1e9  # the land's older rain no longer comes and goes by itself
	var d := due(Land.biome(ow.hero_pos.x, ow.hero_pos.z), Time.get_unix_time_from_system(), sin(ow.sky._day * TAU) < -0.2)
	if _held != "":
		d = [_held, _held_u, 0, 0.6]
	if gift != null:
		_left -= delta
		if _left < 0.0:
			_drop_gift()
	if id == "" and d[0] != "" and d[1] < 0.8:
		_begin(d)
	if id == "":
		return
	var same: bool = d[0] == id and d[2] == _slot
	if same:
		u = d[1]
	# The light and the strokes of wind come first, then the thing itself.
	_k = move_toward(_k, 1.0 if same and u < 0.88 else 0.0, delta * (0.085 if same else 0.3))
	air = smoothstep(0.0, 0.4, _k)
	much = smoothstep(0.3, 1.0, _k)
	if _k == 0.0:
		clear()
		return
	_clock += delta
	_gone += (wind * (0.8 + 0.3 * sin(_clock * 0.7)) + Vector3.UP * float(KINDS[id][8])) * delta
	var eye: Vector3 = ow.cam.global_position
	var look := ow.cam.global_basis.z
	for row: Array in _mats:
		var m: ShaderMaterial = row[0]
		m.set_shader_parameter("clock", _clock)
		m.set_shader_parameter("much", much)
		m.set_shader_parameter("gone", _gone)
		m.set_shader_parameter("at", Vector3(eye.x - look.x * row[2], ow.hero_pos.y + row[1], eye.z - look.z * row[2]))
	if _sky != null:
		_sky.position = Vector3(eye.x, ow.hero_pos.y, eye.z)
	if _lie != null and much > 0.1:
		_lay()
	for w: Array in _walk:
		_step(w)
	for i in _whirls.size():
		var t := _clock * 0.22 + i * 2.1
		var p := _from + Vector3(sin(t) * 9.0 + i * 19.0, 0, cos(t * 0.8) * 9.0 - i * 13.0) - ow.hero_pos
		p.x = wrapf(p.x, -45.0, 45.0)  # they keep about the hero, and come up again on the other side
		p.z = wrapf(p.z, -45.0, 45.0)
		_whirls[i].scale = Vector3.ONE * clampf((45.0 - maxf(absf(p.x), absf(p.z))) * 0.15, 0.01, 1.0)
		p += ow.hero_pos
		_whirls[i].position = Vector3(p.x, Land.walk_height(p.x, p.z), p.z)
	_beat -= delta
	if _beat < 0.0 and id in ["hail", "bells"]:
		_beat = 0.785 if id == "hail" else randf_range(1.6, 4.0)
		Sfx.ui("land_heavy" if id == "hail" else "bell", -22.0)
	var g: Dictionary = ow._gather
	if id in ["rain", "fox"] and not g.is_empty() and g.t > 0.0 and Land.NODES[g.e.node_id].skill == "fishing":
		g.t += delta * BITE * much
	if id == "mist" and much > 0.5:
		ow.set_meta("hid", true)  # overworld_interact.gd
	elif ow.has_meta("hid"):
		ow.remove_meta("hid")
	if GIFTS.has(id) and _given != _slot and u > GIFTS[id][0] and spoilt < 0.0:
		_give()


func _begin(d: Array) -> void:
	id = d[0]
	_slot = d[2]
	spoilt = -1.0
	_clock = 0.0
	wind = Vector3(cos(d[3]), 0, sin(d[3])) * float(KINDS[id][7])
	var look := Vector3(-sin(ow.cam_yaw), 0, -cos(ow.cam_yaw))
	_from = ow.hero_pos + look * 21.0
	_dir = Vector3(-look.z, 0, look.x)
	_dir *= 1.0 if wind.dot(_dir) > 0.0 else -1.0
	root = Roof.new()
	root.w = self
	ow.add_child(root)
	call("_" + id)
	if _held != "":
		return
	if d[1] < 0.15:  # somebody who walks in on it half way through reads the region's name, not this
		ow.hud.announce(KINDS[id][0])
	var met: Dictionary = Run.data.get("weather", {})
	if not met.has(id):
		met[id] = true
		Run.data["weather"] = met
		Run.captions.append(KINDS[id][1])


## Everything of this weather down (what was left to be picked up stays its time).
func clear() -> void:
	if root != null:
		root.queue_free()
	root = null
	id = ""
	_k = 0.0
	much = 0.0
	air = 0.0
	_mats = []
	_walk = []
	_whirls = []
	_lie = null
	_sky = null
	ow.remove_meta("hid")


## After the land's own frame.
func after() -> void:
	var fight: bool = ow.duel != null
	root.visible = not fight and ow.hud.screen == ""
	if fight:
		if not _fought:
			ow.sky._apply_light(0.0)  # the fight has the region's own light and air
	elif id != "":
		var e: Environment = ow.sky._env
		var row: Array = KINDS[id]
		# A pale air would glow at night: it takes the dark of the fog that is there.
		var to := Color(row[2]) * (1.0 if id == "aurora" else clampf(e.fog_light_color.get_luminance() * 2.0, 0.25, 1.0))
		e.fog_light_color = e.fog_light_color.lerp(Color(to, 1.0), row[3] * air)
		e.fog_density += row[4] * air
		e.fog_sky_affect = lerpf(e.fog_sky_affect, 1.0, row[5] * air)
		e.ambient_light_energy *= lerpf(1.0, row[6], air)
	_fought = fight


# ---------------------------------------------------------------- the layers

func _mat(kind: int, more := {}, up := 0.0, ahead := 0.0, far := "") -> ShaderMaterial:
	var p := {"kind": kind, "wind": wind}
	p.merge(more, true)
	var m := Mats.fresh_shaded("weather" + far, p)
	_mats.append([m, up, ahead])
	return m


## A node of ours under `on`; `n`: that many of the mesh in one.
func _node(mesh: Mesh, m: Material, on: Node3D = null, n := 0) -> GeometryInstance3D:
	var g: GeometryInstance3D
	if n == 0:
		g = MeshInstance3D.new()
		g.mesh = mesh
	else:
		g = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = n
		g.multimesh = mm
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	(root if on == null else on).add_child(g)
	return g


## `n` of a shape adrift in a box `wide` across and `high`. `cols` are dealt round; `bands`: gathered into that many streams,
## as wind gathers them. kind: the shader's.
func _drift(shape: String, n: int, cols: Array, wide: float, high: float, size := 1.0, spin := 1.6, bands := 0, kind := 0) -> void:
	var box := Vector3(wide, high, wide)
	var fall := wind + Vector3.UP * (float(KINDS[id][8]) if kind == 2 else 0.0)
	var mm: MultiMesh = _node(Parts.shape(shape), _mat(kind, {"box": box, "spin": spin, "wind": fall, "back": Vector3(0.92, 0.76, 0.84) if id == "petals" else Vector3(0.74, 0.76, 0.86)}, high * 0.5 - 0.6, wide * 0.3), null, n).multimesh
	var way := wind.normalized()
	for i in n:
		var p := Vector3(randf(), randf(), randf())
		if bands > 0 and i % 4:  # along the wind anywhere, across it close to the middle of one of the streams
			var b := i % bands
			p = way * randf() + Vector3(-way.z, 0, way.x) * ((b + 0.5) / bands + randfn(0.0, 0.035)) + Vector3.UP * (0.2 + 0.6 * fmod(b * 0.62, 1.0) + randfn(0.0, 0.06))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(p.x, p.y, p.z, (i + randf()) / n))
		mm.set_instance_color(i, Color(cols[i % cols.size()]))


## The wind itself, as a brush would put it: it is there from the first, before anything has come down it.
func _strokes(n: int, col := PALE) -> void:
	var mm: MultiMesh = _node(Parts.sheet(44, WHITE), _mat(3, {"box": Vector3(34, 7, 34)}, 0.4, 14.0), null, n).multimesh
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(float(i) / n, randf(), randf(), randf()))
		mm.set_instance_color(i, col)


## `n` things on the ground about the hero, each `life` seconds and then laid down somewhere else.
func _ground(shape: String, n: int, cols: Array, life: float, r: float, size: float, grow := 0.05, going := 0.8, kind := 4) -> void:
	_lie = _node(Parts.shape(shape), _mat(kind), null, n).multimesh
	_lie_as = [life, r, size, grow, going]
	_lie_n = 0
	for i in n:
		_lie.set_instance_custom_data(i, Color(1e6, 1, 1, 1))
		_lie.set_instance_color(i, Color(cols[i % cols.size()]))


func _lay() -> void:
	var life: float = _lie_as[0]
	var n := _lie.instance_count
	for k in 4:
		if _lie_n * life > _clock * n:
			return
		var i := _lie_n % n
		_lie_n += 1
		var p: Vector3 = ow.hero_pos + (_mats[0][0].get_shader_parameter("at") - ow.hero_pos) * 0.3 + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * _lie_as[1]
		p.y = Land.walk_height(p.x, p.z)
		var up := Vector3(p.y - Land.walk_height(p.x + 0.5, p.z), 0.5, p.y - Land.walk_height(p.x, p.z + 0.5)).normalized()
		var f := up.cross(Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)).normalized()
		_lie.set_instance_transform(i, Transform3D((Basis(up.cross(f), f, up) if id != "hail" else Basis.IDENTITY) * (_lie_as[2] * randf_range(0.6, 1.2)), p + up * (0.05 + 0.02 * (i % 4))))
		_lie.set_instance_custom_data(i, Color(_clock, life, _lie_as[3], _lie_as[4]))


## Whoever goes by: where the one at `i` in the line is now.
func _walker(i: float) -> Vector3:
	var along := (u - 0.5) * LONG * 0.6 - i
	var p := _from + _dir * along + _dir.cross(Vector3.UP) * sin(along * 0.1) * 2.0
	p.y = Land.walk_height(p.x, p.z)
	return p


func _step(w: Array) -> void:
	if spoilt >= 0.0:
		spoilt += 0.005
	elif id == "fox" and much > 0.2 and _walker(w[1]).distance_to(ow.hero_pos) < SHY:
		spoilt = 0.0
		Sfx.ui("leap", -16.0)
		Run.captions.append("Every lamp goes out at once. There's a smell of fox, and of being talked about.")
	var n: int = 1 if w[0] is Node3D else w[0].instance_count
	for i in n:
		var place: float = w[1] + i * w[2]
		var at := Transform3D(Basis.from_scale(Vector3.ONE * 1.3 * clampf(1.0 - maxf(spoilt, 0.0) * 3.0 + (place + 15.0) * 0.04, 0.01, 1.0)), _walker(place))
		if n == 1:
			w[0].transform = at
		else:
			w[0].set_instance_transform(i, at)


func _line(shape: String, n: int, first: float, gap: float, pace: float) -> void:
	var g := _node(Parts.shape(shape), _mat(7, {"spin": pace, "wind": _dir}), null, n)
	g.material_override.render_priority = 1 if n == 0 else 0
	if n > 0:
		for i in n:
			g.multimesh.set_instance_custom_data(i, Color(fmod((i - n / 2) * 0.37, 1.0), 0, 0))
			g.multimesh.set_instance_color(i, WHITE)
	_walk.append([g if n == 0 else g.multimesh, first, gap])


## Something in the sky, `off` metres away, `turn` from the way the hero looks.
func _far(mesh: Mesh, kind: int, off: float, turn: float, up: float, more := {}) -> Node3D:
	if _sky == null:
		_sky = Node3D.new()
		root.add_child(_sky)
	var n := _node(mesh, _mat(kind, more, 0.0, 0.0, "far"), _sky)
	n.rotation.y = ow.cam_yaw + turn
	n.position = n.basis * Vector3(0, up, -off)
	return n


# ---------------------------------------------------------------- the weathers

func _rain() -> void:
	_drift("streak", 280, [Color(0.86, 0.92, 1.0, 0.7), Color(0.7, 0.78, 0.9, 0.7)], 26, 14, 1.0, 1.0, 0, 2)
	_ground("ring", 60, [Color(0.86, 0.92, 1.0, 0.75)], 0.7, 13.0, 1.1, 0.8, 0.5)


func _petals() -> void:
	_drift("petal", 1100, ["#F2BFC8", PALE, "#F2BFC8", "#E58FA4", "#F8DDE0"], 34, 10, 1.5, 2.2, 4)
	_strokes(8)
	_drift("blossom", 30, [PALE, "#F2BFC8"], 30, 8, 1.1, 1.6, 5)
	_ground("petal", 300, ["#F2BFC8", "#F8DDE0", PALE, "#E58FA4"], 16.0, 14.0, 1.6)


func _fox() -> void:
	_drift("streak", 300, [Color("#FFF1C9", 0.85), Color(1, 1, 1, 0.7), Color("#F2C877", 0.85)], 26, 14, 1.0, 1.0, 0, 2)
	_ground("ring", 50, [Color("#FFF1C9", 0.7)], 0.7, 13.0, 1.0, 0.8, 0.5)
	_line("fox", 13, -14.4, 2.4, 3.4)
	_line("bride", 0, 0.0, 0.0, 3.4)  # over the one in the middle
	_far(Parts.bow(), 7, 120.0, -0.3, -16.0, {"wind": Vector3.ZERO})


func _mist() -> void:
	_drift("mist", 24, [WHITE], 90, 9, 1.0, 20.0, 0, 1)
	_from += (_from - ow.hero_pos) * 0.75
	_line("strider", 4, -33.0, 22.0, 1.15)


func _devils() -> void:
	var hot: bool = ow._biome == "ashlands"
	_drift("chip", 60, [AMBER, "#FF7A3C"] if hot else ["#B9A57C", "#69768F", "#D9C79C"], 34, 5, 0.8, 5.0, 3)
	_strokes(6, Color("#F0A860") if hot else Color("#F3E3BE"))
	var f := Parts.funnel(Color("#F08A3C") if hot else Color("#D6C6A0"), INK.lerp(Color("#5B2440") if hot else Color("#6B5A3C"), 0.5))
	var m := _mat(6)
	for i in 3:
		_whirls.append(_node(f, m))


func _charms() -> void:
	_drift("charm", 150, [PALE, PALE, "#DCCFA8", PALE, "#A9F0D6"], 36, 10, 1.25, 1.8, 4)
	_strokes(7)


func _snow() -> void:
	_drift("snow", 380, [WHITE, PALE, "#DDE8FF"], 32, 11, 0.42, 0.8)
	_ground("snow", 170, [WHITE, "#DDE8FF"], 20.0, 14.0, 1.4, 0.25)


func _hail() -> void:
	_drift("streak", 260, [WHITE, "#C4D2E8"], 30, 15, 1.0, 1.0, 0, 2)
	_strokes(4)
	_ground("ball", 200, [WHITE], 1.2, 12.0, 1.3, 0.0, 0.0, 5)
	_far(Parts.shape("drummer"), 7, 88.0, 0.3, 17.0, {"spin": 8.0, "wind": Vector3.ZERO}).scale *= 1.25


func _aurora() -> void:
	_drift("petal", 70, [JADE, AMBER, JADE], 34, 11, 0.6, 1.2)
	for a: Array in [[JADE, 150, 0.25, 34], ["#4FC7D9", 190, -0.75, 46], ["#7BE6A6", 180, 1.2, 40]]:
		_far(Parts.sheet(72, Color(a[0]), Vector2(220, 60)), 8, a[1], a[2], a[3]).rotation.y += a[2] * 0.3


## Posts come up out of the heather down the wind, a bell and a streamer on each, as far as the heap of hats.
func _bells() -> void:
	_drift("sprig", 260, [WHITE], 36, 8, 1.1, 2.6, 4)
	_drift("cap", 26, [WHITE, "#E8CFA4", "#B9CCF0"], 30, 7, 1.1, 5.0, 4, 1)
	_strokes(12)
	var post := _mat(7, {"wind": Vector3.ZERO, "spin": 0.0})
	var cloth := _mat(9, {"wind": wind * 0.15})
	_from = ow.hero_pos + wind * 6.6
	for i in 5:
		var p := ow.hero_pos + wind * (0.8 + 1.2 * i)
		if not Land.is_water(p.x, p.z) and Land.road_dist(p.x, p.z) > 2.5 and ow.mover.is_free(p):
			p.y = Land.walk_height(p.x, p.z)
			_node(Parts.shape("post"), post).position = p
			for lap in 2:
				var t := _node(Parts.sheet(9, [INK, PALE][lap]), cloth)
				t.position = p + Vector3.UP * 2.5
				t.scale.y = 1.3 - 0.3 * lap


# ---------------------------------------------------------------- what is found

func _give() -> void:
	_given = _slot
	_drop_gift()
	var at := _from
	if id == "petals":
		at = ow.hero_pos + Vector3.FORWARD.rotated(Vector3.UP, ow.cam_yaw + randf_range(-0.9, 0.9)) * 11.0
	elif id == "fox":
		at = _walker(0.0)
		Run.captions.append("They've left something where they passed.")
	if Land.is_water(at.x, at.z):
		at = ow.hero_pos
	at = ow.mover.free_near(at)
	at.y = Land.walk_height(at.x, at.z)
	gift = _node(Parts.shape("gift_" + id), Mats.fresh_shaded("weather", {"kind": 7}), ow)
	gift.position = at
	_left = GIFT_LASTS
	ents = [{"id": "weather_gift", "type": "spot", "verb": "PICK UP", "pos": at, "label": GIFTS[id][2], "height": 1.3, "node": null, "use": _take.bind(GIFTS[id])}]


func _drop_gift() -> void:
	if gift != null:
		gift.queue_free()
	gift = null
	ents = []


func _take(row: Array) -> void:
	Run.data.gold = int(Run.data.gold) + int(row[1])
	Run.captions.append(row[3] % row[1])
	Sfx.ui("coin")
	_drop_gift()
	ow._collect_ents()
	Run.save()
