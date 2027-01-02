extends "res://land/folk.gd"
## One of the happenings' places (play_doings.gd): while it goes on (`what` is "on"), what is done there; afterwards what it has
## become ("1", "2") or the little that is left where nobody helped ("0"). docs/DOINGS.md tells each of them. Drawn with
## folk.gd's shapes and the pieces of doing_parts.gd; everything is in the place's own metres, its front toward +z.

const Mats := preload("res://scripts/mats.gd")
const Parts := preload("res://land/doing_parts.gd")
const Solids := preload("res://scripts/solids.gd")
const WOOD := Color("#6E5440")
const PALE := Color("#A98E62")
const SOOT := Color("#2A2733")
const GLOW := Color("#FFB347")
## id: [the name of whoever is there, their figure, where they stand, the line as the hero comes up, and again the second time]
const WHO := {
	"cart": ["Percy, a pedlar", "horace", Vector2(-1.9, 1.3), "A cart by the road, leaning like it's listening. 'Have you seen a wheel?' shouts the pedlar. 'Round. Went that way. I'd have gone, but I'm holding up the rest.'",
		"It's Percy's cart again, leaning the other way. 'OTHER wheel,' he shouts. 'It got jealous.'"],
	"boats": ["Ma Tallow", "pegg", Vector2(-8.6, 1.4), "Little lit boats are coming down the river. 'Get them in!' calls a woman on the bank. 'I've floated off the bills, and the wife next door says it's only the PAID ones you float!'",
		"Lit boats on the river again. 'It's the rates this time,' calls Ma Tallow. 'There's more of 'em. And they've got a move on.'"],
	"fire": ["Bernard, whose roof it is", "villager2", Vector2(-1.6, 1.2), "There is smoke over the farm. 'Water's in the paddy!' shouts a man in the road. 'We had a bucket line. It's turned into a queue.'",
		"The farm is on fire again. 'I know how it looks,' says Bernard. 'I were only showing somebody how it started.'"],
	"troupe": ["Mr Punt, of Punt's Puppets", "scrawl", Vector2(-3.4, 2.6), "A puppet stage has blown down by the road, and its cloths have got away over the field. 'That's the sky, the curtain and the sea!' cries the puppet man. 'You have to JUMP for them. They've been up in the world.'",
		"The wind has had Punt's stage again. 'Higher this time,' says Mr Punt. 'They've had notices.'"],
	"toll": ["Desmond, toll keeper", "gideon", Vector2(2.2, 6.4), "A man stands at the canal with a toll box. He has no bridge. 'One garlic to cross,' he says. You both look at the bridge next door. 'That's the FREE one,' he says. 'Planks are there. I'm management.'",
		"Three planks have gone out of Desmond's bridge. 'A goose,' he says. 'It didn't have the toll.'"],
	"fox": ["Brother Vic", "enoch", Vector2(-2.0, 1.6), "The stone fox has gone from the roadside shrine. There are prints. 'It doesn't like being looked for,' says the monk. 'Or rather, it does, and you've to not let on.'",
		"The fox is off its plinth again. 'It had such a nice time with you,' says Brother Vic, tightly."],
	"parade": ["A lantern, out", "", Vector2(0, 1.5), "Something small is sitting in the dark by the road, and something smaller is patting it. It is a lantern, and it has gone out. Nobody in the party has hands. There is a candle burning back in the trees.",
		"They are stuck by the road again. There are more of them. The lantern looks at its feet."],
	"rope": ["Walter, anchor man", "villager2", Vector2(-2.6, 1.2), "A rope comes over a wall, and a man has hold of this end. 'Tug of war,' he says. 'Us and them over there. It's been nil nil since my grandad. Nobody's seen 'em. They're STRONG, mind.'",
		"The rope is over the wall again. 'They want a rematch,' says Walter. 'They've not said so. It's just gone very tight.'"],
	"cheese": ["Dolly Curd, cheesemaker", "ada", Vector2(0, 0.4), "A whole cheese is going round and round a woman in a field. 'It got out,' she says. 'I've been stood here since Tuesday. I daren't move, I'm what it goes ROUND.'",
		"The cheese is out again, and it has been practising. 'It's matured,' says Dolly Curd."],
}
const TALKED := {
	"cart1": ["'Everything must go,' says Percy. 'I can't say it does.'", "'Good wheel, that,' says Percy. 'I've asked it to speak to the other one.'"],
	"cart2": ["'I took the wheels off,' says Percy. 'They kept putting ideas in its head. It's a shop now.'", "'Location, they say,' says Percy. 'I say, WHERE? And they say, that's it, that's the one.'", "'I do miss the road,' says Percy. It is four paces off. He waves to it."],
	"boats1": ["'They can stop, them stones,' says Ma Tallow. 'I've told the council they were always there. They've found the form that says so.'", "'I pay a bit off each,' says Ma Tallow, 'and then I float it. It's a system.'"],
	"boats2": ["'They come of an evening now, folk, to float their bills,' says Ma Tallow. 'I charge them. I give them a bill.'", "'Pretty, isn't it?' says Ma Tallow. 'That big one's the roof.'", "'Somebody downriver has written to say thank you for the letters,' says Ma Tallow. 'They've started paying some.'"],
	"fire1": ["'I've a bell now,' says Bernard. 'So next time everybody can know at once, and stand about sooner.'"],
	"fire2": ["'I watch from up there nights,' says Bernard. 'You can see everything. There's nowt. It's LOVELY.'", "'Somebody has to keep an eye out,' says Bernard. 'I've had it pointed out who for.'"],
	"troupe1": ["'The whole house wept,' says Mr Punt. 'He'd sat on his hat.'", "'We play at dusk,' says Mr Punt. 'In daylight you can see my knees.'"],
	"troupe2": ["'A roof!' says Mr Punt. 'In all my years it has never rained so far away.'", "'The dragon is a sleeve,' says Mr Punt. 'Please don't tell him. We open at dusk.'", "'They want a happy ending,' says Mr Punt. 'I've told the dragon. He's ever so good about it.'"],
	"toll1": ["'I'd let you off,' says Desmond, 'but then where would it end? Over there, I suppose. That's the other thing about a bridge.'", "'It's a toll bridge now,' says Desmond. 'Before, it was just a toll. People said that was the worst half.'"],
	"toll2": ["'They come from both ends now,' says Desmond. 'I've to look two ways. I'm thinking of taking on a lad.'", "'There's a goose comes over,' says Desmond. 'It pays. We don't speak.'", "'People say it's only a bridge,' says Desmond. 'I say, take it away, then, and look at me.'"],
	"fox1": ["'It's been as good as gold,' says Brother Vic. 'Stone, really. But good.'", "'We don't say walked off,' says Brother Vic. 'We say it was OUT.'"],
	"fox2": ["'It has its own door now,' says Brother Vic. 'It doesn't use it. It looks at it. It likes to know.'", "'It goes round of a night,' says Brother Vic. 'I hear it. Click, click, click. Then a hen stops.'", "'People leave it tofu,' says Brother Vic. 'I've never liked to say who eats it.'"],
	"rope1": ["'One nil,' says Walter. He has said it to everybody. He has said it to the wall.", "'I did look over once,' says Walter. 'There's a wall.'"],
	"rope2": ["'I had them put benches in,' says Walter, 'for the crowd.' You both look at the benches. 'They're away fans,' he says.", "'They put a garlic over, now and then,' says Walter. 'Good losers. Or they're lobbing it at us.'", "'I'll be sorry if we ever meet them,' says Walter. 'They might be nice.'"],
	"cheese1": ["'It's calmer on its side,' says Dolly Curd. 'They can't see the hills.'", "'You don't cut a cheese like that,' says Dolly Curd. 'You ask it.'"],
	"cheese2": ["'It's up there where it can see out,' says Dolly Curd. 'It was only ever that.'", "'Folk ask is it strong,' says Dolly Curd. 'I say, it did nine miles an hour.'", "'There's a small one coming on round the back,' says Dolly Curd. 'I've kept it square.'"],
}
const BIRD := [Vector3(7, 9, 0), Vector3(5, 11, 1), Vector3(6, 10, 2.3), Vector3(4.5, 12, 3.6), Vector3(7.5, 11, 4.9)]
# the cart
const WHEEL := Vector2(-13.5, 17.5)
const HOLD := [5.0, 8.0]     # seconds the cart must be held up, the first time and the second
# the boats
const STONES := [Vector2(-5.2, 0.3), Vector2(-3.5, -0.3), Vector2(-1.75, 0.3), Vector2(0, -0.3), Vector2(1.75, 0.3), Vector2(3.5, -0.3), Vector2(5.2, 0.3)]
const DRIFTS := [-0.87, 0.87, -2.6, 2.6, 0.87, -0.87, 2.6, -2.6]
const FLEET := [6, 8]
const WANTED := [4, 6]
const KNOTS := [1.7, 2.3]
# the fire: the farm and its paddy (regions.json), and where its roof burns, in the farm's metres
const FARM := Vector3(44, 20, 122)
const PADDY := Vector2(31, 125)
const FLAMES := [Vector3(-2.6, 3.4, 3.2), Vector3(2.4, 3.3, 3.3), Vector3(4.3, 4.2, 0.2), Vector3(1.6, 3.3, -3.3), Vector3(-2.4, 3.4, -3.3)]
const FARM_SIDE := [Vector3.ZERO, Vector3(0.95, -0.15, 0.1), Vector3(-0.9, -0.15, -0.1)]
const SPREAD := [14.0, 10.0]
# the troupe's cloths: where each begins, and how high it hangs
const CLOTHS := [Vector2(7, 8), Vector2(-10, -4), Vector2(3, -13), Vector2(12, -5)]
const HIGH := [2.7, 3.7]
# the toll
const PILE := Vector2(-7.5, 6.6)
const DECK := 0.75
# the fox: where it hides, one after another
const DENS := [Vector2(-15, -15), Vector2(11, -19), Vector2(-21, 2)]
const LOOKS := [[2.6, 1.5], [1.7, 1.6]]  # seconds it looks away, and back
# the parade: the candle, and the way they go (on the land)
const CANDLE := Vector2(17, -14)
const WAY := [Vector2(-88, 1.4), Vector2(-104, -1.0), Vector2(-122, -4.4), Vector2(-150, -10), Vector2(-166, -11)]
const TAPER := 16.0
const PACE := 1.7

