extends RefCounted
## The bouncing drums (docs/PLAYTHINGS.md, "Bouncing drums"): great taiko lying face up in the land, whose skins throw whoever
## lands on them. The first landing throws UP[0] metres; the jump pressed on the beat (as the feet meet the skin) throws a step
## higher each time, UP[1] and on; a landing without it goes back to the first. Nobody is thrown who only walks on.
## The Thunder Road is a course of nine on posts, down off Baht'at Moor: from the first to the last without touching the
## grass. The save's `drums` holds {"best": seconds, "paid": 1, "heard": how much of the drummer's talk}.
##
## One of play.gd's kinds, in the land's pack: solids are plain numbers and stand always, the drawn things only near the hero.

const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")

## The skin's radius, and how deep a drum is.
const R := 1.8
const DEEP := 1.25
## How high a skin throws, in metres over itself: the first bounce, then one on the beat after another.
const UP := [5.0, 8.0, 11.0, 14.0]
## Coming down less than this is a step, not a landing: no throw. Walking on gives a bump this high.
const STEP_FALL := 0.5
const BUMP := 0.3
## The beat: a press this long before the feet meet the skin, or this long after. One made sooner than that but within
## RUSHED of it is spent for nothing: whoever drums on the button is never on the beat.
const BEFORE := 0.25
const AFTER := 0.2
const RUSHED := 0.35
## Along the ground, with the stick held: the throw goes the way the stick points. A drum within AIM degrees of that and in
## reach at FASTEST gets a throw that comes down on it, turned towards it by at most NUDGE; without one it is this fast, by height.
const FLY := [8.3, 8.8, 9.2, 9.5]
const FASTEST := 13.5
const AIM := 20.0
const NUDGE := 10.0
## Drawn within this of the hero, and let go of this much further out.
const SEEN := 85.0
const SEEN_MORE := 15.0

## Where they lie: [x, z, the skin's height over the highest ground under it]. One name's drums are one drawing.
const SITES := {
	"prove": [[18.0, -42.0, 0.3]],                             # by the Tower Road, before the Proving Ground: walked onto
	"green": [[-10.0, 54.0, 0.7]],                             # Ballusbag, the south end by the houses: up onto a roof
	"wood": [[-121.0, -25.0, 0.9], [-126.0, -33.0, 1.6]],      # a clearing in Gibbet Wood
	"delf": [[180.5, -7.0, 0.8]],                              # under the Delf's third ledge, 11 m up: three on the beat
	"toff": [[353.0, 109.0, 0.6], [361.5, 111.5, 1.4]],        # over Toffley's south edge
	"moor": [[314.0, 188.0, 0.9]],                             # the moor top
	"shore": [[375.0, -9.0, 0.3]],                             # the Wharr's bank below Saltcote's mill road
}
## The Thunder Road: [x, z, the skin's height, as the land's].
const ROAD := [[443.5, 136.0, 0.0], [440.5, 127.3, 11.7], [443.5, 118.6, 10.8], [440.5, 109.9, 9.6], [443.5, 101.2, 8.8], [440.5, 92.5, 7.7],
	[443.5, 83.8, 6.9], [440.5, 75.1, 5.6], [443.5, 66.4, 4.8]]
const FIRST := 0.8       # the first one's skin over the ground, to be climbed onto
const TIGHT := 1         # its skins are strung tight: one step of UP is all the beat gives
const PAY := 250
const XP := 80
const STAND := Vector2(437.6, 138.6)  # the drummer
const FACES := -1.35     # and the way they would be looking, if they were

const RED := Color("#D23A2A")
const WOOD := Color("#6F5A4C")
const FLESH := Color("#D8A77C")
const DUST := Color("#D9CDB4")

const LINES := [
	"\"Thunder Road. Nine drums, no grass. I'm told it's very loud. I wouldn't know.\"",
	"\"Press jump as your feet meet the skin. On the beat it'll throw you clean past the next drum. Off it, just to the next. Either way, keep it down.\"",
	"\"Bounce on the first as long as you like. The clock doesn't start till you leave it. Same as me.\"",
	"\"Touch the grass and it's back to the top. The grass doesn't mind. The grass has got sense, it's lying down.\"",
	"\"Thirty year I've been principal drummer. Slept through every performance. The reviews were very good.\"",
	"\"My mother said I had rhythm. It turned out to be a snore.\"",
]
const LINES_DONE := [
	"\"Did you finish? I had my eyes shut. I save them for the encore.\"",
	"\"%s seconds, is it. I've had blinks longer than that. Good ones, mind.\"",
	"\"Somebody said it was thunder. I said it's always somebody.\"",
]

