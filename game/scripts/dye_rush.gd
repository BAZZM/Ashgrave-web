extends Node3D
## The Dye Rush (docs/CITIES.md, "The Dye Rush"): Dolly Mordant has three vats and two arms, and every ninja clan in the dale wants its
## jackets back by nightfall. The knocker by the wharf's road begins it (and gives it up). The hero takes a white jacket from the basket,
## dips it in one vat or more, and hangs it on the line under the lantern of the same colour, until the line is full or LIMIT is out.
## A dip is a short timing: a ring closes on a band, and the use button inside it is a good one; too soon is pale, too late is a board.
## A freelance crow comes for what is hung, and is run off by running at it.
##
## A node overworld_scity.gd adds to the land once; in the east's pack. All of it is in the wharf's own frame (overworld_scity.gd
## `_wharf_frame`: x downstream, z out over the water). While a rush is on the ordinary use button does whatever is to be done where the
## hero stands (`_what`): one entry of the land's that goes where they go. The overworld's metas "racing" and "race_lines" are set, as
## paper_round.gd sets them. Save key `dye` {best, paid, clean}; feats for data/quests_city.json. Test: dye_rush_bot.gd (check `dye-rush`).

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Paint := preload("res://scripts/mats.gd")

const BOARD := Vector2(-7.0, -14.9)      # the knocker
const BASKET := Vector2(-4.4, -14.7)
const LINE_Z := -17.6                    # from a bamboo of its own to the end posts of the two drying racks (overworld_scity.gd RACKS)
const LINE_X := [0.45, 9.0]
const PEGS := [1.05, 2.2, 3.35, 4.5, 5.95, 7.1]
const MID := Vector2(1.5, -14.5)
const DOLLY := Vector2(1.42, -14.8)      # where she stands (land.gd PLACES), between two of her vats
const FAR := 24.0                        # further than this from the middle and the rush is off
const NEAR := 75.0
const GROUND := 0.8

const WELD := 1
const MADDER := 2
const WOAD := 4
## The vats, by overworld_scity.gd GREAT_VATS: [x, what it gives, seconds until a dip is good, seconds until it is ruined].
const VATS := [[8.8, WELD, 0.6, 1.15], [3.9, MADDER, 0.75, 1.35], [-1.0, WOAD, 0.95, 1.6]]
const VAT_Z := -12.0
const VAT_REACH := 4.2
## By what is in it: white, the three, and what they make; the last is a jacket that has been left in.
const NAMES := ["white", "yellow", "red", "orange", "blue", "green", "purple", "black", "ruined"]
const COLS := [Color("#EDE6D4"), Color("#D2A93C"), Color("#B8403A"), Color("#D27A35"), Color("#4468A8"), Color("#4F8A58"), Color("#7E519A"), Color("#23222E"), Color("#5E5140")]

const OPEN := 3              # orders showing at once
const LIMIT := 120.0
## [seconds or less, what it is called, garlic], each paid once.
const MEDALS := [[LIMIT, "the Damp Peg", 80], [70.0, "the Brass Peg", 160], [45.0, "the Golden Peg", 350]]
const SPOTLESS := 150        # once: a rush with no jacket spoilt
const XP := 150

const CROW_STAYS := 6.0      # seconds it tugs before it has the jacket
const CROW_FEARS := 2.8
const AWAY := Vector3(16, 9, 2)

const PALE := ["Too soon. It has gone the colour of an apology. Dip it again.", "Pale. That's not a colour, that's a rumour. Again."]
const BOARDS := ["\"That's not a jacket now, love, that's a DOOR,\" says Dolly. Into the river with it.", "Left in. It stands up on its own and leaves by the river.",
	"\"Stiff as my uncle,\" says Dolly. \"And he'd been dead a week.\" Into the river."]
const WRONG := ["Nobody ordered that. The river takes it, and looks better for it.", "Off it goes downstream. Somewhere a duck is about to join a clan."]
const SHOOED := ["The crow drops it and says it was only looking.", "Off goes the crow. It had a receipt, it says."]

var ow: Node3D
var city: GDScript               # overworld_scity.gd: the wharf's frame and its cloth
var running := false
var blacks := false              # Dolly's second quest: four, all black
var t := 0.0
var hand := -1                   # what the hero carries: -1 nothing, else what is in it
var dip := {}                    # {vat, t}
var pegs: Array = []             # [{want, state: 0 to come, 1 asked for, 2 hung, lamp, coat}]
var spoilt := 0
var last := {}
var crow := {}
var _pale := 0
var _root: Node3D
var _coat: MeshInstance3D        # the one on the hero's back
var _pole: Node3D
var _ring: Node3D
var _hoop: MeshInstance3D
var _band: MeshInstance3D
var _under: Node3D               # the one in the vat
var _gone: Array = []            # on their way down the river: [node, seconds, from, to]
var _meshes := {}
var _board_e := {}
var _use_e := {}
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _look := 0.0
var _home := -1.0                # seconds until the line is cleared
var _pop := 0.0
var _now := 0.0
var _n := {}
var _f := Transform3D.IDENTITY
var _inv := Transform3D.IDENTITY
var _rng := RandomNumberGenerator.new()


static func save() -> Dictionary:
	if not (Run.data.get("dye") is Dictionary):
		Run.data["dye"] = {"best": 0.0, "paid": 0, "clean": 0}
	return Run.data["dye"]


func _ready() -> void:
	_rng.randomize()
	_f = city._wharf_frame()
	_inv = _f.affine_inverse()


func _exit_tree() -> void:
	if running and is_instance_valid(ow):
		_clear()


## Where the hero is, in the wharf's frame.
func me() -> Vector2:
	var p: Vector3 = _inv * Vector3(ow.hero_pos.x, 0, ow.hero_pos.z)
	return Vector2(p.x, p.z)


