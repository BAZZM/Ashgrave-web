extends RefCounted
## Quality levels: what each level turns off or lowers. Pure data and appliers: it does not read the
## save (Run does: Run.quality_level(), Run.quality_allows("textures")), so there is no load cycle.
##
## To add a level, add a row to LEVELS. To add a switch, name it in every row (later lanes: "textures",
## "models" already exist; gate loading on Run.quality_allows(name) so a gated resource is never loaded,
## not loaded and hidden). A name missing from a row is allowed in full and refused everywhere else, so a typo
## in a gate fails closed. Gated features are decided when a scene loads and are never loaded or unloaded
## mid-scene; a lane that wants to react to a change reads Run.quality_rev (it counts level changes).

const LEVELS := {
	"full": {
		"label": "Full", "textures": true, "models": true, "shadows": true,
		"scale_k": 1.0, "radiance": Sky.RADIANCE_SIZE_256, "atlas": 1024, "dpr_cap": 2.0, "load_r": 2, "clutter_m": 0.0,
	},
	"safe": {
		"label": "Safe", "textures": false, "models": false, "shadows": false,
		"scale_k": 1.0, "radiance": Sky.RADIANCE_SIZE_256, "atlas": 0, "dpr_cap": 1.5, "load_r": 2, "clutter_m": 56.0,
	},
}
const DEFAULT := "full"
## High, the desktop build's own Full (Windows, Linux; docs/DESKTOP.md): what the "full" row becomes when the game is not
## running in a browser. It is not a level: the QUALITY screen, the save and the web build know only LEVELS, and every
## reader goes through value() and allows(), which lay this over the row. `--high=0` as a game argument turns it off (the
## plain Full row, for comparing and for a weak graphics chip). msaa: Viewport.MSAA_*; atlas: the sun's shadow map, in pixels;
## shadow_soft: RenderingServer.SHADOW_QUALITY_*; shadow_far: how far from the camera the land's sun casts shadows, in
## metres (overworld_sky.gd asks for 32); load_r: chunks of land built around the hero, each way (3 is 7 x 7 = 280 m across).
const DESK_FULL := {
	"msaa": Viewport.MSAA_4X, "atlas": 4096, "shadow_soft": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "shadow_far": 56.0, "load_r": 3,
}
static var _high := -1
## The desktop settings screen's own choices (desk.gd): "msaa" and "load_r", which win over the row and over DESK_FULL.
## Always empty on the web.
static var desk_set := {}
## SMOOTH, for a slower computer: the web's Full with the land drawn at SMOOTH_K of its usual rows (about half the pixels),
## under a HUD as sharp as ever. Not a level: every reader still sees "full". Run.quality_apply sets it from the save.
const SMOOTH_K := 0.7
static var smooth := false
static var _atlas := -1
static var _soft := -1
## The desktop add-on (desk.pck, tools/build.py): the grain textures, game/desk/ and what else only the desktop tier draws
## (DESK_FILES there). index.html fetches it on the Full tier; -1 not tried yet, 0 absent, 1 mounted.
static var _addon := -1
static var _land := -1


## Mounts the desktop add-on once, if the page handed it over. Ask before loading anything it holds (TexKit.tex,
## RigVisual's grain); false means draw without it. Outside the web build everything is in the one pack.
static func addon() -> bool:
	if _addon < 0:
		_addon = _mount("desk.pck", "res://scripts/ground_ink.gd")
	return _addon == 1


## The map's drawn pieces (res://land/, tools/land_parts.py), mounted the same way: the page fetches them on the Full
## tier only. False: the land is drawn plain (Kit.dressed()).
static func land() -> bool:
	if _land < 0:
		_land = _mount("land.pck", "res://land/land_parts.bin")
	return _land == 1


## `holds` is a file of the pack's: a native run on the web's core pack alone (the shared war's server and test players) is
## without it too.
static func _mount(pack: String, holds: String) -> int:
	if not OS.has_feature("web"):
		return 1 if FileAccess.file_exists(holds) else 0
	for f in [pack, "/" + pack]:
		if FileAccess.file_exists(f) and ProjectSettings.load_resource_pack(f, false):
			return 1
	return 0


## A desktop-only asset under res://desk/ (game/desk/, packed into the add-on by tools/build.py), or null on the phone
## tier, when the add-on did not arrive, or when the file is missing. `level` is the level in force (Run.quality_level()).
## The caller draws its phone version on null. Never preload a res://desk/ path: the core pack does not hold it.
static func desk(path: String, level: String) -> Resource:
	if not path.begins_with("res://desk/") or not allows(level, "textures") or not addon() or not ResourceLoader.exists(path):
		return null
	return load(path)


