# Shots on the land, and slipping out of a duel

Asked for by the owner on 28 December 2026: arrows that can be seen going through the air as in Minecraft, with strength from the
weapon and the stats; damage before a duel begins; ducking out of a fight with enough Agility, and being pursued; foes with ranged
and magic attacks that can be seen. The numbers below are Claude's and have not been played by a person.

All of it is `game/scripts/overworld_shots.gd` (`Overworld.shots`), in the east's pack because the core pack is full. Until that
pack is here the land plays as before. It is off in War mode and during raids, whose bows are `war_sim.gd`'s.

## The hero

| | Mouse and keys | Touch | Gamepad |
|---|---|---|---|
| Draw, aim, loose | hold the right button or R, look with the mouse, let go | hold BOW, drag, let go | hold RT, right stick, let go |
| Spell | F | SPELL | RB |
| Flask, when hurt | Q | the health bar | LT |

- **Strength** is `7 x power x ranged_mult x (1 + 0.15 x rank)`: the duel's own number (`ranged_mult` is Archery and boons), times
  the weapon's rank. A draw of `k` gives `(k² + 2k) / 3` of it and a slower, lower shot; under 0.15 nothing is loosed.
- Half as much again on the head, and on a foe that has not seen the hero.
- `draw` (seconds), `speed` and `drop` are on the weapon's row in `items.json`.
- An arrow sticks where it lands for 60 s and can be picked up. Knives come back by themselves, one in 2.5 s.
- Ember Bolt and Frost Bind (which slows) fly; Ward takes the next shot, or goes into the duel. One charge refills in about 12 s.
- The SHOOT prompt on an animal keeps its old chance; the arrow is now seen going.

## In the hand

29 December 2026, after the owner asked again for a bow that shoots "like Minecraft". Until then the aim followed a loose cursor, the
view could not look up or down, and a hero with no bow worn or no arrows got nothing from the key. `game/scripts/bow_feel.gd` (core,
loaded at the first draw, `Overworld.shots.feel`) is:

- **The view.** While a player has the bow drawn, and 0.75 s after, the camera comes over the right shoulder (`SHOULDER`) with the aim in the
  middle of the screen, and the mouse, the right stick or the thumb looks round with it, up and down too. The cursor is captured; where a
  browser refuses, the mouse still turns the view and the screen's edge turns it on. A page, a duel or another window gives the cursor back.
  A draw begun with the cursor on a foe turns the view to that foe. Robots call `begin()` with no hand and keep their own `aim`.
- **The hit.** A mark on the aim (bone, gold for the head, red for a kill), a shove along the arrow's way (`SHOVE`) and a moment's reel
  (`REEL`), both by the strength of the draw. Not under a roof.
- **Arrows in a body.** Up to four stand in a figure, on the nearest bone. They lie on the ground when it dies there, and come back to the
  bag when it is beaten in a duel. Arrows that can be picked up have a small gold light over them.
- **Things that react.** At every step of a hero's shot the land's `play` (land/play.gd: pots, lanterns, barrels, balls) is asked
  `struck(at, dir, power)`; true ends the flight there and the arrow drops at its foot (`_struck`). Nothing is asked while `play` is null.
- **A bow and arrows for everyone.** The draw takes up the strongest bow in the bag when none is worn. A save with a bow and fewer than 20
  arrows has its quiver filled to 20, one time (flag `quiver`). The smith sells ten for 20 garlic (GOODS).
- Sounds `bow_draw` and `bow_loose` (`tools/audio/sfx_fx.py`); the effects folder is now at 299.5 of 300 KB.

Checked in `shots` (rows `taken_up` to `quiver`, with real mouse events); picture: `--shots-show=hand`.

## Bows

Rows of `items.json` `ranged`. The trick wants a full draw and an aim of the player's own; a half draw is a plain arrow. In a duel only
`power`, `shots` and the trick count (next section).

| Bow | Power, draw, speed | At full draw | Where from |
|---|---|---|---|
| Reed Bow | 2.2, 0.85 s, 42 | nothing | left for every hero who owns no bow once the first fight is over, with 20 arrows; Fletching 1 |
| Hunter's Bow | 3.2, 1.0 s, 48 | nothing | smith, Fletching 15, outlaws, Isolde |
| Three-Crow Bow | 2.8, 1.0 s, 46 | one arrow leaves as three, each 0.45 of the shot | smith, Fletching 20 |
| Bell-Ringer's Bow | 2.6, 0.9 s, 44 | rings where it lands: foes within 20 units that are not hunting go and look for 7 s, their backs turned | bellmen, bell wraiths, Fletching 24 |
| Lantern Bow | 3.2, 1.15 s, 44 | whoever is hit, or within 2.8 units, burns for 0.6 of the shot over 4 s | Pyre Guards, tenders |
| Changeling Bow | 3.4, 1.1 s, 52 | hero and foe change places (within 34 units, both feet on the ground); the foe loses sight of the hero | Ruin Seers, Ruin Keepers |
| Heron Longbow | 5.0, 1.7 s, 74 | goes through two foes, a quarter weaker after each | Fletching 32 |

