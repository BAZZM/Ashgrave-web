extends RefCounted
## Every tunable number of the duel's feel and posture (docs/COMBAT_SPEC.md, Build 1).
## Constants only: no duel code holds a number of its own for these. Build 2 and 3
## add B2 and B3 here. Used as `const Tune := preload("res://scripts/combat_tune.gd")`
## and read as `Tune.B1.cut_freeze`.
##
## Times are real seconds unless the name says "game". Real seconds do not stretch
## with slow motion or the bots' 4x clock.

## Combat version carried as `cv` on PvP cards. Missing = 1 (the game before Build 1).
## Both players run min(mine, theirs): below 2 the old defence rules apply.
const CV := 3

## How each weapon family (items.json `families`) fights, solo duels only (PvP keeps one rule for all):
## swing: seconds a cut takes to land on screen; chain: damage added per cut in a chain (was 0.04 for all);
## riposte: the counter after a perfect parry, times Tune.READ.riposte_mult; chip: share of a cut that gets through a
## foe that is not open (was nothing: "GUARDED"); freeze, shake: times the cut's hit-stop and camera shake;
## finish: seconds the killing blow takes to land.
const WEAPON := {
	"longsword": {swing = 0.10, chain = 0.04, riposte = 1.25, chip = 0.0, freeze = 1.0, shake = 1.0, finish = 0.16},
	"twin": {swing = 0.07, chain = 0.07, riposte = 1.0, chip = 0.0, freeze = 0.7, shake = 0.8, finish = 0.14},
	"greatsword": {swing = 0.15, chain = 0.03, riposte = 1.0, chip = 0.3, freeze = 1.6, shake = 1.5, finish = 0.22},
	# Three more families (23 Dec), each with one rule of its own, read with .get so the first three need no new keys:
	# first: times the first cut of every opening ("REACH"); bind: share of B1.gain_cut a cut adds to the posture of
	# a foe that is not open ("BIND": the guard can be broken by attacking); surge: times every gain of the surge meter.
	"polearm": {swing = 0.13, chain = 0.03, riposte = 1.1, chip = 0.15, freeze = 1.25, shake = 1.2, finish = 0.2, first = 1.6},
	"chain": {swing = 0.09, chain = 0.05, riposte = 1.0, chip = 0.0, freeze = 0.85, shake = 0.9, finish = 0.16, bind = 0.85},
	"staff": {swing = 0.11, chain = 0.03, riposte = 1.0, chip = 0.0, freeze = 0.9, shake = 0.9, finish = 0.18, surge = 2.2},
	# reap: times every third cut of an opening ("REAP").
	"scythe": {swing = 0.15, chain = 0.03, riposte = 1.0, chip = 0.0, freeze = 1.3, shake = 1.25, finish = 0.24, reap = 1.5},
}
## How large each family is drawn in the hero's hand, times the size its model was made at (mj_figure.gd); an item's own
## `size` multiplies it. Only a picture: no reach or timing reads it.
const SIZE := {"longsword": 1.35, "twin": 1.2, "greatsword": 1.6, "polearm": 1.3, "staff": 1.25, "chain": 1.0, "scythe": 1.5}
## A weapon's `trait` (items.json): riposte times the counter; leech heals this much a cut; sunder times the posture a
## cut adds; chain times the family's `chain`.
const TRAITS := {riposte = 1.4, leech = 3.0, sunder = 1.5, chain = 2.0}
## Armour, RuneScape-style: Defence (the Guard level plus each worn piece's `def`) against the foe's accuracy
## (acc_base + acc_per_level a level, times the foe kind's share) decides how often a blow that lands glances, for
## glance_cut of its damage. Never above glance_cap, so parrying stays the way to take no damage. PvE only.
const ARMOUR := {glance_cut = 0.5, glance_cap = 0.6, acc_base = 10.0, acc_per_level = 6.0, kind = {elite = 1.15, guardian = 1.3, boss = 1.3}}
## Out of one's depth: each level the foe stands above the hero's combat level, past `free` levels, the foe's blows
## land `dmg` harder and the hero's parries add `posture` less to its bar, up to `max` levels. PvE only; the tutorial
## fight is left alone.
const GAP := {free = 2.0, max = 8.0, dmg = 0.25, posture = 0.08}
## The drop attack: landing within `reach` of a land foe, `min` units or more below where the jump or fall began, opens the
## fight with this share of its posture gone: `share` plus `per_unit` for each unit past `min`, at most `most`.
const DROP := {min = 2.5, reach = 2.4, share = 0.3, per_unit = 0.03, most = 0.65}
## A rolling barrel (game/land/play_loose.gd `_bowl`): at `speed` u/s or more it knocks a land foe back; for `reel` seconds
## the foe stands dazed, and a fight begun in that time opens with `share` of its posture gone. `again`: seconds before
## the same foe can be knocked again.
const BOWL := {speed = 4.5, reel = 4.0, share = 0.35, again = 8.0, push = 7.0}

