extends Node3D

## The fell race of the Three Nabs (docs/NABS.md): clock out at the inn, go by the cairn on each hill and under the
## middle arch in Land.NAB_ROUND's order, clock back in. A rival sets off with the runner and keeps its own pace round
## the same line: Dot, then Bob, then Joss, each one once the last is beaten. The save's `nab_race` keeps the best
## time and who has been beaten. While the clock runs the land's foes leave the hero be (the overworld's meta
## "racing", read by overworld_interact.gd). A node overworld_nab.gd adds to the land once; in the east's pack.

const Kit := preload("res://scripts/overworld_kit.gd")
const Paint := preload("res://scripts/mats.gd")  # by path: a script in the east's pack cannot name the class

## Who runs, in order, and their pace in metres a second along the line (a run is 9.5, a sprint 12.5; the hills, the
## bogs and the turns cost the hero some of that).
const RIVALS := [["dot", 7.0], ["bob", 8.2], ["joss", 9.2]]
## The Long Round (the post on the green): the same clock, a sack of coal from the inn's cellar on the runner's back
## (the overworld's meta "laden": overworld_hero.gd runs slower under it), seven marks taken in ANY order, then home. The runner picks
## the way: the roads are quick and go the long way about, the straight lines cross the bogs and the Edge's mist.
## [where, what it is called]; the rivals run LONG_LINE and are home in LONG_TIMES seconds.
const LONG := [[Vector2(538, 236), "Whern Nab"], [Vector2(594, 232), "Pen Nab"], [Vector2(598, 306), "Ingle Nab"],
	[Vector2(568, 268), "Batty Arches"], [Vector2(444, 252), "Top Withens"], [Vector2(303, 259), "the parsonage lantern"],
	[Vector2(390, 128), "the Cow and Calf"]]
const LONG_LINE := [Vector2(516, 308), Vector2(490, 320), Vector2(440, 328), Vector2(380, 331), Vector2(322, 330), Vector2(300, 318),
	Vector2(300, 262), Vector2(316, 238), Vector2(346, 204), Vector2(422, 163), Vector2(422, 134), Vector2(390, 128),
	Vector2(422, 134), Vector2(422, 163), Vector2(434, 246), Vector2(444, 252), Vector2(452, 262), Vector2(538, 236), Vector2(594, 232), Vector2(568, 268), Vector2(598, 306)]
const LONG_TIMES := [160.0, 135.0, 118.0]  # by the road at a sprint it is 125 s: Joss cannot be beaten without a short cut
const LONG_GIVE_UP := 480.0
const LONG_XP := 1500
const NEAR := 4.5           # how close counts as rounding a cairn or the arch
const GIVE_UP := 240.0      # seconds: a round left this long is over
const FAR := 190.0          # further from Hawton than this, the round is abandoned
const XP := 400             # Agility for a finished round, and as much again for a win

var ow: Node3D
var running := false
var t := 0.0
var next := 0
var rival := 0
var _fig: Node3D
var _fig_d := 0.0
var _beacon: MeshInstance3D
var _line: Array = []
var _len := 0.0
var manual := false
var long := false
var _left: Array = []       # the Long Round: the marks not yet taken (numbers in LONG)
var _beams: Array = []
var _short: Array = []
var _short_len := 0.0
var _long: Array = []
var _long_len := 0.0


func _ready() -> void:
	_line = [Land.NAB_CLOCK + Vector2(3.0, 0.0)] + Land.NAB_ROUND + [Land.NAB_CLOCK + Vector2(3.0, 0.0)]
	for i in _line.size() - 1:
		_len += (_line[i] as Vector2).distance_to(_line[i + 1])
	_beacon = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 16.0, 0.8)
	_beacon.mesh = box
	_beacon.material_override = Kit.mat("nab_beacon", Color("#D23A2A"), 0.9, 1.6)
	_beacon.visible = false
	add_child(_beacon)
	_short = _line
	_short_len = _len
	_long = [_line[0]] + LONG_LINE + [_line[0]]
	for i in _long.size() - 1:
		_long_len += (_long[i] as Vector2).distance_to(_long[i + 1])
	_board_up()
	for m: Array in LONG:
		var b := MeshInstance3D.new()
		b.mesh = box
		b.material_override = _beacon.material_override
		b.position = Vector3(m[0].x, Land.height(m[0].x, m[0].y) + 9.0, m[0].y)
		b.visible = false
		add_child(b)
		_beams.append(b)


