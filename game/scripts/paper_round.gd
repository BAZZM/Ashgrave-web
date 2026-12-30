extends Node3D
## The Midnight Edition (docs/CITIES.md, "The paper round"): Mrs Inkpen's rolled broadsides, one to each of nine doors of Howarth's
## street, against the clock and on the run. The stack at the mouth of Inkpen Yard lends the hero a satchel (and takes it back); while
## the round is on, the ordinary use button throws the next paper the way the hero faces, helped toward the nearest door in front. It
## counts when it lies on the mat or knocks on the door; on the mat at first bounce is a clean one, and clean ones in a row
## are tipped for. A lit window swallows a paper. Semicolon, the cat, sits on one mat and bats away what lands there.
## Best time and prizes are the save's `paper`; while it runs the overworld's meta "racing" keeps foes off (overworld_interact.gd).
## In the east's pack; overworld_hcity.gd adds one to the land. Test: paper_round_bot.gd (check `paper`).

const Toff := preload("res://scripts/toff_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Board := preload("res://scripts/south_board.gd")
const Paint := preload("res://scripts/mats.gd")  # by path: a script in the east's pack cannot name the class

const STACK := Vector2(286.4, 303.2)
const MID := Vector2(298, 292)
const FAR := 60.0            # further from the street's middle than this, the round is over
const NEAR := 95.0           # the steps, the mats and the stack are drawn and held within this
## The cottages of overworld_edge.gd HOUSES: [x, z, 1 looking east or -1, whether the desktop tier draws it as a shop, who lives there].
## The first is number ten, who takes another paper: a door of the round only while Mrs Inkpen's third quest asks.
const DOORS := [[290.5, 272.0, 1, false, "number ten"], [290.5, 279.0, 1, false, "the Misses Clegg"], [290.5, 286.0, 1, true, "the apothecary"],
	[290.5, 293.0, 1, false, "the Sextons"], [309.5, 279.0, -1, false, "the curate"], [309.5, 286.0, -1, true, "the pie shop"],
	[309.5, 293.0, -1, false, "Old Ezra"], [309.5, 300.0, -1, false, "the Ackroyds"], [309.5, 307.0, -1, true, "the candle shop"],
	[309.5, 314.0, -1, false, "Widow Greenwood"]]
const TEN := 0
const HALF_X := 3.0          # a cottage from its middle to its front, and to its side
const HALF_Z := 3.3
const MAT_OUT := 1.0         # the mat's middle from the front
const MAT := Vector2(0.62, 0.9)  # half of what counts as the mat: out from the wall, along it
## What else in the street stops a paper: [x from, x to, z from, z to].
const WALLS := [[285.0, 293.0, 313.5, 322.5], [309.8, 316.2, 263.4, 272.0], [279.1, 283.3, 281.8, 287.0]]

const PAPERS := 13           # nine doors and four to waste
const LIMIT := 100.0
## [seconds or less, what it is called, garlic, other things], each paid once.
const MEDALS := [[60.0, "the Tin Nib", 60, {}], [32.0, "the Brass Nib", 150, {"cinderfish": 2}], [20.0, "the Golden Nib", 350, {"ember_glass": 1}]]
const XP := 250
const TIP := 2               # garlic for each in the longest row of clean ones, at the end
const SHEET := 120           # once: every paper of a round clean on its mat

const G := 18.0
const PACE := 13.0           # how fast a paper goes over the ground
const FREE := 8.5            # how far one goes that is thrown at nothing
const REACH := 9.5          # the help takes hold of a door this near...
const CONE := 38.0           # ...and this far off the way the hero faces, in degrees; within TRUE it goes just where it should
const TRUE := 15.0
const AGAIN := 0.22          # seconds between two throws

const DARK := Color("#2B2E40")
const COIR := Color("#B08E58")
const FUR := Color("#1B1A24")

const WINDOW := ["\"I've ALREADY GOT ONE!\" shouts somebody, through what was a window.", "\"That's a WINDOW, love! The door's the wooden one!\"",
	"\"Put that in the obituaries!\" shouts somebody. \"One pane, aged nine!\"", "\"Come back here! ...Oh, it's got the crossword. Go on, then.\""]
const BATTED := ["Semicolon bats it back into the street. She has read it.", "Semicolon returns the paper to sender. Wait her out, or run at her.",
	"The cat does not take a paper. The cat IS the news."]
const SHOO := ["Semicolon leaves, as if it had been her idea.", "Semicolon goes. She will be mentioning this to Mrs Inkpen."]
const FAILS := ["\"Rolled, tied and paid for,\" Mrs Inkpen will say, \"and thrown at a wall.\""]

var ow: Node3D
var running := false
var board: Node3D            # the best times (south_board.gd)
var t := 0.0
var bag := 0
var served: Array = []       # the doors that have theirs
var streak := 0
var clean := 0
var last := {}               # the round before: {t, why, clean, won}
var flying: Array = []       # [{p, v, node, n: touches, spin}]
var down: Array = []         # the same, lying about
var cat := {}                # {at: the door she sits at or -1, to, t: until she moves, from: the door she was run off, node...}
var _doors: Array = []       # the doors of this round
var _stack_e := {}
var _throw_e := {}
var _left := false           # the hero has been away from the stack since taking the satchel
var _cool := 0.0
var row := 0                 # the longest streak of this round
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _look := 0.0
var _said := -9.0
var _now := 0.0
var _n := {}
var _root: Node3D
var _marks := {}
var _lit := {}
var _ring: MeshInstance3D
var _satchel: Node3D
var _roll: Mesh
var _aimed := {}


static func save() -> Dictionary:
	if not (Run.data.get("paper") is Dictionary):
		Run.data["paper"] = {}
	var s: Dictionary = Run.data["paper"]
	for k: String in ["best", "paid", "rounds", "sheet"]:
		if not s.has(k):
			s[k] = 0
	return s


# ---------------------------------------------------------------- where things are

## Where a door is along the wall: the desktop tier's cottages are drawn with it to the left, the plain ones in the middle.
static func door_z(i: int) -> float:
	var d: Array = DOORS[i]
	var x := (2.11 if d[3] else 1.45) if Kit.dressed() else 0.0
	return float(d[1]) + x * float(d[2])


static func front(i: int) -> float:
	return float(DOORS[i][0]) + HALF_X * float(DOORS[i][2])


## The middle of a door's mat, on top of its step.
static func mat(i: int) -> Vector3:
	var x := front(i) + MAT_OUT * float(DOORS[i][2])
	var z := door_z(i)
	return Vector3(x, Land.height(x, z - 0.95) + 0.05, z)


static func _time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]


