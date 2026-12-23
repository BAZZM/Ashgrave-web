extends RefCounted

## The player's own cannon on the land (raid.gd's `cannon`), kept in the clan's state as `gun`: [x, z] in centimetres. The hero
## takes its rope and it rolls behind them, slowly; let go of, it stands. By a rival's camp it is loaded by holding
## still beside it, and its shot goes to the nearest stretch of the wall (camp_sim.gd).

const Rules := preload("res://scripts/war_rules.gd")
const C := Rules.CAMP

var raid: RefCounted
var node: Node3D
var pulling := false
## Seconds of loading left, or -1.
var left := -1.0
var _hp := 0


func _init(owner_raid: RefCounted) -> void:
	raid = owner_raid


func has() -> bool:
	return raid.ow.clan != null and raid.ow.clan.has() and raid.ow.clan.state().get("gun") is Array


func at() -> Vector2i:
	var g: Array = raid.ow.clan.state().gun
	return Vector2i(int(g[0]), int(g[1]))


func near() -> bool:
	return has() and Vector2(raid._cm(raid.ow.hero_pos) - at()).length() < float(C.gun_reach) and raid.ow.mover.lift() < 1.0


func _aimed() -> bool:
	return raid.on() and raid.away and raid.rules.target(at()) != ""


func prompt() -> String:
	if pulling:
		return "LET GO"
	if left >= 0.0:
		return "LOADING"
	return "" if not near() else "FIRE" if _aimed() else "TAKE ROPE"


func use() -> void:
	if pulling:
		pulling = false
		Run.save()
	elif near() and left < 0.0:
		if _aimed():
			left = float(C.load)
			_hp = int(raid.sim.players[raid.ME].hp)
		else:
			pulling = true


## The second key: by an aimed cannon E fires it, and this takes its rope again.
func rope() -> bool:
	if pulling or left >= 0.0 or not near():
		return false
	pulling = true
	return true


func pace() -> float:
	return float(C.gun_pace) if pulling else 1.0


func frame(delta: float) -> void:
	if not has():
		if node != null:
			node.queue_free()
			node = null
		pulling = false
		return
	if node == null:
		node = raid._gun_node(at())
	var hero: Vector3 = raid.ow.hero_pos
	var there: Vector3 = raid._spot(at())
	if pulling:
		var rope_ := Vector2(there.x - hero.x, there.z - hero.z)
		if raid.on() and raid.sim.players[raid.ME].act != "" or rope_.length() > 8.0:
			pulling = false  # struck, or carried off
		elif rope_.length() > 2.2:
			var to: Vector2 = Vector2(hero.x, hero.z) + rope_.normalized() * 2.2
			raid.ow.clan.state().gun = [roundi(to.x * 100.0), roundi(to.y * 100.0)]
			there = raid._spot(at())
		if rope_.length() > 0.2:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(rope_.x, rope_.y), minf(delta * 5.0, 1.0))
	elif raid.on() and raid.away:
		var k: String = raid.rules.target(at())
		if k != "":
			var aim: Vector3 = raid._spot(raid.rules._mid_of(k)) - there
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-aim.x, -aim.z), minf(delta * 4.0, 1.0))
	node.position = node.position.lerp(there, minf(delta * 12.0, 1.0))
	if left < 0.0:
		return
	if not _aimed() or not near() or raid.sim.players[raid.ME].act != "" or int(raid.sim.players[raid.ME].hp) < _hp:
		left = -1.0
		Run.captions.append("You let go of the cannon. Stay by it, unhurt, while it loads.")
		return
	left -= delta
	if left <= 0.0:
		left = -1.0
		raid.rules.fire(at())
