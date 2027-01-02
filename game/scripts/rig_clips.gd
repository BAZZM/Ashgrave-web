extends RefCounted
## Clip names and section times for RigVisual (docs/RIG_PLAN.md section 3, corrected by R1's
## measurements of the sword tip in anims.glb). Times are clip seconds. Names live only here.

const SLICE := &"1H_Melee_Attack_Slice_Horizontal"
const CHOP := &"1H_Melee_Attack_Chop"
const STAB := &"1H_Melee_Attack_Stab"

## Per AttackDef.Dir (LEFT, RIGHT, OVER, THRUST): windup W, strike S, recovery R, each [from, to] in
## play order (a reversed clip runs from the larger time to the smaller). S ends at contact: the tip
## crosses the centre line in front (slice 0.30 and 0.287), drops level in front (chop 0.625) or is fully out (stab 0.44):
## measured on the blade the figures carry now (docs/p09/combat.md); the old sword of the KayKit body crossed at 0.255.
const ATTACK := {
	0: {"hits": [0, 1.1], "clip": SLICE, "w": [1.0667, 0.40], "s": [0.40, 0.30], "r": [0.30, 0.0], "body": {"turn": [62, 0, 8]}},
	1: {"hits": [0.2, 1.15], "clip": SLICE, "w": [0.0, 0.20], "s": [0.20, 0.287], "r": [0.287, 1.0667]},
	2: {"hits": [0.6, 0.8], "clip": CHOP, "w": [0.0, 0.41], "s": [0.41, 0.625], "r": [0.625, 1.0667]},
	3: {"hits": [0, 1.3], "clip": STAB, "w": [0.0, 0.333], "s": [0.333, 0.44], "r": [0.44, 1.6], "whirl": [70, 70], "roll": [115, 115], "after": 0.4},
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
##
## Motion on top of the clip (SWAY; RigVisual `_sway_to`), for the player's cuts only: `turn` the whole figure (degrees,
## + to its left), `lean` it forward, `hop` (metres), `whirl` the weapon end over end in the hand and `roll` it about its
## own length. Each is [at contact, following through] and, where it does not go back to 0, the end (a full turn: 360).
## `after`: the seconds from contact to the end. `again`: more strokes in the same cut, [from, to, seconds] each. `rest`:
## the speed of the recovery. Contact is where it always was, the end of `s`: nothing here moves a fight's clock.
## `hits`: where the point of the blade that lands is at contact, [to the right, ahead] of the figure in its own metres:
## RigVisual `step_to_cut` turns and steps the drawn figure until it is on the foe (tools/contact_probe.py prints it).
## AIM_MOST: the most it turns, degrees. SETTLE: how long a family stays in its blow, and takes to come back, seconds.
const AIM_MOST := 60.0
const SETTLE := {"": [0.035, 0.23], "greatsword": [0.09, 0.4], "scythe": [0.08, 0.36], "polearm": [0.06, 0.3]}
const SWAY := ["turn", "lean", "hop", "whirl", "roll"]
## `back`: a windup of its own for War and the raids (clip, `w`, and the turn and lean it stands in), where the cut's `w` says too little.
## The most degrees a windup turns the body back and leans it away (RigVisual `_wound`: War, the raids).
const WOUND := {"turn": 28.0, "lean": 8.0}
## The body behind a blow (RigVisual `_body`), on the drawn figures: `dip` the hips down, `shift` them to its right, `drive`
## ahead (the figure's own metres, the feet stay); `bend` the trunk forward, `twist` it to its left, `tip` it to its
## right, `arm` the sword arm up and `cross` it over to its left (degrees), `wide` both feet out, the left
## ahead and the right back (below 0: the right ahead). By AttackDef.Dir: [wound up, at contact, following through]. A row's own
## `body` takes the place of these. The weight is
## on the side the blow comes from, and a blow from above stands tall and leans back: the tell, there in TELL_SHARE of the windup.
const BODY_IN := ["dip", "shift", "drive", "bend", "twist", "tip", "arm", "cross", "wide"]
const TELL_SHARE := 0.28
## The hero's own cut gathers first: this share of its time, and this much of a windup's body (RigVisual `_gathered`). It lands when it always did.
const GATHER := 0.42
const GATHER_K := 0.8
const BODY := {
	0: {"dip": [0.10, 0.02, 0.07], "shift": [0.16, 0.0, -0.12], "bend": [2, -3, 8], "twist": [26, 0, 22], "tip": [16, 0, -8]},
	1: {"dip": [0.10, 0.02, 0.07], "shift": [-0.16, 0.0, 0.12], "bend": [4, -3, 8], "twist": [30, 0, -22], "tip": [-14, 0, 8], "cross": [75, 0, 0]},
	2: {"dip": [-0.03, 0.10, 0.18], "drive": [-0.12, 0.06, 0.1], "bend": [-20, 8, 20], "arm": [26, 0, 0], "wide": [-0.12, -0.06, 0.0]},
	3: {"dip": [0.20, 0.08, 0.06], "drive": [-0.22, 0.12, 0.14], "bend": [12, 4, 6], "twist": [-20, 0, 6], "wide": [0.08, 0.04, 0.0]},
}
## A blow taken, [at its worst, after]: 1 from the right (0, from the left, is its mirror), 2 from above, 3 a thrust.
const FLINCH := {
	1: {"shift": [-0.12, -0.08], "dip": [0.05, 0.08], "twist": [16, 10], "tip": [-20, -12]},
	2: {"dip": [0.16, 0.12], "bend": [24, 16]},
	3: {"drive": [-0.18, -0.12], "dip": [0.05, 0.07], "bend": [-16, 8]},
}
const THROWN := {"drive": [-0.24, -0.16], "dip": [0.02, 0.12], "bend": [-26, -12], "twist": [34, 20], "tip": [-14, -8], "arm": [95, 75], "wide": [0.1, 0.1]}  # a blow from the right, parried: the sword arm flies up
const PARRIED := {"dip": [0.03, 0.03], "drive": [0.08, 0.04], "twist": [-14, -6], "shift": [0.06, 0.03], "arm": [45, 20]}  # parrying to the left, the blade brought up across the foe's
const TUCK := Vector3(0.2, -0.05, 0.26)  # where the other hand waits, from the chest bone: to its left, up, ahead
const BRACE := {"dip": [0.08, 0.05], "drive": [-0.12, -0.06], "bend": [8, 4]}
## How each sort of fighter stands between blows: seconds a breath, and for a channel [always, more and less with it].
const CALM := {
	"fighter": {"t": 2.0, "dip": [0.02, 0.012], "bend": [2, 1.6], "shift": [0, 0.03]},
	"light": {"t": 1.1, "dip": [0.06, 0.022], "bend": [7, 1.5], "shift": [0, 0.05], "twist": [0, 4]},
	"heavy": {"t": 3.4, "dip": [0.05, 0.025], "bend": [3, 3.5], "shift": [0, 0.07], "tip": [0, 1.5]},
	"robed": {"t": 4.2, "dip": [-0.01, 0.01], "bend": [-3, 1.5], "shift": [0, 0.02], "twist": [0, 7]},
	"beast": {"t": 1.5, "dip": [0.08, 0.03], "bend": [7, 4], "shift": [0, 0.06], "twist": [0, 6]},
}
const CALM_OF := {"rogue": "light", "barbarian": "heavy", "mage": "robed", "twin": "light", "chain": "light", "greatsword": "heavy", "scythe": "heavy", "staff": "robed",
	"dancing_bear": "beast", "barguest": "beast", "rombald": "beast", "boggart": "beast", "thrall": "beast", "gytrash": "beast", "cragrat": "beast"}
const HEFT := {"heavy": 1.7, "beast": 0.9, "light": 0.8, "robed": 0.9, "greatsword": 1.35, "scythe": 1.25, "polearm": 1.1, "twin": 0.8, "chain": 0.85}
const SPINNING := &"2H_Melee_Attack_Spinning"  # arms out, one turn of the root; a wide blade
const DIAGONAL := &"1H_Melee_Attack_Slice_Diagonal"
const MOVESETS := {
	# The sword fences: short cuts off the front foot, a lunge for the thrust.
	"longsword": {
		0: {"hits": [-0.5, 1.8], "clip": GREAT_SLICE, "w": [1.1, 0.47], "s": [0.56, 0.40], "r": [0.40, 0.0], "turn": [-6, 30], "lean": [6, 6], "rest": 1.5},
		1: {"hits": [0.48, 2.3], "clip": SLICE, "w": [0.0, 0.18], "s": [0.17, 0.288], "r": [0.288, 1.0667], "turn": [-10, -24], "lean": [6, 4]},
		2: {"hits": [0.39, 1.83], "clip": DIAGONAL, "w": [0.0, 0.318], "s": [0.30, 0.40], "r": [0.40, 1.0], "turn": [6, -14], "lean": [10, 6]},
		3: {"hits": [-0.2, 2.6], "clip": STAB, "w": [0.0, 0.333], "s": [0.30, 0.44], "r": [0.50, 1.6], "whirl": [80, 80], "roll": [79, 79], "lean": [14, 12], "rest": 2.0},
	},
	# Two blades, never still: a turn of the body between one hand and the other.
	"twin": {
		0: {"hits": [-0.4, 1.9], "clip": DUAL_CHOP, "w": [0.0, 0.40], "s": [0.40, 0.48], "r": [0.48, 1.267], "turn": [16, -40], "lean": [8, 10], "rest": 2.4,
			"back": {"clip": SPINNING, "w": [0.667, 0.53], "turn": 0.0, "lean": 8.0}},
		1: {"hits": [0.88, 2], "clip": DUAL_SLICE, "w": [0.0, 0.533], "s": [0.533, 0.633], "r": [0.633, 1.167], "turn": [-16, 34], "lean": [6, 12], "rest": 2.0},
		2: {"hits": [0.12, 1.77], "clip": DUAL_CHOP, "w": [0.0, 0.40], "s": [0.42, 0.48], "r": [0.48, 1.267], "turn": [0, 170, 360], "hop": [0.12, 0.2], "after": 0.26, "rest": 2.6,
			"back": {"clip": SPINNING, "w": [0.0, 0.16], "turn": -62.0, "lean": 14.0}},
		3: {"hits": [0.46, 1.75], "clip": DUAL_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6], "again": [[0.433, 0.34, 0.05], [0.34, 0.44, 0.05]], "lean": [12, 16], "rest": 2.2},
	},
	# The heavy sword: the blade hangs back, then drags the body round after it.
	"greatsword": {
		0: {"hits": [-0.5, 2.27], "clip": GREAT_SLICE, "w": [1.1, 0.47], "s": [0.60, 0.40], "r": [0.40, 0.0], "turn": [-10, 48], "lean": [10, 14], "after": 0.5, "rest": 0.9},
		1: {"hits": [-0.82, 2.27], "clip": GREAT_SLICE, "w": [0.0, 0.367], "s": [0.32, 0.42], "r": [0.42, 1.1], "turn": [12, -40], "lean": [10, 14], "after": 0.5, "rest": 0.9},
		2: {"hits": [0.4, 2.5], "clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.62, 0.833], "again": [[0.833, 0.845, 0.2]], "r": [1.25, 1.633], "lean": [6, 8], "after": 0.5, "rest": 1.1},
		3: {"hits": [-0.33, 2.3], "clip": GREAT_SLICE, "w": [0.0, 0.367], "s": [0.32, 0.42], "r": [0.42, 1.1], "turn": [0, -150, -360], "lean": [6, 10], "after": 0.5, "rest": 0.9},
	},
	# A spear thrusts where a sword would cut across: a planted stance, the point sent out and drawn back, twice from the left.
	"polearm": {
		0: {"hits": [-0.33, 2.6], "clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.445], "r": [0.445, 1.6], "again": [[0.445, 0.36, 0.09], [0.36, 0.47, 0.07]], "turn": [16, 16], "lean": [8, 12], "rest": 2.2},
		1: {"hits": [0.32, 2.7], "clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.445], "r": [0.60, 1.6], "turn": [2, 0], "lean": [16, 18], "rest": 2.2},
		2: {"hits": [0.03, 2.3], "clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.68, 0.82], "again": [[0.82, 0.835, 0.14]], "r": [1.27, 1.633], "lean": [8, 10], "rest": 1.8},
		3: {"hits": [0.44, 2.6], "clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.445], "r": [0.445, 1.6], "whirl": [0, 160, 360], "lean": [8, 0], "after": 0.36, "rest": 2.2},
	},
	# The scythe reaps: arms out, the whole body behind a wide low sweep, and a full turn into the cut from above.
	"scythe": {
		0: {"hits": [0.35, 2.34], "clip": SPINNING, "w": [0.40, 0.18], "s": [0.20, 0.03], "r": [0.03, 0.0], "turn": [10, 80], "roll": [-90, -90], "lean": [8, 14], "after": 0.42, "rest": 0.12},
		1: {"hits": [-0.8, 1.97], "clip": SPINNING, "w": [0.30, 0.48], "s": [0.48, 0.644], "r": [0.644, 0.667], "turn": [-15, -95], "roll": [90, 90], "lean": [8, 14], "after": 0.42, "rest": 0.12},
		2: {"hits": [-0.77, 2], "clip": SPINNING, "w": [0.0, 0.18], "s": [0.05, 0.644], "r": [0.644, 0.667], "turn": [-15, -50], "roll": [60, 40], "hop": [0.18, 0.0], "lean": [12, 14], "after": 0.36, "rest": 0.12},
		3: {"hits": [-0.6, 2.68], "clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.66, 0.815], "again": [[0.815, 0.83, 0.18]], "r": [1.27, 1.633], "lean": [6, 8], "after": 0.4},
	},
	# The chain and sickle is thrown out on its chain for the two side cuts (Throw: wound back at 0.25, the
	# hand out in front at 0.39; after that the clip goes down to the floor, so it is left there) and swung round over the head for the others.
	"chain": {
		0: {"hits": [0.55, 1.9], "clip": &"Throw", "w": [0.0, 0.25], "s": [0.25, 0.39], "again": [[0.39, 0.40, 0.14]], "r": [1.15, 1.3667], "turn": [8, -20], "whirl": [0, -180, -360], "after": 0.36},
		1: {"hits": [1, 1.66], "clip": &"Throw", "w": [0.0, 0.25], "s": [0.25, 0.39], "again": [[0.39, 0.40, 0.14]], "r": [1.15, 1.3667], "turn": [-8, 20], "whirl": [0, 180, 360], "after": 0.36},
		2: {"hits": [0.8, 1.7], "clip": CHOP, "w": [0.0, 0.533], "s": [0.50, 0.60], "r": [0.60, 1.0667], "whirl": [180, 360, 360], "lean": [12, 8], "after": 0.36},
		3: {"hits": [0.4, 1.4], "clip": DIAGONAL, "w": [0.0, 0.318], "s": [0.30, 0.40], "r": [0.40, 1.0], "turn": [0, -150, -360], "whirl": [180, 360, 360], "after": 0.32},
	},
	# A staff is swung in both hands and whirls end over end after every blow.
	"staff": {
		0: {"hits": [-0.86, 1.74], "clip": GREAT_SLICE, "w": [1.1, 0.47], "s": [0.47, 0.40], "r": [0.40, 0.0], "whirl": [0, -200, -360], "turn": [0, 24], "after": 0.34},
		1: {"hits": [-0.26, 2], "clip": GREAT_SLICE, "w": [0.0, 0.367], "s": [0.367, 0.42], "r": [0.42, 1.1], "whirl": [0, 200, 360], "turn": [0, -24], "after": 0.34},
		2: {"hits": [0.25, 2], "clip": GREAT_CHOP, "w": [0.0, 0.767], "s": [0.72, 0.82], "r": [1.27, 1.633], "whirl": [360, 560, 720], "hop": [0.1, 0.0], "after": 0.36},
		3: {"hits": [0.41, 2.4], "clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.433], "r": [0.433, 1.6], "whirl": [0, 180, 360], "lean": [10, 0], "after": 0.36, "rest": 2.0},
	},
}
## How a family stands ready in a fight: a stretch of a clip played to and fro in `t` seconds each way, or, without
## `a`, the whole clip as a loop. `turn`: how far side on (degrees, + to its left); "foe" is a duel's enemy between blows. The camera is behind the
## hero, who stands at the left: the hero's blade is held up, between it and the foe or over the far shoulder, over neither the foe nor the buttons below. `body`: how the body is set under it, as BODY.
const STANCES := {
	"longsword": {"clip": &"Idle", "turn": -10.0, "body": {"arm": 60, "cross": 34, "twist": -28, "wide": 0.1, "bend": 2}},
	"foe": {"clip": &"Idle_Combat", "turn": -14.0},
	"foe_heavy": {"clip": &"2H_Melee_Idle", "turn": -14.0},
	"twin": {"clip": DUAL_SLICE, "a": 0.40, "b": 0.48, "t": 0.7, "turn": -16.0, "body": {"dip": 0.03, "wide": 0.08}},
	"greatsword": {"clip": GREAT_CHOP, "a": 0.20, "b": 0.27, "t": 1.3, "turn": -20.0, "body": {"wide": 0.1}},
	"polearm": {"clip": &"Idle", "turn": -20.0, "body": {"arm": 38, "cross": 8, "wide": 0.1, "bend": 2}},
	"scythe": {"clip": &"Idle", "turn": 4.0, "body": {"arm": 38, "wide": 0.1}},
	"staff": {"clip": &"Idle", "turn": -16.0, "body": {"arm": 30, "cross": 4, "wide": 0.08}},
	"chain": {"clip": CHOP, "a": 0.34, "b": 0.41, "t": 0.8, "turn": -14.0, "body": {"dip": 0.04, "cross": 10, "wide": 0.1}},
}
## The families held in both hands parry with both: GREAT_SLICE, [from, to] to the right and to the left.
const TWO_HANDED := ["greatsword", "polearm", "scythe", "staff"]
const PARRY_2H := {1: [0.37, 0.44], -1: [0.44, 0.385]}
## A duel's foe with a weapon for both hands (model -> where the left hand goes, as the family of that name: behind the right
## on a hilt or a maul, ahead of it on a pole) winds up and strikes with HEAVY in place of ATTACK. The four ways still read
## as they did: from its left, its right, over the head, and straight out. Only the picture: a blow counts when it did.
const HAFTS := {"gravemaul": "greatsword", "forge_sledge": "greatsword", "kanabo": "greatsword", "nodachi": "greatsword", "boulder_club": "greatsword", "shears_giant": "greatsword",
	"pole_axe": "polearm", "naginata": "polearm", "king_spade": "polearm", "bell_staff": "polearm", "lantern_crook": "polearm", "glassblower_pipe": "polearm", "dashi_ladle": "polearm", "charm_staff": "polearm"}
const SHIELDED := ["keeper", "elite2", "dashi", "gaz", "npc_gaz_npc"]  # rig kinds whose other arm has a shield on it: they keep ATTACK
const HEAVY := {
	0: {"hits": [0.1, 2.1], "clip": GREAT_SLICE, "w": [1.1, 0.62], "s": [0.62, 0.40], "r": [0.40, 0.0], "turn": [-6, 34], "lean": [8, 12], "after": 0.5, "rest": 0.8,
		"body": {"dip": [0.1, 0.1, 0.16], "bend": [2, 9, 13]}},
	1: {"hits": [-1.1, 2.1], "clip": GREAT_SLICE, "w": [0.0, 0.30], "s": [0.30, 0.42], "r": [0.42, 1.1], "turn": [8, -30], "lean": [8, 12], "after": 0.5, "rest": 0.8,
		"body": {"dip": [0.1, 0.1, 0.16], "bend": [4, 9, 13], "twist": [-28, 0, -22], "cross": [0, 0, 0]}},
	2: {"hits": [0.46, 2.1], "clip": GREAT_CHOP, "w": [0.0, 0.68], "s": [0.70, 0.833], "again": [[0.833, 0.845, 0.22]], "r": [1.25, 1.633], "lean": [6, 8], "after": 0.5, "rest": 0.9,
		"back": {"clip": CHOP, "w": [0.0, 0.41], "turn": 0.0, "lean": -8.0}, "body": {"arm": [0, 0, 0], "wide": [0.12, 0.1, 0.1]}},
	3: {"hits": [0.43, 2.1], "clip": GREAT_STAB, "w": [0.0, 0.333], "s": [0.333, 0.445], "again": [[0.445, 0.455, 0.14]], "r": [0.455, 1.6], "lean": [10, 12], "rest": 1.3},
}
## The killing blow by family (RigVisual "finisher"): the clip, the contact second it reaches in `duration`, the
## speed of the rest, and motion on top as above. The longsword's falls back to the chop where the diagonal is missing.
const FINISHERS := {
	"longsword": {"hits": [0.4, 1.84], "clip": DIAGONAL, "from": 0.30, "key": 0.40, "rest": 0.8, "turn": [0, -30], "lean": [14, 14], "after": 0.6},
	"twin": {"hits": [-0.3, 1.1], "clip": SPINNING, "from": 0.0, "key": 0.655, "rest": 0.15, "hop": [0.25, 0.1], "after": 0.4},
	"greatsword": {"hits": [0.45, 2.4], "clip": GREAT_CHOP, "from": 0.55, "key": 0.833, "rest": 0.5, "lean": [6, 12], "after": 0.8},
	"polearm": {"hits": [0.4, 2.6], "clip": GREAT_STAB, "from": 0.29, "key": 0.445, "rest": 0.7, "lean": [18, 20], "after": 0.8},
	"scythe": {"hits": [-0.3, 2], "clip": &"2H_Melee_Attack_Spin", "from": 0.55, "key": 0.72, "rest": 1.1, "roll": [90, 90], "after": 0.8},
	"staff": {"hits": [-0.5, 1.3], "clip": SPINNING, "from": 0.0, "key": 0.655, "rest": 0.15, "whirl": [360, 540, 720], "after": 0.6},
	"chain": {"hits": [-0.35, 1.35], "clip": SPINNING, "from": 0.0, "key": 0.655, "rest": 0.15, "whirl": [180, 360, 360], "after": 0.6},
}
## The clips above, for mj_figure.gd to keep from anims_slim.glb (it keeps only the clips the KayKit library has).
const EXTRA := ["Dualwield_Melee_Attack_Chop", "Dualwield_Melee_Attack_Slice", "Dualwield_Melee_Attack_Stab",
	"2H_Melee_Attack_Chop", "2H_Melee_Attack_Slice", "2H_Melee_Attack_Stab", "2H_Melee_Attack_Spin",
	"2H_Melee_Attack_Spinning", "1H_Melee_Attack_Slice_Diagonal", "2H_Melee_Idle"]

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
## at 0.2, top of the arc 0.45, the blade comes down at LEAP_IMPACT (the feet at 0.733), back to stand by 1.3.
const LEAP := &"1H_Melee_Attack_Jump_Chop"
const LEAP_IMPACT := 0.79
const LEAP_REACH := 1.15  # the blade's middle ahead of it then, in its own metres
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
