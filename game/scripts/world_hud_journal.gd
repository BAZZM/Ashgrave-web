extends RefCounted

## The quest page of the HUD's scroll (world_hud.gd, screen "quests"): first what is under way, then what can be taken now
## and who from, then what is done act by act, the lore found and the cutscenes, in pages that fit the panel (the HUD's
## `_jr_page`). A quest that is open says how far off its next step is and what it pays, and FOLLOW sets the ember trail to it
## (overworld_guide.gd `choose`). The other pages, THE LAND (world_hud_lands.gd) and THE TALLY (world_hud_tally.gd), are in
## the cel look only; the HUD's `tab` says which is on show. In the east's pack, not the core one (tools/build.py EAST_FILES).

const Look := preload("res://scripts/look.gd")
const Art := preload("res://scripts/art.gd")
const Cutscene := preload("res://scripts/cutscene.gd")
const GOLD := Color(1.0, 0.84, 0.55)
const GAP := 10.0
const TABS := [["", "QUESTS"], ["lands", "THE LAND"], ["tally", "THE TALLY"], ["famous", "FAMOUS"]]
const PIC := "icon_scroll_"  # Art's own shelf of icons, which the HUD empties when the screen closes
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

var h: WorldHud
var _trail := ""  # the quest the embers follow
const NEAREST := 10
## The journal as a flat list of headers and cards, and the pages (lists of indices into it). Built when the quest state
## or the screen size changes, never per frame.
var _entries: Array = []
var _pages: Array = []
var _rev := -1
var _size := Vector2.ZERO
var _cuts := 0
var _stood := Vector2.INF
var _leaves := {}  # the other pages, by tab
var _asked := {}
var _guide: GDScript = load("res://scripts/overworld_guide.gd")


func _init(hud: WorldHud) -> void:
	h = hud


func _close_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 170, p.position.y + 18, 146, 56)


func _prev_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 24, p.end.y - 76, 170, 56)


func _next_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 194, p.end.y - 76, 170, 56)


## FAMOUS (world_hud_famous.gd) is in the land's pack: its tab is there once that has come, on the desktop tier.
func _tabs() -> int:
	return TABS.size() if not Look.lean() and ResourceLoader.exists("res://scripts/world_hud_famous.gd") else TABS.size() - 1


## The scroll's pages, along the top beside the title (the cel look).
func _tab_rect(i: int) -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 330 + i * 160, p.position.y + 22, 150, 48)


func _blade_rect(card: Rect2) -> Rect2:
	return Rect2(card.end.x - 356, card.position.y + 6, 168, 42)


func _has_blade(e: Dictionary) -> bool:
	var guide: Variant = h.world.get("guide")
	return e.get("quest", "") == "oath" and guide != null and guide.can_seek_blade()


func _follow_rect(card: Rect2) -> Rect2:
	return Rect2(card.end.x - 172, card.position.y + 6, 160, 42)


## The page on show when it is not the quests: compiled the first time it is looked at.
func leaf() -> RefCounted:
	return page_of(h.tab) if Look.cel() and h.tab in ["lands", "tally", "famous"] else null


func page_of(tab: String) -> RefCounted:
	if not _leaves.has(tab):
		_leaves[tab] = (load("res://scripts/world_hud_%s.gd" % tab) as GDScript).new(h)
	return _leaves[tab]


func press(pos: Vector2) -> void:
	_refresh()
	if h._tap(_close_rect()).has_point(pos) or not h._panel().has_point(pos):
		h._close()
		return
	if Look.cel():
		for i in _tabs():
			if h._tap(_tab_rect(i)).has_point(pos):
				h.tab = TABS[i][0]
				h.page = 0
				h.pick = ""
				return
	if leaf() != null:
		leaf().press(pos)
	elif h._tap(_prev_rect()).has_point(pos):
		h._jr_page = maxi(h._jr_page - 1, 0)
	elif h._tap(_next_rect()).has_point(pos):
		h._jr_page = mini(h._jr_page + 1, _pages.size() - 1)
	else:
		for i in _pages[h._jr_page]:
			var e: Dictionary = _entries[i]
			if _has_blade(e) and h._tap(_blade_rect(_card_rect(i)), 6.0).has_point(pos):
				h.world.guide.first_blade()
				h._close()
				return
			if e.has("quest") and h._tap(_follow_rect(_card_rect(i)), 6.0).has_point(pos):
				var guide: Variant = h.world.get("guide")
				if guide != null and guide.job == "blade":
					guide.toggle_job()
					if Run.data.settings.get("follow", "") == e.quest:
						return
				_guide.call(&"choose", e.quest, guide)
				return
			# A seen cutscene's card (the CUTSCENES list): watch it again.
			if e.has("cut") and _card_rect(i).has_point(pos):
				h._close()
				Cutscene.play(h.world, e.cut)
				return


