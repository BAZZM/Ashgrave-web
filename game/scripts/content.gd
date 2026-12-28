class_name Content
extends RefCounted
## The game's content, read from the JSON files in res://data/ (items, crafting, skills, foes, quests).
## Each file is read once, on first use, and kept; what it returns is read-only, as the constant tables it
## replaced were. The scripts that own a table still hand it out under the old name (Items.WEAPONS,
## Craft.RECIPES, Land.FOES, Quests.QUESTS), so callers did not change.
##
## The files are plain JSON, with three conventions for what JSON cannot say:
##   numbers   A whole number is an int (3), any other a float (0.36). A key whose numbers are floats even
##             when whole (damage 1.0) is named in the file's top-level "$float" list; lists under such a
##             key are floats too.
##   colours   {"$color": [r, g, b]} or [r, g, b, a] with parts from 0 to 1, or {"$color": "#RRGGBB"}.
##   points    {"$vec2": [x, y]}.
## docs/CONTENT_DATA.md lists the files and their fields.

const DIR := "res://data/"

static var _files := {}


## The whole of data/NAME.json.
static func file(name: String) -> Dictionary:
	if not _files.has(name):
		_files[name] = _read(name)
	return _files[name]


static func dict(name: String, key: String) -> Dictionary:
	var v: Variant = file(name).get(key)
	if v is Dictionary:
		return v
	push_error("Content: %s.json has no table \"%s\"" % [name, key])
	return {}


static func list(name: String, key: String) -> Array:
	var v: Variant = file(name).get(key)
	if v is Array:
		return v
	push_error("Content: %s.json has no list \"%s\"" % [name, key])
	return []


static func whole(name: String, key: String) -> int:
	var v: Variant = file(name).get(key)
	if v is int or v is float:
		return int(v)
	push_error("Content: %s.json has no number \"%s\"" % [name, key])
	return 0


static func number(name: String, key: String) -> float:
	var v: Variant = file(name).get(key)
	if v is int or v is float:
		return float(v)
	push_error("Content: %s.json has no number \"%s\"" % [name, key])
	return 0.0


static func _read(name: String) -> Dictionary:
	var path := DIR + name + ".json"
	var json := JSON.new()
	if not FileAccess.file_exists(path) or json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		push_error("Content: cannot read %s (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	var raw: Dictionary = json.data
	var floats := {}
	for k in raw.get("$float", []):
		floats[k] = true
	raw.erase("$float")
	var t: Dictionary = _typed(raw, floats, false)
	_alikes = {}
	return t


## JSON as the engine parses it (every number a float) to the game's types, read-only all the way down.
static func _typed(v: Variant, floats: Dictionary, as_float: bool) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return v if as_float or v != floorf(v) else int(v)
		TYPE_ARRAY:
			var a: Array = []
			for x in v:
				a.append(_typed(x, floats, as_float))
			a.make_read_only()
			return _alike(a, a)
		TYPE_DICTIONARY:
			if v.size() == 1 and v.has("$color"):
				var c: Variant = v["$color"]
				if c is String:
					return Color.html(c)
				return Color(c[0], c[1], c[2], c[3] if c.size() > 3 else 1.0)
			if v.size() == 1 and v.has("$vec2"):
				return Vector2(v["$vec2"][0], v["$vec2"][1])
			var d := {}
			for k in v:
				d[_one(k)] = _typed(v[k], floats, floats.has(k))
			d.make_read_only()
			return _alike(d, d.values())
		TYPE_STRING:
			return _one(v) if (v as String).length() <= SHARE else v
	return v


## The one kept copy of a small table or list in a file: a colour, a drop's odds, a pose. All are read-only, so alike ones can
## be the same one. Only those that hold no other table are looked up (docs/PERF_BUDGET.md, "Shared words in the data").
static var _alikes := {}
static func _alike(v: Variant, held: Array) -> Variant:
	if held.size() > 12:
		return v
	for x in held:
		if x is Array or x is Dictionary:
			return v
	var k := var_to_bytes(v)
	if not _alikes.has(k):
		_alikes[k] = v
	return _alikes[k]


## The one kept copy of a short text. The parser gives every "do", "say" and "level" in a file a buffer of its own, at
## four bytes a letter; tables that share them hold a third less memory (docs/PERF_BUDGET.md, "Shared words in the data").
const SHARE := 24
static var _words := {}
static func _one(w: Variant) -> Variant:
	if not (w is String):
		return w
	var had: Variant = _words.get(w)
	if had != null:
		return had
	_words[w] = w
	return w
