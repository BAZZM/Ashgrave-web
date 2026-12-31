extends RefCounted
## BOOOKINESS (owner's name, 10 Dec): how evil a region looks, 0 WELL BOOKY to 3 FUCKING CHILLINGGGGG.
## Worked out from the save: quests done (2 points to each region a step touches), hunts handed in (1 each),
## wild kills (1 per 10, at most 3). Levels at 2, 6 and 12 points. Design: plans/CLEANSING_DESIGN.md.
## Land.booky holds the levels for the rest of the game; loaded by overworld.gd only (not at the title).

const AT := [2, 6, 12]

## A calmed region left alone gets booky again (owner, 23 Dec 2026): SLIP_MIN minutes played on the land without setting foot
## in it or doing anything for it, and it is due to slip one level, never below SLIP_FLOOR (A BIT BOOKY). It slips when the
## player comes back, in front of them: the colour drains, blossom falls bare, lanterns go out. SLIP_TEND foes beaten there
## (a hunt handed in counts as five) win a slipped level back. Only the look, the foes' temper, the pay and the gathering luck
## read a level, so a slip can take nothing from a quest: the points themselves (`bk`) are never touched.
## `--booky-slip=MINUTES` tries another time (0.1 = six seconds).
const SLIP_MIN := 45.0
const SLIP_FLOOR := 1
const SLIP_TEND := 5
const SLIP_ENTER := 2.0  # seconds inside before it slips: past the border, and the region's name shown
const REGIONS := ["meadow", "forest", "marsh", "quarry", "ruins", "ashlands", "moor", "strid", "brim", "cove", "edge", "nab"]

var ow: Overworld
var _slip_s := SLIP_MIN * 60.0
var _in := ""
var _in_s := 0.0


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--booky-slip="):
			_slip_s = maxf(float(a.trim_prefix("--booky-slip=")) * 60.0, 1.0)


## A region's slip row in the save (`bk_slip`): [levels slipped, seconds left alone, what was done there (_done) when it
## slipped or was last won back, what was done there at the last look].
static func _row(r: String, done: int) -> Array:
	if not Run.data.has("bk_slip"):
		Run.data["bk_slip"] = {}
	if not Run.data.bk_slip.has(r):
		Run.data.bk_slip[r] = [0, 0.0, done, done]
	return Run.data.bk_slip[r]


## All that was ever done for a region, in foes: it only grows (unlike the points, whose kills stop counting at 30).
static func _done(r: String, pts: Dictionary) -> int:
	var bk: Array = Run.data.bk.get(r, [0, 0])
	return int(bk[0]) + SLIP_TEND * int(bk[1]) + SLIP_TEND * maxi(int(pts[r]) - mini(int(bk[0]) / 10, 3) - int(bk[1]), 0)


## A second on the land: time away, what was done there since, and the slip itself when the player is back.
func _tend(dt: float) -> void:
	var here: String = ow._biome
	_in_s = _in_s + dt if here == _in else 0.0
	_in = here
	var pts := points()
	var raw := levels(pts, false)
	for r: String in REGIONS:
		var done := _done(r, pts)
		var row := _row(r, done)
		var room := maxi(int(raw[r]) - SLIP_FLOOR, 0)
		if done != int(row[3]):
			row[1] = 0.0
			row[3] = done
			while int(row[0]) > 0 and done - int(row[2]) >= SLIP_TEND:
				row[0] = int(row[0]) - 1
				row[2] = int(row[2]) + SLIP_TEND
		if room - int(row[0]) <= 0:
			row[0] = mini(int(row[0]), room)
			row[1] = 0.0
		elif r != here:
			var was := float(row[1])
			row[1] = minf(was + dt, _slip_s)
			if was < _slip_s and float(row[1]) >= _slip_s:
				Run.captions.append("Word from %s: nobody has kept it, and it is getting booky again." % str(Land.BIOMES[r].name))
		elif _in_s >= SLIP_ENTER and float(row[1]) >= _slip_s:
			row[0] = int(row[0]) + 1
			row[1] = 0.0
			row[2] = done


