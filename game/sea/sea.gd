extends Node3D

## The ninja cruiser Midnight, Robbin' Hood's Quay and the boat between them, with the people who stand there and the quest
## One More Hour (docs/NINJA_CRUISER.md; its words are data/quests_sea.json). Put in the land by sea_gate.gd and taken down by
## it. Fishing is sea_fish.gd's, riding a griffin sea_fly.gd's, the other ship sea_rival.gd's, the king on the quay sea_tide.gd's, the kraken and
## her barge sea_wool.gd's and the hoops' times sea_board.gd's. The decks, jetty and stair are ground (land.gd `deck`), so walking needs nothing from here; what stands on them is in the
## way through `solids`. What moves on the deck (the griffins, the kite) is sea_deck.gd's.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Parts := preload("res://sea/sea_kit.gd")
const Deck := preload("res://sea/sea_deck.gd")
const Fish := preload("res://sea/sea_fish.gd")
const Fly := preload("res://sea/sea_fly.gd")
const Rival := preload("res://sea/sea_rival.gd")
const Tide := preload("res://sea/sea_tide.gd")
const Wool := preload("res://sea/sea_wool.gd")
const Board := preload("res://sea/sea_board.gd")

const QUEST := "sea_hour"
const D := Land.SHIP_DECK
## Where the boat lies at either end, and the way it is rowed between them.
const BERTHS := {"quay": Vector3(654.0, 0, 272.0), "ship": Vector3(683.5, 0, 306.5)}
const ROW_S := 7.0
const HERRING := 7
## Where people stand: [who, place, turn].
const CREW := [["peg", Vector2(633, 265), 1.2], ["halyard", Vector2(704.5, 278), 1.57], ["verna", Vector2(703.5, 286), 1.9]]
const ASHORE := Vector2(628.5, 272.0)   # the family, once they have a place on land
const HANDS := [Vector2(692, 276), Vector2(691, 262), Vector2(705, 249)]

var ow: Node3D
var deck: Node3D
var fish: Node3D
var fly: Node3D
var rival: Node3D
var tide: Node3D
var wool: Node3D
var board: Node3D
var ents: Array = []
var solids: Array = []
var manual := false        # a robot steps this itself (tick)
var hands: Array = []
var folk := {}             # id -> its ent
var _boat: Node3D
var _boat_at := "quay"
var _row := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _look := 0.0
var _hung: Variant = null  # the chunk that holds `ents` now
var _aboard := false
var _over := false         # on the Illumination's deck
var _whistle: Dictionary = {}
var _family: Node3D
var _home := false         # the family is ashore
var _paid := false


func _ready() -> void:
	_teach()
	var ship := Node3D.new()
	ship.position = Vector3(Land.SHIP.x, 0, Land.SHIP.y)
	add_child(ship)
	Parts.put(ship, "hull", Vector3.ZERO, 0.05)
	Parts.put(ship, "tower", Vector3.ZERO, 0.035)
	Parts.put(ship, "stair")
	Parts.put(ship, "glow")
	Parts.put(ship, "dragon", Vector3(0, 7.0, -61.5), 0.05)
	var quay := Node3D.new()
	quay.position = Vector3(Land.SHIP.x - 54.0, 0, Land.SHIP.y)
	add_child(quay)
	Parts.put(quay, "quay")
	Parts.put(quay, "quay_glow")
	for l: Vector3 in [Vector3(650.0, 3.6, 268.0), Vector3(690.0, D + 3.2, 275.6), Vector3(706.6, D + 3.2, 284.5)]:
		var lamp := OmniLight3D.new()
		lamp.position = l
		lamp.light_color = Color("#FFB347")
		lamp.light_energy = 1.4
		lamp.omni_range = 9.0
		add_child(lamp)
	_boat = Node3D.new()
	add_child(_boat)
	Parts.put(_boat, "boat")
	Parts.put(_boat, "boat_glow")
	_boat_at = "ship" if ow.hero_pos.x > 665.0 else "quay"
	_moor()
	# The castle's stone foot, the two turrets, lantern posts, the quay's gate, office and rack.
	solids = [Solids.box(711.6, 269.0, 0.0, 9.6, 29.0, -INF, D + 13.0), Solids.box(711.8, 244.0, 0.0, 5.6, 5.6, -INF, D + 4.2),
		Solids.box(711.8, 296.5, 0.0, 5.6, 5.6, -INF, D + 4.2), Solids.box(631.5, 277.4, 0.0, 5.0, 4.0, -INF, 5.6)]
	for p: Vector3 in [Vector3(690, 272, 0.12), Vector3(690, 279.2, 0.12), Vector3(706.6, 253.5, 0.12), Vector3(706.6, 284.5, 0.12), Vector3(636, 265.1, 0.4), Vector3(636, 270.9, 0.4),
			Vector3(638.4, 272.6, 0.6), Vector3(635.0, 277.2, 0.7)]:
		solids.append(Solids.box(p.x, p.y, 0.0, p.z * 2.0, p.z * 2.0, -INF, Land.height(p.x, p.y) + 2.6))
	for c: Array in CREW:
		_stand(c[0], c[1], c[2])
	_spot("quay", Land.QUAY + Vector2(4, 0), "LOOK", _say.bind("Robbin' Hood's Quay. Steals from the rich, gives to the crabs."))
	_spot("cruiser", Vector2(697, 279), "LOOK", _say.bind("The Midnight. A castle, a runway and a dragon, all pretending very hard to be a rock."))
	_spot("sea_boat", Vector2(656.4, 268.4), "ROW OUT", _ride.bind("ship"))
	_spot("sea_boat_back", Vector2(684.0, 303.0), "ROW BACK", _ride.bind("quay"))
	for i in (2 if Kit.Look.lean() else 3):
		var h: Node3D = Parts.person(self, "hand")
		h.position = Vector3(HANDS[i].x, D, HANDS[i].y)
		h.rotation.y = 1.3 * i
		hands.append(h)
	deck = Deck.new()
	deck.sea = self
	add_child(deck)
	fish = Fish.new()
	fish.sea = self
	add_child(fish)
	fly = Fly.new()
	fly.sea = self
	add_child(fly)
	tide = Tide.new()
	wool = Wool.new()
	board = Board.new()
	for n: Node3D in [tide, wool, board]:
		n.sea = self
		add_child(n)
		solids.append_array(n.solids)
	_home = done()
	_house()
	_watch()


