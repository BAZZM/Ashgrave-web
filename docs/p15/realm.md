# Turn 15: exchanges by the buttons, raids cut off in the middle (W01, W03, S03)

**Private loopback only, for trusted friends. This is not secure competitive play.** Everything here was played by robots on one Linux
machine, native Godot with no window and no sound. No person, no Windows, no second computer, no phone.

## What was found

Playtest 14's realm does what it says: its tools and every named scenario passed first time, unchanged. Looking closer brought out three
faults, now fixed:

| Fault | What it meant | Fix |
|---|---|---|
| An offer could not be declined | It stood until its maker withdrew it or a line dropped, and while it stood the one asked could make no offer back | DECLINE on the exchange page (also when you own too little to accept); new numbered order `decline_exchange` {who, i}, only from whoever the offer was made to |
| A raider with loot inside another clan's walls when the host was stopped came back **outside** the walls with it | A host crash was a free way out | `war_realm.gd` `enter`: what they took stays where they stood |
| A raider with loot who did not come back after a host stop kept it for ever | It was in nobody's reach. Nothing was lost in the count | `from_dict`, `step`: they have 15 s to return, then it falls where they stood |

The last two hold in the sealed and the open war. No message of the open war changed, `online.gd` and `run.gd` were not touched, and
no save has a new key. A 14 host answers DECLINE with a refusal and nothing moves.

## The rule for a raid that is cut off

| Who goes | What happens |
|---|---|
| The raider (line or game) | What they carry falls where they stood, for anybody. If they were in a fight in the last 15 s they stand there that long first. Hands let go: no shot, robbery or banner goes on. They come back outside the walls, empty handed; a heap that still lies where they come back is picked up again |
| The raider's line goes silent without closing | The host notices after 12 s. Until then the hands it already knew of go on: a vault of 40 was emptied. Then all 40 fell at the vault |
| The defender | Nothing stops. The raid runs to its end by the same rules, for players and the game's raiders |
| The host | Back to its last save: 1 s old at most when sealed, up to 5 s in the open war after clans change, else up to 30 s. Hands let go. Loot outside walls is still the raider's if they are back within 15 s |
| The host, during a raid by the game's own clans | The raid is over, its loot is back in the vault, broken walls stay broken. The next comes when the rules say |

## How it was checked

- **`war-swap`**: two real games on story saves. `realm_hand_bot.gd` sends input events through the viewport: taps on one side, arrows and
  Enter on the other, so a button that is not drawn or not in `desk_spots.gd` cannot be pressed.
- **`war-raid-cut`** (sealed), **`war-cut-open`**, **`war-cut-band`** (the game's raiders, both kinds): each cut starts from a kept host save. The
  matrix is played by bare lines that speak as a game does. Real games, raiding with E, are killed at five points in the sealed realm.
  After each, everything in bags, hands, debts, heaps and vaults is added up and must equal the sum before.
- "Horn" exists only for the game's own raiders. For a player's raid the first stage is the cannon being loaded.
- "Both accept at once" cannot happen, as only one side can accept. Tested instead: both offer at once, accept against withdraw, a double tap.
- `CUT_ONLY=rob/host,game/carry` runs single cuts. They are slow (8, 9 and 17 minutes), so they are not in the quick tier.

Checked on Linux as they are: `realm_keeper.py`, `war_duet.py`, and `check_keeper.js` (it called `py`; it now uses `python3` off Windows, and also
kills host and keeper, Linux only). `war_sealed_windows.py` and `war_windows.py` are for Windows only and were **not run**.

## Results

Evidence is under project files `playtest-15/realm/`. "Base" is `bf1dabc8` before any change here; "final" is this commit's code.

| Case | Result | Retries and why | Evidence file |
|---|---|---|---|
| Base: `realm_trial`, `sealed_restart_trial`, `check_keeper`, `war_duet` | 149 ok, 52 ok, pass, pass | None. `check_keeper` needed a stand-in for the `py` command on Linux | `baseline/` |
| Base: `war-gather` `war-orders` `war-receipts` `war-look` `war-online` `war-raiders` `war-line` `war-scar` `clan` `clan-feud` `raid` | 11 of 11 pass | None | `baseline/` |
| Exchange by the buttons (`war-swap`): offer seen, accepted, declined, withdrawn, more than owned, both at once, double tap, line dropped on either side, host killed `applied` `saved` `told`, numbers said again, stories byte for byte | Pass, 3 times running and again on the final code | 4 failed runs before, all the robot's or the check's own fault: it compared keys in a fixed order; it lost count of STEP; it compared one player's order number with the other's; it copied the story in its first second, before the story had filled in an older save's visited places | `swap1.log`, `swap2.log`, `swap4.log`, `swap5-1.log` to `-3.log`, `final/war-swap.log` (the third failed run was not kept) |
| Sealed raid cut, before the fixes | **Failed**: the raider stays away (`rob`, `carry`) and the host is killed with hands in the vault | Run twice. The first killed the host before the robbery was saved, so it missed the second fault, and the game's raiders never came: a sealed save holds when they are due | `raid-cut-sealed-before-fix-1.log`, `-2.log` |
| Sealed raid cut (`war-raid-cut`): 18 cuts by line and host, 5 real games killed | Pass, 23 of 23 | None on the final code | `final/war-raid-cut.log` |
| Open raid cut (`war-cut-open`): 18 cuts | Pass, 18 of 18 | One failed run, 4 cuts: the check read the save before the open host had written it. It now waits for the write | `cut-open-try1-stale-saves.log`, `cut-open-try2-pass.log`, `final/war-cut-open.log` |
| The game's raiders cut (`war-cut-band`): 12 cuts | Pass, 12 of 12 | None on the final code. (Before, "horn, defender gone" passed without the camp having fallen; the check now waits for it to fall) | `final/war-cut-band.log` |
| Keeper: host and keeper killed twice, same receipts and bags | Pass, 4 of 4 runs | None | `check_keeper-crash.log`, `final/check_keeper.log` |
| Final: the 11 named scenarios above | 11 of 11 pass | None | `final/` |
| Final: `realm_trial`, `sealed_restart_trial` (7 new), `war_duet` | 149 ok, 59 ok, pass | None | `final/` |
| `smoke.js` | Pass | None | `final/smoke.log` |
| Download size only | Pass: core 2.72 of 2.75 MB, east 0.349 of 0.35, phone 11.86 of 11.90, add-on 3.79 of 8.00 | None | `final/budget-download.log` |
| The page in a browser at 1280 x 760 | DECLINE, REVIEW, ACCEPT are drawn and legible | None | `exchange-received.png`, `exchange-review.png` |
| `war_sealed_windows.py`, `war_windows.py`; full `budget`, `--quick`, the whole suite | Not run | Windows only; the lead's | |

## Open before real stakes

1. **The open war can double goods.** Take 40 from the vault, kill the host within 5 s: the game has 40 in its bag and the restarted vault
   has 40 (`open-war-take-then-kill.log`). Its games keep their own bags, so this is its design. Sealed realms do not do it. Not changed.
2. A silent line robs for up to 12 s with nobody at the keys. Shorter would drop slow machines. The owner's choice.
3. The ground holds 200 heaps; one more and the oldest is gone for good. Not reached here.
4. Every new key brings new supplies. Keeper admission is per key, not per person.
5. Plain line, plain host save with key hashes. Power cuts are not proved, only killed programs.
6. No person, second computer, phone or Windows has tried exchanges or interrupted raids in 15.
7. Real games were killed in the sealed realm only; in the open war a killed game is a closed line.
