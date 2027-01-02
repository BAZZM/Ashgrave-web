extends Node3D
## Debug only: the scenes of the Stage 3 proof (docs/CHAR_PROOF.md), loaded by overworld.gd's look test for
## `--looktest=proof-NAME` together with `--rig --look=a`. Only in a `tools/build.py --rig` (or --looktest) pack.
##   proof-sets     the heir in the starting set and in the Warden set, side by side. `--proof-yaw=DEG` turns both.
##   proof-hero     the heir close. `--proof-set=start|warden`; `--proof-bump` adds relief from the grain,
##                  `--proof-nodetail` drops the grain (owner question 3 of docs/FIDELITY.md).
##   proof-brand    the Warden's Brand at upgrade levels 0, 1 and 2, blades raised.
##   proof-cast     the heir beside the Field Thrall.
##   proof-sil      one figure alone against white, for the silhouette measure (tools/proof_shots.py sil), drawn black
##                  with `--proof-sil`. `--proof-fig=start|warden|brand0|brand1|brand2|thrall`, or
##                  `mann-start`, `mann-warden`, `mann-thrall` for today's mannequin of the same look (its triangles),
##                  `--proof-view=land|duel|foe` (the land camera behind an idle figure; the duel camera with the figure
##                  where the heir stands; the duel camera with the figure where the foe stands),
##                  `--proof-pose=idle|over|right|left|thrust` (a wind-up held at its end), `--proof-part=Brand`
##                  (only the meshes whose name starts so: a weapon alone).
##   proof-line     the roll-out's cast in a row (docs/CHAR_PROOF.md section 6). `--proof-row=sets|kit|arms-a|arms-b|wild|
##                  guardians|elites|lessers|folk-a|folk-b`, or `--proof-figs=a,b,c` (any names fig() takes).
##                  `--proof-hall=ID` dresses foes as they are met in that dungeon hall.
##                  `--proof-move=walk|run|fight` sets them moving once dressed, at a fifth of the speed, so a row of
##                  pictures shows how clothes and feet follow. `--proof-pose=` as above; `--proof-mann` draws today's mannequins of the same looks.
##                  `--proof-cut=L|R|U|D|F|ready` stands every figure at another moment of that cut of its weapon's family (F:
##                  the killing blow; foeL, foeR, foeO, foeT, foeS: a duel's foe; hitL, hitR, hitG: struck, `--proof-fov=12` for a long strip), `--proof-dt=0.05` seconds apart: one figure `--proof-times=8` over is a strip.
##                  `--proof-gap=` sets the room between them.
##                  `--proof-near=2.5` holds the camera on the first one's face; `--proof-stage=N` is Mac's round (mac_look.gd).
##   proof-crowd    the crowded land of docs/FIDELITY.md 1.6: the heir, 3 foes, 8 villagers and 6 other players (18), or
##                  with `--proof-n=12` the heir, 3 foes, 4 villagers and 4 players, all animating, seen by the land
##                  camera. `--proof-mann` for mannequins, `--proof-fullrate` to animate every figure every frame.
##                  Prints `PROOF crowd ...` (how many figure-frames animated, sat out or were not drawn).
##   proof-faces    head and shoulders of each of `--proof-figs=`, one after another, for the tally's pictures: each is printed
##                  as `FACE <name> <neck x> <neck y> <png in base64>` on a magenta ground, then `FACES done` (tools/tally_faces.py).
##   proof-props    the land's structures and street props in a row (overworld_spots.gd, overworld_dress.gd).
## Every scene prints `PROOF ready NAME` when its picture can be taken, and `PROOF tris ...` with what is drawn.

