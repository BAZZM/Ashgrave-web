class_name Duel
extends Node3D

enum EState {INTRO, IDLE, WINDUP, RECOVER, OPEN, FINISHER, DEAD}
enum PState {READY, DODGE, SWING, HIT, DEAD}

const DODGE_TIME := 0.46
const DODGE_IFRAME := 0.38
const PERFECT_DODGE := 0.18
const PERFECT_PARRY := 0.11
const WHIFF_LOCK := 0.34
const BUFFER_MS := 220
const CAM_POS := Vector3(0.55, 1.9, 4.4)
const CAM_LOOK := Vector3(0.2, 1.8, -0.8)
const TITLE_CAM := Vector3(4.6, 1.5, 1.8)
const TITLE_LOOK := Vector3(-0.3, 1.5, 0.2)

const COMBOS := [
	{"name": "TEMPEST", "seq": ["L", "R", "U", "D"], "mult": 3.0},
	{"name": "TEMPEST", "seq": ["R", "L", "U", "D"], "mult": 3.0},
	{"name": "CLEAVE", "seq": ["L", "L", "R", "R"], "mult": 2.2},
	{"name": "CLEAVE", "seq": ["R", "R", "L", "L"], "mult": 2.2},
	{"name": "FLURRY", "seq": ["L", "R", "L"], "mult": 1.35},
	{"name": "FLURRY", "seq": ["R", "L", "R"], "mult": 1.35},
]

const Tune := preload("res://scripts/combat_tune.gd")
const Tick := preload("res://scripts/combat_tick.gd")
const Rules := preload("res://scripts/combat_rules.gd")
const Look := preload("res://scripts/look.gd")
const Cutscene := preload("res://scripts/cutscene.gd")

## Held as plain nodes and loaded by path, never by class: these scripts name Duel, and two scripts that name each other keep
## their parsed text for good (docs/PERF_BUDGET.md, "Scripts that name each other").
var DuelFit: Variant = load("res://scripts/duel_fit.gd")
var fx: Node
var posture: Node
var ai: Node
var stage: Node
var pvp_net: Node
var panel: Node
## The test robots (duel_bot.gd), or null: loaded when an argument of BOT_ARGS is given, or when a test sets `_bot`
## itself (soak_bot.gd, world_bot.gd), so a player's session never compiles the script. See _need_bots.
var bots: Node
const BOT_ARGS := ["--autoplay=", "--golden=", "--shot=", "--hold=", "--fxshow="]

var host: Node3D
var player: FighterVisual
var enemy: FighterVisual
var foes: Array = []
## Room laws (docs/DUNGEONS.md): {law: params}, set by a host before the duel is added to the tree. duel_laws.gd is
## loaded for them; with none, `law` is null and every law_* below hands back what it was given.
## The conductor of a group fight (duel_group.gd) reads the same dictionary: any number of Tune.GROUP by name (gap_min,
## pending_max...), `party` (the most foes) and `ban` (answers not allowed: "L", "R", "U", "D", "block", "dodge").
var laws := {}
var law: Node = null
## The index in `foes` of the foe that fell last (-1: none yet); a law hears "foe_down" after it is set.
var last_down := -1
var others: Array = []
var slain: Array = []
## The conductor of a fight with more than one foe (duel_group.gd, docs/GROUP_FIGHTS.md), or null: one-on-one and PvP.
var group: Node
## A beat of a group fight ended: the beat (duel_group.gd) and how: parry, perfect, dodge, block, crush, hit, broken.
signal beat_answered(beat: Dictionary, how: String)

var pvp := {}
var pvp_turn := ""
var pvp_left := 0
var pvp_exec_until := 0
var _enc := {}
var _spar := false  # a spar with the last bonsai (bonsai_law.gd): the fair hero of a duel between players, nothing spent, won or lost

var def: EnemyDef
var hud: Control
var sfx: Sfx
var cam: Camera3D
var sparks: CPUParticles3D
var sparks2: CPUParticles3D

var player_max_hp := 100.0
## The chance a blow that lands glances off the armour (Rules.glance_chance), set at the start of the fight.
var glance := 0.0
## Levels the foe stands above the hero past the free ones (Tune.GAP): 0 when matched, in the tutorial and in PvP.
var gap := 0.0
var _defence := 0.0
## Flasks drunk in this fight (a group fight allows Tune.GROUP.flasks).
var _group_flasks := 0
var _start_potions := 0
var _train_arg := {}


## Armour glances and the level gap follow whoever strikes: the mark (no arguments; after a change of mark too), or a
## flank of a group fight for the length of its blow (duel_group.gd).
func face_threat(enc := {}, kind := "") -> void:
	if not pvp.is_empty():
		return
	var lv := foe_level() if enc.is_empty() else level_of(enc)
	glance = Rules.glance_chance(_defence, lv, String(def.kind) if enc.is_empty() else kind)
	gap = 0.0 if tutorial else Rules.gap(lv, float(Run.combat_level()))
var shield_max := 60.0
var slash_damage := 7.0
var parry_window := 0.3
## The perfect part of the window; both are set for this foe by `_tune_reading`. Read them through
## `window()` and `perfect_window()`, which keep them inside the current attack's windup.
var perfect_parry := PERFECT_PARRY
## After a perfect parry: the letter of the counter swipe the ink arrow shows ("" when none).
var riposte := ""
## The last parry or counter swipe, graded for the HUD's ghost stroke (duel_read.gd `grade`); empty when none.
## kind: "swipe" (at a blow winding up), "dodge" (a thrust: no parry), "feint", "none" (hit with no swipe), "late"
## (the swipe came after the blow), "riposte". need: the swipe that was wanted. v: the swipe made (unit, screen).
## left, win, perf: seconds to the blow at the swipe, and the windows then. hit: it parried. ms: when.
var grade := {}
## Blade lock: the balance (0 to 1) while the blades are bound, -1 when they are not (Tune.READ lock_*).
var lock := -1.0
## The clash's lowest point (a close win is slow motion) and the time to its next spark.
var _lock_low := 1.0
var _lock_spark := 0.0
var surge_rate := 1.0
var dodge_max := 3
var leech := 0.0
var dodge_regen := 0.6
## A dodge takes this many times as long to come out of (a hexer's Mire, duel_roles.gd).
var dodge_slow := 1.0
var slash_lock := 0.24
var break_mult := 1.0
var perfect_block := 0.2
var family := "longsword"
## The equipped weapon's trait (items.json `trait`, Tune.TRAITS), "" for none.
var w_trait := ""
var element := ""
var burn := 0.0
var _burn_tick := 0.0
## What the worn dungeon gear does (Run.stats().fx, Tune.EFFECTS); empty in PvP.
var gear_fx := {}
var _test_fx := {}
## The procs of the weapon in hand, of a whole set and of a ring at work (duel_procs.gd), or null: there are none, or the foe is a player.
var procs: RefCounted
var _test_procs: Array = []
## The surge by the family in hand (duel_arts.gd), null until one is ready.
var art: RefCounted
## The ring worn allows no flask in a fight (Run.stats `dry`).
var dry := false
## The burn on the foe is a proc's: weaker than an ember blade's, and never the last blow.
var proc_burn := false
## The bleed on the foe faced: damage still to come, and the time to its next share.
var bleed := 0.0
var _bleed_tick := 0.0
## The paper double: 1 is ready to take a landed blow.
var _double := 0.0
var _mended := 0.0
var _mend_say := 0.0
## Whose blow is landing when it is not the mark's (duel_group.gd): a ward asks what element it strikes with.
var hit_by: EnemyDef = null
var chill := 0.0

var ranged_id := ""
## The bow or the knife to be seen in the hand (duel_ranged_look.gd, in the east's pack); null without a sidearm.
var ranged_look: Node
var shots := 0
var spell_id := ""
var mana := 0.0
var warded := false
## Whether the finisher offers to stay the hand: the Regent with all five relics held (_regent_spare, which is what
## an assignment sets), or a foe whose encounter carries `spare_flag` (see spare()).
var _regent_spare := false
var can_spare: bool:
	get:
		return _regent_spare or _spare_flag() != ""
	set(v):
		_regent_spare = v
var ranged_mult := 1.0
var spell_mult := 1.0
var mana_rate := 4.5
var _start_note := ""
var _glass := false  # Harry's glass hammer goes off as this fight begins (harry.gd)
var spared := false
## How the last guardian was left (finish, spare, throne or flood), for the ending's cutscene; "" otherwise.
var _ending := ""
## Test aid (`--ending=finish|spare|throne|flood`, with a bot): the foe is brought to the finisher a second into
## the fight and that ending is taken, so tools/check.js `endings` can read what each one writes.
var _auto_ending := ""
## The ending left no heir to walk out (the throne taken, or the heir's own hand on the sluice): the next heir
## wakes by the hearth, as after a death in the tower.
var _heir_gone := false
## A lethal execution would end the foe with no finisher; where the finisher holds a choice, that first _finish()
## is passed over and the choice is offered (see _damage_enemy).
var _hold_finish := false
var _fin_at := 0
var _sparing := false
var was_in_tower := false

var started := false
## The longest the opening waits for the fighters' figures (_process), and when that wait ends.
const LOAD_WAIT_MS := 12000
## ...and this much longer for each foe beside the mark.
const LOAD_WAIT_FLANK := 2500
var _load_wait := 0
var paused := false
var e_state := EState.INTRO
## The timers of the fight are whole ticks under tick combat (Tick.q; docs/TICK_COMBAT.md), plain seconds otherwise.
var e_timer := 1.4:
	set(v): e_timer = Tick.q(v)
## Real seconds the beaten foe waits to be finished (not a tick timer: slow motion must not stretch it).
var fin_left := 0.0
var e_hp := 0.0
var e_posture := 0.0
## How far the hero fell onto the foe to open this fight (overworld_interact.gd drop_attack); 0: an ordinary start.
var drop := 0.0
var e_speed := 1.0
var enraged := false
var open_reason := ""
var combo: Array = []
var combo_i := 0
var cur_attack: AttackDef
var windup_total := 1.0
var _feint_hold := 0.0:
	set(v): _feint_hold = Tick.q(v)

var p_state := PState.READY
var p_timer := 0.0:
	set(v): p_timer = Tick.q(v)
var p_hp := 0.0
var shield := 0.0
var blocking := false
var _block_wanted := false
var _block_time := -10.0
var _block_tick := -99
var dodge_dir := 0
var dodge_elapsed := 0.0:
	set(v): dodge_elapsed = Tick.q(v)
var dodge_charges := 3.0
var player_home := Vector3.ZERO
var super_meter := 0.0
var slash_seq: Array = []

var hit_combo := 0
var stats := {"time": 0.0, "parries": 0, "perfect": 0, "dodges": 0, "best_combo": 0, "hits_taken": 0,
	"sword_dmg": 0.0, "blocks": 0, "shots": 0, "casts": 0, "dmg_taken": 0.0, "execs": 0}
var result := ""
var reward := {}

var tutorial := false
var tutorial_hint := ""
## A one-time hint (`teach`): its words, and the real time in ms at which the HUD stops drawing them.
## The first elemental cut of a fight says whether the foe is weak to it or resists it.
var _el_told := false
var teach_id := ""
var teach_text := ""
var teach_until := 0
## When the scripted tutorial ended, in fight time: the HUD's general controls line runs from here.
var gesture_from := 0.0
var _tutorial_queue: Array = []
var _tutorial_slowed := false

var cinematic := 1.0
var _shake := 0.0
var _cam_offset_x := 0.0
var _look := TITLE_LOOK
## How tall the foe stands, feet to headgear (duel units), and how far the fight camera stands back so that all of it
## shows under the name panel (0 for a foe of ordinary height). Both by fit_camera (duel_fit.gd).
var foe_height := 0.0
## How far the top of its head or headgear stands above its head bone (the camera follows a leap by that bone).
var foe_crown := 0.0
var cam_tall := 0.0
## How far the fight camera leans over the hero's shoulder to hold a whole group (0 to 1; always 0 one-on-one).
var cam_pan := 0.0
## ...and how far it stands aside of a pillar, a tree or a wall (0 when nothing is in the way).
var cam_side := 0.0


## The fight camera's place and aim: CAM_POS and CAM_LOOK, moved back and up for a tall foe.
func cam_home() -> Vector3:
	return DuelFit.home_shot(cam_tall, cam_pan, cam_side)[0]


func cam_look() -> Vector3:
	return DuelFit.home_shot(cam_tall, cam_pan, cam_side)[1]