static func foe_region(foe_id: String) -> String:
	return Land.biome_of(foe_id)


static func place_region(id: String) -> String:
	for pl in Land.PLACES:
		if pl.id == id:
			return Land.biome(pl.pos.x, pl.pos.y)
	return ""


## The regions a quest's steps touch.
static func quest_regions(q: Dictionary) -> Array:
	var out: Array = []
	for s in q.get("steps", []):
		var rs: Array = []
		match str(s.get("do", "")):
			"kill":
				for f in s.get("foes", []):
					rs.append(foe_region(f))
			"reach":
				rs.append(place_region(str(s.get("place", ""))))
			"talk", "bring":
				rs.append(place_region(str(s.get("to", ""))))
		for r in rs:
			if r in REGIONS and not r in out:
				out.append(r)
	return out


static func points() -> Dictionary:
	var pts := {}
	for r in REGIONS:
		var bk: Array = Run.data.bk.get(r, [0, 0])
		pts[r] = mini(int(bk[0]) / 10, 3) + int(bk[1])
	for id in Quests.QUESTS:
		if Quests.state(id).get("done", false):
			for r in quest_regions(Quests.QUESTS[id]):
				pts[r] += 2
	return pts


## `pts` when they are known already; without `slipped`, the levels as they were earned.
static func levels(pts := points(), slipped := true) -> Dictionary:
	var out := {}
	for r in REGIONS:
		var lv := 0
		for a in AT:
			if int(pts[r]) >= a:
				lv += 1
		# The march to the tower stays grim until the story ends.
		if r in ["ruins", "ashlands"] and int(Run.data.cinders) < 1:
			lv = mini(lv, 2)
		if slipped and lv > SLIP_FLOOR:
			lv = maxi(lv - int((Run.data.get("bk_slip", {}) as Dictionary).get(r, [0])[0]), SLIP_FLOOR)
		out[r] = lv
	return out


## Work the levels out again, each second. A change shows a banner and re-colours the loaded land and the map.
func refresh(first := false, dt := 1.0) -> void:
	if not first and ow.duel == null:
		_tend(dt)
	var now := levels()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--booky="):  # debug (shots): every region at this level
			for r in now:
				now[r] = clampi(int(a.trim_prefix("--booky=")), 0, 3)
	var rose: Array = []
	var fell: Array = []
	for r in now:
		if int(now[r]) > int(Land.booky.get(r, 0)) and not first:
			rose.append(r)
		elif int(now[r]) < int(Land.booky.get(r, 0)) and not first:
			fell.append(r)
	# What is not a region stays as it was: the named bands' own calm (bands.gd), without which they hunt the hero.
	now.merge(Land.booky)
	Land.booky = now
	if rose.is_empty() and fell.is_empty():
		return
	for r in fell:
		Run.captions.append("%s: %s AGAIN" % [str(Land.BIOMES[r].name).to_upper(), Land.BOOKY_NAMES[int(now[r])]])
		Run.captions.append("Left alone too long. Beat %d foes here, or hand in a hunt, to calm it." % SLIP_TEND)
	for r in rose:
		Run.captions.append("%s: %s" % [str(Land.BIOMES[r].name).to_upper(), Land.BOOKY_NAMES[int(now[r])]])
		if int(now[r]) > 0:
			Run.captions.append("Kills here pay %d%% more garlic. Rock, tree and water give %d%% more often." % [10 * int(now[r]), 8 * int(now[r])])
	Sfx.ui("quest" if fell.is_empty() else "break")
	(load("res://scripts/land_map.gd") as GDScript).call(&"repaint", Vector2(ow.hero_pos.x, ow.hero_pos.z))
	ow.terrain.recolour()


## Whether a region has been left alone long enough: it slips when the player next sets foot in it (the map says so).
func slipping(r: String) -> bool:
	var row: Array = (Run.data.bk_slip as Dictionary).get(r, [])
	return not row.is_empty() and float(row[1]) >= _slip_s