var ow: Overworld
var ents: Array = []
## Every drum: [x, z, the skin's height, its site, its place in it, the most of UP it gives, its solid]
var drums: Array = []
var _sat: Array = []     # the drummer, as something to walk round
var _sites := {}         # site -> [middle, first drum, how many, reach from the middle]
var _nodes := {}         # site -> its drawing: {"root", "skins"}
var _hits := {}          # drum -> [when, how hard]
var _t := 0.0
var _n := 0
var _stood := -1         # the drum under the feet, on the ground or since the last landing
## The chain: the last throw's step of UP, or -1 when the feet came from anywhere else.
var level := -1
var _was := -1
var _by := -1            # who threw, when, and whether on the beat
var _when := -99.0
var _beat := false
var _press := -99.0      # the last press before a landing, and whether it was too soon
var _soon := false
## The road: when the first drum was left (-1: nobody is on it), the last drum touched.
var _from := -1.0
var _got := -1
var last_time := 0.0
var falls := 0
var _stand: Dictionary = {}
var _fx: Dictionary = {}
var _puffed := -99.0
var _don := -99.0
var _meshes := {}


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	for id: String in SITES:
		_plan(id, SITES[id], UP.size() - 1)
	_plan("road", ROAD, TIGHT)
	_sat = Solids.boulder(STAND.x, STAND.y, 0.9, _mat_y(), 1.2)


## Works out where a site's skins are: over the highest ground at their rims, or for the road's at the heights given.
func _plan(id: String, rows: Array, most: int) -> void:
	var first := drums.size()
	var mid := Vector2.ZERO
	for i in rows.size():
		var x: float = rows[i][0]
		var z: float = rows[i][1]
		var y: float = rows[i][2]
		if id != "road" or i == 0:
			var high := Land.height(x, z)
			for k in 8:
				high = maxf(high, Land.height(x + cos(TAU * k / 8.0) * (R + 0.3), z + sin(TAU * k / 8.0) * (R + 0.3)))
			y = high + (FIRST if id == "road" else y)
		var reach := R + 0.05 + Solids.BODY
		drums.append([x, z, y, id, i, most, [x, z, 1.0, 0.0, reach, 0.0, -INF, y, 0.0, reach]])
		mid += Vector2(x, z) / rows.size()
	var far := 0.0
	for i in range(first, drums.size()):
		far = maxf(far, mid.distance_to(Vector2(drums[i][0], drums[i][1])))
	_sites[id] = [mid, first, rows.size(), far]


func solids_near(x: float, z: float) -> Array:
	for s: Array in _sites.values():
		var mid: Vector2 = s[0]
		var far: float = s[3] + 3.0
		if absf(x - mid.x) > far or absf(z - mid.y) > far:
			continue
		for i in range(s[1], int(s[1]) + int(s[2])):
			var d: Array = drums[i]
			if absf(x - d[0]) < 2.4 and absf(z - d[1]) < 2.4:
				return [d[6]]  # no two are nearer to each other than that
		if absf(x - _sat[0]) < 1.3 and absf(z - _sat[1]) < 1.3:
			return [_sat]
	return []


## The drum whose skin is at the feet, or -1.
func under(at: Vector3) -> int:
	for i in _close(at.x, at.z):
		if absf(at.y - float(drums[i][2])) < 0.2 and Solids.top_at(drums[i][6], at.x, at.z) != -INF:
			return i
	return -1


## The drums of the sites round (x, z).
func _close(x: float, z: float) -> Array:
	var out: Array = []
	for s: Array in _sites.values():
		if Vector2(x, z).distance_to(s[0]) < float(s[3]) + 32.0:
			out.append_array(range(s[1], int(s[1]) + int(s[2])))
	return out


# ---------------------------------------------------------------- the throw

## The jump button (play.gd asks before the hero's own jump): true when a drum took the press.
func press() -> bool:
	var m: Node = ow.mover
	if m.hauling() or m.carrier != null or not m._can_move():
		return false
	if not m.airborne():
		var on := under(Vector3(ow.hero_pos.x, m._feet, ow.hero_pos.z)) if m.on_top() else -1
		if on < 0 or not m.jump_ready():
			return false
		_was = -1
		_throw(on, 0, false)
		return true
	if _by >= 0 and m._clock - _when <= AFTER:
		if not _beat and _was >= 0 and not _soon:
			_throw(_by, _was + 1, true)
		return true
	var next := coming()
	if next[0] < 0 or next[1] > (RUSHED if level >= 0 else BEFORE):
		return false
	if m._clock - _press > RUSHED:
		_press = m._clock
		_soon = next[1] > BEFORE
	m._wish = 0.0  # it is still the hero's own jump if the feet miss the skin after all
	return true


## The drum the hero is about to come down on and the seconds until they do; [-1, INF] when there is none.
func coming() -> Array:
	var m: Node = ow.mover
	if not m.airborne() or m._vy >= 0.0:
		return [-1, INF]
	for i: int in _close(ow.hero_pos.x, ow.hero_pos.z):
		var d: Array = drums[i]
		var drop: float = m._air_y - float(d[2])
		if drop < 0.0:
			continue
		var t := _flight(m._vy, drop)
		if Vector2(ow.hero_pos.x + m._vel.x * t - d[0], ow.hero_pos.z + m._vel.y * t - d[1]).length() < R + 0.5:
			return [i, t]
	return [-1, INF]


