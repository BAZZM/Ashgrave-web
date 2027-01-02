class_name EnemyDef
extends Resource

@export var display_name := "The Cinder Warden"
@export var title := "Guardian of the first stair"
@export var max_hp := 240.0

@export var speed := 1.0
@export var idle_gap := 1.1
@export var winded_time := 1.1
@export var stagger_time := 1.25
@export var break_time := 2.4
@export var break_max := 100.0
@export var break_per_parry := 34.0
## The share of max health one execution takes; below zero, the kind's share (Tune.B1.exec_share).
@export var exec_share := -1.0

var weak := ""
var resist := ""
## The element of its blows, "ember" or "frost" ("" for plain steel): only a ward on the hero's armour reads it.
var strikes := ""
var kind := "guardian"

var ranged := false
## Its part in a group (foes.json `role`): "" lets duel_group.gd say (striker, archer or hexer).
var role := ""

var side_damage: float:
	get:
		return (combos[0][0] as AttackDef).damage * 0.8 if not combos.is_empty() else 10.0
## The habits it notices in a hero (foes.json `reads`: parry, dodge, block, cut; duel_reads.gd) and what it says then.
var reads: Array = []
var seen := ""
var combos: Array = []
var enraged_combos: Array = []

var look := {}


## The foes are data: game/data/foes.json (docs/CONTENT_DATA.md). "tower" holds the five archetypes with their
## attack patterns and how loops, tiers and the elite and lesser variants scale them; "wild" the land's foes
## (Land.FOES) and "ranged" what an archer or a caster swaps in. The functions below only read it. ("quest", the foes a
## quest stands at a place, is read by quest_foes.gd, which is loaded only when one is due.)
const DIRS := {"L": AttackDef.Dir.LEFT, "R": AttackDef.Dir.RIGHT, "O": AttackDef.Dir.OVER, "T": AttackDef.Dir.THRUST}


## Combos from data. Each combo is a list of attacks, each attack [direction, windup, damage as a multiple of
## `d`, flags]: direction is L, R, O(ver) or T(hrust); flags, when given, hold h(eavy) and f(eint).
static func _combos(spec: Array, d: float) -> Array:
	var out: Array = []
	for combo in spec:
		var c: Array = []
		for a in combo:
			c.append(AttackDef.make(DIRS[a[0]], a[1], d * float(a[2]), a[3] if a.size() > 3 else ""))
		out.append(c)
	return out


static func make_for(floor_n: int, loop: int) -> EnemyDef:
	var e := EnemyDef.new()
	var tower := Content.dict("foes", "tower")
	var arches: Array = tower.archetypes
	# Floors past the fourth (and any other number) are the last archetype.
	var last := floor_n < 1 or floor_n >= arches.size()
	var a: Dictionary = arches[arches.size() - 1] if last else arches[floor_n - 1]
	e.display_name = a.name
	e.title = a.title
	e.role = str(a.get("role", ""))
	for k in a.stats:
		e.set(k, a.stats[k])
	e.look = (a.look as Dictionary).duplicate(true)
	if last and Run.data.get("flags", {}).has(tower.usurper.flag):
		var mine := Run.look()
		e.display_name = tower.usurper.name
		e.look = {"style": a.look.style, "scale": a.look.scale, "body": mine.body, "accent": mine.accent}
	var d: float = a.damage
	e.combos = _combos(a.combos, d)
	e.enraged_combos = _combos(a.enraged, d)
	var by_floor: Dictionary = arches[clampi(floor_n, 1, arches.size()) - 1]
	e.weak = by_floor.weak
	e.resist = by_floor.resist

	var lp: Dictionary = tower.loop
	var hp_mul: float = lp.hp * (1.0 + lp.hp_per_loop * loop)
	var dmg_mul: float = 1.0 + lp.dmg_per_loop * loop
	e.max_hp *= hp_mul
	e.speed = minf(e.speed + lp.speed_per_loop * loop, lp.speed_max)
	_scale_damage(e, dmg_mul)
	return e


## What the last floor has over the tower's own scale (foes.json `tower.top`), by kind: the story comes to it after Act 3's bosses.
static func top(kind_s: String, floor_n: int) -> Dictionary:
	return Content.dict("foes", "tower").top.get(kind_s, {}) if floor_n == Run.FLOORS else {}


static func tower_level(kind_s: String, floor_n: int, loop: int) -> int:
	return maxi(2 + 4 * (floor_n + loop), int(top(kind_s, floor_n).get("level", 0)))


