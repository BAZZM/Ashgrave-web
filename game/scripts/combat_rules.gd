extends RefCounted
## The combat rules core: what a hit does, for every fight (solo duel, PvP duel, and War when it adopts it).
## Pure functions over numbers, no nodes and no Duel: the duel files ask it, they do not hold a formula of their own.
## Timing is combat_tick.gd's; the numbers are combat_tune.gd's. Used as
## `const Rules := preload("res://scripts/combat_rules.gd")`. Plan: docs/COMBAT_UNIFY.md.
##
## Step 1 (this file) gathers the formulas that were written out in several places, with the same numbers, so that
## tuning changes one line. `fair` is the PvP (and later War) mode of the same rules: weapon family feel is the
## longsword's, and the counters are the plain ones.

const Tune := preload("res://scripts/combat_tune.gd")

## Every counter-blow in the game, as a multiple of the hero's cut. One table, one function (riposte_mult).
## The swipe counter after a perfect parry is Tune.READ.riposte_mult times family and trait (riposte_mult). The rest:
## perk: perk g3 on a perfect parry; duelist: the Duelist set on a perfect dodge; pvp: a parried blow sent back.
const RIPOSTE := {perk = 1.5, duelist = 2.0, pvp = 2.0}

## A weapon's family feel (Tune.WEAPON). Fair fights all take the longsword's.
static func family_feel(family: String, fair := false) -> Dictionary:
	return Tune.WEAPON.get("longsword" if fair else family, Tune.WEAPON.longsword)


## Weak 1.3x, resist 0.75x, else 1. `element` "" is no element.
static func element_mult(element: String, weak: String, resist: String) -> float:
	if element == "":
		return 1.0
	if element == weak:
		return 1.3
	if element == resist:
		return 0.75
	return 1.0


## A cut's growth along an opening: 1 + family chain (times the chain trait) x cuts already landed.
static func chain_mult(family: String, w_trait: String, combo: int, fair := false) -> float:
	var c := float(family_feel(family, fair).chain) * (float(Tune.TRAITS.chain) if w_trait == "chain" else 1.0)
	return 1.0 + c * combo


## The multiple of the cut a counter of `kind` deals (RIPOSTE). The swipe counter scales with family and trait.
static func riposte_mult(kind: String, family := "longsword", w_trait := "", fair := false) -> float:
	if kind == "swipe":
		return float(Tune.READ.riposte_mult) * float(family_feel(family, fair).riposte) * (float(Tune.TRAITS.riposte) if w_trait == "riposte" else 1.0)
	return float(RIPOSTE.get(kind, 1.0))


## A PvP attack's damage: the cut, 2.6x for an overhead, else 2x.
static func pvp_attack(cut: float, overhead: bool) -> float:
	return cut * (2.6 if overhead else 2.0)


## A shot turned back at its archer or caster: perfect sends it back at READ.deflect_mult; else a caster's bolt 1.5x,
## an arrow 0.5x.
static func deflect_mult(perfect: bool, shooter: String) -> float:
	if perfect:
		return float(Tune.READ.deflect_mult)
	return 1.5 if shooter == "cast" else 0.5


## Health back from one source. `on`: "cut" (leech trait, per cut), "parry" (the leech stat: boons, Oath Ring),
## "ender" (perk b3). Numbers unchanged from before the core; the tuning step makes them a share of damage.
static func heal(on: String, w_trait := "", leech_stat := 0.0, perk_b3 := false) -> float:
	match on:
		"cut":
			return float(Tune.TRAITS.leech) if w_trait == "leech" else 0.0
		"parry":
			return leech_stat
		"ender":
			return 5.0 if perk_b3 else 0.0
	return 0.0


## How often a landed blow glances (Tune.ARMOUR): defence / (defence + the foe's accuracy), capped.
static func glance_chance(defence: float, foe_level: float, kind := "") -> float:
	var a: Dictionary = Tune.ARMOUR
	var acc := (float(a.acc_base) + float(a.acc_per_level) * maxf(foe_level, 1.0)) * float((a.kind as Dictionary).get(kind, 1.0))
	if defence <= 0.0:
		return 0.0
	return minf(float(a.glance_cap) * defence / (defence + acc), float(a.glance_cap))


## How many levels a foe is past the hero's, beyond the free ones and up to the most that count (Tune.GAP).
static func gap(foe_level: float, hero_level: float) -> float:
	return clampf(foe_level - hero_level - float(Tune.GAP.free), 0.0, float(Tune.GAP.max))


## What `effect` is worth at `rank` 1 to 3 (Tune.EFFECTS), 0 for none.
static func effect(what: String, rank: int) -> float:
	var row: Array = Tune.EFFECTS.get(what, [])
	return 0.0 if row.is_empty() else float(row[clampi(rank, 1, row.size()) - 1])


## Several pieces' worth of one effect together: added up, to the most it may be.
static func effect_sum(what: String, a: float, b: float) -> float:
	return minf(a + b, float(Tune.EFFECT_MOST.get(what, INF)))


## What is left of a blow of `element` past the wards worn (`fx`: Run.stats().fx).
static func ward_mult(element: String, fx: Dictionary) -> float:
	return 1.0 - float(fx.get({"ember": "fire_ward", "frost": "frost_ward"}.get(element, ""), 0.0))


## A side blow (a returned shot, a storm parry, a counter) cannot be the killing blow: the foe is left at 1 at least.
static func side_hit(hp: float, dmg: float) -> float:
	return minf(dmg, maxf(hp - 1.0, 0.0))
