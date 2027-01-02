extends Node

var ow: Overworld
var _bot_step := 0
var _bot_wait := 0.0

## Golden Shots (tools/shots.js), `--golden=<name>`: a fixed time of day, no weather, no
## movement, the hero at a fixed spot and the camera at a fixed spot. Positions are in a frame
## anchored at `at` (x,z) and turned by `rot`; the y of an offset is the height above the
## ground there. The game prints "GOLDEN ready <name>" once the terrain is built and settled.
const GOLDEN_DAY := 0.3
const GOLDEN := {
	"road-wide": {"at": Vector2(0, -80), "hero_yaw": 0.0, "cam": Vector3(0, 4.5, 16.0), "look": Vector3(0, 4.0, -40.0), "hud": false},
	"hero-close": {"at": Vector2(-3, 14), "hero_yaw": PI, "cam": Vector3(1.0, 1.45, 3.4), "look": Vector3(0, 1.05, 0), "hud": false},
	"terrain-graze": {"at": Vector2(40, -45), "hero_yaw": 0.0, "cam": Vector3(1.2, 0.45, 7.0), "look": Vector3(0, 0.7, -40.0), "hud": false},
	"wall-close": {"at": Vector2(26, -2), "rot": -0.868, "hero": Vector3(-3.0, 0, 5.0), "hero_yaw": PI, "cam": Vector3(1.1, 1.5, 7.6), "look": Vector3(1.1, 1.5, 3.0), "hud": false},
	# Lane G3 (textured ground and water, docs/TEXTURE_LOOK.md): the three regions, the water edge and the trails.
	"g3-hearthvale": {"at": Vector2(12, 62), "hero": Vector3(-0.5, 0, -7.0), "hero_yaw": PI, "cam": Vector3(0, 2.2, 0), "look": Vector3(-12, 3.5, -42), "hud": false},
	"g3-greywood": {"at": Vector2(-112, 40), "hero": Vector3(0.5, 0, -6.0), "hero_yaw": PI, "cam": Vector3(0, 2.2, 0), "look": Vector3(-8, 3.5, -28), "hud": false},
	"g3-ashlands": {"at": Vector2(0, -138), "hero": Vector3(3.0, 0, -7.0), "hero_yaw": PI, "cam": Vector3(0, 2.5, 0), "look": Vector3(0, 3.0, -37), "hud": false},
	"g3-water": {"at": Vector2(80, 40), "hero": Vector3(3.0, 0, -1.5), "hero_yaw": PI * 0.5, "cam": Vector3(2.0, 1.5, 6.0), "look": Vector3(22, -0.3, 0), "hud": false},
	"g3-trail": {"at": Vector2(0, -50), "hero": Vector3(0.3, 0, -5.0), "hero_yaw": PI, "cam": Vector3(1.8, 1.6, 2.5), "look": Vector3(0, 0.3, -30), "hud": false},
	# Stage R2 (docs/RIG_R2.md; run with --rig): the hero on Hearthvale grass, standing, at the game's walk, run and sprint speeds
	# (walk x pace, as the mover gives them), gathering, the close view of the head, and a three-quarter view for the gear.
	"r2-stand": {"at": Vector2(12, 62), "hero_yaw": PI, "cam": Vector3(1.4, 1.5, 3.6), "look": Vector3(0, 1.0, 0), "hud": false},
	"r2-walk": {"at": Vector2(12, 62), "hero_yaw": PI, "cam": Vector3(1.4, 1.5, 3.6), "look": Vector3(0, 1.0, 0), "hud": false, "walk": 1.0, "pace": 1.0},
	"r2-run": {"at": Vector2(12, 62), "hero_yaw": PI, "cam": Vector3(1.4, 1.5, 3.6), "look": Vector3(0, 1.0, 0), "hud": false, "walk": 1.0, "pace": 1.73},
	"r2-sprint": {"at": Vector2(12, 62), "hero_yaw": PI, "cam": Vector3(1.4, 1.5, 3.6), "look": Vector3(0, 1.0, 0), "hud": false, "walk": 1.0, "pace": 2.27},
	"r2-gather": {"at": Vector2(12, 62), "hero_yaw": PI, "cam": Vector3(1.4, 1.5, 3.6), "look": Vector3(0, 1.0, 0), "hud": false, "play": [&"slash", 3, 0.6]},
	"r2-head": {"at": Vector2(12, 62), "hero_yaw": PI, "cam": Vector3(0.45, 1.75, 1.35), "look": Vector3(0, 1.62, 0), "hud": false},
	"r2-gear": {"at": Vector2(12, 62), "hero_yaw": PI + 0.7, "cam": Vector3(0.0, 1.45, 3.2), "look": Vector3(0, 1.05, 0), "hud": false},
	"g3-trail-ash": {"at": Vector2(0, -150), "hero": Vector3(0.3, 0, -5.0), "hero_yaw": PI, "cam": Vector3(1.8, 1.6, 2.5), "look": Vector3(0, 0.3, -30), "hud": false},
	# Lane G4a (textured trees): Hearthvale's meadow trees, Greywood's oaks (g3-greywood), its conifers, and one tree close up
	# ("tree_close": the camera goes to the nearest tree to `at` once the chunks are built).
	"g4a-hearthvale": {"at": Vector2(30, 112), "hero": Vector3(-0.5, 0, -6.0), "hero_yaw": PI, "cam": Vector3(0, 2.2, 0), "look": Vector3(-8, 3.5, -40), "hud": false},
	"g4a-conifer": {"at": Vector2(-175, 20), "hero": Vector3(0.5, 0, -6.0), "hero_yaw": PI, "cam": Vector3(0, 2.2, 0), "look": Vector3(-8, 3.5, -28), "hud": false},
	"g4a-close": {"at": Vector2(-100, 40), "hero": Vector3(0.0, 0, 9.0), "hero_yaw": PI, "cam": Vector3(0, 2.0, 0), "look": Vector3(0, 2.5, -5), "hud": false, "tree_close": true},
	"g4a-node": {"at": Vector2(-100, 40), "hero": Vector3(0.0, 0, 9.0), "hero_yaw": PI, "cam": Vector3(0, 2.0, 0), "look": Vector3(0, 2.5, -5), "hud": false, "tree_close": true, "node": "oak"},
	"g4a-node-pine": {"at": Vector2(-170, 20), "hero": Vector3(0.0, 0, 9.0), "hero_yaw": PI, "cam": Vector3(0, 2.0, 0), "look": Vector3(0, 2.5, -5), "hud": false, "tree_close": true, "node": "pine"},
	# Lane B1 (docs/art/DIRECTIONS.md): the comparison view for the art directions: the heir on the north road, the ash line and the Ashgrave.
	"b1-land": {"at": Vector2(0, -80), "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 10.5, -40.0), "hud": false},
	"b1-vale": {"at": Vector2(0, 34), "hero": Vector3(-1.5, 0, 0), "hero_yaw": 0.5, "cam": Vector3(2.4, 1.9, 6.5), "look": Vector3(-1.0, 4.0, -40.0), "hud": false},
	# Lane G1 (docs/ART_BIBLE.md): the regions b1-land and b1-vale do not cover, each framed toward the Ashgrave (`rot` turns the view to it).
	"cl-meadow": {"at": Vector2(24, -34), "rot": 0.118, "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 7.0, -40.0), "hud": false},
	"cl-forest": {"at": Vector2(-112, 40), "rot": -0.385, "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 7.0, -40.0), "hud": false},
	"cl-marsh": {"at": Vector2(-60, 120), "rot": -0.167, "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 7.0, -40.0), "hud": false},
	"cl-quarry": {"at": Vector2(196, 30), "rot": 0.635, "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 7.0, -40.0), "hud": false},
	"cl-ruins": {"at": Vector2(150, -170), "rot": 1.156, "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 7.0, -40.0), "hud": false},
	# Lane mj2 (docs/ART_BIBLE_CEL.md): the Ashlands themselves (b1-land stands in the Meadows below them).
	"cl-ashlands": {"at": Vector2(-30, -150), "rot": -0.12, "hero": Vector3(-1.5, 0, -2.2), "hero_yaw": 0.45, "cam": Vector3(2.2, 2.0, 6.0), "look": Vector3(-0.5, 9.0, -40.0), "hud": false},
	# The pieces drawn in Blender: the tower road's gates, Mirefen's shrine, the Delf's gritstone, a forest gate.
	"gates": {"at": Vector2(0, -108), "hero": Vector3(-1.5, 0, -4), "hero_yaw": PI, "cam": Vector3(3.0, 2.2, 6.0), "look": Vector3(-0.5, 5.0, -40.0), "hud": false},
	"shrine": {"at": Vector2(-90, 156), "hero": Vector3(-1.5, 0, 0), "hero_yaw": PI, "cam": Vector3(2.0, 2.4, 5.0), "look": Vector3(-3, 1.5, -20.0), "hud": false},
	"gate-wood": {"at": Vector2(-44, 11), "rot": 1.37, "hero": Vector3(-1.5, 0, 0), "hero_yaw": PI, "cam": Vector3(2.0, 2.2, 5.0), "look": Vector3(0, 4.0, -40.0), "hud": false},
	"town-market": {"at": Vector2(0, 14), "hero": Vector3(-1.5, 0, 0), "hero_yaw": PI, "cam": Vector3(2.0, 2.6, 5.0), "look": Vector3(0, 3.0, -40.0), "hud": false},
	"town-gate": {"at": Vector2(3, -52), "rot": PI, "hero": Vector3(-1.5, 0, 0), "hero_yaw": 0.0, "cam": Vector3(2.0, 2.8, 6.0), "look": Vector3(0, 3.5, -40.0), "hud": false},
	"town-quay": {"at": Vector2(46, 84), "rot": 0.9, "hero": Vector3(-1.5, 0, 0), "hero_yaw": 0.0, "cam": Vector3(2.0, 2.8, 5.0), "look": Vector3(0, 2.0, -30.0), "hud": false},
	"town-row": {"at": Vector2(20, 30), "rot": -1.2, "hero": Vector3(-1.5, 0, 0), "hero_yaw": 0.0, "cam": Vector3(2.0, 2.6, 5.0), "look": Vector3(0, 3.0, -30.0), "hud": false},
	"town-church": {"at": Vector2(12, 0), "hero": Vector3(-1.5, 0, 0), "hero_yaw": PI, "cam": Vector3(2.0, 2.6, 5.0), "look": Vector3(2.0, 5.0, -16.0), "hud": false},
	"town-keep": {"at": Vector2(-18, 4), "hero": Vector3(-1.5, 0, 0), "hero_yaw": PI, "cam": Vector3(2.0, 2.6, 5.0), "look": Vector3(-3.0, 5.0, -20.0), "hud": false},
	"town-wharf": {"at": Vector2(26, 84), "rot": PI, "hero": Vector3(-1.5, 0, 0), "hero_yaw": 0.0, "cam": Vector3(2.0, 2.6, 3.0), "look": Vector3(0, 3.0, -14.0), "hud": false},
	"wayside": {"at": Vector2(1, -48), "hero": Vector3(-1.5, 0, -3), "hero_yaw": PI, "cam": Vector3(1.0, 2.4, 5.0), "look": Vector3(0, 2.4, -30.0), "hud": false},
	"wood-shrine": {"at": Vector2(-114, 2), "rot": 1.5, "hero": Vector3(-1.5, 0, 0), "hero_yaw": 0.0, "cam": Vector3(1.0, 2.4, 5.0), "look": Vector3(0, 2.0, -30.0), "hud": false},
	"g4a-close-pine": {"at": Vector2(-170, 20), "hero": Vector3(0.0, 0, 9.0), "hero_yaw": PI, "cam": Vector3(0, 2.0, 0), "look": Vector3(0, 2.5, -5), "hud": false, "tree_close": true},
}
var golden := ""
var _g := {}
var _g_ok := 0
var _g_said := false
var _g_foes: Array = []


## Quest bot, `--autoplay=gather --questbot=act1|act2|act3|save [--pick=N]` (see quest_bot notes below).
var questbot := ""
var _qb_pick := 0
var _qb_started := false
var _toffq: RefCounted  # toffq_bot.gd, held so it lives across its awaits


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--questbot="):
			questbot = a.trim_prefix("--questbot=")
		elif a.begins_with("--pick="):
			_qb_pick = int(a.trim_prefix("--pick="))
	agility = "--agility" in OS.get_cmdline_user_args()
	agreal = "--agility-real" in OS.get_cmdline_user_args()
	if "--jump-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/jump_bot.gd") as GDScript).new(self, owner_world)
	if "--build-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/build_bot.gd") as GDScript).new(self, owner_world)  # same start as the jump test
	if "--clan-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/clan_bot.gd") as GDScript).new(self, owner_world)  # same start as the jump test
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--region-test="):
			jumptest = (load("res://scripts/region_bot.gd") as GDScript).new(self, owner_world)
		if a.begins_with("--view-test="):
			jumptest = (load("res://scripts/view_bot.gd") as GDScript).new(self, owner_world)
	if "--ward-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/ward_bot.gd") as GDScript).new(self, owner_world)
	if "--raid-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/raid_bot.gd") as GDScript).new(self, owner_world)  # same start as the jump test
	if "--feud-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/feud_bot.gd") as GDScript).new(self, owner_world)
	if Array(OS.get_cmdline_user_args()).any(func(x: String) -> bool: return x.begins_with("--war-bot=")):
		jumptest = (load("res://scripts/war_online_bot.gd") as GDScript).new(self, owner_world)
	if "--hints-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/hints_bot.gd") as GDScript).new(self, owner_world)
	if "--home-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/home_bot.gd") as GDScript).new(self, owner_world)
	if "--tally-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/tally_bot.gd") as GDScript).new(self, owner_world)
	if "--shots-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/shots_bot.gd") as GDScript).new(self, owner_world)
	if "--delf-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/delf_bot.gd") as GDScript).new(self, owner_world)  # same start as the jump test
	if "--map-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/map_bot.gd") as GDScript).new(self, owner_world)  # same start as the jump test
	if "--cleanse-test" in OS.get_cmdline_user_args():
		jumptest = (load("res://scripts/cleanse_bot.gd") as GDScript).new(self, owner_world)  # same start as the jump test
	if "--find-bot" in OS.get_cmdline_user_args():
		jambot = (load("res://scripts/hall_find_bot.gd") as GDScript).new(self, owner_world)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--facing-test="):
			jumptest = (load("res://scripts/facing_bot.gd") as GDScript).new(self, owner_world, a.trim_prefix("--facing-test="))  # same start as the jump test
		if a.begins_with("--jam-bot="):
			jambot = (load("res://scripts/jamsheed_bot.gd") as GDScript).new(self, owner_world, a.trim_prefix("--jam-bot="))


func _walk_to(target: Vector3, delta: float) -> Vector3:
	var to := target - ow.hero_pos
	to.y = 0
	if ow._stuck > 0.4:
		to = to.rotated(Vector3.UP, 1.3)
		if ow._stuck > 1.5:
			ow._stuck = 0.0
	return to.normalized()


func _bot_dir(delta: float) -> Vector3:
	if jambot != null:
		if Engine.time_scale > 1.5:
			Engine.time_scale = 1.0  # the leap is timed in game time; at 4x it is a frame or two on a slow test machine
		return jambot.dir(delta)
	if questbot != "":
		return Vector3.ZERO
	if ow._bot.begins_with("pvp"):
		return Vector3.ZERO
	if ow._bot == "tour":
		var gate := Vector3(Land.TOWER_GATE.x, 0, Land.TOWER_GATE.y + 2.0)
		if not ow.near.is_empty() and ow.near.type == "tower":
			ow.interaction.interact()
			return Vector3.ZERO
		return _on_way(gate, delta)  # (straight ahead it could stop for good behind a house)

	if not ow._gather.is_empty():
		return Vector3.ZERO
	_bot_wait -= delta
	if _bot_wait > 0.0:
		return Vector3.ZERO
	if _bot_step >= 3:
		var made: Array = []
		for r in Craft.RECIPES:
			if Craft.make(r):
				made.append(r.name)
		ow.interaction._task_talk()
		print("GATHER mats=%s made=%s total_level=%d task=%s" % [Run.data.mats, made, Run.total_level(), Run.data.task.get("foe", "")])
		ow.get_tree().quit()
		return Vector3.ZERO
	var best := {}
	var bd := 9999.0
	for e in ow.ents:
		if e.type == "node" and not e.depleted and Run.skill(Land.NODES[e.node_id].skill) >= int(Land.NODES[e.node_id].level):
			var d: float = (e.pos as Vector3).distance_to(ow.hero_pos)
			if d < bd:
				bd = d
				best = e
	if best.is_empty():
		return _walk_to(ow.hero_pos + Vector3(-30, 0, 0), delta)
	if bd < 2.8:
		ow.near = best
		ow.interaction.interact()
		_bot_step += 1
		_bot_wait = 0.5
		return Vector3.ZERO
	return _on_way(best.pos, delta)


## The gather and tour bots' way: found on a grid of one unit round houses, trees and water, and again every few seconds (the land
## streams in, and nodes run out).
const WAY_ROOM := 25
var _way: Array = []
var _way_to := Vector3.INF
var _way_age := 0.0


