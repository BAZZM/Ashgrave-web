# Audit lane: save-format and online-message compatibility

Checkout: `/home/user/ashgrave-web`, `dev` at e72ec60 (Build 29). Read-only: nothing was built, run or edited.
All findings come from reading the code paths; none was reproduced in a running game. "Confirmed" below means the
path was read end to end, not that it was executed.

Headline: **backward compatibility is sound** (old saves load, old and new builds can share the world). The real
problems are (1) PvP and presence messages are trusted without validation, so anyone with an MQTT client can take a
player's garlic, break their view of other players, or flood them; and (2) the save has no protection against a
corrupt file, a failed write, or being loaded by an older build.

---

## Critical

None.

## High

### H1. A remote peer sets the amount in the PvP "dead" message: it can zero a victim's garlic, or mint garlic and wins
- `game/scripts/duel_pvp.gd:278-283` (`"dead"` handler); entry points `game/scripts/overworld_duels.gd:170-176`
  (`"attack"`), `:152-156` (`st` injected into `Online.players`).
- What goes wrong: `var won := int(m.get("gold", 0)); Run.data.gold += won; Run.data.pvp_w += 1`, then `_end("win")`
  saves. Nothing checks the sign, the size, or whether the duel was a stake (zone) duel at all.
  - Grief: a victim standing in the Ashlands auto-accepts an `"attack"` (no distance check; the sender supplies its
    own position in `st`, and the victim's position is public on `ashgrave/w1/p/+`). The attacker then sends
    `{"k":"dead","gold":-1e12}`. The victim "wins", the purse goes negative and is saved; on the next load
    `run.gd:263/289` clamps it to 0. Two messages, no game client needed. Outside the zone the victim must accept a
    challenge first.
  - Cheat: two clients (or one game plus any MQTT tool) grant unlimited garlic and `pvp_w` to each other; `pvp_w/l`
    are shown to every player.
- Confidence: confirmed by reading (handler, `_start_pvp`, `_end`, load clamp).
- Fix (SAFE): `var won := clampi(int(m.gold), 0, 200) if d.pvp.zone and (m.get("gold") is float or m.get("gold") is int) else 0`.
  A healthy client only ever sends `min(10% of purse, 200)` in a zone duel and 0 otherwise (`duel.gd:691-695`).
  Collusion farming of up to 200 a duel remains and cannot be closed without a server (NEEDS-DECISION if it matters).

### H2. Damage, riposte and direction from the network are applied unclamped: instant unavoidable kill, and a stake taken
- `game/scripts/duel_pvp.gd:275` (`d._hurt(float(m.get("rip", 10.0)), ...)`), `:227` (`AttackDef.make(int(m.dir), 0.9, float(m.dmg))`),
  `:220`; `game/scripts/duel_read.gd:201` (`"LRU"[a.dir]`).
- What goes wrong: `{"k":"res","o":"parried","rip":1e9}` kills the receiver at once with no input possible; in a zone
  duel that costs them up to 200 garlic and sends them to the hearth. `dmg` is likewise unbounded. A `dir` outside
  0..3 gives an attack no swipe can parry and an out-of-range string index in `duel_read.gd:201` every frame.
  Negative values heal.
- Confidence: confirmed by reading; the size of a legitimate maximum (below) is an estimate.
- Fix (SAFE): clamp on receipt: `dir = clampi(int(m.dir), 0, 3)`; `dmg` and `rip` to `clampf(x, 0.0, CAP)` after an
  `is_finite` check. A legitimate blow is `slash_damage * 2.6`, a few hundred at most for a maxed hero, so a cap
  around 2000 changes nothing for healthy players. Guard `m.has("dir") and m.has("dmg")`, `m.has("o")`.

### H3. The answerer decides whether a duel has a stake
- `game/scripts/overworld_duels.gd:177-180`: `_start_pvp(from, who, card, true, m.get("zone", false))`.
- What goes wrong: a player sends an honour `"challenge"` ("Nothing is at stake but honour"). A modified peer answers
  `{"k":"accept","zone":true}`; the challenger's duel is now a stake duel, and with H2 the peer kills them and they
  lose garlic and wake at the hearth.
- Confidence: confirmed by reading.
- Fix (SAFE): remember in `_challenge` whether `"attack"` (forced) was sent, and use `zone = that_flag and bool(m.get("zone", false))`.

### H4. One malformed presence message stops remote players working for everyone who hears it
- `game/scripts/overworld_remote.gd:41-43` (`p.has("x")` is checked, then `float(p.z)` is read), `:65`
  (`String(p.get("n", "?"))`), `:58`; `game/scripts/online.gd:298-308` stores any dictionary as a player;
  `game/scripts/world_hud_players.gd:75`.
- What goes wrong: publishing `{"x":0}` (no `z`), `{"x":[],"z":0}` or `{"x":0,"z":0,"n":5}` to `ashgrave/w1/p/<any id>`
  raises a script error inside `_tick_remote`. The function ends there every frame: players later in the list are
  never drawn or moved, departed players are never removed, and the Players screen stops drawing at that row.
  Republishing every 9 s (STALE_MS) keeps it so for every client in the world. The same dictionary can be aimed at
  one player through `st` in a direct message (`overworld_duels.gd:152-156`).
- Confidence: confirmed by reading; relies on GDScript's behaviour that a runtime error ends the function (the game
  keeps running), which is standard for exported builds.
