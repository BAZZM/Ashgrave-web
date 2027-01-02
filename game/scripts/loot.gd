extends RefCounted
## Drop tables (game/data/loot.json; docs/CONTENT_DATA.md, "Loot", from the owner's brief section 5): eight shared pools,
## a table per foe naming its kind (mob, elite, boss) and pools, a boss's signature drops and a foe's own entries.
## A foe with no table falls back to its old one `drop` in foes.json (70%). A table may exist before its foe does
## (the brief's new foes and Jamsheed): rolling it needs only the id.
## Rolls use one RandomNumberGenerator: `--loot-seed=N` fixes it, and so does any test robot argument (seed 44), so a
## bot's drops are the same every run. A player's game is seeded at random.
## Also the weapons' rarity colours for the cel look (`weapon_look`, read by rig_looks.gd).
## No class_name (as mats.gd): `const Loot := preload("res://scripts/loot.gd")`.

const BOT_SEED := 44
const LEGACY_CHANCE := 0.7

## The chance of a generated weapon (arms.gd) from each: a foe, an elite, a boss, a chest; a dungeon's ordinary foe (there
## are many, and its own gear drops too).
const ARMS := {foe = 0.07, elite = 0.3, boss = 1.0, chest = 0.25, hall_foe = 0.03}

static var _rng: RandomNumberGenerator
## Generated weapons roll on dice of their own, so what the tables give for a seed stays what it was.
static var _arms_rng: RandomNumberGenerator


static func rng() -> RandomNumberGenerator:
	if _rng == null:
		_rng = _dice()
	return _rng


static func _dice() -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	var s := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--loot-seed="):
			s = int(a.trim_prefix("--loot-seed="))
	if s < 0 and Run.args_ask(["--autoplay=", "--questbot=", "--golden=", "--pin=", "--shot="]):
		s = BOT_SEED
	if s >= 0:
		d.seed = s
	else:
		d.randomize()
	return d


static func reseed(s: int) -> void:
	rng().seed = s


static func data() -> Dictionary:
	return Content.file("loot")


## A generated weapon's epic and legend have no place in the tables' four.
static func color(rarity: String) -> Color:
	rarity = "legendary" if rarity == "legend" else rarity
	return Color("#8E63D9") if rarity == "epic" else (data().colors as Dictionary).get(rarity, Color.WHITE)


## 0 common .. 3 legendary.
static func rank(rarity: String) -> int:
	return {"epic": 2, "legend": 3}.get(rarity, maxi((data().rarities as Array).find(rarity), 0))


static func has_table(id: String) -> bool:
	return (data().tables as Dictionary).has(id)


## The table of a tower foe: "lesser3", "elite2", "guardian5", or "usurper".
static func tower_table(kind: String, tier: int) -> String:
	if kind == "guardian" and tier >= Run.FLOORS and Run.data.get("flags", {}).has(Content.dict("foes", "tower").usurper.flag):
		return "usurper"
	return "%s%d" % [kind, tier]


static func first_kill(id: String) -> bool:
	return not (Run.data.looted as Array).has(id)


## Roll a kill of `id` (a table, or a wild foe with an old `drop`): {"drops": [{"id", "n", "rarity"}], "gold": extra gold}.
## Marks the first kill of the table (a boss's first signature and `first` entries come only then). Grants nothing.
static func roll_kill(id: String) -> Dictionary:
	var first := first_kill(id)
	var out := roll(id, first)
	if first and has_table(id):
		(Run.data.looted as Array).append(id)
	var kind := str((data().tables as Dictionary).get(id, {}).get("kind", "mob"))
	kind = "foe" if kind == "mob" else kind
	out.drops.append_array(roll_arms(kind, level_of(id)) + roll_wear(kind, level_of(id)))
	return out


## The level of a loot table's foe: a wild, quest or roaming one's own, a tower one's by its tier.
static func level_of(id: String) -> int:
	for part in ["wild", "quest", "roaming"]:
		var row: Dictionary = (Content.file("foes").get(part, {}) as Dictionary).get(id, {})
		if row.has("level"):
			return int(row.level)
	var last := EnemyDef.top("guardian" if id == "usurper" else id.trim_suffix("5"), Run.FLOORS)
	if last.has("level"):
		return int(last.level)
	return int((Items.LADDER.levels as Array)[(clampi(int(id.right(1)), 1, 5) if id.right(1).is_valid_int() else 5) - 1])