static func save() -> Dictionary:
	if not (Run.data.get("nab_race") is Dictionary):
		Run.data["nab_race"] = {"best": 0.0, "beat": []}
	return Run.data["nab_race"]


## Who the runner is up against now: the first rival not yet beaten, or the last of them for good.
static func against(far := false) -> int:
	var beat: Array = save().beat
	for i in RIVALS.size():
		if not beat.has(("long_" if far else "") + str(RIVALS[i][0])):
			return i
	return RIVALS.size() - 1


## The rival's pace on the round being run, in metres a second.
func _pace() -> float:
	return _long_len / float(LONG_TIMES[rival]) if long else float(RIVALS[rival][1])


## The post on the green is pressed: the Long Round begins. (The clock ends it, as it ends the short one.)
func post() -> void:
	if running:
		Run.captions.append("The clock is already running. Clock in at the inn first.")
		return
	long = true
	_line = _long
	_len = _long_len
	_left = range(LONG.size())
	ow.set_meta("laden", true)
	_sack_on()
	for b: MeshInstance3D in _beams:
		b.visible = true
	_begin()
	var best := float(save().get("long_best", 0.0))
	Run.captions.append("The Long Round. A sack of coal on your back and seven marks, in any order you like: the three cairns, the arch, Top Withens, the parsonage lantern in Howarth, the Cow and Calf. Then the clock. %s sets off by the road.%s" % [
		_name(rival), (" Your best: %s." % _time(best)) if best > 0.0 else ""])
	print("NAB long start rival=%s len=%.0f" % [RIVALS[rival][0], _len])


## The Long Round's sack of coal, on the runner's back: a full hessian sack, its neck tied with red cord, a few coals showing.
var _sack: Node3D
func _sack_on() -> void:
	if _sack != null or ow.hero == null:
		return
	_sack = Node3D.new()
	_sack.name = "CoalSack"
	_sack.position = Vector3(0.0, 1.5, 0.5)
	_sack.rotation.x = -0.3
	ow.hero.add_child(_sack)
	if Run.Quality.land() and ResourceLoader.exists("res://land/way_parts.gd"):
		load("res://land/way_parts.gd").hang("sack", _sack)  # the desktop's model
		return
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 0.86
	cap.radial_segments = 10
	cap.rings = 3
	body.mesh = cap
	body.material_override = Paint.std({"albedo_color": Color("#9A7A4E"), "roughness": 0.95}, "nab_sack")
	body.scale = Vector3(1.0, 1.0, 0.8)
	_sack.add_child(body)
	for k in 2:
		var tie := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.24, 0.05, 0.2) if k == 0 else Vector3(0.05, 0.5, 0.05)
		tie.mesh = box
		tie.material_override = Paint.std({"albedo_color": Color("#B3342A"), "roughness": 0.9}, "nab_cord")
		tie.position = Vector3(0.0, 0.42, 0.0) if k == 0 else Vector3(0.17 , 0.05, -0.2)
		_sack.add_child(tie)
	# Two stitched seams round it and the gathered neck above the cord, so it reads as a sack from behind.
	for k in 3:
		var seam := MeshInstance3D.new()
		var band := CylinderMesh.new()
		band.top_radius = 0.305 if k < 2 else 0.1
		band.bottom_radius = 0.305 if k < 2 else 0.16
		band.height = 0.035 if k < 2 else 0.16
		band.radial_segments = 10
		band.rings = 1
		seam.mesh = band
		seam.material_override = Paint.std({"albedo_color": Color("#5E4A30") if k < 2 else Color("#9A7A4E"), "roughness": 0.95}, "nab_seam%d" % int(k == 2))
		seam.position = Vector3(0.0, [-0.14, 0.12, 0.5][k], 0.0)
		seam.scale = Vector3(1.0, 1.0, 0.8)
		_sack.add_child(seam)
	for k in 3:
		var coal := MeshInstance3D.new()
		var lump := BoxMesh.new()
		lump.size = Vector3(0.13, 0.11, 0.12)
		coal.mesh = lump
		coal.material_override = Paint.std({"albedo_color": Color("#1E1C22"), "roughness": 0.8}, "nab_coal")
		coal.position = Vector3(-0.1 + 0.1 * k, 0.6, 0.02 * k)
		coal.rotation = Vector3(0.4 * k, 0.7 * k, 0.3)
		_sack.add_child(coal)