## What can be pressed on the page on show (desk_spots.gd).
func spots() -> Array:
	_refresh()
	var out: Array = []
	if leaf() != null:
		out = leaf().spots()
	else:
		for i in _pages[h._jr_page]:
			if _entries[i].has("quest"):
				if _has_blade(_entries[i]):
					out.append(_blade_rect(_card_rect(i)).get_center())
				out.append(_follow_rect(_card_rect(i)).get_center())
			elif _entries[i].has("cut"):
				out.append(_card_rect(i).get_center())
		if h._jr_page < _pages.size() - 1:
			out.append(_next_rect().get_center())
		if h._jr_page > 0:
			out.append(_prev_rect().get_center())
	if Look.cel():
		for i in _tabs():
			out.append(_tab_rect(i).get_center())
	return out + [_close_rect().get_center()]


## Where entry `i` of the page on show is drawn (the same walk as draw()).
func _card_rect(index: int) -> Rect2:
	var p := h._panel()
	var y := p.position.y + 100.0
	for i in _pages[h._jr_page]:
		var e: Dictionary = _entries[i]
		if i == index:
			return Rect2(p.position.x + 24, y, p.size.x - 48, e.h)
		y += e.h + GAP
	return Rect2()


## Quests the hero can take now: the main line first, then the nearest giver.
func _open_now() -> Array:
	var out: Array = Quests.ids().filter(func(id: String) -> bool: return Quests.offerable(id) and Quests.npc_shown(str(Quests.QUESTS[id].giver)))
	var far := {}
	for id in out:
		far[id] = -1.0 if Quests.MAIN.has(id) else _off(id)
	var at := {}
	for i in out.size():
		at[out[i]] = i
	out.sort_custom(func(a: String, b: String) -> bool: return far[a] < far[b] or far[a] == far[b] and at[a] < at[b])
	return out


## What the giver opens with, as much of it as one row holds.
func _asks(q: Dictionary, w: float) -> String:
	var who := str(Quests.NPCS[q.giver])
	var said: Array = Quests.lines(q.get("offer", []))
	if said.is_empty():
		return "Speak to %s." % who
	var row: Array = h._wrap("%s: \"%s\"" % [who, said[0]], 17, w - 30.0)
	return row[0] if row.size() == 1 else str(row[0]).rstrip(",.;:") + "...\""


func _off(id: String) -> float:
	var g: Dictionary = _guide.call(&"goal", id)
	return INF if g.is_empty() else _stood.distance_to(g.pos)


## Where a quest wants the hero next, as a way and a distance from where they stand.
func _where(id: String) -> String:
	var g: Dictionary = _guide.call(&"goal", id)
	if g.is_empty():
		return ""
	if not h.world.is_land:
		return "Out on the land: %s" % g.label
	var to: Vector2 = g.pos - _stood
	if to.length() <= float(g.r) + 6.0:
		return "Here: %s" % g.label
	return "%d m %s: %s" % [int(round(to.length() / 10.0)) * 10, WAYS[posmod(int(round(to.angle() / (PI / 4.0))), 8)], g.label]


static func pays(q: Dictionary) -> String:
	var r: Dictionary = q.get("reward", {})
	var out: PackedStringArray = []
	if r.has("item"):
		out.append(str(Items.info(r.item).get("name", r.item)))
	if r.has("tools"):
		out.append("axe and pick")
	if r.has("gold"):
		out.append("%d garlic" % int(r.gold))
	if r.has("cinders"):
		out.append("%d cinder%s" % [int(r.cinders), "" if int(r.cinders) == 1 else "s"])
	for m in r.get("mats", {}):
		out.append("%d %s" % [int(r.mats[m]), str(Craft.MATS[m].name).to_lower()])
	for sk in r.get("xp", {}):
		out.append("%d %s XP" % [int(r.xp[sk]), Craft.SKILLS[sk].name])
	return ", ".join(out)