- Fix (SAFE): sanitise once in `Online._incoming` (and the `st` path) into a clean dictionary: `x`, `z`, `yw`, `h`
  finite floats (drop the state if `x`/`z` are missing or not finite; `1e999` parses to inf), `cl/w/l/up/q` ints,
  `n` a String cut to 16, `d/tw/zone` bools, `eq` a Dictionary of at most 7 short strings. Healthy clients already
  send exactly this.

### H5. No limit on the number of players: a flood of fake ids builds a rigged figure for each
- `game/scripts/online.gd:307-308` (`players[id] = data`, no cap), `game/scripts/overworld_remote.gd:45-50`
  (`FighterVisual.add_player` for every id within 95 m).
- What goes wrong: a script publishes a few hundred ids at a victim's public position (or at Ballusbag, where
  everyone starts). Each client near there builds that many figures; on the phone tier this is a memory death, and
  repeated memory deaths make `perf.gd` flip the player's saved quality to Safe (`perf.gd:528-530`).
- Confidence: likely (code read end to end; the memory effect is not measured).
- Fix (SAFE at sensible numbers): cap `players` (ignore new ids past, say, 64) and cap drawn remote figures to the
  nearest N (8-12). NEEDS-DECISION only for the numbers.

## Medium

### M1. An unreadable save is silently replaced by a new game; no backup, no atomic write on desktop
- `game/scripts/run.gd:255-260` (a failed `JSON.parse_string` leaves `data = defaults()`), `:456-471` (`save()`),
  first overwrite at `game/scripts/overworld.gd:477`.
- What goes wrong: if the stored text does not parse, the player gets a fresh game with no message and the next
  `save()` (at game start) overwrites the old text for good. On desktop `FileAccess.open(SAVE_PATH, WRITE)` truncates
  before writing, so a crash or power cut during a save leaves exactly such a file. A wrong-typed top-level key
  (`typeof` mismatch, `:259`) is likewise dropped silently and reset to its default.
- Confidence: confirmed by reading.
- Fix (SAFE): when text is non-empty and does not parse to a Dictionary, copy it to `ashgrave_save_v1_bad` /
  `user://save.bad.json` before anything can save. On desktop write `save.json.tmp` then rename, keeping the previous
  file as `save.bak`, and fall back to `save.bak` on a parse failure.

### M2. A save from a newer build loaded by an older one loses data permanently; the version field is never read
- `game/scripts/run.gd:258-260` (keys this build does not know are dropped), `:291-304` (item ids this build does
  not know are removed and the slot re-filled with the starting item), `:276` (`data.version = SAVE_VERSION`
  unconditionally; nothing ever compares it; it has been 3 since the first commit), `game/scripts/overworld_build.gd:50-55`
  (unknown build pieces dropped, materials not returned).