static func _time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]


func _asked(feat: String) -> bool:
	for id: String in Quests.QUESTS:
		if id.begins_with("city_dye") and Quests.active(id) and str(Quests.step(id).get("feat", "")) == feat:
			return true
	return false


## A deed a quest asks for. The save keeps it, so that one done before it was asked for counts.
func _feat(id: String) -> void:
	var had: Array = Run.data.get("feats", [])
	if not had.has(id):
		had.append(id)
	Run.data["feats"] = had
	Quests.step_event("feat", id)


func _say(of: String, lines: Array) -> void:
	_n[of] = int(_n.get(of, -1)) + 1
	if Run.captions.size() < 2:
		Run.captions.append(lines[int(_n[of]) % lines.size()])


func _sound(name_: String, db: float, pitch := 1.0) -> void:
	if ow.sfx != null:
		ow.sfx.play(name_, db, 0.05, pitch)


# ---------------------------------------------------------------- the rush

## The knocker: a rush begins, or the one on is given up.
func knock() -> void:
	if running:
		stop("You knock again. Dolly hangs up her apron, looks at it, and puts it back on. The rush does not count.")
		return
	if ow.get_meta("racing", false):
		Run.captions.append("One thing at a time. You are already against a clock.")
		return
	if _root == null:
		_build()
	_wipe()
	blacks = _asked("dye_black")
	var orders: Array = [7, 7, 7, 7]
	if not blacks:
		# Always as much work: two of one dip, the three of two, and one of all three.
		var ones: Array = [WELD, MADDER, WOAD]
		ones.remove_at(_rng.randi() % 3)
		orders = ones + [3, 5, 6, 7]
		for i in range(orders.size() - 1, 0, -1):
			var j := _rng.randi() % (i + 1)
			var o: int = orders[i]
			orders[i] = orders[j]
			orders[j] = o
	for i in orders.size():
		pegs.append({"want": orders[i], "state": 0, "lamp": null, "coat": null})
	running = true
	t = 0.0
	spoilt = 0
	hand = -1
	dip = {}
	crow.visits = 2
	crow.next = -1.0
	ow.set_meta("racing", true)
	_open()
	_sound("block", -4.0, 0.7)
	Sfx.ui("bell")
	var best := float(save().best)
	if blacks:
		Run.captions.append("Four jackets, all of them black: one dip in every vat. Then hang them where nobody will find them.")
	else:
		Run.captions.append("White from the basket, colour from the vats, then on the line. The marks on each lantern say which vats.%s" % (" Your best: %s." % _time(best) if best > 0.0 else ""))
	print("DYE start %s" % [orders])
	_offer()
	_read_out()


## Orders come up as pegs are filled, OPEN at a time.
func _open() -> void:
	var n := pegs.filter(func(p: Dictionary) -> bool: return p.state == 1).size()
	for i in pegs.size():
		if n >= OPEN:
			return
		if pegs[i].state == 0:
			_want(i)
			n += 1


func _want(i: int) -> void:
	var p: Dictionary = pegs[i]
	p.state = 1
	if p.lamp == null:
		p.lamp = _show(_root, _lantern(p.want), Vector3(PEGS[i], GROUND + 3.05, LINE_Z), _glow())
	p.lamp.visible = true


func hung() -> int:
	return pegs.filter(func(p: Dictionary) -> bool: return p.state == 2).size()


func _wanted() -> Array:
	return pegs.filter(func(p: Dictionary) -> bool: return p.state == 1).map(func(p: Dictionary) -> int: return p.want)


func stop(why: String) -> void:
	last = {"why": "stop", "t": t, "hung": hung()}
	if why != "":
		Run.captions.append(why)
	print("DYE stop t=%.1f hung=%d" % [t, hung()])
	_end(0.0)


func _lose() -> void:
	last = {"why": "late", "t": t, "hung": hung()}
	Run.captions.append("Nightfall. %d of %d on the line. \"They'll have to go home in their vests,\" says Dolly. \"Very quiet vests.\"" % [hung(), pegs.size()])
	Sfx.ui("tell")
	print("DYE late hung=%d" % hung())
	_end(3.0)


func _win() -> void:
	var sv := save()
	last = {"why": "won", "t": t, "hung": pegs.size(), "spoilt": spoilt, "blacks": blacks}
	Run.train("alchemy", XP)
	if blacks:
		Run.captions.append("Four black jackets, in %s. You look away for a moment, and there are none." % _time(t))
	else:
		var best := float(sv.best)
		if best <= 0.0 or t < best:
			sv.best = snappedf(t, 0.01)
		Run.captions.append("The line is full, in %s. %s" % [_time(t), "Your best yet." if best <= 0.0 or t < best else "Your best is %s." % _time(best)])
		var lines := ["It is a peg. It is damp.", "It holds anything but a grudge.", "Do not hang anything on it. It will want a rest."]
		while int(sv.paid) < MEDALS.size() and t <= float(MEDALS[int(sv.paid)][0]):
			var m: Array = MEDALS[int(sv.paid)]
			Run.captions.append("You win %s and %d garlic. %s" % [m[1], m[2], lines[int(sv.paid)]])
			sv.paid = int(sv.paid) + 1
			Run.data.gold += int(m[2])
		if spoilt == 0 and int(sv.get("clean", 0)) == 0:
			sv["clean"] = 1
			Run.data.gold += SPOTLESS
			Run.captions.append("Not one jacket spoilt. The river sends its complaints, and Dolly %d garlic." % SPOTLESS)
	Sfx.ui("quest")
	print("DYE won t=%.1f spoilt=%d paid=%d" % [t, spoilt, int(sv.paid)])
	_end(12.0)
	_feat("dye_black" if blacks else "dye_rush")
	if not blacks and t <= float(MEDALS[1][0]):
		_feat("dye_brass")
	Run.save()