static func valid(level: String) -> bool:
	return LEVELS.has(level)


## True when DESK_FULL is in force for this level: the desktop build, Full, and no `--high=0`.
static func high(level: String) -> bool:
	if _high < 0:
		_high = 0 if OS.has_feature("web") or "--high=0" in OS.get_cmdline_user_args() else 1
	return _high == 1 and level == DEFAULT


## The desktop settings screen's High or Full (desk.gd). `--high=0` still wins; nothing on the web.
static func set_high(on: bool) -> void:
	if not OS.has_feature("web") and not "--high=0" in OS.get_cmdline_user_args():
		_high = 1 if on else 0


static func allows(level: String, feature: String) -> bool:
	return bool(value(level, feature, level == DEFAULT))


static func value(level: String, key: String, fallback: Variant) -> Variant:
	if desk_set.has(key):
		return desk_set[key]
	if high(level) and DESK_FULL.has(key):
		return DESK_FULL[key]
	var row: Dictionary = LEVELS.get(level, LEVELS["safe"])
	return row.get(key, fallback)


## Shadows on a light follow the level, and come back when the level does: the light's own wish is
## remembered the first time it is seen.
static func tune_light(l: Light3D, level: String) -> void:
	if not l.has_meta("q_shadow"):
		l.set_meta("q_shadow", l.shadow_enabled)
	var want := bool(l.get_meta("q_shadow")) and allows(level, "shadows")
	if l.shadow_enabled != want:
		l.shadow_enabled = want
	# A sun that names its own reach (meta "q_far", metres: the land's, overworld_sky.gd) reaches farther where the level says so.
	if l is DirectionalLight3D and l.has_meta("q_far"):
		var far := maxf(float(l.get_meta("q_far")), float(value(level, "shadow_far", 0.0)))
		if not is_equal_approx((l as DirectionalLight3D).directional_shadow_max_distance, far):
			(l as DirectionalLight3D).directional_shadow_max_distance = far


static func tune_sky(sky: Sky, level: String) -> void:
	# Only when it changes: the setter re-bakes the sky's radiance map.
	if sky != null and sky.radiance_size != value(level, "radiance", Sky.RADIANCE_SIZE_256):
		sky.radiance_size = value(level, "radiance", Sky.RADIANCE_SIZE_256)


## Settings that live on the viewport and the engine, then every light and sky already in the tree. Safe to call again
## whenever the level changes. The web sets its 3D scale from the screen and never uses MSAA; the desktop build draws at
## full scale with the project's MSAA (2x), or the level's ("msaa", DESK_FULL), and sets the shadow filter.
static func apply(vp: Viewport, level: String) -> void:
	if OS.has_feature("web"):
		# The shorter side: a load in portrait (before the phone is turned) must not pick a lower scale.
		var sz := DisplayServer.window_get_size()
		var px := float(mini(sz.x, sz.y))
		vp.msaa_3d = Viewport.MSAA_DISABLED
		var scale := clampf(clampf(640.0 / maxf(px, 1.0), 0.45, 1.0) * float(value(level, "scale_k", 1.0)) * (SMOOTH_K if smooth else 1.0), 0.3, 1.0)
		if not is_equal_approx(vp.scaling_3d_scale, scale):
			vp.scaling_3d_scale = scale
		# The pixel-ratio cap (dpr_cap) is read by index.html before the engine starts; a level change reaches it at the next launch.
	else:
		var scale := float(value(level, "scale", 1.0))  # the settings screen's 3D DETAIL (desk.gd)
		if not is_equal_approx(vp.scaling_3d_scale, scale):
			vp.scaling_3d_scale = scale
		var msaa := int(value(level, "msaa", Viewport.MSAA_2X)) as Viewport.MSAA
		if vp.msaa_3d != msaa:
			vp.msaa_3d = msaa
		var soft := int(value(level, "shadow_soft", RenderingServer.SHADOW_QUALITY_SOFT_LOW))
		if soft != _soft:
			_soft = soft
			RenderingServer.directional_soft_shadow_filter_set_quality(soft as RenderingServer.ShadowQuality)
	# With shadows off the atlas is released (size 0), not left allocated.
	var atlas := int(value(level, "atlas", 1024))
	if atlas != _atlas:
		_atlas = atlas
		RenderingServer.directional_shadow_atlas_set_size(atlas, true)
	var tree := vp.get_tree()
	if tree == null:
		return
	var stack: Array = [tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Light3D:
			tune_light(n as Light3D, level)
		elif n is WorldEnvironment and n.environment != null:
			tune_sky(n.environment.sky, level)
