extends Node3D

## Who comes to live in Ballusbag, and Banner Row: what a land calmed by the hero gives back to the town, where it can be seen.
## A land that has come to LESS BOOKY sends someone in (HOME_AT): they stand about the town with a thing or two to say, another each
## time, and bring something from home the first time they are spoken to. One that comes to the top (FLAG_AT) has its banner
## flying on the road to the north gate, where a bare pole waits for it from the start. Levels are as they were earned: a land that
## slips takes nobody back. Everything about them is data/homecoming.json; their clothes are outfits `npc_home_<land>` in
## models/mod_manifest.json (tools/tailor_import.py TOWN). A new region wants a row in each, and a pole more in ROW.
##
## Made by scroll_slips.gd, on the desktop tier only (the phone tier has no memory for twelve more figures). `--home=all` shows all.
## In the save: `flags.home_<land>` once their gift is given.

const Booky := preload("res://scripts/overworld_booky.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Town := preload("res://scripts/overworld_cel_town.gd")
const HOME_AT := 2
const FLAG_AT := 3
const GO := 130.0  # metres from the town's middle at which the figures are let go, and at which they are made again
const BACK := 100.0
## Banner Row's poles: how far from the middle of the road, and how far north along it, near to far, a pair at each.
const ROW_X := 2.8
const ROW := [9.0, 4.5, 0.0, -10.0, -14.5, -19.0]
const HIGH := 5.2
const CLOTH := Vector2(1.0, 3.1)
const FAR := 130.0  # metres: farther off the row is not drawn
const RIG := {"base": "rogue", "own_head": true, "face": 0.6, "skin": 1, "fire": "none", "head": 0.82, "bulk": 1.0, "tall": 0.98, "hunch": 6.0, "arm": 1.05,
	"clash": 1.1, "parts": []}  # what the figure is before its clothes have come

const ARMED := ["meadow", "quarry", "edge"]  # hands with something in them: their outfit names it, in place of the one given here

var ow: Overworld
var ents := {}  # land: its entry in Overworld.halls, where the land's own people are not
var flags := {}  # land: its cloth, once it flies
var _all := false
var _said := {}  # land: how many times they have been spoken to
var _talking := ""
var _first := true


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	_all = Run.args_ask(["--home=all"])
	name = "Homecoming"
	figures()
	ow.add_child(self)
	var first := pole_at(0)
	var at := Vector3(first.x, Land.walk_height(first.x, first.y), first.y)
	_mesh(func(st: SurfaceTool) -> void:  # all of the row's bare poles in one
		for i in Booky.REGIONS.size():
			var p := pole_at(i)
			_pole(st, Vector3(p.x, Land.walk_height(p.x, p.y), p.y) - at, signf(p.x)), at)
	look()


## A row for each in the table of figures. It is kept read-only, so a copy takes its place.
static func figures() -> void:
	var rig: Dictionary = Content.file("rig")
	if rig.figures.has("npc_home_" + str(rows().keys()[0])):
		return
	rig = rig.duplicate()
	rig.figures = rig.figures.duplicate()
	for b: String in rows():
		var row := RIG.duplicate()
		if b in ARMED:
			row.parts = [["WalkStaff", "weapon"]]
		rig.figures["npc_home_" + b] = row
	Content._files["rig"] = rig


static func dress(b: String) -> Dictionary:
	return {"style": "duelist", "scale": 0.96, "body": Color(Content.dict("homecoming", "banners")[b].cloth), "accent": Color("#EFE7D2"),
		"over": {"plume": false, "half_cape": false}}


static func rows() -> Dictionary:
	return Content.dict("homecoming", "people")


static func pole_at(i: int) -> Vector2:
	return Vector2(ROW_X * (-1.0 if i % 2 == 0 else 1.0), ROW[i / 2])


## Who should be here by now, and whose banner should fly: asked once a second.
func look() -> void:
	var lv: Dictionary = Booky.levels(Booky.points(), false)
	var i := 0
	for b: String in Booky.REGIONS:
		var n: int = 3 if _all else int(lv[b])
		if n >= HOME_AT and not ents.has(b) and rows().has(b):
			_settle(b)
			if not _first:
				Run.captions.append("Somebody new at the gate: %s, from %s." % [rows()[b].name, Land.BIOMES[b].name])
		if n >= FLAG_AT and not flags.has(b):
			_fly(b, pole_at(i))
			if not _first:
				Run.captions.append("A banner goes up on the north road for %s." % Land.BIOMES[b].name)
		i += 1
	_first = false
	var off := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Land.VILLAGE)
	for b: String in ents:
		var e: Dictionary = ents[b]
		if off < BACK and (e.node as Node).get_child_count() == 0:
			_figure(b, e)
			break  # one a second: each is a figure to dress
		if off > GO:
			for c in (e.node as Node).get_children():
				c.queue_free()


