extends RefCounted

## THE TALLY, the second page of the scroll (world_hud_journal.gd): everything the hero has beaten, gathered and made, with
## counts, and the deeds that are only numbers. Cel look only: paper, ink and round coins (ink_ui.gd).
##
## Nothing is listed by hand. Foes and bosses are every row of foes.json, what is gathered is every node's and beast's
## material, what is made is every recipe, so new content is on the page the day it is in the data. Counts are the save's
## `tally` (Run.tally). A foe not met yet is a black shape with only its land named: something to go looking for. At MARKS
## beaten a foe's page tells more: what it drops, then how often.
## Pictures: art/face_<id>.webp, made by tools/tally_faces.py (data/faces.json names them) and fetched as a page shows them; without one, an ink mask.

const Ink := preload("res://scripts/ink_ui.gd")
const Art := preload("res://scripts/art.gd")
const SECTIONS := ["FOES", "BOSSES", "GATHERED", "MADE", "DEEDS"]
const MARKS := {"FOES": [10, 50, 200], "BOSSES": [1, 3, 10], "GATHERED": [50, 250, 1000], "MADE": [1, 10, 50]}
const ACROSS := 5
const DOWN := 3
const PIC := "icon_face_"  # Art's own shelf of icons, which the HUD empties when the screen closes

var h: WorldHud
var _rows := {}  # section: [{id, name, n, where}], for `_for`
var _for := -1
var _asked := {}


func _init(hud: WorldHud) -> void:
	h = hud


# ---------------------------------------------------------------- what is on the page

func _n(kind: String, id: String) -> int:
	return int((Run.data.tally.get(kind, {}) as Dictionary).get(id, 0))


func _sum(kind: String) -> int:
	var n := 0
	for id in Run.data.tally.get(kind, {}):
		n += int(Run.data.tally[kind][id])
	return n


func section() -> String:
	return h.pick if h.pick in SECTIONS else _picked().get_slice(":", 0)


## The HUD's `pick` holds the section, and what is pointed at in it: "FOES:thrall".
func _picked() -> String:
	return h.pick if h.pick.contains(":") else "%s:" % (h.pick if h.pick in SECTIONS else "FOES")


func rows(which: String) -> Array:
	var stamp: int = Run.data.tally.hash()
	if stamp != _for or which == "DEEDS":  # deeds are counted from more than the tally
		_for = stamp
		_rows.clear()
	if not _rows.has(which):
		_rows[which] = {"FOES": _foes, "BOSSES": _bosses, "GATHERED": _gathered, "MADE": _made, "DEEDS": _deeds}[which].call()
	return _rows[which]


func _foes() -> Array:
	var out: Array = []
	var ids: Array = Land.FOES.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(Land.FOES[a].level) < int(Land.FOES[b].level))
	for id: String in ids:
		out.append({"id": id, "name": str(Land.FOES[id].get("name", id)), "n": _n("foe", id), "where": Land.region_of(id), "row": Land.FOES[id]})
	var quest: Dictionary = Content.dict("foes", "quest")
	for id: String in quest:
		if quest[id].get("kind", "") != "guardian":
			out.append({"id": id, "name": str(quest[id].get("name", id)), "n": _n("foe", id), "where": _place(quest[id]), "row": quest[id]})
	var tower: Dictionary = Content.dict("foes", "tower")
	for kind: String in ["lesser", "elite"]:
		for t in range(1, Run.FLOORS + 1):
			var names: Array = tower[kind].names
			out.append({"id": kind + str(t), "name": str(names[(t - 1) % names.size()]), "n": _n("foe", kind + str(t)), "where": "The tower, floor %d" % t, "row": {}})
	return out


func _bosses() -> Array:
	var out: Array = []
	var tower: Dictionary = Content.dict("foes", "tower")
	for t in range(1, Run.FLOORS + 1):
		var a: Dictionary = tower.archetypes[(t - 1) % (tower.archetypes as Array).size()]
		out.append({"id": "guardian%d" % t, "name": str(a.name), "n": _n("foe", "guardian%d" % t), "where": "The tower, floor %d" % t, "row": a})
	var others: Dictionary = Content.dict("foes", "roaming").duplicate()
	var quest: Dictionary = Content.dict("foes", "quest")
	for id: String in quest:
		if quest[id].get("kind", "") == "guardian":
			others[id] = quest[id]
	var ids: Array = others.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(others[a].get("level", 0)) < int(others[b].get("level", 0)))
	for id: String in ids:
		out.append({"id": id, "name": str(others[id].get("name", id)), "n": _n("foe", id), "where": _place(others[id]), "row": others[id]})
	return out


