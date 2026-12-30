extends Node3D
## The byways: a second set of wayside oddities, in the wild land of the older east (Baht'at Moor, the dale between
## Toffley and Saltcote, Strid Woods; docs/BYWAYS.md). The same kind of thing as game/land/wayside.gd,
## each one a small thing to do: carry a hat across the moor without the wind having it, give the casting vote in a
## parliament of ducks, find a bush three times, wait a turn in a queue, pay a wishing well that pays back, and stop a
## spinning fingerpost when it is right. Nothing here is a quest: the save's `byway` holds each one's stage.
##
## In the land add-on (desktop tier only; the phone tier never fetches it). overworld_terrain.gd calls `chunk()` for
## every chunk as it is finished when `Quality.land()` says the pack is here; one node of this script stands at each
## site, in its chunk, and goes with it. Everything is drawn from plain round shapes, no models.

const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")

## id -> [where, the name shown over it]
const SITES := {
	"hat": [Vector2(452, 188), "A hatstand on the moor"],
	"bare": [Vector2(372, 172), "A man with no hat"],
	"ducks": [Vector2(256, 122), "A parliament of ducks"],
	"bush": [Vector2(332, -108), "A bush"],
	"queue": [Vector2(296, -186), "A queue in the woods"],
	"well": [Vector2(432, 62), "A wishing well"],
	"finger": [Vector2(342, -58), "A fingerpost in a field"],
	# The old land west of Toffley (the third set).
	"snails": [Vector2(150, 80), "The snail derby"],
	"tanuki": [Vector2(-190, -110), "A stone badger"],
	"choir": [Vector2(-150, 170), "A choir of frogs"],
	"flame": [Vector2(-60, -200), "A candle on the ash"],
	"door": [Vector2(196, -70), "A door"],
	"cloud": [Vector2(160, 176), "A cloud, grazing"],
}
## Those that count toward the tally (the man with no hat is the hatstand's other end).
const COUNTED := ["hat", "ducks", "bush", "queue", "well", "finger"]
const COUNTED_W := ["snails", "tanuki", "choir", "flame", "door", "cloud"]  # the old land's, a tally of their own

const GUST := 11.0       # metres a second: a run (9.5) keeps the hat on, a sprint (12.5) loses it
const SIDES := [Vector3(-1.9, 0, 1.6), Vector3(1.9, 0, 1.6)]  # where the Ayes' and the Noes' voter stands
const HIDES := [Vector3.ZERO, Vector3(9.0, 0, -7.0), Vector3(-8.0, 0, 6.0)]  # the bush, each time it is found
const LINE := 1.5        # metres between two in the queue
const TURN := 5.0        # seconds each one in the queue takes
const SPIN := 1.5        # the fingerpost, radians a second
const TRUE_TO := Vector2(406, -22)  # Saltcote, where its arm should point
const NEAR_ENOUGH := 0.5
const LANES := [-0.8, 0.0, 0.8]  # the snails' lanes across the board; a backer stands before one
const STAKE := 10
const DERBY := 9.0       # seconds the winning snail takes
const FOLLOW := 22.0     # how far the hero must go before the badger is behind them again
const PADS := [Vector3(-1.8, 0, 1.4), Vector3(-0.6, 0, 2.0), Vector3(0.6, 0, 2.0), Vector3(1.8, 0, 1.4)]
const HYMN := [2, 0, 3, 1]  # the order the frogs sing in
const NOTE := 0.8        # seconds a frog's note lasts
const WINDS := [0.6, 2.9, 4.6, 1.7]  # where the wind comes from, one after another
const WIND_FOR := 3.5    # seconds each lasts
const VIGIL := 14.0      # seconds the candle must be kept
const SHELTER := 0.9     # how far off the wind's line (radians) a body still shields it
const PEN := Vector3(7.0, 0, -3.0)
const SHY := 3.2         # how near the cloud lets anyone come

var site := ""
var ow: Node3D
var ent: Dictionary = {}
var t := 0.0
var _parts: Dictionary = {}
var _figs: Array = []
var _last := Vector3.ZERO
var _moved := false
var gone := -1           # the queue: how many ahead have had their go (-1: the hero is not in it)
var _wait := 0.0
var _grace := 0.0
var _puff := 0.0
var _coin := 0.0
var _n := 0
var _walk := Vector3(0, 0, 1)  # the way the hero last went
var _last_local := Vector3.ZERO
var _still := 0.0
var racing := false
var _pick := -1
var show_i := -1         # the frogs: which note of the hymn is being shown (-1: none)
var _show_t := 0.0
var _pad := -1
var keeping := false     # the candle is in the hero's care
var gale := 0.0
var _rain := 0.0
var cloud_at := Vector3.ZERO


## Stands a node at each site that lies in this chunk.
static func chunk(ow_: Node3D, chunk_: Dictionary, rect: Rect2) -> void:
	for id: String in SITES:
		var at: Vector2 = SITES[id][0]
		if not rect.has_point(at):
			continue
		var n: Node3D = new()
		n.set("site", id)
		n.set("ow", ow_)
		n.position = Toff._at(at.x, at.y)
		chunk_.root.add_child(n)
		var e := {"id": "by_" + id, "type": "spot", "pos": n.position, "label": SITES[id][1], "height": 2.4, "node": n, "use": Callable(n, "use")}
		n.set("ent", e)
		chunk_.ents.append(e)
		n.call("_set", chunk_)


# ---------------------------------------------------------------- the save

static func by() -> Dictionary:
	if not (Run.data.get("byway") is Dictionary):
		Run.data["byway"] = {}
	return Run.data["byway"]


static func stage(id: String) -> int:
	return int(by().get(id, 0))


func _to(n: int, id := "") -> void:
	by()[site if id == "" else id] = n
	Run.save()


## Marks one done and says how many are; the last pays for the lot.
func _tally(id := "") -> String:
	var w := by()
	if not (w.get("done") is Array):
		w["done"] = []
	var done: Array = w.done
	if done.has(site if id == "" else id):
		return ""
	done.append(site if id == "" else id)
	var west := COUNTED_W.has(site if id == "" else id)
	var list: Array = COUNTED_W if west else COUNTED
	var key := "paid_w" if west else "paid"
	var what := "The old roads' oddities" if west else "The byways"
	var n := 0
	for c: String in list:
		n += int(done.has(c))
	if n < list.size() or int(w.get(key, 0)) >= list.size():
		Run.save()
		return "  (%s: %d of %d.)" % [what, n, list.size()]
	w[key] = list.size()
	_pay(500, "agility", 500)
	Run.save()
	return "  (%s: all %d. Your purse is 500 garlic heavier and nobody was near you.)" % [what, list.size()]


func _pay(gold: int, skill := "", xp := 0) -> void:
	Run.data.gold = int(Run.data.gold) + gold
	if skill != "":
		Run.train(skill, xp)