func _asked(feat: String) -> bool:
	for id: String in Quests.QUESTS:
		if id.begins_with("city_paper") and Quests.active(id) and str(Quests.step(id).get("feat", "")) == feat:
			return true
	return false


func _done(feat: String) -> void:
	var had: Array = Run.data.get("feats", [])
	if not had.has(feat):
		had.append(feat)
	Run.data["feats"] = had
	Quests.step_event("feat", feat)


## One line from the street, not more than one at a time: they are nine doors in half a minute.
func _quip(of: String, lines: Array) -> void:
	if _now - _said < 2.0 or Run.captions.size() > 1:
		return
	_said = _now
	_n[of] = int(_n.get(of, -1)) + 1
	Run.captions.append(lines[int(_n[of]) % lines.size()])


func _sound(name_: String, db: float, pitch := 1.0) -> void:
	if ow.sfx != null:
		ow.sfx.play(name_, db, 0.06, pitch)


# ---------------------------------------------------------------- the round

## The stack is pressed: out with a full satchel, or back with what is left of it.
func stack() -> void:
	if running:
		stop("You hand the satchel back. Mrs Inkpen counts the papers, then you.")
		return
	if ow.get_meta("racing", false):
		return
	_clear()
	_doors = range(1, DOORS.size())
	if _asked("paper_ten"):
		_doors.push_front(TEN)
	served = []
	running = true
	t = 0.0
	row = 0
	streak = 0
	clean = 0
	_left = false
	bag = PAPERS
	ow.set_meta("racing", true)
	for i: int in _lit:
		(_lit[i] as Node3D).visible = false
	_cat_to([2, 5, 6, 3][int(save().rounds) % 4], true)
	_satchel_on()
	_sound("pickup", -6.0)
	Sfx.ui("spell_ward")
	var best := float(save().best)
	Run.captions.append("%s doors, %d papers. Face a door and throw: the ring shows where it lands. The cat's called Semicolon.%s" % [
		"Ten" if _doors.size() == 10 else "Nine", PAPERS, (" Your best: %s." % _time(best)) if best > 0.0 else ""])
	print("PAPER start doors=%d cat=%d" % [_doors.size(), cat.at])
	_offer()
	_read_out()


func left() -> int:
	return _doors.size() - served.size()


func _finish() -> void:
	var s := save()
	t = maxf(t, 1.0)
	var best := float(s.best)
	s.rounds = int(s.rounds) + 1
	var words := "Every door has its paper. %s%s." % [_time(t), ", your best" if best <= 0.0 or t < best else (" (your best is %s)" % _time(best))]
	if best <= 0.0 or t < best:
		s.best = snappedf(t, 0.01)
	if row > 1:
		Run.data.gold += row * TIP
		words += " %d in a row clean on the mat: %d garlic in tips." % [row, row * TIP]
	Run.captions.append(words)
	if clean >= _doors.size() and int(s.sheet) == 0:
		s.sheet = 1
		Run.data.gold += SHEET
		Run.captions.append("Every one on the mat, first bounce. The street gives you a clean sheet: %d garlic, and an actual sheet." % SHEET)
	Run.train("agility", XP)
	while int(s.paid) < MEDALS.size() and t <= float(MEDALS[int(s.paid)][0]):
		var m: Array = MEDALS[int(s.paid)]
		s.paid = int(s.paid) + 1
		Run.data.gold += int(m[2])
		var more := ""
		for k: String in m[3]:
			Run.add_mat(k, int(m[3][k]))
			more += ", %d %s" % [m[3][k], str(Craft.MATS[k].name).to_lower()]
		Run.captions.append("You win %s, for a round in %s or under: %d garlic%s." % [m[1], _time(m[0]), m[2], more])
	last = {"t": t, "why": "", "clean": clean, "row": row, "won": true}
	print("PAPER finish t=%.1f clean=%d paid=%d best=%.1f" % [t, clean, int(s.paid), float(s.best)])
	_end()
	Sfx.ui("quest")
	_done("paper_round")
	if t <= float(MEDALS[1][0]):
		_done("paper_brass")
	Run.save()


func stop(why: String) -> void:
	last = {"t": t, "why": why, "clean": clean, "won": false}
	print("PAPER stop t=%.1f served=%d" % [t, served.size()])
	Run.captions.append(why)
	_end()