## Perhaps a generated weapon: [] or its drop. `from`: a key of ARMS.
static func roll_arms(from: String, level: int) -> Array:
	if _arms_rng == null:
		_arms_rng = _dice()
	if _arms_rng.randf() >= float(ARMS[from]):
		return []
	var arms := Run.arms()
	var n := _arms_rng.randi()
	var id: String = arms.id_of(n)
	if Items.exists(id):
		return []
	arms.register(id, arms.forge(n, level, {"from": from.trim_prefix("hall_")}))
	return [{"id": id, "n": 1, "rarity": arms.row_of(id).rarity}]


## Perhaps a piece of generated armour (arms_wear.gd, with chances of its own).
static func roll_wear(from: String, level: int) -> Array:
	return Run.wear().roll(from, level) if Run.wear() != null else []


## Both from a chest or a dungeon's foe, straight into the bag: what to say, "" for nothing.
static func find_arms(from: String, level: int) -> String:
	return "\n".join((roll_arms(from, level) + roll_wear(from, level)).map(func(d): return "You find: %s (%s)." % [grant(d).trim_prefix("+ "), d.rarity]))


static func roll(id: String, first := false) -> Dictionary:
	var r := rng()
	var drops: Array = []
	var gold := 0
	var tables: Dictionary = data().tables
	if not tables.has(id):
		if Land.FOES.has(id) and str(Land.FOES[id].get("drop", "")) != "" and r.randf() < LEGACY_CHANCE:
			drops.append({"id": Land.FOES[id].drop, "n": 1, "rarity": "common"})
		return {"drops": drops, "gold": 0}
	var t: Dictionary = tables[id]
	var kind: Dictionary = data().kinds[t.kind]
	for p in t.get("pools", []):
		for i in int(kind.rolls):
			var e: Variant = _pool_roll(data().pools[p], float(kind.get("rare_k", 1.0)) * (1.5 if Run.charm_is("lucky_cat") else 1.0))
			if e != null:
				_add(drops, e[0], 1, e[1])
	var sig: Array = t.get("signature", [])
	for i in sig.size():
		var chance := float(kind.get("after", 0.25))
		if i == 0 and first:
			chance = float(kind.get("first_chance", 1.0))
		if r.randf() < chance:
			_add(drops, sig[i][0], 1, sig[i][1])
	for e: Dictionary in t.get("entries", []):
		if e.get("first", false):
			if not first:
				continue
		elif r.randf() >= float(e.chance) * (1.5 if e.rarity in ["rare", "legendary"] and Run.charm_is("lucky_cat") else 1.0):
			continue
		var pick: String = e.id if e.has("id") else str((e.one_of as Array)[r.randi_range(0, (e.one_of as Array).size() - 1)])
		_add(drops, pick, int(e.get("n", 1)), e.rarity)
	gold = int(t.get("gold", 0))
	return {"drops": drops, "gold": gold}


## One roll on a pool: a rarity by its chance (rare and legendary times rare_k), then an entry of that rarity by weight.
static func _pool_roll(pool: Array, rare_k: float) -> Variant:
	var ch: Dictionary = data().chances
	var x := rng().randf()
	var want := ""
	var acc := 0.0
	for rar in ["legendary", "rare", "uncommon", "common"]:
		acc += float(ch[rar]) * (rare_k if rar in ["rare", "legendary"] else 1.0)
		if x < acc:
			want = rar
			break
	if want == "":
		return null
	var total := 0
	for e: Array in pool:
		if e[1] == want:
			total += int(e[2]) if e.size() > 2 else 1
	if total == 0:
		return null
	var k := rng().randi_range(0, total - 1)
	for e: Array in pool:
		if e[1] == want:
			k -= int(e[2]) if e.size() > 2 else 1
			if k < 0:
				return e
	return null