func _hero() -> Vector3:
	return ow.hero_pos if ow != null else Vector3.ZERO


func _near(local: Vector3, reach: float) -> bool:
	return Vector2(_hero().x - position.x - local.x, _hero().z - position.z - local.z).length() < reach


func _say(words: String) -> void:
	Run.captions.append(words)


# ---------------------------------------------------------------- drawing

func _put(mesh: Mesh, at: Vector3, col: Color, on: Node3D = null, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Kit.mat("by_" + col.to_html(false) + ("g" if glow > 0.0 else ""), col, 0.9, glow)
	m.position = at
	(self if on == null else on).add_child(m)
	return m


## A box standing on `at`.
func _bx(at: Vector3, size: Vector3, col: Color, on: Node3D = null) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _put(b, at + Vector3.UP * size.y * 0.5, col, on)


## A post, drum or cone standing on `at` (`top`: the radius at its top).
func _cyl(at: Vector3, r: float, h: float, col: Color, on: Node3D = null, top := -1.0, sides := 10) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return _put(c, at + Vector3.UP * h * 0.5, col, on)


## A ball about `at`, squashed to `shape`.
func _ball(at: Vector3, r: float, col: Color, on: Node3D = null, shape := Vector3.ONE, glow := 0.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	var m := _put(s, at, col, on, glow)
	m.scale = shape
	return m


func _words(on: Node3D, at: Vector3, words: String, size := 0.0052, col := Toff.INK) -> Label3D:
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


## A board on a post that says something, facing `yaw`.
func _sign(at: Vector3, words: String, yaw := 0.0, wide := 1.0, size := 0.0) -> Node3D:
	var s := Node3D.new()
	s.position = at
	s.rotation.y = yaw
	add_child(s)
	_cyl(Vector3.ZERO, 0.05, 1.3, Color("#4A3524"), s, -1.0, 6)
	_bx(Vector3(0, 1.0, 0), Vector3(wide, 0.42, 0.06), Toff.PAPER, s)
	_words(s, Vector3(0, 1.21, 0.034), words, size if size > 0.0 else minf(0.0056, wide * 0.05 / words.length()))
	return s


func _fig(who: String, at: Vector3, yaw: float) -> Node3D:
	var looks: Dictionary = ow.places.NPC_LOOKS
	var f: Node3D = FighterVisual.add_foe(self, "npc_" + who, ow.places.Look.npc(looks.get(who, looks.values()[0]), who))
	f.position = at
	f.rotation.y = yaw
	_figs.append(f)
	return f


## A place on the ground this far from the site's middle.
func _on(x: float, z: float) -> Vector3:
	return Toff._at(position.x + x, position.z + z) - position


## A flat cap: the crown, the peak, the button.
func _cap(on: Node3D) -> Node3D:
	var c := Node3D.new()
	c.scale = Vector3.ONE * 1.35
	on.add_child(c)
	_ball(Vector3(0, 0.05, 0), 0.19, Color("#6B5A3C"), c, Vector3(1.0, 0.42, 1.08))
	_ball(Vector3(0, 0.02, 0.17), 0.12, Color("#57492F"), c, Vector3(1.05, 0.22, 0.9))
	_ball(Vector3(0, 0.125, 0), 0.03, Color("#57492F"), c)
	return c


## A duck: body, breast, head, bill, tail. `col`: its back. It looks along +z.
func _duck(at: Vector3, yaw: float, col: Color, big := 1.0) -> Node3D:
	var d := Node3D.new()
	d.position = at
	d.rotation.y = yaw
	d.scale = Vector3.ONE * big
	add_child(d)
	_ball(Vector3(0, 0.2, 0), 0.2, col, d, Vector3(0.82, 0.72, 1.25))
	_ball(Vector3(0, 0.19, 0.14), 0.15, Toff.PAPER, d, Vector3(0.8, 0.8, 0.9))
	_ball(Vector3(0, 0.27, -0.24), 0.08, Toff.PAPER, d, Vector3(0.7, 0.6, 1.2))
	_cyl(Vector3(0, 0.26, 0.17), 0.05, 0.16, Color("#2F6B4A"), d, 0.045, 7)
	_ball(Vector3(0, 0.47, 0.18), 0.085, Color("#2F6B4A"), d)
	_ball(Vector3(0, 0.455, 0.275), 0.045, Toff.BRASS, d, Vector3(0.85, 0.36, 1.25))
	return d


## The set, at the node's place; what moves is a node of its own in `_parts`.
func _set(chunk_: Dictionary) -> void:
	var g := position
	var wood := Color("#4A3524")
	match site:
		"hat":
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.45))
			_cyl(Vector3.ZERO, 0.34, 0.1, Color("#8A6238"))
			_cyl(Vector3.ZERO, 0.08, 1.85, Color("#8A6238"), null, 0.06, 7)
			_ball(Vector3(0, 1.9, 0), 0.11, Toff.BRASS)
			for k in 4:
				var peg := _cyl(Vector3(0, 1.5, 0), 0.035, 0.36, Color("#8A6238"), null, -1.0, 5)
				peg.rotation = Vector3(0, PI * 0.5 * k, 1.05)
				peg.position += Vector3(cos(PI * 0.5 * k), 0, -sin(PI * 0.5 * k)) * 0.14
			var umbrella := _cyl(Vector3(0.24, 0.1, 0.12), 0.07, 0.9, Toff.RED, null, 0.025, 7)
			umbrella.rotation.z = -0.12
			_parts["cap"] = _cap(self)
			_sign(_on(1.5, 0.6), "LOST PROPERTY", -0.5, 1.3)
		"bare":
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.5))
			_parts["man"] = _fig("butterfield", Vector3.ZERO, PI)
			_parts["cap"] = _cap(self)
			var worm := _cyl(_on(1.3, 0.9), 0.03, 0.2, Color("#C98A7A"), null, 0.02, 6)
			_parts["worm"] = worm
		"ducks":
			chunk_.obstacles.append(Vector3(g.x, g.z - 1.2, 1.0))
			var pool := _cyl(Vector3(0, 0.03, 1.4), 3.4, 0.04, Color("#3E5C78"), null, -1.0, 20)
			pool.scale = Vector3(1.25, 1.0, 0.8)
			_ball(Vector3(0, 0.1, -1.2), 0.75, Toff.GRIT, null, Vector3(1.0, 0.55, 0.9))
			_parts["speaker"] = _duck(Vector3(0, 0.5, -1.2), 0.0, Color("#3B3B46"), 1.25)
			# The Speaker's wig.
			_ball(Vector3(0, 0.5, 0.17), 0.1, Toff.PAPER, _parts.speaker, Vector3(1.25, 0.8, 0.9))
			for k in 6:
				var left := k < 3
				var x := (-1.0 if left else 1.0) * (1.5 + 0.55 * (k % 3))
				var d := _duck(Vector3(x, 0.06, 0.6 + 0.55 * (k % 3)), (1.0 if left else -1.0) * PI * 0.5, Color("#7A5B3A") if left else Color("#5A6A7A"))
				_parts["d%d" % k] = d
			_sign(_on(-3.6, 3.0), "AYES", 0.5, 0.8)
			_sign(_on(3.6, 3.0), "NOES", -0.5, 0.8)
		"bush":
			var b := Node3D.new()
			add_child(b)
			_parts["bush"] = b
			_ball(Vector3(0, 0.7, 0), 0.62, Toff.PINE, b, Vector3(1.0, 1.05, 1.0))
			_ball(Vector3(0.32, 0.5, 0.1), 0.42, Color("#375741"), b)
			_ball(Vector3(-0.3, 0.55, -0.12), 0.45, Color("#4C7257"), b)
			_ball(Vector3(0.05, 1.12, 0.05), 0.36, Color("#4C7257"), b)
			# What gives it away: two sandalled feet, and the eyes.
			for sx in [-0.16, 0.16]:
				_bx(Vector3(sx, 0.0, 0.52), Vector3(0.17, 0.11, 0.36), Color("#E0B48A"), b)
				_bx(Vector3(sx, 0.0, 0.52), Vector3(0.2, 0.04, 0.42), wood, b)
				_ball(Vector3(sx * 0.6, 0.95, 0.5), 0.05, Toff.PAPER, b, Vector3.ONE, 0.6)
			var board := _sign(Vector3.ZERO, "BUSH", 0.0, 0.7)
			remove_child(board)
			b.add_child(board)
			board.position = Vector3(0.75, 0, 0.2)
			board.visible = false
			_parts["board"] = board
			var puff := _ball(Vector3(0, 0.8, 0), 0.9, Color("#D8D8E2"))
			puff.visible = false
			_parts["puff"] = puff
			_parts["ninja"] = _fig("sensei", Vector3.ZERO, 0.0)
			_place_bush()
		"queue":
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.9))
			_ball(Vector3(0, 0.3, 0), 0.8, Toff.GRIT, null, Vector3(1.1, 0.7, 0.95))
			_ball(Vector3(0.5, 0.15, -0.4), 0.45, Toff.GRIT_LIT, null, Vector3(1.0, 0.6, 1.0))
			var sword := Node3D.new()
			sword.position = Vector3(0, 0.7, 0)
			add_child(sword)
			_bx(Vector3(0, -0.2, 0), Vector3(0.07, 0.75, 0.02), Color("#C9D2E0"), sword)
			_bx(Vector3(0, 0.55, 0), Vector3(0.34, 0.05, 0.05), Toff.BRASS, sword)
			_cyl(Vector3(0, 0.6, 0), 0.025, 0.2, wood, sword, -1.0, 6)
			_ball(Vector3(0, 0.83, 0), 0.045, Toff.BRASS, sword)
			_parts["sword"] = sword
			var who := ["titus", "prior", "sensei"]
			for k in 3:
				_parts["q%d" % k] = _fig(who[k], Vector3(0, 0, 1.6 + LINE * k), 0.0)
			_sign(_on(-1.8, 1.2), "ONE PULL EACH", 0.6, 1.3)
			var mark := _cyl(Vector3.ZERO, 0.42, 0.03, Toff.JADE, null, -1.0, 14)
			(mark.material_override as StandardMaterial3D).emission_enabled = true
			mark.visible = false
			_parts["mark"] = mark
		"well":
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.95))
			for k in 10:
				var a := TAU * k / 10.0
				var st := _bx(Vector3(cos(a) * 0.72, 0, sin(a) * 0.72), Vector3(0.46, 0.7, 0.3), Toff.GRIT if k % 2 == 0 else Toff.GRIT_LIT)
				st.rotation.y = -a + PI * 0.5
			_cyl(Vector3(0, 0.3, 0), 0.6, 0.04, Color("#1A2030"), null, -1.0, 12)
			for sx in [-0.8, 0.8]:
				_cyl(Vector3(sx, 0, 0), 0.06, 1.9, wood, null, -1.0, 6)
			var roof := _cyl(Vector3(0, 1.85, 0), 1.15, 0.55, Toff.TILE, null, 0.05, 4)
			roof.rotation.y = PI * 0.25
			var bar := _cyl(Vector3(0, 1.45, 0), 0.05, 1.6, wood, null, -1.0, 6)
			bar.rotation.z = PI * 0.5
			bar.position = Vector3(0, 1.5, 0)
			_parts["coin"] = _ball(Vector3(0, 0.4, 0), 0.07, Toff.BRASS, null, Vector3(1, 0.3, 1), 0.8)
			(_parts.coin as Node3D).visible = false
			var lid := _bx(Vector3(0, 0.7, 0), Vector3(1.7, 0.07, 1.3), wood)
			_parts["lid"] = lid
			_parts["note"] = _sign(_on(1.5, 0.9), "GONE WISHING", -0.6, 1.3)
			_parts["boot"] = _bx(_on(-1.3, 1.0), Vector3(0.16, 0.3, 0.34), Color("#3A2C22"))
		"finger":
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.4))
			_cyl(Vector3.ZERO, 0.09, 2.5, Toff.PAPER, null, 0.07, 8)
			for k in 3:
				_cyl(Vector3(0, 0.25 + 0.5 * k, 0), 0.095, 0.2, Toff.INK, null, -1.0, 8)
			_ball(Vector3(0, 2.56, 0), 0.11, Toff.INK)
			var head := Node3D.new()
			head.position = Vector3(0, 2.2, 0)
			add_child(head)
			_bx(Vector3(0.75, -0.11, 0), Vector3(1.3, 0.24, 0.05), Toff.PAPER, head)
			var tip := _bx(Vector3(1.4, -0.085, 0), Vector3(0.17, 0.17, 0.05), Toff.PAPER, head)
			tip.rotation.z = PI * 0.25
			tip.position = Vector3(1.4, 0.01, 0)
			_words(head, Vector3(0.75, 0.01, 0.03), "SALTCOTE", 0.0058)
			var back := _words(head, Vector3(0.75, 0.01, -0.03), "SALTCOTE", 0.0058)
			back.rotation.y = PI
			_parts["head"] = head
		"snails":
			chunk_.obstacles.append(Vector3(g.x, g.z, 1.3))
			_bx(Vector3(0, 0.62, 0), Vector3(2.7, 0.08, 2.2), Color("#7A5A3A"))
			for sx in [-1.2, 1.2]:
				for sz in [-0.95, 0.95]:
					_cyl(Vector3(sx, 0, sz), 0.06, 0.62, wood, null, -1.0, 6)
			_bx(Vector3(0, 0.7, -0.95), Vector3(2.7, 0.02, 0.06), Toff.RED)
			for k in 3:
				var sn := Node3D.new()
				add_child(sn)
				_ball(Vector3(0, 0.05, 0), 0.07, Color("#D9C7A0"), sn, Vector3(0.8, 0.6, 2.2))
				_ball(Vector3(0, 0.14, 0.03), 0.11, [Toff.RED, Toff.BRASS, Toff.JADE][k], sn, Vector3(0.6, 1.0, 1.0))
				for ex in [-0.03, 0.03]:
					_cyl(Vector3(ex, 0.06, -0.13), 0.008, 0.09, Color("#D9C7A0"), sn, -1.0, 4)
				_parts["s%d" % k] = sn
				_sign(_on(LANES[k] * 1.6, 2.5), str(k + 1), 0.0, 0.4, 0.012)
			_fig("ketch", Vector3(-2.2, 0, -0.4), PI * 0.5)
			_sign(_on(2.6, -0.6), "DERBY TODAY", -0.5, 1.2)
			_snails_home()
		"tanuki":
			var b := Node3D.new()
			add_child(b)
			_parts["badger"] = b
			_ball(Vector3(0, 0.42, 0), 0.4, Toff.GRIT_LIT, b, Vector3(1.0, 1.1, 0.9))
			_ball(Vector3(0, 0.36, 0.2), 0.27, Toff.PAPER, b, Vector3(0.9, 1.0, 0.6))
			_ball(Vector3(0, 0.98, 0.02), 0.25, Toff.GRIT_LIT, b)
			_ball(Vector3(0, 0.93, 0.2), 0.1, Toff.GRIT, b, Vector3(1.0, 0.8, 1.2))
			for ex in [-0.1, 0.1]:
				_ball(Vector3(ex, 1.03, 0.2), 0.05, Toff.INK, b, Vector3(1.3, 1.0, 0.6))
				_ball(Vector3(ex * 1.9, 1.2, 0.0), 0.07, Toff.GRIT, b)
			_cyl(Vector3(0, 1.14, 0), 0.5, 0.2, Toff.BRASS, b, 0.04, 10)
			_cyl(Vector3(0.36, 0.2, 0.2), 0.09, 0.26, Color("#8A6238"), b, 0.04, 7)
			_parts["purse"] = _ball(Vector3(-0.38, 0.5, 0.26), 0.1, Toff.RED, b, Vector3(1.0, 1.2, 1.0))
			_cyl(Vector3.ZERO, 0.55, 0.12, Toff.GRIT)
		"choir":
			chunk_.obstacles.append(Vector3(g.x, g.z - 0.6, 0.6))
			_cyl(Vector3(0, 0, -0.6), 0.45, 0.5, wood, null, 0.4, 9)
			var toad := Node3D.new()
			toad.position = Vector3(0, 0.5, -0.6)
			add_child(toad)
			_ball(Vector3(0, 0.2, 0), 0.3, Color("#6E7A3A"), toad, Vector3(1.1, 0.75, 1.0))
			for ex in [-0.13, 0.13]:
				_ball(Vector3(ex, 0.4, 0.14), 0.07, Toff.BRASS, toad)
			var baton := _cyl(Vector3(0.3, 0.25, 0.15), 0.012, 0.4, Toff.PAPER, toad, -1.0, 4)
			_parts["baton"] = baton
			for k in 4:
				var pd: Vector3 = PADS[k]
				var stone := _cyl(_on(pd.x, pd.z), 0.5, 0.08, Toff.GRIT_LIT if k % 2 == 0 else Toff.GRIT, null, -1.0, 9)
				stone.scale = Vector3(1.0, 1.0, 0.85)
				var frog := Node3D.new()
				frog.position = _on(pd.x * 1.35, pd.z + 0.75)
				frog.rotation.y = PI
				add_child(frog)
				_ball(Vector3(0, 0.12, 0), 0.16, [Toff.JADE, Color("#7FB04A"), Color("#4C8F5A"), Color("#A7C957")][k], frog, Vector3(1.0, 0.7, 1.15))
				for ex in [-0.07, 0.07]:
					_ball(Vector3(ex, 0.22, -0.1), 0.04, Toff.PAPER, frog)
				_parts["f%d" % k] = frog
		"flame":
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.45))
			_ball(Vector3(0, 0.2, 0), 0.5, Toff.GRIT, null, Vector3(1.0, 0.6, 1.0))
			_cyl(Vector3(0, 0.45, 0), 0.06, 0.32, Toff.PAPER, null, -1.0, 7)
			_parts["fire"] = _ball(Vector3(0, 0.86, 0), 0.09, Color("#FFC56B"), null, Vector3(0.7, 1.5, 0.7), 2.0)
			_parts["monk"] = _fig("prior", Vector3(-1.4, 0, -0.3), PI * 0.5)
			var pole := Node3D.new()
			pole.position = _on(2.6, -1.6)
			add_child(pole)
			_cyl(Vector3.ZERO, 0.04, 2.6, wood, pole, -1.0, 6)
			var flag := Node3D.new()
			flag.position = Vector3(0, 2.4, 0)
			pole.add_child(flag)
			_bx(Vector3(0.5, -0.12, 0), Vector3(1.0, 0.24, 0.02), Toff.RED, flag)
			_parts["flag"] = flag
			gale = WINDS[0]
		"door":
			chunk_.obstacles.append(Vector3(g.x - 0.75, g.z, 0.22))
			chunk_.obstacles.append(Vector3(g.x + 0.75, g.z, 0.22))
			for sx in [-0.75, 0.75]:
				_bx(Vector3(sx, 0, 0), Vector3(0.16, 2.3, 0.16), Toff.PAPER)
			_bx(Vector3(0, 2.3, 0), Vector3(1.66, 0.16, 0.16), Toff.PAPER)
			_bx(Vector3(0, 0, 0), Vector3(1.5, 0.05, 0.4), Toff.GRIT)
			var hinge := Node3D.new()
			hinge.position = Vector3(-0.67, 0.05, 0)
			add_child(hinge)
			_bx(Vector3(0.67, 0, 0), Vector3(1.32, 2.2, 0.07), Toff.RED, hinge)
			_ball(Vector3(1.18, 1.05, 0.07), 0.06, Toff.BRASS, hinge)
			_ball(Vector3(1.18, 1.05, -0.07), 0.06, Toff.BRASS, hinge)
			_bx(Vector3(0.67, 1.5, 0.045), Vector3(0.36, 0.1, 0.02), Toff.BRASS, hinge)
			_parts["hinge"] = hinge
			_bx(_on(0, 1.1), Vector3(0.9, 0.04, 0.55), Color("#8A6238"))
		"cloud":
			_fig("shep", Vector3(-1.6, 0, -0.8), 0.9)
			chunk_.obstacles.append(Vector3(g.x - 1.6, g.z - 0.8, 0.45))
			for k in 9:
				var a := TAU * k / 10.0 + 0.9
				_cyl(_on(PEN.x + cos(a) * 1.7, PEN.z + sin(a) * 1.7), 0.07, 0.8, wood, null, -1.0, 6)
			var c := Node3D.new()
			add_child(c)
			_ball(Vector3(0, 0, 0), 0.55, Color("#F4F4F8"), c, Vector3(1.2, 0.75, 1.0))
			_ball(Vector3(0.5, -0.05, 0.1), 0.4, Color("#F4F4F8"), c)
			_ball(Vector3(-0.5, -0.08, -0.05), 0.42, Color("#E4E6F0"), c)
			_ball(Vector3(0.1, 0.3, 0.0), 0.36, Color("#F4F4F8"), c)
			for k in 3:
				var drop := _ball(Vector3(-0.3 + 0.3 * k, -0.6, 0.1), 0.05, Color("#7FB4E0"), c, Vector3(0.6, 1.6, 0.6))
				_parts["r%d" % k] = drop
			_parts["cloud"] = c
			cloud_at = PEN if stage(site) >= 2 else Vector3.ZERO
	_last = _hero()
	_show()