## However it ends, everything is as it was: the satchel, the prompts, the marks, the papers in the street.
func _end() -> void:
	running = false
	bag = 0
	ow.set_meta("racing", false)
	ow.set_meta("race_lines", [])
	ow.set_meta("race_marks", [])
	if _satchel != null:
		_satchel.queue_free()
		_satchel = null
	for r: Dictionary in flying:
		(r.node as Node).queue_free()
	flying = []
	if _ring != null:
		_ring.visible = false
	for i: int in _marks:
		(_marks[i] as Node3D).visible = false
	if not cat.is_empty() and cat.at >= 0:
		_cat_to(-1)
	_offer()


func _clear() -> void:
	for r: Dictionary in flying + down:
		(r.node as Node).queue_free()
	flying = []
	down = []


## Which prompt the hero is offered: the stack's own, or the throw, which goes where they go.
func _offer() -> void:
	if _throw_e.is_empty():
		return
	var at_stack: bool = Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(STACK) < 3.0
	var throws: bool = running and not (_left and at_stack)
	_throw_e.pos = ow.hero_pos + _vel if throws else Vector3(0, -9000, 0)
	_throw_e.verb = "THROW" if bag > 0 else ""
	_stack_e.verb = "HAND BACK" if running else "DELIVER"


# ---------------------------------------------------------------- the throw

func _facing() -> Vector2:
	return Vector2(-sin(ow.hero_yaw), -cos(ow.hero_yaw))


## Where a paper thrown now would come down: {at, door}. The best door in front takes it, all but the last of an error over TRUE.
func aim() -> Dictionary:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var f := _facing()
	var best := {}
	var least := INF
	for i: int in _doors:
		if served.has(i):
			continue
		var m := mat(i)
		var to := Vector2(m.x, m.z) - here
		var d := to.length()
		var off := absf(rad_to_deg(f.angle_to(to)))
		if d > REACH or (off > CONE and d > 1.4):
			continue
		if (here.x - front(i)) * float(DOORS[i][2]) < 0.3:
			continue  # round the back of the house
		var cost := off / CONE + d / REACH * 0.8
		if cost < least:
			least = cost
			var over := clampf((off - TRUE) / (CONE - TRUE), 0.0, 1.0) if d > 1.4 else 0.0
			# What the help leaves of the error: along the wall, to the side the hero is looking.
			m.z += over * over * 1.15 * signf(f.y if absf(f.y) > 0.05 else 0.0)
			best = {"at": m, "door": i}
	if not best.is_empty():
		return best
	# At nothing: as far as FREE, or to the foot of the wall in the way.
	var go := FREE
	for k in range(1, 18):
		var q := here + f * (FREE * k / 17.0)
		if not _wall(q).is_empty():
			go = maxf(FREE * k / 17.0 - 0.9, 0.6)
			break
	var p := here + f * go
	return {"at": Vector3(p.x, Land.height(p.x, p.y), p.y), "door": -1}


## The house over a spot, seen from above: [its door's number or -1, x from, x to, z from, z to]; empty when there is none.
static func _wall(p: Vector2) -> Array:
	for i in DOORS.size():
		if absf(p.x - float(DOORS[i][0])) < HALF_X and absf(p.y - float(DOORS[i][1])) < HALF_Z:
			return [i, DOORS[i][0] - HALF_X, DOORS[i][0] + HALF_X, DOORS[i][1] - HALF_Z, DOORS[i][1] + HALF_Z]
	for w: Array in WALLS:
		if p.x > w[0] and p.x < w[1] and p.y > w[2] and p.y < w[3]:
			return [-1] + w
	return []


## The use button, all through the round.
func throw() -> void:
	if not running or _cool > 0.0 or bag <= 0:
		return
	_cool = AGAIN
	bag -= 1
	var a := aim()
	var f := _facing()
	var from: Vector3 = ow.hero_pos + Vector3(f.x, 0, f.y) * 0.45 + Vector3(-f.y, 0, f.x) * 0.25 + Vector3.UP * 1.45
	var to: Vector3 = a.at + Vector3.UP * 0.1
	var d := to - from
	var secs := clampf(Vector2(d.x, d.z).length() / PACE, 0.36, 1.0)
	_launch(from, Vector3(d.x / secs, d.y / secs + G * secs * 0.5, d.z / secs))
	ow.hero.play(&"cast", 0, 0.06)
	_sound("whoosh", -8.0, 1.35)
	print("PAPER throw door=%d bag=%d" % [a.door, bag])


func _launch(from: Vector3, v: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _roll
	m.material_override = Kit.baked_mat()
	m.position = from
	add_child(m)
	var tail := MeshInstance3D.new()  # a stroke of white behind it, so that the eye can follow it down the street
	var b := BoxMesh.new()
	b.size = Vector3(0.09, 0.09, 1.0)
	tail.mesh = b
	tail.material_override = _ring.material_override
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.top_level = true
	m.add_child(tail)
	flying.append({"p": from, "v": v, "node": m, "tail": tail, "n": 0, "spin": 0.0, "yaw": atan2(v.x, v.z), "age": 0.0})


func _fly(r: Dictionary, delta: float) -> bool:
	var n := clampi(ceili(delta / 0.02), 1, 16)
	for i in n:
		if _fly_step(r, delta / n):
			return true
	r.age += delta
	var m: MeshInstance3D = r.node
	m.position = r.p
	r.spin += delta * (17.0 if r.n == 0 else 8.0)
	m.basis = Basis(Vector3.UP, r.yaw) * Basis(Vector3.RIGHT, r.spin)
	var v: Vector3 = r.v
	var tail: MeshInstance3D = r.tail
	tail.visible = r.n == 0 and r.age > 0.05 and v.length() > 1.0
	if tail.visible:
		var long := minf(v.length() * 0.085, 1.3)
		var way := v.normalized()
		tail.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, long)), r.p - way * (long * 0.5 + 0.15))
	return false


