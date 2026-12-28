extends RefCounted
## What a hall is dressed in (docs/DUNGEONS.md, "Look and content"): floors, walls, beams, lanterns, charms, pines, all put
## into one dungeon_look.gd mesh. A hall's `theme.kit` picks the colours and the manner:
##   water  flooded timber: weathered planks, vermilion rails over black water, plaster and moonlit screens, bonsai pines
##   vault  tight stone and dark timber hung with paper lanterns
##   paper  bright paper screens, brush strokes and the shadows of people on them, tatami, black lacquer, jade seals
##   moor   the oldest: rough stone gone to moss, stone lanterns, nothing hung but a few lamps
##   drum   red lacquer timber and brass on indigo plaster: dressed as plain is, in the drum hall's colours
##   plain  timber and plaster (a hall that names no kit)
##   pine   the plain manner in dark timber and pine-green plaster, for a hall grown through with roots (root_court)
##   noodle a cellar kitchen: pale cedar and warm plaster, indigo door curtains with the house's ring, red paper lanterns,
##          shelves of bowls, menu boards, noodles on racks under the beams and a stockpot in the corners (noodle_house)
## dungeon_build.gd calls it once a floor; nothing here is kept. What varies is picked from where it stands, so a floor
## looks the same every time. `lean` (the phone tier) drops the ink line, the small lattice and most of the lanterns.

const Mesher := preload("res://scripts/dungeon_look.gd")

