extends Node
## The red panel (owner, 7 Dec: on every perfect parry). For Tune.READ.panel_time real seconds the duel is drawn as
## one flat frame: the two fighters in black ink on a blood-red ground, nothing else of the world, a bone-white
## clash star and black bars drawn by the HUD (hud.gd `_draw_panel`). Then it snaps back.
## How: the fighters' meshes join visual layer PANEL_LAYER and get a black unshaded overlay; the duel camera shows
## only that layer, over a plain red background. Their own materials are never touched (rig_visual.gd tweens
## them), and every layer and overlay is put back as it was. Visual only: nothing here changes the fight.

const Mats := preload("res://scripts/mats.gd")
const Tune := preload("res://scripts/combat_tune.gd")

## Visual layer 20, which nothing else in the game uses.
const PANEL_LAYER := 1 << 19

var d: Duel
var on := false
## Where the blades met, in screen space (for the HUD's star).
var at := Vector2.ZERO
var age := 0.0
var _saved: Array = []
var _cam_mask := 0
var _cam_env: Environment
var _env: Environment
var _token := 0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ink() -> StandardMaterial3D:
	return Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Tune.READ.panel_ink}, "panel_ink")


func _environment() -> Environment:
	if _env == null:
		_env = Environment.new()
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Tune.READ.panel_red
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color.BLACK
		_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	return _env


## `mid`: the clash point in world space.
func show_panel(mid: Vector3) -> void:
	if d.cam == null or d.player == null or d.enemy == null:
		return
	if not on:
		_saved.clear()
		for f in [d.player, d.enemy]:
			_ink_all(f)
		_cam_mask = d.cam.cull_mask
		_cam_env = d.cam.environment
		d.cam.cull_mask = PANEL_LAYER
		d.cam.environment = _environment()
		on = true
	at = d.cam.unproject_position(mid) if not d.cam.is_position_behind(mid) else d.get_viewport().get_visible_rect().size * 0.5
	age = 0.0
	_token += 1
	var token := _token
	d.get_tree().create_timer(float(Tune.READ.panel_time), true, false, true).timeout.connect(func():
		if token == _token:
			hide_panel())


func _ink_all(n: Node) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).visible:
		var g := n as GeometryInstance3D
		_saved.append([g, g.layers, g.material_overlay])
		g.layers = g.layers | PANEL_LAYER
		g.material_overlay = _ink()
	for c in n.get_children():
		_ink_all(c)


func hide_panel() -> void:
	if not on:
		return
	on = false
	for rec in _saved:
		var g: GeometryInstance3D = rec[0]
		if is_instance_valid(g):
			g.layers = rec[1]
			g.material_overlay = rec[2]
	_saved.clear()
	if is_instance_valid(d.cam):
		d.cam.cull_mask = _cam_mask
		d.cam.environment = _cam_env


func _process(delta: float) -> void:
	if on:
		age += delta / maxf(Engine.time_scale, 0.01)


func _exit_tree() -> void:
	hide_panel()