func _refresh() -> void:
	var cuts := Cutscene.seen_list().size()
	var stand := Vector2(h.world.hero_pos.x, h.world.hero_pos.z)
	if _rev == Quests.rev and _size == h.size and _cuts == cuts and _stood == stand and not _entries.is_empty():
		return
	_stood = stand
	_rev = Quests.rev
	_cuts = cuts
	_size = h.size
	var p := h._panel()
	var w := p.size.x - 48.0 - 40.0
	_entries = []
	var now: Array = Quests.tracker_ids()
	for id in Quests.ids():
		if Quests.active(id) and not now.has(id):
			now.append(id)
	var trail := str(_guide.call(&"quest"))
	_trail = trail
	if now.has(trail):
		now.erase(trail)
		now.push_front(trail)
	if not now.is_empty():
		_entries.append({"head": "UNDER WAY", "h": 44.0})
		for id in now:
			_entries.append(_open_card(id, Quests.progress(id), w, trail))
	var open := _open_now()
	if not open.is_empty():
		# The story first, then what is nearest; the rest is on each land's own page.
		var main: Array = open.filter(func(id: String) -> bool: return Quests.MAIN.has(id))
		var rest: Array = open.filter(func(id: String) -> bool: return not Quests.MAIN.has(id))
		for part: Array in [["YOUR STORY, WAITING FOR YOU", main], ["OTHER WORK, NEAREST FIRST" if rest.size() <= NEAREST else "OTHER WORK, THE NEAREST %d OF %d (THE LAND LISTS THE REST)" % [NEAREST, rest.size()], rest.slice(0, NEAREST)]]:
			if not part[1].is_empty():
				_entries.append({"head": part[0], "h": 44.0})
				for id in part[1]:
					_entries.append(_open_card(id, _asks(Quests.QUESTS[id], w), w, trail))
	var acts := {}
	for id in Quests.ids():
		if Quests.state(id).get("done", false):
			(acts.get_or_add(int(Quests.QUESTS[id].get("act", 1)), []) as Array).append(id)
	var order: Array = acts.keys()
	order.sort()
	for a in order:
		_entries.append({"head": ("DONE IN ACT %d: %s" % [a, Quests.ACT_NAMES.get(a, "")]) if a < 4 else "DONE: %s" % Quests.ACT_NAMES.get(a, ""), "h": 44.0})
		for id in acts[a]:
			_entries.append(_card(Quests.QUESTS[id].name, "Complete", Quests.journal_text(id), w, true, false))
	if not Run.data.lore.is_empty():
		_entries.append({"head": "FOUND", "h": 44.0})
		for lid in Run.data.lore:
			var le := Story.lore_entry(lid)
			_entries.append(_card(le.name, "", le.text, w, true, false))
	if cuts > 0:
		_entries.append({"head": "CUTSCENES", "h": 44.0})
		for cid in Cutscene.seen_list():
			var sq := Cutscene.sequence(str(cid))
			if not sq.is_empty():
				var e := _card(str(sq.get("title", cid)), "", "Tap to watch it again.", w, true, false)
				e.cut = str(cid)
				e.h = 76.0
				_entries.append(e)
	_pages = [[]]
	var room := p.size.y - 100.0 - 80.0
	var used := 0.0
	for i in _entries.size():
		var eh: float = _entries[i].h + GAP
		# A heading does not stand alone at the foot of a page.
		var needs: float = eh + (float(_entries[i + 1].h) if _entries[i].has("head") and i + 1 < _entries.size() else 0.0)
		if used + needs > room and not (_pages[-1] as Array).is_empty():
			_pages.append([])
			used = 0.0
		(_pages[-1] as Array).append(i)
		used += eh
	h._jr_page = clampi(h._jr_page, 0, _pages.size() - 1)


func _card(title: String, status: String, detail: String, w: float, lit_title: bool, lit: bool) -> Dictionary:
	var rows := h._wrap(detail, 17, w)
	return {"title": title, "status": status, "rows": rows.slice(0, 3), "over": rows.size() > 3, "h": 54.0 + minf(rows.size(), 3) * 22.0, "gold": lit_title, "lit": lit}


## A quest that is under way or can be taken: its step, then how far that is and what the quest pays.
func _open_card(id: String, detail: String, w: float, trail: String) -> Dictionary:
	var e := _card(Quests.QUESTS[id].name + ("   (main story)" if Quests.MAIN.has(id) else ""), "", detail, w, true, id == trail)
	e.quest = id
	e.where = _where(id)
	e.pays = pays(Quests.QUESTS[id])
	e.h += 24.0
	return e


## Journal cards whose text would not fit (the quest bot fails on any).
func check() -> Array:
	_refresh()
	var bad: Array = []
	for e in _entries:
		if e.get("over", false):
			bad.append(e.title)
	return bad


func pages() -> int:
	_refresh()
	return _pages.size()


func draw(s: Vector2) -> void:
	_refresh()
	var p := h._shade(s)
	h._text({"lands": "THE LAND", "tally": "THE TALLY", "famous": "FAMOUS"}.get(h.tab, "QUESTS") if leaf() != null else "QUESTS", p.position + Vector2(28, 60), 38, GOLD, false)
	if h._paper:
		h._close_button(_close_rect())
	else:
		h._box(_close_rect())
		h._text("CLOSE", _close_rect().get_center() + Vector2(0, 7), 19, Color.WHITE)
	if Look.cel():
		for i in _tabs():
			h._box(_tab_rect(i), TABS[i][0] == (h.tab if leaf() != null else ""))
			h._text(TABS[i][1], _tab_rect(i).get_center() + Vector2(0, 7), 19, Color.WHITE)
	if leaf() != null:
		leaf().draw(p)
		return
	var page := h._jr_page
	var y := p.position.y + 100.0
	if _entries.is_empty():
		h._text("Nobody has asked owt of you yet. Talk to folk.", Vector2(p.get_center().x, y + 60), 22, Color(1, 1, 1, 0.7))
	for i in _pages[page]:
		var e: Dictionary = _entries[i]
		if e.has("head"):
			h._text(e.head, Vector2(p.position.x + 28, y + 28), 21, Color(1, 1, 1, 0.55), false)
		else:
			_draw_card(e, Rect2(p.position.x + 24, y, p.size.x - 48, e.h))
		y += e.h + GAP
	turner(page, _pages.size())