# ---------------------------------------------------------------- the people

func _settle(b: String) -> void:
	var p: Dictionary = rows()[b]
	var id := "home_" + b
	var n := Node3D.new()
	n.position = Vector3(p.at[0], Land.walk_height(p.at[0], p.at[1]), p.at[1])
	add_child(n)
	ents[b] = {"id": id, "type": "npc", "pos": n.position, "label": p.name, "height": p.get("height", 2.4), "node": n}
	ow.halls.append(ents[b])
	ow._collect_ents()


func _figure(b: String, e: Dictionary) -> void:
	var p: Dictionary = rows()[b]
	var v := FighterVisual.add_foe(e.node, "npc_" + str(e.id), dress(b))
	v.rotation.y = atan2(float(p.at[0]) - float(p.face[0]), float(p.at[1]) - float(p.face[1]))


func _process(_delta: float) -> void:
	var who := str(ow.near.get("id", "")).trim_prefix("home_") if ow.hud.screen == "talk" else ""
	if who == _talking:
		return
	if ents.has(who):  # the quests know nobody of that name: what is on the page is theirs from the first frame
		var say: Array = rows()[who].say
		ow.hud._talk = {"name": rows()[who].name, "lines": say[int(_said.get(who, 0)) % say.size()], "choices": [], "i": 0}
	if ents.has(_talking):
		_said[_talking] = int(_said.get(_talking, 0)) + 1
		_give(_talking)
	_talking = who


func _give(b: String) -> void:
	if Run.data.flags.has("home_" + b):
		return
	Run.data.flags["home_" + b] = 1
	var gift: Dictionary = rows()[b].gift
	for m: String in gift:
		Run.add_mat(m, int(gift[m]))
		Run.captions.append("%s gives you something from home: %s x%d." % [rows()[b].name, Craft.MATS[m].name, int(gift[m])])
	Run.save()


# ---------------------------------------------------------------- Banner Row

func _mesh(make: Callable, at: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	make.call(st)
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Kit.baked_mat()
	mi.position = at
	mi.visibility_range_end = FAR
	add_child(mi)
	return mi


func _pole(st: SurfaceTool, at: Vector3, out: float) -> void:
	Town._box(st, at + Vector3(0, 0.2, 0), Vector3(0.5, 0.4, 0.5), Color("#69768F"))
	Town._box(st, at + Vector3(0, HIGH * 0.5, 0), Vector3(0.11, HIGH, 0.11), Color("#4A3226"))
	Town._box(st, at + Vector3(out * CLOTH.x * 0.5, HIGH - 0.25, 0), Vector3(CLOTH.x + 0.2, 0.07, 0.07), Color("#4A3226"))
	Town._box(st, at + Vector3(0, HIGH + 0.08, 0), Vector3(0.2, 0.16, 0.2), Color("#D9A441"))


## A tall cloth on the side away from the road, its land's sign in paper on both faces; it swings about its pole.
func _fly(b: String, p: Vector2) -> void:
	var row: Dictionary = Content.dict("homecoming", "banners")[b]
	var col := Color(row.cloth)
	var out := signf(p.x)
	var mid := Vector3(out * (CLOTH.x * 0.5 + 0.1), HIGH - 0.32 - CLOTH.y * 0.5, 0)
	var mi := _mesh(func(st: SurfaceTool) -> void:
		Town._box(st, mid, Vector3(CLOTH.x, CLOTH.y, 0.04), Town.INK)
		Town._box(st, mid, Vector3(CLOTH.x - 0.07, CLOTH.y - 0.07, 0.05), col)
		for y in [-0.5, 0.5]:
			Town._box(st, mid + Vector3(0, y * (CLOTH.y - 0.36), 0), Vector3(CLOTH.x - 0.07, 0.1, 0.06), Town.PAPER)
		for k in 3:
			Town._box(st, mid + Vector3(0, -0.55 - k * 0.24, 0), Vector3(0.5 - k * 0.13, 0.08, 0.06), Town.INK)
		for m: Array in row.sign:
			Town._box(st, mid + Vector3(m[0] * 0.84, m[1] * 0.84 + 0.55, 0), Vector3(m[2] * 0.84, m[3] * 0.84, 0.07), Town.PAPER, m[4]),
		Vector3(p.x, Land.walk_height(p.x, p.y), p.y))
	flags[b] = mi
	var t := mi.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	var way := 0.16 + 0.05 * fmod(absf(p.y) * 0.37, 1.0)
	t.tween_property(mi, "rotation:y", way, 1.7 + 0.1 * fmod(absf(p.y), 3.0))
	t.tween_property(mi, "rotation:y", -way * 0.6, 1.9)
