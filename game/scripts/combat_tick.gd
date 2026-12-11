extends RefCounted
## Tick combat (docs/TICK_COMBAT.md), its one setting and its rounding. Kept out of combat_tune.gd, whose constants
## are pinned (tools/pins/content.json). Used as `const Tick := preload("res://scripts/combat_tick.gd")`.
## `--combat=tick` as a game argument or `?combat=tick` on the page URL runs the
## duel on a fixed clock of TICK game seconds, and every duration becomes a whole number of ticks. Off by default.
## TICK is the one setting: nothing else may assume its value.
const TICK := 0.1
const TICKS := {
	## the perfect parry is the impact tick itself
	perfect = 1,
	## ticks added to the plain parry window on a touch screen (instead of READ.touch_bonus seconds)
	touch = 1,
	## player-vs-player: seconds of windup of an attack, and the least it is in ticks (hides relay lag)
	pvp_windup = 0.9,
	pvp_min_windup = 6,
	## ...and the least of it the defender is shown, when the message came late
	pvp_min_seen = 3,
}
static var on := false
static var _asked := false


## Read the flag (once). True when the duel runs on ticks.
static func tick_mode() -> bool:
	if not _asked:
		_asked = true
		on = "--combat=tick" in OS.get_cmdline_user_args()
		if not on and OS.has_feature("web"):
			on = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('combat') || ''", true)) == "tick"
	return on


## Seconds as a whole number of ticks (at least one).
static func ticks(sec: float) -> int:
	return maxi(roundi(sec / TICK), 1)


## A time on the tick clock: the nearest whole tick, in seconds. Unchanged when ticks are off.
static func q(sec: float) -> float:
	return roundf(sec / TICK) * TICK if on else sec