The tricks are `overworld_bows.gd`, loaded when the first such arrow is loosed. A new bow is a row (`power`, `draw`, `speed`, `drop`,
`trick`, `desc`, `wood`, `limbs`, `charm`), a line in `rig.json` `ranged`, `hero_look`, an icon and a source; a new trick is a branch there.
Bows take no rank from fusing at the smith and no edge (agreed with the weapon looks thread, 28 Dec).

## In a duel

A duel has no draw to hold, so there the trick wakes **when the arrow breaks a blow** (or a chant or a hex, in a group). A shot at a foe
that stands is a plain arrow with a plain arrow's harm, as before. Shares are of that plain harm (7 x `power` x the archery skill):

| Bow | When its arrow breaks a blow |
|---|---|
| Three-Crow | the two spare crows do 0.45 each, to the foes at the side first |
| Heron Longbow | 0.75 to the foe, 0.56 to the one behind it |
| Lantern | 0.5 to the foe, which burns 2 s as from an ember blade, 0.4 to every other |
| Bell-Ringer's | the foe looks round for 1.2 s instead of 0.9, and those not yet winding up wait 1.2 s longer |
| Changeling | the blow lands on its own side: 0.9 to a foe beside it, or to itself when it is alone |

A hint says so once, in the first fight with such a bow after the one that teaches the sidearm. Rules and numbers are `duel_bows.gd` (the east's pack; loaded at the first such shot).

The bow comes up in the hero's hands for the shot (its own model, string and arrow) and a throwing knife tumbles to the foe:
`duel_ranged_look.gd`, looks alone, made as a fight begins with a sidearm in the bag. Picture: `--autoplay=idle --wild=bandit
--equip=reed_bow --sidearm-show` holds shot after shot, drawn and just loosed. No trick does the foe faced more harm than a plain
arrow would, so with 3 to 5 shots a fight a boss is as hard as before. Measured with `--botshoot --botmiss=0.25`, four seeds each, against
the Grey Heron, the Abbess, Big Gaz and the King: all won with every bow, the fights 0 to 25% shorter than with the Hunter's Bow for the
first (the weakest), 0 to 12% for the rest. A bow's arrow is also seen in the air in every duel now, one foe or several.

## Foes

Archers (`"ranged": "archer"` in `foes.json`), casters (`"caster"`) and, when the hero stands where a blade cannot reach, everyone
who is hunting (a stone). `FOE` in the script has each one's share of the foe's blow, speed, fall, warning and reach. Each shot has a
warning (the lit figure and the sound), at least 0.7 s after anyone else's, and only along a clear line. A dash, a step aside, a trunk
or a wall answers it; armour can glance it. Spells lean after the hero for a second. Not in the first fight of a save, inside one's
own camp, in Howarth's lantern light or in a race, and never from the foes of a calmed region.

A foe that is hit, and those within 9 units of it, hunt the hero for 14 s at 8.8 units a second (the hero runs at 9.5).

## Into the duel, and out of it

- Wounds on both sides are where the duel starts (`in_duel`). The hero begins with a tenth of their health at the least.
- Out of a fight the hero mends after 6 s with nobody hunting; a foe is whole again once it has calmed down.
- A foe killed on the land pays as a duel's kill does, into Archery.
- Shot down on the land is a duel lost: the hearth in Ballusbag.
- **Slip away** (X, or the plate under the hero's): Agility as high as the highest foe's level, and 2 more for each foe beyond the
  first. It costs a dodge; a blow about to land finds the hero's back at 0.6 of its weight. The foes keep the health they had, stand for
  1.6 s, then hunt for 18 s; caught, the duel goes on with both sides' wounds. Only from the land's own foes: not the
  tower, the halls, quest foes, bosses or other players.

In a duel, bow shots are arrows in flight too. A foe's leaves 0.2 s before its blow lands (`duel_fx.gd` `FLIGHT`): the picture only,
no window has moved.

## Looking at it

`node tools/check.js shots`, or `--probe "--autoplay=gather --shots-test --shots-show=draw"` (`bows`, `foes`, `cast`, `slip`), which holds each
moment still for three seconds. The rules alone run in seconds with a native Godot:
`godot --headless --path game --fixed-fps 60 --disable-render-loop -- --autoplay=gather --shots-test`.

## How a bow looks

Each bow is a model of its own, `models/wpn_<bow>.glb`, made by `tools/land_blades.py` with its tips where `overworld_shots.gd` `_limb`
puts the string's ends (from the row's `limbs`: change them and run the tool again). `bow_models.gd` (the east's pack) puts it in place of
the plain bow of tubes that `_hold` draws, once `_hold` calls its `put(node, made)` after the plain bow and its charm are up.
`wpn_throwing_knives.glb` is one knife, not drawn in the game yet.

## Under a roof

`roof_shots.gd` (the east's pack) is the land's script with other walls and gentler rules, for the tower and the halls. The HUD holds
it (`world_hud.gd` `roof`), since both scenes share the HUD: neither `world.gd` nor `dungeon.gd` knows of it.

- **An arrow wounds and never kills, either way.** A foe keeps at least 60% of its health (`FOE_KEEPS`), the hero at least 40%
  (`HERO_KEEPS`). Everyone is still beaten in a duel, so what a hall counts (who fell, in what order, a door's skill) cannot be done
  from afar. The wounds of both sides go into the duel.
- **Arrows touch no piece**, a shut door stops them, a guardian shrugs them off, and in a hall only a foe in the hero's own room can be
  hurt. The Changeling, Bell-Ringer's and Lantern bows do no trick indoors; the Three-Crow and Heron bows do.
- **Nobody shoots first.** A foe that is hit comes for the hero; an archer or a caster shoots as it comes. One that stands on a beam, or
  that is there to be met alone, stays where it is.

Check `roof` (`roof_bot.gd`, `--roof-test`, with `--hall=<id> --hall-floor=N` for a hall): it shoots at every foe, piece and shut door
of every room and compares all that the hall counts before and after. `--roof-test --roof-show` holds a drawn bow for a picture.

## The archery ground

The Ballusbag Butts (`Land.BUTTS`, `game/scripts/butts.gd`, `game/data/quests_butts.json`, both in the east's pack) is a field west of
the tower road, across from the Proving Ground, where the straw targets talk. Every tier has it. The script is loaded the first time a
hero comes within 90 m, and draws nothing when they are further off than that.

- **A round** is started at the white line: six lent arrows, 45 seconds, any bow. It ends when the last arrow has landed or the
  time is up; stepping over the line, a duel or walking off calls it off. The lent arrows go back in every case, so a round neither
  costs nor earns arrows. Foes leave the hero alone during one (the `racing` mark of the fell race).
- **Rings** pay 10, 6, 3 and 1, times one for the two at 14 m, two for Nigel at 22 m (he swings, and gets in the way of what is behind
  him) and three for Aunt Pat at 32 m. The bell at 41 m pays 25. Hitting Gerald, who is the referee, costs 5. A spell scores nothing.
- **Prizes** for the best score, once each: 40, 75 and 110 points for 60, 150 and 400 garlic (`PRIZES`). The best is in the save's `butts`.
- **The board** by the line (`butts_board.gd`) lists the best scores: the straw folk's own, the hero's (a red bar) and other players'. It
  shares them as the fell races' board does its times (`docs/NABS.md`, "The times board"), with no server of ours: the best score goes
  as `y` in the one message a player leaves with the relays (`online.gd` `post_times`), and the 30 best heard are kept in the save
  (`butts.heard`). A score over 180, more than six arrows can make, is left off; otherwise a stranger's word is taken. Builds before
  this one pass over `y`. Check `butts-board` (the local relay only); picture `--butts-board=show`.
- **Quests**: "Point End First" (score 40), "The Brother-in-Law" (hit Nigel three times in a round), "Airmail" (shoot Gerald's letter into
  the letterbox at 44 m, then a choice) and "The Turnip" (shoot it off his head; the Three-Crow Bow). They are offered after the first
  stair, as the east's are (`quests.gd` `road()`). The three shots are steps of kind `feat`.
- Gerald and Maureen are places of `land.gd` of type `butts`, which `butts.gd` turns into people; that way the guide and the map know them.

Check `butts` (`butts_bot.gd`, `--autoplay=gather --shots-test --butts`); pictures: `--butts-show=line|round|turnip|gerald|maureen|far`.

An arrow's fall no longer depends on the frame rate: each frame's step holds half of that frame's fall (`_fly`). Before, at five
frames a second an arrow came down 0.3 m lower at 14 m than at sixty.

## Other players

Another player's bow and shots are seen and do nothing: they hurt nobody, set off no trick and cannot be picked up. They travel in the
state message (`overworld_remote.gd`): `dr` while a bow is drawn, and `sh`, up to four shots since the last message, each
`[kind, x, y, z, vx, vy, vz, fall, element]`. A shot is told at once. Older builds pass over both keys. `theirs` in
`overworld_shots.gd` checks every value, because it comes over a public relay. The foes are each player's own, so an arrow may fly past
a foe that only you see. Only on the land; picture: `--shots-show=others`.

## What a shot costs to draw

Every circle or polygon on a canvas is a draw call of its own, so the strokes, bars and seals are gathered (`_disc`, `_box`, `_ring`,
`_fan`) and drawn in one (`_flush`). On the phone tier a spell's model is its ball alone; the stroke over it has the tail. A spell in the
air was 22 draws and is 2. `--soak=survey --survey-only=ruins --survey-dump` prints a stop's draws split into scene, shadows and screen.
