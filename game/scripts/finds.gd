extends RefCounted
## What turns up while gathering, besides what was gathered (docs/HUNTS.md): data/finds.json has, for each gathering skill,
## what it is, the chance of it at each kind of spot, and the words. The chance grows by a hundredth of itself for every level past
## the spot's own (to `most` times at best), with the skill's marks (skill_marks.gd, `find`), and doubles with the magpie charm.
## Rules alone; in the east's pack. overworld_interact.gd asks `roll` after every gather. Counted in the tally as `found`.


static func rows(skill: String) -> Array:
	return Content.list("finds", skill)


## How many times likelier than its row says a find is for this hero at a spot of `needs`.
static func luck(skill: String, needs: int) -> float:
	var lvl := Run.skill(skill)
	var k := minf(1.0 + 0.01 * maxi(lvl - needs, 0), Content.number("finds", "most")) * (1.0 + Run.mark(skill, "find"))
	var charm: Variant = Run.data.settings.get("charm")
	return k * (2.0 if charm is Array and not charm.is_empty() and str(charm[0]) == "magpie" else 1.0)


## One gather at a spot: what else came of it, given and saved with the gather by the caller. The caption, or "".
static func roll(node_id: String, dice := -1.0) -> String:
	var def: Dictionary = Land.NODES[node_id]
	var k := luck(def.skill, int(def.level))
	var x := randf() if dice < 0.0 else dice
	for r: Dictionary in rows(def.skill):
		if r.has("mat") and not Craft.MATS.has(r.mat):
			continue
		x -= float(r.chance[node_id]) * k
		if x < 0.0:
			return give(def.skill, r)
	return ""


static func give(skill: String, r: Dictionary) -> String:
	var before := count(r.id)
	Run.tally("found", r.id)
	if r.has("mat"):
		Run.add_mat(r.mat, int(r.get("n", 1)))
		Run.tally("got", r.mat, int(r.get("n", 1)))
	if r.has("xp"):
		Run.train(skill, int(r.xp))
	var says: Array = r.say
	var line: String = says[before % says.size()]
	var pay := 0
	if r.has("garlic"):
		pay = randi_range(int(r.garlic[0]), int(r.garlic[1]))
	elif r.has("pair") and before % 2 == 1:
		pay = int(r.pair)
	Run.data.gold += pay
	if r.has("note"):
		var notes := Content.list("finds", "notes")
		return line % [pay, notes[before % notes.size()]]
	return line % pay if pay > 0 else line


static func count(id: String) -> int:
	return int((Run.data.tally.get("found", {}) as Dictionary).get(id, 0))


## For the skill's page: each find with how many so far, or question marks.
static func seen(skill: String) -> Array:
	return rows(skill).map(func(r: Dictionary) -> String: return "%s %d" % [r.name, count(r.id)] if count(r.id) > 0 else "???")
