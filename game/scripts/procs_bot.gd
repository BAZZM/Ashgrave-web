extends Node
## Debug only (`--procs-test`, loaded by perf.gd; tools/check.js `procs`): the rules of the weapons' procs (procs.gd,
## docs/GEAR_EFFECTS.md "Procs") asked without a duel: every proc set off from a scripted list of events, then stacks,
## cooldowns, caps and what a deed may not set off. Prints `PROCTEST ok NAME`, `PROCTEST FAIL NAME ...`, then
## `PROCTEST DONE fails=N`.

const Tune := preload("res://scripts/combat_tune.gd")
const Procs := preload("res://scripts/procs.gd")
const DEEDS := ["say", "heal", "pay", "guard", "surge", "dodge", "ward", "posture", "strike", "shock", "burn", "chill", "clear", "bleed", "rupture", "hold"]

var _fails := 0


func _ready() -> void:
	get_tree().create_timer(6.0).timeout.connect(_run)


func _is(what: String, ok: bool, got: Variant = "") -> void:
	_fails += 0 if ok else 1
	print("PROCTEST %s %s%s" % ["ok" if ok else "FAIL", what, "" if ok else " got=%s" % str(got)])


func _run() -> void:
	_table()
	_each()
	_stacks()
	_caps()
	_worn()
	print("PROCTEST DONE fails=%d" % _fails)


func _state(ids: Array, rank := 3, kept := {}) -> Dictionary:
	return Procs.begin(ids.map(func(id): return {"id": id, "rank": rank}), kept)


## One event: the cut's multiplier for a cut, else the deeds without the name that floats up.
func _cut(st: Dictionary, n := 1, tags := [], hp := 1.0) -> float:
	Procs.fire(st, "cut", {"hp": hp, "tags": tags, "n": n, "dice": func(): return 0.5})
	return st.mult


func _deeds(st: Dictionary, event: String, tags := [], n := 1) -> Array:
	return Procs.fire(st, event, {"hp": 1.0, "tags": tags, "n": n, "dice": func(): return 0.5}).filter(func(x): return x[0] != "say")


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _table() -> void:
	var long := []
	var words := {}
	for id: String in Procs.TABLE:
		var row: Dictionary = Procs.TABLE[id]
		for rank in [1, 2, 3]:
			var line := Procs.text(id, rank)
			if line.length() > 59 or line.length() < 10 or line.contains("{") or line.contains(".0%"):
				long.append("%s (%d)" % [line, line.length()])
		if row.name.split(" ").size() > 2 or row.prefix.contains(" ") or not Procs.COLS.has(row.col) or row.weight <= 0.0 or words.has(row.name) or words.has(row.prefix):
			long.append(id)
		words[row.name] = true
		words[row.prefix] = true
	_is("every slip line reads, under 60 characters", long.is_empty(), long)
	_is("a family rolls its own and the common ones", "two_crows" in Procs.ids_for("twin") and not "two_crows" in Procs.ids_for("staff") and "third_bell" in Procs.ids_for("staff"))
	_is("a scythe has one of its own", "full_swathe" in Procs.ids_for("scythe"))
	_is("an unknown family rolls the common ones", Procs.ids_for("ladle").size() > 20, Procs.ids_for("ladle").size())
	_is("an unknown id says nothing", Procs.text("nonesuch", 1) == "")


## The scripted fight: enough of everything that each proc goes off at least once.
func _each() -> void:
	var quiet := []
	var strange := []
	for id: String in Procs.TABLE:
		for rank in [1, 3]:
			var st := _state([id], rank)
			var hp := 1.0
			for event in ["start", "kill", "guard", "parry", "parry", "parry", "parry", "parry", "parry", "parry", "parry", "parry", "parry", "perfect", "deflect", "dodge",
					"open", "cut", "cut", "cut", "cut", "cut", "cut", "cut", "cut", "cut", "cut", "break", "exec", "surge", "flask", "hurt", "low", "guard", "cut", "kill"]:
				hp = 0.2 if event == "hurt" else hp
				for deed in Procs.fire(st, event, {"hp": hp, "n": 6 if event == "cut" and st.t < 13.0 else 1, "dice": func(): return 0.0,
						"tags": ["ender", "combo", "riposte", "heavy", "resist", "burn", "bleed", "chill", "shock"]}):
					if not deed[0] in DEEDS:
						strange.append(deed)
				Procs.tick(st, 0.5)
			if st.list[0].fires < 1:
				quiet.append(id)
	_is("every proc goes off (%d of them)" % Procs.TABLE.size(), quiet.is_empty(), quiet)
	_is("the duel knows every deed", strange.is_empty(), strange)


