extends RefCounted
## What can be heard from where it is (docs/CALLS.md): the leaning pagoda's bell half a mile off, the bamboo knocker of a teahouse, an axe
## behind a lodge, the wind across the giant's sword, and, close by a hideout nobody has got into yet, somebody humming. Each comes from
## its own side and grows as one nears it, so a place can be found by ear. One of play.gd's kinds; the sounds are land_*.ogg of
## audio/fx/ (tools/audio/land_sfx.py), in no pack, fetched the first time one is wanted.

const Play := preload("res://land/play.gd")
const Far := preload("res://land/far_sound.gd")
const REGIONS_GD := "res://land/regions.gd"
const HIDDEN_GD := "res://land/play_hidden.gd"

## what stands there (a piece of regions.json, or "den"): the sound, how loud (dB), its pitch, how far it carries at full strength and at all (metres), how
## many seconds between, at least and at most, how high up it comes from, and whether only by day
const CALLS := {
	"pagoda": ["land_bell", -4.0, 1.0, 26.0, 170.0, 24.0, 32.0, 11.0, false],
	"teahouse": ["land_sozu", -6.0, 1.0, 9.0, 48.0, 11.0, 16.0, 1.0, false],
	"farm": ["land_furin", -14.0, 1.0, 6.0, 34.0, 8.0, 17.0, 2.6, false],
	"fox": ["land_furin", -19.0, 1.5, 4.0, 16.0, 9.0, 18.0, 1.4, false],
	"lodge": ["land_chop", -8.0, 1.0, 9.0, 60.0, 2.1, 2.6, 1.0, true],
	"mill": ["land_wheel", -9.0, 1.0, 8.0, 42.0, 2.7, 3.1, 1.5, false],
	"greatsword": ["land_moan", -6.0, 1.0, 14.0, 90.0, 9.0, 17.0, 9.0, false],
	"colossus": ["land_moan", -9.0, 0.72, 11.0, 60.0, 12.0, 21.0, 6.0, false],
	"banner": ["land_flap", -15.0, 1.0, 5.0, 26.0, 2.5, 6.5, 4.0, false],
	"den": ["land_hum", -13.0, 1.0, 5.0, 24.0, 6.5, 11.0, 0.9, false],
}
const CHOPS := 6          # an axe goes this often, and then its owner looks at the log
const BREATH := 14.0      # for so many seconds
const QUIET := [Vector3(12, 62, 60), Vector3(-112, 40, 60)]  # Hearthvale and Greywood: nothing new there yet
const PLAYERS := 3

var ow: Overworld
var on := false
var heard := {}           # kind -> how often it has called, for the robot
var near: Array = []      # the sources in earshot
var _all: Array = []      # {"kind", "at", "next", "n", "circle"}
var _out: Array[AudioStreamPlayer3D] = []
var _t := 0.0
var _look := 0.0


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	on = Play.live(ow, "calls")
	if not on:
		return
	var regions: GDScript = load(REGIONS_GD)
	for r: Array in regions.rows():
		_add(r[0], r[0], Vector2(r[1], r[2]), float(regions.BUILT[r[0]].r) * float(r[4]))
	for id: String in load(HIDDEN_GD).SITES:
		_add("den", id, load(HIDDEN_GD).SITES[id][0], 0.0)


func _add(kind: String, id: String, at: Vector2, r: float) -> void:
	if CALLS.has(kind) and not QUIET.any(func(q: Vector3) -> bool: return at.distance_to(Vector2(q.x, q.y)) < q.z):
		_all.append({"kind": kind, "id": id, "at": Vector3(at.x, Land.height(at.x, at.y) + CALLS[kind][7], at.y), "next": -1.0, "n": 0, "circle": Vector3(at.x, at.y, r)})


func frame(delta: float) -> void:
	if not on:
		return
	_t += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.7
		_listen()
	for s: Dictionary in near:
		if _t >= s.next:
			_call(s)


## What is in earshot now. Something new to it waits a moment: nothing speaks the instant one steps over a line.
func _listen() -> void:
	var day := sin(ow.sky._day * TAU) > -0.2
	var h := ow.hero_pos
	var now: Array = []
	for s: Dictionary in _all:
		var c: Array = CALLS[s.kind]
		if h.distance_to(s.at) > c[4] or (c[8] and not day) or not _there(s):
			continue
		if s not in near:
			s.next = _t + randf_range(0.8, 0.8 + c[5] * 0.5)
			Far.want(c[0], 2 if c[0] == "land_hum" else 1)
		now.append(s)
	near = now


## Still standing, and for a den: nobody has got in.
func _there(s: Dictionary) -> bool:
	if s.kind == "den":
		return not (Run.data.get("hidden", {}).get("in", []) as Array).has(s.id)
	return not load(REGIONS_GD)._held(ow, s.circle)


func _call(s: Dictionary) -> void:
	var c: Array = CALLS[s.kind]
	s.n += 1
	s.next = _t + (BREATH if s.kind == "lodge" and s.n % CHOPS == 0 else randf_range(c[5], c[6]))
	heard[s.kind] = int(heard.get(s.kind, 0)) + 1
	var all: Array = Sfx._streams.get(c[0], [])
	if all.is_empty():
		return
	var p := _free()
	if p == null:
		return  # three things are being said already
	p.stream = all[s.n % all.size()]
	p.position = s.at
	p.volume_db = c[1]
	p.pitch_scale = c[2] * randf_range(0.97, 1.03)
	p.unit_size = c[3]
	p.max_distance = c[4]
	p.play()


func _free() -> AudioStreamPlayer3D:
	for p in _out:
		if not p.playing:
			return p
	if _out.size() >= PLAYERS:
		return null
	var n := AudioStreamPlayer3D.new()
	n.attenuation_filter_cutoff_hz = 20500.0
	if Sfx._sfx_bus():
		n.bus = &"Sfx"
	ow.add_child(n)
	_out.append(n)
	return n
