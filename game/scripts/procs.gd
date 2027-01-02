extends RefCounted
## The rules of a weapon's procs (docs/GEAR_EFFECTS.md, "Procs"): what sets each off, what it asks, what it does. Rules
## alone, no nodes and no Duel: `begin` makes a fight's state, `fire` hears one event and answers with the deeds the duel
## is to do (duel_procs.gd does them), `tick` passes the time. Bonuses to cuts, the parry window and blows taken are kept
## here and read with `mult` and `bonus`. The caps are Tune.PROC. Loaded only when a weapon has procs.

const Tune := preload("res://scripts/combat_tune.gd")

## (No gold: the menus turn that hue to bone, look.gd `ui_text`.)
const COLS := {steel = "#DDE6EE", blossom = "#FF9FC4", red = "#FF6B5E", ember = "#FF8551", frost = "#8FD8FF", storm = "#C9A2FF", jade = "#5FE0A8", bone = "#EFE7D2"}

## id -> name, prefix (words for a weapon's name), families (empty: any), weight (how often it is rolled), col (COLS),
## n: its numbers at rank 1, 2 and 3, slip: its line, {a} a share as a percentage and {a_} the number itself.
## stacks: {most, hurt: how many a blow taken costs, decay: seconds without a gain until one goes, keep: kept to the next fight}.
## rules: [WHEN, IF, DO, MORE], asked in order.
##   WHEN: start, cut, guard (a cut on a closed guard), parry, perfect, deflect, block, dodge (tag: perfect), hurt, open, break, exec, kill,
##     surge, flask, low (health falls past Tune.PROC.low).
##   IF, all of: tags (combo, riposte, ender: either, heavy, low, hale, weak, resist, burn, bleed, chill, shock); n: this cut of a
##     chain; nth: every so many; from: this cut or later; first: the fight's first seconds; dry: seconds since a blow
##     taken; full: its stacks are at their most; chance.
##   DO: [what, how much, how long or how many]. This cut: hit. Kept here: next (cuts), might (cuts, seconds), window
##     (seconds wider, seconds), harm (blows taken, seconds; below 0 is softer). The duel's: heal and pay (share of health),
##     guard (share of the shield), surge, dodge, posture, strike and shock (cuts' worth), burn and chill (seconds), bleed
##     (share of this cut), rupture (the bleed at once and this much more), clear (a state of the foe), hold (seconds more
##     of this opening), ward.
##   MORE: gain (stacks), per (every number times the stacks), spend (all stacks go), cd (seconds until it can again).
const TABLE := {
	# Reading the blow.
	"answering_steel": {name = "Answering Steel", prefix = "Answering", families = [], weight = 1.0, col = "steel", n = {a = [0.4, 0.6, 0.8]},
		rules = [["perfect", {}, [["next", "a", 1]]]], slip = "Perfect parry: next cut +{a}"},
	"borrowed_thunder": {name = "Borrowed Thunder", prefix = "Thundering", families = [], weight = 0.9, col = "storm", n = {a = [1.0, 1.5, 2.0]},
		rules = [["perfect", {}, [["shock", "a"]], {cd = 4.0}]], slip = "Perfect parry: a bolt for {a} of a cut, and shock"},
	"kettle_smoke": {name = "Kettle Smoke", prefix = "Smoking", families = [], weight = 0.9, col = "ember", n = {a = [3.0, 4.5, 6.0]},
		rules = [["perfect", {}, [["burn", "a"]], {cd = 5.0}]], slip = "Perfect parry: the foe burns for {a_}s"},
	"moon_debt": {name = "Moon Debt", prefix = "Moonlit", families = [], weight = 0.9, col = "frost", n = {a = [0.15, 0.2, 0.25]}, stacks = {most = 3},
		rules = [["perfect", {}, [], {gain = 1}], ["cut", {tags = ["combo"]}, [["hit", "a"]], {per = true, spend = true}]],
		slip = "Perfect parries lend 3 moons: a combo repays +{a} each"},
	"drum_count": {name = "Drum Count", prefix = "Drumming", families = [], weight = 1.0, col = "blossom", n = {a = [0.04, 0.06, 0.08]}, stacks = {most = 5, hurt = 5},
		rules = [["parry", {}, [], {gain = 1}], ["cut", {}, [["hit", "a"]], {per = true}]], slip = "Each parry: cuts +{a}, up to 5; a blow taken ends it"},
	"still_pond": {name = "Still Pond", prefix = "Still", families = [], weight = 0.8, col = "frost", n = {a = [0.02, 0.03, 0.04]},
		rules = [["parry", {dry = 6.0}, [["window", "a", 5.0]]]], slip = "Unhurt for 6s: a parry widens your window {a_}s"},
	"mountain_reply": {name = "Mountain Reply", prefix = "Stubborn", families = [], weight = 0.9, col = "steel", n = {a = [6, 9, 12], b = [0.1, 0.15, 0.2]},
		rules = [["parry", {tags = ["heavy"]}, [["posture", "a"], ["guard", "b"]]]], slip = "Heavy blow parried: +{a_} posture, +{b} guard"},
	"arrow_tithe": {name = "Arrow Tithe", prefix = "Tithing", families = [], weight = 0.5, col = "blossom", n = {a = [8, 12, 16], b = [0.15, 0.2, 0.25]},
		rules = [["deflect", {}, [["surge", "a"], ["next", "b", 1]]]], slip = "Shot turned back: +{a_} surge, next cut +{b}"},
	"straw_proxy": {name = "Straw Proxy", prefix = "Strawbound", families = [], weight = 0.5, col = "bone", n = {m = [9, 8, 7]}, stacks = {most = "m", hurt = 9},
		rules = [["parry", {}, [], {gain = 1}], ["parry", {full = true}, [["ward", 1]], {spend = true, cd = 25.0}]],
		slip = "{m_} parries unhurt: a straw proxy takes the next blow"},
	# The chain of cuts.
	"third_bell": {name = "Third Bell", prefix = "Ringing", families = [], weight = 1.0, col = "blossom", n = {a = [0.2, 0.3, 0.4]},
		rules = [["cut", {nth = 3}, [["hit", "a"]]]], slip = "Every third cut of a chain +{a}"},
	"river_run": {name = "River Run", prefix = "Running", families = [], weight = 0.8, col = "frost", n = {a = [0.1, 0.15, 0.2]},
		rules = [["cut", {from = 4}, [["hold", "a"]]]], slip = "From a chain's 4th cut, each holds the foe open {a_}s"},
	"snow_load": {name = "Snow Load", prefix = "Drifting", families = [], weight = 0.9, col = "frost", n = {a = [0.6, 0.8, 1.0]}, stacks = {most = 9, hurt = 4},
		rules = [["cut", {full = true}, [["hit", "a"]], {spend = true}], ["cut", {}, [], {gain = 1}]], slip = "Nine cuts pile up snow; the next brings it down: +{a}"},
	"red_ledger": {name = "Red Ledger", prefix = "Reddened", families = [], weight = 0.9, col = "red", n = {a = [0.12, 0.16, 0.2]},
		rules = [["cut", {tags = ["ender"]}, [["bleed", "a"]]]], slip = "A combo's last cut bleeds for {a} of itself"},
	"called_debt": {name = "Called Debt", prefix = "Reckoning", families = [], weight = 0.6, col = "red", n = {a = [0.2, 0.35, 0.5]},
		rules = [["cut", {tags = ["ender", "bleed"]}, [["rupture", "a"]], {cd = 5.0}]], slip = "Combo on a bleeding foe: all its bleed at once, +{a}"},
	"crooked_coin": {name = "Crooked Coin", prefix = "Crooked", families = [], weight = 0.7, col = "blossom", n = {a = [0.5, 0.7, 0.9]},
		rules = [["cut", {chance = 0.15}, [["hit", "a"]]]], slip = "Three cuts in twenty land +{a}"},
	# Fire, frost and storm, each better with another.
	"winter_lacquer": {name = "Winter Lacquer", prefix = "Lacquered", families = [], weight = 0.8, col = "frost", n = {a = [2.0, 3.0, 4.0]},
		rules = [["cut", {tags = ["ender"]}, [["chill", "a"]]]], slip = "A combo's last cut chills for {a_}s"},
	"kiln_memory": {name = "Kiln Memory", prefix = "Fired", families = [], weight = 0.6, col = "ember", n = {a = [2.0, 3.0, 4.0]},
		rules = [["cut", {tags = ["chill"]}, [["burn", "a"]], {cd = 5.0}]], slip = "A cut on a chilled foe sets it alight for {a_}s"},
	"steam_knife": {name = "Steam Knife", prefix = "Steaming", families = [], weight = 0.6, col = "bone", n = {a = [1.5, 2.0, 2.5]},
		rules = [["cut", {tags = ["burn", "chill"]}, [["strike", "a"], ["clear", "chill"]], {cd = 3.0}]], slip = "Burning and chilled: steam for {a} of a cut, chill ends"},
	"storm_tinder": {name = "Storm Tinder", prefix = "Tindered", families = [], weight = 0.6, col = "storm", n = {a = [0.2, 0.3, 0.4]},
		rules = [["cut", {tags = ["burn", "shock"]}, [["hit", "a"]]]], slip = "Cuts on a burning, shocked foe +{a}"},
	"thin_ice": {name = "Thin Ice", prefix = "Brittle", families = [], weight = 0.7, col = "frost", n = {a = [2.0, 3.0, 4.0]},
		rules = [["cut", {tags = ["chill"]}, [["posture", "a"]]]], slip = "Cuts on a chilled foe: +{a_} posture"},
	"contrary_wind": {name = "Contrary Wind", prefix = "Contrary", families = [], weight = 0.4, col = "jade", n = {a = [0.15, 0.22, 0.3]},
		rules = [["cut", {tags = ["resist"]}, [["hit", "a"]]]], slip = "Cuts on a foe that resists this blade +{a}"},
	# Broken guards, executions and kills.
	"cracked_gate": {name = "Cracked Gate", prefix = "Gatebreaking", families = [], weight = 0.9, col = "red", n = {a = [0.1, 0.15, 0.2]},
		rules = [["break", {}, [["might", "a", 6.0]]]], slip = "Break a guard: cuts +{a} for 6s"},
	"quiet_verdict": {name = "Quiet Verdict", prefix = "Verdict", families = [], weight = 0.8, col = "blossom", n = {a = [10, 18, 25], b = [0.02, 0.03, 0.04]},
		rules = [["exec", {}, [["surge", "a"], ["heal", "b"]]]], slip = "Execution: +{a_} surge, heals {b}"},
	"merit_beads": {name = "Merit Beads", prefix = "Beaded", families = [], weight = 0.8, col = "jade", n = {a = [0.006, 0.008, 0.01], b = [3, 4, 5]}, stacks = {most = 5},
		rules = [["perfect", {}, [], {gain = 1}], ["exec", {}, [["heal", "a"], ["surge", "b"]], {per = true, spend = true}],
			["kill", {}, [["heal", "a"], ["surge", "b"]], {per = true, spend = true}]], slip = "Perfect parry: a bead; execution or kill: each heals {a}"},
	"tally_cord": {name = "Tally Cord", prefix = "Tallying", families = [], weight = 0.6, col = "bone", n = {a = [0.015, 0.02, 0.03]}, stacks = {most = 5, hurt = 1, keep = true},
		rules = [["kill", {}, [], {gain = 1}], ["cut", {}, [["hit", "a"]], {per = true}]], slip = "Kills tie 5 knots, cuts +{a} each; a blow unties one"},
	# The hero's own state, and prices paid.
	"last_candle": {name = "Last Candle", prefix = "Candlelit", families = [], weight = 0.9, col = "red", n = {a = [0.15, 0.22, 0.3]},
		rules = [["cut", {tags = ["low"]}, [["hit", "a"]]]], slip = "Below 35% health: cuts +{a}"},
	"paper_heart": {name = "Paper Heart", prefix = "Paperhearted", families = [], weight = 0.7, col = "jade", n = {a = [0.03, 0.04, 0.05], b = [0.3, 0.4, 0.5]},
		rules = [["low", {}, [["heal", "a"], ["guard", "b"]], {cd = 30.0}]], slip = "Falling below 35% health: heals {a}, +{b} guard"},
	"dry_robe": {name = "Dry Robe", prefix = "Unstained", families = [], weight = 0.9, col = "steel", n = {a = [0.05, 0.07, 0.1]},
		rules = [["cut", {tags = ["hale"]}, [["hit", "a"]]]], slip = "Above 80% health: cuts +{a}"},
	"first_snow": {name = "First Snow", prefix = "Early", families = [], weight = 0.8, col = "frost", n = {a = [0.1, 0.15, 0.2]},
		rules = [["cut", {first = 10.0}, [["hit", "a"]]]], slip = "The first 10s of a fight: cuts +{a}"},
	"heron_step": {name = "Heron Step", prefix = "Stepping", families = [], weight = 0.9, col = "jade", n = {a = [0.25, 0.35, 0.5]},
		rules = [["dodge", {}, [["next", "a", 1]]]], slip = "Dodge a blow: next cut +{a}"},
	"shed_skin": {name = "Shed Skin", prefix = "Shedding", families = [], weight = 0.8, col = "jade", n = {a = [-0.08, -0.12, -0.16]},
		rules = [["hurt", {}, [["dodge", 1], ["harm", "a", 4.0]], {cd = 6.0}]], slip = "Hurt: a dodge back, blows {a} for 4s"},
	"red_bargain": {name = "Red Bargain", prefix = "Bargaining", families = [], weight = 0.6, col = "red", n = {a = [0.08, 0.12, 0.16]},
		rules = [["open", {}, [["pay", 0.02], ["might", "a", 4.0]]]], slip = "Each opening costs 2% health: cuts +{a} for 4s"},
	"glass_oath": {name = "Glass Oath", prefix = "Oathbound", families = [], weight = 0.6, col = "red", n = {a = [0.07, 0.1, 0.14]},
		rules = [["start", {}, [["might", "a", INF], ["harm", 0.1, INF]]]], slip = "Cuts +{a}, but blows on you +10%"},
	"spilled_sake": {name = "Spilled Sake", prefix = "Drunken", families = [], weight = 0.7, col = "blossom", n = {a = [0.2, 0.3, 0.4]},
		rules = [["flask", {}, [["might", "a", 6.0], ["window", -0.02, 6.0]]]], slip = "Flask: cuts +{a} for 6s, parry window narrower"},
	"temple_fire": {name = "Temple Fire", prefix = "Templefire", families = [], weight = 0.8, col = "ember", n = {a = [0.15, 0.2, 0.25]},
		rules = [["surge", {}, [["burn", 4.0], ["next", "a", 3]]]], slip = "Surge spent: the foe burns 4s, next 3 cuts +{a}"},
	# One family each.
	"second_answer": {name = "Second Answer", prefix = "Twiceborn", families = ["longsword"], weight = 1.5, col = "steel", n = {a = [0.2, 0.3, 0.4]},
		rules = [["cut", {tags = ["riposte"]}, [["next", "a", 2]]]], slip = "After a riposte, the next 2 cuts +{a}"},
	"two_crows": {name = "Two Crows", prefix = "Crowing", families = ["twin"], weight = 1.5, col = "bone", n = {a = [0.15, 0.22, 0.3]},
		rules = [["cut", {from = 5}, [["strike", "a"]]]], slip = "From a chain's 5th cut, each lands again for {a}"},
	"falling_temple": {name = "Falling Temple", prefix = "Toppling", families = ["greatsword"], weight = 1.5, col = "blossom", n = {a = [0.3, 0.45, 0.6]},
		rules = [["exec", {}, [["next", "a", 2]]]], slip = "Execution: the next 2 cuts +{a}"},
	"long_hello": {name = "Long Hello", prefix = "Far", families = ["polearm"], weight = 1.5, col = "steel", n = {a = [0.15, 0.22, 0.3]},
		rules = [["cut", {n = 1}, [["hit", "a"], ["dodge", 1]]]], slip = "First cut of an opening +{a}, and a dodge back"},
	"tight_leash": {name = "Tight Leash", prefix = "Leashed", families = ["chain"], weight = 1.5, col = "jade", n = {a = [0.06, 0.08, 0.1]}, stacks = {most = 5, decay = 6.0},
		rules = [["guard", {}, [], {gain = 1}], ["cut", {}, [["hit", "a"]], {per = true, spend = true}]], slip = "Each bind: the next cut +{a}, up to 5 binds"},
	"long_sutra": {name = "Long Sutra", prefix = "Chanting", families = ["staff"], weight = 1.5, col = "storm", n = {a = [2, 3, 4], b = [0.2, 0.3, 0.4]},
		rules = [["parry", {}, [["surge", "a"]]], ["surge", {}, [["guard", "b"]]]], slip = "Parry: +{a_} surge. Surge spent: +{b} guard"},
	"full_swathe": {name = "Full Swathe", prefix = "Swathing", families = ["scythe"], weight = 1.5, col = "red", n = {a = [0.2, 0.3, 0.4], b = [0.1, 0.15, 0.2]},
		rules = [["cut", {nth = 3}, [["hit", "a"], ["bleed", "b"]]]], slip = "Every third cut +{a}, and it bleeds {b}"},
}

