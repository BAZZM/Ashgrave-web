extends Node3D
## A dungeon hall (docs/DUNGEONS.md; its "Technical contract" is the guide to this file): the root of scenes/hall.tscn,
## as world.gd is the tower's. It holds one floor of the hall at a time: the ground (dungeon_plan.gd, maths only), what is
## drawn of it (dungeon_build.gd), the hero, the entities (foes, chests, shrine, stairs, exit), the pieces
## (dungeon_piece_<type>.gd), the facts and events they work each other with, the duels fought in it, and the run record.
## Loaded only when a hall is entered: nothing here may be preloaded by a script that loads at the start of the game.

const Look := preload("res://scripts/look.gd")
const Plan := preload("res://scripts/dungeon_plan.gd")
const Save := preload("res://scripts/dungeon_save.gd")
const Build := preload("res://scripts/dungeon_build.gd")
const DungeonHud := preload("res://scripts/dungeon_hud.gd")
const Piece := preload("res://scripts/dungeon_piece.gd")
const Gear := preload("res://scripts/dungeon_gear.gd")

## The land's own movement numbers (overworld_hero.gd; written here so that a hall does not load the land, and compared
## with it by tools/content_lint.py): its walk, its run and the stick that asks for one, how both are gained and lost,
## its turn, and its jump, higher and further the faster the hero goes. Left out under a roof: the sprint and the jump
## out of it (11 m up), the double jump, the dash. Everything a piece says in "shares of the walk" is a share of SPEED.
const SPEED := 5.5
const RUN_SPEED := 9.5
const RUN_STICK := 0.8
const RUN_BUILD := 0.25
const RUN_EASE := 0.2
const ACCEL_UP := 40.0
const ACCEL_DOWN := 60.0
const TURN_WALK := 720.0
const TURN_RUN := 540.0
const JUMP_STAND := 1.2
const JUMP_RUN := 3.0
const GRAVITY := 32.0
## The run in shares of the walk: the longest `dir` there is.
const RUN := RUN_SPEED / SPEED
## The longest step of the hall's clock (seconds): a long frame is played as several, for the hero and for every piece.
const TICK := 0.05
## A drop of this much (units) is a fall: counted, and paid for. Lower ledges are only stepped off.
const FALL := 1.5
## The share of the next fight's starting health a fall costs, unless the hall says otherwise (`fall_hurt`).
const FALL_HURT := 0.15
## Health a hero can be short of at most when a fight starts.
const WOUND_MAX := 0.6
const FOE_REACH := 2.6
## Figures and fittings of other rooms further off than this are not drawn.
const SEEN := 24.0
## A foe that hunts: between the hero's walk and run, gained over HUNT_BUILD seconds. It is left behind in the open and
## not in a dead end.
const FOE_WALK := 7.2
const HUNT_BUILD := 0.8
## Foes of one room this near each other join one duel.
const GROUP := 11.0
## The camera: behind the hero and over them, nearer when a wall is behind (never nearer than CAM_NEAR: then the wall in
## between is not drawn, see _cut), and what it looks at, over the hero's feet.
const CAM_BACK := 7.0
const CAM_UP := 3.7
const CAM_NEAR := 4.6
const CAM_LOOK := 1.5
const PROMPTS := {"chest": "OPEN", "shrine": "REST", "stairs": "DESCEND", "exit": "LEAVE", "door": "SEALED"}

## Every event of the hall, as the pieces hear it (Piece.on_event): see emit_event.
signal event(event_name: String, args: Dictionary)

# ---- what the HUD, the duel and other scripts read of a world, under the tower's names
var is_land := false
var tier := 0
var theme := {}
var hero: FighterVisual
var hero_pos := Vector3.ZERO
var hero_yaw := 0.0
var cam: Camera3D
var cam_yaw := 0.0
var look_cool := 0.0
var stick := Vector2.ZERO
var ents: Array = []
var near := {}
var hud: WorldHud
var started := false
var gather_progress := -1.0
var gather_label := ""
var duel = null
var sfx: Sfx
var _leaving := false

# ---- the hall
var id := ""
var hall := {}
var floor_n := 1
var floor_data := {}
var plan: Plan
var build: Build
var ui: DungeonHud
## The run as saved (dungeon_save.gd). Change it through the functions below, then save().
var run := {}
var row := {}
var room := ""
## Piece id -> the piece.
var pieces := {}
## The health share the next duel starts without (hurt()); a rest clears it.
var wound := 0.0
## In the air: falling or jumping. `vy` is the upward speed, `_from` the height left.
var air := false
var vy := 0.0
var _from := 0.0
var _jumped := false
## Test robot (dungeon_bot.gd), or null.
var bot: RefCounted
## The balance log (dungeon_log.gd): it adds to the rows and copies a run out.
var run_log: RefCounted

var _bot := ""
var _t := 0.0
var _save_t := 0.0
var _pub_t := 0.0
var _hero_rev := 0
var _appearance_rev := 0
var _worn := ""
var _show_light: OmniLight3D
## Black over a floor just entered, till the hero's figure is dressed (it is built over some frames): at most VEIL seconds.
var _veil: ColorRect
var _veil_t := 0.0
const VEIL := 2.5
var _duel_ents: Array = []
var _pre_duel := Vector3.ZERO
var _duel_flasks := 0
var _last_safe := Vector3.ZERO
var _grab: Piece = null
var _grab_opts := {}
var _air_dir := Vector3.ZERO
## The hands' wish, smoothed as the land smooths its speed, in shares of the walk along the floor; `_run` is 0 (walk) to 1.
var _vel := Vector3.ZERO
var _run := 0.0
## No hand on the stick: what is left of the speed does not carry the hero over an edge.
var _coast := false
## How fast the hero went in the last step, in shares of the walk. Above 1.1 it is a run.
var gait := 0.0
var _agi := 1.0
## Walls and dress not drawn between the camera and the hero (_cut): axis -> [side, where, how much].
var _cuts := {"x": [1.0, 0.0, 0.0], "z": [1.0, 0.0, 0.0]}
var _trace := false
## A foe of several stands has broken off the fight for a while (duel_event "stand").
var _broke_off := false


