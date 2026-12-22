# Dungeons: the Under-Halls

Creative direction for the dungeon layer (22 Dec 2026, owner's ask: "a dungeon layer that maintains the feel of
the combat and leverages existing mechanics and transforms them so that the player can have immersive puzzles,
balancing logs"). Names here are working names: the owner decides names and story after the looks
(`docs/DECISIONS.md`, 22 Dec). The technical contract at the end is written by the lane that builds the core.

## The idea in one line

Under the land are hidden training halls of the old shinobi houses, sealed with paper charms. A hall is not
solved with new buttons: **every puzzle is one of the fight's own verbs, used on the room instead of on a foe.**

## Pillars

1. **The fight's verbs are the keys.** The four swipe directions, the parry window, the dodge, the held block, the
   deflect, the blade-lock mash, the execution, the spare, the weapon's element, posture. A player who is good at
   duels is already good at halls, and a hall makes them better at duels.
2. **Fights stay duels.** A room may change a duel's rules (a "room law") but the duel is the same duel, with the
   same camera, tells and timings. No second combat system.
3. **Read the room, not a text box.** The answer is drawn in the world: brush strokes on a door, the order
   lanterns gutter in, the stance of a statue, the combo the last foe used. No riddles in prose, no inventory
   puzzles, no pixel hunting.
4. **Skills open side ways, never the main way.** Anyone can finish a hall. Agility, Mining, Woodcutting,
   Fishing and Smithing open shortcuts and vaults with the better loot.
5. **Failing costs and teaches.** A fall drops you to the under-floor and a fight, a wrong seal wakes an ambush,
   a slow run lets the lantern burn down. Nothing sends you back to the door.
6. **Short and whole.** A hall is 15 to 25 minutes, three floors, one idea taught, tested, twisted, then used by
   its boss.

## How it sits beside the Tower

The Tower is the climb: pure fights, tiers, boons, a run you repeat. Halls are the descent: hand-made rooms, a
puzzle idea each, finished once for the story reward and repeated for mastery seals. They share foes, duel rules,
gear and the tower's interior way of building rooms in code. They do not share saves or boons.

## The puzzle kit

Each piece is a small script with data in `game/data/dungeons.json`. "Verb" is the combat skill it reuses.

| Piece | Verb | What the player does |
|---|---|---|
| **Balance log** | posture, dodge | Cross a log or beam over a drop. A balance bar (the posture bar, turned on its side) drifts; gusts and swinging weights are telegraphed like a foe's tell and answered by leaning against them in the window. Agility widens the window and slows the drift. Fall: the under-floor. |
| **Beam duel** (room law) | parry | A foe meets you mid-log. No dodge, and a posture break means a fall instead of an opening, for either fighter. |
| **Sign lock** | swipe directions | A sealed door shows 3 to 6 brush strokes. Cut them in order. The order is hidden in the room: lantern order, statue stances, or the combo of the foe that guards it. |
| **Deflect target** | deflect | A statue looses bolts. Deflect them (the swipe that returns an archer's arrow) from the right spot so they strike a gong or burn a charm. |
| **Lantern line** | element | Carry flame on the blade from a lit lantern to dark ones before it gutters, in the order the room shows. Frost on a blade stills water to walk on; each weapon element has one use. |
| **Weight plate** | chase, spare | Foes chase. Lure one onto a plate, or win the duel on it. A spared foe will stand on a plate for you; a killed one cannot. |
| **Counterweight gate** | blade lock | A portcullis is a clash against a weight: mash to lift it, as in a blade lock. Lost: it drops and something heard it. |
| **Bell order** | execution, target switch | A pack fight where the bells above each foe show the order they must fall in. Wrong order: they rise once. |
| **Dark room** (room law) | hearing the tell | The lantern is out. Tells are a sound and a thin ink line. |
| **Gather keys** | skills | A cracked wall to mine, a root curtain to cut, a key to fish from the sump, two key halves to join at the hall's forge. Always the side way. |
| **Falling floor** | sprint, agility | Paper floor that tears behind you. Run it without stopping. |
| **Ink shadow** (stretch) | everything | Your own shadow fights with the moves you used in the last duel. Win by doing what you did not. |

More room laws, all made from numbers the duel already has: Narrow (no dodge), Wind (posture leaks), Oath (no
flasks, better loot), Sealed (only the right element cuts), Quiet (a blocked hit is free but a missed parry wakes
the next room).

## The first three halls

| Hall | Region | Idea | For |
|---|---|---|---|
| **Hall of Still Water** | the Delf | balance logs, beam duels, counterweight gates | the early game, Blade 4+ |
| **Lantern Vault** | the forest | deflect targets, lantern lines, dark rooms | the mid game |
| **Paper Keep** | the ruins | sign locks, bell order, the ink shadow | the late game |

Each: three floors of five to seven rooms, a shrine (rest and checkpoint) per floor, one elite as gatekeeper, a
boss that fights with the hall's idea, one skill vault per floor.

## Rewards and return

- First clear: a hall-only weapon or armour piece on the existing tier ladder, garlic, and a keepsake.
- Mastery seals per hall: under par time, no falls, no flasks, every vault. Seals give cosmetic marks only.
- A returning hall picks one extra room law, so a second run is not the first.
- Clans are not needed for halls. A later link (clan trials, raids on a hall) stays open.

## Balance logs (the other kind)

Tuning is done from records, not guesses:

- The hall bot (`--autoplay=dungeon`) plays every hall and prints one line per room: time, damage taken, falls,
  tries, flasks, and for each puzzle its windows and margins. `tools/dungeon_log.js` gathers them into a table.
- A human run keeps the same record in the save; the pause menu can copy it out, so a playtest gives numbers.
- Targets to tune to: a room 1 to 3 minutes, a hall 15 to 25, first-try pass rate of a taught puzzle about 70%,
  of its twist about 40%, no more than one flask a floor for a player at the hall's level.

## Look

Medieval Ninja Magic: timber and paper halls under stone, lantern amber on indigo, spirit jade only where
something is magic (seals, charms, the shadow). Ink outlines and flat tones as everywhere else. Built in code
from the tower's kit and `Mats`; nothing needs the editor.

## Rules for the build

- New scripts only (`dungeon*.gd`), loaded with `load()` when a hall is entered. Nothing at the start of the
  game grows. No `class_name`. Materials from `Mats`.
- Content in `game/data/dungeons.json`, read through `Content`; save under one new key in `Run`, which only grows.
- Desktop first; the phone tier must load and play a hall inside the tower's draw and memory limits.
- The land's solid shapes, ledges and jumping belong to the world physics work. A hall keeps its own floors and
  takes shared movement pieces from there when they exist rather than copying them.
- The tower's colours are being re-themed elsewhere: do not edit `world.gd`, `tiers.gd` or `look.gd` tables.

## Technical contract

(Written by the core lane: scene entry, room and piece data format, the piece interface, room laws, bot lines.)