## However it ends: the prompts, the marks and the jacket on the hero's back are gone. The line is cleared `home` seconds on.
func _end(home: float) -> void:
	running = false
	hand = -1
	dip = {}
	_clear()
	for p: Dictionary in pegs:
		if p.lamp != null:
			p.lamp.visible = false
	if int(crow.get("at", -1)) >= 0:
		_crow_off(false)
	_home = home
	if home <= 0.0:
		_wipe()
	_offer()


func _clear() -> void:
	ow.remove_meta("racing")
	ow.set_meta("race_lines", [])
	if is_instance_valid(_pole):
		_pole.queue_free()
	_pole = null
	_coat = null
	if is_instance_valid(_ring):
		_ring.visible = false
		_under.visible = false


func _wipe() -> void:
	_home = -1.0
	for p: Dictionary in pegs:
		for k: String in ["lamp", "coat"]:
			if is_instance_valid(p[k]):
				(p[k] as Node).queue_free()
	pegs = []


# ---------------------------------------------------------------- the use button

## What the button does here: [the word on it, which vat].
func _what() -> Array:
	if not dip.is_empty():
		var v: Array = VATS[dip.vat]
		return ["WAIT" if dip.t < float(v[2]) else "PULL OUT", dip.vat]
	var p := me()
	if p.distance_to(BASKET) < 2.0:
		return ["TAKE" if hand < 0 else "" if hand == 0 else "SWAP", 0]
	if hand < 0:
		return ["", 0]
	if p.y < -16.0 and p.y > -19.4 and p.x > PEGS[0] - 1.6 and p.x < PEGS[-1] + 1.6:
		return ["HANG" if _wanted().has(hand) else "BIN IT" if hand > 0 else "", 0]
	var vat := -1
	var near := VAT_REACH
	for i in VATS.size():
		var d := p.distance_to(Vector2(VATS[i][0], VAT_Z))
		if d < near:
			near = d
			vat = i
	if vat >= 0 and hand & int(VATS[vat][1]) == 0:
		return ["DIP", vat]
	return ["", 0]


func use() -> void:
	if not running:
		return
	var w := _what()
	match str(w[0]):
		"TAKE":
			_carry(0)
			_sound("pickup", -8.0, 1.1)
		"SWAP":
			_drown(hand)
			_carry(0)
		"DIP":
			dip = {"vat": w[1], "t": 0.0}
			ow.hero.play(&"cast", 0, 0.08)
			_sound("land", -9.0, 1.3)
		"WAIT", "PULL OUT":
			_pull()
		"HANG":
			_hang()
		"BIN IT":
			_drown(hand)
			_carry(-1)
			_say("wrong", WRONG)
	_offer()
	_read_out()


func _carry(what: int, pale := 0) -> void:
	hand = what
	_pale = pale
	_pop = 1.0
	if _pole == null and ow.hero != null:
		# On a bamboo on the back, over the head, as a clan carries its flag: it can be seen from everywhere.
		_pole = Node3D.new()
		var o := Toff._new()
		Toff._bar(o, Vector3(0, 0.9, 0.3), Vector3(0, 3.05, 0.36), 0.05, city.STRAW)
		Toff._bar(o, Vector3(-0.52, 2.98, 0.36), Vector3(0.52, 2.98, 0.36), 0.045, city.STRAW)
		_show(_pole, _mesh(o))
		_coat = _show(_pole, null, Vector3(0, 2.97, 0.36))
		ow.hero.add_child(_pole)
	if _pole != null:
		_pole.visible = hand >= 0
		if hand >= 0:
			_coat.mesh = _jacket(hand, pale)


## Pulled out of the vat, or left in it.
func _pull() -> void:
	var v: Array = VATS[dip.vat]
	var s: float = dip.t
	dip = {}
	if s < float(v[2]):
		_carry(hand, int(v[1]))
		_say("pale", PALE)
		_sound("block", -10.0, 1.4)
		print("DYE pale %.2f" % s)
	elif s < float(v[3]):
		_carry(hand | int(v[1]))
		_sound("spell_ward", -12.0, 1.3)
		_sound("coin", -12.0, 0.9)
		print("DYE dipped %s %.2f" % [NAMES[hand], s])
	else:
		spoilt += 1
		_carry(-1)
		_drown(8, Vector3(v[0], GROUND + 1.6, VAT_Z), false)
		_say("late", BOARDS)
		_sound("clang", -12.0, 0.7)
		print("DYE ruined %.2f" % s)


func _hang() -> void:
	var best := -1
	for i in pegs.size():
		if pegs[i].state == 1 and pegs[i].want == hand and (best < 0 or absf(PEGS[i] - me().x) < absf(PEGS[best] - me().x)):
			best = i
	var p: Dictionary = pegs[best]
	p.state = 2
	p.lamp.visible = false
	if p.coat == null:
		p.coat = _show(_root, _jacket(hand), Vector3(PEGS[best], GROUND + 2.05, LINE_Z))
	p.coat.visible = true
	_carry(-1)
	var n := hung()
	_sound("coin", -7.0, 0.9 + 0.07 * n)
	_sound("step_wood", -8.0, 1.2)
	print("DYE hung %s peg=%d n=%d t=%.1f" % [NAMES[p.want], best, n, t])
	_open()
	# The crow has an eye for the second to go up, and for the last but one.
	if float(crow.next) < 0.0 and int(crow.visits) > 0 and int(crow.at) < 0 and n >= (2 if int(crow.visits) > 1 else pegs.size() - 2):
		crow.next = _rng.randf_range(1.5, 4.0)
	if n == pegs.size():
		_win()


