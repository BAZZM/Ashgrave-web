extends RefCounted
## A hall's own weapons and armour (items.json `theme` is the hall's id; docs/GEAR_EFFECTS.md): when a piece is found, and
## the element the hall's foes strike with (dungeons.json `strikes`), which the wards on that gear are for.

const Loot := preload("res://scripts/loot.gd")

## The chance of a piece: from an ordinary foe, an elite, a chest, and a second one with the piece every clear gives.
## A hall with fewer chests or foes than the others names its own in dungeons.json `drops` (any of these keys), so that
## every hall gives four to five pieces a clear (docs/GEAR_EFFECTS.md, "Drops").
const CHANCE := {foe = 0.02, elite = 0.2, chest = 0.2, clear = 1.0, second = 0.35, terms = 1.0}


static func chance(hall_row: Dictionary, from: String) -> float:
	return float((hall_row.get("drops", {}) as Dictionary).get(from, CHANCE[from]))


## Roll for a piece of `hall`'s gear, put it in the bag and say so. The caller saves.
static func find(run: Node3D, hall: String, from: String) -> void:
	var row: Variant = run.get(&"hall")
	# A whetstone, for the edge the smith hones (Tune.HONE; docs/GEAR_EFFECTS.md, "Rank and edge").
	if randf() < float((preload("res://scripts/combat_tune.gd").HONE.stones as Dictionary).get(from, 0.0)):
		Run.add_whetstones(1)
		print("HALL WHETSTONE %s from %s" % [hall, from])
		run.say("You find a whetstone. The smith hones with it.")
	# And perhaps a generated weapon (arms.gd), of the hall's own level.
	if from not in ["second", "terms"]:
		var arm := Loot.find_arms({"foe": "hall_foe", "clear": "boss"}.get(from, from), int((row as Dictionary).get("level", 1)) if row is Dictionary else 1)
		if arm != "":
			print("HALL ARMS %s from %s: %s" % [hall, from, arm])
			run.say(arm)
	var d := Loot.roll_theme(hall, chance(row if row is Dictionary else {}, from))
	if d.is_empty():
		return
	print("HALL GEAR %s %s from %s" % [hall, d.id, from])
	run.say("You find: %s." % Loot.grant(d))


## What a foe of the hall leaves; the boss's share comes with the clear.
static func foe(run: Node3D, hall: String, data: Dictionary) -> void:
	var rank := str(data.get("rank", ""))
	if rank != "guardian":
		find(run, hall, "elite" if rank == "elite" else "foe")


static func cleared(run: Node3D, hall: String) -> void:
	find(run, hall, "clear")
	find(run, hall, "second")