## The same rules for what is worn: a whole set's own way of fighting (by its id in items.json `sets`) and the rings that have one
## (by the item's id). One rank, so the numbers stand in the rules; no weapon rolls them. toll: [share of a blow the ring keeps
## off, garlic for each point of it].
const WORN := {
	"heron": {name = "Long Wait", col = "frost", slip = "Unhurt for 5s: an opening's first cut +30%",
		rules = [["open", {dry = 5.0}, [["next", 0.3, 1]]]]},
	"pine": {name = "Deep Roots", col = "jade", slip = "A blow that hurts you: +10 posture on the foe",
		rules = [["hurt", {}, [["posture", 10.0]], {cd = 4.0}]]},
	"wick": {name = "Trimmed Wick", col = "ember", slip = "Surge spent: the foe burns 5s, +25% guard",
		rules = [["surge", {}, [["burn", 5.0], ["guard", 0.25]]]]},
	"paper": {name = "Clean Page", col = "bone", slip = "Until a blow lands on you: cuts +10%",
		rules = [["cut", {dry = 99.0}, [["hit", 0.1]]]]},
	"drum": {name = "Four Beats", col = "red", slip = "Each blow blocked: the next cut +12%, up to 4 beats", stacks = {most = 4},
		rules = [["block", {}, [], {gain = 1}], ["cut", {}, [["hit", 0.12]], {per = true, spend = true}]]},
	"ronin": {name = "Nowt Left", col = "red", slip = "Below 35% health: cuts +25%",
		rules = [["cut", {tags = ["low"]}, [["hit", 0.25]]]]},
	"fox": {name = "Fox Steps", col = "ember", slip = "Perfect dodge: the next 2 cuts +20%",
		rules = [["dodge", {tags = ["perfect"]}, [["next", 0.2, 2]]]]},
	"neilseal": {name = "Fish Supper", col = "frost", slip = "Flask: +50% guard, blows on you -20% for 10s",
		rules = [["flask", {}, [["guard", 0.5], ["harm", -0.2, 10.0]]]]},
	"cairn": {name = "Another Stone", col = "steel", slip = "Each blow taken: blows on you -5%, up to 4 stones", stacks = {most = 4},
		rules = [["hurt", {}, [], {gain = 1}], ["hurt", {}, [["harm", -0.05, INF]], {per = true}]]},
	"shogun": {name = "Banners Up", col = "red", slip = "Break a guard: +10 surge, +25% guard",
		rules = [["break", {}, [["surge", 10.0], ["guard", 0.25]]]]},
	"raven": {name = "First Pickings", col = "storm", slip = "Execution: heals 3%, the next 3 cuts +20%",
		rules = [["exec", {}, [["heal", 0.03], ["next", 0.2, 3]]]]},
	"glass": {name = "Clear Glass", col = "frost", slip = "Perfect parry: cuts +5%, up to 5; a blow taken ends it", stacks = {most = 5, hurt = 5},
		rules = [["perfect", {}, [], {gain = 1}], ["cut", {}, [["hit", 0.05]], {per = true}]]},
	"sumi": {name = "Signed Work", col = "blossom", slip = "A combo's last cut +15%, and +6 surge",
		rules = [["cut", {tags = ["combo"]}, [["hit", 0.15], ["surge", 6.0]]]]},
	"teetotal_ring": {name = "Teetotal", col = "steel", slip = "Cuts +12%, but no flask in a fight", rules = []},
	"clog_ring": {name = "Clogs", col = "bone", slip = "A much wider parry, but one dodge only, slow to refill", rules = []},
	"tight_ring": {name = "Tightwad", col = "jade", slip = "Blows on you -20%, for 3 garlic a point kept off", rules = [], toll = [0.2, 3.0]},
	"eel_ring": {name = "Eel Slip", col = "jade", slip = "Perfect dodge: heals 2%, next cut +40%. A narrower parry",
		rules = [["dodge", {tags = ["perfect"]}, [["heal", 0.02], ["next", 0.4, 1]]]]},
	"lark_ring": {name = "Up Early", col = "blossom", slip = "A fight's first 10s: cuts +25%. After that, -8%",
		rules = [["start", {}, [["might", -0.08, INF]]], ["cut", {first = 10.0}, [["hit", 0.33]]]]},
}