## Into the river with it, and away downstream with its colour behind it.
func _drown(what: int, from := Vector3.INF, counts := true) -> void:
	if counts and what > 0:
		spoilt += 1
	var p := me()
	if from == Vector3.INF:
		from = Vector3(p.x, GROUND + 2.2, p.y)
	var n := Node3D.new()
	_root.add_child(n)
	_show(n, _jacket(what))
	var o := Toff._new()
	Toff._lathe(o, Vector3.ZERO, [[1.0, 0.0], [0.0, 0.01]], 10, [(COLS[what] as Color).lerp(Color("#2A4A5C"), 0.25)], 0.22)
	var trail := _show(n, _mesh(o))
	trail.material_overlay = null
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.visible = false
	_gone.append([n, 0.0, from, Vector3(clampf(from.x + 1.5, -4.0, 9.0), Land.WATER_Y + 0.08, -4.4), false])
	_sound("whoosh", -9.0, 0.9)


# ---------------------------------------------------------------- the crow

func _crow_tick(delta: float) -> void:
	var n: Node3D = crow.node
	if int(crow.at) < 0 and running and float(crow.next) >= 0.0:
		crow.next = float(crow.next) - delta
		if float(crow.next) < 0.0:
			var on: Array = range(pegs.size()).filter(func(i: int) -> bool: return pegs[i].state == 2)
			if not on.is_empty():
				crow.at = on[_rng.randi() % on.size()]
				crow.visits = int(crow.visits) - 1
				crow.t = 0.0
				crow.from = AWAY
				crow.to = Vector3(PEGS[crow.at], GROUND + 2.12, LINE_Z)
				n.visible = true
				_sound("whoosh_2", -8.0, 1.3)
				print("DYE crow at=%d" % crow.at)
	if not n.visible:
		return
	crow.t = float(crow.t) + delta
	var fly := clampf(float(crow.t) / 1.3, 0.0, 1.0)
	n.position = (crow.from as Vector3).lerp(crow.to, fly) - Vector3.UP * sin(fly * PI) * 1.2
	var way: Vector3 = crow.to - crow.from
	n.rotation = Vector3(0.0, atan2(way.x, way.z), 0.0) if fly < 1.0 else Vector3(0.35 + 0.35 * sin(_now * 11.0), PI, 0.0)
	for k in 2:
		(crow.wings[k] as Node3D).rotation.z = (sin(_now * 19.0) * 0.8 if fly < 1.0 else 0.5 + 0.3 * sin(_now * 11.0)) * (1.0 if k == 0 else -1.0)
	if int(crow.at) < 0:
		if fly >= 1.0:
			n.visible = false
		return
	var p: Dictionary = pegs[crow.at]
	if fly < 1.0:
		return
	if not crow.said:
		crow.said = true
		_sound("tell", -6.0, 1.7)
		_say("crow", ["A crow has hold of the %s one. RUN at it!" % NAMES[p.want]])
	if me().distance_to(Vector2(PEGS[crow.at], LINE_Z)) < CROW_FEARS:
		_say("shooed", SHOOED)
		_sound("leap", -8.0, 1.6)
		print("DYE crow shooed")
		_crow_off(false)
	elif float(crow.t) > 1.3 + CROW_STAYS:
		Run.captions.append("The crow leaves with the %s one. It is a hood now. It suits it. Do another." % NAMES[p.want])
		print("DYE crow stole %s" % NAMES[p.want])
		_crow_off(true)


func _crow_off(with: bool) -> void:
	var i: int = crow.at
	crow.at = -1
	crow.said = false
	crow.t = 0.0
	crow.from = crow.node.position
	crow.to = AWAY
	(crow.loot as MeshInstance3D).visible = with
	if with:
		(crow.loot as MeshInstance3D).mesh = _jacket(pegs[i].want)
		pegs[i].coat.visible = false
		_want(i)
	if int(crow.visits) > 0 and hung() >= pegs.size() - 2:
		crow.next = _rng.randf_range(4.0, 7.0)


# ---------------------------------------------------------------- each frame

func _process(delta: float) -> void:
	_now += delta
	var here: Vector3 = ow.hero_pos
	var far := me().distance_to(MID)
	if far > NEAR:
		if running:
			stop("The rush is off. The clans will wear what they came in.")
		if _root != null and far > NEAR + 15.0:
			_root.queue_free()
			_root = null
			pegs = []
			_gone = []
			_meshes = {}
			crow = {}
		return
	if _root == null:
		_build()
	_vel = here - _was if _was.distance_to(here) < 4.0 else Vector3.ZERO
	_was = here
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_place()
	tick(minf(delta, 0.25))
	_pose(minf(delta, 0.25))
	_offer()


func tick(delta: float) -> void:
	if running:
		if ow.duel != null or ow._leaving:
			stop("You drop the jackets to deal with it. The rush does not count.")
		elif me().distance_to(MID) > FAR:
			stop("You wander off. Behind you, Dolly tells four clans to come back Thursday.")
		elif ow.hud != null and ow.hud.screen != "":
			return  # a page is open: everything waits
	if _home >= 0.0:
		_home -= delta
		if _home < 0.0:
			_wipe()
	if not running:
		return
	t += delta
	_round_her(delta)
	if not dip.is_empty():
		dip.t = float(dip.t) + delta
		var v: Array = VATS[dip.vat]
		if float(dip.t) >= float(v[3]) or me().distance_to(Vector2(v[0], VAT_Z)) > VAT_REACH + 1.2:
			dip.t = maxf(dip.t, v[3])
			_pull()
	if t >= LIMIT:
		_lose()
		return
	_read_out()