# the rope: heaves to win it, how long it hangs slack, and how long it is tight
const HEAVES := [4, 6]
const SLACK := [1.9, 1.5]
const TIGHT := 1.5
# the cheese: how far out it goes round, how fast after each stop, and how long it takes to see somebody waiting for it
const ROUND := 7.0
const ROLLS := [[5.0, 6.0, 7.0], [6.0, 6.8, 7.6, 8.4]]
const SEES := 1.3

var man: RefCounted          # play_doings.gd
var what := ""
var full := false
var ents: Array = []
var solids: Array = []
var hard := 0                # the second time it is harder
var step_n := 0              # how far the work has got
var carry: Node3D            # what the hero has in hand
var clock := 0.0
var speed := 0.0
var _keys: Array = []
var _sign_n: Node3D
var _puff_n: Array = []
var _rows: Array = []        # the boats, the flames, the cloths, the prints, the marchers
var _spot := Vector3.ZERO
var _spoke := 0


func setup(by: RefCounted, id: String, now: String) -> void:
	man = by
	ow = man.ow
	site = id
	what = now
	hard = mini(man.stage(id), 1)
	var s: Array = man.SITES[id]
	position = Toff._at(s[0].x, s[0].y)
	if id in ["boats", "toll"]:
		position.y = 0.0  # over water: its heights are the land's own
	rotation.y = deg_to_rad(s[1])
	ow.add_child(self)
	_last = _hero()
	if what == "on":
		_mark_sky()


func _process(_delta: float) -> void:
	pass  # play_doings.gd steps it: not in a duel, nor under an open page


func _notification(why: int) -> void:
	if why == NOTIFICATION_PREDELETE:
		for k: String in _keys:
			Parts.let_go(k)


# ---------------------------------------------------------------- shapes

