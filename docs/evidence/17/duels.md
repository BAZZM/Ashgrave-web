# Late-boss comparisons · Playtest 17

These are seeded, isolated tick-mode trials on Windows. The [probe](../../../tools/review_bosses.py) uses separate profiles, fixed 60 FPS timing and preset gear. [All 25 rows](bosses.jsonl) include a duplicate Usurper fixture to check repeatability. Twenty wins and four defeats across 24 distinct combinations describe one seed, not player win probabilities.

At level 35 the bot lost both throne variants on fresh and average gear. With average gear it won at 40 using both flasks. At level 46, moving from average to strong gear reduced the Regent time from 55.5 to 46.6 seconds. The Precentor fell in all eight configurations. The two throne variants share attack definitions. Sample more seeds before inferring any balance recommendation.

An initial default-mode run and retry differed at the same nominal seed (Usurper 42.8 and 60.44 seconds). Seeding alone did not control hit-stop and timing. The final temporary probe uses the game's opt-in tick mode, aligns timing to simulation frames and resets random state after the outfit wait. Two independent level 46 average Usurper samples then matched across all recorded fields. This is a reproducibility check for that fixture, not a guarantee across platforms. Default campaign play remains unchanged.

## Fight duration in combat seconds

Each cell shows result, duration and flasks used. All use seed 1 and a target miss probability of 0.1. See [review tools](../../REVIEW_TOOLS.md) for controls, presets and limitations.

| Level | Equipment | Regent | Usurper | Precentor |
| --- | --- | --- | --- | --- |
| 35 | fresh | Loss · 14.7s · 0 | Loss · 14.7s · 0 | Win · 44.8s · 0 |
| 35 | average | Loss · 39.5s · 2 | Loss · 39.5s · 2 | Win · 44.8s · 0 |
| 40 | average | Win · 49.5s · 2 | Win · 49.5s · 2 | Win · 37.5s · 0 |
| 46 | fresh | Win · 55.5s · 2 | Win · 55.5s · 2 | Win · 37.5s · 0 |
| 46 | average | Win · 55.5s · 0 | Win · 55.5s · 2 | Win · 37.5s · 0 |
| 46 | strong | Win · 46.6s · 0 | Win · 46.6s · 0 | Win · 31.5s · 0 |
| 50 | average | Win · 50.7s · 0 | Win · 50.7s · 0 | Win · 36.2s · 0 |
| 50 | strong | Win · 46.6s · 0 | Win · 46.6s · 0 | Win · 30.7s · 0 |