const RigVisual := preload("res://scripts/rig_visual.gd")
const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const SUB := 1.0 / 60.0
const RigLooks := preload("res://scripts/rig_looks.gd")
## The heir in named kits: `weapon/helm/armour/shield/ranged/spell` (empty keeps the starting item), then `@level`.
const KITS := {
	"start": "", "warden": "wardens_brand/watchers_helm/wardens_plate/tower_shield", "duelist": "twin_fangs/duelists_hood/duelists_leathers/buckler",
	"hunter": "frostbite_pair/duelists_hood/duelists_leathers/buckler/hunters_bow@2", "knives": "iron_longsword/plain_sallet/worn_plate/heater/throwing_knives/ember_bolt@2",
	"heron_set": "heron_blade/heron_kasa/heron_robe/heron_lily", "heron_twin": "reed_cutters/heron_kasa/heron_robe/heron_lily", "heron_great": "weir_breaker/heron_kasa/heron_robe/heron_lily",
	"wick_set": "wick_trimmer/wickkeepers_hood/soot_robe/brazier_lid", "wick_twin": "moth_sickles/wickkeepers_hood/soot_robe/brazier_lid", "wick_great": "long_lamp/wickkeepers_hood/soot_robe/brazier_lid",
	"paper_set": "red_margin/page_mask/folded_robe/writ_fan", "paper_twin": "unwritten_pair/page_mask/folded_robe/writ_fan", "paper_great": "last_word/page_mask/folded_robe/writ_fan",
	"cairn_set": "grit_club/antler_helm/cairn_plate/kerbstone", "cairn_twin": "quarry_picks/antler_helm/cairn_plate/kerbstone", "cairn_great": "capstone/antler_helm/cairn_plate/kerbstone",
	"pine_set": "graft_knife/moss_kasa/bark_coat/knot_board", "pine_twin": "pine_shears/moss_kasa/bark_coat/knot_board", "pine_great": "root_maul/moss_kasa/bark_coat/knot_board",
	"drum_set": "hide_knife/drummers_jingasa/drum_coat/drumhead", "drum_twin": "thunder_sticks/drummers_jingasa/drum_coat/drumhead", "drum_great": "thunder_mallet/drummers_jingasa/drum_coat/drumhead",
	"glass_set": "kiln_edge/blowers_mask/annealed_coat/the_pane", "glass_twin": "glass_fangs/blowers_mask/annealed_coat/the_pane", "glass_great": "gathering_iron/blowers_mask/annealed_coat/the_pane",
	"sumi_set": "wet_paint/tall_hat/good_smock/unfinished_scroll", "sumi_twin": "dot_and_cross/tall_hat/good_smock/unfinished_scroll", "sumi_great": "the_blot/tall_hat/good_smock/unfinished_scroll",
	"sumi_brush": "reet_big_brush/tall_hat/good_smock/unfinished_scroll", "sumi_pole": "long_downstroke/tall_hat/good_smock/unfinished_scroll", "sumi_chain": "run_on_sentence/tall_hat/good_smock/unfinished_scroll",
	"sumi_staff": "see_me_after/tall_hat/good_smock/unfinished_scroll", "sumi_scythe": "crossing_out/tall_hat/good_smock/unfinished_scroll",
	"mac_spares": "twin_fangs/macs_spares",
	"neil_set": "iron_longsword/neilseal_hood/neilseal_armour/neilseal_shield",
	"w_wading_spear": "wading_spear/heron_kasa/heron_robe/heron_lily",
	"w_eel_line": "eel_line/heron_kasa/heron_robe/heron_lily",
	"w_reed_staff": "reed_staff/heron_kasa/heron_robe/heron_lily",
	"w_pruning_pole": "pruning_pole/moss_kasa/bark_coat/knot_board",
	"w_ivy_snare": "ivy_snare/moss_kasa/bark_coat/knot_board",
	"w_rooted_staff": "rooted_staff/moss_kasa/bark_coat/knot_board",
	"w_long_snuffer": "long_snuffer/wickkeepers_hood/soot_robe/brazier_lid",
	"w_censer_chain": "censer_chain/wickkeepers_hood/soot_robe/brazier_lid",
	"w_taper_staff": "taper_staff/wickkeepers_hood/soot_robe/brazier_lid",
	"w_bearers_pole": "bearers_pole/drummers_jingasa/drum_coat/drumhead",
	"w_rattle_chain": "rattle_chain/drummers_jingasa/drum_coat/drumhead",
	"w_storm_baton": "storm_baton/drummers_jingasa/drum_coat/drumhead",
	"w_ruling_pen": "ruling_pen/page_mask/folded_robe/writ_fan",
	"w_red_ribbon": "red_ribbon/page_mask/folded_robe/writ_fan",
	"w_brush_staff": "brush_staff/page_mask/folded_robe/writ_fan",
	"w_menhir_pike": "menhir_pike/antler_helm/cairn_plate/kerbstone",
	"w_plumb_line": "plumb_line/antler_helm/cairn_plate/kerbstone",
	"w_dowsing_staff": "dowsing_staff/antler_helm/cairn_plate/kerbstone",
	"w_blowpipe": "blowpipe/blowers_mask/annealed_coat/the_pane",
	"w_glass_thread": "glass_thread/blowers_mask/annealed_coat/the_pane",
	"w_punty_rod": "punty_rod/blowers_mask/annealed_coat/the_pane",
	"w_hay_reaper": "hay_reaper", "w_crow_moon": "crow_moon/duelists_hood/duelists_leathers/buckler",
	"pyreknight": "pyre_greatsword/watchers_helm/wardens_plate/tower_shield//frost_bind@2", "storm": "stormcleaver/plain_sallet/worn_plate/buckler//ward@2",
}
const ROWS := {
	"sets": ["start", "warden", "duelist"],
	"kit": ["hunter", "knives", "pyreknight", "storm"],
	"arms-a": ["w:iron_longsword@0", "w:iron_longsword@1", "w:iron_longsword@2", "w:wardens_brand@0", "w:wardens_brand@1", "w:wardens_brand@2", "w:twin_fangs@0", "w:twin_fangs@1", "w:twin_fangs@2"],
	"arms-b": ["w:frostbite_pair@0", "w:frostbite_pair@1", "w:frostbite_pair@2", "w:pyre_greatsword@0", "w:pyre_greatsword@1", "w:pyre_greatsword@2", "w:stormcleaver@0", "w:stormcleaver@1", "w:stormcleaver@2"],
	"wild": ["thrall", "bandit", "poacher", "wight", "hexer", "brute", "keeper", "seer", "pyre"],
	"guardians": ["guardian1", "guardian2", "guardian3", "guardian4", "guardian5"],
	"elites": ["elite1", "elite2", "elite3", "elite4", "elite5"],
	"lessers": ["lesser1", "lesser2", "lesser3", "lesser4", "lesser5"],
	"folk-a": ["npc_elder", "npc_alchemist", "npc_fisher", "npc_ranger", "npc_nan", "npc_oswin"],
	"folk-b": ["npc_villager0", "npc_villager1", "npc_villager2", "npc_smith", "npc_store", "npc_task"],
}
## The crowded land: who stands where, seen from behind the heir (x to the right, z away from the camera is negative).
const CROWD := [
	["start", 0.0, 0.0], ["thrall", -2.6, -4.2], ["bandit", 2.4, -5.0], ["wight", 0.4, -7.6],
	["npc_elder", -4.6, -6.4], ["npc_fisher", 4.8, -7.4], ["npc_villager0", -1.6, -10.4], ["npc_villager1", 3.0, -11.0],
	["warden", -3.4, -1.6], ["duelist", 3.6, -2.2], ["hunter", -6.2, -9.6], ["knives", 6.6, -10.6],
	["npc_nan", -7.6, -13.0], ["npc_smith", 0.6, -13.6], ["npc_villager2", 6.0, -14.6], ["npc_store", -3.6, -15.6],
	["pyreknight", 1.6, -17.0], ["storm", -1.2, -4.0],
]
## The other looks the land gives its people, as overworld_places.gd builds them (smith, store, notice board).
const TRADE_LOOKS := {
	"smith": {"style": "knight", "scale": 1.0, "body": Color(0.45, 0.32, 0.2), "accent": Color(0.9, 0.7, 0.3)},
	"store": {"style": "duelist", "scale": 1.0, "body": Color(0.5, 0.42, 0.3), "accent": Color(0.3, 0.6, 0.3)},
	"task": {"style": "sentinel", "scale": 1.05, "body": Color(0.3, 0.3, 0.36), "accent": Color(0.8, 0.25, 0.2)},
}
## The duel's own numbers (duel.gd CAM_POS, CAM_LOOK, 55 degrees; duel_stage.gd PLAYER_STAND, FOE_STAND) and the land
## camera's (overworld_hero.gd: 6.6 behind, 3.3 up less Look.cam_drop, aimed 1.6 up plus Look.cam_lift, 60 degrees).
const DUEL_CAM := Vector3(0.55, 1.9, 4.4)
const DUEL_LOOK := Vector3(0.2, 1.8, -0.8)
const PLAYER_STAND := Vector3(-1.2, 0, 2.0)
const FOE_STAND := Vector3(0, 0, -0.75)

