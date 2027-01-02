extends RefCounted
## Who is on the roads (docs/TRAVEL.md): six people between the lands, each on a stretch of their own and at their own hours, each
## with something small that a hero can help with by walking, looking, carrying or running. Helped once, it is paid once, and they
## know the hero from then on: the save's `travel` holds {id: 1}, and `paid` once all six are.
##
## A part of play.gd: only where `Play.live(ow, "travel")`. This says who and where; traveller.gd is one of them while the hero is near.

const DAY := 480.0       # seconds in a day (overworld.gd)
const SEE := 60.0        # one is made this near
const LOSE := 76.0       # and given back this far
const LIGHT := [0.03, 0.61]  # the hours of everybody but the one who works nights
const DARK := [0.64, 0.97]
## the road they walk, to and fro; metres a second; garlic, skill
const WHO := {
	"stack": [[Vector2(160, 24), Vector2(205, 46), Vector2(244, 54.8)], 1.9, 160, "guard"],
	"slow": [[Vector2(346, 330.6), Vector2(380, 331), Vector2(436, 328.2)], 0.75, 160, "foraging"],
	"lost": [[Vector2(420, 133.5), Vector2(422, 163), Vector2(352, 200.8)], 1.5, 180, "archery"],
	"hat": [[Vector2(326, -36), Vector2(318, -70), Vector2(303, -95)], 1.6, 180, "agility"],
	"post": [[Vector2(437.5, -34), Vector2(440, -60), Vector2(446, -96), Vector2(446, -118)], 4.6, 200, "agility"],
	"night": [[Vector2(-27, 89.6), Vector2(-84, 135.2)], 1.5, 200, "guard"],
}
const ALL := 500

var ow: Overworld
var ents: Array = []
var on := false
var who := ""            # the one the hero is near
var node: Node3D
var _look := 0.0


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	on = (load("res://land/play.gd") as GDScript).call(&"live", ow, "travel")


static func book() -> Dictionary:
	if not (Run.data.get("travel") is Dictionary):
		Run.data["travel"] = {}
	return Run.data["travel"]


static func abroad(id: String, day: float) -> bool:
	var h: Array = DARK if id == "night" else LIGHT
	return day > h[0] and day < h[1]


static func length(id: String) -> float:
	var s := 0.0
	var way: Array = WHO[id][0]
	for i in way.size() - 1:
		s += (way[i] as Vector2).distance_to(way[i + 1])
	return s


## [the place `s` metres along, which way the road goes there].
static func along(id: String, s: float) -> Array:
	var way: Array = WHO[id][0]
	for i in way.size() - 1:
		var a: Vector2 = way[i]
		var b: Vector2 = way[i + 1]
		var k := a.distance_to(b)
		if s <= k or i == way.size() - 2:
			return [a.move_toward(b, s), (b - a) / k]
		s -= k
	return []


## Where the clock has somebody nobody is looking at: [metres along, 1 going or -1 coming back].
static func by_clock(id: String, day: float) -> Array:
	var k := length(id)
	var s := fposmod(day * DAY * float(WHO[id][1]), 2.0 * k)
	return [s, 1.0] if s < k else [2.0 * k - s, -1.0]


func frame(delta: float) -> void:
	if not on:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_near()
	if node != null:
		node.step(delta)


func _near() -> void:
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if node != null:
		var d := hero.distance_to(node.at)
		if d > LOSE or not abroad(who, ow.sky._day) and not node.busy and d > 30.0:
			drop()
		return
	for id: String in WHO:
		if abroad(id, ow.sky._day):
			var c := by_clock(id, ow.sky._day)
			if hero.distance_to(along(id, c[0])[0]) < SEE:
				meet(id, c[0], c[1])
				return


func meet(id: String, s: float, way: float) -> void:
	drop()
	who = id
	node = (load("res://land/traveller.gd") as GDScript).new()
	node.begin(self, id, s, way)
	ents = [node.ent]


func drop() -> void:
	if node != null:
		node.queue_free()
	node = null
	who = ""
	ents = []