## Where a quest's foe stands: the land its place is in; one that roams, or waits in a hall, says so.
func _place(row: Dictionary) -> String:
	for pl in Land.PLACES:
		if pl.id == str(row.get("place", "")):
			return str(Land.BIOMES[Land.biome(pl.pos.x, pl.pos.y)].name)
	return "At the bottom of a hall" if row.has("place") else "Anywhere, when he likes"


func _gathered() -> Array:
	var out: Array = []
	for id: String in Land.NODES:
		var d: Dictionary = Land.NODES[id]
		out.append({"id": str(d.mat), "name": str(Craft.MATS[d.mat].name), "n": _n("got", d.mat), "where": "%s %d" % [Craft.SKILLS[d.skill].name, int(d.level)], "row": {}})
	for b: String in ["deer", "boar"]:
		out.append({"id": "raw_meat" if b == "deer" else "hide", "name": b.capitalize(), "n": _n("beast", b), "where": "Shot with bow or knives", "row": {}})
	# Anything gathered by a way this page has never heard of.
	var known: Array = out.map(func(r: Dictionary) -> String: return r.id)
	for id: String in Run.data.tally.get("got", {}):
		if not known.has(id) and Craft.MATS.has(id):
			out.append({"id": id, "name": str(Craft.MATS[id].name), "n": _n("got", id), "where": "", "row": {}})
	return out


func _made() -> Array:
	var out: Array = []
	for r: Dictionary in Craft.RECIPES:
		var o: Dictionary = r.out
		var icon := str(o.get("item", o.get("mat", "flask" if o.has("flask") else "")))
		out.append({"id": icon, "name": str(r.name), "n": _n("made", r.name), "where": "%s %d" % [Craft.SKILLS[r.skill].name, int(r.level)], "row": r})
	return out


## [label, number]
func _deeds() -> Array:
	var held: Dictionary = Run.data.tally.get("held", {}).duplicate()
	for id in Run.data.inventory:
		held[id] = 1
	var arms := held.keys().filter(func(id: String) -> bool: return Items.exists(id) and Items.slot_of(id) == "weapon").size()
	var done := Quests.ids().filter(func(id: String) -> bool: return Quests.state(id).get("done", false)).size()
	var halls: int = (Run.data.get("halls", {}).get("done", {}) as Dictionary).size()
	return [["Fights won", int(Run.data.kills)], ["Times put on your back", _sum("fell")], ["Fights won untouched", _sum("clean")],
		["Blows parried", _n("did", "parries")], ["Of them, perfectly", _n("did", "perfect")], ["Blows dodged", _n("did", "dodges")],
		["Finishing blows", _n("did", "execs")], ["Hunts handed in", _n("did", "hunts")], ["Quests done", done],
		["Halls cleared", halls], ["Chests opened on the land", (Run.data.ow_opened as Array).size()], ["Writings found", (Run.data.lore as Array).size()],
		["Weapons ever held", arms], ["Pieces of gear ever held", held.size()], ["Garlic earned", _n("did", "garlic")],
		["Things gathered", _sum("got")], ["Players beaten", int(Run.data.pvp_w)], ["Players who beat you", int(Run.data.pvp_l)]]


# ---------------------------------------------------------------- where it is on the page

func _sec_rect(i: int) -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 28 + i * 150, p.position.y + 88, 140, 40)


func _cell(i: int) -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 28 + (i % ACROSS) * 148.0, p.position.y + 140 + (i / ACROSS) * 146.0, 140, 140)


func _pages() -> int:
	return 1 if section() == "DEEDS" else maxi(1, ceili(rows(section()).size() / float(ACROSS * DOWN)))


func _shown() -> Array:
	return [] if section() == "DEEDS" else rows(section()).slice(h.page * ACROSS * DOWN, (h.page + 1) * ACROSS * DOWN)


func press(pos: Vector2) -> void:
	for i in SECTIONS.size():
		if h._tap(_sec_rect(i), 6.0).has_point(pos):
			h.pick = SECTIONS[i]
			h.page = 0
			return
	if h._tap(h.journal._prev_rect()).has_point(pos):
		h.page = maxi(h.page - 1, 0)
	elif h._tap(h.journal._next_rect()).has_point(pos):
		h.page = mini(h.page + 1, _pages() - 1)
	else:
		var on := _shown()
		for i in on.size():
			if _cell(i).has_point(pos):
				h.pick = "%s:%s" % [section(), on[i].name]


