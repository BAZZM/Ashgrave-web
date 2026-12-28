extends Node3D
## Wayside oddities: strange things met in the wild land between the towns of Brimstone Rocks, Malhollow, Howarth Edge
## and the Three Nabs (docs/WAYSIDE.md). Each is a small set drawn into its chunk, a figure or a moving thing or two, and
## a short run of talk at E that ends in a reward; two of them (the postman and the letterbox) are one errand across two
## areas. Nothing here is a quest: the save's `way` holds each one's stage and the list of those done.
##
## This script is in the land add-on (desktop tier only, docs/PERF_BUDGET.md): the phone tier never fetches it and has
## no oddities. The four areas' builders call `chunk()` for their own land when `Quality.land()` says the pack is here;
## one node of this script stands at each site, in its chunk, and goes with it.

const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/overworld_toff.gd")

## id -> [where, the area whose builder draws it, the name shown over it, how near E works]
const SITES := {
	"sauna": [Vector2(592, 34), "brim", "A steaming pool", 3.4],
	"kettle": [Vector2(496, -52), "brim", "A kettle on a steam vent", 3.0],
	"dojo": [Vector2(500, -172), "cove", "The flock at practice", 4.5],
	"box": [Vector2(470, -200), "cove", "A letterbox in the rock", 2.6],
	"desk": [Vector2(412, 292), "edge", "A desk on the moor", 2.8],
	"post": [Vector2(372, 304), "edge", "A postman, going round", 4.6],
	"snorkel": [Vector2(584, 293.5), "nab", "Something in the bog", 3.2],
	"tea": [Vector2(552, 262), "nab", "A tea table", 3.6],
	"cheese": [Vector2(589, 239), "nab", "A cheese on the brink", 3.0],
	"stones": [Vector2(566, 52), "brim", "A man and nine stones", 3.4],
	"hop": [Vector2(486, -188), "cove", "Squares on the limestone", 3.0],
	"crow": [Vector2(436, 304), "edge", "A scarecrow with a crow", 3.0],
}
## The oddities that count toward the tally (the letterbox is the postman's errand, not one of its own).
const COUNTED := ["sauna", "kettle", "dojo", "desk", "post", "snorkel", "tea", "cheese", "stones", "hop", "crow"]
const LIME := Color("#D8D6C6")
const WOOD := Color("#6B4A32")
const WATER := Color("#A9DCCB")
const PEAT := Color("#2E2A26")
const AWAY := 35.0  # how far the hero must go for a watched kettle to boil

const NOVEL := [
	"A writing desk, out on the moor, with no chair. A quill is writing by itself. 'CHAPTER ONE. It was a dark and stormy moor. It generally is.'",
	"The quill has got on. 'Reader, I did not marry him. I pushed him in the tarn and felt a good deal better.'",
	"'He was dark, brooding and terrible with money, which she took for depth.' The quill crosses out 'depth' and writes 'damp'.",
	"'The ghost at the window wanted letting in. So did the cat. Only one of them was ever going to get its way.'",
]

## The crow's three riddles; the answer is the stone the hero stands by (boot, bell, bottle, in that order round it).
const RIDDLES := [
	["'I have a tongue but never speak, a sole but never pray.'", 0],
	["'I have a tongue, I am hung for it, and the whole town comes when I shout.'", 1],
	["'A neck, no head. A mouth, no teeth. I have put more men on their backs than any ninja.'", 2],
]
const ANSWERS := [Vector3(-1.8, 0, 1.3), Vector3(0, 0, 2.0), Vector3(1.8, 0, 1.3)]
const HOPS := [Vector3(-2.4, 0, 1.6), Vector3(-1.2, 0, 2.3), Vector3(0, 0, 1.6), Vector3(1.2, 0, 2.3), Vector3(2.4, 0, 1.6)]
const HOLD := 8.0        # seconds to stand still for the ninth stone
const ROLL := 8.6        # the cheese's pace downhill, metres a second: a run (9.5) gains on it slowly, a dash closes it
const ROLL_FOR := 18.0

var site := ""
var _hold := 0.0
var _held := Vector3.ZERO
var _fall := 0.0
var _next := -1
var _nag := 0.0
var rolling := false
var cheese_at := Vector3.ZERO
var _roll_t := 0.0
var ow: Node3D
var t := 0.0
var _figs: Array = []
var _parts: Dictionary = {}
var _dunk := 0.0


## Draws the sites of one area that lie in this chunk and stands a node at each.
static func chunk(ow_: Node3D, chunk_: Dictionary, rect: Rect2, area: String) -> void:
	var o := Toff._new()
	var any := false
	for id: String in SITES:
		var s: Array = SITES[id]
		var at: Vector2 = s[0]
		if s[1] != area or not rect.has_point(at):
			continue
		any = true
		var n: Node3D = new()
		n.set("site", id)
		n.set("ow", ow_)
		n.position = Toff._at(at.x, at.y)
		chunk_.root.add_child(n)
		n.call("_set", chunk_, o)
		chunk_.ents.append({"id": "way_" + id, "type": "spot", "pos": n.position, "label": s[2], "height": 2.6, "node": n, "use": Callable(n, "use")})
	if any:
		Toff._commit(chunk_, o, Kit.baked_mat(), true)


# ---------------------------------------------------------------- the save

static func way() -> Dictionary:
	if not (Run.data.get("way") is Dictionary):
		Run.data["way"] = {}
	return Run.data["way"]


static func stage(id: String) -> int:
	return int(way().get(id, 0))