## A fight with more than one foe (duel_group.gd, docs/GROUP_FIGHTS.md): [at the start of progress, at its end], eased by
## the party's mean level over READ.wild_levels. Duel.laws can override any of them by name. Seconds are game seconds.
const GROUP := {
	## no two beats land closer than this
	gap_min = [0.8, 0.6],
	## most beats winding up at once, the mark's blow counted
	pending_max = [2, 2],
	## after this many beats in a row the whole group rests...
	phrase_max = [4, 6],
	## ...for this long
	breath = [2.2, 1.6],
	## for each foe standing past two: the gap grows by this share of itself, the rest by this one. Three at once must be
	## read, not raced (owner, 23 Dec: "quite difficult when three are simultaneously attacking"); a law that sets
	## gap_min or breath itself is left as it says
	crowd_gap = [0.25, 0.15],
	crowd_breath = [0.35, 0.25],
	## the third foe and any after it hold back this long before their first beat, each in turn
	step_in = [4.0, 2.5],
	## a party that has beaten the hero gives more room next time, a step for each defeat in a row, `mercy_most` at most: the
	## gap and the rest grow by these shares a step. Beating it, or being beaten by another, wipes the count
	mercy_gap = 0.12,
	mercy_breath = 0.25,
	mercy_most = 3.0,
	## flank beats that may land while the mark stands open
	open_cover = [1, 2],
	## flank beats: times the foe's side_damage
	flank_dmg = [2.6, 2.6],
	## ...but never more than this share of the hero's full health in one blow (before GAP)
	flank_most = 0.18,
	flasks = 2,                  # flasks the hero may drink in one group fight (owner to judge; a big number = no limit)
	## every blow of a group, for each level the foe is above the hero past GAP.free: this much more on top of GAP.dmg
	gap_dmg = 0.2,
	## a flank's shot sent back perfectly hurts it this many times more than READ.deflect_mult alone
	flank_return = 1.6,
	## a parried flank waits this much longer before its next beat
	flank_stagger = [1.2, 0.8],
	## a parried flank beat: share of a parry's posture that goes to the mark
	flank_posture = [0.35, 0.35],
	## seconds a flank waits after a beat before it wants the next: [from, to] at each end
	rest = [[0.8, 1.6], [0.5, 1.1]],
	## ...and before its first, or after it was the mark
	open_after = [0.4, 0.2],
	## the mark, about to begin a combo, waits at most this long for a flank that is ready and would have no room
	yield_max = [1.0, 0.6],
	## how long each kind of flank beat winds up (divided by the foe's speed)
	wind_blade = [1.3, 1.0],
	wind_shot = [1.4, 1.1],
	wind_hex = [1.5, 1.15],
	## a heavy flank blow: slower and harder
	heavy_wind = 1.2,
	heavy_dmg = 1.3,
	## a tell already up waits at most this much longer for its place; more, and it goes down and comes up again
	push_max = 0.5,

	# ---- Roles (duel_roles.gd) ----
	## archer: covering fire lands this long after the mark's guard drops
	cover_in = [0.45, 0.3],
	## healer: the chant's length, the share of the ally's health it heals, the rest after one, and it chants only for an
	## ally below this share of its health
	mend_time = [2.6, 2.4],
	mend_heal = [0.5, 0.4],
	mend_rest = [1.5, 1.5],
	mend_from = 0.9,
	## ...and it steadies the ally: this share of its posture damage is left
	mend_calm = 0.2,
	## ...while the chant runs, the ally it is for takes this share of the posture damage: break the chant first
	mend_guard = 0.3,
	## ...a chant broken makes the whole group falter this long: nobody begins a blow
	mend_shock = [1.6, 1.2],
	## each chant that heals makes the healer's next one heal this share as much, so that no fight goes on for ever
	mend_fade = 0.75,
	## ...with nobody to mend, how often it throws a jab when asked, and the jab's weight
	jab_chance = [0.5, 0.65],
	jab_dmg = 0.6,
	## hexer: how long each seal lasts, how much longer a mired dodge takes, and the rest between seals
	bind_time = [5.0, 6.0],
	mire_time = [4.5, 7.0],
	mire_slow = [1.25, 1.5],
	veil_time = [3.5, 5.0],
	seal_rest = [6.0, 3.0],
	## set plays: the first may come this long into the fight, the rest between two, and the longest the mark waits for one
	play_first = [2.0, 1.0],
	play_rest = [4.0, 2.5],
	play_hold = [2.0, 1.4],
	## a hexer saves its seal this long for a play that is due
	play_save = 4.0,

	# ---- A sworn party (groups.json `parties.sworn`): for a hero of 25 and up, whom the land's own levels no longer trouble ----
	## its foes stand this many levels above the hero, `sworn_top` at most, and gain these shares of health and damage a level
	sworn_over = 2,
	sworn_top = 60,
	sworn_hp = 0.04,
	sworn_dmg = 0.03,
	## a side foe's blow may take this share of the hero's health (in place of `flank_most`)
	sworn_most = 0.22,
	## while its captain stands the plays come this much sooner; when the captain falls the rest falter this many seconds, know no
	## more plays of any kind and hit this much of their weight
	captain_rest = 0.6,
	## ...and when one is due the side foes hold their own blows back up to this long, so that all three come in on it
	captain_hush = 2.5,
	captain_shock = 2.5,
	captain_lost = 0.8,
}
## What a dungeon's gear does (items.json `effect`; docs/GEAR_EFFECTS.md), at rank I, II and III: rank I as found, one more
## for each fuse at the smith. Solo fights only. Pieces worn together add up.
## mending: share of full health healed a second, a piece; fire_ward, frost_ward: share taken off a blow of that element,
## a piece; double: a paper double takes a landed blow, ready as the fight begins, and this much of the next is made a
## second, a piece; bleed: share of each cut dealt again over `bleed_time`; burn: how much harder an ember blade burns;
## chill: seconds more of a frost blade's chill; quake: how much more posture a cut breaks.
## snare: how much longer a winded foe stays open; shock: how much harder a storm blade's perfect-parry bolt strikes;
## keen: how much more a cut does to a foe whose guard is broken; thorns: share of a blow that lands on the hero dealt
## back, a piece; steady: share less the shield pays for a blocked blow, a piece; mirror: share of a perfectly parried
## blow dealt back, a piece. What is dealt back is a side blow: never the last one.
const EFFECTS := {
	mending = [0.0008, 0.0011, 0.0014],
	fire_ward = [0.08, 0.12, 0.16],
	frost_ward = [0.08, 0.12, 0.16],
	double = [0.011, 0.014, 0.017],
	bleed = [0.10, 0.15, 0.20],
	burn = [0.25, 0.5, 0.75],
	chill = [1.0, 2.0, 3.0],
	quake = [0.35, 0.5, 0.65],
	snare = [0.10, 0.15, 0.20],
	shock = [0.25, 0.5, 0.75],
	keen = [0.15, 0.22, 0.30],
	thorns = [0.08, 0.12, 0.16],
	steady = [0.08, 0.12, 0.16],
	mirror = [0.15, 0.22, 0.30],
}
## The most the worn pieces can add up to.
const EFFECT_MOST := {mending = 0.004, double = 0.04, fire_ward = 0.5, frost_ward = 0.5, thorns = 0.5, steady = 0.5, mirror = 0.9}
const EFFECT_FEEL := {bleed_time = 4.0, bleed_step = 0.5, mend_say = 4.0}
## A weapon's procs (procs.gd; docs/GEAR_EFFECTS.md, "Procs"): many: the most one weapon works; most: the most all of them
## give together to one cut, to the parry window (seconds), to blows taken, to one opening's length (seconds) and to a
## cut's bleed (with the bleed effect's); mend_most, mend_rate: the health they can give back, as a pool that starts full
## and fills this much a second (less what mending already gives); low, hale: the shares that count as low and high health;
## pay_floor: a price in health stops here; shock: seconds a foe stays shocked; burn: a proc's fire against an ember
## blade's; say: seconds before one says its name again.
const PROC := {many = 3, most = {cut = 1.0, window = 0.05, harm = 0.25, hold = 0.8, bleed = 0.2}, mend_most = 0.05, mend_rate = 0.004,
	low = 0.35, hale = 0.8, pay_floor = 0.1, shock = 5.0, burn = 0.5, say = 2.5}