func spots() -> Array:
	var out: Array = range(SECTIONS.size()).map(func(i: int) -> Vector2: return _sec_rect(i).get_center())
	for i in _shown().size():
		out.append(_cell(i).get_center())
	if h.page < _pages() - 1:
		out.append(h.journal._next_rect().get_center())
	if h.page > 0:
		out.append(h.journal._prev_rect().get_center())
	return out


# ---------------------------------------------------------------- drawing

func draw(p: Rect2) -> void:
	var which := section()
	h.page = clampi(h.page, 0, _pages() - 1)
	for i in SECTIONS.size():
		h._box(_sec_rect(i), SECTIONS[i] == which)
		h._text(SECTIONS[i], _sec_rect(i).get_center() + Vector2(0, 6), 17, Color.WHITE)
	if which == "DEEDS":
		_draw_deeds(p)
		return
	var on := _shown()
	var want := _picked().get_slice(":", 1)
	var chosen: Dictionary = on[0] if not on.is_empty() else {}
	for r: Dictionary in on:
		if r.name == want:
			chosen = r
	for i in on.size():
		_coin(on[i], _cell(i), on[i] == chosen, which)
	var all := rows(which)
	var met := all.filter(func(r: Dictionary) -> bool: return int(r.n) > 0).size()
	h._text("%d of %d %s" % [met, all.size(), {"FOES": "beaten", "BOSSES": "beaten", "GATHERED": "gathered", "MADE": "made"}[which]],
		Vector2(p.end.x - 40.0 - 330.0, p.position.y + 116), 19, Color(1, 1, 1, 0.8), false)
	if not chosen.is_empty():
		_leaf(chosen, Rect2(p.end.x - 372, p.position.y + 140, 340, 426), which)
	h.journal.turner(h.page, _pages())


func _secret(which: String, r: Dictionary) -> bool:
	return which in ["FOES", "BOSSES"] and int(r.n) == 0


## How many of a thing's marks its count has passed.
func _marks(which: String, n: int) -> int:
	return MARKS[which].filter(func(m: int) -> bool: return n >= m).size()


func _coin(r: Dictionary, c: Rect2, chosen: bool, which: String) -> void:
	var at := c.position + Vector2(70, 56)
	if chosen:
		Ink.glow(h, at, 66.0)
	Ink.seal(h, at, 50.0, "", false, Color("#D9CDAE") if int(r.n) > 0 else Color("#BDB294"))
	var passed := _marks(which, int(r.n))
	if passed > 0:
		Ink.ring(h, at, 51.0, [Ink.NAVY, Ink.RED, Ink.BRASS][passed - 1])
	_picture(r, at, 46.0, which)
	h._text(("Not met yet" if which != "BOSSES" else "???") if _secret(which, r) else str(r.name), at + Vector2(0, 70), 16, Color(1, 1, 1, 0.5 if int(r.n) == 0 else 0.95), true, 142.0)
	if int(r.n) > 0:
		var words := Ink.count(int(r.n))
		var wide := maxf(60.0, 16.0 + 11.0 * words.length())  # a narrower stroke has no room for its bristles
		var box := Rect2(at.x + 50 - wide * 0.6, at.y + 22, wide, 26)
		Ink.stroke(h, box, Ink.INK, 4, 1.0, "bag ")
		h._dark.append(box)
		h._text(words, box.get_center() + Vector2(0, 7), 18, Ink.COUNT)


## A foe's head and shoulders, standing out of the top of its coin, or a thing's icon.
func _picture(r: Dictionary, at: Vector2, rad: float, which: String) -> void:
	var hidden := _secret(which, r)
	if which in ["GATHERED", "MADE"]:
		var icon := Art.icon(r.id)
		if icon != null:
			h.draw_texture_rect(icon, Rect2(at - Vector2(34, 34), Vector2(68, 68)), false, Color(1, 1, 1, 1.0 if int(r.n) > 0 else 0.35))
		else:
			Ink.mark(h, at, 0.8, "build", Ink.BRASS if int(r.n) > 0 else Color("#8E866F"))
		return
	var tex := _face(str(r.id).trim_suffix("_last"))  # Jamsheed's last stand is Jamsheed
	if tex == null:
		Ink.mask(h, at, rad * 0.62, "crow" if which == "BOSSES" else "reed")
		return
	var pts := PackedVector2Array([Vector2(-1, -1.2), Vector2(1, -1.2)])
	for i in 13:
		pts.append(Vector2.from_angle(PI * i / 12.0))
	var uv := PackedVector2Array()
	var on := PackedVector2Array()
	for q in pts:
		uv.append(Vector2(q.x * 0.5 + 0.5, (q.y + 1.2) / 2.2 * 0.98))
		on.append(at + q * rad * Vector2(1.06, 1.0))
	h.draw_colored_polygon(on, Color(0.07, 0.08, 0.14) if hidden else Color.WHITE, uv, tex)


