extends "res://land/byways.gd"
## The people at the regions' own buildings (docs/ODD_JOBS.md): eight with a small job to do (shoo the crows off the rice, pull
## pots at the right colour, follow the eel, stand still for a carver, find the wedges for a pagoda, serve tea, whet a giant's
## sword, answer a lantern) and ten who only talk. Drawn and paid as the byways are, whose drawing this script takes over; the
## stages are in the same save key, `byway`, with a tally of their own (`paid_f`).
##
## Desktop tier, in the land's pack. regions.gd stands each one before the building it belongs to, turned with it, once the
## chunk is up, and takes it away with the building when a clan claims the ground. So everything here is in the building's
## own metres: x along its front, z out from it.

## id -> [its building, which one (the nearest to this spot), where in the building's metres, whose figure, the name over it,
## how much ground is kept clear about it]
const JOBS := {
	"crows": ["paddy", Vector2(31, 125), Vector2(-3.2, 5.6), "villager0", "Jed, who has the rice", 4.5],
	"pots": ["kiln", Vector2(-80, -44), Vector2(0.4, 5.2), "nell", "Enid at the kiln", 3.6],
	"eel": ["stilts", Vector2(-112, 100), Vector2(-1.4, 6.4), "bywater", "Wet Norman", 3.4],
	"pose": ["colossus", Vector2(112, -62), Vector2(-1.6, 8.2), "silas", "Ambrose, a carver", 4.2],
	"wedges": ["pagoda", Vector2(202, -150), Vector2(4.35, -2.3), "enoch", "A monk, leaning", 1.2],
	"tea": ["teahouse", Vector2(72, 130), Vector2(2.4, 5.4), "winnie", "Tea, by Mrs Oolong", 4.4],
	"edge": ["greatsword", Vector2(-22, -174), Vector2(0.0, 8.8), "smith", "Wilf, sharpener", 3.0],
	"flash": ["beacon", Vector2(304, 160), Vector2(-0.6, 5.0), "eddie", "Cyril, on watch", 2.6],
}
const PAID := "The odd jobs"

## The ones who only talk: as above, then what they say, one line a press, round and round.
const TALK := {
	"dale_farm": ["farm", Vector2(280, -38), Vector2(3.6, 5.2), "dot", "Peg, on the step", 1.2, [
		"'I'm sat down,' says Peg. 'First time since the spring. Don't tell the field.'",
		"'The scarecrow does nights,' says Peg. 'I've never asked him to. He's just very keen.'",
		"'We've a barn full of rice and one spoon,' says Peg. 'It's not a big family. It's a long winter.'"]],
	"dale_mill": ["mill", Vector2(348, -8), Vector2(-1.6, 4.6), "tick", "Alf the miller", 1.2, [
		"'She goes round,' says Alf, of the mill wheel. He watches it go round. 'There,' he says.",
		"'I did stop it once,' says Alf. 'To see. The river just stood there looking at me.'",
		"'You get used to the noise,' says Alf. 'What?' says Alf."]],
	"moor_tea": ["teahouse", Vector2(400, 118), Vector2(3.2, 5.0), "villager1", "Tea on the moor", 1.2, [
		"'Tea,' she says, 'or mist. They're both hot if you wait.'",
		"'There was a man up here courting without a hat,' she says. 'I sold him nine teas. He'd hold them. He never drank one.'",
		"'Milk?' she says, and looks out at the moor for a cow, and the moor has nothing to say about it."]],
	"nab_tea": ["teahouse", Vector2(528, 258), Vector2(3.2, 5.0), "nan", "Tea for runners", 1.2, [
		"'You can't sit down with that number on,' she says. You have no number on. 'Good,' she says. 'Sit down.'",
		"'The record's a man who came in for a bun,' she says, 'and thought we were chasing him for the money. We were.'",
		"'It's downhill from here,' she says, 'in whichever way you go. I had that looked at.'"]],
	"wood_lodge": ["lodge", Vector2(-161, -15), Vector2(-1.8, 5.0), "bob", "Big Moss, woodcutter", 1.2, [
		"'I don't cut the big ones,' says Moss. 'I ask. If they say nowt, I leave it. They always say nowt. I've cut nothing in years.'",
		"'It's very quiet,' says Moss. 'You could hear a pine drop.' He waits a long time for you to enjoy that.",
		"'That's my axe,' says Moss. 'My grandfather's. New head, new handle. New grandfather, come to that. My gran remarried.'"]],
	"iron_yard": ["smelter", Vector2(152, 46), Vector2(1.0, 5.4), "joss", "Ned at the bellows", 1.2, [
		"'In,' says Ned, working the bellows. 'Out,' says Ned. He looks at you. 'It doesn't work if you only do the one.'",
		"'Three days and nights, one bloom of iron,' says Ned. 'And what does he make of it? Spoons.'",
		"'Hot,' says Ned, pointing at the furnace, and then, to be fair, at the kettle."]],
	"last_guard": ["bastion", Vector2(148, -170), Vector2(-1.4, 6.6), "ranger", "The last guard", 1.2, [
		"'Halt,' says the guard. 'Who goes there?' You say who. 'Nobody's ever answered before,' says the guard. 'I don't know what comes next.'",
		"'I was told to hold the gate till relieved,' says the guard. 'The gate went in the second year. I've the hinge, if they ask.'",
		"'What was the war about?' says the guard. 'I missed the start.'"]],
	"fen_dweller": ["stilts", Vector2(-30, 160), Vector2(-1.8, 6.2), "fisher", "Dora of the piles", 1.2, [
		"'We built it high for the floods,' says Dora. 'There's been no floods. Now it's just a long way to go for a bucket.'",
		"'Mind the third step,' says Dora. 'It isn't there.'",
		"'That's my husband's boat,' says Dora. 'He's out in it.' The boat is here. 'He's very bad at it,' says Dora."]],
	"edge_farm": ["farm", Vector2(350, 266), Vector2(3.6, 5.2), "villager2", "Bartle, a farmer", 1.2, [
		"'Rain by four,' says Bartle. It is after four. 'I didn't say which,' says Bartle.",
		"'I had a prize marrow,' says Bartle. 'It won. It's not spoken to me since.'",
		"'There's a ghost goes by of a night,' says Bartle. 'I nod. She nods. That's neighbours.'"]],
	"rock_watch": ["beacon", Vector2(560, -150), Vector2(-0.6, 4.6), "bran", "Cyril's brother", 1.2, [
		"'You've met our Cyril?' he says. 'He'll have told you they never answer. I answer. He can't count.'",
		"'I sent him HAPPY BIRTHDAY in nineteen flashes,' he says. 'He lit the big fire and called out the guard.'",
		"'It's a grand view,' he says. 'You can see everybody who isn't coming.'"]],
}