var rigs: Array = []
var _args := {}
var _cam: Camera3D
var _name := ""
var _frames := 0
var _crowd := false
var _dressed := false


## The look of anyone in the game: a land foe's id, `guardianN` / `eliteN` / `lesserN` (a tower foe of tier N),
## `npc_ID`, the heir in a kit of KITS, any of these heirs with `#N` for the clothes of rank N (1 to 6, 17 for the last
## one with every keepsake), `brandN` (the Warden set with the Brand at level N), `w:ITEM@LEVEL` (the
## starting set with that weapon) or `m:MODEL:FAMILY:SIZE` (with that model in hand, `size` as in items.json).
static func fig(which: String) -> Dictionary:
	which = which.get_slice("#", 0)
	var home: GDScript = load("res://scripts/homecoming.gd") if which.begins_with("npc_home_") else null  # a `--looktest` pack holds it
	if home != null:
		home.call(&"figures")
	if RigLooks.has_figure(which):
		var c: Dictionary
		if Land.FOES.has(which):
			c = (EnemyDef.make_wild(which).look as Dictionary).duplicate(true)
		elif Content.dict("foes", "quest").has(which):
			c = (EnemyDef.make_wild(which).look as Dictionary).duplicate(true)
		elif Content.dict("foes", "roaming").has(which):
			c = ((load("res://scripts/%s.gd" % which) as GDScript).call(&"look") as Dictionary).duplicate(true)
		elif which.begins_with("npc_"):
			var id := which.trim_prefix("npc_")
			var places: GDScript = load("res://scripts/overworld_places.gd")
			var looks: Dictionary = places.get_script_constant_map().NPC_LOOKS
			if home != null:
				c = home.call(&"dress", id.trim_prefix("home_"))
			elif TRADE_LOOKS.has(id):
				c = (TRADE_LOOKS[id] as Dictionary).duplicate(true)
			elif id.begins_with("villager"):
				c = Look.npc((looks.villager as Dictionary).duplicate(true), "villager", int(id.trim_prefix("villager")))
			else:
				c = Look.npc((looks[id] as Dictionary).duplicate(true), id)
		else:
			var tier := int(which.right(1))
			c = {"scale": 1.1} if tier == 0 else (EnemyDef.make_encounter(which.left(which.length() - 1), tier, 0).look as Dictionary).duplicate(true)
		c["rig"] = which
		return c
	var eq: Dictionary = Items.STARTING.duplicate()
	var lvl := 0
	var kit: String = KITS.get(which, "")
	if which.begins_with("brand"):
		kit = KITS.warden + "@" + which.trim_prefix("brand")
	elif which.begins_with("m:"):  # m:MODEL:FAMILY:SIZE, a weapon no item holds yet
		var m := which.split(":")
		Items.WEAPONS["proof_" + m[1]] = {"tier": 5, "name": m[1], "family": m[2], "element": "", "damage": 1.0, "lock": 0.3, "window": 0.0,
			"break_mult": 1.0, "price": 0, "model": m[1], "size": float(m[3]) if m.size() > 3 else 1.0}
		kit = "proof_" + m[1]
	elif which.begins_with("w:"):
		kit = which.trim_prefix("w:")
	if kit.contains("@"):
		lvl = int(kit.get_slice("@", 1))
		kit = kit.get_slice("@", 0)
	var slots := ["weapon", "helm", "armour", "shield", "ranged", "spell"]
	var ids := kit.split("/")
	for i in mini(ids.size(), slots.size()):
		if ids[i] != "":
			eq[slots[i]] = ids[i]
	var c2 := Items.hero_look(eq, {eq.weapon: lvl})
	c2["eq"] = eq
	c2["lvl"] = lvl
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proof-edge="):
			c2["edge"] = int(a.trim_prefix("--proof-edge="))
	c2["shield"] = true
	c2["rig"] = "hero"
	return c2