func _on_way(goal: Vector3, delta: float) -> Vector3:
	_way_age += delta
	if goal != _way_to or _way_age > 8.0 or ow._stuck > 1.0:
		_way_to = goal
		_way_age = 0.0
		ow._stuck = 0.0
		var a := Vector2i(roundi(ow.hero_pos.x), roundi(ow.hero_pos.z))
		var b := Vector2i(roundi(goal.x), roundi(goal.z))
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(a, Vector2i.ONE).expand(b).grow(WAY_ROOM)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for x in range(grid.region.position.x, grid.region.end.x):
			for z in range(grid.region.position.y, grid.region.end.y):
				if ow.terrain._blocked(Vector3(x, 0, z)):
					grid.set_point_solid(Vector2i(x, z))
		grid.set_point_solid(a, false)
		_way = grid.get_id_path(a, b, true).slice(1)
	# As far along it as this frame's step goes and no further: a slow machine's step is several cells long, and aiming at
	# the next cell alone threw the bot past it and back.
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var step := maxf(ow.mover.SPEED * delta, 0.01)
	while _way.size() > 1 and here.distance_to(_way[0]) < 0.3:
		_way.pop_front()
	var walked := here.distance_to(_way[0]) if not _way.is_empty() else 0.0
	while _way.size() > 1 and ow._stuck == 0.0 and walked + Vector2(_way[0]).distance_to(_way[1]) <= step:
		walked += Vector2(_way[0]).distance_to(_way[1])
		_way.pop_front()
	var to := (Vector2(_way[0]) if not _way.is_empty() else Vector2(goal.x, goal.z)) - here
	return Vector3(to.x, 0, to.y) / maxf(step, to.length())


func golden_begin(shot_name: String) -> void:
	golden = shot_name
	Run.no_save = true
	Run.title_seen = true
	if shot_name == "tower-hall" or shot_name.begins_with("in:"):
		ow._shot_when = "world"
		return
	if shot_name.begins_with("duel-"):
		ow._shot_when = "windup"
		return
	var spot := shot_name.trim_prefix("at:").split_floats(",")  # `--golden=at:x,z,turn`: look at any place from there (degrees; 0 looks north, -z)
	if shot_name.begins_with("at:") and spot.size() == 3:
		_g = {"at": Vector2(spot[0], spot[1]), "rot": deg_to_rad(spot[2]), "hero": Vector3(-1.5, 0, 0), "hero_yaw": PI, "cam": Vector3(2.0, 2.8, 5.0), "look": Vector3(0, 2.0, -14.0), "hud": false}
	elif not GOLDEN.has(shot_name):
		print("GOLDEN unknown ", shot_name)
		return
	Run.data = Run.defaults()
	Run.data.skills_seeded = true
	Run.data.tutorial_done = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--goldequip="):  # debug: what the hero wears in the shot (item ids, comma separated)
			for id in a.trim_prefix("--goldequip=").split(","):
				Run.data.inventory.append(id)
				Run.equip(id)
	if _g.is_empty():
		_g = GOLDEN[shot_name].duplicate()
	var hp := _golden_at(_g, _g.get("hero", Vector3.ZERO), true)
	Run.data.ow_x = hp.x
	Run.data.ow_z = hp.z
	RenderingServer.frame_pre_draw.connect(_golden_cam)


static func _golden_at(spec: Dictionary, off: Vector3, walk: bool) -> Vector3:
	var a: Vector2 = spec.at
	var w := Vector3(a.x, 0, a.y) + Basis(Vector3.UP, float(spec.get("rot", 0.0))) * Vector3(off.x, 0, off.z)
	w.y = (Land.walk_height(w.x, w.z) if walk else Land.height(w.x, w.z)) + (0.0 if walk else off.y)
	return w


func _golden_tick() -> void:
	if _g.is_empty():
		return
	var yaw := float(_g.hero_yaw) + float(_g.get("rot", 0.0))
	ow._leaving = true
	ow.sky._day = GOLDEN_DAY
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):  # the same picture at another time of day, 0 to 1 (0.25 noon, 0.6 dusk, 0.75 night)
			ow.sky._day = float(a.trim_prefix("--hour="))
	ow.hero_pos = _golden_at(_g, _g.get("hero", Vector3.ZERO), true)
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	ow.hero.position = ow.hero_pos
	ow.hero.rotation.y = yaw
	if "--goldhide" in OS.get_cmdline_user_args():  # debug: the same frame without the hero (fighter against ground luminance)
		ow.hero.visible = false
	ow._biome = Land.biome(ow.hero_pos.x, ow.hero_pos.z)
	ow.sky._apply_light(1.0)
	ow.hud.visible = bool(_g.hud)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes="):  # debug: these wild foes stand in a row before the camera, dressed for the region's level
			var names := a.trim_prefix("--foes=").split(",")
			for i in names.size():
				if _g_foes.size() <= i:
					var stand := Node3D.new()
					stand.set_meta(&"dress_first", true)
					ow.add_child(stand)
					var v := FighterVisual.add_foe(stand, names[i], EnemyDef.make_wild(names[i]).look)
					v.position = _golden_at(_g, Vector3((i - (names.size() - 1) * 0.5) * 2.2, 0, -3.5 - 1.2 * (i % 2)), true)
					v.rotation.y = float(_g.get("rot", 0.0)) + PI
					_g_foes.append([v, false])
				if not _g_foes[i][1]:
					_g_foes[i][1] = load("res://land/heal.gd").foe(_g_foes[i][0], Land.calm_level(ow._biome))
	if not _g_said and ow._t > 1.0 and _g_foes.all(func(f: Array) -> bool: return f[1]) and ow.terrain._queue.is_empty() and ow.terrain._job.is_empty():
		_g_ok += 1
		if _g_ok >= 8:
			_g_said = true
			print("GOLDEN ready ", golden)


## Debug (stage R2): the hero's own motion in a golden shot (walk and pace as the mover gives them, or a repeated action); called after
## the process step has stood the hero still.
func golden_pose() -> void:
	if _g.is_empty():
		return
	if Run.args_ask(["--home="]) and ow.hud._scroll_here():  # the town with those who came to live in it (homecoming.gd); one figure a frame
		if ow.slips == null:
			ow.slips = (load("res://scripts/scroll_slips.gd") as GDScript).new(ow)
		ow.slips.look()
	if _g.has("walk"):
		ow.hero.set_walk(float(_g.walk))
		ow.hero.set_pace(float(_g.get("pace", 1.0)))
	if _g.has("play") and fmod(ow._t, 0.9) < get_process_delta_time():
		ow.hero.play(_g.play[0], _g.play[1], _g.play[2])


func _golden_cam() -> void:
	if ow.cam == null or _g.is_empty():
		return
	if _g.get("tree_close", false) and not _g_said:
		# The tree nearest `at` (a gatherable tree's or a scattered one's obstacle disc has radius 0.5 to 1 m); frozen once the golden is ready.
		var best := Vector2.ZERO
		var bd := 1e9
		for ch in ow._chunks.values():
			if _g.has("node"):
				# A gatherable tree of that kind (oak or pine) instead.
				for e in ch.ents:
					if e.type == "node" and e.node_id == _g.node:
						var dn: float = Vector2(e.pos.x, e.pos.z).distance_to(_g.at)
						if dn < bd and dn > 2.0:
							bd = dn
							best = Vector2(e.pos.x, e.pos.z)
				continue
			for ob in ch.obstacles:
				var d: float = Vector2(ob.x, ob.y).distance_to(_g.at)
				if ob.z > 0.4 and ob.z < 0.75 and d < bd and d > 2.0:
					bd = d
					best = Vector2(ob.x, ob.y)
		if bd < 1e8:
			_g.cam = Vector3(0, 2.0, 0)
			_g.tree_at = best
	if _g.has("tree_at"):
		var t: Vector2 = _g.tree_at
		var base := Vector3(t.x, Land.height(t.x, t.y), t.y)
		ow.cam.position = base + Vector3(2.6, 1.7, 4.2)
		ow.cam.look_at(base + Vector3(0, 3.0, 0))
		ow.cam.h_offset = 0.0
		ow.cam.fov = 60.0
		return
	ow.cam.position = _golden_at(_g, _g.cam, false)
	ow.cam.look_at(_golden_at(_g, _g.look, false))
	ow.cam.h_offset = 0.0
	ow.cam.fov = 60.0


## The tower interior (world.gd) calls this from its argument parsing.
static func golden_world(w: Node3D, shot_name: String) -> void:
	Run.no_save = true
	Run.title_seen = true
	Run.data = Run.defaults()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--floor="):
			Run.data.floor = int(a.trim_prefix("--floor="))
	Run.data.tutorial_done = true
	Run.data.in_tower = true
	w._leaving = true
	var st := {"n": 0}
	var spot := shot_name.trim_prefix("in:").split_floats(",")  # `--golden=in:x,z,turn`: anywhere on the floor (degrees; 0 looks at the far gate)
	RenderingServer.frame_pre_draw.connect(func():
		if w.hero == null or w.cam == null:
			return
		w.hero_pos = Vector3(0, 0, -1.5)
		w.hero.position = w.hero_pos
		w.hero.rotation.y = 0.0
		w.hud.visible = false
		w.cam.position = Vector3(0.0, 2.7, 4.3)
		w.cam.look_at(Vector3(0.0, 1.6, -10.0))
		if shot_name.begins_with("in:"):
			w.hero.visible = false
			w.cam.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(spot[2])) * Basis(Vector3.RIGHT, -0.08), Vector3(spot[0], 2.4, spot[1]))
		w.cam.h_offset = 0.0
		st.n += 1
		if st.n == 40:
			print("GOLDEN ready ", shot_name))


## Debug (lane G3): `--g3duel=YAW --at=X,Z --shot=PATH --shot-when=pvp [--g3empty]` starts a real duel on the land at that spot with a
## Field Thrall 3.2 m ahead of the hero (YAW radians; forward is (sin, cos)); the duel takes its usual picture at the enemy's wind-up
## and, with --g3empty, a second one (PATH with _empty before .png) of the same frame with both fighters hidden, for measuring
## fighter against ground luminance.
var _g3_yaw := INF
var _g3_started := false


func _g3_tick() -> void:
	if _g3_yaw == INF:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--g3duel="):
				_g3_yaw = float(a.trim_prefix("--g3duel="))
		if _g3_yaw == INF:
			_g3_yaw = -INF
	if _g3_yaw == -INF or _g3_started or ow._t < 1.5 or not ow.terrain._queue.is_empty() or not ow.terrain._job.is_empty():
		return
	_g3_started = true
	ow.hero_yaw = _g3_yaw
	ow.cam_yaw = _g3_yaw
	ow.hero.rotation.y = _g3_yaw
	var foe := _ar_foe(ow.hero_pos + Vector3(sin(_g3_yaw), 0, cos(_g3_yaw)) * 3.2)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g3with="):  # more foes of the land in that fight (duel_group.gd)
			Run.data.tutorial_done = true  # a save's first fight is one-on-one
			for id in a.trim_prefix("--g3with=").split(",", false):
				var more := _ar_foe(ow.hero_pos + Vector3(sin(_g3_yaw), 0, cos(_g3_yaw)) * 4.0, id)
				more["party"] = foe.id
				ow.ents.append(more)
	ow.mover._update_camera(1.0)
	# Deferred (lane B1): started inside this frame's step, the rest of the step moved the hero again, now in the duel's frame, and it left the picture.
	ow.duels._start_duel.call_deferred(foe)


func _take_shot_if_due() -> void:
	if golden != "":
		_golden_tick()
	_g3_tick()
	if ow._shot_path == "":
		return
	if ow._shot_when == "pvp":
		return
	if ow._shot_when == "players" and ow.hud.screen == "" and ow._t > 3.0:
		ow.hud.open("players")
	if ow._shot_when in ["players", "online"] and ow._t < 4.5:
		return
	if ow._shot_when == "fight":
		for e in ow.ents:
			if e.type == "foe" and e.node != null and ow._t > 0.5:
				ow.hero_pos = e.pos + Vector3(0, 0, 2.2)
				ow._shot_path = ""
				return
		return
	if ow._shot_when in ["skills", "store", "map", "quests", "perks"] and ow.hud.screen == "" and ow._t > 0.4:
		ow.hud.open(ow._shot_when)
	if ow._shot_when == "talk" and ow.hud.screen == "" and ow._t > 0.4:
		ow.hud.talk(Quests.talk("elder"))
		ow.hud._talk.i = 1
	if ow._shot_when == "craft" and ow.hud.screen == "" and ow._t > 0.4:
		ow.hud.open_craft("smithing")
	if ow._t < 1.6:
		return
	var path := ow._shot_path
	ow._shot_path = ""
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	ow.get_viewport().get_texture().get_image().save_png(path)
	ow.get_tree().quit()


## ---- Agility test (tools/check.js scenario `agility`): `--autoplay=gather --agility`. The
## gather bot keeps foes from chasing; the hero then moves by the real movement code (speed
## tiers, sprint, dash) fed with a scripted stick on a cleared lane. Everything is measured in
## game time, one movement slice at a time, so it does not depend on the frame rate. Prints one
## "AGILITY <name> key=value ..." line per measurement and "AGILITY done" at the end.
const AG_PHASES := ["sprint", "stop", "walk", "turn_run", "turn_walk", "turn_sprint60", "turn_sprint120",
	"sprint_slow", "sprint_block", "dash", "dash_wall", "dash_water", "road"]
const AG_TURNS := {
	"turn_run": {"hold": Vector2(0, -1), "hold_t": 0.7, "to": Vector2(1, 0), "deg": 90.0},
	"turn_walk": {"hold": Vector2(0, -0.5), "hold_t": 0.8, "to": Vector2(0.5, 0), "deg": 90.0},
	"turn_sprint60": {"hold": Vector2(0, -1), "hold_t": 1.8, "to": Vector2(0.866, -0.5), "deg": 60.0},
	"turn_sprint120": {"hold": Vector2(0, -1), "hold_t": 1.8, "to": Vector2(0.866, 0.5), "deg": 120.0},
}
const AG_DASH_TRIES := [0.0, 0.10, 0.30, 0.40, 0.80, 1.20, 1.60, 1.85]
const AG_LANE_LEN := 160.0
var agility := false
var _ag_i := -1
var _ag_t := 0.0
var _ag_all := 0.0
var _ag := {}
var _ag_lane := {}
var _ag_wall := Vector3.ZERO
var _ag_wall_on := false


func agility_active() -> bool:
	return agility and ow._bot == "gather"


func _ag_ok(p: Vector3) -> bool:
	if not Land.in_bounds(p.x, p.z) or Vector2(p.x, p.z).distance_to(Land.TOWER) < 45.0:
		return false
	if absf(Vector2(p.x, p.z).distance_to(Land.VILLAGE) - Land.WALL_R) < 3.0:
		return false  # the town wall (Land.wall_hit) is thinner than the 4 u between samples
	return not Land.is_water(p.x, p.z) and Land.road_dist(p.x, p.z) > 6.0


## A straight lane of AG_LANE_LEN units with no water, road, tower or bounds on it (obstacles are
## cleared while testing), nearest the start of the game.
func _ag_find_lane() -> Dictionary:
	var origins: Array = []
	for x in range(-200, 201, 20):
		for z in range(-240, 181, 20):
			origins.append(Vector3(x, 0, z))
	origins.sort_custom(func(a, b): return a.distance_to(Land.START) < b.distance_to(Land.START))
	for o in origins:
		for k in 8:
			var dir := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
			var perp := Vector3(-dir.z, 0, dir.x)
			var good := true
			var s := 0.0
			while s <= AG_LANE_LEN and good:
				var p: Vector3 = o + dir * s
				good = _ag_ok(p) and _ag_ok(p + perp * 3.0) and _ag_ok(p - perp * 3.0)
				s += 4.0
			if good:
				return {"o": o, "d": dir}
	return {}


## Stand at a point (x, z) facing `dir`, camera frozen behind, all movement state cleared.
func _ag_place(pos: Vector3, dir: Vector3) -> void:
	pos.y = Land.walk_height(pos.x, pos.z)
	ow.hero_pos = pos
	var yaw := atan2(-dir.x, -dir.z)
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	ow.look_cool = 1e9
	ow.hero.position = pos
	var m = ow.mover
	m.reset_motion()
	m._pips = m._pip_max
	m._lock = 0.0
	m._end_xz = Vector2(pos.x, pos.z)
	_ag_wall_on = false
	_ag = {"o": pos, "d": dir, "yaw": yaw, "log": []}


func _ag_s() -> float:
	return (ow.hero_pos - (_ag.o as Vector3)).dot(_ag.d)


func _ag_clear_obstacles() -> void:
	for k in ow._chunks:
		ow._chunks[k].obstacles.clear()
		ow._chunks[k].solids.clear()
	if _ag_wall_on:
		var ch: Variant = ow._chunks.get(ow.terrain._chunk_of(_ag_wall))
		if ch != null:
			ch.obstacles.append(Vector3(_ag_wall.x, _ag_wall.z, 0.5))


func _ag_say(name: String, kv: String) -> void:
	print("AGILITY %s %s" % [name, kv])


func _ag_next() -> void:
	_ag_i += 1
	_ag_t = 0.0
	if _ag_i >= AG_PHASES.size():
		print("AGILITY done")
		ow.get_tree().quit()
		return
	var name: String = AG_PHASES[_ag_i]
	var o: Vector3 = _ag_lane.o
	var d: Vector3 = _ag_lane.d
	if name == "stop":
		_ag.release_t = 0.0
		_ag.release_s = _ag_s()
		return
	if name == "road":
		_ag_place(Vector3(0, 0, -25), Vector3(0, 0, -1))
	elif name == "dash_water":
		_ag_place_shore()
	else:
		_ag_place(o, d)
	_ag.name = name
	_ag.max_look = 0.0
	_ag.max_fov = 0.0
	_ag.said = false
	if name == "dash":
		_ag.dashes = []
		_ag.tries = []
		_ag.fl = []
	if name == "dash_wall":
		_ag_wall = ow.hero_pos + d * 2.0
		_ag_wall_on = true


func _ag_place_shore() -> void:
	for a in range(0, 360, 30):
		var dir := Vector3(-cos(deg_to_rad(a)), 0, -sin(deg_to_rad(a)))
		var from := Vector3(Land.LAKE.x, 0, Land.LAKE.y) - dir * 70.0
		var x := 0.0
		while x < 70.0:
			var p: Vector3 = from + dir * x
			if Land.in_bounds(p.x, p.z) and Land.is_water(p.x, p.z):
				var start: Vector3 = from + dir * (x - 2.0)
				if _ag_ok(start) and Land.in_bounds(from.x, from.z):
					_ag_place(start, dir)
					return
				break
			x += 0.5
	_ag_place(_ag_lane.o, _ag_lane.d)