func _ready() -> void:
	Run.ensure_loaded()
	Online.start()
	id = Run.hall()
	if not Save.table().has(id):
		Save.leave()
		get_tree().change_scene_to_file.call_deferred(Run.home_scene())
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay="):
			_bot = a.trim_prefix("--autoplay=")
		elif a == "--hall-trace":
			_trace = true
	hall = Save.table()[id]
	run = Save.run_of(id)
	floor_n = int(run.floor)
	floor_data = (hall.floors as Array)[floor_n - 1]
	plan = Plan.new(floor_data, float((hall.get("theme", {}) as Dictionary).get("wall", 4.5)))
	if floor_n > 1 and Save.unsealed(run):
		run.sealed = true
	lay_terms()
	Engine.time_scale = base_time()
	AudioServer.set_bus_mute(0, not Run.data.sound)
	Run.apply_web_settings(get_viewport())
	Run.encounter = {}

	build = Build.new(self)
	# A floor may lay its own `theme` over the hall's (the Glass Kiln: a `tint` for each floor).
	theme = build.make_theme((hall.get("theme", {}) as Dictionary).merged(floor_data.get("theme", {}), true))
	build.environment()
	build.geometry()
	hero = FighterVisual.make_hero()
	FighterVisual.add_hero(self, hero)
	_hero_rev = Run.quality_rev
	_appearance_rev = Run.appearance_rev
	_worn = _worn_now()
	_spawn_ents()
	_spawn_pieces()
	_refresh_locks(true)
	_place_at_start()

	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	build.after_camera()
	_show_light = OmniLight3D.new()
	_show_light.position = Vector3(-0.6, 0.6, 0.2)
	_show_light.light_energy = 3.0
	_show_light.omni_range = 7.0
	_show_light.visible = false
	cam.add_child(_show_light)
	sfx = Sfx.new()
	add_child(sfx)
	_own_sounds()
	hud = WorldHud.attach(self)
	ui = DungeonHud.attach(self)
	started = Run.title_seen
	if started:
		Music.set_region("hall")
	else:
		Music.title("hall")
	_update_camera(1.0)
	_draw_veil()
	print("HALL IN %s floor=%d at=(%.1f,%.1f,%.1f) shrine=%s t=%.0f" % [id, floor_n, hero_pos.x, hero_pos.y, hero_pos.z, str(run.at) if str(run.at) != "" else "-", float(run.t)])
	if Run.resumed:
		Run.resumed = false
		Run.captions.append("Picked up where you left off.")
	hud.announce(place_name())
	run_log = (load("res://scripts/dungeon_log.gd") as GDScript).new(self)
	_enter_room(plan.room_at(_q(hero_pos), hero_pos.y))
	if _bot == "dungeon":
		bot = (load("res://scripts/dungeon_bot.gd") as GDScript).new(self)


## The laws a returning hall is held under (dungeon_piece_terms.gd): in every room but the boss's, beside the room's own. A room
## does without those its data names in `spares`. Laid again when the hero changes them.
func lay_terms() -> void:
	var now := Save.terms(id, run)
	for r: Dictionary in plan.rooms.values():
		for law in r.get("terms", []):
			r.laws.erase(law)
		r.terms = []
		if floor_data.get("ents", []).any(func(e): return e.room == r.id and e.get("rank", "") == "guardian"):
			continue
		for law: String in now:
			if not r.laws.has(law) and not (r.data.get("spares", []) as Array).has(law):
				r.laws[law] = {}
				r.terms.append(law)


## What only a hall cleared before has: the paper with its terms, by the way in, and its uninvited guest (dungeon_piece_guest.gd), in
## the next of three places each time it is cleared, so that no reload moves them.
func _return_rows() -> Array:
	if not Save.returning(id):
		return []
	var out: Array = []
	if floor_n == 1:
		var st: Dictionary = floor_data.start
		out.append({"id": "terms", "type": "terms", "room": st.room, "pos": hall.get("terms_at", [float(st.pos[0]) - 1.7, float(st.pos[1]) - 1.2])})
	var g: Dictionary = hall.get("guest", {})
	if not g.is_empty():
		var at := guest_at()
		if int(at[0]) == floor_n:
			out.append(g.merged({"id": "guest", "type": "guest", "room": at[1], "pos": [at[2], at[3]]}))
	return out


## [floor, room, x, z] of the guest of this visit.
func guest_at() -> Array:
	var all: Array = hall.guest.at
	return all[(int(Save.done(id).clears) - 1) % all.size()]


func _draw_veil() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_veil)


func _lift_veil(delta: float) -> void:
	_veil_t += delta / maxf(Engine.time_scale, 0.01)
	var fig: Variant = hero.get(&"_mj")
	if _veil_t < VEIL and is_instance_valid(fig) and not (fig as Node3D).visible:
		return
	_veil.color.a -= minf(delta / maxf(Engine.time_scale, 0.01), 0.1) * 4.0
	if _veil.color.a <= 0.0:
		_veil.get_parent().queue_free()
		_veil = null


## The halls' own effects (tools/audio/hall_sfx.py), made known to Sfx under their names. Once a run.
static func _own_sounds() -> void:
	for n in ["log_creak", "paper_tear", "seal_break", "splash"]:
		if not Sfx._streams.has(n):
			var s := AudioStreamOggVorbis.load_from_file("res://halls/sfx/%s.ogg" % n)
			Sfx._streams[n] = [s] if s != null else []


## The clock a robot plays at (the tower's tour bot does the same).
func base_time() -> float:
	return 4.0 if _bot == "dungeon" else 1.0