## Seconds until a body going up at vy is `drop` below where it is.
func _flight(vy: float, drop: float) -> float:
	var g: float = ow.mover.JUMP_GRAVITY
	return (vy + sqrt(maxf(vy * vy + 2.0 * g * drop, 0.0))) / g


func landed(at: Vector3, fell: float, _speed: float) -> void:
	var m: Node = ow.mover
	var i := under(at)
	_stood = i
	if i < 0:
		level = -1
		_off_road()
		return
	if fell < STEP_FALL:
		level = -1
		_hits[i] = [_t, 0.12]
		return
	var beat: bool = m._clock - _press <= BEFORE + 0.05 and not _soon
	if m._clock - _press > RUSHED + 0.1:
		_soon = false
	_was = level
	_throw(i, _was + 1 if beat else 0, beat)


## Up from drum i, as high as step `to` of UP, or as far of it as this drum gives.
func _throw(i: int, to: int, beat: bool) -> void:
	var m: Node = ow.mover
	var d: Array = drums[i]
	var late: bool = m.airborne()  # the press came just after the skin threw: what is still missing is added on the way up
	var tall: float = UP[clampi(to, 0, d[5])]
	level = clampi(to, 0, d[5])
	var vy := sqrt(2.0 * m.JUMP_GRAVITY * maxf(tall - ((m._air_y if late else d[2]) - float(d[2])), 0.1))
	var end := i == drums.size() - 1
	m.launch(vy, 0.0 if end and _from >= 0.0 else _aim(i, vy))
	m._wish = 99.0
	_by = i
	_beat = beat
	if not late:
		_when = m._clock
	_press = -99.0
	_stood = i
	_hits[i] = [_t, 0.34 + 0.1 * level]
	if ow.sfx != null:
		ow.sfx.play("slam", -7.0, 0.02, [0.62, 0.78, 0.96, 1.18][level])
		if beat:
			ow.sfx.play("block", -13.0, 0.02, 0.8 + 0.2 * level)
	_puff(i, beat)
	if not late and d[3] == "road":
		_on_road(int(d[4]))


## How fast along the ground the throw goes; turns the hero to it.
func _aim(from: int, vy: float) -> float:
	var m: Node = ow.mover
	if m._amount < 0.3:
		return 0.0
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var y: float = m._air_y if m.airborne() else float(drums[from][2])
	var dir := Vector2(m._in_dir.x, m._in_dir.z).normalized()
	var speed: float = FLY[level]
	var best := AIM + 0.01
	var turn := 0.0
	for i: int in _close(here.x, here.y):
		if i == from:
			continue
		var to := Vector2(drums[i][0], drums[i][1]) - here
		var fast: float = to.length() / maxf(_flight(vy, y - float(drums[i][2])), 0.1)
		var off := rad_to_deg(dir.angle_to(to))
		if fast <= FASTEST and absf(off) < best:
			best = absf(off)
			speed = fast
			turn = off
	dir = dir.rotated(deg_to_rad(clampf(turn, -NUDGE, NUDGE)))
	ow.hero_yaw = atan2(-dir.x, -dir.y)
	return speed


# ---------------------------------------------------------------- the Thunder Road

static func saved() -> Dictionary:
	if not (Run.data.get("drums") is Dictionary):
		Run.data["drums"] = {}
	return Run.data["drums"]


func running() -> bool:
	return _from >= 0.0


func _on_road(i: int) -> void:
	if i == 0:
		_from = ow.mover._clock
		_got = 0
		return
	if _from < 0.0:
		return
	_got = i
	if i < ROAD.size() - 1:
		return
	last_time = ow.mover._clock - _from
	_from = -1.0
	var s := saved()
	var best := float(s.get("best", 0.0))
	var words := "The Thunder Road, %.1f seconds, and never a foot on the grass." % last_time
	if best <= 0.0 or last_time < best:
		s["best"] = snappedf(last_time, 0.01)
		words += " Your best." if best > 0.0 else ""
	else:
		words += " Your best is %.1f." % best
	if int(s.get("paid", 0)) == 0:
		s["paid"] = 1
		Run.data.gold = int(Run.data.gold) + PAY
		Run.train("agility", XP)
		words += " %d garlic, left out for whoever managed it. The drummer slept through it." % PAY
	Run.captions.append(words)
	Run.save()
	Sfx.ui("quest")
	_board()


## The feet are on something that is no drum: whoever was on the road is off it.
func _off_road() -> void:
	if _from < 0.0:
		return
	_from = -1.0
	if _got <= 0 and Vector2(ow.hero_pos.x - ROAD[0][0], ow.hero_pos.z - ROAD[0][1]).length() < 4.0:
		return  # down off the first one: they had not begun
	falls += 1
	Run.captions.append(["Grass, after drum %d of 9. From the top." % (_got + 1), "Off the road at drum %d of 9. The drummer rolls over." % (_got + 1)][falls % 2])