## Dolly stands where everyone wants to run. Somebody who runs straight into her is let round her instead of being held.
func _round_her(delta: float) -> void:
	var off := me() - DOLLY
	if off.length() > 1.6 or float(ow.mover._amount) < 0.3 or ow.mover.airborne():
		return
	var d: Vector3 = _inv.basis * (ow.mover._in_dir as Vector3)
	var way := Vector2(d.x, d.z)
	if way.dot(-off.normalized()) < 0.45:
		return
	var side := off.normalized().orthogonal()
	# On whichever side they were going; north of her, where there is room, if that says nothing.
	var turn := side.dot(way) if absf(side.dot(way)) > 0.15 else -side.y
	var to: Vector3 = _f.basis * Vector3(side.x, 0, side.y) * signf(turn) * 5.0 * delta
	if ow.mover.is_free(ow.hero_pos + to):
		ow.hero_pos += to


func _pose(delta: float) -> void:
	_crow_tick(delta)
	_pop = maxf(_pop - delta * 4.0, 0.0)
	if is_instance_valid(_coat):
		_coat.scale = Vector3.ONE * (1.0 + 0.35 * _pop)
		_coat.rotation.x = clampf(_vel.length() / maxf(delta, 0.01) * 0.05, 0.0, 0.5)
		_coat.visible = dip.is_empty()
	var on := not dip.is_empty()
	_ring.visible = on
	_under.visible = on
	if on:
		var v: Array = VATS[dip.vat]
		var s: float = dip.t
		_under.position = Vector3(float(v[0]) + 0.5 * sin(_now * 5.0), GROUND + 1.18 + 0.05 * sin(_now * 9.0), VAT_Z - 0.9)
		_under.rotation.y = _now * 0.8
		# The ring closes at one pace; the band it has to be on is as wide as the dip is good for.
		var r := 1.0 + (float(v[2]) - s) * 0.42 / (float(v[3]) - float(v[2]))
		var good := s >= float(v[2])
		_hoop.scale = Vector3(r, r, 1.0)
		_hoop.material_override = _mark_mat("dye_ink", Toff.INK, 2) if good else _mark_mat("dye_ring", Toff.PAPER, 2)
		_band.material_override = _mark_mat("dye_now", Color("#FFE27A")) if good else _mark_mat("dye_band%d" % v[1], COLS[v[1]])
		_ring.global_transform = Transform3D(ow.cam.global_basis.orthonormalized() * Basis.from_scale(Vector3.ONE * (0.62 if good else 0.56)), ow.hero_pos + Vector3.UP * 2.75)
	var eye: Vector3 = _inv * ow.cam.global_position
	var head: Vector3 = _inv * (ow.hero_pos + Vector3.UP * 1.6)
	for i in pegs.size():
		var c: Variant = pegs[i].coat
		if is_instance_valid(c):
			c.rotation = Vector3(0.07 * sin(_now * 1.6 + i), 0, 0.22 * sin(_now * 11.0) if int(crow.at) == i and crow.said else 0.0)
		if is_instance_valid(pegs[i].lamp):
			pegs[i].lamp.rotation.y = 0.12 * sin(_now * 0.9 + i * 2.0)
			var like: bool = running and hand > 0 and pegs[i].want == hand
			# One that hangs between the camera and the hero draws in, so as not to hide them.
			var at := Vector3(PEGS[i], GROUND + 2.6, LINE_Z)
			var veil := Geometry3D.get_closest_point_to_segment(at, eye, head).distance_to(at) < 1.0
			var size := 0.3 if veil else 1.12 + 0.1 * sin(_now * 9.0) if like else 1.0
			pegs[i].lamp.scale = Vector3.ONE * lerpf(pegs[i].lamp.scale.x, size, clampf(delta * 10.0, 0.0, 1.0))
	for g: Array in _gone.duplicate():
		g[1] += delta
		var n: Node3D = g[0]
		var k := minf(float(g[1]) / 0.8, 1.0)
		var s: float = maxf(float(g[1]) - 0.8, 0.0)
		n.position = (g[2] as Vector3).lerp(g[3], k) + Vector3(s * 1.3, sin(k * PI) * 2.4, 0)
		(n.get_child(0) as Node3D).rotation = Vector3(-PI * 0.5 * k + 6.0 * k * (1.0 - k), 0.4 * s, 0)
		var trail: Node3D = n.get_child(1)
		trail.visible = k >= 1.0
		var wide := minf(s * 1.1, 1.6) * clampf((7.0 - s) * 0.5, 0.0, 1.0) + 0.02
		trail.scale = Vector3(wide * 2.0, 1.0, wide)
		trail.position.x = -wide * 1.2
		if k >= 1.0 and not g[4]:
			g[4] = true
			_sound("land_heavy", -13.0, 1.5)
		if s > 5.0:
			(n.get_child(0) as Node3D).position.y = -0.2 * (s - 5.0)
		if s > 7.0:
			n.queue_free()
			_gone.erase(g)


## Which prompt the hero is offered: the knocker's, or what there is to do where they stand.
func _offer() -> void:
	if _use_e.is_empty():
		return
	var busy := running and me().distance_to(BOARD) > 1.5 or not dip.is_empty()
	_use_e.pos = ow.hero_pos + _vel if busy else Vector3(0, -9000, 0)
	_use_e.verb = _what()[0] if busy else ""
	_board_e.verb = "GIVE UP" if running else "DYE"


static func _parts(mask: int) -> String:
	var a: Array = []
	for i in VATS.size():
		if mask & int(VATS[i][1]):
			a.append(NAMES[VATS[i][1]])
	return " and ".join(a) if a.size() < 3 else "all three"