func _draw_card(e: Dictionary, r: Rect2) -> void:
	h._box(r, e.lit)
	var blade := _has_blade(e)
	if blade:
		var rect := _blade_rect(r)
		var hunting: bool = h.world.guide.job == "blade"
		h._box(rect, hunting)
		h._text("TURN BACK" if hunting else "FIRST BLADE", rect.get_center() + Vector2(0, 7), 17, GOLD)
	h._text(e.title, r.position + Vector2(18, 34), 24, GOLD if e.gold else Color(1, 1, 1, 0.6), false, r.size.x - (390.0 if blade else 210.0))
	if e.status != "":
		h._text(e.status, Vector2(r.end.x - 110, r.position.y + 34), 17, Color(0.5, 1.0, 0.6) if e.status == "Complete" else Color(1, 1, 1, 0.7))
	var wy := r.position.y + 62.0
	for row in e.rows:
		h._text(row, Vector2(r.position.x + 18, wy), 17, Color(1, 1, 1, 0.85), false)
		wy += 22.0
	if e.has("quest"):
		h._text(e.where, Vector2(r.position.x + 18, wy + 2.0), 17, Color(0.6, 0.75, 1.0), false, r.size.x * 0.46)
		if e.pays != "":
			var words := "Pays " + str(e.pays)
			var wide := minf(h.text_width(words, 17), r.size.x * 0.48)
			h._text(words, Vector2(r.end.x - 18 - wide, wy + 2.0), 17, Color(0.5, 1.0, 0.6), false, wide)
		var on: bool = str(e.quest) == _trail and not (blade and h.world.guide.job == "blade")
		h._box(_follow_rect(r), on)
		h._text("FOLLOWING" if on else "FOLLOW", _follow_rect(r).get_center() + Vector2(0, 7), 17, Color.WHITE)


## PREV, NEXT and which page this is, along the foot.
func turner(page: int, n: int) -> void:
	if n < 2:
		return
	var p := h._panel()
	h._text("Page %d of %d" % [page + 1, n], Vector2(p.get_center().x, p.end.y - 40), 20, Color(1, 1, 1, 0.7))
	var more := page < n - 1
	if page > 0 or not h._paper:
		h._box(_prev_rect(), page > 0)
		h._text("PREV", _prev_rect().get_center() + Vector2(0, 7), 19, Color.WHITE if page > 0 else Color(1, 1, 1, 0.35))
	if more or not h._paper:
		h._box(_next_rect(), more)
		h._text("NEXT", _next_rect().get_center() + Vector2(0, 7), 19, Color.WHITE if more else Color(1, 1, 1, 0.35))


# ---------------------------------------------------------------- the pictures

## art/<id>.webp, which is not in the web's packs: null while it is on its way, or when `known` does not name it.
func picture(id: String, px: int, known: bool) -> Texture2D:
	var key := PIC + id
	if Art._cache.has(key):
		return Art._cache[key]
	var t := Art.tex(id, px)  # the desktop build has them in its pack
	if t != null:
		return t
	if OS.has_feature("web") and known and not _asked.has(id):
		_asked[id] = true
		var http := HTTPRequest.new()  # one each: a page of them comes as fast as one
		h.add_child(http)
		http.request_completed.connect(_came.bind(id, px, http))
		if http.request(str(JavaScriptBridge.eval("new URL('art/%s.webp', document.baseURI).href" % id, true))) != OK:
			http.queue_free()
	return null


func _came(_result: int, code: int, _head: PackedStringArray, body: PackedByteArray, id: String, px: int, http: HTTPRequest) -> void:
	http.queue_free()
	if code != 200:
		return  # not asked for again
	_asked.erase(id)  # let go with the screen (Art.release), and asked for again the next time
	var img := Image.new()
	if h.screen in ["quests", "board"] and img.load_webp_from_buffer(body) == OK:
		img.resize(px, px * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
		img.fix_alpha_edges()
		Art._cache[PIC + id] = ImageTexture.create_from_image(img)
		h._drawn_key = []
		h.queue_redraw()