## Colours as seen: what the key light lights is drawn at about its own colour, and a lamp's pool lifts it from there, so
## these are the palette's darks (indigo, slate, timber) and the amber does the rest.
const KITS := {
	"plain": {"stone": Color("#525E7C"), "floor": Color("#5C473B"), "wood": Color("#4C3630"), "wall_c": Color("#2C3557"), "trim": Color("#1C1A28"), "rail_c": Color("#4C3630"),
		"fog": Color("#141930"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#141930")},
	"water": {"stone": Color("#4A567A"), "floor": Color("#574C50"), "wood": Color("#3F3238"), "wall_c": Color("#27315A"), "trim": Color("#191A2A"), "rail_c": Color("#C2351F"),
		"fog": Color("#121934"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#1A2347")},
	"vault": {"stone": Color("#414963"), "floor": Color("#3E445E"), "wood": Color("#3E2B28"), "wall_c": Color("#222942"), "trim": Color("#17141E"), "rail_c": Color("#3E2B28"),
		"fog": Color("#0E1020"), "sky_top": Color("#0B0C16"), "sky_low": Color("#0E1020")},
	"moor": {"stone": Color("#4C5A5E"), "floor": Color("#43504F"), "wood": Color("#3A2F2A"), "wall_c": Color("#26313A"), "trim": Color("#161A20"), "rail_c": Color("#3A2F2A"),
		"fog": Color("#101A20"), "sky_top": Color("#0A0F14"), "sky_low": Color("#16252B")},
	"pine": {"stone": Color("#4A5A4E"), "floor": Color("#4A4336"), "wood": Color("#30281F"), "wall_c": Color("#26402F"), "trim": Color("#131C17"), "rail_c": Color("#3A2F2A"),
		"fog": Color("#10201A"), "sky_top": Color("#0A120F"), "sky_low": Color("#16281F")},
	"drum": {"stone": Color("#4A4660"), "floor": Color("#4E3A36"), "wood": Color("#6A2420"), "wall_c": Color("#2C3557"), "trim": Color("#14151F"), "rail_c": Color("#D9A441"),
		"fog": Color("#161426"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#1C1830")},
	"paper": {"stone": Color("#5E6884"), "floor": Color("#75714E"), "wood": Color("#2B2432"), "wall_c": Color("#A9A290"), "trim": Color("#15141F"), "rail_c": Color("#15141F"),
		"fog": Color("#2C3557"), "sky_top": Color("#141830"), "sky_low": Color("#2C3557")},
	"glass": {"stone": Color("#8A6A58"), "floor": Color("#6E5C54"), "wood": Color("#4E3430"), "wall_c": Color("#5A443E"), "trim": Color("#14151F"), "rail_c": Color("#8FD1C4"),
		"fog": Color("#2A1A16"), "sky_top": Color("#120C0E"), "sky_low": Color("#3A2016"), "amb": Color(0.58, 0.48, 0.44), "west": Color("#8FD1C4"), "east": Color("#FFB347"), "mid": Color("#A9C2F2")},
	"noodle": {"stone": Color("#8C7460"), "floor": Color("#A8845C"), "wood": Color("#7A5236"), "wall_c": Color("#C9B48A"), "trim": Color("#2A1C18"), "rail_c": Color("#B23A2A"),
		"fog": Color("#2E1E16"), "sky_top": Color("#140E0C"), "sky_low": Color("#4A2A18"), "amb": Color(0.66, 0.56, 0.46), "cloth": Color("#2C3557")},
}
## A floor's own colours over its hall's kit (dungeons.json, a floor's `theme.tint`). The Glass Kiln: the warm sheds are
## the kit itself, then the glass house by moonlight, then the pit under the furnace. `west`, `east` and `mid` are the
## glass of each wing, so that the windows say which way one is facing.
const TINTS := {
	"cool": {"stone": Color("#64798A"), "floor": Color("#586A72"), "wood": Color("#2C3557"), "wall_c": Color("#3C4E66"), "fog": Color("#17262E"), "sky_top": Color("#0D0F1A"), "sky_low": Color("#1E3440"),
		"amb": Color(0.44, 0.54, 0.66), "west": Color("#8FD1C4"), "east": Color("#A9C2F2"), "mid": Color("#DDEFE6")},
	"deep": {"stone": Color("#5A3A34"), "floor": Color("#4A3432"), "wood": Color("#2A1A1C"), "wall_c": Color("#3A2426"), "fog": Color("#30140C"), "sky_top": Color("#0D0A0E"), "sky_low": Color("#4A1E10"),
		"amb": Color(0.6, 0.38, 0.3), "west": Color("#FFB347"), "east": Color("#C9482E"), "mid": Color("#FF8A3C"), "paper": Color("#B9A383"), "high": 0.5},
	# The Midnight Noodle House: the kitchen is the kit itself; the dining floor is dark lacquer and vermilion under its
	# lanterns; the stock cellar is damp stone-grey timber with a green door cloth.
	"dine": {"floor": Color("#6A3A2E"), "wood": Color("#3A2220"), "wall_c": Color("#8E3A2C"), "fog": Color("#2A1410"), "sky_low": Color("#5A2416"), "amb": Color(0.68, 0.5, 0.42), "cloth": Color("#14151F")},
	"cellar": {"stone": Color("#6E7468"), "floor": Color("#77705C"), "wood": Color("#4A4438"), "wall_c": Color("#7F8672"), "fog": Color("#1C2420"), "sky_top": Color("#0E1210"), "sky_low": Color("#2E3A30"),
		"amb": Color(0.5, 0.58, 0.5), "cloth": Color("#43654C")},
}
const INK := Color("#14151F")
const PAPER := Color("#EFE7D2")
const PINE := Color("#54805F")
const RED := Color("#E2402E")
const JADE := Color("#3FE0B0")
const AMBER := Color("#FFB347")
const MOON := Color("#A9C2F2")
const BRASS := Color("#D9A441")

var l: Mesher
var t := {}
var kit := "plain"
var lean := false
## The laptop's modelled pieces (game/halls/) stand for the built ones: the desktop tier.
var models := Run.quality_allows("models")
## The kits of stone: walls of blocks, stone steps.
var stony := false
## Lamps found while dressing, beyond the stands: [at, reach, colour].
var pools: Array = []


func _init(look: Mesher, theme: Dictionary, on_phone: bool) -> void:
	l = look
	t = theme
	kit = str(theme.get("kit", "plain"))
	stony = kit in ["vault", "moor"]
	lean = on_phone


## A number from 0 to 1 that belongs to a place.
static func at_random(x: float, z: float, k := 0.0) -> float:
	return fposmod(sin(x * 12.9898 + z * 78.233 + k * 37.719) * 43758.5453, 1.0)


static func shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1))


# ---------------------------------------------------------------- floors

## A flat floor. `look`: plank, tatami, stone, log, or the name of a colour of the theme (plain).
func ground(r: Rect2, y: float, look: String, over_drop: bool) -> void:
	var c := r.get_center()
	match look:
		"log":
			_log(r, y)
			return
		"plank":
			l.box(Vector3(r.size.x, 0.3, r.size.y), Vector3(c.x, y - 0.17, c.y), t.trim, over_drop)
			_planks(r, y, t.floor, r.size.x > r.size.y)
		"deck":
			# A walkway: boards across it on two long bearers.
			var long_x := r.size.x > r.size.y
			for side: float in [-1.0, 1.0]:
				var off := (r.size.y if long_x else r.size.x) * 0.5 - 0.09
				l.box(Vector3(r.size.x, 0.26, 0.18) if long_x else Vector3(0.18, 0.26, r.size.y), Vector3(c.x, y - 0.13, c.y + side * off) if long_x else Vector3(c.x + side * off, y - 0.13, c.y), t.rail_c)
			_planks(r.grow_individual(0.0, -0.17, 0.0, -0.17) if long_x else r.grow_individual(-0.17, 0.0, -0.17, 0.0), y - 0.004, t.floor, not long_x, 0.1)
		"tatami":
			l.box(Vector3(r.size.x, 0.3, r.size.y), Vector3(c.x, y - 0.17, c.y), t.trim, over_drop)
			_tatami(r, y)
		"stone":
			l.box(Vector3(r.size.x, 0.3, r.size.y), Vector3(c.x, y - 0.17, c.y), shade(t.stone, 0.55), over_drop)
			_flags(r, y)
		_:
			l.box(Vector3(r.size.x, 0.5, r.size.y), Vector3(c.x, y - 0.25, c.y), t.get(look, t.floor), over_drop)


## Boards running along x (or z), each its own tone; `thick` gives them an edge, for a walkway seen from below.
func _planks(r: Rect2, y: float, c: Color, along_x: bool, thick := 0.0) -> void:
	var long_ := 3.4 if not lean else 6.0
	var w := r.size.y if along_x else r.size.x
	var e := r.size.x if along_x else r.size.y
	var n := maxi(1, int(round(w / (0.52 if not lean else 1.1))))
	var bw := w / n
	for i in n:
		var a := -long_ * fposmod(i * 0.37, 1.0) if thick == 0.0 else 0.0
		while a < e - 0.01:
			var a0 := maxf(a, 0.0)
			var a1 := minf(a + long_, e) if thick == 0.0 else e
			a = a1
			var m := (a0 + a1) * 0.5
			var off := (i + 0.5) * bw
			var p := Vector3(r.position.x + (m if along_x else off), y, r.position.y + (off if along_x else m))
			var tone := shade(c, 0.86 + 0.24 * at_random(p.x, p.z))
			var hx := (a1 - a0) * 0.5 - 0.012 if along_x else bw * 0.5 - 0.014
			var hz := bw * 0.5 - 0.014 if along_x else (a1 - a0) * 0.5 - 0.012
			if thick > 0.0:
				l.box(Vector3(hx * 2.0, thick, hz * 2.0), p - Vector3(0, thick * 0.5, 0), tone, false)
			else:
				l.quad(p, Vector3(0, 0, hz), Vector3(hx, 0, 0), tone)


## Mats of one by two, laid turn about, with a dark cloth edge down their long sides.
func _tatami(r: Rect2, y: float) -> void:
	var nx := maxi(1, int(round(r.size.x / 1.9)))
	var nz := maxi(1, int(round(r.size.y / 1.9)))
	var s := Vector2(r.size.x / nx, r.size.y / nz)
	for i in nx:
		for j in nz:
			for k in 2:
				var turn := (i + j) % 2 == 0
				var half := Vector2(s.x * 0.25, s.y * 0.5) if turn else Vector2(s.x * 0.5, s.y * 0.25)
				var at := r.position + Vector2((i + 0.5) * s.x, (j + 0.5) * s.y) + (Vector2(half.x, 0) if turn else Vector2(0, half.y)) * (k * 2 - 1)
				var p := Vector3(at.x, y, at.y)
				l.quad(p, Vector3(0, 0, half.y - 0.012), Vector3(half.x - 0.012, 0, 0), shade(t.floor, 0.92 + 0.14 * at_random(p.x, p.z)))
				if lean:
					continue
				for side: float in [-1.0, 1.0]:
					var o := Vector3(side * (half.x - 0.05), 0.003, 0) if turn else Vector3(0, 0.003, side * (half.y - 0.05))
					l.quad(p + o, Vector3(0, 0, (half.y if turn else 0.05) - 0.012), Vector3((0.05 if turn else half.x) - 0.012, 0, 0), t.trim)


## Flagstones: courses of uneven lengths.
func _flags(r: Rect2, y: float) -> void:
	var n := maxi(1, int(round(r.size.y / 1.1)))
	var d := r.size.y / n
	for i in n:
		var x := 0.0
		var k := 0
		while x < r.size.x - 0.01:
			var w := 0.9 + 0.9 * at_random(i + r.position.x, k + r.position.y)
			if r.size.x - x - w < 0.6:
				w = r.size.x - x
			var p := Vector3(r.position.x + x + w * 0.5, y, r.position.y + (i + 0.5) * d)
			l.quad(p, Vector3(0, 0, d * 0.5 - 0.02), Vector3(w * 0.5 - 0.02, 0, 0), _mossy(shade(t.stone, 0.8 + 0.3 * at_random(p.x, p.z)), 0.3, p.x + p.z))
			x += w
			k += 1


## A log to cross on: round below, a hewn face on top, cut ends.
func _log(r: Rect2, y: float) -> void:
	var c := r.get_center()
	var along_x := r.size.x > r.size.y
	var w := minf(r.size.x, r.size.y)
	var e := maxf(r.size.x, r.size.y)
	if models and _modelled_log(r, y, along_x, w, e):
		return
	var rad := w * 0.56
	var frame := Transform3D(Basis(Vector3.BACK, -PI * 0.5) if along_x else Basis(Vector3.RIGHT, PI * 0.5), Vector3(c.x, y - rad * 0.87, c.y))
	var bark := Color("#5A4238")
	l.turned(frame, [[0.0, -e * 0.5 - 0.02], [rad, -e * 0.5], [rad, e * 0.5], [0.0, e * 0.5 + 0.02]], 9, [Color("#B08A62"), bark, Color("#B08A62")])
	var u := Vector3(0, 0, w * 0.32)
	var v := Vector3(e * 0.5 - 0.05, 0, 0)
	if not along_x:
		u = Vector3(0, 0, e * 0.5 - 0.05)
		v = Vector3(w * 0.32, 0, 0)
	l.quad(Vector3(c.x, y + 0.004, c.y), u, v, Color("#9A7654"))
	# A straw rope near each end: here the footing is sure.
	for side: float in [-1.0, 1.0]:
		var o := side * (e * 0.5 - 0.55)
		var f2 := frame
		f2.origin += Vector3(o, 0, 0) if along_x else Vector3(0, 0, o)
		l.turned(f2, [[rad + 0.05, -0.09], [rad + 0.05, 0.09]], 9, Color("#C8B07A"), false)


## The laptop's colour names in this hall's own colours (Mesher.model `tint`).
func tint() -> Dictionary:
	if _tint.is_empty():
		_tint = {"leather": [shade(t.wood, 1.25), 0.0], "robe_charcoal": [shade(t.trim, 1.25), 0.0], "iron_grey": [t.stone, 0.0], "iron_dark": [shade(t.stone, 0.72), 0.0],
			"steel": [shade(t.gold, 0.8), 0.0], "bone_ivory": [Color("#C8B07A"), 0.0], "cloth_bone": [t.paper if kit != "water" else Color("#93A9D8"), 0.4],
			"verdigris": [t.seal, 0.8], "ember": [Color("#FFD48A"), 1.0], "blood_dark": [shade(RED, 0.75), 0.0]}
	return _tint


var _tint := {}


## A modelled piece into this mesh, in the hall's colours; false on the phone tier, or when it is not there: build it then.
func put(file: String, at := Transform3D.IDENTITY, ink := true) -> bool:
	return models and l.model(file, at, ink, tint())


## The same from the laptop's pieces (Full tier): 2 m middles, stretched to fit, between two bound ends. Their top is flat
## and at the walking height, as the built one's.
func _modelled_log(r: Rect2, y: float, along_x: bool, w: float, e: float) -> bool:
	if Mesher.model_of("hall_log_mid").is_empty() or Mesher.model_of("hall_log_end").is_empty():
		return false
	var c := r.get_center()
	var mid := Vector3(c.x, y, c.y)
	var turn := Basis(Vector3.UP, PI * 0.5) if along_x else Basis.IDENTITY
	var fat := w / 0.9
	var run := e - 1.0  # each end is half a metre long
	var n := maxi(1, int(round(run / 2.0)))
	for i in n:
		l.model("hall_log_mid", Transform3D(turn * Basis.from_scale(Vector3(fat, 1.0, run / n * 0.5)), mid + turn * Vector3(0, 0, -run * 0.5 + (i + 0.5) * run / n)))
	l.model("hall_log_end", Transform3D(turn * Basis.from_scale(Vector3(fat, 1, 1)), mid + turn * Vector3(0, 0, -e * 0.5 + 0.5)))
	l.model("hall_log_end", Transform3D(turn * Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(fat, 1, 1)), mid + turn * Vector3(0, 0, e * 0.5 - 0.5)))
	return true


## A slope: treads from the low edge to the high one, a stringer down each side.
func stairs(s: Dictionary) -> void:
	var r: Rect2 = s.rect
	var ax: bool = s.axis == "x"
	var run_ := r.size.x if ax else r.size.y
	var rise: float = s.y2 - s.y
	var n := maxi(2, int(ceil(maxf(absf(rise) / 0.22, run_ / 0.7))))
	var c := r.get_center()
	for i in n:
		var k := (i + 0.5) / n
		var y := lerpf(s.y, s.y2, k)
		var o := (k - 0.5) * run_
		l.box(Vector3(run_ / n + 0.02, 0.3, r.size.y) if ax else Vector3(r.size.x, 0.3, run_ / n + 0.02), Vector3(c.x + (o if ax else 0.0), y - 0.15, c.y + (0.0 if ax else o)),
			shade(t.floor if not stony else t.stone, 0.84 + 0.2 * (i % 2)), false)


## What holds a walkway up: pairs of posts down to the floor below, braced, with a tie under the boards.
func piles(r: Rect2, y: float, low: float) -> void:
	var long_x := r.size.x > r.size.y
	var e := maxf(r.size.x, r.size.y)
	var w := minf(r.size.x, r.size.y)
	var n := maxi(1, int(round(e / 4.2)))
	for i in n:
		var o := ((i + 0.5) / n - 0.5) * e
		var c := r.get_center() + (Vector2(o, 0) if long_x else Vector2(0, o))
		var off := maxf(w * 0.5 - 0.2, 0.0)
		for side: float in ([-1.0, 1.0] if off > 0.25 else [0.0]):
			var p := c + (Vector2(0, off * side) if long_x else Vector2(off * side, 0))
			l.box(Vector3(0.24, y - low - 0.2, 0.24), Vector3(p.x, (y - 0.25 + low) * 0.5, p.y), t.wood)
			l.box(Vector3(0.5, 0.3, 0.5), Vector3(p.x, low + 0.15, p.y), t.stone, not lean)
		if off > 0.25 and not lean:
			l.box(Vector3(0.14, 0.18, w + 0.5) if long_x else Vector3(w + 0.5, 0.18, 0.14), Vector3(c.x, y - 0.9, c.y), t.wood)


## A handrail along both long sides of a surface whose data says `rail`.
func rail(r: Rect2, y: float) -> void:
	var long_x := r.size.x > r.size.y
	var e := maxf(r.size.x, r.size.y)
	var w := minf(r.size.x, r.size.y)
	var c := r.get_center()
	for side: float in [-1.0, 1.0]:
		var o := side * (w * 0.5 - 0.06)
		for h in [0.45, 0.9]:
			l.box(Vector3(e, 0.09, 0.09) if long_x else Vector3(0.09, 0.09, e), Vector3(c.x, y + h, c.y + o) if long_x else Vector3(c.x + o, y + h, c.y), t.rail_c, h > 0.5)
		var n := maxi(2, int(round(e / 1.8)) + 1)
		for i in n:
			var a := (float(i) / (n - 1) - 0.5) * (e - 0.14)
			var p := Vector3(c.x + a, y + 0.5, c.y + o) if long_x else Vector3(c.x + o, y + 0.5, c.y + a)
			l.box(Vector3(0.14, 1.05, 0.14), p, t.rail_c)
			l.box(Vector3(0.18, 0.1, 0.18), p + Vector3(0, 0.56, 0), BRASS, false)


# ---------------------------------------------------------------- walls

var _p := Vector3.ZERO
var _a := Vector3.RIGHT
var _o := Vector3.BACK


## A box on the wall being dressed: `x` along it to the box's middle, `y` its foot over the floor, `out` its back from the
## wall's face.
func _on(x: float, y: float, w: float, h: float, d: float, c: Color, ink := false, own := 0.0, out := 0.0) -> void:
	l.box(_a.abs() * w + Vector3.UP * h + _o.abs() * d, _p + _a * x + Vector3.UP * (y + h * 0.5) + _o * (out + d * 0.5), c, ink, own)


## The right hand of someone facing the wall (so that shapes are drawn the right way round).
func _right() -> Vector3:
	return Vector3.UP.cross(_o)


func _sheet(x: float, y: float, w: float, h: float, c: Color, own := 0.0, out := 0.02) -> void:
	l.quad(_p + _a * x + Vector3.UP * (y + h * 0.5) + _o * out, _right() * w * 0.5, Vector3.UP * h * 0.5, c, own)


## One stretch of wall: `p` its start on the floor, `along` and `out` (into the room) its axes. `deep` is how thick the plan
## lets it be, `tall` the height of the room's own wall: what is higher than that is a cellar under a walkway, in stone.
func wall(p: Vector3, along: Vector3, out: Vector3, length: float, height: float, deep: float, tall: float) -> void:
	_p = p
	_a = along
	_o = out
	var body: Color = shade(t.wall_c, 0.8) if kit != "paper" else t.wood
	if length < 0.7 or height < 1.0:
		_on(length * 0.5, -0.5, length, height + 0.5, deep, shade(t.wood, 0.9), false, 0.0, -deep)
		return
	_on(length * 0.5, -0.5, length, height + 0.5, deep, body, false, 0.0, -deep)
	var low := maxf(height - tall, 0.0)
	if low > 0.6:
		_masonry(0.0, 0.0, length, low)
		_on(length * 0.5, low - 0.12, length, 0.24, 0.16, t.wood, true)
	else:
		low = 0.0
	var h := height - low
	# A hall's wall is in two storeys: the panels, and over a rail a row of high screens under the beams.
	var grand := h > 5.4
	var panel := minf(h - 0.7, 3.5 if grand else 2.7)
	var bays := maxi(1, int(round(length / (3.3 if grand else 2.5))))
	var w := length / bays
	if low == 0.0:
		_on(length * 0.5, 0.0, length, 0.34, 0.12, shade(t.stone, 0.9), true)
	for i in bays:
		_bay((i + 0.5) * w, low + 0.34, w - 0.2, panel, i)
		if grand:
			_high((i + 0.5) * w, low + panel + 0.6, w - 0.3, h - panel - 1.05, i)
	if h > 2.6:
		_on(length * 0.5, low + minf(h - 0.4, panel + 0.34), length, 0.16 if not grand else 0.24, 0.12 if not grand else 0.2, t.trim if kit == "paper" else t.wood, true)
		_on(length * 0.5, low + h - 0.3, length, 0.34, 0.2, t.trim if not stony else t.wood, true)
	for i in bays + 1:
		var x := clampf(i * w, 0.11, length - 0.11)
		_on(x, low, 0.22 if not grand else 0.32, h, 0.17 if not grand else 0.24, t.wood if kit != "paper" else t.trim, true)


## The high screen of a bay in a tall hall: lit paper, moonlight, or a dark window with a lattice.
func _high(x: float, y: float, w: float, h: float, i: int) -> void:
	if h < 0.6:
		return
	var roll := at_random(_p.x + _a.x * x, _p.z + _a.z * x, 11.0)
	if stony:
		if i % 2 == 1:
			_masonry(x - w * 0.5, y, w, h)
			return
		_sheet(x, y, w, h, INK)
	elif kit == "paper":
		_sheet(x, y, w, h, PAPER, 0.55 if roll < 0.7 else 0.3)
	elif kit == "water":
		_sheet(x, y, w, h, Color("#93A9D8"), 0.42 if roll < 0.6 else 0.14)
	elif kit == "glass":
		_pane(x, y, w, h, 0.7 if roll < 0.7 else 0.35, roll)
	elif kit == "noodle":
		_sheet(x, y, w, h, Color("#FFD9A0"), 0.6 if roll < 0.75 else 0.35)
	else:
		_sheet(x, y, w, h, PAPER, 0.25)
	var frame: Color = t.trim if kit != "vault" else t.wood
	for e in [y, y + h - 0.09]:
		_on(x, e, w, 0.09, 0.06, frame)
	if lean:
		return
	var n := maxi(2, int(round(w / 0.62)))
	for k in range(1, n):
		_on(x - w * 0.5 + k * w / n, y, 0.05, h, 0.045, frame)


## A free pillar: a stone foot, a square trunk, a bracket under the beams, and on some a long banner to the room.
func pillar(at: Vector3, tall: float, into: Vector3, i: int, w: float) -> void:
	var c: Color = {"water": t.rail_c, "paper": t.trim}.get(kit, t.wood if not stony else shade(t.stone, 0.8))
	l.box(Vector3(w + 0.34, 0.4, w + 0.34), at + Vector3(0, 0.2, 0), t.stone)
	l.box(Vector3(w, tall - 0.4, w), at + Vector3(0, tall * 0.5 + 0.2, 0), c)
	l.box(Vector3(w + 0.1, 0.16, w + 0.1), at + Vector3(0, 0.52, 0), BRASS if kit != "moor" else t.stone, false)
	var side := into.cross(Vector3.UP)
	l.box(into.abs() * 2.2 + side.abs() * 0.34 + Vector3.UP * 0.34, at + Vector3(0, tall - 0.6, 0), shade(t.wood, 0.9), not lean)
	l.box(into.abs() * 1.2 + side.abs() * 0.3 + Vector3.UP * 0.3, at + Vector3(0, tall - 0.95, 0), shade(t.wood, 0.75), false)
	if i % 2 == 1 or kit == "moor":
		return
	# Hung clear of heads and of the camera's line, on the face that looks into the room.
	var p := at + into * (w * 0.5 + 0.05) + Vector3(0, tall - 2.55, 0)
	var right := Vector3.UP.cross(into)
	var cloth: Color = {"water": Color("#22305E"), "vault": shade(RED, 0.5), "paper": PAPER}.get(kit, shade(RED, 0.5))
	if kit == "glass":
		cloth = shade(_wing(at.x), 0.55)
	elif kit == "noodle":
		cloth = t.cloth
	l.box(right.abs() * 1.16 + into.abs() * 0.07 + Vector3.UP * 0.07, p + Vector3(0, 1.32, 0), INK, false)
	l.quad(p, right * 0.5, Vector3.UP * 1.3, cloth, 0.3)
	l.quad(p + into * 0.004 - Vector3(0, 1.1, 0), right * 0.5, Vector3.UP * 0.1, RED if kit != "vault" else BRASS, 0.3)
	if kit == "paper":
		glyph(p + into * 0.012 + Vector3(0, 0.25, 0), right, 0.4, at.x * 3.1 + at.z)
	else:
		var ring: Array = []
		var wide: Array = []
		for k in 10:
			ring.append(Vector2.from_angle(0.7 + k * 0.62) * 0.3)
			wide.append(lerpf(0.075, 0.02, k / 9.0))
		l.stroke(p + into * 0.012 + Vector3(0, 0.35, 0), right, Vector3.UP, ring, wide, PAPER, 0.4)


## What is laid into the floor of a large room: a dark band round it, two lines that lead down its long way, a ring in the
## middle. `y` is the floor.
func inlay(r: Rect2, y: float) -> void:
	var c: Color = {"paper": t.trim, "water": shade(t.wood, 0.72), "plain": t.trim}.get(kit, shade(t.stone, 0.42))
	var hot: Color = {"water": shade(RED, 0.55), "paper": shade(RED, 0.6), "vault": shade(BRASS, 0.55)}.get(kit, shade(t.pine, 0.6))
	if kit == "glass":
		hot = shade(t.mid, 0.5)
	elif kit == "noodle":
		hot = shade(RED, 0.62)
	var m := r.get_center()
	var b := r.grow(-1.7)
	for s: float in [-1.0, 1.0]:
		l.quad(Vector3(m.x, y + 0.008, m.y + s * b.size.y * 0.5), Vector3(0, 0, 0.16), Vector3(b.size.x * 0.5 + 0.16, 0, 0), c)
		l.quad(Vector3(m.x + s * b.size.x * 0.5, y + 0.008, m.y), Vector3(0, 0, b.size.y * 0.5 - 0.16), Vector3(0.16, 0, 0), c)
		if r.size.y >= r.size.x * 0.6:
			l.quad(Vector3(m.x + s * 2.6, y + 0.01, m.y), Vector3(0, 0, r.size.y * 0.5), Vector3(0.09, 0, 0), hot)
	var out: Array = []
	var wide: Array = []
	for k in 25:
		out.append(Vector2.from_angle(TAU * k / 24.0) * 2.6)
		wide.append(0.13)
	l.stroke(Vector3(m.x, y + 0.012, m.y), Vector3.RIGHT, Vector3.FORWARD, out, wide, hot)
	for k in 4:
		var d := Vector2.from_angle(TAU * k / 4.0 + PI * 0.25)
		l.stroke(Vector3(m.x, y + 0.012, m.y), Vector3.RIGHT, Vector3.FORWARD, [d * 1.1, d * 2.0], [0.2, 0.03], hot)


## Moss on some of the old kit's stones: `share` of them.
func _mossy(c: Color, share: float, at: float) -> Color:
	return c.lerp(shade(PINE, 0.62), 0.55) if kit == "moor" and at_random(at, share, 7.0) < share else c


func _masonry(x0: float, y0: float, w: float, h: float) -> void:
	var rows := maxi(1, int(round(h / (0.62 if not lean else 1.2))))
	var rh := h / rows
	for r in rows:
		var x := -0.7 * (r % 2)
		var k := 0
		while x < w:
			var bw := 1.0 + 0.7 * at_random(_p.x + _p.z + r, k)
			var a := maxf(x, 0.0)
			var b := minf(x + bw, w)
			if b - a > 0.06:
				_sheet(x0 + (a + b) * 0.5, y0 + r * rh + 0.015, b - a - 0.035, rh - 0.035, _mossy(shade(t.stone, 0.62 + 0.26 * at_random(_p.x + a, _p.z + r)), 0.8 - 0.25 * r, _p.x + a), 0.0, 0.03)
			x += bw
			k += 1


## The panel between two posts.
func _bay(x: float, y: float, w: float, h: float, i: int) -> void:
	var roll := at_random(_p.x + _a.x * x, _p.z + _a.z * x, 3.0)
	match kit:
		"vault", "moor":
			_masonry(x - w * 0.5, y, w, h)
			if roll < 0.4 and w > 1.1:
				# A niche with a small lantern in it.
				_on(x, y + 1.05, 0.62, 0.8, 0.05, INK)
				_on(x, y + 0.98, 0.76, 0.09, 0.22, t.wood, false)
				lantern(_p + _a * x + _o * 0.14 + Vector3.UP * (y + 1.1), 0.62, false)
			elif roll > 0.86:
				_scroll(x, y + 0.3, 0.7, 1.9, roll)
		"paper":
			_screen(x, y, w, h, PAPER, 0.42 if roll < 0.75 else 0.62, roll)
		"water":
			if roll < 0.38:
				_screen(x, y, w, h, Color("#93A9D8"), 0.34, 1.0 if roll < 0.3 else 0.8)
			elif roll < 0.5:
				_scroll(x, y + 0.35, 0.75, 1.9, roll)
			else:
				_boards(x, y, w, h)
		"glass":
			# Kiln brick, and in most bays a tall pane of the wing's glass with the fire behind it.
			_masonry(x - w * 0.5, y, w, h)
			if roll < 0.62 and w > 1.1 and h > 1.6:
				var ph := minf(h - 0.7, 2.6)
				var pw := minf(w - 0.5, 1.5 if roll < 0.3 else 1.0)
				_on(x, y + 0.4, pw, ph, 0.05, INK)
				_pane(x, y + 0.48, pw - 0.16, ph - 0.16, 0.6, roll)
		"noodle":
			_boards(x, y, w, h)
			if w < 1.3 or h < 2.2:
				pass
			elif roll < 0.24:
				_noren(x, y, minf(w - 0.5, 1.7), roll)
			elif roll < 0.46:
				_menu(x, y + 1.0, minf(w - 0.6, 1.5), 1.25, roll)
			elif roll < 0.68:
				_shelf(x, y + 1.05, minf(w - 0.5, 1.8), roll)
		_:
			if roll < 0.3:
				_screen(x, y, w, h, PAPER, 0.3, 1.0)
			elif roll < 0.45:
				_scroll(x, y + 0.35, 0.75, 1.9, roll)
			else:
				_boards(x, y, w, h)


## A serving hatch with the house's door curtain over it: a dark opening, a pole, and split lengths of cloth with the
## brush ring on the middle one.
func _noren(x: float, y: float, w: float, roll: float) -> void:
	_on(x, y, w + 0.2, 2.3, 0.06, t.wood, true)
	_sheet(x, y + 0.08, w, 2.14, INK, 0.0, 0.065)
	_on(x, y + 2.02, w + 0.34, 0.07, 0.09, t.trim, false, 0.0, 0.05)
	var n := 3 if w < 1.5 else 4
	var cw := w / n
	for i in n:
		var cx := x - w * 0.5 + (i + 0.5) * cw
		var drop := 0.95 + 0.12 * at_random(cx + _p.x, _p.z + roll)
		_sheet(cx, y + 2.02 - drop, cw - 0.03, drop, t.cloth if not (i % 2 == 1 and n == 3) else shade(t.cloth, 1.15), 0.12, 0.075)
	if lean:
		return
	var ring: Array = []
	var wide: Array = []
	for k in 10:
		ring.append(Vector2.from_angle(0.9 + k * 0.6) * 0.2)
		wide.append(lerpf(0.06, 0.016, k / 9.0))
	l.stroke(_p + _a * x + Vector3.UP * (y + 1.6) + _o * 0.08, _right(), Vector3.UP, ring, wide, PAPER, 0.4)


## The menu: a board of paper slips, each a column of brush marks, one of them struck out in vermilion.
func _menu(x: float, y: float, w: float, h: float, roll: float) -> void:
	_on(x, y - 0.06, w + 0.14, h + 0.12, 0.05, t.trim)
	var n := maxi(3, int(w / 0.3))
	var sw := w / n
	for i in n:
		var cx := x - w * 0.5 + (i + 0.5) * sw
		var sh := h - 0.12 - 0.2 * at_random(cx + _p.x, roll + _p.z)
		_sheet(cx, y + h - sh - 0.04, sw - 0.05, sh, PAPER if i % 3 != 2 else shade(PAPER, 0.9), 0.25, 0.056)
		if lean:
			continue
		var at := _p + _a * cx + _o * 0.06
		for g in 3:
			glyph_small(at + Vector3.UP * (y + h - 0.2 - g * sh * 0.3), sw * 0.3, cx * 7.0 + g + roll * 31.0)
		if i == int(roll * 40.0) % n:
			l.stroke(at + _o * 0.004 + Vector3.UP * (y + h - sh * 0.5), _right(), Vector3.UP, [Vector2(-sw * 0.3, sh * 0.3), Vector2(sw * 0.3, -sh * 0.3)], [0.03, 0.012], RED, 0.3)


## Two brush strokes that stand for a word, small.
func glyph_small(at: Vector3, s: float, seed_: float) -> void:
	for i in 2:
		var a := at_random(seed_, 4.0 + i) * PI
		var o := Vector2.from_angle(a + 1.57) * s * (at_random(seed_, 8.0 + i) - 0.5)
		var d := Vector2.from_angle(a) * s * (0.6 + 0.4 * at_random(seed_, 12.0 + i))
		l.stroke(at, _right(), Vector3.UP, [o - d, o + d.orthogonal() * 0.15, o + d], [s * 0.12, s * 0.2, s * 0.04], INK)


## Two shelves of bowls, stacked as high as each stack happens to be, and a red-lidded jar or two.
func _shelf(x: float, y: float, w: float, roll: float) -> void:
	for sy: float in [0.0, 0.62]:
		_on(x, y + sy, w, 0.06, 0.34, t.wood, true)
		var n := int(w / 0.36)
		for i in n:
			var cx := x - w * 0.5 + (i + 0.5) * w / n
			var r := at_random(cx + _p.x + sy, _p.z + roll)
			var at := _p + _a * cx + _o * 0.18 + Vector3.UP * (y + sy + 0.06)
			if r < 0.2:
				l.turned(Transform3D(Basis.IDENTITY, at), [[0.1, 0.0], [0.13, 0.2], [0.07, 0.26], [0.0, 0.28]], 6 if not lean else 4, [shade(t.stone, 0.8), RED, RED], false)
				continue
			# A bowl somebody has filled and left (modelled: the desktop tier only), its chopsticks laid as they fell.
			if r > 0.86 and put("hall_noodle_bowl", Transform3D(Basis(Vector3.UP, r * 40.0), at), false):
				continue
			for k in 1 + int(r * 3.4) if not lean else 1:
				l.turned(Transform3D(Basis.IDENTITY, at + Vector3.UP * k * 0.07), [[0.06, 0.0], [0.13, 0.1], [0.115, 0.1]], 6 if not lean else 4, [PAPER if (i + k) % 4 != 0 else shade(MOON, 0.9), shade(RED, 0.8)], false)


## The glass of the wing a wall stands in (theme `west`, `east`, `mid`).
func _wing(x: float) -> Color:
	return t.west if x < -15.0 else (t.east if x > 15.0 else t.mid)


## A pane of the wing's glass, lit from behind: a paler streak down it, and a glint.
func _pane(x: float, y: float, w: float, h: float, own: float, roll: float) -> void:
	var c := _wing(_p.x + _a.x * x)
	_sheet(x, y, w, h, shade(c, 0.86 if y < 4.0 else float(t.get("high", 0.86))), own, 0.07)
	if lean:
		return
	var u := _right()
	var at := _p + _a * x + Vector3.UP * y + _o * 0.075
	var k := (roll * 7.0 - floorf(roll * 7.0) - 0.5) * 0.4
	l.poly(at, u, Vector3.UP, [Vector2(w * (k - 0.2), 0), Vector2(w * (k - 0.06), 0), Vector2(w * (k + 0.22), h), Vector2(w * (k + 0.08), h)], c.lerp(Color.WHITE, 0.45), own)
	l.poly(at + _o * 0.002, u, Vector3.UP, [Vector2(w * (k + 0.02), 0), Vector2(w * (k + 0.05), 0), Vector2(w * (k + 0.33), h), Vector2(w * (k + 0.3), h)], c.lerp(Color.WHITE, 0.45), own)


## Plaster over a boarded foot.
func _boards(x: float, y: float, w: float, h: float) -> void:
	_sheet(x, y + 0.9, w, h - 0.9, t.wall_c)
	_on(x, y + 0.86, w, 0.08, 0.06, t.wood)
	var n := maxi(2, int(round(w / (0.3 if not lean else 0.7))))
	for i in n:
		_sheet(x - w * 0.5 + (i + 0.5) * w / n, y, w / n - 0.025, 0.86, shade(t.wood, 0.8 + 0.3 * at_random(i, _p.x + _p.z + x)))


## A paper screen lit from behind (`own`), its lattice, and what is on it.
func _screen(x: float, y: float, w: float, h: float, paper: Color, own: float, roll: float) -> void:
	_sheet(x, y, w, h, paper, own)
	var frame: Color = t.trim
	var marked := false
	if kit == "paper":
		if roll < 0.2:
			glyph(_p + _a * x + Vector3.UP * (y + h * 0.55) + _o * 0.026, _right(), minf(w, h) * 0.38, roll * 91.0)
			marked = true
		elif roll < 0.42:
			_shadow(x, y, w, h, roll)
		elif roll > 0.92:
			seal(_p + _a * x + Vector3.UP * (y + h * 0.55) + _o * 0.03, _right(), 0.34)
			marked = true
	# A painted sheet is one sheet: it has only its frame.
	_on(x, y, w, 0.07, 0.05, frame)
	_on(x, y + h - 0.07, w, 0.07, 0.05, frame)
	if lean:
		_on(x, y, 0.05, h, 0.04, frame)
		return
	if marked:
		return
	var nx := maxi(2, int(round(w / 0.55)))
	for i in range(1, nx):
		_on(x - w * 0.5 + i * w / nx, y, 0.028, h, 0.035, frame)
	for j in range(1, 5):
		_on(x, y + j * h / 5.0, w, 0.028, 0.035, frame)
	_on(x, y, w, h * 0.2, 0.03, shade(t.wood, 1.1))


## What the light throws on a screen from behind: a bamboo stand, or somebody with a sword who is not in the room.
func _shadow(x: float, y: float, w: float, h: float, roll: float) -> void:
	var at := _p + _a * x + Vector3.UP * (y + h * 0.2) + _o * 0.024
	var u := _right()
	var c := Color("#8A8FA8")
	if roll < 0.3:
		for i in 3:
			var bx := (at_random(roll, i) - 0.5) * w * 0.7
			var lean_ := (at_random(i, roll) - 0.5) * 0.35
			l.poly(at, u, Vector3.UP, [Vector2(bx - 0.035, 0), Vector2(bx + 0.035, 0), Vector2(bx + lean_ + 0.02, h * 0.79), Vector2(bx + lean_ - 0.02, h * 0.79)], c, 0.4)
			for k in 5:
				var q := Vector2(bx + lean_ * (0.3 + k * 0.14), h * (0.3 + 0.1 * k))
				var dir := Vector2.from_angle((-0.5 if k % 2 == 0 else PI + 0.5) + at_random(k, bx) * 0.5) * 0.42
				if absf(q.x + dir.x) < w * 0.47:
					l.poly(at + _o * 0.001, u, Vector3.UP, [q, q + dir * 0.45 + dir.orthogonal() * 0.13, q + dir, q + dir * 0.45 - dir.orthogonal() * 0.13], c, 0.4)
	else:
		var s := minf(h * 0.42, 1.0)
		var f := 1.0 if roll < 0.36 else -1.0
		var body := func(pts: Array) -> void:
			l.poly(at, u, Vector3.UP, pts.map(func(q: Vector2): return Vector2(q.x * f, q.y) * s), c, 0.4)
		body.call([Vector2(-0.34, 0), Vector2(0.38, 0), Vector2(0.2, 0.75), Vector2(-0.2, 0.75)])
		body.call([Vector2(-0.2, 0.7), Vector2(0.2, 0.7), Vector2(0.27, 1.28), Vector2(-0.27, 1.28)])
		body.call([Vector2(-0.11, 1.34), Vector2(0.11, 1.34), Vector2(0.14, 1.52), Vector2(0.0, 1.62), Vector2(-0.14, 1.52)])
		body.call([Vector2(-0.5, 1.42), Vector2(0.5, 1.42), Vector2(0.0, 1.72)])
		body.call([Vector2(0.2, 1.0), Vector2(0.25, 1.1), Vector2(-0.62, 0.62), Vector2(-0.66, 0.56)])


## Marks of a brush that spell nothing: an open ring or a long hook, and cuts across it.
func glyph(at: Vector3, right: Vector3, size: float, seed_: float) -> void:
	var up := Vector3.UP
	var s := size
	var ring: Array = []
	var wide: Array = []
	var from := at_random(seed_, 1.0) * TAU
	var far := 3.6 + at_random(seed_, 2.0) * 1.7
	for i in 9:
		var k := i / 8.0
		ring.append(Vector2.from_angle(from + far * k) * s * (0.78 + 0.16 * k))
		wide.append(s * lerpf(0.13, 0.025, k))
	l.stroke(at, right, up, ring, wide, INK)
	for i in 2 + int(at_random(seed_, 3.0) * 2.0):
		var a := at_random(seed_, 4.0 + i) * PI
		var o := Vector2.from_angle(a + 1.57) * s * (at_random(seed_, 8.0 + i) - 0.5) * 0.7
		var d := Vector2.from_angle(a) * s * (0.5 + 0.5 * at_random(seed_, 12.0 + i))
		l.stroke(at + right.cross(up) * 0.004 * (i + 1), right, up, [o - d, o - d * 0.2 + d.orthogonal() * 0.08, o + d], [s * 0.05, s * 0.1, s * 0.015], INK)
	# A thumb of vermilion, the writer's mark.
	l.poly(at + right.cross(up) * 0.01, right, up, [Vector2(s * 0.72, -s * 1.0), Vector2(s * 0.95, -s * 1.0), Vector2(s * 0.95, -s * 0.77), Vector2(s * 0.72, -s * 0.77)], RED, 0.35)


## A jade seal: a disc that glows, with a cut through it. Magic only.
func seal(at: Vector3, right: Vector3, r: float) -> void:
	var pts: Array = []
	var small: Array = []
	for i in 12:
		pts.append(Vector2.from_angle(TAU * i / 12.0) * r)
		small.append(Vector2.from_angle(TAU * i / 12.0) * r * 0.74)
	var out := right.cross(Vector3.UP)
	l.poly(at, right, Vector3.UP, pts, JADE, 0.95)
	l.poly(at + out * 0.004, right, Vector3.UP, small, INK, 0.9)
	l.stroke(at + out * 0.008, right, Vector3.UP, [Vector2(-r * 0.4, r * 0.35), Vector2(0, 0), Vector2(r * 0.45, -r * 0.4)], [r * 0.14, r * 0.17, r * 0.04], JADE, 0.95)
	l.stroke(at + out * 0.01, right, Vector3.UP, [Vector2(r * 0.3, r * 0.42), Vector2(-r * 0.25, -r * 0.42)], [r * 0.12, r * 0.04], JADE, 0.95)


## A hanging scroll with strokes on it.
func _scroll(x: float, y: float, w: float, h: float, roll: float) -> void:
	_sheet(x, y, w + 0.16, h, shade(RED, 0.62), 0.0, 0.03)
	_sheet(x, y + 0.2, w, h - 0.4, PAPER, 0.18, 0.036)
	for e in [y - 0.03, y + h - 0.04]:
		_on(x, e, w + 0.34, 0.07, 0.07, INK)
	glyph(_p + _a * x + Vector3.UP * (y + h * 0.56) + _o * 0.045, _right(), w * 0.36, roll * 57.0)


# ---------------------------------------------------------------- what hangs and stands

## A paper lantern: `at` its foot; `hung` puts a cord over it.
func lantern(at: Vector3, k := 1.0, hung := true, cord := 0.6) -> void:
	var r := 0.17 * k
	var h := 0.42 * k
	var f := Transform3D(Basis.IDENTITY, at)
	var hot := Color("#FFD890") if kit != "noodle" else Color("#FF7A4A")
	var skin := AMBER if kit != "noodle" else Color("#E2402E")
	if lean:
		l.turned(f, [[r * 0.6, 0.0], [r, h * 0.5], [r * 0.6, h]], 5, [skin, hot], false, 1.0)
	else:
		l.turned(f, [[r * 0.55, 0.0], [r, h * 0.3], [r, h * 0.7], [r * 0.55, h]], 7, [shade(skin, 0.86), hot, skin], true, 1.0)
		for y in [-0.035 * k, h]:
			l.box(Vector3(r * 1.25, 0.05 * k, r * 1.25), at + Vector3(0, y + 0.01, 0), INK, false)
	if hung and cord > 0.0:
		l.box(Vector3(0.016, cord, 0.016), at + Vector3(0, h + cord * 0.5, 0), INK, false)


## A floor lantern: a stone foot, a post, a framed paper box, a small roof.
func stand(at: Vector3, k := 1.0) -> void:
	var paper := Color("#FFD48A")
	if kit != "paper" and kit != "plain" and put("hall_lantern_stand", Transform3D(Basis.from_scale(Vector3.ONE * k), at)):
		l.halo(at + Vector3(0, 0.025, 0), Vector3.UP, 1.5 * k, AMBER, 0.12)
		return
	match kit:
		"water", "vault", "moor":
			l.box(Vector3(0.46, 0.2, 0.46), at + Vector3(0, 0.1, 0), t.stone)
			l.box(Vector3(0.18, 0.95, 0.18), at + Vector3(0, 0.65, 0), shade(t.stone, 0.9))
			l.box(Vector3(0.5, 0.12, 0.5), at + Vector3(0, 1.17, 0), t.stone)
			l.box(Vector3(0.3, 0.36, 0.3), at + Vector3(0, 1.41, 0), paper, false, 1.0)
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				l.box(Vector3(0.07, 0.36, 0.07), at + Vector3(s.x * 0.17, 1.41, s.y * 0.17), t.stone, false)
			l.turned(Transform3D(Basis(Vector3.UP, PI * 0.25), at + Vector3(0, 1.59, 0)), [[0.48, 0.0], [0.44, 0.07], [0.12, 0.26], [0.0, 0.4]], 4, shade(t.stone, 0.85))
		_:
			l.box(Vector3(0.42, 0.08, 0.42), at + Vector3(0, 0.04, 0), t.trim)
			l.box(Vector3(0.32, 1.15, 0.32), at + Vector3(0, 0.72, 0), paper, true, 1.0)
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				l.box(Vector3(0.05, 1.4, 0.05), at + Vector3(s.x * 0.17, 0.72, s.y * 0.17), t.trim, false)
			for y in [0.5, 0.94, 1.32]:
				l.box(Vector3(0.36, 0.035, 0.36), at + Vector3(0, y, 0), t.trim, false)
	if not lean:
		l.halo(at + Vector3(0, 0.025, 0), Vector3.UP, 1.5, AMBER, 0.12)


## A straw rope between two points with folded paper charms hanging from it.
func charms(a: Vector3, b: Vector3, size := 1.0) -> void:
	var n := maxi(3, int(round(a.distance_to(b) / (0.55 * maxf(size, 1.0)))))
	var last := a
	var sag := minf(a.distance_to(b) * 0.05, 0.8)
	for i in range(1, n + 1):
		var k := float(i) / n
		var p := a.lerp(b, k) - Vector3.UP * sag * 4.0 * k * (1.0 - k)
		l.limb([last, p], [0.045, 0.045], 5, Color("#C8B07A"), false)
		if i < n:
			charm(p - Vector3.UP * 0.03, (b - a).normalized(), size * (1.0 if i % 2 == 0 else 0.75))
		last = p


## One paper charm: a slip in two folds with a stroke, both sides.
func charm(at: Vector3, right: Vector3, k := 1.0) -> void:
	var w := 0.09 * k
	for s: float in [1.0, -1.0]:
		var u := right * s
		var out := u.cross(Vector3.UP) * 0.006
		l.poly(at + out, u, Vector3.UP, [Vector2(-w, 0), Vector2(w, 0), Vector2(w, -0.24 * k), Vector2(-w, -0.24 * k)], PAPER, 0.3)
		l.poly(at + out, u, Vector3.UP, [Vector2(-w + 0.05 * s * k, -0.24 * k), Vector2(w + 0.05 * s * k, -0.24 * k), Vector2(w + 0.05 * s * k, -0.5 * k), Vector2(-w + 0.05 * s * k, -0.5 * k)], shade(PAPER, 0.9), 0.3)
		if not lean:
			l.stroke(at + out * 1.6, u, Vector3.UP, [Vector2(-w * 0.3, -0.06 * k), Vector2(w * 0.2, -0.14 * k), Vector2(-w * 0.1, -0.21 * k)], [0.02 * k, 0.026 * k, 0.006], INK if at_random(at.x, at.z) < 0.8 else RED)


## Over a room: beams from wall to wall, and what hangs from them. `y` is the room's floor.
func overhead(id: String, r: Rect2, y: float, tall: float, dark: bool, open: bool) -> void:
	var top := y + tall - 0.22
	var along_x := r.size.x <= r.size.y
	var e := r.size.y if along_x else r.size.x
	var grand := tall > 5.6
	var n := maxi(1, int(round(e / (3.4 if not grand else 4.6))))
	var c := r.get_center()
	for i in n:
		var o := ((i + 0.5) / n - 0.5) * e
		var at := c + (Vector2(0, o) if along_x else Vector2(o, 0))
		if not open:
			l.box(Vector3(r.size.x + 0.4, 0.3 if not grand else 0.46, 0.24 if not grand else 0.38) if along_x else Vector3(0.24 if not grand else 0.38, 0.3 if not grand else 0.46, r.size.y + 0.4), Vector3(at.x, top, at.y), shade(t.wood, 0.85) if kit != "paper" else t.trim, not lean)
		var half := (r.size.x if along_x else r.size.y) * 0.5
		var dir := Vector3.RIGHT if along_x else Vector3.BACK
		var m := Vector3(at.x, top - 0.15, at.y)
		if dark or open:
			continue
		if kit == "vault":
			var k := int(half * ((3.2 if not grand else 1.9) if not lean else 0.6))
			for j in k:
				var a := (at_random(j, o + r.position.x) - 0.5) * 2.0 * (half - 0.4)
				var cord := 0.15 + (0.75 if not grand else 1.5) * at_random(o + r.position.y, j, 5.0)
				var side := (at_random(j, o, 9.0) - 0.5) * 2.2
				lantern(m + dir * a + dir.cross(Vector3.UP) * side - Vector3.UP * (cord + 0.4), (0.7 + 0.5 * at_random(a, o)) * (1.0 if not grand else 1.6), true, cord + 0.12)
			if not grand:
				pools.append([m - Vector3.UP * 0.7, 5.0, AMBER])
			else:  # the light falls lower than the lanterns hang
				for s: float in ([-0.5, 0.5] if half > 8.0 else [0.0]):
					pools.append([Vector3(m.x, y + 2.7, m.z) + dir * half * s, 6.5, AMBER])
		elif i % 2 == 0:
			for s: float in [-1.0, 1.0]:
				if not grand:
					lantern(m + dir * s * half * 0.6 - Vector3.UP * 0.95, 1.15, true, 0.5)
					continue
				lantern(m + dir * s * half * 0.62 - Vector3.UP * 1.9, 2.1, true, 1.0)
				if half > 7.0:
					lantern(m + dir * s * half * 0.24 - Vector3.UP * 1.35, 1.5, true, 0.7)
				pools.append([Vector3(m.x, y + 2.7, m.z) + dir * s * half * 0.62, 6.0, AMBER])
			if not grand:
				pools.append([m + dir * half * 0.6 - Vector3.UP * 0.8, 4.2, AMBER])
		elif kit == "noodle":
			_rack(m, dir, half, grand)
		elif not lean:
			charms(m - dir * (half - 0.2), m + dir * (half - 0.2), 1.0 if not grand else 1.7)
	if kit == "noodle" and not dark and not open and minf(r.size.x, r.size.y) > 11.0:
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1)]:
			_stockpot(Vector3(c.x + s.x * (r.size.x * 0.5 - 3.6), y, c.y + s.y * (r.size.y * 0.5 - 1.0)))
		# A standing rack of noodles by the far wall, turned to the room (modelled: the desktop tier only). Pots and rack keep out of the
		# corners, where a room's lamps stand, and off the side walls, where its chests do.
		if minf(r.size.x, r.size.y) > 13.0:
			put("hall_noodle_rack", Transform3D(Basis(Vector3.UP, PI), Vector3(c.x + r.size.x * 0.5 - 5.0, y, c.y + r.size.y * 0.5 - 1.2)))


## Noodles hung to dry: a pole under the beam and skeins of pale strands over it, each its own length.
func _rack(m: Vector3, dir: Vector3, half: float, grand: bool) -> void:
	var low := 1.5 if grand else 0.7
	var span := minf(half - 1.2, 4.0)
	var pole := m - Vector3.UP * low
	l.box(dir.abs() * span * 2.0 + Vector3(0.06, 0.06, 0.06), pole, t.trim, false)
	for s: float in [-1.0, 1.0]:
		l.box(Vector3(0.025, low, 0.025), pole + dir * s * span * 0.9 + Vector3.UP * low * 0.5, INK, false)
	var n := int(span * 2.0 / (0.34 if not lean else 0.9))
	var side := dir.cross(Vector3.UP)
	for i in n:
		var a := (float(i) + 0.5) / n * 2.0 - 1.0
		var drop := (0.7 + 0.5 * at_random(m.x + a * 7.0, m.z + i)) * (1.5 if grand else 1.0)
		var c := Color("#F0DFA8") if i % 5 != 3 else Color("#D9C27A")
		for f: float in [0.035, -0.035]:
			l.quad(pole + dir * a * span * 0.86 + side * f - Vector3.UP * drop * 0.5, dir * 0.11, Vector3.UP * drop * 0.5, c, 0.2)


## A stockpot in a corner: a brick hearth with fire in its mouth, the black pot, broth at the brim and a ladle in it.
func _stockpot(at: Vector3) -> void:
	if put("hall_stockpot", Transform3D(Basis(Vector3.UP, 0.6 + at.x), at)):
		l.halo(at + Vector3(0, 0.03, 0), Vector3.UP, 1.9, Color("#FF8A3C"), 0.14)
		pools.append([at + Vector3(0, 1.2, 0), 4.0, Color("#FF9A4A")])
		return
	l.box(Vector3(1.3, 0.55, 1.3), at + Vector3(0, 0.275, 0), shade(t.stone, 0.75))
	l.box(Vector3(0.5, 0.3, 1.34), at + Vector3(0, 0.2, 0), Color("#FF8A3C"), false, 1.0)
	l.box(Vector3(1.34, 0.3, 0.5), at + Vector3(0, 0.2, 0), Color("#FF8A3C"), false, 1.0)
	l.turned(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.55, 0)), [[0.42, 0.0], [0.58, 0.25], [0.6, 0.85], [0.54, 0.9]], 8 if not lean else 6, [INK, shade(INK, 1.5), INK], not lean)
	l.turned(Transform3D(Basis.IDENTITY, at + Vector3(0, 1.38, 0)), [[0.0, 0.0], [0.52, 0.0]], 8 if not lean else 6, Color("#E8B45A"), false, 0.7)
	if lean:
		return
	l.limb([at + Vector3(0.2, 1.36, 0.1), at + Vector3(0.62, 2.0, 0.42)], [0.03, 0.03], 4, t.wood, false)
	l.halo(at + Vector3(0, 0.03, 0), Vector3.UP, 1.9, Color("#FF8A3C"), 0.14)
	pools.append([at + Vector3(0, 1.2, 0), 4.0, Color("#FF9A4A")])