func _begin() -> void:
	running = true
	t = 0.0
	next = 0
	rival = against(long)
	_fig_d = 0.0
	ow.set_meta("racing", true)
	_rival_on()
	Sfx.ui("spell_ward")


## The inn's clock is pressed (overworld_interact.gd): out, or in.
func clock() -> void:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if not running:
		long = false
		_line = _short
		_len = _short_len
		_begin()
		var best := float(save().best)
		Run.captions.append("The clock is running. %s first, then round by the pennants. %s sets off beside you.%s" % [Land.NABS[0][3],
			_name(rival), (" Your best: %s." % _time(best)) if best > 0.0 else ""])
		print("NAB start rival=%s" % RIVALS[rival][0])
	elif (long and _left.is_empty()) or (not long and next >= Land.NAB_ROUND.size()):
		_finish()
	else:
		_stop("You stop the clock. The round does not count.")


func _process(delta: float) -> void:
	if not manual:
		tick(delta)
	if not running:
		_warm()
	_share(delta)


## The rivals' figures are made while the hero is still walking up to the clock, out of sight, so that the one who sets
## off is in her own clothes and not the plain body a figure wears while it is being dressed. Let go again far from Hawton.
var _figs := {}
func _warm() -> void:
	var d := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Land.HAWTON)
	if d > 140.0 and not _figs.is_empty():
		for who: String in _figs:
			(_figs[who] as Node).queue_free()
		_figs.clear()
	elif d < 60.0:
		for far: bool in [false, true]:
			_make(RIVALS[against(far)][0])


func _make(who: String) -> Node3D:
	if not _figs.has(who):
		var fig: Node3D = FighterVisual.add_foe(self, "npc_" + who, ow.places.Look.npc(ow.places.NPC_LOOKS.get(who, ow.places.NPC_LOOKS.values()[0]), who))
		fig.position = Vector3(Land.NAB_CLOCK.x, Land.walk_height(Land.NAB_CLOCK.x, Land.NAB_CLOCK.y) - 30.0, Land.NAB_CLOCK.y)  # under the green until wanted
		_figs[who] = fig
	return _figs[who]


## One step of the clock. The test robot, which walks faster than the frames come, calls it itself (`manual`).
func tick(delta: float) -> void:
	if not running:
		return
	t += delta
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if t > (LONG_GIVE_UP if long else GIVE_UP) or (not long and here.distance_to(Land.HAWTON) > FAR):
		_stop("The clock at the inn has stopped waiting. The round does not count.")
		return
	_rival_run(delta)
	_read_out()
	if long:
		_long_tick(here)
		return
	if next < Land.NAB_ROUND.size():
		var to: Vector2 = Land.NAB_ROUND[next]
		_beacon.visible = true
		_beacon.position = Vector3(to.x, Land.height(to.x, to.y) + 9.0, to.y)
		if here.distance_to(to) < NEAR:
			next += 1
			Sfx.ui("spell_ward")
			var ahead := (_fig_d - _along(next)) / float(RIVALS[rival][1])  # seconds the rival has in hand at this mark
			Run.captions.append("%s at %s. %s is %s. %s" % [_mark(next - 1), _time(t), _name(rival),
				("%.0f s ahead" % ahead) if ahead > 0.5 else (("%.0f s behind" % -ahead) if ahead < -0.5 else "level with you"),
				("Next: %s." % _mark(next)) if next < Land.NAB_ROUND.size() else "Now back to the clock."])
			print("NAB mark %d t=%.1f ahead=%.1f" % [next, t, ahead])
	else:
		var home: Vector2 = Land.NAB_CLOCK
		_beacon.position = Vector3(home.x, Land.height(home.x, home.y) + 9.0, home.y)
		if here.distance_to(home) < 4.2:
			_finish()