func _stacks() -> void:
	var st := _state(["drum_count"])
	for i in 9:
		_deeds(st, "parry")
	_is("stacks stop at their most", st.list[0].stacks == 5 and _near(_cut(st), 1.4), st)
	_deeds(st, "hurt")
	_is("a blow taken loses them", st.list[0].stacks == 0 and _near(_cut(st), 1.0), st)
	st = _state(["moon_debt"])
	_deeds(st, "perfect")
	_deeds(st, "perfect")
	_is("moons wait for a combo", _near(_cut(st, 1), 1.0) and st.list[0].stacks == 2)
	_is("which repays them all", _near(_cut(st, 3, ["ender", "combo"]), 1.5) and st.list[0].stacks == 0, st.mult)
	st = _state(["tight_leash"])
	_deeds(st, "guard")
	_deeds(st, "guard")
	Procs.tick(st, 6.1)
	_is("binds fade one at a time", st.list[0].stacks == 1, st.list[0].stacks)
	var kept := {}
	st = _state(["tally_cord"], 3, kept)
	_deeds(st, "kill")
	_deeds(st, "kill")
	st = _state(["tally_cord"], 3, kept)
	_is("knots are kept to the next fight", st.list[0].stacks == 2 and _near(_cut(st), 1.06), st.list)
	st = _state(["merit_beads"])
	for i in 3:
		_deeds(st, "perfect")
	var got := _deeds(st, "kill")
	_is("beads turn to health on a kill", got.size() == 2 and _near(got[0][1], 0.03) and st.list[0].stacks == 0, got)
	st = _state(["snow_load"])
	var cuts := []
	for i in 10:
		cuts.append(_cut(st))
	_is("the tenth cut brings the snow down", _near(cuts[8], 1.0) and _near(cuts[9], 2.0), cuts)


func _caps() -> void:
	var st := _state(["borrowed_thunder"])
	_is("a cooldown holds", _deeds(st, "perfect").size() == 1 and _deeds(st, "perfect").is_empty())
	Procs.tick(st, 4.1)
	_is("and ends", _deeds(st, "perfect").size() == 1)
	st = _state(["answering_steel"])
	_deeds(st, "perfect")
	_deeds(st, "perfect")
	_is("a next cut is one cut, not more for asking twice", _near(_cut(st), 1.8) and _near(_cut(st), 1.0))
	st = _state(["cracked_gate"])
	_deeds(st, "break")
	_is("a broken guard is worth its seconds", _near(_cut(st), 1.2))
	Procs.tick(st, 6.1)
	_is("and no more", _near(_cut(st), 1.0), st.mult)
	st = _state(["last_candle"])
	_is("low health alone lights the candle", _near(_cut(st, 1, [], 0.5), 1.0) and _near(_cut(st, 1, [], 0.3), 1.3))
	st = _state(["storm_tinder"])
	_is("fire alone is not enough for tinder", _near(_cut(st, 1, ["burn"]), 1.0) and _near(_cut(st, 1, ["burn", "shock"]), 1.4))
	st = _state(["crooked_coin", "third_bell", "contrary_wind"])
	Procs.fire(st, "cut", {"n": 3, "tags": ["resist"], "dice": func(): return 0.0})
	_is("a cut never gains more than the cap", _near(st.mult, 1.0 + float(Tune.PROC.most.cut)), st.mult)
	st = _state(["quiet_verdict"])
	var mended := 0.0
	for i in 200:
		for deed in _deeds(st, "exec"):
			mended += deed[1] if deed[0] == "heal" else 0.0
		Procs.tick(st, 0.5)
	_is("healing holds to its pool: 5% and 0.4% a second", mended <= 0.05 + 100.0 * 0.004 + 0.0001 and mended > 0.3, mended)
	st = _state(["river_run"])
	var held := 0.0
	for i in 20:
		for deed in _deeds(st, "cut", [], 5):
			held += deed[1]
	_is("an opening is held only so long", _near(held, float(Tune.PROC.most.hold)), held)
	_deeds(st, "open")
	_is("and the next one again", _deeds(st, "cut", [], 5).size() == 1)
	st = _state(["mountain_reply"])
	(st.within as Array).append("parry")
	_is("a deed never sets off the event it came from", _deeds(st, "parry", ["heavy"]).is_empty())
	st = _state(["glass_oath", "spilled_sake"])
	_deeds(st, "start")
	_deeds(st, "flask")
	_is("a price is paid", _near(Procs.bonus(st, "harm"), 0.1) and _near(Procs.bonus(st, "window"), -0.02) and _near(_cut(st), 1.54), st)


func _worn() -> void:
	var was: Dictionary = Run.data.duplicate(true)
	var all := Items.WEAPONS
	Items.WEAPONS = all.duplicate(true)  # the content itself is read-only
	Run.data.equipped.weapon = "iron_longsword"
	_is("a plain blade has none", (Run.stats().procs as Array).is_empty())
	Items.WEAPONS.iron_longsword["procs"] = [{"id": "third_bell", "rank": 2}, {"id": "nonesuch", "rank": 1}, {"id": "third_bell", "rank": 3}, {"id": "moon_debt", "rank": 9.0}, 4]
	var got: Array = Run.stats().procs
	_is("the blade in hand's are read: known, once each, ranks held to 3", got == [{"id": "third_bell", "rank": 2}, {"id": "moon_debt", "rank": 3}], got)
	Items.WEAPONS = all
	Run.data = was