func agility_input(dt: float) -> Vector2:
	if _ag_i < 0:
		Engine.time_scale = 3.0
		_ag_lane = _ag_find_lane()
		if _ag_lane.is_empty():
			print("AGILITY fail no clear lane")
			ow.get_tree().quit()
			return Vector2.ZERO
		_ag_say("lane", "x=%.0f z=%.0f dir=%.2f,%.2f" % [_ag_lane.o.x, _ag_lane.o.z, _ag_lane.d.x, _ag_lane.d.z])
		_ag_next()
	_ag_clear_obstacles()
	_ag_t += dt
	_ag_all += dt
	var m = ow.mover
	var name: String = AG_PHASES[_ag_i] if _ag_i < AG_PHASES.size() else ""
	var out := Vector2.ZERO
	var s := _ag_s() if _ag.has("o") else 0.0
	if name != "":
		_ag.max_look = maxf(float(_ag.get("max_look", 0.0)), m._look.length())
		_ag.max_fov = maxf(float(_ag.get("max_fov", 0.0)), ow.cam.fov)
	match name:
		"sprint":
			out = Vector2(0, -1)
			var ev: Dictionary = _ag
			if not ev.has("t_run") and m._spd >= 9.4:
				ev.t_run = _ag_t
			if not ev.has("t_sprint") and m._sprinting:
				ev.t_sprint = _ag_t
			if not ev.has("t_top") and m._spd >= 12.4:
				ev.t_top = _ag_t
			if not ev.has("t100") and s >= 100.0:
				ev.t100 = _ag_t
			ev.top = maxf(float(ev.get("top", 0.0)), m._spd)
			if s >= 135.0 or _ag_t > 14.0:
				_ag_say("sprint", "run_t=%.2f sprint_t=%.2f top_t=%.2f top=%.2f t100=%.2f dist=%.1f look_max=%.2f fov_max=%.1f" % [
					ev.get("t_run", -1.0), ev.get("t_sprint", -1.0), ev.get("t_top", -1.0), ev.top, ev.get("t100", -1.0), s, ev.max_look, ev.max_fov])
				_ag_next()
		"stop":
			if _ag_t > 2.0 or (m._spd < 0.01 and _ag_t > 0.02):
				_ag_say("stop", "time=%.2f distance=%.2f" % [_ag_t, _ag_s() - float(_ag.release_s)])
				_ag_next()
		"walk":
			out = Vector2(0, -0.7)
			if not _ag.has("t95") and m._spd >= 0.95 * 3.85:
				_ag.t95 = _ag_t
			if _ag_t >= 1.5:
				_ag_say("walk", "stick=0.7 speed=%.2f t95=%.2f look_max=%.2f fov=%.1f" % [m._spd, _ag.get("t95", -1.0), _ag.max_look, ow.cam.fov])
				_ag_next()
		"turn_run", "turn_walk", "turn_sprint60", "turn_sprint120":
			var tt: Dictionary = AG_TURNS[name]
			out = tt.hold
			if _ag_t > float(tt.hold_t):
				if not _ag.has("sw_t"):
					_ag.sw_t = _ag_t
					_ag.sw_spd = m._spd
					_ag.sw_sprint = m._sprinting
					_ag.target = float(_ag.yaw) - deg_to_rad(float(tt.deg))
				out = tt.to
				var el: float = _ag_t - float(_ag.sw_t)
				if not _ag.has("t_yaw") and absf(angle_difference(ow.hero_yaw, float(_ag.target))) < deg_to_rad(2.0):
					_ag.t_yaw = el
				if not _ag.has("t_lost") and not m._sprinting:
					_ag.t_lost = el
				if el >= 0.8:
					var ty: float = _ag.get("t_yaw", -1.0)
					_ag_say(name, "deg=%.0f t_yaw=%.3f rate=%.0f sprint_before=%s sprint_after=%s t_lost=%.3f speed_before=%.2f speed_after=%.2f" % [
						tt.deg, ty, (float(tt.deg) - 2.0) / ty if ty > 0.0 else -1.0, _ag.sw_sprint, m._sprinting, _ag.get("t_lost", -1.0), _ag.sw_spd, m._spd])
					_ag_next()
		"sprint_slow":
			out = Vector2(0, -1)
			if _ag_t > 1.8:
				if not _ag.has("sw_t"):
					_ag.sw_t = _ag_t
					_ag.before = m._sprinting
				out = Vector2(0, -0.7)
				if not _ag.has("t_lost") and not m._sprinting:
					_ag.t_lost = _ag_t - float(_ag.sw_t)
				if _ag_t - float(_ag.sw_t) >= 0.6:
					_ag_say("sprint_slow", "sprint_before=%s sprint_after=%s t_lost=%.3f speed_after=%.2f" % [_ag.before, m._sprinting, _ag.get("t_lost", -1.0), m._spd])
					_ag_next()
		"sprint_block":
			out = Vector2(0, -1)
			if _ag_t > 1.8:
				var ahead: Vector3 = ow.hero_pos + (_ag.d as Vector3) * 4.0
				if not _ag.has("sw_t") and ow._chunks.has(ow.terrain._chunk_of(ahead)):
					_ag.sw_t = _ag_t
					_ag.before = m._sprinting
					_ag.spd_before = m._spd
					_ag_wall = ahead
					_ag_wall_on = true
				if _ag.has("sw_t") and not _ag.has("t_lost") and not m._sprinting:
					_ag.t_lost = _ag_t - float(_ag.sw_t)
				if _ag.has("sw_t") and _ag_t - float(_ag.sw_t) >= 1.0:
					_ag_say("sprint_block", "sprint_before=%s sprint_after=%s t_lost=%.3f speed_before=%.2f speed_after=%.2f stopped_short=%.2f" % [
						_ag.before, m._sprinting, _ag.get("t_lost", -1.0), _ag.spd_before, m._spd, (_ag_wall - (_ag.o as Vector3)).dot(_ag.d) - _ag_s()])
					_ag_wall_on = false
					_ag_next()
		"dash":
			out = Vector2(0, -1)
			var dashing_now: bool = m.dashing()
			# The end of a dash is seen here, one step after it happened.
			if _ag.get("in_dash", false) and not dashing_now:
				var dd: Dictionary = _ag.cur
				dd.dur = float(_ag.prev_t) - float(dd.t0)
				dd.dist = (ow.hero_pos - (dd.p0 as Vector3)).dot(_ag.d)
				dd.pips_after = m._pips
				_ag.dashes.append(dd)
				_ag.in_dash = false
			if dashing_now and _ag.dashes.is_empty():
				_ag.fl.append([m._dash_t, m.dash_iframes()])
			# Tries are timed from 0.5 s into the run, which is when the first dash is made.
			var idx: int = _ag.tries.size()
			if idx < AG_DASH_TRIES.size() and _ag_t - 0.5 >= float(AG_DASH_TRIES[idx]):
				var pb: float = m._pips
				var p0: Vector3 = ow.hero_pos
				var ok: bool = m.try_dash()
				_ag.tries.append([ok, pb])
				if ok:
					_ag.cur = {"t0": _ag_t - dt, "p0": p0, "pips_before": pb}
					_ag.in_dash = true
			_ag.prev_t = _ag_t
			if _ag_t > 2.9:
				var res := ""
				var pr := ""
				for tr in _ag.tries:
					res += "T" if tr[0] else "F"
					pr += "%.2f," % tr[1]
				var lt := 0.0
				var ff := -1.0
				for f in _ag.fl:
					if f[1]:
						lt = maxf(lt, float(f[0]))
					elif ff < 0.0:
						ff = float(f[0])
				var d1: Dictionary = _ag.dashes[0] if not _ag.dashes.is_empty() else {}
				_ag_say("dash", "n=%d tries=%s pips_at_try=%s dist=%.2f dur=%.3f pips_before=%.2f pips_after=%.2f iframe_last=%.3f iframe_off=%.3f fov_max=%.1f" % [
					_ag.dashes.size(), res, pr, d1.get("dist", -1.0), d1.get("dur", -1.0), d1.get("pips_before", -1.0), d1.get("pips_after", -1.0), lt, ff, _ag.max_fov])
				for q in _ag.dashes.size():
					_ag_say("dash_each", "i=%d dist=%.2f dur=%.3f" % [q, _ag.dashes[q].dist, _ag.dashes[q].dur])
				_ag_next()
		"dash_wall", "dash_water":
			var wall_ready: bool = name == "dash_water" or ow._chunks.has(ow.terrain._chunk_of(_ag_wall))
			if not _ag.has("tried") and _ag_t > 0.3 and wall_ready:
				_ag.tried = true
				_ag.p0 = ow.hero_pos
				_ag.ok = m.try_dash()
			if _ag.has("tried") and not m.dashing() and _ag_t > 0.6:
				var dist: float = (ow.hero_pos - (_ag.p0 as Vector3)).length()
				var bad: bool = ow.terrain._blocked(ow.hero_pos)
				var in_water := Land.is_water(ow.hero_pos.x, ow.hero_pos.z)
				_ag_say(name, "started=%s dist=%.2f stopped=%s hero_blocked=%s in_water=%s" % [_ag.ok, dist, m.dash_stopped, bad, in_water])
				_ag_wall_on = false
				_ag_next()
		"road":
			out = Vector2(0, -1)
			if not _ag.has("run") and _ag_t >= 0.9:
				_ag.run = m._spd
			if s >= 100.0 or _ag_t > 9.0:
				_ag_say("road", "run=%.2f sprint=%.2f sprinting=%s t=%.2f" % [_ag.get("run", -1.0), m._spd, m._sprinting, _ag_t])
				_ag_next()
	return out


## ---- Real-path movement test (tools/check.js scenario `agility-real`): `--autoplay=gather
## --agility-real`. The land keeps all its obstacles. The game's own movement (_move_hero: the safety
## net, slicing, _try_move, the dash) is stepped by hand in slices of 1/60, 1/30 and 1/20 s, so the
## numbers are game time and do not depend on how fast the machine draws. Prints "AGREAL <name> k=v".
const AR_FPS := [60, 30, 20]
var agreal := false
var jumptest: RefCounted = null  # jump_bot.gd, `--jump-test` (or build_bot.gd, `--build-test`)
var jambot: RefCounted = null  # jamsheed_bot.gd, `--jam-bot=MODE`
var _ar_on := false
var _ar_in := false
var _ar_surr := false
var _ar_clock := 0.0
var _ar_started := false


func agreal_intercept(delta: float) -> bool:
	if _ar_on and not _ar_in:
		ow._t -= delta  # the frame's own time is not ours: the test keeps its own clock
		return true
	return false


func agreal_hold() -> bool:
	return _ar_on and not _ar_surr


func _process(_delta: float) -> void:
	if questbot != "":
		if not _qb_started and ow.hero != null and ow.hud != null and ow.duel == null:
			_qb_started = true
			ow.started = true
			Run.title_seen = true
			if questbot == "save":
				_qs_main()
			elif questbot == "touch":
				_qt_main()
			elif questbot == "act2":
				_q2_main()
			elif questbot == "act3":
				_q3_main()
			elif questbot in ["toff", "strid", "salt", "city", "brim", "cove", "edge", "nab", "road", "odd", "neil", "elf", "union", "home", "charter", "towns", "sign", "fights", "lido", "wharf", "feud", "harry"]:
				_toffq = (load("res://scripts/toffq_bot.gd") as GDScript).new(self, ow)
				_toffq.set_name = questbot
				_toffq.run()
			elif questbot == "loot":
				_lt_main()
			elif questbot.begins_with("loot-shot-"):
				_lt_shot(questbot.trim_prefix("loot-shot-"))
			elif questbot.begins_with("shot-"):
				_qshot_main(questbot.trim_prefix("shot-"))
			else:
				_qb_main()
		qb_poll()
		return
	if agreal and not _ar_started and ow.hero != null and ow.started and ow.hud != null and ow.duel == null:
		_ar_started = true
		_ar_on = true
		_ar_main()
	if jumptest != null and not _ar_started and ow.hero != null and ow.started and ow.hud != null and ow.duel == null:
		_ar_started = true
		_ar_on = true
		jumptest.run()


func _ar_say(name: String, kv: String) -> void:
	print("AGREAL %s %s" % [name, kv])


func _ar_frame() -> void:
	await ow.get_tree().process_frame


## One slice of the real movement code with this stick.
func _ar_step(dt: float, stick: Vector2, surroundings := false) -> void:
	ow._t += dt
	_ar_clock += dt
	ow.stick = stick
	var keep := ow._bot
	ow._bot = ""
	_ar_in = true
	ow.mover._move_hero(dt)
	_ar_in = false
	ow._bot = keep
	if surroundings:
		_ar_surr = true
		ow.interaction._check_surroundings(dt)
		_ar_surr = false
	ow.stick = Vector2.ZERO


## Run for `seconds` of game time in slices of 1/fps. until is an optional Callable returning
## true to stop early; returns the game time used.
func _ar_run(seconds: float, fps: int, stick: Vector2, until := Callable(), surroundings := false) -> float:
	var dt := 1.0 / fps
	var t := 0.0
	var n := 0
	while t < seconds - 1e-6:
		_ar_step(dt, stick, surroundings)
		t += dt
		n += 1
		if until.is_valid() and until.call():
			break
		if ow.duel != null:
			break
		if n % 90 == 0:
			await _ar_frame()
	return t


func _ar_get(obj: Object, prop: String, fallback: Variant) -> Variant:
	var v: Variant = obj.get(prop)
	return fallback if v == null else v


func _ar_unstuck() -> int:
	return int(_ar_get(ow.mover, "unstuck_count", 0))


func _ar_ready(p: Vector3) -> void:
	# Let the land stream in around p by the game's own path (frames), as it does in play.
	var guard := 0
	ow.terrain._update_chunks()
	while guard < 900:
		var c: Vector2i = ow.terrain._chunk_of(p)
		var ok := true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if not ow._chunks.has(c + Vector2i(dx, dz)):
					ok = false
		if ok:
			return
		guard += 1
		await _ar_frame()


func _ar_put(p: Vector3, yaw := 0.0) -> void:
	p.y = Land.walk_height(p.x, p.z)
	ow.hero_pos = p
	ow.hero_yaw = yaw
	ow.cam_yaw = yaw
	ow.look_cool = 1e9
	ow.hero.position = p
	ow.mover.reset_motion()
	ow.mover._pips = ow.mover._pip_max
	ow.mover._lock = 0.0
	ow.mover._end_xz = Vector2(p.x, p.z)
	ow.mover._on = false
	ow.mover._feet = p.y
	ow._last_safe = p
	ow._gather = {}


func _ar_obstacles(near: Vector3, radius: float) -> Array:
	var out: Array = []
	for k in ow._chunks:
		for o in ow._chunks[k].obstacles:
			if Vector2(o.x - near.x, o.y - near.z).length() < radius:
				out.append({"chunk": ow._chunks[k], "o": o})
		# The solids (solids.gd) as the circle round them: a rock by its radius, a detached house as 4.4.
		for s in ow._chunks[k].solids:
			if Vector2(s[0] - near.x, s[1] - near.z).length() < radius:
				var r: float = s[4] - 0.3 if s[5] == 0.0 else (4.4 if absf(s[4] - 3.8) < 0.01 and absf(s[5] - 3.3) < 0.01 else s[9])
				out.append({"chunk": ow._chunks[k], "o": Vector3(s[0], s[1], r), "s": s})
	return out


func _ar_free_disc(p: Vector3, r: float) -> bool:
	for i in 12:
		var a := TAU * i / 12.0
		if not ow.mover.is_free(p + Vector3(cos(a) * r, 0, sin(a) * r)):
			return false
	return ow.mover.is_free(p)


## A straight lane, nothing on it, 40 u long and 3 u each side, nearest the start.
func _ar_lane() -> Dictionary:
	var origins: Array = []
	for x in range(-60, 61, 10):
		for z in range(0, 90, 10):
			origins.append(Vector3(x, 0, z))
	origins.sort_custom(func(a, b): return a.distance_to(Land.START) < b.distance_to(Land.START))
	for o in origins:
		for k in 8:
			var dir := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
			var good := true
			var q := 0.0
			while q <= 40.0 and good:
				good = _ar_free_disc(o + dir * q, 2.5) and _ag_ok(o + dir * q)
				q += 2.0
			if good:
				return {"o": o, "d": dir}
	return {}


func _ar_main() -> void:
	Engine.time_scale = 1.0
	for sk in Craft.COMBAT:
		Run.data.skills[sk] = Craft.xp_for(45)
	await _ar_ready(ow.hero_pos)
	await _ar_frame()
	var lane := _ar_lane()
	if lane.is_empty():
		print("AGREAL fail no free lane")
		ow.get_tree().quit()
		return
	_ar_say("lane", "x=%.0f z=%.0f dir=%.2f,%.2f" % [lane.o.x, lane.o.z, lane.d.x, lane.d.z])
	await _ar_trap(lane)
	await _ar_slide()
	await _ar_dash_obstacle(lane)
	await _ar_manual(lane)
	await _ar_xp(lane)
	await _ar_duels()
	await _ar_iframes(lane)
	await _ar_tower()
	print("AGREAL done")
	ow.get_tree().quit()