## One small step of a paper's way; true once it is done with (on a mat, through a window, at rest).
func _fly_step(r: Dictionary, dt: float) -> bool:
	var was: Vector3 = r.p
	r.v.y -= G * dt
	var p: Vector3 = was + r.v * dt
	var w := _wall(Vector2(p.x, p.z))
	if not w.is_empty() and p.y < Land.height(p.x, p.z) + 6.0:
		var door := int(w[0])
		var face: bool = was.x <= w[1] or was.x >= w[2]
		if door >= 0 and face and (was.x - float(DOORS[door][0])) * float(DOORS[door][2]) > 0.0:
			# The front of a cottage: the door, a lit window, or the stone between.
			var up := p.y - mat(door).y
			if absf(p.z - door_z(door)) < 0.85 and up < 2.3:
				if _doors.has(door) and not served.has(door):
					if _batted(r, door):
						return false
					r.p = was
					_serve(door, r, false)
					return true
				if door == TEN and not _doors.has(TEN):
					_quip("ten", ["\"We take the SENTINEL!\" says number ten, through the letterbox.", "\"Still the Sentinel!\" says number ten. \"It has a gardening page!\""])
			elif _window(door, p):
				_quip("window", WINDOW)
				_sound("break", -7.0, 1.2)
				streak = 0
				print("PAPER window door=%d" % door)
				(r.node as Node).queue_free()
				return true
		if face:
			r.v = Vector3(-r.v.x * 0.3, r.v.y * 0.4, r.v.z * 0.45)
		else:
			r.v = Vector3(r.v.x * 0.45, r.v.y * 0.4, -r.v.z * 0.3)
		if r.n == 0:
			_sound("block", -14.0, 1.3)
		r.n += 1
		return false
	r.p = p
	# The ground, or a step.
	var floor_ := Land.height(p.x, p.z)
	var on := -1
	for i in DOORS.size():
		var m := mat(i)
		if absf(p.x - m.x) < MAT.x + 0.18 and absf(p.z - m.z) < MAT.y + 0.12:
			on = i
			floor_ = maxf(floor_, m.y)
	if p.y > floor_ + 0.1:
		return false
	r.p.y = floor_ + 0.1
	if on >= 0 and _doors.has(on) and not served.has(on):
		if not _batted(r, on):
			_serve(on, r, r.n == 0)
			return true
		return false
	r.n += 1
	if r.n >= 2 or r.v.length() < 2.5:
		_rest(r)
		streak = 0
		return true
	_sound("step_dirt", -9.0, 1.4)
	r.v = Vector3(r.v.x * 0.24, absf(r.v.y) * 0.34, r.v.z * 0.24)
	return false


## A lit window of a cottage's front, by where the wall was met: the big one downstairs, right of the door, and the two above.
static func _window(i: int, p: Vector3) -> bool:
	var along := (float(DOORS[i][1]) - p.z) * float(DOORS[i][2])  # to the right, for someone facing the house
	var up := p.y - Land.height(front(i), DOORS[i][1])
	return (along > 0.2 and along < 2.7 and up > 0.8 and up < 2.3) or (absf(along) > 0.4 and absf(along) < 2.5 and up > 3.0 and up < 4.3)


## It lies where it is, to be picked up again.
func _rest(r: Dictionary) -> void:
	var m: MeshInstance3D = r.node
	(r.tail as Node).queue_free()
	m.position = r.p
	m.basis = Basis(Vector3.UP, r.yaw + 0.6)
	down.append(r)


func _serve(i: int, r: Dictionary, first: bool) -> void:
	served.append(i)
	(r.tail as Node).queue_free()
	var m: MeshInstance3D = r.node
	var spot := mat(i)
	spot.x = clampf(r.p.x, spot.x - MAT.x + 0.2, spot.x + MAT.x - 0.2)
	spot.z = clampf(r.p.z, spot.z - MAT.y + 0.3, spot.z + MAT.y - 0.3)
	m.position = spot + Vector3.UP * 0.1
	m.basis = Basis(Vector3.UP, PI * 0.5 + 0.35 * sin(r.spin))
	down.append(r)
	r["kept"] = true
	(_marks[i] as Node3D).visible = false
	(_lit[i] as Node3D).visible = true
	if first:
		clean += 1
		streak += 1
		row = maxi(row, streak)
		_sound("coin", -8.0, 0.95 + 0.06 * streak)
	else:
		streak = 0
		_sound("door", -6.0, 1.1)
	_sound("hit", -12.0, 1.3)
	print("PAPER served door=%d clean=%s left=%d t=%.1f" % [i, first, left(), t])
	if cat.get("from", -1) == i and _asked("paper_cat"):
		_done("paper_cat")
		Run.captions.append("One paper, on the mat the cat was sitting on. Semicolon watches from a wall, taking your name.")
	if i == TEN:
		_done("paper_ten")
		Run.captions.append("Number ten has the Edition. From behind the door, a voice reads out the headline, and then a bad word.")


# ---------------------------------------------------------------- Semicolon

## Whether the cat is on this mat and will not have a paper there.
func _batted(r: Dictionary, i: int) -> bool:
	if cat.is_empty() or cat.at != i or cat.go < 1.0:
		return false
	_quip("cat", BATTED)
	_sound("whoosh_2", -8.0, 1.6)
	cat.swat = 0.3
	streak = 0
	r.n = 1
	r.v = Vector3(float(DOORS[i][2]) * 5.5, 4.2, 1.2)
	r.p += r.v * 0.03
	print("PAPER batted door=%d" % i)
	return true


