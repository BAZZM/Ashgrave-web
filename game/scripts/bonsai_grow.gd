extends RefCounted
## What the last bonsai remembers of a hero, and why to come back to it (docs/BOUTS.md): gilded leaves, today's cutting, the
## whole tree. Rules only. The save's `bouts`: gold (letters of the gilded leaves), cut (the last day paid for), whole (most
## leaves kept of the whole tree, and of how many), leaf (1 once it was kept whole). In the core pack: no room in the east's.

const Bonsai := preload("res://scripts/bonsai.gd")
const TIMES := 3  # a leaf turns gold when it came this often in one spar, or oftener, and was kept every time
const NEED := 8  # gold leaves before the whole tree is asked
const KEPT := 12  # codes whose best the save remembers
const FAST := 0.8  # the pace of its last leaf; the first has 1.0

static var clock := -1  # a test holds the day here


static func words() -> Dictionary:
	return Content.file("bouts").tree


static func today() -> int:
	return clock if clock >= 0 else int(Time.get_unix_time_from_system() / 86400.0)


## The day's code, the same for everybody: the first of its throws in which each leaf comes often enough to turn gold.
static func daily(day: int) -> String:
	var x := day % 50000 * 7919 % 65521  # no day under 50000 throws the same for ever
	for n in 99:
		var picked := []
		while picked.size() < 3:
			x = (x * 1103 + 12347) % 65521
			var l: String = Bonsai.leaves()[(x >> 4) % Bonsai.leaves().size()].letter
			if not picked.has(l):
				picked.append(l)
		var code := Bonsai.code(picked)
		var order := str(Bonsai.spar(code))
		if picked.all(func(l: String) -> bool: return order.count(l) >= TIMES):
			return code
	return Bonsai.code(["B", "C", "D"])


## Every leaf of `own` once, in the day's order, each quicker than the one before.
static func whole(own: Array, day: int) -> Array:
	var left := own.duplicate()
	var out := []
	var x := day * 7919 % 65521
	while not left.is_empty():
		x = (x * 1103 + 12347) % 65521
		out.append([left.pop_at((x >> 4) % left.size()), lerpf(1.0, FAST, float(out.size()) / maxi(own.size() - 1, 1))])
	return out


static func gold(book: Dictionary) -> Array:
	return book.gold if book.get("gold") is Array else []


## The best of a code, or of "tree": [leaves kept, of how many], -1 kept for never.
static func best(book: Dictionary, code: String) -> Array:
	var v: Variant = book.get("whole") if code == "tree" else [book.spar.get(code, -1), 12] if book.get("spar") is Dictionary else null
	return v if v is Array else [-1, 0]


## A spar is over (`got`: bonsai_law.gd's reward; `day`: when it began): what the book keeps of it, and what is said.
static func finish(book: Dictionary, got: Dictionary, day: int, own: Array) -> Array:
	var w := words()
	var kept: int = got.kept
	var full: bool = kept == got.of
	var tree: bool = got.code == "tree"
	var first := kept > int(best(book, got.code)[0])
	var out := ["%s: %d of %d kept%s." % ["The whole tree" if tree else got.code, kept, got.of, ", your best" if first else ""]]
	if tree:
		if first:
			book["whole"] = [kept, got.of]
		if full:
			out.append(w.again if book.has("leaf") else w.first)
			book["leaf"] = 1
		return out
	if first:
		if not book.get("spar") is Dictionary:
			book["spar"] = {}
		if not book.spar.has(got.code) and book.spar.size() >= KEPT:
			book.spar.erase(book.spar.keys()[0])
		book.spar[got.code] = kept
	out.append(w.ends.filter(func(r: Array) -> bool: return kept >= int(r[0]))[0][1])
	for l: String in got.gold:
		if own.has(l) and not gold(book).has(l):
			book["gold"] = gold(book) + [l]
			out.append(w.gilt % Bonsai.leaf(l).short)
	if full and got.code == daily(day):
		var was := int(book.get("cut", -1))
		if was > day + 7:  # paid on a clock that was wrong by weeks: put right, and tomorrow pays again
			book["cut"] = day
		elif was < day:
			book["cut"] = day
			Run.add_whetstones(1)
			out.append(w.cut)
	return out