## What the land's screen shows over the quest lines while the clock runs (world_hud_explore.gd reads the overworld's
## "race_lines"): the clock and how soon the rival is home, then the next mark, or on the Long Round the marks left.
func _read_out() -> void:
	var home_in := maxf(0.0, (_len - _fig_d) / _pace())
	var first := "%s   %s is home in %s" % [_time(t), _name(rival), _time(home_in)] if home_in > 0.0 else "%s   %s is home" % [_time(t), _name(rival)]
	var then := ""
	if long:
		var names: Array = []
		for i: int in _left:
			names.append(["Whern", "Pen", "Ingle", "Arches", "Withens", "Lantern", "Cow & Calf"][i])
		then = ("%d left: %s" % [names.size(), ", ".join(names)]) if not names.is_empty() else "All seven. Back to the clock"
	else:
		then = ("Next: %s" % _mark(next)) if next < Land.NAB_ROUND.size() else "Back to the clock"
	ow.set_meta("race_lines", [first, then])
	# The same for the maps (world_hud_mini.gd, world_hud_map.gd): where the marks still to take are.
	var marks: Array = []
	if long:
		for i: int in _left:
			marks.append(LONG[i][0])
	elif next < Land.NAB_ROUND.size():
		marks.append(Land.NAB_ROUND[next])
	if marks.is_empty():
		marks.append(Land.NAB_CLOCK)
	ow.set_meta("race_marks", marks)


## The Long Round's step: any mark not yet taken counts when the runner comes by it.
func _long_tick(here: Vector2) -> void:
	_beacon.visible = _left.is_empty()
	if _left.is_empty():
		var home: Vector2 = Land.NAB_CLOCK
		_beacon.position = Vector3(home.x, Land.height(home.x, home.y) + 9.0, home.y)
		if here.distance_to(home) < 4.2:
			_finish()
		return
	for i: int in _left:
		if here.distance_to(LONG[i][0]) < NEAR:
			_left.erase(i)
			(_beams[i] as MeshInstance3D).visible = false
			next += 1
			Sfx.ui("spell_ward")
			# The rival against the clock: where it would be with as many marks behind it, by its share of the line.
			var ahead := t - float(LONG_TIMES[rival]) * float(next) / float(LONG.size() + 1)
			Run.captions.append("%s at %s. %s %s" % [str(LONG[i][1]).capitalize(), _time(t),
				("You are %.0f s up on %s's pace." % [-ahead, _name(rival)]) if ahead < -0.5 else (("You are %.0f s down on %s's pace." % [ahead, _name(rival)]) if ahead > 0.5 else "Level pace."),
				("%d to go." % _left.size()) if not _left.is_empty() else "That is all seven. Now back to the clock."])
			print("NAB long mark %d left=%d t=%.1f" % [i, _left.size(), t])
			return


func _finish() -> void:
	var s := save()
	var theirs := _len / _pace()
	var won := t < theirs
	var key := "long_best" if long else "best"
	var best := float(s.get(key, 0.0))
	if best <= 0.0 or t < best:
		s[key] = t
	if int(s.get("wk", 0)) != week():
		s["wk"] = week()
		s["wk_a"] = 0.0
		s["wk_b"] = 0.0
	var wkey := "wk_b" if long else "wk_a"
	if float(s[wkey]) <= 0.0 or t < float(s[wkey]):
		s[wkey] = t
	Run.train("agility", (LONG_XP if long else XP) * (2 if won else 1))
	var who: String = ("long_" if long else "") + str(RIVALS[rival][0])
	if won and not (s.beat as Array).has(who):
		(s.beat as Array).append(who)
	Run.captions.append("Clocked in at %s%s. %s" % [_time(t), " (your best)" if float(s[key]) == t else "",
		("You beat %s by %.0f s." % [_name(rival), theirs - t]) if won else ("%s was in %.0f s before you." % [_name(rival), t - theirs])])
	print("NAB finish t=%.1f rival=%s theirs=%.1f won=%s best=%.1f" % [t, who, theirs, won, float(s[key])])
	_end()
	_shared = -1.0
	_chalk()
	Run.save()
	if won:
		Quests.step_event("race", who)


