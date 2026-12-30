extends RefCounted
## Generated weapons, rules alone (docs/ARMS.md): forge() makes one from a seed and a level out of a family, the school that
## made it, a rarity, a quirk, an element and what procs.gd offers. Also what the hero keeps of them (save key `forged`, id
## to row), how two are fused, and the smith's blades of the day. A row is a weapon row as items.json has them, with a few
## keys more; one the hero has, or may have, stands in Items.WEAPONS like any other.
## No class_name: Run.arms() loads it when the first one is found or a save holds one.

const Tune := preload("res://scripts/combat_tune.gd")
const PROCS := "res://scripts/procs.gd"

## How many the hero can keep.
const CAP := 24
## Garlic at each tier, before the rarity's share.
const PRICE := [300, 650, 950, 1550, 2700]
const GRADES := ["common", "uncommon", "rare", "epic", "legend"]
## By rarity: how many procs it rolls and at which ranks, its damage against its tier's (a legend: against the tier
## above's), its price, the last rank fusing can bring it to, and how many procs it can hold.
const RARITY := {
	"common": {procs = [0, 0], rank = [1, 1], damage = [0.93, 1.0], price = 0.7, ranks = 2, holds = 1},
	"uncommon": {procs = [1, 1], rank = [1, 1], damage = [0.97, 1.03], price = 1.0, ranks = 3, holds = 1},
	"rare": {procs = [1, 2], rank = [1, 2], damage = [1.0, 1.06], price = 1.6, ranks = 4, holds = 2},
	"epic": {procs = [2, 3], rank = [1, 3], damage = [1.03, 1.1], price = 2.6, ranks = 5, holds = 3},
	"legend": {procs = [3, 3], rank = [2, 3], damage = [0.98, 1.05], price = 4.5, ranks = 5, holds = 3},
}
## Weight of each rarity by where it is found, in GRADES' order. The last two grow with the level.
const LUCK := {foe = [58, 30, 9, 2.6, 0.4], elite = [30, 40, 22, 7, 1], boss = [0, 35, 42, 18, 5], chest = [40, 36, 18, 5, 1],
	smith = [30, 45, 20, 5, 0]}
## Reaching one of these ranks by fusing makes a weapon one rarity better.
const STEPS := [2, 4]
## What a rare or better weapon may also have of the old traits (Tune.TRAITS), by chance.
const TRAIT := {"rare": 0.25, "epic": 0.4, "legend": 0.6}
const PLAIN := ["Plain", "Honest", "Trusty", "Worn", "Sound", "Tidy", "Second-Hand", "Borrowed"]
## A legend's title.
const TITLES := ["of the Long Rain", "of Nine Lanterns", "the Unfinished", "that Bit the Moon", "of No Refunds", "of the Quiet Step", "the Last Word But One",
	"of a Thousand Knots", "the Unlent", "of the Third Bell", "that Will Not Hush", "of the Empty Sleeve", "the Good Neighbour", "of Wet Tuesday", "the Fox's Share", "of the Broken Vow"]

## What the maker did to it, one thing traded for another: how likely; the families it can be done to ("" for any); its size,
## from and to; what it is worth in damage, lock, parry window (added) and posture at the largest size (half that at the
## smallest); its words for a name; what the slip says.
const QUIRKS := {
	"": [34, "", 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, "", ""],
	"oversized": [12, "", 1.3, 1.7, 1.3, 1.32, 0.0, 1.15, "Oversized/Barn-Door/Daft", "huge, hits harder and swings slower"],
	"top_heavy": [6, "greatsword polearm chain staff scythe", 1.15, 1.45, 1.18, 1.18, -0.01, 1.2, "Top-Heavy/Big-Headed", "all head, slow and hard on guards"],
	"long_hafted": [7, "polearm staff scythe", 1.2, 1.4, 1.04, 1.07, 0.02, 1.0, "Long-Hafted/Far-Reaching", "a wider parry, a slower swing"],
	"leaden": [6, "", 1.05, 1.2, 1.1, 1.14, 0.0, 1.25, "Leaden/Lead-Cored", "breaks guards, swings slower"],
	"whittled": [8, "", 0.8, 0.9, 0.88, 0.85, 0.0, 0.9, "Whittled/Slimmed", "shaved down, faster and weaker"],
	"stubby": [5, "", 0.62, 0.78, 0.8, 0.77, 0.02, 0.85, "Stubby/Sawn-Off", "very short, very fast, weak"],
	"feathered": [6, "", 1.0, 1.15, 0.95, 0.92, -0.01, 0.8, "Feathered/Paper-Light", "quick for its size, soft on guards"],
	"notched": [7, "", 1.0, 1.05, 0.93, 1.0, 0.0, 1.3, "Notched/Gap-Toothed", "bites guards, cuts less"],
	"hollow_ground": [7, "", 1.0, 1.05, 1.1, 1.0, -0.03, 0.92, "Hollow-Ground/Razor", "a keener edge, a tighter parry"],
	"basket": [6, "longsword twin greatsword chain", 1.0, 1.0, 0.93, 1.02, 0.035, 1.0, "Basket-Hilted/Well-Guarded", "a wider parry, a weaker cut"],
	"crooked": [5, "", 1.0, 1.1, 1.06, 1.06, -0.015, 1.1, "Crooked/Bent", "a bit of everything, and harder to parry with"],
}

