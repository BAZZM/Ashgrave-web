extends RefCounted
## What tells one of the regions' houses from the next of its kind (regions.gd, which puts them up): each land has its own roofs, and some houses have
## something of their own on the roof or by the wall. The things are strokes of hidden.json (tools/region_more/hidden.py, x_*).

const Parts := preload("res://land/hidden_parts.gd")
const Solids := preload("res://scripts/solids.gd")

## land: the colours of its tiles (light, dark), its thatch (light, dark) and its shingles. What a land does not give is as drawn.
const FROM := ["46527A", "3A4568", "B89C5C", "8E7750", "6E5B40"]
const ROOFS := {
	"forest": ["46527A", "3A4568", "8C8F58", "6E7749", "566245"],
	"marsh": ["46527A", "3A4568", "8F9660", "6C7748", "5B6343"],
	"quarry": ["6B5750", "564640", "B89C5C", "8E7750", "6B5750"],
	"dale": ["417064", "345A52", "B89C5C", "8E7750", "5E6848"],
	"strid": ["417064", "345A52", "A08C5C", "7C7048", "5C6A4E"],
	"moor": ["64506F", "50405C", "A89A86", "80766A", "64586A"],
	"edge": ["64506F", "50405C", "A89A86", "80766A", "64586A"],
	"cove": ["8A93A0", "727C8C", "B7AE92", "918A74", "7C817E"],
	"brim": ["96623E", "7A4E34", "C29A4E", "9A7440", "84603C"],
	"nab": ["8A443A", "70362F", "C6A65C", "9C7E46", "7A4C38"],
}
## Hearthvale and Greywood keep the houses they had: nothing near enough to be seen from there is
## changed, and the rows of OWN that stand there wait.
const KEPT := [Vector3(12, 62, 150), Vector3(-112, 40, 140)]
## a house, by where it stands: what it has, where in its own metres (y: over its floor's zero, or NAN for the ground), turned how far
const OWN := {
	"132,184": [["koi", -4.9, NAN, 3.6, 0]],
	"178,90": [["wash", -2.4, NAN, 5.0, 0], ["cat", 1.6, 6.55, -0.4, 20]],
	"28,164": [["legs", -1.6, 4.65, 1.75, 0], ["barrels", 4.9, NAN, 2.2, 70]],
	"280,-38": [["nest", -2.2, 6.5, -0.4, 200]],
	"350,266": [["legs", 1.7, 4.65, 1.75, 30], ["wash", -5.4, NAN, 1.0, 80]],
	"498,232": [["koi", 4.9, NAN, 3.8, 0], ["cat", -1.4, 6.55, -0.4, 160]],
	"-192,34": [["logs", 3.9, NAN, 0.4, 90]],
	"-172,-147": [["legs", -0.8, 3.35, 0.95, 0], ["logs", 3.9, NAN, 0.6, 90]],
	"154,33": [["barrels", -1.6, NAN, 3.6, 0]],
	"215,17": [["wash", 4.1, NAN, 0.6, 90]],
	"338,-198": [["cat", 1.2, 3.95, -0.2, 0], ["logs", 3.9, NAN, 0.2, 90]],
	"470,-82": [["nest", -1.7, 3.9, -0.2, 30], ["barrels", -1.9, NAN, 3.6, 0]],
	"-180,84": [["cat", 1.1, 6.0, -0.55, 20]],
	"-170,79": [["koi", -3.3, NAN, 3.3, 0]],
	"-128,184": [["legs", -0.9, 4.85, 0.6, 0]],
	"-30,160": [["nest", 1.2, 5.95, -0.55, 160], ["koi", -3.3, NAN, 3.3, 0]],
	"196,160": [["cat", -1.2, 4.3, 0, 0], ["barrels", 3.5, NAN, 2.7, 0]],
	"400,88": [["koi", 3.7, NAN, 3.2, 0]],
	"400,118": [["barrels", 3.5, NAN, 2.7, 20]],
	"528,258": [["legs", 1.0, 3.45, 1.15, 0], ["koi", -3.9, NAN, 2.6, 0]],
	"-189,46": [["pots", 0.4, NAN, 3.4, -10]],
	"-160,-150": [["pots", 0.4, NAN, 3.4, 10]],
	"349,-193": [["pots", 0.4, NAN, 3.4, 0]],
	"152,46": [["barrels", 4.6, NAN, 1.2, 90]],
	"202,14": [["pots", -2.4, NAN, 3.6, 0]],
	"348,-8": [["cat", 0.8, 5.35, 0, 0], ["wash", 3.6, NAN, 0.2, 90]],
}
## what of them stops a body: across, along, top
const STOPS := {"barrels": [1.9, 0.95, 1.55], "pots": [2.3, 0.5, 0.5], "logs": [2.2, 1.1, 1.1]}


static func kept(at: Vector2) -> bool:
	return KEPT.any(func(k: Vector3) -> bool: return at.distance_to(Vector2(k.x, k.y)) < k.z)


## The kind of mesh for piece `kind` at `at`: itself, or "<kind>@<land>", which is put in the table of drawn pieces the first time.
static func look(kind: String, at: Vector2, drawn: Dictionary) -> String:
	var land: String = Land.biome(at.x, at.y)
	if not ROOFS.has(land) or kept(at) or kind not in ["farm", "lodge", "stilts", "teahouse", "mill", "smelter", "beacon"]:
		return kind
	var key := "%s@%s" % [kind, land]
	if not drawn.has("reg_" + key):
		var d: Dictionary = drawn["reg_" + kind].duplicate(true)
		for run: Array in d.col:
			var i := FROM.find(Color(run[2]).to_html(false).to_upper())
			if i >= 0:
				run[2] = "#" + str(ROOFS[land][i])
		drawn["reg_" + key] = d
	return key


## Hangs what house `r` (a row of regions.json) has of its own on its node. Says what of it stops a body.
static func dress(r: Array, house: Node3D, at: Transform3D) -> Array:
	var out: Array = []
	if kept(Vector2(r[1], r[2])):
		return out
	for x: Array in OWN.get("%d,%d" % [r[1], r[2]], []):
		var p := Vector3(x[1], 0, x[3])
		if is_nan(x[2]):
			var g := at * p
			p.y = Land.height(g.x, g.z) - at.origin.y
		else:
			p.y = x[2]
		var m := Parts.put("x_" + str(x[0]), house, p, deg_to_rad(x[4]))
		m.visibility_range_end = 95.0
		if STOPS.has(x[0]):
			var s: Array = STOPS[x[0]]
			var g := at * p
			out.append(Solids.box(g.x, g.z, deg_to_rad(float(r[3]) + float(x[4])), s[0], s[1], -INF, g.y + s[2], 0.0))
	return out
