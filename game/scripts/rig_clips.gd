extends RefCounted
## Clip names and section times for RigVisual (docs/RIG_PLAN.md section 3, corrected by R1's
## measurements of the sword tip in anims.glb). Times are clip seconds. Names live only here.

const SLICE := &"1H_Melee_Attack_Slice_Horizontal"
const CHOP := &"1H_Melee_Attack_Chop"
const STAB := &"1H_Melee_Attack_Stab"

## Per AttackDef.Dir (LEFT, RIGHT, OVER, THRUST): windup W, strike S, recovery R, each [from, to] in
## play order (a reversed clip runs from the larger time to the smaller). S ends at contact: the tip
## crosses the centre line in front (slice 0.255), drops level in front (chop 0.60) or is fully out (stab 0.44).
const ATTACK := {
	0: {"clip": SLICE, "w": [1.0667, 0.40], "s": [0.40, 0.255], "r": [0.255, 0.0]},
	1: {"clip": SLICE, "w": [0.0, 0.20], "s": [0.20, 0.255], "r": [0.255, 1.0667]},
	2: {"clip": CHOP, "w": [0.0, 0.533], "s": [0.533, 0.60], "r": [0.60, 1.0667]},
	3: {"clip": STAB, "w": [0.0, 0.333], "s": [0.333, 0.44], "r": [0.44, 1.6]},
}
## slash(dir): -1 L, 1 R, 2 U, 3 D -> the AttackDef.Dir whose S it plays.
const SLASH := {-1: 0, 1: 1, 2: 3, 3: 2}
const WINDUP_SHARE := 0.6
## A weapon family's own swings (items.json `families`), the same shape as ATTACK, for the player's cuts (RigVisual
## `moveset`). Clips from KayKit's Skeletons pack appended to models/anims_slim.glb by tools/add_kaykit_clips.py, timed
## from the blade tip's path (contact: the tip in front, crossing the centre or fully out). A figure whose library lacks
## them (the KayKit and earlier figures) plays ATTACK.
const DUAL_CHOP := &"Dualwield_Melee_Attack_Chop"
const DUAL_SLICE := &"Dualwield_Melee_Attack_Slice"
const DUAL_STAB := &"Dualwield_Melee_Attack_Stab"
const GREAT_CHOP := &"2H_Melee_Attack_Chop"
const GREAT_SLICE := &"2H_Melee_Attack_Slice"
const GREAT_STAB := &"2H_Melee_Attack_Stab"
const MOVESETS := {
	"twin": {
		0: {"clip": DUAL_CHOP, "w": [0.0, 0.40], "s": [0.40, 0.48], "r": [0.48, 1.267]},
		1: {"clip": DUAL_SLICE, "w": [0.0, 0.533], "s": [0.533, 0.633], "r": [0.633, 1.167]},
		2: {"clip": DUAL_CHOP, "w": [0.0, 0.40], "s": [0.40, 0.48], "r": [0.48, 1.267]},
		3: {"clip": DUAL_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6]},
	},
	"greatsword": {
		0: {"clip": GREAT_SLICE, "w": [1.1, 0.47], "s": [0.47, 0.40], "r": [0.40, 0.0]},
		1: {"clip": GREAT_SLICE, "w": [0.0, 0.367], "s": [0.367, 0.42], "r": [0.42, 1.1]},
		2: {"clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.767, 0.833], "r": [0.833, 1.633]},
		3: {"clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6]},
	},
	# A polearm thrusts where a sword would cut across: the two-handed stab on both side cuts, the chop from above.
	"polearm": {
		0: {"clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6]},
		1: {"clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6]},
		2: {"clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.767, 0.833], "r": [0.833, 1.633]},
		3: {"clip": GREAT_SLICE, "w": [0.0, 0.367], "s": [0.367, 0.42], "r": [0.42, 1.1]},
	},
	# The chain and sickle is thrown out on its chain for the two side cuts (Throw: wound back at 0.40, the hand out in
	# front at 0.70); the cuts from above and below stay the one-handed ones (ATTACK).
	"chain": {
		0: {"clip": &"Throw", "w": [0.0, 0.40], "s": [0.40, 0.70], "r": [0.70, 1.3667]},
		1: {"clip": &"Throw", "w": [0.0, 0.40], "s": [0.40, 0.70], "r": [0.70, 1.3667]},
	},
	# A staff is swung in both hands.
	"staff": {
		0: {"clip": GREAT_SLICE, "w": [1.1, 0.47], "s": [0.47, 0.40], "r": [0.40, 0.0]},
		1: {"clip": GREAT_SLICE, "w": [0.0, 0.367], "s": [0.367, 0.42], "r": [0.42, 1.1]},
		2: {"clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.767, 0.833], "r": [0.833, 1.633]},
		3: {"clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6]},
	},
}
## The killing blow by family (RigVisual "finisher"): the clip, the contact second it reaches in `duration`, and the
## speed of the rest. The longsword's falls back to the chop where the diagonal is missing.
const FINISHERS := {
	"longsword": {"clip": &"1H_Melee_Attack_Slice_Diagonal", "from": 0.30, "key": 0.40, "rest": 0.8},
	"twin": {"clip": &"2H_Melee_Attack_Spinning", "from": 0.0, "key": 0.60, "rest": 1.0},
	"greatsword": {"clip": &"2H_Melee_Attack_Spin", "from": 0.55, "key": 0.72, "rest": 1.1},
	"polearm": {"clip": &"2H_Melee_Attack_Spin", "from": 0.55, "key": 0.72, "rest": 1.1},
	"staff": {"clip": &"2H_Melee_Attack_Spinning", "from": 0.0, "key": 0.60, "rest": 1.0},
	"chain": {"clip": &"2H_Melee_Attack_Spinning", "from": 0.0, "key": 0.60, "rest": 1.0},
}
## The clips above, for mj_figure.gd to keep from anims_slim.glb (it keeps only the clips the KayKit library has).
const EXTRA := ["Dualwield_Melee_Attack_Chop", "Dualwield_Melee_Attack_Slice", "Dualwield_Melee_Attack_Stab",
	"2H_Melee_Attack_Chop", "2H_Melee_Attack_Slice", "2H_Melee_Attack_Stab", "2H_Melee_Attack_Spin",
	"2H_Melee_Attack_Spinning", "1H_Melee_Attack_Slice_Diagonal"]

const IDLE := &"Idle"
const WALK := &"Walking_A"
const RUN := &"Running_A"
const BLOCKING := &"Blocking"
const BLOCK_HIT := &"Block_Hit"
const HIT := &"Hit_A"
const HIT_HEAVY := &"Hit_B"
const PICKUP := &"PickUp"
const DEATH := &"Death_A"
const DODGE_L := &"Dodge_Left"
const DODGE_R := &"Dodge_Right"
const TAUNT := &"Taunt"
const CHEER := &"Cheer"
## The forward and back dodges (the overworld dash, a back-step): KayKit's rolls with their ground travel taken out.
const DODGE_F := &"Dodge_Forward"
const DODGE_B := &"Dodge_Backward"
## Jump: the take-off from the bottom of the crouch (JUMP_FROM, the feet leave at 0.3) to the tuck (JUMP_TO), then the
## air loop until "land"; the landing plays the crouch from LAND_FROM to LAND_TO and goes back to the legs' own clip.
const JUMP_START := &"Jump_Start"
const JUMP_AIR := &"Jump_Idle"
const JUMP_LAND := &"Jump_Land"
const JUMP_FROM := 0.27
const JUMP_TO := 0.45
const LAND_FROM := 0.05
const LAND_TO := 0.4
## Jamsheed's leap-and-slam (1H_Melee_Attack_Jump_Chop, 1.33 s, ground travel taken out): crouch to 0.1, feet leave
## at 0.2, top of the arc 0.45, the blade comes down and the feet land at LEAP_IMPACT, back to stand by 1.3.
const LEAP := &"1H_Melee_Attack_Jump_Chop"
const LEAP_IMPACT := 0.733
## Bow: AIM draws (string at the cheek at AIM_DRAWN) and holds; SHOOT looses at SHOOT_KEY. THROW (throwing knives)
## winds back from THROW_FROM and the hand is out in front at THROW_KEY.
const AIM := &"2H_Ranged_Aiming"
const AIM_DRAWN := 0.267
const SHOOT := &"2H_Ranged_Shoot"
const SHOOT_KEY := 0.30
const THROW := &"Throw"
const THROW_FROM := 0.40
const THROW_KEY := 0.70
## Spells: CAST throws the right hand out (the bolt leaves at CAST_KEY); RAISE lifts it overhead (a ward, a rune held
## up: RAISE_KEY) and lowers it from RAISE_DOWN.
const CAST := &"Spellcast_Shoot"
const CAST_KEY := 0.233
const RAISE := &"Spellcast_Raise"
const RAISE_KEY := 0.567
const RAISE_DOWN := 1.467
const LOOPS := [IDLE, WALK, RUN, BLOCKING, JUMP_AIR]

## Key clip times (pose the action is read by) for the one-shot actions.
const KEY := {
	&"stagger": 0.267, &"broken": 0.50, &"hit": 0.133, &"guard": 0.133, &"death": 0.533,
	&"taunt": 0.533, &"victory": 0.333,
}
## Seconds at which PlaceholderVisual reaches the same pose (its tween length, which ignores `duration`
## for these actions). RigVisual lands its key pose then.
const AT := {
	&"taunt": 0.5, &"stagger": 0.2, &"broken": 0.3, &"guard": 0.08, &"parry": 0.06, &"block": 0.1,
	&"dodge": 0.12, &"death": 0.9, &"victory": 0.5,
}
const DODGE_TIME := 0.46
const PARRY_HOLD := 0.08
const FEINT_NUDGE := 0.05
const STRIKE_TIME := 0.05  # strike plays S in this, so contact lands 0.05 s after the call
const BLEND := 0.12
const BLEND_FAST := 0.03

## Ground speed (own units per second) at which each locomotion clip's planted foot stands still: measured by
## RigCheck.gait() on the knight (the foot that is lowest moves back this fast in the character's frame). RigVisual plays a clip
## at ground speed / this. RUN_AT is where walking hands over to the run clip. WALK_REF is the game's walk speed
## (overworld_hero.gd WALK_SPEED), for a caller that cannot move the node.
const WALK_NATURAL := 0.64
const RUN_NATURAL := 3.2
const RUN_AT := 1.5
## The run clip follows the ground exactly up to this speed (the game's sprint, overworld_hero.gd SPRINT_SPEED, on a
## figure of scale 1); above it rig_gait.gd holds the step rate back and leans the figure instead. The rig check's gait
## rows measure the feet up to here: lower it and they must change with it.
const RUN_TOP := 12.5
const WALK_REF := 5.5
