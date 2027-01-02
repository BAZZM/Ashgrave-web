extends RefCounted
## A weapon's procs in a duel: tells the rules (procs.gd) what happened and does the deeds they answer with. Made by duel.gd
## only when the weapon in hand has procs or a whole set or a ring works one (procs.gd WORN), and never against a player. A deed can cause an event of its own (posture that
## breaks a guard), which may set off another proc, but never the event it came from.

const Procs := preload("res://scripts/procs.gd")
const Rules := preload("res://scripts/combat_rules.gd")
const Tune := preload("res://scripts/combat_tune.gd")

var d: Duel
var state: Dictionary
var _deeds: Array = []
var _begun := false
var _low := false
## The foe a storm struck, and until when (the fight's time): "shocked" is known to the procs alone.
var _shocked: Node
var _shock_until := 0.0


func _init(duel: Duel, list: Array) -> void:
	d = duel
	state = Procs.begin(list, Run.proc_kept)
	state.mend = maxf(float(Tune.PROC.mend_rate) - float(d.gear_fx.get("mending", 0.0)), 0.0)


func tick(delta: float) -> void:
	if not _begun:
		_begun = true
		on("start")
	Procs.tick(state, delta)
	var low := _hp() <= float(Tune.PROC.low)
	if low and not _low:
		on("low")
	_low = low


func _hp() -> float:
	return d.p_hp / maxf(d.player_max_hp, 1.0)


func _ctx(tags: Array, n := 0) -> Dictionary:
	for t in [["burn", d.burn > 0.0], ["bleed", d.bleed > 0.0], ["chill", d.chill > 0.0], ["shock", _shocked == d.enemy and state.t < _shock_until],
			["weak", d.element != "" and d.element == d.def.weak], ["resist", d.element != "" and d.element == d.def.resist]]:
		if t[1]:
			tags.append(t[0])
	return {"hp": _hp(), "tags": tags, "n": n, "dice": d.roll.bind(0.0, 1.0)}


func on(event: String, tags := []) -> void:
	if d.p_state != Duel.PState.DEAD:
		_do(event, Procs.fire(state, event, _ctx(tags)), 0.0)


func parried(perfect: bool, shooter: String, heavy: bool) -> void:
	if perfect and d.element == "storm":
		_shock()
	on("parry", ["heavy"] if heavy else [])
	if perfect:
		on("perfect")
	if shooter != "":
		on("deflect")


## A cut about to land: what it is multiplied by. `cut_done` does the rest once it has landed.
func cut(named: String) -> float:
	_deeds = Procs.fire(state, "cut", _ctx(["ender", "riposte"] if named == "RIPOSTE" else (["ender", "combo"] if named != "" else []), d.hit_combo + 1))
	return state.mult


func cut_done(dmg: float) -> void:
	_do("cut", _deeds, dmg)


func bonus(what: String) -> float:
	return Procs.bonus(state, what)


## What is left of a blow once a ring has bought some of it off (WORN `toll`), as far as the purse goes.
func toll(dmg: float) -> float:
	var t: Array = Procs.toll(state, dmg, int(Run.data.gold))
	if int(t[1]) > 0:
		Run.data.gold = int(Run.data.gold) - int(t[1])
		d.hud.float_text("-%d GARLIC" % t[1], d.player.get_clash_point() + Vector3(-0.5, 0.75, 0), Color(Procs.COLS.jade))
	return t[0]


func _shock() -> void:
	_shocked = d.enemy
	_shock_until = state.t + float(Tune.PROC.shock)


func _do(event: String, deeds: Array, dmg: float) -> void:
	if deeds.is_empty():
		return
	(state.within as Array).append(event)
	var me := d.player.get_clash_point()
	var foe_up := d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD]
	var line := 0
	for deed: Array in deeds:
		var v: Variant = deed[1]
		match deed[0]:
			"say":
				d.hud.float_text(String(v).to_upper(), me + Vector3(-0.5, 0.75 + 0.36 * line, 0), Color(deed[2]))
				line += 1
			"heal":
				d.p_hp = minf(d.p_hp + d.player_max_hp * v, d.player_max_hp)
				d.hud.float_text("+%d" % roundi(d.player_max_hp * v), me + Vector3(-0.35, 0.3, 0), Color(Procs.COLS.jade))
			"pay":
				d.p_hp = maxf(d.p_hp - d.player_max_hp * v, minf(d.p_hp, d.player_max_hp * float(Tune.PROC.pay_floor)))
			"guard":
				if not d.posture.p_stunned:
					d.shield = minf(d.shield + d.shield_max * v, d.shield_max)
			"surge":
				d._add_surge(v)
			"dodge":
				d.dodge_charges = minf(d.dodge_charges + v, d.dodge_max)
			"ward":
				d.warded = true
			_:
				if foe_up:
					_to_foe(deed[0], v, dmg)
					foe_up = d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD]
	(state.within as Array).pop_back()


## A deed done to the foe. What it hurts is a side blow, never the last one (Duel._side_hit).
func _to_foe(what: String, v: Variant, dmg: float) -> void:
	match what:
		"posture":
			d.posture.e_gain(v)
		"strike", "shock":
			if what == "shock":
				_shock()
			_strike(d.slash_damage * v * (Rules.element_mult("storm", d.def.weak, d.def.resist) if what == "shock" else 1.0), "storm" if what == "shock" else "bone")
		"burn":
			# On a foe the blade itself has set alight this only lasts longer; else it is the weaker fire of a proc.
			if d.burn <= 0.0:
				d.proc_burn = true
			d.burn = maxf(d.burn, v)
		"chill":
			d.chill = maxf(d.chill, v)
		"clear":
			d.set(v, 0.0)
		"bleed":
			d.bleed += dmg * maxf(minf(v, float(Tune.PROC.most.bleed) - float(d.gear_fx.get("bleed", 0.0))), 0.0)
		"rupture":
			_strike(d.bleed * (1.0 + v), "red")
			d.bleed = 0.0
		"hold":
			if d.e_state == Duel.EState.OPEN and d.open_reason not in ["posture", "lock"]:
				d.e_timer += v


func _strike(dmg: float, col: String) -> void:
	if dmg >= 0.5:
		d.hud.float_text(str(roundi(dmg)), d.enemy.get_clash_point() + Vector3(0.35, 0.55, 0), Color(Procs.COLS[col]))
		d._side_hit(dmg)


## The stacks held now, for the HUD: [name, how many, the most, colour].
func stacks() -> Array:
	return state.list.filter(func(p): return p.stacks > 0).map(func(p): return [Procs.row_of(p.id).name, p.stacks, p.most, Color(Procs.COLS[Procs.row_of(p.id).col])])


## The procs in words, for the pause page: [line, colour].
func lines() -> Array:
	return state.list.map(func(p): return ["%s%s.  %s" % [Procs.row_of(p.id).name.to_upper(), "" if Procs.WORN.has(p.id) else " " + "I".repeat(p.rank), Procs.text(p.id, p.rank)], Color(Procs.COLS[Procs.row_of(p.id).col])])


func report() -> String:
	return "PROCS " + " ".join(state.list.map(func(p): return "%s=%d" % [p.id, p.fires]))