func _stop(why: String) -> void:
	Run.captions.append(why)
	print("NAB stop t=%.1f next=%d" % [t, next])
	_end()


func _end() -> void:
	running = false
	_beacon.visible = false
	for b: MeshInstance3D in _beams:
		b.visible = false
	ow.set_meta("racing", false)
	ow.set_meta("race_lines", [])
	ow.set_meta("race_marks", [])
	ow.set_meta("laden", false)
	if _sack != null:
		_sack.queue_free()
		_sack = null
	if _fig != null:
		_fig.position.y -= 30.0
		(_fig as FighterVisual).set_walk(0.0)
		_fig = null


## How far along the line the mark `n` is (0 = the start, NAB_ROUND.size() + 1 = home).
func _along(n: int) -> float:
	var d := 0.0
	for i in mini(n, _line.size() - 1):
		d += (_line[i] as Vector2).distance_to(_line[i + 1])
	return d


func _mark(i: int) -> String:
	return ["Whern Nab", "Pen Nab", "Batty Arches", "Ingle Nab", "the clock"][mini(i, 4)]


func _name(i: int) -> String:
	return str(Quests.NPCS.get(RIVALS[i][0], str(RIVALS[i][0]).capitalize()))


static func _time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]


func _rival_on() -> void:
	var who: String = RIVALS[rival][0]
	_fig = _make(who)
	var a: Vector2 = _line[0] + Vector2(0.0, 1.6)
	_fig.position = Vector3(a.x, Land.walk_height(a.x, a.y), a.y)


func _rival_run(delta: float) -> void:
	if _fig == null:
		return
	_fig_d = minf(_fig_d + _pace() * delta, _len)
	var d := _fig_d
	var p: Vector2 = _line[0]
	var way := Vector2.RIGHT
	for i in _line.size() - 1:
		var seg := (_line[i] as Vector2).distance_to(_line[i + 1])
		if d <= seg or i == _line.size() - 2:
			p = (_line[i] as Vector2).lerp(_line[i + 1], clampf(d / seg, 0.0, 1.0))
			way = ((_line[i + 1] as Vector2) - (_line[i] as Vector2)).normalized()
			break
		d -= seg
	p += Vector2(-way.y, way.x) * 1.6
	_fig.position = Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	_fig.rotation.y = lerp_angle(_fig.rotation.y, atan2(-way.x, -way.y), clampf(delta * 8.0, 0.0, 1.0))
	(_fig as FighterVisual).set_walk(1.0 if _fig_d < _len else 0.0)


# ---------------------------------------------------------------- the times board

## The times board on Hawton's green: both rounds, fastest first, chalked on paper. On it are the inn's three runners, the
## hero, and every other player whose times the relays have kept (online.gd `times`: each player leaves their best with the
## relays, which hand them to whoever comes later) or that this save has heard before (`heard` in the save's `nab_race`,
## so the board is not empty offline). Nothing checks a stranger's time but FLOOR: it is a village board, not a record book.
const BOARD := Vector2(531.5, 300.6)
const ROWS := 6
const FLOOR := [22.0, 70.0]   # no round is run faster than this: a time under it is not chalked up
const HEARD := 30             # other players' times kept in the save
const SHARE_EVERY := 120.0
const PITCH := 0.27           # a row of the board, in metres

const FOOT := ["All time.  The oldest line in Tick's book is a child's, home over the three nabs.",
	"This week.  The slate is wiped every Monday."]

