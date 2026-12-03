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
## The land foes the Stage 3 proof has a rigged figure for (docs/CHAR_PROOF.md). The roll-out (R4) makes this every foe, by data.
const PROOF_FOES := ["thrall"]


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
		_proof = 1 if rig_flag() and Looks.cinder() and ResourceLoader.exists("res://scripts/rig_visual.gd") and ResourceLoader.exists("res://assets/rig/ashgrave.glb") else 0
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


## Whether a land foe is drawn as a rig (only in the proof, and only the foes it has a figure for).
static func foe_is_rig(wild: String) -> bool:
	return wild in PROOF_FOES and proof()


## A land foe's visual, added to `parent` and configured with its look: the primitive figure, or in the proof a rig.
static func add_foe(parent: Node, wild: String, look: Dictionary) -> FighterVisual:
	if foe_is_rig(wild):
		var r := _new_rig()
		var c := look.duplicate()
		c["rig"] = wild
		r.configure(c)  # before it is in the tree, so it builds once
		parent.add_child(r)
		return r
	var v := PlaceholderVisual.new()
	parent.add_child(v)
	v.configure(look)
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
