extends RefCounted
## The surge by weapon family (docs/WEAPON_FAMILIES.md, "Surge arts"): one key and one meter, seven blows. Made by
## duel.gd when it is first wanted, never against a player. The strike is scored at the press, as
## a cut is, and seen when the blade is there (duel_fx.gd `at_contact`).

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
## The surge of old, shared out by ART: so much flat, and so many cuts' worth.
const DAMAGE := [22.0, 2.0]
## The surge, by family (here and not in combat_tune.gd, which is pinned). dmg: times DAMAGE; open: times the
## foe's break_time; posture: times Tune.B1.gain_surge; most: the most of a
## full bar that fills, the blade's own guard breaking counted. cuts: in so many cuts, each one of the chain; own: so many
## cuts after it keep the family's rule (REACH, REAP); sure: seconds, the foe's openings not counted, in which the next parry
## is perfect; dodges: all back; heal, steady: shares of health and of the hero's posture bar. The rest is the picture.
const ART := {
	"longsword": {name = "STEADY HAND", dmg = 0.9, open = 1.0, posture = 1.0, sure = 6.0, says = "NEXT PARRY IS PERFECT",
		sound = ["finish", 1.2], shove = 1.0, arcs = [Vector2(1, 0.8)], wave = 2.2, tip = "the next parry you make counts as perfect."},
	"twin": {name = "MAGPIES", dmg = 0.9, cuts = 4, open = 0.8, posture = 1.0,
		sound = ["clang", 1.4], shove = 1.0, arcs = [Vector2(1, -0.4), Vector2(-1, -0.4)], wave = 1.6, tip = "four quick cuts, and the chain goes on from there. A short opening."},
	"greatsword": {name = "BARN DOOR", dmg = 1.3, open = 0.7, posture = 1.35, most = 0.85,
		sound = ["slam", 0.9], shove = 2.4, arcs = [Vector2(0.1, 1)], wave = 3.4, tip = "one blow that all but breaks their posture. A short opening."},
	"polearm": {name = "STAND BACK", dmg = 0.8, open = 1.0, posture = 1.0, own = 3, dodges = true,
		sound = ["land_heavy", 1.0], shove = 2.4, arcs = [Vector2(0.1, -1)], wave = 2.6, tip = "shoves them off, your dodges come back, and the next 3 cuts REACH."},
	"chain": {name = "PARCEL KNOT", dmg = 0.45, open = 1.6, posture = 0.7, lash = true, says = "BOUND",
		sound = ["clang", 0.6], shove = 0.6, arcs = [Vector2(1, 0)], wave = 1.6, tip = "little harm, but they stay tied open more than half as long again."},
	"staff": {name = "KETTLE'S ON", dmg = 0.7, open = 1.0, posture = 0.5, heal = 0.05, steady = 0.3,
		sound = ["bell", 1.0], shove = 1.0, arcs = [Vector2(1, -0.4)], wave = 2.0, tip = "a smaller knock that heals you a little and steadies your guard."},
	"scythe": {name = "HAYMAKING", dmg = 0.65, open = 1.0, posture = 1.0, own = 99,
		sound = ["whoosh", 0.7], shove = 1.0, arcs = [Vector2(1, 0.05), Vector2(-1, 0.05)], wave = 3.0, tip = "every cut of that opening REAPS."},
}
const COLOR := Color(1.0, 0.6, 0.2)

## The duel. Its class is not named: the MOVES page reads ART on the land (`tip`), and must not load the fight for it.
var d: Node3D
var row: Dictionary
## Cuts of the strike still to come: the twin blades' flurry, one each time the hero is ready again (`next`).
var _left := 0
## Cuts to come that the family's own rule marks (REACH, REAP), in this opening only.
var _own := 0
## Seconds in which the next parry is a perfect one. They wait while the foe is open.
var sure := 0.0


func _init(duel: Node3D) -> void:
	d = duel
	row = ART.get(d.family, ART.longsword)


## What the surge does with this family in hand, for the pause and MOVES pages.
static func tip(family: String) -> String:
	return "SURGE, %s: %s" % [ART[family].name, ART[family].tip] if ART.has(family) else ""


func begin() -> void:
	var swing := float(d._wf().finish)
	d.hud.banner(row.name, COLOR, 1.0)
	d.blocking = false
	_left = int(row.get("cuts", 1))
	_own = int(row.get("own", 0))
	sure = float(row.get("sure", 0.0))
	var length: float = d.def.break_time * float(row.open) + swing
	if d.e_state == d.EState.OPEN and d.open_reason != "lock":
		length = maxf(length, d.e_timer)
	d.fx.land_in = swing if d.fx.timed() and _left == 1 else 0.0
	d.ai._open(length, "broken")
	if row.has("dodges"):
		d.dodge_charges = float(d.dodge_max)
	var was: float = d.p_hp
	if row.has("heal"):
		d.p_hp = minf(d.p_hp + d.player_max_hp * float(row.heal), d.player_max_hp)
		d.shield = minf(d.shield + d.shield_max * float(row.steady), d.shield_max)
		d.player.flash(Color(0.3, 1.0, 0.5))
		if d.p_hp - was >= 1.0:
			d.hud.float_text("+%d" % roundi(d.p_hp - was), _hero(), Color(0.5, 1.0, 0.6))
	_log("begin healed=%.1f" % (d.p_hp - was))
	_strike()


