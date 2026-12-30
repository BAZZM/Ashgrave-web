extends Node3D
## The Water-Spider Crossing (docs/CITIES.md, "The Water-Spider Crossing"): Olive Plunkett's game at Lido Bank. The gong by the
## bandstand brings a line of floats up out of the Wharr; the hero, in a regulation cork belt that shortens every jump, goes over on
## them to the flag on the far bank, and home again by a harder line. A float goes under a little after it is stood on, and says so
## first. A fall costs time and Olive's opinion of it, no more: back to the bank the line began at, or the bath in midstream once
## it has been reached. Dry land in between does not count.
##
## A node overworld_tcity.gd adds to the land once; in the east's pack. The floats are solids (solids.gd) that this moves and
## lowers in place, so the hero's own mover does all the standing and jumping. While a run is on the overworld's metas "racing" (no foe
## comes), "laden" (overworld_hero.gd: slower) and "race_lines" (the clock) are set, as flock.gd sets them. Save key `cross`; three
## quests in data/quests_city.json ask for its feats. Test: crossing_bot.gd (check `crossing`).

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Mats := preload("res://scripts/mats.gd")

## The river here: every place below is [along it, across it (+ is Lido Bank's side)] from O. The bridge begins at 28.
const O := Vector2(290, 8)
const ALONG := Vector2(0.9723, 0.2339)
const LANDS := [Vector2(3.0, 7.0), Vector2(24.5, -6.9)]   # where a line begins and ends: Lido Bank, the far bank
const LAND_R := 3.2
const BANK_R := 4.8                     # where one may begin a line from: a little more room
const GONG := Vector2(5.5, 7.0)
const FLAG := Vector2(26.0, -8.2)
const NEAR := 75.0
const FAR := 9.0                         # further from the course than this and the run is off

## What floats: [half its length, half its width (0: round), height over the water, seconds it holds, what a landing sounds like].
const KINDS := {"ring": [1.05, 0.0, 0.34, 2.0, "step_grass"], "tray": [0.78, 0.78, 0.26, 0.9, "step_wood"],
	"barrel": [1.05, 0.5, 0.5, 0.8, "step_wood"], "bath": [1.25, 0.8, 0.5, INF, "step_wood"]}
## The way out and the way home: [kind, where, where a barrel rolls to]. The bath is on both.
const LINES := [
	[["ring", Vector2(4.8, 2.5)], ["ring", Vector2(8.3, -1.2)], ["tray", Vector2(12.2, -3.4)], ["bath", Vector2(15.2, -0.2)], ["ring", Vector2(18.0, 3.9)],
		["barrel", Vector2(22.0, 2.4), Vector2(24.0, -2.6)]],
	[["tray", Vector2(21.0, -2.9)], ["tray", Vector2(18.6, 1.8)], ["bath", Vector2(15.2, -0.2)], ["tray", Vector2(11.0, 2.1)], ["barrel", Vector2(8.5, -1.8), Vector2(4.6, 2.9)]]]
const ROLL := 2.3                        # a barrel under a hero, metres a second
const DRIFT := 1.0                       # the bath, to either side
const SINK := 0.45                       # seconds from giving way to under
const BACK := 2.2                        # seconds a float stays down
const DEEP := -1.4

const LIMIT := 180.0
## Best times that pay, once each: [seconds, what it is called, garlic].
const PRIZES := [[LIMIT, "the Cork Medal", 80], [50.0, "the Tin Duck", 160], [28.0, "the Golden Duck", 350]]
const XP := 150

const FELL := ["\"IN! He's IN! Nobody panic! Stand well back!\" Olive stands well back.", "\"That's a two! I'd have given a four, but tha pulled a face.\"",
	"\"I'd throw thee the belt, love, but tha's got it on.\"", "\"Is it cold? Don't tell me. DON'T tell me.\"", "\"Lift thy feet up! It's all in the feet! I've read about it!\"",
	"\"No diving! There's a sign! Tha's ON the sign!\"", "\"I'm saving thee! From here! With me voice!\"", "\"That counts as a bath. That's three garlic.\""]
const BATHER := ["\"Occupied,\" says the bath.", "\"Do you MIND.\"", "\"Wipe your feet. Not on that. That's my flannel.\"", "\"I came out here for the peace.\"", "\"Mind the duck.\""]

const CORK := Color("#B98A56")
const STRAW := Color("#C9B27C")
const OAK := Color("#8A705E")
const SKIN := Color("#D9A98C")

