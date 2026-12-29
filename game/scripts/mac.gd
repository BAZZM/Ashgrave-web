extends RefCounted
## Mac, the boss nobody beats (docs/MAC.md): he stands in the meadow by Ballusbag with his slate beside him. This stands him
## and keeps the slate; mac_fight.gd is his fight, mac_look.gd what he wears in each round, data/mac.json his numbers and
## words. All of it is in the east's pack (tools/build.py EAST_FILES). overworld_duels.gd makes one of these when the hero
## first comes near SPOT and ticks it once a second.
##
## His row goes in with foes.json `quest`, as Neil the Seal's does (neil.gd), and quest_foes.gd gives him the FIGHT prompt
## and runs the duel. Losing to him is any other loss: the hero wakes by the hearth and Mac is still there.
## `flags.mac_best`: how many rounds the hero has got through, 0 to 5.

const Mats := preload("res://scripts/mats.gd")
const ID := "mac"
const SPOT := Vector2(-57.0, 65.0)

var ow: Overworld
var _slate: Node3D
var _chalk: Label3D
var bot: RefCounted


func _init(world: Overworld) -> void:
	ow = world
	var row := Content.dict(ID, "foe").duplicate(true)
	row.at = [SPOT.x, SPOT.y]
	_put_in("quest", row)
	_put_in("roaming", row)  # Story.bark finds his lines there
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mac-bot="):
			bot = (load("res://scripts/mac_bot.gd") as GDScript).new(self, a.trim_prefix("--mac-bot="))


## Content's tables are read-only: his row goes in a copy that takes the table's place.
static func _put_in(table: String, row: Dictionary) -> void:
	var f := Content.file("foes").duplicate()
	var t := (f[table] as Dictionary).duplicate()
	t[ID] = row
	f[table] = t
	Content._files["foes"] = f


static func best() -> int:
	return clampi(int(Run.data.flags.get("mac_best", 0)), 0, 5)


## Once a second, no duel on.
func tick() -> void:
	if ow.has_meta("mac_rounds"):
		_after(int(ow.get_meta("mac_rounds")))
		ow.remove_meta("mac_rounds")
	var qf: RefCounted = ow.duels.qfoes
	for e: Dictionary in (qf.ents if qf != null else []):
		if e.quest == ID and is_instance_valid(e.node):
			if e.node.has_node(^"MacLook"):
				(load("res://scripts/mac_look.gd") as GDScript).call(&"stage", e.node, 0)
			if not is_instance_valid(_slate) and ow._chunks.has(e.ck):
				_put_slate(ow._chunks[e.ck].root, e.pos)
	if is_instance_valid(_slate):
		_write()
	if bot != null:
		bot.tick()


func _after(rounds: int) -> void:
	Run.captions.append(str(Content.file(ID)["all"]) if rounds >= 5 else str(Content.list(ID, "after").pick_random()))
	if rounds >= 5 and not Run.data.flags.get("mac_spares", false):  # his spare glasses, once: sold ones do not come again
		Run.data.flags["mac_spares"] = true
		Run.add_item("macs_spares")
		Run.captions.append(str(Content.file(ID).prize))
	if ow._bot != "":
		print("MAC after rounds=%d best=%d spares=%s" % [rounds, best(), Run.data.inventory.has("macs_spares")])


func _put_slate(root: Node3D, by: Vector3) -> void:
	_slate = Node3D.new()
	root.add_child(_slate)
	var p := by + Vector3(-2.2, 0.0, 0.9)
	p.y = Land.walk_height(p.x, p.z)
	_slate.global_position = p
	_slate.rotation.y = PI + 0.3  # to somebody coming from the town
	var wood := Mats.std({"albedo_color": Color("#8A6440"), "roughness": 0.9})
	var dark := Mats.std({"albedo_color": Color("#1B2230"), "roughness": 1.0})
	for q: Array in [[Vector3(1.3, 0.1, 0.09), Vector3(0, 1.68, 0), wood], [Vector3(1.3, 0.1, 0.09), Vector3(0, 0.62, 0), wood],
			[Vector3(0.1, 1.72, 0.09), Vector3(-0.62, 0.86, 0), wood], [Vector3(0.1, 1.72, 0.09), Vector3(0.62, 0.86, 0), wood],
			[Vector3(1.2, 1.02, 0.05), Vector3(0, 1.15, 0), dark]]:
		var b := BoxMesh.new()
		b.size = q[0]
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.position = q[1]
		mi.material_override = q[2]
		if Mats.cel():
			mi.material_overlay = Mats.shaded("celhull", {"width": 0.02, "far_k": 3.5}, "mac|ink")
		_slate.add_child(mi)
	_chalk = Label3D.new()
	_chalk.font = (load("res://scripts/brush.gd") as GDScript).call(&"font")
	_chalk.font_size = 48
	_chalk.pixel_size = 0.0031
	_chalk.modulate = Color("#EFE7D2")
	_chalk.outline_size = 0
	_chalk.position = Vector3(0, 1.15, 0.035)
	_slate.add_child(_chalk)


func _write() -> void:
	var lost := int(Run.data.get("tally", {}).get("fell", {}).get(ID, 0))
	var words := "MAC  %d\nYOU  0" % maxi(lost, 0)
	if lost > 0:
		words += "\nBEST: %s" % ("ALL 5. STILL LOST" if best() >= 5 else "%d OF 5" % best())
	else:
		words += "\nHAVE A GO"
	if _chalk.text != words:
		_chalk.text = words
