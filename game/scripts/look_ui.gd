extends RefCounted

## Cinderlight's menus, title and land HUD (docs/ART_BIBLE.md section 7), drawn for `world_hud.gd` when `--look=a` is on.
## Every function draws on the HUD control it is handed, inside that control's `_draw`. Nothing here runs without the look.
##
## The rules: bone text on soot; no gold boxes, a panel is a block of soot with an iron hairline, and the one that is
## lit (chosen, equipped, live) has an ember rule along its foot with a coal burning at the end of it; titles stay in
## Cinzel (carved stone), anything read at length or small is in the engine's plain face.

const Look := preload("res://scripts/look.gd")
const Brush := preload("res://scripts/brush.gd")

const SOOT := Color("#141214")
const SOOT_LIT := Color("#2A1A14")
const IRON := Color("#3A3436")
const RULE := Color("#7A3A1C")
const EMBER := Color("#FF6A1E")
const BONE := Color("#CFC6B4")
const DIM := Color("#8C857A")
## Text at or under this size is body text.
const BODY_MAX := 24
## The game's name, drawn in the brush face over the title backdrop (name_card).
const NAME := "BONSAI BADMEN"
const NUMBER := "44"
const INK := Color("#0E0C0B")
const BLOOD := Color("#B3121B")


## The accent and the rule in the look's colours (Look.ui): ember and rust in Cinderlight, blood red in the cel look.
static func ember() -> Color:
	return Look.ui("ember", EMBER)


static func rule() -> Color:
	return Look.ui("frame", RULE)


