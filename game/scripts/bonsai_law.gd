extends "res://scripts/boss_acts.gd"
## A spar with the last bonsai (bonsai.gd, docs/BOUTS.md) as a duel's `law`: it feeds the foe one leaf at a time, counts the
## ones that touched nobody, and ends the duel as a "spar", which is neither a win nor a loss. Nobody can fall in it: a blow
## on the hero counts and heals, a cut on the foe only shows. duel.gd `_boss_acts` makes it for an encounter with `spar`.

const Bonsai := preload("res://scripts/bonsai.gd")
const GAP := 0.8

var list: Array = []
var i := -1  # the leaf now asked
var kept := 0
var taught := Bonsai.TAUGHT
var _ways := {}  # leaf -> was it kept, each time it came
var _touched := false
var _blocks := 0  # a guarded blow is not an answer
var _begun := false
var _over := -1.0
var moon: Control


static func for_spar(duel: Duel) -> Node:
	var n: Node = (load("res://scripts/bonsai_law.gd") as GDScript).new()
	n.set(&"d", duel)
	n.set(&"row", {"act": "bonsai", "first": 999999})
	return n


func _ready() -> void:
	super()
	if d._enc.spar == "moon":
		moon = (load("res://scripts/moon_trial.gd") as GDScript).new()
		moon.setup(d)
		for j in moon.ROUNDS:
			list.append(["moon", 1.0])
	elif d._enc.has("order"):  # the whole tree (bonsai_grow.gd): nothing is shown first
		list = d._enc.order
		taught = 0
	else:
		list = Bonsai.spar(str(d._enc.spar))


func event(what: String) -> bool:
	match what:
		"begin":
			d.gap = 0.0
			d.glance = 0.0
			_turn()
		"again":
			i = -1
			kept = 0
			_ways.clear()
			_over = -1.0
			_turn()
		"windup":
			if d.combo_i == 0:
				_begun = true
				_touched = false
				_blocks = int(d.stats.blocks)
		"fell", "foe_down":
			d.e_hp = d.def.max_hp
			return true
		"foe_break":
			d.e_posture = 0.0
			return true
		"hero_break":
			d.shield = d.shield_max
			return true
	return false


func stops(what: String) -> bool:
	return what == "flask"


func value(what: String, v: float) -> float:
	if what == "hurt":
		_touched = true
		return 1.0
	return 0.0 if what == "cut" else v


## The next leaf goes to the foe, or the spar is over.
func _turn() -> void:
	i += 1
	_begun = false
	if i >= list.size():
		_over = 1.0
		d.ai._to_idle(9.0)
		d.enemy.play(&"taunt")
		d.hud.banner("%d OF %d" % [kept, list.size()], GOOD, 1.4)
		return
	if moon != null:
		var attack: AttackDef = moon.exchange(i, _touched, int(d.stats.blocks) > _blocks)
		d.def.combos = [[attack]]
		d.def.enraged_combos = []
		d.combo = []
		said = "%d / %d    %s" % [i + 1, list.size(), moon.hint(attack.heavy)]
		said_at = Time.get_ticks_msec()
		if i > 0:
			d.ai._to_idle(GAP)
		return
	d.def.combos = [Bonsai.combo(list[i][0], float(list[i][1]))]
	d.def.enraged_combos = []
	d.combo = []
	var l := Bonsai.leaf(list[i][0])
	if i < taught:
		said = "Leaf %s, %s: %s" % [l.letter, l.short, l.tell]
	else:
		said = "%d of %d%s" % [i + 1, list.size(), ", quicker" if float(list[i][1]) < 1.0 else ""]
	said_at = Time.get_ticks_msec()
	if i > 0:
		d.ai._to_idle(GAP if i != taught else GAP * 2.0)
	if i == taught:
		d.hud.banner("NOW ANSWER THEM", GOOD, 1.2)


func tick(delta: float) -> void:
	d.e_hp = d.def.max_hp
	d.e_posture = 0.0
	if d.p_state != Duel.PState.DEAD:
		d.p_hp = d.player_max_hp
	if d.result != "" or d.e_state == Duel.EState.INTRO:
		return
	if _over >= 0.0:
		d.e_timer = 9.0
		_over -= delta
		if _over < 0.0:
			_over = -1.0
			i = -99
			d.reward["spar"] = {"code": str(d._enc.spar), "kept": kept, "of": list.size(), "gold": _ways.keys().filter(func(l: String) -> bool: return _ways[l].size() > 2 and not _ways[l].has(false)), "perfect": int(d.stats.perfect)}
			d._end("spar")
		return
	if i < 0:
		return
	if d.e_state == Duel.EState.OPEN:
		d.e_timer = minf(d.e_timer, 0.5)  # no opening to wait out: nothing here can be hurt
	elif d.e_state == Duel.EState.IDLE and _begun:
		_touched = _touched or int(d.stats.blocks) > _blocks
		(_ways.get_or_add(list[i][0], []) as Array).append(not _touched)
		if not _touched:
			kept += 1
			d.hud.float_text("KEPT", d.player.get_clash_point() + Vector3(0, 0.7, 0), GOOD)
		if d._bot != "" or bot != null or d.host != null and d.host.get("bots") != null:
			print("SPAR %d %s kept=%s" % [i + 1, list[i][0], not _touched])
		_turn()