func _talk() -> void:
	var s := saved()
	var n := int(s.get("heard", 0))
	s["heard"] = n + 1
	var best := float(s.get("best", 0.0))
	if best > 0.0 and n % 2 == 0:
		var line: String = LINES_DONE[(n / 2) % LINES_DONE.size()]
		Run.captions.append(line % ("%.1f" % best) if "%s" in line else line)
	else:
		Run.captions.append(LINES[(n if best <= 0.0 else n / 2) % LINES.size()])
	Run.save()


# ---------------------------------------------------------------- once a frame

func frame(delta: float) -> void:
	_t += delta
	_n += 1
	if _n % 12 == 1:
		_near()
	if _nodes.is_empty():
		return
	var m: Node = ow.mover
	if not m.airborne() and m.carrier == null:
		var on := under(Vector3(ow.hero_pos.x, m._feet, ow.hero_pos.z)) if m.on_top() else -1
		if on < 0:
			level = -1
			_off_road()
		elif on != _stood and not m.dashing():
			# Walked on: the skin gives, and gives back a little.
			_hits[on] = [_t, 0.16]
			m.launch(sqrt(2.0 * m.JUMP_GRAVITY * BUMP), -1.0)
			if ow.sfx != null:
				ow.sfx.play("slam", -17.0, 0.02, 0.55)
		_stood = on
	_draw()


## Puts up the sites the hero has come near, and lets the others go.
func _near() -> void:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for id: String in _sites:
		var s: Array = _sites[id]
		var d := here.distance_to(s[0]) - float(s[3])
		if d < SEEN and not _nodes.has(id):
			_put_up(id)
		elif d > SEEN + SEEN_MORE and _nodes.has(id):
			(_nodes[id].root as Node).queue_free()
			_nodes.erase(id)
			if id == "road":
				_stand = {}
				ents = []
	if _nodes.is_empty() and not _fx.is_empty():
		(_fx.root as Node).queue_free()
		_fx = {}


## The skins' dips and quivers, the ring that closes on a skin as the feet come down to it, the dust, the word, the sleeper.
func _draw() -> void:
	for i: int in _hits.keys():
		var id: String = drums[i][3]
		var age: float = _t - _hits[i][0]
		if _nodes.has(id):
			var dip: float = 0.03 + float(_hits[i][1]) * exp(-3.6 * age) * (0.55 + 0.45 * cos(26.0 * age))
			(_nodes[id].skins as MultiMesh).set_instance_transform(int(drums[i][4]), _skin_at(i, dip))
		if age > 2.0:
			_hits.erase(i)
	if not _stand.is_empty():
		var b := sin(_t * 1.5)
		(_stand.body as Node3D).scale = Vector3(1.0 + 0.012 * b, 1.0 + 0.025 * b, 1.0 + 0.03 * b)
		(_stand.head as Node3D).rotation.x = 0.36 + 0.07 * b
		for k in 3:
			var z: Label3D = _stand.zs[k]
			var u := fposmod(_t * 0.33 + k / 3.0, 1.0)
			z.position = (_stand.mouth as Vector3) + Vector3(0.25 * sin(u * 5.0 + k), 0.35 + u * 1.15, 0.0)
			z.scale = Vector3.ONE * (0.35 + 0.9 * u) * (1.0 - smoothstep(0.8, 1.0, u))
	if _fx.is_empty():
		_make_fx()
	var ring: MeshInstance3D = _fx.ring
	var next := coming()
	ring.visible = next[0] >= 0 and next[1] < 0.6 and level >= 0
	if ring.visible:
		var d: Array = drums[next[0]]
		ring.position = Vector3(d[0], float(d[2]) + 0.07, d[1])
		var wide := 1.0 + maxf(next[1], 0.0) * 1.9
		ring.scale = Vector3(wide, 1.0, wide)
	var u := (_t - _puffed) / 0.6
	(_fx.puffs as Node3D).visible = u < 1.0
	if u < 1.0:
		var mm: MultiMesh = (_fx.puffs as MultiMeshInstance3D).multimesh
		var out := 1.0 - (1.0 - u) * (1.0 - u)
		for k in mm.instance_count:
			var a := TAU * k / mm.instance_count + 0.3 * sin(k * 2.7)
			var r := R + 0.25 + (1.1 + 0.5 * sin(k * 1.9)) * out
			var big := (0.24 + 0.09 * sin(k * 3.1)) * (1.0 - u) * (0.5 + 2.0 * minf(u, 0.25))
			mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * maxf(big, 0.001)), Vector3(cos(a) * r, 0.1 + 0.55 * out, sin(a) * r)))
	var word: Label3D = _fx.word
	var w := (_t - _don) / 0.75
	word.visible = w < 1.0
	if word.visible:
		word.position = (_fx.word_at as Vector3) + Vector3(0, 0.5 + 0.9 * w, 0)
		word.scale = Vector3.ONE * (1.0 + 0.25 * level) * minf(w * 8.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, w))


func _puff(i: int, beat: bool) -> void:
	if _fx.is_empty():
		if _nodes.is_empty():
			return
		_make_fx()
	var d: Array = drums[i]
	_puffed = _t
	(_fx.puffs as Node3D).position = Vector3(d[0], d[2], d[1])
	if beat:
		_don = _t
		(_fx.word as Label3D).text = ["DON", "DON!", "DON DON!", "DOOOON!"][level]
		var side := Vector3(cos(ow.cam_yaw), 0, -sin(ow.cam_yaw)) * (R + 0.7)
		_fx.word_at = Vector3(d[0], d[2], d[1]) + side


