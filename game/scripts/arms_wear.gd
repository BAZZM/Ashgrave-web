extends RefCounted
## Generated armour, rules alone (docs/ARMS.md, "Armour"): forge() makes a helm, a body armour or a shield from a seed and a level: one of
## items.json's own pieces of that tier (its look and its numbers), the school that made it (arms.gd SCHOOLS), a rarity, a quirk
## and one of the armour effects of Tune.EFFECTS. Two or three pieces of one school worn together give that school's bonus (SETS).
## In the east's pack (tools/build.py EAST_FILES): Run.wear() loads it once that is here and gives null until then. What a save
## holds (key `wrought`, id to row) is armour again without it (arms.gd `load_worn`).

const Arms := preload("res://scripts/arms.gd")
const Tune := preload("res://scripts/combat_tune.gd")
const Rules := preload("res://scripts/combat_rules.gd")

const SLOTS := ["helm", "armour", "shield"]
## How many the hero can keep, apart from the weapons.
const CAP := 24
## The chance of a piece from each, beside loot.gd ARMS.
const ODDS := {foe = 0.04, elite = 0.18, boss = 0.5, chest = 0.12, hall_foe = 0.015}
## Garlic at each tier, before the rarity's share.
const PRICE := [250, 550, 800, 1400, 2500]
## By rarity: its numbers against the piece it is made from, and the rank its effect starts at (0: none). Last ranks and prices are arms.gd RARITY's.
const GRADE := {"common": [0.85, 0.92, 0], "uncommon": [0.9, 0.97, 1], "rare": [0.94, 1.0, 1], "epic": [0.97, 1.03, 2], "legend": [1.0, 1.06, 2]}
## No defence, health or shield passes the tier's best fixed piece by more than this: with five ranks a legend is then 14% past it with its two.
const MOST := {"legend": 1.06}
## An epic or a legend is worth finding whatever it is made from: what its base has of a stat counts as no less than this share of
## the tier's best fixed piece (a hall's own bases are weaker than the Shogun's; a rare on a strong base beat a legend on a weak one).
const LEAST := {"epic": 0.92, "legend": 0.98}

## What the maker did to it: how likely, words for its name, what the slip says, then what it does: a stat times this, `+stat` added,
## an effect of Tune.EFFECTS added (`fx`).
const QUIRKS := {
	"": [30, "", "", {}],
	"overbuilt": [10, "Overbuilt/Belt-and-Braces", "thicker everywhere, dodges refill slower", {"def": 1.12, "hp": 1.1, "shield": 1.1, "dodge_regen": 0.9}],
	"airy": [10, "Airy/Mostly-Holes", "light, dodges refill faster", {"def": 0.86, "dodge_regen": 1.12}],
	"quilted": [8, "Quilted/Oven-Gloved", "5% off fire blows, a little thinner", {"def": 0.94, "fx": ["fire_ward", 0.05]}],
	"fur_lined": [8, "Fur-Lined/Cosy", "5% off frost blows, a little thinner", {"def": 0.94, "fx": ["frost_ward", 0.05]}],
	"clear_sighted": [8, "Clear-Sighted/Squint-Proof", "a wider parry, thinner metal", {"def": 0.92, "+window": 0.01}],
	"roomy": [9, "Roomy/Hand-Me-Down", "room for more of you: health up, defence down", {"def": 0.9, "hp": 1.15, "+hp": 3.0}],
	"jangling": [7, "Jangling/Be-Belled", "everyone hears you coming: surge fills faster", {"def": 0.93, "surge": 1.05}],
	"moth_eaten": [6, "Moth-Eaten/Much-Darned", "full of holes, its effect a rank higher", {"def": 0.8, "hp": 0.85, "shield": 0.85, "rank": 1}],
}
## An effect's word for a name.
const FIRST := {"mending": "Kindly", "fire_ward": "Fireproof", "frost_ward": "Snowproof", "thorns": "Prickly", "steady": "Steadfast", "mirror": "Cheeky", "double": "Twice-Folded"}