## Which of a model's swatches each colour of a school goes on.
const DYED := [["steel"], ["iron_grey"], ["iron_dark", "iron_black"], ["leather", "cloth_navy"], ["robe_charcoal", "cloth_soot"], ["cloth_bone", "bone_ivory", "cloth_slate"],
	["blood_dark", "verdigris"], ["ember"]]
## Who made it: what the slip calls them; the element they favour; their colours, in DYED's order; how their work leans
## (damage, lock, parry window added, posture); what they call a weapon of each family, two names each. `name=model` when
## that name has a model of its own; else a hall's is <hall>_<family>, and the town smith's the tier's (_model).
const SCHOOLS := {
	"still_water": ["Still Water", "frost", "A9C6DE 9DB2C8 4A668C 2C3557 2C3557 DCE9F2 D23A2A 66CCFF", [0.97, 0.96, 0.01, 1.0], {"longsword": "Heronbill/Mere Blade", "twin": "Dabchicks/Reed Pair",
		"greatsword": "Weir Gate/Sluice Blade", "polearm": "Eel Spear/Punt Pole", "chain": "Eel Rope/Drag Line", "staff": "Reed Rod/Ripple Staff", "scythe": "Rush Scythe/Sedge Reaper"}],
	"root_court": ["Old Pine", "grave", "B9C8A0 8FA08A 3F4A3A 6B4A2E 2E3A2B C9B98A B3342A 9FE870", [0.99, 1.0, 0.01, 1.05], {"longsword": "Thorn Blade/Bark Sword", "twin": "Pine Claws/Twig Knives",
		"greatsword": "Stump Splitter/Root Slab", "polearm": "Bough Spear/Crook Pole", "chain": "Bramble Chain/Briar Rope", "staff": "Knot Staff/Gall Rod", "scythe": "Fern Scythe/Nettle Reaper"}],
	"lantern_vault": ["Lantern Vault", "ember", "E8A24A D9A441 4A3A3C 5A3426 33242B E8C98E D23A2A FFB347", [1.03, 1.0, -0.005, 1.0], {"longsword": "Wick Sword/Flame Tongue", "twin": "Spark Pair/Moth Wings",
		"greatsword": "Furnace Door/Beacon Blade", "polearm": "Lamp Pike/Taper Spear", "chain": "Swinging Lamp/Lamp Chain", "staff": "Candle Rod/Lantern Staff", "scythe": "Tallow Scythe/Soot Reaper"}],
	"hollow_drum": ["Hollow Drum", "storm", "D9C8F0 C9A24A 8E2A25 7A4A2A 2A2230 D8C08A C9A24A BFA0FF", [1.0, 1.01, 0.0, 1.08], {"longsword": "Hide Chopper/Drum Blade", "twin": "Rattle Sticks/Tabor Pair",
		"greatsword": "Thunder Slab/Kettle Splitter", "polearm": "Beater Pole/Storm Halberd", "chain": "Clapper Chain/Snare Line", "staff": "Drummer's Staff/Boom Rod", "scythe": "Thunder Scythe/Rolling Reaper"}],
	"paper_keep": ["Paper Keep", "", "EFE7D2 3A3D4A 20222E 20222E 20222E EFE7D2 B3342A B3342A", [0.98, 0.95, 0.0, 0.97], {"longsword": "Fold Blade/Ink Sword", "twin": "Page Cutters/Quill Pair",
		"greatsword": "Ledger Blade/Scroll Splitter", "polearm": "Brush Lance/Nib Spear", "chain": "Binding Thread/Ribbon Chain", "staff": "Seal Staff/Scribe's Rod", "scythe": "Margin Scythe/Paper Reaper"}],
	"twelve": ["Twelve Below", "", "9AA3A4 7C847F 69707A 4A5148 333A44 A9AEA6 4C6A5E 69768F", [1.01, 1.04, 0.0, 1.15], {"longsword": "Menhir Blade/Standing Sword", "twin": "Flint Pair/Scree Picks",
		"greatsword": "Lintel/Monolith", "polearm": "Cairn Pike/Quarry Spear", "chain": "Millstone Chain/Pebble Line", "staff": "Marker Staff/Stone Rod", "scythe": "Gritstone Scythe/Barrow Reaper"}],
	"glass_kiln": ["Glass Kiln", "ember", "BFEFE6 BFE0DA 4E7A7A 3A4A4C 243338 DDEBE6 E0662A FF8A3A", [1.05, 1.0, -0.01, 0.95], {"longsword": "Shard Sword/Blown Blade", "twin": "Sliver Pair/Glass Thorns",
		"greatsword": "Pane Breaker/Kiln Slab", "polearm": "Icicle Pike/Glazier's Lance", "chain": "Bead Chain/Molten Line", "staff": "Prism Rod/Gaffer's Staff", "scythe": "Mirror Scythe/Crystal Reaper"}],
	"bagside": ["Bagside Forge", "", "C2C8CE 8C8F96 3A3A40 6B4226 3B2F2A D9CDB4 9E2B25 FF9A4A", [1.0, 1.0, 0.005, 1.0], {"longsword": "Longsword/Arming Sword", "twin": "Hand Blades/Kitchen Pair",
		"greatsword": "Greatsword/Two-Hander", "polearm": "Billhook=pole_axe/Town Spear=naginata", "chain": "Well Chain/Gate Chain", "staff": "Walking Staff=charm_staff/Broom Handle=charm_staff", "scythe": "Hay Scythe/Verge Cutter"}],
	"crow_wood": ["Crow Wood", "storm", "6E7687 454B5C 1B1D28 2A2433 171A2B C8BFA8 7B6FD0 BFA0FF", [0.97, 0.95, 0.0, 0.97], {"longsword": "Katana=katana/Crow Sabre=katana", "twin": "Rook Knives=wakizashi/Feather Pair=tanto",
		"greatsword": "Nodachi=nodachi/Long Shadow=nodachi", "polearm": "Naginata=naginata/Perch Pole=naginata", "chain": "Sickle and Cord/Magpie Chain", "staff": "Crow's Crook=lantern_crook/Wing Staff=charm_staff", "scythe": "Corvid Scythe/Dusk Reaper"}],
	"big_lads": ["The Big Lads", "", "A8A39A 6F6A66 2F2B2C 7A3B22 4A2A20 E3D3AE D9A441 FF7A3A", [1.05, 1.05, -0.005, 1.1], {"longsword": "Cleaver=cleaver/Meat Chopper=cleaver", "twin": "Hook Hands=twin_kama/Butcher's Pair=twin_kama",
		"greatsword": "Kanabo=kanabo/Boulder Club=boulder_club", "polearm": "Pole Axe=pole_axe/Gate Hacker=pole_axe", "chain": "Anchor Chain/Bull Rope", "staff": "Tree Trunk=charm_staff/Big Stick=bell_staff", "scythe": "Thistle Scythe/Ox Reaper"}],
	"bell_sisters": ["Bell Sisters", "frost", "CFC7E6 B08D3E 4B3A2A 4A2F3E 2B2333 EFE7D2 6E8F9A 9BE0FF", [0.98, 1.0, 0.015, 1.02], {"longsword": "Chime Blade=katana/Vesper Sword=katana", "twin": "Prayer Pair=tanto/Hymn Knives=wakizashi",
		"greatsword": "Gravemaul=gravemaul/Tenor Bell=gravemaul", "polearm": "Toll Spear=naginata/Choir Pike=naginata", "chain": "Rosary Chain/Belfry Rope", "staff": "Chime Staff=bell_staff/Novice Rod=bell_staff", "scythe": "Matins Scythe/Curfew Reaper"}],
	"night_ferry": ["Night Ferry", "grave", "7FA7A0 55706E 1D2B33 23343C 101C26 B9C4B0 2E8C84 3FE0B0", [0.96, 0.94, 0.005, 0.96], {"longsword": "Smuggler's Blade=wakizashi/Tide Sword=katana", "twin": "Harbour Knives=wakizashi/Gutting Pair=tanto",
		"greatsword": "Rudder=nodachi/Keel Blade=nodachi", "polearm": "Boathook=pole_axe/Gaff=naginata", "chain": "Mooring Chain/Ferry Line", "staff": "Oar=charm_staff/Barge Lantern=lantern_crook", "scythe": "Kelp Scythe/Ebb Reaper"}],
}
const NAME_MOST := 34  # letters; a longer name loses its first word
const FULL := ["family", "name", "tier", "damage", "lock", "window", "break_mult", "price", "element", "rarity", "like", "noun", "ranks"]