## The captain of the Illumination joins the tables of foes and loot, whose files are in the full core pack (as sea_kit.gd's
## people join rig.json's): copies with her in them take their places.
static func _teach() -> void:
	for t: Array in [["foes", "quest", "foe"], ["loot", "tables", "loot"]]:
		var file: Dictionary = Content.file(t[0])
		if not (file[t[1]] as Dictionary).has("npc_maud"):
			file = file.duplicate()
			file[t[1]] = (file[t[1]] as Dictionary).merged(Quests.opt("quests_sea", t[2]))
			Content._files[t[0]] = file


## The pack may be let go of: nothing of it is left in the chunks.
func leave() -> void:
	_unhang()
	fly.leave()
	tide.leave()
	wool.leave()
	for k: String in ["race_lines", "race_marks"]:
		ow.remove_meta(k)
	if _row >= 0.0:
		ow._leaving = false
	ow._collect_ents()
	Parts.forget()


static func _say(text: String) -> void:
	Run.captions.append(text)


func _spot(id: String, at: Vector2, verb: String, use: Callable) -> Dictionary:
	var e := {"id": id, "type": "spot", "pos": Vector3(at.x, Land.walk_height(at.x, at.y), at.y), "label": "", "height": 1.6, "verb": verb, "use": use, "node": null}
	for pl: Dictionary in Land.PLACES:
		if pl.id == id:
			e.label = pl.label
	ents.append(e)
	return e


func _stand(id: String, at: Vector2, turn: float) -> Dictionary:
	var n: Node3D = Parts.person(self, id)
	n.position = Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
	n.rotation.y = turn
	var e := {"id": id, "type": "npc", "pos": n.position, "label": str(Quests.NPCS.get(id, id.capitalize())), "height": 2.1, "node": n}
	folk[id] = e
	ents.append(e)
	return e


# ---------------------------------------------------------------- the quest's state

static func done() -> bool:
	return Quests.cond("quest:" + QUEST)


## The number of the step a quest of the sea stands at: -1 not taken, 99 done.
static func stage(id: String) -> int:
	return 99 if Quests.cond("quest:" + id) else int(Quests.state(id).get("step", 0)) if Quests.active(id) else -1


static func at() -> int:
	return stage(QUEST)


static func passed(what: String) -> void:
	Quests.step_event("sea", what)


# ---------------------------------------------------------------- each frame

func _process(delta: float) -> void:
	if not manual:
		tick(delta)


func tick(delta: float) -> void:
	if ow == null or ow.duel != null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		_hang()
		_watch()
	if _row >= 0.0:
		_rowing(delta)
	else:
		_boat.position.y = Land.WATER_Y + 0.05 * sin(ow._t * 1.3)
	deck.tick(delta)
	fish.tick(delta)
	fly.tick(delta)
	tide.tick(delta)
	wool.tick(delta)
	board.tick(delta)
	if rival != null:
		rival.tick(delta)


