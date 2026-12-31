extends RefCounted
## What can be pressed on the screen that is open, as points (the desktop build's gamepad, desk_pad.gd, and
## the keyboard, world_hud_keys.gd, jump between them):
## the places each world_hud_*.gd part answers a tap at, asked of its own rectangles. The first is where the pointer starts.
## A part that has a `spots()` of its own is asked that instead.

const Look := preload("res://scripts/look.gd")


## Points in the HUD's own coordinates; empty where the pointer just moves freely.
static func of(h: Control) -> Array:
	if not h.world.started:
		return [h.war_button().get_center(), h.settings_button().get_center()]
	var x: Vector2 = h._close_rect().get_center()
	match h.screen:
		"": return _top(h)
		"bag", "shop": return _bag(h)
		"store": return _bag(h) if Look.cel() else _rows(h)
		"craft": return _rows(h)
		"skills": return h.skills.spots()
		"perks": return range(Craft.PERKS.size()).map(func(i: int) -> Vector2: return h.skills._perk_rect(i).get_center()) + [x]
		"boons": return range(Run.BOONS.size()).map(func(i: int) -> Vector2: return h.skills._boon_rect(i).get_center()) + [x]
		"moves": return [h._part("moves")._hints().get_center(), h._part("moves")._sound(0).get_center(), h._part("moves")._sound(1).get_center(), x]
		"players": return [h.players._rename_rect().get_center(), h.players._toggle_rect().get_center(), x]
		"quests": return h.journal.spots()
		"map": return h.map.spots() if h.map.has_method("spots") else _map(h)
		"talk": return _talk(h)
		"clan": return _clan(h)
		"vault": return _vault(h)
		"board": return h._part("board").spots()
		"lantern": return h.world.lantern.house.spots()
	return []


## Which page of a screen is up, for a screen that has several: the pointer starts again on a new page's first thing.
static func page(h: Control) -> String:
	return "lantern " + h.world.lantern.house.page() if h.screen == "lantern" and h.world.lantern.house != null else h.screen


## LB and RB on an open screen: the page before or after. True when the screen has such pages of its own.
static func turn(h: Control, step: int) -> bool:
	if h.screen == "board":
		h._part("board").turn(step)
		return true
	if h.screen == "quests":
		h.journal.press((h.journal._prev_rect() if step < 0 else h.journal._next_rect()).get_center())
		return true
	if (h.screen == "craft" or h.screen == "store" and not Look.cel()) and h.lists._rows().size() > 15:
		h.lists.press(h.lists._page_rect().get_center())
		return true
	return false


## Walking about: the row of seals, from the left, and the lines under the purse that can be pressed.
static func _top(h: Control) -> Array:
	var out: Array = []
	var b: Dictionary = h._buttons()
	var row: Array = [h.explore._clan_seal(), h.explore._moves()] if h._can_build() else [h.explore._moves()]
	for k in ["build", "online", "quests", "skills", "map", "bag"] if h.world.is_land else ["skills", "map", "bag"]:
		row.append(b[k])
	for r: Rect2 in row:
		out.append(Vector2(r.get_center().x, r.position.y + minf(32.0, r.size.y * 0.5)))
	for r: Rect2 in [h.explore.guide_rect, h.explore.job_rect]:
		if r.has_area():
			out.append(Vector2(r.position.x + minf(150.0, r.size.x * 0.5), r.get_center().y))
	if h.world.get("lantern") != null:
		out.append_array(h.world.lantern.spot())
	return out


static func _bag(h: Control) -> Array:
	var g: Variant = h.gear
	if not Look.cel():
		return []
	var out: Array = []
	if g._group() == "lineage" and h.fitting != null:
		out = range(-2, 8).map(func(i: int) -> Vector2: return g._lineage_button(i).get_center())
	else:
		var all: Array = g._things()
		var sheet: int = g._across() * g._down()
		for i in mini(sheet, all.size() - h.page * sheet):
			out.append(g._cell(i).get_center())
		if g._sheets(all.size()) > 1:
			out.append_array([g._turn_at(-1), g._turn_at(1)])
		if g.can_track():
			out.append(g._job_rect().get_center())
		var shown: String = g._shown()
		for r: Rect2 in g.buttons(shown):
			out.append(r.get_center())
	for i in g._strips().size():
		out.append(g._strip_rect(i).get_center())
	return out + [g._close_at()]