## The frame of a passage where it leaves a room: two posts, a lintel, a boarded transom up to the wall's head.
func portal(at: Vector3, along_x: bool, wide: float, tall: float, sacred: bool, dh := 3.2) -> void:
	var fat := 1.0 if wide < 4.0 else 1.6
	var u := Vector3.RIGHT if along_x else Vector3.BACK
	var w := u.abs()
	var d := Vector3.ONE - w - Vector3.UP
	var c: Color = t.rail_c if kit == "water" else (t.trim if kit == "paper" else t.wood)
	for s: float in [-1.0, 1.0]:
		l.box(w * 0.22 * fat + d * 0.5 * fat + Vector3.UP * (dh + 0.2), at + u * s * (wide * 0.5 - 0.02) + Vector3.UP * (dh + 0.2) * 0.5, c)
	l.box(w * (wide + 0.7 * fat) + d * 0.46 * fat + Vector3.UP * 0.26 * fat, at + Vector3.UP * (dh + 0.2 + 0.1 * fat), c)
	if tall > dh + 0.6:
		l.box(w * wide + d * 0.1 + Vector3.UP * (tall - dh - 0.5), at + Vector3.UP * (dh + 0.42 + (tall - dh - 0.5) * 0.5), t.wall_c if not stony else shade(t.stone, 0.6), false, 0.25 if kit == "paper" else 0.0)
	if sacred and not lean:
		# Small and high: the camera that follows the hero through passes just under them.
		charms(at - u * (wide * 0.5 - 0.1) + Vector3.UP * (dh + 0.2) + d * 0.27 * fat, at + u * (wide * 0.5 - 0.1) + Vector3.UP * (dh + 0.2) + d * 0.27 * fat, 0.55 * (1.0 if fat == 1.0 else 1.5))