## What a fuse adds to a piece of armour's own defence, health and shield (its set's bonus stays as it is).
const FUSE_ARMOUR := 0.1
## Honedness (docs/GEAR_EFFECTS.md, "Rank and edge"): a weapon's edge has `most` steps, each `gain` more cut damage. The
## smith hones a step for garlic (`price` of the blade's own price, times the step), and from step `stone_from` on for a
## whetstone as well. A player who downs you takes `loss` steps off the blade in your hand and is left one whetstone.
## `stones`: the chance of a whetstone where a hall's gear is rolled for.
const HONE := {most = 5, gain = 0.04, price = 0.25, stone_from = 3, loss = 1, stones = {foe = 0.0, elite = 0.25, chest = 0.15, clear = 1.0, second = 0.0}}


## A worked weapon is felt in an execution (docs/GEAR_EFFECTS.md, "The worked blade's execution"). The owner's shares
## (B1.exec_share, EnemyDef.exec_share) are what a plain blade takes; a blade's work (its rank's and edge's gain, and
## `proc` for each rank of each proc on it) adds `per` of itself to the share, at most `most`, and no share passes `cap`.
## Never against a player. `--exec-might=0` switches it off for a measurement.
## `guardian`: the most of a guardian's health one execution takes (agreed with the boss acts: two must not end the fight).
const EXEC_MIGHT := {per = 0.35, most = 0.35, proc = 0.03, cap = 1.0, guardian = 0.45}