const PERCH := [Vector3(1.2, 0, -0.4), Vector3(4.4, 0, 1.2), Vector3(7.4, 0, -0.6), Vector3(5.8, 0, 3.0), Vector3(2.2, 0, 2.6), Vector3(8.6, 0, 2.0), Vector3(-1.6, 0, 1.8)]
const CROWS := 4
const SHOO := 2.3        # metres at which a crow takes notice
const CREEP := 4.0       # metres a second: slower than this it only walks along a bit
const BAKE := 7.0        # seconds from raw to a puddle
const RIPE := [0.52, 0.76]  # the share of it in which a pot is right
const BASKETS := [-1.35, 0.0, 1.35]
const ROUNDS := [[3, 0.95], [5, 0.72], [7, 0.55]]  # how many swaps, and how long each takes
const PLINTH := Vector3(1.9, 0, 1.5)
const POSE := 10.0       # seconds to stand still
const WEDGES := [Vector3(3.2, 0, 4.2), Vector3(-6.5, 0, 7.6), Vector3(-9.8, 0, 2.6), Vector3(-9.0, 0, -7.0), Vector3(2.5, 0, -6.5)]  # from the monk
const GUESTS := [Vector3(-2.2, 0, 1.7), Vector3(0.1, 0, 3.3), Vector3(2.5, 0, 2.6)]  # the duck, the fox, the bucket
const CUPS := ["the black tea", "the green tea", "the red tea"]  # what each of them has, in that order
const CUP_COL := [Color("#3A2A22"), Color("#7FB04A"), Color("#C2402E")]
const LAPS := 3
const RING := [3.0, 12.5]  # metres from the sword's middle within which a lap counts
const COLD := 3.0        # seconds of standing about before the edge goes cold
const FLASH := 0.42      # seconds a flash lasts, and the dark after it
const DONE_IN := 1.8     # seconds without a press before the answer is taken as sent
const SENT := ["'W,' says Cyril, writing. 'That's a start.'", "'H,' says Cyril. 'Could be HELP. Could be HELLO. Could be HAM.'"]

static var _shapes := {}

var piece_pos := Vector3.ZERO
var pose_t := 0.0
var _crow: Array = []    # each: {n, at (its perch), hops, air (seconds in the air, -1: down), from, gone}
var heat := 0.0
var pots := 0
var where: Array = [0, 1, 2]  # which place each basket is at
var _swap: Array = []    # the two baskets on the move
var _swaps := 0
var round_n := 0
var shuffling := false
var dealt := false       # the baskets have been round since the eel was last seen
var open_t := 0.0
var got: Array = []
var cup := -1
var served: Array = []
var turned := 0.0        # radians run round the sword
var _ang := 0.0
var _idle := 0.0
var lapping := false
var flashes := 0         # how many the lantern sends this time
var _sent := -1.0        # seconds into the sending (-1: not sending)
var answer := 0
var _quiet := 0.0
var msgs := 0
var _slow := 0.0
var _held_still := 0


## Everyone there is, with the ground to keep clear: [id, Vector3 (x, z, radius), turn, where the building stands].
## `rows`: regions.json's, [piece, x, z, turn in degrees, scale].
static func spots(rows: Array) -> Array:
	var out: Array = []
	for list: Dictionary in [JOBS, TALK]:
		for id: String in list:
			var j: Array = list[id]
			var best: Array = []
			for r: Array in rows:
				if r[0] == j[0] and (best.is_empty() or Vector2(r[1], r[2]).distance_to(j[1]) < Vector2(best[1], best[2]).distance_to(j[1])):
					best = r
			if best.is_empty() or Vector2(best[1], best[2]).distance_to(j[1]) > 30.0:
				continue
			var yaw := deg_to_rad(best[3])
			var p := Vector2(best[1], best[2]) + (j[2] as Vector2).rotated(-yaw)
			out.append([id, Vector3(p.x, p.y, j[5]), yaw, Vector2(best[1], best[2])])
	return out


## Stands spot `s` in its chunk. Says [its circle, its node, its solids, its obstacles, "", what the hero may use].
static func stand(ow_: Node3D, chunk_: Dictionary, s: Array) -> Array:
	var id: String = s[0]
	var j: Array = JOBS[id] if JOBS.has(id) else TALK[id]
	var n: Node3D = (load("res://land/folk.gd") as GDScript).new()
	n.set("site", id)
	n.set("ow", ow_)
	n.position = Toff._at(s[1].x, s[1].y)
	n.rotation.y = s[2]
	n.set("piece_pos", Toff._at(s[3].x, s[3].y))
	chunk_.root.add_child(n)
	var e := {"id": "folk_" + id, "type": "spot", "pos": n.position, "label": j[4], "height": 2.4, "node": n, "use": Callable(n, "use")}
	n.set("ent", e)
	chunk_.ents.append(e)
	var before: Array = chunk_.obstacles.duplicate()
	n.call("_set", chunk_)
	return [s[1], n, [], chunk_.obstacles.filter(func(o: Vector3) -> bool: return not before.has(o)), "", e]


# ---------------------------------------------------------------- where things are (the site is turned with its building)

func _on(x: float, z: float) -> Vector3:
	var g := transform * Vector3(x, 0, z)
	return transform.affine_inverse() * Toff._at(g.x, g.z)


func _near(local: Vector3, reach: float) -> bool:
	var g := transform * local
	return Vector2(_hero().x - g.x, _hero().z - g.z).length() < reach


func _stop(chunk_: Dictionary, local: Vector3, r: float) -> void:
	var g := transform * local
	chunk_.obstacles.append(Vector3(g.x, g.z, r))


func _tally(id := "") -> String:
	var w := by()
	if not (w.get("done") is Array):
		w["done"] = []
	var done: Array = w.done
	var me := site if id == "" else id
	if done.has(me):
		return ""
	done.append(me)
	var n := 0
	for c: String in JOBS:
		n += int(done.has(c))
	if n < JOBS.size() or int(w.get("paid_f", 0)) >= JOBS.size():
		Run.save()
		return "  (%s: %d of %d.)" % [PAID, n, JOBS.size()]
	w["paid_f"] = JOBS.size()
	_pay(800, "guard", 800)
	Run.save()
	return "  (%s: all %d. Word has got round that you are handy. 800 garlic, and nobody will ever let you alone again.)" % [PAID, n]


# ---------------------------------------------------------------- drawing