## A rule's row, whether a weapon works it or it is worn; {} for an id nobody knows.
static func row_of(id: String) -> Dictionary:
	return TABLE.get(id, WORN.get(id, {}))


## The ids a weapon of `family` may roll (each with its own `weight`).
static func ids_for(family: String) -> Array:
	return TABLE.keys().filter(func(id): return (TABLE[id].families as Array).is_empty() or family in TABLE[id].families)


## The proc's line on the item's slip, under 60 characters.
static func text(id: String, rank: int) -> String:
	var row := row_of(id)
	if row.is_empty():
		return ""
	var words := {}
	for k: String in row.get("n", {}):
		var v := _val(row, k, rank)
		words[k] = String.num(v * 100.0, 1).trim_suffix(".0") + "%"
		words[k + "_"] = String.num(v, 2).trim_suffix(".0")
	return (row.slip as String).format(words)


## A weapon row's `procs` as the game uses them: known ones, each once, ranks 1 to 3, no more than Tune.PROC.many
## of a weapon's own (what is worn comes beside them).
static func clean(from: Array) -> Array:
	var out := []
	for p in from:
		if p is Dictionary and not out.any(func(o): return o.id == p.id) and (WORN.has(p.get("id", "")) or TABLE.has(p.get("id", "")) and out.size() < int(Tune.PROC.many)):
			out.append({"id": p.id, "rank": clampi(int(p.get("rank", 1)), 1, 3)})
	return out