## By school: stout work or light (seven times in ten); the effect it favours (half the time); what it calls a helm, an armour and a
## shield, `stout/light`; then its bonus: a stat or an effect, percent with two pieces and with three, and what three pieces and the
## same school's blade in hand add.
const SETS := {
	"still_water": [false, "mending", "Weir Helm/Rain Hat", "Lock-Keeper's Coat/Wading Robe", "Sluice Board/Lily Leaf", ["dodge_regen", 4, 7, "chill", 8]],
	"root_court": [false, "thorns", "Stump Helm/Acorn Cup", "Bark Barrel/Leaf Coat", "Gatepost/Toadstool", ["thorns", 3, 6, "snare", 5]],
	"lantern_vault": [true, "fire_ward", "Lamp Helm/Candle Snuffer", "Stoker's Coat/Moth Robe", "Oven Door/Lampshade", ["fire_ward", 4, 7, "burn", 7]],
	"hollow_drum": [true, "steady", "Kettle Helm/Drummer's Cap", "Thunder Coat/Marching Wraps", "Big Skin/Tambourine", ["steady", 4, 7, "shock", 7]],
	"paper_keep": [false, "double", "Hardback Helm/Folded Hat", "Bound Volume/Loose Leaves", "Filing Cabinet/Blotter", ["surge_rate", 4, 7, "bleed", 3]],
	"twelve": [true, "frost_ward", "Boulder Hat/Flat Cap", "Dry Stone Coat/Gravel Shirt", "Doorstep/Roof Slate", ["defence", 4, 7, "quake", 6]],
	"glass_kiln": [false, "mirror", "Fishbowl/Smoked Visor", "Bottle Coat/Glazed Robe", "Shop Window/Hand Mirror", ["mirror", 4, 7, "keen", 5]],
	"bagside": [true, "steady", "Iron Bucket/Work Cap", "Boiler Suit/Good Apron", "Dustbin Lid/Skillet", ["max_hp", 3, 5, "damage", 3]],
	"crow_wood": [false, "double", "Beak Helm/Crow Hood", "Rook Coat/Feather Cloak", "Big Nest/Tail Fan", ["parry_window", 2, 4, "slash_lock", 3]],
	"big_lads": [true, "thorns", "Cooking Pot/Sweatband", "Beer Barrel/String Vest", "Barn Door/Tea Tray", ["break_mult", 4, 7, "damage", 4]],
	"bell_sisters": [true, "mending", "Bell Helm/Wimple", "Belfry Coat/Novice's Habit", "Dinner Gong/Hand Cymbal", ["mending", 1.2, 2.4, "surge_rate", 6]],
	"night_ferry": [false, "frost_ward", "Harbour Helm/Sou'wester", "Keel Coat/Oilskins", "Hatch Cover/Porthole", ["ranged_mult", 4, 7, "frost_ward", 7]],
}
## A bonus in words, after its percent.
const WORDS := {"dodge_regen": "dodge refill speed", "surge_rate": "surge speed", "defence": "defence", "max_hp": "health", "parry_window": "parry window", "break_mult": "guard breaking",
	"ranged_mult": "arrow damage", "damage": "damage", "slash_lock": "cutting speed", "mending": "health a minute", "chill": "chill (frost blades)", "burn": "burn (ember blades)",
	"shock": "parry bolts (storm blades)", "bleed": "bleed", "quake": "guard breaking", "keen": "to broken guards", "snare": "longer openings", "thorns": "thorns",
	"steady": "guard saved", "mirror": "mirrored by a perfect parry", "fire_ward": "ward from fire", "frost_ward": "ward from frost"}


# ---------------------------------------------------------------- making one

static func id_of(seed_: int) -> String:
	return "f_w%08x" % (seed_ & 0xffffffff)


