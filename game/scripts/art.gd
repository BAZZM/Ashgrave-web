extends RefCounted
## 2D art made outside the engine (Midjourney picks, prepared by tools/art_prep.py), read at run time.
## The files are plain WebP in res://art/ (game/art/), packed by tools/build.py as they are: no import step, so
## no Godot editor is needed. Art.tex() reads one with FileAccess and decodes it into an ImageTexture.
## A missing file gives null, and every caller then draws what it drew before the art existed: art is optional.
## Which icon and which rarity frame an item shows is data: game/data/art.json (docs/CONTENT_DATA.md).
## Textures are kept until released: a screen that showed icons calls Art.release("icon_") when it closes.
## docs/ASSET_PIPELINE.md, "2D art from Midjourney".
## No class_name (as mats.gd): `const Art := preload("res://scripts/art.gd")`.

const DIR := "res://art/"
## The size icons and frames are kept at in memory (the files are 256 px; the HUD draws them at 64-80 px).
const ICON_PX := 96

static var _cache := {}


## The picture `id` (file res://art/<id>.webp), at most `px` pixels on its longer side if px > 0; null if there is none.
static func tex(id: String, px := 0) -> Texture2D:
	var key := id if px <= 0 else "%s@%d" % [id, px]
	if _cache.has(key):
		return _cache[key]
	var t := _load(id, px)
	_cache[key] = t  # a miss is kept too, so a missing file is looked for once, not every frame
	return t


static func _load(id: String, px: int) -> Texture2D:
	var path := DIR + id + ".webp"
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("Art: cannot decode %s" % path)
		return null
	var big := maxi(img.get_width(), img.get_height())
	if px > 0 and big > px:
		var k := float(px) / big
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	if img.detect_alpha() != Image.ALPHA_NONE:
		img.fix_alpha_edges()
	return ImageTexture.create_from_image(img)


## Forget the cached textures whose id starts with `prefix` (all with ""). Their memory goes when the last user
## lets go; anything asked for again is read again.
static func release(prefix := "") -> void:
	for key in _cache.keys():
		if (key as String).begins_with(prefix):
			_cache.erase(key)


static func cached() -> int:
	var n := 0
	for key in _cache:
		if _cache[key] != null:
			n += 1
	return n


## An item's icon (an item id, a material id, or "flask"; a generated weapon shows the one it is like), or null: no row in art.json, or no file yet.
static func icon(item_id: String) -> Texture2D:
	var row: Variant = Content.dict("art", "icons").get(Items.stand_in(item_id))
	if row == null:
		return null
	return tex(row.icon, ICON_PX)


## The rarity frame drawn behind an item's icon, or null.
static func frame(item_id: String) -> Texture2D:
	var row: Variant = Content.dict("art", "icons").get(Items.stand_in(item_id))
	if row == null:
		return null
	return tex("frame_" + str(row.rarity), ICON_PX)


## Draw an item's frame and icon into `r` on `ci` and return true, or draw nothing and return false when the item has
## no icon (the caller then keeps its own look).
static func draw_item(ci: CanvasItem, item_id: String, r: Rect2, alpha := 1.0) -> bool:
	var t := icon(item_id)
	if t == null:
		return false
	var f := frame(item_id)
	var mod := Color(1, 1, 1, alpha)
	if f != null:
		ci.draw_texture_rect(f, r, false, mod)
	ci.draw_texture_rect(t, r, false, mod)
	return true