var ow: Node3D
var running := false
var manual := false              # the robot steps the clock itself
var t := 0.0
var leg := 0                     # 0 out, 1 home
var ok := true                   # nothing but floats underfoot since the line's own bank
var rest := false                # the bath has been reached on this line
var step := 0                    # which float of the line is next
var falls := 0
var last := {}                   # how the last run went, for the robot
var floats: Array = []
var rider := {}
var _tuba := false               # Horace's tuba is on the hero's back: one fall and it is over
var _said := false
var _dunks := 0
var _wet := false                # in the water, on the way to where the run goes on from
var _root: Node3D
var _gear: Node3D
var _next: MeshInstance3D
var _fizz: MeshInstance3D
var _chunk := {}
var _look := 0.0
var _n := {}


static func save() -> Dictionary:
	if not (Run.data.get("cross") is Dictionary):
		Run.data["cross"] = {"best": 0.0, "paid": 0}
	return Run.data["cross"]


## A place of the river's own frame on the land.
static func at(p: Vector2) -> Vector2:
	return O + ALONG * p.x + Vector2(-ALONG.y, ALONG.x) * p.y


func _ready() -> void:
	ow.move_child.call_deferred(self, 0)  # before the HUD, which would else show the mover's own words for a fall
	var bath := {}
	for l in 2:
		for row: Array in LINES[l]:
			if row[0] == "bath" and not bath.is_empty():
				bath.legs.append(l)
				continue
			var k: Array = KINDS[row[0]]
			var p := at(row[1])
			var to := at(row[2] if row.size() > 2 else row[1])
			var yaw := -ALONG.angle() + (0.35 if row[0] == "tray" else 0.0)
			if row[0] == "barrel":
				yaw = -(to - p).angle() + PI * 0.5
			var s := Solids.box(p.x, p.y, yaw, k[0] * 2.0, k[1] * 2.0, -INF, -INF)
			if k[1] == 0.0:
				s = Solids.boulder(p.x, p.y, k[0], 0.0, 0.0)
				s[7] = -INF
			var f := {"kind": row[0], "legs": [l], "from": p, "to": to, "p": p, "yaw": yaw, "solid": s, "y": DEEP, "load": 0.0, "down": 0.0, "ride": 0.0, "bob": 0.0, "node": null}
			floats.append(f)
			if row[0] == "bath":
				bath = f


func _exit_tree() -> void:
	if running and is_instance_valid(ow):
		_clear()


func _hero() -> Vector2:
	return Vector2(ow.hero_pos.x, ow.hero_pos.z)


## How far a spot is from the course.
static func _off(p: Vector2) -> float:
	var q := Vector2((p - O).dot(ALONG), (p - O).cross(-ALONG))
	return q.distance_to(q.clamp(Vector2(1, -9), Vector2(27, 9)))


func _process(delta: float) -> void:
	var away := _off(_hero())
	if away > NEAR:
		if running:
			stop("")
		if _root != null and away > NEAR + 15.0:
			_root.queue_free()
			_root = null
		return
	if _root == null:
		_build()
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_solid()
	if not manual:
		tick(delta)
	_pose(delta)


## The gong, the flag's post and the floats, put into the land's chunk when it is built (or built again).
func _solid() -> void:
	for k: Vector2i in ow._chunks:
		var c: Dictionary = ow._chunks[k]
		var rect := Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK)
		if c.has("crossing") or not rect.has_point(at(GONG)):
			continue  # all of it lies in the one chunk
		c.crossing = true
		_chunk = c
		for f: Dictionary in floats:
			c.solids.append(f.solid)
		var g := at(GONG)
		for s: float in [-0.75, 0.75]:
			c.obstacles.append(Vector3(g.x + s * ALONG.x, g.y + s * ALONG.y, 0.12))
		var b := at(FLAG)
		c.obstacles.append(Vector3(b.x, b.y, 0.15))
		var e := at(GONG + Vector2(-0.2, -0.9))
		c.ents.append({"id": "crossing_gong", "type": "spot", "pos": Toff._at(e.x, e.y), "label": "The Water-Spider Crossing", "verb": _verb(), "height": 1.7, "node": null, "use": ring})


func _verb() -> String:
	return "GIVE UP" if running else "CROSS"


func _ask() -> void:
	for e: Dictionary in ow.ents:
		if e.get("id", "") == "crossing_gong":
			e.verb = _verb()


func _say(of: String, lines: Array) -> void:
	_n[of] = int(_n.get(of, -1)) + 1
	if Run.captions.size() < 2:
		Run.captions.append(lines[int(_n[of]) % lines.size()])


func _sound(name_: String, db: float, pitch := 1.0) -> void:
	if ow.sfx != null:
		ow.sfx.play(name_, db, 0.06, pitch)


# ---------------------------------------------------------------- the run

