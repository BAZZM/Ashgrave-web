# The new cast in the game (6 Dec 2026)

The talking characters of the lore brief ("BONSAI BADMEN 44: Lore and Asset Brief", section 4) as overworld NPCs with
one side quest each. Data: `game/data/quests_cast.json` (quests, lore, idle lines), read like the other quest files.

Voice: only these new characters speak broad northern (the brief's voice rules, 160 characters a line). Anything the
existing cast says inside these quests (Sister Wren in `cast_glowy`, Elder Maren in `cast_page`) stays in their dry
voice. Narration (`say` on kill and reach steps) stays plain. Place names follow the owner's approved Places batch
(Emberthwaite, the Pale Acres, Gibbet Wood, Kingsrubble, hearthbloom), even where the map still shows the old ones
until that batch merges.

## Who stands where

| Key | Name | Where | Quest |
|---|---|---|---|
| `hobb` | Old Hobb, the Gravekeeper | Emberthwaite, by the hearth (-8, 24) | `cast_beds` Thirty-One Beds |
| `ketch` | Brother Ketch, Ember Warden | Pale Acres, on the road to Tam (36, 58) | `cast_bells` Bells at Dusk |
| `dunn` | Ledger Dunn, Head Tallyman | Gibbet Wood road (-100, 6) | `cast_page` Page Four Hundred and Eleven |
| `tyler` | Tyler, the Hush-Boy (speaks for the Precentor) | Kingsrubble, by the broken altar (104, -172) | `cast_hush` The Full Stop |
| `kayleigh` | Kayleigh, a lit child | Emberthwaite (-14, 30) | `cast_glowy` The Glowy Thing |
| `daz` | Daz the Pedlar | Pale Acres, east road (52, 4) | `cast_cart` Fell Off a Cart |

Names are keyed: a rename changes `quests.json` `npcs` and the `label` in `land.gd` `PLACES`, nothing else. Looks:
`rig.json` `npc_<key>` (default look) and `overworld_places.gd` `NPC_LOOKS` (classic look), built from pieces that
exist; their own pieces (Hobb's shovel, Ketch's bell, Dunn's chained ledger) need `tools/make_gear.py`.

All six open after `a1_stair` (Act 2), so Act 1's count is unchanged; before that they say their idle line.
Each idle line changes once their quest is done, and on the choice made.

## Choices stored (flags, for Act 3)

- `cast_beds`: `mine` / `last`: whose name Hobb chalks on the first filled barrow.
- `cast_bells`: `light` / `dark`: Ketch relights the brazier or keeps letting them go out.
- `cast_hush`: `vale` / `back`: Tyler runs to Emberthwaite, or goes back to the Choir to spy. (Brief: "can be turned".)
- `cast_glowy`: `secret` / `tell`: whether Maren is to learn Kayleigh is lit. (Brief: she may be the thirty-second heir.)
- `cast_page` gives the lore entry `tally_page`: the ledger shows the Hearth paid for every hunt (brief, Act 2.3).

## Not here, and why

- Jamsheed, drop tables, cutscenes: their own thread.
- Big Gaz Cindermouth, the Drowned Abbess, the Unburied King, the Precentor in a fight: they are bosses and need new
  foes (and Act 3), not NPCs. Gaz, Abbess and King lines in the brief are ready for that work.
- The Widow of the Tower is the fourth guardian; the guardians keep their dry voice, so her barks are unchanged.
- The Prologue's Hobb (hauling the heir out of the barrow) needs a change to the opening, not data.

## Tests

`node tools/check.js act2` plays the six after Act 2's quests through the real talk, kill, reach and bring hooks
(`CAST_QUESTS` in `overworld_bot.gd`), audits every line against the HUD, and talks to each NPC once more.