func setup(mode: String, _seek: float) -> void:
	set_meta(&"dress_first", true)  # mj_figure.gd: these figures dress before the town behind them
	_name = mode
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proof-") and a.contains("="):
			_args[a.get_slice("=", 0).trim_prefix("--proof-")] = a.get_slice("=", 1)
	_cam = get_viewport().get_camera_3d()
	var yaw := deg_to_rad(float(_args.get("yaw", "0")))
	if _args.has("hall"):
		Run.halls()["here"] = str(_args.hall)
	match mode:
		"proof-sets":
			_add("start", Vector3(-0.95, 0, 0), PI + 0.3 + yaw)
			_add("warden", Vector3(0.95, 0, 0), PI - 0.3 + yaw)
			_aim(Vector3(0, 1.5, 5.6), Vector3(0, 1.05, 0), 36.0)
		"proof-hero":
			_add(String(_args.get("set", "start")), Vector3.ZERO, PI + 0.45 + yaw)
			var wide := String(_args.get("set", "start")) != "start"
			_aim(Vector3(0.3, 1.5, 5.4 if wide else 4.3), Vector3(0, 1.05, 0), 36.0)
		"proof-brand":
			for i in 3:
				var r := _add("brand%d" % i, Vector3(-2.7 + 2.7 * i, 0, 0), PI + 0.15 + yaw)
				_pose(r, "over")
			_aim(Vector3(0, 1.9, 10.5), Vector3(0, 1.45, 0), 36.0)
		"proof-cast":
			_add("start", Vector3(-1.0, 0, 0), PI + 0.3 + yaw)
			var t := _add("thrall", Vector3(1.0, 0, 0), PI - 0.3 + yaw)
			t.scale = Vector3.ONE * 1.1
			_aim(Vector3(0, 1.5, 5.8), Vector3(0, 1.1, 0), 36.0)
		"proof-line":
			var names: Array = ROWS.get(String(_args.get("row", "sets")), ROWS.sets)
			if _args.has("figs"):
				names = Array(String(_args.figs).split(","))
			if names.size() == 1:
				for i in int(_args.get("times", "1")) - 1:
					names.append(names[0])
			var mann := "--proof-mann" in OS.get_cmdline_user_args()
			var widest := float(_args.get("gap", "1.0"))
			for nm in names:
				widest = maxf(widest, float(fig(nm).get("scale", 1.0)))
			var step := 2.15 * widest
			var x0 := -0.5 * step * (names.size() - 1)
			_stage()
			for i in names.size():
				var r4 := _add(("mann-" if mann else "") + String(names[i]), STAGE + Vector3(x0 + step * i, 0, 0), PI + yaw + 0.25)
				_pose(r4, String(_args.get("pose", "idle")))
			var half := 0.5 * step * names.size() + 0.3
			var view := get_viewport().get_visible_rect().size
			var tall := 2.9 * widest if String(_args.get("pose", "idle")) == "idle" else 3.9 * widest
			var fov := float(_args.get("fov", "30"))  # a long strip wants a narrow one, or its ends are seen from aside
			var dist := maxf(half / (tan(deg_to_rad(fov / 2)) * view.x / view.y), 0.56 * tall / tan(deg_to_rad(fov / 2)))
			_aim(STAGE + Vector3(0, 0.62 * tall, dist), STAGE + Vector3(0, 0.46 * tall, 0), fov)
		"proof-faces":
			_faces()
		"proof-props":  # the land's and the streets' props in a row: `--proof-keys=arch,well --proof-gap=3 --proof-tall=4`
			_stage()
			var keys := String(_args.get("keys", "arch")).split(",")
			var gap := float(_args.get("gap", "3"))
			var list := []
			for i in keys.size():
				list.append([keys[i], Transform3D(Basis(Vector3.UP, yaw + 0.35), STAGE + Vector3((i - 0.5 * (keys.size() - 1)) * gap, 0, 0))])
			Run.Quality.addon()  # its script is in that pack
			(load("res://scripts/overworld_spots.gd") as GDScript).call(&"add", self, list)
			var tall2 := float(_args.get("tall", "4"))
			_aim(STAGE + Vector3(0, 0.75 * tall2, 0.5 * gap * keys.size() / tan(deg_to_rad(15.0)) * 0.6), STAGE + Vector3(0, 0.45 * tall2, 0), 30.0)
		"proof-crowd":
			var n := int(_args.get("n", "18"))
			var mann2 := "--proof-mann" in OS.get_cmdline_user_args()
			var who: Array = CROWD.duplicate()
			if n <= 12:  # the phone's crowd: the heir, 3 foes, 4 villagers, 4 players
				who = who.slice(0, 12)
			RigVisual.half_rate = "--proof-fullrate" not in OS.get_cmdline_user_args()
			for w in who:
				var r5 := _add(("mann-" if mann2 else "") + String(w[0]), Vector3(w[1], 0, w[2]), 0.0 if w[0] == "start" else PI + sin(float(w[1])) * 0.8, false)
				r5.call("set_walk", 0.0)
			_aim(Vector3(0, 3.3 - Look.cam_drop(), 6.6), Vector3(0, 1.6 + Look.cam_lift(), 0), 60.0)
			_crowd = true
		"proof-sil":
			var which := String(_args.get("fig", "start"))
			var view := String(_args.get("view", "land"))
			var at := Vector3.ZERO
			var face := 0.0
			if view == "duel":
				at = PLAYER_STAND
			elif view == "foe":
				at = FOE_STAND
				face = PI
			var r2 := _add(which, at, face)
			if which.ends_with("thrall"):
				r2.scale = Vector3.ONE * 1.1
			_pose(r2, String(_args.get("pose", "idle")))
			var part := String(_args.get("part", ""))
			var black: StandardMaterial3D = null
			if which.begins_with("mann-") and "--proof-sil" in OS.get_cmdline_user_args():
				black = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Color.BLACK, "disable_fog": true})
			for mi in r2.find_children("*", "MeshInstance3D", true, false):
				if part != "" and not String(mi.name).begins_with(part):
					(mi as MeshInstance3D).visible = false
				if black != null:
					(mi as MeshInstance3D).material_override = black
			if view == "land":
				_aim(Vector3(0, 3.3 - Look.cam_drop(), 6.6), Vector3(0, 1.6 + Look.cam_lift(), 0), 60.0)
			else:
				_aim(DUEL_CAM, DUEL_LOOK, Look.fov(55.0, get_viewport().get_visible_rect().size))
			_backdrop(at)
	var ow := get_parent().get_parent()
	if not rigs.is_empty() and ow != null and "hero_pos" in ow:
		ow.hero_pos = (rigs[0] as Node3D).global_position  # the coal's light rides with the hidden hero: put it at the heir
	var tris := 0
	var draws := 0
	for r3 in rigs:
		var own := 0
		var own_draws := 0
		for mi in (r3 as Node).find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).mesh
			if m != null and (mi as MeshInstance3D).is_visible_in_tree():
				own_draws += 1
				own += m.get_faces().size() / 3
		print("PROOF figure %s triangles=%d meshes=%d" % [(r3 as Node).get_meta("fig", "?"), own, own_draws])
		tris += own
		draws += own_draws
	print("PROOF tris scene=%s figures=%d triangles=%d meshes=%d" % [mode, rigs.size(), tris, draws])


