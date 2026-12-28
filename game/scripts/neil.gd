extends RefCounted
## Neil the Seal: a boss who is always asleep somewhere on the land. The clock cuts time into slots (SLOT seconds) and each
## slot has its own random spot, worked out from the slot's number alone, so every player finds him in the same place and
## loading a save again does not move him. Beaten, he is gone until the next slot. He never starts the fight.
##
## His row and his loot are data/neil.json; both are in the east's pack (tools/build.py EAST_FILES), because the core pack
## is full. The first time the hero comes near, the row is put in with foes.json `quest`, and quest_foes.gd does the rest:
## it stands him, gives him the FIGHT prompt and the mark on the map, and runs the duel. neil_figure.gd is his body.
## NEILSEAL ARMOUR (items.json `neilseal_*`): every win gives a piece, one the hero does not have while there is one.
##
## overworld.gd makes one of these once the pack is here and ticks it once a second, until tick() says there is nothing to
## do (the hero is far off, or has beaten him); then it lets go of all this, which a phone has no memory to spare for, and
## makes a new one when `neil_rest` says so. Test: `--neil=here` (or `?neil=here`)
## lays him down by the hero, `--neil=x,z` at a spot, `--neil=slot:N` where slot N has him. Check: `neil` (neil_bot.gd).

const ID := "neil"
const SLOT := 1200
## How near the hero comes before the snoring is heard.
const HEARD := 95.0
## He does not leave for his next spot while the hero is this near.
const HOLD := 60.0
## Further off than this he needs no script; nearer than WAKE he does again.
const REST := 170.0
const WAKE := 140.0
## How near the hero stands to hear him talk in his sleep (a quest step `neil`).
const BESIDE := 7.0
## Open ground he needs round him.
const ROOM := 2.6

var ow: Overworld
var at := Vector2.INF
var slot := -1
var ask := ""
var _row := {}
var _table := {}
var _try := 0
var _down := false  # he has a free spot and quest_foes.gd may stand him
var _heard := false
var _age := 0
var _marked := false
var bot: RefCounted
var clock := -1  # a test holds the slot here


func _init(world: Overworld) -> void:
	ow = world
	_marked = bool(ow.neil_rest.get("marked", false))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--neil="):
			ask = a.trim_prefix("--neil=")
	if ask == "" and OS.has_feature("web"):
		ask = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('neil') || ''", true))
	if ask.begins_with("slot:"):
		clock = int(ask.trim_prefix("slot:"))
	if OS.get_cmdline_user_args().has("--neil-bot"):
		bot = (load("res://scripts/neil_bot.gd") as GDScript).new(self)


## Not in a test run (robots, pictures, pins) unless it asks for him.
func off() -> bool:
	return ask == "off" or ask == "" and Run.args_ask(Music.QUIET_ARGS)


## Where slot `n` has him, `t` counting on past spots that turned out to be taken.
static func spot(n: int, t := 0) -> Vector2:
	var r := RandomNumberGenerator.new()
	r.seed = hash("neil%d" % n)
	var p := Vector2.ZERO
	for i in 4000:
		p = Vector2(r.randf_range(Land.X_MIN, Land.X_MAX), r.randf_range(Land.Z_MIN, Land.Z_FAR))
		if fits(p):
			t -= 1
			if t < 0:
				break
	return p


## Dry, level, open country: not in a town, on a landmark or at the water's edge.
static func fits(p: Vector2) -> bool:
	if not Land.in_bounds(p.x, p.y) or Land.biome(p.x, p.y) in ["village", "spa"] or Land.water_dist(p.x, p.y) < 9.0 or Land.lake_dist(p.x, p.y) < Land.LAKE_R + 5.0:
		return false
	for pl: Dictionary in Land.PLACES:
		if p.distance_squared_to(pl.pos) < 15.0 * 15.0:
			return false
	var low := INF
	var high := -INF
	for i in 8:
		var q := p + Vector2.from_angle(TAU * i / 8.0) * 4.0
		if not Land.in_bounds(q.x, q.y) or Land.is_water(q.x, q.y):
			return false
		var h := Land.walk_height(q.x, q.y)
		low = minf(low, h)
		high = maxf(high, h)
	return high - low < 1.1


