extends RefCounted
## The light of the hour on the land in the cel look (docs/HOURS.md): dawn, day, dusk and deep night laid over the light that
## look.gd has just set, so that the regions' own colours, BOOOKINESS and the painted skies all read on through it. look.gd
## `env` calls `tint` once a frame, on the desktop tier. At BASE, the hour the game begins at and the one every pin and picture is
## taken at, nothing is changed at all; for a test robot without `--live=hours` that is so at every hour.
## The moon never leaves: by day it is pale, at night it is most of what there is.

const Play := preload("res://land/play.gd")

const BASE := 0.3          # overworld_bot.gd GOLDEN_DAY, overworld_sky.gd's first hour
const STEPS := 480.0       # the sky takes this many steps a day: each redraws its reflection map, and a day is 480 seconds
## The hours: 0 the sun comes up, 0.25 noon, 0.5 it goes down, 0.75 midnight.
const DAWN := 0.985
const DUSK := 0.5

## By hour: amb, key: what the flat light and the key light are multiplied by; up: how high the key stands (0.9 is as always, lower is
## longer shadows); air, top, hi, lo, cloud, moon: a colour and how far the haze, the sky, the painting's lights and darks, the clouds
## and the moon go to it.
const SAME := {"amb": [Color.WHITE, 1.0], "key": [Color.WHITE, 1.0], "up": 0.9, "air": [Color("#9DB0CC"), 0.0], "top": [Color("#4A6398"), 0.0],
	"hi": [Color("#E9EEF2"), 0.0], "lo": [Color("#2A3A68"), 0.0], "cloud": [Color("#F4EFE2"), 0.0], "moon": [Color("#F0F2DB"), 0.0]}
const DAY := {"amb": [Color("#FFFBF0"), 1.2], "key": [Color("#FFF3D6"), 1.3], "up": 1.15, "air": [Color("#C3D0D8"), 0.5], "top": [Color("#5B7FB4"), 0.62],
	"hi": [Color("#F6F2E4"), 0.6], "lo": [Color("#40619C"), 0.62], "cloud": [Color("#F8F3E6"), 0.6], "moon": [Color("#DCE6EE"), 0.8]}
const PEACH := {"amb": [Color("#FFE6D4"), 0.98], "key": [Color("#FFC8A0"), 1.6], "up": 0.4, "air": [Color("#F0B48C"), 0.6], "top": [Color("#6C6C9C"), 0.6],
	"hi": [Color("#FFCFA4"), 0.8], "lo": [Color("#4B4678"), 0.6], "cloud": [Color("#FFD9B8"), 0.7], "moon": [Color("#FBE9D2"), 0.8]}
const EMBER := {"amb": [Color("#DCC6EA"), 0.92], "key": [Color("#F29A7C"), 1.5], "up": 0.36, "air": [Color("#C8604E"), 0.55], "top": [Color("#43326E"), 0.7],
	"hi": [Color("#F0805A"), 0.78], "lo": [Color("#2A1B50"), 0.7], "cloud": [Color("#E8785C"), 0.7], "moon": [Color("#FFD9A6"), 1.0]}
const VIOLET := {"amb": [Color("#BFB4E6"), 0.84], "key": [Color("#C9A0D8"), 0.95], "up": 0.6, "air": [Color("#5E4A84"), 0.66], "top": [Color("#231C4C"), 0.7],
	"hi": [Color("#9C7CC4"), 0.75], "lo": [Color("#140F34"), 0.7], "cloud": [Color("#7A5E9E"), 0.7], "moon": [Color("#F8EBC8"), 1.0]}
const NIGHT := {"amb": [Color("#8C9CDC"), 0.78], "key": [Color("#A4BCF4"), 0.8], "up": 1.0, "air": [Color("#1E2A56"), 0.72], "top": [Color("#0C1230"), 0.82],
	"hi": [Color("#5468A8"), 0.78], "lo": [Color("#080B20"), 0.85], "cloud": [Color("#35437A"), 0.75], "moon": [Color("#FFFCE6"), 1.0]}
const HOURS := [[0.0, PEACH], [0.03, PEACH], [0.11, DAY], [0.24, DAY], [BASE, SAME], [0.36, DAY], [0.43, DAY], [0.49, EMBER], [0.525, EMBER], [0.58, VIOLET], [0.65, NIGHT], [0.9, NIGHT],
	[0.97, PEACH], [1.0, PEACH]]

static var _ow: Object
static var _live := false


## Called by look.gd when the land's sky (`sky`, an OverworldSky) and its parameters `p` have been set for this frame.
static func tint(sky: Node, p: Dictionary) -> void:
	if sky.ow != _ow:
		_ow = sky.ow
		_live = Play.live(sky.ow, "hours")
	if _live:
		wash(sky._env, sky._sun, sky.ow.get_viewport().get_camera_3d(), p, sky._day)


static func wash(e: Environment, sun: DirectionalLight3D, cam: Camera3D, p: Dictionary, day: float) -> void:
	var a := at(day)
	p["moon"] = SAME.moon[0]
	if a[2] == 0.0 and a[0] == SAME:
		return
	e.ambient_light_color = _mix(a, "amb")
	e.ambient_light_energy *= _amt(a, "amb")
	sun.light_color = _mix(a, "key")
	sun.light_energy *= _amt(a, "key")
	_turn(sun, cam, lerpf(a[0].up, a[1].up, a[2]))
	# What the sky's own picture is made with goes in steps, once a second at most.
	var s := at(roundf(day * STEPS) / STEPS)
	e.fog_light_color = _to(e.fog_light_color, s, "air")
	for k in [["horizon", "air"], ["top", "top"], ["cloud", "cloud"], ["moon", "moon"], ["below", "air"], ["grade_hi", "hi"], ["grade_lo", "lo"]]:
		if p.has(k[0]):
			p[k[0]] = _to(p[k[0]], s, k[1])


## The two hours `day` lies between and how far it is from the one to the other.
static func at(day: float) -> Array:
	day = fposmod(day, 1.0)
	for i in range(1, HOURS.size()):
		if day <= HOURS[i][0]:
			var w := smoothstep(HOURS[i - 1][0], HOURS[i][0], day)
			return [HOURS[i][1], HOURS[i][1], 0.0] if w == 1.0 else [HOURS[i - 1][1], HOURS[i][1], w]
	return [PEACH, PEACH, 0.0]


static func _mix(a: Array, key: String) -> Color:
	return (a[0][key][0] as Color).lerp(a[1][key][0], a[2])


static func _amt(a: Array, key: String) -> float:
	return lerpf(a[0][key][1], a[1][key][1], a[2])


static func _to(c: Color, a: Array, key: String) -> Color:
	return c.lerp(a[0][key][0], a[0][key][1]).lerp(c.lerp(a[1][key][0], a[1][key][1]), a[2])


## look.gd `_key_at` with the light `up` high: over the left shoulder of whoever is looking.
static func _turn(key: DirectionalLight3D, cam: Camera3D, up: float) -> void:
	if cam == null:
		return
	var b := cam.global_transform.basis
	var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var back := Vector3(b.z.x, 0.0, b.z.z).normalized()
	key.global_basis = Basis.looking_at((right * 0.62 - Vector3.UP * up - back * 0.4).normalized(), Vector3.UP)