## Measure the foe and solve the fight camera again: when the fight begins, when the foe's figure is dressed
## (mj_figure.gd), when another foe is faced (duel_stage.gd) and when the window changes. `move` eases the camera there.
func fit_camera(move := true) -> void:
	if fx == null or cam == null or enemy == null:
		return
	foe_height = DuelFit.height(enemy)
	var head_at: Variant = DuelFit.head(enemy)
	foe_crown = clampf(foe_height - ((head_at as Vector3).y - enemy.global_position.y), 0.0, 2.0) if head_at != null else 0.0
	var k: float = DuelFit.home(self)
	if _bot != "":
		var h := get_viewport().get_visible_rect().size
		var head: Vector3 = DuelFit.feet(self) + Vector3(0.0, foe_height, 0.0)
		print("FIT foe=%s top_px=%d panel_px=%d cam_tall=%.3f height=%.2f view=%dx%d" % [enemy.get(&"_rig_kind"),
			roundi(DuelFit.frac(CAM_POS + DuelFit.BACK * k, CAM_LOOK + DuelFit.UP * k, Look.fov(55.0, h), head) * h.y),
			roundi(hud.panel_bottom()), k, foe_height, int(h.x), int(h.y)])
	var pan := 0.0
	var side := 0.0
	if DuelFit.crowd(self):
		var g: Vector3 = DuelFit.group_home(self)
		k = g.x
		pan = g.y
		side = g.z
	if host == null:
		# The standalone arena: nothing of its ring between this camera (where the fit puts it) and the foe.
		var ring := get_tree().current_scene.find_child("Arena", true, false) if is_inside_tree() else null
		if ring != null and ring.has_method(&"clear_view"):
			ring.call(&"clear_view", (ring as Node3D).to_local(to_global(DuelFit.home_shot(k, pan, side)[0])), (ring as Node3D).to_local(enemy.global_position))
	if is_equal_approx(k, cam_tall) and is_equal_approx(pan, cam_pan) and is_equal_approx(side, cam_side):
		return
	cam_tall = k
	cam_pan = pan
	cam_side = side
	if move and started and lock < 0.0 and not fx._clamp_ground:
		fx._cam_to(cam_home(), cam_look(), 0.6)


var _time_token := 0
var _base_time := 1.0
var _bot := ""
var _move_tw: Tween
var _hold_for: PackedStringArray = []
var _hold_until := 0
var _shot_path := ""
var _shot_when := "windup"
var _buf := {"kind": "", "v": Vector2.ZERO, "dir": 0, "ms": 0, "tk": 0}
## Tick combat (docs/TICK_COMBAT.md): the number of ticks played, the game time not yet played as a tick, the
## inputs waiting for the next tick, and the dice of the fight (its own, so a seed repeats a fight: `--tickseed=`).
var clock := Tick.Clock.new()
var _inq := Tick.Inputs.new()
var tick: int:
	get: return clock.tick
var _touch := false
var rng: RandomNumberGenerator
var _t := 0.0
var _met_before := false


func _ready() -> void:
	fx = (load("res://scripts/duel_fx.gd") as GDScript).new(self)
	posture = (load("res://scripts/duel_posture.gd") as GDScript).new(self)
	ai = (load("res://scripts/duel_enemy.gd") as GDScript).new(self)
	stage = (load("res://scripts/duel_stage.gd") as GDScript).new(self)
	pvp_net = (load("res://scripts/duel_pvp.gd") as GDScript).new(self)
	for part in [fx, posture, ai, stage, pvp_net]:
		add_child(part)
	if not laws.is_empty() and pvp.is_empty() and ResourceLoader.exists("res://scripts/duel_laws.gd"):
		law = (load("res://scripts/duel_laws.gd") as GDScript).new(self)
		add_child(law)
	if Run.args_ask(BOT_ARGS):
		_need_bots()
	randomize()
	if Tick.tick_mode():
		rng = RandomNumberGenerator.new()
	Run.ensure_loaded()
	var party: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tickseed=") and rng != null:
			rng.seed = int(a.trim_prefix("--tickseed="))
		if a.begins_with("--autoplay="):
			_bot = a.trim_prefix("--autoplay=")
			_base_time = 4.0
			if _bot.begins_with("pvp"):
				_bot = "pvp"
			if _bot != "tour" and host == null:
				Run.no_save = true
				Run.data = Run.defaults()
				Run.data.tutorial_done = true
				if Run.test_start != "":
					Run.test_seed()  # a duel bot on a test start (--start=act2): that hero, unsaved
		elif a.begins_with("--kind="):
			Run.encounter = {"id": "test", "kind": a.trim_prefix("--kind=")}
			Run.data.in_tower = true
		elif a.begins_with("--wild="):
			Run.encounter = {"id": "test", "wild": a.trim_prefix("--wild=")}
		elif a.begins_with("--party="):  # role:foe,role:foe (a role alone may be left out); the first is the mark
			for kv in a.trim_prefix("--party=").split(",", false):
				party.append([kv.get_slice(":", 0) if kv.contains(":") else "", kv.get_slice(":", 1) if kv.contains(":") else kv])
			Run.encounter = {"id": "test", "wild": party[0][1]}
		elif a.begins_with("--train="):  # --train=gap=1.5,speed=0.8: the training panel's numbers for this run (its COPY line)
			for kv in a.trim_prefix("--train=").split(",", false):
				_train_arg[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
		elif a.begins_with("--law="):  # --law=gap_min:1.2,party:2,ban:U,ban:block (a room's laws, `laws`)
			for kv in a.trim_prefix("--law=").split(",", false):
				if kv.get_slice(":", 0) == "ban":
					laws["ban"] = (laws.get("ban", []) as Array) + [kv.get_slice(":", 1)]
				else:
					laws[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))
		elif a.begins_with("--skills="):
			for sk in Craft.SKILLS:
				Run.data.skills[sk] = Craft.xp_for(int(a.trim_prefix("--skills=")))
		elif a.begins_with("--floor="):
			Run.data.floor = int(a.trim_prefix("--floor="))
		elif a.begins_with("--equip="):
			for id in a.trim_prefix("--equip=").split(","):
				Run.data.inventory.append(id)
				Run.equip(id)
				if Items.is_bow(id):
					Run.add_mat("arrow", 20)
		elif a.begins_with("--forge"):  # a generated weapon or armour (Run.forge_arg)
			Run.forge_arg(a)
		elif a.begins_with("--plus="):  # the equipped weapon as combined that many times (after --equip)
			Run.data.upgrades[String(Run.data.equipped.get("weapon", ""))] = int(a.trim_prefix("--plus="))
		elif a.begins_with("--garlic="):  # the purse, for a ring that pays with it
			Run.data.gold = int(a.trim_prefix("--garlic="))
		elif a.begins_with("--honed="):  # the equipped weapon's edge (after --equip)
			Run.set_edge(String(Run.data.equipped.get("weapon", "")), int(a.trim_prefix("--honed=")))
		elif a == "--exec-might=0":  # executions as a plain blade's, for a measurement (Tune.EXEC_MIGHT)
			Run.exec_might_off = true
		elif a.begins_with("--fx="):  # --fx=bleed,double: dungeon gear's effects at their last rank, whatever is worn
			for what in a.trim_prefix("--fx=").split(","):
				_test_fx[what] = Rules.effect(what, 3)
		elif a.begins_with("--procs="):  # --procs=third_bell:3,moon_debt:1: these procs, whatever is in hand
			for kv in a.trim_prefix("--procs=").split(",", false):
				_test_procs.append({"id": kv.get_slice(":", 0), "rank": int(kv.get_slice(":", 1)) if kv.contains(":") else 1})
		elif a == "--surge":  # the fight begins with the surge full (the checks; duel_arts.gd)
			super_meter = 100.0
		elif a.begins_with("--loop="):
			Run.data.loop = int(a.trim_prefix("--loop="))
		elif a.begins_with("--ending="):
			_auto_ending = a.trim_prefix("--ending=")
		elif a.begins_with("--relics="):
			Run.data.relics = range(1, int(a.trim_prefix("--relics=")) + 1)
		elif a.begins_with("--flag="):
			# --flag=a3_sluice:maren,gaz:spare writes story flags (text values, as a choice writes them).
			for kv in a.trim_prefix("--flag=").split(",", false):
				Run.data.flags[kv.get_slice(":", 0)] = kv.get_slice(":", 1) if kv.contains(":") else "1"
		elif a.begins_with("--spare-flag="):
			# With --wild= before it: the foe can be spared, as one met with Run.encounter.spare_flag (see spare()).
			Run.encounter["spare_flag"] = a.trim_prefix("--spare-flag=")
		elif a == "--a3check":
			(load("res://scripts/quest3_bot.gd") as GDScript).call(&"run")
		elif a.begins_with("--hold="):
			_hold_for = a.trim_prefix("--hold=").split(",")
		elif a.begins_with("--fit-tour="):
			bots.fit_tour(a.trim_prefix("--fit-tour="))
		elif a.begins_with("--golden="):
			bots.golden_begin(a.trim_prefix("--golden="))
		elif a.begins_with("--fxshow="):
			bots.fxshow_begin(a.trim_prefix("--fxshow="))
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			Run.no_save = true
		elif a.begins_with("--shot-when="):
			_shot_when = a.trim_prefix("--shot-when=")
			if _shot_when != "title":
				Run.title_seen = true
				Run.data.tutorial_done = _shot_when != "tutorial"
	Engine.time_scale = _base_time
	AudioServer.set_bus_mute(0, not Run.data.sound)
	Run.apply_web_settings(get_viewport())

	if host == null:
		player = $Player
		enemy = $Enemy
		if Run.encounter.has("wild"):
			def = EnemyDef.make_wild(Run.encounter.wild)
		else:
			def = EnemyDef.make_encounter(Run.encounter.get("kind", "guardian"), int(Run.data.floor), int(Run.data.loop))
		var wild := FighterVisual.encounter_key(Run.encounter)
		if FighterVisual.proof():
			# The Stage 3 proof (docs/CHAR_PROOF.md): the heir, and a foe the proof has a figure for, are rigs here too.
			player = FighterVisual.rig_in_place(player, FighterVisual.hero_cfg().merged({"shield": true}))
			if FighterVisual.foe_is_rig(wild):
				enemy = FighterVisual.rig_in_place(enemy, (def.look as Dictionary).merged({"rig": wild}))
		foes = [{"node": enemy, "def": def, "enc": Run.encounter}]
		if FighterVisual.is_placeholder(player):
			player.configure(Run.look())
		if FighterVisual.is_placeholder(enemy):
			enemy.configure(def.look)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--pack="):
				for i in int(a.trim_prefix("--pack=")):
					_add_test_foe("", Run.encounter.get("wild", "thrall"))
		if not party.is_empty():
			foes[0]["role"] = party[0][0]
			for i in range(1, mini(party.size(), party_cap())):
				_add_test_foe(party[i][0], party[i][1])
			if "--sworn" in OS.get_cmdline_user_args():  # (test aid) that party as a sworn one, its second foe the captain
				for i in foes.size():
					EnemyDef.swear(foes[i], EnemyDef.sworn_level(Run.combat_level()), "Captain Test" if i == 1 else "")
				Run.encounter = foes[0].enc
	else:
		enemy = foes[0].node
		def = foes[0].def
		if not pvp.is_empty():
			def = EnemyDef.new()
			def.display_name = pvp.name
			def.title = ""
			def.kind = "player"
			def.max_hp = float(pvp.max_hp)
			foes[0].def = def
			Online.message.connect(pvp_net._pvp_message)
			if _bot != "":
				_base_time = 1.0
				Engine.time_scale = 1.0
		stage._place_in_world()
	if foes.size() > 1 and foes.size() > party_cap():
		foes.resize(party_cap())
	_enc = foes[0].enc
	_spar = pvp.is_empty() and _enc.has("spar")
	Run.encounter = _enc
	for i in range(1, foes.size()):
		var o: Dictionary = foes[i]
		o.merge({"hp": o.def.max_hp, "pst": o.def.break_max * float(Tune.BOWL.share) if o.get("bowled", false) else 0.0, "enr": false, "spd": o.def.speed, "side": -1.0 if i % 2 == 1 else 1.0,
			"timer": 0.0, "tell": 0.0})
		others.append(o)
		stage._seat(o)
	if not others.is_empty():
		group = (load("res://scripts/duel_group.gd") as GDScript).new(self)
		add_child(group)
		stage.muster()
	e_hp = def.max_hp
	e_speed = def.speed
	var ps := Run.stats(not pvp.is_empty() or _spar)
	player_max_hp = ps.max_hp
	slash_damage = ps.damage
	shield_max = ps.shield_max
	surge_rate = ps.surge_rate
	parry_window = ps.parry_window
	_tune_reading()
	_defence = float(ps.get("defence", 0.0))
	glance = Rules.glance_chance(float(ps.get("defence", 0.0)), foe_level(), String(def.kind)) if pvp.is_empty() else 0.0
	dodge_max = ps.dodge_max
	dodge_regen = ps.dodge_regen
	leech = ps.leech
	gear_fx = (ps.fx as Dictionary).merged(_test_fx, true) if pvp.is_empty() and not _spar else {}
	_double = 1.0 if gear_fx.has("double") else 0.0
	dry = ps.has("dry")
	# The weapon's procs, and what a whole set or a ring does (procs.gd WORN; the older sets and rings have none there).
	var works: Array = (_test_procs if not _test_procs.is_empty() else ps.procs) + (ps.worn as Array).map(func(id: String) -> Dictionary: return {"id": id})
	if pvp.is_empty() and not _spar and not works.is_empty():
		procs = (load("res://scripts/duel_procs.gd") as GDScript).new(self, works)
		if (procs.state.list as Array).is_empty():
			procs = null
	slash_lock = ps.slash_lock
	break_mult = ps.break_mult
	perfect_block = ps.perfect_block
	family = ps.family
	w_trait = ps.get("trait", "")
	if "moveset" in player:
		# A PvP duel plays the one fair moveset, whatever the last solo fight left on the hero.
		player.moveset = family if pvp.is_empty() else "longsword"
	element = ps.element
	# An oil on the blade (an alchemy recipe, craft.gd) gives its element for a few fights against the game.
	var oil: Array = Run.oil()
	if pvp.is_empty() and not _spar and not oil.is_empty():
		element = str(oil[0])
	ranged_mult = ps.ranged_mult
	spell_mult = ps.spell_mult
	mana_rate = ps.mana_rate
	ranged_id = Run.data.equipped.get("ranged", "")
	shots = int(Items.info(ranged_id).get("shots", 0)) + (1 if ranged_id != "" and Run.perk("a1") else 0)
	if Items.is_bow(ranged_id):
		shots = mini(shots, Run.mat("arrow"))
	if not pvp.is_empty() or _spar:
		shots = 0
		ranged_id = ""
	if shots > 0 and ranged_look == null and ResourceLoader.exists("res://scripts/duel_ranged_look.gd"):
		ranged_look = (load("res://scripts/duel_ranged_look.gd") as GDScript).new()
		add_child(ranged_look)
		ranged_look.call(&"setup", self, ranged_id)

	if (_bot == "" or _bot == "tour" or Run.args_ask(["--harry-bot=", "--makers-bot="])) and pvp.is_empty() and not _spar:
		_start_note = Run.making().call(&"begin", self)
		if Run.mat("tonic") > 0:
			Run.add_mat("tonic", -1)
			super_meter = 100.0
		if Run.mat("glass_hammer") > 0 and Run.data.tutorial_done:
			Run.add_mat("glass_hammer", -1)
			_glass = true
	spell_id = Run.data.equipped.get("spell", "") if pvp.is_empty() and not _spar else ""
	_regent_spare = def.display_name == "The Hollow Regent" and Run.data.relics.size() >= Run.FLOORS
	p_hp = player_max_hp
	shield = shield_max
	dodge_charges = dodge_max
	player_home = player.position
	tutorial = not Run.data.tutorial_done and others.is_empty() and pvp.is_empty() and not _spar
	gap = Rules.gap(foe_level(), float(Run.combat_level())) if pvp.is_empty() and not tutorial else 0.0
	if tutorial:
		_tutorial_queue = [AttackDef.Dir.LEFT, AttackDef.Dir.RIGHT, AttackDef.Dir.OVER, AttackDef.Dir.THRUST]

	cam = Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	if host != null and host.get("cam") != null:
		cam.global_transform = (host.cam as Camera3D).global_transform
		_look = to_local(player.global_position + Vector3(0, 1.5, 0))
	else:
		cam.position = TITLE_CAM
		cam.look_at(to_global(_look))
	cam.make_current()
	get_viewport().size_changed.connect(fit_camera)

	sfx = Sfx.new()
	sfx.ambience = host == null
	add_child(sfx)
	sfx.hold(str(Items.info(str(Run.data.equipped.get("weapon", ""))).get("family", "")))
	sparks = fx._make_sparks()
	add_child(sparks)
	sparks2 = fx._make_sparks(Color(1.0, 0.95, 0.75), 0.07, 28)
	add_child(sparks2)
	if fx.cel:
		fx.Fx.warm(self, enemy.get_clash_point())

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = (load("res://scripts/hud.gd") as GDScript).new()
	hud.duel = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	enemy.play(&"idle")
	player.play(&"idle")
	# A story beat before this fight (cutscene.gd): nothing moves until begin(), so the duel simply waits for it.
	var pre := Cutscene.before_duel(def.display_name) if pvp.is_empty() and not _enc.has("bout") else ""
	if pre != "":
		Cutscene.play(self, pre, begin, false)
	else:
		begin()


