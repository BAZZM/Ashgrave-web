extends RefCounted

## What a bow with a trick (items.json `ranged`, `trick`) does in a duel, where there is no draw to hold: the trick wakes when
## the arrow breaks a blow, and a plain shot at a standing foe stays plain. docs/RANGED.md, "In a duel". In the east's pack;
## without it such a bow shoots as any other. duel.gd `input_ranged` and duel_group.gd `sidearm` call `broke`.
## No trick does the foe faced more harm than a plain arrow would have, so a fight is never shorter for it than one
## where every arrow was shot at a standing foe.

const TINT := {"split": Color("#8FA3D9"), "pierce": Color("#D8D2C2"), "bell": Color("#D9A441"), "fire": Color("#FF7A1F"), "swap": Color("#7FD6B8")}
const SAYS := {"split": "THREE CROWS", "pierce": "RIGHT THROUGH", "bell": "WHO RANG?", "fire": "ALIGHT", "swap": "ITS OWN BLOW"}
const CROW := 0.45     # what each of the two spare crows does of a plain shot
const THROUGH := 0.75  # the heron's arrow in the foe it broke, and what is left of it in the one behind
const BURN := 2.0      # seconds the foe burns, as from an ember blade
const FIRE := 0.5      # the fire's own harm, a share of a plain shot: to the foe hit (an ember blade has it burning already)
const BESIDE := 0.4    # and to whoever stands beside it
const LOOK := 1.2      # seconds the foe looks round for the bell (0.9 after a plain arrow), and the others wait this much longer
const OWN := 0.9       # the blow that lands on its own side


## An arrow has broken a blow of `row`, a foe at the side, or of the foe faced (an empty `row`). `shot`: a plain arrow's harm.
static func broke(d: Duel, trick: String, shot: float, row := {}) -> void:
	if not SAYS.has(trick) or d.result != "":
		return
	var rest: Array = d.others.filter(func(o): return not is_same(o, row) and float(o.hp) > 0.0)
	if not row.is_empty():
		rest.push_front({})  # the foe faced stands beside a side foe
	var at := _at(d, row)
	d.tlog("trick " + trick)
	d.stats["tricks"] = int(d.stats.get("tricks", 0)) + 1
	match trick:
		"split":
			for i in 2:
				var to: Dictionary = rest[i] if i < rest.size() else row
				d.fx.shot_flies(d.player.get_clash_point() + Vector3(0, 0.25 * (i + 1), 0), _at(d, to), "bow")
				_harm(d, to, shot * CROW)
		"pierce":
			_harm(d, row, shot * THROUGH)
			if not rest.is_empty():
				d.fx.shot_flies(at, _at(d, rest[0]), "bow")
				_harm(d, rest[0], shot * THROUGH * THROUGH)
		"fire":
			_harm(d, row, shot * FIRE)
			if row.is_empty():
				d.burn = maxf(d.burn, BURN)
			for o in rest:
				_harm(d, o, shot * BESIDE)
		"bell":
			d.sfx.play("clang", -2.0, 0.0, 0.7)
			if row.is_empty() and d.e_state == Duel.EState.OPEN and d.open_reason == "parry":
				d.e_timer = maxf(d.e_timer, LOOK)
			for o in d.others:
				if (o.beat as Dictionary).is_empty():
					o.timer += LOOK
		"swap":
			d.sfx.play("spell_ward", -4.0)
			_harm(d, rest[0] if not rest.is_empty() else row, shot * OWN)
	# Said last, but not over a broken guard or the end of the fight.
	if d.e_state != Duel.EState.FINISHER and d.result == "" and d.open_reason != "posture":
		d.hud.banner(SAYS[trick], TINT[trick], 0.8)
	d.fx._burst2(at, 14)


static func _at(d: Duel, row: Dictionary) -> Vector3:
	return ((row.node if not row.is_empty() else d.enemy) as FighterVisual).get_clash_point()


static func _harm(d: Duel, row: Dictionary, dmg: float) -> void:
	if not row.is_empty():
		d.group.hurt(row, dmg, "sidearm")
	elif d.e_state not in [Duel.EState.FINISHER, Duel.EState.DEAD]:
		d.hud.float_text(str(roundi(dmg)), _at(d, row) + Vector3(0, 0.4, 0), Color(0.9, 0.95, 1.0), true)
		d._damage_enemy(dmg)
