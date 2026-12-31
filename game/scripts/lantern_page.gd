extends RefCounted
## What the Lantern House's pages are drawn with: ink_ui.gd's shapes under the menus' one rule. Paper tells you something, brush ink is
## an action or a name, cloth is what you own, a round seal is a move at the table. No boxes. Text keeps to sizes the HUD holds already.

const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const INK := InkUi.INK
const PAPER := InkUi.PAPER
const RED := InkUi.RED
const NAVY := InkUi.NAVY
const CLOTH := InkUi.CLOTH
const BRASS := InkUi.BRASS
const JADE := InkUi.JADE
const COUNT := InkUi.COUNT
const DIM := Color("#5A5348")  # small words on paper
const DEEP := Color("#17624E")  # jade that can be read on paper
const RUST := Color("#A8341F")  # red that can be read on paper
const RANK := 27  # the one size a card's rank is held at; smaller and larger cards scale it

static var _title: Font


## The face for what is written. On the phone tier every size of a face is memory, so there is the plain one for all that has a
## figure in it (the carved face's 1 reads as an I, and this is somebody's garlic) and the carved one for headings.
static func title(text := "", px := 0) -> Font:
	if Look.lean() and (px<30 or RegEx.create_from_string("[0-9]").search(text)!=null):
		return ThemeDB.fallback_font
	if _title == null:
		_title = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	return _title


static func say(on: CanvasItem, text: String, at: Vector2, px: int, col := INK, centred := false, max_w := -1.0) -> float:
	return InkUi.words(on,title(text,px),text,at,px,col,max_w,centred)


## Ends at `at` instead of beginning there.
static func say_left_of(on: CanvasItem, text: String, at: Vector2, px: int, col := INK) -> void:
	var held := InkUi.LookUi.atlas_size(px) if Look.lean() else px
	var w: float = InkUi.LookUi.font(title(text,px),px).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,held).x*px/held
	say(on,text,at-Vector2(w,0),px,col)


static func sheet(on: CanvasItem, r: Rect2) -> void:
	InkUi.slip(on,r)
	InkUi.rod(on,r.position+Vector2(0,2),r.size.x)


## An action in words: one pull of the brush with its name on it.
static func brush(on: CanvasItem, r: Rect2, text: String, main := false, hot := false, enabled := true, px := 18) -> void:
	var tint := RED if main else NAVY
	if enabled:  # an ink edge, for where the room behind is as dark as the brush
		InkUi.stroke(on,r.grow(2),INK,4,1.0,"house ")
	InkUi.stroke(on,r,tint.lightened(0.18) if hot else tint,4,1.0 if enabled else 0.22,"house ")
	say(on,text,r.get_center()+Vector2(-6,px*0.36),px,PAPER if enabled else Color(INK,0.6),true,maxf(r.size.x-60,r.size.x*0.72))


## A move at the table: a round seal with its words on it, a line each.
static func seal(on: CanvasItem, at: Vector2, r: float, rows: Array, tint := NAVY, hot := false, enabled := true) -> void:
	InkUi.seal(on,at,r,"",hot,tint,1.0 if enabled else 0.4)
	var px := 18 if rows.size()<3 else 16
	for i in rows.size():
		say(on,rows[i],at+Vector2(0,px*0.36+(i-(rows.size()-1)*0.5)*px*1.12),px,Color(PAPER,1.0 if enabled else 0.75),true,r*1.62)


static func _round(s: Vector2, r: float, inset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 4:
		var c: Vector2 = [Vector2(s.x-r,r),Vector2(s.x-r,s.y-r),Vector2(r,s.y-r),Vector2(r,r)][i]
		for k in 6:
			pts.append(c+Vector2.from_angle(-PI*0.5+PI*0.5*(i+k/5.0))*(r-inset))
	return pts


## A playing card, or (id below nothing) the place where one will lie.
static func card(on: CanvasItem, at: Vector2, id: int, w: float) -> void:
	var s := Vector2(w,w*1.33)
	on.draw_mesh(InkUi._keep("house card %d %s" % [int(w),id<0],func(pen: InkUi.Pen) -> void:
		if id<0:
			pen.poly(_round(s,w*0.12,0),Color(INK,0.13))
			return
		pen.poly(_round(s,w*0.12,0),INK)
		pen.poly(_round(s,w*0.12,2.0),Color("#fffaf0"))),null,Transform2D(0.0,at))
	if id<0:
		return
	var suit := floori(id/13.0)
	var ink := Color("bf243f") if suit in [1,2] else Color("182837")
	var face := InkUi.LookUi.body(title())
	var held := 32 if Look.lean() else RANK
	var k := w*0.47/held
	var rank: String = ["2","3","4","5","6","7","8","9","10","J","Q","K","A"][id%13]
	on.draw_set_transform(at+Vector2(w*0.5-face.get_string_size(rank,HORIZONTAL_ALIGNMENT_LEFT,-1,held).x*k*0.5,w*0.55),0.0,Vector2.ONE*k)
	on.draw_string(face,Vector2.ZERO,rank,HORIZONTAL_ALIGNMENT_LEFT,-1,held,ink)
	on.draw_set_transform(Vector2.ZERO)
	_suit(on,suit,at+Vector2(w*0.5,w*0.93),w*0.2,ink)


## A suit as a shape: the web build's font has no card signs, and showed boxes of numbers.
static func _suit(on: CanvasItem, suit: int, at: Vector2, r: float, ink: Color) -> void:
	match suit:
		0:
			for p in [Vector2(0,-0.55),Vector2(-0.6,0.25),Vector2(0.6,0.25)]:
				on.draw_circle(at+p*r,r*0.52,ink,true,-1,true)
		1:
			on.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-1.15)*r,at+Vector2(0.85,0)*r,at+Vector2(0,1.15)*r,at+Vector2(-0.85,0)*r]),ink)
			return
		2,3:
			var up := 1.0 if suit==2 else -1.0
			for side in [-1,1]:
				on.draw_circle(at+Vector2(0.47*side,-0.38*up)*r,r*0.54,ink,true,-1,true)
			on.draw_colored_polygon(PackedVector2Array([at+Vector2(-0.95,-0.12*up)*r,at+Vector2(0.95,-0.12*up)*r,at+Vector2(0,1.12*up)*r]),ink)
			if suit==2:
				return
	on.draw_colored_polygon(PackedVector2Array([at+Vector2(0,0.1)*r,at+Vector2(0.4,1.2)*r,at+Vector2(-0.4,1.2)*r]),ink)