func begin() -> void:
	if started:
		return
	started = true
	_start_potions = int(Run.data.potions)
	_load_wait = Time.get_ticks_msec() + LOAD_WAIT_MS + LOAD_WAIT_FLANK * others.size()
	# What this fight has that the hero has not met: more than one foe, a sidearm, a spell (one hint a fight).
	if not others.is_empty():
		teach("pack", "MORE THAN ONE. SWIPE TOWARD WHOEVER STRIKES. A SHOT: SWIPE UP.")
	elif Items.info(ranged_id).has("trick") and Run.data.settings.get("taught", {}).has("sidearm"):
		teach("bow_trick", "BREAK A BLOW WITH AN ARROW, AND THIS BOW DOES ITS TRICK.")
	elif ranged_id != "":
		teach("sidearm", "SIDEARM: LOOSE IT WHILE THE FOE WINDS UP.")
	elif spell_id != "":
		teach("spell", "THE SPELL FILLS AS YOU PARRY.")
	_met_before = Run.data.met.has(def.display_name)
	if not _met_before and def.kind == "guardian":
		Run.data.met.append(def.display_name)
	hud.caption(Story.bark(def.display_name, "intro", _met_before))
	if _start_note != "":
		hud.banner(_start_note, Color(0.6, 1.0, 0.6), 1.6)
	if drop > 0.0 and pvp.is_empty() and not tutorial:
		# Landed on from a height: the foe starts off balance, part of its posture gone.
		var fell: Dictionary = Tune.DROP
		e_posture = def.break_max * clampf(float(fell.share) + float(fell.per_unit) * (drop - float(fell.min)), 0.0, float(fell.most))
		hud.float_text("FROM ABOVE", enemy.get_clash_point() + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.3), true)
	if foes.size() > 0 and foes[0].get("bowled", false):
		e_posture = maxf(e_posture, def.break_max * float(Tune.BOWL.share))
		hud.float_text("BOWLED OVER", enemy.get_clash_point() + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.3), true)
	if _glass:
		e_posture = maxf(e_posture, def.break_max * 0.5)
		hud.float_text("GLASS HAMMER", enemy.get_clash_point() + Vector3(0, 0.9, 0), Color(0.75, 0.95, 1.0), true)
		sfx.play("break", 0.0, 0.2)
	e_state = EState.INTRO
	e_timer = 2.0
	Music.duel_start(def, _enc)
	enemy.play(&"taunt")
	sfx.play("break", -8.0, 0.0)
	# A boss's title card (cutscene.gd) stands in for the name banner.
	var card: Node
	if pvp.is_empty():
		if Look.cel():
			load("res://scripts/duel_marks.gd").begin(_enc, reward)
		card = Cutscene.boss_card(self, def.display_name, Callable(), Cutscene.card_asked(), reward.get("brief", []))
	if card == null:
		if reward.has("brief"):
			reward.short_intro = true
		hud.banner(def.display_name if pvp.is_empty() else "DUEL: " + def.display_name, Color(1.0, 0.8, 0.5), 2.0)
	if posture.classic():
		hud.caption("Classic duel: their game is older.")
	fit_camera(false)
	_boss_acts()
	law_event("begin")
	fx._cam_to(cam_home(), cam_look(), 1.6)
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(self, "cinematic", 0.0, 0.5)


## The most foes a fight fields: three on a phone (docs/PERF_BUDGET.md), four on a desktop at Full; a room's law may say fewer.
func party_cap() -> int:
	var cap := 4 if Run.quality_level() == "full" and not Run._handheld() else 3
	return clampi(int(laws.get("party", cap)), 1, cap)


## Another foe of the land in a test duel (`--pack=`, `--party=`).
func _add_test_foe(role: String, wild: String) -> void:
	var d2 := EnemyDef.make_wild(wild)
	var extra: FighterVisual
	if FighterVisual.foe_is_rig(wild):
		extra = FighterVisual.add_foe(self, wild, d2.look)
	else:
		extra = (load("res://scenes/placeholder_fighter.tscn") as PackedScene).instantiate() as FighterVisual
		add_child(extra)
		extra.configure(d2.look)
	foes.append({"node": extra, "def": d2, "enc": {"id": "test", "wild": wild}, "role": role})


## Does a room law forbid `what` ("dodge", "flask", ...)? The law says why on screen.
func law_stops(what: String) -> bool:
	return law != null and law.call(&"stops", what) == true


## A number of the fight as the room's laws change it ("cut", "hurt", "gold", ...).
func law_value(what: String, v: float) -> float:
	return v if law == null else float(law.call(&"value", what, v))


## Something happened that a law may act on. True: the law took it over and the duel's own answer is skipped.
func law_event(what: String) -> bool:
	return law != null and law.call(&"event", what) == true


## A room law took the hero off the floor: the fight stops with neither a win nor a loss, and the host (which asks
## `result`) lets the hero fall. The foe stands where it stood, whole again.
func fall_out() -> void:
	if result != "" or host == null:
		return
	result = "fall"
	fx._restore_time()
	Music.duel_end(false)
	proceed("")


## Slip out of a fight on the land and run (overworld_shots.gd has the rules, or null where there is no slipping away).
func slipper() -> RefCounted:
	return host.get("shots") if host != null and pvp.is_empty() else null


func input_slip() -> void:
	if not _late(input_slip) and slipper() != null:
		slipper().slip(self)


func _need_bots() -> Node:
	if bots == null:
		bots = (load("res://scripts/duel_bot.gd") as GDScript).new(self)
		add_child(bots)
	return bots


func _process(delta: float) -> void:
	_t += delta
	fx._update_camera(delta)
	if bots != null:
		bots._take_shot_if_due()
		bots._hold_check()
	if not started or result != "":
		return
	if Time.get_ticks_msec() < _hold_until:
		return
	# The opening waits while a fighter is still hidden for its outfit (mj_figure.gd _veil; at most its VEIL_MS), so
	# the foe's taunt is seen and it never attacks an empty stage; and while any piece of a fighter is still being put
	# on (fight_loading: such a frame can be long enough to hide a blow), for LOAD_WAIT_MS at most. The fight's clock does
	# not run meanwhile, so tick combat counts the same ticks however long the files took. Not in a two-player duel:
	# both sides share its timing.
	if e_state == EState.INTRO and pvp.is_empty() and Time.get_ticks_msec() < _load_wait and ResourceLoader.has_cached("res://scripts/mj_figure.gd") and (load("res://scripts/mj_figure.gd") as GDScript).call(&"fight_loading" if group == null else &"party_loading", self) == true:
		return
	if Tick.on:
		# The fight advances in whole ticks of game time (slow motion and hit-stop slow the clock with the picture);
		# the camera, the figures and the HUD above and elsewhere stay per frame. Inputs taken since the last tick are
		# played first, in the order they came.
		clock.feed(delta)
		while result == "" and Time.get_ticks_msec() >= _hold_until and clock.step():
			stats.time = clock.time()
			for c in _inq.take():
				c.call()
			_sim(Tick.TICK)
		clock.done()
		return
	stats.time += delta
	_sim(delta)


func _sim(delta: float) -> void:
	if _auto_ending != "" and stats.time > 1.0 and _auto_end():
		return
	_tick_player(delta)
	posture.tick(delta)
	if law != null:
		law.call(&"tick", delta)
		if result != "":
			return
	ai._tick_enemy(delta)
	if group != null:
		group.tick(delta)
	if _bot != "":
		_need_bots()._tick_bot()


## Tick combat: an input that arrives between ticks waits for the next one (true: the caller returns; the input is
## called again at the tick). Not while the fight is not running: then the input answers at once, as it always did.
func _late(c: Callable) -> bool:
	if not Tick.on or clock.stepping or not started or result != "" or paused:
		return false
	_inq.push(c, clock.tick)
	return true


## Seconds to the blow for the picture: smooth between ticks.
func e_left() -> float:
	return clock.smooth(e_timer) if Tick.on and _feint_hold <= 0.0 else e_timer


## Tick combat's record of what happened when (the test robots print it; tools/check.js duel-tick compares two runs).
func tlog(what: String) -> void:
	if Tick.on and _bot != "":
		print("TICK %d %s" % [tick, what])


## A choice of the fight: from its own dice under tick combat.
func pick(from: Array) -> Variant:
	return from[rng.randi() % from.size()] if rng != null else from.pick_random()


func roll(lo: float, hi: float) -> float:
	return rng.randf_range(lo, hi) if rng != null else randf_range(lo, hi)


func _tick_player(delta: float) -> void:
	if spell_id != "":
		mana = minf(mana + delta * mana_rate, 100.0)
	if p_state != PState.DODGE:
		dodge_charges = minf(dodge_charges + delta * dodge_regen, dodge_max)
	if not gear_fx.is_empty() and p_state != PState.DEAD and e_state not in [EState.INTRO, EState.FINISHER, EState.DEAD]:
		_tick_gear(delta)
	if procs != null and p_state != PState.DEAD and e_state not in [EState.INTRO, EState.FINISHER, EState.DEAD]:
		procs.tick(delta)
	if art != null:
		art.tick(delta)
	match p_state:
		PState.DODGE:
			dodge_elapsed += delta
			if dodge_elapsed >= Tick.q(DODGE_TIME * dodge_slow):
				_player_ready()
		PState.SWING, PState.HIT:
			p_timer -= delta
			if p_timer <= 0.0:
				_player_ready()