## Findings 1: put the hero in a tree, a rock and a house; the net must get it out within 1 s.
func _ar_trap(lane: Dictionary) -> void:
	var here: Vector2i = ow.terrain._chunk_of(Land.START)
	var cand := {"tree": null, "rock": null, "house": null}
	for e in _ar_obstacles(Land.START, 70.0):
		var o: Vector3 = e.o
		var k: Vector2i = ow.terrain._chunk_of(Vector3(o.x, 0, o.y))
		if absi(k.x - here.x) > 1 or absi(k.y - here.y) > 1:
			continue
		var kind := ""
		if o.z <= 0.8:
			kind = "tree"
		elif o.z >= 1.1 and o.z <= 2.0:
			kind = "rock"
		elif absf(o.z - 4.4) < 0.05:
			kind = "house"
		if kind != "" and cand[kind] == null and ow.mover.is_free(Vector3(o.x + o.z + 1.0, 0, o.y)):
			cand[kind] = o
	for kind in ["tree", "rock", "house"]:
		for fps in AR_FPS:
			if cand[kind] == null:
				_ar_say("trap", "kind=%s fps=%d missing=true" % [kind, fps])
				continue
			var o: Vector3 = cand[kind]
			await _ar_trap_case(kind, fps, Vector3(o.x, 0, o.y), "")


func _ar_trap_case(kind: String, fps: int, p: Vector3, extra: String) -> void:
	ow.hero_pos = p
	await _ar_ready(p)
	_ar_put(p)
	ow._last_safe = p  # as the game leaves it after a duel: the same blocked spot
	var c0 := _ar_unstuck()
	var blocked0: bool = ow.terrain._blocked(ow.hero_pos)
	var t := await _ar_run(1.0, fps, Vector2.ZERO, func(): return not ow.terrain._blocked(ow.hero_pos))
	var free: bool = not ow.terrain._blocked(ow.hero_pos)
	_ar_say("trap", "kind=%s fps=%d start_blocked=%s free=%s t=%.3f unstuck=%d moved=%.1f%s" % [
		kind, fps, blocked0, free, t, _ar_unstuck() - c0, (ow.hero_pos - p).length(), extra])


func _ar_tower() -> void:
	var p := Vector3(Land.TOWER.x, 0, Land.TOWER.y + 12.0)
	ow.hero_pos = p
	ow.terrain._update_chunks()
	for fps in AR_FPS:
		await _ar_trap_case("tower", fps, p, "")
	_ar_put(Land.START)
	ow.terrain._update_chunks()


## Finding 2: a slide along a house wall keeps its speed (1.0 s from rest, stick 0.7).
func _ar_slide() -> void:
	var here: Vector2i = ow.terrain._chunk_of(Land.START)
	var houses: Array = []
	for e in _ar_obstacles(Land.START, 70.0):
		var o: Vector3 = e.o
		var k: Vector2i = ow.terrain._chunk_of(Vector3(o.x, 0, o.y))
		if absf(o.z - 4.4) < 0.05 and absi(k.x - here.x) <= 1 and absi(k.y - here.y) <= 1:
			houses.append(e)
	for deg in [45, 60]:
		var sa := sin(deg_to_rad(deg))
		var ca := cos(deg_to_rad(deg))
		var stick := Vector2(sa, -ca) * 0.7
		for fps in AR_FPS:
			var ratio := -1.0
			var wall_d := -1.0
			var open_d := -1.0
			for h in houses:
				var o: Vector3 = h.o
				# Beside a gable wall, walking along it and into it: the house's own turn is the view's.
				var turn := atan2(float(h.s[3]), float(h.s[2]))
				var side := Basis(Vector3.UP, turn)
				var start: Vector3 = Vector3(o.x, 0, o.y) + side * Vector3(-float(h.s[4]) - 0.03, 0, 1.6)
				if not ow.mover.is_free(start) or not ow.mover.is_free(start + side * Vector3(0, 0, -3.0)):
					continue
				var chunk: Dictionary = h.chunk
				chunk.solids.erase(h.s)
				_ar_put(start, turn)
				ow.hero_yaw = turn + atan2(-stick.x, -stick.y)
				await _ar_run(1.0, fps, stick)
				open_d = (ow.hero_pos - start).length()
				chunk.solids.append(h.s)
				_ar_put(start, turn)
				ow.hero_yaw = turn + atan2(-stick.x, -stick.y)
				await _ar_run(1.0, fps, stick)
				wall_d = (ow.hero_pos - start).length()
				ratio = wall_d / open_d if open_d > 0.1 else -1.0
				if open_d > 2.0:
					break
			_ar_say("slide", "deg=%d fps=%d open=%.2f wall=%.2f ratio=%.3f" % [deg, fps, open_d, wall_d, ratio])


## Finding 3: dashes at an obstacle 0.3, 0.6, 1.0 and 3 u ahead.
func _ar_dash_obstacle(lane: Dictionary) -> void:
	var d: Vector3 = lane.d
	var m = ow.mover
	for fps in AR_FPS:
		for dist in [0.3, 0.6, 1.0, 3.0]:
			var o: Vector3 = lane.o
			_ar_put(o, atan2(-d.x, -d.z))
			m._pips = 2.0
			var wall: Vector3 = o + d * (float(dist) + 0.5 + 0.35)
			var chunk: Dictionary = ow._chunks.get(ow.terrain._chunk_of(wall), {})
			if chunk.is_empty():
				_ar_say("dash_obstacle", "dist=%.1f fps=%d missing=true" % [dist, fps])
				continue
			var ob := Vector3(wall.x, wall.z, 0.5)
			chunk.obstacles.append(ob)
			var before: float = m.dash_pips()
			var ok: bool = m.try_dash()
			var t := await _ar_run(0.6, fps, Vector2.ZERO)
			var moved := (ow.hero_pos - o).dot(d)
			var inside: bool = ow.terrain._blocked(ow.hero_pos)
			var after: float = m.dash_pips()
			chunk.obstacles.erase(ob)
			_ar_say("dash_obstacle", "dist=%.1f fps=%d started=%s moved=%.2f pips_before=%.2f pips_after=%.2f t=%.2f inside=%s" % [
				dist, fps, ok, moved, before, after, t, inside])


## Manual Unstuck: moves, cooldown, and the refusals.
func _ar_manual(lane: Dictionary) -> void:
	var m = ow.mover
	if not m.has_method("manual_unstuck"):
		_ar_say("manual", "missing=true")
		return
	var d: Vector3 = lane.d
	var o: Vector3 = lane.o
	var far := o + d * 30.0
	_ar_put(far)
	ow._last_safe = o + d * 20.0
	ow.duels.last_fight_t = -99.0
	ow.duels._pvp_pending = "x"
	var r_pvp: Dictionary = m.manual_unstuck()
	ow.duels._pvp_pending = ""
	ow.duels.last_fight_t = ow._t - 1.0
	var r_fight: Dictionary = m.manual_unstuck()
	ow.duels.last_fight_t = -99.0
	var foe := _ar_foe(far + d * 5.0)
	ow.ents.append(foe)
	var r_foe: Dictionary = m.manual_unstuck()
	ow.ents.erase(foe)
	(foe.node as Node).queue_free()
	var at0 := ow.hero_pos
	var c0 := _ar_unstuck()
	var r1: Dictionary = m.manual_unstuck()
	var moved1 := (ow.hero_pos - at0).length()
	await _ar_run(0.5, 30, Vector2.ZERO)
	var at1 := ow.hero_pos
	var r2: Dictionary = m.manual_unstuck()
	await _ar_run(9.0, 30, Vector2.ZERO)
	var r3: Dictionary = m.manual_unstuck()
	await _ar_run(0.6, 30, Vector2.ZERO)
	var at2 := ow.hero_pos
	var r4: Dictionary = m.manual_unstuck()
	var moved4 := (ow.hero_pos - at2).length()
	_ar_say("manual", "refuse_pvp=%s refuse_fight=%s refuse_foe=%s first_ok=%s moved=%.1f free=%s count=%d second_ok=%s at_9_5=%s at_10_1=%s moved_again=%.1f free_again=%s" % [
		not r_pvp.ok, not r_fight.ok, not r_foe.ok, r1.ok, moved1, not ow.terrain._blocked(at1), _ar_unstuck() - c0, r2.ok, r3.ok, r4.ok, moved4, not ow.terrain._blocked(ow.hero_pos)])


func _ar_foe(pos: Vector3, id := "") -> Dictionary:
	var wild := "thrall" if id == "" else id
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g3foe=") and id == "":  # debug (lane B1): which land foe the --g3duel fight is against
			wild = a.trim_prefix("--g3foe=")
	var v := FighterVisual.add_foe(ow, wild, EnemyDef.make_wild(wild).look)
	pos.y = Land.walk_height(pos.x, pos.z)
	v.position = pos
	return {"id": "agreal_foe" + id, "type": "foe", "kind": "wild", "wild": wild, "biome": "hearthvale", "pos": pos, "home": pos + Vector3(40, 0, 0),
		"node": v, "label": "Test", "height": 2.4}


func _ar_wait_duel() -> void:
	var guard := 0
	while ow.duel != null and guard < 6000:
		guard += 1
		await _ar_frame()
	await _ar_frame()


## Finding 1(b): a duel that ends with the hero on the stand point inside an obstacle. The land now always picks a clear
## place to fight (duel_stage.gd _clearing), so for the third fight, "pushed", the running duel is moved onto the house.
func _ar_duels() -> void:
	var here: Vector2i = ow.terrain._chunk_of(Land.START)
	var picks: Array = []
	for e in _ar_obstacles(Land.START, 70.0):
		var o: Vector3 = e.o
		var k: Vector2i = ow.terrain._chunk_of(Vector3(o.x, 0, o.y))
		if absi(k.x - here.x) <= 1 and absi(k.y - here.y) <= 1:
			picks.append(o)
	var has_tree := false
	for o in picks:
		has_tree = has_tree or float(o.z) <= 0.8
	if not has_tree:
		# The town wall and the canal keep scatter off the ring round the start: take a tree at the forest edge instead.
		var edge := Vector3(-66, 0, 2)
		_ar_put(edge)
		await _ar_ready(edge)
		for e in _ar_obstacles(edge, 30.0):
			picks.append(e.o)
	var want := {"tree": [0.0, 0.8], "house": [4.35, 4.45], "pushed": [4.35, 4.45]}
	for kind in ["tree", "house", "pushed"]:
		var o_found = null
		var h_found = null
		var f_found = null
		for o in picks:
			if o.z < want[kind][0] or o.z > want[kind][1]:
				continue
			var gap := 3.0 if kind == "tree" else 16.0
			for a in 8:
				var dir := Vector3(cos(a * PI / 4.0), 0, sin(a * PI / 4.0))
				var b := Basis.looking_at(dir, Vector3.UP)
				var mid := Vector3(o.x, 0, o.y) - b * Vector3(-1.2, 0, 2.0)
				var hp := mid - dir * gap * 0.5
				if ow.mover.is_free(hp):
					o_found = o
					h_found = hp
					f_found = mid + dir * gap * 0.5
					break
			if o_found != null:
				break
		if o_found == null:
			_ar_say("duel", "kind=%s missing=true" % kind)
			continue
		await _ar_ready(h_found)
		_ar_put(h_found)
		var foe := _ar_foe(f_found)
		var c0 := _ar_unstuck()
		ow.duels._start_duel(foe)
		if kind == "pushed" and ow.duel != null:
			await _ar_frame()
			var by: Vector3 = Vector3(o_found.x, 0, o_found.y) - ow.hero.global_position
			ow.duel.global_position += Vector3(by.x, 0, by.z)
		await _ar_wait_duel()
		var saved := Vector3(float(Run.data.ow_x), 0, float(Run.data.ow_z))
		var at_start: bool = ow.hero_pos.distance_to(Land.START) < 1.0
		_ar_say("duel", "kind=%s hero_blocked=%s saved_blocked=%s at_start=%s unstuck=%d stand_dist=%.1f" % [
			kind, ow.terrain._blocked(ow.hero_pos), ow.terrain._blocked(saved), at_start, _ar_unstuck() - c0,
			ow.hero_pos.distance_to(Vector3(o_found.x, 0, o_found.y))])
		if is_instance_valid(foe.node):
			(foe.node as Node).queue_free()
		Engine.time_scale = 1.0
		_ar_put(Land.START)
		await _ar_ready(Land.START)


## Finding 4: no duel in the first 0.18 s of a dash through a foe's trigger; one after.
func _ar_iframes(lane: Dictionary) -> void:
	var d: Vector3 = lane.d
	var o: Vector3 = lane.o
	var m = ow.mover
	for fps in [30, 60]:
		_ar_put(o, atan2(-d.x, -d.z))
		var foe := _ar_foe(o + d * 4.0)
		ow.ents.append(foe)
		var keep := ow._bot
		ow._bot = "agreal"
		var ok: bool = m.try_dash()
		var t := 0.0
		var started := -1.0
		var dt: float = 1.0 / float(fps)
		while t < 1.0 and ow.duel == null:
			_ar_step(dt, Vector2.ZERO, true)
			t += dt
		if ow.duel != null:
			started = t
		var rest := ow.duel != null
		ow._bot = keep
		ow.ents.erase(foe)
		_ar_say("iframes", "fps=%d dash_ok=%s duel_at=%.3f" % [fps, ok, started])
		await _ar_wait_duel()
		if is_instance_valid(foe.node):
			(foe.node as Node).queue_free()
		Engine.time_scale = 1.0
		_ar_put(o, atan2(-d.x, -d.z))


## Agility XP per second (0.2 XP per unit counted) walking, running, sprinting on the road and
## spamming dashes. The cap is the old run speed: 8.5 u/s = 1.7 XP/s.
func _ar_xp(lane: Dictionary) -> void:
	var d: Vector3 = lane.d
	var m = ow.mover
	var out := {}
	for case in ["walk", "run", "sprint_road", "dash_spam"]:
		if case == "sprint_road":
			_ar_put(Vector3(0, 0, -25), Vector3(0, 0, -1).angle_to(Vector3.FORWARD))
			ow.hero_yaw = 0.0
		else:
			_ar_put(lane.o, atan2(-d.x, -d.z))
		var stick := Vector2.ZERO
		var secs := 5.0
		match case:
			"walk": stick = Vector2(0, -0.5)
			"run": stick = Vector2(0, -0.9)
			"sprint_road":
				stick = Vector2(0, -1.0)
				secs = 7.0
		if case != "sprint_road":
			# The stick is relative to the camera, which _ar_put turned to face the lane.
			pass
		var x0: float = float(_ar_get(m, "xp_dist", 0.0))
		if case == "dash_spam":
			var t := 0.0
			while t < secs:
				m._pips = m._pip_max
				m._lock = 0.0
				m.try_dash()
				t += await _ar_run(0.4, 30, Vector2.ZERO)
		else:
			await _ar_run(secs, 30, stick)
		out[case] = (float(_ar_get(m, "xp_dist", 0.0)) - x0) * 0.2 / secs
	_ar_say("xp", "walk=%.2f run=%.2f sprint_road=%.2f dash_spam=%.2f" % [out.walk, out.run, out.sprint_road, out.dash_spam])


# ================================================================ quest bot
## `--autoplay=gather --questbot=act1` plays Act 1 from a fresh save through the real hooks: it stands the hero
## beside each NPC or place (debug shortcut for travel time), presses E (Overworld.interact) and taps through the
## real dialogue boxes, takes `--pick`th choice at each choice, starts the duels itself with the real
## Duel and Quests.on_kill hooks, and (tower part, world_bot.gd) takes the relic and beats the Cinder Warden.
## Shortcuts: travel, combat skills at 45, raw materials for the bring steps (gathering is the `gather` scenario's
## business). It prints QUEST lines (start, step, done), CHECK and TEXT lines, and ACT1 DONE or ACT1 FAIL.
## `--questbot=save` loads whatever save the page has (a fixture) and prints QSAVE lines, see _qs_main.

static func qb_fail(msg: String) -> void:
	Engine.set_meta("qb_fails", int(Engine.get_meta("qb_fails", 0)) + 1)
	print("ACT1 FAIL %s" % msg)


static func qb_check(ok: bool, what: String) -> void:
	if ok:
		print("CHECK ok %s" % what)
	else:
		qb_fail("check: " + what)


## Print one line for every change in any quest's saved state since the last call.
static func qb_poll() -> void:
	var snap: Dictionary = Engine.get_meta("qb_snap", {})
	var t := (Time.get_ticks_msec() - int(Engine.get_meta("qb_t0", Time.get_ticks_msec()))) / 1000
	for id in Quests.ids():
		var st: Dictionary = Run.data.quests.get(id, {})
		var key := "" if st.is_empty() else "%d,%d,%s" % [int(st.step), int(st.count), str(st.done)]
		if snap.get(id, "") == key:
			continue
		var old: String = snap.get(id, "")
		snap[id] = key
		if st.is_empty():
			continue
		if old == "":
			print("QUEST start %s t=%d" % [id, t])
		if st.done:
			print("QUEST done %s t=%d" % [id, t])
		else:
			var steps: Array = Quests.QUESTS[id].steps
			var cur := int(st.step)
			if old == "" or int(old.split(",")[0]) != cur:
				print("QUEST step %s %d/%d %s t=%d" % [id, cur + 1, steps.size(), steps[cur].text.left(60), t])
	Engine.set_meta("qb_snap", snap)


func _qb_rows(text: String, size_px: int, width: float) -> int:
	return ow.hud.rows_for(text, size_px, width)


func _qb_lines_of(v: Variant) -> Array:
	var out: Array = []
	if v is String:
		if v != "":
			out.append(v)
	elif v is Array:
		for x in v:
			out.append_array(_qb_lines_of(x))
	elif v is Dictionary:
		for pair in v.get("if", []):
			out.append_array(_qb_lines_of(pair[1]))
		out.append_array(_qb_lines_of(v.get("else", "")))
	return out


func _qb_text_fail(kind: String, text: String, detail: String) -> void:
	qb_fail("TEXT overflow %s (%s): %s" % [kind, detail, text.left(70)])


func _qb_check_line(text: String, with_choices: bool, kind := "talk") -> void:
	var rows := _qb_rows(text, 22, ow.hud.talk_width(with_choices))
	var limit := 5
	if rows > limit:
		_qb_text_fail(kind, text, "%d rows, limit %d" % [rows, limit])