## Once a second, while the land runs and no duel is on (overworld.gd). False: nothing to do until `ow.neil_rest`.
func tick() -> bool:
	if off() or ow.war != null:
		return _rest(INF)
	if ow.duel != null or not ow.started:
		return true
	if bot != null:
		bot.tick()
	_age += 1
	var me := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var qf: RefCounted = ow.duels.qfoes
	if _down and qf != null and int(qf.gone.get(ID, 0)) > 0:
		_down = false
		Run.data.flags["neil_slot"] = str(slot)
		Run.captions.append("When you look back, Neil has gone. He will be lying about somewhere else before long.")
		Run.save()
	var now := int(Time.get_unix_time_from_system()) / SLOT
	if clock >= 0:
		now = clock
	if now != slot and not (_down and me.distance_to(at) < HOLD):
		_move(now, me)
	_mark()
	_retired(me)
	if _beaten():
		return bot != null or _rest((slot + 1) * float(SLOT))
	if ow.neil_rest.told != slot and Run.data.tutorial_done and _age > 12:
		ow.neil_rest.told = slot
		Run.captions.append("Word on the road: Neil the Seal is asleep somewhere in %s.%s" % [Land.BIOMES[Land.biome(at.x, at.y)].name, " He is marked on your map." if wanted() else ""])
	if not _down and ow.mover.chunks_ready(Vector3(at.x, 0.0, at.y)):
		_lie_down()
	if _down and not _heard and me.distance_to(at) < HEARD:
		_heard = true
		var way: String = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi((at - me).angle() / (PI / 4.0)), 8)]
		Run.captions.append("Snoring, loud enough to feel in your boots. It comes from the %s." % way)
	if _down:
		_offer()
		if me.distance_to(at) < BESIDE and wanted() == "neil":
			Quests.step_event("neil", true)
			_dress()
			_mark()
	if me.distance_to(at) > REST and ow.neil_rest.told == slot and bot == null:
		if _down:
			_stand(false)
		return _rest((slot + 1) * float(SLOT), at)
	return true


## What the quests want of him now: "neil" (stand by him), "kill" (wake him), or "".
static func wanted() -> String:
	for id: String in Run.data.quests:
		if id.begins_with("neil_") and Quests.active(id):
			var st := Quests.step(id)
			if st.do == "neil" or st.do == "kill" and ID in st.foes:
				return st.do
	return ""


## A red mark on both maps while a quest wants him (the fell race's marks, nab_race.gd: a race has them to itself).
func _mark() -> void:
	var on := wanted() != "" and not _beaten() and at != Vector2.INF
	if on or _marked:
		ow.set_meta("race_marks", [at] if on else [])
	_marked = on
	ow.neil_rest.marked = on


## His rope and his talk follow his story (neil_figure.gd `dress`).
func _dress() -> void:
	var qf: RefCounted = ow.duels.qfoes
	for e: Dictionary in (qf.ents if qf != null else []):
		if e.quest == ID and is_instance_valid(e.node) and e.node.has_method(&"dress"):
			e.node.dress()


func _rest(until: float, near := Vector2.INF) -> bool:
	if until != INF and _foreman_at() != Vector2.INF:
		return true  # the Foreman is out there too, and is stood when the hero comes by
	ow.neil_rest.merge({"until": until, "at": near, "near": WAKE, "rev": Quests.rev}, true)
	if ow._bot != "":
		print("NEIL rest slot=%d far=%s" % [slot, near != Vector2.INF])
	return false


func _beaten() -> bool:
	return str(Run.data.flags.get("neil_slot", "")) == str(slot)


func _move(to: int, me: Vector2) -> void:
	slot = to
	_try = 0
	_heard = false
	_down = false
	at = spot(slot)
	if ask == "here":
		at = me + Vector2(0.0, 12.0)
	elif ask.contains(","):
		at = Vector2(float(ask.get_slice(",", 0)), float(ask.get_slice(",", 1)))
	_stand(false)