## Dungeon armour at work: mending heals all the time, a paper double is folded again.
func _tick_gear(delta: float) -> void:
	if gear_fx.has("double"):
		_double = minf(_double + delta * float(gear_fx.double), 1.0)
	if gear_fx.has("mending"):
		var was := p_hp
		p_hp = minf(p_hp + player_max_hp * float(gear_fx.mending) * delta, player_max_hp)
		_mended += p_hp - was
		_mend_say += delta
		if _mend_say >= float(Tune.EFFECT_FEEL.mend_say):
			_mend_say = 0.0
			if _mended >= 1.0:
				hud.float_text("+%d" % roundi(_mended), player.get_clash_point() + Vector3(-0.35, 0.3, 0), Color("#3FE0B0"))
				stats["mended"] = float(stats.get("mended", 0.0)) + _mended
				_mended = 0.0


## Bleeding: a cut's share dealt again over a few seconds. No cut of its own (no combo, leech or posture), and it leaves
## the foe standing at 1: the last blow is the player's.
func tick_bleed(delta: float) -> void:
	_bleed_tick -= delta
	if _bleed_tick > 0.0:
		return
	_bleed_tick = float(Tune.EFFECT_FEEL.bleed_step)
	var part := maxf(bleed * float(Tune.EFFECT_FEEL.bleed_step) / float(Tune.EFFECT_FEEL.bleed_time), 1.0)
	part = minf(part, bleed)
	bleed -= part
	stats["bled"] = float(stats.get("bled", 0.0)) + Rules.side_hit(e_hp, part)
	hud.float_text(str(ceili(part)), enemy.get_clash_point() + Vector3(randf_range(-0.3, 0.3), 0.6, 0), Color("#D23A2A"))
	_side_hit(part)


func _player_ready() -> void:
	if posture.p_stunned:
		posture.stun_end()
	if art != null and art.next():
		return
	p_state = PState.READY
	blocking = _block_wanted and shield > 0.0
	player.play(&"block" if blocking else &"idle")

	if _buf.kind != "" and (Tick.fresh(tick, int(_buf.tk), BUFFER_MS / 1000.0 + Tick.TICK) if Tick.on else Time.get_ticks_msec() - int(_buf.ms) <= BUFFER_MS):
		var kind: String = _buf.kind
		_buf.kind = ""
		if kind == "swipe":
			input_swipe(_buf.v)
		elif kind == "dodge":
			input_dodge(_buf.dir)
	_buf.kind = ""


## The red panel of a perfect parry (duel_read.gd), made the first time one is needed: a fight with none
## never loads it (docs/PERF_BUDGET.md, "Leaner scripts").
func show_panel(mid: Vector3) -> void:
	if panel == null:
		panel = (load("res://scripts/duel_read.gd") as GDScript).new(self)
		add_child(panel)
	panel.show_panel(mid)


## A heavy blow parried: the blades bind. Drag to push (any swipe); the foe pushes back (duel_enemy.gd OPEN).
func _lock_start(perfect: bool) -> void:
	var r: Dictionary = Tune.READ
	lock = float(r.lock_perfect if perfect else r.lock_start)
	_lock_low = lock
	_lock_spark = 0.0
	teach("lock", "BLADES LOCKED. MASH TO PUSH THROUGH.")
	ai._open(float(r.lock_time), "lock")
	riposte = ""
	enemy.play(&"guard")
	player.play(&"block")
	hud.banner("CLASH!", Color(1.0, 0.85, 0.6), 0.8)
	sfx.layer("L3")
	# A quarter of the way in, narrower: close enough to feel it, clear of a big foe's body.
	var look := to_local(enemy.get_clash_point())
	fx._cam_near(cam_home().lerp(look, 0.25), look, 0.25, 46.0)


func _lock_push() -> void:
	lock += float(Tune.READ.lock_push)
	sfx.play("clang", -8.0, 0.04, 0.8 + 0.6 * lock)
	fx._burst(player.get_clash_point().lerp(enemy.get_clash_point(), 0.6), 6)
	_shake = maxf(_shake, 0.3)
	fx._buzz(12)
	if lock >= 1.0:
		_lock_end(true)


## A press in a clash (tap, click, SPACE, pad A): one push.
func input_lock_push() -> void:
	if _late(input_lock_push):
		return
	if not pvp.is_empty():
		if result == "" and not paused:
			pvp_net.clash_press()
		return
	if result != "" or not started or paused or lock < 0.0 or e_state != EState.OPEN or open_reason != "lock":
		return
	_lock_push()


## Can this foe bind blades on a parried heavy blow? Elites and guardians, and land foes from lock_wild_level.
func can_lock() -> bool:
	var r: Dictionary = Tune.READ
	if def.kind in r.lock_kinds:
		return true
	return def.kind == "wild" and int(Land.FOES.get(String(_enc.get("wild", "")), {}).get("level", 0)) >= int(r.lock_wild_level)


## Each game frame while locked (duel_enemy.gd): the foe pushes back, a guardian harder as it weakens.
func lock_tick(delta: float) -> void:
	var rage := 1.0
	if def.kind == "guardian":
		rage += float(Tune.READ.lock_rage) * (1.0 - clampf(e_hp / def.max_hp, 0.0, 1.0))
	lock -= float(Tune.READ.lock_drain) * e_speed * rage * delta
	_lock_low = minf(_lock_low, lock)
	# The grind: sparks and a shake that grow as the bar nears either end.
	_lock_spark -= delta
	if _lock_spark <= 0.0 and lock > 0.0:
		_lock_spark = 0.12
		var edge := absf(lock - 0.5) * 2.0
		fx._burst(player.get_clash_point().lerp(enemy.get_clash_point(), 0.6), 2 + int(4.0 * edge))
		_shake = maxf(_shake, 0.12 + 0.25 * edge)
	if lock <= 0.0:
		_lock_end(false)


func _lock_end(won: bool) -> void:
	lock = -1.0
	tlog("lock " + ("won" if won else "lost"))
	if _bot != "":
		print("LOCK %s" % ("won" if won else "lost"))
	fx._cam_release()
	var r: Dictionary = Tune.READ
	if won and (_lock_low <= float(r.lock_close) or e_timer <= float(r.lock_close_time)):
		# Won at the last moment: the clash breaks in slow motion.
		fx._slow(0.3, 0.6)
		_shake = maxf(_shake, 1.0)
	if won:
		hud.banner("OVERPOWERED", Color(1.0, 0.75, 0.3), 0.8)
		sfx.layer("L4")
		fx._burst2(enemy.get_clash_point(), 24)
		if not posture.e_gain(float(Tune.READ.lock_posture)):
			ai._open(float(Tune.READ.lock_open), "broken")
	else:
		hud.banner("DRIVEN BACK", Color(1.0, 0.35, 0.25), 0.8)
		ai._to_idle(def.idle_gap / e_speed)
		_hurt(cur_attack.damage * float(Tune.READ.lock_lose), cur_attack.dir)


## The parry window for this foe (Tune.READ): generous early, tighter with progress, stricter for bosses, a
## little wider on a touch screen. Player-vs-player keeps the plain window on both sides.
## The foe's level on the land's 2-22 scale: a land or quest foe's own, a roaming boss's own, a tower foe's by
## its tier and loop.
func foe_level() -> float:
	return level_of(_enc)


func level_of(enc: Dictionary) -> float:
	var w := String(enc.get("wild", ""))
	if w != "":
		if enc.has("level"):  # one of a sworn party (EnemyDef.swear)
			return float(enc.level)
		return float(Land.FOES.get(w, Content.dict("foes", "quest").get(w, {})).get("level", 2))
	var k := String(enc.get("kind", ""))
	if Content.dict("foes", "roaming").has(k):
		return float(Content.dict("foes", "roaming")[k].get("level", 14))
	return EnemyDef.tower_level(k, int(Run.data.floor), int(Run.data.loop))


func _tune_reading() -> void:
	if not pvp.is_empty():
		return
	var r: Dictionary = Tune.READ
	var prog := 0.0
	if def.kind == "wild" and Land.FOES.has(String(_enc.get("wild", ""))):
		var lv: Array = r.wild_levels
		prog = inverse_lerp(float(lv[0]), float(lv[1]), float(Land.FOES[_enc.wild].level))
	elif Content.dict("foes", "roaming").has(String(_enc.get("kind", ""))):
		# A roaming boss of the land (Jamsheed) is read by his own level, as the land's foes are, not by the tower floor.
		var rl: Array = r.wild_levels
		prog = inverse_lerp(float(rl[0]), float(rl[1]), float(Content.dict("foes", "roaming")[String(_enc.kind)].get("level", rl[0])))
	else:
		prog = inverse_lerp(1.0, float(Run.FLOORS), float(Run.data.floor)) + float(r.loop_step) * int(Run.data.loop)
	var k := lerpf(float(r.easy), float(r.hard), clampf(prog, 0.0, 1.0)) * float((r.kind as Dictionary).get(def.kind, 1.0))
	parry_window *= k
	perfect_parry = PERFECT_PARRY * k
	if Look.touch() and Tick.on:
		_touch = true
	elif Look.touch():
		parry_window += float(r.touch_bonus)
		perfect_parry += float(r.touch_bonus) * 0.5


## The parry window for the attack now winding up.
## A feint's window opens only after the feint (at 45% of the windup left).
## A number of the training panel (duel_train.gd; the pause menu's TRAINING): `d` when the row was never moved, and
## always in a fight against a player or a scored spar.
func train(key: String, d := 1.0) -> float:
	if not pvp.is_empty() or _spar:
		return d
	if _train_arg.has(key):
		return float(_train_arg[key])
	var t: Variant = Run.data.get("train", {})
	return float(t.get(key, d)) if t is Dictionary else d


## TRAINING's RESTART FIGHT: the hero whole again with the flasks the fight began with, every foe back on its feet at
## full health. Nothing is paid twice (a foe that rose again was paid when it fell).
func train_restart() -> void:
	if result != "" or not started or not pvp.is_empty() or e_state in [EState.FINISHER, EState.DEAD]:
		return
	p_hp = player_max_hp
	shield = shield_max
	dodge_charges = dodge_max
	Run.data.potions = maxi(int(Run.data.potions), _start_potions)
	_group_flasks = 0
	e_hp = def.max_hp
	e_posture = 0.0
	if procs != null:
		procs = (procs.get_script() as GDScript).new(self, procs.state.list)
	enraged = false
	e_speed = def.speed
	for o in others:
		o.hp = (o.def as EnemyDef).max_hp
		o.pst = 0.0
	if group != null:
		for i in foes.size():
			group.revive(i, 1.0)
	law_event("again")
	ai._to_idle(1.2)
	hud.banner("AGAIN", Color(1.0, 0.8, 0.5), 0.9)


func window() -> float:
	var wide := parry_window + (float(procs.bonus("window")) if procs != null else 0.0)
	var share := minf(float(Tune.READ.max_of_windup) * train("window"), 0.9)
	if cur_attack != null and cur_attack.feint:
		share = minf(share, 0.4)
	if Tick.on:
		# Whole ticks, counted back from the tick the blow lands on (a touch screen gets one more).
		return Tick.window_ticks(wide * train("window"), windup_total, share, _touch) * Tick.TICK
	return minf(wide * train("window"), windup_total * share)


func perfect_window() -> float:
	if art != null and art.sure > 0.0:
		return window()
	if Tick.on:
		return int(Tick.TICKS.perfect) * Tick.TICK
	return minf(perfect_parry, window() * float(Tune.READ.perfect_of_window))


## The block went up recently enough for a perfect block.
func block_fresh() -> bool:
	if Tick.on:
		return Tick.fresh(tick, _block_tick, perfect_block)
	return stats.time - _block_time <= perfect_block


func switch_target(i: int) -> void:
	stage.switch_target(i)


func tell_color() -> Color:
	if cur_attack.dir == AttackDef.Dir.THRUST:
		return Color(1.0, 0.15, 0.1)
	if cur_attack.heavy:
		return Color(0.75, 0.3, 1.0)
	return Color(1.0, 0.6, 0.15)