## One figure at a time, so that a whole cast needs no more memory than one of it.
func _faces() -> void:
	_backdrop(STAGE)
	for wall in find_children("*", "MeshInstance3D", true, false):
		((wall as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(1, 0, 1)
	for want in String(_args.get("figs", "thrall")).split(","):
		var nm := want.trim_suffix("!")  # "dashi!": without what is in the hands, for one who holds it before the face
		var r := _add(nm, STAGE, PI + 0.42)
		for i in 600:
			await get_tree().process_frame
			if i > 8 and _is_dressed(r):
				break
		r.call("play", &"idle")
		for i in 3:
			_tick(r, 0.4)
			await get_tree().process_frame
		if want != nm:
			for at in r.find_children("*", "BoneAttachment3D", true, false):
				if "hand" in String((at as BoneAttachment3D).bone_name).to_lower():
					(at as Node3D).visible = false
		var k := float(fig(nm).get("scale", 1.0))
		var sk: Skeleton3D = r.get("_sk")
		var head := Vector3.ZERO
		for i in 6:  # the first readings can be of a body that has not settled into its pose
			head = sk.to_global(sk.get_bone_global_pose(sk.find_bone("head")).origin)
			_aim(to_local(head) + Vector3(0, -0.05, 5.6) * k, to_local(head) + Vector3(0, 0.14, 0) * k, 26.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var side := img.get_height()
		var left := (img.get_width() - side) / 2
		img = img.get_region(Rect2i(left, 0, side, side))
		var neck := _cam.unproject_position(head) * side / get_viewport().get_visible_rect().size.y
		print("FACE %s %d %d %s" % [nm, int(neck.x) - left, int(neck.y), Marshalls.raw_to_base64(img.save_png_to_buffer())])
		rigs.erase(r)
		r.queue_free()
	print("FACES done")


func _add(which: String, pos: Vector3, yaw: float, frozen := true) -> Node3D:
	var mann := which.begins_with("mann-")
	var r: FighterVisual = PlaceholderVisual.new() if mann else RigVisual.new()
	var cfg := fig(which.trim_prefix("mann-"))
	r.set_meta("fig", which)
	if which.contains("#"):
		cfg["me"] = true
		r.set_meta(&"lineage_try", int(which.get_slice("#", 1)))
	r.set("manual_clock", frozen)
	if mann:  # the mannequin builds itself on entering the tree
		r.set("has_shield", cfg.get("style", "") == "hero")
		add_child(r)
	r.configure(cfg)
	if not mann:
		add_child(r)
	r.position = pos
	r.rotation.y = yaw
	rigs.append(r)
	if frozen:
		_tick(r, 0.5)
	return r


func _pose(r: Node3D, pose: String) -> void:
	var dirs := {"left": AttackDef.Dir.LEFT, "right": AttackDef.Dir.RIGHT, "over": AttackDef.Dir.OVER, "thrust": AttackDef.Dir.THRUST}
	if dirs.has(pose) and r.has_method("tick"):
		r.call("play", &"windup", dirs[pose], 1.0)
		_tick(r, 0.7)


func _tick(r: Node3D, t: float) -> void:
	if not r.has_method("tick"):
		return
	var left := t
	while left > 1e-6:
		var h := minf(SUB, left)
		r.call("tick", h)
		left -= h


func _aim(pos: Vector3, look: Vector3, fov: float) -> void:
	_cam.position = pos
	_cam.look_at(get_parent().to_global(look))
	_cam.fov = fov


## A bare soot floor high above the land, so nothing of the village stands in a line-up's picture.
const STAGE := Vector3(0, 70, 0)


func _stage() -> void:
	var m := Mats.fresh({"albedo_color": Color("#2E2A29"), "roughness": 1.0})
	var floor_ := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(400, 400)
	floor_.mesh = q
	floor_.material_override = m
	floor_.rotation.x = -PI / 2
	floor_.position = STAGE
	add_child(floor_)


## White behind and under the figure, unlit and unfogged, so a threshold finds the outline.
func _backdrop(at: Vector3) -> void:
	var white := Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Color.WHITE, "disable_fog": true,
		"cull_mode": BaseMaterial3D.CULL_DISABLED})
	var floor_ := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(60, 60)
	floor_.mesh = q
	floor_.material_override = white
	floor_.rotation.x = -PI / 2
	floor_.position = at + Vector3(0, 0.01, 0)
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_)
	var wall := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(80, 40)
	wall.mesh = q2
	wall.material_override = white
	wall.position = at + Vector3(0, 10, -12)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall)


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 12:
		print("PROOF ready %s" % _name)
	# The default figures (mj_figure.gd) stream in and dress over some frames: a picture of them waits for this line.
	if not _dressed and _frames > 12 and rigs.all(_is_dressed):
		_dressed = true
		for r in rigs:  # the last to be dressed has had one step of its clock, and would be held half way out of its first pose
			if not _args.has("cut"):
				_tick(r, 0.6)
		if _args.has("cut"):
			_cut(str(_args.cut), float(_args.get("dt", "0.05")))
		if _args.has("stage"):  # Mac's clothes of that round
			for r in rigs:
				for n in str(_args.stage).split(","):  # several: one after another, to see the last undo the others
					load("res://scripts/mac_look.gd").call(&"stage", r, int(n))
		print("PROOF dressed %s" % _name)
		if _args.has("move"):
			Engine.time_scale = float(_args.get("slow", "0.2"))
			for r in rigs:
				r.set("manual_clock", false)
	if _dressed and _args.has("move"):
		_move(delta)
	if _dressed and _args.has("near"):  # the camera stays on the first one's face: `--proof-near=` metres away
		var sk: Skeleton3D = (rigs[0].get("_mj") as Node).get("_msk")
		var at := to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("head")) * Vector3(0, 0.19, 0.02)))
		_aim(at + Vector3(0, 0.05, 1) * float(_args.near), at, 26.0)
	if _crowd and _frames % 60 == 0:
		var st: Dictionary = RigVisual.stat
		print("PROOF crowd figures=%d frames=60 animated=%d sat_out=%d not_drawn=%d half_rate=%s" % [rigs.size(), st.ticks, st.skips, st.hidden, RigVisual.half_rate])
		st.ticks = 0
		st.skips = 0
		st.hidden = 0