func _to(n: int, id := "") -> void:
	way()[site if id == "" else id] = n
	Run.save()


var _fin := false
func _done() -> void:
	_fin = true


## Marks this oddity done and says how many are; the last one pays for the lot. After its own words, so it reads last.
func _tally() -> String:
	var w := way()
	if not (w.get("done") is Array):
		w["done"] = []
	var done: Array = w.done
	if done.has(site):
		return ""
	done.append(site)
	Run.save()
	var n := 0
	for id: String in COUNTED:
		n += int(done.has(id))
	if n < COUNTED.size() or int(w.get("paid", 0)) >= COUNTED.size():
		return "  (Wayside oddities: %d of %d.)" % [n, COUNTED.size()]
	w["paid"] = COUNTED.size()
	Run.data.gold = int(Run.data.gold) + 800
	Run.train("agility", 800)
	Run.save()
	return "  (Wayside oddities: all %d. A purse of 800 garlic turns up in your boot. Best not to ask.)" % COUNTED.size()


func _pay(gold: int, skill := "", xp := 0) -> void:
	Run.data.gold = int(Run.data.gold) + gold
	if skill != "":
		Run.train(skill, xp)


func _hero() -> Vector3:
	return ow.hero_pos if ow != null else Vector3.ZERO


# ---------------------------------------------------------------- drawing