## A fight's state. `kept`: the stacks that outlive a fight, by id; it is written to as they change.
static func begin(from: Array, kept := {}) -> Dictionary:
	var list := []
	for p in clean(from):
		var most := roundi(_val(row_of(p.id), row_of(p.id).get("stacks", {}).get("most", 0), p.rank))
		list.append({"id": p.id, "rank": p.rank, "most": most, "stacks": mini(int(kept.get(p.id, 0)), most), "since": 0.0, "cool": {}, "fires": 0, "said": -99.0})
	# within: the events whose deeds are being done now (duel_procs.gd); none of them can fire again until they are.
	# pool: the health the procs may still give back; mend: how fast it fills.
	return {"list": list, "buffs": {}, "mult": 1.0, "t": 0.0, "dry": 99.0, "held": 0.0, "within": [], "kept": kept,
		"pool": float(Tune.PROC.mend_most), "mend": float(Tune.PROC.mend_rate)}


## Something happened in the fight. ctx: hp (the hero's, a share), tags, n (which cut of the chain), dice (gives 0 to 1).
## On a cut, state.mult is what the cut is to be multiplied by.
static func fire(state: Dictionary, event: String, ctx := {}) -> Array:
	var deeds := []
	if event == "cut":
		state.mult = bonus(state, "cut")
		for k in state.buffs.keys():
			if state.buffs[k].what == "cut":
				state.buffs[k].cuts -= 1
				if state.buffs[k].cuts <= 0:
					state.buffs.erase(k)
	elif event == "open":
		state.held = 0.0
	if not event in state.within:
		for p: Dictionary in state.list:
			var rules: Array = row_of(p.id).rules
			for i in rules.size():
				if rules[i][0] == event:
					_rule(state, p, i, ctx, deeds)
	if event == "hurt":
		state.dry = 0.0
		for p: Dictionary in state.list:
			_stack(state, p, -int(row_of(p.id).get("stacks", {}).get("hurt", 0)))
	state.mult = 1.0 + minf(state.mult, float(Tune.PROC.most.cut)) if event == "cut" else state.mult
	return deeds