## Every line of Act 1 data measured against its box, whichever variant is shown.
func _qb_audit() -> void:
	var hud: WorldHud = ow.hud
	var n := 0
	var jw := hud._panel().size.x - 88.0
	Quests.act3(true)
	for id in Quests.ids():
		var q: Dictionary = Quests.QUESTS[id]
		for l in _qb_lines_of(q.get("offer", [])) + _qb_lines_of(q.get("finish", [])):
			_qb_check_line(l, false, "%s offer/finish" % id)
			n += 1
		for lab in [q.get("accept", "I will do it."), q.get("decline", "Not now.")]:
			if hud.text_width(lab, 19) > 426.0:
				_qb_text_fail("choice", lab, id)
		var j := Quests.journal_text(id)
		if _qb_rows(j, 17, jw) > 3:
			_qb_text_fail("journal", j, id)
		for st in q.steps:
			var tr: String = "%s: %s" % [q.name, st.get("track", st.text)]
			if hud.text_width(tr, 15) > 520.0:
				_qb_text_fail("tracker", tr, id)
			if _qb_rows(st.text, 17, jw) > 3:
				_qb_text_fail("step", st.text, id)
			for l in _qb_lines_of(st.get("say", [])):
				_qb_check_line(l, st.do == "choose", "%s say" % id)
				n += 1
			for c in st.get("choices", []):
				if hud.text_width(c[0], 19) > 426.0:
					_qb_text_fail("choice", c[0], id)
			for k in st.get("reply", {}):
				for l in _qb_lines_of(st.reply[k]):
					_qb_check_line(l, false, "%s reply" % id)
					n += 1
	var act3 := {"idle": Quests.opt(Quests.ACT3, "idle"), "barks": Quests.opt(Quests.ACT3, "barks"), "lore": Quests.opt(Quests.ACT3, "lore")}
	var ends := Quests.opt(Quests.ACT3, "endings")
	for k in ends:
		for part in ["say", "after"]:
			for l in _qb_lines_of(ends[k].get(part, [])):
				if _qb_rows(l, 22, 716.0) > 3:
					_qb_text_fail("caption", l, "ending %s %s" % [k, part])
				n += 1
	for tbl in [Story.Act1, Story.Act2, Story.Side, Story.Cast, act3] + Quests.EAST.map(func(f: String) -> Dictionary: return {"idle": Quests.opt(f, "idle")}):
		for npc in tbl.idle:
			for l in _qb_lines_of(tbl.idle[npc]):
				_qb_check_line(l, false, "idle " + npc)
				n += 1
		for nm in tbl.barks:
			for m in tbl.barks[nm]:
				for l in _qb_lines_of(tbl.barks[nm][m]):
					if l.length() > 60:
						_qb_text_fail("bark", l, nm)
					n += 1
		for lid in tbl.lore:
			if _qb_rows(tbl.lore[lid].text, 17, jw) > 3:
				_qb_text_fail("lore", tbl.lore[lid].text, lid)
	print("TEXT audited %d lines" % n)


## Quest strings that reach the caption box (Run.captions) or the story's slip (Run.tale).
func _qb_caption_scan() -> void:
	var seen: Dictionary = Engine.get_meta("qb_cap", {})
	var all: Array = Run.captions + Run.tale
	if ow.hud._caption != "":
		all.append(ow.hud._caption)
	for c in all:
		if seen.has(c):
			continue
		seen[c] = true
		var rows := _qb_rows(c, 22, 716.0)
		if rows > 3:
			_qb_text_fail("caption", c, "%d rows at 716 px" % rows)
	Engine.set_meta("qb_cap", seen)


func _qb_frames(n: int) -> void:
	for i in n:
		await _ar_frame()
		_qb_caption_scan()


func _qb_pos(id: String) -> Vector3:
	if id == "villager" and not ow._walkers.is_empty():
		var w: Dictionary = ow._walkers[0]
		return Vector3(w.pos.x, 0, w.pos.z)
	for pl in Land.PLACES:
		if pl.id == id:
			return Vector3(pl.pos.x, 0, pl.pos.y)
	return Vector3(62, 0, -8) if id == "harry" else Vector3.ZERO  # his cart is no place of the land's own


## Stand the hero beside a place or NPC until the game itself says it is the nearest thing (so the real
## prompt and hooks apply).
func _qb_stand(id: String) -> bool:
	if id == "villager" and not ow._walkers.is_empty():
		# The villager wanders: go to wherever it is now, and ask again if it has moved on.
		for t in 8:
			var w: Dictionary = ow._walkers[0]
			var wc := Vector3(w.pos.x, 0, w.pos.z)
			for k in 4:
				var at := wc + Vector3(cos(k * TAU / 4.0), 0, sin(k * TAU / 4.0)) * 1.5
				if t > 0 and not ow.mover.is_free(at):
					continue
				_ar_put(at)
				if t == 0:
					await _ar_ready(at)
				await _qb_frames(1)
				if ow.near.get("id", "") == "villager":
					return true
	var c := _qb_pos(id)
	_ar_put(c)
	await _ar_ready(c)
	# Free ground within reach of the thing, nearest first, starting on the village side (where the road is).
	var toward := atan2(Land.VILLAGE.y - c.z, Land.VILLAGE.x - c.x)
	var tried := 0
	for r in [1.4, 1.8, 2.2, 2.6, 2.9]:
		for k in 16:
			var a := toward + TAU * k / 16.0
			var at: Vector3 = c + Vector3(cos(a) * r, 0, sin(a) * r)
			if not ow.mover.is_free(at):
				continue
			tried += 1
			_ar_put(at)
			await _qb_frames(3)
			if ow.near.get("id", "") == id:
				return true
			if tried >= 4:
				break
		if tried >= 4:
			break
	var around: Array = []
	for e in ow.ents:
		var d: float = Vector2(e.pos.x - ow.hero_pos.x, e.pos.z - ow.hero_pos.z).length()
		if d < 12.0:
			around.append("%s/%s@%.1f" % [e.get("id", "?"), e.type, d])
	qb_fail("could not stand at %s: hero (%.1f,%.1f) wanted (%.1f,%.1f) near=%s ents=%s hud=%s" % [id, ow.hero_pos.x, ow.hero_pos.z, c.x, c.z, ow.near.get("id", "none"), str(around), ow.hud.screen])
	return false


func _qb_leave(place: String) -> void:
	# Away first so that arriving again counts as reaching it again.
	_ar_put(Vector3(0, 0, 30))
	await _qb_frames(3)


func _qb_reach(place: String) -> void:
	await _qb_leave(place)
	await _qb_stand(place)
	await _qb_frames(2)


## Press E at an NPC and tap through the box. Returns the lines shown.
func _qb_talk(npc: String) -> Array:
	var shown: Array = []
	if not await _qb_stand(npc):
		return shown
	ow.interact()
	await _qb_frames(2)
	var hud: WorldHud = ow.hud
	if hud.screen != "talk":
		if hud.screen != "":
			hud._close()
		return shown
	var guard := 0
	while hud.screen == "talk" and guard < 40:
		guard += 1
		var d: Dictionary = hud._talk
		var ls: Array = d.lines
		var i := int(d.i)
		var last := i >= ls.size() - 1
		var choices: Array = d.choices if last else []
		_qb_check_line(ls[i], not choices.is_empty())
		shown.append(ls[i])
		if not choices.is_empty():
			var pick := -1
			var nth := 0
			for k in choices.size():
				var act: String = choices[k][1]
				if hud.text_width(choices[k][0], 19) > 426.0:
					_qb_text_fail("choice", choices[k][0], "dialogue")
				if act.begins_with("accept:") and pick < 0:
					pick = k
				elif act.begins_with("choose:"):
					if nth == _qb_pick or k == choices.size() - 1:
						if pick < 0:
							pick = k
					nth += 1
			if pick < 0:
				pick = choices.size() - 1
			print("TALK %s picks '%s' (%s)" % [npc, choices[pick][0], choices[pick][1]])
			var clog: Array = Engine.get_meta("qb_choice_log", [])
			clog.append(choices.map(func(c): return str(c[1])))
			Engine.set_meta("qb_choice_log", clog)
			hud._press(0, hud.choice_center(pick))
			if hud.screen == "shop" or hud.screen == "store":
				hud._close()
		else:
			hud._press(0, hud.size * 0.5)
		await _qb_frames(1)
	if hud.screen != "":
		qb_fail("dialogue with %s did not close" % npc)
		hud._close()
	return shown


func _qb_spots(wilds: Array) -> Array:
	var out: Array = []
	for x in range(-200, 220, 20):
		for z in range(-250, 200, 20):
			if not Land.in_bounds(x, z) or Land.is_water(x, z):
				continue
			var b: Dictionary = Land.BIOMES[Land.biome(x, z)]
			if b.foe in wilds or b.get("alt", "") in wilds:
				out.append(Vector3(x, 0, z))
	out.sort_custom(func(a, b): return Land.START.distance_to(a) < Land.START.distance_to(b))
	return out


func _qb_foe(wilds: Array) -> Dictionary:
	var best := {}
	var bd := 1e9
	for e in ow.ents:
		if e.type == "foe" and e.wild in wilds and e.node != null:
			var d: float = (e.pos as Vector3).distance_to(ow.hero_pos)
			if d < bd:
				bd = d
				best = e
	return best


## Fight real land foes of these kinds, one duel at a time through Duel and Run.on_win, until done.call().
func _qb_kill(wilds: Array, done: Callable) -> void:
	var spots := _qb_spots(wilds)
	var si := 0
	var tries := 0
	while not done.call() and tries < 60:
		tries += 1
		var f := _qb_foe(wilds)
		if f.is_empty():
			if spots.is_empty():
				qb_fail("no land where %s live" % str(wilds))
				return
			var c: Vector3 = spots[si % spots.size()]
			si += 1
			_ar_put(c)
			await _ar_ready(c)
			await _qb_frames(8)
			continue
		var at: Vector3 = f.pos
		_ar_put(at + Vector3(0, 0, 3.0))
		await _qb_frames(2)
		if f.node == null or not is_instance_valid(f.node):
			continue
		print("KILL duel with %s" % f.wild)
		ow.duels._start_duel(f)
		await _ar_wait_duel()
		await _qb_frames(2)
		await _lt_collect()
		if "--reload" in OS.get_cmdline_user_args() and qb_rl_count() == 1 and _qb_state("poach") == 0 and int(Quests.state("poach").get("count", 0)) >= 1:
			qb_reload("midkill")
			while true:
				await _qb_frames(1)
	if not done.call():
		qb_fail("kills not completed for %s" % str(wilds))


## Fight a quest foe (quest_foes.gd, foes.json `quest`) the way a player does: stand at its place until the quest
## wants it there, step up, start the duel from its entity (overworld_duels.gd _start_duel, the real encounter,
## loot and Quests.on_kill), win it. As boss_bot.gd does, the foe is cut to a third and the hero given the health
## to outlast it, so it ends in a test's time. `spare` takes Spare at the finisher (a foe with a spare_flag).
func _qb_qkill(key: String, done: Callable, spare := false) -> void:
	var row: Dictionary = Content.dict("foes", "quest")[key]
	var place := Vector3.ZERO
	for pl in Land.PLACES:
		if pl.id == row.place:
			place = Vector3(pl.pos.x, 0, pl.pos.y)
	var tries := 0
	while not done.call() and tries < 8:
		tries += 1
		_ar_put(place + Vector3(0, 0, 9.0))
		await _ar_ready(place)
		var e := {}
		for i in 900:
			if ow.duels.qfoes != null:
				for q: Dictionary in ow.duels.qfoes.ents:
					if q.quest == key and is_instance_valid(q.node):
						e = q
			if not e.is_empty():
				break
			await _qb_frames(1)
		if e.is_empty():
			qb_fail("quest foe %s never stood" % key)
			return
		# On the side away from the place's landmark, so the foe is the nearest thing in reach.
		var away: Vector3 = e.pos - place
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3(0, 0, 1)
		_ar_put(e.pos + away * 2.0)
		await _qb_frames(3)
		var prompt: String = ow.prompt()
		print("KILL quest foe %s prompt=%s" % [key, prompt])
		qb_check(prompt.contains("FIGHT"), "%s is offered as a fight (prompt %s)" % [key, prompt])
		ow.duels._start_duel(e)
		var d: Duel = ow.duel
		if d == null:
			qb_fail("the duel with %s did not start" % key)
			return
		d.e_hp = d.def.max_hp * 0.33
		d.player_max_hp *= 5.0
		d.p_hp = d.player_max_hp
		if spare:
			var tree: SceneTree = d.get_tree()
			var watch := func() -> void:
				if is_instance_valid(d) and d.e_state == Duel.EState.FINISHER and d.can_spare and d.result == "":
					d.spare()
			tree.process_frame.connect(watch)
			d.tree_exited.connect(func(): tree.process_frame.disconnect(watch))
		await _ar_wait_duel()
		await _qb_frames(2)
		await _lt_collect()
	if not done.call():
		qb_fail("quest foe %s: the step did not finish" % key)


func _qb_cook() -> void:
	for r in Craft.RECIPES:
		if r.name == "Grilled trout":
			Run.add_mat("trout", 1)
			Craft.make(r)
			return


const OLD_FIVE := ["forge", "line", "poach", "mire", "oath"]
const ACT1_PRIOR := ["forge", "line", "poach", "mire", "oath", "a1_thirty_first", "a1_bone", "a1_tam", "a1_struck", "a1_diggers", "a1_hand"]


static func qb_rl_count() -> int:
	if not OS.has_feature("web"):
		return 0
	return int(JavaScriptBridge.eval("parseInt(sessionStorage.getItem('qb_rl')||'0')", true))


## Save, print the save (so a scenario can keep it as a fixture), and reload the page: the game then
## starts from what it wrote, as a player coming back would.
static func qb_reload(point: String) -> void:
	Run.save()
	print("SAVEDUMP %s %s" % [point, JSON.stringify(Run.data)])
	print("ACT1 reloading at %s" % point)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("sessionStorage.setItem('qb_rl','%d');setTimeout(function(){location.reload()},50)" % (qb_rl_count() + 1))


static func qb_seed(kind: String) -> void:
	Run.data.quests = {}
	for id in ACT1_PRIOR:
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	Run.data.flags = {"oath": "keep", "poach": "tally", "a1_hand": "ask"}
	if kind == "vet":
		Run.data.relics = [1]
		Run.data.unlocked = 2
		Run.data.best_floor = 2
	Quests.touch()


## The state a quest is in as a number: -1 not started, the step index, 99 done.
func _qb_state(id: String) -> int:
	if not Quests.started(id):
		return -1
	if Quests.state(id).get("done", false):
		return 99
	return int(Quests.state(id).get("step", -1))


func _qb_until(npc: String, quest: String, target: int, tries := 4) -> Array:
	var shown: Array = []
	var n := 0
	while _qb_state(quest) < target and n < tries:
		n += 1
		shown = await _qb_talk(npc)
	if _qb_state(quest) < target:
		qb_fail("%s did not reach state %d talking to %s (at %d)" % [quest, target, npc, _qb_state(quest)])
	return shown


func _qb_need(m: Dictionary) -> void:
	for k in m:
		if Run.mat(k) < int(m[k]):
			print("QB GRANT %d %s (the bag held %d)" % [int(m[k]) - Run.mat(k), k, Run.mat(k)])  # what a player would have to gather
			Run.add_mat(k, int(m[k]) - Run.mat(k))