static func _c(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


## The face for a size: Cinzel (the HUD's font) for titles, the engine's plain face (Open Sans) for body text.
static func font(title_font: Font, font_size: int) -> Font:
	if font_size <= BODY_MAX:
		return body(title_font)
	# Headings in the title's brush face in the cel look, on the desktop tier (a face more is glyph textures more).
	return Brush.font() if font_size >= 30 and Look.cel() and not Look.lean() else title_font


## The body face. At Safe quality it is the title face: a second face is a second set of glyph textures, and the phone
## gets nothing that adds memory (0.7 to 1.7 MB at Full, docs/ART_BIBLE.md section 11; `--look-onefont` does the same at Full).
static func body(title_font: Font) -> Font:
	return title_font if (Look.lean() or "--look-onefont" in OS.get_cmdline_user_args()) else ThemeDB.fallback_font


## The two Safe HUDs share glyph atlases. Scale the result to the requested
## height so a new label doesn't allocate another size and outline texture.
static func atlas_size(px: int) -> int:
	return 20 if px <= 24 else (32 if px <= 38 else 52)


static func box(hud: Control, r: Rect2, lit: bool, header := 78.0) -> void:
	var big := r.size.x > 500.0 and r.size.y > 300.0
	hud.draw_rect(r, _c(Look.ui("lit", SOOT_LIT), 0.95) if lit else Color(SOOT.r, SOOT.g, SOOT.b, 0.93 if big else 0.86))
	hud.draw_line(r.position, Vector2(r.end.x, r.position.y), Color(IRON.r, IRON.g, IRON.b, 0.9), 1.0)
	var foot := r.end.y - 1.0
	if big:
		# A screen's panel: one ember hairline under the title band, burning at its left end.
		var y := r.position.y + header
		hud.draw_line(Vector2(r.position.x + 20.0, y), Vector2(r.end.x - 20.0, y), _c(rule(), 0.9), 1.5)
		coal(hud, Vector2(r.position.x + 20.0, y), 4.0)
		hud.draw_line(Vector2(r.position.x, foot), Vector2(r.end.x, foot), Color(IRON.r, IRON.g, IRON.b, 0.9), 1.0)
	elif lit:
		hud.draw_line(Vector2(r.position.x, foot), Vector2(r.end.x, foot), ember(), 2.0)
		coal(hud, Vector2(r.end.x - 3.0, foot), 3.5)
	else:
		hud.draw_line(Vector2(r.position.x, foot), Vector2(r.end.x, foot), _c(rule(), 0.7), 1.0)


## A live coal: the look's one mark (the lit end of a rule, a currency dot, a place on the map).
static func coal(hud: Control, c: Vector2, rad: float, a := 1.0) -> void:
	hud.draw_circle(c, rad * 2.4, _c(ember(), 0.16 * a))
	hud.draw_circle(c, rad, _c(ember(), a))
	hud.draw_circle(c, rad * 0.45, Color(1.0, 0.86, 0.6, a))


## The game's name as a card: the title backdrop (ui_title_backdrop, art.gd: a bone paper strip with a red brush stroke
## and a bonsai) `width` wide with its top at `top`, centred, and BONSAI BADMEN in ink with 44 in blood red on it, in the
## brush face (brush.gd). Without the backdrop (the cel look) the words are painted on the view itself: paper with an ink
## edge over one vermilion stroke. Returns the card's rect.
static func name_card(hud: CanvasItem, s: Vector2, top: float, width: float, backdrop: Texture2D) -> Rect2:
	var f := Brush.font()
	var h := width * (backdrop.get_height() / float(backdrop.get_width()) if backdrop != null else 0.24)
	var r := Rect2((s.x - width) * 0.5, top, width, h)
	if backdrop != null:
		hud.draw_texture_rect(backdrop, r, false)
	var size := maxi(16, int(width * (0.072 if backdrop != null else 0.08)))
	var w1 := f.get_string_size(NAME + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var w2 := f.get_string_size(NUMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# On the backdrop: a little left of the middle, standing on its stroke (the bonsai keeps the right end).
	var x := r.position.x + width * (0.45 if backdrop != null else 0.5) - (w1 + w2) * 0.5
	var y := r.position.y + h * 0.56
	if backdrop != null:
		hud.draw_string(f, Vector2(x, y), NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
	else:
		_stroke(hud, Vector2(x - size * 0.35, y + size * 0.3), w1 + w2 + size * 0.7, size * 0.3)
		hud.draw_string_outline(f, Vector2(x, y), NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 6), INK)
		hud.draw_string(f, Vector2(x, y), NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PAPER)
	hud.draw_string_outline(f, Vector2(x + w1, y), NUMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(3, size / (24 if backdrop != null else 6)), INK)
	hud.draw_string(f, Vector2(x + w1, y), NUMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, size, BLOOD if backdrop != null else VERMILION)
	return r


## The title's own two colours in the cel look (docs/ART_BIBLE_CEL.md section 10).
const PAPER := Color("#EFE7D2")
const VERMILION := Color("#D23A2A")


## One vermilion brush stroke `w` long and `t` thick, from `at` (its left end, half way down): loaded at the left, dry and
## split at the right.
static func _stroke(hud: CanvasItem, at: Vector2, w: float, t: float) -> void:
	for edge in [[t * 0.3, INK], [0.0, VERMILION]]:
		var grow: float = edge[0]
		var up := PackedVector2Array()
		var down := PackedVector2Array()
		for i in 41:
			var k := i / 40.0
			var thick := t * (0.06 + 1.34 * sqrt(minf(k * 5.0, 1.0)) - 1.3 * pow(k, 1.6)) + grow * (1.0 - 0.6 * k)
			var mid := at + Vector2(w * k - grow * 0.4 * (1.0 - k), t * (0.9 * sin(k * PI) - 0.9 * k))
			up.append(mid - Vector2(0, maxf(thick, 1.0) * (0.5 + 0.06 * sin(i * 2.3))))
			down.append(mid + Vector2(0, maxf(thick, 1.0) * (0.5 + 0.1 * sin(i * 3.1))))
		down.reverse()
		up.append_array(down)
		hud.draw_colored_polygon(up, edge[1])
	# Where the brush runs dry: ink shows between its hairs.
	for i in 3:
		var k0 := 0.52 + 0.09 * i
		var a := at + Vector2(w * k0, t * (0.9 * sin(k0 * PI) - 0.9 * k0 - 0.12 + 0.14 * i))
		var b := at + Vector2(w * 0.9, t * (0.9 * sin(0.9 * PI) - 0.81 - 0.04 + 0.05 * i))
		hud.draw_line(a, b, INK, maxf(1.0, t * 0.05))


## The title: the name card across the top over the northward view (the Ashgrave and its column of light are the
## picture), the bloodline line under it. `stats`: the bloodline line; `build`: the build line.
static func title(hud: Control, s: Vector2, f: Font, clock: float, stats: String, build: String, backdrop: Texture2D = null) -> void:
	# A band of soot behind the card only, fading down: the view stays clear. The cel title's words carry their own edge.
	for i in (0 if backdrop == null and Look.cel() else 8):
		hud.draw_rect(Rect2(0, i * s.y * 0.04, s.x, s.y * 0.04 + 1.0), Color(0.03, 0.03, 0.04, 0.5 * (1.0 - i / 8.0)))
	var card := name_card(hud, s, s.y * 0.03, minf(s.x * 0.92, s.y * 1.7), backdrop)
	var bf := body(f)
	var sw := bf.get_string_size(stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var x := (s.x - sw) * 0.5
	var ry := card.end.y + 22.0
	# A plate of soot under the line, so it reads over a bright view too (the cel look's snow-pale ground).
	if not Look.cel():
		hud.draw_rect(Rect2(x - 18.0, ry - 22.0, sw + 36.0, 42.0), Color(SOOT.r, SOOT.g, SOOT.b, 0.6))
	# The rule under the bloodline line burns from its right end like a wick.
	if not Look.cel():
		hud.draw_line(Vector2(x, ry + 12.0), Vector2(x + sw, ry + 12.0), _c(rule(), 0.95), 2.0)
		var burn := 0.75 + 0.25 * sin(clock * 5.0) * sin(clock * 1.7)
		hud.draw_line(Vector2(x + sw * 0.7, ry + 12.0), Vector2(x + sw, ry + 12.0), _c(ember(), 0.7 * burn), 2.0)
		coal(hud, Vector2(x + sw, ry + 12.0), 5.0, burn)
	hud.draw_string_outline(bf, Vector2(x, ry), stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 7 if Look.cel() else 4, Color(0.05, 0.06, 0.1, 0.9) if Look.cel() else Color(0, 0, 0, 0.7))
	hud.draw_string(bf, Vector2(x, ry), stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(BONE.r, BONE.g, BONE.b, 0.95))
	var go := "TAP TO BEGIN" if Look.touch() else "PRESS A TO BEGIN" if Look.pad() else "CLICK, OR PRESS ENTER"
	var gw := f.get_string_size(go, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var gx := (s.x - gw) * 0.5
	var gy := s.y * 0.9
	var a := 0.88 + 0.12 * sin(clock * 3.0)
	hud.draw_string_outline(f, Vector2(gx, gy), go, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0, 0, 0, 0.7 * a))
	hud.draw_string(f, Vector2(gx, gy), go, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(BONE.r, BONE.g, BONE.b, a))
	var bw := bf.get_string_size(build, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	hud.draw_string(bf, Vector2(s.x - bw - 28.0, s.y - 24.0), build, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(DIM.r, DIM.g, DIM.b, 0.8))


## Where the action prompt is drawn (prompt): a click or a tap on it does what the key does.
static func prompt_rect(s: Vector2, f: Font, text: String) -> Rect2:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	return Rect2(s.x * 0.5 - w * 0.5 - 52.0, s.y - 118.0, w + 58.0, 44.0)


## The action prompt without a thumb button: the key in an iron ring and the word beside it, low and centred.
static func prompt(hud: Control, s: Vector2, f: Font, text: String, sealed: bool, clock: float) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var c := Vector2(s.x * 0.5 - w * 0.5 - 30.0, s.y - 96.0)
	var tint := Color(0.85, 0.25, 0.2) if sealed else ember()
	hud.draw_circle(c, 22.0, Color(SOOT.r, SOOT.g, SOOT.b, 0.8))
	hud.draw_arc(c, 22.0, 0, TAU, 32, Color(tint.r, tint.g, tint.b, 0.7 + 0.3 * sin(clock * 5.0)), 2.0, true)
	var bf := body(f)
	var key := Look.key("E")
	var kw := bf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	hud.draw_string(bf, c + Vector2(-kw * 0.5, 8.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, BONE)
	hud.draw_string_outline(f, c + Vector2(36.0, 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, 0.8))
	hud.draw_string(f, c + Vector2(36.0, 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BONE)


## Gathering without a thumb button: a wick that burns across as the work is done.
static func gather(hud: Control, s: Vector2, f: Font, text: String, frac: float) -> void:
	var w := 260.0
	var a := Vector2(s.x * 0.5 - w * 0.5, s.y - 84.0)
	hud.draw_line(a, a + Vector2(w, 0), Color(IRON.r, IRON.g, IRON.b, 0.9), 2.0)
	hud.draw_line(a, a + Vector2(w * clampf(frac, 0.0, 1.0), 0), ember(), 2.0)
	coal(hud, a + Vector2(w * clampf(frac, 0.0, 1.0), 0), 4.0)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	hud.draw_string_outline(f, Vector2(s.x * 0.5 - tw * 0.5, a.y - 16.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, 0.8))
	hud.draw_string(f, Vector2(s.x * 0.5 - tw * 0.5, a.y - 16.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BONE)


## A dynamic font keeps every glyph it has drawn, at every size, in pictures of its own: after the title and a few menus
## that is 5 MB. The phone tier lets them go when a screen closes; what is still on show is drawn again at once.
static func forget_glyphs(f: Font) -> void:
	if f is FontFile and Look.lean():
		for i in (f as FontFile).get_cache_count():
			(f as FontFile).clear_size_cache(i)  # not clear_cache: that drops the face itself, which lines already set still name
		f.fallbacks = f.fallbacks  # the font's kept lines go too, and names on the ground (Label3D) draw themselves anew