func _piece(key: String, at := Vector3.ZERO, yaw := 0.0, on: Node3D = null, big := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Parts.mesh("d_" + key)
	_keys.append("d_" + key)
	m.material_overlay = Kit.tree_hull(m.mesh)
	m.position = at
	m.rotation.y = yaw
	m.scale = Vector3.ONE * big
	m.visibility_range_end = 110.0
	(self if on == null else on).add_child(m)
	return m


## One colour, whatever the light: smoke and flame are drawn, not lit.
static func _flat(c: Color) -> Material:
	return Mats.std({"albedo_color": c, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})


func _node(at := Vector3.ZERO, on: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = at
	(self if on == null else on).add_child(n)
	return n


## A solid box, its foot and top over the land's zero.
func _wall(at: Vector2, w: float, d: float, top: float, low := -INF, rise := 0.0) -> void:
	var g := transform * Vector3(at.x, 0, at.y)
	solids.append(Solids.box(g.x, g.z, rotation.y, w, d, low, top, rise))


func _stump(at: Vector3, r: float, top := 9.0) -> void:
	var g := transform * at
	solids.append([g.x, g.z, 1.0, 0.0, r + Solids.BODY, 0.0, -INF, g.y + top, 0.0, r + Solids.BODY])


func _ent(at: Vector3, label: String, verb: String, use_: Callable, high := 2.3) -> Dictionary:
	var e := {"id": "doing_%s%d" % [site, ents.size()], "type": "spot", "verb": verb, "pos": transform * at, "label": label, "height": high, "node": self, "use": use_}
	ents.append(e)
	return e


## Whoever is there, and what E does before them.
func _person(at := Vector2.INF, turned := PI) -> void:
	var w: Array = WHO[site]
	var p: Vector2 = w[2] if at == Vector2.INF else at
	var g := _on(p.x, p.y)
	_parts["man"] = _fig(w[1], g, turned)
	_stump(g, 0.35)
	_ent(g, w[0], "TALK", use)


## Far over the place: the sign that says something is going on.
func _mark_sky() -> void:
	_sign_n = _node()
	match site:
		"cart":
			for k in 5:
				var b := _bird()
				b.reparent(_sign_n, false)
				b.scale = Vector3.ONE * 2.6
		"troupe", "cheese":
			var kite := _node(Vector3(0, 15, 0), _sign_n)
			_bx(Vector3.ZERO, Vector3(2.0, 2.0, 0.06), Toff.RED, kite).rotation.z = PI * 0.25
			_bx(Vector3(0, 0.5, 0.05), Vector3(0.9, 0.9, 0.04), Toff.PAPER, kite).rotation.z = PI * 0.25
			for k in 5:
				_bx(Vector3(0, -2.3 - 0.9 * k, 0), Vector3(0.6, 0.24, 0.05), Toff.PAPER if k % 2 else Toff.RED, kite)
		"toll", "rope":
			_cyl(_on(3.0, 6.6), 0.09, 11.0, WOOD, _sign_n, 0.05, 6)
			_bx(_on(4.3, 6.6) + Vector3(0, 9.0, 0), Vector3(2.5, 1.7, 0.05), Toff.RED, _sign_n)
			_bx(_on(4.3, 6.6) + Vector3(0, 9.55, 0), Vector3(1.0, 0.5, 0.1), Toff.PAPER, _sign_n)
		_:
			var c: Color = {"fox": Toff.JADE}.get(site, GLOW)
			for k in 18 if site == "fire" else 8:
				if site == "boats":  # paper lanterns let go into the air
					var lamp := _node(Vector3.ZERO, _sign_n)
					_put(_shape("sky lamp", func() -> Mesh:
						var m := CylinderMesh.new()
						m.bottom_radius = 0.26
						m.top_radius = 0.42
						m.height = 0.9
						m.radial_segments = 6
						m.rings = 1
						return m), Vector3.ZERO, c, lamp, 2.0)
					_cyl(Vector3(0, -0.5, 0), 0.28, 0.1, Toff.RED, lamp, -1.0, 6)
					_cyl(Vector3(0, 0.45, 0), 0.43, 0.12, Toff.PAPER, lamp, 0.3, 6)
					continue
				if site == "fire":
					_piece("smoke", Vector3.ZERO, k * 1.3, _sign_n).material_override = _flat(Color("#3B3F56") if k % 3 else Color("#565C78"))
					continue
				_ball(Vector3.ZERO, {"fox": 0.24, "parade": 0.16}[site], c, _sign_n, Vector3.ONE, 2.0)
	for m in _sign_n.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 240.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _wave() -> void:
	var l := _sign_n.get_children()
	match site:
		"cart":
			for k in 5:
				var a: float = t * 0.8 + BIRD[k].z
				l[k].position = Vector3(cos(a) * BIRD[k].x, BIRD[k].y + sin(t + k), sin(a) * BIRD[k].x)
				l[k].rotation.y = -a + PI
				l[k].get_node("L").rotation.z = sin(t * 7.0 + k) * 0.7
				l[k].get_node("R").rotation.z = -sin(t * 7.0 + k) * 0.7
		"troupe", "cheese":
			l[0].position = Vector3(2.0 * sin(t * 0.6), 15 + sin(t * 1.3), 0)
			l[0].rotation = Vector3(0, 0.5 * sin(t * 0.5), 0.25 * sin(t * 1.1))
		"toll", "rope":
			l[1].rotation.y = 0.2 * sin(t * 1.7)
		_:
			var from := Vector3.ZERO
			if site == "fire":
				from = transform.affine_inverse() * _farm(Vector3(1.0, 5.0, 0))
			elif site == "boats":
				from = Vector3(-8, 2, 0)
			for k in l.size():
				var f := fmod(t * (0.07 if site == "fire" else 0.04) + k / float(l.size()), 1.0)
				var a := f * 7.0 + k
				var wide: float = {"fire": 2.0 * f, "boats": 1.6, "fox": 1.3, "parade": 3.5}[site]
				l[k].position = from + Vector3(cos(a) * wide + (6.0 * f * f if site == "fire" else 0.0), f * {"fire": 24.0, "boats": 15.0, "fox": 13.0, "parade": 6.0}[site] + 1.0, sin(a) * wide)
				l[k].scale = Vector3(1.0, 0.8, 1.0) * ((0.7 + 2.1 * f) * minf(1.0, (1.0 - f) * 4.0) if site == "fire" else sin(PI * f) + 0.02)


func puff() -> void:
	for k in 9:
		var b := _ball(Vector3.ZERO, 0.7, Color("#D8D8E2"))
		b.set_meta("a", TAU * k / 9.0)
		_puff_n.append(b)
	clock = 0.0


## The hero may take this up: it goes over their head until put down.
func _take(n: Node3D) -> void:
	carry = n
	Sfx.ui("pickup")


func _drop(words := "") -> void:
	if carry != null:
		carry.queue_free()
		carry = null
	if words != "":
		_say(words)


func came_down() -> void:
	if carry != null and full and what == "on":
		if site == "fire":
			_drop("Most of that went up your sleeve. (Jumping spills it. So does a full sprint.)")
		elif site == "parade":
			_drop("You land, and the flame does not. The candle is still burning.")


func _win(gold: int, skill: String, xp: int, words: String) -> void:
	_pay(gold, skill, xp)
	Sfx.ui("quest")
	_say(words)
	man.over(true)


## Once a day.
func _today() -> bool:
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	var r: Dictionary = man.row(site)
	if int(r.get("day", 0)) == day:
		return false
	r["day"] = day
	return true


func tell() -> void:
	_say(WHO[site][3 + hard])


func missed() -> void:
	if _near(Vector3.ZERO, 60.0):
		_say({"cart": "Percy has gone for help, which is to say he has gone.", "boats": "The last boat goes under the bridge. Somebody downstream is about to have a lot of bills.", "fire": "The farm has put itself out, a bit ashamed.",
			"troupe": "Punt's Puppets have packed up what they could catch.", "toll": "Desmond has put up a sign and gone home. By the long way.", "fox": "The prints go off into the trees, and do not hurry.", "rope": "Walter has tied his end to a tree. It's a draw.", "cheese": "The cheese has gone over the hill. Dolly Curd has gone after it, walking backwards, out of habit.", "parade": "The little lantern has been left at the roadside. The rest have gone home by feel."}[site])


# ---------------------------------------------------------------- what stands there

func fill() -> void:
	full = true
	call("_%s_%s" % [site, "on" if what == "on" else "left"])
	if what == "0":
		ents.clear()


## A couple of cloths on two poles over the stall, a booth or a boat's stand.
func _awning(at: Vector3, w: float, cloth: Color) -> void:
	for s in [-1.0, 1.0]:
		_cyl(at + Vector3(s * w * 0.5, 0, 0), 0.05, 2.4, WOOD, null, -1.0, 6)
	for k in 4:
		var b := _bx(at + Vector3(w * (k - 1.5) * 0.25, 2.3, 0), Vector3(w * 0.25, 0.05, 1.8), cloth if k % 2 == 0 else Toff.PAPER)
		b.rotation.x = 0.22


func _lamp_post(at: Vector3, lit := true) -> void:
	_cyl(at, 0.06, 1.9, WOOD, null, -1.0, 6)
	_cyl(at + Vector3(0, 1.9, 0), 0.24, 0.08, SOOT, null, 0.05, 8)
	_ball(at + Vector3(0, 1.68, 0), 0.19, GLOW if lit else Color("#7D735F"), null, Vector3(1, 1.2, 1), 2.0 if lit else 0.0)


# -- the cart

func _cart_body(tilt: float) -> void:
	var c := _node(_on(0, 0) + Vector3(0, 0.5, 0))
	_piece("cart", Vector3.ZERO, 0.0, c)
	_piece("wheel", Vector3(0, 0, -0.8), 0.0, c)
	c.rotation.x = tilt
	_parts["cart"] = c
	_wall(Vector2(0, 0), 2.5, 1.5, position.y + 1.1)


func _cart_on() -> void:
	_cart_body(0.34)
	_person()
	for k in 3:
		_pot(_on(1.6 + 0.5 * k, 1.5 + 0.3 * (k % 2)), [Toff.INDIGO, Toff.PINE, Toff.RED][k], false).rotation.z = 1.3 * (k % 2)
	for k in 9:  # the rut it went off in
		var f := (k + 1) / 10.0
		var p := Vector2(0.6, 1.6).lerp(WHEEL, f) + Vector2(1.3 * sin(f * 9.0), 0)
		_bx(_on(p.x, p.y) + Vector3(0, 0.0, 0), Vector3(0.14, 0.03, 0.9), SOOT).rotation.y = -0.7
	_parts["wheel"] = _piece("wheel", _on(WHEEL.x, WHEEL.y) + Vector3(0, 0.3, 0), 0.5)
	(_parts.wheel as Node3D).rotation.x = -1.1
	_parts["mark"] = _cyl(_on(0, 1.55), 0.55, 0.03, GLOW, null, -1.0, 12)
	(_parts.mark as Node3D).visible = false


func _cart_left() -> void:
	match what:
		"0":
			_piece("wheel", _on(1.0, 0.4) + Vector3(0, 0.1, 0)).rotation.x = -1.45
			for k in 2:
				_pot(_on(0.1 - 0.7 * k, 0.8), [Toff.PINE, Toff.RED][k], false).rotation.z = 1.4
		"1":
			_cart_body(0.0)
			_piece("wheel", _on(0, 0.8) + Vector3(0, 0.5, 0))
			_awning(_on(0, 1.5), 3.4, Toff.RED)
			_sign(_on(2.4, 1.9), "GOODS", -0.3)
			_person()
			_ent(_on(0.6, 1.1), "Something in a bag, 30 garlic", "BUY", _buy, 1.9)
		"2":
			_piece("shop", _on(0, -0.3))
			_wall(Vector2(0, -0.3), 4.6, 3.2, position.y + 0.18)
			_wall(Vector2(0, 0.25), 3.6, 0.6, position.y + 1.03)
			_wall(Vector2(0, -1.4), 4.0, 0.2, position.y + 2.3)
			_wall(Vector2(0, -0.3), 5.0, 3.6, position.y + 2.5, position.y + 2.3, 1.2)
			_piece("wheel", _on(-2.75, 0.9) + Vector3(0, 0.5, 0), 0.0).rotation.x = -0.15
			_person(Vector2(-1.3, 2.0))
			_ent(_on(0.9, 1.2), "Something in a bag, 30 garlic", "BUY", _buy, 1.9)


func _buy() -> void:
	if int(Run.data.gold) < 30:
		_say("'Thirty garlic,' says Percy. You show him what you have. 'That's not a price,' says Percy. 'That's a cry for help.'")
		return
	if not _today():
		_say("'One a day,' says Percy. 'I've to have something to look forward to.'")
		return
	var bags: Array = [["oak_log", 6], ["marigold", 5], ["copper_nails", 3], ["red_thread", 4], ["herring", 5]] if what == "1" else [["hide", 7], ["tonic", 1], ["iron_rivets", 2], ["meal_parkin", 1], ["bogroot", 5], ["rook_feather", 2]]
	var b: Array = bags.pick_random()
	Run.data.gold = int(Run.data.gold) - 30
	Run.add_mat(b[0], b[1])
	Run.save()
	Sfx.ui("coin")
	_say("You open the bag. %s, %d of it. 'I KNEW that's where I'd put it,' says Percy." % [Content.dict("crafting", "materials")[b[0]].name, b[1]])


func _cart_step(delta: float) -> void:
	var c: Node3D = _parts.cart
	if step_n == 0:
		if carry == null and _near(_on(WHEEL.x, WHEEL.y), 1.5):
			_take(_parts.wheel)
			_say("One wheel. It is heavier than it looks, and it wants to go the other way.")
		elif carry != null and _near(_on(0, 1.5), 1.8):
			carry = null
			step_n = 1
			_parts.wheel.transform = Transform3D(Basis.IDENTITY, _on(1.5, 1.3) + Vector3(0, 0.5, 0))
			_say("'Now somebody has to hold it UP,' says Percy, and looks at the sky, and then at you. Stand on the mark and don't budge.")
			clock = 0.0
	elif step_n == 1:
		var on := _near(_on(0, 1.55), 0.8) and speed < 0.4
		(_parts.mark as Node3D).visible = not on
		if on:
			var was := int(clock * 1.5)
			clock += delta
			if int(clock * 1.5) != was:
				Sfx.ui("craft", -14.0)
		elif clock > 0.5:
			clock = 0.0
			_say("You let go. Everything in the cart says what it thinks of you. 'From the top,' says Percy.")
		c.rotation.x = lerpf(c.rotation.x, 0.0 if on else 0.34, minf(delta * 6.0, 1.0))
		if clock >= HOLD[hard]:
			_win(180 + 60 * hard, "smithing", 500, "The wheel is on. 'If ever you want anything,' says Percy, 'I'll be here. I'm not risking moving it.'" if hard == 0
				else "The wheel is on. Percy looks at it for a while. Then he takes all four off, and there were only two. 'Right,' he says. 'It's a shop.'")


# -- the boats

func _stones() -> void:
	for k in STONES.size():
		var s: Vector2 = STONES[k]
		_cyl(Vector3(s.x, -1.9, s.y), 0.66, 1.72, Toff.GRIT if k % 2 else Toff.GRIT_LIT, null, 0.55, 9)
		_stump(Vector3(s.x, 0, s.y), 0.55, -0.18)


func _boats_on() -> void:
	_stones()
	_person(Vector2.INF, -PI * 0.5)
	for k in int(FLEET[hard]):
		_rows.append([_piece("boat", Vector3(0, -9, 0)), 0])
	clock = -4.0


func _boats_left() -> void:
	match what:
		"0":
			_piece("boat", _on(-6.3, 1.5) + Vector3(0, 0.06, 0), 0.9).rotation.z = 0.4
			return
		"1":
			_lamp_post(_on(-7.2, 1.2))
			_lamp_post(_on(7.0, 1.2))
			_person()
		"2":
			_piece("landing", Vector3(-8.0, 0.55, 0.5), 0.0)
			_wall(Vector2(-6.95, 0.5), 4.3, 2.1, 0.68)
			for s in [-1.0, 1.0]:
				_stump(Vector3(-9.25, 0, 0.5 + 1.25 * s), 0.15, 3.4)
			_lamp_post(_on(6.6, 1.3))
			_lamp_post(_on(8.6, -1.0))
			for k in 5:
				_rows.append([_piece("boat", Vector3(-3.6 + 1.3 * k, 0, 2.6 + 0.9 * (k % 3))), 0])
			_person(Vector2(-10.6, 2.6), -PI * 0.5)
	_stones()


func _boats_step(delta: float) -> void:
	clock += delta
	if what != "on":
		for k in _rows.size():
			_rows[k][0].position.y = Land.WATER_Y + 0.05 * sin(t * 1.3 + k)
			_rows[k][0].rotation.y = 0.5 * sin(t * 0.3 + k)
		return
	if not _near(Vector3.ZERO, 26.0) and clock < 0.0:
		clock = -2.0
	var gone := 0
	for k in _rows.size():
		var b: Node3D = _rows[k][0]
		if _rows[k][1] > 0:  # safe on the bank
			b.position = _on(-7.3 - 0.9 * (k % 2), -1.2 - 0.8 * k) + Vector3(0, 0.05, 0)
			continue
		var z: float = -19.0 + (clock - k * 3.4) * float(KNOTS[hard])
		gone += int(z > 20.0)
		b.visible = z > -19.0 and z < 20.0
		b.position = Vector3(Land.river_x(position.z + z) - position.x + 0.25 + DRIFTS[k], Land.WATER_Y + 0.05 * sin(t * 2.0 + k), z)
		b.rotation.y = -0.3 + 0.2 * sin(t + k)
		if b.visible and _near(b.position, 1.55) and _hero().y < 2.2 and Land.water_dist(_hero().x, _hero().z) < 7.0:
			_rows[k][1] = 1
			step_n += 1
			Sfx.ui("pickup")
			if step_n == WANTED[hard]:
				_win(180 + 60 * hard, "agility", 600, "That's enough of them in. Ma Tallow reads one by its own light. 'Oh,' she says. 'This is next door's.' The stones can stay." if hard == 0
					else "You have got in the rates. 'I'll make a proper landing of it,' says Ma Tallow. 'If folk are going to drown their troubles they'll want a rail.'")
				return
	if gone + step_n >= _rows.size():
		_say("%d in. The rest have gone down to the bridge. 'I do have carbon copies,' says Ma Tallow, and gets them out. Stand on a stone as they come by." % step_n)
		step_n = 0
		clock = -5.0
		for r: Array in _rows:
			r[1] = 0


# -- the fire

func _farm(at: Vector3) -> Vector3:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(FARM.y)), Vector3(FARM.x, Land.height(FARM.x, FARM.z), FARM.z)) * at