## The gong is pressed: a run begins, or the one on is given up.
func ring() -> void:
	if running:
		stop("\"Very wise,\" calls Olive. \"I've been giving up for twelve year.\" The floats go back under.")
		return
	if ow.get_meta("racing", false):
		Run.captions.append("One thing at a time. You are already against a clock.")
		return
	if _root == null:
		_build()
	running = true
	t = 0.0
	leg = 0
	falls = 0
	_tuba = Quests.active("city_cross_tuba") and str(Quests.step("city_cross_tuba").get("feat", "")) == "cross_tuba"
	_begin()
	for f: Dictionary in floats:
		f.merge({"load": 0.0, "down": 0.0, "ride": 0.0}, true)
	_dunks = ow.mover.dunk_count
	_wet = false
	ow.set_meta("racing", true)
	ow.set_meta("laden", true)
	_gear_on()
	_ask()
	Sfx.ui("bell")
	var best := float(save().best)
	Run.captions.append("Over to the flag and home again, on whatever floats. %s%s" % ["The tuba must stay DRY: one fall and it is over." if _tuba else "Jump again in the air to reach further.", "" if best <= 0.0 else " Your best: %s." % _time(best)])
	_read_out()
	print("CROSS start tuba=%s" % _tuba)


## A line begins: from its own bank, with none of it done.
func _begin() -> void:
	ok = true
	rest = false
	step = 0
	_said = false


## The run is over without a result: walked off, given up, interrupted.
func stop(why: String) -> void:
	last = {"why": "stop", "t": t, "leg": leg, "falls": falls}
	if why != "":
		Run.captions.append(why)
	print("CROSS stop t=%.1f leg=%d falls=%d" % [t, leg, falls])
	_end()


func _win() -> void:
	var sv := save()
	var best := float(sv.best)
	last = {"why": "won", "t": t, "leg": 2, "falls": falls}
	if best <= 0.0 or t < best:
		sv.best = snappedf(t, 0.01)
	Run.train("agility", XP)
	Run.captions.append("There and back in %s, %s. %s" % [_time(t), "bone dry" if falls == 0 else "wet once" if falls == 1 else "wet %d times" % falls, "Your best yet." if best <= 0.0 or t < best else "Your best is %s." % _time(best)])
	var lines := ["It floats. Olive has not checked.", "It looks at you as if you owed it bread.", "It is brass. It is still, she says, not to go in the water."]
	while int(sv.paid) < PRIZES.size() and t <= float(PRIZES[int(sv.paid)][0]):
		var p: Array = PRIZES[int(sv.paid)]
		Run.captions.append("You win %s and %d garlic. %s" % [p[1], p[2], lines[int(sv.paid)]])
		sv.paid = int(sv.paid) + 1
		Run.data.gold += int(p[2])
	Sfx.ui("quest")
	print("CROSS won t=%.1f falls=%d paid=%d" % [t, falls, int(sv.paid)])
	_end()
	_feat("cross_over")
	if _tuba:
		_feat("cross_tuba")
	if t <= float(PRIZES[1][0]):
		_feat("cross_duck")
	Run.save()


## A deed a quest asks for. The save keeps it, so that one done before it was asked for counts.
func _feat(id: String) -> void:
	var had: Array = Run.data.get("feats", [])
	if not had.has(id):
		had.append(id)
	Run.data["feats"] = had
	Quests.step_event("feat", id)


func _end() -> void:
	running = false
	_clear()
	_ask()


func _clear() -> void:
	ow.remove_meta("racing")
	ow.remove_meta("laden")
	ow.set_meta("race_lines", [])
	if is_instance_valid(_gear):
		_gear.queue_free()
	_gear = null


static func _time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]


func _read_out() -> void:
	var worth := "Still worth it. She has brought a flask"
	for i in [2, 1]:
		if t < float(PRIZES[i][0]):
			worth = "%s: %d s more" % [str(PRIZES[i][1]).capitalize(), ceili(float(PRIZES[i][0]) - t)]
			break
	var what := "over to the flag" if leg == 0 else "home to the gong"
	ow.set_meta("race_lines", ["%d:%02d   %s%s" % [int(t) / 60, int(t) % 60, what, "" if ok else ", from the start of the line"], worth])


# ---------------------------------------------------------------- one step of it

