extends Node
## Room laws: a hall's room changes a duel's rules (docs/DUNGEONS.md, "Room laws"). duel.gd loads this only when its host
## set `laws`; the duel asks it through three calls, and a law answers the ones it cares about:
##
##   stops(what)      true: the hero may not. Asked for "dodge" (duel.gd input_dodge) and "flask" (input_potion).
##   value(what, v)   a number, changed or not: "cut" (a swipe's damage to an open foe, after element and combos), "hurt"
##                    (a blow's damage to the hero, before armour), "gold" (the bonus garlic of a kill).
##   event(what)      something happened. "begin", "windup" (the foe starts a blow: d.cur_attack, its tell just set),
##                    "foe_break" and "hero_break" (a posture bar is full). True from a break event: the law took it over.
##   tick(delta)      every step of the fight, in game time.
##
## To add a law: a row in LAWS, and its case in the calls it needs. Its numbers come from the room's data ({"law": "wind",
## "rate": 3}), read with num(law, key, default). A law reports to its hall with tell_host(name, args): the hall's bus
## carries it as the event "duel_<name>".

const Tune := preload("res://scripts/combat_tune.gd")

## law: [its name on screen, what it says as the fight begins]
const LAWS := {
	"no_dodge": ["NARROW", "Narrow: there is no room to dodge. Parry, or block a thrust."],
	"oath": ["OATH", "Oath: no flask may be drunk here. The spoils are better for it."],
	"beam": ["ON THE BEAM", "A broken guard is a fall, for either of you."],
}

var d: Duel
var _said := {}


func _init(owner_duel: Duel) -> void:
	d = owner_duel


func has(law: String) -> bool:
	return d.laws.has(law)


func num(law: String, key: String, fallback: float) -> float:
	return float((d.laws.get(law, {}) as Dictionary).get(key, fallback))


func tell_host(event_name: String, args := {}) -> void:
	if d.host != null and d.host.has_method("duel_event"):
		d.host.duel_event(event_name, args)


func stops(what: String) -> bool:
	match what:
		"dodge":
			if has("no_dodge") or has("beam"):
				_no("NO ROOM")
				return true
		"flask":
			if has("oath"):
				_no("SWORN")
				return true
	return false


func value(what: String, v: float) -> float:
	match what:
		"gold":
			if has("oath"):
				# On top of the kill's own garlic: a share of what a foe of this level pays.
				return v + num("oath", "gold", 0.5) * (6.0 + d.foe_level() * 3.3)
	return v


func event(what: String) -> bool:
	match what:
		"begin":
			_begin()
		"foe_break":
			if has("beam"):
				_foe_falls()
				return true
		"hero_break":
			if has("beam"):
				# The bar stays full until the duel is gone, so it may ask again: one fall is told.
				if not _said.has("fall"):
					_said.fall = 0
					tell_host("fall", {"who": "hero"})
					d.fall_out.call_deferred()
				return true
	return false


func tick(_delta: float) -> void:
	pass


func _begin() -> void:
	for law in d.laws:
		if LAWS.has(law):
			d.hud.banner(LAWS[law][0], Color(0.72, 0.9, 0.78), 2.0)
			d.hud.caption(LAWS[law][1])
	if has("no_dodge") or has("beam"):
		# No blow that only a dodge answers: a slam is a plain thrust here, and a thrust can always be blocked.
		var defs: Array = [d.def]
		for o in d.others:
			defs.append(o.def)
		for e: EnemyDef in defs:
			for combo: Array in e.combos + e.enraged_combos:
				for a: AttackDef in combo:
					a.slam = false
					if a.dir == AttackDef.Dir.THRUST:
						a.heavy = false


## The foe's guard breaks on a beam: a lesser foe falls and is beaten; an elite or a guardian loses an execution's share
## of its health and climbs back.
func _foe_falls() -> void:
	var share := float(Tune.B1.exec_share.get(d.def.kind, 1.0)) if d.def.kind in ["elite", "guardian"] else 1.0
	var dmg := share * d.def.max_hp
	d.e_posture = 0.0
	d.hud.banner("THROWN FROM THE BEAM", Color(1.0, 0.85, 0.3), 0.9)
	tell_host("fall", {"who": "foe"})
	d.stats.sword_dmg += minf(dmg, d.e_hp)
	d._damage_enemy(dmg, true)
	if d.e_state == Duel.EState.FINISHER:
		d._finish()
	else:
		d.ai._open(float(Tune.B1.exec_after_open), "broken")


## Say once a second at most why the press did nothing.
func _no(word: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_said.get(word, -9999)) > 1000:
		_said[word] = now
		d.hud.float_text(word, d.player.get_clash_point() + Vector3(0, 0.6, 0), Color(0.72, 0.9, 0.78))