## The piece of this seed at this level. `opts`: `from` (a key of Arms.LUCK), or a part named outright: slot, school, rarity, quirk, effect.
static func forge(seed_: int, level: int, opts := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = (seed_ & 0xffffffff) * 211 + level
	var tier := maxi((Items.LADDER.levels as Array).rfind_custom(func(l): return int(l) <= level), 0) + 1
	# Every part is drawn, named or not, so naming one leaves the others as they were.
	var rar: String = Arms.GRADES[Arms._pick(r, Arms._luck(str(opts.get("from", "foe")), level))]
	rar = opts.get("rarity", rar)
	var slot: String = SLOTS[r.randi() % 3]
	slot = opts.get("slot", slot)
	var who: String = SETS.keys()[r.randi() % SETS.size()]
	who = opts.get("school", who)
	var quirk: String = QUIRKS.keys()[Arms._pick(r, QUIRKS.values().map(func(q): return q[0]))]
	quirk = opts.get("quirk", quirk)
	var made: Array = SETS[who]
	var what: String = FIRST.keys()[r.randi() % FIRST.size()]
	what = made[1] if r.randf() < 0.5 else what
	what = opts.get("effect", what)
	var stout: bool = made[0] == (r.randf() < 0.7)
	var like := _base(r.randi(), slot, tier, stout, who)
	var from: Dictionary = Items.ARMOUR[like]
	var q: Dictionary = QUIRKS[quirk][3]
	var much := r.randf_range(GRADE[rar][0], GRADE[rar][1])
	var row := {"tier": tier, "slot": slot, "set": "", "element": "", "rarity": rar, "forged": true, "school": who, "quirk": quirk, "like": like,
		"ranks": Arms.RARITY[rar].ranks, "price": roundi(PRICE[tier - 1] * float(Arms.RARITY[rar].price) * r.randf_range(0.9, 1.1))}
	for k: String in ["def", "hp", "shield"]:
		var add := float(q.get("+" + k, 0.0)) * tier
		var had := float(from.get(k, 0))
		had = maxf(had, best(slot, tier, k) * float(LEAST.get(rar, 0.0))) if had > 0.0 else 0.0
		var n := minf(had * much * float(q.get(k, 1.0)) + add, maxf(best(slot, tier, k) * float(MOST.get(rar, 1.0)), add))
		if n > 0.0:
			row[k] = snappedf(n, 0.1)
	for k: String in ["dodge", "dodge_regen", "window", "perfect_block"]:
		if from.has(k):
			row[k] = from[k]
	if q.has("dodge_regen"):
		row.dodge_regen = snappedf(float(row.get("dodge_regen", 1.0)) * float(q.dodge_regen), 0.01)
	if q.has("+window"):
		row.window = float(row.get("window", 0.0)) + float(q["+window"])
	if q.has("surge"):
		row.surge = q.surge
	if int(GRADE[rar][2]) > 0:
		row.effect = what
		row.rank = int(GRADE[rar][2]) + int(q.get("rank", 0))
	row.noun = (made[2 + SLOTS.find(slot)] as String).get_slice("/", 0 if _stout(from) else 1)
	var first: Array = [_word(r, str(QUIRKS[quirk][1])), FIRST.get(row.get("effect", ""), "")]
	if r.randf() < 0.5:
		first.reverse()
	first.append(Arms.PLAIN[r.randi() % Arms.PLAIN.size()])
	first = first.filter(func(w): return w != "" and Arms._apart(w, row.noun))
	row.name = "%s %s" % [first[0], row.noun]
	if rar == "legend":
		row.name = Arms._titled(row.name, row.noun, r.randi())
	return row


static func _word(r: RandomNumberGenerator, words: String) -> String:
	return words.get_slice("/", r.randi() % 2)


## Heavy work, like the Warden's; else light, like the Duelist's.
static func _stout(row: Dictionary) -> bool:
	var id := str(row.get("set", ""))
	return str((Items.SETS.get(id, {}) as Dictionary).get("like", id)) != "duelist"


## The game's own pieces of a slot and tier; not a `one_off` (Mac's glasses), which nothing else is made in the shape of.
static func _fixed(slot: String, tier: int) -> Array:
	var all := Content.dict("items", "armour")
	return all.keys().filter(func(k): return all[k].slot == slot and int(all[k].get("tier", 0)) == tier and not all[k].get("one_off", false))


## The piece it is made from: of its slot and tier and as heavy as asked where the tier has one; a hall's own school takes the hall's when that is one.
static func _base(n: int, slot: String, tier: int, stout: bool, who: String) -> String:
	var all := _fixed(slot, tier)
	var fit := all.filter(func(k): return _stout(Items.ARMOUR[k]) == stout)
	fit = all if fit.is_empty() else fit
	var own := fit.filter(func(k): return Items.theme(k) == who)
	return (fit if own.is_empty() else own)[n % (fit if own.is_empty() else own).size()]


## The most any fixed piece of that slot and tier has of a stat.
static func best(slot: String, tier: int, key: String) -> float:
	return _fixed(slot, tier).reduce(func(a, k): return maxf(a, float(Items.ARMOUR[k].get(key, 0))), 0.0)


# ---------------------------------------------------------------- worn together

## How many worn pieces are this school's, and whether its blade is in hand (a hall's fixed blades count).
static func worn_of(who: String) -> Array:
	var w := Items.info(str(Run.data.equipped.weapon))
	return [SLOTS.filter(func(s): return Items.info(str(Run.data.equipped[s])).get("school", "") == who).size(), str(w.get("school", w.get("theme", ""))) == who]


## What the quirks and the schools add to Run.stats(); never asked for against another player.
static var _said := ""
static func add_to(st: Dictionary) -> void:
	var seen := {}
	for s: String in SLOTS:
		var row := Items.info(str(Run.data.equipped[s]))
		if not SETS.has(row.get("school")):
			continue
		var fx: Array = QUIRKS.get(row.quirk, QUIRKS[""])[3].get("fx", [])
		if not fx.is_empty():
			st.fx[fx[0]] = Rules.effect_sum(fx[0], float(st.fx.get(fx[0], 0.0)), fx[1])
		seen[row.school] = true
	for who: String in seen:
		var n: Array = worn_of(who)
		var b: Array = SETS[who][5]
		if n[0] < 2:
			continue
		_give(st, b[0], b[n[0] - 1])
		if n[0] == 3 and n[1]:
			_give(st, b[3], b[4])
		var say := "WEARSET %s %d/3 blade=%s %s +%s%%" % [who, n[0], n[1], b[0], b[n[0] - 1]]
		if say != _said and Run.args_ask(["--forge-wear="]):
			_said = say
			print(say)


static func _give(st: Dictionary, what: String, percent: float) -> void:
	if st.has(what):
		st[what] *= 1.0 - percent * 0.01 if what == "slash_lock" else 1.0 + percent * 0.01
		return
	var v: float = percent * float({"mending": 1.0 / 6000.0, "chill": 0.05}.get(what, 0.01))
	v = Rules.effect_sum(what, float(st.fx.get(what, 0.0)), v)
	st.fx[what] = minf(v, float(Tune.PROC.most.bleed)) if what == "bleed" else v


## What the slip says under its numbers: who made it and what they did to it, then its effect and what its school's pieces do together.
static func lines(row: Dictionary) -> Array:
	var who: String = Arms.SCHOOLS[row.school][0]
	var q: Array = QUIRKS.get(row.quirk, QUIRKS[""])
	var b: Array = SETS[row.school][5]
	var n: Array = worn_of(row.school)
	var id: Variant = Items.ARMOUR.find_key(row)
	var does: Array = [Items.effect_text(id, Run.upgrade_level(id) + 1)] if row.has("effect") and id != null else []
	return ["%s work.%s" % [who, "  %s: %s." % [str(row.quirk).capitalize().replace(" ", "-"), q[2]] if q[2] != "" else ""]] + does + [
		"%s %d/3:  two, +%s%% %s;  three, +%s%%." % [who, n[0], b[1], WORDS[b[0]], b[2]],
		"Three and their own blade: +%s%% %s.%s" % [b[4], WORDS[b[3]], "  In hand now." if n[0] == 3 and n[1] else ""]]


# ---------------------------------------------------------------- what the hero keeps

static func row_of(id: String) -> Dictionary:
	return Items.ARMOUR.get(id, {})


static func register(id: String, row: Dictionary) -> void:
	Arms._dye(row)
	Items.ARMOUR[id] = row


static func _keep(id: String) -> void:
	var row := row_of(id).duplicate(true)
	row.erase("dyes")
	Run.data.wrought[id] = row


static func kept() -> Array:
	return (Run.data.wrought as Dictionary).keys()


static func _cheap(ids: Array) -> Array:
	ids.sort_custom(func(a, b): return int(row_of(a).price) < int(row_of(b).price))
	return ids


## Found or bought: as arms.gd `take`, with a CAP of its own.
static func take(id: String) -> String:
	var row := row_of(id)
	var said := ""
	if Run.data.inventory.has(id):
		return ""
	if kept().size() >= CAP:
		var idle := _cheap(kept().filter(func(k): return not Run.data.equipped.values().has(k) and Run.upgrade_level(k) == 0))
		if idle.is_empty() or int(row_of(idle[0]).price) >= int(row.price):
			var g := Items.worth(id)
			Run.data.gold += g
			return "%s: no room, sold  +%d garlic" % [row.name, g]
		said = "\nNo room: %s sold  +%d garlic" % [row_of(idle[0]).name, Items.worth(idle[0])]
		Run.sell(idle[0])
	Run.data.inventory.append(id)
	_keep(id)
	return "+ %s%s" % [row.name, said]


## The smith's armour of the day: two pieces from the date and the hero's Guard, without those bought already.
static func today() -> Array:
	var day := 44 if Run.args_ask(["--autoplay=", "--pin=", "--golden="]) else int(Time.get_unix_time_from_system() / 86400.0)
	var out: Array = []
	for i in 2:
		var n := hash("armourer %d %d" % [day, i])
		var id := id_of(n)
		if not Run.data.inventory.has(id):
			register(id, forge(n, Run.skill("guard"), {"from": "smith"}))
			out.append(id)
	return out


## Perhaps a piece from a foe or a chest: [] or its drop (loot.gd). On dice of its own, so what else drops for a seed is as it was.
static var _rng: RandomNumberGenerator
static func roll(from: String, level: int) -> Array:
	if _rng == null:
		_rng = Run.Loot._dice()
	if _rng.randf() >= float(ODDS[from]):
		return []
	var n := _rng.randi()
	var id := id_of(n)
	if Items.exists(id):
		return []
	register(id, forge(n, level, {"from": from.trim_prefix("hall_")}))
	return [{"id": id, "n": 1, "rarity": row_of(id).rarity}]


# ---------------------------------------------------------------- fusing

## What can be fed into it: the hero's others of its slot, the cheapest first.
static func feeds(id: String) -> Array:
	return _cheap(kept().filter(func(k): return k != id and Run.data.equipped[row_of(k).slot] != k and row_of(k).slot == row_of(id).slot))


## The ways to fuse `feed` into `id`, the best first: [what the slip says, its effect after, the rank that starts at]. A fuse is a rank of the effect (to III) as for
## any armour; one they share grows by two; else the fed one's can take the place of its own.
static func choices(id: String, feed: String) -> Array:
	var row := row_of(id)
	var own := str(row.get("effect", ""))
	var fed := str(row_of(feed).get("effect", ""))
	var rank := int(row.get("rank", 1))
	var out: Array = [["Keeps %s" % Items.EFFECT_NAMES[own] if own != "" else "A rank, no more", own, rank]]
	if fed != "" and fed != own:
		out.insert(1 if own != "" else 0, ["%s%s" % [Items.EFFECT_NAMES[fed], " for " + Items.EFFECT_NAMES[own] if own != "" else " comes over"], fed, rank])
	elif fed != "" and rank + Run.upgrade_level(id) < 2:
		out.push_front(["%s grows by two" % Items.EFFECT_NAMES[own], own, rank + 1])
	return out


## `feed` is gone and `id` is a rank up; at a rank of Arms.STEPS it is a rarity better too.
static func fuse(id: String, feed: String, choice: int) -> String:
	var row := row_of(id)
	var way: Array = choices(id, feed)[choice]
	if way[1] != "":
		row.effect = way[1]
		row.rank = way[2]
	var lvl := Run.upgrade_level(id) + 1
	Run.data.upgrades[id] = lvl
	Run.drop_item(feed)
	var note := "%s +%d, kept for good" % [row.name, lvl]
	if lvl in Arms.STEPS and row.rarity != "legend":
		var was: Dictionary = Arms.RARITY[row.rarity]
		row.rarity = Arms.GRADES[Arms.GRADES.find(row.rarity) + 1]
		row.ranks = Arms.RARITY[row.rarity].ranks
		row.price = roundi(float(row.price) * float(Arms.RARITY[row.rarity].price) / float(was.price))
		if row.rarity == "legend":
			row.name = Arms._titled(row.name, row.noun, hash(id))
		note += "  •  Now %s" % row.rarity
	_keep(id)
	return note


## Re-forging (arms.gd `offer`): the same piece with another quirk (`what` "quirk") or another effect at the rank its own has.
static func recast(id: String, what: String) -> Dictionary:
	var row := row_of(id).duplicate(true)
	var n := int(row.get("recasts", 0))
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d %s" % [id, n, what])
	if what == "quirk":
		_quirk(r, row)
	else:
		var other := FIRST.keys().filter(func(k): return k != row.effect)
		row.effect = other[r.randi() % other.size()]
	row.recasts = n + 1
	var at := str(row.name).find(row.noun)
	var tail := str(row.name).substr(at + str(row.noun).length()) if at >= 0 else ""
	var first: Array = [_word(r, str(QUIRKS[row.quirk][1])), FIRST.get(row.get("effect", ""), "")]
	if what != "quirk":
		first.reverse()
	first = first.filter(func(w): return w != "" and Arms._apart(w, row.noun))
	row.name = ("%s %s" % [first[0], row.noun] if not first.is_empty() else str(row.noun)) + tail
	if str(row.name).length() > Arms.NAME_MOST and tail != "":
		row.name = str(row.noun) + tail
	return row


## The quirk's part of the numbers out (`plain` keeps the rest for the next time), another's in.
static func _quirk(r: RandomNumberGenerator, row: Dictionary) -> void:
	var q: Dictionary = QUIRKS[row.quirk][3]
	var from: Dictionary = Items.ARMOUR[row.like]
	if not row.has("plain"):
		row.plain = {}
		for k: String in ["def", "hp", "shield"]:
			row.plain[k] = maxf((float(row.get(k, 0.0)) - float(q.get("+" + k, 0.0)) * int(row.tier)) / float(q.get(k, 1.0)), 0.0)
	var rank_up := int(row.get("rank", 0)) - int(q.get("rank", 0))  # fusing may have raised it since
	var can := QUIRKS.keys().filter(func(k): return k != "" and k != row.quirk and (row.has("effect") or not QUIRKS[k][3].has("rank")))
	row.quirk = can[Arms._pick(r, can.map(func(k): return QUIRKS[k][0]))]
	q = QUIRKS[row.quirk][3]
	for k: String in ["def", "hp", "shield"]:
		var add := float(q.get("+" + k, 0.0)) * int(row.tier)
		var v := minf(float(row.plain[k]) * float(q.get(k, 1.0)) + add, maxf(best(row.slot, int(row.tier), k) * float(MOST.get(row.rarity, 1.0)), add))
		row.erase(k)
		if v > 0.0:
			row[k] = snappedf(v, 0.1)
	for k: String in ["dodge_regen", "window", "surge"]:
		row.erase(k)
		if from.has(k):
			row[k] = from[k]
	if q.has("dodge_regen"):
		row.dodge_regen = snappedf(float(row.get("dodge_regen", 1.0)) * float(q.dodge_regen), 0.01)
	if q.has("+window"):
		row.window = float(row.get("window", 0.0)) + float(q["+window"])
	if q.has("surge"):
		row.surge = q.surge
	if row.has("effect"):
		row.rank = maxi(rank_up + int(q.get("rank", 0)), 1)


## `--forge-wear=SEED:LEVEL[:part=value,...]` (tests): that piece on; given several times.
static func forge_arg(seed_: int, level: int, opts: Dictionary) -> void:
	var id := id_of(seed_)
	register(id, forge(seed_, level, opts))
	take(id)
	Run.equip(id)
	var here := (Engine.get_main_loop() as SceneTree).current_scene
	if here != null and here.has_method(&"refresh_hero"):
		here.call(&"refresh_hero")
	print("FORGED %s %s" % [id, JSON.stringify(Run.data.wrought.get(id))])