func _hurt(dmg: float, dir: int, cause := "") -> void:
	dmg *= train("dmg")
	var by: EnemyDef = hit_by if hit_by != null else def
	hit_by = null
	if warded:
		warded = false
		hud.banner("WARDED", Color(0.6, 0.75, 1.0), 0.6)
		sfx.play("clang", -4.0)
		fx._burst(player.get_clash_point() + Vector3(0, 0, -0.5), 20)
		if fx.cel:
			fx.Fx.ward(self, fx.cel_feet(player), false)
		return
	if _double >= 1.0:
		_double = 0.0
		stats["doubles"] = int(stats.get("doubles", 0)) + 1
		hud.banner("PAPER DOUBLE", Color("#EFE7D2"), 0.7)
		sfx.play("whoosh", -4.0)
		fx._burst(player.get_clash_point() + Vector3(0, 0, -0.4), 18)
		return
	dmg = law_value("hurt", dmg)
	var ward := Rules.ward_mult(by.strikes, gear_fx)
	if ward < 1.0:
		dmg *= ward
		stats["warded"] = int(stats.get("warded", 0)) + 1
		hud.float_text("FIRE WARD" if by.strikes == "ember" else "FROST WARD", player.get_clash_point() + Vector3(0, 0.7, 0), Items.ELEMENT_COLORS[by.strikes])
	if procs != null:
		dmg *= 1.0 + float(procs.bonus("harm"))
	if gap > 0.0:
		dmg *= 1.0 + (float(Tune.GAP.dmg) + (group.num("gap_dmg") if group != null else 0.0)) * gap
		teach("gap", "THIS FOE IS ABOVE YOUR LEVEL: IT HITS HARDER AND ITS GUARD HOLDS LONGER.")
	if glance > 0.0 and randf() < glance:
		dmg *= float(Tune.ARMOUR.glance_cut)
		stats["glances"] = int(stats.get("glances", 0)) + 1
		hud.float_text("GLANCE", player.get_clash_point() + Vector3(0, 0.5, 0), Color(0.8, 0.82, 0.9))
		sfx.play("clang", -8.0)
		teach("glance", "YOUR ARMOUR TURNED THAT BLOW: HALF DAMAGE.")
	if procs != null:
		dmg = procs.toll(dmg)
	p_hp -= dmg
	if p_hp <= 0.0 and pvp.is_empty() and Run.charm_is("daruma"):
		Run.making().call(&"saved", self)
	if gear_fx.has("thorns") and e_state not in [EState.FINISHER, EState.DEAD]:
		_back("thorned", dmg * float(gear_fx.thorns), Color("#7FBF6A"))
	if procs != null and p_hp > 0.0:
		procs.on("hurt")
	tlog("hurt %.2f hp=%.2f" % [dmg, p_hp])
	hit_combo = 0
	stats.hits_taken += 1
	if pvp.is_empty() and Look.cel():
		reward.last_hit = cause
	if _bot != "": print("HURT dir=%d slam=%s p_state=%d dodge_elapsed=%.2f e_speed=%.2f frame_ms=%d dmg=%.0f gap=%.1f" % [dir, cur_attack.slam if cur_attack != null else "?", p_state, dodge_elapsed, e_speed, int(get_process_delta_time() * 1000), dmg, gap])
	stats.dmg_taken += dmg
	_add_surge(6.0)
	if dmg >= player_max_hp * float(Tune.B1.hurt_big_frac):
		_shake = float(Tune.B1.hurt_big_shake)
		sfx.layer("L5")
	else:
		_shake = float(Tune.B1.hurt_shake)
		sfx.play("hurt")
	hud.hurt_flash()
	hud.enemy_streak(dir)
	if fx.cel:
		hud.float_text(str(-roundi(dmg)), player.get_clash_point() + Vector3(0, 0.86, 0), Color(1.0, 0.32, 0.32))
	fx.cel_cut(player.get_clash_point(), [Vector2(1, 0.25), Vector2(-1, 0.25), Vector2(0.15, 1), Vector2(0.3, 0.3)][clampi(dir, 0, 3)], dmg >= player_max_hp * float(Tune.B1.hurt_big_frac), true)
	player.flash(Color(1, 0.2, 0.15))
	player.play(&"hit", [-1, 1].pick_random(), 0.15)
	fx.hero_struck(dir, dmg >= player_max_hp * float(Tune.B1.hurt_big_frac) or cause in ["heavy", "slam", "crush"])
	fx._buzz(60)
	posture.p_gain(float(Tune.B1.p_gain_hit) * dmg)
	if dry:
		pass
	elif p_hp > 0.0 and p_hp < player_max_hp * 0.4 and int(Run.data.potions) > 0 and group != null and _group_flasks < int(group.num("flasks")):
		teach("flask1", "HURT. FLASKS ARE FEW IN A GROUP FIGHT: PRESS Q." if hud._desk() else "HURT. FLASKS ARE FEW IN A GROUP FIGHT: TAP ONE.")
	elif p_hp > 0.0 and p_hp < player_max_hp * 0.4 and int(Run.data.potions) > 0 and group == null:
		teach("flask", "HURT. DRINK: PRESS Q." if hud._desk() else "HURT. DRINK: TAP THE FLASK.")
	if p_hp <= 0.0 and tutorial:
		p_hp = 1.0
	if p_hp <= 0.0:
		p_hp = 0.0
		p_state = PState.DEAD
		blocking = false
		player.play(&"death")
		enemy.play(&"victory")
		fx._slow(0.3, 1.0)
		if not pvp.is_empty():
			var stake := mini(int(int(Run.data.gold) * 0.1), 200) if pvp.zone else 0
			Run.data.gold -= stake
			Run.data.pvp_l += 1
			reward.lost_gold = stake
			# Downed by a player's attack (a staked duel, not one for honour): the blade in hand loses a step of its edge,
			# and the winner is left a whetstone (Tune.HONE). Older builds do not read `edge`.
			var dulled: bool = pvp.zone and Run.blunt()
			reward.lost_edge = dulled
			Online.send_to(pvp.id, {"k": "dead", "gold": stake, "edge": dulled})
		_end("lose")
	else:
		p_timer = maxf(p_timer, 0.36) if p_state == PState.HIT and posture.p_stunned else 0.36
		p_state = PState.HIT
		posture.p_check_break()


func _buffer(kind: String, v := Vector2.ZERO, dir := 0) -> void:
	_buf = {"kind": kind, "v": v, "dir": dir, "ms": Time.get_ticks_msec(), "tk": tick}


func _surge_art() -> RefCounted:
	if art == null:
		art = (load("res://scripts/duel_arts.gd") as GDScript).new(self)
	return art


func _add_surge(amount: float) -> void:
	super_meter = minf(super_meter + amount * surge_rate * float(_wf().get("surge", 1.0)), 100.0)
	if super_meter >= 100.0 and pvp.is_empty():
		var its: String = _surge_art().row.name  # loaded now, not at the press
		if teach_id == "":
			teach("surge", ("SURGE IS FULL. PRESS F: %s." if hud._desk() else "SURGE IS FULL. TAP IT: %s.") % its)


## A hint shown once per save, the first time its moment comes: `text` in the tutorial's box for a few real seconds.
## It is drawn and nothing else: no pause, no input gate, no random draw, no fight-clock timer. One a fight, never in
## the scripted tutorial or a PvP duel, and never under a bot or any test argument (the page passes none; a desktop
## game passes only --look= and --quality=), so a test's save and log stay as they were. The marks are in
## `settings.taught`: not in `flags` (quest state, which bots compare) and not in Run.defaults() (pinned), and
## `settings` is saved and loaded whole, so an older save or build simply has none.
func teach(id: String, text: String) -> void:
	if teach_id != "" or tutorial or tutorial_hint != "" or _bot != "" or not pvp.is_empty() or result != "":
		return
	# Not beside the general controls line (hud.gd _draw_telegraph), which has the seven seconds after the tutorial.
	if not Run.data.get("gesture_hint", false) and stats.time - gesture_from < 7.0:
		return
	for a in OS.get_cmdline_user_args():
		if not (a.begins_with("--look=") or a.begins_with("--quality=")):
			return
	var seen: Variant = Run.data.settings.get("taught")
	if not (seen is Dictionary):
		seen = {}
		Run.data.settings["taught"] = seen
	if seen.has(id):
		return
	seen[id] = true
	teach_id = id
	teach_text = "PARRIES FILL POSTURE. FILL IT TO BREAK GUARD." if id == "posture" and fx.cel else text
	teach_until = Time.get_ticks_msec() + 3500


## The hinted thing was done: its box goes at once.
func _taught(id: String) -> void:
	if teach_id == id:
		teach_until = 0


func _element_mult() -> float:
	return Rules.element_mult(element, def.weak, def.resist)


func _grade(kind: String, v: Vector2, need: String, hit := false) -> void:
	grade = {"kind": kind, "v": v.normalized(), "need": need, "hit": hit, "perfect": false, "left": e_timer,
		"win": window() if cur_attack != null else 0.0, "perf": perfect_window() if cur_attack != null else 0.0, "ms": Time.get_ticks_msec()}


## The swipe that parries the blow winding up ("" for a thrust, which is dodged).
func parry_need() -> String:
	if shot() != "":
		return "U"
	return "" if cur_attack == null or cur_attack.dir == AttackDef.Dir.THRUST else "LRU"[cur_attack.dir]


static func swipe_letter(v: Vector2) -> String:
	if absf(v.x) >= absf(v.y):
		return "L" if v.x < 0.0 else "R"
	return "U" if v.y < 0.0 else "D"


## A single boss's own trick between its blows (boss_acts.gd, docs/BOSS_ACTS.md). In the east's pack, which the land has
## mounted long before a boss is met; without it the boss fights as it always did. For a duel on its own, duel_bot.gd `_mount_acts`.
func _boss_acts() -> void:
	if _spar:
		law = (load("res://scripts/bonsai_law.gd") as GDScript).call("for_spar", self)
		add_child(law)
	elif law == null and group == null and pvp.is_empty() and ResourceLoader.exists("res://scripts/boss_acts.gd"):
		law = (load("res://scripts/boss_acts.gd") as GDScript).call("for_fight", self)
		if law != null:
			add_child(law)
	if law == null and group == null and pvp.is_empty() and not def.reads.is_empty():
		law = (load("res://scripts/duel_reads.gd") as GDScript).call("for_fight", self)
		if law != null:
			add_child(law)


func input_swipe(v: Vector2) -> void:
	if _late(input_swipe.bind(v)):
		return
	if result != "" or not started or paused or blocking or p_state == PState.DEAD:
		return
	if not pvp.is_empty() and lock >= 0.0:
		pvp_net.clash_press()
		return
	if not pvp.is_empty() and e_state != EState.WINDUP:
		pvp_net._pvp_attack(swipe_letter(v))
		return
	if p_state != PState.READY:
		_buffer("swipe", v)
		return
	var letter := swipe_letter(v)
	var anim_dir := {"L": -1, "R": 1, "U": 2, "D": 3} [letter] as int
	if (group != null and group.swipe(v, letter, anim_dir)) or law_event("swipe:" + letter):
		return
	match e_state:
		EState.FINISHER:
			# The swipe that was the execution must not also be the choice (see _hold_finish).
			if not _has_choice() or _choice_ready():
				_finish()
		EState.OPEN:
			if open_reason == "lock":
				_lock_push()
			elif open_reason == "posture":
				posture.execute(v, letter, anim_dir)
			elif riposte != "" and letter == riposte:
				riposte = ""
				_slash_hit(v, letter, anim_dir, "RIPOSTE")
			else:
				if riposte != "":
					_grade("riposte", v, riposte)
				riposte = ""
				_slash_hit(v, letter, anim_dir)
		EState.WINDUP:
			if (cur_attack.dir != AttackDef.Dir.THRUST or shot() != "") and e_timer <= window() and _feint_hold <= 0.0 and _parry_matches(letter):
				_grade("swipe", v, letter, true)
				_parry(-1 if letter == "L" else 1)
			else:
				var need := parry_need()
				_grade("dodge" if need == "" else ("feint" if _feint_hold > 0.0 else "swipe"), v, need)
				_whiff(anim_dir)
		EState.IDLE, EState.RECOVER:
			if grade.get("kind", "") == "none" and Time.get_ticks_msec() - int(grade.ms) < 450:
				# Just hit, and the swipe comes now: it was late by this much.
				grade.late = (Time.get_ticks_msec() - int(grade.ms)) * 0.001
				grade.kind = "late"
				grade.v = v.normalized()
			p_state = PState.SWING
			p_timer = 0.28
			var reach := float(_wf().swing) + 0.02
			player.play(&"slash", anim_dir, reach)
			if fx.timed():
				fx.land_in = reach
				player.call(&"step_to_cut", enemy.global_position, reach, family)
			fx.at_contact(func():
				if e_state in [EState.IDLE, EState.RECOVER]:
					fx.guard_struck())
			var chip := slash_damage * float(_wf().chip) * _element_mult()
			if chip > 0.0 and e_hp - chip >= 1.0:
				# A greatsword crushes through a guard: part of the cut, and posture (Tune.WEAPON chip).
				hud.float_text("CRUSH %d" % int(round(chip)), enemy.get_clash_point(), Color(0.95, 0.75, 0.55))
				_shake = maxf(_shake, float(Tune.B1.block_shake) * float(_wf().shake))
				stats.sword_dmg += chip
				tlog("crush %s %.2f" % [letter, chip])
				_damage_enemy(chip)
				posture.e_gain(float(Tune.B1.gain_cut) * 0.5)
			elif float(_wf().get("bind", 0.0)) > 0.0:
				# A chain wraps the guard: no damage, but the foe's posture fills as if the cut had landed (Tune.WEAPON bind).
				hud.float_text("BIND", enemy.get_clash_point(), Color(0.55, 0.85, 0.8))
				tlog("bind %s" % letter)
				posture.e_gain(float(Tune.B1.gain_cut) * float(_wf().bind) * (float(Tune.TRAITS.sunder) if w_trait == "sunder" else 1.0))
			else:
				hud.float_text("GUARDED", enemy.get_clash_point(), Color(0.75, 0.75, 0.8))
				teach("guarded", "GUARDED. PARRY FIRST, THEN CUT.")
			fx.land_in = 0.0
			if procs != null:
				procs.on("guard")
			get_tree().create_timer(0.25 + reach).timeout.connect(func():
				if e_state == EState.IDLE:
					enemy.play(&"idle"))