## What the save says is drawn.
func _show() -> void:
	var st := stage(site)
	match site:
		"hat":
			(_parts.cap as Node3D).position = Vector3(0.24, 1.62, 0.0)
			(_parts.cap as Node3D).visible = stage("hat") == 0
		"bare":
			(_parts.cap as Node3D).position = Vector3(0, 1.82, 0.02)
			(_parts.cap as Node3D).visible = stage("hat") >= 2
		"bush":
			_place_bush()
		"well":
			(_parts.lid as Node3D).visible = st >= 3
			(_parts.note as Node3D).visible = st >= 3
			(_parts.boot as Node3D).visible = st >= 3
		"finger":
			if st >= 2:
				(_parts.head as Node3D).rotation.y = _true()
		"tanuki":
			(_parts.purse as Node3D).visible = st == 2
		"door":
			(_parts.hinge as Node3D).rotation.y = -1.9 if st >= 2 else 0.0
		"queue":
			(_parts.sword as Node3D).rotation.z = 0.5 if st >= 2 else 0.0
			(_parts.sword as Node3D).position = Vector3(0.5, 0.42, 0.5) if st >= 2 else Vector3(0, 0.7, 0)


func _place_bush() -> void:
	var st := stage("bush")
	var at: Vector3 = HIDES[mini(st, 2)]
	var spot := _on(at.x, at.z)
	(_parts.bush as Node3D).position = spot
	(_parts.bush as Node3D).visible = st < 3
	(_parts.board as Node3D).visible = st == 1
	(_parts.ninja as Node3D).position = spot
	(_parts.ninja as Node3D).visible = st >= 3
	ent.pos = position + spot
	ent.label = "A bush" if st == 0 else ("A different bush" if st == 1 else ("Definitely a bush" if st == 2 else "A ninja, resitting"))