static func _rows(h: Control) -> Array:
	var n: int = h.lists._rows().size()
	var out: Array = []
	for i in mini(15, n - h.page * 15):
		out.append(h.lists._row_rect(i).get_center())
	if n > 15:
		out.append(h.lists._page_rect().get_center())
	return out + [h._close_rect().get_center()]


static func _map(h: Control) -> Array:
	var out: Array = []
	if h.world.is_land:
		for m in h.world.travel.markers():
			out.append(h.map._map_point(m.pos.x, m.pos.y))
	return out + [h.map._quality_rect().get_center(), h.map._unstuck_rect().get_center(), h._close_rect().get_center()]


static func _talk(h: Control) -> Array:
	var talk: Dictionary = h._talk
	var n: int = (talk.choices as Array).size()
	if int(talk.i) < (talk.lines as Array).size() - 1 or n == 0:
		return [h.talker.panel().get_center()]
	return range(n).map(func(i: int) -> Vector2: return h.talker.choice_rect(i).get_center())


static func _clan(h: Control) -> Array:
	var p: Variant = h._part("clan")
	var c: Variant = h.world.clans()
	if p.realm() != null:
		return p.realm().spots()
	var out: Array = [p.look_in().get_center()] if p.look_in().has_area() else []
	if not c.has():
		out = [p._go().get_center(), p._another()] + out
		for i in p.Clan.MASKS.size():
			out.append(p._mask_at(i))
		for i in p.Clan.CORDS.size():
			out.append(p._cord_at(i))
		if h._at_war():
			out.append(p._join().get_center())
		return out + [p._back()]
	if c.next_job().left > 0:
		out.append(p._raise().get_center())
	if c.mending().left > 0:
		out.append(p._mend().get_center())
	out.append_array([p._more_land().get_center(), p._less_land().get_center()])
	for i in c.plans.count():
		out.append(p._plan_at(i))
	if p.feud() != null and not c.state().get("gun") is Array:
		out.append(p.feud().cast_at(p._people_slip()).get_center())
	if p.feud() != null and p.feud().can_hire():
		out.append(p.feud().hire_at(p._people_slip(), p._power_slip().position.x).get_center())
	if h._at_war() and c.leads():
		var folk: Array = c.state().members.keys()
		for i in folk.size():
			if folk[i] != c.me():
				out.append_array([p._take_at(i).get_center(), p._out_at(i)])
	return out + ([p._scars().get_center()] if p._scars().has_area() else []) + [p._quit().get_center(), p._back()]


static func _vault(h: Control) -> Array:
	var p: Variant = h._part("clan")
	var out: Array = []
	for vault: bool in [false, true]:
		if vault and p._tab != "vault":
			continue
		var n: int = p._held(vault).size()
		for i in n:
			out.append(p._spot(vault, i, n).get_center())
	if p._tab == "trust":
		var n: int = h.world.clans().state().members.size()
		for i in n:
			out.append(p._member_rect(i, n).get_center())
	for i in p.AMOUNTS.size():
		out.append(p._amount_at(i))
	out.append(p._all_in().get_center())
	for i in p.STRIPS.size():
		out.append(p._strip_rect(i).get_center())
	return out + [p._shut()]


## From `at`, the nearest of `spots` in direction d (one of the four), or `at` when there is none that way.
static func next(spots: Array, at: Vector2, d: Vector2) -> Vector2:
	var best := INF
	var to := at
	for s: Vector2 in spots:
		var along := (s - at).dot(d)
		var off := absf((s - at).dot(Vector2(-d.y, d.x)))
		if along > 6.0 and off < along * 3.0 + 12.0 and along + off * 2.0 < best:
			best = along + off * 2.0
			to = s
	if to == at:  # nothing in that quarter: whatever lies that way at all
		for s: Vector2 in spots:
			var along := (s - at).dot(d)
			if along > 6.0 and s.distance_to(at) < best:
				best = s.distance_to(at)
				to = s
	return to