func _bx(at: Vector3, size: Vector3, col: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = Kit.mat("way_" + col.to_html(false), col, 0.9, glow)
	m.position = at + Vector3.UP * size.y * 0.5
	add_child(m)
	return m


func _fig(who: String, at: Vector3, yaw: float) -> Node3D:
	var looks: Dictionary = ow.places.NPC_LOOKS
	var f: Node3D = FighterVisual.add_foe(self, "npc_" + who, ow.places.Look.npc(looks.get(who, looks.values()[0]), who))
	f.position = at
	f.rotation.y = yaw
	_figs.append(f)
	return f


func _sign(at: Vector3, words: String, yaw := 0.0) -> void:
	_bx(at, Vector3(0.1, 1.2, 0.1), WOOD)
	var board := _bx(at + Vector3.UP * 1.0, Vector3(1.5, 0.46, 0.06), Toff.PAPER)
	board.rotation.y = yaw
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	l.font_size = 30
	l.pixel_size = 0.0058
	l.outline_size = 0
	l.modulate = Toff.INK
	l.shaded = false
	l.double_sided = false
	l.position = Vector3(0.0, 0.0, 0.034)
	board.add_child(l)


## The set, in the chunk's own batch (`o`, boxes on the ground at the node's place), and what moves, as children.
func _set(chunk_: Dictionary, o: Array) -> void:
	var g := position
	match site:
		"sauna":
			Toff._box(o, g + Vector3(0, 0.03, 0), Vector3(5.6, 0.08, 4.4), WATER)
			for k in 18:
				var a := TAU * k / 18.0
				Toff._box(o, g + Vector3(cos(a) * 3.1, -0.12, sin(a) * 2.5), Vector3(0.95 + 0.2 * (k % 3), 0.3 + 0.1 * (k % 2), 0.6), Toff.GRIT.lerp(Toff.BRASS, 0.3 + 0.25 * (k % 2)), -a + PI * 0.5)
			Toff._box(o, g + Vector3(2.6, 0.2, 2.2), Vector3(0.7, 0.07, 0.44), Toff.PAPER, 0.4)  # a folded robe on the rim
			Toff._box(o, g + Vector3(2.6, 0.28, 2.2), Vector3(0.07, 0.05, 1.2), Toff.INK, 1.1)  # and his sword on it
			Toff._box(o, g + Vector3(3.05, 0.28, 2.0), Vector3(0.09, 0.07, 0.3), Toff.RED, 1.1)
			for q: Vector3 in [Vector3(-2.2, 0, 2.6), Vector3(-1.8, 0, 2.75)]:  # his sandals, side by side
				Toff._box(o, g + q, Vector3(0.14, 0.05, 0.3), WOOD)
			chunk_.obstacles.append(Vector3(g.x, g.z, 2.2))
			_sign(Vector3(-3.6, 0, 2.0), "OCCUPIED", 0.5)
			var bather := _fig("tup", Vector3(0.2, -0.95, -0.2), 0.0)
			_parts["towel"] = _bx(Vector3(0.2, 0.86, -0.2), Vector3(0.34, 0.09, 0.3), Toff.PAPER)
			for k in 3:
				_parts["steam%d" % k] = _bx(Vector3(-1.6 + 1.5 * k, 0.4, 0.8 - 0.7 * k), Vector3(0.16, 0.34, 0.16), Color("#F2F0E8"), 0.4)
			_parts["bather"] = bather
		"kettle":
			for k in 7:
				var a := TAU * k / 7.0
				Toff._box(o, g + Vector3(cos(a) * 0.75, -0.1, sin(a) * 0.75), Vector3(0.8, 0.5 + 0.12 * (k % 3), 0.7), Toff.GRIT.lerp(Toff.BRASS, 0.3), a)
			Toff._box(o, g + Vector3(0, 0.3, 0), Vector3(0.5, 0.2, 0.5), Toff.INK.lightened(0.12))
			Toff._box(o, g + Vector3(0, 0.5, 0), Vector3(0.46, 0.36, 0.46), Toff.INK.lightened(0.05))
			Toff._box(o, g + Vector3(0.3, 0.62, 0), Vector3(0.26, 0.08, 0.08), Toff.INK.lightened(0.05))
			Toff._box(o, g + Vector3(0, 0.86, 0), Vector3(0.3, 0.05, 0.06), Toff.BRASS)
			Toff._box(o, g + Vector3(-1.5, 0.0, 0.7), Vector3(0.5, 0.34, 0.5), WOOD)  # his stool, with forty years of cups
			for k in 4:
				Toff._box(o, g + Vector3(-1.5 + 0.22 * (k % 2), 0.34 + 0.12 * (k / 2), 1.3), Vector3(0.14, 0.12, 0.14), Toff.PAPER)
			chunk_.obstacles.append(Vector3(g.x, g.z, 1.0))
			_fig("prior", Vector3(-1.3, 0, -0.5), 1.2)
			_parts["steam"] = _bx(Vector3(0.5, 0.9, 0), Vector3(0.22, 0.5, 0.22), Color("#F2F0E8"), 0.4)
		"dojo":
			var cove: GDScript = load("res://scripts/overworld_cove.gd")
			var n := 0
			for row in 2:
				for k in 3 - row:
					cove._sheep(chunk_, o, g + Vector3(-1.6 - 1.7 * row, 0, -1.7 + 1.7 * k + 0.85 * row), 0.0, n)
					n += 1
			Toff._box(o, g + Vector3(1.8, -0.1, 0), Vector3(1.5, 0.5, 1.3), Toff.GRIT, 0.2)
			for s: float in [-1.0, 1.0]:  # a red gate of two sticks behind the master
				Toff._box(o, g + Vector3(3.0, -0.1, 1.5 * s), Vector3(0.14, 2.4, 0.14), Toff.RED)
			Toff._box(o, g + Vector3(3.0, 2.2, 0), Vector3(0.16, 0.14, 3.6), Toff.RED)
			chunk_.obstacles.append(Vector3(g.x + 1.8, g.z, 1.1))
			var ram := Node3D.new()
			ram.position = Vector3(1.8, 0.4, 0)
			add_child(ram)
			_parts["ram"] = ram
			for b: Array in [[Vector3(0, 0.28, 0), Vector3(1.0, 0.6, 0.66), LIME.lightened(0.3)], [Vector3(-0.62, 0.52, 0), Vector3(0.36, 0.34, 0.3), Toff.INK.lightened(0.1)],
					[Vector3(-0.6, 0.8, 0), Vector3(0.38, 0.08, 0.34), Toff.RED], [Vector3(-0.5, 0.74, 0.22), Vector3(0.2, 0.2, 0.12), Toff.BRASS],
					[Vector3(-0.5, 0.74, -0.22), Vector3(0.2, 0.2, 0.12), Toff.BRASS], [Vector3(-0.36, 0.84, -0.3), Vector3(0.05, 0.05, 0.5), Toff.RED]]:
				var m := _bx(b[0], b[1], b[2])
				remove_child(m)
				ram.add_child(m)
			for q: Vector3 in [Vector3(0.3, 0, 0.2), Vector3(0.3, 0, -0.2), Vector3(-0.3, 0, 0.2), Vector3(-0.3, 0, -0.2)]:
				var leg := _bx(q, Vector3(0.1, 0.3, 0.1), Toff.INK.lightened(0.1))
				remove_child(leg)
				ram.add_child(leg)
		"box":
			for k in 5:
				Toff._box(o, g + Vector3(-1.6 + 0.8 * k, -0.12, 0.9 - 0.5 * (k % 2)), Vector3(0.74, 0.2, 1.1), LIME.darkened(0.05 * (k % 3)), 0.1 * k)
			Toff._box(o, g + Vector3(0, -0.1, 0), Vector3(0.56, 1.5, 0.56), Toff.RED)
			Toff._box(o, g + Vector3(0, 1.4, 0), Vector3(0.66, 0.14, 0.66), Toff.INK)
			Toff._box(o, g + Vector3(0, 1.0, 0.285), Vector3(0.34, 0.07, 0.02), Toff.INK)
			Toff._box(o, g + Vector3(0, 0.62, 0.285), Vector3(0.3, 0.24, 0.02), Toff.PAPER)
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.5))
			_parts["hand"] = _bx(Vector3(0, 0.97, 0.2), Vector3(0.12, 0.05, 0.3), Toff.PAPER)
		"desk":
			Toff._box(o, g + Vector3(0, 0.74, 0), Vector3(1.5, 0.08, 0.8), WOOD)
			for q: Vector3 in [Vector3(0.66, 0, 0.32), Vector3(0.66, 0, -0.32), Vector3(-0.66, 0, 0.32), Vector3(-0.66, 0, -0.32)]:
				Toff._box(o, g + q, Vector3(0.09, 0.74, 0.09), WOOD.darkened(0.15))
			Toff._box(o, g + Vector3(0.1, 0.82, 0.05), Vector3(0.5, 0.02, 0.36), Toff.PAPER, 0.15)
			Toff._box(o, g + Vector3(-0.5, 0.82, -0.1), Vector3(0.34, 0.16, 0.3), Toff.PAPER, -0.2)  # the pages so far
			Toff._box(o, g + Vector3(0.55, 0.82, -0.22), Vector3(0.14, 0.12, 0.14), Toff.INK)
			Toff._box(o, g + Vector3(-0.62, 0.82, 0.26), Vector3(0.1, 0.3, 0.1), Toff.BRASS)  # a candle that the wind leaves alone
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.8))
			_parts["flame"] = _bx(Vector3(-0.62, 1.12, 0.26), Vector3(0.07, 0.12, 0.07), Color("#FFC56B"), 2.0)
			var quill := _bx(Vector3(0.1, 0.84, 0.05), Vector3(0.03, 0.5, 0.09), Toff.PAPER, 0.2)
			quill.rotation.z = -0.5
			_parts["quill"] = quill
		"post":
			Toff._box(o, g + Vector3(0, -0.1, 0), Vector3(0.8, 1.7, 0.6), Toff.GRIT, 0.3)
			for k in 16:
				var a := TAU * k / 16.0
				Toff._box(o, Toff._at(g.x + cos(a) * 3.0, g.z + sin(a) * 3.0) - Vector3.UP * 0.03, Vector3(1.25, 0.07, 0.5), PEAT, -a + PI * 0.5)
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.6))
			_parts["man"] = _fig("wesley", Vector3(3.0, 0, 0), 0.0)
			_parts["bag"] = _bx(Vector3.ZERO, Vector3(0.36, 0.3, 0.16), Toff.RED)
		"snorkel":
			Toff._box(o, g + Vector3(2.2, 0, 1.6), Vector3(0.5, 0.4, 0.5), WOOD)
			Toff._box(o, g + Vector3(2.2, 0.4, 1.6), Vector3(0.46, 0.1, 0.4), Toff.RED)
			Toff._box(o, g + Vector3(2.2, 0.5, 1.6), Vector3(0.46, 0.06, 0.4), Toff.PAPER)
			_sign(Vector3(3.2, 0, 0.6), "BOG SNORKELLING", -0.6)
			_parts["man"] = _fig("kyle", Vector3(0, -2.4, -1.2), 0.2)
			_parts["reed"] = _bx(Vector3(0.1, -0.1, -1.2), Vector3(0.06, 0.7, 0.06), Toff.BRASS)
		"tea":
			Toff._box(o, g + Vector3(0, 0, 0), Vector3(0.9, 0.74, 1.3), Toff.PAPER)
			Toff._box(o, g + Vector3(0, 0.74, 0), Vector3(1.0, 0.03, 1.4), Toff.RED)
			for k in 3:
				Toff._box(o, g + Vector3(0, 0.82 + 0.2 * k, 0), Vector3(0.46 - 0.1 * k, 0.03, 0.46 - 0.1 * k), Toff.BRASS)
				Toff._box(o, g + Vector3(0.06, 0.85 + 0.2 * k, 0.04), Vector3(0.14, 0.1, 0.14), [Toff.PAPER, Color("#C98A8A"), WOOD][k])
			Toff._box(o, g + Vector3(0, 0.77, 0), Vector3(0.04, 0.6, 0.04), Toff.BRASS)
			Toff._box(o, g + Vector3(0, 0.77, 0.45), Vector3(0.2, 0.18, 0.2), Toff.INDIGO)
			Toff._box(o, g + Vector3(0, 0.77, -0.45), Vector3(0.12, 0.1, 0.12), Toff.PAPER)
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.9))
			_fig("agnes", Vector3(-1.2, 0, 0), PI * 0.5)
			_fig("nell", Vector3(1.2, 0, 0), -PI * 0.5)
		"cheese":
			Toff._box(o, g + Vector3(0, 0, 0), Vector3(0.9, 0.7, 0.9), WOOD)
			Toff._box(o, g + Vector3(0, 0.7, 0), Vector3(1.1, 0.06, 1.1), Toff.PAPER)
			for s2: float in [-1.0, 1.0]:  # the start: two flags
				Toff._box(o, g + Vector3(1.6 * s2, 0, -1.2), Vector3(0.08, 2.0, 0.08), Toff.INK.lightened(0.15))
				Toff._box(o, g + Vector3(1.6 * s2, 1.6, -0.95), Vector3(0.04, 0.34, 0.5), Toff.RED)
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.7))
			_fig("shep", Vector3(1.3, 0, 0.6), -0.9)
			var wheel := Node3D.new()
			add_child(wheel)
			_parts["cheese"] = wheel
			for b: Array in [[Vector3(0, -0.11, 0), Vector3(0.62, 0.22, 0.62), Color("#E9C24E")], [Vector3(0, -0.04, 0), Vector3(0.66, 0.08, 0.66), Toff.RED],
					[Vector3(0, -0.11, 0), Vector3(0.44, 0.24, 0.84), Color("#E9C24E")], [Vector3(0, -0.11, 0), Vector3(0.84, 0.24, 0.44), Color("#E9C24E")]]:
				var m := _bx(b[0], b[1], b[2])
				remove_child(m)
				wheel.add_child(m)
			_cheese_home()
		"stones":
			for k in 8:
				Toff._box(o, g + Vector3(0.05 * sin(k * 2.1), 0.26 * k - 0.05, 0.05 * cos(k * 1.7)), Vector3(0.95 - 0.08 * k, 0.26, 0.8 - 0.07 * k), Toff.GRIT.lerp(Toff.BRASS, 0.12 * (k % 3)), 0.7 * k)
			for k in 6:  # twelve years of the ones that fell
				var a := 1.1 * k + 0.4
				Toff._box(o, g + Vector3(cos(a) * (1.6 + 0.3 * (k % 2)), -0.06, sin(a) * (1.6 + 0.3 * (k % 2))), Vector3(0.5, 0.2, 0.4), Toff.GRIT.darkened(0.1), a)
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.8))
			_fig("titus", Vector3(-1.2, 0, 0.3), PI * 0.5)
			_parts["ninth"] = _bx(Vector3(-0.5, 2.3, 0.2), Vector3(0.34, 0.2, 0.3), Toff.GRIT.lightened(0.15))
		"hop":
			for k in HOPS.size():
				var h: Vector3 = HOPS[k]
				Toff._box(o, Toff._at(g.x + h.x, g.z + h.z) - Vector3.UP * 0.04, Vector3(1.05, 0.1, 1.05), LIME.darkened(0.04 * (k % 2)), 0.12 * k)
				var num := Label3D.new()
				num.text = str(k + 1)
				num.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
				num.font_size = 96
				num.pixel_size = 0.0058
				num.outline_size = 0
				num.modulate = Toff.RED
				num.shaded = false
				num.rotation.x = -PI * 0.5
				num.position = h + Vector3(0, Land.walk_height(g.x + h.x, g.z + h.z) - g.y + 0.08, 0)
				add_child(num)
			Toff._box(o, g + Vector3(0, -0.1, -0.6), Vector3(3.4, 0.9, 0.5), LIME.darkened(0.12))  # the wall he sits on
			chunk_.obstacles.append(Vector3(g.x, g.z - 0.6, 0.6))
			chunk_.obstacles.append(Vector3(g.x - 1.3, g.z - 0.6, 0.6))
			chunk_.obstacles.append(Vector3(g.x + 1.3, g.z - 0.6, 0.6))
			_fig("nipper", Vector3(0, 0.34, -0.6), 0.0)
			_parts["glow"] = _bx(Vector3.ZERO, Vector3(0.9, 0.03, 0.9), Color("#FFC56B"), 1.6)
		"crow":
			Toff._box(o, g + Vector3(0, -0.1, 0), Vector3(0.12, 2.5, 0.12), WOOD)
			Toff._box(o, g + Vector3(0, 1.65, 0), Vector3(2.0, 0.1, 0.1), WOOD)
			Toff._box(o, g + Vector3(0, 0.75, 0), Vector3(0.7, 1.05, 0.36), Toff.INDIGO)  # a parson's coat
			Toff._box(o, g + Vector3(-0.7, 1.4, 0), Vector3(0.6, 0.3, 0.3), Toff.INDIGO)
			Toff._box(o, g + Vector3(0.7, 1.4, 0), Vector3(0.6, 0.3, 0.3), Toff.INDIGO)
			Toff._box(o, g + Vector3(0, 1.8, 0.19), Vector3(0.2, 0.12, 0.02), Toff.PAPER)  # and his bands
			Toff._box(o, g + Vector3(0, 1.9, 0), Vector3(0.44, 0.46, 0.4), Color("#C9B98A"))
			Toff._box(o, g + Vector3(0, 2.34, 0), Vector3(0.9, 0.05, 0.9), Toff.INK)
			Toff._box(o, g + Vector3(0, 2.38, 0), Vector3(0.5, 0.22, 0.5), Toff.INK)
			for k in 3:
				var at: Vector3 = Toff._at(g.x + ANSWERS[k].x, g.z + ANSWERS[k].z)
				Toff._box(o, at - Vector3.UP * 0.1, Vector3(0.8, 0.5, 0.7), Toff.GRIT, 0.4 * k)
			var b0: Vector3 = Toff._at(g.x + ANSWERS[0].x, g.z + ANSWERS[0].z) + Vector3.UP * 0.4
			Toff._box(o, b0, Vector3(0.2, 0.34, 0.22), WOOD.darkened(0.2))
			Toff._box(o, b0 + Vector3(0, 0, 0.16), Vector3(0.2, 0.14, 0.2), WOOD.darkened(0.2))
			var b1: Vector3 = Toff._at(g.x + ANSWERS[1].x, g.z + ANSWERS[1].z) + Vector3.UP * 0.4
			Toff._box(o, b1, Vector3(0.34, 0.26, 0.34), Toff.BRASS)
			Toff._box(o, b1 + Vector3.UP * 0.26, Vector3(0.2, 0.14, 0.2), Toff.BRASS)
			var b2: Vector3 = Toff._at(g.x + ANSWERS[2].x, g.z + ANSWERS[2].z) + Vector3.UP * 0.4
			Toff._box(o, b2, Vector3(0.2, 0.3, 0.2), Color("#3E7A5C"))
			Toff._box(o, b2 + Vector3.UP * 0.3, Vector3(0.08, 0.16, 0.08), Color("#3E7A5C"))
			chunk_.obstacles.append(Vector3(g.x, g.z, 0.5))
			var bird := Node3D.new()
			bird.position = Vector3(0.7, 1.72, 0)
			add_child(bird)
			_parts["bird"] = bird
			for b: Array in [[Vector3(0, 0, 0), Vector3(0.2, 0.2, 0.34), Toff.INK], [Vector3(0, 0.16, 0.14), Vector3(0.15, 0.15, 0.16), Toff.INK],
					[Vector3(0, 0.2, 0.26), Vector3(0.05, 0.05, 0.12), Toff.BRASS], [Vector3(0, 0.04, -0.22), Vector3(0.14, 0.04, 0.2), Toff.INK]]:
				var m2 := _bx(b[0], b[1], b[2])
				remove_child(m2)
				bird.add_child(m2)


