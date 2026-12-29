extends RefCounted
## What Nance Ord drew and wrote on the land's map (docs/NANCE.md): her doodles, each beside a survey post (survey.gd), the
## sea's creatures, the wind, the compass and the title's banner. The pictures are one sheet, art/map_doodles.webp (made by
## tools/draw_map.js), fetched from the site when the map is first opened and let go when it closes; until it is here, and
## on a build without it, the map is as it was.
##
## In the east's pack; world_hud_map.gd makes one with the map screen and calls `under` (cut to the picture), `over`
## (names) and `press`.

const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const Survey := preload("res://scripts/survey.gd")
const FILE := "map_doodles"
const CELLS := ["teeth", "light", "soup", "dragon", "house", "glass", "garlic", "three", "cow", "puddle", "wall", "shrooms", "fog", "pud", "edge",
	"serpent", "herring", "compass", "wind", "midnight", "cross", "lump"]

## By post: where the drawing stands, what her map says, the three things the hero may write (the first is the truth), and
## what she writes back to the truth and to anything else.
const NOTES := {
	"teeth": {"at": Vector2(52, 166), "says": "GIANT'S TEETH. He wants them back.",
		"write": ["Standing stones. Nobody's teeth.", "Milk teeth, by the size of them.", "Giant's dominoes. He is losing."],
		"back": ["Then what is he chewing with?", "Knew it. Leave him a coin."]},
	"light": {"at": Vector2(-172, -84), "says": "LIGHTHOUSE. Sea must be about somewhere.",
		"write": ["A fallen watchtower. No sea.", "Lighthouse. The sea moved out.", "Leaning tower. It leaned too far."],
		"back": ["I had already drawn the fish.", "It will be back. They always come back."]},
	"soup": {"at": Vector2(-168, 120), "says": "SOUP. Bring a spoon.",
		"write": ["A bog. Do not bring a spoon.", "Soup. Needs salt. Has a bell in it.", "A bath somebody left running."],
		"back": ["A lad came back with half a spoon. I did wonder.", "I shall put it down as a kitchen."]},
	"dragon": {"at": Vector2(176, -76), "says": "DRAGON. Asleep. Do not whistle.",
		"write": ["Rocks that look like a dragon.", "Dragon. Still asleep. I tiptoed.", "Two brutes in a heap, snoring."],
		"back": ["That is what a dragon would want you to write.", "Good. I have told everybody to use the other door."]},
	"house": {"at": Vector2(192, -160), "says": "THE KING'S HOUSE. Knock first.",
		"write": ["A ruin. No door left to knock on.", "I knocked. The door fell off. Sorry.", "Bungalow now. Upstairs came down."],
		"back": ["Is he in, though?", "He will want that paid for."]},
	"glass": {"at": Vector2(-88, -226), "says": "GREENHOUSES. Lovely tomatoes.",
		"write": ["Fields of burnt glass. No tomatoes.", "Greenhouses. Somebody threw stones.", "Ice rink. Good skating, bad landing."],
		"back": ["Not one tomato?", "I said that would happen. I said it to a tomato."]},
	"garlic": {"at": Vector2(40, -104), "says": "NICE TOWN. Free garlic.",
		"write": ["A nice town. The garlic is not free.", "Nice. The wall is to keep it in.", "Free garlic. Ask for Big Gaz."],
		"back": ["It was free when I was a girl. I was very quick.", "I have passed that on to a coach party."]},
	"three": {"at": Vector2(420, 62), "says": "THREE MEN, WAITING. Since Tuesday.",
		"write": ["Stone crosses. Not waiting for anyone.", "Still there. I took them a tea.", "Two and a half men now."],
		"back": ["Which Tuesday, then?", "You are kinder than the coach company."]},
	"cow": {"at": Vector2(434, 192), "says": "COW. Enormous. Will not moo.",
		"write": ["A rock. The calf is a rock as well.", "I milked it. I got gravel.", "Bull. Do not ask how I know."],
		"back": ["The farmer has been charging me for hay.", "I am not putting that on a map. I am, actually."]},
	"puddle": {"at": Vector2(276, -98), "says": "PUDDLE. Step over it.",
		"write": ["The Strid. Do NOT step over it.", "Puddle. Bottomless. It has my boot.", "Stepped over it. Twice. For fun."],
		"back": ["Oh dear. I had better write to some people.", "That is the spirit. Mind the sides."]},
	"wall": {"at": Vector2(418, -186), "says": "WALL. Next door must be very tall.",
		"write": ["A cliff. It belongs to itself.", "Boundary dispute. Both sides giants.", "Wall. Wants a coat of paint."],
		"back": ["Then who was that looking over it?", "Do not get involved. It is always about a hedge."]},
	"shrooms": {"at": Vector2(566, -46), "says": "MUSHROOMS. Probably fine to eat.",
		"write": ["Balanced rocks. Not food. I checked.", "Mushrooms. Crunchy. Lost a tooth.", "Hats. The giants are underneath."],
		"back": ["How did you check?", "They want longer in the pan."]},
	"fog": {"at": Vector2(446, 314), "says": "NOTHING HERE. Too foggy to be sure.",
		"write": ["A ruined farm, and a lot of weather.", "Something here. It said hello.", "Fog. Excellent fog. Ten out of ten."],
		"back": ["So not nothing, then. I shall sleep badly.", "Did you say hello back? You have to say it back."]},
	"pud": {"at": Vector2(540, 320), "says": "THREE PUDDINGS. Bring cream.",
		"write": ["Three hills. Uphill on every side.", "Puddings. Climbed one. No custard.", "One hill, seen three times."],
		"back": ["I have been hungry for this for eleven years.", "There is a pub at the bottom. Try there."]},
	"edge": {"at": Vector2(672, 128), "says": "EDGE OF THE PAPER. Nowt past here.",
		"write": ["The sea. There is a ship on it.", "More paper, but wet.", "Nowt. It says so on the sign."],
		"back": ["I shall need a bigger table.", "That explains the drips."]},
}
## Drawings with no post: [cell, where, metres across].
const REST := [["serpent", Vector2(676, -70), 62.0], ["herring", Vector2(676, 34), 40.0], ["wind", Vector2(300, -238), 50.0], ["compass", Vector2(-166, 266), 96.0]]
const BANNER := Rect2(-112, 208, 330, 110)
const SHIP_SIZE := Vector2(98, 134)