## Two or three lines: the clock and the count, what is wanted, and what the jacket in hand would be good for.
func _read_out() -> void:
	if not running:
		return
	var left := maxi(ceili(LIMIT - t), 0)
	var want := _wanted()
	var names: Array = want.map(func(m: int) -> String: return NAMES[m])
	var lines := ["%d:%02d left   %d of %d on the line" % [left / 60, left % 60, hung(), pegs.size()], "Wanted: " + ", ".join(names)]
	if crow.said and int(crow.at) >= 0:
		lines.append("The crow has the %s one: run at it!" % NAMES[pegs[crow.at].want])
	elif not dip.is_empty():
		lines.append("Wait for the ring..." if dip.t < float(VATS[dip.vat][2]) else "NOW! Pull it out!")
	elif hand < 0:
		lines.append("Fetch a white jacket from the basket")
	elif want.has(hand):
		lines.append("In hand: %s. Hang it!" % NAMES[hand])
	else:
		var hints: Array = []
		for m: int in want:
			if m & hand == hand and hints.size() < 2 and not hints.has("%s for %s" % [_parts(m & ~hand), NAMES[m]]):
				hints.append("%s for %s" % [_parts(m & ~hand), NAMES[m]])
		lines.append("In hand: %s. %s" % [NAMES[hand], "Add " + ", or ".join(hints) if not hints.is_empty() else "Nobody wants it: bin it at the line"])
	ow.set_meta("race_lines", lines)


## The two entries, and what is solid, put in the land's chunks once those stand.
func _place() -> void:
	var fresh := false
	for k in ow._chunks:
		var c: Dictionary = ow._chunks[k]
		if c.has("dye"):
			continue
		c.dye = true
		var rect := Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK)
		var post := _f * Vector3(LINE_X[0], 0, LINE_Z)
		if rect.has_point(Vector2(post.x, post.z)):
			c.obstacles.append(Vector3(post.x, post.z, 0.13))
		var b := _f * Vector3(BOARD.x, 0, BOARD.y)
		if rect.has_point(Vector2(b.x, b.z)):
			c.solids.append(Solids.box(b.x, b.z, _f.basis.get_euler().y, 1.15, 0.16, -INF, GROUND + 2.0))
			_board_e = {"id": "dye_board", "type": "spot", "pos": Vector3(b.x, Land.walk_height(b.x, b.z), b.z), "label": "The Dye Rush", "verb": "DYE", "height": 2.4, "node": null, "use": knock}
			_use_e = {"id": "dye_use", "type": "spot", "pos": Vector3(0, -9000, 0), "label": "", "verb": "", "height": 1.0, "node": null, "use": use}
			c.ents.append(_board_e)
			c.ents.append(_use_e)
			fresh = true
	if fresh:
		ow._collect_ents()
		_offer()


# ---------------------------------------------------------------- the picture

func _mesh(o: Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = o[0]
	a[Mesh.ARRAY_NORMAL] = o[1]
	a[Mesh.ARRAY_COLOR] = o[2]
	var flags := 0
	if Kit.dressed():
		a[Mesh.ARRAY_CUSTOM0] = (o[3] as PackedVector3Array).to_byte_array().to_float32_array()
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return m


func _show(parent: Node, m: Mesh, at := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat if mat != null else Kit.baked_mat()
	if mat != null:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif Kit.dressed():
		mi.material_overlay = Paint.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	mi.position = at
	parent.add_child(mi)
	return mi


## The ring's: drawn over everything, since the line and its lanterns may hang between it and the camera.
static func _mark_mat(key: String, c: Color, over := 1) -> Material:
	return Paint.std({"albedo_color": c, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "no_depth_test": true, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "render_priority": over, "disable_fog": true}, key)


## Lit from inside: the colours of the mesh as they are, day or night.
static func _glow() -> Material:
	return Paint.std({"albedo_color": Color.WHITE, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "dye_glow")


## The vats' marks, side by side on the face of `f` (its +z): weld a sun, madder a flame, woad two waves. An order shows those it is made of.
static func _marks(o: Array, f: Transform3D, mask: int, size: float, col: Color) -> void:
	var on: Array = [WELD, MADDER, WOAD].filter(func(b: int) -> bool: return mask & b != 0)
	for i in on.size():
		var x: float = (i - (on.size() - 1) * 0.5) * size * 1.15
		var pts: Array = []
		match int(on[i]):
			WELD:
				for k in 9:
					pts.append(Vector2.from_angle(TAU * k / 9.0) * size * 0.45)
			MADDER:
				pts = [Vector2(0, 0.58), Vector2(-0.42, -0.4), Vector2(0.42, -0.4)].map(func(q: Vector2) -> Vector2: return q * size)
			WOAD:
				for y: float in [0.22, -0.22]:
					Toff._quad(o, f * Vector3(x - size * 0.46, (y - 0.13) * size, 0), f * Vector3(x + size * 0.46, (y - 0.13) * size, 0), f * Vector3(x + size * 0.46, (y + 0.13) * size, 0), f * Vector3(x - size * 0.46, (y + 0.13) * size, 0), f.basis.z, col, f * Vector3(x, y, -1))
		for k in range(1, pts.size() - 1):
			Toff._tri(o, f * Vector3(x + pts[0].x, pts[0].y, 0), f * Vector3(x + pts[k].x, pts[k].y, 0), f * Vector3(x + pts[k + 1].x, pts[k + 1].y, 0), f.basis.z, col, f * Vector3(x, 0, -1))


static func _mark_col(c: Color) -> Color:
	return Toff.INK if c.get_luminance() > 0.42 else Toff.PAPER


## An order: a paper lantern of its colour, the marks of its vats on all four sides, so that it reads from wherever the hero comes.
func _lantern(mask: int) -> Mesh:
	if not _meshes.has("l%d" % mask):
		var o := Toff._new()
		var col: Color = COLS[mask]
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, -0.72, 0)), 0.74, 0.64, 0.74, col.lightened(0.06))
		for y: float in [-0.78, -0.09]:
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), 0.8, 0.08, 0.8, Toff.INK)
		Toff._bar(o, Vector3(0, 0.0, 0), Vector3(0, 0.16, 0), 0.04, Toff.INK)
		for k in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * k)
			_marks(o, Transform3D(b, Vector3(0, -0.4, 0) + b.z * 0.385), mask, 0.34 if mask in [1, 2, 4] else 0.29 if mask != 7 else 0.21, _mark_col(col))
			for x: float in [-0.37, 0.37]:
				Toff._bar(o, b * Vector3(x, -0.74, 0.37), b * Vector3(x, -0.06, 0.37), 0.045, Toff.INK)
		_meshes["l%d" % mask] = _mesh(o)
	return _meshes["l%d" % mask]


