extends SceneTree
class LootTestWorld:
	extends Node3D
	var mover = self
	var hero_pos := Vector3(137,0,-189)
	var throne := true
	func walk_y(_x, _z):
		return 0.0
	func is_free(p):
		return not throne or Vector2(p.x-138, p.z+186).length() >= 2.15

func _initialize():
	call_deferred("test")

func test():
	var world = LootTestWorld.new()
	var loot = load("res://scripts/overworld_loot.gd").new(world)
	var target := Vector3(136.9,0,-182.1)
	var fixed = loot._pickup_spot(target)
	var ok = world.is_free(target) and world.is_free(fixed) and fixed.z < -186
	print("Precentor approach ", target, " => ", fixed)
	world.hero_pos = Vector3(138,0,-181)
	ok = ok and loot._pickup_spot(target) == target
	world.throne = false
	var items = []
	for i in 5:
		items.append({"id":"bone","n":1,"rarity":"common"})
	loot.drop(world.hero_pos, items)
	ok = ok and loot.live.size() == 5
	for i in 5:
		ok = ok and absf(loot.live[i].pos.distance_to(world.hero_pos) - (0.55+0.3*i)) < 0.001
	print("Ground loot checks ",ok)
	world.free()
	quit(0 if ok else 1)