static func _rule(state: Dictionary, p: Dictionary, i: int, ctx: Dictionary, deeds: Array) -> void:
	var row := row_of(p.id)
	var rule: Array = row.rules[i]
	var more: Dictionary = rule[3] if rule.size() > 3 else {}
	if p.cool.has(i) or (more.get("per", false) and p.stacks <= 0) or not _met(state, p, rule[1], ctx):
		return
	var times: float = p.stacks if more.get("per", false) else 1.0
	_stack(state, p, int(more.get("gain", 0)))
	if more.get("spend", false):
		_stack(state, p, -p.stacks)
	if more.has("cd"):
		p.cool[i] = float(more.cd)
	if (rule[2] as Array).is_empty():
		return
	p.fires += 1
	if state.t - p.said >= float(Tune.PROC.say) * (3.0 if WORN.has(p.id) else 1.0):
		p.said = state.t
		deeds.append(["say", row.name, COLS[row.col]])
	for deed: Array in rule[2]:
		var what: String = deed[0]
		var v: Variant = deed[1] if what == "clear" else _val(row, deed[1], p.rank) * times
		var span: float = float(deed[2]) if deed.size() > 2 else 0.0
		match what:
			"hit":
				state.mult += v
			"next":
				state.buffs[p.id + what] = {"what": "cut", "v": v, "left": INF, "cuts": int(span)}
			"might", "window", "harm":
				state.buffs[p.id + what] = {"what": "cut" if what == "might" else what, "v": v, "left": span, "cuts": 1 << 30}
			"hold", "heal":
				# Only so much an opening is held, and only so much is mended a fight.
				var room: float = float(Tune.PROC.most.hold) - state.held if what == "hold" else state.pool
				v = minf(v, room)
				state["held" if what == "hold" else "pool"] += v if what == "hold" else -v
				if v > 0.0001:
					deeds.append([what, v])
			_:
				deeds.append([what, v])