## A jacket hanging from its shoulders at 0: body, sleeves, collar and belt, its marks on its back and front. `pale`: a dye that did not take.
func _jacket(mask: int, pale := 0) -> Mesh:
	var key := "j%d_%d" % [mask, pale]
	if not _meshes.has(key):
		var o := Toff._new()
		var col: Color = COLS[mask]
		if pale > 0:
			col = col.lerp(COLS[pale], 0.3).lightened(0.12)
		var dark := col.darkened(0.45) if mask != 7 else Color("#5A5A70")
		city._cloth(o, Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0), 0.98, Vector3.BACK, 0.0, 0.0, col, 0.0)
		for s: float in [-1.0, 1.0]:
			city._cloth(o, Vector3(0.3 * s, 0, 0), Vector3(0.55 * s, -0.1, 0), 0.42, Vector3.BACK, 0.0, 0.0, col.darkened(0.07), 0.0)
			for z: float in [-0.03, 0.03]:
				Toff._bar(o, Vector3(0.15 * s, 0.02, z), Vector3(0.01 * s, -0.5, z), 0.05, dark)
		Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), 0.64, 0.07, 0.08, Toff.INK if mask != 7 else Toff.RED)
		if mask in [1, 2, 3, 4, 5, 6, 7]:
			for k in 2:
				var b := Basis(Vector3.UP, PI * k)
				_marks(o, Transform3D(b, Vector3(0, -0.78, 0) + b.z * 0.045), mask, 0.17, _mark_col(col))
		_meshes[key] = _mesh(o)
	return _meshes[key]


static func _ball(o: Array, at: Vector3, r: Vector3, col: Color) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, [[0.0, -1.0], [0.7, -0.7], [1.0, 0.0], [0.7, 0.7], [0.0, 1.0]], 8, [col])
	Toff._add(o, l, Transform3D(Basis.from_scale(r), at))


func _build() -> void:
	_root = Node3D.new()
	_root.name = "DyeRush"
	_root.transform = _f
	add_child(_root)
	var o := Toff._new()
	var lit := Toff._new()
	_furniture(o, lit)
	_show(_root, _mesh(o))
	_show(_root, _mesh(lit), Vector3.ZERO, _glow())
	# The dip's ring: a band to stop on, and the hoop that closes on it. Both face the camera.
	_ring = Node3D.new()
	_ring.top_level = true
	_root.add_child(_ring)
	for q: Array in [[0.58, 1.0, 0.0], [0.95, 1.05, 0.03]]:
		o = Toff._new()
		for k in 24:
			var a := Vector2.from_angle(TAU * k / 24.0)
			var b := Vector2.from_angle(TAU * (k + 1) / 24.0)
			Toff._quad(o, Vector3(a.x, a.y, 0) * float(q[0]), Vector3(b.x, b.y, 0) * float(q[0]), Vector3(b.x, b.y, 0) * float(q[1]), Vector3(a.x, a.y, 0) * float(q[1]), Vector3.BACK, Color.WHITE, Vector3.FORWARD)
		var m := _show(_ring, _mesh(o), Vector3(0, 0, q[2]), _mark_mat("dye_ring", Toff.PAPER, 2))
		if _ring.get_child_count() == 1:
			_band = m
		else:
			_hoop = m
	_ring.visible = false
	# What shows of a jacket that is under: a hump of cloth and three bubbles.
	o = Toff._new()
	_ball(o, Vector3.ZERO, Vector3(0.4, 0.13, 0.28), COLS[0])
	for q: Array in [[0.5, 0.1, 0.1], [-0.42, -0.25, 0.13], [0.1, 0.4, 0.08]]:
		_ball(o, Vector3(q[0], 0.02, q[1]), Vector3.ONE * float(q[2]), Toff.PAPER)
	_under = _show(_root, _mesh(o))
	_under.visible = false
	# The crow, its headband, its wings, and what it goes off with. It looks along +z.
	var n := Node3D.new()
	_root.add_child(n)
	n.scale = Vector3.ONE * 1.5
	o = Toff._new()
	var black := Color("#1B1A26")
	_ball(o, Vector3(0, 0.2, 0), Vector3(0.13, 0.14, 0.26), black)
	_ball(o, Vector3(0, 0.36, 0.22), Vector3(0.1, 0.1, 0.11), black)
	Toff._bar(o, Vector3(0, 0.34, 0.3), Vector3(0, 0.3, 0.48), 0.055, Toff.BRASS)
	Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(0, 0.375, 0.215)), 0.215, 0.05, 0.235, Toff.RED)
	Toff._bar(o, Vector3(0, 0.4, 0.12), Vector3(0.1, 0.46, -0.08), 0.045, Toff.RED)
	Toff._block(o, Transform3D(Basis(Vector3.RIGHT, -1.75), Vector3(0, 0.2, -0.18)), 0.16, 0.3, 0.04, black, 1.4)
	for s: float in [-1.0, 1.0]:
		_ball(o, Vector3(0.075 * s, 0.35, 0.29), Vector3.ONE * 0.024, Toff.PAPER)
		Toff._bar(o, Vector3(0.05 * s, 0.1, 0), Vector3(0.05 * s, -0.02, 0.03), 0.025, Toff.BRASS)
	_show(n, _mesh(o))
	o = Toff._new()
	Toff._block(o, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO), 0.045, 0.52, 0.3, black.lightened(0.05), 0.55)
	var wing := _mesh(o)
	var wings: Array = []
	for k in 2:
		var w := _show(n, wing, Vector3(0.09 - 0.18 * k, 0.26, 0.02))
		w.rotation.y = PI * k
		wings.append(w)
	var loot := _show(n, null, Vector3(0, 0.0, 0.05))
	loot.scale = Vector3.ONE * 0.6
	loot.visible = false
	n.visible = false
	crow = {"node": n, "wings": wings, "loot": loot, "at": -1, "visits": 0, "next": -1.0, "t": 9.0, "from": AWAY, "to": AWAY, "said": false}
	if Kit.dressed():
		Kit.dress().thin_near(_root)


