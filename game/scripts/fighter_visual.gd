class_name FighterVisual
extends Node3D

const Looks := preload("res://scripts/look.gd")  # (PlaceholderVisual has its own `Look`) the proof needs Cinderlight (--look=a); off without the argument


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


# ---------------------------------------------------------------- the rig switch (docs/RIG_R2.md)
# The hero is a RigVisual (KayKit) only when ALL hold: the flag is given (`--rig` as a user arg, or `?rig=1` in the page URL),
# the quality level allows models (not Safe), and the rig is in the pack. Otherwise it is the PlaceholderVisual, exactly as
# before. The quality gate comes first: Safe never loads the rig script or any rig asset. Nothing here names the rig script
# in a preload, so without the flag it is never loaded.
static var _rig_flag := -1
static var _rig_script: GDScript
static var _proof := -1
static var _looks: GDScript


static func rig_flag() -> bool:
	if _rig_flag < 0:
		_rig_flag = 0
		if "--rig" in OS.get_cmdline_user_args():
			_rig_flag = 1
		elif OS.has_feature("web"):
			var v: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('rig') || ''", true)
			if v is String and v in ["1", "true", "on"]:
				_rig_flag = 1
	return _rig_flag == 1


## The Stage 3 proof (docs/CHAR_PROOF.md, docs/FIDELITY.md section 3): the rig flag together with Cinderlight (`--look=a` or
## `?look=a`), in a pack that holds the rig and Ashgrave's own gear. Then the heir is the rig in duels too and at Safe
## quality (the owner's decision of 3 Dec: the phone gets the new characters if they fit its budget), the Field Thrall is
## a rig, and both wear Cinderlight. Without both flags nothing here changes anything.
static func proof() -> bool:
	if _proof < 0:
		_proof = 1 if rig_flag() and Looks.cinder() and ResourceLoader.exists("res://scripts/rig_visual.gd") and ResourceLoader.exists("res://assets/rig/ashgrave.glb") and FileAccess.file_exists("res://data/rig.json") else 0
	return _proof == 1


static func rig_wanted() -> bool:
	if not rig_flag():
		return false
	if proof():
		return true
	if not Run.quality_allows("models"):
		return false
	return ResourceLoader.exists("res://scripts/rig_visual.gd") and ResourceLoader.exists("res://assets/rig/knight.glb")


## A new hero visual for the world or the tower, carrying a shield: a RigVisual when rig_wanted(), else a PlaceholderVisual.
static func make_hero() -> FighterVisual:
	var v: FighterVisual
	if rig_wanted():
		v = _new_rig()
	else:
		if not Run.quality_allows("models"):
			release_rig()
		v = PlaceholderVisual.new()
	v.set("has_shield", true)
	return v


static func _new_rig() -> FighterVisual:
	if _rig_script == null:
		_rig_script = load("res://scripts/rig_visual.gd") as GDScript
	return _rig_script.new()


## Whether a figure is drawn as a rig: only with both flags, and only when game/data/rig.json has a row under `key`.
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


## A figure's visual, added to `parent` and configured with its look: the primitive figure, or with both flags a rig
## (docs/CHAR_PROOF.md). `key` as foe_is_rig() takes it.
static func add_foe(parent: Node, key: String, look: Dictionary) -> FighterVisual:
	if foe_is_rig(key):
		var r := _new_rig()
		var c := look.duplicate()
		c["rig"] = key
		r.configure(c)  # before it is in the tree, so it builds once
		parent.add_child(r)
		return r
	var v := PlaceholderVisual.new()
	parent.add_child(v)
	v.configure(look)
	return v


## Another player's figure: with both flags a rig dressed by what they have equipped, else the primitive figure.
static func add_player(parent: Node) -> FighterVisual:
	var v: FighterVisual = _new_rig() if proof() else PlaceholderVisual.new()
	v.set("has_shield", true)
	parent.add_child(v)
	return v


## The proof, in the stand-alone duel scene: put a rig where the scene's primitive fighter `old` stands (same parent, place and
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
	if v is PlaceholderVisual:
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
	return c


## Free the rig's static caches (clips, meshes, gear, atlas, shader) and the script itself, once no rig is alive: called when
## quality drops to Safe, where TexKit.clear() is. A no-op when the rig was never loaded.
static func release_rig() -> void:
	if _rig_script != null and not proof():  # the proof keeps the rig at Safe
		_rig_script.call(&"release")
		_rig_script = null


## Debug (tools/check.js `rig-cycle`): `--rigcycle=N` adds the scene-cycling counter to the scene that made its hero.
static func debug_cycle(scene: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rigcycle=") and ResourceLoader.exists("res://scripts/rig_cycle.gd"):
			var c: Node = (load("res://scripts/rig_cycle.gd") as GDScript).new()
			c.set("total", int(a.trim_prefix("--rigcycle=")))
			scene.add_child(c)