static func _met(state: Dictionary, p: Dictionary, needs: Dictionary, ctx: Dictionary) -> bool:
	var n := int(ctx.get("n", 0))
	for k: String in needs:
		var v: Variant = needs[k]
		var ok := false
		match k:
			"tags": ok = (v as Array).all(func(tag): return _is(tag, ctx))
			"n": ok = n == int(v)
			"nth": ok = n > 0 and n % int(v) == 0
			"from": ok = n >= int(v)
			"first": ok = state.t <= float(v)
			"dry": ok = state.dry >= float(v)
			"full": ok = p.stacks >= p.most
			"chance": ok = float((ctx.dice as Callable).call()) < float(v)
		if not ok:
			return false
	return true


static func _is(tag: String, ctx: Dictionary) -> bool:
	var hp := float(ctx.get("hp", 1.0))
	match tag:
		"low": return hp <= float(Tune.PROC.low)
		"hale": return hp >= float(Tune.PROC.hale)
	return tag in ctx.get("tags", [])


static func _stack(state: Dictionary, p: Dictionary, by: int) -> void:
	if by == 0:
		return
	p.stacks = clampi(p.stacks + by, 0, p.most)
	p.since = 0.0
	if row_of(p.id).stacks.get("keep", false):
		state.kept[p.id] = p.stacks


