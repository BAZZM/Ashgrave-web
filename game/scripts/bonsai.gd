extends RefCounted
## The last bonsai (docs/BOUTS.md): the tree by Old Sumi's ring. Every beaten boss is a leaf on it, and a leaf is that boss's
## own tell. Three different leaves make a spar: they are shown once each, then asked for nine times in an order that the
## three alone decide. Rules only, no nodes: what a code is, what order it gives, what the save remembers.
## bouts.gd asks which leaves are grown and starts the spar, bonsai_law.gd runs it, world_hud_bouts.gd draws the page.
##
## A code is three leaf letters and a check letter ("KGW-S"). It is read against the table here and nothing else: what is
## not four letters of a known kind that add up is no code. So a code from a stranger can only ever pick from these leaves.

const TAUGHT := 3
const ASKED := 9
const LAST := 3  # of those, how many at the end come quicker
const QUICK := 0.85
const KEPT := 12  # codes whose best the save remembers


static func leaves() -> Array:
	return Content.list("bonsai", "leaves")


static func _at(letter: String) -> int:
	return leaves().find_custom(func(l: Dictionary) -> bool: return l.letter == letter)


static func leaf(letter: String) -> Dictionary:
	var i := _at(letter)
	return leaves()[i] if i >= 0 else {}


static func _check(picked: Array) -> String:
	var sum := 5
	for i in picked.size():
		sum += (i * 2 + 3) * (_at(picked[i]) + 1)
	return leaves()[sum % leaves().size()].letter


## The code of three different leaves, "" for anything else.
static func code(picked: Array) -> String:
	if picked.size() != 3:
		return ""
	for i in 3:
		if not picked[i] is String or _at(picked[i]) < 0 or picked.find(picked[i]) != i:
			return ""
	return "%s%s%s-%s" % [picked[0], picked[1], picked[2], _check(picked)]


## The three letters of a code, [] when it is not one.
static func read(text: Variant) -> Array:
	if not text is String or (text as String).length() > 16:
		return []
	var s := (text as String).strip_edges().to_upper().replace("-", "").replace(" ", "")
	if s.length() != 4:
		return []
	var picked := [s[0], s[1], s[2]]
	var whole := code(picked)
	return picked if whole != "" and whole[4] == s[3] else []


## The spar of a code: a list of [letter, tempo]. The same for everybody, on any machine: its own little sum, not the engine's dice.
static func spar(text: String) -> Array:
	var picked := read(text)
	if picked.is_empty():
		return []
	var out: Array = picked.map(func(l: String) -> Array: return [l, 1.0])
	var x := 0
	for l: String in picked:
		x = x * 31 + _at(l) + 1
	var run := 0
	var last := ""
	for i in ASKED:
		x = (x * 1103 + 12347) % 65521
		var l: String = picked[(x >> 4) % 3]
		run = run + 1 if l == last else 1
		if run > 2:  # never three of a kind
			l = picked[(picked.find(l) + 1) % 3]
			run = 1
		last = l
		out.append([l, QUICK if i >= ASKED - LAST else 1.0])
	return out


## Keeps the best of a code in the save's `bouts` (`book`). True when this one is better than any before it.
static func keep(book: Dictionary, text: String, kept: int) -> bool:
	if not book.get("spar") is Dictionary:
		book["spar"] = {}
	var all: Dictionary = book.spar
	var was := int(all.get(text, -1))
	if was < 0 and all.size() >= KEPT:
		all.erase(all.keys()[0])
	all[text] = maxi(was, kept)
	return kept > was


static func best(book: Dictionary, text: String) -> int:
	var all: Variant = book.get("spar")
	return int(all.get(text, -1)) if all is Dictionary else -1


static func said(kept: int) -> String:
	for r: Array in Content.list("bonsai", "ends"):
		if kept >= int(r[0]):
			return str(r[1])
	return ""


## Who stands in the ring for it: one plain swordsman, the same for everyone.
static func make_def() -> EnemyDef:
	var e := EnemyDef.make_wild("hatless")
	e.display_name = "The Last Bonsai"
	e.max_hp = 1000.0
	e.weak = ""
	e.resist = ""
	e.speed = 1.0
	e.combos = [combo(leaves()[0].letter, 1.0)]
	e.enraged_combos = []
	return e


static func combo(letter: String, tempo: float) -> Array:
	var c: Array = EnemyDef._combos([leaf(letter).combo], 1.0)[0]
	for a: AttackDef in c:
		a.windup *= tempo
	return c