## What the gear screen says about a trait.
## What each family's own rule is, in a line, for the MOVES page and a duel's pause page (the words that float up in a
## fight are REACH, BIND, CRUSH and REAP).
const FAMILY_TIPS := {
	"longsword": "LONGSWORD: the counter after a perfect parry hits harder.",
	"twin": "TWIN BLADES: chains build fastest, and a combo's last cut hits 1.5x.",
	"greatsword": "GREATSWORD: CRUSH. Part of every cut goes through a guard.",
	"polearm": "POLEARM: REACH. The first cut of each opening hits 1.6x. CRUSH: a little goes through a guard.",
	"chain": "CHAIN AND SICKLE: BIND. A cut on a guarding foe does no damage but fills its posture.",
	"staff": "STAFF: weak cuts, but every cut and parry fills the surge 2.2x faster.",
	"scythe": "SCYTHE: REAP. Every third cut of an opening hits 1.5x.",
}
const TRAIT_WORDS := {riposte = "Harder counters", leech = "Cuts heal", sunder = "Breaks guards", chain = "Chains build fast"}

const B1 := {
	# ---- Feel: a cut lands on an open foe ----
	cut_freeze = 0.06,          # hit-stop on contact (was 0.045)
	cut_shake = 0.35,           # camera shake (unchanged)
	cut_recoil = 0.12,          # foe body pushed this far along the cut, in duel units
	cut_recoil_out = 0.04,      # ...taking this long
	cut_recoil_back = 0.12,     # ...and returning in this long
	cut_kick = 0.06,            # camera kick toward the swipe (h/v offset)
	cut_kick_time = 0.12,       # kick decay time

	# ---- Feel: chain ender ----
	ender_freeze = 0.11,        # was 0.09
	ender_fov = 48.0,           # was 50
	ender_shake = 0.9,          # unchanged
	ender_flash = Color(1, 1, 1),   # white flash on the foe
	ender_sparks = 22,          # second spark burst

	# ---- Feel: parry ----
	parry_slow = 0.5,           # plain parry: slow-motion scale (was 0.25)
	parry_slow_time = 0.15,     # ...for this long (was 0.22)
	parry_fov = 51.0,           # was 49
	parry_shake = 0.7,          # unchanged
	perfect_freeze = 0.06,      # perfect parry: freeze first...
	perfect_slow = 0.25,        # ...then slow motion at this scale
	perfect_slow_time = 0.30,   # ...for this long
	perfect_fov = 46.0,
	perfect_edge = Color(1.0, 0.82, 0.35),   # gold edge flash
	perfect_sparks = 26,

	# ---- Feel: posture broken (foe) ----
	break_freeze = 0.10,
	break_slow = 0.35,
	break_slow_time = 0.5,

	# ---- Feel: being hurt, blocking, posture broken (player) ----
	hurt_shake = 1.0,           # ordinary hit (unchanged)
	hurt_big_frac = 0.15,       # a hit this fraction of max HP or more is "heavy"
	hurt_big_shake = 1.3,       # was 1.0
	block_shake = 0.5,          # unchanged; the sound is layer L6 now
	pbreak_edge = Color(0.35, 0.55, 1.0),    # blue edge flash
	pbreak_pitch = 0.8,         # layer L4 plays at this pitch factor for the player

	# ---- Finisher camera (FINISHER and posture break/execution) ----
	fin_look = 0.55,             # the finishing shots look this far from the hero's clash point to the foe's
	fin_x = 6.0,                # side of the fight (at least; more when the fighters stand apart), duel units (sign picked away from other foes)
	fin_y = 2.0,
	fin_z_off = 0.3,            # added to the z midway between the fighters
	fin_fov = 50.0,
	fin_time = 0.4,             # move-in time
	fin_ground_clear = 0.5,     # the camera stays this far above the ground (open land)
	fin_freeze = 0.15,          # contact freeze when the killing blow lands
	fin_slow = 0.25,            # slow motion while the foe waits to be finished (unchanged)
	fin_slow_time = 3.2,        # (unchanged)
	push_time = 0.15,           # on the deciding swipe: push in...
	push_frac = 0.2,            # ...this much of the way to the fight (was 0.65: the camera ended inside the foe)
	push_fov = 46.0,
	push_min_dist = 2.6,        # never nearer the foe's clash point than this
	push_freeze = 0.15,
	push_slow = 0.3,
	push_slow_time = 0.8,
	ease_back = 0.5,            # then back to the normal camera

	# ---- Sound ----
	pitch_layers = true,        # false: layers ignore pitch (volume-only fallback)
	layer_gap_ms = 40,          # the same layer is skipped if started this recently
	sfx_pool = 12,              # players in the pool (was 8)

	# ---- Posture: foe gains (all multiplied by the weapon's break_mult) ----
	gain_parry = 0.5,           # x break_per_parry
	gain_perfect = 1.6,         # x break_per_parry
	gain_perfect_block = 12.0,
	gain_perfect_dodge = 10.0,
	gain_cut = 3.0,             # a cut while the foe is open
	gain_ender = 12.0,          # a chain ender
	gain_ranged = 15.0,         # ranged interrupt
	gain_frost = 25.0,          # Frost Bind
	gain_surge = 60.0,          # plus the surge's damage

	# ---- Posture: foe drain (game seconds) ----
	drain_delay = 2.5,          # starts this long after the posture last rose
	drain_rate = 5.0,           # per second, times (floor + weight x HP fraction)
	drain_hp_floor = 0.3,
	drain_hp_weight = 0.7,
	drain_enrage = 1.25,        # times this while enraged

	# ---- Posture: full bar and execution ----
	exec_window = 2.2,          # game seconds the foe stays open for the execution
	exec_miss_posture = 0.5,    # posture kept (fraction of full) if the window is missed
	exec_after_open = 1.0,      # game seconds open "broken" after an execution that does not kill
	exec_share = {"wild": 0.7, "lesser": 1.0, "elite": 0.6, "guardian": 0.4},   # of max HP

	# ---- Posture: the player's ----
	p_gain_hit = 0.3,           # x damage of a hit taken
	p_gain_whiff = 6.0,
	p_drain_delay = 1.0,        # game seconds without a gain before it drains
	p_drain_rate = 3.0,         # per second, not while blocking
	p_classic_rate = 2.0,       # the old shield refill, kept for classic PvP
	p_stun = 1.1,               # game seconds
	p_stun_warden = 0.5,        # with the Warden set
	p_reset = 0.5,              # posture after the stun, fraction of full

	# ---- Posture in player-vs-player (both sides at version 2 or more) ----
	pvp_parried_base = 34.0,    # percent; x 0.5 (parry) or x 1.6 (perfect) to the parried player
	pvp_broken_time = 2.5,      # real seconds the broken player can be executed (`pb`)
	pvp_grace = 0.5,            # extra real seconds the broken player still accepts an execution (message delay)
	pvp_exec_share = 0.3,       # of the broken player's own max HP
}

