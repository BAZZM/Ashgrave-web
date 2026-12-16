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

var weak := ""
var resist := ""
var kind := "guardian"

var ranged := false

var side_damage: float:
	get:
		return (combos[0][0] as AttackDef).damage * 0.8 if not combos.is_empty() else 10.0
var combos: Array = []
var enraged_combos: Array = []

var look := {}


## The foes are data: game/data/foes.json (docs/CONTENT_DATA.md). "tower" holds the five archetypes with their
## attack patterns and how loops, tiers and the elite and lesser variants scale them; "wild" the land's foes
## (Land.FOES), "ranged" what an archer or a caster swaps in and "quest" the foes a quest stands at a place (Act 3's
## bosses). The functions below only read it.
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
		"lesser":
			var le: Dictionary = tower.lesser
			var arche2: int = le.archetype[tier - 1]
			e = make_for(arche2, loop)
			e.display_name = le.names[tier - 1]
			e.title = ""
			e.max_hp *= le.hp
			e.enraged_combos = []
			_scale_damage(e, le.dmg + le.dmg_per_tier * (tier - arche2))
			var th: Dictionary = Tiers.THEMES[tier]
			e.look = {"style": le.styles[tier - 1], "scale": le.scale, "body": (th.stone as Color).lightened(le.lighten), "accent": th.light}
		_:
			e = make_for(tier, loop)
	e.kind = kind_s

	var en: Dictionary = tower.encounter
	e.max_hp *= en.hp + en.hp_per_tier * (tier - 1)
	_scale_damage(e, en.dmg + en.dmg_per_tier * (tier - 1))
	return e


## A quest foe (foes.json `quest`, docs/CONTENT_DATA.md "Quest foes"): one that stands at a place while its quest asks
## for it (quest_foes.gd). Its row holds its own numbers and attacks: `max_hp`, `damage` (what a combo's damage
## multiplies), `stats` (any of the fields above), `combos` and `enraged`, `weak`, `resist`, `kind` ("guardian" gives
## the boss rules: the blade lock on a heavy blow, the finisher, a share of health for a broken guard) and, for one
## that throws, `ranged` (the `ranged` table's look and title; the attacks stay the row's own). A row with `as` is a
## roaming boss met by appointment (`jamsheed_last`): that boss's own def and look, `hp` and `dmg` times his.
static func is_quest(id: String) -> bool:
	return (Content.file("foes").get("quest", {}) as Dictionary).has(id)


static func make_quest(id: String) -> EnemyDef:
	var f: Dictionary = Content.dict("foes", "quest")[id]
	if f.has("as"):
		var e2: EnemyDef = (load("res://scripts/%s.gd" % f["as"]) as GDScript).call(&"make_def")
		e2.max_hp *= float(f.get("hp", 1.0))
		_scale_damage(e2, float(f.get("dmg", 1.0)))
		return e2
	var e := EnemyDef.new()
	e.display_name = f.name
	e.title = f.get("title", "")
	e.kind = f.get("kind", "wild")
	e.max_hp = float(f.max_hp)
	for k in f.get("stats", {}):
		e.set(k, f.stats[k])
	e.weak = f.get("weak", "")
	e.resist = f.get("resist", "")
	e.combos = _combos(f.combos, float(f.damage))
	e.enraged_combos = _combos(f.get("enraged", []), float(f.damage))
	e.look = {"style": f.style, "scale": f.scale, "body": f.body, "accent": f.accent}
	var kind_r: String = f.get("ranged", "")
	if kind_r != "":
		var r: Dictionary = Content.dict("foes", "ranged")[kind_r]
		e.ranged = true
		var over: Dictionary = (r.over as Dictionary).duplicate(true)
		for k in over:
			if over[k] is String and (over[k] as String).begins_with("@"):
				over[k] = f[(over[k] as String).substr(1)]
		e.look["over"] = over
	return e


static func make_wild(id: String) -> EnemyDef:
	if not Land.FOES.has(id) and is_quest(id):
		return make_quest(id)  # `--wild=abbess` and a land duel's encounter name a quest foe the same way
	var f: Dictionary = Land.FOES[id]
	var rules := Content.dict("foes", "wild_rules")
	var e := make_for(int(f.arche), 0)
	e.display_name = f.name
	e.title = ""
	e.kind = "wild"
	e.max_hp *= float(f.hp)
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


static func _scale_damage(e: EnemyDef, k: float) -> void:
	for pool in [e.combos, e.enraged_combos]:
		for c in pool:
			for a in c:
				a.damage *= k