- Who: (a) desktop, by design of the updater: when a downloaded pack is marked bad after two slow starts
  (`desk_update.gd:117-128`, 25 s each) the game falls back to the previous pack or the one beside the `.exe`, which
  then loads the newer save and saves at start (`desk.gd:183-185`, `overworld.gd:477`); (b) web, if a release is ever
  rolled back. Example: Build 28 loading a Build 29 save deletes the six PR 84 weapons and Ballad-Breaker; a
  pre-Build-27 pack deletes `builds`, `bk` and `looted`.
- Confidence: confirmed by reading (the load path and the updater's fallback); not run.
- Fix: NEEDS-DECISION. Smallest version: write `"build": BUILD` into the save; carry unknown top-level keys through
  untouched; keep unknown item ids in a side list (`inv_kept`) and put them back when a build knows them. Refusing to
  save when `build` is newer is the stricter option.

### M3. A failed write to localStorage is swallowed
- `game/scripts/run.gd:466` (`try{localStorage.setItem(...)}catch(e){}`), also `:247-248` on read; same pattern in
  `war.gd:352`, `music.gd:287`.
- What goes wrong: with storage full or blocked (private modes, embedded frames) every save fails with no sign, and
  the player loses the whole session on reload.
- Confidence: confirmed by reading; how often browsers refuse is not measured.
- Fix (SAFE): have the eval return 1/0 and show one caption per session when it is 0 ("Progress cannot be saved in
  this browser").

### M4. Two tabs (or an old tab left open) overwrite each other
- `game/scripts/run.gd:239-242, 456-466`: the save is read once and written whole from memory.
- What goes wrong: a tab left open on any build keeps saving its own copy; progress made in a second tab is lost at
  the old tab's next save. With an old-build tab this also triggers M2's data loss.
- Confidence: confirmed by reading.
- Fix: NEEDS-DECISION (for example re-read `stamp` before saving and refuse, with a caption, when the stored stamp
  is newer than the one this session last wrote).

### M5. A boss's guaranteed first-kill drop can be lost for good
- `game/scripts/loot.gd:67-72` (the table is marked in `looted` when rolled, and `on_win` saves),
  `game/scripts/overworld_loot.gd:140-141, 208-213` (ground loot goes after 300 s or on a region change),
  `game/scripts/overworld_duels.gd:59-60` (laid only after the result screen, and only if the foe's node is still valid).
- What goes wrong: land bosses' loot lies on the ground. If the tab closes or crashes on the result screen, or the
  hero crosses a region edge, the signature weapon is gone and the table is already marked, so later kills give it
  only 25% of the time (`loot.json` `after`); `"first": true` entries never come again (today only the lore page
  `tally_page`, which no quest needs).
- Confidence: confirmed by reading.
- Fix: NEEDS-DECISION. Either mark `looted` when the signature drop is picked up, or grant what is left on the
  ground on `clear()`/expiry and at duel end if it cannot be laid.

### M6. Challenge pop-ups have no rate limit or block
- `game/scripts/overworld_duels.gd:161-169`.
- What goes wrong: any peer, from anywhere on the map, can open the accept/decline dialogue over a player's game as
  often as it is dismissed. Accepting leads to H1/H2.
- Confidence: confirmed by reading.
- Fix (SAFE): ignore a challenge from an id not in `ow._remote` (not near), and from the same id within, say, 20 s
  of a decline.

## Low

- **L1. Position keys accept any type.** `run.gd:259` takes `ow_x`/`ow_z` whatever their type; `overworld.gd:192`
  then does `float(Run.data.ow_x)`. A null or non-finite value would stop the land from starting at every launch.
  Whether the engine can write such a value (a NaN position through `JSON.stringify`) I could not verify here:
  speculative. Fix (SAFE): after loading, replace a non-number or non-finite `ow_x`/`ow_z` with `Land.START`.
  Same family: an INT key holding an array or null makes `int()` fail at `run.gd:263` and skips `_migrate()`
  (hand-edited saves only).
- **L2. War save is dropped on any version change.** `war.gd:343-346`, `war_sim.gd:133-135`: a mismatch returns `{}`
  and the bank is overwritten within 5 s (`war.gd:135-136`). The war phase 2-5 branches set `VERSION`/`SAVE_VERSION`
  to 3 and 5 with no migration, so each of those releases wipes every player's war bank. Confirmed by reading.
  NEEDS-DECISION (acceptable for "an early test" if said to players).
- **L3. Desktop save folder follows the project name.** No `use_custom_user_dir`; saves are in
  `app_userdata/BONSAI BADMEN 44`. The name was set on 7 Dec, before the first desktop build (11 Dec), so nothing is
  orphaned today; another rename would orphan every desktop save. Fix: pin a custom user dir in `tools/desktop.py`
  before the next rename.
- **L4. Sender identity is self-declared.** `online.gd:310` trusts `data.from`; presence ids come from the topic.
  Anyone can speak as anyone (hide a player with `tw:true`, answer a pending challenge in their name). Inherent in
  open public relays; listed so the fixes above are not mistaken for authentication.
- **L5. Unbounded queue.** `duel_pvp.gd:234` appends every `"atk"` received during a windup; a flood grows it without
  limit. Fix (SAFE): cap at a handful.

---

## Checked and found sound

- **Save shape since the first commit**: `defaults()` compared across the whole history of `run.gd` (first commit,
  Build 20, 23, 6-12 Dec, HEAD). Keys were only added (`lore`, `settings`, `buttons`, `gesture_hint`, `calm`,
  `looted`, `builds`, `bk`); none renamed or retyped; `WEB_KEY`, `INT_KEYS`, `FLOAT_KEYS` unchanged. A missing key
  takes its default.
- **Content ids**: no item, material, foe, skill, perk or quest id present at Build 21, 23, 26, 27 or 28 is missing
  now (`items.json` only gained the seven PR 84 weapons). Quest step lists are identical for every quest that
  existed in those builds, so a saved step index still means the same step.
- **PR 84 weapon families**: old weapons keep their ids; `trait` is read with a default; PvP uses the longsword
  timings for everyone (`duel.gd:924`), so old and new builds duel on the same terms.
- **Currency**: the key is `gold` everywhere; no `garlic` key exists.
- **JSON numbers**: ints come back as floats and are coerced where it matters (`INT_KEYS`, skills, mats, tools,
  `bk`, builds, relics tested as both int and float, `int()` at each read of upgrades, mastery, quests, respawn).
- **BOOOKINESS (`bk`)**: validated entry by entry in `_migrate`; a malformed entry starts that region at 0.
- **Home building**: `load_saved` keeps only known pieces of the right shape and coerces to ints; absent in old
  saves means an empty list.
- **Quality setting**: an unknown level reads as Safe and is validated before it is put into a JS string; no save
  or network text reaches `JavaScriptBridge.eval` without `JSON.stringify`.
- **War and the story save**: War sets `Run.no_save`, plays on `defaults()`, uses its own key, does not start
  `Online`, and reloads the story save on leaving.
- **Online wire format**: `online.gd` is byte-identical to Build 23; topics (`ashgrave/w1/p|c/<id>`) and the relay
  list are unchanged since the first commit. Everything added since (`h`, `tm/tr/th`, `tk/tw`, `po`, `pf`, `x`) is an
  extra key read with a default, and posture is negotiated with `cv = min(mine, theirs)`. Unknown gear ids from a
  newer peer fall back to the starting look (guard present since the first commit).
- **MQTT framing**: partial packets, lengths and short bodies are handled; duplicate direct messages across relays
  are dropped by `mid`; non-dictionary payloads are ignored; names are cut to 16 characters wherever shown and are
  drawn as plain text.
- **Desktop**: saves, audio and settings are separate files under `user://`, apart from the web's localStorage
  (no migration between them exists or is claimed); `settings.json` values go through `set_value`.