var _cols: Array = []         # per round: [names, times, the hero's red bar]
var weekly := false           # which page the board shows: E turns it
var _foot: Label3D
var _shared := -1.0
var _rev := -1


func _board_up() -> void:
	var at := Vector3(BOARD.x, Land.walk_height(BOARD.x, BOARD.y), BOARD.y)
	var ink := Kit.mat("nab_board_ink", Color("#2A2622"))
	var paper := Kit.mat("nab_board_paper", Color("#D6CAAC"))
	var red := Kit.mat("nab_board_red", Color("#C23A2A"))
	for b: Array in [[Vector3(-2.85, 1.6, 0), Vector3(0.16, 3.2, 0.16), ink], [Vector3(2.85, 1.6, 0), Vector3(0.16, 3.2, 0.16), ink],
			[Vector3(0, 1.9, 0), Vector3(5.7, 2.5, 0.08), ink], [Vector3(0, 1.9, 0.05), Vector3(5.5, 2.3, 0.02), paper],
			[Vector3(0, 3.3, 0.1), Vector3(6.2, 0.12, 0.7), red], [Vector3(0, 2.08, 0.062), Vector3(0.03, 1.84, 0.01), ink], [Vector3(0, 1.1, 0.062), Vector3(5.2, 0.02, 0.01), ink]]:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = b[1]
		m.mesh = box
		m.material_override = b[2]
		m.position = at + (b[0] as Vector3)
		add_child(m)
	for k in 2:
		var x := -1.38 + 2.76 * k
		_text(at + Vector3(x, 2.98, 0.07), ["THE ROUND", "THE LONG ROUND"][k], 0, Color("#C23A2A"), 44)
		var bar := MeshInstance3D.new()
		var strip := BoxMesh.new()
		strip.size = Vector3(2.6, PITCH * 0.86, 0.01)
		bar.mesh = strip
		bar.material_override = red
		bar.visible = false
		add_child(bar)
		_cols.append([_text(at + Vector3(x - 1.22, 2.66, 0.075), "", -1, Color("#2A2622"), 36),
			_text(at + Vector3(x + 1.22, 2.66, 0.075), "", 1, Color("#2A2622"), 36), bar, at + Vector3(x, 2.66 - PITCH * 0.5, 0.066)])
	_foot = _text(at + Vector3(0.0, 1.05, 0.07), "", 0, Color("#2A2622"), 24)
	_chalk()


## The week a time counts for: weeks turn at midnight on Monday (UTC).
static func week() -> int:
	return int((Time.get_unix_time_from_system() - 345600.0) / 604800.0)


func _text(at: Vector3, words: String, side: int, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	l.font_size = size
	l.pixel_size = 0.0058
	l.outline_size = 0
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][side + 1]
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.line_spacing = PITCH / l.pixel_size - l.font.get_height(size)
	l.position = at
	add_child(l)
	return l