func _cheese_home() -> void:
	rolling = false
	cheese_at = position + Vector3(0, 1.0, 0)
	(_parts.cheese as Node3D).position = Vector3(0, 1.0, 0)
	(_parts.cheese as Node3D).rotation = Vector3.ZERO


func _near(local: Vector3, reach: float) -> bool:
	return Vector2(_hero().x - position.x - local.x, _hero().z - position.z - local.z).length() < reach


func _process(delta: float) -> void:
	t += delta
	match site:
		"cheese":
			if not rolling:
				if _roll_t > 0.0:
					_roll_t -= delta
					if _roll_t <= 0.0:
						_cheese_home()
				return
			_roll_t += delta
			var e := 0.6
			var slope := Vector2(Land.height(cheese_at.x - e, cheese_at.z) - Land.height(cheese_at.x + e, cheese_at.z),
				Land.height(cheese_at.x, cheese_at.z - e) - Land.height(cheese_at.x, cheese_at.z + e))
			var dir := slope.normalized() if slope.length() > 0.02 else Vector2(0, 1)
			cheese_at.x += dir.x * ROLL * delta
			cheese_at.z += dir.y * ROLL * delta
			cheese_at.y = Land.height(cheese_at.x, cheese_at.z) + 0.42 + 0.25 * absf(sin(_roll_t * 6.0))
			var w: Node3D = _parts.cheese
			w.global_position = cheese_at
			w.rotation = Vector3(PI * 0.5, atan2(dir.x, dir.y) + PI * 0.5, _roll_t * 9.0)
			if Vector2(_hero().x - cheese_at.x, _hero().z - cheese_at.z).length() < 1.7:
				rolling = false
				_roll_t = 3.0
				if stage(site) < 2:
					_pay(300, "agility", 400)
					_to(2)
					_fin = true
					Run.captions.append("You land on the cheese. It is a draw. 'Caught! Nobody's caught it since my grandad, and he had a net.' The marshal gives you the purse, and a look at the cheese." + _tally())
					_fin = false
				else:
					_pay(40)
					Run.captions.append("Caught again. 'Tha'll wear it out,' says the marshal, and pays you forty garlic to stop.")
				Run.save()
			elif _roll_t > ROLL_FOR or slope.length() < 0.02 and _roll_t > 2.0:
				rolling = false
				_roll_t = 3.0
				Run.captions.append("The cheese reaches the bottom, crosses the bog and keeps going. 'It'll be back,' says the marshal. 'It always comes back.'")
		"stones":
			var top: Node3D = _parts.ninth
			if _fall > 0.0:
				_fall -= delta
				top.position = top.position.move_toward(Vector3(1.4, 0.1, 1.0), delta * 4.0)
			elif _hold > 0.0:
				_hold -= delta
				var f := 1.0 - _hold / HOLD
				top.position = Vector3(-0.5, 2.3, 0.2).lerp(Vector3(0.0, 2.13, 0.0), f) + Vector3(0.03 * sin(t * 9.0), 0.0, 0.03 * cos(t * 7.0)) * (1.0 - f)
				if _hero().distance_to(_held) > 0.5:
					_hold = 0.0
					_fall = 3.0
					Run.captions.append("You shift your weight. Nine stones become a path. 'Twelve years,' says Brother Plumb, gently. 'Again.'")
				elif _hold <= 0.0:
					_pay(200, "guard", 500)
					_to(2)
					Run.captions.append("The ninth stone sits. Nothing moves, least of all you. 'There,' breathes Brother Plumb. 'Now I can start the tenth.'" + _tally())
			else:
				top.position = Vector3(0.0, 2.13, 0.0) if stage(site) >= 2 else Vector3(-0.5, 1.35, 0.2)
		"hop":
			var glow: Node3D = _parts.glow
			glow.visible = _next >= 0 and _next < HOPS.size()
			_nag = maxf(_nag - delta, 0.0)
			if not glow.visible:
				return
			var hp: Vector3 = HOPS[_next]
			glow.position = hp + Vector3(0, Land.walk_height(position.x + hp.x, position.z + hp.z) - position.y + 0.09 + 0.02 * sin(t * 5.0), 0)
			if _near(hp, 0.75):
				_next += 1
				if _next == HOPS.size():
					_next = -1
					if stage(site) < 2:
						_pay(150, "agility", 400)
						_to(2)
						Run.captions.append("Five. The lad gives you a slow clap you can see the wall through. 'Not bad, for somebody alive.'" + _tally())
					else:
						Run.captions.append("Five again. 'Show-off,' says the lad, fondly.")
				return
			for k in range(_next + 1, HOPS.size()):
				if _near(HOPS[k], 0.6) and _nag <= 0.0:
					_next = 0
					_nag = 2.0
					Run.captions.append("'CRACK! Wrong square. Back to one,' sings the lad on the wall.")
		"crow":
			(_parts.bird as Node3D).rotation.y = 0.5 * sin(t * 0.8)
			(_parts.bird as Node3D).position.y = 1.72 + 0.03 * absf(sin(t * 4.0))
	match site:
		"sauna":
			_dunk = maxf(_dunk - delta, 0.0)
			var deep := -1.75 if _dunk > 0.0 else -0.95
			var b: Node3D = _parts.bather
			b.position.y = move_toward(b.position.y, deep, delta * 1.6)
			(_parts.towel as Node3D).position.y = maxf(b.position.y + 1.83, 0.1)
			for k in 3:
				var puff: Node3D = _parts["steam%d" % k]
				var f := fmod(t * 0.35 + 0.33 * k, 1.0)
				puff.position.y = 0.3 + 1.8 * f
				puff.scale = Vector3.ONE * (0.5 + f)
				puff.rotation.y = t + k
		"kettle":
			if stage(site) == 1 and Vector2(_hero().x - position.x, _hero().z - position.z).length() > AWAY:
				_to(2)
			var s: Node3D = _parts.steam
			s.visible = stage(site) >= 2
			s.position.y = 1.1 + 0.12 * sin(t * 3.0)
			s.rotation.y = t
		"dojo":
			(_parts.ram as Node3D).rotation.z = 0.28 * maxf(sin(t * 0.9), 0.0)
		"box":
			var h: Node3D = _parts.hand
			h.position.z = move_toward(h.position.z, 0.5 if _dunk > 0.0 else 0.2, delta)
			_dunk = maxf(_dunk - delta, 0.0)
		"desk":
			var q: Node3D = _parts.quill
			q.position.x = 0.1 + 0.2 * sin(t * 2.3)
			q.position.y = 1.08 + 0.03 * sin(t * 9.0)
			(_parts.flame as Node3D).scale.y = 1.0 + 0.2 * sin(t * 7.0)
		"post":
			var m: Node3D = _parts.man
			if stage(site) < 3:
				var a := t * 0.55
				m.position = Vector3(cos(a) * 3.0, 0, sin(a) * 3.0)
				m.position.y = Land.walk_height(position.x + m.position.x, position.z + m.position.z) - position.y
				m.rotation.y = -a + PI
				m.call("set_walk", 1.0)
			else:
				m.position = Vector3(1.1, 0, 0.9)
				m.rotation.y = 0.9
				m.call("set_walk", 0.0)
			(_parts.bag as Node3D).position = m.position + Vector3(0, 0.95, 0) + Basis(Vector3.UP, m.rotation.y) * Vector3(0.3, 0, -0.05)
		"snorkel":
			var up := stage(site) >= 1 and _dunk <= 0.0
			_dunk = maxf(_dunk - delta, 0.0)
			var m2: Node3D = _parts.man
			m2.position.y = move_toward(m2.position.y, -1.2 if up else -2.4, delta * 1.4)
			var r: Node3D = _parts.reed
			r.visible = not up
			r.position.x = 0.1 + (0.8 * sin(t * 0.7) if stage(site) >= 1 else 0.0)
			r.position.y = 0.25 + 0.05 * sin(t * 2.2)


