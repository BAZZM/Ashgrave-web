extends RefCounted
## ---- The notice boards of Toffley and Saltcote (docs/CITIES.md; the two `board` rows of Land.PLACES). In the east's pack: loaded where it
## is used, and by a core script only once overworld_terrain.gd's east() says the pack is here.
## `put` draws a board in the world for its quarter's builder. The rest is the sheet it opens (world_hud.gd, screen "board"): every quest on
## offer in the east land with who gives it and in which town, then every quest in hand with its next step. Picking a row sends
## the ember trail there (overworld_guide.gd `follow`). Nothing of it is saved.

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/overworld_toff.gd")
const InkUi := preload("res://scripts/ink_ui.gd")

## A giver's town: the nearest of these.
const TOWNS := [["Toffley", Land.SPA], ["Saltcote", Land.SALT], ["the Priory", Land.PRIORY], ["Brimstone Rocks", Land.BRIM], ["Malhollow", Vector2(444, -132)],
	["Howarth", Land.HOWARTH], ["Hawton", Land.HAWTON], ["the Moor", Vector2(340, 150)]]
const NOWT := "Nowt doing. Come back when tha's done summat."
const MOST := 10  # quests a page
const ROW := 40.0
const HEAD := 34.0

const TILE := Color("#333E66")
const TILE_LIT := Color("#53618E")
const OAK := Color("#6B5648")
const LAMP := Color("#FFB347")
## The papers of each board, 0 Toffley's and 1 Saltcote's: [x, top, width, height, tilt in degrees, what is on it].
const PAPERS := [
	[[-0.78, 2.3, 0.36, 0.52, 3.0, "lines"], [-0.34, 2.34, 0.4, 0.62, -2.0, "seal"], [0.13, 2.28, 0.34, 0.44, 4.0, "ring"], [0.62, 2.33, 0.52, 0.4, -3.0, "lines"],
		[-0.76, 1.64, 0.42, 0.42, -4.0, "columns"], [0.16, 1.74, 0.32, 0.56, -2.5, "columns"], [0.66, 1.82, 0.38, 0.54, 2.0, "lines"]],
	[[-0.72, 2.3, 0.46, 0.4, -5.0, "lines"], [-0.2, 2.32, 0.34, 0.66, 2.5, "columns"], [0.28, 2.3, 0.42, 0.5, -3.0, "seal"], [0.76, 2.26, 0.34, 0.42, 7.0, "lines"],
		[-0.78, 1.8, 0.34, 0.56, 3.0, "columns"], [-0.3, 1.56, 0.38, 0.34, -7.0, "ring"], [0.22, 1.7, 0.36, 0.44, 5.0, "lines"], [0.7, 1.74, 0.44, 0.56, -2.0, "columns"]]]

var h: Control
var _title := ""
var _pages: Array = [[]]
var _rev := -1


func _init(hud: Control) -> void:
	h = hud


# ---------------------------------------------------------------- in the world