## The clock, the floats and what the hero is on. The robot, which moves faster than the frames come, calls it itself (`manual`).
func tick(delta: float) -> void:
	if _root == null or running and ow.hud != null and ow.hud.screen != "":
		return  # a page is open: the hero stands still, and so does the river
	if running:
		if ow.duel != null or ow._leaving:
			stop("The crossing is off. Olive blows her whistle at everybody, to be fair.")
		elif _off(_hero()) > FAR:
			stop("You wander off. Olive writes 'DRY LAND: SAFE' in her book, and underlines it.")
	if running:
		t += delta
	var m: Node = ow.mover
	var was: Dictionary = rider
	rider = {}
	if m._on and not m._air:
		for f: Dictionary in floats:
			if Solids.top_at(f.solid, ow.hero_pos.x, ow.hero_pos.z) > -INF and absf(m._feet - float(f.solid[7])) < 0.45:
				rider = f
	if not rider.is_empty() and not is_same(rider, was):
		_landed(rider)
	for f: Dictionary in floats:
		_float(f, delta, m)
	if not running:
		return
	if m.dunk_count != _dunks:
		_dunks = m.dunk_count
		_fell(m)
		if not running:
			return
	if _wet:
		if m._sink > 0.0:
			return
		_wet = false
		_set_back(m)
	elif not m._on and not m._air and not Land.is_water(ow.hero_pos.x, ow.hero_pos.z):
		_ashore()
		if not running:
			return
	_read_out()
	if t >= LIMIT:
		stop("Three minutes. Olive has gone for her dinner, and taken the river with her.")


func _landed(f: Dictionary) -> void:
	f.bob = 1.0
	_sound(KINDS[f.kind][4], -5.0, 0.85)
	if not running or not f.legs.has(leg):
		return
	var line: Array = LINES[leg]
	for i in line.size():
		if line[i][0] == f.kind and at(line[i][1]).distance_to(f.from) < 0.1:
			step = maxi(step, i + 1)
	if f.kind == "bath" and ok:
		if not rest:
			_say("bath", BATHER)
		rest = true


## One float: down if it is not wanted, under a while after it has been stood on, and whoever is on it goes where it goes.
func _float(f: Dictionary, dt: float, m: Node) -> void:
	var on: bool = is_same(f, rider)
	var k: Array = KINDS[f.kind]
	if on:
		f.load = float(f.load) + (dt if f.kind != "barrel" or float(f.ride) >= 1.0 else 0.0)
	else:
		f.load = maxf(float(f.load) - dt * 0.6, 0.0) if float(f.ride) <= 0.0 else float(f.load) + dt
	var p: Vector2 = f.p
	if f.kind == "barrel":
		if on and float(f.down) <= 0.0:
			f.ride = minf(float(f.ride) + dt * ROLL / (f.from as Vector2).distance_to(f.to), 1.0)
		p = (f.from as Vector2).lerp(f.to, f.ride)
	elif f.kind == "bath":
		p = (f.from as Vector2) + Vector2(-ALONG.y, ALONG.x) * DRIFT * sin(t * 0.8)
	if float(f.load) >= float(k[3]) and float(f.down) <= 0.0:
		f.down = BACK
		_sound("land", -12.0, 0.7)
	var up: bool = running and f.legs.has(leg) and float(f.down) <= 0.0
	var y: float = f.y
	if up:
		y = minf(y + dt * 2.6, k[2])
	else:
		y = maxf(y - dt * (float(k[2]) / SINK if y > 0.0 else 3.5), DEEP)
		if y <= DEEP and float(f.down) > 0.0:
			f.ride = 0.0
			f.load = 0.0
			f.down = float(f.down) - dt
	f.y = y
	var s: Array = f.solid
	if on:
		var d: Vector2 = p - (f.p as Vector2)
		ow.hero_pos += Vector3(d.x, 0, d.y)
		m._end_xz += d
	f.p = p
	s[0] = p.x
	s[1] = p.y
	s[7] = Land.WATER_Y + y if y > 0.03 and (up or float(f.down) > 0.0 or on) else -INF
	if on and s[7] == -INF and ow.duel == null:
		# Gone from under them: into the water, by the mover's own fall.
		rider = {}
		m._bank = _spot(leg)
		m._on = false
		m._air = true
		m._air_y = Land.WATER_Y
		m._splash()


func _spot(i: int) -> Vector3:
	var p := at(LANDS[i])
	return Toff._at(p.x, p.y)


func _fell(m: Node) -> void:
	falls += 1
	_wet = true
	m._bank = _spot(leg)
	if not Run.captions.is_empty() and str(Run.captions.back()).begins_with("Into the drink"):
		Run.captions.pop_back()
	print("CROSS fall t=%.1f leg=%d step=%d rest=%s" % [t, leg, step, rest])
	if _tuba:
		m._bank = _spot(0)
		stop("The tuba fills with river and plays the first true note of its life. That's wet, that. Tip it out, and ring again.")
		return
	_say("fell", FELL)


## Out of the water again: on the bath, if they had got so far, else on the line's own bank.
func _set_back(m: Node) -> void:
	var p := at(LANDS[leg])
	if rest and ok:
		for f: Dictionary in floats:
			if f.kind == "bath":
				p = f.p
				m._on = true
				m._feet = f.solid[7]
	else:
		_begin()
	if m._on:
		ow.hero_pos = Vector3(p.x, m._feet, p.y)
		ow.hero.position = ow.hero_pos
		m._end_xz = p
		step = 0
		for i in LINES[leg].size():
			if LINES[leg][i][0] == "bath":
				step = i + 1
	var to: Vector2 = at(LINES[leg][step][1]) - _hero()
	ow.hero_yaw = atan2(-to.x, -to.y)
	ow.cam_yaw = ow.hero_yaw


