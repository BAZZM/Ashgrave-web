extends RefCounted
## BONSAI BADMEN 44's brush face for titles, cards and cutscene words: `const Brush := preload("res://scripts/brush.gd")`,
## then `Brush.font()`. The face is "Badmen Brush", a Latin subset of Shojumaru (Astigmatic, SIL Open Font License 1.1;
## renamed because Shojumaru is a Reserved Font Name; licence in game/fonts/badmen_brush_OFL.txt, docs/ASSETS.md).
## No editor import exists here, so the .ttf ships as a plain file and is read at run time into a FontFile. It holds
## ASCII and a few typographic marks (dashes, curly quotes, the ellipsis): anything else falls back to the engine's face.
## Draw it large (a dynamic font rasterizes each size it is drawn at into its own glyph textures): titles, not body text.

const PATH := "res://fonts/badmen_brush.ttf"

static var _font: Font


## The brush face; never null (the HUD's Cinzel, then the engine's face, when the file is missing or cannot be read).
static func font() -> Font:
	if _font != null:
		return _font
	if FileAccess.file_exists(PATH):
		var bytes := FileAccess.get_file_as_bytes(PATH)
		if not bytes.is_empty():
			var f := FontFile.new()
			f.data = bytes
			f.fallbacks = [ThemeDB.fallback_font]
			_font = f
	if _font == null:
		push_warning("Brush: %s missing; using the HUD's face" % PATH)
		_font = load("res://fonts/cinzel-700.woff2") if ResourceLoader.exists("res://fonts/cinzel-700.woff2") else ThemeDB.fallback_font
	return _font


## Let the face (and every glyph texture it rasterized) go; the next font() reads the file again.
static func release() -> void:
	_font = null