## The leaf at the side: all that is known of the one pointed at.
func _leaf(r: Dictionary, box: Rect2, which: String) -> void:
	Ink.slip(h, box, 11)
	var x := box.position.x + 24.0
	var w := box.size.x - 48.0
	var y := box.position.y + 40.0
	var hidden := _secret(which, r)
	h._text("Who goes there?" if hidden else str(r.name), Vector2(x, y), 26, Color.WHITE, false, w)
	y += 26.0
	var title := str(r.row.get("title", "")) if not hidden else ""
	if title != "":
		h._text(title, Vector2(x, y), 16, Color(1, 1, 1, 0.6), false, w)
		y += 24.0
	y += 6.0
	var say: Array = []
	if r.where != "":
		say.append(str(r.where))
	if hidden:
		say.append("You have not beaten this one. Its page is blank until you do.")
	elif which in ["FOES", "BOSSES"]:
		if r.row.has("level"):
			say.append("Level %d" % int(r.row.level))
		if r.row.has("weak"):
			say.append("Hates %s, shrugs off %s" % [r.row.weak, r.row.get("resist", "nothing")])
		say.append("Beaten %s%s" % [_times(int(r.n)), ", %d untouched" % _n("clean", r.id) if _n("clean", r.id) > 0 else ""])
		if _n("fell", r.id) > 0:
			say.append("Beat you %s" % _times(_n("fell", r.id)))
		var best := float((Run.data.tally.get("best", {}) as Dictionary).get(r.id, 0.0))
		if best > 0.0:
			say.append("Your quickest: %d:%04.1f" % [int(best) / 60, fmod(best, 60.0)])
	elif which == "MADE":
		say.append("Never made" if int(r.n) == 0 else "Made: %d" % int(r.n))
		var needs: Array = []
		for m in r.row["in"]:
			needs.append("%d %s" % [int(r.row["in"][m]), str(Craft.MATS[m].name).to_lower()])
		say.append("Takes " + ", ".join(needs))
	else:
		var spot: Variant = h.journal._guide.get("MAT_AT").get(r.id)
		if spot is Vector2 and r.where != "Shot with bow or knives":
			say.append("Some near %s" % Land.BIOMES[Land.biome(spot.x, spot.y)].name)
		say.append("Never yet" if int(r.n) == 0 else ("Shot: %d" if r.id in ["raw_meat", "hide"] else "Gathered: %d") % int(r.n))
	for line: String in say:
		for row: String in h._wrap(line, 17, w):
			h._text(row, Vector2(x, y), 17, Color(1, 1, 1, 0.9), false)
			y += 23.0
	y += 6.0
	var marks: Array = MARKS[which]
	var passed := _marks(which, int(r.n))
	if which in ["FOES", "BOSSES"] and not hidden:
		if passed >= 1:
			Ink.rule(h, Vector2(x, y - 6.0), w)
			y += 18.0
			for d: Array in drops(r.id).slice(0, 5):
				h._text(d[0], Vector2(x, y), 16, Color(1, 1, 1, 0.9), false, w * 0.68)
				if passed >= 2:
					h._text("mostly" if d[1] >= 0.5 else "1 in %d" % roundi(1.0 / maxf(d[1], 0.001)), Vector2(x + w - 64.0, y), 16, Color(1, 1, 1, 0.6), false)
				y += 22.0
	elif which == "GATHERED":
		var into: Array = Craft.RECIPES.filter(func(c: Dictionary) -> bool: return (c["in"] as Dictionary).has(r.id))
		if not into.is_empty():
			Ink.rule(h, Vector2(x, y - 6.0), w)
			y += 18.0
			h._text("Goes into", Vector2(x, y), 16, Color(1, 1, 1, 0.6), false)
			for c: Dictionary in into.slice(0, 6):
				y += 22.0
				h._text("%s  (%s %d)" % [c.name, Craft.SKILLS[c.skill].name, int(c.level)], Vector2(x, y), 16, Color(1, 1, 1, 0.9), false, w)
	# The three marks along the foot, and what the next one gives.
	var foot := box.end.y - 30.0
	for i in 3:
		var at := Vector2(x + 14.0 + i * 38.0, foot - 4.0)
		Ink.seal(h, at, 14.0, "", false, [Ink.NAVY, Ink.RED, Ink.BRASS][i] if passed > i else Color("#CFC4A6"))
	if passed < 3 and not hidden:
		var gives := ""
		if which in ["FOES", "BOSSES"] and passed < 2:
			gives = ": what it drops" if passed == 0 else ": how often it drops"
		h._text("%d more%s" % [int(marks[passed]) - int(r.n), gives], Vector2(x + 124.0, foot + 2.0), 16, Color(1, 1, 1, 0.7), false, w - 124.0)