func _set(chunk_: Dictionary) -> void:
	var j: Array = JOBS[site] if JOBS.has(site) else TALK[site]
	var wood := Color("#5A4030")
	_parts["man"] = _fig(j[3], Vector3.ZERO, PI * 0.5 if site == "wedges" else PI)  # a figure's front is -z
	_stop(chunk_, Vector3.ZERO, 0.45)
	match site:
		"crows":
			for k in CROWS:
				var c := _bird()
				_parts["c%d" % k] = c
				_crow.append({"at": k, "hops": 0, "air": -1.0, "from": Vector3.ZERO, "gone": false})
			_roost()
			_sign(_on(-1.6, 1.0), "SCARECROW ON BREAK", 0.4, 1.7)
		"pots":
			# A hearth stone with the pot being fired, and a plank for the finished ones.
			_stop(chunk_, Vector3(1.6, 0, 0.3), 0.6)
			_ball(_on(1.6, 0.3) + Vector3(0, 0.12, 0), 0.62, Toff.GRIT, null, Vector3(1.0, 0.5, 1.0))
			for k in 6:
				var a := TAU * k / 6.0
				_ball(_on(1.6 + cos(a) * 0.52, 0.3 + sin(a) * 0.52) + Vector3(0, 0.3, 0), 0.14, Color("#F08A3A"), null, Vector3(1, 0.8, 1), 1.2)
			_parts["pot"] = _pot(_on(1.6, 0.3) + Vector3(0, 0.4, 0), Color("#5A4A44"), true)
			_stop(chunk_, Vector3(-1.9, 0, 0.6), 0.8)
			for sx in [-0.8, 0.8]:
				_cyl(_on(-1.9 + sx, 0.6), 0.09, 0.5, wood, null, -1.0, 7)
			_bx(_on(-1.9, 0.6) + Vector3(0, 0.5, 0), Vector3(2.0, 0.08, 0.5), Color("#8A6238"))
			for k in 3:
				_parts["s%d" % k] = _pot(_on(-2.5 + 0.6 * k, 0.6) + Vector3(0, 0.58, 0), [Toff.INDIGO, Toff.PINE, Toff.RED][k], false)
		"eel":
			for k in 3:
				var b := Node3D.new()
				add_child(b)
				_cyl(Vector3.ZERO, 0.42, 0.42, Color("#A9854E"), b, 0.3, 12)
				for ring in [0.06, 0.24]:
					_cyl(Vector3(0, ring, 0), 0.435 - ring * 0.28, 0.05, Color("#6E5230"), b, -1.0, 12)
				_cyl(Vector3(0, 0.42, 0), 0.3, 0.05, Color("#6E5230"), b, 0.1, 12)
				_parts["b%d" % k] = b
			var eel := Node3D.new()
			add_child(eel)
			for k in 7:
				_ball(Vector3(0.16 * cos(k * 1.1), 0.08 + 0.02 * k, 0.16 * sin(k * 1.1)), 0.085 - 0.004 * k, Color("#3F5B57"), eel)
			for ex in [-0.035, 0.035]:
				_ball(Vector3(0.16 * cos(6.6) + 0.03, 0.27, 0.16 * sin(6.6) + ex), 0.022, Toff.PAPER, eel, Vector3.ONE, 0.4)
			eel.visible = false
			_parts["eel"] = eel
			_sign(_on(2.5, 1.4), "MIND THE EEL", -0.4, 1.2)
			_lay()
		"pose":
			_cyl(_on(PLINTH.x, PLINTH.z), 0.75, 0.12, Toff.GRIT_LIT, null, 0.7, 14)
			_stop(chunk_, Vector3(-1.7, 0, 0.7), 0.5)
			_ball(_on(-1.7, 0.7) + Vector3(0, 0.15, 0), 0.55, Toff.GRIT, null, Vector3(1.0, 0.55, 0.9))
			var block := _ball(_on(-1.7, 0.7) + Vector3(0, 0.75, 0), 0.42, Toff.GRIT_LIT, null, Vector3(0.9, 1.2, 0.85))
			_parts["block"] = block
			_parts["you"] = _likeness(_on(-1.7, 0.7) + Vector3(0, 0.42, 0))
			_parts["fly"] = _ball(Vector3.ZERO, 0.035, Toff.INK)
			(_parts.fly as Node3D).visible = false
		"wedges":
			for k in WEDGES.size():
				var w := Node3D.new()
				w.position = _on(WEDGES[k].x, WEDGES[k].z)
				w.rotation.y = 0.9 * k
				add_child(w)
				_bx(Vector3.ZERO, Vector3(0.5, 0.16, 0.3), Color("#C89A5A"), w)
				_bx(Vector3(-0.1, 0.16, 0), Vector3(0.3, 0.12, 0.3), Color("#C89A5A"), w)
				_ball(Vector3(0.0, 0.34, 0), 0.05, Toff.RED, w, Vector3.ONE, 0.5)
				_parts["w%d" % k] = w
				var under := _bx(_on(-0.95, 0.9 + 0.55 * k), Vector3(0.55, 0.2, 0.3), Color("#C89A5A"))
				_parts["u%d" % k] = under
		"tea":
			_stop(chunk_, Vector3(1.1, 0, 0.1), 0.5)
			_cyl(_on(1.1, 0.1), 0.4, 0.75, wood, null, 0.44, 12)
			_cyl(_on(1.1, 0.1) + Vector3(0, 0.75, 0), 0.52, 0.05, Toff.RED, null, -1.0, 14)
			for k in 3:
				_parts["t%d" % k] = _cup(_on(1.1, 0.1) + Vector3(0.24 * cos(k * 2.1), 0.8, 0.24 * sin(k * 2.1)), CUP_COL[k])
				var at: Vector3 = GUESTS[k]
				_cyl(_on(at.x, at.z), 0.42, 0.14, Toff.INDIGO, null, 0.38, 12)
				_stop(chunk_, at, 0.4)
				var g := _cup(_on(at.x, at.z + 0.62) + Vector3(0, 0.02, 0), CUP_COL[k])
				g.visible = false
				_parts["g%d" % k] = g
			_parts["duck"] = _duck(_on(GUESTS[0].x, GUESTS[0].z) + Vector3(0, 0.14, 0), 0.5, Color("#7A5B3A"), 1.15)
			_stone_fox(_on(GUESTS[1].x, GUESTS[1].z) + Vector3(0, 0.14, 0))
			_bucket(_on(GUESTS[2].x, GUESTS[2].z) + Vector3(0, 0.14, 0))
			var mine := _cup(Vector3.ZERO, CUP_COL[0])
			mine.visible = false
			_parts["mine"] = mine
		"edge":
			_stop(chunk_, Vector3(-1.3, 0, 0.2), 0.5)
			_ball(_on(-1.3, 0.2) + Vector3(0, 0.15, 0), 0.5, Toff.GRIT, null, Vector3(1.1, 0.6, 0.8))
			_bx(_on(-1.3, 0.2) + Vector3(0, 0.42, 0), Vector3(0.8, 0.16, 0.3), Color("#7FA0A8"))
			var spark := Node3D.new()
			add_child(spark)
			for k in 5:
				_ball(Vector3(0.18 * cos(k * 1.3), 0.1 * k, 0.18 * sin(k * 1.3)), 0.05, Color("#FFC56B"), spark, Vector3.ONE, 2.0)
			spark.visible = false
			_parts["spark"] = spark
			_sign(_on(1.7, 0.4), "BACK THURSDAY", -0.4, 1.3)
		"flash":
			_stop(chunk_, Vector3(1.5, 0, 0.1), 0.25)
			_cyl(_on(1.5, 0.1), 0.07, 1.9, wood, null, -1.0, 7)
			_cyl(_on(1.5, 0.1) + Vector3(0, 1.86, 0), 0.24, 0.06, Toff.INK, null, -1.0, 10)
			_parts["dark"] = _ball(_on(1.5, 0.1) + Vector3(0, 2.2, 0), 0.3, Color("#6A5F4C"), null, Vector3(1, 1.15, 1))
			_parts["lit"] = _ball(_on(1.5, 0.1) + Vector3(0, 2.2, 0), 0.31, Color("#FFB347"), null, Vector3(1, 1.15, 1), 2.2)
			(_parts.lit as Node3D).visible = false
			_cyl(_on(1.5, 0.1) + Vector3(0, 2.5, 0), 0.2, 0.08, Toff.INK, null, 0.06, 10)
	_last = _hero()
	_show()