static func make_encounter(kind_s: String, tier: int, loop: int) -> EnemyDef:
	var e: EnemyDef
	var tower := Content.dict("foes", "tower")
	match kind_s:
		"elite":
			var el: Dictionary = tower.elite
			var arche: int = el.archetype[tier - 1]
			e = make_for(arche, loop)
			e.display_name = el.names[tier - 1]
			e.title = ""
			e.max_hp *= el.hp
			_scale_damage(e, el.dmg + el.dmg_per_tier * (tier - arche))
			e.look.scale = float(e.look.scale) * el.look_scale
			e.reads = el.reads[tier - 1]
		"lesser":
			var le: Dictionary = tower.lesser
			var arche2: int = le.archetype[tier - 1]
			e = make_for(arche2, loop)
			e.display_name = le.names[tier - 1]
			e.title = ""
			e.max_hp *= le.hp
			e.enraged_combos = []
			e.reads = le.reads[tier - 1]
			_scale_damage(e, le.dmg + le.dmg_per_tier * (tier - arche2))
			var th: Dictionary = Tiers.THEMES[tier]
			e.look = {"style": le.styles[tier - 1], "scale": le.scale, "body": (th.stone as Color).lightened(le.lighten), "accent": th.light}
		_:
			e = make_for(tier, loop)
	e.kind = kind_s

	var en: Dictionary = tower.encounter
	var more := top(kind_s, tier)
	e.max_hp *= (en.hp + en.hp_per_tier * (tier - 1)) * float(more.get("hp", 1.0))
	e.exec_share = float(more.get("exec_share", e.exec_share))
	_scale_damage(e, (en.dmg + en.dmg_per_tier * (tier - 1)) * float(more.get("dmg", 1.0)))
	return e


static func make_wild(id: String) -> EnemyDef:
	if id == "jamsheed":
		# The roaming boss as a standalone duel (`--wild=jamsheed`, tools/midgame.js): his own def, as jamsheed.gd builds it.
		return (load("res://scripts/jamsheed.gd") as GDScript).call(&"make_def")
	if not Land.FOES.has(id) and (Content.file("foes").get("quest", {}) as Dictionary).has(id):
		# A quest foe (quest_foes.gd), which `--wild=abbess` and a won duel's encounter name the same way.
		return (load("res://scripts/quest_foes.gd") as GDScript).call(&"make_def", id)
	var f: Dictionary = Land.FOES[id]
	var rules := Content.dict("foes", "wild_rules")
	var e := make_for(int(f.arche), 0)
	e.display_name = f.name
	e.title = ""
	e.kind = "wild"
	e.role = str(f.get("role", ""))
	# A land foe may name its own weakness and resistance; otherwise its body's (the tower archetype's) stand.
	e.weak = str(f.get("weak", e.weak))
	e.resist = str(f.get("resist", e.resist))
	e.strikes = str(f.get("strikes", ""))
	e.reads = f.get("reads", [])
	e.seen = str(f.get("seen", ""))
	e.max_hp *= float(f.hp)
	if f.has("combos"):
		# Its own way of fighting, on its archetype's body and damage.
		var own: float = (Content.dict("foes", "tower").archetypes as Array)[int(f.arche) - 1].damage
		e.combos = _combos(f.combos, own)
		e.enraged_combos = _combos(f.get("enraged", []), own)
	_scale_damage(e, float(f.dmg))
	if int(f.level) < int(rules.enrage_level):
		e.enraged_combos = []
	e.look = {"style": f.style, "scale": f.scale, "body": f.body, "accent": f.accent}
	var kind_r: String = f.get("ranged", "")
	if kind_r != "":
		# An archer or a caster: its own title, look and attacks in place of the archetype's.
		var r: Dictionary = Content.dict("foes", "ranged")[kind_r]
		var d: float = rules.ranged_damage * float(f.dmg)
		e.ranged = true
		e.title = r.title
		var over: Dictionary = (r.over as Dictionary).duplicate(true)
		for k in over:
			# "@accent": that colour of this foe.
			if over[k] is String and (over[k] as String).begins_with("@"):
				over[k] = f[(over[k] as String).substr(1)]
		e.look["over"] = over
		e.combos = _combos(r.combos, d)
		e.enraged_combos = _combos(r.enraged, d)
	return e


## Makes a row of Duel.foes one of a sworn party (groups.json `parties.sworn`; numbers Tune.GROUP `sworn_*`): raised from its own
## level to the one it was given, `level`; `captain`: its name when it leads, "" for the others.
static func swear(row: Dictionary, level: int, captain: String) -> void:
	const T := preload("res://scripts/combat_tune.gd").GROUP
	var up := maxi(level - int(Land.FOES[row.enc.wild].level), 0)
	var e := row.def as EnemyDef
	e.max_hp *= 1.0 + float(T.sworn_hp) * up
	e.side_damage *= 1.0 + float(T.sworn_dmg) * up
	_scale_damage(e, 1.0 + float(T.sworn_dmg) * up)
	row.enc = (row.enc as Dictionary).merged({"level": int(Land.FOES[row.enc.wild].level) + up})
	row["sworn"] = true
	if captain != "":
		e.display_name = captain
		row["captain"] = true


## The level a sworn party stands at against a hero of level `hero`.
static func sworn_level(hero: int) -> int:
	const T := preload("res://scripts/combat_tune.gd").GROUP
	return mini(hero + int(T.sworn_over), int(T.sworn_top))


static func _scale_damage(e: EnemyDef, k: float) -> void:
	for pool in [e.combos, e.enraged_combos]:
		for c in pool:
			for a in c:
				a.damage *= k
