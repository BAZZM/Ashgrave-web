extends Node
## Neil the Seal pays what he owes (docs/story/NEIL.md, "Clocking Off"): once his union has won, he slides through a fight
## with a boss on the land that the hero is losing, on his belly, and the boss's guard goes with him. Once a slot of his
## clock (neil.gd SLOT, twenty minutes); in the Night Foreman's own fight always, and by half his health at the latest.
## A child of the duel, added by overworld_duels.gd; it draws him, holds the fight's clock while he passes and breaks the
## foe's guard by the duel's own rule (duel_posture.gd), so the hero still has to use the opening. Never in a two-player
## duel, never against himself, never in the tower or a hall: he does not fit on the stairs.

const SLOT := 1200
## The hero's health, as a share, under which he gets up.
const LOW := 0.4
const FROM := 13.0
const SLIDE := 0.75

var d: Duel
var foe := ""
var seal: FighterVisual
var _done := false


func _init(duel: Duel, key: String) -> void:
	d = duel
	foe = key


func _process(_delta: float) -> void:
	if _done or not d.started or d.result != "" or d.paused:
		return
	if foe == "neil" or not d.pvp.is_empty() or d.group != null:
		_done = true
		return
	var due: bool = d.p_hp > 0.0 and d.p_hp < d.player_max_hp * LOW
	if foe == "foreman":
		due = due or d.e_hp < d.def.max_hp * 0.55
	elif str(Run.data.flags.get("neil_owed", "")) == _slot():
		_done = true
		return
	# Between two blows, so that nothing already on its way is lost or lands behind his back.
	if not due or d.e_state != Duel.EState.IDLE or d.lock >= 0.0 or d.p_state == Duel.PState.DEAD:
		return
	_done = true
	if foe != "foreman":
		Run.data.flags["neil_owed"] = _slot()
	_come()


static func _slot() -> String:
	return str(int(Time.get_unix_time_from_system()) / SLOT)


func _come() -> void:
	var says: Dictionary = Content.dict("neil", "help")
	var kept := Quests.cond("flag:neil_rope=keep")
	var lines: Array = says.foreman if foe == "foreman" else says["rope" if kept else "free"]
	d.hud.caption(lines.pick_random())
	seal = (load("res://scripts/neil_figure.gd") as GDScript).new()
	d.add_child(seal)
	seal.configure({"scale": 1.6})
	# With his rope on he does it asleep, z's and all; without it he is wide awake and enjoying himself.
	seal._pose("slide", 0.0)
	seal._asleep = kept
	# Across the fight from the hero's free side, through the foe, and off the other way.
	var mid := d.enemy.position
	var side := Vector3(1, 0, 0.12).normalized()
	seal.rotation.y = atan2(side.x, side.z)
	seal.position = _on_ground(mid + side * FROM)
	d._hold_until = Time.get_ticks_msec() + 4000
	d.fx._cam_to(d.cam_home() + Vector3(0.5, 0.5, 1.9), mid + Vector3(0.6, 0.9, 0.0), 0.3, 62.0)
	d.sfx.play("leap", -2.0, 0.0, 0.6)
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void: seal.position = _on_ground(mid + side * FROM * (1.0 - u)), 0.0, 1.0, SLIDE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_land)
	tw.tween_method(func(u: float) -> void: seal.position = _on_ground(mid - side * 6.2 * u), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_rest)


## His belly follows the ground, with a hop or two in it.
func _on_ground(p: Vector3) -> Vector3:
	var at := d.global_transform * p
	return Vector3(p.x, d.stage._ground(at) - d.global_position.y + 0.12 * absf(sin(p.x * 1.3)), p.z)


func _land() -> void:
	d.sfx.play("slam", 0.0, 0.0)
	if foe == "foreman":
		d.sfx.play("bell", 2.0, 0.0, 0.8)
	d._shake = 1.6
	d.fx._burst(d.enemy.get_clash_point(), 30)
	d.fx._burst2(d.enemy.get_clash_point(), 30)
	d.fx._buzz(120)
	d.enemy.flash(Color.WHITE)
	d.hud.banner("NEIL.", Color("#EFE7D2"), 1.1)
	d.stats["neil"] = 1
	if d._bot != "":
		print("NEILHELP foe=%s hp=%d/%d foe_hp=%d/%d asleep=%s hat=%s" % [foe, roundi(d.p_hp), roundi(d.player_max_hp), roundi(d.e_hp), roundi(d.def.max_hp), seal._asleep, seal._hat.visible])
	d._hold_until = 0
	d.fx._cam_release()
	d.posture._e_full()


## He stops where he stops, and that is him done.
func _rest() -> void:
	seal._asleep = true
	seal._pose("sleep", 0.5)
