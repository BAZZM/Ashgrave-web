extends RefCounted
## A hall's own weapons and armour (items.json `theme` is the hall's id; docs/GEAR_EFFECTS.md): when a piece is found, and
## the element the hall's foes strike with (dungeons.json `strikes`), which the wards on that gear are for.

const Loot := preload("res://scripts/loot.gd")

## The chance of a piece: from an ordinary foe, an elite, a chest, and a second one with the piece every clear gives.
const CHANCE := {foe = 0.03, elite = 0.25, chest = 0.35, clear = 1.0, second = 0.35}


## Roll for a piece of `hall`'s gear, put it in the bag and say so. The caller saves.
static func find(run: Node3D, hall: String, from: String) -> void:
	var d := Loot.roll_theme(hall, float(CHANCE[from]))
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