## `--proof-cut=`: figure i stands i steps of `dt` into the cut its weapon's family makes that way.
func _cut(way: String, dt: float) -> void:
	for i in rigs.size():
		var r: Node3D = rigs[i]
		var fam := str(Items.info(str((r.get(&"_eq") as Dictionary).get("weapon", ""))).get("family", "longsword"))
		var feel: Dictionary = load("res://scripts/combat_tune.gd").WEAPON[fam]
		r.set(&"moveset", fam)
		r.call(&"play", &"idle")
		_tick(r, 0.5)
		if way.contains("_"):  # any clip of the library by name, for reading its times
			r.call(&"debug_pose", StringName(way), dt * i)
			_tick(r, 0.0)
		elif way.begins_with("war"):  # warL, warR, warO: a windup of 0.6 s and its blow, as War plays them
			var to: int = {"L": 0, "R": 1, "O": 2}[way.right(1)]
			r.set(&"moveset", "")
			r.set(&"swings", fam)
			r.call(&"play", &"windup", to, 0.6)
			_tick(r, minf(dt * i, 0.6))
			if dt * i >= 0.6:
				r.call(&"play", &"strike", to, 0.2)
				_tick(r, dt * i - 0.6)
			continue
		elif way.begins_with("foe"):  # foeL, foeR, foeO, foeT: a duel's foe, a windup of 1 s and its blow; foeS: it stands on guard
			r.set(&"moveset", "")
			r.set(&"on_guard", true)
			r.call(&"play", &"idle")
			_tick(r, 1.0)
			if way == "foeS":
				_tick(r, dt * i)
				continue
			var at: int = {"L": 0, "R": 1, "O": 2, "T": 3}[way.right(1)]
			r.call(&"play", &"windup", at, 1.0)
			_tick(r, minf(dt * i, 1.0))
			if dt * i >= 1.0:
				r.call(&"play", &"strike", at, 0.1)
				_tick(r, dt * i - 1.0)
			continue
		elif way.begins_with("hit"):  # hitL, hitR: struck on that side; hitG: on the guard
			r.call(&"play", &"guard" if way == "hitG" else &"hit", -1 if way == "hitL" else 1, 0.12)
		elif way == "F":
			r.call(&"play", &"finisher", 1, feel.finish)
		elif way != "ready":
			r.call(&"play", &"slash", {"L": -1, "R": 1, "U": 2, "D": 3}[way], feel.swing)
		_tick(r, dt * i)