## What stands here belongs to the chunk the hero is in, so that the land's own code finds it wherever they are aboard; what is
## solid goes to the chunk its middle is in, each time that chunk is built.
func _hang() -> void:
	var c: Vector2i = ow.terrain._chunk_of(ow.hero_pos)
	for k: Vector2i in ow._chunks:
		var ch: Dictionary = ow._chunks[k]
		if int(ch.get("sea", 0)) < solids.size():
			for s: Array in solids.slice(int(ch.get("sea", 0))):
				if ow.terrain._chunk_of(Vector3(s[0], 0, s[1])) == k:
					ch.solids.append(s)
			ch["sea"] = solids.size()
	var here: Variant = ow._chunks.get(c)
	if here != null and (_hung == null or not is_same(here, _hung)):
		_unhang()
		here.ents.append_array(ents)
		_hung = here
		ow._collect_ents()


func _unhang() -> void:
	if _hung != null:
		for e in ents:
			_hung.ents.erase(e)
	_hung = null


## `ents` has changed.
func _relist() -> void:
	if _hung != null:
		_unhang()
		_hang()


## Things that follow the quests and not the clock.
func _watch() -> void:
	if fly.on:
		return
	var far: bool = ow.hero_pos.x > 700.0 and ow.hero_pos.z < 190.0
	var on: bool = ow.hero_pos.x > 684.0 and ow.hero_pos.y > 6.0 and not far
	if on != _aboard or far != _over:
		_aboard = on
		_over = far
		if on or far:
			ow.hud.announce("The Midnight" if on else "The Illumination", 2600)
	if rival == null and stage("sea_wings") == 99:
		rival = Rival.new()
		rival.sea = self
		add_child(rival)
		solids.append_array(rival.solids)
	if stage("sea_catch") == 0 and Run.mat("herring") >= HERRING:
		passed("herring")
	_derek(far)
	deck.verbs()
	fish.verbs()
	var side := "ship" if ow.hero_pos.x > 670.0 else "quay"
	if _row < 0.0 and side != _boat_at:  # come another way (fast travel, a fall): the boat is where you are
		_boat_at = side
		_moor()
	if not _paid and str(Run.data.flags.get(QUEST, "")) == "gave" and not Run.data.flags.has("sea_hat"):
		_paid = true
		Run.data.flags["sea_hat"] = 1
		Run.data.gold = maxi(0, int(Run.data.gold) - 200)
		Run.captions.append("Your 200 garlic goes in the hat. A deckhand pretends not to see how much.")
		Run.save()
	# The family moves ashore when nobody is looking: once the hero has been rowed back.
	if not _home and done() and ow.hero_pos.x < 600.0:
		_home = true
		_house()


## Where the Major, Lan and the children stand: by the kite once it is down, on the quay when it is all over.
func _house() -> void:
	var down: bool = at() >= 6
	if folk.has("binh"):
		ents.erase(folk.binh)
		folk.binh.node.queue_free()
		folk.erase("binh")
	if _family != null:
		_family.queue_free()
		_family = null
	if down:
		var p := ASHORE if _home else Vector2(694.4, deck.kite.position.z - 0.5)
		var b := _stand("binh", p, 1.4 if _home else 2.6)
		_family = Node3D.new()
		_family.position = b.pos + (Vector3(-1.4, 0, -0.6) if _home else Vector3(0.2, 0, -2.6))
		_family.rotation.y = 1.2 if _home else 1.4
		add_child(_family)
		var spots := [Vector3(0, 0, 0.5), Vector3(-0.8, 0, 0.35), Vector3(0.75, 0, 0.3), Vector3(-0.42, 0, -0.35), Vector3(0.35, 0, -0.45), Vector3(0.95, 0, -0.55)]
		for i in 6:
			var kid := Parts.put(_family, "kin%d" % i, spots[i], 0.02)
			kid.rotation.y = 0.35 * sin(i * 2.3)
	if _hung != null:
		_unhang()
		_hang()
	ow._collect_ents()