## She goes to door `i`'s mat; -1: off, over the wall behind the Bull. `now` puts her there.
func _cat_to(i: int, now := false) -> void:
	if cat.is_empty() or _root == null:
		cat = {"at": i, "go": 1.0, "t": 14.0, "from": -1, "swat": 0.0, "a": mat(maxi(i, 1)), "b": mat(maxi(i, 1))}
		return
	cat.a = cat.sit.position if not now else mat(maxi(i, 1))
	cat.b = mat(i) if i >= 0 else Vector3(STACK.x - 1.0, Land.height(STACK.x - 1.0, STACK.y + 1.6), STACK.y + 1.6)
	cat.at = i
	cat.go = 1.0 if now else 0.0
	cat.t = 14.0
	if now:
		cat.from = -1


## Somewhere else for her to sit: the wanted mat furthest along from this one but not across the whole street from it.
func _next_mat(but: int) -> int:
	var pick := -1
	var best := INF
	for i: int in _doors:
		if served.has(i) or i == but:
			continue
		var d := absf(mat(i).distance_to(mat(maxi(but, 0))) - 16.0)
		if d < best and mat(i).distance_to(ow.hero_pos) > 5.0:
			best = d
			pick = i
	return pick


func _cat_frame(delta: float) -> void:
	if cat.is_empty() or not cat.has("sit"):
		return
	var sit: Node3D = cat.sit
	var run: Node3D = cat.run
	if cat.go < 1.0:
		var way: Vector3 = cat.b - cat.a
		cat.go = minf(cat.go + delta * 10.5 / maxf(way.length(), 0.5), 1.0)
		var p: Vector3 = (cat.a as Vector3).lerp(cat.b, cat.go)
		p.y = maxf(Land.height(p.x, p.z), lerpf(cat.a.y, cat.b.y, cat.go) if cat.go > 0.93 or cat.go < 0.07 else -INF) + absf(sin(cat.go * way.length() * 1.9)) * 0.28
		run.position = p
		run.rotation = Vector3(cos(cat.go * way.length() * 1.9) * 0.16, atan2(way.x, way.z), 0)
		sit.position = p
	else:
		sit.position = cat.b
		var to: Vector3 = ow.hero_pos - cat.b
		sit.rotation.y = lerp_angle(sit.rotation.y, atan2(to.x, to.z) if to.length() < 16.0 else 0.0, clampf(delta * 5.0, 0.0, 1.0))
		cat.swat = maxf(float(cat.swat) - delta, 0.0)
		sit.rotation.x = 0.35 * sin(float(cat.swat) / 0.3 * PI)
		sit.scale.y = 1.0 + 0.02 * sin(_now * 2.2)
	run.visible = cat.go < 1.0
	sit.visible = cat.go >= 1.0
	if not running or cat.at < 0 or cat.go < 1.0:
		return
	if served.has(cat.at):
		_cat_to(_next_mat(cat.at))
		return
	var d := Vector2(ow.hero_pos.x - cat.b.x, ow.hero_pos.z - cat.b.z).length()
	var pace: float = Vector2(_vel.x, _vel.z).length() / maxf(delta, 0.001)
	if (d < 4.2 and pace > 6.5) or d < 1.1:
		var was: int = cat.at
		_cat_to(_next_mat(was))
		cat.from = was
		_quip("shoo", SHOO)
		_sound("leap", -8.0, 1.5)
		print("PAPER shooed from=%d to=%d" % [was, cat.at])
		return
	cat.t = float(cat.t) - delta
	if cat.t <= 0.0:
		var to := _next_mat(cat.at)
		if to >= 0:
			_cat_to(to)
			print("PAPER cat strolls to=%d" % to)
		else:
			cat.t = 4.0
			_cat_to(-1)


# ---------------------------------------------------------------- each frame

func _process(delta: float) -> void:
	_now += delta
	var here: Vector3 = ow.hero_pos
	var far := Vector2(here.x, here.z).distance_to(MID)
	if far > NEAR:
		if running:
			stop("The satchel finds its own way back to Inkpen Yard. The round does not count.")
		if _root != null:
			_clear()
			_root.queue_free()
			_root = null
			cat = {}
		return
	if _root == null:
		_build()
	_vel = here - _was if _was.distance_to(here) < 4.0 else Vector3.ZERO
	_was = here
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_place()
	board.tick(delta)
	tick(minf(delta, 0.25))  # the mover's own longest frame: a slow machine is not robbed
	_offer()


func tick(delta: float) -> void:
	if not running:
		_cat_frame(delta)
		return
	if ow.duel != null or ow._leaving:
		stop("You drop the satchel to deal with it. The round does not count.")
		return
	if ow.hud != null and ow.hud.screen != "":
		return  # reading something: everything waits
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if here.distance_to(MID) > FAR:
		stop("You have left the street, and the satchel with it. The round does not count.")
		return
	_left = _left or here.distance_to(STACK) > 6.0
	t += delta
	_cool = maxf(_cool - delta, 0.0)
	for r: Dictionary in flying.duplicate():
		if _fly(r, delta):
			flying.erase(r)
	if left() <= 0:
		_finish()
		return
	for r: Dictionary in down.duplicate():
		if not r.has("kept") and Vector2(r.p.x, r.p.z).distance_to(here) < 1.25:
			(r.node as Node).queue_free()
			down.erase(r)
			bag += 1
			_sound("pickup", -10.0, 1.2)
	_cat_frame(delta)
	if t >= LIMIT:
		stop("Midnight has been and gone. It is yesterday's paper. The round does not count.")
		return
	var loose := down.filter(func(r: Dictionary) -> bool: return not r.has("kept")).size()
	if bag + loose + flying.size() < left():
		stop("Not enough papers left for the doors. " + str(FAILS[0]))
		return
	_marks_frame()
	_read_out()