## Standing on dry land: the line's own bank, its end, or somewhere that does not count.
func _ashore() -> void:
	var h := _hero()
	if h.distance_to(at(LANDS[leg])) < BANK_R:
		_begin()
	elif ok and h.distance_to(at(LANDS[1 - leg])) < LAND_R:
		if leg == 1:
			_win()
			return
		leg = 1
		_begin()
		Sfx.ui("bell")
		Run.captions.append("The far bank! It is much like the near one. Behind you that line goes under, and a worse one comes up.")
		print("CROSS over t=%.1f falls=%d" % [t, falls])
	else:
		ok = false
		if not _said:
			_said = true
			Run.captions.append("\"That's LAND! Land's cheating!\" Go back to the %s and take the line from its start." % ["gong", "flag"][leg])


# ---------------------------------------------------------------- the picture

func _pose(delta: float) -> void:
	var now: float = ow._t
	var fizz := {}
	for i in floats.size():
		var f: Dictionary = floats[i]
		var n: Node3D = f.node
		n.visible = float(f.y) > DEEP + 0.05
		if not n.visible:
			continue
		f.bob = maxf(float(f.bob) - delta * 1.8, 0.0)
		var hold: float = KINDS[f.kind][3]
		# How near it is to going: it rocks harder, and the water round it boils.
		var go := 1.0 if float(f.down) > 0.0 else clampf(float(f.load) / hold, 0.0, 1.0)
		if f.kind == "barrel" and is_same(f, rider):
			go = maxf(go, float(f.ride))
		if go > 0.25 and (fizz.is_empty() or is_same(f, rider)) and float(f.y) > -0.5:
			fizz = {"p": f.p, "k": go, "r": KINDS[f.kind][0]}
		var rock := 0.03 + 0.16 * smoothstep(0.3, 1.0, go)
		n.position = Vector3(f.p.x, Land.WATER_Y + float(f.y) - 0.12 * sin(float(f.bob) * PI) + 0.02 * sin(now * 1.7 + i), f.p.y)
		n.rotation = Vector3(rock * sin(now * (2.0 + 9.0 * go) + i), f.yaw, rock * sin(now * (1.6 + 7.0 * go) + 2.0 * i))
		if f.kind == "barrel":
			n.rotation.x = 0.0
			(n.get_child(0) as Node3D).rotation.x = float(f.ride) * (f.from as Vector2).distance_to(f.to) / 0.62
	_fizz.visible = not fizz.is_empty()
	if _fizz.visible:
		var beat := fposmod(now * (1.4 + 2.2 * float(fizz.k)), 1.0)
		_fizz.position = Vector3(fizz.p.x, Land.WATER_Y + 0.05, fizz.p.y)
		_fizz.scale = Vector3(1, 1, 1) * (float(fizz.r) * (0.95 + 0.4 * beat)) + Vector3(0, float(fizz.k) * 0.8 * sin(beat * PI), 0)
		_fizz.rotation.y = now * 0.7
	# A pale ring round whatever is next.
	_next.visible = running and ok
	if _next.visible:
		var p := at(LANDS[1 - leg])
		var r := 1.5
		var y := Land.height(p.x, p.y) + 0.12
		if step < LINES[leg].size():
			var row: Array = LINES[leg][step]
			r = float(KINDS[row[0]][0]) + 0.55
			y = Land.WATER_Y + 0.07
			for f: Dictionary in floats:
				if f.kind == row[0] and at(row[1]).distance_to(f.from) < 0.1:
					p = f.p
		_next.position = Vector3(p.x, y, p.y)
		_next.scale = Vector3.ONE * r * (1.0 + 0.06 * sin(now * 5.0))