## A round's list, fastest first: rows of [name, seconds, whose] where whose is "me", "inn" or a player's id.
func table(far: bool, this_week := false) -> Array:
	var rows: Array = []
	for i in RIVALS.size():
		rows.append([_name(i), LONG_TIMES[i] if far else _short_len / float(RIVALS[i][1]), "inn"])
	var s := save()
	var mine := float(s.get("long_best" if far else "best", 0.0))
	if this_week:
		mine = float(s.get("wk_b" if far else "wk_a", 0.0)) if int(s.get("wk", 0)) == week() else 0.0
	if mine > 0.0:
		rows.append([Online.my_name if Online.my_name != "" else "You", mine, "me"])
	var others: Dictionary = s.get("heard", {})
	for id: String in others:
		var h: Array = others[id]
		var t2 := float(h[2 if far else 1])
		if this_week:
			t2 = float(h[5 if far else 4]) if h.size() > 5 and int(h[3]) == week() else 0.0
		if id != Online.my_id and t2 >= FLOOR[int(far)]:
			rows.append([str(h[0]), t2, id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	return rows


## Takes in what the relays have told since the last look, then writes both lists on the board.
func _chalk() -> void:
	_rev = Online.times_rev
	var s := save()
	if not (s.get("heard") is Dictionary):
		s["heard"] = {}
	var heard: Dictionary = s.heard
	for id: String in Online.times:
		var d: Dictionary = Online.times[id]
		var a := float(d.a) if float(d.a) >= FLOOR[0] and float(d.a) < GIVE_UP else 0.0
		var b := float(d.b) if float(d.b) >= FLOOR[1] and float(d.b) < LONG_GIVE_UP else 0.0
		if id != Online.my_id and (a > 0.0 or b > 0.0) and str(d.n).strip_edges() != "":
			var wa := float(d.get("wa", 0.0))
			var wb := float(d.get("wb", 0.0))
			heard[id] = [str(d.n).strip_edges().left(16), a, b, int(d.get("w", 0)), wa if wa >= a and a > 0.0 else 0.0, wb if wb >= b and b > 0.0 else 0.0]
	while heard.size() > HEARD:
		var worst := ""
		for id: String in heard:
			if worst == "" or _rank(heard[id]) > _rank(heard[worst]):
				worst = id
		heard.erase(worst)
	for k in _cols.size():
		var rows := table(k == 1, weekly)
		var names := ""
		var times2 := ""
		var bar: MeshInstance3D = _cols[k][2]
		bar.visible = false
		var shown := 0
		for i in rows.size():
			var me: bool = rows[i][2] == "me"
			if shown >= ROWS or (shown == ROWS - 1 and not me and _mine_after(rows, i)):
				continue
			names += "%d  %s\n" % [i + 1, str(rows[i][0]).left(13)]
			times2 += _time(rows[i][1]) + "\n"
			if me:
				bar.visible = true
				bar.position = (_cols[k][3] as Vector3) - Vector3(0.0, PITCH * shown, 0.0)
			shown += 1
		(_cols[k][0] as Label3D).text = names
		(_cols[k][1] as Label3D).text = times2
	_foot.text = FOOT[int(weekly)]


static func _rank(h: Array) -> float:
	return (float(h[1]) if float(h[1]) > 0.0 else 999.0) + (float(h[2]) if float(h[2]) > 0.0 else 999.0)


func _mine_after(rows: Array, i: int) -> bool:
	for j in range(i + 1, rows.size()):
		if rows[j][2] == "me":
			return true
	return false


## E at the board turns it to its other page (all time, this week) and says where the hero stands on that page.
func board() -> void:
	weekly = not weekly
	_chalk()
	var say: Array = []
	for far: bool in [false, true]:
		var rows := table(far, weekly)
		var at := 0
		for i in rows.size():
			if rows[i][2] == "me":
				at = i + 1
		say.append("%s: %s" % ["The Long Round" if far else "The Round", ("you stand %d of %d" % [at, rows.size()]) if at > 0 else "no time of yours yet"])
	var n := (save().get("heard", {}) as Dictionary).size()
	Run.captions.append("%s %s. %s" % ["This week." if weekly else "All time.", ". ".join(say), ("%d other runner%s chalked up." % [n, "" if n == 1 else "s"]) if n > 0 else
		("No other runner's time has reached Hawton yet." if Online.connected else "Other runners' times come in when you are online.")])


## Leaves the hero's bests with the relays, again every so often (a relay may join late or forget), and re-chalks the
## board when the relays have told something new.
func _share(delta: float) -> void:
	if _rev != Online.times_rev and not running:
		_chalk()
	_shared -= delta
	if _shared > 0.0:
		return
	_shared = 5.0
	var s := save()
	if float(s.get("best", 0.0)) <= 0.0 and float(s.get("long_best", 0.0)) <= 0.0:
		return
	if Online.post_times({"a": snappedf(float(s.get("best", 0.0)), 0.1), "b": snappedf(float(s.get("long_best", 0.0)), 0.1),
			"w": int(s.get("wk", 0)), "wa": snappedf(float(s.get("wk_a", 0.0)), 0.1), "wb": snappedf(float(s.get("wk_b", 0.0)), 0.1)}):
		_shared = SHARE_EVERY