## The angle at which the fingerpost's arm points at Saltcote.
func _true() -> float:
	var d := TRUE_TO - Vector2(position.x, position.z)
	return atan2(-d.y, d.x)


## Which snail wins the next derby: it goes round, so a backer who watches three can know.
func winner() -> int:
	return [1, 2, 0][_n % 3]


func _snails_home() -> void:
	_n = int(by().get("snail_runs", 0))
	for k in 3:
		(_parts["s%d" % k] as Node3D).position = Vector3(LANES[k], 0.66, 0.9)


## Whether the hero stands between the candle and the wind.
func sheltered() -> bool:
	var me := Vector2(_hero().x - position.x, _hero().z - position.z)
	return me.length() < 1.9 and me.length() > 0.2 and absf(angle_difference(me.angle(), gale)) < SHELTER


## The wind has the hat (`speed`: how fast its carrier went).
func wind(speed: float) -> void:
	if stage("hat") != 1 or speed < GUST:
		return
	_to(0, "hat")
	_say("A gust has the hat off you. It bowls away east over the heather, quite unhurried. It will be back on its stand before you are: it knows the way.")
	_show()


func _process(delta: float) -> void:
	t += delta
	var h := _hero()
	var step := Vector2(h.x - _last.x, h.z - _last.z).length()
	if step > 0.02:
		_walk = Vector3(h.x - _last.x, 0, h.z - _last.z).normalized()
	_last = h
	match site:
		"hat", "bare":
			# The hat rides on whoever carries it; the nearer of its two ends draws it and minds the wind.
			var other: Vector2 = SITES["bare" if site == "hat" else "hat"][0]
			var mine := Vector2(h.x, h.z).distance_to(Vector2(position.x, position.z)) <= Vector2(h.x, h.z).distance_to(other)
			var cap: Node3D = _parts.cap
			if stage("hat") == 1:
				cap.visible = mine
				cap.position = h - position + Vector3(0, 2.08 + 0.02 * sin(t * 5.0), 0)
				if mine and delta > 0.0 and step < 3.0:  # a step of three metres is no step: a fire travelled to, a fall
					wind(step / delta)
			elif _moved != (stage("hat") == 1):
				_show()
			_moved = stage("hat") == 1
			if site == "bare":
				var worm: Node3D = _parts.worm
				worm.position.y = _on(1.3, 0.9).y - 0.12 + 0.12 * maxf(0.0, sin(t * 0.8))
				var man: Node3D = _parts.man
				man.position.y = 0.03 * maxf(0.0, sin(t * 7.0)) if stage("hat") < 2 else 0.0  # he shivers
		"ducks":
			var st := stage(site)
			for k in 6:
				var d: Node3D = _parts["d%d" % k]
				var won := (st == 2 and k < 3) or (st == 3 and k >= 3)
				d.position.y = 0.06 + 0.025 * sin(t * 2.2 + k * 1.7) + (0.22 * absf(sin(t * 5.0 + k)) if won else 0.0)
			var sp: Node3D = _parts.speaker
			sp.rotation.y = 0.5 * sin(t * 0.7)
		"bush":
			var puff: Node3D = _parts.puff
			if _puff > 0.0:
				_puff -= delta
				puff.visible = _puff > 0.0
				puff.scale = Vector3.ONE * (1.0 + (1.2 - _puff) * 1.3)
			var bush: Node3D = _parts.bush
			# It is at its stillest when looked at, and breathes a little when the hero is far off.
			bush.scale.y = 1.0 + (0.03 * sin(t * 2.0) if not _near(bush.position, 9.0) else 0.0)
		"queue":
			_queue(delta)
		"well":
			var coin: Node3D = _parts.coin
			if _coin > 0.0:
				_coin -= delta
				coin.visible = _coin > 0.0
				var f := 1.0 - _coin / 0.9
				coin.position = Vector3(0.9 * f, 0.4 + 2.4 * f * (1.0 - f) * 2.0, 0.9 * f)
		"finger":
			if stage(site) < 2:
				(_parts.head as Node3D).rotation.y = wrapf((_parts.head as Node3D).rotation.y + SPIN * delta, -PI, PI)
		"snails":
			if racing:
				_wait += delta
				var w := winner()
				for k in 3:
					var pace := 1.0 if k == w else 0.72 + 0.1 * ((k + _n) % 3)
					(_parts["s%d" % k] as Node3D).position.z = 0.9 - 1.8 * minf(_wait / DERBY * pace, 1.0)
				if _wait >= DERBY:
					racing = false
					_coin = 3.0
					by()["snail_runs"] = _n + 1
					if _pick == w:
						_pay(40, "archery", 300)
						if stage(site) < 2:
							_to(2)
						_say("Number %d by a horn! 'Photo finish,' says the steward, who has no camera and has never seen one. You are paid 40 garlic in very small, slightly damp coins." % (w + 1) + _tally())
					else:
						Run.save()
						_say("Number %d wins it, going away. Yours has stopped to think. 'He does that,' says the steward. 'He's a thinker. Ten garlic, ta.'" % (w + 1))
			elif _coin > 0.0:
				_coin -= delta
				if _coin <= 0.0:
					_snails_home()
		"tanuki":
			var badger: Node3D = _parts.badger
			if stage(site) == 1:
				_still = _still + delta if step < 0.01 else 0.0
				if _still > 0.8 and h.distance_to(position + badger.position) > FOLLOW:
					_still = 0.0
					_n += 1
					var behind := h - _walk * 1.7
					badger.position = Toff._at(behind.x, behind.z) - position
					badger.rotation.y = atan2(_walk.x, _walk.z)
					ent.pos = position + badger.position
					_say(["You stop. So, just behind you, has something. The stone badger is standing there, as stone as it was before, in a new place.",
						"There it is again. It has not moved: you would have heard. It is simply here now, a little nearer than is polite.",
						"The badger again. This time it is holding something out. It is a purse. It is your purse. You dropped it three fields back."][mini(_n, 3) - 1])
					if _n >= 3:
						_to(2)
						_show()
		"choir":
			for k in 4:
				var frog: Node3D = _parts["f%d" % k]
				var pd: Vector3 = PADS[k]
				var up := 0.0
				if show_i >= 0 and HYMN[show_i] == k:
					up = 0.35 * sin(PI * clampf(_show_t / NOTE, 0.0, 1.0))
				elif stage(site) >= 2:
					up = 0.12 * absf(sin(t * 4.0 + k))
				frog.position.y = _on(pd.x * 1.35, pd.z + 0.75).y + up
			(_parts.baton as Node3D).rotation.z = 0.5 * sin(t * (6.0 if show_i >= 0 else 1.0))
			if show_i >= 0:
				_show_t += delta
				if _show_t >= NOTE:
					_show_t = 0.0
					show_i = show_i + 1 if show_i < HYMN.size() - 1 else -1
			elif stage(site) == 1:
				var on := -1
				for k in 4:
					if _near(PADS[k], 0.5):
						on = k
				if on >= 0 and on != _pad:
					if on == HYMN[_n]:
						_n += 1
						if _n >= HYMN.size():
							_to(2)
							_pay(230, "sorcery", 600)
							_say("Four notes, and all of them the right ones. The frogs hold the last till their eyes bulge. 'We'll make a bellows boy of you,' says the toad, and pays you 230 garlic from the collection." + _tally())
					else:
						_n = 0
						show_i = 0
						_show_t = 0.0
						_say("A note that is not in the hymn, nor in any hymn. The frogs look at their feet. 'From the top,' says the toad, 'and WATCH this time.'")
				_pad = on
		"flame":
			var fire: Node3D = _parts.fire
			var flag: Node3D = _parts.flag
			if keeping:
				_wait += delta
				var want: float = WINDS[int(_wait / WIND_FOR) % WINDS.size()]
				gale = lerp_angle(gale, want, minf(delta * 3.0, 1.0))
				if sheltered():
					_grace = minf(_grace + delta, 2.0)
				else:
					_grace -= delta
				if _grace <= 0.0:
					keeping = false
					fire.visible = false
					(_parts.monk as Node3D).visible = true
					_say("The wind finds the candle, and that is that. Brother Tallow comes back and looks at it for a while. 'Forty years,' he says. Then he takes out a match. 'Off and on.' He will let you try again.")
				elif _wait >= VIGIL:
					keeping = false
					(_parts.monk as Node3D).visible = true
					_to(2)
					_pay(260, "guard", 600)
					_say("Brother Tallow comes back, lighter. The flame has not so much as leaned. 'Forty years and a bit,' he says, and gives you 260 garlic, and the feeling that you now work here." + _tally())
			flag.rotation.y = -gale + PI + 0.15 * sin(t * 5.0)
			var lean := 0.0 if not keeping or sheltered() else 0.9
			fire.scale = Vector3(0.7, 1.5 - lean * 0.6 + 0.12 * sin(t * 11.0), 0.7)
			fire.position = Vector3(-cos(gale) * 0.07 * lean, 0.86, -sin(gale) * 0.07 * lean)
		"door":
			var st := stage(site)
			_grace = maxf(_grace - delta, 0.0)
			var a := _last_local.z
			var b := h.z - position.z
			if absf(h.x - position.x) < 0.55 and a * b < 0.0 and absf(a) < 2.5 and absf(b) < 2.5:
				if st == 2:
					_to(3)
					_pay(200, "agility", 500)
					_say("You walk through the door, properly, and come out in the same field. 'THANK you,' says the door. 'Forty years of people going round.' It gives you 200 garlic out of its letterbox. It has a letterbox." + _tally())
				elif st < 2 and _grace <= 0.0:
					_grace = 6.0
					_say("You walk straight through a shut door. 'I FELT that,' says the door. 'You might at least knock.'")
			_last_local = Vector3(h.x - position.x, 0, b)
		"cloud":
			var c: Node3D = _parts.cloud
			_rain = maxf(_rain - delta, 0.0)
			if stage(site) == 1:
				var to_me := Vector3(h.x - position.x - cloud_at.x, 0, h.z - position.z - cloud_at.z)
				var d := to_me.length()
				if d < SHY + 1.0 and delta > 0.0 and step < 3.0 and step / delta > GUST:
					cloud_at = Vector3.ZERO
					if _rain <= 0.0:
						_say("You run at Doris. Doris rains on you, briefly and with feeling, and goes back to where she started. 'I did say,' says the shepherd.")
					_rain = 5.0
				elif d < SHY and d > 0.05:
					cloud_at -= to_me / d * 3.2 * (1.0 - d / SHY) * minf(delta, 0.1) * 2.0
				if cloud_at.length() > 18.0:
					cloud_at = Vector3.ZERO
					_say("Doris has got bored and drifted home. Clouds do.")
				if Vector2(cloud_at.x - PEN.x, cloud_at.z - PEN.z).length() < 1.0:
					cloud_at = PEN
					_to(2)
					_pay(240, "agility", 600)
					_say("Doris is in the fold. She settles, and it starts to drizzle in there and nowhere else. 'Champion,' says the shepherd. '240 garlic. Tha's a natural wi' weather.'" + _tally())
			c.position = _on(cloud_at.x, cloud_at.z) + Vector3(0, 0.9 + 0.08 * sin(t * 1.3), 0)
			for k in 3:
				(_parts["r%d" % k] as Node3D).visible = _rain > 0.0 or stage(site) >= 2
				(_parts["r%d" % k] as Node3D).position.y = -0.45 - fmod(t * 1.5 + k * 0.3, 0.5)