## Moonlight falling into a room: a shaft, its pool on the ground and what floats in it.
func moon(at: Vector3, r: float, top: float) -> void:
	var lean_ := Vector3(-1.3, 0, -0.9)
	for s in 8:
		var d0 := Vector3(cos(TAU * s / 8.0), 0, sin(TAU * s / 8.0))
		var d1 := Vector3(cos(TAU * (s + 1) / 8.0), 0, sin(TAU * (s + 1) / 8.0))
		l.glow(at + lean_ + d0 * r * 0.6 + Vector3.UP * top, at + lean_ + d1 * r * 0.6 + Vector3.UP * top, at + d1 * r + Vector3.UP * 0.03, at + d0 * r + Vector3.UP * 0.03, MOON, 0.13, 0.035)
	l.halo(at + Vector3.UP * 0.04, Vector3.UP, r * 1.05, MOON, 0.2)
	pools.append([at + Vector3.UP * 1.6, r * 1.5, MOON])


## A bonsai grown out of a wall: roots gripping it, a bent trunk, flat pads of needles. `out` points into the room.
func pine(at: Vector3, out: Vector3, k: float) -> void:
	var side := Vector3.UP.cross(out)
	var bark := Color("#5B4540")
	var pts := [at + Vector3.UP * 1.5 * k - out * 0.3, at + out * 0.45 * k + Vector3.UP * 1.7 * k, at + out * 0.75 * k + side * 0.4 * k + Vector3.UP * 2.3 * k,
		at + out * 0.55 * k + side * 0.95 * k + Vector3.UP * 2.75 * k, at + out * 0.95 * k + side * 1.5 * k + Vector3.UP * 3.0 * k]
	l.limb(pts, [0.24 * k, 0.21 * k, 0.16 * k, 0.11 * k, 0.05 * k], 7, bark)
	for i in 5:
		var a := -1.3 + 0.62 * i
		var d := side * sin(a) - Vector3.UP * cos(a) * 0.9
		var q := at + Vector3.UP * 1.45 * k + out * 0.06
		l.limb([q, q + d * 0.55 * k + out * 0.05, q + d * (1.0 + 0.4 * at_random(i, at.x)) * k + side * 0.16 * sin(i * 2.0)], [0.13 * k, 0.08 * k, 0.02], 5, shade(bark, 0.9))
	var pads := [[pts[2] + side * -0.55 * k + Vector3.UP * 0.12 * k, 0.72], [pts[3] + Vector3.UP * 0.3 * k, 0.9], [pts[4] + Vector3.UP * 0.1 * k, 0.75], [pts[2] + out * 0.6 * k + side * 0.3 * k, 0.5]]
	for q: Array in pads:
		var r := float(q[1]) * k
		l.turned(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.82)), q[0]), [[0.0, -0.06 * k], [r, 0.0], [r * 0.86, 0.13 * k], [r * 0.45, 0.24 * k], [0.0, 0.29 * k]], 9, [shade(PINE, 0.55), shade(PINE, 0.8), PINE, shade(PINE, 1.16)])


## Flat leaves on still water.
func lilies(r: Rect2, y: float) -> void:
	for i in int(r.get_area() / 14.0):
		var x := r.position.x + 0.6 + at_random(i, r.position.x) * (r.size.x - 1.2)
		var z := r.position.y + 0.6 + at_random(r.position.y, i) * (r.size.y - 1.2)
		var pts: Array = []
		var a := at_random(x, z) * TAU
		var s := 0.16 + 0.2 * at_random(z, x)
		for k in 8:
			pts.append(Vector2.from_angle(a + 0.35 + (TAU - 0.7) * k / 7.0) * s)
		pts.append(Vector2.ZERO)
		for k in 7:
			l.poly(Vector3(x, y + 0.012, z), Vector3.BACK, Vector3.RIGHT, [Vector2.ZERO, pts[k], pts[k + 1]], shade(PINE, 0.75 + 0.3 * at_random(i, 3.0)))
