extends RefCounted
## Tick combat's core (docs/TICK_COMBAT.md): the one setting, the rounding, the tick clock, the queue of stamped
## inputs, the windows counted in ticks, and the rule two players use to agree on the tick a blow lands on.
## It knows nothing of the duel stage (no Duel, no scene): the duel (duel.gd, duel_pvp.gd) and the open world both
## call it. Kept out of combat_tune.gd, whose constants are pinned (tools/pins/content.json).
## Used as `const Tick := preload("res://scripts/combat_tick.gd")`.
## `--combat=tick` as a game argument or `?combat=tick` on the page URL turns it on; off by default.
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


## Milliseconds in one tick.
static func tick_ms() -> float:
	return TICK * 1000.0


# ---- Windows, counted from the tick the blow lands on ----

## Ticks left to the blow from seconds left (a timer kept in whole ticks): 0 on the landing tick's end, 1 during it.
static func left_ticks(sec_left: float) -> int:
	return maxi(roundi(sec_left / TICK), 0)


## The plain parry window in ticks: `window_sec` rounded, never more than `share` of the windup, plus the touch
## screen's tick. The landing tick is one of them.
static func window_ticks(window_sec: float, windup_sec: float, share: float, touch := false) -> int:
	return ticks(minf(window_sec, windup_sec * share)) + (int(TICKS.touch) if touch else 0)


## An answer played with `left` ticks to go is inside a window of `window` ticks.
static func in_window(left: int, window: int) -> bool:
	return left <= window


## ...and is perfect: played on the landing tick itself.
static func is_perfect(left: int) -> bool:
	return left <= int(TICKS.perfect)


## Something done on tick `since` is still fresh on tick `now` for `for_sec` seconds' worth of ticks (perfect block,
## perfect dodge, the input buffer).
static func fresh(now: int, since: int, for_sec: float) -> bool:
	return now - since < ticks(for_sec)


# ---- The hit agreement between two players ----

## The windup of a player's attack in ticks: never less than TICKS.pvp_min_windup, so relay lag fits inside it.
static func pvp_windup_ticks(rtt_ms := -1.0) -> int:
	var base := maxi(ticks(float(TICKS.pvp_windup)), int(TICKS.pvp_min_windup))
	# Leave room for transit and a readable tell. A stale ping cannot add
	# more than one windup. Ordinary links keep the old pace.
	var transit := ceili(clampf(rtt_ms, 0.0, base * tick_ms() * 2.0) / (2.0 * tick_ms()))
	var needed := transit + int(TICKS.pvp_min_seen) + 2
	if needed <= base:
		return base
	# Slow frames and unequal one-way delays are common on congested links.
	return mini(needed + ceili(transit / 3.0), 2 * base)


## The tick a blow lands on: the attacker's tick when it began plus its windup. Both games compute the same number.
static func impact_tick(start_tick: int, windup_ticks: int) -> int:
	return start_tick + windup_ticks


## The tick of a clock reading in ms (`offset_ms` turns my clock into another player's: Sync.offset).
static func net_tick(clock_ms: float, offset_ms := 0.0) -> int:
	return floori((clock_ms + offset_ms) / tick_ms())


## How many ticks of an incoming blow the defender shows: what is left to `impact` at `now` (both on the attacker's
## clock), never more than the windup nor less than TICKS.pvp_min_seen (then the blow lands late, not unreadably).
static func shown_ticks(impact: int, now: int, windup_ticks: int) -> int:
	return clampi(impact - now, mini(int(TICKS.pvp_min_seen), windup_ticks), windup_ticks)


## Game time the engine left out of a long frame: it gives a frame no more than its most physics steps' worth (8/60 s),
## so below 7.5 frames a second a fight runs slower than the shared clock. `real` is the frame's true length in seconds,
## `delta` what the engine gave, `scale` the time scale. 0 on a frame that was not cut short, so nothing builds up.
static func lost_time(real: float, delta: float, scale: float) -> float:
	if scale <= 0.0:
		return 0.0
	var given := delta / scale
	var most := float(Engine.max_physics_steps_per_frame) / float(Engine.physics_ticks_per_second)
	return maxf(real - given, 0.0) * scale if given >= most * 0.98 else 0.0


