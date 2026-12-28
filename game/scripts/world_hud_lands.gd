extends RefCounted

## THE LAND, a page of the scroll (world_hud_journal.gd): every land with its picture, how far it has come (the ring), and for
## the one pointed at what it is known for, up to three things worth doing there next, and what is left. Cel look only.
##
## Nothing is counted by hand, so new content joins by itself: the lands are Land.BIOMES, and a land's quests, foes, halls
## and high places are read from the data by where they stand. A new land wants a line in data/scroll.json and a picture
## (tools/land_pictures.py); without them it is a plain coin. There is no total for the whole game on purpose: it would
## fall each time something is added. A land with nothing left is SETTLED, and is only unsettled by something new.

const Look := preload("res://scripts/look.gd")
const Ink := preload("res://scripts/ink_ui.gd")
const Gate := preload("res://scripts/dungeon_gate.gd")
const Booky := preload("res://scripts/overworld_booky.gd")
const ACROSS := 5
const RUMOURS := "res://land/rumours.gd"
const FOE_MARKS := [10, 50]  # the tally's: what a foe drops, and how often
const KNOWN_K := 0.42  # how pale a land is that the hero has never stood in

var h: WorldHud
var _lands := {}  # id: what `_read` found, for `_for`
var _for := []


func _init(hud: WorldHud) -> void:
	h = hud


# ---------------------------------------------------------------- what is on the page

func ids() -> Array:
	return Land.BIOMES.keys()


func _at(p: Vector2) -> String:
	return Land.biome(p.x, p.y)


func here() -> String:
	return _at(Vector2(h.world.hero_pos.x, h.world.hero_pos.z)) if h.world.is_land else ""


func chosen() -> String:
	return h.pick if Land.BIOMES.has(h.pick) else here() if here() != "" else "village"


## The land a quest belongs to: the first wild one its steps touch, else where its giver stands.
func home_of(id: String) -> String:
	var q: Dictionary = Quests.QUESTS[id]
	var rs: Array = Booky.quest_regions(q)
	return rs[0] if not rs.is_empty() else Booky.place_region(str(q.giver))


func land(id: String) -> Dictionary:
	var stamp := [Quests.rev, Run.data.tally.hash(), (Run.data.ow_opened as Array).size(), str(Run.data.get("halls", {})).hash(), Run.data.skills.hash(),
		Run.data.settings.get("follow", ""), Land.booky.hash(), here()]
	if stamp != _for:
		_for = stamp
		_read()
	return _lands[id]


func _read() -> void:
	_lands = {}
	for b: String in Land.BIOMES:
		_lands[b] = {"quests": [], "foes": [], "halls": [], "heights": [], "now": [], "open": []}
		for k in ["foe", "alt", "aid"]:
			if str(Land.BIOMES[b].get(k, "")) != "":
				_lands[b].foes.append(Land.BIOMES[b][k])
	for id: String in Quests.ids():
		var b := home_of(id)
		if _lands.has(b):
			_lands[b].quests.append(id)
		if Quests.active(id):
			var g: Dictionary = h.journal._guide.call(&"goal", id)
			_lands[_at(g.pos) if not g.is_empty() else b if _lands.has(b) else "village"].now.append(id)
	for id: String in h.journal._open_now():
		var g: Dictionary = h.journal._guide.call(&"goal", id)
		if not g.is_empty():
			_lands[_at(g.pos)].open.append(id)
	var gates := Content.dict("hall_gates", "halls")
	for id: String in gates:
		if not gates[id].get("test", false) and Gate.stands(id):
			_lands[_at(Gate.place("hall_" + id).pos)].halls.append(id)
	for chest: String in Land.HEIGHTS:
		_lands[_at(Land.HEIGHTS[chest][0])].heights.append(chest)
	for b: String in _lands:
		var l: Dictionary = _lands[b]
		l.rows = [["Quests", l.quests.filter(func(id: String) -> bool: return Quests.state(id).get("done", false)).size(), l.quests.size()],
			["Foes met", l.foes.filter(func(id: String) -> bool: return _beaten(id) > 0).size(), l.foes.size()],
			["Halls", l.halls.filter(func(id: String) -> bool: return Gate.clears(id) > 0).size(), l.halls.size()],
			["High places", l.heights.filter(func(id: String) -> bool: return Run.data.ow_opened.has(id)).size(), l.heights.size()]]
		var got := 0
		var all := 0
		for r: Array in l.rows:
			got += r[1]
			all += r[2]
		if b in Booky.REGIONS:
			got += int(Land.booky.get(b, 0))
			all += 3
		l.part = float(got) / maxi(all, 1)
		l.settled = got == all and all > 0
		l.been = b == "village" or b == here() or (Run.data.tally.get("been", {}) as Dictionary).has(b) or l.rows.any(func(r: Array) -> bool: return r[1] > 0)
		l.next = _next(b, l)