## Where the one who is `k`th in the queue stands (the hero is the fourth).
func _slot(k: int) -> Vector3:
	return Vector3(0, 0, 1.6 + LINE * maxi(k - maxi(gone, 0), 0))


func _queue(delta: float) -> void:
	var mark: Node3D = _parts.mark
	for k in 3:
		var f: Node3D = _parts["q%d" % k]
		var left := stage(site) >= 2 or (gone > k)
		var to := _slot(k) if not left else Vector3(4.0 + 1.3 * k, 0, 3.0 + 0.4 * k)
		to.y = _on(to.x, to.z).y
		f.position = f.position.move_toward(to, delta * 2.2)
		f.rotation.y = 0.0 if not left else PI * 0.6
	mark.visible = gone >= 0 and gone < 3
	if gone < 0 or gone >= 3:
		return
	var mine := _slot(3)
	mark.position = _on(mine.x, mine.z) + Vector3(0, 0.03, 0)
	if not _near(Vector3.ZERO, 14.0):
		gone = -1  # wandered off: nobody remarks on it
		return
	if _near(mine, 0.9):
		_grace = 4.0
		_wait += delta
		if _wait >= TURN:
			_wait = 0.0
			gone += 1
			_say(["The mill owner spits on his hands and heaves. Nothing. 'It's the damp,' he says, and goes to stand somewhere else as if he had meant to.",
				"The Prior prays at the sword, then kicks the stone, then prays again, more briefly. He goes. The queue moves up: move up with it.",
				"The Sensei throws a smoke bomb. When it clears he is holding the hilt and the sword is where it was. He leaves with great dignity. You're up: take the sword."][gone - 1])
	else:
		_grace -= delta
		if _grace <= 0.0:
			gone = -1
			_wait = 0.0
			_say("You have stepped out of the queue. In this country that is the end of it. Everyone goes back to where they were, and so do you: the back.")