# ---------------------------------------------------------------- making one

static func id_of(seed_: int) -> String:
	return "f_%08x" % (seed_ & 0xffffffff)


static func is_id(id: String) -> bool:
	return id.begins_with("f_")


## The weapon of this seed at this level; the same for the same seed, level and `opts` (as long as the tables it is made from stay). `opts`: `from` (a key of
## LUCK), or any part named outright: family, school, rarity, quirk, element.
static func forge(seed_: int, level: int, opts := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = (seed_ & 0xffffffff) * 101 + level
	var tier := maxi((Items.LADDER.levels as Array).rfind_custom(func(l): return int(l) <= level), 0) + 1
	# Every part is drawn, named or not, so naming one leaves the others as they were.
	var rar: String = GRADES[_pick(r, _luck(str(opts.get("from", "foe")), level))]
	rar = opts.get("rarity", rar)
	var fams: Array = Items.FAMILIES.keys().filter(func(f): return SCHOOLS.still_water[4].has(f))
	var fam: String = fams[r.randi() % fams.size()]
	fam = opts.get("family", fam)
	var who: String = SCHOOLS.keys()[r.randi() % SCHOOLS.size()]
	who = opts.get("school", who)
	var made: Array = SCHOOLS[who]
	var can := quirks_of(fam)
	var quirk: String = can[_pick(r, can.map(func(k): return QUIRKS[k][0]))]
	quirk = opts.get("quirk", quirk)
	var x := r.randf()
	var el: String = "" if x < 0.4 else str(made[1]) if x < 0.75 else str(Items.ELEMENT_COLORS.keys()[r.randi() % Items.ELEMENT_COLORS.size()])
	el = opts.get("element", el)
	var grade: Dictionary = RARITY[rar]
	var legend := rar == "legend"
	var q: Array = QUIRKS[quirk]
	var big := r.randf()
	var much := 0.5 + 0.5 * big
	var lean: Array = made[3]
	var over := tier + (1 if legend else 0)
	var damage := norm(fam, "damage", over) * r.randf_range(grade.damage[0], grade.damage[1]) * float(lean[0]) * (1.0 + (float(q[4]) - 1.0) * much)
	var lock := clampf(norm(fam, "lock", tier) * r.randf_range(0.97, 1.03) * float(lean[1]) * (1.0 + (float(q[5]) - 1.0) * much), 0.115, 0.5)
	# The ladder holds: a second's cutting never passes the tier above's, a legend's by a tenth at most.
	damage = minf(damage, lock * pace(fam, tier + 1) * (1.1 if legend else 1.0))
	var row := {"tier": tier, "family": fam, "element": el, "damage": snappedf(damage, 0.01), "lock": snappedf(lock, 0.005),
		"window": snappedf(clampf(norm(fam, "window", tier) + r.randf_range(-0.01, 0.01) + float(lean[2]) + float(q[6]) * much, -0.07, 0.09), 0.005),
		"break_mult": snappedf(maxf(norm(fam, "break_mult", tier) * r.randf_range(0.96, 1.06) * float(lean[3]) * (1.0 + (float(q[7]) - 1.0) * much), 0.6), 0.05),
		"price": roundi(PRICE[tier - 1] * float(grade.price) * r.randf_range(0.9, 1.1)), "rarity": rar, "forged": true, "school": who, "quirk": quirk, "ranks": grade.ranks,
		"size": snappedf(lerpf(q[2], q[3], big) * r.randf_range(0.97, 1.05) * (1.1 if legend else 1.0), 0.01), "like": like(fam, tier, who, el)}
	if r.randf() < float(TRAIT.get(rar, 0.0)):
		row["trait"] = Tune.TRAITS.keys()[r.randi() % Tune.TRAITS.size()]
	row.procs = _roll_procs(r, fam, grade)
	var noun: String = (made[4][fam] as String).get_slice("/", r.randi() % 2)
	row.model = _model(who, fam, tier, noun)
	row.noun = noun.get_slice("=", 0)
	row.name = _name(r, row)
	_dye(row)
	return row


static func quirks_of(fam: String) -> Array:
	return QUIRKS.keys().filter(func(k): return QUIRKS[k][1] == "" or fam in str(QUIRKS[k][1]).split(" "))


static func _luck(from: String, level: int) -> Array:
	var out: Array = (LUCK[from] as Array).duplicate()
	for i in [3, 4]:
		out[i] *= 1.0 + level / 25.0
	return out


## An index, by weight.
static func _pick(r: RandomNumberGenerator, weights: Array) -> int:
	var x := r.randf() * float(weights.reduce(func(a, b): return a + b))
	for i in weights.size():
		x -= float(weights[i])
		if x < 0.0:
			return i
	return weights.size() - 1


## What a family's weapons in items.json have for `key` at a tier: the straight line through them, so a tier with none has
## its number too and one odd weapon does not bend a rung. A family with none there yet stands between greatsword and polearm.
static var _norms := {}
static func norm(fam: String, key: String, tier: int) -> float:
	if not _norms.has(fam + key):
		var n := 0.0
		var sx := 0.0
		var sy := 0.0
		var sxx := 0.0
		var sxy := 0.0
		for w: Dictionary in Content.dict("items", "weapons").values():
			if w.family == fam and not w.get("one_off", false):  # a painted piece (theme sumi) sets no measure
				var x := float(w.tier)
				n += 1.0
				sx += x
				sy += float(w[key])
				sxx += x * x
				sxy += x * float(w[key])
		var bend := n * sxx - sx * sx
		if bend > 0.0:
			var slope := (n * sxy - sx * sy) / bend
			_norms[fam + key] = [(sy - slope * sx) / n, slope]
		else:
			_norms[fam + key] = [0.5 * (norm("greatsword", key, 0) + norm("polearm", key, 0)), 0.5 * (norm("greatsword", key, 1) - norm("greatsword", key, 0) + norm("polearm", key, 1) - norm("polearm", key, 0))]
	return float(_norms[fam + key][0]) + float(_norms[fam + key][1]) * tier


## Damage by the second of a family's plain weapon at a tier.
static func pace(fam: String, tier: int) -> float:
	return norm(fam, "damage", tier) / norm(fam, "lock", mini(tier, 5))


## The weapon of items.json that stands in for it: the same family (a halberd for one with none there), then the nearest
## tier, the same school, the same element.
static func like(fam: String, tier: int, who: String, el: String) -> String:
	var best := "moon_reaper"
	var least := INF
	var table := Content.dict("items", "weapons")
	for id: String in table:
		var w: Dictionary = table[id]
		if w.family == fam and not w.get("one_off", false):
			var far := absf(float(w.tier) - tier) - (0.7 if str(w.get("theme", "")) == who else 0.0) - (0.4 if w.element == el else 0.0)
			if far < least:
				least = far
				best = id
	return best


static func _model(who: String, fam: String, tier: int, noun: String) -> String:
	if noun.contains("="):
		return noun.get_slice("=", 1)
	if who in HALLS:
		return who + "_" + fam
	if fam == "chain":
		return "kusarigama"
	return "scythe" if fam == "scythe" else "%s_t%d" % [fam, tier]


const HALLS := ["still_water", "root_court", "lantern_vault", "hollow_drum", "paper_keep", "twelve", "glass_kiln"]


## Its colours: the school's, and the element's on what glows and on the cord. Not saved: made again from the school.
static func _dye(row: Dictionary) -> void:
	var cols: PackedStringArray = str(SCHOOLS[row.school][2]).split(" ")
	if row.element != "":
		cols[6] = (Items.ELEMENT_COLORS[row.element] as Color).to_html(false).to_upper()
		cols[7] = cols[6]
	row["dyes"] = {}
	for i in DYED.size():
		for swatch: String in DYED[i]:
			row.dyes[swatch] = cols[i]


# ---------------------------------------------------------------- procs (procs.gd; none until it is there)

## A robot's stand-in for procs.gd: id to {name, prefix, families, weight}.
static var test_procs := {}


static func _procs() -> GDScript:
	return load(PROCS) as GDScript if ResourceLoader.exists(PROCS) and test_procs.is_empty() else null


static func proc_table() -> Dictionary:
	var p := _procs()
	return test_procs if p == null else p.get_script_constant_map().get("TABLE", {})


static func procs_for(fam: String) -> Array:
	var p := _procs()
	return test_procs.keys().filter(func(k): return (test_procs[k].families as Array).is_empty() or fam in test_procs[k].families) if p == null else p.call(&"ids_for", fam)


static func proc_text(p: Dictionary) -> String:
	var s := _procs()
	return "%s  •  %s" % [proc_name(p), s.call(&"text", p.id, int(p.rank))] if s != null else proc_name(p)


static func proc_name(p: Dictionary) -> String:
	return "%s %s" % [(proc_table().get(p.id, {}) as Dictionary).get("name", str(p.id).capitalize()), ["I", "II", "III"][clampi(int(p.rank), 1, 3) - 1]]


static func _roll_procs(r: RandomNumberGenerator, fam: String, grade: Dictionary) -> Array:
	var ids := procs_for(fam)
	var table := proc_table()
	var out: Array = []
	for i in r.randi_range(grade.procs[0], grade.procs[1]):
		if ids.is_empty():
			break
		var k := _pick(r, ids.map(func(id): return table[id].get("weight", 1.0)))
		out.append({"id": ids[k], "rank": r.randi_range(grade.rank[0], grade.rank[1])})
		ids = ids.slice(0, k) + ids.slice(k + 1)
	return out


# ---------------------------------------------------------------- names

## No word of one part is in the other (small words may be).
static func _apart(a: String, b: String) -> bool:
	var had := a.to_lower().replace("-", " ").split(" ")
	for w in b.to_lower().replace("-", " ").split(" "):
		if w in had and w not in ["of", "the", "that"]:
			return false
	return true


## A first word from its quirk or a proc (a plain one when it has neither), what its school calls such a weapon, and a legend's title.
static func _name(r: RandomNumberGenerator, row: Dictionary) -> String:
	var first: Array = []
	if row.quirk != "":
		var words := str(QUIRKS[row.quirk][8]).split("/")
		first.append(words[r.randi() % words.size()])
	for p: Dictionary in row.procs:
		first.append(str(proc_table()[p.id].get("prefix", "")))
	if first.size() > 1 and r.randf() < 0.5:
		first.append(first.pop_front())
	first.append(PLAIN[r.randi() % PLAIN.size()])
	first = first.filter(func(w): return w != "" and _apart(w, row.noun))
	var name_: String = "%s %s" % [first[0], row.noun] if not first.is_empty() else row.noun
	return _titled(name_, row.noun, r.randi()) if row.rarity == "legend" else name_


static func _titled(name_: String, noun: String, n: int) -> String:
	var fit := TITLES.filter(func(t): return _apart(t, name_))
	var whole: String = "%s %s" % [name_, fit[n % fit.size()]]
	return whole if whole.length() <= NAME_MOST else "%s %s" % [noun, fit[n % fit.size()]]


## What the slip says under its numbers: who made it and what they did to it, then each proc.
static func lines(row: Dictionary) -> Array:
	var q: Array = QUIRKS.get(row.get("quirk", ""), QUIRKS[""])
	return ["%s work%s" % [SCHOOLS[row.school][0], ".  %s: %s." % [str(row.quirk).capitalize().replace(" ", "-") if row.quirk != "basket" else "Basket hilt", q[9]] if q[9] != "" else "."]] + (row.procs as Array).map(proc_text)


# ---------------------------------------------------------------- what the hero keeps

static func row_of(id: String) -> Dictionary:
	return Items.WEAPONS.get(id, {})


## Known to the game from now on (it lies on the ground, or the smith has it), not yet the hero's.
static func register(id: String, row: Dictionary) -> void:
	_dye(row)
	Items.WEAPONS[id] = row


static func _keep(id: String) -> void:
	var row := row_of(id).duplicate(true)
	row.erase("dyes")
	Run.data.forged[id] = row


## A save was read: its weapons are weapons again. What cannot be one (a family or a school this build does not have) goes.
static func load_save() -> void:
	for id: String in (Run.data.forged as Dictionary).keys():
		var row: Variant = Run.data.forged[id]
		if not (row is Dictionary and row.has_all(FULL) and row.get("procs") is Array and Items.FAMILIES.has(row.family) and SCHOOLS.has(row.get("school")) and RARITY.has(row.rarity)
				and QUIRKS.has(row.get("quirk")) and (row.element == "" or Items.ELEMENT_COLORS.has(row.element)) and Run.data.inventory.has(id)):
			Run.data.forged.erase(id)
			continue
		for k in ["tier", "price", "ranks"]:
			row[k] = int(row[k])
		for p: Dictionary in row.procs:
			p.rank = int(p.rank)
		register(id, row.duplicate(true))


## The same for the armour of a save (`wrought`; arms_wear.gd makes it, and may not be here yet).
static func load_worn() -> void:
	for id: String in (Run.data.wrought as Dictionary).keys():
		var row: Variant = Run.data.wrought[id]
		if not (row is Dictionary and row.has_all(["slot", "name", "tier", "price", "rarity", "like", "noun", "school", "quirk", "element"]) and SCHOOLS.has(row.school) and RARITY.has(row.rarity)
				and Items.EFFECT_NAMES.has(row.get("effect", "steady")) and Items.ARMOUR.has(row.like) and Run.data.inventory.has(id)):
			Run.data.wrought.erase(id)
		else:
			Items.ARMOUR[id] = row.duplicate(true)
			_dye(Items.ARMOUR[id])


## Found or bought: into the bag. With CAP kept already the cheapest that is neither worn, fused nor honed makes room, if
## it is worth less than the find; else the find is sold. Returns what to say.
static func take(id: String) -> String:
	var row := row_of(id)
	var said := ""
	if Run.data.inventory.has(id):
		return ""
	if kept().size() >= CAP:
		var idle := kept().filter(func(k): return k != Run.data.equipped.weapon and Run.upgrade_level(k) == 0 and Run.edge(k) == 0)
		idle.sort_custom(func(a, b): return int(row_of(a).price) < int(row_of(b).price))
		if idle.is_empty() or int(row_of(idle[0]).price) >= int(row.price):
			var g := Items.worth(id)
			Run.data.gold += g
			return "%s: no room, sold  +%d garlic" % [row.name, g]
		said = "\nNo room: %s sold  +%d garlic" % [row_of(idle[0]).name, Items.worth(idle[0])]
		Run.sell(idle[0])
	Run.data.inventory.append(id)
	_keep(id)
	return "+ %s%s" % [row.name, said]


static func kept() -> Array:
	return (Run.data.forged as Dictionary).keys()


## The smith's blades of the day: three from the date and the hero's rung, without those bought already.
static func today() -> Array:
	var day := 44 if Run.args_ask(["--autoplay=", "--pin=", "--golden="]) else int(Time.get_unix_time_from_system() / 86400.0)
	var out: Array = []
	for i in 3:
		var n := hash("smith %d %d" % [day, i])
		var id := id_of(n)
		if not Run.data.inventory.has(id):
			register(id, forge(n, Run.skill("blade"), {"from": "smith"}))
			out.append(id)
	return out


# ---------------------------------------------------------------- fusing

## What can be fed into it: the hero's others of its family, the cheapest first.
static func feeds(id: String) -> Array:
	var out := kept().filter(func(k): return k != id and k != Run.data.equipped.weapon and row_of(k).family == row_of(id).family)
	out.sort_custom(func(a, b): return int(row_of(a).price) < int(row_of(b).price))
	return out


## The ways to fuse `feed` into `id`, the best first: [what the slip says, the procs it has after]. One proc both have goes
## up a rank, or one of the fed weapon's comes over (in place of one of its own when it holds no more), or none does.
static func choices(id: String, feed: String) -> Array:
	var own: Array = row_of(id).procs
	var full: bool = own.size() >= int(RARITY[row_of(id).rarity].holds)
	var out: Array = []
	var swaps: Array = []
	for p: Dictionary in row_of(feed).procs:
		var at := own.find_custom(func(o): return o.id == p.id)
		if at >= 0:
			if int(own[at].rank) < 3:
				var up := own.duplicate(true)
				up[at].rank += 1
				out.push_front(["%s grows" % proc_name(up[at]), up])
		elif not full:
			out.append(["Takes %s" % proc_name(p), own.duplicate(true) + [p.duplicate()]])
		else:
			for i in own.size():
				var swap := own.duplicate(true)
				swap[i] = p.duplicate()
				swaps.append(["%s for %s" % [proc_name(p), proc_name(own[i])], swap])
	return out + [["Keeps its own" if not own.is_empty() else "A rank, no more", own.duplicate(true)]] + swaps


## `feed` is gone and `id` is a rank up, with the procs of that choice; at a rank of STEPS it is a rarity better too.
static func fuse(id: String, feed: String, choice: int) -> String:
	var row := row_of(id)
	row.procs = choices(id, feed)[choice][1]
	var lvl := Run.upgrade_level(id) + 1
	Run.data.upgrades[id] = lvl
	Run.drop_item(feed)
	var note := "%s +%d, kept for good" % [row.name, lvl]
	if lvl in STEPS and row.rarity != "legend":
		var was: Dictionary = RARITY[row.rarity]
		row.rarity = GRADES[GRADES.find(row.rarity) + 1]
		var now: Dictionary = RARITY[row.rarity]
		row.ranks = now.ranks
		row.price = roundi(float(row.price) * float(now.price) / float(was.price))
		if row.rarity == "legend":
			row.name = _titled(row.name, row.noun, hash(id))
		note += "  •  Now %s" % row.rarity
	_keep(id)
	return note


# ---------------------------------------------------------------- re-forging (docs/ARMS.md, "Re-forging")

## Garlic at the smith for a new quirk or new procs: `base` and a share of the piece's price, dearer each time up to `most` times.
const RECAST := {base = 150, share = 0.1, most = 10}
## What stands beside the old piece until the player takes one of the two: its row under the piece's id with this after it.
const OFFER := "~"


static func recast_price(id: String) -> int:
	var row := row_of(id) if not id.begins_with("f_w") else Items.info(id)
	return int(float(RECAST.base) + float(RECAST.share) * int(row.price)) * mini(int(row.get("recasts", 0)) + 1, int(RECAST.most))


## The same weapon with another quirk (`what` "quirk"), or with as many other procs at the ranks its own have ("procs"). The same
## answer for the same piece and time, so nothing is won by loading the save again.
static func recast(id: String, what: String) -> Dictionary:
	var row := row_of(id).duplicate(true)
	var n := int(row.get("recasts", 0))
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d %s" % [id, n, what])
	if what == "quirk":
		_quirk(r, row)
	else:
		var own: Array = row.procs
		var had := own.map(func(p): return p.id)
		var table := proc_table()
		var ids := procs_for(row.family)
		var fresh := ids.filter(func(k): return not had.has(k))
		ids = fresh if fresh.size() >= own.size() else ids.duplicate()
		var out: Array = []
		for p: Dictionary in own:
			var k := _pick(r, ids.map(func(k2): return table[k2].get("weight", 1.0)))
			out.append({"id": ids[k], "rank": int(p.rank)})
			ids.remove_at(k)
		row.procs = out
	row.recasts = n + 1
	var noun := str(row.noun)
	var at := str(row.name).find(noun)
	var tail := str(row.name).substr(at + noun.length()) if at >= 0 else ""  # a legend keeps its title
	var plain := row.duplicate()
	plain.rarity = "rare"
	row.name = _name(r, plain) + tail
	if str(row.name).length() > NAME_MOST:
		row.name = noun + tail
	return row


## Its quirk's part of the numbers is taken out (`plain` keeps what is left, so the next time starts from the same) and another's put in.
static func _quirk(r: RandomNumberGenerator, row: Dictionary) -> void:
	var q: Array = QUIRKS[row.quirk]
	if not row.has("plain"):
		var big := clampf((float(row.size) / 1.01 / (1.1 if row.rarity == "legend" else 1.0) - float(q[2])) / (float(q[3]) - float(q[2])), 0.0, 1.0) if float(q[3]) > float(q[2]) else 0.5
		var was := 0.5 + 0.5 * big
		row.plain = {"damage": float(row.damage) / (1.0 + (float(q[4]) - 1.0) * was), "lock": float(row.lock) / (1.0 + (float(q[5]) - 1.0) * was),
			"window": float(row.window) - float(q[6]) * was, "break_mult": float(row.break_mult) / (1.0 + (float(q[7]) - 1.0) * was)}
	var can := quirks_of(row.family).filter(func(k): return k != "" and k != row.quirk)
	row.quirk = can[_pick(r, can.map(func(k): return QUIRKS[k][0]))]
	q = QUIRKS[row.quirk]
	var size := r.randf()
	var much := 0.5 + 0.5 * size
	var from: Dictionary = row.plain
	var legend: bool = row.rarity == "legend"
	row.lock = snappedf(clampf(float(from.lock) * (1.0 + (float(q[5]) - 1.0) * much), 0.115, 0.5), 0.005)
	row.damage = snappedf(minf(float(from.damage) * (1.0 + (float(q[4]) - 1.0) * much), float(row.lock) * pace(row.family, int(row.tier) + 1) * (1.1 if legend else 1.0)), 0.01)
	row.window = snappedf(clampf(float(from.window) + float(q[6]) * much, -0.07, 0.09), 0.005)
	row.break_mult = snappedf(maxf(float(from.break_mult) * (1.0 + (float(q[7]) - 1.0) * much), 0.6), 0.05)
	row.size = snappedf(lerpf(q[2], q[3], size) * r.randf_range(0.97, 1.05) * (1.1 if legend else 1.0), 0.01)


## Paid for: what the smith offers for `id` waits beside it, in the save too (`settings.recast`), till one of them is taken. One offer
## waits at a time. The caller saves.
static func offer(id: String, what: String) -> void:
	var m := Run.maker(id)
	var row: Dictionary = m.recast(id, what)
	m.row_of(id)["recasts"] = row.recasts  # dearer from now on, whichever is taken
	m._keep(id)
	_unoffer()
	row.erase("dyes")
	Run.data.settings["recast"] = {"id": id, "row": row}
	offered(id)


## Whether an offer waits for this piece; from here on `id~` is a piece like any other to look at.
static func offered(id: String) -> bool:
	var o: Variant = Run.data.settings.get("recast")
	if not (o is Dictionary and o.get("id") == id and o.get("row") is Dictionary):
		return false
	if not Items.exists(id + OFFER):
		var row: Dictionary = o.row.duplicate(true)
		for k in ["tier", "price", "ranks", "recasts", "rank"]:
			if row.has(k):
				row[k] = int(row[k])
		for p: Dictionary in row.get("procs", []):
			p.rank = int(p.rank)
		Run.maker(id).register(id + OFFER, row)
	return true


static func _unoffer() -> void:
	var o: Variant = Run.data.settings.get("recast")
	if o is Dictionary:
		Items.WEAPONS.erase(str(o.get("id", "")) + OFFER)
		Items.ARMOUR.erase(str(o.get("id", "")) + OFFER)
	Run.data.settings.erase("recast")


## The old one is kept, or the offer takes its place. What to say.
static func settle(id: String, take_new: bool) -> String:
	var m := Run.maker(id)
	if take_new and offered(id):
		var row: Dictionary = m.row_of(id + OFFER).duplicate(true)
		m.register(id, row)
		m._keep(id)
	_unoffer()
	Run.save()
	return "%s it is." % m.row_of(id).name if take_new else "The old one, then. %s." % m.row_of(id).name