## The fixed clock: feed it game time each frame, then play one tick for every `step()` that is true.
##     clock.feed(delta)
##     while clock.step():
##         for c in inputs.take(): c.call()
##         simulate(Tick.TICK)
class Clock extends RefCounted:
	## Ticks played so far.
	var tick := 0
	## Game time fed and not yet played (less than one tick after the loop).
	var acc := 0.0
	## True while a tick is being played: an input arriving now belongs to this tick.
	var stepping := false
	## The most time one feed may leave waiting (a long frame does not become a burst of ticks).
	var cap := 1.0

	func feed(delta: float) -> void:
		acc = minf(acc + delta, maxf(cap, TICK * 2.0))

	## Begins the next tick when a whole one is waiting.
	func step() -> bool:
		stepping = false
		if acc < TICK:
			return false
		acc -= TICK
		tick += 1
		stepping = true
		return true

	## Call when the loop is left early (the fight ended inside a tick).
	func done() -> void:
		stepping = false

	## Seconds played.
	func time() -> float:
		return tick * TICK

	## A whole-tick timer's value for the picture: smooth between ticks.
	func smooth(sec_left: float) -> float:
		return maxf(sec_left - acc, 0.0)


## Inputs waiting for the next tick, each stamped with the tick it arrived in; played in the order they came.
class Inputs extends RefCounted:
	var _q: Array = []

	## Keep `c` for the next tick. `at` is the clock's tick when it arrived.
	func push(c: Callable, at: int) -> void:
		_q.append([at, c])

	## The waiting inputs, oldest first; the queue is emptied.
	func take() -> Array[Callable]:
		var out: Array[Callable] = []
		for e: Array in _q:
			out.append(e[1])
		_q = []
		return out

	func size() -> int:
		return _q.size()

	## The tick the oldest waiting input arrived in (-1: none).
	func oldest() -> int:
		return int(_q[0][0]) if not _q.is_empty() else -1


## The other player's clock, estimated from pings. Every message carries the sender's clock (`tm`, ms) and, once
## it has heard the other side, an echo (`tr`: the last `tm` heard, `th`: ms it was held). `stamp` adds the keys
## to a message going out; `heard` reads them from one coming in.
class Sync extends RefCounted:
	## Their clock minus mine, ms.
	var offset := 0.0
	## Round trip of the sample the offset came from, ms (-1: only a one-way guess so far).
	var rtt := -1.0
	## The best trip estimates offset. Recent trips set the lead time, since
	## a single fast reply says little about the next congested frame.
	var recent_trip := -1.0
	var _their_tm := 0.0
	var _their_at := -1.0

	func stamp(m: Dictionary, now_ms: float) -> void:
		m["tm"] = now_ms
		if _their_at >= 0.0:
			m["tr"] = _their_tm
			m["th"] = now_ms - _their_at

	## Takes a message's clock keys. True when this was the first heard without a round trip behind it: answer at
	## once, so that both sides have a round trip before the first blow.
	func heard(m: Dictionary, now_ms: float) -> bool:
		if not m.has("tm"):
			return false
		var had := rtt >= 0.0
		var tm := float(m.tm)
		if m.has("tr") and m.has("th"):
			var trip := maxf(now_ms - float(m.tr) - float(m.th), 0.0)
			var sample := minf(trip, 4.0 * float(TICKS.pvp_windup) * 1000.0)
			recent_trip = sample if recent_trip < 0.0 else lerpf(recent_trip, sample, 0.25)
			if not had or trip <= rtt:
				rtt = trip
				offset = tm + trip * 0.5 - now_ms
		elif not had:
			offset = tm - now_ms
		_their_tm = tm
		_their_at = now_ms
		return not had

	## The tick now on their clock (`theirs`) or on mine.
	func tick_now(now_ms: float, theirs := false) -> int:
		return floori((now_ms + (offset if theirs else 0.0)) / (TICK * 1000.0))