func _qb_main() -> void:
	var resumed: bool = not Run.data.quests.is_empty()
	if not Engine.has_meta("qb_t0"):
		Engine.set_meta("qb_t0", Time.get_ticks_msec())
		Engine.set_meta("qb_fails", 0)
	var chk := not resumed
	var rl: bool = "--reload" in OS.get_cmdline_user_args()
	var seed_kind := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_kind = a.trim_prefix("--seed=")
	if rl:
		Run.no_save = false
	if seed_kind != "" and not resumed and not Engine.has_meta("qb_seeded"):
		Engine.set_meta("qb_seeded", true)
		qb_seed(seed_kind)
		chk = false
	var weak: bool = seed_kind == "die" and not Engine.has_meta("qb_died")
	for sk in Craft.COMBAT:
		Run.data.skills[sk] = Craft.xp_for(1 if weak else 45)
	Run.data.skills["foraging"] = Craft.xp_for(20)
	if weak:
		Run.data.potions = 0
	if resumed and Run.data.bloodline >= 2 and seed_kind != "die":
		pass
	print("ACT1 start pick=%d bloodline=%d combat=%d resumed=%s reloads=%d seed=%s" % [_qb_pick, Run.data.bloodline, Run.combat_level(), str(resumed), qb_rl_count(), seed_kind])
	if resumed and Quests.recent.is_empty():
		# Straight after a reload nothing has advanced this session: the tracker must still lead with the main line.
		var main_open := false
		for m in Quests.MAIN:
			if Quests.active(m):
				main_open = true
		var shows_main := false
		for tid in Quests.tracker_ids():
			if tid in Quests.MAIN:
				shows_main = true
		qb_check(not main_open or shows_main, "after the reload the tracker shows a main-line quest %s" % str(Quests.tracker_ids()))
	if chk:
		_qb_audit()
		for id in ["a1_bone", "a1_tam", "a1_struck", "a1_diggers", "a1_stair"]:
			qb_check(not Quests.offerable(id), "%s is not offered at the start" % id)
		qb_check(not Quests.started("a1_hand"), "a1_hand has not started")
	if seed_kind == "die" and Engine.has_meta("qb_died") and not Engine.has_meta("qb_died_checked"):
		Engine.set_meta("qb_died_checked", true)
		qb_check(int(Run.data.bloodline) == 2, "died in the tower: a new heir (bloodline 2)")
		qb_check(_qb_state("a1_stair") >= 0 and _qb_state("a1_stair") < 99, "a1_stair is still open after the death")
		qb_check(str(Run.data.flags.get("act", "")) != "2", "nothing from a1_stair was paid by the death")
		qb_check(int(Engine.get_meta("qb_stair_step", 0)) <= _qb_state("a1_stair"), "a1_stair did not go backwards (was %d, now %d)" % [int(Engine.get_meta("qb_stair_step", 0)), _qb_state("a1_stair")])
		Engine.set_meta("qb_gold_mark", int(Run.data.gold))

	if seed_kind == "":
		# 1. Maren: The Thirty-First, then The First Oath.
		await _qb_until("elder", "a1_thirty_first", 0)
		await _qb_until("elder", "oath", 0)
		# 2. The oath, before the thirty-first is finished: a1_hand must wait.
		if _qb_state("oath") == 0:
			await _qb_reach("tower")
		if _qb_state("oath") == 1:
			await _qb_reach("altar")
		if chk:
			var early := Quests.talk("elder")
			qb_check(early.choices.size() == 2 and _qb_state("oath") == 2, "oath choice waits at Maren")
		await _qb_until("elder", "oath", 99)
		if _qb_state("a1_thirty_first") < 99:
			qb_check(not Quests.started("a1_hand"), "a1_hand waits for a1_thirty_first")
		# 3. Brannoc, Wren, Maren: the thirty-first.
		await _qb_until("smith", "a1_thirty_first", 1)
		if rl and qb_rl_count() == 0:
			qb_reload("talkstep")
			return
		await _qb_until("alchemist", "a1_thirty_first", 2)
		var gold := int(Run.data.gold)
		await _qb_until("elder", "a1_thirty_first", 99)
		if chk:
			qb_check(int(Run.data.gold) >= gold + 30, "a1_thirty_first paid 30 gold")
			var premature := Quests.talk("elder")
			qb_check(premature.choices.is_empty() and _qb_state("a1_hand") == 0, "a1_hand cannot finish before the altar")
		qb_check(Run.data.lore.has("letter_thirtieth"), "letter_thirtieth is in the lore save key")
		qb_check(_qb_state("a1_hand") >= 0, "a1_hand started by itself")
		# 4. Brannoc: forge, then a1_bone.
		await _qb_until("smith", "forge", 0)
		if _qb_state("forge") == 0:
			if chk:
				await _qb_talk("smith")
				qb_check(_qb_state("forge") == 0, "forge waits for its materials")
			_qb_need({"copper_ore": 4, "oak_log": 2})
		await _qb_until("smith", "forge", 99)
		await _qb_until("smith", "a1_bone", 0)
		if _qb_state("a1_bone") == 0 and Run.mat("bone") < 2:
			await _qb_kill(["thrall"], func(): return Run.mat("bone") >= 2)
		await _qb_until("smith", "a1_bone", 99)
		# 5. Old Tam.
		await _qb_until("fisher", "line", 0)
		if _qb_state("line") == 0:
			_qb_need({"trout": 3})
		await _qb_until("fisher", "line", 1)
		if _qb_state("line") == 1 and Run.mat("meal_trout") < 1:
			_qb_cook()
		await _qb_until("fisher", "line", 99)
		await _qb_until("fisher", "a1_tam", 0)
		if _qb_state("a1_tam") == 0:
			await _qb_reach("circle")
		await _qb_until("fisher", "a1_tam", 99)
		# 6. Warden Isolde.
		await _qb_until("ranger", "poach", 0)
		if _qb_state("poach") == 0:
			await _qb_kill(["bandit", "poacher"], func(): return _qb_state("poach") >= 1)
		await _qb_until("ranger", "poach", 99)
		await _qb_until("ranger", "a1_struck", 0)
		if _qb_state("a1_struck") == 0:
			await _qb_reach("watch")
		await _qb_until("ranger", "a1_struck", 99)
		# 7. Sister Wren.
		await _qb_until("alchemist", "mire", 0)
		if _qb_state("mire") == 0:
			_qb_need({"bogroot": 3})
		await _qb_until("alchemist", "mire", 1)
		if _qb_state("mire") == 1:
			await _qb_reach("shrine")
		if _qb_state("mire") == 2:
			await _qb_kill(["hexer"], func(): return _qb_state("mire") >= 3)
		await _qb_until("alchemist", "mire", 99)
		await _qb_until("alchemist", "a1_diggers", 0)
		if _qb_state("a1_diggers") == 0:
			await _qb_kill(["wight"], func(): return _qb_state("a1_diggers") >= 1)
		await _qb_until("alchemist", "a1_diggers", 99)
		# 8. In One Hand.
		if _qb_state("a1_hand") < 99:
			qb_check(not Quests.offerable("a1_stair"), "a1_stair is not offered before a1_hand is done")
		if _qb_state("a1_hand") == 0:
			await _qb_reach("altar")
			qb_check(_qb_state("a1_hand") == 1, "a1_hand: altar read")
		await _qb_until("elder", "a1_hand", 99)

	# 9. The First Stair.
	var vet_lines: Array = []
	if _qb_state("a1_stair") < 0:
		vet_lines = await _qb_until("elder", "a1_stair", 0)
	if seed_kind == "vet":
		var want: String = Quests.QUESTS["a1_stair"].steps[2].text
		qb_check(_qb_state("a1_stair") == 2, "veteran: find and win passed at once, third step current")
		qb_check(not vet_lines.is_empty() and vet_lines[-1] == want, "veteran: the box shows only the new step text")
		var said: Array = []
		for st in Quests.QUESTS["a1_stair"].steps:
			said.append_array(Quests.lines(st.get("say", [])))
		var leaked := false
		for l in vet_lines:
			if l in said:
				leaked = true
		qb_check(not leaked, "veteran: narration lines are not spoken by Maren")
	if _qb_state("a1_stair") < 2:
		var n := int(Engine.get_meta("qb_attempt", 0)) + 1
		Engine.set_meta("qb_attempt", n)
		if n > 4:
			qb_fail("the tower did not yield a1_stair step 3 in 4 tries")
			_qb_end()
			return
		if seed_kind == "die" and Engine.has_meta("qb_died"):
			for sk in Craft.COMBAT:
				Run.data.skills[sk] = Craft.xp_for(45)
		elif seed_kind == "die":
			Engine.set_meta("qb_stair_step", _qb_state("a1_stair"))
			Engine.set_meta("qb_died", true)
		print("ACT1 entering the tower, attempt %d" % n)
		await _qb_stand("tower")
		ow.interact()
		return
	var gold1 := int(Run.data.gold)
	var vit1 := Run.skill_xp("vitality")
	# The reward's item, held already (the heir who died bought or found one), is a spare, or garlic (Quests.give).
	var owned1: int = Quests.OWNED_PAYS if Run.data.inventory.has("watchers_helm") and not Run.Loot._wanted("watchers_helm") else 0
	await _qb_until("elder", "a1_stair", 99)
	qb_check(_qb_state("a1_stair") == 99, "a1_stair done")
	qb_check(int(Run.data.gold) - gold1 == 150 + owned1, "a1_stair paid %d gold exactly once (paid %d)" % [150 + owned1, int(Run.data.gold) - gold1])
	qb_check(Run.skill_xp("vitality") - vit1 < 400 * Craft.XP_RATE, "a1_stair xp paid once")
	qb_check(Run.data.inventory.has("watchers_helm"), "Watcher's Helm received")
	qb_check(str(Run.data.flags.get("act", "")) == "2", "flag act=2 set")
	qb_check(str(Run.data.flags.get("a1_stair", "")) in ["all", "keep"], "a1_stair choice stored")
	await _qb_talk("elder")
	qb_check(_qb_state("a1_stair") == 99, "a1_stair stays done")
	_qb_end()


func _qb_end() -> void:
	var hud: WorldHud = ow.hud
	var done := 0
	var total := 0
	for id in Quests.ids():
		if int(Quests.QUESTS[id].get("act", 0)) == 1 and id != "elf_lamps":  # a side quest of the act; `--questbot=elf` plays it
			total += 1
			if _qb_state(id) == 99:
				done += 1
	var bad := hud.journal_check()
	if not bad.is_empty():
		qb_fail("journal text overflows for %s" % str(bad))
	hud.open("quests")
	print("JOURNAL pages=%d lore=%s" % [hud.journal_pages(), str(Run.data.lore)])
	var secs := (Time.get_ticks_msec() - int(Engine.get_meta("qb_t0", 0))) / 1000
	var fails := int(Engine.get_meta("qb_fails", 0))
	if done != total:
		qb_fail("only %d of %d Act 1 quests done" % [done, total])
		fails += 1
	if "--reload" in OS.get_cmdline_user_args() and qb_rl_count() < 3:
		qb_fail("only %d reloads happened" % qb_rl_count())
		fails += 1
	Run.save()
	print("ACT1 %s quests=%d/%d fails=%d reloads=%d bloodline=%d secs=%d" % ["DONE" if fails == 0 else "FAILED", done, total, fails, qb_rl_count(), Run.data.bloodline, secs])
	ow.get_tree().quit()


# ---------------------------------------------------------------- act 2, part one

## Every line the hero was shown in a talk, kept for the consequence checks.
func _q2_talk(npc: String) -> Array:
	var shown: Array = await _qb_talk(npc)
	var seen: Array = Engine.get_meta("q2_seen", [])
	seen.append_array(shown)
	Engine.set_meta("q2_seen", seen)
	return shown


## Act 1 finished the way `kind` says. a2 is the full, kind road (bloodline 1); a2keep is the other: the Warden's
## words kept back, the bribe taken, the oath ended, a second heir.
static func q2_seed(kind: String) -> void:
	Run.data.quests = {}
	var ids := ["forge", "line", "poach", "mire", "oath", "a1_thirty_first", "a1_bone", "a1_tam", "a1_struck", "a1_diggers", "a1_hand", "a1_stair"]
	for id in ids:
		Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	if kind == "a2keep":
		Run.data.flags = {"oath": "end", "poach": "bribe", "a1_hand": "accuse", "a1_stair": "keep", "act": "2"}
		Run.data.bloodline = 2
	else:
		Run.data.flags = {"oath": "keep", "poach": "tally", "a1_hand": "ask", "a1_stair": "all", "act": "2"}
		Run.data.bloodline = 1
	Run.data.relics = [1]
	Run.data.unlocked = 2
	Run.data.best_floor = 2
	Quests.touch()


## The tower, by its own bookkeeping: the relic is taken, the Warden beaten (the real fights are world_bot's).
func _q2_relic(n: int) -> void:
	if not Run.data.relics.has(n):
		Run.data.relics.append(n)
	Story.found("relic%d" % n)
	Quests.sync()


func _q2_beat(t: int) -> void:
	Run.data.unlocked = maxi(int(Run.data.unlocked), t + 1)
	Run.data.best_floor = maxi(int(Run.data.best_floor), int(Run.data.unlocked))
	if t >= Run.FLOORS:
		Run.data.loop = int(Run.data.loop) + 1  # as run.gd `_apply_win` does for the last guardian
	Quests.sync()


func _q2_log() -> Array:
	return Engine.get_meta("q2_log", [])


## Log start and done events in the order they happen.
func _q2_mark() -> void:
	var log: Array = _q2_log()
	var have: Dictionary = Engine.get_meta("q2_have", {})
	for id in Quests.ids():
		if not (id.begins_with("a2_") or id.begins_with("side_") or id.begins_with("a3_")):
			continue
		var s := _qb_state(id)
		var was: int = have.get(id, -1)
		if s != was:
			if was == -1 and s >= 0:
				log.append("start:" + id)
			if s == 99:
				log.append("done:" + id)
			have[id] = s
	Engine.set_meta("q2_log", log)
	Engine.set_meta("q2_have", have)


func _q2_before(a: String, b: String) -> void:
	var l := _q2_log()
	var ia := l.find(a)
	var ib := l.find(b)
	qb_check(ia >= 0 and ib >= 0 and ia < ib, "order: %s before %s" % [a, b])


func _q2_do(id: String, giver: String) -> void:
	_q2_mark()
	if not Quests.started(id):
		if giver != "":
			for i in 8:  # a giver with several things to ask offers them one at a time (Old Hobb has five)
				if Quests.started(id):
					break
				await _q2_talk(giver)
		else:
			Quests.sync()
	_q2_mark()
	if not Quests.started(id):
		qb_fail("%s did not start (giver %s)" % [id, giver])
		return
	var guard := 0
	while Quests.active(id) and guard < 16:
		guard += 1
		var st := Quests.step(id)
		var cur := _qb_state(id)
		match st.do:
			"bring":
				_qb_need(st.mats)
				await _q2_talk(st.to)
			"talk", "choose":
				await _q2_talk(st.to)
			"reach":
				await _qb_reach(st.place)
			"kill":
				if (st.foes as Array)[0] in Content.dict("foes", "quest"):
					await _qb_qkill(st.foes[0], func(): return _qb_state(id) != cur, bool(_q3_spare.get(st.foes[0], false)))
				else:
					await _qb_kill(st.foes, func(): return _qb_state(id) != cur)
			"find":
				_q2_relic(int(st.relic))
			"win":
				_q2_beat(int(st.tier))
			_:
				guard = 99
		_q2_mark()
		if _qb_state(id) == cur and st.do in ["talk", "choose", "bring"] and guard > 4:
			break
	qb_check(_qb_state(id) == 99, "%s done" % id)
	_q2_mark()


func _q2_flagv(k: String) -> String:
	if k == "bloodline2":
		return "yes" if int(Run.data.bloodline) >= 2 else "no"
	return str(Run.data.flags.get(k, ""))


## [flag, value, line start]. A leading ! on the value means "any other value". The line must have been shown when
## the flag holds that value, and must not have been shown when it does not.
const Q2_SEEN := [
	["a1_stair", "all", "The Warden's words you gave me whole"],
	["a1_stair", "keep", "The Warden's words you kept from me"],
	["a2_ending", "keep", "Whatever it asked, it asked about the oath"],
	["a2_ending", "!keep", "As to the ending, I did not write"],
	["a2_ending", "keep", "The elder will not have said who swore"],
	["a2_ending", "!keep", "He told you who swore here first"],
	["a2_letter", "read", "'Brother.' Is that how it begins"],
	["a2_letter", "give", "Give it here. Hold the light still"],
	["a2_letter", "keep", "Keep it, then. It came down the stair"],
	["a2_letter", "keep", "Paper out of that tower"],
	["a2_letter", "!keep", "His name is Ansel. I have not said"],
	["a2_letter", "keep", "I told you I could not decide whether to bring him down or keep him company. I think"],
	["a2_letter", "!keep", "I told you I could not decide whether to bring him down or keep him company. He had"],
	["bloodline2", "yes", "More loaves than I will say"],
	["bloodline2", "no", "Thirty loaves went out"],
	["side_thralls", "burn", "We will see what walks the rows tonight. Fire is quick"],
	["side_thralls", "!burn", "We will see what walks the rows tonight. A thing put"],
	["side_thralls", "burn", "The thralls' bone burned"],
	["side_thralls", "!burn", "The thralls' bone lies"],
	["side_hexer", "!silent", "A hexer at the shrine said the flood needs"],
	["side_thralls", "burn", "The burned ones stood at the stake again"],
	["side_thralls", "!burn", "The buried ones lie where I put them"],
	["side_trader", "post", "It is on the stone. Come back in a week"],
	["side_trader", "hold", "He will send me venison by the next full moon"],
	["side_hexer", "tell", "Do not carry it for me. I will ask"],
	["side_hexer", "silent", "Keep your quiet, then."],
	["side_hexer", "silent", "A hexer at the shrine said what the flood costs"],
]


## The new cast's quests and their givers, in play order (docs/story/CAST.md).
const CAST_QUESTS := [["cast_beds", "hobb"], ["cast_bells", "ketch"], ["cast_page", "dunn"], ["cast_hush", "tyler"],
	["cast_glowy", "kayleigh"], ["cast_cart", "daz"]]
const CAST_NPCS := ["hobb", "ketch", "dunn", "tyler", "kayleigh", "daz"]


func _q2_check_seen() -> void:
	var seen: Array = Engine.get_meta("q2_seen", []).duplicate()
	for id in Quests.ids():
		if _qb_state(id) == 99:
			seen.append(Quests.journal_text(id))
	for row in Q2_SEEN:
		var v := _q2_flagv(row[0])
		var want: bool = (v == str(row[1])) if not str(row[1]).begins_with("!") else (v != str(row[1]).substr(1))
		if v == "":
			continue  # that choice was never offered in this run
		var got := false
		for l in seen:
			if str(l).begins_with(row[2]):
				got = true
		qb_check(got == want, "%s=%s: '%s' %s" % [row[0], v, str(row[2]).left(40), "shown" if want else "not shown"])