func _fire_on() -> void:
	_person()
	_fig("dot", transform.affine_inverse() * _ground(_farm(Vector3(-7.6, 0, 3.0))), 1.0)
	for k in FLAMES.size():
		var f := _node(transform.affine_inverse() * _farm(FLAMES[k]))
		for i in 3:  # one tall tongue between two low ones
			_piece("fire", FARM_SIDE[i], k * 0.9 + i * 2.0, f, [1.45, 0.95, 0.8][i]).set_surface_override_material(0, _flat(Color("#D8452E")))
		_rows.append([f, hard == 1 or k != 1 and k != 3])
	clock = 0.0


static func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Land.height(p.x, p.z), p.z)


func burning() -> int:
	return _rows.filter(func(r: Array) -> bool: return r[1]).size()


func _fire_step(delta: float) -> void:
	if what != "on":
		if _parts.has("bell"):
			clock = maxf(clock - delta, 0.0)
			(_parts.bell as Node3D).rotation.x = 0.5 * clock * sin(t * 6.0) * 0.4
		return
	var h := _hero()
	clock += delta
	if clock > SPREAD[hard]:
		clock = 0.0
		for k in _rows.size():
			if not _rows[k][1] and (_rows[(k + 1) % 5][1] or _rows[(k + 4) % 5][1]):
				_rows[k][1] = true
				break
	for k in _rows.size():
		var f: Node3D = _rows[k][0]
		var to := 1.0 if _rows[k][1] else 0.0
		f.scale = Vector3.ONE * maxf(0.01, lerpf(f.scale.y, to * (1.0 + 0.25 * sin(t * 9.0 + k)), minf(delta * 5.0, 1.0)))
		f.visible = f.scale.y > 0.05
	if carry == null:
		var q := (h - Vector3(PADDY.x, 0, PADDY.y)).rotated(Vector3.UP, -deg_to_rad(FARM.y))
		if absf(q.x) < 7.2 and absf(q.z) < 5.7:
			var b := _node()
			_cyl(Vector3.ZERO, 0.24, 0.42, Color("#8A6238"), b, 0.31, 10)
			_cyl(Vector3(0, 0.38, 0), 0.28, 0.03, Color("#3F7390"), b, -1.0, 10)
			_take(b)
		return
	if speed > 11.5:
		_drop("You are carrying an empty bucket very fast. (A sprint spills it.)")
		return
	for k in _rows.size():
		var at := _farm(FLAMES[k])
		if _rows[k][1] and Vector2(at.x - h.x, at.z - h.z).length() < 3.0:
			_rows[k][1] = false
			_drop()
			Sfx.ui("spell_frost", -12.0)
			if burning() == 0:
				_win(220 + 60 * hard, "guard", 600, "The roof is out. 'I shall put up a bell,' says Bernard. 'By the road, where somebody useful might hear it.'" if hard == 0
					else "Out again. Bernard sits down on a wet step. 'A tower,' he says. 'With me in it. Where I can't touch anything.'")
			return


func _fire_left() -> void:
	match what:
		"0":
			for k in 3:
				_bx(_on(0.5 * k - 0.6, 0.3 * k), Vector3(2.0, 0.16, 0.18), SOOT).rotation.y = 0.9 * k
			_cyl(_on(0, 0.2), 1.5, 0.02, SOOT, null, -1.0, 11)
			return
		"1":
			for s in [-0.75, 0.75]:
				_cyl(_on(s, 0), 0.1, 2.9, WOOD, null, -1.0, 7)
				_stump(_on(s, 0), 0.1)
			_bx(_on(0, 0) + Vector3(0, 2.8, 0), Vector3(2.1, 0.16, 0.2), WOOD)
			_parts["bell"] = _node(_on(0, 0) + Vector3(0, 2.7, 0))
			_piece("bell", Vector3(0, -0.95, 0), 0.0, _parts.bell)
			for k in 3:
				_cyl(_on(-1.7, -0.6 + 0.6 * k), 0.2, 0.4, Color("#8A6238"), null, 0.26, 9)
			_person(Vector2(1.9, 0.6))
		"2":
			var tower := MeshInstance3D.new()
			tower.mesh = (load("res://land/regions.gd") as GDScript).call(&"_mesh", "reg_beacon")
			tower.material_overlay = Kit.tree_hull(tower.mesh)
			tower.position = _on(0, 0)
			add_child(tower)
			for x in [-1.5, 1.5]:
				for z in [-1.5, 1.5]:
					_stump(_on(x, z), 0.3)
			_wall(Vector2.ZERO, 3.2, 3.2, position.y + 6.28, position.y + 6.0)
			_parts["bell"] = _node(_on(0, 0) + Vector3(0, 5.95, 0))
			_piece("bell", Vector3(0, -1.5, 0), 0.0, _parts.bell, 1.6)
			_cyl(_on(0, 0) + Vector3(0, 1.5, 0), 0.03, 3.1, Toff.PAPER, null, -1.0, 5)
			_sign(_on(-3.1, 2.0), "FIRE: RING. NO FIRE: DON'T", -0.3)
			_person(Vector2(2.4, 0.2))
	_ent(_on(0, 0.3), "The fire bell", "RING", _ring, 2.0)


func _ring() -> void:
	clock = 2.0
	Sfx.ui("bell")
	if int(man.row(site).get("day", 0)) == int(Time.get_unix_time_from_system() / 86400.0):
		_say("Everybody comes out, sees that it's you, and goes in again.")
		return
	var where: String = man.ring()
	if where == "":
		_say("You ring it. All along the road people stop and look at each other. Nobody is up to anything.")
		return
	_today()
	Run.save()
	_say("You ring it. Heads come up. 'Not here,' somebody shouts back. 'Try %s!'" % where)


# -- the troupe

func _booth() -> void:
	for s in [-1.0, 1.0]:
		_cyl(_on(s * 1.7, 0), 0.07, 2.9, Toff.RED, null, -1.0, 6)
		_stump(_on(s * 1.7, 0), 0.1)
	_bx(_on(0, 0) + Vector3(0, 2.8, 0), Vector3(3.8, 0.14, 0.14), Toff.RED)
	_bx(_on(0, 0), Vector3(3.3, 1.15, 0.08), Toff.INDIGO)
	_bx(_on(0, -0.9), Vector3(3.3, 2.7, 0.06), Color("#46527A"))
	_ball(_on(0.8, -0.86) + Vector3(0, 2.2, 0), 0.34, GLOW, null, Vector3(1, 1, 0.1), 1.6)
	_wall(Vector2(0, -0.45), 3.4, 1.0, position.y + 1.1)


func _players(y: float, z: float) -> void:
	_parts["hero"] = _piece("hero", _on(-0.9, z) + Vector3(0, y, 0))
	_parts["worm"] = _piece("worm", _on(0.9, z) + Vector3(0, y, 0), PI)
	_rows = [y, z]