## The hero is ready again (duel.gd `_player_ready`): true when the flurry goes on. A blow taken, a dodge asked for or
## another foe ends it.
func next() -> bool:
	if _left > 0 and (d.p_state != d.PState.SWING or d.e_state != d.EState.OPEN or d._buf.kind == "dodge"):
		_left = 0
	if _left <= 0:
		return false
	_strike()
	return true


func tick(delta: float) -> void:
	if d.e_state != d.EState.OPEN:
		_own = 0
		sure = maxf(Tick.q(sure - delta), 0.0)


## This cut keeps the family's own rule whatever its place in the chain.
func own() -> bool:
	_own -= 1
	if _own >= 0:
		_log("own")
	return _own >= 0


## A parry was made: true when it is a perfect one by the longsword's art, which is spent on it.
func parry() -> bool:
	var was := sure > 0.0
	sure = 0.0
	if was:
		_log("sure")
	return was


## For the test robots: what was just done, and how the fight stands after it.
func _log(what: String) -> void:
	if d._bot != "":
		print("SURGE %s %s foe=%.1f open=%.2f posture=%.0f dodges=%.1f hp=%.1f chain=%d" % [d.family, what, d.e_hp, d.e_timer, d.e_posture, d.dodge_charges, d.p_hp, d.hit_combo])


func _hero() -> Vector3:
	return d.player.get_clash_point() + Vector3(0, 0.7, 0)


func _strike() -> void:
	_left -= 1
	var last := _left <= 0
	var side := 1 if _left % 2 == 0 else -1
	var swing := float(d._wf().finish if last else d._wf().swing)
	d.p_state = d.PState.SWING
	d.p_timer = swing + 0.06 if last else 0.1
	if last and not row.has("lash"):
		d.player.play(&"finisher", 1, swing)
	else:
		d.player.play(&"slash", side, swing)
	if d.fx.timed():
		d.fx.land_in = swing
		d.player.call(&"step_to_cut", d.enemy.global_position, swing, d.family)
		d.sfx.swing(-6.0 if last else -12.0)
		if row.has("lash") and d.player.has_method(&"chain_lash"):
			d.player.call(&"chain_lash", d.enemy.get_clash_point(), swing)
	var dmg: float = (DAMAGE[0] + d.slash_damage * DAMAGE[1]) * float(row.dmg) / float(row.get("cuts", 1))
	d.fx.at_contact(_land.bind(dmg, last, Vector2(side, -0.4)))
	if not last:
		d.hit_combo += 1  # each is a cut of the chain
	d._damage_enemy(dmg)
	if last:
		d.posture.e_gain(minf(float(Tune.B1.gain_surge) * float(row.posture), float(row.get("most", 9.0)) * d.def.break_max / d.break_mult))
	d.fx.land_in = 0.0
	_log("last" if last else "cut")


## What is seen and heard as the blade arrives.
func _land(dmg: float, last: bool, v: Vector2) -> void:
	var at: Vector3 = d.enemy.get_clash_point()
	d.hud.float_text(str(roundi(dmg)), at + Vector3(v.x * 0.3, 0.3, 0), COLOR, last)
	d.enemy.flash(COLOR)
	if not last:
		d.fx.cut_landed(v, "L" if v.x < 0.0 else "R", false)
		return
	if row.has("says"):
		d.hud.float_text(row.says, _hero() if sure > 0.0 else at + Vector3(0, 0.75, 0), Color(1.0, 0.95, 0.75))
	d.sfx.play("break", 2.0, 0.0)
	d.sfx.play(row.sound[0], 0.0, 0.0, row.sound[1])
	d._shake = 1.2 * float(d._wf().shake)
	d.fx._punch(47.0)
	d.fx._burst(at, 28)
	d.fx._recoil("U", float(row.shove))
	if d.fx.cel:
		for s: Vector2 in row.arcs:
			d.fx.Fx.slash(d, at, s, true)
		d.fx.Fx.shockwave(d, d.fx.cel_feet(d.enemy), float(row.wave))
		if float(row.shove) > 2.0:
			d.fx.Fx.land_dust(d, d.fx.cel_feet(d.enemy), 1.0)
	d.fx._hitstop(float(Tune.B1.ender_freeze) * float(d._wf().freeze))
	d.fx._slow(0.3, 0.35)
	d.fx._buzz(80)