## A mesh out of toff_kit.gd's arrays.
static func _mesh(o: Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o[0]
	arr[Mesh.ARRAY_NORMAL] = o[1]
	arr[Mesh.ARRAY_COLOR] = o[2]
	var flags := 0
	if Kit.dressed():
		arr[Mesh.ARRAY_CUSTOM0] = (o[3] as PackedVector3Array).to_byte_array().to_float32_array()
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	return m


func _show(parent: Node3D, m: Mesh, inked := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Kit.mat("flock_paint", Color.WHITE, 0.88, 0.0, true) if inked else Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0)
	if inked and Kit.dressed():
		mi.material_overlay = Mats.shaded("celhull", {"width": 0.03, "far_k": 4.0}, "look|hull|props")
	if not inked:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _ball(o: Array, p: Vector3, r: Vector3, col: Color) -> void:
	var a := Toff._new()
	Toff._lathe(a, Vector3.ZERO, [[0.0, -1.0], [0.7, -0.7], [1.0, 0.0], [0.7, 0.7], [0.0, 1.0]], 8 if Kit.dressed() else 6, [col.darkened(0.12), col.darkened(0.05), col, col.lightened(0.06)])
	Toff._add(o, a, Transform3D(Basis.from_scale(r), p))


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Course"
	add_child(_root)
	var o := Toff._new()
	_furniture(o)
	Toff._commit({"root": _root}, o, Kit.mat("flock_paint", Color.WHITE, 0.88, 0.0, true), true)
	var made := {}
	for f: Dictionary in floats:
		if not made.has(f.kind):
			o = Toff._new()
			_shape(o, f.kind)
			made[f.kind] = _mesh(o)
		var n := Node3D.new()
		n.visible = false
		_root.add_child(n)
		_show(n, made[f.kind])
		f.node = n
	o = Toff._new()
	for i in 24:
		if i % 4 == 3:
			continue
		var a := Vector2.from_angle(TAU * i / 24.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 24.0)
		Toff._quad(o, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, 0, b.y) * 1.1, Vector3(a.x, 0, a.y) * 1.1, Vector3.UP, Toff.PAPER, Vector3.DOWN)
	_next = _show(_root, _mesh(o), false)
	_next.visible = false
	# Bubbles, and the ink ring they rise from.
	o = Toff._new()
	for i in 9:
		var a := Vector2.from_angle(TAU * i / 9.0 + 0.3 * sin(i * 2.0)) * (1.05 + 0.12 * sin(i * 5.0))
		_ball(o, Vector3(a.x, 0.02, a.y), Vector3.ONE * (0.05 + 0.04 * absf(sin(i * 1.9))), Toff.PAPER)
		var b := Vector2.from_angle(TAU * (i + 0.8) / 9.0 + 0.3 * sin(i * 2.0)) * 1.16
		Toff._bar(o, Vector3(a.x, 0, a.y) * 1.06, Vector3(b.x, 0, b.y), 0.05, Toff.INK)
	_fizz = _show(_root, _mesh(o))
	_fizz.visible = false
	if Kit.dressed():
		Kit.dress().thin_near(_root)