## `--proof-move=`: what every figure in the row does, and the seconds each step of the fight starts at.
const FIGHT := [[0.1, &"windup", AttackDef.Dir.LEFT, 0.6], [0.7, &"strike", AttackDef.Dir.LEFT, 0.1], [1.3, &"hit", 0, 0.3],
	[1.8, &"windup", AttackDef.Dir.OVER, 0.6], [2.4, &"strike", AttackDef.Dir.OVER, 0.1], [3.0, &"dodge", 1, 0.35], [3.6, &"idle", 0, 0.3]]
var _moved := 0.0
func _move(delta: float) -> void:
	var was := _moved
	_moved += delta
	for r in rigs:
		if _args.move != "fight":
			r.set(&"_test_v", 9.5 if _args.move == "run" else 3.0)
			continue
		for s in FIGHT:
			if was <= s[0] and _moved > s[0]:
				r.call(&"play", s[1], s[2], s[3])


## Whether a figure wears its outfit (or never had one to wear). A held figure's clock stands still, so it is posed anew.
func _is_dressed(r: Node3D) -> bool:
	var mj: Variant = r.get(&"_mj")
	if mj is Node and ((mj as Node).get(&"_taken") != true or (_args.has("cut") and str(mj.get(&"_wname")) != "" and not is_instance_valid(r.get(&"_hold_node")))):
		return false
	_tick(r, SUB)
	return true