func _marks_frame() -> void:
	_aimed = aim() if bag > 0 else {}
	_ring.visible = not _aimed.is_empty()
	var door: int = _aimed.get("door", -1)
	if _ring.visible:
		var at: Vector3 = _aimed.at
		var up := Vector3.UP
		if door < 0:
			up = Vector3(Land.height(at.x - 0.4, at.z) - Land.height(at.x + 0.4, at.z), 0.8, Land.height(at.x, at.z - 0.4) - Land.height(at.x, at.z + 0.4)).normalized()
		_ring.basis = Basis(Quaternion(Vector3.UP, up)) * Basis.from_scale(Vector3.ONE * ((1.0 + 0.08 * sin(_now * 9.0)) if door >= 0 else 0.6))
		_ring.position = at + up * 0.09
	for i: int in _marks:
		var m: Node3D = _marks[i]
		m.visible = _doors.has(i) and not served.has(i)
		if m.visible:
			m.position.y = mat(i).y + 2.55 + 0.14 * sin(_now * 3.0 + i)
			m.rotation.y = _now * 1.6
			m.scale = m.scale.lerp(Vector3.ONE * (1.55 if i == door else 1.0), 0.3)


func _read_out() -> void:
	ow.set_meta("race_lines", ["%s   %d of %d doors" % [_time(t), served.size(), _doors.size()],
		("Papers: %d" % bag if bag > 0 else "No papers: pick up your misses") + ("   Clean x%d" % streak if streak > 1 else "")])
	var marks: Array = []
	for i: int in _doors:
		if not served.has(i):
			marks.append(Vector2(mat(i).x, mat(i).z))
	ow.set_meta("race_marks", marks)


## The stack's and the throw's entries, and the steps to stand on, put in the land's chunks once those stand.
func _place() -> void:
	var fresh := false
	for k in ow._chunks:
		var c: Dictionary = ow._chunks[k]
		if c.has("paper"):
			continue
		var rect := Rect2(Vector2(k) * Land.CHUNK, Vector2.ONE * Land.CHUNK)
		c.paper = true
		for i in DOORS.size():
			var m := mat(i)
			if rect.has_point(Vector2(m.x, m.z)):
				c.solids.append(Solids.box(m.x - 0.15 * float(DOORS[i][2]), m.z, 0.0, 1.1, 1.5, -INF, m.y))
		fresh = Board.solid(c, rect, "paper", func() -> Variant: return board) or fresh
		if rect.has_point(STACK):
			var g := Land.walk_height(STACK.x, STACK.y)
			c.obstacles.append(Vector3(STACK.x, STACK.y, 0.55))
			_stack_e = {"id": "paper_stack", "type": "spot", "pos": Vector3(STACK.x, g, STACK.y), "label": "The Midnight Edition", "verb": "DELIVER", "height": 2.9, "node": null, "use": stack}
			_throw_e = {"id": "paper_throw", "type": "spot", "pos": Vector3(0, -9000, 0), "label": "", "verb": "THROW", "height": 1.0, "node": null, "use": throw}
			c.ents.append(_stack_e)
			c.ents.append(_throw_e)
			fresh = true
	if fresh:
		ow._collect_ents()
		_offer()


# ---------------------------------------------------------------- the picture

func _mesh(o: Array, solid := true) -> Mesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = o[0]
	a[Mesh.ARRAY_NORMAL] = o[1]
	a[Mesh.ARRAY_COLOR] = o[2]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _inst(o: Array, mat_: Material, parent: Node) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(o)
	m.material_override = mat_
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