# ---------------------------------------------------------------- E

func use() -> void:
	var st := stage(site)
	var say := ""
	match site:
		"sauna":
			match st:
				0:
					say = "A ninja sits to his chin in the hot spring, sword folded on the rim, towel on his head. He does not open his eyes. 'Occupied.'"
					_to(1)
				1:
					say = "'Still occupied. Aye, it's a big pool. It's occupied all over.'"
					_to(2)
				2:
					say = "'...Fine. Get in. No splashing, no talking, and tha never saw me.' You soak. Your flasks are full and your shoulders have forgiven you."
					Run.data.potions = maxi(int(Run.data.potions), 3)
					_pay(0, "guard", 300)
					_to(3)
					_done()
				_:
					say = "'Tha never saw me.' He slides under until only the towel shows. The water is still lovely."
					Run.data.potions = maxi(int(Run.data.potions), 2)
					_dunk = 4.0
		"kettle":
			match st:
				0:
					say = "Brother Simmer has had a kettle on this steam vent for forty years. 'Any minute now.' It is not boiling. He has not blinked."
					_to(1)
				1:
					say = "You both watch the kettle. The kettle knows. 'Any minute now,' says Brother Simmer."
				2:
					say = "You looked away for one minute and it boiled. Forty years! He pours you the first cup with shaking hands and weeps into the second."
					Run.add_mat("tonic", 2)
					_pay(150)
					_to(3)
					_done()
				_:
					say = "'Forty years. And tha just... walked off.' He has put a second kettle on. He is watching it."
		"dojo":
			match st:
				0:
					say = "Five sheep sit in rows before a ram in a red headband. He bows. You bow. Somewhere behind you a sheep clears its throat."
					_to(1)
				1:
					say = "Lesson one: the stance. The ram shows you. You show the ram. A lamb is sent over to correct your knees."
					_pay(0, "agility", 200)
					_to(2)
				2:
					say = "Lesson two: you are thrown by a sheep. It does not appear to have moved. The flock marks you out of ten. It is not a high number."
					_pay(0, "agility", 300)
					_to(3)
				3:
					say = "Lesson three: there is no lesson three. The ram ties a strand of red wool round your wrist and goes back to the grass, which was the lesson."
					_pay(0, "agility", 500)
					_to(4)
					_done()
				_:
					say = "The flock chews. One of them nods to you, the way you nod to somebody from the same dojo."
		"box":
			match stage("post"):
				1:
					say = "You post the letter. A paper hand comes out of the slot, shakes yours, and stamps your wrist: DELIVERED. Inside the rock, something starts sorting."
					_pay(200)
					_to(2, "post")
					_dunk = 3.0
				0:
					say = "A red letterbox, set in the limestone, miles from any door. The slot breathes out, warm. A card reads: NEXT COLLECTION, WHEN HE FINDS IT."
				_:
					say = "The slot is whistling. It sounds busy."
		"desk":
			if st < NOVEL.size():
				say = NOVEL[st]
				_to(st + 1)
			elif st == NOVEL.size():
				say = "'THE END.' The quill bows, blots itself and signs: the fourth Bell, the one they don't mention. It tips the inkwell out for you. There was a coin in it all along."
				Run.add_mat("ember_glass", 1)
				_pay(300)
				_to(st + 1)
				_done()
			else:
				say = "The quill has started a sequel. It puts its feather over the page so you can't see."
		"post":
			match st:
				0:
					say = "'Don't stop me, I'm nearly there.' The postman has walked round this stone for nine years; the groove is up to his shins. 'One letter left. Red box, on the white pavement up Malhollow. Tha's got legs that go straight. Take it.'"
					_to(1)
				1:
					say = "'White pavement. Malhollow. Red box in a crack. I'd go mesen, but I'm nearly there.'"
				2:
					say = "'Delivered? DELIVERED.' He stops. He has not stopped in nine years, and falls over. 'Round's done.' He gives you his whistle money and his spare socks."
					_pay(400, "agility", 400)
					_to(3)
					_done()
				_:
					say = "The postman is sat by the stone with his boots off. 'Don't know what to do wi' mesen. Might go round t'other way.'"
		"snorkel":
			match st:
				0:
					say = "A reed in the bog is breathing. It rises: a man in goggles, peat to the eyebrows. 'Champion bog snorkeller, three years running. Well. Swimming. Tha can't run in it.'"
					_to(1)
				1:
					say = "'Time me to the far reed and back.' He goes under. You count. You run out of numbers you are sure of. He comes up exactly where he went down. 'Personal best?'"
					_dunk = 5.0
					_to(2)
				2:
					say = "'Go on, thee have a go.' He holds out the spare snorkel. It is warm. You decline with your whole body. He gives you a medal anyway: for sense."
					_pay(250, "agility", 250)
					_to(3)
					_done()
				_:
					say = "Bubbles. A thumb comes up out of the peat."
					_dunk = 3.0
		"cheese":
			if rolling:
				return
			if st == 0:
				say = "A marshal stands by a wheel of cheese on the brink of Pen Nab. 'Hawton cheese roll. Run every year since the cheese first got away. Entrants this year: thee. Say when, and sprint. It doesn't wait.'"
				_to(1)
			else:
				say = "'Away!' He lets the cheese go. It does not look back."
				cheese_at = position + Vector3(0, 1.0, -0.8)
				rolling = true
				_roll_t = 0.0
		"stones":
			if st == 0:
				say = "'Shh.' Brother Plumb is balancing a ninth stone on eight others. 'Twelve years. When tha's ready, stand still. Don't breathe. Tha can blink, quietly.'"
				_to(1)
			elif st == 1:
				if _hold <= 0.0 and _fall <= 0.0:
					say = "'Now. Still.' He lifts the ninth stone."
					_hold = HOLD
					_held = _hero()
			else:
				say = "'Tenth stone. Come back in twelve years. Bring nowt that breathes.'"
		"hop":
			if st == 0:
				say = "'Tha's too old for it,' says the lad on the wall. He is slightly see-through. 'One to five, in order, no wrong squares. Nobody's done it since I did, and look at me.'"
				_to(1)
			else:
				say = "'One to five. Off tha goes.'" if st == 1 else "'Go again if tha likes. I've got all day. I've got all of them.'"
			_next = 0
		"crow":
			var pick := -1
			for k in 3:
				if _near(ANSWERS[k], 1.3):
					pick = k
			if st == 0:
				say = "A scarecrow in a parson's coat, and a crow on its arm that does the talking. 'Three riddles. Three stones: the boot, the bell, the bottle. Stand by your answer. First: " + str(RIDDLES[0][0]).trim_prefix("'")
				_to(1)
			elif st > RIDDLES.size():
				say = "'No more riddles. He only knew three, and one of them was about boots.'"
			elif pick < 0:
				say = "'Stand by a stone. Boot, bell or bottle.' The crow says it again, slowly, as if to a scarecrow: " + str(RIDDLES[st - 1][0])
			elif pick != int(RIDDLES[st - 1][1]):
				say = ["'The boot? CAW. No.'", "'The bell? CAW. No.'", "'The bottle? It usually is. Not this time.'"][pick] + " The scarecrow looks disappointed. He has had the practice."
			elif st < RIDDLES.size():
				say = "'Aye.' The crow hops. 'Next: " + str(RIDDLES[st][0]).trim_prefix("'")
				_to(st + 1)
			else:
				say = "'The bottle. Aye.' The crow sounds as if it knows. The scarecrow's sleeve tips and a purse drops out of it. 'He says well done. He says it to everybody. Don't let it go to thi head.'"
				Run.add_mat("tonic", 1)
				_pay(250)
				_to(st + 1)
				_done()
		"tea":
			var jam := _hero().x < position.x
			match st:
				0:
					say = "Two old ninja at a tea table on the open fell, a cake stand between them, hands near their knives. 'Jam first.' 'Cream first.' They both look at you. Stand by the one who's right."
					_to(1)
				1:
					if jam:
						say = "'Jam first. Obviously.' Dame Agnes hands you a scone like a medal. Across the table Nell puts a throwing star through the clotted cream, calmly."
					else:
						say = "'Cream first, like civilised folk.' Nell butters you a scone with a short sword. Dame Agnes writes your name in a small black book."
					Run.add_mat("tonic", 1)
					_pay(150)
					_to(2 if jam else 3)
					_done()
				_:
					if jam == (st == 2):
						say = "'More tea?' There is always more tea."
						Run.data.potions = maxi(int(Run.data.potions), 2)
					else:
						say = "She does not see you. She is not seeing you very hard."
	if _fin:
		_fin = false
		say += _tally()
	if say != "":
		Run.captions.append(say)