func _show() -> void:
	var st := stage(site)
	match site:
		"pots":
			for k in 3:
				(_parts["s%d" % k] as Node3D).visible = k < pots or st >= 2
			(_parts.pot as Node3D).visible = st == 1 and heat >= 0.0
		"pose":
			(_parts.block as Node3D).visible = st < 2
			(_parts.you as Node3D).visible = st >= 2
		"wedges":
			for k in WEDGES.size():
				(_parts["w%d" % k] as Node3D).visible = st == 1 and not got.has(k)
				(_parts["u%d" % k] as Node3D).visible = st >= 2
		"tea":
			for k in 3:
				(_parts["g%d" % k] as Node3D).visible = served.has(k) or st >= 2
				(_parts["t%d" % k] as Node3D).visible = st < 2 and not served.has(k) and cup != k


## A board on a post behind it, wide enough for its words.
func _sign(at: Vector3, words: String, yaw := 0.0, _wide := 1.0, _size := 0.0) -> Node3D:
	var s := Node3D.new()
	s.position = at
	s.rotation.y = yaw
	add_child(s)
	_cyl(Vector3(0, 0, -0.07), 0.05, 1.45, Color("#5A4030"), s, -1.0, 6)
	_bx(Vector3(0, 1.0, 0), Vector3(0.34 + 0.106 * words.length(), 0.42, 0.06), Toff.PAPER, s)
	_words(s, Vector3(0, 1.21, 0.034), words, 0.0052)
	return s


