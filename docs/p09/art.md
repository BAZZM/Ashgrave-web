# Playtest 09: characters

Pictures: `docs/evidence/09/art-before-*.png` and `art-after-*.png`, same cameras. The duel pictures are the same scene but not the same instant: the fight runs by itself.

## What was weak in Playtest 08

- All six ranks wore the same grey shorts, knees and tan shoes. Rank 45 looked like rank 25, and 90 like 70.
- The shoulders were rigid red boxes, and in a duel their ribbons stuck out straight. Every cape had one outline.
- The land and the duel show the Heir from behind, where least had changed.
- Boss trophies were too small to notice.
- In stances and cuts the head followed the spine down, so the eyes looked at the floor.
- The bandit wore navy in a navy arena. Gravemaul's red spikes and feather cape looked like plastic.

## What changed

| Combat | Rank | What it wears now |
|---|---|---|
| 1 | Ashen Blade | torn half cape over one shoulder, scorched tunic, strapped boots |
| 10 | Veiled Scout | moss hood and split travelling cape, leather yoke, brown boots |
| 25 | Knife Bearer | night-green coat closed to one side, a strap of knives across the back |
| 45 | Blacksteel | no cape cloth to speak of: steel shoulders, a plated spine, a steel brow |
| 70 | Exiled Noble | long wine coat with a gold edge, high collar, the house's crest |
| 90 | Hollow Assassin | black feathers, a coat in strips, the crest torn, a low broken crown |

- The pieces are made by `tools/hollow.py` (`--check` verifies them). Run it after `tools/nightfall.py`, then `node tools/low_figures.mjs` for the phone copies.
- The duelist's and warden's sets have long skirts in place of shorts, and take on the rank's shoulders.
- The six trophies are larger and hang where they are seen: teeth across the chest, a mask and a bell at the belt, blades on the back.
- In a duel the Heir and his foes stand partly side-on (`rig_clips.gd`, `STANCES`), and the head stays turned to the foe (`mj_figure.gd`, `_gaze`).
- The bandit wears stolen brown with a sack and a looted scarf. Gravemaul carries grave boards and a headstone on his back.
- Rank 90 is called Hollow Assassin; it was Last Heir. No stats, ids or saves changed.

## What I chose not to do

- No new attack clips. The cuts, their timing and their contact points are those of 08; only the stance, the head and the cloth changed.
- The other guardians, the farmer and the remaining foes are as they were. The guardians were already strong; the poacher and the thrall are the plainest that remain.
- Tier IV and V sets keep their own silhouettes and get no rank shoulders.
- The pieces of 08 that nothing wears now (`night_ash`, `night_house`, `night_reed`, `hollow_*`, some `mantle_ash_*`) are still in `models/`.
