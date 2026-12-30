class_name FighterVisual
extends Node3D

# look.gd is not preloaded here: a preload of it in this class made the engine hold a second compiled copy of that
# script (one more object and 1.5 MB of malloc from the title on, in every look; docs/PERF_BUDGET.md "Build 22").
# proof() asks for it once with load(), which returns the copy every other script preloads.

## The weapon family whose stance, swings and killing blow the figure plays (items.json `families`; RigVisual only).
## Set for a fight (duel.gd); "" is the plain idle and swings, on the land and at work.
var moveset := "":
	set(v):
		moveset = v
		_moveset_set()


## The family whose windups and blows (`windup`, `strike`) the figure plays where nobody is in a duel: War, the raids and
## the shared war (war_fight.gd sets it as a swing begins). Only the swings: the idle, the walk and the cuts made at work
## stay as they are. A duel's foe leaves it "" and winds up the plain way, which is what players have learnt to read.
var swings := ""


func _moveset_set() -> void:
	pass


func play(_action: StringName, _dir: int = 0, _duration: float = 0.3) -> void:
	pass


func configure(_cfg: Dictionary) -> void:
	pass


func set_tell(_color: Color, _t: float) -> void:
	pass


func set_walk(_amount: float) -> void:
	pass


func set_pace(_mult: float) -> void:
	pass


func flash(_color: Color) -> void:
	pass


func get_clash_point() -> Vector3:
	return global_position + Vector3(0, 1.4 * scale.y, 0)


# ---------------------------------------------------------------- the rig switch (docs/CHAR_PROOF.md)
# Since Build 22 every figure is a RigVisual (a KayKit body under Ashgrave's own gear) when the look is Cinderlight, the
# default, at Full and at Safe quality alike. The primitive figures (PlaceholderVisual) are drawn in the classic look
# (`--look=classic`, `?look=classic`), in looks b and c, with `--rig=off` (`?rig=0`: Cinderlight on the old figures, for
# measuring one against the other), and in a pack built without the rig. Nothing here names the rig script in a preload,
# so the classic look never loads it.
static var _rig_flag := -1
static var _rig_script: GDScript
static var _proof := -1
static var _looks: GDScript


static func rig_flag() -> bool:
	if _rig_flag < 0:
		_rig_flag = 1
		if "--rig=off" in OS.get_cmdline_user_args():
			_rig_flag = 0
		elif OS.has_feature("web"):
			var v: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('rig') || ''", true)
			if v is String and v in ["0", "off", "false"]:
				_rig_flag = 0
	return _rig_flag == 1


## Whether figures are rigs: Cinderlight, the rig not switched off, and a pack that holds the rig and Ashgrave's gear.
static func proof() -> bool:
	if _proof < 0:
		_proof = 1 if rig_flag() and bool((load("res://scripts/look.gd") as GDScript).call(&"cinder")) and ResourceLoader.exists("res://scripts/rig_visual.gd") and ResourceLoader.exists("res://assets/rig/ashgrave.glb") and FileAccess.file_exists("res://data/rig.json") else 0
	return _proof == 1


static func rig_wanted() -> bool:
	return proof()


## The primitive figure of the classic look (placeholder_visual.gd), loaded by path: naming the class here would compile its
## 540 lines into every session at the title, though only ?look=classic draws it (10 Dec, phone tier).
static func new_placeholder() -> FighterVisual:
	return (load("res://scripts/placeholder_visual.gd") as GDScript).new()


static func is_placeholder(v: Variant) -> bool:
	return v is Node and is_instance_valid(v) and (v as Node).get_script() != null and ((v as Node).get_script() as Script).resource_path == "res://scripts/placeholder_visual.gd"


## A new hero visual for the world or the tower, carrying a shield: a RigVisual when rig_wanted(), else a PlaceholderVisual.
static func make_hero() -> FighterVisual:
	var v: FighterVisual
	if rig_wanted():
		v = _new_rig()
	else:
		v = new_placeholder()
	v.set("has_shield", true)
	return v


static func _new_rig() -> FighterVisual:
	if _rig_script == null:
		_rig_script = load("res://scripts/rig_visual.gd") as GDScript
	return _rig_script.new()


## Whether a figure is drawn as a rig: only when proof() holds and game/data/rig.json has a row under `key`.
## Keys: a land foe's id ("thrall"), a tower foe's kind and tier (tower_key()), a person of the vale ("npc_elder").
static func foe_is_rig(key: String) -> bool:
	if key == "" or not proof():
		return false
	if _looks == null:
		_looks = load("res://scripts/rig_looks.gd") as GDScript
	return bool(_looks.call(&"has_figure", key))


## The rig.json key of a tower foe: its kind ("guardian", "elite", "lesser") and the tier, 1 to 5.
static func tower_key(kind: String, tier: int) -> String:
	return "%s%d" % [kind if kind in ["elite", "lesser"] else "guardian", clampi(tier, 1, 5)]


