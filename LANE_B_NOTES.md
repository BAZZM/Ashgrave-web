# Lane B (Act 3 bosses): running notes

Branch `lane/a3-b`, worktree `/home/user/wt-a3-b`. Contract: `docs/story/ACT3_PLAN.md` section 4, "B: bosses".
Second agent on this lane (the first was cut off; its WIP commit `3fd3030` held most of the data and code, untested).

## Done, per contract item

1. **Quest foes.** `foes.json` group `quest`; `game/scripts/quest_foes.gd` (new, loaded lazily by
   `overworld_duels.gd` `_process` once a row's `when` holds or `--questfoe=` asks); `EnemyDef.make_quest()`;
   entity type `qfoe` (prompt FIGHT in `overworld_interact.gd`); the duel is `overworld_duels.gd` `_start_duel`, the foe
   alone, encounter `{"id", "wild": <key>, "spare_flag"?}`. A win goes down `Run.on_win`'s land path: loot table of the
   key, `Quests.on_kill(key)`. A loss leaves it standing. Documented in `docs/CONTENT_DATA.md`, "Quest foes".
2. **Rows.** `abbess` at `bell` (+0,+5) when `active:a2_bell`; 3 `raider` 7.5 m north of `hearth` when
   `active:a3_raid`; `gaz` at `glass` (+0,-3) when `active:a3_glass`, `spare_flag: "gaz"`; `precentor` and `king` at
   `throne` (+0,+5) when `active:a3_rite`, the King `after: "precentor"` (stands once the quest is on its own kill step);
   `jamsheed_last` at `gate` (+0,-6) when `active:a3_ledger`, `spare_flag: "jam"`, `as: "jamsheed"` (his def and look,
   hp x1.4, dmg x1.3, no roaming).
3. **Fights.** Abbess 28: caster, heavy thrown tolls to deflect then whip strings. Raider 36: duelist. Gaz 44: brute,
   four leap-and-slam blows (`hs`), heavies. Precentor 42: caster, 380 hp, combos up to 6. King 48: scale 2.1, every
   blow heavy (binds the blades), three enraged combos at half. Numbers are first guesses.
4. **Looks.** `rig.json` figures `abbess`, `raider`, `gaz`, `precentor`, `king`, `npc_gaz_npc` (KayKit bases + existing
   kit parts) and `models/mod_manifest.json` outfits of the same names from existing pieces. No new assets.
5. **Boss cards.** `cutscenes.json` already has cards for "The Drowned Abbess", "The Unburied King" and "Jamsheed"
   (keyed by display name, shown by `duel.gd`): they work as is. Gaz and the Precentor have no portrait art: no card.
6. **Scenario.** `node tools/check.js bosses` (after `jamsheed` in `tools/check.js`), bot `game/scripts/boss_bot.gd`.
7. **Drops.** `loot.json` tables `abbess`, `raider`, `gaz`, `precentor`, `king` (the brief's tables, renamed to the foe
   keys, with gold) and `jamsheed_last`. All items existed already.

Also: places `bell` (-104,152), `glass` (-46,-166), `throne` (138,-186), `gate` (0,-192), NPC place `gaz_npc` (7,17)
in `land.gd`; landmarks in `overworld_places.gd` (bell, ring of nine glass shards, tipped throne); LOOK captions in
`overworld_interact.gd`; lint for the `quest` group in `tools/content_lint.py`.

## Debug arguments

- `--questfoe=KEYS` (or `all`; `?questfoe=` on the page): stand those rows whatever the quests say.
- `--boss-bot=PLAN` with `--autoplay=gather`: e.g. `abbess,raider,raider,raider,gaz:spare,precentor,king,jamsheed_last`.
- `--boss-view=S`, `--boss-hold=S`: hold on the land and in the duel for pictures (`BOSS_SHOTS=DIR node tools/check.js bosses`).

## For the other lanes

- E: the encounter carries `spare_flag` (so `Run.encounter.spare_flag` and the duel's `_enc.spare_flag`). The scenario
  checks the flags (`gaz` = spare / kill, `jam` = kill) only when `Duel` has `_spare_foe`; then it is strict.
- E: `gaz_npc` has a `when` on its place (`flag:gaz=spare`, `quest:a3_rite`) read when its chunk is built, so he is
  hidden today. If `npc_show` does this live, delete the `when` from the place in `land.gd`. `quests.json` `npcs` needs
  `"gaz_npc": "Big Gaz"`.
- W: `gate` did not exist as a place id (the tower gate is the place `tower`); `gate` is now a spot on the tower road
  at (0,-192), label "The Tower Road". A `reach` needs the hero within 3 m of the place's centre.
- W: `jamsheed_last` shows as "Jamsheed" and says the roaming Jamsheed's barks (`foes.json` `roaming.jamsheed.barks`).
- W: `kill` steps name the foe keys (`"foes": ["raider"], "need": 3`); lint accepts quest foe keys there.
- Gameplay lead: `jamsheed_last`'s table gives `ballad_breaker` (legendary) on the first win. Levels, hp and damage
  are first guesses.

## Checks

See the final report / commit message of "build and pins".
