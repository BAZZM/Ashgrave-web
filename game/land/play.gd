extends RefCounted
## The land's playthings (docs/PLAYTHINGS.md): what rolls when it is kicked, throws the hero up, carries them down a rope or
## sinks under their feet. overworld.gd holds it as `play` (desktop tier: it is in the land's pack) and asks it once a
## frame. Each kind is a script of its own beside this one, a RefCounted made with `new(ow)` that has any of:
##   frame(delta)                       once a frame, while the land is played and no duel is open
##   ents                               Array of what can be used with E (`{"id", "type": "spot", "verb", "pos", "label", "height", "node", "use"}`)
##   solids_near(x, z) -> Array         solids (solids.gd) that move or come and go: they stop the hero and hold them up
##   landed(at, fell, speed)            the hero came down
##   dashed(at, dir)                    a dash began
##   press() -> bool                    the jump button, before the hero's own jump: true if this kind took the press
##   struck(at, dir, power) -> bool     something hit the spot `at` (an arrow, a blast): true if this kind took the blow
## The hero's own side is overworld_hero.gd: launch(vy, spd), take(carrier) and let_go(vy).

const PARTS := ["feel", "loose", "ropes", "drums", "stones", "hours", "weather", "doings", "hidden", "travel", "calls", "birds"]

var ow: Overworld
var ents: Array = []
## name -> the kind's object, for the test robots and for each other.
var parts := {}
var _solid: Array = []
var _n := 0


## Whether a part that moves about by itself is on: always for a player; for the test robots, whose numbers and pictures were taken without it,
## only when asked (`--live=hours,doings` or `--live=all`).
static func live(world: Overworld, name: String) -> bool:
	if world.bots == null:
		return true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--live=") and (a == "--live=all" or name in a.trim_prefix("--live=").split(",")):
			return true
	return false


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	for name: String in PARTS:
		var path := "res://land/play_%s.gd" % name
		if ResourceLoader.exists(path):
			var p: RefCounted = (load(path) as GDScript).new(ow)
			parts[name] = p
			if p.has_method("solids_near"):
				_solid.append(p)
	ow.mover.landed.connect(_landed)
	ow.mover.dashed.connect(_dashed)


func frame(delta: float) -> void:
	delta = minf(delta, 0.1)
	for p: RefCounted in parts.values():
		if p.has_method("frame"):
			p.frame(delta)
	_n += 1
	if _n % 5 == 2:
		_small()
	if _n % 15 == 1:
		var now: Array = []
		for p: RefCounted in parts.values():
			if "ents" in p:
				now.append_array(p.ents)
		if now != ents:
			ents = now
			ow._collect_ents()


## The small things of a new chunk (a seam of ore, a chest, a hen on a roof: nothing as long as LITTLE) are not drawn from further off than
## LITTLE_FAR, where they are a few dots and cost as much as a house does. One chunk at a time.
const LITTLE := 2.9
const LITTLE_FAR := 80.0

func _small() -> void:
	for c: Dictionary in ow._chunks.values():
		var root: Node = c.root
		if root.has_meta("small"):
			continue
		root.set_meta("small", true)
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var box: Vector3 = (m.global_transform * m.get_aabb()).size if m.mesh != null and m.skin == null else Vector3.INF
			if m.visibility_range_end == 0.0 and maxf(box.x, maxf(box.y, box.z)) < LITTLE:
				m.visibility_range_end = LITTLE_FAR
		return


func solids_near(x: float, z: float) -> Array:
	var out: Array = []
	for p: RefCounted in _solid:
		out.append_array(p.solids_near(x, z))
	return out


func press() -> bool:
	for p: RefCounted in parts.values():
		if p.has_method("press") and p.press():
			return true
	return false


func struck(at: Vector3, dir: Vector3, power := 1.0) -> bool:
	for p: RefCounted in parts.values():
		if p.has_method("struck") and p.struck(at, dir, power):
			return true
	return false


func _landed(fell: float, speed: float) -> void:
	for p: RefCounted in parts.values():
		if p.has_method("landed"):
			p.landed(ow.hero_pos, fell, speed)


func _dashed(dir: Vector3) -> void:
	for p: RefCounted in parts.values():
		if p.has_method("dashed"):
			p.dashed(ow.hero_pos, dir)