# ---------------------------------------------------------------- drawing

func _skin_at(i: int, dip: float) -> Transform3D:
	var d: Array = drums[i]
	return Transform3D(Basis(Vector3.UP, 1.9 * i) * Basis.from_scale(Vector3(1.0, dip, 1.0)), Vector3(d[0], float(d[2]) + 0.01, d[1]))


func _make_fx() -> void:
	var root := Node3D.new()
	ow.add_child(root)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = R + 0.02
	t.outer_radius = R + 0.16
	t.rings = 40
	t.ring_segments = 5
	ring.mesh = t
	ring.material_override = Kit.mat("drum_ring", Toff.BRASS, 0.8, 1.3)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	root.add_child(ring)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = 16
	var puffs := MultiMeshInstance3D.new()
	puffs.multimesh = mm
	puffs.material_override = Kit.mat("drum_dust", DUST, 0.95)
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(puffs)
	var word := _label(root, Vector3.ZERO, "DON!", 0.02, RED)
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	word.outline_size = 10
	word.outline_modulate = Toff.PAPER
	_fx = {"root": root, "ring": ring, "puffs": puffs, "word": word, "word_at": Vector3.ZERO}


func _label(on: Node3D, at: Vector3, words: String, size: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	l.font_size = 30  # the size the land's other signs use: no new sheet of letters
	l.pixel_size = size
	l.outline_size = 0
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.position = at
	on.add_child(l)
	return l


## A site: what stands still in one mesh, its skins in one batch.
func _put_up(id: String) -> void:
	var root := Node3D.new()
	ow.add_child(root)
	var s: Array = _sites[id]
	var o := Toff._new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _skin()
	mm.instance_count = s[2]
	for k: int in s[2]:
		var i: int = int(s[1]) + k
		_body(o, drums[i], id == "road" and k > 0)
		mm.set_instance_transform(k, _skin_at(i, 0.03))
	if id == "road":
		_finish(o)
	Toff._commit({"root": root}, o, Kit.baked_mat(), true)
	var skins := MultiMeshInstance3D.new()
	skins.multimesh = mm
	# Lit from within by next to nothing: what glows takes no ink line of its own (look.gd _inkable), and the barrel has one.
	skins.material_override = Mats.std({"albedo_color": Color.WHITE, "roughness": 0.95, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true,
		"emission_enabled": true, "emission": Toff.PAPER, "emission_energy_multiplier": 0.06}, "kit|drum_skin")
	skins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(skins)
	_nodes[id] = {"root": root, "skins": mm}
	if id == "road":
		_booth(root)


## A skin one metre deep at the middle (it is drawn flattened), the brush's circle on it cut into its own triangles: thick
## where the brush came down, dry and thin where it left, and a gap between.
func _skin() -> ArrayMesh:
	if _meshes.has("skin"):
		return _meshes.skin
	var segs := 44
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var rows: Array = []
	for j in segs + 1:
		var u := float(j) / segs
		var thick := 0.0
		if u > 0.04 and u < 0.93:
			var w := (u - 0.04) / 0.89
			thick = 0.36 * minf(w * 9.0, 1.0) * lerpf(1.0, 0.3, w) + 0.03 * sin(j * 2.3) * w
			thick *= 1.0 - smoothstep(0.93, 1.0, w)
		var mid := 0.98 + 0.08 * sin(u * 3.0 + 0.4)
		rows.append([0.0, 0.4, mid - thick * 0.5, mid + thick * 0.5, 1.5, R + 0.03])
	for j in segs:
		var a := TAU * j / segs
		var b := TAU * (j + 1) / segs
		for k in 5:
			var ink := k == 2
			var q: Array = []
			for e: Array in [[a, rows[j][k]], [b, rows[j + 1][k]], [b, rows[j + 1][k + 1]], [a, rows[j][k + 1]]]:
				var r: float = e[1]
				q.append(Vector3(cos(e[0]) * r, -(1.0 - pow(r / (R + 0.03), 2.0)), sin(e[0]) * r))
			var col := Toff.INK if ink else Toff.PAPER.darkened(0.06) if k == 4 else Toff.PAPER
			for p: Vector3 in [q[0], q[2], q[1], q[0], q[3], q[2]]:
				v.append(p)
				n.append(Vector3.UP)
				c.append(col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes["skin"] = m
	return m


## One drum's barrel, bound and studded, and what it lies on: a cradle in the grass, or posts.
func _body(o: Array, d: Array, posts: bool) -> void:
	var at := Vector3(d[0], d[2], d[1])
	var dark := RED.darkened(0.16)
	Toff._lathe(o, at, [[1.72, -DEEP], [1.98, -0.98], [2.08, -0.62], [2.0, -0.3]], 22, [dark, RED, RED])
	Toff._lathe(o, at, [[2.03, -0.32], [2.03, -0.2], [1.9, 0.03], [1.8, 0.03]], 22, [Toff.PAPER, Toff.PAPER, Toff.INDIGO])
	for k in 22:
		var a := TAU * (k + 0.5) / 22.0
		var out := Vector3(cos(a), 0, sin(a))
		var basis := Basis(Vector3.UP, -a)
		Toff._block(o, Transform3D(basis, at + out * 2.02 + Vector3(0, -0.31, 0)), 0.09, 0.11, 0.11, Toff.BRASS)
		Toff._block(o, Transform3D(basis, at + out * 1.93 + Vector3(0, -1.06, 0)), 0.09, 0.11, 0.11, Toff.BRASS)
	if not posts:
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0 + 0.2
			var foot := at + Vector3(cos(a), 0, sin(a)) * 2.05
			var g := Land.height(foot.x, foot.z)
			Toff._block(o, Transform3D(Basis(Vector3.UP, -a), Vector3(foot.x, g - 0.3, foot.z)), 0.55, maxf(at.y - 0.62 - g, 0.15) + 0.3, 0.5, Toff.INDIGO, 0.7)
		return
	Toff._lathe(o, at, [[1.5, -DEEP - 0.22], [1.82, -DEEP - 0.16], [1.82, -DEEP + 0.04]], 12, [Toff.INDIGO])
	var low := Land.height(d[0], d[1])
	var tall: float = at.y - DEEP - low
	var feet: Array = []
	var heads: Array = []
	for k in 6:
		var a := TAU * k / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		var f := Vector3(d[0], 0, d[1]) + out * 1.72
		f.y = Land.height(f.x, f.z) - 0.4
		feet.append(f)
		heads.append(at + out * 1.4 + Vector3(0, -DEEP - 0.15, 0))
		Toff._bar(o, f, heads[k], 0.3, WOOD if k % 2 else WOOD.darkened(0.15))
	var rows := maxi(1, int(tall / 1.9))
	for r in rows:
		for k in 6:
			var j := (k + 1) % 6
			var lo := float(r) / rows * 0.86 + 0.1
			var hi := float(r + 1) / rows * 0.86 + 0.08
			if (k + r) % 2 == 0:
				Toff._bar(o, (feet[k] as Vector3).lerp(heads[k], lo), (feet[j] as Vector3).lerp(heads[j], hi), 0.13, WOOD.lightened(0.12))
			Toff._bar(o, (feet[k] as Vector3).lerp(heads[k], hi), (feet[j] as Vector3).lerp(heads[j], hi), 0.12, Toff.INDIGO)
	# Red rope round the posts under the drum.
	for k in 6:
		var a := TAU * k / 6.0
		var p: Vector3 = (feet[k] as Vector3).lerp(heads[k], 0.9)
		Toff._block(o, Transform3D(Basis(Vector3.UP, -a), p - Vector3(0, 0.14, 0)), 0.4, 0.28, 0.4, RED)


## Two tall cloths beside the last drum, so that the end is seen from the start.
func _finish(o: Array) -> void:
	var d: Array = ROAD[-1]
	for s: float in [-1.0, 1.0]:
		var x: float = d[0] + s * 3.4
		var g := Land.height(x, d[1])
		var top: float = d[2] + 3.2
		Toff._bar(o, Vector3(x, g - 0.3, d[1]), Vector3(x, top, d[1]), 0.16, Toff.INDIGO)
		Toff._bar(o, Vector3(x - s * 0.1, top - 0.15, d[1]), Vector3(x + s * 1.0, top - 0.15, d[1]), 0.09, Toff.INDIGO)
		Toff._box(o, Vector3(x + s * 0.55, top - 3.5, d[1]), Vector3(0.78, 3.3, 0.05), RED if s < 0.0 else Toff.PAPER)
		Toff._box(o, Vector3(x + s * 0.55, top - 1.3, d[1]), Vector3(0.8, 0.5, 0.08), Toff.PAPER if s < 0.0 else RED)


## A round-ended lump about `at`.
static func _lump(o: Array, xf: Transform3D, size: Vector3, col: Color, segs := 10, rings := 6) -> void:
	var mid := xf.origin
	for i in rings:
		var a0 := PI * i / rings - PI * 0.5
		var a1 := PI * (i + 1) / rings - PI * 0.5
		for j in segs:
			var q: Array = []
			for e: Vector2 in [Vector2(j, a0), Vector2(j + 1, a0), Vector2(j + 1, a1), Vector2(j, a1)]:
				var t := TAU * e.x / segs
				q.append(xf * (Vector3(cos(t) * cos(e.y), sin(e.y), sin(t) * cos(e.y)) * size))
			var n: Vector3 = ((q[0] + q[1] + q[2] + q[3]) as Vector3) * 0.25 - mid
			if i > 0:
				Toff._tri(o, q[0], q[1], q[2], n, col, mid)
			if i < rings - 1:
				Toff._tri(o, q[0], q[2], q[3], n, col, mid)


## The mat's height: the highest ground under it.
func _mat_y() -> float:
	var y := -INF
	for c: Vector2 in [Vector2.ZERO, Vector2(1.4, 1.1), Vector2(-1.4, 1.1), Vector2(1.4, -1.1), Vector2(-1.4, -1.1)]:
		var q := STAND + c.rotated(-FACES)
		y = maxf(y, Land.height(q.x, q.y))
	return y


## The start: a big paper umbrella, a mat, a pot of tea gone cold, the board with the best time, and the principal drummer
## of the Thunder Road asleep against a drum of their own.
func _booth(root: Node3D) -> void:
	var base := Node3D.new()
	base.position = Vector3(STAND.x, _mat_y(), STAND.y)
	base.rotation.y = FACES
	root.add_child(base)
	var o := Toff._new()
	Toff._box(o, Vector3(0, -1.2, 0), Vector3(2.7, 1.26, 2.1), Toff.PINE.lightened(0.25), 0.0, Toff.PINE.lightened(0.32))
	Toff._box(o, Vector3(-1.3, -1.2, 0), Vector3(0.14, 1.28, 2.12), RED)
	Toff._box(o, Vector3(1.3, -1.2, 0), Vector3(0.14, 1.28, 2.12), RED)
	# The umbrella, leaning.
	var pole := Transform3D(Basis(Vector3.BACK, 0.1), Vector3(0.95, 0, -0.8))
	Toff._bar(o, pole.origin, pole * Vector3(0, 3.1, 0), 0.09, WOOD)
	var shade := Toff._new()
	Toff._lathe(shade, Vector3.ZERO, [[1.95, 0.0], [1.45, 0.24], [0.75, 0.5], [0.0, 0.72]], 16, [RED, Toff.PAPER, RED])
	Toff._add(o, shade, pole * Transform3D(Basis.IDENTITY, Vector3(-0.1, 2.5, 0.25)))
	# Its underside, darker, so that it is a thing with an inside.
	for j in 16:
		var a := pole * Vector3(cos(TAU * j / 16.0) * 1.93 - 0.1, 2.49, sin(TAU * j / 16.0) * 1.93 + 0.25)
		var b := pole * Vector3(cos(TAU * (j + 1) / 16.0) * 1.93 - 0.1, 2.49, sin(TAU * (j + 1) / 16.0) * 1.93 + 0.25)
		Toff._tri(o, a, b, pole * Vector3(-0.1, 3.0, 0.25), Vector3.DOWN, Toff.PAPER.darkened(0.35 if j % 2 else 0.28), pole * Vector3(0, 3.2, 0))
	# The drum they lean on, on its side.
	var own := Toff._new()
	Toff._lathe(own, Vector3.ZERO, [[0.5, 0.0], [0.6, 0.12], [0.68, 0.45], [0.6, 0.78], [0.5, 0.9]], 14, [Toff.PAPER, RED, RED, Toff.PAPER])
	for y: float in [0.0, 0.9]:
		for j in 14:
			Toff._tri(own, Vector3(cos(TAU * j / 14.0), 0, sin(TAU * j / 14.0)) * 0.5 + Vector3(0, y, 0), Vector3(cos(TAU * (j + 1) / 14.0), 0, sin(TAU * (j + 1) / 14.0)) * 0.5 + Vector3(0, y, 0),
				Vector3(0, y, 0), Vector3.UP * (y - 0.45), Toff.PAPER, Vector3(0, 0.45, 0))
	Toff._add(o, own, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.1, 0.72, -1.05)))
	# Tea.
	_lump(o, Transform3D(Basis.IDENTITY, Vector3(0.95, 0.2, 0.55)), Vector3(0.2, 0.15, 0.2), Toff.SLATE, 9, 5)
	_lump(o, Transform3D(Basis.IDENTITY, Vector3(0.95, 0.36, 0.55)), Vector3(0.05, 0.05, 0.05), Toff.BRASS, 6, 4)
	Toff._bar(o, Vector3(0.78, 0.18, 0.62), Vector3(0.62, 0.33, 0.68), 0.05, Toff.SLATE)
	Toff._lathe(o, Vector3(0.55, 0.06, 0.8), [[0.05, 0.0], [0.09, 0.13], [0.07, 0.13], [0.0, 0.09]], 8, [Toff.PAPER, Toff.PAPER, Toff.JADE.darkened(0.3)])
	# The board.
	for s: float in [-0.85, 0.85]:
		Toff._bar(o, Vector3(-2.6 + s, -1.0, -0.2), Vector3(-2.6 + s, 2.35, -0.2), 0.12, Toff.INDIGO)
	Toff._box(o, Vector3(-2.6, 0.95, -0.2), Vector3(1.9, 1.05, 0.08), Toff.PAPER)
	Toff._box(o, Vector3(-2.6, 2.2, -0.2), Vector3(2.4, 0.16, 0.3), RED)
	Toff._commit({"root": base}, o, Kit.baked_mat(), true)
	_label(base, Vector3(-2.6, 1.74, -0.152), "THE THUNDER ROAD", 0.0042, Toff.INK)
	var best := _label(base, Vector3(-2.6, 1.36, -0.152), "", 0.0046, RED)
	# The drummer: legs crossed, sticks in the lap, chin on the chest.
	var body := Node3D.new()
	body.position = Vector3(-0.1, 0.06, -0.25)
	base.add_child(body)
	var p := Toff._new()
	Toff._lathe(p, Vector3.ZERO, [[0.4, 0.0], [0.42, 0.2], [0.36, 0.5], [0.33, 0.78], [0.16, 0.92]], 12, [Toff.INDIGO.lightened(0.08), Toff.INDIGO.lightened(0.08), Toff.INDIGO.lightened(0.14)], 0.8)
	Toff._lathe(p, Vector3(0, 0.26, 0), [[0.425, 0.0], [0.41, 0.13]], 12, [Toff.PAPER], 0.8)
	for s: float in [-1.0, 1.0]:
		_lump(p, Transform3D(Basis(Vector3.UP, 0.75 * s), Vector3(0.3 * s, 0.13, 0.3)), Vector3(0.17, 0.14, 0.38), Toff.SLATE.darkened(0.25), 8, 5)
		_lump(p, Transform3D(Basis.IDENTITY, Vector3(0.12 * s, 0.08, 0.6)), Vector3(0.16, 0.08, 0.1), Toff.PAPER, 7, 4)
		var elbow := Vector3(0.43 * s, 0.42, 0.12)
		_lump(p, Transform3D(Basis(Vector3.BACK, 0.35 * s), Vector3(0.36 * s, 0.6, 0.04)), Vector3(0.13, 0.25, 0.14), Toff.INDIGO.lightened(0.14), 8, 5)
		Toff._bar(p, elbow, Vector3(0.14 * s, 0.32, 0.42), 0.12, FLESH)
		_lump(p, Transform3D(Basis.IDENTITY, Vector3(0.13 * s, 0.31, 0.43)), Vector3(0.085, 0.075, 0.085), FLESH, 7, 5)
		Toff._bar(p, Vector3(0.18 * s, 0.33, 0.34), Vector3(-0.14 * s, 0.36, 0.86 + 0.03 * s), 0.05, Color("#C9A36B"))
	Toff._commit({"root": body}, p, Kit.baked_mat(), true)
	var head := Node3D.new()
	head.position = Vector3(0, 0.92, 0.04)
	body.add_child(head)
	var h := Toff._new()
	_lump(h, Transform3D(Basis.IDENTITY, Vector3(0, 0.24, 0)), Vector3(0.25, 0.28, 0.25), FLESH, 14, 9)
	_lump(h, Transform3D(Basis.IDENTITY, Vector3(0, 0.31, -0.05)), Vector3(0.265, 0.245, 0.245), Toff.INK.lightened(0.12), 14, 8)
	_lump(h, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -0.08)), Vector3(0.08, 0.09, 0.08), Toff.INK.lightened(0.12), 8, 5)
	Toff._lathe(h, Vector3(0, 0.33, -0.01), [[0.272, 0.0], [0.268, 0.08]], 14, [Toff.PAPER])
	_lump(h, Transform3D(Basis.IDENTITY, Vector3(0, 0.37, 0.255)), Vector3(0.045, 0.036, 0.02), RED, 8, 4)
	_lump(h, Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0.25)), Vector3(0.04, 0.045, 0.045), FLESH.darkened(0.08), 7, 4)
	for s: float in [-1.0, 1.0]:
		Toff._bar(h, Vector3(0.055 * s, 0.245, 0.243), Vector3(0.145 * s, 0.235, 0.215), 0.02, Toff.INK)
		_lump(h, Transform3D(Basis.IDENTITY, Vector3(0.25 * s, 0.22, 0.0)), Vector3(0.035, 0.06, 0.045), FLESH, 6, 4)
		Toff._bar(h, Vector3(0.01 * s, 0.145, 0.25), Vector3(0.12 * s, 0.115, 0.225), 0.035, Toff.SLATE.lightened(0.3))
	_lump(h, Transform3D(Basis.IDENTITY, Vector3(0, 0.09, 0.225)), Vector3(0.035, 0.03, 0.02), Toff.INK, 7, 4)
	Toff._commit({"root": head}, h, Kit.baked_mat(), true)
	var zs: Array = []
	for k in 3:
		var z := _label(base, Vector3.ZERO, "Z", 0.011, Toff.PAPER)
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.outline_size = 8
		z.outline_modulate = Toff.INK
		zs.append(z)
	_stand = {"body": body, "head": head, "zs": zs, "best": best, "mouth": Vector3(0.15, 1.2, 0.1)}
	_board()
	ents = [{"id": "drums_sleeper", "type": "spot", "verb": "NUDGE", "pos": base.position, "label": "The principal drummer", "height": 2.0, "node": null, "use": _talk}]


func _board() -> void:
	if _stand.is_empty():
		return
	var best := float(saved().get("best", 0.0))
	(_stand.best as Label3D).text = "BEST  %.1f s" % best if best > 0.0 else "NOBODY YET"
