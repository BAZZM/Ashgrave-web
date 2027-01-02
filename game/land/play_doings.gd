extends RefCounted
## Happenings (docs/DOINGS.md): now and then something is going on by the road, with a sign of its own over it that is seen from
## afar. A hero who helps, with hands and feet, changes that place for good: the save's `doings` holds {id: {stage, n, last}},
## and what the place has become stands there from then on, in two stages. Ignored, it ends, leaves a small trace and comes again.
##
## A part of play.gd. This is the clock, the choosing and the save; doing.gd is one place, what happens there and what is left.

const SITES := {
	# where, turned (0: its front to the south), how much ground is cleared
	"cart": [Vector2(216, 57), 180.0, 5.0],
	"boats": [Vector2(69.25, -32), 0.0, 0.0],
	"fire": [Vector2(64, 108), 30.0, 4.0],
	"troupe": [Vector2(309, 97), 90.0, 6.0],
	"toll": [Vector2(-96, 74.4), 180.0, 0.0],
	"fox": [Vector2(272, -150), -90.0, 5.0],
	"parade": [Vector2(-109, 14), 180.0, 4.0],
	"rope": [Vector2(328, 252), 227.0, 8.0],
	"cheese": [Vector2(574, 252), 0.0, 10.0],
}
const SEEN := 150.0      # its sign goes up
const NEAR := 72.0       # the place itself is made
const FAR := 96.0        # and freed
const TOLD := 42.0       # its one line is said
const FIRST := 360.0     # seconds of play before the first
const EVERY := [720.0, 1080.0]
const PATIENCE := 300.0  # seconds it goes on with nobody lifting a finger
const AGAIN := 1800.0    # seconds of the clock on the wall before one that was let go may come again
const DARK := [0.66, 0.96]  # the part of the day in which the night's own may begin

var ow: Overworld
var ents: Array = []
var up := ""             # the one that is going on
var told := false
var wait := FIRST
var age := 0.0
var places := {}         # id: its node (doing.gd), while it is near
var _look := 0.0
var _on := false
var _force := ""


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	_on = (load("res://land/play.gd") as GDScript).live(ow, "doings")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--doing="):  # `--doing=fox` begins it at once, `--doing=fox:2` shows its stage (-1: what is left of one let go)
			var s := a.trim_prefix("--doing=").split(":")
			if s.size() == 1:
				_force = s[0]
			else:
				row(s[0]).merge({"stage": maxi(int(s[1]), 0), "n": 1}, true)


static func book() -> Dictionary:
	if not (Run.data.get("doings") is Dictionary):
		Run.data["doings"] = {}
	return Run.data["doings"]


static func row(id: String) -> Dictionary:
	if not (book().get(id) is Dictionary):
		book()[id] = {"stage": 0, "n": 0, "last": 0}
	return book()[id]


static func stage(id: String) -> int:
	return int((book().get(id, {}) as Dictionary).get("stage", 0))


static func dark(day: float) -> bool:
	return day > DARK[0] and day < DARK[1]


## The grounds stay clear of trees and stones (regions.gd calls this for every chunk).
static func build(_ow: Node3D, job: Dictionary) -> void:
	var box := Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK))
	for s: Array in SITES.values():
		if s[2] > 0.0 and box.grow(float(s[2]) + 6.0).has_point(s[0]):
			(load("res://land/regions.gd") as GDScript).call(&"_clear", job, Vector3(s[0].x, s[0].y, s[2]))


func far(id: String) -> float:
	return Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(SITES[id][0])


func _held(id: String) -> bool:
	return (load("res://land/regions.gd") as GDScript).call(&"_held", ow, Vector3(SITES[id][0].x, SITES[id][0].y, 6.0))


## Whether `id` may begin now.
func ready(id: String) -> bool:
	var r: Dictionary = book().get(id, {})
	if int(r.get("stage", 0)) >= 2 or _held(id) or id == "parade" and not dark(ow.sky._day):
		return false
	return int(r.get("n", 0)) == 0 or Time.get_unix_time_from_system() - float(r.get("last", 0)) > AGAIN


func _quiet() -> bool:
	return Run.data.tutorial_done and (ow.raid == null or not ow.raid.on()) and ow.jam == null and not ow.get_meta("racing", false)


func frame(delta: float) -> void:
	if _on and _quiet():
		wait -= delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_near()
	for n: Node3D in places.values():
		if n.full:
			n.step(delta)
	if up != "" and told:
		age += delta
		if far(up) > FAR or age > PATIENCE:
			over(false)


func _near() -> void:
	if _force != "":
		begin(_force)
		_force = ""
	elif up == "" and wait <= 0.0 and _on and _quiet():
		var best := INF
		var pick := ""
		for id: String in SITES:
			var cost := far(id) + 200.0 * int(book().get(id, {}).get("stage", 0))  # one not helped yet goes before a nearer one
			if cost < best and far(id) < SEEN and far(id) > 25.0 and ready(id):
				best = cost
				pick = id
		if pick != "":
			begin(pick)
	if up != "" and not told and far(up) > SEEN + 40.0 and _on:
		up = ""  # nobody came by: it waits for the next road
	for id: String in SITES:
		var d := far(id)
		var r: Dictionary = book().get(id, {})
		var what := "on" if id == up else ("" if r.is_empty() or int(r.n) == 0 and int(r.stage) == 0 or _held(id) else str(int(r.stage)))
		var n: Node3D = places.get(id)
		if n != null and (what == "" or n.what != what or d > (FAR if what != "on" else SEEN + 50.0)):
			n.queue_free()
			places.erase(id)
			n = null
		if what == "" or d > (SEEN if what == "on" else NEAR):
			continue
		if n == null:
			n = (load("res://land/doing.gd") as GDScript).new()
			n.setup(self, id, what)
			places[id] = n
		if d < NEAR and not n.full:
			n.fill()
		if what == "on" and not told and d < TOLD:
			told = true
			n.tell()
	ents = []
	for n: Node3D in places.values():
		ents.append_array(n.ents)


func begin(id: String) -> void:
	up = id
	told = false
	age = 0.0


## It is done, or nobody came.
func over(helped: bool) -> void:
	var r := row(up)
	r.n = int(r.n) + 1
	r.last = int(Time.get_unix_time_from_system())
	if helped:
		r.stage = mini(int(r.stage) + 1, 2)
	elif places.has(up):
		places[up].missed()
	Run.save()
	up = ""
	wait = randf_range(EVERY[0], EVERY[1])
	_near()
	if helped:
		for n: Node3D in places.values():
			n.puff()


## The fire bell: the next one begins as soon as there is one. Says where, as well as anybody can.
func ring() -> String:
	var open := SITES.keys().filter(func(id: String) -> bool: return ready(id))
	if up != "":
		open = [up]
	if open.is_empty():
		return ""
	open.sort_custom(func(a: String, b: String) -> bool: return far(a) < far(b))
	wait = 0.0
	var at: Vector2 = SITES[open[0]][0]
	var mini_map := load("res://scripts/world_hud_mini.gd") as GDScript
	if mini_map.get("pin") == Vector2.INF:
		mini_map.set("pin", at)
	return str(Land.BIOMES[Land.biome(at.x, at.y)].name)


func solids_near(x: float, z: float) -> Array:
	var out: Array = []
	for n: Node3D in places.values():
		for s: Array in n.solids:
			if absf(x - s[0]) <= s[9] and absf(z - s[1]) <= s[9]:
				out.append(s)
	return out


func landed(_at: Vector3, _fell: float, _speed: float) -> void:
	for n: Node3D in places.values():
		n.came_down()