## Reading the foe and answering it (7 Dec: ink tell, the red panel, riposte, gestures). The parry window is
## generous early and tightens with progress, and bosses are stricter (owner, 7 Dec): the player's own window
## (run.gd) times a multiplier from `easy` at the start to `hard` at the end of progress, times `kind`.
## Not in player-vs-player, where both sides keep the plain window.
const READ := {
	## window multiplier at the start of progress
	easy = 1.6,
	## ...and at the end of it
	hard = 1.0,
	kind = {"wild": 1.0, "lesser": 1.0, "elite": 0.93, "guardian": 0.85},
	## wild foes: progress runs over these levels
	wild_levels = [2, 22],
	## tower: progress added per loop (floors give the rest)
	loop_step = 0.1,
	## seconds added to the window on a touch screen (screens add input lag)
	touch_bonus = 0.04,
	## the window is at most this share of the attack's windup
	max_of_windup = 0.6,
	## the perfect window is at most this share of the window
	perfect_of_window = 0.45,
	## the "ting" when the window opens: the windup's glint, louder and higher
	ting_sound = "tell",
	ting_db = -3.0,
	ting_pitch = 1.3,
	## ms of vibration with it (phones)
	ting_buzz = 18,
	## the ghost of the perfect swipe after a parry attempt: real seconds shown, and how strong (0 to 1)
	grade_time = 1.2,
	grade_alpha = 0.8,
	## real seconds of the red silhouette panel on a perfect parry
	panel_time = 0.3,
	## the duel freezes this long under it (not in player-vs-player)
	panel_freeze = 0.26,
	panel_red = Color(0.74, 0.05, 0.04),
	panel_ink = Color(0.02, 0.015, 0.015),
	## reduce flashing: the freeze drains the colour instead (no red, no bars)
	calm_saturation = 0.15,
	calm_brightness = 0.85,
	## a riposte is a cut at this many times the damage, counted as a chain ender
	riposte_mult = 2.0,
	## a perfectly deflected shot goes back at this many times its damage (a plain deflect: half, a bolt 1.5)
	deflect_mult = 2.5,
	## Blade lock: an elite's or a guardian's heavy blow, parried, binds the blades. The balance starts here (higher
	## after a perfect parry), each drag the player makes pushes it up, the foe pushes it down per game second (times
	## its speed); at 1 the foe is overpowered, at 0 or when the time runs out on the foe's side the player is driven back.
	lock_kinds = ["elite", "guardian"],
	lock_start = 0.5,
	lock_perfect = 0.65,
	lock_push = 0.09,
	lock_drain = 0.45,
	lock_time = 3.0,
	lock_posture = 40.0,
	lock_open = 1.6,
	lock_lose = 0.6,
	## The clash (owner, 17 Dec: "like a lightsaber clash"): a guardian pushes up to lock_rage harder as its health
	## runs out; land foes from lock_wild_level bind blades too; a win from below lock_close (or in the last
	## lock_close_time seconds) is a close one and plays in slow motion. Any press mashes: a tap, a click, SPACE or pad A.
	lock_rage = 0.6,
	lock_wild_level = 12,
	lock_close = 0.2,
	lock_close_time = 0.6,
	## A slam (attack flag "s"): the warning circle's radius at the player's feet, the landing's, and how long the foe
	## stays open after the player dodges it (it has to get up).
	slam_radius = 1.8,
	slam_impact = 2.2,
	slam_open = 1.2,
	## gestures: a still press held this long blocks
	hold_time = 0.2,
	## ...a press that moves less than this (screen units) and lifts sooner is a tap: a dodge
	tap_move = 28.0,
}