## The ground round `at` is built: find him room there, or go on to the slot's next spot.
func _lie_down() -> void:
	for i in 61:
		var p := at + Vector2.from_angle(i * 2.4) * (sqrt(float(i)) * 1.6)
		if _room(p):
			at = p
			_down = true
			_stand(true)
			if ow._bot != "":
				print("NEIL down slot=%d at=%.1f,%.1f biome=%s try=%d" % [slot, at.x, at.y, Land.biome(at.x, at.y), _try])
			return
	_try += 1
	at = spot(slot, _try)


func _room(p: Vector2) -> bool:
	for i in 9:
		var q := p + (Vector2.from_angle(TAU * i / 8.0) * ROOM if i < 8 else Vector2.ZERO)
		var v := Vector3(q.x, 0.0, q.y)
		if not ow.mover.is_free(v) or Land.is_water(q.x, q.y) or ow.clan != null and ow.clan.home(v):
			return false
	return true


## Lets quest_foes.gd stand him at `at`, or takes him away.
func _stand(up: bool) -> void:
	if up and _row.is_empty():
		_row = Content.dict(ID, "foe").duplicate(true)
		_table = Content.dict(ID, "table").duplicate(true)
		if Quests.cond("quest:neil_rope"):
			_row.barks.merge({"intro": "Neil opens one eye. No bell. Only you. He gets up anyway.", "again": "Neil has been looking forward to this."}, true)
		_put_in("foes", "quest", _row)
		_put_in("foes", "roaming", _row)  # Story.bark finds a roaming boss's lines there
		_put_in("loot", "tables", _table)
	if not _row.is_empty():
		_row.at = [at.x, at.y]
	var qf: RefCounted = ow.duels.qfoes
	if qf == null:
		return  # overworld_duels.gd loads it within the second, now that a row is due
	qf.gone[ID] = 1
	qf.tick()  # the one at the old spot goes
	if up:
		qf.gone[ID] = 0
		qf.tick()


## Content's tables are read-only: his row goes in a copy that takes the table's place.
static func _put_in(file: String, table: String, row: Dictionary) -> void:
	var f := Content.file(file).duplicate()
	var t := (f[table] as Dictionary).duplicate()
	t[ID] = row
	f[table] = t
	Content._files[file] = f


## What a win gives: a piece of the set still missing, or any of the three to fuse.
func _offer() -> void:
	var all: Array = Content.dict(ID, "table").entries[0].one_of
	var missing := all.filter(func(id: String) -> bool: return not Run.data.inventory.has(id))
	_table.entries[0].one_of = missing if not missing.is_empty() else all


## The Night Foreman once he is clocked off (the quest neil_foreman): with a line in Old Tam's lake, or minding Daz's cart.
const JOBS := {"tam": ["fish", Vector2(88.7, 121.1), Vector2(126.0, 132.0)], "daz": ["mind", Vector2(54.6, 5.4), Vector2(56.0, 16.0)]}
var _foreman: Node3D
var _hello := false


func _foreman_at() -> Vector2:
	if not Quests.cond("quest:neil_foreman"):
		return Vector2.INF
	return JOBS[str(Run.data.flags.get("neil_foreman", "tam"))][1]


func _retired(me: Vector2) -> void:
	var p := _foreman_at()
	if p == Vector2.INF:
		return
	var far := me.distance_to(p)
	var pick := str(Run.data.flags.get("neil_foreman", "tam"))
	if not is_instance_valid(_foreman) and far < 90.0:
		var v := Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
		var ck: Vector2i = ow.terrain._chunk_of(v)
		if not ow._chunks.has(ck):
			return
		_foreman = (load("res://scripts/foreman_figure.gd") as GDScript).new()
		ow._chunks[ck].root.add_child(_foreman)  # and it goes with its chunk
		_foreman.position = v
		var to: Vector2 = JOBS[pick][2] - p
		_foreman.rotation.y = atan2(-to.x, -to.y)
		_foreman.configure({"scale": 1.05})
		_foreman.retire(JOBS[pick][0])
		if ow._bot != "":
			print("NEIL foreman job=%s at=%.1f,%.1f" % [JOBS[pick][0], p.x, p.y])
	if far < 7.0 and not _hello:
		_hello = true
		Run.captions.append((Content.dict(ID, "foreman")[pick] as Array).pick_random())
	elif far > 40.0:
		_hello = false