func _q2_main() -> void:
	Engine.set_meta("qb_t0", Time.get_ticks_msec())
	Engine.set_meta("qb_fails", 0)
	var kind := "a2"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			kind = a.trim_prefix("--seed=")
	# On a test start (--start=act2) the bot plays that save as it is: its levels and gear, not combat 45.
	if Run.test_start == "":
		q2_seed(kind)
		for sk in Craft.COMBAT:
			Run.data.skills[sk] = Craft.xp_for(45)
		Run.data.skills["foraging"] = Craft.xp_for(20)
	print("ACT2 start pick=%d bloodline=%d seed=%s" % [_qb_pick, Run.data.bloodline, kind])
	_qb_audit()
	Quests.sync()
	_q2_mark()
	# Nothing of the main line starts early, and what waits on a flag waits.
	qb_check(Quests.offerable("a2_flood"), "a2_flood is offered once a1_stair is done")
	qb_check(not Quests.started("a2_ending") and not Quests.started("a2_letter"), "a2_ending and a2_letter wait for the tower")
	qb_check(not Quests.offerable("a2_rune"), "a2_rune waits for a2_ending")
	qb_check(not Quests.offerable("side_lie"), "side_lie waits for a2_rune")
	var gold0 := int(Run.data.gold)
	# Main line, in the order the story tells it.
	await _q2_do("a2_flood", "alchemist")
	qb_check(Run.data.inventory.has("ward"), "a2_flood gave the ward")
	qb_check(int(Run.data.gold) - gold0 >= 80, "a2_flood paid its gold")
	await _q2_do("a2_ending", "")
	qb_check(Run.data.flags.has("a2_ending"), "a2_ending stored its choice (%s)" % str(Run.data.flags.get("a2_ending", "")))
	await _q2_do("a2_mark", "smith")
	qb_check(Run.data.inventory.has("frostbite_pair"), "a2_mark gave the Frostbite Pair")
	await _q2_do("a2_rune", "oswin")
	qb_check(Run.data.lore.has("oath_plain"), "a2_rune put oath_plain in the lore save key")
	# Sides. Which ones open depends on Act 1: the a2keep road never took the tally, so the Trader stays shut.
	await _q2_do("side_bread", "villager")
	await _q2_do("side_mine", "smith")
	await _q2_do("side_thralls", "nan")
	await _q2_do("side_marigold", "nan")
	await _q2_do("side_isolde", "ranger")
	if kind == "a2keep":
		qb_check(not Quests.offerable("side_trader") and not Quests.started("side_trader"), "side_trader stays shut: the tally was never given")
	else:
		await _q2_do("side_trader", "ranger")
	await _q2_do("side_hexer", "")
	await _q2_do("side_cloaks", "alchemist")
	await _q2_do("side_lie", "fisher")
	# The new cast of the lore brief (quests_cast.json): counted apart from Act 2's, so they fail by name.
	for row in CAST_QUESTS:
		await _q2_do(row[0], row[1])
	qb_check(Run.data.lore.has("tally_page"), "cast_page put tally_page in the lore save key")
	print("CAST done=%s" % str(CAST_QUESTS.filter(func(r): return _qb_state(r[0]) == 99).map(func(r): return r[0])))
	# The Drowned Bell: Wren gives up the sluice key's whereabouts (side_hexer says how), the Abbess is fought for real.
	await _q2_do("a2_bell", "alchemist")
	qb_check(str(Run.data.flags.get("sluice_key", "")) == "1", "a2_bell paid the flag sluice_key")
	# a2_letter last: it starts a3_taken, which hides Kayleigh (quests.json npc_show) until a3_rite is done, so the
	# cast quests (Kayleigh's cast_glowy) are played before it.
	_q2_relic(4)
	_q2_beat(4)
	await _q2_do("a2_letter", "")
	qb_check(Run.data.flags.has("a2_letter"), "a2_letter stored its choice (%s)" % str(Run.data.flags.get("a2_letter", "")))
	qb_check(Run.data.lore.has("rooks_sent"), "a2_letter put rooks_sent in the lore save key")
	qb_check(Quests.started("a3_taken") and not Quests.npc_shown("kayleigh"), "a3_taken started itself and Kayleigh is hidden")
	# Orders that the story depends on.
	_q2_before("done:a2_ending", "start:a2_rune")
	_q2_before("done:a2_rune", "start:side_lie")
	_q2_before("done:side_thralls", "start:side_marigold")
	_q2_before("done:a2_flood", "start:side_hexer")
	_q2_before("start:a2_ending", "start:a2_letter")
	_q2_before("done:a2_ending", "done:a2_letter")
	# Idle talk, so that the lines that read a choice are shown.
	for npc in ["elder", "alchemist", "villager", "ranger", "nan", "oswin", "fisher", "smith"] + CAST_NPCS:
		if npc == "kayleigh":
			continue  # hidden by a3_taken, which a2_letter has started
		await _q2_talk(npc)
	_q2_check_seen()
	_q2_end(kind)


func _q2_end(kind: String) -> void:
	var hud: WorldHud = ow.hud
	var done := 0
	var total := 0
	for id in Quests.ids():
		if id.begins_with("a2_") or id.begins_with("side_"):
			total += 1
			if _qb_state(id) == 99:
				done += 1
	var bad := hud.journal_check()
	if not bad.is_empty():
		qb_fail("journal text overflows for %s" % str(bad))
	hud.open("quests")
	var fails := int(Engine.get_meta("qb_fails", 0))
	var want := total - (1 if kind == "a2keep" else 0)
	if done != want:
		qb_fail("%d of %d Act 2 quests done, wanted %d" % [done, total, want])
		fails += 1
	var secs := (Time.get_ticks_msec() - int(Engine.get_meta("qb_t0", 0))) / 1000
	print("ACT2 LOG %s" % str(_q2_log()))
	print("ACT2 %s quests=%d/%d fails=%d bloodline=%d secs=%d" % ["DONE" if fails == 0 else "FAILED", done, total, fails, Run.data.bloodline, secs])
	ow.get_tree().quit()


# ---------------------------------------------------------------- act 3

## Which quest foes this run spares (set by --pick, see _q3_main).
var _q3_spare := {}

## Act 2 done, with the earlier choices of the pick: [ending, letter, hexer, glowy, bells, beds, hush] as flags.
const Q3_PICKS := [
	{"a2_ending": "tell", "a2_letter": "read", "side_hexer": "tell", "cast_glowy": "tell", "cast_bells": "light", "cast_beds": "mine", "cast_hush": "vale"},
	{"a2_ending": "keep", "a2_letter": "give", "side_hexer": "silent", "cast_glowy": "secret", "cast_bells": "dark", "cast_beds": "last", "cast_hush": "back"},
	{"a2_ending": "keep", "a2_letter": "keep", "side_hexer": "silent", "cast_glowy": "secret", "cast_bells": "dark", "cast_beds": "last", "cast_hush": "back"},
]
const Q3_ORDER := ["a3_taken", "a3_raid", "a3_glass", "a3_rite", "a3_ledger", "a3_sluice", "a3_court", "a3_after"]
## What the duel with the Regent wrote, by pick (the duel itself is the `endings` scenario's).
const Q3_ENDINGS := ["flood", "throne", "spare"]


func _q3_flag_is(k: String, allowed: Array) -> void:
	var v := str(Run.data.flags.get(k, ""))
	qb_check(v in allowed, "flag %s=%s is one of %s" % [k, v, str(allowed)])


func _q3_main() -> void:
	for i in 900:
		if Quests.act3(true):  # in the east's pack, which may still be on its way
			break
		await _ar_frame()
	Engine.set_meta("qb_t0", Time.get_ticks_msec())
	Engine.set_meta("qb_fails", 0)
	var kind := "a2"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			kind = a.trim_prefix("--seed=")
	var pk := mini(_qb_pick, Q3_PICKS.size() - 1)
	_q3_spare = {"gaz": pk != 1, "jamsheed_last": pk == 0}
	var honest := Run.test_start != ""  # --start=act3: that save's levels and gear, not combat 45
	if not honest:
		q2_seed(kind)
	# Act 2 is done: every quest of Act 2, the sides and the cast, with the choices this pick made.
	for id in Quests.ids():
		if id.begins_with("a2_") or id.begins_with("side_") or id.begins_with("cast_"):
			Run.data.quests[id] = {"step": 0, "count": 0, "done": true}
	for k in Q3_PICKS[pk]:
		Run.data.flags[k] = Q3_PICKS[pk][k]
	Run.data.flags["sluice_key"] = "1"
	if not honest:
		for sk in Craft.COMBAT:
			Run.data.skills[sk] = Craft.xp_for(45)
	for r in [2, 3, 4]:
		if not Run.data.relics.has(r):
			Run.data.relics.append(r)
	Run.data.unlocked = 5
	Run.data.best_floor = 5
	Quests.touch()
	print("ACT3 start pick=%d bloodline=%d seed=%s flags=%s spare=%s" % [_qb_pick, Run.data.bloodline, kind, JSON.stringify(Run.data.flags), str(_q3_spare)])
	_qb_audit()
	var letter := str(Run.data.flags.a2_letter)
	var gold0 := int(Run.data.gold)
	# Nothing of Act 3 has started before the letter's quest is done, and Kayleigh stands.
	qb_check(Quests.npc_shown("kayleigh"), "Kayleigh stands before a3_taken")
	qb_check(not Quests.started("a3_taken"), "a3_taken has not started")
	Quests.sync()
	_q2_mark()
	qb_check(Quests.started("a3_taken"), "a3_taken starts itself once a2_letter is done")
	qb_check(not Quests.npc_shown("kayleigh"), "Kayleigh is hidden from the start of a3_taken")
	qb_check(not Quests.started("a3_raid") and not Quests.offerable("a3_glass"), "a3_raid and a3_glass wait for a3_taken")
	await _q2_do("a3_taken", "")
	qb_check(not Quests.npc_shown("kayleigh"), "Kayleigh is still hidden after a3_taken")
	await _q2_do("a3_raid", "")
	qb_check(Quests.offerable("a3_glass") or Quests.started("a3_glass"), "a3_glass is open once a3_raid is done")
	qb_check(not Quests.offerable("a3_sluice") and not Quests.started("a3_rite"), "a3_rite and a3_sluice wait for a3_glass and a3_rite")
	await _q2_do("a3_glass", "elder")
	_q3_flag_is("gaz", ["spare", "kill"])
	qb_check(str(Run.data.flags.get("gaz", "")) == ("spare" if _q3_spare.gaz else "kill"), "gaz is %s as the bot chose" % ("spare" if _q3_spare.gaz else "kill"))
	qb_check(not Quests.npc_shown("gaz_npc"), "Big Gaz is not at the hearth before a3_rite is done")
	await _q2_do("a3_rite", "tyler")
	qb_check(Run.data.lore.has("kings_dig"), "a3_rite put kings_dig in the lore save key")
	qb_check(Quests.npc_shown("kayleigh"), "Kayleigh is back once a3_rite is done")
	qb_check(Quests.npc_shown("gaz_npc") == _q3_spare.gaz, "Big Gaz stands at the hearth only when spared (gaz=%s)" % str(Run.data.flags.get("gaz", "")))
	qb_check(Quests.started("a3_ledger") and Quests.started("a3_court"), "a3_ledger and a3_court start themselves after a3_rite")
	var sluice_open := Quests.offerable("a3_sluice")
	qb_check(sluice_open, "a3_sluice is offered after a3_rite (a2_bell is done)")
	await _q2_do("a3_ledger", "")
	_q3_flag_is("jam", ["spare", "kill"])
	qb_check(str(Run.data.flags.get("jam", "")) == ("spare" if _q3_spare.jamsheed_last else "kill"), "jam is %s as the bot chose" % ("spare" if _q3_spare.jamsheed_last else "kill"))
	qb_check(Run.data.lore.has("ledger_hand"), "a3_ledger put ledger_hand in the lore save key")
	await _q2_do("a3_sluice", "alchemist")
	_q3_flag_is("a3_sluice", ["maren", "self", "none"])
	var offered := []
	for row in Engine.get_meta("qb_choice_log", []):
		if "choose:a3_sluice:self" in row:
			offered = row.filter(func(v): return v.begins_with("choose:")).map(func(v): return v.split(":")[-1])
	qb_check("self" in offered and "none" in offered, "the sluice offers my hand and no hand (offered %s)" % str(offered))
	qb_check(("maren" in offered) == (letter != "keep"), "Maren's hand is offered only when a2_letter is read or give (a2_letter=%s, offered %s)" % [letter, str(offered)])
	if not offered.is_empty():
		qb_check(str(Run.data.flags.get("a3_sluice", "")) == offered[mini(_qb_pick, offered.size() - 1)], "a3_sluice holds the pick's choice")
	qb_check(Run.data.lore.has("sluice_price"), "a3_sluice put sluice_price in the lore save key")
	# The last duel is the `endings` scenario's: its ending is written as duel.gd _write_ending and _flood write it,
	# then the tower's fifth tier is beaten.
	var ending: String = Q3_ENDINGS[pk]
	if ending == "flood" and str(Run.data.flags.a3_sluice) == "none":
		ending = "finish"
	qb_check(Quests.active("a3_court") and not Quests.started("a3_after"), "a3_court waits for the duel, a3_after for the ending")
	Run.data.flags["ending"] = ending
	if ending == "flood":
		Run.data.flags["flooded"] = str(Run.data.flags.a3_sluice)
	if ending == "throne":
		Run.data.flags["throne"] = true
	_q2_relic(5)
	var cinders0 := int(Run.data.cinders)
	await _q2_do("a3_court", "")
	_q3_flag_is("ending", ["finish", "spare", "throne", "flood"])
	await _q2_do("a3_after", "")
	qb_check(int(Run.data.cinders) - cinders0 == 10, "a3_after paid its 10 cinders (paid %d)" % (int(Run.data.cinders) - cinders0))
	qb_check(Quests.npc_shown("elder") == (str(Run.data.flags.get("flooded", "")) != "maren"), "the elder stands unless Maren held the sluice (flooded=%s)" % str(Run.data.flags.get("flooded", "")))
	for id in ["kings_dig", "ledger_hand", "sluice_price"]:
		qb_check(Run.data.lore.has(id), "lore %s is saved" % id)
		qb_check(not str(Story.lore_entry(id).text).is_empty(), "lore %s has text" % id)
	qb_check(int(Run.data.gold) - gold0 >= 1500, "Act 3 paid its gold (%d)" % (int(Run.data.gold) - gold0))
	# Order of play.
	for i in range(Q3_ORDER.size() - 1):
		_q2_before("done:" + Q3_ORDER[i], "done:" + Q3_ORDER[i + 1])
	_q2_before("done:a3_rite", "done:a3_ledger")
	_q2_before("done:a3_rite", "done:a3_sluice")
	var done := 0
	for id in Q3_ORDER:
		if _qb_state(id) == 99:
			done += 1
	var hud: WorldHud = ow.hud
	var bad := hud.journal_check()
	if not bad.is_empty():
		qb_fail("journal text overflows for %s" % str(bad))
	hud.open("quests")
	var fails := int(Engine.get_meta("qb_fails", 0))
	if done != Q3_ORDER.size():
		qb_fail("%d of %d Act 3 quests done" % [done, Q3_ORDER.size()])
		fails += 1
	var secs := (Time.get_ticks_msec() - int(Engine.get_meta("qb_t0", 0))) / 1000
	print("ACT3 LOG %s" % str(_q2_log()))
	print("ACT3 FLAGS %s" % JSON.stringify(Run.data.flags))
	print("ACT3 %s quests=%d/%d fails=%d bloodline=%d secs=%d" % ["DONE" if fails == 0 else "FAILED", done, Q3_ORDER.size(), fails, Run.data.bloodline, secs])
	ow.get_tree().quit()


# ---------------------------------------------------------------- quest-save

## Prints every quest's saved state (also called from the tower scene when a save was made inside it).
static func qs_report() -> void:
	print("QSAVE gold=%d flags=%s relics=%s lore=%s loop=%d bloodline=%d in_tower=%s" % [Run.data.gold, JSON.stringify(Run.data.flags), JSON.stringify(Run.data.relics), JSON.stringify(Run.data.lore), Run.data.loop, Run.data.bloodline, str(Run.data.in_tower)])
	for id in Quests.ids():
		var st: Dictionary = Run.data.quests.get(id, {})
		if st.is_empty():
			print("QSAVE state %s none" % id)
			continue
		var text := "Complete" if st.done else str(Quests.step(id).text)
		print("QSAVE state %s step=%d count=%d done=%s text=%s" % [id, int(st.step), int(st.count), str(st.done), text])


## `--autoplay=gather --questbot=save` with a save from another build in localStorage: print the quests' state,
## then finish each open one of the five old quests as a player would: walk to the NPC, press E, tap through the
## box, take the choice, fight the foes, and check what was paid.
func _qs_main() -> void:
	Engine.set_meta("qb_t0", Time.get_ticks_msec())
	qs_report()
	for sk in Craft.COMBAT:
		Run.data.skills[sk] = Craft.xp_for(45)
	Run.data.skills["foraging"] = Craft.xp_for(20)
	var todo: Array = []
	for id in Quests.ids():
		if (id in OLD_FIVE or id.begins_with("a2_") or id.begins_with("side_")) and Quests.active(id):
			todo.append(id)
	for id in todo:
		if not Quests.active(id):
			continue
		var gold0 := int(Run.data.gold)
		var guard := 0
		while Quests.active(id) and guard < 14:
			guard += 1
			var st := Quests.step(id)
			var cur := _qb_state(id)
			match st.do:
				"bring":
					_qb_need(st.mats)
					await _qb_talk(st.to)
				"talk", "choose":
					await _qb_talk(st.to)
				"reach":
					await _qb_reach(st.place)
				"kill":
					await _qb_kill(st.foes, func(): return _qb_state(id) != cur)
				"find":
					_q2_relic(int(st.relic))
				"win":
					_q2_beat(int(st.tier))
				_:
					guard = 99
		var r: Dictionary = Quests.QUESTS[id].reward
		var paid := int(Run.data.gold) - gold0 >= int(r.get("gold", 0))
		var item_ok: bool = not r.has("item") or Run.data.inventory.has(r.item)
		print("QSAVE finished %s done=%s paid=%s item=%s" % [id, str(not Quests.active(id)), str(paid), str(item_ok)])
	Run.save()
	print("QSAVE END")
	ow.get_tree().quit()


# ---------------------------------------------------------------- duel touches

## `--autoplay=gather --questbot=touch`: a wild duel starts beside a quest NPC while the quest wants that NPC's
## answer, and taps land on the duel's dodge button and on the world HUD's act button. No quest state, material
## or gold from a quest may change, and no dialogue may open.
## Quests, flags and lore as a string, without the one flag a duel itself may set: `execute_hint` (duel_posture.gd) is the
## once-per-save tutorial hint shown the first time a foe's posture breaks, not quest state. A run in which the bot happens to
## break a posture (execs=1) failed this check before; `--qtexec` forces that case.
func _qt_state() -> String:
	var flags: Dictionary = Run.data.flags.duplicate()
	flags.erase("execute_hint")
	return JSON.stringify([Run.data.quests, flags, Run.data.lore])


