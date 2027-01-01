# Playtest 11: characters

Pictures: `docs/evidence/11/`, before and after from the same camera. More in the project files, `playtest-11/art/`. This finishes what `docs/p09/art.md` left open. Art adds no stats, and no rule or clock changed.

| | What | Where |
|---|---|---|
| F1 | A duel's foe with a big weapon holds it in both hands, winds up in the direction its tell names, and comes back slowly | `rig_clips.gd` `HAFTS`, `HEAVY`, `SHIELDED`; `rig_visual.gd` `_two` |
| F2 | Rank 90: the torn crest is on a stiff flap over the sword shoulder, and larger and in bone on the back. No aura at the card table | `tools/hollow.py` `banner`, `hollow_assassin`; `seated.gd` |
| F3 | Rank marks at the nape over every set that keeps its own shoulders | `tools/hollow.py` `marks`; `heir_lineage.gd` |
| F4 | At the table the Heir sits a little higher and further back, so the cape hangs clear of the stool | `seated.gd` `sits` |
| F5 | The thrall wears half a broken neck-stock with its chain; the poacher a pelt and two hares | `tools/hollow.py` `foes` |
| F6 | The six ranks in the phone's lighter pieces, standing and running. Only rank 90's bright cape lining needed changing | `tools/low_figures.mjs` |

## Foes with big weapons

- Greatsword grip: gravemaul, kanabo, nodachi, boulder club, giant shears. Pole grip: pole axe, naginata, staffs, crook, glassblower's pipe, ladle.
- Keeper, elite 2, Dashi and Gaz have a shield on the other arm and keep the one-handed swings.
- The drawn foe steps to the hero by the weapon's own reach, and may step half a pace back. The rules' positions are untouched.
- Distance from the weapon's line to the middle of the body at contact, one run each (0.45 or less touches):

| | Left | Over | Thrust |
|---|---|---|---|
| Gravemaul before | 0.44 | 0.72 | 0.93 |
| Gravemaul after | 0.36 | 0.22 | 0.20 |
| Pyre Guard after | 0.49 | 0.36 | 0.09 |
| Hollow Regent after | 0.61 | 0.60 | 0.36 |

Right-hand cuts after: 0.59 for both the Pyre Guard and the Regent. Gravemaul's right-hand cut, heavy overhead and slam read about 0.9 both before and after; why is not established.

## To see it again

- `python3 tools/contact_shots.py --out=DIR --only=longsword --blows=stand,fL,fR,fO,fT "--args=--kind=guardian --floor=3"`
- `--looktest=proof-line --rig --proof-figs=guardian3 --proof-times=8 --proof-cut=foeO` (`foeL`, `foeR`, `foeT`, `foeS`)
- `python3 tools/lantern/look.py DIR --only=ranks`

## Still wrong

- The Regent's side and overhead blows pass 0.6 m from the body's middle, and the Pyre Guard's right-hand cut nearly as far. A leaping slam still lands short.
- From the side, the stool's red rim shows through the long coats. The table's own camera does not see it.
- On the Fox set the mask's red ribbons lie over the rank mark. The Wickkeeper's set has no mark: its basket is there.
- Rank marks are seen from behind only.
- The thrall's stock is stiff and sinks into a raised arm.

## Checks (1 January 2027)

rig, rig-cycle, pin-figures, pin-scenes, duel-win, duel-fit, duel-pack and budget all passed; no pin was changed. Phone video memory: tower 16.6 MB (limit 17), quarry 19.0 MB (limit 20).
