extends RefCounted
## Quest foes: the foes a quest stands at a place (foes.json `quest`; docs/CONTENT_DATA.md, "Quest foes";
## docs/story/ACT3_PLAN.md section 4, lane B). Act 3's bosses and the raiders in the square.
##
## A row stands `count` figures at its `place` (a Land.PLACES id; `at` moves one off the landmark, `ring` spreads
## several round it) while every condition of its `when` holds (Quests.cond). When one of those conditions is
## "active:<quest>" and that quest has a kill step naming the foe, the step decides the rest: the foe is gone once
## that step is passed, as many stand as the step still needs, and a row with `after` (the King after the Precentor)
## stands only once the quest has reached its own step. The prompt on one is FIGHT (overworld_interact.gd, type
## "qfoe"); it never walks and never starts the fight itself. The duel is overworld_duels.gd's, the foe alone, with
## the encounter {"wild": <key>} so that a win goes down Run.on_win's land path: the loot table of that name
## (loot.json), Quests.on_kill(<key>). A row's `spare_flag` rides in the encounter for the duel (Run.encounter.spare_flag).
## A loss leaves the foe standing.
##
## Not loaded until a row is due (overworld_duels.gd asks once a second), so the title and a game before Act 3 never
## compile this. Each figure is a child of its place's chunk and goes with it.
##
## Test hooks: `--questfoe=gaz,king` (or `all`; on the web `?questfoe=`) stands those rows whatever the quests say;
## one that falls is gone for the session, and a row with `after` waits for that one to fall when both are asked for.
## `--boss-bot=PLAN` (boss_bot.gd, tools/check.js `bosses`) walks the hero through them.

var ow: Overworld
var forced: Array = []
## key -> how many have fallen this session.
var gone := {}
var ents: Array = []
var bot: RefCounted


static func rows() -> Dictionary:
	return Content.file("foes").get("quest", {})


static func _when(row: Dictionary) -> bool:
	var w: Array = row.get("when", [])
	if w.is_empty():
		return false
	for c: String in w:
		if not Quests.cond(c):
			return false
	return true


func _init(world: Overworld, ask: String) -> void:
	ow = world
	forced = Array(ask.split(",", false))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss-bot="):
			bot = (load("res://scripts/boss_bot.gd") as GDScript).new(self, ow, a.trim_prefix("--boss-bot="))


func _forced(key: String) -> bool:
	return key in forced or "all" in forced


## How many of `key` should stand now.
func want(key: String) -> int:
	var row: Dictionary = rows()[key]
	var n := int(row.get("count", 1))
	var fell := int(gone.get(key, 0))
	var after: String = row.get("after", "")
	if _forced(key):
		if after != "" and _forced(after) and int(gone.get(after, 0)) < int(rows()[after].get("count", 1)):
			return 0
		return maxi(n - fell, 0)
	if not _when(row):
		return 0
	for c: String in row.when:
		if not c.begins_with("active:"):
			continue
		var q := c.trim_prefix("active:")
		var steps: Array = Quests.QUESTS[q].steps
		var cur := int(Quests.state(q).get("step", 0))
		for i in steps.size():
			if steps[i].get("do", "") == "kill" and key in (steps[i].get("foes", []) as Array):
				if cur > i:
					return 0
				if cur == i:
					return clampi(int(steps[i].get("need", 1)) - int(Quests.state(q).get("count", 0)), 0, n)
				return 0 if after != "" else n
	# No step of the quest names it: it stands until it falls.
	return maxi(n - fell, 0)


## Where the `i`th of `key` stands.
func spot(key: String, i: int) -> Vector3:
	var row: Dictionary = rows()[key]
	var p := Vector2.ZERO
	for pl in Land.PLACES:
		if pl.id == row.place:
			p = pl.pos
	var n := int(row.get("count", 1))
	if row.has("ring"):
		# Spread round the place, on the side away from the town's hearth-side houses (north of it).
		var a := -PI * 0.5 + (i - (n - 1) * 0.5) * 0.95
		p += Vector2(cos(a), sin(a)) * float(row.ring)
	elif row.has("at"):
		p += Vector2(float(row.at[0]), float(row.at[1]))
	return Vector3(p.x, Land.walk_height(p.x, p.y), p.y)