func _beaten(foe: String) -> int:
	return int((Run.data.tally.get("foe", {}) as Dictionary).get(foe, 0))


## Up to three things worth doing in a land, one of each kind before a second of any: {say, more} and what its button
## does: `quest` or `hall` (the embers lead there), or `spot` (the map opens on it).
func _next(b: String, l: Dictionary) -> Array:
	var kinds: Array = [[], [], [], [], [], [], []]
	for id: String in l.now:
		kinds[0].append({"say": Quests.QUESTS[id].name, "more": Quests.progress(id), "quest": id})
	for id: String in l.open:
		kinds[1].append({"say": Quests.QUESTS[id].name, "more": "%s has something to ask you." % Quests.NPCS[Quests.QUESTS[id].giver], "quest": id})
	# What the townsfolk have told of the high places (land/rumours.gd, in the desktop tier's land pack).
	var heard: Array = (load(RUMOURS) as GDScript).call(&"heard", b) if ResourceLoader.exists(RUMOURS) else []
	for r: Dictionary in heard:
		kinds[2].append({"say": r.say, "more": r.more, "spot": r.spot})
	var told: Dictionary = Content.file("scroll").halls
	for id: String in l.halls:
		if Gate.clears(id) > 0:
			continue
		var lacks := Gate.missing(id)
		var gate: Dictionary = Content.dict("hall_gates", "halls")[id]
		if not Gate.known(id):
			kinds[3].append({"say": "A rumour", "more": str(told.get(id, "There is a red gate here somewhere, off the road."))})
		elif lacks.is_empty():
			kinds[3].append({"say": str(gate.name), "more": "The red gate will open for you. Level %d; you are %d." % [int(gate.level), Run.combat_level()], "hall": id})
		else:
			kinds[3].append({"say": str(gate.name), "more": "Its door wants " + ", ".join(lacks) + ".", "hall": id})
	for id: String in l.heights:
		if not Run.data.ow_opened.has(id) and not heard.any(func(r: Dictionary) -> bool: return r.chest == id):
			kinds[4].append({"say": str(Land.HEIGHTS[id][1]), "more": "There is a chest at the top. It will not open itself.", "spot": Land.HEIGHTS[id][0]})
	for id: String in l.foes:
		var n := _beaten(id)
		var who := str(Land.FOES[id].get("name", id))
		if n == 0:
			kinds[5].append({"say": "Somebody new", "more": "There is one here you have never beaten. The tally saved them a space."})
		elif n < FOE_MARKS[1]:
			var m: int = FOE_MARKS[0] if n < FOE_MARKS[0] else FOE_MARKS[1]
			kinds[5].append({"say": "%d more of: %s" % [m - n, who], "more": "Then the tally says %s." % ("what they carry" if m == FOE_MARKS[0] else "how often they drop it")})
	var lv := int(Land.booky.get(b, 0))
	if b in Booky.REGIONS and lv < 3:
		kinds[6].append({"say": "Make it %s" % Land.BOOKY_NAMES[lv + 1], "more": _calming(lv + 1)})
	var out: Array = []
	for turn in 3:
		for k: Array in kinds:
			if turn < k.size() and out.size() < 3:
				out.append(k[turn])
	return out


# ---------------------------------------------------------------- where it is on the page

func _cell(i: int) -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 28 + (i % ACROSS) * 148.0, p.position.y + 100 + (i / ACROSS) * 174.0, 140, 168)