func _qt_main() -> void:
	for sk in Craft.COMBAT:
		Run.data.skills[sk] = Craft.xp_for(45)
	Run.data.quests = {"a1_thirty_first": {"step": 0, "count": 0, "done": false}}
	Run.data.mats = {"copper_ore": 4, "oak_log": 2, "bone": 2}
	Quests.touch()
	await _qb_stand("smith")
	var hud: WorldHud = ow.hud
	var snap := JSON.stringify([Run.data.quests, Run.data.mats, Run.data.flags, Run.data.lore])
	var qsnap := _qt_state()
	qb_check(ow.near.get("id", "") == "smith", "the smith is the nearest thing when the duel begins")
	var foe := _ar_foe(ow.hero_pos + Vector3(0, 0, 3.0))
	ow.duels._start_duel(foe)
	await _qb_frames(2)
	qb_check(ow.duel != null, "a duel is running")
	var spots: Array = [(hud._buttons().act as Rect2).get_center(), (ow.duel.hud._rects().dodge_r as Rect2).get_center(), (ow.duel.hud._rects().dodge_l as Rect2).get_center()]
	for rnd in 4:
		for pos in spots:
			if ow.duel == null:
				break
			for pressed in [true, false]:
				var ev := InputEventScreenTouch.new()
				ev.index = rnd
				ev.position = pos
				ev.pressed = pressed
				Input.parse_input_event(ev)
				hud._input(ev)
		await _qb_frames(1)
	qb_check(hud.screen == "", "no dialogue opened during the duel")
	qb_check(snap == JSON.stringify([Run.data.quests, Run.data.mats, Run.data.flags, Run.data.lore]), "no quest state, material or lore changed by taps during the duel")
	if "--qtexec" in OS.get_cmdline_user_args():
		# Debug: break the foe's posture at once, as an execution opportunity does in the runs that failed (execs=1).
		if ow.duel != null:
			ow.duel.posture._e_full()
	await _ar_wait_duel()
	await _qb_frames(3)
	qb_check(hud.screen == "", "no dialogue open after the duel")
	# (a won duel may drop a material, so only quests, flags and lore are compared here)
	var qnow := _qt_state()
	if qsnap != qnow:
		print("TOUCH DIFF before=%s after=%s" % [qsnap, qnow])
	qb_check(qsnap == qnow, "quest state unchanged after the duel")
	# And a dialogue that is open when a duel starts is closed without paying anything.
	await _qb_stand("smith")
	ow.interact()
	await _qb_frames(2)
	qb_check(hud.screen == "talk", "a dialogue is open")
	var talk_snap := JSON.stringify([Run.data.quests, Run.data.mats])
	ow.duels._start_duel(_ar_foe(ow.hero_pos + Vector3(0, 0, 3.0)))
	await _qb_frames(2)
	qb_check(hud.screen == "", "starting a duel closes an open dialogue")
	qb_check(talk_snap == JSON.stringify([Run.data.quests, Run.data.mats]), "closing the dialogue granted and consumed nothing")
	await _ar_wait_duel()
	print("TOUCH %s fails=%d" % ["DONE" if int(Engine.get_meta("qb_fails", 0)) == 0 else "FAILED", int(Engine.get_meta("qb_fails", 0))])
	ow.get_tree().quit()


# ---------------------------------------------------------------- screenshots

## `--autoplay=gather --questbot=shot-dialogue|journal|tracker|inscription`: sets up a moment of Act 1 and prints
## "SHOT ready <name>" for tools that take a picture (screens for the review).
func _qshot_main(which: String) -> void:
	Engine.time_scale = 1.0
	var done := {"step": 0, "count": 0, "done": true}
	var q := {}
	for id in ["forge", "line", "poach", "mire", "oath", "a1_thirty_first", "a1_bone", "a1_tam", "a1_struck", "a1_diggers"]:
		q[id] = done.duplicate()
	Run.data.flags = {"oath": "keep", "poach": "tally"}
	Run.data.lore = ["letter_thirtieth", "insc1_0"]
	match which:
		"dialogue":
			q["a1_hand"] = {"step": 1, "count": 0, "done": false}
		"journal":
			q["a1_hand"] = done.duplicate()
			q["a1_stair"] = {"step": 1, "count": 0, "done": false}
			Run.data.relics = [1]
		"tracker":
			q.erase("a1_struck")
			q.erase("a1_diggers")
			q.erase("a1_tam")
			q["a1_hand"] = {"step": 0, "count": 0, "done": false}
			q["poach2"] = {}
			q.erase("poach2")
			q["poach"] = {"step": 0, "count": 1, "done": false}
			q["mire"] = {"step": 2, "count": 0, "done": false}
		"inscription":
			q["a1_hand"] = {"step": 0, "count": 0, "done": false}
	Run.data.quests = q
	Quests.touch()
	_ar_put(Vector3(0, 0, 34))
	await _qb_frames(10)
	match which:
		"dialogue":
			await _qb_stand("elder")
			ow.interact()
			await _qb_frames(2)
			var hud: WorldHud = ow.hud
			var guard := 0
			while hud.screen == "talk" and int(hud._talk.i) < (hud._talk.lines as Array).size() - 1 and guard < 20:
				guard += 1
				hud._press(0, hud.size * 0.5)
				await _qb_frames(1)
		"journal":
			ow.hud.open("quests")
		"tracker":
			await _qb_stand("elder")
		"inscription":
			await _qb_reach("altar")
			var g2 := 0
			while ow.hud._caption == "" and g2 < 100:
				g2 += 1
				await _qb_frames(1)
			ow.hud._caption_age = 0.4
	await _qb_frames(6)
	print("SHOT ready %s" % which)


## ---- Loot (tools/check.js scenario `loot`, docs/CONTENT_DATA.md "Loot"): `--autoplay=gather --questbot=loot`, with
## `--loot-seed=N` for the land fights. Checks that rolls repeat with the seed, the tables of a boss, of Jamsheed (a
## table with no foe yet) and of a tower guardian, then fights Field Thralls on the land until three drops have been
## picked up: each drop lies on the ground near the fight in a rarity its table gives it, walking onto it puts it in the
## bag, and the bag survives a save and a load (an old save without "looted" loads too). Prints CHECK lines and
## "LOOTBOT DONE" or "LOOTBOT FAILED n".
## Walk onto every drop on the ground (the quest bots' kills: their bone and hide lie there since the loot lane).
func _lt_collect() -> void:
	var guard := 0
	while ow.loot != null and not ow.loot.live.is_empty() and guard < 20:
		guard += 1
		var k: Dictionary = ow.loot.live[0]
		_ar_put(k.pos)
		await _qb_frames(3)


func _lt_has(drops: Array, id: String) -> bool:
	for d: Dictionary in drops:
		if d.id == id:
			return true
	return false


func _lt_rar_ok(table: String, id: String, rarity: String) -> bool:
	var lt := Content.file("loot")
	var t: Dictionary = lt.tables[table]
	for p in t.get("pools", []):
		for e: Array in lt.pools[p]:
			if e[0] == id and e[1] == rarity:
				return true
	for e: Array in t.get("signature", []):
		if e[0] == id and e[1] == rarity:
			return true
	for e: Dictionary in t.get("entries", []):
		if e.rarity == rarity and (e.get("id", "") == id or (e.get("one_of", []) as Array).has(id)):
			return true
	return false


func _lt_main() -> void:
	var L: GDScript = load("res://scripts/loot.gd")
	var seed_ := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--loot-seed="):
			seed_ = int(a.trim_prefix("--loot-seed="))
	# 1. The rolls.
	L.reseed(11)
	var a1: Array = []
	for i in 60:
		a1.append(L.roll("thrall", false))
	L.reseed(11)
	var a2: Array = []
	for i in 60:
		a2.append(L.roll("thrall", false))
	qb_check(str(a1) == str(a2), "loot rolls repeat with the seed")
	var n := {"common": 0, "uncommon": 0, "rare": 0, "legendary": 0}
	var bad := 0
	for i in 4000:
		for d: Dictionary in L.roll("lesser1", false).drops:
			n[d.rarity] += 1
			bad += 0 if _lt_rar_ok("lesser1", d.id, d.rarity) else 1
	print("LOOT lesser1 x4000 common=%d uncommon=%d rare=%d legendary=%d" % [n.common, n.uncommon, n.rare, n.legendary])
	qb_check(bad == 0 and absf(n.common / 4000.0 - 0.5) < 0.04 and absf(n.uncommon / 4000.0 - 0.15) < 0.03 and absf(n.rare / 4000.0 - 0.03) < 0.015,
		"lesser1 drops (the Grave pool alone; the thrall adds its own bone entry): rarities as the brief's chances (50%, 15%, 3%) and only what the pool holds")
	var j: Dictionary = L.roll("jamsheed", true)
	qb_check(int(j.gold) == 500 and _lt_has(j.drops, "tally_page"), "jamsheed (a table with no foe yet): 500 gold and his tally page on the first kill")
	qb_check(not _lt_has(L.roll("jamsheed", false).drops, "tally_page"), "jamsheed: no tally page after the first kill")
	qb_check(_lt_has(L.roll(L.tower_table("guardian", 1), true).drops, "wardens_brand"), "the Cinder Warden's first kill drops Warden's Brand")
	qb_check(L.roll("nobody_yet", true).drops.is_empty(), "a foe with no table and no drop drops nothing")
	var e2 := 0
	for i in 400:
		e2 += (L.roll("elite2", false).drops as Array).size()
	print("LOOT elite2 x400 drops=%d" % e2)
	# 2. On the land.
	L.reseed(seed_)
	var mats0 := (Run.data.mats as Dictionary).duplicate()
	var picked := 0
	var laid := 0
	var duels := 0
	var spots := _qb_spots(["thrall"])
	var si := 0
	while picked < 3 and duels < 16:
		var f := _qb_foe(["thrall"])
		if f.is_empty():
			var c: Vector3 = spots[si % spots.size()]
			si += 1
			_ar_put(c)
			await _ar_ready(c)
			await _qb_frames(8)
			continue
		_ar_put((f.pos as Vector3) + Vector3(0, 0, 3.0))
		await _qb_frames(2)
		if f.node == null or not is_instance_valid(f.node):
			continue
		var n0: int = ow.loot.live.size() if ow.loot != null else 0
		var kept0: int = ow.loot.kept + ow.loot.got if ow.loot != null else 0
		ow.duels._start_duel(f)
		var rw: Dictionary = ow.duel.reward
		duels += 1
		await _ar_wait_duel()
		await _qb_frames(2)
		var live: Array = ow.loot.live if ow.loot != null else []
		var names: Array = rw.get("drops", [])
		print("LOOT duel %d drops=%s ground=%d" % [duels, str(names), live.size() - n0])
		# A fight lost (a thrall can pull in a pack, and three at once beat the robot now and then) leaves nothing lying: the land
		# puts what the slain dropped into the bag as the hero is carried off (overworld_loot.gd `clear(true)`, counted in its
		# `kept`). On the ground or kept, every drop must be one or the other: none is lost either way.
		var kept: int = (ow.loot.kept + ow.loot.got if ow.loot != null else 0) - kept0  # one that falls at the hero's feet is picked up before this counts
		print("LOOT duel %d kept=%d" % [duels, kept])
		qb_check(live.size() - n0 + kept == names.size(), "duel %d: every drop lies on the ground, or went into the bag from it (%d)" % [duels, names.size()])
		for k: Dictionary in live:
			# A thrall fight can pull in a pack nearby (bandits by the town wall): any table killed so far may have dropped it.
			var ok_rar := str(k.d.id).begins_with("f_")  # a generated weapon has no table (arms.gd)
			for tb: String in Run.data.get("looted", ["thrall"]):
				ok_rar = ok_rar or _lt_rar_ok(tb, k.d.id, k.d.rarity)
			qb_check(ok_rar, "%s on the ground is %s, as the tables of the foes slain say" % [k.d.id, k.d.rarity])
			qb_check((k.pos as Vector3).distance_to(ow.hero_pos) < 16.0 and (k.node as Node3D).visible, "%s lies where the fight was, visible" % k.d.id)
		laid += live.size()
		while ow.loot != null and not ow.loot.live.is_empty():
			var k: Dictionary = ow.loot.live[0]
			var before := Run.mat(k.d.id)
			var owned: bool = Run.data.inventory.has(k.d.id)
			_ar_put(k.pos)
			await _qb_frames(3)
			qb_check(not ow.loot.live.has(k), "walking onto %s picks it up" % k.d.id)
			if Craft.MATS.has(k.d.id):
				qb_check(Run.mat(k.d.id) == before + int(k.d.n), "%s is in the bag (%d)" % [k.d.id, Run.mat(k.d.id)])
			else:
				qb_check(owned or Run.data.inventory.has(k.d.id), "%s is in the inventory" % k.d.id)
			picked += 1
	qb_check(picked >= 3, "three drops picked up in %d fights (%d laid)" % [duels, laid])
	qb_check((Run.data.looted as Array).has("thrall"), "the save marks the thrall table's first kill")
	# 3. The save keeps it; a save from before loot (no "looted") loads.
	var mats1 := (Run.data.mats as Dictionary).duplicate()
	qb_check(str(mats1) != str(mats0), "the bag changed: %s" % str(mats1))
	var keep_ns := Run.no_save
	Run.no_save = false
	Run.save()
	Run.loaded = false
	Run.ensure_loaded()
	qb_check(Run.data.mats == mats1 and (Run.data.looted as Array).has("thrall"), "the bag and the first kills survive a save and a load")
	Run.data.erase("looted")
	Run.save()
	Run.loaded = false
	Run.ensure_loaded()
	qb_check(Run.data.get("looted") is Array and Run.data.mats == mats1, "an old save without looted loads")
	Run.no_save = keep_ns
	# 4. A region change clears the ground; the nodes are kept for the next drops.
	ow.lay_loot(ow.hero_pos + Vector3(4, 0, 0), [{"id": "bone", "n": 1, "rarity": "common"}])
	var pool: int = ow.loot.root.get_child_count()
	ow.loot.clear()
	ow.lay_loot(ow.hero_pos + Vector3(4, 0, 0), [{"id": "bone", "n": 1, "rarity": "common"}])
	qb_check(ow.loot.live.size() == 1 and ow.loot.root.get_child_count() == pool, "after a region change the ground is clear and a new drop reuses a pooled pickup")
	var bones := Run.mat("bone")
	ow.loot.clear(true)
	ow.loot.clear(true)
	qb_check(ow.loot.live.is_empty() and Run.mat("bone") == bones + 1, "crossing the region boundary packs the remaining bone exactly once")
	if preload("res://scripts/look.gd").cel():
		var found: Dictionary = {} if ow.loot._finds.is_empty() else ow.loot._finds.back()
		qb_check(found.get("id") == "bone" and found.packed and not found.note.is_empty(), "the packed bone has a use in the field HUD")
	var fails := int(Engine.get_meta("qb_fails", 0))
	print("LOOTBOT DONE" if fails == 0 else "LOOTBOT FAILED %d" % fails)
	ow.get_tree().quit()


## Screens for the lane's pictures (tools/loot_shots.js): `--questbot=loot-shot-<ground|popup|rare|legendary>`, best with
## `--look=cel`. Prints "SHOT ready <name>".
func _lt_shot(which: String) -> void:
	Engine.time_scale = 1.0
	var at := Land.START + Vector3(3, 0, -8)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--loot-at="):
			var pp := a.trim_prefix("--loot-at=").split(",")
			at = Vector3(float(pp[0]), 0, float(pp[1]))
	await _ar_ready(at)
	_ar_put(at)
	await _qb_frames(10)
	var fwd := Vector3(-sin(ow.cam_yaw), 0, -cos(ow.cam_yaw))
	var side := Vector3(fwd.z, 0, -fwd.x)
	match which:
		"pile":
			ow.lay_loot(at + fwd * 2.5, [{"id": "bone", "n": 2, "rarity": "common"}, {"id": "cinder", "n": 1, "rarity": "common"}, {"id": "crown_shard", "n": 1, "rarity": "rare"}])
			await _qb_frames(4)
			_ar_put(at + fwd * 2.5, ow.cam_yaw)
			await _qb_frames(8)
		"ground":
			var row := [["bone", "common"], ["warden_bell", "uncommon"], ["crown_shard", "rare"], ["ballad_breaker", "legendary"]]
			for i in row.size():
				ow.lay_loot(at + fwd * (3.0 + 1.2 * i) + side * (1.6 + float(i) * 1.7), [{"id": row[i][0], "n": 1, "rarity": row[i][1]}])
			await _qb_frames(30)
		"popup":
			ow.lay_loot(at + fwd * 1.6, [{"id": "crown_shard", "n": 1, "rarity": "rare"}])
			ow.lay_loot(at + fwd * 5.0 + side * 2.0, [{"id": "cinder_vial", "n": 1, "rarity": "rare"}, {"id": "bone", "n": 1, "rarity": "common"}])
			await _qb_frames(4)
			_ar_put(at + fwd * 1.6, ow.cam_yaw)
			await _qb_frames(3)
		"rare", "legendary", "uncommon":
			var wid: String = {"rare": "stormcleaver", "legendary": "ballad_breaker", "uncommon": "wardens_brand"}[which]
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--loot-weapon="):
					wid = a.trim_prefix("--loot-weapon=")
			Run.data.inventory.append(wid)
			Run.equip(wid)
			ow.refresh_hero()
			await _qb_frames(10)
			var yaw := ow.cam_yaw
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--loot-yaw="):
					yaw += float(a.trim_prefix("--loot-yaw="))
			ow.hero_yaw = yaw
			ow.hero.rotation.y = yaw
			ow.hero.play(&"taunt")
			await _qb_frames(30)
	print("SHOT ready %s" % which)