## Once he is the hero's to ride he is where they are: at once on the other ship (there is no other way off it), and for a
## whistle on the quay.
func _derek(far: bool) -> void:
	if not fly.trusted():
		return
	var g: Dictionary = deck.flock[0]
	if g.state != "stand":
		return
	var here := "far" if far else "ship" if ow.hero_pos.x > 670.0 else "quay"
	if wool.aboard():
		here = "wool"
	if here in ["far", "wool"] and fly.side != here:
		fly.side = here
		deck._put(g, Vector3(722, 7.0, 127) if far else Vector3(656, 1.3, 168.6), PI)
		deck._again()
	elif here == "ship" and fly.side != "ship":
		fly.side = "ship"
		deck._fly_home(g)
		deck._gone(g)
	var want: bool = here == "quay" and fly.side != "quay"
	if want and _whistle.is_empty():
		_whistle = _spot("sea_whistle", Vector2(643.0, 269.4), "WHISTLE", _call_derek)
		_whistle.label = "Whistle for Derek"
		_relist()
	elif not want and not _whistle.is_empty():
		if _hung != null:
			_hung.ents.erase(_whistle)
		ents.erase(_whistle)
		_whistle = {}
		ow._collect_ents()


func _call_derek() -> void:
	var g: Dictionary = deck.flock[0]
	if g.state != "stand":
		return
	Sfx.ui("bell")
	Run.captions.append("You whistle. Out on the ship, somebody sighs like a bellows.")
	fly.side = "quay"
	deck._gone(g)
	deck._fly_home(g, Vector3(646.5, 1.2, 269.3))


# ---------------------------------------------------------------- the boat

func _moor() -> void:
	var b: Vector3 = BERTHS[_boat_at]
	_boat.position = Vector3(b.x, Land.WATER_Y, b.z)
	_boat.rotation.y = -1.45 if _boat_at == "quay" else -0.4


func _ride(to: String) -> void:
	if _row >= 0.0:
		return
	if at() < 0:
		Run.captions.append("Peg: \"Oi. That's my boat. Talk to me first, then get in it.\"")
		return
	if deck.busy() and to == "quay":
		Run.captions.append("Not now. There is a kite up there with seven people in it.")
		return
	_boat_at = "quay" if to == "ship" else "ship"  # it waits where you need it
	_moor()
	_from = _boat.position
	_to = BERTHS[to]
	_row = 0.0
	ow._leaving = true
	ow.near = {}
	for i in 4:
		get_tree().create_timer(0.1 + i * 1.1).timeout.connect(Sfx.ui.bind("oar", -9.0))
	Run.captions.append("Peg rows. \"Sit in the middle. The middle. That's an end.\"" if to == "ship" else "Peg rows you home and tells you about a crab for all of it.")
	_boat_at = to


func _rowing(delta: float) -> void:
	_row += delta / ROW_S
	var k := smoothstep(0.0, 1.0, clampf(_row, 0.0, 1.0))
	var bend := Vector3(8.0, 0, 9.0) * sin(k * PI) * 0.6
	var p := _from.lerp(_to, k) + bend
	var ahead := _from.lerp(_to, minf(1.0, k + 0.03)) + Vector3(8.0, 0, 9.0) * sin(minf(1.0, k + 0.03) * PI) * 0.6
	p.y = Land.WATER_Y + 0.07 * sin(_row * 16.0)
	if p.distance_to(ahead) > 0.05:
		_boat.rotation.y = lerp_angle(_boat.rotation.y, atan2(-(ahead.x - p.x), -(ahead.z - p.z)), clampf(delta * 3.0, 0.0, 1.0))
	_boat.position = p
	_boat.rotation.z = 0.05 * sin(_row * 16.0 + 1.0)
	var way := _boat.transform
	var peg: Node3D = folk.peg.node
	peg.position = way * Vector3(0, 0.2, 1.5)
	peg.rotation.y = _boat.rotation.y
	ow.hero_pos = way * Vector3(0, 0.2, -0.7)
	ow.hero_yaw = _boat.rotation.y
	ow.hero.position = ow.hero_pos
	ow.hero.rotation.y = ow.hero_yaw
	ow.cam_yaw = lerp_angle(ow.cam_yaw, ow.hero_yaw, clampf(delta * 1.5, 0.0, 1.0))
	if _row < 1.0:
		return
	_row = -1.0
	_boat.rotation.z = 0.0
	_moor()
	var q := Vector2(685.0, 302.0) if _boat_at == "ship" else Vector2(654.0, 268.4)
	ow.hero_pos = Vector3(q.x, Land.walk_height(q.x, q.y), q.y)
	ow.hero_yaw = PI * 0.5 if _boat_at == "quay" else 0.0
	ow.cam_yaw = ow.hero_yaw
	ow.mover.reset_motion()
	ow._leaving = false
	peg.position = folk.peg.pos
	peg.rotation.y = CREW[0][2]