func _leaf_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 784, p.position.y + 90, p.size.x - 808, p.size.y - 112)


## How to calm a land, and what the town gets out of it (homecoming.gd, which the phone tier goes without). Two rows at most.
func _calming(lv: int) -> String:
	if lv == 1 or Look.lean():
		return "Do a quest here, hand in a hunt, or beat the ones who live here."
	return "Quests, hunts and fights here. Then %s." % ("somebody moves to Ballusbag" if lv == 2 else "its banner goes up in Ballusbag")


func _goal_rect(i: int) -> Rect2:
	var r := _leaf_rect()
	return Rect2(r.position.x + 20, r.position.y + 256 + i * 78.0, r.size.x - 40, 74)


func _button(i: int) -> Rect2:
	var r := _goal_rect(i)
	return Rect2(r.end.x - 104, r.position.y - 3.0, 104, 30)


static func _does(g: Dictionary) -> bool:
	return g.has("quest") or g.has("hall") or g.has("spot")


func press(pos: Vector2) -> void:
	var all := ids()
	for i in all.size():
		if _cell(i).has_point(pos):
			h.pick = all[i]
			return
	var next: Array = land(chosen()).next
	for i in next.size():
		if _does(next[i]) and h._tap(_button(i), 6.0).has_point(pos):
			_go(next[i])
			return


func _go(g: Dictionary) -> void:
	var guide: RefCounted = h.world.get("guide")
	if g.has("quest"):
		h.journal._guide.call(&"choose", g.quest, guide)
	elif g.has("hall"):
		if guide != null:
			guide.lead_to("hall_" + str(g.hall))
	elif h.world.is_land:
		(load("res://scripts/world_hud_mini.gd") as GDScript).set(&"pin", g.spot)
		h.open("map")


func spots() -> Array:
	var out: Array = range(ids().size()).map(func(i: int) -> Vector2: return _cell(i).get_center())
	var next: Array = land(chosen()).next
	for i in next.size():
		if _does(next[i]):
			out.append(_button(i).get_center())
	return out


# ---------------------------------------------------------------- drawing

func draw(_p: Rect2) -> void:
	var all := ids()
	for i in all.size():
		_coin(all[i], _cell(i))
	_leaf(chosen(), _leaf_rect())


func _picture(b: String) -> Texture2D:
	return h.journal.picture("land_" + b, 320, (Content.file("scroll").lands as Dictionary).has(b))


## Three small lanterns: how far a land has come from WELL BOOKY.
func _lanterns(at: Vector2, lv: int) -> void:
	for i in 3:
		Ink.seal(h, at + Vector2((i - 1) * 17.0, 0), 6.5, "", false, Ink.BRASS if lv > i else Color("#CFC4A6"))


func _coin(b: String, c: Rect2) -> void:
	var l := land(b)
	var at := c.position + Vector2(70, 60)
	if b == chosen():
		Ink.glow(h, at, 70.0)
	Ink.seal(h, at, 52.0, "", false, Color("#D9CDAE"))
	var tex := _picture(b)
	if tex != null:
		var pts := PackedVector2Array()
		var uv := PackedVector2Array()
		var wide := float(tex.get_height()) / tex.get_width()
		for i in 32:
			var d := Vector2.from_angle(TAU * i / 32.0)
			pts.append(at + d * 48.0)
			uv.append(Vector2(0.5 + d.x * 0.5 * wide, 0.5 + d.y * 0.5))
		h.draw_colored_polygon(pts, Color.WHITE if l.been else Color(1, 1, 1, KNOWN_K), uv, tex)
	Ink.progress(h, at, 54.0, l.part)
	h._text(str(Land.BIOMES[b].name), at + Vector2(0, 76), 17, Color(1, 1, 1, 0.95 if l.been else 0.55), true, 144.0)
	if l.settled:
		Ink.seal(h, at + Vector2(38, 36), 15.0, "", false, Ink.RED)
		h.draw_polyline(PackedVector2Array([at + Vector2(32, 36), at + Vector2(36, 41), at + Vector2(45, 31)]), Color("#EFE7D2"), 3.0, true)
	if b in Booky.REGIONS:
		_lanterns(at + Vector2(0, 92), int(Land.booky.get(b, 0)))
	if b == here():
		var box := Rect2(at.x - 58, at.y - 62, 58, 24)
		Ink.stroke(h, box, Ink.INK, 4, 1.0, "bag ")
		h._dark.append(box)
		h._text("HERE", box.get_center() + Vector2(0, 6), 16, Ink.COUNT)