## "bow" when the blow winding up is an archer's arrow, "cast" when it is a caster's bolt (its heavy blow), else "".
## A shot is deflected by a swipe up, at it; a perfect one sends it back (Tune.READ.deflect_mult).
func shot() -> String:
	if not pvp.is_empty() or cur_attack == null or not def.ranged:
		return ""
	var k: String = ai._side_kind({"def": def})
	if (k == "bow" and cur_attack.dir == AttackDef.Dir.THRUST) or (k == "cast" and cur_attack.heavy):
		return k
	return ""


func _parry_matches(letter: String) -> bool:
	if group != null and group.refused(letter):
		return false
	if shot() != "":
		return letter == "U"
	match cur_attack.dir:
		AttackDef.Dir.LEFT: return letter == "L"
		AttackDef.Dir.RIGHT: return letter == "R"
		AttackDef.Dir.OVER: return letter == "U"
	return false


func _whiff(anim_dir: int) -> void:
	tlog("whiff")
	p_state = PState.SWING
	p_timer = WHIFF_LOCK
	player.play(&"slash", anim_dir, 0.14)
	sfx.swing(-8.0)
	if _tutorial_slowed:
		fx._restore_time()
	if not tutorial:
		posture.p_gain(float(Tune.B1.p_gain_whiff))
		posture.p_check_break()


func _parry(side: int) -> void:
	var perfect := (Tick.is_perfect(Tick.left_ticks(e_timer)) if Tick.on else e_timer <= perfect_window()) and not _tutorial_slowed
	perfect = (art != null and art.parry()) or perfect
	tlog("parry%s left=%d" % [" perfect" if perfect else "", roundi(e_timer / Tick.TICK)])
	grade.perfect = perfect
	if group != null:
		group.mark_answered("perfect" if perfect else "parry")
	law_event("answer:parry")
	stats.parries += 1
	p_state = PState.SWING
	p_timer = 0.1
	fx.blades_meet(side, cur_attack.dir, shot() != "")
	var mid := player.get_clash_point().lerp(enemy.get_clash_point(), 0.6)
	fx.parried(perfect, mid)
	if not pvp.is_empty():
		hud.banner("PERFECT PARRY" if perfect else "PARRY", Color(1.0, 0.95, 0.75), 0.5)
		e_state = EState.IDLE
		enemy.set_tell(Color.BLACK, 0.1)
		enemy.play(&"stagger")
		player.play(&"slash", -side, 0.12)
		if perfect and cur_attack.dir == AttackDef.Dir.OVER and pvp_net.can_clash():
			# A perfect parry of an overhead binds the blades: both mash (duel_pvp.gd clash).
			pvp_net.clash_begin(true)
			return
		pvp_net._pvp_report("parried", slash_damage * Rules.riposte_mult("pvp"), perfect)
		pvp_net._pvp_my_turn()
		return
	_add_surge(15.0)
	mana = minf(mana + 10.0, 100.0)
	var parry_heal := Rules.heal("parry", "", leech)
	if parry_heal > 0.0:
		p_hp = minf(p_hp + parry_heal, player_max_hp)
	var shooter := shot()
	if shooter != "":
		# Deflected: the shot goes back at the foe, harder when perfect (a caster's bolt always did 1.5x).
		var back := cur_attack.damage * Rules.deflect_mult(perfect, shooter)
		hud.float_text(("RETURNED %d" if perfect else "DEFLECTED %d") % int(back), enemy.get_clash_point() + Vector3(0, 0.6, 0), Color(0.8, 0.6, 1.0) if shooter == "cast" else Color(1.0, 0.95, 0.8), true)
		_side_hit(back)
		fx.shot_flies(player.get_clash_point(), enemy.get_clash_point(), shooter)
	if perfect:
		stats.perfect += 1
		if element == "storm":
			var sd := slash_damage * 2.5 * _element_mult() * (1.0 + float(gear_fx.get("shock", 0.0)))
			hud.float_text(str(int(round(sd))), enemy.get_clash_point() + Vector3(0, 0.5, 0), Items.ELEMENT_COLORS.storm, true)
			_side_hit(sd)
		if gear_fx.has("mirror") and shooter == "":
			_back("mirrored", cur_attack.damage * float(gear_fx.mirror), Color("#9FE8E0"))
	var gain := def.break_per_parry * float(Tune.B1.gain_perfect if perfect else Tune.B1.gain_parry)
	gain *= 1.0 - float(Tune.GAP.posture) * gap
	if cur_attack.heavy and shooter == "" and can_lock() and not tutorial and not posture.e_gain(gain * 0.5):
		_lock_start(perfect)
	elif not posture.e_gain(gain):
		hud.banner("PERFECT PARRY" if perfect else "PARRY", Color(1.0, 0.95, 0.75), 0.5)
		ai._open(def.stagger_time + (0.5 if perfect else 0.0) + (0.35 if Run.perk("b2") else 0.0), "parry")
		# The counter: the swipe back the other way (an overhead is answered from below).
		if perfect and shooter == "":
			riposte = "D" if cur_attack.dir == AttackDef.Dir.OVER else ("R" if side < 0 else "L")
			if Run.data.assist:
				teach("perfect", "PERFECT. FOLLOW THE ARROW.")
	fx.land_in = 0.0
	if perfect and Run.perk("g3"):
		var g3 := slash_damage * Rules.riposte_mult("perk")
		hud.float_text("RIPOSTE %d" % int(g3), enemy.get_clash_point() + Vector3(0.4, 0.2, 0), Color(0.6, 0.9, 1.0), true)
		_side_hit(g3)
	if procs != null:
		procs.parried(perfect, shooter, cur_attack.heavy)


## `named`: "RIPOSTE" for the counter after a perfect parry, a chain ender at Tune.READ.riposte_mult.
func _slash_hit(v: Vector2, letter: String, anim_dir: int, named := "") -> void:
	var wf := _wf()
	var dmg := slash_damage * Rules.chain_mult(family, w_trait, hit_combo, not pvp.is_empty())
	if open_reason == "broken":
		dmg *= 1.25
	var own: bool = art != null and art.own()
	if (hit_combo == 0 or own) and named == "" and float(wf.get("first", 1.0)) != 1.0:
		# A polearm's reach: the first cut of every opening (Tune.WEAPON first).
		dmg *= float(wf.first)
		hud.float_text("REACH", enemy.get_clash_point() + Vector3(0, 0.6, 0), Color(0.95, 0.9, 0.75))
	elif (hit_combo % 3 == 2 or own) and named == "" and float(wf.get("reap", 1.0)) != 1.0:
		# A scythe's harvest: every third cut of an opening (Tune.WEAPON reap).
		dmg *= float(wf.reap)
		hud.float_text("REAP", enemy.get_clash_point() + Vector3(0, 0.6, 0), Color(0.75, 0.95, 0.7))
	slash_seq.append(letter)
	var bonus := named
	if named != "":
		dmg *= Rules.riposte_mult("swipe", family, w_trait, not pvp.is_empty())
		slash_seq.clear()
	for c in (COMBOS if named == "" else []):
		var seq: Array = c.seq
		if slash_seq.size() >= seq.size() and slash_seq.slice(-seq.size()) == seq:
			var mult := float(c.mult)
			if family == "longsword" and c.name == "FLURRY":
				mult *= 1.2
			elif family == "greatsword" and c.name == "CLEAVE":
				mult = 3.0
			dmg *= mult
			bonus = c.name
			slash_seq.clear()
			break
	dmg = law_value("cut", dmg * _element_mult())
	if gear_fx.has("keen") and open_reason in ["broken", "posture"]:
		dmg *= 1.0 + float(gear_fx.keen)
		stats["keen"] = int(stats.get("keen", 0)) + 1
	if procs != null:
		dmg *= float(procs.cut(bonus))
	if not _el_told and element != "" and element in [def.weak, def.resist]:
		_el_told = true
		hud.float_text("WEAK TO %s!" % element.to_upper() if element == def.weak else "RESISTS %s" % element.to_upper(),
			enemy.get_clash_point() + Vector3(0, 1.1, 0), Items.ELEMENT_COLORS.get(element, Color.WHITE))
	if element == "ember":
		burn = 3.0
		proc_burn = false
	if bonus != "" and element == "frost":
		chill = 5.0 + float(gear_fx.get("chill", 0.0))
		hud.float_text("CHILLED", enemy.get_clash_point() + Vector3(0, 0.8, 0), Items.ELEMENT_COLORS.frost)
	if bonus != "":
		p_hp = minf(p_hp + Rules.heal("ender", "", 0.0, Run.perk("b3")), player_max_hp)
	if bonus != "" and named == "" and family == "twin":
		dmg *= 1.5
	hit_combo += 1
	stats.best_combo = maxi(stats.best_combo, hit_combo)
	_add_surge(3.0)
	p_state = PState.SWING
	p_timer = slash_lock
	player.play(&"slash", anim_dir, float(wf.swing))
	if p_hp < player_max_hp:
		p_hp = minf(p_hp + Rules.heal("cut", w_trait), player_max_hp)
	var side := -1 if letter == "L" else 1
	# Score immediately. Let the blade travel before the freeze, recoil, number, sparks and sound (duel_fx.gd `at_contact`),
	# and before the fall or the broken posture that this cut brings.
	if fx.timed():
		var contact := float(wf.swing)
		fx.land_in = contact
		player.call(&"step_to_cut", enemy.global_position, contact, family)
		if contact >= 0.13:
			sfx.swing(-12.0)  # a heavy blade is heard coming
		if family == "chain" and letter in ["L", "R"] and player.has_method(&"chain_lash"):
			player.call(&"chain_lash", enemy.get_clash_point(), contact)
	fx.at_contact(func():
		if result != "" or e_state == EState.DEAD:
			return
		_cut_impact(side, v, letter, bonus != "")
		var pos := enemy.get_clash_point() + Vector3(randf_range(-0.4, 0.4), 0.3, 0)
		if bonus != "":
			hud.banner(bonus, Color(1.0, 0.75, 0.3), 0.6)
			hud.float_text(str(int(round(dmg))), pos, Color(1.0, 0.7, 0.2), true)
		else:
			hud.float_text(str(int(round(dmg))), pos, Color(1, 0.95, 0.8)))
	stats.sword_dmg += minf(dmg, e_hp)
	tlog("cut %s %.2f" % [letter, dmg])
	_damage_enemy(dmg)
	if gear_fx.has("bleed"):
		if bleed <= 0.0:
			_bleed_tick = float(Tune.EFFECT_FEEL.bleed_step)
		bleed += dmg * float(gear_fx.bleed)
	posture.e_gain(float(Tune.B1.gain_ender if bonus != "" else Tune.B1.gain_cut) * (float(Tune.TRAITS.sunder) if w_trait == "sunder" else 1.0) * (1.0 + float(gear_fx.get("quake", 0.0))))
	if procs != null:
		procs.cut_done(dmg)
	fx.land_in = 0.0


func _cut_impact(side: int, v: Vector2, letter: String, ender: bool) -> void:
	if open_reason != "posture" and e_state != EState.WINDUP:
		enemy.play(&"hit", side, 0.12)
	enemy.flash(Color(1.0, 0.9, 0.7))
	fx.cut_landed(v, letter, ender)


## The hero takes its fighting stance off with the fight.
func _exit_tree() -> void:
	if is_instance_valid(player) and "moveset" in player:
		player.moveset = ""


## The equipped weapon family's feel (Tune.WEAPON); PvP fights all take the longsword's numbers.
func _wf() -> Dictionary:
	return Rules.family_feel(family, not pvp.is_empty())


## `by_execution`: the caller finishes the foe at once, so no killing-blow shot.
func _damage_enemy(dmg: float, by_execution := false) -> void:
	e_hp -= dmg
	if e_hp <= 0.0 and law_event("fell"):  # Mac gets up again (mac_fight.gd)
		return
	if e_hp <= 0.0:
		e_hp = 0.0
		lock = -1.0
		e_state = EState.FINISHER
		e_timer = 3.0
		fin_left = 3.0
		tutorial_hint = ""
		fx.at_contact(func():
			if e_state == EState.FINISHER:
				enemy.play(&"broken"))
		_fin_at = Time.get_ticks_msec()
		if by_execution and _has_choice():
			_hold_finish = true
			by_execution = false
		if not by_execution:
			fx.at_contact(func():
				if e_state == EState.FINISHER:
					fx.killing_blow())
	else:
		_check_enrage()