## A piece of a dungeon's own gear, by chance: {} or a drop. Six times in ten it is one the hero does not have yet.
static func roll_theme(from: String, chance: float) -> Dictionary:
	var gear := Items.gear_of(from)
	if gear.is_empty() or rng().randf() >= chance:
		return {}
	var missing := gear.filter(func(id): return not Run.data.inventory.has(id))
	if not missing.is_empty() and rng().randf() < 0.6:
		gear = missing
	return {"id": gear[rng().randi_range(0, gear.size() - 1)], "n": 1, "rarity": "rare"}


static func _add(drops: Array, id: String, n: int, rarity: String) -> void:
	for d: Dictionary in drops:
		if d.id == id:
			d.n = int(d.n) + n
			if rank(rarity) > rank(d.rarity):
				d.rarity = rarity
			return
	drops.append({"id": id, "n": n, "rarity": rarity})


static func is_item(id: String) -> bool:
	return Items.exists(id)


static func name_of(id: String) -> String:
	if Craft.MATS.has(id):
		return str(Craft.MATS[id].name)
	return str(Items.info(id).get("name", id))


## The drop as the result screen lists it: the name (as Run.on_win always did, so a material's icon is found by it).
static func label(d: Dictionary) -> String:
	return name_of(d.id) if int(d.n) <= 1 else "%s x%d" % [name_of(d.id), int(d.n)]


## Put a drop in the bag. A weapon or a piece of armour already owned is kept as a spare while there is something to fuse
## it into; any other gear already owned is sold on the spot for what the smith pays (40%). Returns the pop-up text.
## Does not save (the caller does, once).
static func grant(d: Dictionary) -> String:
	var id: String = d.id
	if Craft.MATS.has(id):
		Run.add_mat(id, int(d.n))
		return "+ " + label(d)
	if not is_item(id):
		return ""
	# Two copies of one piece in a kill: each is given in turn (the second tempers or sells, as a find would).
	var text := ""
	for i in maxi(int(d.get("n", 1)), 1):
		text = _grant_one(id) if text == "" else text + "\n" + _grant_one(id)
	return text


## Is another copy of a piece the hero owns worth keeping? One of a dungeon's pieces is, while any owned piece of that
## dungeon's gear has a rank to gain that no spare in hand is for.
static func _wanted(id: String) -> bool:
	if Items.gate_skill(id) == "":
		return false
	var from := Items.theme(id)
	if from == "":
		return Run.upgrade_level(id) + Run.spares(id) < int(Items.UPGRADE_MAX)
	var room := 0
	for other: String in Items.gear_of(from):
		if Run.data.inventory.has(other):
			room += maxi(int(Items.UPGRADE_MAX) - Run.upgrade_level(other), 0)
	return Run.fuse_count(id) < room


static func _grant_one(id: String) -> String:
	if Items.info(id).has("forged"):
		return Run.maker(id).take(id)
	if Run.data.inventory.has(id):
		# A weapon or armour found again is a spare, to combine with the one you have at the smith (Smithing, items.json
		# `combine`), while upgrades are left to make (items.json upgrade_max); past that it is sold.
		if _wanted(id):
			Run.add_spare(id)
			return "%s: a spare. Fuse it at the smith" % name_of(id)
		var g := int(int(Items.info(id).price) * 0.4)
		Run.data.gold += g
		return "%s  +%d garlic" % [name_of(id), g]
	Run.data.inventory.append(id)
	return "+ " + name_of(id)


# ---------------------------------------------------------------- weapons by rarity (cel look)

## A weapon's rarity look: {"rar": 0..3, "a", "b", "c", "glow", "span"} (loot.json "weapons"), or {} for a common
## weapon or one with no row. rig_looks.gd hands it to the weapon's material (Mats.CINDER_CEL's rar_* uniforms).
static func weapon_look(wid: String) -> Dictionary:
	var row: Dictionary = (data().get("weapons", {}) as Dictionary).get(Items.stand_in(wid), {})
	var rar := rank(str(row.get("rarity", "common")))
	if rar == 0:
		return {}
	var a: Color = row.get("a", Color.BLACK)
	var span: Array = row.get("span", [0.05, 1.6])
	return {"rar": rar, "a": a, "b": row.get("b", a), "c": row.get("c", a), "glow": row.get("glow", a), "span": Vector2(float(span[0]), float(span[1]))}