var map: RefCounted  # world_hud_map.gd
var h: WorldHud
var sheet: Texture2D
var pick := ""  # the drawing whose slip is up
var _asked := false
var _neil: Variant = null


func _init(owner_map: RefCounted) -> void:
	map = owner_map
	h = map.h


## The map was closed: the sheet goes, the bytes with it (the browser keeps the file).
func closed() -> void:
	sheet = null
	pick = ""
	_asked = false
	_neil = null


func _want() -> void:
	if _asked:
		return
	_asked = true
	if not OS.has_feature("web"):
		var path := "res://art/%s.webp" % FILE
		if FileAccess.file_exists(path):
			_take(FileAccess.get_file_as_bytes(path))
		return
	var http := HTTPRequest.new()
	h.add_child(http)
	http.request_completed.connect(func(res: int, code: int, _heads: PackedStringArray, body: PackedByteArray) -> void:
		if res == HTTPRequest.RESULT_SUCCESS and code == 200 and _asked:
			_take(body)
		http.queue_free())
	if http.request(str(JavaScriptBridge.eval("new URL('art/%s.webp', document.baseURI).href" % FILE, true))) != OK:
		http.queue_free()


func _take(bytes: PackedByteArray) -> void:
	var img := Image.new()
	if img.load_webp_from_buffer(bytes) != OK:
		return
	if Look.lean():
		img.resize(500, 500, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	sheet = ImageTexture.create_from_image(img)


## How wide a post's drawing is, in pixels: it grows with the map, but less.
func _size() -> float:
	var k: float = map._k()
	return clampf(44.0 * k, 34.0, 60.0 + 14.0 * k)


func _cell(id: String) -> Rect2:
	var i := CELLS.find(id)
	var s := sheet.get_width() / 5.0
	return Rect2(Vector2(i % 5, i / 5) * s, Vector2(s, s))


# ---------------------------------------------------------------- drawing

## The drawings, on the canvas that is cut to the picture's frame; `at` turns a place of the land into a point of it.
func under(on: CanvasItem, at: Callable) -> void:
	_want()
	if sheet == null:
		return
	var k: float = map._k()
	on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ship: Vector2 = SHIP_SIZE * k
	on.draw_texture_rect_region(sheet, Rect2(at.call(Land.SHIP) - ship * 0.5, ship), _cell("midnight"))
	for q: Array in REST:
		var s: float = q[2] * k
		on.draw_texture_rect_region(sheet, Rect2(at.call(q[1]) - Vector2(s, s) * 0.5, Vector2(s, s)), _cell(q[0]))
	var cell := sheet.get_width() / 5.0
	on.draw_texture_rect_region(sheet, Rect2(at.call(BANNER.position), BANNER.size * k), Rect2(cell * 2.0, cell * 4.0, cell * 3.0, cell))
	var wide := _size()
	for id: String in NOTES:
		var n := Survey.answer_of(id)
		var r := Rect2(at.call(NOTES[id].at) - Vector2(wide, wide) * 0.5, Vector2(wide, wide))
		if id == pick:
			on.draw_circle(r.get_center(), wide * 0.56, Color(InkUi.PAPER, 0.7))
		on.draw_texture_rect_region(sheet, r, _cell(id), Color(1, 1, 1, 0.42 if n == 0 else 1.0))
		if n == 0:
			on.draw_texture_rect_region(sheet, r.grow(-wide * 0.12), _cell("cross"), Color(1, 1, 1, 0.85))
	var lump := _lump()
	if lump != Vector2.INF:
		on.draw_texture_rect_region(sheet, Rect2(at.call(lump) - Vector2(wide, wide) * 0.45, Vector2(wide, wide) * 0.9), _cell("lump"))


## Neil the Seal, for a hero who has met him: roughly where he is lying now (neil.gd), never the very spot.
func _lump() -> Vector2:
	if _neil == null:
		_neil = Vector2.INF
		if Run.data.quests.has("neil_lump") and ResourceLoader.exists("res://scripts/neil.gd"):
			var neil: GDScript = load("res://scripts/neil.gd")
			var slot := int(Time.get_unix_time_from_system() / neil.SLOT)
			if str(Run.data.flags.get("neil_slot", "")) != str(slot):
				_neil = neil.spot(slot) + Vector2.from_angle(float(slot % 7)) * 26.0
	return _neil


## Her words, on the HUD over the picture. `word` is the map's own way of writing a name: (text, point, size, colour).
func over(word: Callable) -> void:
	if sheet == null:
		return
	var k: float = map._k()
	var mid: Vector2 = map._map_point(BANNER.get_center().x - 10.0, BANNER.get_center().y)
	var px := clampf(12.5 * k, 11.0, 26.0)
	word.call("THE LAND, by NANCE ORD", mid + Vector2(0, -15.0 * k), int(px * 1.25), InkUi.INK)
	word.call("from memory, in the snug", mid + Vector2(0, 3.0 * k), int(px), Color(InkUi.INK, 0.8))
	word.call(_credit(), mid + Vector2(0, 21.0 * k), int(px), InkUi.RED.darkened(0.15))
	if map._zoom >= 2.0:
		var low := _size() * 0.5 + 11.0
		for id: String in NOTES:
			var at: Vector2 = map._map_point(NOTES[id].at.x, NOTES[id].at.y)
			var n := Survey.answer_of(id)
			word.call(NOTES[id].says.get_slice(".", 0) if n < 0 else NOTES[id].write[n], at + Vector2(0, low), 14, InkUi.NAVY if n < 0 else InkUi.RED.darkened(0.15))
		var lump := _lump()
		if lump != Vector2.INF:
			word.call("A lump, reportedly", map._map_point(lump.x, lump.y) + Vector2(0, low), 14, InkUi.NAVY)
	if pick != "":
		_slip()


## The banner's last line: how the hero has done by her.
func _credit() -> String:
	var n := Survey.count()
	if n == 0:
		return "Corrections welcome: see the posts"
	var all := Survey.POSTS.size()
	if n < all:
		return "Corrected by a passing ninja: %d of %d" % [n, all]
	var honest := 0
	for id: String in NOTES:
		honest += 1 if Survey.answer_of(id) == 0 else 0
	return "Put right, every inch, by the heir" if honest >= 11 else "Made a great deal worse by the heir" if honest <= 4 else "Argued over, at length, with the heir"


func _slip() -> void:
	var a: Rect2 = map._area()
	var n := Survey.answer_of(pick)
	var r := Rect2(a.get_center().x - 250.0, a.end.y - 104.0, 500.0, 92.0)
	InkUi.slip(h, r)
	h._text("\"%s\"" % NOTES[pick].says, r.get_center() + Vector2(0, -8), 19, Color.WHITE, true, r.size.x - 40.0)
	h._text("There is a white post there. Go and see." if n < 0 else "You wrote: %s" % NOTES[pick].write[n], r.get_center() + Vector2(0, 22), 16, Color(1, 1, 1, 0.75), true, r.size.x - 40.0)


## A tap on the picture: on a drawing it puts her note up, and flags the post when it is still to answer.
func press(pos: Vector2) -> bool:
	if sheet == null:
		return false
	var had := pick
	pick = ""
	for id: String in NOTES:
		if pos.distance_to(map._map_point(NOTES[id].at.x, NOTES[id].at.y)) < _size() * 0.42:
			pick = id if id != had else ""
			return true
	return had != ""