## A rolled broadside: paper, two lines of print round it and one red cord, lying along x about its own middle.
static func _rolled(o: Array, f: Transform3D, k := 1.0) -> void:
	var l := Toff._new()
	var r := 0.12 * k
	Toff._lathe(l, Vector3.ZERO, [[0.0, -0.34 * k], [r, -0.34 * k], [r, -0.2 * k], [r, -0.13 * k], [r * 1.04, -0.05 * k], [r * 1.04, 0.05 * k], [r, 0.13 * k], [r, 0.2 * k], [r, 0.34 * k], [0.0, 0.34 * k]], 8,
		[DARK, Toff.PAPER, Toff.INDIGO, Toff.PAPER, Toff.RED, Toff.PAPER, Toff.INDIGO, Toff.PAPER, DARK])
	Toff._add(o, l, f * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Paper"
	add_child(_root)
	board = Board.put(_root, "paper")
	var o := Toff._new()
	_marks = {}
	_lit = {}
	var arrow := Toff._new()
	Toff._lathe(arrow, Vector3.ZERO, [[0.0, -0.42], [0.3, 0.02], [0.3, 0.12], [0.0, 0.16]], 4, [Color.WHITE])
	Toff._box(arrow, Vector3(0, 0.2, 0), Vector3(0.1, 1.3, 0.1), Color.WHITE)
	var glow := Paint.std({"albedo_color": Toff.RED, "roughness": 0.9, "emission_enabled": true, "emission": Toff.RED, "emission_energy_multiplier": 1.0}, "paper_mark")  # the races' red: amber is every window in the street
	for i in DOORS.size():
		var m := mat(i)
		var s := float(DOORS[i][2])
		# The step, its foot in the ground downhill, a coir mat with an ink border, and a floor lantern that is dark till they have it.
		Toff._box(o, Vector3(m.x - 0.15 * s, m.y - 0.62, m.z), Vector3(1.5, 0.59, 2.1), Toff.GRIT, 0.0, Toff.GRIT_LIT)
		Toff._box(o, Vector3(m.x, m.y - 0.04, m.z), Vector3(1.0, 0.055, 1.6), Toff.INK)
		Toff._box(o, Vector3(m.x, m.y - 0.035, m.z), Vector3(0.84, 0.07, 1.44), COIR)
		var l := Vector3(m.x + 0.32 * s, m.y - 0.03, m.z + 1.28 * s)
		Toff._box(o, l - Vector3.UP * 0.6, Vector3(0.62, 0.66, 0.5), Toff.GRIT)
		Toff._box(o, l + Vector3.UP * 0.06, Vector3(0.42, 0.62, 0.42), Color("#827E78"))
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			Toff._box(o, l + Vector3(q.x * 0.22, 0.02, q.y * 0.22), Vector3(0.07, 0.72, 0.07), Toff.INK)
		Toff._block(o, Transform3D(Basis.IDENTITY, l + Vector3.UP * 0.72), 0.66, 0.16, 0.66, Toff.INK, 0.5)
		var lamp := Toff._new()
		Toff._box(lamp, l + Vector3.UP * 0.07, Vector3(0.45, 0.6, 0.45), Color.WHITE)
		var li := _inst(lamp, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), _root)
		li.visible = false
		_lit[i] = li
		var a := _inst(arrow, glow, _root)
		a.position = m + Vector3.UP * 2.55
		a.visible = false
		_marks[i] = a
	_stand(o)
	Board.wood(o, "paper")
	Toff._commit({"root": _root}, o, Kit.baked_mat(), true)
	var hoop := Toff._new()
	Toff._lathe(hoop, Vector3.ZERO, [[0.56, 0.0], [0.74, 0.0], [0.74, 0.03], [0.56, 0.03]], 20, [Color.WHITE])
	_ring = _inst(hoop, Paint.std({"albedo_color": Toff.PAPER, "roughness": 0.9, "emission_enabled": true, "emission": Toff.PAPER, "emission_energy_multiplier": 1.0}, "paper_ring"), _root)
	_ring.visible = false
	var roll := Toff._new()
	_rolled(roll, Transform3D.IDENTITY)
	_roll = _mesh(roll)
	cat = {}
	_cat_to(-1)
	cat.b = Vector3(STACK.x - 1.0, Land.height(STACK.x - 1.0, STACK.y + 1.6), STACK.y + 1.6)
	cat.a = cat.b
	_make_cat()


## The stack: a news stand of two posts and a curled slate roof, three tied bundles on a barrow board, a bill with a red seal.
func _stand(o: Array) -> void:
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(142.0)), Toff._at(STACK.x, STACK.y))
	var put := func(p: Vector3, s: Vector3, c: Color, yaw := 0.0) -> void: Toff._block(o, at * Transform3D(Basis(Vector3.UP, yaw), p), s.x, s.y, s.z, c)
	for x: float in [-0.72, 0.72]:
		put.call(Vector3(x, -0.3, -0.3), Vector3(0.12, 2.6, 0.12), Toff.INK)
		put.call(Vector3(x, -0.1, 0.3), Vector3(0.1, 0.55, 0.1), Toff.INK)
	put.call(Vector3(0, 0.4, 0.02), Vector3(1.6, 0.09, 0.9), Color("#5A4030"))
	put.call(Vector3(0, 0.95, -0.33), Vector3(1.4, 1.05, 0.05), Toff.INDIGO)
	put.call(Vector3(0, 1.02, -0.3), Vector3(0.86, 0.9, 0.05), Toff.PAPER)
	for k in 4:
		put.call(Vector3(0.0, 1.14 + 0.13 * k, -0.27), Vector3(0.62 if k < 3 else 0.7, 0.05 if k < 3 else 0.17, 0.03), Toff.INK)
	put.call(Vector3(0.27, 1.05, -0.265), Vector3(0.14, 0.14, 0.03), Toff.RED)
	# Its roof, two slopes with the eaves turned up.
	for s: float in [-1.0, 1.0]:
		var a := [Vector3(0, 2.66, 0), Vector3(0, 2.4, 0.42 * s), Vector3(0, 2.34, 0.78 * s), Vector3(0, 2.42, 0.96 * s)]
		for k in 3:
			for side: float in [1.0, -1.0]:
				var p: Vector3 = a[k]
				var q: Vector3 = a[k + 1]
				var n := Vector3(0, (q.z - p.z) * s, (p.y - q.y) * s) * side
				var h := Vector3.UP * (0.0 if side > 0.0 else -0.08)
				Toff._quad(o, at * (p + h + Vector3(-1.05, 0, 0)), at * (p + h + Vector3(1.05, 0, 0)), at * (q + h + Vector3(1.05 + 0.03 * k, 0.03 * k, 0)), at * (q + h + Vector3(-1.05 - 0.03 * k, 0.03 * k, 0)), at.basis * n, Toff.TILE if side > 0.0 else DARK, at * Vector3(0, 2.3, 0))
	put.call(Vector3(0, 2.6, 0), Vector3(2.2, 0.14, 0.16), Toff.INK)
	for b: Array in [[-0.42, 0.49, 0.1, 0.1], [0.4, 0.49, 0.08, -0.14], [-0.05, 0.87, 0.06, 0.3]]:
		var f := at * Transform3D(Basis(Vector3.UP, b[3]), Vector3(b[0], b[1], b[2]))
		Toff._block(o, f, 0.66, 0.36, 0.56, Toff.PAPER)
		for k in 3:
			Toff._block(o, f * Transform3D(Basis.IDENTITY, Vector3(0, 0.07 + 0.1 * k, 0)), 0.68, 0.025, 0.58, Toff.SLATE)
		Toff._block(o, f, 0.69, 0.375, 0.07, Toff.RED)
		Toff._block(o, f, 0.07, 0.375, 0.59, Toff.RED)
	for k in 4:
		_rolled(o, at * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.42 + 0.25 * k, 0.2 - 0.1 * (k % 2), 0.25)), 0.9)