func _troupe_on() -> void:
	_bx(_on(0, 0), Vector3(3.3, 0.12, 1.1), Toff.INDIGO).rotation.y = 0.2
	for s in [-1.0, 1.0]:
		_cyl(_on(s, 0.5) + Vector3(0, 0.15, 0), 0.07, 2.9, Toff.RED, null, -1.0, 6).rotation = Vector3(1.5, 0.5 * s, 0)
	_piece("hero", _on(1.9, 1.3) + Vector3(0, 0.2, 0)).rotation.x = -1.4
	_piece("worm", _on(-1.6, 1.5) + Vector3(0, 0.25, 0), 0.6)
	_person()
	for k in 3 + hard:
		var n := _node(_on(CLOTHS[k].x, CLOTHS[k].y))
		for i in 3:
			_bx(Vector3(0.62 * (i - 1), 0, 0), Vector3(0.64, 0.05, 1.5), [Toff.RED, Toff.INDIGO, Color("#3F7390"), Toff.PAPER][k] if i != 1 else Toff.PAPER, n)
		_rows.append([n, CLOTHS[k], CLOTHS[k], -1.0])  # [its node, where it is, where it blows to, seconds in the air]


func _troupe_left() -> void:
	match what:
		"0":
			_cyl(_on(0, 0), 0.07, 2.6, Toff.RED, null, -1.0, 6).rotation.z = 0.3
			for k in 3:
				_bx(_on(-0.5, 0) + Vector3(0.3 * k, 1.9 - 0.3 * k, 0.05), Vector3(0.34, 0.8, 0.04), Toff.RED).rotation.z = 0.25 + 0.2 * k
		"1":
			_booth()
			_players(1.45, -0.4)
			_person()
		"2":
			_piece("theatre", _on(0, 0))
			_wall(Vector2(0, -0.2), 5.0, 2.5, position.y + 1.1)
			_wall(Vector2(0, -1.35), 5.0, 0.2, position.y + 3.5)
			_wall(Vector2.ZERO, 5.6, 3.2, position.y + 3.9, position.y + 3.5, 0.9)
			_players(1.5, 0.3)
			for k in 3:
				_bx(_on(-1.7 + 1.7 * k, 4.4), Vector3(1.3, 0.36, 0.4), PALE)
				_wall(Vector2(-1.7 + 1.7 * k, 4.4), 1.3, 0.4, position.y + 0.36)
			_person()


## The cloths lift as the hero comes near, hang, and come down further on: whoever jumps under one has it.
func _troupe_step(delta: float) -> void:
	if what != "on":
		if what != "0":
			_show_on(delta)
		return
	for r: Array in _rows:
		var n: Node3D = r[0]
		if r[3] == -2.0:
			continue
		var at := _on(r[1].x, r[1].y)
		if r[3] < 0.0:
			n.position = at + Vector3(0, 0.12 + 0.08 * absf(sin(t * 3.0)), 0)
			if _near(at, 2.6):
				r[3] = 0.0
				var away: Vector2 = Vector2.from_angle(r[1].angle() + 0.9) * clampf(r[1].length() + randf_range(-4.0, 4.0), 7.0, 15.0)
				r[2] = away
			continue
		r[3] += delta
		var up := clampf(r[3] / 0.5, 0.0, 1.0) * clampf((4.2 - r[3]) / 0.9, 0.0, 1.0)
		var go := smoothstep(2.4, 4.2, r[3])
		at = at.lerp(_on(r[2].x, r[2].y), go)
		n.position = at + Vector3(0.3 * sin(t * 2.0), up * float(HIGH[hard]) + 0.12, 0)
		n.rotation = Vector3(0.3 * sin(t * 4.0), 0.4 * sin(t), 0.35 * sin(t * 3.1)) * up
		if ow.mover.airborne() and (_hero() + Vector3(0, 1.3, 0)).distance_to(transform * n.position) < 1.45:
			r[3] = -2.0
			n.visible = false
			step_n += 1
			Sfx.ui("pickup")
			if step_n < _rows.size():
				_say(["'The curtain!' cries Mr Punt. You have it on your head.", "'Oh, well LEAPT,' cries Mr Punt. It is the best review he has ever given.", "'And the moon! Nobody ever gets the moon.'"][step_n - 1])
			else:
				_win(190 + 60 * hard, "agility", 600, "That is the lot. Mr Punt hangs them up with great care, in the wrong order. 'We'll stop here a bit,' he says. 'The wind's seen it.'" if hard == 0
					else "You hand down the last of them. 'This wants a building,' says Mr Punt. The dragon nods, or his hand does.")
				return
		elif r[3] >= 4.2:
			r[3] = -1.0
			r[1] = r[2]


## At dusk they play. Whoever watches it through learns something.
func _show_on(delta: float) -> void:
	var playing: bool = ow.sky._day > 0.5 and ow.sky._day < 0.96
	var a: Node3D = _parts.hero
	var b: Node3D = _parts.worm
	var k := t * 1.9
	var base := _on(0, _rows[1]).y + float(_rows[0])
	if not playing:
		a.position.y = base - 0.5
		b.visible = false
		step_n = 0
		clock = 0.0
		return
	b.visible = true
	a.position = Vector3(-0.8 + 0.5 * sin(k * 0.5), base + 0.16 * absf(sin(k * 2.0)), a.position.z)
	a.rotation.z = 0.35 * sin(k * 2.0)
	b.position = Vector3(0.9 + 0.45 * sin(k * 0.5 + 0.6), base + 0.12 * sin(k * 1.3), b.position.z)
	b.rotation.z = 0.25 * sin(k * 1.7)
	if _near(_on(0, 4.2), 3.2):
		clock += delta
		var line := int(clock / 6.0)
		if line > step_n and step_n < 4:
			step_n = line
			_say(["", "'Foul worm!' squeaks the hero. 'I have come for the moon!' 'It is not for SALE,' says the dragon.", "They fight. It goes on for some time. One of them has dropped something and they both look for it.",
				"'Then let us SHARE it,' says the dragon. There is no reason for this to make your eyes sting.", ""][line])
			if line == 4:
				if _today():
					_pay(0, "sorcery", 350)
					Run.save()
					_say("The end. You are the whole audience, and you are on your feet. (It was about Magic, in a way: you have learnt something.)")
				else:
					_say("The end. You noticed more this time. So did the dragon.")
	else:
		clock = 0.0
		step_n = 0


# -- the toll

func _plank(k: int) -> void:
	_bx(Vector3(0.05 * sin(k * 2.0), DECK - 0.1, 4.0 - 2.0 * k), Vector3(1.7, 0.1, 1.94), PALE if k % 2 else Color("#8C6C4C")).rotation.y = 0.03 * sin(k * 5.0)
	_wall(Vector2(0, 4.0 - 2.0 * k), 1.7, 2.0, DECK, DECK - 0.3)


func _posts() -> void:
	for z in [3.2, 0.0, -3.2]:
		for s in [-0.8, 0.8]:
			_cyl(Vector3(s, -1.9, z), 0.09, 2.6, WOOD, null, -1.0, 6)
	_far_step()


func _toll_on() -> void:
	_posts()
	_rows = [[0, 1, 2, 3, 4], [1, 2, 3]][hard].duplicate()
	for k in 5:
		if not _rows.has(k):
			_plank(k)
	_person()
	for k in 4:
		_bx(_on(PILE.x, PILE.y) + Vector3(0, 0.1 * k, 0.05 * k), Vector3(1.9, 0.1, 0.9), PALE if k % 2 else Color("#8C6C4C")).rotation.y = 0.12 * k


func _toll_left() -> void:
	match what:
		"0":
			_sign(_on(0.4, 6.0), "BRIDGE (SOON)", 0.1)
			_bx(_on(-1.4, 6.2), Vector3(0.5, 0.1, 1.9), PALE).rotation.y = 0.6
		"1":
			_posts()
			for k in 5:
				_plank(k)
			_cyl(Vector3(0, 1.5, 0), 0.03, 9.0, Color("#C9B27C"), null, -1.0, 5).rotation.x = PI * 0.5
			get_child(-1).position = Vector3(0.85, 1.55, 0)
			for z in [4.4, -4.4]:
				_cyl(Vector3(0.85, 0.6, z), 0.07, 1.1, WOOD, null, -1.0, 6)
			_sign(_on(-1.7, 6.0), "TOLL: 1 GARLIC", 0.2)
			_person()
			_ent(_on(1.1, 5.8), "Your half of the toll", "TAKE", _share, 1.6)
		"2":
			_piece("bridge", Vector3(0, DECK, 0))
			for k in 10:
				_wall(Vector2(0, 4.5 - k), 2.2, 1.0, DECK + 0.62 * (1.0 - pow((4.5 - k) / 5.0, 2.0)), DECK - 0.4)
			for s in [-1.0, 1.0]:
				_stump(Vector3(1.42 * s, 0, 5.3), 0.13)
				for z in [4.0, 2.0, 0.0, -2.0, -4.0]:
					_wall(Vector2(1.12 * s, z), 0.12 - Solids.BODY, 2.0, DECK + 1.45 - 0.05 * absf(z), DECK)
			_far_step()
			_person(Vector2(2.6, 6.2))
			_ent(_on(1.9, 5.9), "Your half of the toll", "TAKE", _share, 1.6)


## The far bank lies lower than the boards.
func _far_step() -> void:
	_bx(Vector3(0, -1.4, -5.4), Vector3(2.0, 1.9, 1.2), Toff.GRIT)
	_wall(Vector2(0, -5.4), 2.0, 1.2, 0.5)


func _share() -> void:
	if not _today():
		_say("'You've had it,' says Desmond. 'I'm not made of bridge.'")
		return
	var n := 25 * int(what)
	_pay(n)
	Run.save()
	Sfx.ui("coin")
	_say("'Your half,' says Desmond, counting %d garlic into your hand. 'Less the one you owe me for coming to get it.'" % n)