## A board on the ground at `at`, read from the side `turn` (degrees) looks to. `lamps`: the builder's list of lit things.
static func put(chunk: Dictionary, o: Array, lamps: Array, at: Vector2, turn: float, kind: int) -> void:
	var fine: bool = Kit.dressed()
	var f := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Toff._at(at.x, at.y))
	for s: float in [-1.0, 1.0]:
		Toff._block(o, _on(f, s * 1.14, -0.3, 0), 0.5, 0.52, 0.5, Toff.SLATE, 0.8, Toff.GRIT_LIT)
		Toff._block(o, _on(f, s * 1.14, 0.1, 0), 0.2, 2.95, 0.2, Toff.INK, 0.82)
		for z: float in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(s * 1.12, 2.35, 0), f * Vector3(s * 1.12, 2.84, z * 0.5), 0.09, Toff.INK)
	# The planks, no two of a length, between two rails whose ends turn up.
	for i in 5:
		var low := 0.84 + 0.05 * sin(i * 2.7 + kind)
		Toff._block(o, _on(f, -0.88 + 0.44 * i, low, 0), 0.42, 2.46 + 0.04 * sin(i * 4.1) - low, 0.08, OAK.lerp(Toff.PINE, 0.3).lightened(0.035 * ((i * 3 + kind) % 4)))
	for y: float in [0.98, 2.5]:
		Toff._block(o, _on(f, 0, y, 0), 2.6, 0.11, 0.2, Toff.INK)
		for s: float in [-1.0, 1.0]:
			Toff._bar(o, f * Vector3(s * 1.28, y + 0.055, 0), f * Vector3(s * 1.5, y + 0.17, 0), 0.1, Toff.INK)
	_roof(o, _on(f, 0, 2.86, 0), 3.4, 1.5, 0.72, 0.34, TILE if kind == 0 else Toff.SLATE.lerp(TILE, 0.35))
	for i in (PAPERS[kind] as Array).size():
		_paper(o, f, PAPERS[kind][i], i, fine)
	if fine:  # and one on the back, for them as go round
		_paper(o, f * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), [0.3, 2.2, 0.42, 0.54, 6.0, "ring"], 1, fine)
	# Its lantern on one side, a strip of cloth on the other.
	var side := 1.0 if kind == 0 else -1.0
	Toff._bar(o, f * Vector3(side * 1.5, 2.72, 0), f * Vector3(side * 1.5, 2.36, 0), 0.03, Toff.INK)
	var hang := f * Vector3(side * 1.5, 2.0, 0)
	Toff._lathe(lamps, hang, [[0.08, 0.0], [0.15, 0.08], [0.15, 0.26], [0.08, 0.34]], 8 if fine else 5, [LAMP])
	for y: float in [-0.04, 0.33]:
		Toff._box(o, hang + Vector3.UP * y, Vector3(0.17, 0.05, 0.17), Toff.INK)
	var strip := f * Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(side * -1.5, 1.45, 0.02))
	Toff._bar(o, f * Vector3(side * -1.36, 2.7, 0), f * Vector3(side * -1.64, 2.7, 0), 0.05, Toff.INK)
	Toff._block(o, strip, 0.24, 1.24, 0.03, Toff.INDIGO.lightened(0.08))
	Toff._block(o, _on(strip, 0, 0.16, 0), 0.25, 0.07, 0.04, Toff.PAPER)
	if fine:  # one that blew down
		var g := f * Transform3D(Basis(Vector3.UP, 0.7), Vector3(side * -0.62, 0.05, 0.62))
		Toff._quad(o, g * Vector3(-0.2, 0, -0.26), g * Vector3(0.2, 0.02, -0.26), g * Vector3(0.2, 0.0, 0.26), g * Vector3(-0.2, 0.07, 0.26), Vector3.UP, Toff.PAPER.darkened(0.08), g * Vector3(0, -1, 0))
		for i in 3:
			Toff._block(o, _on(g, 0.0, 0.03, -0.14 + 0.12 * i), 0.26, 0.012, 0.022, Toff.INK)
	chunk.solids.append(Solids.box(at.x, at.y, deg_to_rad(turn), 2.5, 0.36, -INF, f.origin.y + 2.95, 0.6))