static func _q(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func place_name() -> String:
	return str(hall.get("name", id))


func hud_sub() -> String:
	return "Floor %d of %d     Combat %d" % [floor_n, (hall.floors as Array).size(), Run.combat_level()]


func begin() -> void:
	if started:
		return
	started = true
	Run.title_seen = true
	Music.set_region("hall")
	save()


# ---------------------------------------------------------------- the save and the record

func save() -> void:
	_save_t = 0.0
	Run.save()


## The record of this run's rooms: {"id", "t", "cleared", "rows": [{"floor", "room", "at", "t", "dmg", "falls", "tries",
## "flasks"}]} (dungeon_save.gd). The logs read it; the save keeps it.
func record() -> Dictionary:
	return Save.record(id)


## The row of a room of this floor, made when the hero first enters it.
func row_of(which: String) -> Dictionary:
	for r: Dictionary in run.rows:
		if int(r.floor) == floor_n and str(r.room) == which:
			return r
	var fresh := {"floor": floor_n, "room": which, "at": float(run.t), "t": 0.0, "dmg": 0.0, "falls": 0, "tries": 1, "flasks": 0}
	run.rows.append(fresh)
	return fresh


func _enter_room(which: String) -> void:
	if which == "" or which == room:
		return
	var old := room
	room = which
	row = row_of(which)
	var d: Dictionary = plan.rooms[which].data
	if d.has("name"):
		hud.announce(str(d.name))
	set_fact("room:" + which)
	emit_event("room", {"id": which, "from": old})


func _tick_time(dt: float) -> void:
	run.t = float(run.t) + dt
	if not row.is_empty():
		row.t = float(row.t) + dt


# ---------------------------------------------------------------- facts and events

## Tell the hall something happened. Pieces hear it (on_event), and so does anyone connected to the `event` signal.
## The core's own events: "room" {id, from}, "fact" {name, on}, "fell" {room, drop}, "landed" {}, "duel" {foes: [ids]},
## "duel_won" / "duel_lost" / "duel_fell" {foes}, "foe_down" {id}, "foe_spared" {id}, "chest" {id}, "rest" {id},
## "door" {id, open}, "piece_solved" {id}, "piece_failed" {id}, "duel_<name>" (what a room law reports), "cleared" {t}.
func emit_event(event_name: String, args := {}) -> void:
	event.emit(event_name, args)
	for p: Piece in pieces.values():
		p.on_event(event_name, args)


## A fact is a name that is on or off: "piece:<id>" (solved), "foe:<id>" (beaten or spared), "chest:<id>", "room:<id>"
## (entered), "door:<id>" (opened), or any a piece makes up. Doors, stairs, chests and exits wait on them (`opens_on`).
## Facts are saved with the run.
func set_fact(fact: String, on := true) -> void:
	if has_fact(fact) == on:
		return
	if on:
		run.facts[fact] = true
	else:
		run.facts.erase(fact)
	emit_event("fact", {"name": fact, "on": on})
	_refresh_locks()


func has_fact(fact: String) -> bool:
	return run.facts.has(fact)


## Whether what `d` waits for has happened: every fact of its `opens_on` (or, with "any": true, one of them; with "count": n, that many).
func unlocked(d: Dictionary) -> bool:
	var need: Array = d.get("opens_on", [])
	if d.has("count"):
		return need.reduce(func(n, f): return n + int(has_fact(str(f))), 0) >= int(d.count)
	if need.is_empty():
		return not d.get("shut", false)
	for f in need:
		if has_fact(str(f)) == bool(d.get("any", false)):
			return bool(d.get("any", false))
	return not bool(d.get("any", false))


## Doors open when their facts are on, and stay open unless `"latch": false`.
func _refresh_locks(quiet := false) -> void:
	for l: Dictionary in plan.links.values():
		if (l.door as Dictionary).is_empty():
			continue
		var d: Dictionary = l.data.door
		var latched: bool = d.get("latch", true) and has_fact("door:" + l.id)
		var open: bool = latched or unlocked(d)
		if open == not l.door.on:
			continue
		l.door.on = not open
		build.door_moves(l.id, open, quiet)
		if not quiet:
			Sfx.ui("door")
			emit_event("door", {"id": l.id, "open": open})
			set_fact("door:" + l.id, open)
			save()


# ---------------------------------------------------------------- what pieces ask of the hall

func piece(which: String) -> Piece:
	return pieces.get(which)


## Everybody standing in the hall: [{"who": "hero" | "foe" | "spared", "id", "pos"}]. A figure in the air is not here.
func bodies() -> Array:
	var out: Array = [] if air else [{"who": "hero", "id": "", "pos": hero_pos}]
	for e: Dictionary in ents:
		if e.type in ["foe", "spared"]:
			out.append({"who": e.type, "id": e.id, "pos": e.pos})
	return out


## The hero is hurt outside a fight: the next one starts that share of health short, until a rest.
func hurt(share: float) -> void:
	wound = minf(wound + share, WOUND_MAX)
	row.dmg = float(row.dmg) + share * float(Run.stats().max_hp)
	hero.flash(Color(1, 0.2, 0.15))
	sfx.play("hurt")


## A piece was failed: one more try in this room's record.
func failed(p: Piece) -> void:
	row.tries = int(row.tries) + 1
	emit_event("piece_failed", {"id": p.id})


## Take the hero's input for a piece until release(). The four swipes (a drag, or the arrow keys) go to its on_swipe
## and presses (a tap, a click, SPACE) to its on_mash. The hero stands still unless opts has "walk": true, which leaves
## walking on (WASD, the stick) and takes swipes only from the right half of the screen. ESC lets go (on_cancel).
func grab(p: Piece, opts := {}) -> void:
	_grab = p
	_grab_opts = opts
	stick = Vector2.ZERO


func release(p: Piece) -> void:
	if _grab == p:
		_grab = null
		_grab_opts = {}


func grabbed() -> Piece:
	return _grab


## The same way in for the player's hands (dungeon_hud.gd) and for the robot's.
func input_swipe(letter: String) -> void:
	if _grab != null:
		_grab.on_swipe(letter)


func input_mash() -> void:
	if _grab != null:
		_grab.on_mash()


func input_cancel() -> void:
	if _grab != null:
		_grab.on_cancel()


## Put the hero somewhere, on the ground there.
func place_hero(p: Vector3) -> void:
	air = false
	hero_pos = p
	hero.position = p
	stand_still()


## Throw the hero off the edge toward `dir` (a lost balance, a broken guard on a beam): true if there is a drop within
## two units that way.
func throw_hero(dir: Vector3) -> bool:
	var u := _q(dir).normalized()
	for i in range(1, 21):
		var q := _q(hero_pos) + u * 0.1 * i
		var g := plan.ground(q, hero_pos.y)
		if g == Plan.NONE:
			return false
		if g < hero_pos.y - Plan.STEP:
			_leave_ground(0.0, dir.normalized() * 1.5)
			hero_pos = Vector3(q.x, hero_pos.y, q.y)
			return true
	return false


## The beam under the hero ({} when on none): its surface, as dungeon_plan.gd keeps it.
func beam_under() -> Dictionary:
	if air:
		return {}
	var s := plan.surface(_q(hero_pos), hero_pos.y)
	return s if s.get("beam", false) else {}


func say(text: String) -> void:
	Run.captions.append(text)


# ---------------------------------------------------------------- the floor's things

func _spawn_pieces() -> void:
	for d: Dictionary in floor_data.get("pieces", []) + _return_rows():
		var path := "res://scripts/dungeon_piece_%s.gd" % d.type
		if not ResourceLoader.exists(path):
			push_error("Hall %s: no piece script %s" % [id, path])
			continue
		var p: Piece = (load(path) as GDScript).new()
		p.dg = self
		p.data = d
		p.id = str(d.id)
		p.room = str(d.room)
		p.position = plan.spot(p.room, d.get("pos", [0, 0]), d.get("y"))
		p.rotation.y = deg_to_rad(float(d.get("yaw", 0.0)))
		add_child(p)
		pieces[p.id] = p
		p.setup(self, d)
		if run.pieces.has(p.id):
			p.load_state(run.pieces[p.id])
		p.ent = {"id": p.id, "type": "piece", "pos": p.position, "label": str(d.get("label", "")), "height": float(d.get("height", 1.8)), "piece": p}
		ents.append(p.ent)


func _spawn_ents() -> void:
	for src: Dictionary in floor_data.get("ents", []):
		if run.gone.has(str(src.id)) and src.type in ["foe", "chest"]:
			continue
		var e := {"id": str(src.id), "type": str(src.type), "room": str(src.room), "data": src, "label": str(src.get("label", "")), "height": 2.0,
			"pos": plan.spot(str(src.room), src.get("pos", [0, 0]), src.get("y"))}
		if e.type == "foe":
			var def := foe_def(src)
			var v := FighterVisual.add_foe(self, str(src.kind), def.look)
			v.rotation.y = PI + deg_to_rad(float(src.get("yaw", 0.0)))
			v.position = e.pos
			e.node = v
			e.kind = str(src.get("rank", "lesser"))
			e.label = def.display_name
			e.height = 2.1 * float(def.look.get("scale", 1.0))
			if run.spared.has(e.id):
				e.type = "spared"
		else:
			e.node = build.entity(e)
		ents.append(e)


## The fighter of a foe entry: `kind` is a land foe or a quest foe of foes.json; `rank` "elite" or "guardian" gives it
## that rank's rules (blade locks, a harder execution); `hp`, `dmg` and `name` change it.
func foe_def(src: Dictionary) -> EnemyDef:
	var def := EnemyDef.make_wild(str(src.kind))
	def.max_hp *= float(src.get("hp", 1.0))
	EnemyDef._scale_damage(def, float(src.get("dmg", 1.0)))
	if src.has("rank") and src.rank != "lesser":
		def.kind = str(src.rank)
	if src.has("name"):
		def.display_name = str(src.name)
	if def.strikes == "":
		def.strikes = str(hall.get("strikes", ""))
	return def


func ent(which: String) -> Dictionary:
	for e: Dictionary in ents:
		if e.id == which:
			return e
	return {}


## Where this floor is begun: the shrine rested at, else the floor's `start`.
func _place_at_start() -> void:
	var st: Dictionary = floor_data.start
	var shrine := ent(str(run.at)) if str(run.at) != "" else {}
	hero_yaw = deg_to_rad(float(st.get("yaw", 0.0)))
	hero_pos = plan.spot(str(st.room), st.get("pos", [0, 0]))
	for a in OS.get_cmdline_user_args():  # a test: begin at the first `nav` point of a room (or its middle)
		if a.begins_with("--hall-room=") and plan.rooms.has(a.trim_prefix("--hall-room=")):
			var r := a.trim_prefix("--hall-room=")
			hero_pos = plan.spot(r, (plan.rooms[r].data.get("nav", [[0, 0]])[0] as Array).slice(0, 2))
	if not shrine.is_empty():
		var p: Variant = plan.free_near(_q(shrine.pos) + Vector2(0, 1.4), shrine.pos.y)
		if p is Vector3:
			hero_pos = p
	cam_yaw = hero_yaw
	stand_still()
	hero.position = hero_pos
	hero.rotation.y = hero_yaw
	_last_safe = hero_pos


# ---------------------------------------------------------------- the frame

func _process(delta: float) -> void:
	if hero == null:
		return
	_hero_follow_quality()
	if _veil != null:
		_lift_veil(delta)
	_pub_t -= delta
	if _pub_t <= 0.0:
		_pub_t = 3.0
		Online.publish_state({"cl": Run.combat_level(), "w": Run.data.pvp_w, "l": Run.data.pvp_l, "tw": true})
	if bot != null:
		bot.frame(delta)
	if duel != null:
		# A pillar or a post between the duel's camera and its fighters is not drawn while it lasts.
		if duel.cam != null and is_instance_valid(duel.enemy):
			build.see_duel(duel.enemy.global_position, duel.cam.global_position, hero.global_position)
		return
	_t += delta
	if not started or hud.screen != "" or _leaving:
		hero.set_walk(0.0)
		_update_camera(delta)
		if hud.screen in ["bag", "shop"]:
			hud.show_gear(hero, cam, cam_yaw, _t)
		return
	var was := hero_pos
	var amount := 0.0
	var left := delta
	while left > 0.0001 and duel == null and not _leaving:
		var dt := minf(left, TICK)
		left -= dt
		amount = _step(dt)
	if duel != null or _leaving:
		return
	var walked := Vector2(hero_pos.x - was.x, hero_pos.z - was.z).length()
	if not air and sfx.stride(walked, walked / maxf(delta, 0.001)):
		sfx.step(build.step_sound(plan.surface(_q(hero_pos), hero_pos.y)), walked / maxf(delta, 0.001))
	hero.set_walk(0.0 if air else clampf(amount, 0.0, 1.0))
	hero.set_pace(clampf(amount, 1.0, 2.5))
	if _trace and fmod(_t, 0.25) < delta:
		print("HALL trace at=(%.2f,%.2f,%.2f) speed=%.2f air=%s pitch=%.0f" % [hero_pos.x, hero_pos.y, hero_pos.z, walked / maxf(delta, 0.001), air, cam_pitch()])
	hero.position = hero_pos
	hero.rotation.y = hero_yaw
	_update_camera(delta)
	_save_t += delta
	if _save_t > 10.0:
		save()


## One step of the hall's clock. Returns how fast the hero goes, in shares of the walk (0 to RUN).
func _step(dt: float) -> float:
	_tick_time(dt)
	# The robot is asked while a piece holds the input too: its swipes and presses come from there.
	_agi = 1.0 + 0.0035 * (Run.skill("agility") - 1)
	var dir: Vector3 = bot.dir(dt) if bot != null else _hands(dt)
	if _grab != null and not _grab_opts.get("walk", false):
		dir = Vector3.ZERO
		_vel = Vector3.ZERO
	for p: Piece in pieces.values():
		if p.steers:
			dir = p.steer(dir, dt)
	dir = dir.limit_length(RUN)
	var amount := dir.length()
	gait = 0.0 if air else amount
	if amount > 0.05 and not air:
		var turn := deg_to_rad(lerpf(TURN_WALK, TURN_RUN, clampf((amount - 1.0) / (RUN - 1.0), 0.0, 1.0))) * dt
		hero_yaw += clampf(angle_difference(hero_yaw, atan2(-dir.x, -dir.z)), -turn, turn)
		look_cool -= dt
		if look_cool <= 0.0:
			cam_yaw = _cam_follow(cam_yaw, hero_yaw, dt)
	if air:
		_fly(dt, dir)
	elif amount > 0.05:
		var was := _q(hero_pos)
		var by := dir * SPEED * _agi * dt
		_walk(by, dt)
		var went := (_q(hero_pos) - was).length()
		if went < by.length() * 0.3:
			# Against a wall the speed bleeds away, as on the land, and the legs with it.
			_vel = _vel.move_toward(Vector3.ZERO, 120.0 / SPEED * dt)
			amount = minf(amount, went / maxf(by.length(), 0.001) * amount + 0.2)
			gait = amount
	if not air:
		_guard()
		_enter_room(plan.room_at(_q(hero_pos), hero_pos.y))
	for p: Piece in pieces.values():
		p.tick(dt)
	if not _leaving and duel == null:
		_check_surroundings(dt)
	return amount


## The way the hands push, in the hall's axes: length 0 to 1.
func _input_dir() -> Vector3:
	var input := WorldHud.move_keys(stick)
	if input.length() <= 0.12:
		return Vector3.ZERO
	input = input.limit_length(1.0)
	return Vector3(cos(cam_yaw), 0, -sin(cam_yaw)) * input.x + Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * input.y


## The hands as speed: the land's rule. A stick pushed to RUN_STICK or a key runs, gained and lost over a moment. On a beam
## the feet go carefully and only run while the other pace is asked for (SHIFT, B on a pad, RUN on a touch screen); on a floor SHIFT walks.
func _hands(dt: float) -> Vector3:
	var push := _input_dir()
	var share := push.length()
	var run := share >= RUN_STICK and other_pace() == not beam_under().is_empty()
	_run = move_toward(_run, 1.0 if run else 0.0, dt / (RUN_BUILD if run else RUN_EASE))
	_coast = share <= 0.05
	var want := push * lerpf(1.0, RUN, _run)
	_vel = _vel.move_toward(want, (ACCEL_UP if want.length() > _vel.length() else ACCEL_DOWN) / SPEED * dt)
	return _vel


func other_pace() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or ui.run_held()


## All speed is gone (a fall, a duel, a place the hero is put).
func stand_still() -> void:
	_vel = Vector3.ZERO
	_run = 0.0
	gait = 0.0


func running() -> bool:
	return gait > 1.1


## The jump's height at a speed in shares of the walk (overworld_hero.gd jump_height, without the sprint's part).
static func jump_height(share: float) -> float:
	return lerpf(JUMP_STAND, JUMP_RUN, clampf(share * SPEED / RUN_SPEED, 0.0, 1.0))


## The speed (in shares of the walk) whose jump goes `far` metres on the level.
func jump_share(far: float) -> float:
	var share := 0.1
	while share < RUN and share * SPEED * _agi * 2.0 * sqrt(2.0 * jump_height(share) / GRAVITY) < far:
		share += 0.05
	return share


## world.gd cam_follow (17 Dec 2026), written here so that a hall does not load the tower.
static func _cam_follow(from: float, to: float, dt: float) -> float:
	var off := rad_to_deg(absf(angle_difference(from, to)))
	return lerp_angle(from, to, minf(dt * 1.1 * (1.0 - smoothstep(100.0, 140.0, off)), 1.0))


## The hero walks `by`, each axis for itself so that walls are slid along, a small step at a time. Off an edge: a drop.
func _walk(by: Vector3, dt: float) -> void:
	var n := maxi(1, int(ceil(by.length() / 0.08)))
	var part := by / n
	for i in n:
		for axis in 2:
			var q := _q(hero_pos) + (Vector2(part.x, 0) if axis == 0 else Vector2(0, part.z))
			if plan.blocked(q, hero_pos.y):
				continue
			var g := plan.ground(q, hero_pos.y)
			if g < hero_pos.y - Plan.STEP:
				if _coast and bot == null or plan.surface(_q(hero_pos), hero_pos.y).get("rail", false):
					continue
				hero_pos = Vector3(q.x, hero_pos.y, q.y)
				_leave_ground(0.0, by.normalized() * maxf(by.length() / dt, 2.0))
				return
			hero_pos = Vector3(q.x, g, q.y)


func _leave_ground(up: float, along: Vector3) -> void:
	_from = plan.ground(_q(hero_pos), hero_pos.y) if up > 0.0 else hero_pos.y
	air = true
	vy = up
	_jumped = up > 0.0
	_air_dir = Vector3(along.x, 0, along.z).limit_length(RUN_SPEED * _agi)


## SPACE, the JUMP button, or a robot or a piece (`along`: its way and speed, in shares of the walk).
func try_jump(along := Vector3.ZERO) -> void:
	if air or duel != null or _leaving or not started or (_grab != null and not _grab_opts.get("walk", false)):
		return
	if plan.rooms.get(room, {}).get("data", {}).get("no_jump", false):
		return
	if along == Vector3.ZERO:
		along = _vel
	_leave_ground(sqrt(2.0 * GRAVITY * jump_height(along.length())), along * SPEED * _agi)
	hero.play(&"jump")
	sfx.act("jump")


func _fly(dt: float, dir: Vector3) -> void:
	if dir.length() > 0.1:
		_air_dir = _air_dir.move_toward(dir * SPEED * _agi, 12.0 * dt)
	var feet := hero_pos.y
	for axis in 2:
		var q := _q(hero_pos) + (Vector2(_air_dir.x, 0) if axis == 0 else Vector2(0, _air_dir.z)) * dt
		if not plan.blocked(q, feet - Plan.STEP + 0.05, true):
			hero_pos = Vector3(q.x, feet, q.y)
	vy -= GRAVITY * dt
	if vy > 0.0 and feet + Plan.HEAD > plan.ceiling(_q(hero_pos), feet) - 0.1:
		vy = 0.0  # a walkway overhead
	var y := feet + vy * dt
	var g := plan.ground(_q(hero_pos), maxf(feet, y), 0.05)
	if g == Plan.NONE:
		g = _from  # over nothing (cannot happen past `blocked`): back where it began
	if vy <= 0.0 and y <= g:
		hero_pos.y = g
		_land(g)
	else:
		hero_pos.y = y


func _land(g: float) -> void:
	air = false
	vy = 0.0
	hero.play(&"land")
	if plan.blocked(_q(hero_pos), g):
		var p: Variant = plan.free_near(_q(hero_pos), g)
		if p is Vector3:
			hero_pos = p
	var drop := _from - g
	if drop < FALL:
		sfx.act("land")
		emit_event("landed")
		return
	row.falls = int(row.falls) + 1
	stand_still()
	var under: Dictionary = plan.rooms.get(plan.room_at(_q(hero_pos), g), {}).get("data", {})
	if under.has("water"):
		sfx.play("splash", -3.0, 0.05)
	else:
		sfx.move("land_heavy", -9.0)
	var share := float(hall.get("fall_hurt", FALL_HURT))
	if share > 0.0:
		hurt(share)
	emit_event("fell", {"room": room, "drop": drop})
	_enter_room(plan.room_at(_q(hero_pos), g))
	save()


## A hero in blocked space (a door shut on them, a bad spot in the data) goes to the nearest free one.
func _guard() -> void:
	if not plan.blocked(_q(hero_pos), hero_pos.y):
		return
	var p: Variant = plan.free_near(_q(hero_pos), hero_pos.y)
	var to: Vector3 = p if p is Vector3 else _last_safe
	print("UNSTUCK hall=%s from=(%.2f,%.2f,%.2f) to=(%.2f,%.2f,%.2f)" % [id, hero_pos.x, hero_pos.y, hero_pos.z, to.x, to.y, to.z])
	place_hero(to)


## The map's UNSTUCK: back to the last safe spot, or to where the floor is begun when that is here.
func unstuck() -> bool:
	if hero == null or not started or duel != null or _leaving:
		return false
	if _grab != null:
		_grab.on_cancel()
	if _last_safe.distance_to(hero_pos) >= 1.0 and not plan.blocked(_q(_last_safe), _last_safe.y):
		place_hero(_last_safe)
	else:
		_place_at_start()
		air = false
	return true


func _update_camera(delta: float) -> void:
	var showcase: bool = hud != null and hud.screen in ["bag", "shop"]
	var yaw := cam_yaw + (PI + 0.55 + sin(_t * 0.25) * 0.35 if not started else 0.0)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	# A little ahead of where the hero is going, as on the land.
	var lean := Vector3.ZERO if showcase or air or not started else (_vel * SPEED * 0.2).limit_length(1.6)
	var look := hero_pos + Vector3(0, 1.15 if showcase else CAM_LOOK, 0)
	var full := 3.3 if showcase else CAM_BACK
	var open := _open_behind(back, full + 0.5, delta)
	# Drawn in along its own line of sight, so the view never tips over: the wall it would then stand behind is cut away.
	var d := clampf(open - 0.5, minf(CAM_NEAR, full), full)
	var want := look + back * d + Vector3(0, 0.2 if showcase else (CAM_UP - CAM_LOOK) * d / CAM_BACK, 0)
	# Under a walkway, and under the roof, the camera stays below it.
	want.y = minf(want.y, plan.ceiling(_q(want), hero_pos.y + 1.0) - 0.7)
	var follow := clampf(delta * (8.0 + 4.0 * clampf(_run, 0.0, 1.0)), 0.0, 1.0)
	_lean = _lean.lerp(lean, clampf(delta * 4.0, 0.0, 1.0))
	cam.position = cam.position.lerp(want + _lean, follow)
	cam.look_at(look + _lean)
	cam.h_offset = lerpf(cam.h_offset, 1.45 if showcase else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_show_light.visible = showcase
	build.see_through(hero_pos, cam.position, back, _cuts, 1.0)


var _lean := Vector3.ZERO


## How far the camera's line runs back from the hero over open floor, out to `far`. The wall or two it then meets are told
## to `_cuts`, each fading in and out: what stands beyond them on the camera's side is not drawn (dungeon_look.gd CUT).
func _open_behind(back: Vector3, far: float, delta: float) -> float:
	var feet := hero_pos.y + 0.6
	var at := _q(hero_pos)
	var step := _q(back) * 0.2
	var open := far
	var met := {}
	var gone := 0.0
	while gone < far:
		gone += 0.2
		var next := at + step
		var leaf := _shut_at(next, feet)
		if leaf.is_empty() and plan.ground(next, feet) != Plan.NONE:
			at = next
			continue
		open = minf(open, gone)
		if not leaf.is_empty():
			# A shut door is a wall across its way: the whole leaf goes, not a round hole in it.
			var r: Rect2 = leaf.rect
			if r.size.x < r.size.y and step.x != 0.0:
				met["x"] = [signf(step.x), r.get_center().x - signf(step.x) * r.size.x * 0.5]
			elif r.size.x >= r.size.y and step.y != 0.0:
				met["z"] = [signf(step.y), r.get_center().y - signf(step.y) * r.size.y * 0.5]
			break
		# Which wall it was: the axis that alone runs into it. The way goes on along the wall, to find a second one.
		var in_x := plan.ground(Vector2(next.x, at.y), feet) == Plan.NONE
		var in_z := plan.ground(Vector2(at.x, next.y), feet) == Plan.NONE
		if in_x or not in_z:
			met["x"] = [signf(step.x), _wall_at(at, Vector2(step.x, 0), feet).x]
			step.x = 0.0
		if in_z or not in_x:
			met["z"] = [signf(step.y), _wall_at(at, Vector2(0, step.y), feet).y]
			step.y = 0.0
		if step.length() < 0.02:
			break
	# A wall only behind the camera's nearest place hides nothing.
	var on := clampf((CAM_NEAR + 0.6 - open) / 0.6, 0.0, 1.0)
	for axis: String in _cuts:
		var c: Array = _cuts[axis]
		if met.has(axis) and on > 0.0:
			if c[2] <= 0.01 or c[0] == met[axis][0]:
				c[0] = met[axis][0]
				c[1] = met[axis][1]
		c[2] = move_toward(c[2], on if met.has(axis) and c[0] == met[axis][0] else 0.0, delta * 5.0)
	return open


## Where floor ends between `at` and `at + step`.
## The shut door standing at `q`, or {}.
func _shut_at(q: Vector2, feet: float) -> Dictionary:
	for s: Dictionary in plan.solids:
		if s.on and plan.links.has(s.id) and feet > float(s.y) - 0.2 and feet < float(s.y) + float(s.h) and (s.rect as Rect2).has_point(q):
			return s
	return {}


func _wall_at(at: Vector2, step: Vector2, feet: float) -> Vector2:
	var k := 0.5
	for i in 4:
		k += (-0.25 if plan.ground(at + step * k, feet) == Plan.NONE else 0.25) / (1 << i)
	return at + step * k


## Degrees the camera looks down.
func cam_pitch() -> float:
	return -cam.rotation_degrees.x


func _hero_follow_quality() -> void:
	_hero_rev = FighterVisual.follow_quality(_hero_rev)
	if _appearance_rev != Run.appearance_rev:
		_appearance_rev = Run.appearance_rev
		# A figure dressed again is not there until its outfit has loaded, and here it may be on a log: only for a change that shows.
		var worn := _worn_now()
		if worn != _worn and not FighterVisual.is_placeholder(hero):
			hero.configure(FighterVisual.hero_cfg())
		_worn = worn


## What the hero's figure shows of the save: the gear, and the rank and trophies of the lineage.
func _worn_now() -> String:
	var line = load("res://scripts/heir_lineage.gd")
	return str([FighterVisual.hero_cfg(), line.rank_for(Run.combat_level()), line.trophies(Run.data)])


func refresh_hero() -> void:
	FighterVisual.redress(hero)


# ---------------------------------------------------------------- what is near

func _check_surroundings(dt: float) -> void:
	near = {}
	var best := 2.2
	var foe_close := false
	var shown := _in_sight()
	# Nor does a wall hide a piece or a shut door (six draws each): those of rooms with no open way to this one are not drawn.
	for p: Piece in pieces.values():
		p.visible = shown.has(p.room) and (p.room == room or p.position.distance_to(hero_pos) < Build.DOOR_SEEN)
	build.doors_seen(shown)
	for e: Dictionary in ents:
		var to: Vector3 = hero_pos - e.pos
		var d := Vector2(to.x, to.z).length()
		var level := absf(to.y) < 1.2
		# Nothing hides a figure behind a wall from the renderer: one far off or behind a shut door is not drawn (some 15 draws each).
		if e.has("node") and is_instance_valid(e.node):
			(e.node as Node3D).visible = e.room == room or d < float(shown.get(e.room, 0.0))
		if e.type == "foe":
			var v: FighterVisual = e.node
			if d < 14.0:
				v.rotation.y = atan2(-to.x, -to.z)
			var walking := 0.0
			if float(e.get("rest", 0.0)) > 0.0:
				e.rest -= dt
				v.set_walk(0.0)
				continue
			if (e.data.get("chase", false) or e.get("hunts", false)) and level and e.room == room and d < float(e.data.get("notice", 14.0)) and d > FOE_REACH:
				var hunt := minf(float(e.get("hunt", 0.3)) + dt / HUNT_BUILD, 1.0)
				e.hunt = hunt
				var p := _foe_step(e.pos, to.normalized() * FOE_WALK * hunt * dt)
				walking = hunt * FOE_WALK / SPEED if p != e.pos else 0.0
				e.pos = p
				v.position = p
			else:
				e.hunt = 0.3
			v.set_walk(minf(walking, 1.0))
			v.set_pace(maxf(walking, 1.0))
			if d < 6.0:
				foe_close = true
			if air and d < 1.8 and e.room == room and to.y > 0.0 and to.y < 3.4 and plan.rooms[room].laws.has("beam"):
				# Nobody is leapt over on a beam: it meets the hero in the air.
				air = false
				vy = 0.0
				var b: Rect2 = plan.surface(_q(e.pos), e.pos.y).rect
				var q := _q(e.pos - _air_dir.normalized() * 1.2).clamp(b.position + Vector2.ONE * 0.05, b.end - Vector2.ONE * 0.05)
				hero_pos = Vector3(q.x, e.pos.y, q.y)
				_start_duel(e)
				return
			# A first-time line just put up is read first: the fight waits its three seconds, once a save for each line.
			if d < FOE_REACH and level and not air and not ui.lesson_fresh():
				_start_duel(e)
				return
			continue
		var reach := best
		if e.type == "piece":
			var p: Piece = e.piece
			if level and d < (9.0 if p.room == room else 4.0):
				_teach(p)
			if p.near_prompt() == "":
				continue
			reach = minf(best, p.reach())
		elif e.type == "spared":
			continue
		if d < reach and level:
			best = d
			near = e
	if near.is_empty():
		for l: Dictionary in plan.links.values():
			if not (l.door as Dictionary).is_empty() and l.door.on and (l.door.rect as Rect2).grow(1.4).has_point(_q(hero_pos)) and absf(float(l.door.y) - hero_pos.y) < 1.2:
				near = {"id": l.id, "type": "door", "pos": hero_pos, "data": l.data.door}
	if not foe_close and not air and not beam_under().has("rect"):
		_last_safe = hero_pos


## The first time a kind of piece is met in this save, one line says which of the fight's habits it wants (dungeons.json
## `lessons`), never the answer. Told once (`taught` in the save).
func _teach(p: Piece) -> void:
	if p.solved():
		return  # nothing is left of it to learn from (a line cut short by its own fight would come up after it)
	var lessons := Content.dict("dungeons", "lessons")
	for kind: String in [str(p.data.type)] + (["weights"] if p.data.has("weights") else []):
		if not lessons.has(kind) or ui.lesson_on():
			continue
		if not (Run.halls().get("taught") is Dictionary):
			Run.halls()["taught"] = {}
		if Run.halls().taught.has(kind):
			continue
		Run.halls().taught[kind] = true
		ui.lesson(str(lessons[kind]), kind)
		print("HALL LESSON %s" % kind)


## How far into each room one sees from here: nothing past a shut door, less through a shut gate's lattice.
func _in_sight() -> Dictionary:
	var out := {room: SEEN}
	var grew := true
	while grew:
		grew = false
		for l: Dictionary in plan.links.values():
			if out.has(l.a) == out.has(l.b):
				continue
			var far: float = out[l.a if out.has(l.a) else l.b]
			if not (l.door as Dictionary).is_empty() and l.door.on:
				if str(l.data.door.get("look", "")) != "gate":
					continue
				far = minf(far, SEEN * 0.5)
			out[l.b if out.has(l.a) else l.a] = far
			grew = true
	return out


## A foe's step: it never leaves its height, and slides along walls.
func _foe_step(from: Vector3, by: Vector3) -> Vector3:
	var p := from
	for axis in 2:
		var q := _q(p) + (Vector2(by.x, 0) if axis == 0 else Vector2(0, by.z))
		var g := plan.ground(q, p.y)
		if g >= p.y - Plan.STEP and not plan.blocked(q, p.y):
			p = Vector3(q.x, g, q.y)
	return p


func prompt() -> String:
	if near.is_empty() or air or _grab != null:
		return ""
	match near.type:
		"piece":
			return (near.piece as Piece).near_prompt()
		"door":
			return "SEALED"
		"stairs", "exit", "chest":
			if not unlocked(near.data):
				return "SEALED"
			if near.data.has("prompt"):
				return str(near.data.prompt)
	return PROMPTS.get(near.type, "")


func interact() -> void:
	if near.is_empty() or _leaving or air or _grab != null:
		return
	var e := near
	if e.type == "piece":
		(e.piece as Piece).interact()
		save()
		return
	if e.type in ["stairs", "exit", "chest", "door"] and (e.type == "door" or not unlocked(e.data)):
		say(str(e.data.get("hint", "Sealed. Something in this hall holds it shut.")))
		return
	match e.type:
		"chest":
			_open_chest(e)
		"shrine":
			rest(e.id)
			say("You rest at the shrine. Your flasks are full.")
		"stairs":
			_leaving = true
			run.floor = int(e.data.to)
			run.at = ""
			save()
			Sfx.ui("door")
			get_tree().reload_current_scene.call_deferred()
		"exit":
			if e.data.get("clear", true):
				_clear()
			else:
				go_out()


## Rest at a shrine: flasks and health are whole, and a lost fight wakes here.
func rest(shrine: String) -> void:
	run.at = shrine
	wound = 0.0
	Run.data.potions = maxi(int(Run.data.potions), 2)
	emit_event("rest", {"id": shrine})
	save()


func _open_chest(e: Dictionary) -> void:
	var gold := int(e.data.get("gold", 0))
	Run.data.gold += gold
	Sfx.ui("coin")
	var msg := "The chest holds %d garlic" % gold
	var item := str(e.data.get("item", ""))
	if item != "" and not Run.data.inventory.has(item):
		Run.data.inventory.append(item)
		msg += " and the %s" % Items.info(item).name
	for m in e.data.get("mats", {}):
		Run.add_mat(m, int(e.data.mats[m]))
		msg += ", %s" % Craft.MATS[m].name
	say(msg + ".")
	Gear.find(self, id, "chest")
	run.gone.append(e.id)
	_remove(e)
	set_fact("chest:" + e.id)
	emit_event("chest", {"id": e.id})
	save()


func _remove(e: Dictionary) -> void:
	(e.node as Node3D).queue_free()
	ents.erase(e)
	if near == e:
		near = {}


## The end of the hall: the reward (the first time), the seals, and out.
func _clear() -> void:
	var t := float(run.t)
	var won := Save.clear(id)
	emit_event("cleared", {"t": t})
	var gift: Dictionary = hall.get("reward", {})
	if won.first:
		Run.data.gold += int(gift.get("gold", 0))
		var item := str(gift.get("item", ""))
		if item != "" and not Run.data.inventory.has(item):
			Run.data.inventory.append(item)
			say("You carry out the %s." % Items.info(item).name)
		var on: Dictionary = hall.get("leads", {})
		var gate: GDScript = load("res://scripts/dungeon_gate.gd")
		if not on.is_empty() and gate.call(&"stands", str(on.to)):
			say(str(on.say))
			gate.call(&"find", str(on.to))
	elif not (won.terms as Array).is_empty():
		var n: int = won.terms.size()
		Run.data.gold += Save.pay(id, n)
		say("%d garlic, for the %s." % [Save.pay(id, n), "law you kept" if n == 1 else "%s laws you kept" % ["two", "three"][n - 2]])
		if n > 2:  # all of them: a second piece for certain, and a whetstone
			Gear.find(self, id, "terms")
			Run.add_whetstones(1)
			say("And a whetstone, for keeping all three.")
	Gear.cleared(self, id)
	say("%s is quiet. %d:%02d%s." % [place_name(), int(t) / 60, int(t) % 60, ", your best" if won.best and not won.first else ""])
	if not (won.seals as Array).is_empty():
		say("Seals earned: %s." % ", ".join(PackedStringArray(won.seals)))
	print("HALL CLEAR %s t=%.0f first=%s seals=%s%s" % [id, t, won.first, ",".join(PackedStringArray(won.seals)), " law=" + "+".join(PackedStringArray(won.terms)) if not (won.terms as Array).is_empty() else ""])
	Quests.sync()
	if bot != null:
		bot.cleared(t)
	go_out()


## Leave for the land. A hall left uncleared goes on from its last shrine.
func go_out() -> void:
	_leaving = true
	Save.leave()
	Sfx.ui("door")
	get_tree().change_scene_to_file.call_deferred(Run.home_scene())


# ---------------------------------------------------------------- duels

## The laws a duel here is fought under: the room's, and the beam's when both stand on one.
func laws_here() -> Dictionary:
	return (plan.rooms.get(room, {}).get("laws", {}) as Dictionary).duplicate()


func _start_duel(e: Dictionary) -> void:
	if duel != null:
		return
	if _grab != null:
		_grab.on_cancel()
	stick = Vector2.ZERO
	stand_still()
	# A first-time line that came up as the fight did is told again at the next such piece, not after the fight.
	var unread: String = ui.lesson_cut()
	if unread != "" and Run.halls().get("taught") is Dictionary:
		Run.halls().taught.erase(unread)
	build.see_through(hero_pos, hero_pos, Vector3.BACK, _cuts, 0.0)
	hero.set_walk(0.0)
	hero.set_pace(1.0)
	var group: Array = [e]
	for o: Dictionary in ents:
		if o.type == "foe" and o != e and group.size() < 3 and o.room == e.room and (o.pos as Vector3).distance_to(e.pos) < GROUP and not o.data.get("alone", false) and not e.data.get("alone", false):
			group.append(o)
	var foes: Array = []
	var ids: Array = []
	for g: Dictionary in group:
		var enc := {"id": "hall:%s:%s" % [id, g.id], "wild": str(g.data.kind)}
		if g.data.get("spare", false):
			enc.spare_flag = _spare_flag(g.id)
		foes.append({"node": g.node, "def": foe_def(g.data), "enc": enc})
		ids.append(g.id)
		(g.node as FighterVisual).set_walk(0.0)
	_duel_ents = group
	_pre_duel = hero_pos
	_duel_flasks = int(Run.data.potions)
	emit_event("duel", {"foes": ids})
	duel = Run.new_duel()
	duel.host = self
	duel.player = hero
	duel.foes = foes
	duel.laws = Plan.laws_of(e.data.laws) if e.data.has("laws") else laws_here()  # a guest brings its own
	duel.reward.lost_line = "You wake by the shrine." if str(run.at) != "" else "You wake where this floor begins."
	hud.visible = false
	ui.visible = false
	add_child(duel)
	if wound > 0.0:
		duel.p_hp = maxf(1.0, duel.p_hp * (1.0 - wound))
	wound = 0.0


## The story flag a spared foe is told by while its duel lasts (Run.encounter.spare_flag); taken off again after.
func _spare_flag(foe: String) -> String:
	return "hall_spare_%s" % foe


## What a room law reports (duel_laws.gd tell_host).
func duel_event(event_name: String, args := {}) -> void:
	if event_name == "stand":
		# The stand reached is kept until the fight is lost. The foe goes on from where it leapt to; one that rests (`rest`
		# seconds) goes back to its own place, and then comes for the hero.
		set_fact("stand:%s:%d" % [args.id, int(args.n)])
		for e: Dictionary in _duel_ents:
			if e.id == args.id:
				if float(args.rest) > 0.0:
					_broke_off = true
					e.rest = float(args.rest)
					e.hunts = true
					e.pos = plan.spot(e.room, e.data.get("retreat", e.data.get("pos", [0, 0])))
				else:
					e.pos += args.by as Vector3
	emit_event("duel_" + event_name, args)


func duel_done(won: bool, d) -> void:
	var fell: bool = d.result == "fall"
	duel = null
	Engine.time_scale = base_time()
	_tick_time(float(d.stats.time))
	row.dmg = float(row.dmg) + float(d.stats.dmg_taken)
	row.flasks = int(row.flasks) + maxi(_duel_flasks - int(Run.data.potions), 0)
	var ids := _duel_ents.map(func(e): return e.id)
	for e: Dictionary in _duel_ents:
		Run.data.flags.erase(_spare_flag(e.id))
	if not won and not fell:
		row.tries = int(row.tries) + 1
		for f: String in run.facts.keys():
			if f.begins_with("stand:"):
				run.facts.erase(f)
		emit_event("duel_lost", {"foes": ids})
		Run.data.potions = maxi(int(Run.data.potions), 2)
		save()
		_leaving = true
		get_tree().reload_current_scene.call_deferred()
		return
	hud.visible = true
	ui.visible = true
	cam.make_current()
	hero.play(&"idle")
	var down: Array = []
	for rec: Dictionary in d.slain:
		for e: Dictionary in _duel_ents:
			if e.node == rec.node:
				down.append(e)
				if rec.get("spared", false):
					e.type = "spared"
					run.spared.append(e.id)
				else:
					run.gone.append(e.id)
					_remove(e)
	for e: Dictionary in _duel_ents:
		if e.type == "foe" and is_instance_valid(e.node) and not down.has(e):
			(e.node as Node3D).position = e.pos  # a foe the hero fell away from stands where it stood
			(e.node as FighterVisual).play(&"idle")
		elif e.type == "spared":
			e.pos = (e.node as Node3D).position
			(e.node as FighterVisual).play(&"idle")
	_duel_ents = []
	place_hero(_pre_duel if fell and not _broke_off else _settle_from(_pre_duel, hero.global_position))
	hero.rotation = Vector3(0, hero_yaw, 0)
	for e: Dictionary in down:
		Gear.foe(self, id, e.data)
		set_fact("foe:" + e.id)
		emit_event("foe_spared" if e.type == "spared" else "foe_down", {"id": e.id})
	emit_event("duel_fell" if fell else "duel_won", {"foes": ids})
	for axis: String in _cuts:
		_cuts[axis][2] = 0.0
	_update_camera(1.0)
	if _broke_off:
		_broke_off = false
		wound = clampf(1.0 - float(d.p_hp) / float(d.player_max_hp), 0.0, WOUND_MAX)
	elif fell:
		_fall_from_beam()
	else:
		_last_safe = hero_pos
	save()


## A guard broken on a beam: over the side, whichever has a drop.
func _fall_from_beam() -> void:
	var b := beam_under()
	var across := Vector3.RIGHT
	if not b.is_empty() and (b.rect as Rect2).size.x > (b.rect as Rect2).size.y:
		across = Vector3.BACK
	if not throw_hero(across) and not throw_hero(-across):
		_last_safe = hero_pos


## The last free spot on the way from where the hero stood before a duel to where it left them, so no wall is crossed.
func _settle_from(from: Vector3, to: Vector3) -> Vector3:
	var last := from
	var n := int(ceil(from.distance_to(to) / 0.05))
	for i in range(1, n + 1):
		var q := _q(from.lerp(to, float(i) / n))
		var g := plan.ground(q, last.y)
		if g < last.y - Plan.STEP or plan.blocked(q, last.y):
			break
		last = Vector3(q.x, g, q.y)
	return last


# ---- what duel_stage.gd asks of a host

func ground_y(p: Vector3) -> float:
	var g := plan.ground(_q(p), hero_pos.y)
	return g if g > hero_pos.y - Plan.STEP else hero_pos.y


func _walkable(p: Vector3) -> bool:
	return plan.ground(_q(p), hero_pos.y) > hero_pos.y - Plan.STEP and not plan.blocked(_q(p), hero_pos.y)


## The duel's frame on a beam: both fighters' stands (duel_stage.gd PLAYER_STAND, FOE_STAND) on its middle line, the foe
## ahead. Null off a beam: duel_stage.gd finds a frame by _walkable.
func duel_frame(hp: Vector3, ep: Vector3) -> Variant:
	var b := beam_under()
	if b.is_empty() or not (b.rect as Rect2).has_point(_q(ep)):
		return null
	var r: Rect2 = b.rect
	var along_x := r.size.x > r.size.y
	var u := Vector3(signf(ep.x - hp.x), 0, 0) if along_x else Vector3(0, 0, signf(ep.z - hp.z))
	if u == Vector3.ZERO:
		return null
	var ps := Vector3(-1.2, 0, 2.0)
	var fs := Vector3(0, 0, -0.75)
	var basis_ := Basis.looking_at(u, Vector3.UP) * Basis(Vector3.UP, atan2(fs.x - ps.x, ps.z - fs.z))
	var mid := hp.lerp(ep, 0.5)
	var half := ps.distance_to(fs) * 0.5
	var c := r.get_center()
	if along_x:
		mid = Vector3(clampf(mid.x, minf(r.position.x + half, c.x), maxf(r.end.x - half, c.x)), 0, c.y)
	else:
		mid = Vector3(c.x, 0, clampf(mid.z, minf(r.position.y + half, c.y), maxf(r.end.y - half, c.y)))
	return Transform3D(basis_, mid - basis_ * ((ps + fs) * 0.5))


## The MAP screen (world_hud_map.gd): this floor from above, the rooms entered lit.
func draw_map(h: WorldHud, p: Rect2) -> void:
	ui.draw_map(h, p)