## A blow past a ring that buys some of it off (WORN `toll`), as far as `purse` goes: [what is left of it, the garlic it cost].
static func toll(state: Dictionary, dmg: float, purse: int) -> Array:
	for p: Dictionary in state.list:
		var t: Array = row_of(p.id).get("toll", [])
		if not t.is_empty() and purse > 0:
			p.fires += 1
			var off := minf(dmg * t[0], purse / float(t[1]))
			return [dmg - off, mini(ceili(off * t[1]), purse)]
	return [dmg, 0]


## Time passes: cooldowns, buffs, stacks that fade, the health the procs may give.
static func tick(state: Dictionary, delta: float) -> void:
	state.t += delta
	state.dry += delta
	state.pool = minf(state.pool + state.mend * delta, float(Tune.PROC.mend_most))
	for k in state.buffs.keys():
		state.buffs[k].left -= delta
		if state.buffs[k].left <= 0.0:
			state.buffs.erase(k)
	for p: Dictionary in state.list:
		for i in p.cool.keys():
			p.cool[i] -= delta
			if p.cool[i] <= 0.0:
				p.cool.erase(i)
		var fade := float(row_of(p.id).get("stacks", {}).get("decay", 0.0))
		p.since += delta
		if fade > 0.0 and p.stacks > 0 and p.since >= fade:
			_stack(state, p, -1)


## What the buffs give now to "cut", "window" or "harm", all together, held to its cap.
static func bonus(state: Dictionary, what: String) -> float:
	var sum := 0.0
	for b: Dictionary in state.buffs.values():
		if b.what == what:
			sum += b.v
	return clampf(sum, -float(Tune.PROC.most[what]), float(Tune.PROC.most[what]))


## A number of a row: named in its `n`, at this rank, or written out.
static func _val(row: Dictionary, v: Variant, rank: int) -> float:
	return float(row.n[v][clampi(rank, 1, 3) - 1]) if v is String else float(v)
