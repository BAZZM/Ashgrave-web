extends RefCounted
## BOOOKINESS (owner's name, 10 Dec): how evil a region looks, 0 WELL BOOKY to 3 FUCKING CHILLINGGGGG.
## Worked out from the save: quests done (2 points to each region a step touches), hunts handed in (1 each),
## wild kills (1 per 10, at most 3). Levels at 2, 6 and 12 points. Design: plans/CLEANSING_DESIGN.md.
## Land.booky holds the levels for the rest of the game; loaded by overworld.gd only (not at the title).

const AT := [2, 6, 12]
const REGIONS := ["meadow", "forest", "marsh", "quarry", "ruins", "ashlands", "moor"]

var ow: Overworld


func _init(owner_world: Overworld) -> void:
	ow = owner_world


static func foe_region(foe_id: String) -> String:
	for b in Land.BIOMES:
		if Land.BIOMES[b].foe == foe_id or Land.BIOMES[b].get("alt", "") == foe_id:
			return b
	return ""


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


static func levels() -> Dictionary:
	var pts := points()
	var out := {}
	for r in REGIONS:
		var lv := 0
		for a in AT:
			if int(pts[r]) >= a:
				lv += 1
		# The march to the tower stays grim until the story ends.
		if r in ["ruins", "ashlands"] and int(Run.data.cinders) < 1:
			lv = mini(lv, 2)
		out[r] = lv
	return out


## Work the levels out again. A rise shows a banner and re-colours the loaded land and the map.
func refresh(first := false) -> void:
	var now := levels()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--booky="):  # debug (shots): every region at this level
			for r in now:
				now[r] = clampi(int(a.trim_prefix("--booky=")), 0, 3)
	var rose: Array = []
	for r in now:
		if int(now[r]) > int(Land.booky.get(r, 0)) and not first:
			rose.append(r)
	Land.booky = now
	if rose.is_empty():
		return
	for r in rose:
		Run.captions.append("%s: %s" % [str(Land.BIOMES[r].name).to_upper(), Land.BOOKY_NAMES[int(now[r])]])
		if int(now[r]) > 0:
			Run.captions.append("Kills here pay %d%% more garlic. Rock, tree and water give %d%% more often." % [10 * int(now[r]), 8 * int(now[r])])
	Sfx.ui("quest")
	(load("res://scripts/land_map.gd") as GDScript).call(&"repaint", Vector2(ow.hero_pos.x, ow.hero_pos.z))
	ow.terrain.recolour()