## Dungeon armour gives some of a blow back (thorns, mirror): a side blow, counted under `what` for the checks.
func _back(what: String, dmg: float, col: Color) -> void:
	if dmg < 0.5:
		return
	stats[what] = float(stats.get(what, 0.0)) + Rules.side_hit(e_hp, dmg)
	hud.float_text(str(int(round(dmg))), enemy.get_clash_point() + Vector3(0.3, 0.6, 0), col)
	_side_hit(dmg)


## A side blow (returned shot, storm parry, counter): never the killing blow (Rules.side_hit), but it can enrage.
func _side_hit(dmg: float) -> void:
	e_hp -= Rules.side_hit(e_hp, dmg)
	_check_enrage()


func _check_enrage() -> void:
	if not enraged and e_hp > 0.0 and e_hp <= def.max_hp * 0.5:
		enraged = true
		e_speed *= 1.15
		hud.banner("ENRAGED", Color(1.0, 0.3, 0.2), 1.0)
		hud.caption(Story.bark(def.display_name, "enrage"))


func input_dodge(dir: int) -> void:
	if _late(input_dodge.bind(dir)):
		return
	if result != "" or not started or paused or blocking or p_state == PState.DEAD:
		return
	if p_state != PState.READY:
		_buffer("dodge", Vector2.ZERO, dir)
		return
	if law_stops("dodge") or (group != null and group.refused("dodge")):
		return
	if dodge_charges < 1.0:
		hud.float_text("WINDED", player.get_clash_point() + Vector3(0, 0.6, 0), Color(0.7, 0.8, 1.0))
		teach("winded", "WINDED. THE DIAMONDS REFILL.")
		return
	dodge_charges -= 1.0
	tlog("dodge %d" % dir)
	p_state = PState.DODGE
	dodge_dir = dir
	dodge_elapsed = 0.0
	player.play(&"dodge", dir)
	sfx.play("whoosh", -12.0)
	if _tutorial_slowed:
		fx._restore_time()
	if _move_tw:
		_move_tw.kill()
	_move_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move_tw.tween_property(player, "position:x", player_home.x + 1.0 * dir, 0.14)
	_move_tw.tween_property(self, "_cam_offset_x", 0.35 * dir, 0.14)
	_move_tw.chain().tween_interval(0.14)
	_move_tw.chain().tween_property(player, "position:x", player_home.x, 0.18)
	_move_tw.parallel().tween_property(self, "_cam_offset_x", 0.0, 0.18)


func input_block(down: bool) -> void:
	if _late(input_block.bind(down)):
		return
	if down and e_state == EState.FINISHER and can_spare:
		if _choice_ready():
			spare()
		return
	if down and group != null and group.refused("block"):
		return
	_block_wanted = down
	if result != "" or not started or paused or p_state == PState.DEAD:
		return
	if down:
		_block_time = stats.time
		_block_tick = tick
	if p_state == PState.READY:
		blocking = down and shield > 0.0
		player.play(&"block" if blocking else &"idle")
	elif not down:
		blocking = false


func input_super() -> void:
	if _late(input_super):
		return
	if not pvp.is_empty():
		return
	if e_state == EState.FINISHER and result == "":
		if _choice_ready():
			take_throne()
		return
	if result != "" or not started or paused or super_meter < 100.0 or p_state != PState.READY:
		return
	if e_state in [EState.INTRO, EState.FINISHER, EState.DEAD]:
		return
	super_meter = 0.0
	_taught("surge")
	_surge_art().begin()
	if procs != null:
		procs.on("surge")


func input_ranged() -> void:
	if _late(input_ranged):
		return
	if result != "" or not started or paused or blocking or p_state != PState.READY or shots <= 0:
		return
	if e_state in [EState.INTRO, EState.FINISHER, EState.DEAD]:
		return
	shots -= 1
	stats.shots += 1
	if Items.is_bow(ranged_id):
		Run.add_mat("arrow", -1)
	p_state = PState.SWING
	p_timer = 0.35
	player.play(&"shoot", 1 if ranged_id == "throwing_knives" else 0, 0.12)
	if ranged_look != null:
		ranged_look.call(&"shot")
	sfx.play("bow_loose" if Items.is_bow(ranged_id) else "whoosh", -3.0, 0.1)
	if group != null and group.sidearm():
		return
	if Items.is_bow(ranged_id):
		fx.shot_flies(player.get_clash_point(), enemy.get_clash_point(), "bow")
	else:
		hud.shot_streak()
	fx._burst(enemy.get_clash_point(), 12)
	enemy.flash(Color(1, 1, 0.8))
	var dmg := 7.0 * float(Items.info(ranged_id).power) * ranged_mult
	if e_state == EState.WINDUP:
		if _tutorial_slowed:
			fx._restore_time()
		hud.banner("INTERRUPTED", Color(0.9, 0.95, 1.0), 0.6)
		sfx.play("hit")
		ai._open(0.9, "parry")
		posture.e_gain(float(Tune.B1.gain_ranged))
		bow_trick(dmg)
	else:
		hud.float_text(str(int(round(dmg))), enemy.get_clash_point() + Vector3(0, 0.4, 0), Color(0.9, 0.95, 1.0), true)
		sfx.play("hit")
		_damage_enemy(dmg)


## The arrow broke a blow: a bow with a trick does it now (duel_bows.gd, in the east's pack; docs/RANGED.md, "In a duel").
func bow_trick(dmg: float, row := {}) -> void:
	if Items.info(ranged_id).has("trick") and ResourceLoader.exists("res://scripts/duel_bows.gd"):
		(load("res://scripts/duel_bows.gd") as GDScript).call("broke", self, str(Items.info(ranged_id).trick), dmg, row)


func input_spell() -> void:
	if _late(input_spell):
		return
	if result != "" or not started or paused or spell_id == "" or mana < 100.0 or p_state == PState.DEAD:
		return
	if e_state in [EState.INTRO, EState.FINISHER, EState.DEAD]:
		return
	mana = 0.0
	stats.casts += 1
	if p_state == PState.READY and not blocking:
		player.play(&"cast", 1 if spell_id == "ward" else 0, 0.12)
	sfx.play("break", -9.0, 0.1)
	sfx.play({"ember_bolt": "spell_fire", "frost_bind": "spell_frost", "ward": "spell_ward"}.get(spell_id, "spell_hush"), -2.0, 0.04)
	_shake = maxf(_shake, 0.8)
	fx._punch(50.0)
	match spell_id:
		"ember_bolt":
			hud.banner("EMBER BOLT", Items.ELEMENT_COLORS.ember, 0.8)
			enemy.flash(Items.ELEMENT_COLORS.ember)
			fx._burst(enemy.get_clash_point(), 28)
			if fx.cel:
				fx.Fx.ember_bolt(self, player.get_clash_point() + Vector3(0, 0.2, 0), enemy.get_clash_point())
			burn = 6.0
			proc_burn = false
			var dmg := 42.0 * spell_mult * Rules.element_mult("ember", def.weak, def.resist)
			hud.float_text(str(int(round(dmg))), enemy.get_clash_point() + Vector3(0, 0.5, 0), Items.ELEMENT_COLORS.ember, true)
			_damage_enemy(dmg)
		"frost_bind":
			hud.banner("FROST BIND", Items.ELEMENT_COLORS.frost, 0.8)
			enemy.flash(Items.ELEMENT_COLORS.frost)
			chill = 9.0
			if fx.cel:
				fx.Fx.frost_bind(self, fx.cel_feet(enemy), 1.8)
			if _tutorial_slowed:
				fx._restore_time()
			ai._open(1.8, "parry")
			posture.e_gain(float(Tune.B1.gain_frost))
		"ward":
			hud.banner("WARD", Color(0.6, 0.75, 1.0), 0.8)
			player.flash(Color(0.5, 0.65, 1.0))
			warded = true
			if fx.cel:
				fx.Fx.ward(self, fx.cel_feet(player), true)


## The last guardian of the tower: the duel that writes Run.data.flags.ending.
func _last_guardian() -> bool:
	return pvp.is_empty() and def.display_name in ["The Hollow Regent", "The Usurper King"]


## The flag this foe's encounter asks the duel to write ("" for none): Run.encounter.spare_flag = "gaz" offers
## Spare at the finisher and leaves Run.data.flags.gaz as "spare" or "kill".
func _spare_flag() -> String:
	return str(_enc.get("spare_flag", "")) if pvp.is_empty() else ""


## The sluice can be opened: a hand was promised to it (quest a3_sluice: Maren's or the heir's own) and it has
## not been opened before. Whoever holds it stays inside, so it opens once.
func can_flood() -> bool:
	return _last_guardian() and str(Run.data.flags.get("a3_sluice", "")) in ["maren", "self"] and not Run.data.flags.has("flooded")


## A press made as the foe breaks was aimed at the fight, not at the choice: the finisher takes its choices (spare,
## throne, sluice, and the killing blow where there is a choice) only 0.35 s after it opens.
func _choice_ready() -> bool:
	return Time.get_ticks_msec() - _fin_at >= 350


## Whether the finisher offers anything besides the killing blow.
func _has_choice() -> bool:
	return can_spare or _last_guardian()


## The ending's lines (Story.ENDINGS, or the writer's table in quests_act3.json): said in the duel, and left as
## captions for the walk out.
func _ending_lines(key: String) -> void:
	var e := Story.ending(key)
	if e.say != "":
		hud.caption(e.say)
	Run.tale.append_array(e.after)


func spare() -> void:
	if e_state != EState.FINISHER or not can_spare:
		return
	if _spare_flag() != "":
		_spare_foe()
		return
	e_state = EState.DEAD
	fx._restore_time()
	spared = true
	_ending = "spare"
	player.play(&"idle")
	enemy.play(&"broken")
	sfx.play("finish", 0.0, 0.0)
	Run.data.cinders += 3
	_ending_lines("spare")
	_bank_kill()
	_end("win")


## Spare a foe of the land that can be spared (spare_flag). It counts as the kill for quests, loot and the win;
## the record in `slain` carries `spared` so the host can leave the figure standing or walk it off.
func _spare_foe() -> void:
	e_state = EState.DEAD
	fx._restore_time()
	spared = true
	Run.data.flags[_spare_flag()] = "spare"
	player.play(&"idle")
	enemy.play(&"broken")
	sfx.play("finish", 0.0, 0.0)
	var said := Story.bark(def.display_name, "spare")
	if said != "":
		hud.caption(said)
	_sparing = true
	_bank_kill()
	_sparing = false
	if not _face_next(0.8):
		_end("win")


func take_throne() -> void:
	if e_state != EState.FINISHER or not _last_guardian():
		return
	Run.data.flags["throne"] = true
	_ending = "throne"
	_heir_gone = true
	Run.data.cinders += 2
	_ending_lines("throne")
	_hold_finish = false
	_finish()


## Open the sluice: the pyre drowns, and the warmth with it. The hand on it stays inside: Maren's, or the heir's
## own, and then the next heir wakes by the hearth (Run.new_heir, as after a death in the tower).
func flood() -> void:
	if e_state != EState.FINISHER or not can_flood():
		return
	var hand := str(Run.data.flags.a3_sluice)
	e_state = EState.DEAD
	fx._restore_time()
	_ending = "flood"
	_heir_gone = hand == "self"
	Run.data.flags["flooded"] = hand
	player.play(&"idle")
	enemy.play(&"death")
	enemy.flash(Color(0.5, 0.7, 1.0))
	enemy.set_tell(Color.BLACK, 0.1)
	sfx.play("finish", 0.0, 0.0)
	_shake = 1.2
	hud.banner("THE SLUICE OPENS", Color(0.55, 0.75, 1.0), 1.6)
	Run.data.cinders += 3
	_ending_lines("flood_" + hand)
	_bank_kill()
	_end("win")


## Test aid (--ending=): bring the foe to the finisher, then take the ending asked for. True once it is taken.
func _auto_end() -> bool:
	if e_state in [EState.INTRO, EState.DEAD] or result != "":
		return false
	if e_state != EState.FINISHER:
		_damage_enemy(9999.0, true)
		_hold_finish = false
	match _auto_ending:
		"spare": spare()
		"throne": take_throne()
		"flood": flood()
	if e_state == EState.FINISHER:
		_finish()
	_auto_ending = ""
	return true


func input_potion() -> void:
	if _late(input_potion):
		return
	if result != "" or not started or paused or p_state == PState.DEAD or not pvp.is_empty():
		return
	if e_state == EState.FINISHER and can_flood():
		if _choice_ready():
			flood()
		return
	if int(Run.data.potions) <= 0 or p_hp >= player_max_hp or law_stops("flask"):
		return
	if dry:
		hud.banner("TEETOTAL", Color(0.6, 0.8, 1.0), 0.6)
		return
	# A group fight allows Tune.GROUP.flasks of them (one): sloppy play is not drunk away while everyone attacks.
	if group != null and _group_flasks >= int(group.num("flasks")):
		hud.banner("NO MORE FLASKS THIS FIGHT", Color(0.5, 1.0, 0.6), 0.9)
		return
	_group_flasks += 1
	Run.data.potions -= 1
	_taught("flask")
	p_hp = minf(p_hp + player_max_hp * 0.45, player_max_hp)
	player.flash(Color(0.3, 1.0, 0.5))
	hud.banner("FLASK", Color(0.5, 1.0, 0.6), 0.5)
	if procs != null:
		procs.on("flask")
	sfx.play("tell", -4.0, 0.0)