## As the byways draw, but in the colour given: the cel look turns their browns to slate, and the buildings here are brown.
func _put(mesh: Mesh, at: Vector3, col: Color, on: Node3D = null, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Kit.mat("folk_" + col.to_html(false) + ("g" if glow > 0.0 else ""), col, 0.9, glow, true)
	m.position = at
	m.visibility_range_end = 55.0  # small things: nobody sees them from further
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mesh.get_aabb().size.length() < 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(self if on == null else on).add_child(m)
	return m


## One mesh for every size of ball, box and drum (made at its size: a unit ball scaled down gets an ink line as thick as itself).
func _shape(key: String, make: Callable) -> Mesh:
	if not _shapes.has(key):
		_shapes[key] = make.call()
	return _shapes[key]


func _ball(at: Vector3, r: float, col: Color, on: Node3D = null, shape := Vector3.ONE, glow := 0.0) -> MeshInstance3D:
	var m := _put(_shape("ball %.3f" % r, func() -> Mesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 10
		s.rings = 6
		return s), at, col, on, glow)
	m.scale = shape
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if r < 0.25 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m


func _bx(at: Vector3, size: Vector3, col: Color, on: Node3D = null) -> MeshInstance3D:
	return _put(_shape("box %s" % size, func() -> Mesh:
		var b := BoxMesh.new()
		b.size = size
		return b), at + Vector3.UP * size.y * 0.5, col, on)


func _cyl(at: Vector3, r: float, h: float, col: Color, on: Node3D = null, top := -1.0, sides := 10) -> MeshInstance3D:
	return _put(_shape("%.3f %.3f %.3f %d" % [r, top, h, sides], func() -> Mesh:
		var c := CylinderMesh.new()
		c.bottom_radius = r
		c.top_radius = r if top < 0.0 else top
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		return c), at + Vector3.UP * h * 0.5, col, on)


func _bird() -> Node3D:
	var c := Node3D.new()
	add_child(c)
	_ball(Vector3(0, 0.2, 0), 0.16, Color("#23263A"), c, Vector3(0.8, 0.85, 1.35))
	_ball(Vector3(0, 0.36, 0.17), 0.095, Color("#23263A"), c)
	_cyl(Vector3(0, 0.33, 0.25), 0.035, 0.16, Toff.BRASS, c, 0.005, 6).rotation.x = PI * 0.5
	_ball(Vector3(0, 0.19, -0.26), 0.09, Color("#181A2A"), c, Vector3(0.75, 0.35, 1.5))
	for sx in [-1.0, 1.0]:
		_ball(Vector3(sx * 0.05, 0.39, 0.235), 0.02, Toff.PAPER, c, Vector3.ONE, 0.5)
		var w := Node3D.new()
		w.name = "L" if sx < 0.0 else "R"
		w.position = Vector3(sx * 0.1, 0.24, 0)
		c.add_child(w)
		_ball(Vector3(sx * 0.2, 0, -0.03), 0.2, Color("#181A2A"), w, Vector3(1.0, 0.16, 0.62))
	return c


func _pot(at: Vector3, col: Color, plain: bool) -> Node3D:
	var p := Node3D.new()
	p.position = at
	add_child(p)
	var parts := [_ball(Vector3(0, 0.2, 0), 0.2, col, p, Vector3(1, 0.95, 1)), _cyl(Vector3(0, 0.34, 0), 0.11, 0.12, col, p, 0.14, 10)]
	if plain:  # its colour is its heat: a material of its own
		var m: StandardMaterial3D = (parts[0].material_override as StandardMaterial3D).duplicate()
		m.emission_enabled = true
		for q: MeshInstance3D in parts:
			q.material_override = m
		p.set_meta("mat", m)
	else:
		_cyl(Vector3(0, 0.2, 0), 0.196, 0.05, Toff.PAPER, p, -1.0, 12)
	return p


func _cup(at: Vector3, col: Color) -> Node3D:
	var c := Node3D.new()
	c.position = at
	add_child(c)
	_cyl(Vector3.ZERO, 0.07, 0.13, Toff.PAPER, c, 0.1, 10)
	_cyl(Vector3(0, 0.115, 0), 0.085, 0.02, col, c, -1.0, 10)
	return c


func _stone_fox(at: Vector3) -> void:
	var f := Node3D.new()
	f.position = at
	add_child(f)
	_ball(Vector3(0, 0.3, 0), 0.24, Toff.GRIT_LIT, f, Vector3(0.85, 1.25, 0.9))
	_ball(Vector3(0, 0.68, 0.06), 0.17, Toff.GRIT_LIT, f)
	_ball(Vector3(0, 0.63, 0.2), 0.08, Toff.GRIT_LIT, f, Vector3(0.8, 0.7, 1.4))
	for sx in [-0.09, 0.09]:
		_cyl(Vector3(sx, 0.78, 0.04), 0.06, 0.17, Toff.GRIT_LIT, f, 0.005, 6)
	_ball(Vector3(0.0, 0.46, 0.05), 0.2, Toff.RED, f, Vector3(1.0, 0.35, 1.0))  # its bib
	_ball(Vector3(0.12, 0.25, -0.26), 0.13, Toff.GRIT, f, Vector3(0.8, 1.7, 0.8))


func _bucket(at: Vector3) -> void:
	var b := Node3D.new()
	b.position = at
	add_child(b)
	_cyl(Vector3.ZERO, 0.2, 0.42, Color("#8A6238"), b, 0.26, 12)
	for h in [0.07, 0.3]:
		_cyl(Vector3(0, h, 0), 0.215 + h * 0.14, 0.05, Toff.SLATE, b, -1.0, 12)
	_cyl(Vector3(0, 0.46, 0), 0.42, 0.24, Color("#C9A867"), b, 0.03, 14)  # a straw hat
	for sx in [-0.08, 0.08]:
		_ball(Vector3(sx, 0.24, 0.235), 0.035, Toff.INK, b)


## What the carver makes of the hero: a turnip with a sword.
func _likeness(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	_ball(Vector3(0, 0.3, 0), 0.32, Toff.GRIT_LIT, n, Vector3(1, 0.95, 1))
	_ball(Vector3(0, 0.72, 0), 0.24, Toff.GRIT_LIT, n, Vector3(1.15, 0.9, 1.0))
	for sx in [-0.09, 0.09]:
		_ball(Vector3(sx, 0.77, 0.21), 0.035, Toff.INK, n)
	_ball(Vector3(0, 0.67, 0.23), 0.05, Toff.GRIT, n, Vector3(2.0, 0.4, 0.6))
	for k in 3:
		var leaf := _ball(Vector3(0.09 * (k - 1), 1.0, 0), 0.07, Toff.GRIT, n, Vector3(0.6, 2.2, 0.6))
		leaf.rotation.z = -0.4 * (k - 1)
	var sword := _bx(Vector3(0.42, 0.25, 0.1), Vector3(0.07, 0.7, 0.03), Toff.GRIT, n)
	sword.rotation.z = -0.25
	_bx(Vector3(0.4, 0.4, 0.1), Vector3(0.24, 0.05, 0.06), Toff.GRIT, n)
	return n


# ---------------------------------------------------------------- the crows

func _roost() -> void:
	for k in CROWS:
		_crow[k] = {"at": k, "hops": 0, "air": -1.0, "from": Vector3.ZERO, "gone": false}


func _perch(k: int) -> Vector3:
	return _on(PERCH[k].x, PERCH[k].z)


## The next perch no crow is on, away from the hero.
func _free() -> int:
	var best := 0
	var far := -1.0
	var me := transform.affine_inverse() * _hero()
	for k in PERCH.size():
		if _crow.any(func(c: Dictionary) -> bool: return not c.gone and c.at == k):
			continue
		var d := Vector2(PERCH[k].x - me.x, PERCH[k].z - me.z).length()
		if d > far:
			far = d
			best = k
	return best


func left() -> int:
	return _crow.filter(func(c: Dictionary) -> bool: return not c.gone).size()


func _crows(delta: float, speed: float) -> void:
	for k in CROWS:
		var c: Dictionary = _crow[k]
		var n: Node3D = _parts["c%d" % k]
		var flap := 0.0
		if c.air >= 0.0:
			c.air += delta
			if c.gone:
				n.position = (c.from as Vector3) + Vector3(c.air * 3.0, c.air * 4.5, -c.air * 5.0)
				n.visible = c.air < 4.0
			else:
				var f := minf(c.air / 0.9, 1.0)
				n.position = (c.from as Vector3).lerp(_perch(c.at), f) + Vector3(0, 2.2 * sin(PI * f), 0)
				if f >= 1.0:
					c.air = -1.0
			flap = sin(t * 22.0) * 0.9
		else:
			n.visible = not c.gone
			n.position = _perch(c.at) + Vector3(0, 0.05 * absf(sin(t * 3.0 + k)), 0)
			n.rotation.y = 0.6 * sin(t * 0.5 + k * 2.0) + k
			n.rotation.x = 0.35 * maxf(0.0, sin(t * 2.3 + k * 1.3))  # pecking
			if stage(site) == 1 and not c.gone and _near(PERCH[c.at], SHOO) and speed > 0.3:
				if speed < CREEP:
					_slow += delta
					if _slow > 0.7:
						_slow = -4.0
						_say("The crow looks at you, looks at the rice, and moves along six inches to make room. 'RUN at 'em,' shouts Jed. 'Tha's not visiting.'")
				else:
					c.from = n.position
					c.air = 0.0
					n.rotation.x = 0.0
					if c.hops >= 1:
						c.gone = true
						if left() == 0:
							_to(2)
							_pay(220, "agility", 600)
							_say("The last crow goes up shouting. Jed lets out a breath he has been holding since the thaw. '220 garlic,' he says, 'and tha can have the hat.' There is no hat. There is a crow where the hat was." + _tally())
					else:
						c.hops += 1
						c.at = _free()
						n.rotation.y = 0.0
		(n.get_node("L") as Node3D).rotation.z = -flap
		(n.get_node("R") as Node3D).rotation.z = flap
	if stage(site) >= 2:  # one of them has moved in on his head
		var n: Node3D = _parts.c0
		if _crow[0].air < 0.0 or _crow[0].air > 4.0:
			n.visible = true
			n.position = Vector3(0, 1.86, 0)
			n.rotation = Vector3(0, 0.5 * sin(t * 0.6), 0)
	elif stage(site) == 1 and left() < CROWS and not _near(Vector3(3, 0, 1), 40.0):
		_roost()


# ---------------------------------------------------------------- the pots

## How hot a pot is drawn: clay, then red, persimmon, yellow, white.
func _glow() -> void:
	var m: StandardMaterial3D = (_parts.pot as Node3D).get_meta("mat")
	var stops := [Color("#5A4A44"), Color("#8E2A20"), Color("#D2521F"), Color("#FF9A2E"), Color("#FFE9B0")]
	var at := clampf(heat, 0.0, 0.999) * 4.0
	var c: Color = (stops[int(at)] as Color).lerp(stops[int(at) + 1], at - int(at))
	m.albedo_color = c
	m.emission = c
	m.emission_energy_multiplier = 1.6 * heat
	(_parts.pot as Node3D).scale = Vector3.ONE if heat < 0.86 else Vector3(1.0 + (heat - 0.86) * 4.0, 1.0 - (heat - 0.86) * 4.5, 1.0 + (heat - 0.86) * 4.0)


func ripe() -> bool:
	return heat >= RIPE[0] and heat <= RIPE[1]


# ---------------------------------------------------------------- the eel

## Puts the baskets down at their places.
func _lay() -> void:
	for k in 3:
		(_parts["b%d" % k] as Node3D).position = _on(BASKETS[where[k]], 1.5)
		(_parts["b%d" % k] as Node3D).rotation = Vector3.ZERO


func _deal() -> void:
	shuffling = true
	dealt = true
	open_t = 1.6
	_swaps = ROUNDS[round_n][0]
	_swap = []
	_wait = 0.0
	_lay()


## The eel is always in the first basket; where that is, is the question.
func eel_at() -> int:
	return where[0]


func _shuffle(delta: float) -> void:
	var eel: Node3D = _parts.eel
	var first: Node3D = _parts.b0
	if open_t > 0.0:
		open_t -= delta
		eel.visible = open_t > 0.15
		eel.position = _on(BASKETS[where[0]], 1.5)
		first.position = _on(BASKETS[where[0]], 1.5) + Vector3(0, 0.75 * minf(open_t * 2.5, 1.0), 0)
		return
	eel.visible = false
	if not shuffling:
		return
	if _swap.is_empty():
		if _swaps <= 0:
			shuffling = false
			_lay()
			_say("'Where's she gone?' says Norman. He has his eyes shut, for fairness. 'Stand at a basket and say.'")
			return
		_swaps -= 1
		var a := randi() % 3
		_swap = [a, (a + 1 + randi() % 2) % 3]
		_wait = 0.0
	_wait += delta
	var f := minf(_wait / float(ROUNDS[round_n][1]), 1.0)
	for i in 2:
		var x0: float = BASKETS[where[_swap[i]]]
		var x1: float = BASKETS[where[_swap[1 - i]]]
		(_parts["b%d" % _swap[i]] as Node3D).position = _on(lerpf(x0, x1, f), 1.5 + (0.75 if i == 0 else -0.6) * sin(PI * f))
	if f >= 1.0:
		var was: int = where[_swap[0]]
		where[_swap[0]] = where[_swap[1]]
		where[_swap[1]] = was
		_swap = []


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	t += delta
	var h := _hero()
	var step := Vector2(h.x - _last.x, h.z - _last.z).length()
	var speed := step / delta if delta > 0.0 and step < 3.0 else 0.0
	_last = h
	if not JOBS.has(site):
		return
	var st := stage(site)
	match site:
		"crows":
			_crows(delta, speed)
		"pots":
			if st == 1:
				if heat >= 0.0 and _near(Vector3(1.6, 0, 0.3), 14.0):
					heat += delta / BAKE
				if heat >= 1.0:
					heat = -1.0
					(_parts.pot as Node3D).visible = false
					_say("The pot goes white, sighs, and is a puddle. 'Ashtray,' says Enid, and puts it with the others. There are a great many ashtrays. 'Say when you want another.'")
				_glow()
		"eel":
			_shuffle(delta)
		"pose":
			_posing(delta, step)
		"wedges":
			var man: Node3D = _parts.man
			man.rotation.z = 0.0
			man.position.x = 0.0 if st < 2 else 0.02 * sin(t * 0.7)
			if st == 1:
				for k in WEDGES.size():
					if not got.has(k) and _near(WEDGES[k], 1.3):
						got.append(k)
						_say("A wedge. (%d of %d.)" % [got.size(), WEDGES.size()] if got.size() < WEDGES.size() else "That is all five wedges. The monk would like them now, if it's all the same to you.")
						_show()
		"tea":
			_serving()
		"edge":
			_whet(delta, step)
		"flash":
			_signal(delta)


func _posing(delta: float, step: float) -> void:
	var fly: Node3D = _parts.fly
	fly.visible = pose_t > 3.0
	if stage(site) != 1:
		fly.visible = false
		return
	if not _near(PLINTH, 0.85):
		if pose_t > 0.0:
			pose_t = 0.0
			_say("You step down. 'And that's the nose off,' says Ambrose. 'Back up. From the start.'")
		return
	if step > 0.03 and pose_t > 0.6:
		pose_t = 0.0
		_say(["'You MOVED,' says Ambrose. A chip of stone goes past your ear. 'That was going to be your chin.'", "'Again,' says Ambrose. 'The mountain never fidgeted. Forty years, that mountain.'"][_held_still % 2])
		_held_still += 1
		return
	var was := pose_t
	pose_t += delta
	var top := transform.affine_inverse() * _hero()
	fly.position = top + Vector3(0.28 * cos(t * 3.0), 1.75 + 0.1 * sin(t * 5.0), 0.28 * sin(t * 3.0))
	if was < 0.6 and pose_t >= 0.6:
		_say("'Hold it. HOLD it,' says Ambrose. Tap, tap. 'Lovely. Don't breathe with your face.'")
	elif was < 4.0 and pose_t >= 4.0:
		_say("A fly arrives. It takes an interest in your nose. 'Don't you dare,' says Ambrose, to one of you.")
	elif pose_t >= POSE:
		_to(2)
		pose_t = 0.0
		_pay(240, "guard", 600)
		_say("'Done.' Ambrose stands back. It is a turnip with a sword. 'That's you,' he says, deeply moved. 'That's you to the LIFE.' He pays you 240 garlic for the use of your head." + _tally())
		_show()


func _serving() -> void:
	var mine: Node3D = _parts.mine
	(_parts.duck as Node3D).rotation.y = 0.5 + 0.3 * sin(t * 0.8)
	mine.visible = cup >= 0
	if cup < 0 or stage(site) != 1:
		return
	mine.position = transform.affine_inverse() * _hero() + Vector3(0, 1.25, 0) + (transform.basis.inverse() * Vector3(0.35, 0, 0))
	var at := -1
	for k in 3:
		if _near(GUESTS[k], 1.3):
			at = k
	if at < 0:
		_pad = -1
		return
	if at == _pad or served.has(at):
		return
	_pad = at
	if at != cup:
		_say([
			"The duck looks at %s, then at you. 'Black,' says the duck. It is the only word it has, and you have made it use it.",
			"You put %s in front of the stone fox. It does not drink it. It does not drink it so pointedly that you pick it up again.",
			"The bucket says nothing about %s. It says it in a very hurt way. The bucket has the red. The bucket has ALWAYS had the red.",
		][at] % CUPS[cup])
		return
	served.append(at)
	cup = -1
	_show()
	if served.size() < 3:
		_say(["The duck gets into the cup. It is, you now see, a bath.", "The fox does not move. When you look again the cup is empty, and it has not moved in quite another way.", "The bucket's hat dips a little over its tea. You find that you are pleased."][at])
		return
	_to(2)
	_pay(220, "cooking", 600)
	_say("All three are served. 'They're no trouble,' says Mrs Oolong. 'It's PEOPLE I can't abide. No offence. 220 garlic, and you can come back when you've stopped being one.'" + _tally())
	_show()


## How far round the sword the hero has run, in laps. Turning back undoes it; standing about or wandering off loses it.
func laps() -> float:
	return absf(turned) / TAU


func _whet(delta: float, step: float) -> void:
	var spark: Node3D = _parts.spark
	spark.visible = lapping and _idle < 0.2 and laps() > 0.05
	if not lapping:
		return
	var d := Vector2(_hero().x - piece_pos.x, _hero().z - piece_pos.z)
	var a := d.angle()
	if step < 6.0:
		var was := int(laps() + 0.02)
		turned += angle_difference(_ang, a)
		var now := int(laps() + 0.02)
		if now > was and now < LAPS:
			_say(["", "The sword starts to hum. 'ONE,' says Wilf, 'and keep it even!'", "'TWO! She's singing!' It is more of a moan. A bird falls out of the sky in two halves, both cross."][now] if now < 3 else "")
	_ang = a
	_idle = _idle + delta if step < 0.02 else 0.0
	spark.position = transform.affine_inverse() * Vector3(piece_pos.x + d.normalized().x * 1.9, _hero().y + 0.4 + 0.3 * absf(sin(t * 9.0)), piece_pos.z + d.normalized().y * 1.9)
	if d.length() > RING[1]:
		lapping = false
		_say("You have run off with the whetstone. 'ROUND it,' shouts Wilf, 'not AWAY from it!'")
	elif _idle > COLD:
		lapping = false
		_say("The edge has gone cold. 'You can't stop halfway up a sword,' says Wilf, wiping it down. 'Go again when you've got your puff.'")
	elif laps() >= LAPS - 0.02:
		lapping = false
		_to(2)
		_pay(250, "blade", 700)
		_say("Three times round without a stop. Wilf drops a hair on the edge. The hair falls in two, then so does the ground. 'That'll do him,' he says. '250 garlic. If he asks, I did it.'" + _tally())


func _signal(delta: float) -> void:
	var on := false
	if _sent >= 0.0:
		_sent += delta
		var k := int(_sent / (FLASH * 2.0))
		on = k < flashes and fmod(_sent, FLASH * 2.0) < FLASH
		if k >= flashes:
			_sent = -1.0
			answer = 0
			_quiet = 0.0
			_say("The lantern goes dark. 'Same back,' says Cyril. 'One press to a flash. Then leave it be, so they know we've done.'")
	elif flashes > 0 and stage(site) == 1:
		_quiet += delta
		on = answer > 0 and _quiet < 0.25
		if answer > 0 and _quiet > DONE_IN:
			if answer == flashes:
				msgs += 1
				flashes = 0
				if msgs >= 3:
					_to(2)
					_pay(240, "archery", 600)
					_say("'T!' says Cyril. 'W, H, A, no, I've dropped one. WHAT. They're saying WHAT.' He sits down. 'Nine years I've been sending them WHAT.' 240 garlic, and he would like to be alone with the lantern." + _tally())
				else:
					_say(SENT[msgs - 1] + " Ask him for the next.")
			else:
				_say("You sent %d. It was %d. Far away, somebody lights a much bigger fire. 'That's torn it,' says Cyril. 'Again, before they come over.'" % [answer, flashes])
				flashes = 0
	(_parts.lit as Node3D).visible = on
	(_parts.dark as Node3D).visible = not on


# ---------------------------------------------------------------- a press

func use() -> void:
	if TALK.has(site):
		var lines: Array = TALK[site][6]
		_say(lines[_n % lines.size()])
		_n += 1
		return
	var st := stage(site)
	match site:
		"crows":
			if st == 0:
				_to(1)
				_roost()
				_say("'T'scarecrow's on his break,' says Jed, arms out, not moving. 'I'm covering. Only they've twigged I'm not him. Get them crows off: RUN at 'em. They'll settle again the once. Then they go.'")
			elif st == 1:
				_say("'%d of 'em yet,' says Jed, out of the side of his mouth. 'Run at 'em! Walk and they think it's a queue.'" % left())
			else:
				_say("'Is it still up there?' says Jed. The crow on his head looks at you, and shakes it. 'No,' you say.")
		"pots":
			if st == 0:
				_to(1)
				heat = 0.0
				_say("'Hold this,' says Enid. It is on fire. 'You want it the colour of a ripe PERSIMMON. Red's raw. Yellow's late. White's a puddle. Say when, and I'll have it out. Three good ones.'")
			elif st == 1:
				if heat < 0.0:
					heat = 0.0
					_say("In goes another. 'The PERSIMMON,' says Enid. 'You've seen one. You've had a childhood.'")
				elif ripe():
					pots += 1
					heat = 0.0
					if pots >= 3:
						_to(2)
						_pay(230, "smithing", 600)
						_say("Three. Enid holds the last one to the light, turns it, and nods. 'That's a pot,' she says. It is the nicest thing she has ever said. 230 garlic, still warm." + _tally())
					else:
						_say(["'THAT's a pot.' It goes on the plank. 'Two more, and don't get clever.'", "'And another. You've an eye.' She looks. 'Two, even. One more.'"][pots - 1])
				elif heat < RIPE[0]:
					heat = 0.0
					_say("'Raw,' says Enid. She folds it in half, without effort, and puts in another. 'Wait for the persimmon.'")
				else:
					heat = 0.0
					_say("'Late.' It comes out leaning. 'That's a vase for somebody you don't like,' says Enid, and puts in another. 'Sooner.'")
				_show()
				return
			else:
				_say("'Shop's shut,' says Enid. 'I've three pots. What would I do with four?'")
			_show()
		"eel":
			if st >= 2:
				_say("All three baskets are empty. 'She's learnt to do it herself now,' says Norman. Something in his hood is smiling, and it is not Norman.")
			elif shuffling or open_t > 0.0:
				_say("'Eyes on the baskets,' says Norman. 'Never mind me. I'm the distraction.'")
			elif st == 0:
				_to(1)
				round_n = 0
				where = [0, 1, 2]
				_deal()
				_say("'I've three baskets and one eel,' says Norman, 'and she will not stay put. Watch which she's in. Then stand at it and tell me. Three times, and I'll believe one of us has a brain.'")
			else:
				var at := -1
				for k in 3:
					if _near(_on(BASKETS[k], 2.4), 0.75):
						at = k
				if not dealt:
					_deal()
					_say("'Watch her,' says Norman, and off they go.")
				elif at < 0:
					_say("'Stand at a basket,' says Norman, 'and say. Don't point. It's rude to an eel.'")
				elif at != eel_at():
					_deal()
					_say("Up goes the basket. There is a boot in it. 'That's my other boot,' says Norman, pleased. 'Wrong, though. Watch her again.'")
				else:
					round_n += 1
					if round_n >= ROUNDS.size():
						_to(2)
						open_t = 2.5
						_pay(240, "fishing", 700)
						_say("There she is. 'Three for three,' says Norman. '240 garlic.' He lifts all the baskets to pack up. The eel is not in any of them. You both look at your boots." + _tally())
					else:
						_deal()
						_say(["'There she is! Luck,' says Norman. 'Quicker, then.'", "'Hm,' says Norman. He takes his gloves off. 'Right. No more nice Norman.'"][round_n - 1])
		"pose":
			if st == 0:
				_to(1)
				_say("'Forty years on the big one,' says Ambrose, nodding up at the giant, 'and I've clean forgotten who it's of. I want something small, with a face that stops still. Up on the round stone. And don't MOVE.'")
			elif st == 1:
				_say("'On the round stone,' says Ambrose, chisel up. 'And stop. Ten breaths. A rock can do it.'")
			else:
				_say("'People come from all over to see it,' says Ambrose, of the turnip. Nobody is here. 'They're very quiet about it.'")
		"wedges":
			if st == 0:
				_to(1)
				got = []
				_say("'Can't stop,' says the monk, both hands on the pagoda. 'If I let go it falls. Thirty years. There were five WEDGES to hold it, and some fool kicked them about the yard. I was very angry at the time. Fetch them, would you?'")
				_show()
			elif st == 1:
				if got.size() < WEDGES.size():
					_say("'%d to find,' says the monk, through his teeth. 'They've a red knob on. Round the yard, all about. I've a lovely view of this one wall.'" % (WEDGES.size() - got.size()))
				else:
					_to(2)
					_pay(260, "guard", 600)
					_say("In go the wedges. The monk counts three and lets go. The pagoda does not fall. He looks at his hands. He puts them back on the wall. 'You go on,' he says. 'I'll just see it's settled.' 260 garlic." + _tally())
					_show()
			else:
				_say("'It's quite safe now,' says the monk, leaning on it. 'I just wouldn't know what to do with my arms.'")
		"tea":
			if st == 0:
				_to(1)
				served = []
				cup = 1
				_say("'You've two hands, you'll do,' says Mrs Oolong. 'The DUCK has the black. The FOX has the green. The BUCKET has the red, and don't stare, it's been through a lot. That's the green you're holding.'")
			elif st == 1:
				if cup >= 0:
					_say("'That's %s,' says Mrs Oolong. 'Duck, black. Fox, green. Bucket, red. It isn't chess.'" % CUPS[cup])
				else:
					for k: int in [1, 2, 0]:
						if not served.has(k):
							cup = k
							break
					_pad = -1
					_say("'Next. That's %s,' says Mrs Oolong, 'and you know whose that is.'" % CUPS[cup])
			else:
				_say("'Full up,' says Mrs Oolong. The duck is asleep in its cup. The bucket has a book.")
			_show()
		"edge":
			if st >= 2:
				_say("'Don't touch it,' says Wilf. 'Don't point at it either. I pointed at it Tuesday.' He is wearing one glove, and has nine of the other thing.")
			elif lapping:
				_say("'Don't STOP,' says Wilf. 'Round! Round!'")
			else:
				if st == 0:
					_to(1)
					_say("'He's coming back for it Thursday,' says Wilf. Who? 'Whose sword do you THINK it is?' You both look up. 'He'll want an edge on. Take this stone and run it round: three times about the blade, and no stopping, or it goes cold.'")
				else:
					_say("'Three times round,' says Wilf, handing you the stone, 'and no stopping.'")
				lapping = true
				turned = 0.0
				_idle = -3.0
				_ang = Vector2(_hero().x - piece_pos.x, _hero().z - piece_pos.z).angle()
		"flash":
			if st >= 2:
				_say("The lantern flashes. Cyril flashes back. The lantern flashes. 'He says WHAT,' says Cyril, happily. 'He's a lovely talker.'")
			elif _sent >= 0.0:
				_say("'Shh,' says Cyril. 'Count.'")
			elif flashes == 0:
				if st == 0:
					_to(1)
					_say("'There's a light over there that talks,' says Cyril. 'Nine years. This lantern shows what it sends. I can't count and hold the pencil. You count the FLASHES and send the same back, and I'll write.'")
				flashes = [3, 5, 4, 2, 6][(msgs * 2 + randi() % 2) % 5]
				_sent = -0.0
				answer = 0
			else:
				answer += 1
				_quiet = 0.0