## The satchel on the hero's hip, papers sticking out of it.
func _satchel_on() -> void:
	if _satchel != null or ow.hero == null:
		return
	_satchel = Node3D.new()
	_satchel.name = "PaperSatchel"
	var o := Toff._new()
	Toff._box(o, Vector3(0, 0, 0), Vector3(0.24, 0.4, 0.54), Toff.INDIGO)
	Toff._box(o, Vector3(-0.03, 0.2, 0), Vector3(0.26, 0.22, 0.58), DARK)
	Toff._box(o, Vector3(-0.17, 0.18, 0), Vector3(0.03, 0.09, 0.09), Toff.BRASS)
	for k in 3:
		_rolled(o, Transform3D(Basis(Vector3.BACK, PI * 0.5 + 0.12 * (k - 1)) * Basis(Vector3.RIGHT, 0.2), Vector3(0.0, 0.46, -0.17 + 0.17 * k)), 0.75)
	_inst(o, Kit.baked_mat(), _satchel)
	_satchel.position = Vector3(-0.42, 0.78, 0.16)
	_satchel.rotation = Vector3(0.0, 0.1, -0.12)
	ow.hero.add_child(_satchel)


static func _ball(o: Array, at: Vector3, r: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var l := Toff._new()
	Toff._lathe(l, Vector3.ZERO, [[0.0, -1.0], [0.6, -0.8], [0.95, -0.3], [0.95, 0.3], [0.6, 0.8], [0.0, 1.0]], 8, [col])
	Toff._add(o, l, Transform3D(basis * Basis.from_scale(r), at))


## Semicolon, looking along +z: sitting, with a paper ruff, and flat out.
func _make_cat() -> void:
	var pale := Toff.PAPER
	var sit := Node3D.new()
	var run := Node3D.new()
	for k in 2:
		var o := Toff._new()
		var head := Vector3(0, 0.86, 0.12) if k == 0 else Vector3(0, 0.56, 0.62)
		if k == 0:
			_ball(o, Vector3(0, 0.28, -0.06), Vector3(0.29, 0.3, 0.33), FUR)
			_ball(o, Vector3(0, 0.5, 0.05), Vector3(0.2, 0.3, 0.2), FUR)
			for x: float in [-0.1, 0.1]:
				Toff._bar(o, Vector3(x, 0.42, 0.16), Vector3(x, 0.02, 0.24), 0.1, FUR)
				_ball(o, Vector3(x, 0.05, 0.28), Vector3(0.075, 0.05, 0.1), pale if x > 0.0 else FUR)
			var was := Vector3(0.16, 0.08, -0.3)
			for p: Vector3 in [Vector3(0.36, 0.07, -0.2), Vector3(0.45, 0.08, 0.04), Vector3(0.38, 0.13, 0.24), Vector3(0.3, 0.26, 0.3)]:
				Toff._bar(o, was, p, 0.1, FUR)
				was = p
		else:
			_ball(o, Vector3(0, 0.42, 0.0), Vector3(0.19, 0.2, 0.52), FUR)
			for q: Array in [[-0.1, 0.35, 0.72, 0.1], [0.1, 0.35, 0.66, 0.2], [-0.1, -0.35, -0.74, 0.12], [0.1, -0.35, -0.66, 0.04]]:
				Toff._bar(o, Vector3(q[0], 0.36, q[1]), Vector3(q[0], q[3], q[2]), 0.09, FUR)
			var was := Vector3(0, 0.5, -0.45)
			for p: Vector3 in [Vector3(0, 0.66, -0.72), Vector3(0, 0.9, -0.86), Vector3(0, 1.12, -0.8)]:
				Toff._bar(o, was, p, 0.09, FUR)
				was = p
		# The ruff: a pleated collar cut from page four.
		for j in 10:
			var a := TAU * j / 10.0
			var out := Vector3(cos(a), 0.12 * (j % 2), sin(a))
			Toff._block(o, Transform3D(Basis(Vector3.UP, -a), head + Vector3(0, -0.27, -0.02) + out * Vector3(0.2, 0.3, 0.2)), 0.2, 0.05, 0.13, pale if j % 2 == 0 else pale.darkened(0.18))
		_ball(o, head, Vector3(0.25, 0.21, 0.21), FUR)
		for x: float in [-1.0, 1.0]:
			Toff._block(o, Transform3D(Basis(Vector3.BACK, -0.25 * x), head + Vector3(0.14 * x, 0.12, 0.0)), 0.15, 0.24, 0.09, FUR, 0.1)
			_ball(o, head + Vector3(0.1 * x, 0.03, 0.17), Vector3(0.065, 0.075, 0.05), Toff.BRASS.lightened(0.25))
			_ball(o, head + Vector3(0.1 * x, 0.03, 0.212), Vector3(0.02, 0.06, 0.02), Toff.INK)
		_ball(o, head + Vector3(0, -0.06, 0.19), Vector3(0.045, 0.035, 0.04), pale)
		Toff._commit({"root": sit if k == 0 else run}, o, Kit.baked_mat(), true)
	sit.scale = Vector3.ONE * 1.15
	run.scale = Vector3.ONE * 1.15
	run.visible = false
	_root.add_child(sit)
	_root.add_child(run)
	sit.position = cat.b
	cat.sit = sit
	cat.run = run