## The rig.json key of the foe of an encounter (Run.encounter): a land foe's id, or tower_key().
static func encounter_key(enc: Dictionary) -> String:
	if enc.has("wild"):
		return String(enc.wild)
	return tower_key(String(enc.get("kind", "guardian")), int(Run.data.floor))


## A figure's visual, added to `parent` and configured with its look: a rig, or the primitive figure in the classic look
## (docs/CHAR_PROOF.md). `key` as foe_is_rig() takes it.
static func add_foe(parent: Node, key: String, look: Dictionary) -> FighterVisual:
	if foe_is_rig(key):
		var r := _new_rig()
		var c := look.duplicate()
		c["rig"] = key
		r.configure(c)  # before it is in the tree, so it builds once
		parent.add_child(r)
		return r
	# A quest foe with a body of its own (its row's `figure`; the east's pack): Neil the Seal, the Night Foreman.
	var v: FighterVisual = load("res://scripts/%s_figure.gd" % look.figure).new() if look.has("figure") else new_placeholder()
	parent.add_child(v)
	v.configure(look)
	return v


## Another player's figure: a rig dressed by what they have equipped, or the primitive figure in the classic look.
static func add_player(parent: Node) -> FighterVisual:
	var v: FighterVisual = _new_rig() if proof() else new_placeholder()
	v.set("has_shield", true)
	parent.add_child(v)
	return v


## In the stand-alone duel scene: put a rig where the scene's primitive fighter `old` stands (same parent, place and
## name) and free `old`. `cfg` is what configure() gets.
static func rig_in_place(old: FighterVisual, cfg: Dictionary) -> FighterVisual:
	var r := _new_rig()
	r.configure(cfg)
	var parent := old.get_parent()
	var idx := old.get_index()
	var name_ := old.name
	r.transform = old.transform
	parent.remove_child(old)
	old.free()
	r.name = name_
	parent.add_child(r)
	parent.move_child(r, idx)
	return r


## Add a hero visual to `parent` and configure it. A rig is configured first (before it is in the tree) so it builds once, in _ready.
static func add_hero(parent: Node, v: FighterVisual) -> void:
	if is_placeholder(v):
		parent.add_child(v)
		v.configure(hero_cfg())
	else:
		v.configure(hero_cfg())
		parent.add_child(v)


## What configure() gets for the hero: Items.hero_look plus the equipped ids (the rig maps gear by item; the primitive hero ignores `eq`).
static func hero_cfg() -> Dictionary:
	var c := Run.look()
	c["eq"] = Run.data.equipped.duplicate()
	c["lvl"] = Run.upgrade_level(String(Run.data.equipped.get("weapon", "")))
	c["edge"] = Run.edge(String(Run.data.equipped.get("weapon", "")))
	c["tartan"] = int((Run.data.get("harry", {}) as Dictionary).get("tartan", {}).get(String(Run.data.equipped.get("weapon", "")), 0)) == 1
	c["me"] = true
	return c


## Quality fell to Safe (the menu, or the terrain and the worlds following Run.quality_rev). The rig stays loaded at every
## level (the phone gets the new characters too), so this frees only what Safe does not draw or nobody wears: the grain,
## and cached gear no figure holds (RigVisual.shed). Does nothing before the first rig is made, and in the classic look.
static func release_rig() -> void:
	if _rig_script != null:
		_rig_script.call(&"shed")


## For the land and the tower alike: once the quality level has changed since `rev` (a Run.quality_rev), at Safe let the
## figures go of what Safe does not draw. Returns the revision now followed.
static func follow_quality(rev: int) -> int:
	if Run.quality_rev == rev:
		return rev
	if not Run.quality_allows("models"):
		release_rig()
	return Run.quality_rev


## The hero's gear changed (the bag, the smith, a recipe, a quest): dress it again, with a flash.
static func redress(v: FighterVisual) -> void:
	v.configure(hero_cfg())
	v.flash(Color(1.0, 0.85, 0.5))


## Put `weapon` into the figure's hand if it holds another (War: what the rules say a player fights with).
static func hold(v: FighterVisual, weapon: String) -> void:
	if v == null or not "_eq" in v or not Items.WEAPONS.has(weapon) or v.get("_eq").get("weapon", "") == weapon:
		return
	var eq: Dictionary = (v.get("_eq") as Dictionary).duplicate()
	eq.weapon = weapon
	var cfg := Items.hero_look(eq, {weapon: 0})
	cfg["eq"] = eq
	cfg["lvl"] = 0
	cfg["edge"] = 0
	cfg["me"] = v.get("_me")
	v.configure(cfg)


## Debug (tools/check.js `rig-cycle`): `--rigcycle=N` adds the scene-cycling counter to the scene that made its hero.
static func debug_cycle(scene: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rigcycle=") and ResourceLoader.exists("res://scripts/rig_cycle.gd"):
			var c: Node = (load("res://scripts/rig_cycle.gd") as GDScript).new()
			c.set("total", int(a.trim_prefix("--rigcycle=")))
			scene.add_child(c)
