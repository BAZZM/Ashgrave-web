extends Node3D

## The fell race of the Three Nabs (docs/NABS.md): clock out at the inn, go by the cairn on each hill and under the
## middle arch in Land.NAB_ROUND's order, clock back in. A rival sets off with the runner and keeps its own pace round
## the same line: Dot, then Bob, then Joss, each one once the last is beaten. The save's `nab_race` keeps the best
## time and who has been beaten. While the clock runs the land's foes leave the hero be (the overworld's meta
## "racing", read by overworld_interact.gd). A node overworld_nab.gd adds to the land once; in the east's pack.

const Kit := preload("res://scripts/overworld_kit.gd")

## Who runs, in order, and their pace in metres a second along the line (a run is 9.5, a sprint 12.5; the hills, the
## bogs and the turns cost the hero some of that).
const RIVALS := [["dot", 7.0], ["bob", 8.2], ["joss", 9.2]]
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


func _ready() -> void:
	_line = [Land.NAB_CLOCK + Vector2(3.0, 0.0)] + Land.NAB_ROUND + [Land.NAB_CLOCK + Vector2(3.0, 0.0)]
	for i in _line.size() - 1:
		_len += (_line[i] as Vector2).distance_to(_line[i + 1])
	_beacon = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.35, 14.0, 0.35)
	_beacon.mesh = box
	_beacon.material_override = Kit.mat("nab_beacon", Color("#D23A2A"), 0.9, 1.6)
	_beacon.visible = false
	add_child(_beacon)


static func save() -> Dictionary:
	if not (Run.data.get("nab_race") is Dictionary):
		Run.data["nab_race"] = {"best": 0.0, "beat": []}
	return Run.data["nab_race"]


## Who the runner is up against now: the first rival not yet beaten, or the last of them for good.
static func against() -> int:
	var beat: Array = save().beat
	for i in RIVALS.size():
		if not beat.has(RIVALS[i][0]):
			return i
	return RIVALS.size() - 1


## The inn's clock is pressed (overworld_interact.gd): out, or in.
func clock() -> void:
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if not running:
		running = true
		t = 0.0
		next = 0
		rival = against()
		_fig_d = 0.0
		ow.set_meta("racing", true)
		_rival_on()
		Sfx.ui("spell_ward")
		var best := float(save().best)
		Run.captions.append("The clock is running. %s first, then round by the pennants. %s sets off beside you.%s" % [Land.NABS[0][3],
			_name(rival), (" Your best: %s." % _time(best)) if best > 0.0 else ""])
		print("NAB start rival=%s" % RIVALS[rival][0])
	elif next >= Land.NAB_ROUND.size():
		_finish()
	else:
		_stop("You stop the clock. The round does not count.")


func _process(delta: float) -> void:
	if not manual:
		tick(delta)


## One step of the clock. The test robot, which walks faster than the frames come, calls it itself (`manual`).
func tick(delta: float) -> void:
	if not running:
		return
	t += delta
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if t > GIVE_UP or here.distance_to(Land.HAWTON) > FAR:
		_stop("The clock at the inn has stopped waiting. The round does not count.")
		return
	_rival_run(delta)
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
		if here.distance_to(home) < 3.0:
			_finish()


func _finish() -> void:
	var s := save()
	var theirs := _len / float(RIVALS[rival][1])
	var won := t < theirs
	var best := float(s.best)
	if best <= 0.0 or t < best:
		s.best = t
	Run.train("agility", XP * (2 if won else 1))
	var who: String = RIVALS[rival][0]
	if won and not (s.beat as Array).has(who):
		(s.beat as Array).append(who)
	Run.captions.append("Clocked in at %s%s. %s" % [_time(t), " (your best)" if float(s.best) == t else "",
		("You beat %s by %.0f s." % [_name(rival), theirs - t]) if won else ("%s was in %.0f s before you." % [_name(rival), t - theirs])])
	print("NAB finish t=%.1f rival=%s theirs=%.1f won=%s best=%.1f" % [t, who, theirs, won, float(s.best)])
	_end()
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
	ow.set_meta("racing", false)
	if _fig != null:
		_fig.queue_free()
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
	_fig = FighterVisual.add_foe(self, "npc_" + who, ow.places.Look.npc(ow.places.NPC_LOOKS.get(who, ow.places.NPC_LOOKS.values()[0]), who))
	var a: Vector2 = _line[0] + Vector2(0.0, 1.6)
	_fig.position = Vector3(a.x, Land.walk_height(a.x, a.y), a.y)


func _rival_run(delta: float) -> void:
	if _fig == null:
		return
	_fig_d = minf(_fig_d + float(RIVALS[rival][1]) * delta, _len)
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