## A float, its top at the origin.
func _shape(o: Array, kind: String) -> void:
	var fine: bool = Kit.dressed()
	match kind:
		"ring":
			# A straw lifebelt a carthorse could wear, plaited shut across the middle, whipped with red cloth.
			Toff._lathe(o, Vector3.ZERO, [[0.0, -0.36], [0.9, -0.4], [1.17, -0.2], [1.02, 0.0], [0.8, -0.01], [0.68, -0.08], [0.34, -0.06], [0.0, -0.07]], 18 if fine else 10,
				[STRAW.darkened(0.45), STRAW.darkened(0.25), STRAW, STRAW.lightened(0.1), STRAW.darkened(0.2), STRAW.darkened(0.08), STRAW.darkened(0.18)])
			for i in 4:
				var b := Basis(Vector3.UP, PI * 0.5 * i + 0.4)
				Toff._bar(o, b * Vector3(0.7, 0.0, 0), b * Vector3(1.04, 0.02, 0), 0.24, Toff.RED.darkened(0.08))
				Toff._bar(o, b * Vector3(1.0, 0.04, 0), b * Vector3(1.2, -0.24, 0), 0.24, Toff.RED.darkened(0.16))
		"tray":
			# Black lacquer, a red rim, and somebody's tea.
			Toff._box(o, Vector3(0, -0.12, 0), Vector3(1.56, 0.1, 1.56), Toff.INK, 0.0, Toff.INK.lightened(0.09))
			for i in 4:
				var b := Basis(Vector3.UP, PI * 0.5 * i)
				Toff._bar(o, b * Vector3(-0.84, -0.03, 0.8), b * Vector3(0.84, -0.03, 0.8), 0.12, Toff.RED)
			Toff._lathe(o, Vector3(0.5, -0.02, -0.48), [[0.1, 0.0], [0.13, 0.03], [0.2, 0.22], [0.17, 0.22], [0.15, 0.17], [0.0, 0.17]], 10 if fine else 6, [Toff.PAPER, Toff.PAPER, Toff.PAPER, Toff.PAPER, Toff.BRASS.darkened(0.25)])
			if fine:
				Toff._lathe(o, Vector3(0.12, -0.02, -0.5), [[0.0, 0.0], [0.16, 0.0], [0.18, 0.04], [0.0, 0.04]], 9, [Toff.INDIGO.lightened(0.2)])
				_ball(o, Vector3(0.12, 0.06, -0.5), Vector3(0.09, 0.05, 0.07), Toff.PINE.lightened(0.25))
		"barrel":
			var a := Toff._new()
			Toff._lathe(a, Vector3.ZERO, [[0.0, -1.1], [0.48, -1.12], [0.52, -0.92], [0.55, -0.8], [0.62, -0.1], [0.62, 0.1], [0.55, 0.8], [0.52, 0.92], [0.48, 1.12], [0.0, 1.1]], 14 if fine else 9,
				[OAK.darkened(0.3), Toff.INK, OAK, OAK.lightened(0.08), Toff.RED.darkened(0.05), OAK.lightened(0.08), OAK, Toff.INK, OAK.darkened(0.3)])
			for i in 3:  # pale staves, to see it roll by
				var u := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
				Toff._bar(a, u * 0.55 + Vector3.UP * -0.75, u * 0.62, 0.1, Toff.PAPER.darkened(0.1))
				Toff._bar(a, u * 0.62, u * 0.55 + Vector3.UP * 0.75, 0.1, Toff.PAPER.darkened(0.1))
			var lie := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
			Toff._add(o, a, lie)
		"bath":
			# A cedar tub with a lid of boards over most of it, and at the open end somebody who had the river to themselves.
			Toff._block(o, Transform3D(Basis.IDENTITY, Vector3(-0.35, -0.75, 0)), 3.0, 0.7, 1.55, OAK.darkened(0.08), 1.08)
			for y: float in [-0.6, -0.25]:
				for s: float in [-1.0, 1.0]:
					Toff._bar(o, Vector3(-1.95, y, s * 0.83), Vector3(1.25, y, s * 0.83), 0.09, Toff.INK)
					Toff._bar(o, Vector3(-0.35 + s * 1.6, y, -0.84), Vector3(-0.35 + s * 1.6, y, 0.84), 0.09, Toff.INK)
			for i in 5:
				Toff._box(o, Vector3(-1.0 + 0.5 * i, -0.08, 0), Vector3(0.46, 0.08, 1.75), OAK.lightened(0.12 - 0.08 * (i % 2)))
			Toff._box(o, Vector3(-1.58, -0.12, 0), Vector3(0.56, 0.06, 1.4), Color("#7FB2C4"))
			_ball(o, Vector3(-1.62, 0.2, 0.05), Vector3(0.24, 0.29, 0.24), SKIN)
			_ball(o, Vector3(-1.66, -0.05, 0.05), Vector3(0.3, 0.16, 0.42), SKIN.darkened(0.05))
			Toff._box(o, Vector3(-1.63, 0.45, 0.05), Vector3(0.3, 0.09, 0.34), Toff.PAPER, 0.2)
			_ball(o, Vector3(-1.38, 0.16, 0.05), Vector3(0.06, 0.05, 0.05), SKIN.darkened(0.15))
			for s: float in [-1.0, 1.0]:
				Toff._bar(o, Vector3(-1.6, 0.0, 0.05 + s * 0.35), Vector3(-1.5, 0.02, s * 0.86), 0.12, SKIN)
				Toff._bar(o, Vector3(-1.4, 0.25, 0.05 + s * 0.04), Vector3(-1.4, 0.3, 0.05 + s * 0.15), 0.035, Toff.INK)  # two brows, meeting
				Toff._bar(o, Vector3(-1.39, 0.09, 0.05 + s * 0.01), Vector3(-1.38, 0.05, 0.05 + s * 0.14), 0.04, Toff.PAPER)
			_ball(o, Vector3(-1.5, -0.02, -0.48), Vector3(0.13, 0.09, 0.1), Toff.BRASS)
			_ball(o, Vector3(-1.42, 0.1, -0.48), Vector3(0.07, 0.07, 0.07), Toff.BRASS)
			Toff._bar(o, Vector3(-1.37, 0.09, -0.48), Vector3(-1.29, 0.08, -0.48), 0.04, Toff.RED)