func set_paused(p: bool) -> void:
	if result != "" or not started:
		return
	paused = p
	# A duel against a player goes on under the menu: stopping the tree would stop my answers and pings to them.
	get_tree().paused = p and pvp.is_empty()


func _finish() -> void:
	if e_state == EState.DEAD:
		return
	if _hold_finish:
		_hold_finish = false
		return
	if law_event("foe_down"): return
	e_state = EState.DEAD
	if _spare_flag() != "":
		Run.data.flags[_spare_flag()] = "kill"
	fx._restore_time()
	var swing := float(_wf().finish)
	player.play(&"finisher", 1, swing)
	enemy.set_tell(Color.BLACK, 0.1)
	if fx.timed():
		# The last blow is swung at full speed, and the foe falls when it arrives (it fell 0.6 to 0.9 s before).
		fx.land_in = swing
		player.call(&"step_to_cut", enemy.global_position, swing, family)
		sfx.swing(-6.0)
	fx.at_contact(_last_blow)
	# The throne's own line was just said (take_throne); a plain finish of the last guardian may have one too.
	var last_words := Story.bark(def.display_name, "death")
	if _ending == "" and _last_guardian() and Story.ending("finish").say != "":
		last_words = Story.ending("finish").say
	if _ending != "throne":
		hud.caption(last_words)
	if _ending == "" and _last_guardian():
		_ending = "finish"
	_bank_kill()
	fx.deciding_blow()
	var travel: float = fx.land_in
	fx.land_in = 0.0
	# The push-in, freeze and slow motion take about 1.1 s of real time; then the camera eases back.
	var shot := float(Tune.B1.push_time) + float(Tune.B1.push_freeze) + float(Tune.B1.push_slow_time) + 0.05 + travel
	if _face_next(shot):
		return
	get_tree().create_timer(shot, true, false, true).timeout.connect(func():
		if result == "pending":
			fx._cam_release()
			player.play(&"victory"))
	_end("win")


## What is seen and heard as the last blow arrives.
func _last_blow() -> void:
	enemy.play(&"death")
	enemy.flash(Color.WHITE)
	sfx.layer("L7")
	_shake = 1.6
	fx._buzz(120)
	fx._burst(enemy.get_clash_point(), 28)
	fx._burst2(enemy.get_clash_point(), 28)
	hud.slash_streak(Vector2(1, -0.3), true)
	if fx.cel:
		fx.cel_cut(enemy.get_clash_point(), Vector2(1, -0.3), true)
		var fallen := enemy
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(fallen) and is_instance_valid(self):
				fx.Fx.death_ash(self, fx.cel_feet(fallen)))


## With more foes standing, turn to the next after `wait` seconds of real time. False when this was the last.
func _face_next(wait: float) -> bool:
	if others.is_empty():
		return false
	var next: Dictionary = others.pop_front()
	get_tree().create_timer(wait, true, false, true).timeout.connect(func():
		if result == "":
			cinematic = 0.0
			stage._face(next, 0.5)
			hud.banner(def.display_name, Color(1.0, 0.8, 0.5), 0.9))
	return true


## `flank`: the row of a foe that fell while another was the mark (duel_group.gd); else the foe being fought.
func _bank_kill(flank := {}) -> void:
	if group != null and group.banked(flank.get("node", enemy)):
		# Revived, and down again: its kill was paid the first time.
		last_down = foes.find_custom(func(f): return f.node == flank.get("node", enemy))
		law_event("foe_down")
		return
	if procs != null and not _sparing:
		procs.on("kill")
	var last := others.is_empty() and flank.is_empty()
	var bonus: int = int(stats.best_combo) * 2 if last else 0
	if stats.hits_taken == 0 and last:
		bonus += 10
	bonus = int(law_value("gold", bonus))
	var foe: Dictionary = flank if not flank.is_empty() else {"node": enemy, "def": def, "enc": _enc}
	var enc: Dictionary = foe.enc
	Run.encounter = enc
	# Blade xp for the kill itself, so a stronger foe is worth more than its health alone: 17 a level on the land,
	# 60 a tier in the tower (half as much again each loop). Counted before on_win, which may move the tier and loop on.
	var kxp := 0
	if enc.has("wild"):
		# A quest foe (foes.json `quest`) is not in Land.FOES: its own row gives the level.
		kxp = 17 * int(enc.get("level", Land.FOES.get(enc.wild, Content.dict("foes", "quest").get(enc.wild, {})).get("level", 0)))
	elif enc.get("kind", "") != "jamsheed":
		kxp = int(60 * int(Run.data.floor) * (1.0 + 0.5 * int(Run.data.loop)))
	reward.kill_xp = int(reward.get("kill_xp", 0)) + int(kxp * Run.slay_mult())
	# Before on_win: the last quest ends inside it, and its closing words read how (_write_ending does the rest).
	if flank.is_empty() and _last_guardian():
		Run.data.flags["ending"] = _ending if _ending != "" else "finish"
		if _ending in ["", "finish"]:
			Run.tale.append_array(Story.ending("finish").after)
	# A fight on the land (a host that lays loot) leaves the loot on the ground where the foe fell (overworld_loot.gd).
	var r := Run.on_win(bonus, host != null and host.has_method("lay_loot"))
	Run.encounter = _enc
	slain.append({"node": foe.node, "def": foe.def, "enc": enc, "loot": r.get("ground", []), "spared": _sparing})
	# For a room law (bell order): which foe of `foes` just fell.
	last_down = foes.find_custom(func(f): return f.node == foe.node)
	law_event("foe_down")
	if group != null:
		group.downed(flank)
	reward.gold = int(reward.get("gold", 0)) + int(r.gold)
	reward.drops = (reward.get("drops", []) as Array) + (r.get("drops", []) as Array)
	reward.cleared = reward.get("cleared", false) or r.get("cleared", false)
	reward.kind = r.get("kind", "wild")
	reward.vit = float(reward.get("vit", 0.0)) + (foe.def as EnemyDef).max_hp * 0.25


func _end(outcome: String) -> void:
	result = "pending"
	if outcome == "spar":  # nothing is won, lost, spent or learnt
		Music.disengage()
		await get_tree().create_timer(0.4, true, false, true).timeout
		fx._restore_time()
		result = outcome
		proceed("")
		return
	if outcome == "fled":
		Music.disengage()
	else:
		Music.duel_end(outcome == "win")
	was_in_tower = Run.data.in_tower
	if outcome == "win" and pvp.is_empty():
		# A quick win can finish before the fourth prompt. Don't carry the
		# lesson's damage cap and death protection into every later fight.
		if tutorial:
			Run.data.tutorial_done = true
		for rec in slain:
			if not rec.enc.has("bout"):
				Cutscene.event("beat:" + str(rec.def.display_name))
		if _ending != "":
			Cutscene.event("ending:" + _ending)
		if _last_guardian():
			_write_ending()
		if _bot != "" and _spare_flag() != "":
			print("SPAREFLAG %s=%s kills=%d" % [_spare_flag(), str(Run.data.flags.get(_spare_flag(), "")), int(Run.data.kills)])
	if outcome == "win":
		reward.flawless = stats.hits_taken == 0 and pvp.is_empty()
		reward.spared = _ending == "spare"
		reward.ending = _ending
		reward.heir = _heir_gone
	elif pvp.is_empty() and outcome == "lose":
		Run.tally("fell", Run.foe_key(_enc))  # before the fall leaves the tower's floor
		Run.on_lose()
	if pvp.is_empty():
		if group != null:
			group.remember(outcome)
		Run.oil_spend()
		_tally(outcome == "win")

	var gains := {
		"blade": int(stats.sword_dmg * 0.6) + (int(reward.get("kill_xp", 0)) if outcome != "lose" and pvp.is_empty() else 0),
		"guard": int(stats.parries) * 30 + int(stats.perfect) * 25 + int(stats.blocks) * 12 + int(stats.dodges) * 10,
		"archery": int(stats.shots) * 18,
		"sorcery": int(stats.casts) * 40,
		"vitality": int(stats.dmg_taken * 0.8 + float(reward.get("vit", 0.0))),
	}
	reward.gains = []
	for sk in gains:
		if gains[sk] > 0:
			var before := Run.skill_xp(sk)
			var up := Run.train(sk, gains[sk])
			# Use the credited XP, including the active rate. Never train twice.
			reward.gains.append([Craft.SKILLS[sk].name, Run.skill_xp(sk) - before, Run.skill(sk), up, sk])
	if reward.has("start_marks"):
		load("res://scripts/duel_marks.gd").finish(reward)
	var weapon_id: String = Run.data.equipped.weapon
	var previous := Run.mastery_points(weapon_id)
	Run.gain_mastery(int(stats.sword_dmg))
	var earned := Run.mastery_points(weapon_id) - previous
	if earned > 0 and pvp.is_empty():
		reward.mastery_gain = earned
		reward.mastery_weapon = weapon_id
	Run.xp_log.clear()
	Run.save()
	var wait := get_tree().create_timer(1.6 if outcome != "fled" else 0.4, true, false, true)
	wait.timeout.connect(func():
		fx._restore_time()
		result = outcome
		if outcome == "fled":
			proceed("")
			return
		hud.show_result(outcome == "win")
		if _bot != "":
			tlog("end %s hp=%.2f foe=%.2f" % [outcome, p_hp, e_hp])
			if group != null:
				print(group.report(outcome))
			print("RESULT %s %s time=%.1f parries=%d perfect=%d dodges=%d best_combo=%d hits_taken=%d hp=%.0f gold=%d execs=%d foes=%d" % [
				outcome, def.display_name, stats.time, stats.parries,
				stats.perfect, stats.dodges, stats.best_combo, stats.hits_taken, p_hp, int(reward.get("gold", 0)), stats.execs, slain.size()])
			print("DUELEND %s hp=%.0f max=%.0f foe_hp=%.0f foe_max=%.0f time=%.1f" % [outcome, p_hp, player_max_hp, e_hp, def.max_hp, stats.time])
			print("GLANCES %d chance=%.2f" % [int(stats.get("glances", 0)), glance])
			if not gear_fx.is_empty():
				print("GEARFX mended=%.1f bled=%.1f doubles=%d warded=%d thorned=%.1f mirrored=%.1f snared=%d keen=%d" % [float(stats.get("mended", 0.0)) + _mended, stats.get("bled", 0.0), stats.get("doubles", 0), stats.get("warded", 0),
					stats.get("thorned", 0.0), stats.get("mirrored", 0.0), stats.get("snared", 0), stats.get("keen", 0)])
			if procs != null:
				print(procs.report())
			if _bot == "tour" or host != null:
				proceed("")
			else:
				get_tree().quit())


## For the tally: what the hero did and, of a foe fought alone, the fastest win and the ones with no hit taken.
func _tally(won: bool) -> void:
	for k: String in ["parries", "perfect", "dodges", "execs"]:
		Run.tally("did", k, int(stats[k]))
	if won and slain.size() == 1:
		var who := str(slain[0].enc.get("as", ""))
		var best: Dictionary = Run.data.tally.get_or_add("best", {})
		best[who] = snappedf(minf(float(best.get(who, 1e6)), stats.time), 0.1)
		Run.tally("clean", who, int(stats.hits_taken == 0))


## The last guardian is down: Run.data.flags.ending says how (finish, spare, throne or flood), for the epilogue
## and every line after it. Where the ending left no heir to walk out, the next one takes up the sword.
func _write_ending() -> void:
	Run.data.flags["ending"] = _ending if _ending != "" else "finish"
	if _heir_gone:
		Run.new_heir()
	if _bot != "":
		if Run.args_ask(["--ending="]):
			print("ENDING_FILM queued=%s" % Cutscene.pending())
		print("ENDING %s bloodline=%d loop=%d in_tower=%s flags=%s next=%s" % [Run.data.flags.ending, int(Run.data.bloodline), int(Run.data.loop),
			str(Run.data.in_tower), JSON.stringify(Run.data.flags), EnemyDef.make_for(Run.FLOORS, 0).display_name])


func proceed(_unused: String) -> void:
	Engine.time_scale = 1.0 if _bot == "" else _base_time
	get_tree().paused = false
	if fx.cel:
		fx.Fx.release()
	if host == null:
		get_tree().change_scene_to_file(Run.home_scene())
		return
	if not pvp.is_empty() and Online.message.is_connected(pvp_net._pvp_message):
		Online.message.disconnect(pvp_net._pvp_message)
	stage._release()
	# With the heir gone (see _heir_gone) the tower hands over as it does after a fall: straight to the hearth.
	host.duel_done(result == "win" and not _heir_gone, self)
	queue_free()