func _toll_step(_delta: float) -> void:
	if what != "on":
		return
	if carry == null:
		if _near(_on(PILE.x, PILE.y), 1.7):
			var p := _node()
			_bx(Vector3.ZERO, Vector3(1.9, 0.1, 0.7), PALE, p)
			_take(p)
		return
	if speed > 0.1 and ow.mover.airborne():
		_drop("The plank has gone on without you. There are more in the pile. (You cannot jump with one.)")
		return
	var next := 4.0 - 2.0 * int(_rows[0])
	var l := transform.affine_inverse() * _hero()
	if absf(l.x) < 1.6 and l.z > next and l.z < next + 2.4:
		_drop()
		Sfx.ui("craft", -10.0)
		_plank(_rows.pop_front())
		if _rows.is_empty():
			_win(200 + 60 * hard, "woodcutting", 600, "The last plank goes down. Desmond walks over it, and back, and pays himself. 'Well,' he says. 'This changes my whole position.'" if hard == 0
				else "That's the gap shut. 'Rails,' says Desmond. 'A roof. Somewhere for the goose to think about what it's done.' He has money now. It's all in ones.")


# -- the fox

func _plinth(at: Vector3) -> void:
	_bx(at, Vector3(1.2, 0.35, 1.4), Toff.GRIT)
	_bx(at + Vector3(0, 0.35, 0), Vector3(0.95, 0.4, 1.1), Toff.GRIT_LIT)
	_wall(Vector2(at.x, at.z), 1.2, 1.4, position.y + 0.75)


func _fox_on() -> void:
	_plinth(_on(0, 0))
	_person()
	_parts["fox"] = _piece("fox")
	var from := Vector2(0, 1.2)
	for d in DENS.size():  # the prints to each den, seen as the hero goes along them
		for k in 7:
			var f := (k + 1) / 8.0
			var p: Vector2 = from.lerp(DENS[d], f)
			var n := _node(_on(p.x, p.y) + Vector3(0, 0.05, 0))
			n.rotation.y = atan2(DENS[d].x - from.x, DENS[d].y - from.y)
			for i in 4:
				_ball(Vector3([-0.1, 0.0, 0.1, 0.0][i], 0, [0.12, 0.16, 0.12, 0.0][i]), 0.05 if i < 3 else 0.09, Toff.JADE, n, Vector3(1, 0.2, 1), 1.8)
			n.visible = false
			_rows.append([n, d])
		from = DENS[d]
	_den(0)


func _den(k: int) -> void:
	step_n = k
	clock = 0.0
	_spot = _on(DENS[k].x, DENS[k].y)


func _fox_left() -> void:
	match what:
		"0":
			_plinth(_on(0, 0))
			_sign(_on(1.5, 0.6), "BACK SOON", -0.2)
		"1":
			_plinth(_on(0, 0))
			_parts["fox"] = _piece("fox", _on(0, 0) + Vector3(0, 0.75, 0))
			for s in [-1.3, 1.3]:
				_lamp_post(_on(s, 0.9))
			_person()
			_ent(_on(0.3, 1.0), "The plinth", "LOOK", _gift, 1.5)
		"2":
			_piece("shrine", _on(0, 0))
			_wall(Vector2(0, -0.6), 3.2, 2.6, position.y + 0.32)
			_wall(Vector2(0, -0.7), 1.9, 1.5, position.y + 0.9)
			_wall(Vector2(0, -0.1), 2.4, 2.2, position.y + 2.7, position.y + 2.4, 0.8)
			for s in [-1.0, 1.0]:
				_stump(_on(1.3 * s, 2.6), 0.14)
			_parts["fox"] = _piece("fox", _on(0, -0.5) + Vector3(0, 0.97, 0))
			_person(Vector2(-2.9, 1.8))
			_ent(_on(0, 1.1), "The fox's cushion", "LOOK", _gift, 1.5)


func _gift() -> void:
	if not _today():
		_say("There is nothing there but a warm place.")
		return
	var all := [["marigold", 4], ["red_thread", 3]] if what == "1" else [["bogroot", 4], ["tonic", 1], ["rook_feather", 1], ["ashbloom", 2]]
	var g: Array = all.pick_random()
	Run.add_mat(g[0], g[1])
	Run.save()
	Sfx.ui("pickup")
	_say("Something has been left for you, lined up very straight. %s, %d of it, slightly chewed." % [Content.dict("crafting", "materials")[g[0]].name, g[1]])


func _fox_step(delta: float) -> void:
	if what == "0":
		return
	var f: Node3D = _parts.fox
	if what != "on":
		if what == "2":  # of a night it goes round its ground
			var out: bool = man.dark(ow.sky._day)
			if out:
				var a := t * 0.16
				var p := Vector2(cos(a), sin(a)) * 5.6
				f.position = _on(p.x, p.y) + Vector3(0, 0.05 * absf(sin(t * 5.0)), 0)
				f.rotation.y = -a
			else:
				f.position = _on(0, -0.5) + Vector3(0, 0.97, 0)
				f.rotation.y = 0.0
		return
	for r: Array in _rows:
		if not r[0].visible and r[1] <= step_n and _near(r[0].position, 9.0):
			r[0].visible = true
			Sfx.ui("step_stone", -18.0)
	var h := transform.affine_inverse() * _hero()
	if carry == null and step_n >= 0:
		clock += delta
		var away: float = LOOKS[hard][0]
		var at := fmod(clock, away + float(LOOKS[hard][1]))
		var to_hero := atan2(h.x - f.position.x, h.z - f.position.z)
		var looking := at > away
		f.position = f.position.lerp(_spot, minf(delta * 4.0, 1.0)) if f.position.distance_to(_spot) > 0.05 else _spot
		f.rotation.y = lerp_angle(f.rotation.y, to_hero if at > away - 0.3 else to_hero + PI, minf(delta * 12.0, 1.0))
		if not _near(_spot, 11.0):
			clock = 0.0
			return
		if _near(_spot, 1.7):
			carry = f  # not in the hand: it comes along
			_say("You put a hand on its head. It is stone, and it leans on it. Walk it home. It keeps up if you don't leave it behind.")
			return
		if looking and at > away + 0.35 and speed > 0.6:
			_say(["It saw you move. It was never there. (Go while it looks away; stop when it turns round.)", "Off it goes, very pleased with itself.", "It looks at you, and at your feet, and at you. It goes."][_spoke % 3])
			_spoke += 1
			_den((step_n + 1) % DENS.size())
	elif carry != null:
		if f.position.distance_to(h) > 2.1:
			if f.position.distance_to(h) < 15.0:
				var go := (h - f.position).normalized() * minf(9.0, f.position.distance_to(h) * 2.6) * delta
				f.position = _on(f.position.x + go.x, f.position.z + go.z) + Vector3(0, 0.12 * absf(sin(t * 11.0)), 0)
			f.rotation.y = lerp_angle(f.rotation.y, atan2(h.x - f.position.x, h.z - f.position.z), minf(delta * 8.0, 1.0))
		if Vector2(f.position.x, f.position.z).length() < 3.2 and _near(Vector3.ZERO, 3.2):
			carry = null
			_win(190 + 60 * hard, "foraging", 600, "It gets up on the plinth, turns round twice, and is a statue. 'It's never done that for ME,' says Brother Vic." if hard == 0
				else "It looks at the plinth, and then at you, and then at the plinth. 'I think it wants a roof,' says Brother Vic. 'And a bell. And its tea.'")


# -- the parade

func _march(kinds: Array) -> void:
	for k in kinds.size():
		var n := _node()
		_piece(kinds[k], Vector3.ZERO, 0.0, n, 1.0 if k < 4 else 0.7)
		if kinds[k] == "lump":
			n.set_meta("lit", _ball(Vector3(0, 0.47, 0), 0.335, GLOW, n, Vector3(1, 1.05, 1), 2.2))
		_rows.append([n, k])


func _parade_on() -> void:
	_march(["lump", "gamp", "pot"] if hard == 0 else ["lump", "gamp", "pot", "mop", "pot", "mop"])
	for r: Array in _rows:
		r[0].position = _on(0.9 * (r[1] - 1), 1.5 + 0.5 * (r[1] % 2))
		r[0].rotation.y = 0.4 * sin(r[1] * 2.0)
	(_rows[0][0].get_meta("lit") as Node3D).visible = false
	_ent(_on(-0.9, 1.5), WHO.parade[0], "LOOK", use, 1.4)
	var c := _on(CANDLE.x, CANDLE.y)
	_cyl(c, 0.3, 0.5, Toff.GRIT, null, 0.24, 8)
	_cyl(c + Vector3(0, 0.5, 0), 0.07, 0.36, Toff.PAPER, null, -1.0, 7)
	_parts["flame"] = _ball(c + Vector3(0, 1.0, 0), 0.12, Color("#FFC56B"), null, Vector3(0.7, 1.6, 0.7), 2.6)
	_stump(c, 0.3, 0.6)