## The rig.json figure and the look of a row (a row with `as` is that roaming boss).
static func figure(key: String) -> Array:
	var row: Dictionary = rows()[key]
	if row.has("as"):
		return [row["as"], (load("res://scripts/%s.gd" % row["as"]) as GDScript).call(&"look")]
	return [key, EnemyDef.make_quest(key).look]


static func label(key: String) -> String:
	var row: Dictionary = rows()[key]
	var name_: String = row.name if row.has("name") else EnemyDef.make_quest(key).display_name
	return "%s  Lv %d" % [name_, int(row.get("level", 1))]


## Once a second (overworld_duels.gd), and at once after a duel: stand who is due, take away who is not.
func tick() -> void:
	for i in range(ents.size() - 1, -1, -1):
		var e: Dictionary = ents[i]
		if not ow._chunks.has(e.ck) or not is_instance_valid(e.node):
			ents.remove_at(i)  # its chunk went, and the figure with it
	var changed := false
	for key in rows():
		var n := want(key)
		var have: Array = ents.filter(func(e: Dictionary) -> bool: return e.quest == key)
		while have.size() > n:
			_remove(have.pop_back())
			changed = true
		if have.size() >= n:
			continue
		var taken: Array = have.map(func(e: Dictionary) -> int: return int(e.i))
		for i in int(rows()[key].get("count", 1)):
			if have.size() >= n:
				break
			if i in taken:
				continue
			var e2 := _stand(key, i)
			if e2.is_empty():
				break
			have.append(e2)
			changed = true
	if changed:
		ow._collect_ents()
	if bot != null:
		bot.tick()


func _stand(key: String, i: int) -> Dictionary:
	var pos := spot(key, i)
	var ck: Vector2i = ow.terrain._chunk_of(pos)
	if not ow._chunks.has(ck):
		return {}
	var fg := figure(key)
	var v := FighterVisual.add_foe(ow._chunks[ck].root, fg[0], fg[1])
	v.position = pos
	var to := ow.hero_pos - pos
	v.rotation.y = atan2(-to.x, -to.z)
	var e := {"id": "q_%s_%d" % [key, i], "type": "qfoe", "quest": key, "i": i, "pos": pos, "home": pos, "label": label(key),
		"height": 2.2 * float((fg[1] as Dictionary).get("scale", 1.0)), "node": v, "ck": ck, "biome": ""}
	(ow._chunks[ck].ents as Array).append(e)
	ents.append(e)
	if ow._bot != "":
		print("QFOE stand %s i=%d at=%.1f,%.1f rig=%s" % [key, i, pos.x, pos.z, FighterVisual.foe_is_rig(fg[0])])
	return e


func _remove(e: Dictionary) -> void:
	ents.erase(e)
	if ow._chunks.has(e.ck):
		(ow._chunks[e.ck].ents as Array).erase(e)
	if is_instance_valid(e.node):
		(e.node as Node).queue_free()
	e.node = null
	if ow.near.get("id", "") == e.id:
		ow.near = {}


## Every frame while some stand: each turns to face the hero when near.
func face(delta: float) -> void:
	for e: Dictionary in ents:
		if not is_instance_valid(e.node):
			continue
		var to: Vector3 = ow.hero_pos - e.pos
		if to.length() < 30.0:
			var v: Node3D = e.node
			v.rotation.y = lerp_angle(v.rotation.y, atan2(-to.x, -to.z), clampf(delta * 4.0, 0.0, 1.0))
	if bot != null:
		bot.frame(delta)


## The encounter of one's duel (overworld_duels.gd _start_duel).
func encounter(e: Dictionary) -> Dictionary:
	var enc := {"id": e.id, "wild": e.quest}
	var flag: String = rows()[e.quest].get("spare_flag", "")
	if flag != "":
		enc["spare_flag"] = flag
	return enc


## overworld_duels.gd duel_done, before its group is let go: a won fight's quest foes are gone (killed or spared).
func duel_done(won: bool, group: Array) -> void:
	for e: Dictionary in group:
		if e.get("type", "") != "qfoe":
			continue
		if won:
			gone[e.quest] = int(gone.get(e.quest, 0)) + 1
			_remove(e)
		if ow._bot != "":
			print("QFOE after %s won=%s flags=%s" % [e.quest, won, JSON.stringify(Run.data.flags)])
	tick()
	ow._collect_ents()