static func _on(f: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return f * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## A small roof on its eaves' middle, ridge along x: both slopes hollow, the ridge sagging and the corners lifted.
static func _roof(o: Array, f: Transform3D, w: float, d: float, high: float, curl: float, col: Color) -> void:
	var fine: bool = Kit.dressed()
	var nx := 10 if fine else 4
	var nz := 3 if fine else 2
	var mid := f * Vector3(0, high * 0.3, 0)
	var spot := func(s: float, t: float, u: float) -> Vector3:
		return f * Vector3(u * w * 0.5 * lerpf(0.84, 1.0, t), high * pow(1.0 - t, 1.7) + curl * pow(absf(u), 3.0) * (0.45 + 0.55 * t), s * d * 0.5 * t)
	var drop := f.basis.y * -0.08
	for s: float in [-1.0, 1.0]:
		for i in nz:
			for j in nx:
				var q: Array = []
				for e: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					q.append(spot.call(s, float(e[0]) / nz, float(e[1]) / nx * 2.0 - 1.0))
				Toff._quad(o, q[0], q[1], q[2], q[3], f.basis * Vector3(0, 1, s * 0.6), col if i % 2 else col.lerp(TILE_LIT, 0.25), mid)
				Toff._quad(o, q[0] + drop, q[1] + drop, q[2] + drop, q[3] + drop, f.basis * Vector3(0, -1, -s * 0.6), Toff.INK.lightened(0.04), mid)
		for j in nx:
			Toff._bar(o, spot.call(s, 1.0, float(j) / nx * 2.0 - 1.0), spot.call(s, 1.0, float(j + 1) / nx * 2.0 - 1.0), 0.11, TILE_LIT)
		for u: float in [-1.0, 1.0]:
			for i in nz:
				Toff._bar(o, spot.call(s, float(i) / nz, u), spot.call(s, float(i + 1) / nz, u), 0.13, TILE_LIT)
			var tip: Vector3 = spot.call(s, 1.0, u)
			Toff._bar(o, tip, tip + f.basis * Vector3(u * 0.16, 0.16, s * 0.1), 0.09, TILE_LIT)
		if fine:
			for k in 11:
				var u := (k - 5) / 5.6
				for i in nz:
					Toff._bar(o, spot.call(s, float(i) / nz, u), spot.call(s, float(i + 1) / nz, u), 0.07, TILE_LIT.darkened(0.12))
	for j in nx:
		var a: Vector3 = spot.call(1.0, 0.0, float(j) / nx * 2.0 - 1.0)
		var b: Vector3 = spot.call(1.0, 0.0, float(j + 1) / nx * 2.0 - 1.0)
		Toff._bar(o, a + f.basis.y * 0.04, b + f.basis.y * 0.04, 0.17, TILE_LIT)
	for u: float in [-1.0, 1.0]:
		var end: Vector3 = spot.call(1.0, 0.0, u)
		Toff._bar(o, end, end + f.basis * Vector3(u * 0.2, 0.34, 0), 0.13, Toff.INK)


## A sheet pinned by its top edge, its foot curling off the board, with ink on it.
static func _paper(o: Array, f: Transform3D, p: Array, i: int, fine: bool) -> void:
	var w: float = p[2]
	var l: float = p[3]
	var g := f * Transform3D(Basis(Vector3.BACK, deg_to_rad(p[4])), Vector3(p[0], p[1], 0.05 + 0.006 * (i % 3)))
	var out := func(v: float) -> float: return 0.015 + (0.05 + 0.03 * (i % 3)) * v * v * v
	var n := 4 if fine else 1
	var col := Toff.PAPER.darkened(0.05 * (i % 3))
	for k in n:
		var a := float(k) / n
		var b := float(k + 1) / n
		Toff._quad(o, g * Vector3(-w * 0.5, -l * a, out.call(a)), g * Vector3(w * 0.5, -l * a, out.call(a)), g * Vector3(w * 0.5, -l * b, out.call(b)),
			g * Vector3(-w * 0.5, -l * b, out.call(b)), f.basis.z, col, g * Vector3(0, -l * 0.5, -0.5))
	if fine:
		_disc(o, _on(g, 0, -0.045, 0.03), 0.024, Toff.INK)
	var ink := Toff.INK.lightened(0.1)
	match p[5] as String:
		"columns":
			for k in 3:
				var x := w * (0.27 - 0.27 * k)
				var end := 0.86 - 0.16 * ((k + i) % 3)
				_mark(o, g, Vector2(x, -l * 0.18), Vector2(x, -l * end), out, 0.03, ink, l)
		"ring":
			var last := Vector2.ZERO
			for k in 8:
				var q := Vector2(0, -l * 0.52) + Vector2.from_angle(TAU * k / 7.0 * 0.92 + 0.6) * w * 0.28
				if k > 0:
					_mark(o, g, last, q, out, 0.055 - 0.005 * k, ink, l)
				last = q
		_:
			for k in 4:
				_mark(o, g, Vector2(-w * 0.36, -l * (0.2 + 0.15 * k)), Vector2(w * (0.36 - 0.16 * ((k + i) % 2)), -l * (0.2 + 0.15 * k)), out, 0.022 if k else 0.045, ink, l)
			if p[5] == "seal":
				_disc(o, _on(g, w * 0.2, -l * 0.8, float(out.call(0.95)) + 0.012), 0.07, Toff.RED)


## A stroke of ink on a sheet `l` long, as flat as the paper.
static func _mark(o: Array, g: Transform3D, a: Vector2, b: Vector2, out: Callable, wide: float, col: Color, l: float) -> void:
	var side := (b - a).normalized().orthogonal() * wide * 0.5
	var p: Array = []
	for q: Vector2 in [a - side, b - side, b + side, a + side]:
		p.append(g * Vector3(q.x, q.y, float(out.call(clampf(-q.y / l, 0.0, 1.0))) + 0.012))
	Toff._quad(o, p[0], p[1], p[2], p[3], g.basis.z, col, g * Vector3(0, 0, -0.5))


static func _disc(o: Array, g: Transform3D, r: float, col: Color) -> void:
	for k in 8:
		var a := Vector2.from_angle(TAU * k / 8.0) * r
		var b := Vector2.from_angle(TAU * (k + 1) / 8.0) * r
		Toff._tri(o, g.origin, g * Vector3(a.x, a.y, 0), g * Vector3(b.x, b.y, 0), g.basis.z, col, g * Vector3(0, 0, -0.5))


# ---------------------------------------------------------------- what is on it

static func _spot(npc: String) -> Vector2:
	for pl: Dictionary in Land.PLACES:
		if pl.id == npc:
			return pl.pos
	return Vector2.INF


static func town(at: Vector2) -> String:
	var best := ""
	var far := INF
	for t: Array in TOWNS:
		var d := at.distance_to(t[1])
		if d < far:
			far = d
			best = t[0]
	return best


## What is on the board now: {"offer": rows, "hand": rows}, a row {id, name, text}. On offer: the east's givers who stand in the world.
static func notices() -> Dictionary:
	var offer: Array = []
	var hand: Array = []
	for id: String in Quests.ids():
		if not Quests.QUESTS.has(id):
			continue
		var q: Dictionary = Quests.QUESTS[id]
		if Quests.active(id):
			hand.append({"id": id, "name": str(q.name), "text": Quests.track_text(id).trim_prefix("%s: " % q.name)})
		elif Quests.offerable(id):
			var giver := str(q.get("giver", ""))
			var at := _spot(giver)
			if at != Vector2.INF and at.x > Land.EAST_X and Quests.npc_shown(giver):
				offer.append({"id": id, "name": str(q.name), "text": "%s, %s" % [Quests.NPCS.get(giver, giver), town(at)]})
	return {"offer": offer, "hand": hand}


func show_board(title: String) -> void:
	_title = title
	_rev = -1
	h.open("board")
	_refresh()


## The pages: lists of rows, {head}, {say} or a notice. A heading is written again where its list runs on.
func _refresh() -> void:
	if _rev == Quests.rev:
		return
	_rev = Quests.rev
	var all := notices()
	var room := _sheet().size.y - 116.0 - 66.0
	_pages = [[]]
	var used := 0.0
	var count := 0
	for part: Array in [["ON OFFER", all.offer], ["IN HAND", all.hand]]:
		var rows: Array = part[1]
		if rows.is_empty():
			if part[0] == "IN HAND":
				continue
			rows = [{"say": NOWT}]
		var fresh := true
		for r: Dictionary in rows:
			if count >= MOST or used + ROW + (HEAD if fresh else 0.0) > room:
				_pages.append([])
				used = 0.0
				count = 0
				fresh = true
			if fresh:
				(_pages[-1] as Array).append({"head": part[0]})
				used += HEAD
				fresh = false
			(_pages[-1] as Array).append(r)
			used += ROW
			count += 1
	h.page = clampi(h.page, 0, _pages.size() - 1)


# ---------------------------------------------------------------- the sheet

func _sheet() -> Rect2:
	var w := minf(h.size.x - 80.0, 900.0)
	return Rect2((h.size.x - w) * 0.5, 34, w, h.size.y - 62.0)


func _close_at() -> Vector2:
	var p := _sheet()
	return Vector2(p.end.x - 46, p.position.y + 52)


func _turn_at(step: int) -> Vector2:
	var p := _sheet()
	return Vector2(p.get_center().x + step * 84.0, p.end.y - 36)


## The page's rows with where each stands: [row, rect].
func _laid() -> Array:
	_refresh()
	var p := _sheet()
	var y := p.position.y + 116.0
	var out: Array = []
	for r: Dictionary in _pages[h.page]:
		var tall := HEAD if r.has("head") else ROW
		out.append([r, Rect2(p.position.x + 34, y, p.size.x - 68, tall)])
		y += tall
	return out


## What can be pressed, for the keyboard and the gamepad (desk_spots.gd).
func spots() -> Array:
	var out: Array = []
	for l: Array in _laid():
		if l[0].has("id"):
			out.append(Vector2(l[1].position.x + 22.0, l[1].get_center().y))
	if h.page < _pages.size() - 1:
		out.append(_turn_at(1))
	if h.page > 0:
		out.append(_turn_at(-1))
	return out + [_close_at()]


func turn(step: int) -> void:
	h.page = clampi(h.page + step, 0, _pages.size() - 1)


func press(pos: Vector2) -> void:
	if pos.distance_to(_close_at()) < (44.0 if h.Look.touch() else 30.0) or not _sheet().has_point(pos):
		h._close()
		return
	for step: int in ([-1, 1] if _pages.size() > 1 else []):
		if pos.distance_to(_turn_at(step)) < 32.0:
			turn(step)
			return
	for l: Array in _laid():
		if l[0].has("id") and l[1].has_point(pos):
			_pick(l[0])
			return


## The trail to a notice's giver or next step; picked again, back to the story.
func _pick(r: Dictionary) -> void:
	h._close()
	var gd: Variant = h.world.get("guide")
	var to: Dictionary = gd.goal(r.id) if gd != null else {}
	if to.is_empty():
		Run.captions.append("%s: %s. No ember knows the way, tha's on thi own." % [r.name, r.text])
	elif gd.follow(r.id):
		Run.captions.append("The embers lead to %s, %s." % [to.label, town(to.pos)] if (to.pos as Vector2).x > Land.EAST_X else "The embers lead to %s." % to.label)
	else:
		Run.captions.append("Back to the story.")


func draw(s: Vector2) -> void:
	var p := _sheet()
	h.draw_rect(Rect2(Vector2.ZERO, s), Color(InkUi.INK, 0.5))
	h._sheet(p, true)
	InkUi.words(h, h._font, _title, p.position + Vector2(40, 66), 38, InkUi.INK, p.size.x - 150.0)
	if _pages[-1][-1].has("id"):
		InkUi.words(h, h._font, "Pick a notice and the embers will lead thee to it.", p.position + Vector2(42, 96), 17, Color(InkUi.INK, 0.7))
	InkUi.seal(h, _close_at(), 26.0, "close", false, InkUi.RED)
	var gd: Variant = h.world.get("guide")
	for l: Array in _laid():
		var r: Dictionary = l[0]
		var at: Rect2 = l[1]
		var foot := at.end.y - 11.0
		if r.has("head"):
			InkUi.words(h, h._font, r.head, Vector2(at.position.x + 8, foot + 2.0), 18, Color("#A8341F"))
		elif r.has("say"):
			InkUi.words(h, h._font, r.say, Vector2(at.position.x + 50, foot), 20, Color(InkUi.INK, 0.8))
		else:
			var led: bool = gd != null and gd.asked == r.id
			if led:
				InkUi.stroke(h, at.grow_individual(0, -3, 0, -3), InkUi.BRASS, 4, 0.4, "bag ")
			InkUi.ring(h, Vector2(at.position.x + 22, at.get_center().y), 6.0, InkUi.RED if led else InkUi.NAVY)
			var half := at.size.x * 0.52
			InkUi.words(h, h._font, r.name, Vector2(at.position.x + 50, foot), 30, InkUi.INK, half - 70.0)
			InkUi.words(h, h._font, r.text, Vector2(at.position.x + half, foot - 1.0), 18, Color(InkUi.INK, 0.85), at.size.x - half - 8.0)
			InkUi.rule(h, Vector2(at.position.x + 44, at.end.y - 2.0), at.size.x - 52.0)
	if _pages.size() > 1:
		InkUi.words(h, h._font, "%d / %d" % [h.page + 1, _pages.size()], Vector2(p.get_center().x, p.end.y - 30), 18, InkUi.INK, -1.0, true)
		InkUi.seal(h, _turn_at(-1), 22.0, "prev", false, InkUi.NAVY, 1.0 if h.page > 0 else 0.35)
		InkUi.seal(h, _turn_at(1), 22.0, "next", false, InkUi.NAVY, 1.0 if h.page < _pages.size() - 1 else 0.35)
