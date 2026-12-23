extends RefCounted
## `--autoplay=gather --find-bot` (tools/check.js scenario `hall-find`): a new hero hears of the first hall from Old Hobb,
## follows its mark over the land on foot, is refused at the door for
## want of skill, gains the levels it asks for, and goes down. Prints FIND lines; the hall's own `HALL IN` ends it.

const HallGate := preload("res://scripts/dungeon_gate.gd")

var ow: Overworld
var bots
var _step := 0
var _t := 0.0


func _init(owner_bots, world: Overworld) -> void:
	bots = owner_bots
	ow = world


func _fail(why: String) -> void:
	_step = 99
	print("FIND FAILED %s at=(%.1f,%.1f)" % [why, ow.hero_pos.x, ow.hero_pos.z])


func dir(delta: float) -> Vector3:
	_t += delta
	match _step:
		0:
			if _t > 1.5:
				_step = 1
				print("FIND start known=%s mark=%s done=%s" % [HallGate.known("still_water"), Quests.marker("hobb"), Quests.cond("cleared:still_water")])
				_talk()
		2:
			if _t > 240.0:
				_fail("the walk took too long")
			elif ow.near.get("type", "") == "hall":
				_step = 3
				_t = 0.0
			else:
				return _follow(delta)
		3:
			if _t > 1.2:  # the door's label is written twice a second
				_step = 4
				_t = 0.0
				print("FIND refused prompt=%s" % ow.interaction.prompt())
				ow.interact()
		4:
			if _t > 0.5:  # still on the land: the door held
				_step = 5
				var needs: Dictionary = Content.dict("hall_gates", "halls").still_water.needs
				for sk: String in needs:
					Run.data.skills[sk] = Craft.xp_for(int(needs[sk]))
				print("FIND door prompt=%s label=%s step=%s map=%s" % [ow.interaction.prompt(), ow.near.get("label", ""), Quests.step("hall_water").track, HallGate._kept("found").has("still_water")])
				ow.interact()
	return Vector3.ZERO


func _talk() -> void:
	var said: Array = await bots._qb_talk("hobb")
	if not Quests.active("hall_water"):
		_fail("Hobb gave no quest: %s" % [said])
		return
	print("FIND told quest=%s known=%s tracker=%s" % [Quests.step("hall_water").track, HallGate.known("still_water"), Quests.tracker_ids()])
	ow.guide.lead_to("hall_still_water")
	_t = 0.0
	_step = 2


## Along the ember trail, as a player would.
func _follow(delta: float) -> Vector3:
	var pts: PackedVector2Array = ow.guide.map_route()
	if pts.size() < 2:
		return Vector3.ZERO
	var me := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for p in pts:
		if me.distance_to(p) > 3.0 or p == pts[pts.size() - 1]:
			return bots._walk_to(Vector3(p.x, 0, p.y), delta)
	return Vector3.ZERO