func _parade_left() -> void:
	match what:
		"0":
			var l := _piece("lump", _on(0, 1.4) + Vector3(0, 0.1, 0), 0.4)
			l.rotation.z = 1.2
			_bx(_on(0.9, 1.7), Vector3(0.12, 0.05, 0.26), PALE)
		"1":
			_march(["lump", "gamp", "pot"])
			_lamp_post(_on(0, 1.0))
			_bx(_on(0.8, 1.2), Vector3(0.7, 0.3, 0.5), Toff.GRIT)
			for k in 3:
				_cup(_on(0.6 + 0.2 * k, 1.2) + Vector3(0, 0.3, 0), Color("#7FB04A"))
		"2":
			_march(["lump", "gamp", "pot", "mop", "gamp", "pot", "mop"])
			for s in [-2.4, 0.0, 2.4]:
				_lamp_post(_on(s, 1.6 - 0.2 * absf(s)))
			_bx(_on(0, 0), Vector3(3.2, 0.34, 0.9), Toff.GRIT)
			_bx(_on(0, 0) + Vector3(0, 0.34, 0), Vector3(2.9, 0.06, 0.8), Toff.RED)
			_wall(Vector2.ZERO, 3.2, 0.9, position.y + 0.38)
			for k in 7:
				_cup(_on(-1.2 + 0.4 * k, 0.1) + Vector3(0, 0.4, 0), CUP_COL[k % 3])
			_parts["coat"] = _piece("mop", _on(1.9, 1.3), 0.3)
			_ent(_on(1.9, 1.4), "A straw coat, asleep", "LOOK", use, 1.3)


static func along(d: float) -> Array:
	for i in WAY.size() - 1:
		var l: float = WAY[i].distance_to(WAY[i + 1])
		if d < l or i == WAY.size() - 2:
			return [WAY[i].lerp(WAY[i + 1], clampf(d / l, 0.0, 1.0)), (WAY[i + 1] - WAY[i]).angle()]
		d -= l
	return []


func _parade_step(delta: float) -> void:
	if what == "on":
		for r: Array in _rows:
			r[0].scale = Vector3(1, 1.0 + 0.06 * sin(t * 3.0 + r[1]), 1)
		if carry == null:
			if _near((_parts.flame as Node3D).position, 1.5):
				var n := _node()
				_cyl(Vector3(0, -0.5, 0), 0.03, 0.6, PALE, n, -1.0, 5)
				n.set_meta("fire", _ball(Vector3(0, 0.22, 0), 0.13, Color("#FFC56B"), n, Vector3(0.8, 1.5, 0.8), 2.6))
				_take(n)
				clock = 0.0
				_say("You have a light. It will not stand a sprint or a jump, and it will not last.")
			return
		clock += delta
		(carry.get_meta("fire") as Node3D).scale = Vector3(0.8, 1.5, 0.8) * (1.15 - clock / TAPER) * (1.0 + 0.1 * sin(t * 14.0))
		if speed > 11.5:
			_drop("The wind of your own going has it. (Not at a sprint.)")
		elif clock > TAPER - 2.0 * hard:
			_drop("The taper has burnt down to your fingers. Straight there, next time.")
		elif _near(_rows[0][0].position, 1.7):
			_drop()
			_win(200 + 60 * hard, "sorcery", 600, "The lantern lights. So do all their faces, and some of them had not been using one. They form up, more or less, and go off down the road toward the big trees. They will be by again." if hard == 0
				else "It lights. There is a small, very orderly cheer. The straw coat bows to you, and there is nobody in it, and it means it.")
		return
	if what == "0":
		return
	# Every night they go by, from the near end of the road to the trees.
	var night: bool = man.dark(ow.sky._day)
	if _parts.has("coat"):
		(_parts.coat as Node3D).visible = not night
	clock = clock + delta if night else 0.0
	var long := 102.0
	var head := fmod(clock * PACE, long)
	var by := false
	for r: Array in _rows:
		var d: float = head - r[1] * 1.6
		r[0].visible = night and d > 0.0 and d < long - 22.0
		if not r[0].visible:
			continue
		var w := along(d)
		var g := Toff._at(w[0].x, w[0].y)
		r[0].position = transform.affine_inverse() * (g + Vector3(0, 0.22 * absf(sin(t * 5.0 + r[1])), 0))
		r[0].rotation.y = PI * 0.5 - w[1] - rotation.y
		r[0].rotation.z = 0.12 * sin(t * 5.0 + r[1])
		by = by or _near(r[0].position, 3.5)
	if by and speed < 6.0:
		_wait += delta
		if _wait > 8.0:
			_wait = -60.0
			if _today():
				_pay(30 * int(what), "sorcery", 250)
				Run.save()
				Sfx.ui("coin")
				_say("You fall in with them for a bit. Somebody puts a leaf in your hand, and closes your fingers on it. When you look again it is %d garlic." % (30 * int(what)))
			else:
				_say("You walk along with them. The kettle looks up at you and is, you think, humming.")


# -- the rope

func _over_wall() -> void:
	var o := Toff._new()
	for row in 4:
		for k in 10:
			var x := -4.9 + 1.0 * k + 0.45 * (row % 2)
			var g := _on(x, -3.2)
			var odd := (k * 7 + row * 5) % 4
			Toff._block(o, Transform3D(Basis(Vector3.UP, 0.05 * (odd - 1.5)), g + Vector3(0, -0.3 + 0.44 * row, 0)), 0.94, 0.42, 0.62 + 0.05 * odd, [Toff.GRIT, Toff.GRIT_LIT, Color("#7F8593"), Toff.GRIT][odd], 0.94)
	for k in 13:  # the cope, on edge
		Toff._block(o, Transform3D(Basis(Vector3.FORWARD, 0.16), _on(-4.9 + 0.8 * k, -3.2) + Vector3(0, 1.44, 0)), 0.3, 0.34, 0.7, Color("#7F8593") if k % 3 else Toff.GRIT, 0.85)
	Toff._commit({"root": self}, o, Kit.baked_mat(), true)
	_wall(Vector2(0, -3.2), 10.4, 0.7, position.y + 1.7)


func _line(k: int, a: Vector3, b: Vector3) -> void:
	var m: Node3D = _rows[k]
	m.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP) * Basis.from_scale(Vector3(1, 1, a.distance_to(b))), (a + b) * 0.5)


## From the wall's top to `end`, hanging by `sag` in the middle.
func _lay_rope(end: Vector3, sag: float) -> void:
	var top := _on(0, -3.0) + Vector3(0, 1.84, 0)
	var mid := (top + end) * 0.5 - Vector3(0, sag, 0)
	_line(0, top, mid)
	_line(1, mid, end)
	(_parts.knot as Node3D).position = mid


func _rope_on() -> void:
	_over_wall()
	_person()
	for k in 2:
		_rows.append(_bx(Vector3.ZERO, Vector3(0.09, 0.09, 1.0), Color("#C9B27C")))
	_parts["knot"] = _bx(Vector3.ZERO, Vector3(0.3, 0.42, 0.12), Toff.RED)
	_parts["lamp"] = _ball(_on(1.6, -3.2) + Vector3(0, 2.0, 0), 0.2, GLOW, null, Vector3(1, 1.2, 1), 2.0)
	_lay_rope(_on(0, 0.6) + Vector3(0, 0.1, 0), 0.0)
	_ent(_on(0, 0.6), "This end of the rope", "TAKE HOLD", _hold, 1.6)


func _hold() -> void:
	if carry != null or what != "on":
		return
	_take(_node())
	clock = 0.0
	_spot = _hero()
	_spoke = 0


func _slip(words: String) -> void:
	_drop(words)
	step_n = 0
	Sfx.ui("step_dirt", -6.0)


func _rope_step(delta: float) -> void:
	if what != "on":
		return
	(_parts.lamp as Node3D).visible = false
	if carry == null:
		_lay_rope(_on(0, 0.6) + Vector3(0, 0.1, 0), 0.0)
		return
	var h := _hero()
	var was: bool = fmod(clock, SLACK[hard] + TIGHT) < SLACK[hard]
	clock += delta
	var slack: bool = fmod(clock, SLACK[hard] + TIGHT) < SLACK[hard]
	if slack != was or _spoke == 0:
		_spot = h
		_spoke = 1
		if slack:
			Sfx.ui("craft", -10.0)
	(_parts.lamp as Node3D).visible = slack
	_lay_rope(transform.affine_inverse() * h + Vector3(0, 1.05, 0), (0.55 if slack else 0.0) + (0.0 if slack else 0.02 * sin(t * 40.0)))
	var gone := (h - _spot).dot(global_transform.basis.z)
	var moved := Vector2(h.x - _spot.x, h.z - _spot.z).length()
	if slack:
		if gone > 3.4:
			_slip("You go off down the field with the rope's end, and no rope. 'ONE step,' says Walter.")
		elif gone > 0.6 and _spoke == 1:
			_spoke = 2
			step_n += 1
			Sfx.ui("step_dirt", -4.0)
			if step_n >= HEAVES[hard]:
				_drop()
				_win(200 + 60 * hard, "guard", 600, "The rope comes over all at once, with a gatepost on it. There is a silence, and then, over the wall, a sheep. 'ONE NIL!' says Walter." if hard == 0
					else "You sit down. A whole gate has come over. 'Two nil,' says Walter quietly. 'I'd best get some seats in.'")
	elif fmod(clock, SLACK[hard] + TIGHT) < SLACK[hard] + 0.5:
		_spot = h  # half a second to get their feet still
	elif moved > 0.45:
		_slip("It goes tight while you are on one leg, and the rope goes home without you. 'Gatepost,' says Walter. 'Be a GATEPOST.'")


func _rope_left() -> void:
	_over_wall()
	if what == "0":
		return
	var two := what == "2"
	_bx(_on(2.2, -1.9) + Vector3(0, 0.75, 0), Vector3(0.28, 1.5, 0.28), WOOD).rotation.z = 0.16  # what came over
	_sign(_on(-3.4, -1.8), "US 2  THEM 0" if two else "US 1  THEM 0", 0.2)
	if two:
		for k in 3:
			_bx(_on(5.4 + 0.8 * k, 0.6) + Vector3(0, 0.2 + 0.2 * k, 0), Vector3(0.8, 0.4 + 0.4 * k, 4.4), PALE if k % 2 else WOOD)
			_wall(Vector2(5.4 + 0.8 * k, 0.6), 0.8, 4.4, position.y + 0.4 + 0.4 * k)
		_lamp_post(_on(4.4, 3.4))
		_lamp_post(_on(4.4, -1.9))
	for k in 2:
		_rows.append(_bx(Vector3.ZERO, Vector3(0.09, 0.09, 1.0), Color("#C9B27C")))
	_parts["knot"] = _bx(Vector3.ZERO, Vector3(0.3, 0.42, 0.12), Toff.RED)
	_lay_rope(_on(0, 0.6) + Vector3(0, 0.1, 0), 0.0)
	_person()
	_ent(_on(0, 0.6), "The rope, for old times' sake", "PULL", _tug, 1.6)


