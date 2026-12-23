extends Node3D
## What every puzzle piece of a hall is (docs/DUNGEONS.md, "Technical contract"): a script
## game/scripts/dungeon_piece_<type>.gd that extends this one and overrides what it needs. dungeon.gd loads it by the
## `type` in dungeons.json, sets the fields below, puts it in the scene at its place, and calls setup().
##
## A piece's own shapes are its children (dg.build has the kit); its input comes through grab(); what it shows on the
## HUD goes through dg.ui. It opens nothing itself: it calls solve(), which turns the fact "piece:<id>" on, and doors
## wait for facts (`opens_on`).

## The hall (dungeon.gd).
var dg
## Its row in dungeons.json (read-only).
var data: Dictionary
var id := ""
var room := ""
## Its entry in the hall's `ents`: `label` is drawn over it, `pos` is where the hero must come to.
var ent := {}
## True: steer() is asked at every step, wherever the hero is.
var steers := false


## Build the piece. The hall is standing (floor, foes and hero are there); other pieces may not be yet.
func setup(_dungeon, _data: Dictionary) -> void:
	pass


## Every step of the hall's clock, `delta` at most 0.05 s. Not while a duel runs or a menu is open.
func tick(_delta: float) -> void:
	pass


## The word on the prompt while the hero is in reach, "" for nothing to do here.
func near_prompt() -> String:
	return ""


## How near the hero must be for the prompt (at most 2.2).
func reach() -> float:
	return 2.0


## E, or a tap on the prompt.
func interact() -> void:
	pass


## Something happened in the hall (dungeon.gd emit_event lists the names).
func on_event(_name: String, _args: Dictionary) -> void:
	pass


## Input after dg.grab(self): a swipe ("L", "R", "U", "D"), a press, or a wish to leave (ESC, a duel starting).
func on_swipe(_letter: String) -> void:
	pass


func on_mash() -> void:
	pass


func on_cancel() -> void:
	dg.release(self)


## With `steers` on: the hero's wish to move (length 0 to 1, world axes) goes through here before the step is made.
func steer(dir: Vector3, _delta: float) -> Vector3:
	return dir


func solved() -> bool:
	return dg.has_fact("piece:" + id)


## Solved, for good (a hall's facts are saved). Says so once.
func solve() -> void:
	if solved():
		return
	dg.set_fact("piece:" + id)
	dg.sfx.play("seal_break", -7.0, 0.03)
	dg.emit_event("piece_solved", {"id": id})
	dg.save()


## The piece's own state beyond solved or not, for the save: anything JSON holds, null for none. Kept by store().
func save_state() -> Variant:
	return null


## The state saved last, after setup(). Numbers come back as floats.
func load_state(_state: Variant) -> void:
	pass


## Write save_state() into the run (call it when the state changes).
func store() -> void:
	dg.run.pieces[id] = save_state()
	dg.save()


## What the robot should do now to solve this (dungeon_bot.gd), {} when it has nothing for a robot to do. One of:
##   {"do": "go", "at": Vector3}         walk there (in this piece's room; add "near": metres to stop short, "nav": true to go by the room's `nav`)
##   {"do": "use"}                       come into reach and interact()
##   {"do": "swipe", "dir": "L"}         one swipe (while the piece holds the input)
##   {"do": "mash"}                      one press
##   {"do": "jump", "dir": Vector3}      jump that way
##   {"do": "stick", "dir": Vector3}     push the stick that way, world axes
##   {"do": "wait"}                      stand still
## A timed swipe, mash or jump adds "in": seconds to its best moment, from the start of the tell on (the robots that play as
## people answer around it); a puzzle's hint may add "wrong": the hint a wrong guess would follow.
func bot_hint() -> Dictionary:
	return {}