func _leaf(b: String, box: Rect2) -> void:
	var l := land(b)
	Ink.slip(h, box, 11)
	var x := box.position.x + 20.0
	var w := box.size.x - 40.0
	var y := box.position.y + 18.0
	var tex := _picture(b)
	if tex != null:
		var pic := Rect2(x, y, w, 112)
		var tall := pic.size.y / pic.size.x * tex.get_width()
		h.draw_texture_rect_region(tex, pic, Rect2(0, (tex.get_height() - tall) * 0.5, tex.get_width(), tall), Color(1, 1, 1, 1.0 if l.been else 0.6))
		h.draw_rect(pic, Ink.INK, false, 2.0)
	y += 138.0
	h._text(str(Land.BIOMES[b].name), Vector2(x, y), 26, Color.WHITE, false, w)
	y += 22.0
	if b in Booky.REGIONS:
		h._text(Land.BOOKY_NAMES[int(Land.booky.get(b, 0))], Vector2(x, y), 15, Color(1, 1, 1, 0.6), false, w)
	else:
		h._text("Safe ground", Vector2(x, y), 15, Color(1, 1, 1, 0.6), false, w)
	y += 22.0
	for row: String in h._wrap(str((Content.file("scroll").lands as Dictionary).get(b, "")), 16, w).slice(0, 3):
		h._text(row, Vector2(x, y), 16, Color(1, 1, 1, 0.9), false, w)
		y += 20.0
	var next: Array = l.next
	for i in next.size():
		_goal(next[i], i)
	if next.is_empty():
		var r := _goal_rect(0)
		Ink.rule(h, r.position + Vector2(0, -6), w)
		h._text("SETTLED" if l.settled else "Quiet, for now", r.position + Vector2(0, 26), 24, Color.WHITE, false, w)
		var words := "Nothing here is left undone. Folk sleep with the shutters open." if l.settled else "Nobody here wants owt of you today. Try again when you have done more elsewhere."
		var ry := r.position.y + 52.0
		for row: String in h._wrap(words, 16, w):
			h._text(row, Vector2(x, ry), 16, Color(1, 1, 1, 0.85), false, w)
			ry += 20.0
	var said: PackedStringArray = []
	for r: Array in l.rows:
		if int(r[2]) > 0:
			said.append("%s %d of %d" % [r[0], r[1], r[2]])
	var foot := box.end.y - 38.0
	Ink.rule(h, Vector2(x, foot - 22.0), w)
	for row: String in h._wrap("  •  ".join(said), 15, w).slice(0, 2):
		h._text(row, Vector2(x, foot), 15, Color(1, 1, 1, 0.75), false, w)
		foot += 19.0


func _goal(g: Dictionary, i: int) -> void:
	var r := _goal_rect(i)
	Ink.rule(h, r.position + Vector2(0, -6), r.size.x)
	var does := _does(g)
	h._text(str(g.say), r.position + Vector2(0, 20), 19, Color(1.0, 0.84, 0.55), false, r.size.x - (112.0 if does else 0.0))
	var y := r.position.y + 44.0
	for row: String in h._wrap(str(g.more), 15, r.size.x).slice(0, 2):
		h._text(row, Vector2(r.position.x, y), 15, Color(1, 1, 1, 0.85), false, r.size.x)
		y += 18.0
	if does:
		var guide: RefCounted = h.world.get("guide")
		var on: bool = str(Run.data.settings.get("follow", "")) == str(g.quest) if g.has("quest") else guide != null and g.has("hall") and guide.hall == "hall_" + str(g.hall)
		h._box(_button(i), on)
		h._text("MAP" if g.has("spot") else "ON IT" if on else "FOLLOW", _button(i).get_center() + Vector2(0, 6), 15, Color.WHITE)