func _tug() -> void:
	if not _today():
		_say("You give it a tug. It gives you one back. That is enough for one day.")
		return
	var k := 30 * int(what)
	_pay(k, "guard", 150)
	Run.save()
	Sfx.ui("coin")
	_say("You pull. Something lets go, and %d garlic comes over the wall in a sock. 'Forfeit,' says Walter." % k)


# -- the cheese

func _wheel_of(at: Vector3, flat: bool, on: Node3D = null) -> Node3D:
	var c := _node(at, on)
	_cyl(Vector3(0, -0.26, 0), 0.8, 0.52, Color("#E0B24C"), c, 0.8, 16)
	for y: float in [-0.285, 0.235]:
		_cyl(Vector3(0, y, 0), 0.83, 0.07, Toff.RED, c, 0.83, 16)
	if not flat:
		c.rotation.z = PI * 0.5
	return c


## The track it has worn in the grass: `n` of the forty lengths of it.
func _track(n: int, from: float) -> void:
	var o := Toff._new()
	for k in n:
		var a := from + TAU * k / 40.0
		Toff._block(o, Transform3D(Basis(Vector3.UP, -a), _on(cos(a) * ROUND, sin(a) * ROUND) + Vector3(0, -0.05, 0)), 0.5, 0.075, 1.16, Color("#6E5B3C"))
	Toff._commit({"root": self}, o, Kit.baked_mat(), false)


func _cheese_on() -> void:
	_person()
	var turn := _node()
	_rows = [_wheel_of(Vector3.ZERO, false, turn), turn]
	_track(40, 0.0)
	_parts["a"] = 0.0
	_parts["way"] = 1.0
	_parts["cool"] = 1.0


func _cheese_step(delta: float) -> void:
	if what != "on":
		return
	var h := transform.affine_inverse() * _hero()
	var me := Vector2(h.x, h.z)
	var pace: float = ROLLS[hard][step_n]
	_parts.cool = maxf(float(_parts.cool) - delta, 0.0)
	if float(_parts.cool) <= 0.0:
		_parts.a += float(_parts.way) * pace / ROUND * delta
	var a: float = _parts.a
	var at := Vector2(cos(a), sin(a)) * ROUND
	var ahead := Vector2(-sin(a), cos(a)) * float(_parts.way)
	var turn: Node3D = _rows[1]
	turn.position = _on(at.x, at.y) + Vector3(0, 0.8 + 0.06 * absf(sin(t * 9.0)), 0)
	turn.rotation.y = -a
	(_rows[0] as Node3D).rotation = Vector3(0, 0, PI * 0.5)
	(_rows[0] as Node3D).rotate_object_local(Vector3.UP, -a * ROUND / 0.8)
	# How long the hero has been stood in its road.
	clock = clock + delta if absf(me.length() - ROUND) < 1.5 else 0.0
	if float(_parts.cool) > 0.0:
		return
	var to := me - at
	if to.length() < 5.0 and to.dot(ahead) > 1.3 and clock > SEES:
		_parts.way = -float(_parts.way)
		_parts.cool = 0.25
		clock = 0.0
		Sfx.ui("step_grass", -4.0)
		if _spoke == 0:
			_spoke = 1
			_say("It has seen you. It stops, thinks, and goes round the other way. 'Don't WAIT for it,' says Dolly Curd. 'Step in late.'")
	elif to.length() < 1.45 and to.dot(ahead) > 0.0:
		step_n += 1
		_parts.cool = 1.1
		_parts.way = -float(_parts.way)
		clock = 0.0
		Sfx.ui("land_heavy", -6.0)
		if step_n >= ROLLS[hard].size():
			_win(210 + 60 * hard, "agility", 600, "The cheese leans on you, and sighs, and lies down. Dolly Curd takes her first step since Tuesday, and falls over." if hard == 0
				else "It stops with its rim on your toes, and it is not even out of breath. 'It wants a view,' says Dolly Curd. 'I'll build it a view.'")
		else:
			_say("It stops against your shins, and goes back the way it came. Faster. (%d of %d)" % [step_n, ROLLS[hard].size()])


func _cheese_left() -> void:
	match what:
		"0":
			_track(15, 0.4)
			return
		"1":
			_bx(_on(1.9, 0) + Vector3(0, 0.3, 0), Vector3(2.0, 0.6, 1.9), WOOD)
			_wheel_of(_on(1.9, 0) + Vector3(0, 0.88, 0), true)
			_wall(Vector2(1.9, 0), 2.0, 1.9, position.y + 1.15)
			_awning(_on(1.9, 0), 2.8, Toff.RED)
			_sign(_on(3.9, 0.8), "DO NOT ROLL", -0.3)
			_person(Vector2(0, 1.0))
		"2":
			_piece("shop", _on(1.9, -0.3))
			_wall(Vector2(1.9, -0.3), 4.6, 3.2, position.y + 0.18)
			_wall(Vector2(1.9, 0.25), 3.6, 0.6, position.y + 1.03)
			_wall(Vector2(1.9, -1.4), 4.0, 0.2, position.y + 2.3)
			_wall(Vector2(1.9, -0.3), 5.0, 3.6, position.y + 2.5, position.y + 2.3, 1.2)
			_wheel_of(_on(1.9, -0.3) + Vector3(0, 4.3, 0), false).rotation.y = PI * 0.5
			_sign(_on(5.2, 1.2), "CHEESE, RETIRED", -0.3)
			_lamp_post(_on(-1.4, -1.0))
			_person(Vector2(0.4, 2.2))
	_ent(_on(2.0, 1.4), "A cheese pie, and no questions", "TAKE", _slice, 1.9)


func _slice() -> void:
	if not _today():
		_say("'One a day,' says Dolly Curd. 'It's watching.'")
		return
	Run.add_mat("meal_pie", int(what))
	Run.save()
	Sfx.ui("pickup")
	_say("%s. 'It wanted you to have it,' says Dolly Curd." % ["A cheese pie", "Two cheese pies"][int(what) - 1])


# ---------------------------------------------------------------- every frame, and a press

func step(delta: float) -> void:
	t += delta
	var h := _hero()
	var d := Vector2(h.x - _last.x, h.z - _last.z).length()
	speed = d / delta if delta > 0.0 and d < 3.0 else 0.0
	_last = h
	if _sign_n != null:
		_wave()
	if carry != null and not site in ["fox", "rope"]:
		carry.position = transform.affine_inverse() * h + Vector3(0, 2.25, 0)
		carry.rotation = Vector3(0, ow.hero_yaw - rotation.y, 0)
	if not _puff_n.is_empty():
		_gust += delta
		for b: Node3D in _puff_n:
			var a: float = b.get_meta("a")
			b.position = Vector3(cos(a), 0, sin(a)) * (1.0 + 3.0 * _gust) + Vector3(0, 0.8 + 1.5 * _gust + (1.0 if position.y == 0.0 else 0.0), 0)
			b.scale = Vector3.ONE * maxf(0.01, 1.3 - _gust)
		if _gust > 1.3:
			for b: Node3D in _puff_n:
				b.queue_free()
			_puff_n.clear()
			_gust = 0.0
	call("_%s_step" % site, delta)


var _gust := 0.0


func use() -> void:
	if what != "on":
		if site == "parade":
			_say("It is a straw coat on a stick. It is snoring. You put its collar straight.")
			return
		var l: Array = TALKED[site + what]
		_say(l[_n % l.size()])
		_n += 1
		return
	_say({
		"cart": ["'Follow the rut,' says Percy. 'Over the road. It'll be lying down. It's done this before.'", "'Stand on the MARK,' says Percy, 'and hold. I'd help, but I'm helping.'"][mini(step_n, 1)],
		"boats": "'Hop out on the stones,' says Ma Tallow, 'and be by them as they go past. %d'll do. I can lose a couple.'" % int(WANTED[hard]),
		"fire": "'Dip it in the paddy, run it round to where it's burning,' says Bernard. 'Don't jump about. And be quick: it spreads. I've seen it do it twice.'",
		"troupe": "'Walk up to one and it'll be off up,' says Mr Punt. 'Then it hangs about being admired. Get under, and JUMP.'",
		"toll": "'One plank at a time, from the pile,' says Desmond, 'and carry it out to the end of the last one. I'd do it, but who'd mind the toll?'",
		"fox": "'Follow the prints,' says Brother Vic. 'Go up to it when it isn't looking. When it looks: you're a tree. It knows you're not. It's manners.'",
		"rope": "'E to take hold,' says Walter. 'When it SAGS, one step back, toward the road. When it's tight, stand like a gatepost. Don't run off with it. My uncle ran off with it.'",
		"cheese": "'Get in front of it and it stops,' says Dolly Curd. 'But it's not daft. If it sees you stood waiting it'll turn round. Step in at the last minute.'",
		"parade": "It looks up at you with its whole face. It has been out for some time, and it is being brave about it. The candle is back in the trees.",
	}[site])