func _times(n: int) -> String:
	return "once" if n == 1 else "twice" if n == 2 else "%d times" % n


## What a foe can drop and the chance of each in one kill (loot.json), the likeliest first.
static func drops(id: String) -> Array:
	var Loot: GDScript = load("res://scripts/loot.gd")
	var all: Dictionary = Content.file("loot")
	var t: Dictionary = all.tables.get(id, {})
	var got := {}
	if t.is_empty():
		return []
	var kind: Dictionary = all.kinds[t.kind]
	for p in t.get("pools", []):
		var pool: Array = all.pools[p]
		var weight := {}
		for e: Array in pool:
			weight[e[1]] = int(weight.get(e[1], 0)) + (int(e[2]) if e.size() > 2 else 1)
		for e: Array in pool:
			var c := float(all.chances[e[1]]) * (float(kind.get("rare_k", 1.0)) if e[1] in ["rare", "legendary"] else 1.0)
			got[e[0]] = float(got.get(e[0], 0.0)) + c * int(kind.rolls) * (int(e[2]) if e.size() > 2 else 1) / int(weight[e[1]])
	for e: Array in t.get("signature", []):
		got[e[0]] = float(got.get(e[0], 0.0)) + float(kind.get("after", 0.25))
	for e: Dictionary in t.get("entries", []):
		if e.get("first", false):
			continue
		var ids: Array = [e.id] if e.has("id") else e.one_of
		for one in ids:
			got[one] = float(got.get(one, 0.0)) + float(e.chance) / ids.size()
	var out: Array = []
	for one: String in got:
		out.append([str(Loot.call(&"name_of", one)), minf(got[one], 1.0)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


func _draw_deeds(p: Rect2) -> void:
	var all := rows("DEEDS")
	for i in all.size():
		var at := p.position + Vector2(50 + (i % 3) * 370.0, 172 + (i / 3) * 72.0)
		var n := int(all[i][1])
		h._text(Ink.count(n), at, 32, Color(1, 1, 1, 1.0 if n > 0 else 0.35), false, 120.0)
		h._text(all[i][0], at + Vector2(0, 24), 17, Color(1, 1, 1, 0.75), false, 330.0)
		Ink.rule(h, at + Vector2(0, 34), 320.0, 0.2)
	h._text("Kept from this build on: what you did before it was never written down, save the fights, quests, chests and duels.",
		Vector2(p.position.x + 50, p.end.y - 34), 16, Color(1, 1, 1, 0.55), false, p.size.x - 100.0)


# ---------------------------------------------------------------- the pictures

## A foe's picture, or null while it is on its way or when there is none.
func _face(id: String) -> Texture2D:
	var key := PIC + id
	if Art._cache.has(key):
		return Art._cache[key]
	var t := Art.tex("face_" + id, 96)  # the desktop build has them in its pack
	if t != null:
		return t
	if OS.has_feature("web") and not _asked.has(id) and id in (Content.file("faces").faces as Array):
		_asked[id] = true
		var http := HTTPRequest.new()  # one each: a page of them comes as fast as one
		h.add_child(http)
		http.request_completed.connect(_came.bind(id, http))
		if http.request(str(JavaScriptBridge.eval("new URL('art/face_%s.webp', document.baseURI).href" % id, true))) != OK:
			http.queue_free()
	return null


func _came(_result: int, code: int, _head: PackedStringArray, body: PackedByteArray, id: String, http: HTTPRequest) -> void:
	http.queue_free()
	if code != 200:
		return  # not asked for again
	_asked.erase(id)  # let go with the screen (Art.release), and asked for again the next time
	var img := Image.new()
	if h.screen == "quests" and img.load_webp_from_buffer(body) == OK:
		img.resize(96, 96, Image.INTERPOLATE_LANCZOS)
		img.fix_alpha_edges()
		Art._cache[PIC + id] = ImageTexture.create_from_image(img)
		h._drawn_key = []
		h.queue_redraw()
