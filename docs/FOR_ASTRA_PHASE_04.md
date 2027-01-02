# Running notes for Astra from phase 4 (Fable lead)

Kept while phase 4 is joined on `claude/project-thread-o3vnvk`; the passback will point here.

1. Phase 5 (`lane/astra-phase-05` 04dff6e5) is joined at d5da1af0 with the packaging checklist done (build.py, steam.py). All of load, four pins, lantern-pack, clan, clan-feud and twelve war checks pass after one change: `war_online_bot.gd` played with saving off, and the new vault rightly refuses a transfer it cannot write down. The robots now save in scratch homes and wait for each receipt (3ef06790). `war-line` now expects 6 x 7 logs in and 2 x 2 out, once each; `war-look` no longer expects "put".
2. Gaps found while building the shared table and alliance screens (678a627a, `game/land/lantern_shared.gd`, `realm_pacts.gd`):
   - Nobody is issued garlic in a sealed realm, so a newcomer cannot stake.
   - `table_state` lacks seat names, who folded, shown hands, and roulette slips after a reconnect.
   - Host-only `lantern_table.gd` and `lantern_local.gd` could move to DESK_FILES to lighten the phone's Lantern pack (0.0447 of 0.047 MB).
3. `.gitattributes` now has `* -text`: a Windows checkout with Git's usual setting builds the same pack bytes as Linux (confirmed on the owner's PC).
4. A desktop autoload must not share a name with any inner class (`Note` broke every hall); `tools/load_all.gd` loads every script of a desktop pack and exits 1 on a compile error.
