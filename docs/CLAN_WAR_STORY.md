# The clan war in the story's own save

Raids used to run only on their test save (`--start=raid`). Since 29 December 2026 any save that holds a clan has them. The
owner asked for the clan war to be part of the main game, after old Minecraft factions; the numbers and the order of things
below are Claude's, and every one of them stands at the head of `game/scripts/feud.gd`.

**When they come.** The first raid is 20 minutes of play after a clan is founded (or after an older save with a clan is
opened, which is told so). After that every 15 to 30 minutes, sooner for a fuller vault. The clock stands still in menus,
halls and the tower, and while the hero is left standing. A vault with under 30 things is not raided. A horn goes 140
seconds before, with the way home. Leaving the game in the middle of a raid brings it back after the horn's time.

**What is at stake.** The first raid takes half the vault at most and spares the banner and the land. Later ones have no
limits (the owner's pick, 22 December): goods, land and banner. Two raiders come at first, one more each time they are
beaten, one fewer each time they win; walls let more come (three and the clan's stage at most). Every raider downed costs
their band 1 power, and with less than 1 they stay away, so a beating buys some peace. After a lost banner there are 20
quiet minutes.

**Their camp.** After the first raid the band pitches a camp near by (`HOMES`, ten spots found with
`--autoplay=gather --feud --feud-test --feud-survey`), what it stole in the vault. Left alone it takes in goods, mends its
walls and rebuilds them in stone, a stretch a minute; a fourth guard comes with stone. Pull its banner down and the next band
comes (`war_tales.gd`), richer, to another spot, once it has its power back.

**Two bands.** After three raids or the first banner taken a second band comes (the next name in `war_tales.gd` not about
already) and camps like the first. Raids come no more often: whoever has the power for it comes, mostly in turn. Every ten to
eighteen minutes of play, while both have camps and the hero is at neither, one goes for the other: up to 60 things change
vaults, a stretch of the loser's wall lies open until it is mended (a minute or two) and two of its guards are in bed, and the
player is told which way the smoke is. For the code there is still one band in play, `Run.data.rival`; the other waits in
`rival2`, and `feud.gd` `swap()` changes them over before a raid and when the hero nears the other camp, never during either.
Whatever must know of both asks `overworld_clan_land.gd` `rivals()`.

**A cannon.** Down every raider while their cannon is not spiked and it is the player's (parts for the vault if they have
one). Or cast one on the clan's page (C) behind timber walls: 24 iron ore, 20 oak logs, 8 copper ore from the vault
(`clan.gd` `GUN_COST`). It is lost with the banner.

**Prizes.** A band's banner, once pulled down, stands outside the clan's own gate in the band's colour and mask, one for each
band, and is drawn on the slip THE WAR. Whoever takes the clan's banner takes the prizes too, and pulling theirs down brings
them all back. They are looks alone and make nobody stronger. Giving up the camp keeps them for the next one. Save:
`feud.prizes`, and `rival.prizes` while a band holds them. For a picture: `FEUD_SHOT=a.png FEUD_YARD=1 node tools/check.js clan-feud`.

**Hired guards.** `game/scripts/hired.gd` (every number at its head). The slip along the foot of the clan's page hires them for
150 garlic each: Mild Peril (sword), Nan Thatch (bow) and Both Kevins (glaive, one man), one for a fenced camp and one more for
each better wall. They keep the yard when raiders come, with the hero there or not, but do not go out to the cannon; the
bowman shoots from the wall's step. Each is paid 30 garlic after a raid or leaves; one who was downed is in bed for ten minutes;
if the banner falls they all go. Raids with only them at home (robots, timber walls, six raids each, `--feud-trial`), vaults
kept whole by one, two and three guards: 1, 4 and 6 of 6 against two raiders; 0, 2 and 3 against three; 0, 0 and 3 against four.
Save: `feud.guards`. For a picture: `FEUD_SHOT=a.png FEUD_GUARDS=1 node tools/check.js clan-feud`.

**Where it is told.** The slip THE WAR on the clan's page, and Ledger Dunn's five quests (`game/data/quests_feud.json`), from
the first square of land to the first banner. Their step kind is `{"do": "feud", "what", "n"}`: one of the counts feud.gd
keeps (`COUNTS`) has reached n. Conditions can ask `feud:what>=n`.

**Save.** `feud` in the save, made when it is missing; the clan's `gun` and the band's `rival` are as before.

**Testing.** `node tools/check.js clan-feud` (`FEUD_SHOT=file.png` keeps a picture of the page). `--raid-in=N` sets the first
raid N seconds off, or as soon as the vault is worth it. Robots get no raids unless `--feud` asks. The raid itself is still
`raid`'s check. The cities' quarrel of the same name (`feud-quests`, `docs/CITIES.md`) has nothing to do with this.