## The gong in its red frame with two spare floats against it, and the flag on the far bank.
func _furniture(o: Array) -> void:
	var fine: bool = Kit.dressed()
	var g := at(GONG)
	var f := Transform3D(Basis(Vector3.UP, -ALONG.angle()), Toff._at(g.x, g.y))
	for s: float in [-1.0, 1.0]:
		Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(s * 0.75, -0.3, 0)), 0.17, 2.4, 0.17, Toff.RED, 0.9)
		Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(s * 0.75, -0.2, 0)), 0.36, 0.42, 0.5, Toff.INK, 0.85)
		Toff._bar(o, f * Vector3(0, 2.08, 0), f * Vector3(s * 1.15, 2.24, 0), 0.17, Toff.INK)
		Toff._bar(o, f * Vector3(s * 0.3, 2.05, 0), f * Vector3(s * 0.28, 1.72, 0), 0.04, Toff.INK)
	var a := Toff._new()
	Toff._lathe(a, Vector3.ZERO, [[0.0, -0.04], [0.5, -0.04], [0.52, 0.03], [0.44, 0.06], [0.16, 0.06], [0.12, 0.12], [0.0, 0.13]], 16 if fine else 9, [Toff.BRASS.darkened(0.3), Toff.BRASS.darkened(0.2), Toff.BRASS, Toff.BRASS.darkened(0.12), Toff.BRASS, Toff.BRASS.lightened(0.15)])
	Toff._add(o, a, f * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 1.32, 0)))
	a = Toff._new()
	_shape(a, "ring")
	Toff._add(o, a, f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35).scaled(Vector3.ONE * 0.45), Vector3(0.8, 0.45, 0.42)))
	var q := at(FLAG)
	var p := Toff._at(q.x, q.y)
	Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.8), 0.13, 4.0, 0.13, Toff.INK, 0.8)
	Toff._block(o, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.7), 0.6, 0.95, 0.6, Toff.SLATE, 0.8, Toff.GRIT_LIT)
	_ball(o, p + Vector3.UP * 3.25, Vector3.ONE * 0.12, Toff.RED)
	# A tall banner, as over a castle: paper, with a water-spider on it, a dot on eight legs.
	Toff._bar(o, p + Vector3.UP * 3.05, p + Vector3(-0.95, 3.05, 0), 0.06, Toff.INK)
	var c := p + Vector3(-0.5, 0, 0)
	for n: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
		var on := n * 0.02
		Toff._quad(o, c + Vector3(-0.42, 3.0, 0) + on, c + Vector3(0.42, 3.0, 0) + on, c + Vector3(0.42, 1.35, 0) + on, c + Vector3(-0.42, 1.35, 0) + on, n, Toff.PAPER, c + Vector3.UP * 2.2 - n * 0.3)
		Toff._quad(o, c + Vector3(-0.42, 1.62, 0) + on * 1.5, c + Vector3(0.42, 1.62, 0) + on * 1.5, c + Vector3(0.42, 1.35, 0) + on * 1.5, c + Vector3(-0.42, 1.35, 0) + on * 1.5, n, Toff.RED, c + Vector3.UP * 1.5 - n * 0.3)
		_ball(o, c + Vector3.UP * 2.3 + on, Vector3(0.11, 0.15, 0.03), Toff.INK)
		for i in 8:
			var s := -1.0 if i < 4 else 1.0
			var y := 0.2 - 0.13 * (i % 4)
			Toff._bar(o, c + Vector3(0, 2.3, 0) + on, c + Vector3(s * 0.2, 2.34 + y, 0) + on, 0.03, Toff.INK)
			Toff._bar(o, c + Vector3(s * 0.2, 2.34 + y, 0) + on, c + Vector3(s * 0.33, 2.2 + y * 1.4, 0) + on, 0.03, Toff.INK)


## The regulation belt: corks on a rope about the middle. And, once, a tuba.
func _gear_on() -> void:
	if is_instance_valid(_gear) or ow.hero == null:
		return
	var o := Toff._new()
	for i in 9:
		var a := Vector2.from_angle(TAU * i / 9.0)
		Toff._block(o, Transform3D(Basis(Vector3.UP, -a.angle()), Vector3(a.x * 0.36, 0.86, a.y * 0.36)), 0.15, 0.2, 0.2, CORK if i % 3 else Toff.RED.darkened(0.1), 0.9)
	if _tuba:
		var b := Toff._new()
		Toff._lathe(b, Vector3.ZERO, [[0.16, 0.0], [0.2, 0.08], [0.17, 0.5], [0.13, 0.75], [0.22, 0.98], [0.44, 1.12], [0.4, 1.12], [0.0, 0.9]], 12 if Kit.dressed() else 8, [Toff.BRASS.darkened(0.2), Toff.BRASS, Toff.BRASS, Toff.BRASS, Toff.BRASS.lightened(0.1), Toff.BRASS, Toff.BRASS.darkened(0.5)])
		for y: float in [0.2, 0.36, 0.52]:
			Toff._bar(b, Vector3(-0.1, y, 0.12), Vector3(0.1, y, 0.24), 0.07, Toff.BRASS.darkened(0.15))
		Toff._add(o, b, Transform3D(Basis(Vector3.BACK, 0.25), Vector3(0.1, 0.95, 0.42)))
	_gear = Node3D.new()
	_gear.name = "CorkBelt"
	_show(_gear, _mesh(o))
	ow.hero.add_child(_gear)