## What stands there all the time: the line, the basket of whites, the knocker, and a marked lantern at each vat.
func _furniture(o: Array, lit: Array) -> void:
	var pole: Color = city.STRAW.darkened(0.2)
	Toff._bar(o, Vector3(LINE_X[0], GROUND - 0.3, LINE_Z), Vector3(LINE_X[0], GROUND + 3.4, LINE_Z), 0.1, pole)
	Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(LINE_X[0], GROUND - 0.1, LINE_Z)), 0.34, 0.3, 0.34, Toff.SLATE, 0.8)
	Toff._bar(o, Vector3(LINE_X[0] - 0.3, GROUND + 3.24, LINE_Z), Vector3(LINE_X[1] + 0.3, GROUND + 3.24, LINE_Z), 0.08, pole)
	Toff._bar(o, Vector3(LINE_X[0], GROUND + 2.08, LINE_Z), Vector3(LINE_X[1], GROUND + 2.08, LINE_Z), 0.045, city.STRAW)
	for i in PEGS.size():
		for s: float in [-0.2, 0.2]:
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(PEGS[i] + s, GROUND + 2.0, LINE_Z)), 0.05, 0.17, 0.09, Toff.INK)
	# The basket: woven, with whites heaped over its edge. Low enough to step over, so it stops nobody.
	var b := Vector3(BASKET.x, GROUND, BASKET.y)
	Toff._lathe(o, b, [[0.42, 0.0], [0.6, 0.5], [0.66, 0.52], [0.64, 0.6], [0.5, 0.56]], 10, [city.STRAW.darkened(0.15), city.STRAW.darkened(0.3), city.STRAW])
	for q: Array in [[0.0, 0.62, 0.0, 0.42], [0.22, 0.72, 0.12, 0.26], [-0.2, 0.7, -0.1, 0.28]]:
		_ball(o, b + Vector3(q[0], q[1], q[2]), Vector3(q[3], 0.16, float(q[3]) * 0.8), COLS[0])
	city._cloth(o, b + Vector3(-0.3, 0.68, 0.52), b + Vector3(0.12, 0.66, 0.6), 0.42, Vector3.BACK, 0.12, 0.0, COLS[0], 1.0)
	# The knocker: a board under a small roof, a mallet on a string, three spots of dye on the board.
	var k := Vector3(BOARD.x, GROUND, BOARD.y)
	for s: float in [-0.5, 0.5]:
		Toff._bar(o, k + Vector3(s, -0.2, 0), k + Vector3(s, 2.0, 0), 0.11, Toff.INK)
		Toff._bar(o, k + Vector3(s * 0.5, 1.95, 0), k + Vector3(s * 0.5, 1.6, 0), 0.03, city.STRAW)
		Toff._block(o, Transform3D(Basis(Vector3.RIGHT, 0.5 * signf(s)), k + Vector3(0, 2.1, 0.2 * signf(s))), 1.5, 0.07, 0.5, Toff.TILE)
	Toff._block(o, Transform3D(Basis.IDENTITY, k + Vector3(0, 1.95, 0)), 1.3, 0.12, 0.14, Toff.INK)
	Toff._block(o, Transform3D(Basis.IDENTITY, k + Vector3(0, 1.1, 0)), 0.72, 0.52, 0.09, city.PALE_CLOTH.darkened(0.1))
	for i in 3:
		for z: float in [0.0, PI]:
			var f := Basis(Vector3.UP, z)
			_marks(o, Transform3D(f, k + Vector3(0, 1.36, 0) + f * Vector3(-0.22 + 0.22 * i, 0, 0.055)), [WELD, MADDER, WOAD][i], 0.19, (COLS[[WELD, MADDER, WOAD][i]] as Color).darkened(0.1))
	Toff._bar(o, k + Vector3(0.42, 1.5, 0.12), k + Vector3(0.42, 0.95, 0.14), 0.045, city.STRAW)
	Toff._block(o, Transform3D(Basis.IDENTITY, k + Vector3(0.42, 0.82, 0.14)), 0.24, 0.16, 0.14, Toff.INK)
	# A lantern on the kerb of each vat, its mark in ink on its own colour.
	for v: Array in VATS:
		var at := Vector3(float(v[0]) - 1.55, GROUND, VAT_Z - 1.75)
		Toff._bar(o, at, at + Vector3.UP * 2.05, 0.09, Toff.INK)
		Toff._block(o, Transform3D(Basis.IDENTITY, at + Vector3.UP * 2.62), 0.78, 0.1, 0.78, Toff.INK, 0.5)
		var m := Toff._new()
		_lantern_at(m, int(v[1]))
		Toff._add(lit, m, Transform3D(Basis.IDENTITY, at + Vector3.UP * 2.72))


func _lantern_at(o: Array, mask: int) -> void:
	var a := _lantern(mask).surface_get_arrays(0)
	o[0] = a[Mesh.ARRAY_VERTEX]
	o[1] = a[Mesh.ARRAY_NORMAL]
	o[2] = a[Mesh.ARRAY_COLOR]
	o[3] = a[Mesh.ARRAY_NORMAL]