## Sound layers: lists of [sound, volume dB, pitch, delay s, pitch jitter].
## A delay runs on a timer that ignores time scale.
const LAYERS := {
	"L1": [["hit", 0.0, 1.0, 0.0, 0.15], ["whoosh", -10.0, 1.25, 0.0, 0.0]],
	"L2": [["hit", 1.0, 0.85, 0.0, 0.0], ["clang", -6.0, 0.75, 0.0, 0.0], ["break", -14.0, 1.3, 0.0, 0.0]],
	"L3": [["clang", 0.0, 1.0, 0.0, 0.0], ["clang", -5.0, 1.45, 0.03, 0.0], ["break", -12.0, 1.2, 0.0, 0.0]],
	"L4": [["break", 0.0, 0.8, 0.0, 0.0], ["clang", -4.0, 0.6, 0.0, 0.0]],
	"L5": [["hurt", 0.0, 1.0, 0.0, 0.08], ["hit", -4.0, 0.7, 0.0, 0.0]],
	"L6": [["block", 0.0, 1.0, 0.0, 0.08], ["clang", -14.0, 0.6, 0.0, 0.0]],
	"L7": [["finish", 2.0, 1.0, 0.0, 0.0], ["hit", 2.0, 0.7, 0.0, 0.0], ["break", -6.0, 0.9, 0.06, 0.0]],
}