# ---------------------------------------------------------------- E

func use() -> void:
	var st := stage(site)
	match site:
		"hat":
			if stage("hat") == 0:
				_to(1)
				_say("A hatstand, alone on the moor, with one flat cap on it. Pinned inside: 'IF FOUND, he is the cold one, over west by the Twelve.' You take the cap. The wind takes an interest: a run it will stand, a sprint it will not.")
			elif stage("hat") == 1:
				_say("The hatstand has no other hats. It has an umbrella, but that is spoken for.")
			else:
				_say("The hatstand is empty and seems lighter for it. Somebody has hung a small 'THANK YOU' on a peg. Hatstands can't write. Best left.")
			_show()
		"bare":
			if stage("hat") == 0:
				_say("'Ah've been up here courtin' Mary Jane baht 'at,' says the man, shivering. 'Now Ah'll catch me death, and then t'worms'll have me, and then t'ducks'll have t'worms. There's a song. Ah'm in it.' A worm looks out, hopefully.")
			elif stage("hat") == 1:
				_to(2, "hat")
				_pay(250, "agility", 600)
				_say("He puts the cap on. He is no warmer at all. 'It were never about th'at,' he says, astonished. 'It's t'moor. It's just cold.' He pays you 250 garlic anyway, for the worm's face." + _tally("hat"))
			else:
				_say("'Still cold,' he says, happily, under his cap. 'But dressed.' The worm has gone back down to wait for a less careful man.")
			_show()
		"ducks":
			if st == 0:
				_to(1)
				_say("'ORDER!' A duck in a small wig bangs a pebble. 'The motion: that bread be thrown WHOLE and not torn. The house divides three and three. The stranger has the casting vote. Stand with the Ayes or with the Noes, and say so.'")
			elif st == 1:
				var aye := _near(SIDES[0], 1.5)
				if not aye and not _near(SIDES[1], 1.5):
					_say("'The stranger will stand with a side,' says the Speaker, 'or the stranger will leave the pond.' The Ayes are on the left. The Noes are on the right, looking at you.")
					return
				_to(2 if aye else 3)
				_pay(180, "cooking", 400)
				if aye:
					_say("'The Ayes have it! Bread shall be thrown WHOLE.' A whole loaf arrives at once from nowhere and takes the Speaker clean off his rock. The Ayes are very pleased. 180 garlic, from under a wing." + _tally())
				else:
					_say("'The Noes have it. Torn it stays.' The Ayes shout 'Shame!' in an ordinary duck's voice, which is how you learn what ducks have been shouting at people all this time. 180 garlic, from under a wing." + _tally())
			else:
				_say("'The house has risen,' says the Speaker. 'It sits again when there is bread. There is never not bread. We are a very hard-working parliament.'")
		"bush":
			if st == 0:
				_say("'I am a bush.' The bush has sandals. 'Bushes have sandals. Look it up.' There is a puff of smoke, and when it clears the bush is not here. It is over there, being a bush, quite hard.")
			elif st == 1:
				_say("'A different bush.' It is holding a sign that says BUSH. 'You can't prove otherwise.' Smoke again. It has gone the other way this time, in sandals, at speed, for a bush.")
			elif st == 2:
				_pay(220, "agility", 600)
				_say("'Fine.' The bush stands up. It is a ninja of the Strid school, on the last day of his exam: three days unseen. 'Three days. Then you.' He gives you 220 garlic to say nothing to the Sensei." + _tally())
			else:
				_say("'I am a rock,' says the ninja, sitting down, without much hope. He is resitting in the spring.")
				return
			_to(st + 1)
			(_parts.puff as Node3D).position = (_parts.bush as Node3D).position + Vector3(0, 0.8, 0)
			_puff = 1.2
			_place_bush()
		"queue":
			if st >= 2:
				_say("The sword leans on the stone where you were asked to leave it. A new sign says DO NOT PULL. There is, already, a queue to read the sign.")
			elif gone < 0:
				gone = 0
				_wait = 0.0
				_grace = 8.0
				_say("'Oi. There's a queue.' Three people are waiting to pull a sword from a stone, one pull each. The back of the queue is behind the Sensei: stand on the mark, and move up when it does.")
			elif gone < 3:
				_say("'One pull each, and wait your turn,' says everyone, without turning round.")
			else:
				_to(2)
				_pay(240, "blade", 600)
				_say("It comes out like a spoon out of jelly. The others come back to look. 'It's meant to be STUCK,' says the Prior. 'That's the whole point of it.' They pay you 240 garlic to put it back and say it wouldn't budge." + _tally())
				_show()
		"well":
			if st >= 3:
				_say("The well has a plank over it. 'GONE WISHING,' says the sign. From below, faintly, the sound of somebody counting.")
				return
			if int(Run.data.gold) < 5:
				_say("A wishing well. It costs 5 garlic a wish, and you have not got 5 garlic, which is itself the sort of thing people wish about.")
				return
			Run.data.gold = int(Run.data.gold) - 5
			_coin = 0.9
			if st == 0:
				_pay(6)
				_say("You drop 5 garlic in the wishing well and wish. A pause. 6 garlic come back up. 'No more wishes,' says the well. 'Ah've had enough. Take thi money.'")
			elif st == 1:
				_pay(7)
				_say("Five more. 7 come back, and a wet note: 'STOP IT.'")
			else:
				_pay(205, "sorcery", 500)
				_say("Five more. The well throws back 205 garlic, a left boot and a tin plate marked 'BEST WELL, 3rd PRIZE'. 'That's all anybody ever wished wi'. Ah'm shut.' A plank slides over." + _tally())
			_to(st + 1)
			_show()
		"snails":
			if racing:
				_say("'They're RUNNING,' says the steward, of three snails. 'No bets after the off.'")
			elif st == 0:
				_to(1)
				_say("Three snails on a board, a red line, and a steward with a flat cap and a stopwatch that has stopped. 'Derby day. Ten garlic on the nose, pays forty. Stand afore your snail and say when.'")
			else:
				var lane := -1
				for k in 3:
					if _near(Vector3(LANES[k] * 1.6, 0, 1.7), 0.7):
						lane = k
				if lane < 0:
					_say("'Stand afore a snail,' says the steward. 'One, two or three. They can tell when tha's dithering. It puts them off.'")
				elif int(Run.data.gold) < STAKE:
					_say("'Ten garlic,' says the steward, 'which tha hasn't got. The snails don't run for love.'")
				else:
					Run.data.gold = int(Run.data.gold) - STAKE
					_pick = lane
					_wait = 0.0
					racing = true
					_say("Ten garlic on number %d. 'And they're OFF,' cries the steward. Nothing appears to happen. Then, if you watch one fixed point, something does." % (lane + 1))
		"tanuki":
			if st == 0:
				_to(1)
				_n = 0
				_say("A stone badger in a straw hat, with a flask, on a plinth. It is a statue. You are quite sure of that, and you go on being sure of it as you walk away.")
			elif st == 1:
				_say("The stone badger says nothing. Stone. You knock on it to be certain. It is a little warm, but then so is the day.")
			elif st == 2:
				_to(3)
				_pay(230, "guard", 500)
				_say("You take the purse. 230 garlic, and it is yours all right: there's the hole. The badger's stone face does not change. When you look back, its hat is at a different angle." + _tally())
				_show()
			else:
				_say("The stone badger is back on its plinth. You count your pockets, to be safe, and then feel bad about it.")
		"choir":
			if st >= 2:
				_say("The frogs are doing the long hymn, the one with the bit everybody hums. The toad nods you in on the bellows without looking round.")
			else:
				if st == 0:
					_to(1)
					_say("'We've lost our bellows boy,' says a toad with a baton. 'Heron. Don't ask.' Four frogs sit behind four flat stones. 'Watch them sing, then tread the stones in that order. Four notes. It isn't Evensong.'")
				_n = 0
				show_i = 0
				_show_t = 0.0
		"flame":
			if st >= 2:
				_say("'Forty years and a bit,' says Brother Tallow, shielding the candle with his hat. 'Tha's down for Thursdays.'")
			elif keeping:
				_say("There is nobody here to talk to but a candle, and it is busy.")
			else:
				keeping = true
				_wait = 0.0
				_grace = 4.0
				(_parts.fire as Node3D).visible = true
				(_parts.monk as Node3D).visible = false
				_say("'Forty years I've kept this lit,' says Brother Tallow, hopping. 'And forty years I've needed the privy. Stand between it and the wind: the flag shows thee the wind. Back in a minute.' He has gone before you can answer.")
		"door":
			if st == 0:
				_to(1)
				_say("A door in a frame, in a field, with nothing either side of it. You knock. 'Who's there?' says the door.")
			elif st == 1:
				_to(2)
				_say("'Me.' 'Me who?' says the door, and waits. Then: 'No. That's not how it goes. I've stood here forty years for somebody who knew one.' It sighs like a hinge, and opens anyway.")
				_show()
			elif st == 2:
				_say("The door is open. 'Well go ON,' it says. 'Through. Not round. THROUGH.'")
			else:
				_say("'Mind how you go,' says the door, warmly, to someone who is going nowhere it leads.")
		"cloud":
			if st == 0:
				_to(1)
				_say("'That's Doris,' says the shepherd. Doris is a small cloud, grazing. 'Came down for the grass and won't go back up. Get her in the fold: she moves off from folk, so walk round behind her. And don't run at her. She rains.'")
			elif st == 1:
				_say("'Round behind her,' says the shepherd, not helping, 'and steady. She's a cloud, not a ball.'")
			else:
				_say("Doris drizzles peacefully in her fold. 'Best one I've had,' says the shepherd. 'The last were a fog. Tha couldn't tell if it were in or out.'")
		"finger":
			if st == 0:
				_to(1)
				_say("A fingerpost in a field, nowhere near a road, going round and round. Cut in the post: 'WIND GOT IN. STOP ME WHEN I'M RIGHT. The Parish.' Its one arm says SALTCOTE.")
			elif st == 1:
				var off := absf(angle_difference((_parts.head as Node3D).rotation.y, _true()))
				if off <= NEAR_ENOUGH:
					_to(2)
					_pay(180, "archery", 500)
					_say("You stop it dead on Saltcote. From inside the post, a small sigh. Chalked underneath in another hand: 'NOW DO THE ONE AT HAWTON.' There is not one at Hawton. There is now a worry." + _tally())
					_show()
				elif off > 2.4:
					_say("You stop it pointing exactly away from Saltcote. The post holds still for a moment, to see whether you will let that stand, and then goes round again, disappointed.")
				else:
					_say("You stop it pointing at a field. 'SALTCOTE,' it says, of the field. A sheep looks up, in case. The post goes round again.")
			else:
				_say("The fingerpost points at Saltcote and does not move. It is the only one in the county that is right, and you can feel it knowing.")
