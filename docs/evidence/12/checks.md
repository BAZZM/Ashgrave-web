# Playtest 12 · selected Windows logs

Muted headless Chrome. Memory samples can precede final costume assembly. A safe 844×390 browser at DPR 2 is a proxy for a phone. No physical phone was tested.

~~~text
boot12.log
None 0 55 [] ['Godot Engine v4.5.2.stable.official.6ce3de25a - https://godotengine.org', '']
build30-fresh.json 0 47 [] ['Godot Engine v4.5.2.stable.official.6ce3de25a - https://godotengine.org', '']

ledgerfinal.log
PASS live lock respected, abandoned lock recovered, 3 clients, 40 holds, one winner per round
CASE PASS ledger-host-return | recovered host account replayed, retained until heard and paid to a waiting guest once
CASE PASS ledger-once | a round is staked once and paid once; nothing can be staked that is not there; a guest's bet waits for its host and is settled once, or ends as a fold after 7 days
CASE PASS ledger-two-windows | a loss in one window is not undone by the other's save, nor a win; what the other window spent meanwhile is owed; a round is closed by one of them only
CASE PASS ledger-saves | new hero, save without a ledger, save without its book and a broken book all start whole; an old save from before the first sitting put back by hand gives 40 (40 when it knows the ledger)
CASE PASS ledger-no-pack | 4 hands cut at every write, 60 cuts, the game started twice without the house's pack: 44 wait with the stake out of the purse, cannot be staked again, and are paid once when the pack is here; a spin and a guest's seat do not wait
CASE PASS ledger-no-pack | hands 1-4 cut at every write, 77 cuts, 61 wait for the pack
CASE PASS ledger-no-pack | hands 5-8 cut at every write, 84 cuts, 68 wait for the pack
PASS focused in 46.2s, 12 hands, 221 cuts

paths.log
MOON_PATHS attacks=1458 failures=0

ring12.log
PASS  bonsai       102s  the last bonsai: only a true code is read, one code gives everybody one order, a beaten boss is a leaf however it ended, three leaves make a spar of twelve, and nothing in the save moves but his own page
PASS  moon          85s  Cut the Moon: one earned leaf, a false reflection, an adaptive retry and no farmable rewards
        ok  moon_locked ok=true
        ok  moon_button ok=true
        ok  moon_up ok=true
        ok  moon_lie ok=true
        ok  moon_teach ok=true
        ok  moon_free ok=true moved=[]
ok: 2/2 passed in 187s

size.log
PASS  budget         1s  download size (gzip) per tier and, at fixed stops at 817x645 Full (desktop tier) and a phone-shaped Safe page (phone tier), malloc in use, video memory and draw calls under the limits in docs/PERF_BUDGET.md
        ok  download, the core pack game_a0638921ce.wasm (gzip): 2.72 MB (limit 2.75)
        ok  fetched in the background, the east land's far places east_96b25c89d2.wasm (gzip): 0.349 MB (limit 0.35)
        ok  streamed later, the Lantern House lantern_9141126ab7.wasm (gzip): 0.0409 MB (limit 0.047)
ok: 1/1 passed in 1s

Playtest 11
SURVEY note title: figures still dressing after 20 s
SURVEY note tower: figures still dressing after 20 s
tower phase=tower 16854238 bytes = 16.073 MiB
SURVEY note title: figures still dressing after 20 s
SURVEY note duel-solo: figures still dressing after 20 s
SURVEY note duel-solo: the first fight was over before the reading
SURVEY note tower: figures still dressing after 20 s
duel phase=tower 17104498 bytes = 16.312 MiB
SURVEY note title: figures still dressing after 20 s
SURVEY note land-quarry: figures still dressing after 20 s
quarry-clean phase=land-quarry 19165664 bytes = 18.278 MiB
PASS  pvp-tick      84s  two players duel under tick combat: attacks carry their landing tick and the defender decides them on it
13 attacks sent with a landing tick, 13 defended on it; shown ticks 8,9,5,11,6,12,9,3,3,3,4,3,8; decided (ticks after the landing tick) 0,0,0,0,0,0,0,3,3,5,7,11
[B 23s] PVPTICK res hit at=213 lands=202 wall=214
[B 26s] PVPTICK res hit at=238 lands=231 wall=240
[B 29s] PVPTICK res hit at=269 lands=266 wall=271
[A 37s] PVPTICK res hit at=342 lands=342 wall=344
[A 40s] PVPTICK res hit at=367 lands=367 wall=371
[A 43s] PVPTICK res hit at=402 lands=402 wall=403
[B 49s] PVPTICK res hit at=468 lands=463 wall=468
[B 52s] PVPTICK res hit at=498 lands=498 wall=499
[B 55s] PVPTICK res hit at=525 lands=522 wall=526
[A 61s] PVPTICK res hit at=586 lands=586 wall=587
[A 64s] PVPTICK res hit at=612 lands=612 wall=616
[A 67s] PVPTICK res hit at=643 lands=643 wall=644
Recorded wall minus landing, median 4.0 ticks, worst 12 (12 readings)

Playtest 12
SURVEY note title: figures still dressing after 20 s
SURVEY note tower: figures still dressing after 20 s
tower phase=tower 16804462 bytes = 16.026 MiB
SURVEY note title: figures still dressing after 20 s
SURVEY note duel-solo: figures still dressing after 20 s
SURVEY note duel-solo: the first fight was over before the reading
SURVEY note tower: figures still dressing after 20 s
duel phase=tower 17429286 bytes = 16.622 MiB
SURVEY note title: figures still dressing after 20 s
SURVEY note land-quarry: figures still dressing after 20 s
quarry-clean phase=land-quarry 19553862 bytes = 18.648 MiB
PASS  pvp-tick      71s  two players duel under tick combat: attacks carry their landing tick and the defender decides them on it
12 attacks sent with a landing tick, 12 defended on it; shown ticks 3,3,3,7,9,3,3,6,6,6,8,3; decided (ticks after the landing tick) -1,0,0,1,5,6
[B 26s] PVPTICK res parried at=240 lands=236 wall=245
[B 28s] PVPTICK res hit at=266 lands=261 wall=267
[A 29s] PVPTICK res hit at=277 lands=271 wall=277
[A 38s] PVPTICK res hit at=369 lands=369 wall=371
[A 42s] PVPTICK res parried at=412 lands=411 wall=413
[A 46s] PVPTICK res parried at=439 lands=439 wall=445
[B 46s] PVPTICK res hit at=441 lands=441 wall=445
[B 49s] PVPTICK res parried at=474 lands=474 wall=479
[A 52s] PVPTICK res parried at=507 lands=507 wall=508
[B 56s] PVPTICK res hit at=537 lands=538 wall=542
[B 58s] PVPTICK res hit at=565 lands=564 wall=566
Recorded wall minus landing, median 4 ticks, worst 9 (11 readings)

~~~

## No-grant campaign runs

Plain and fumble started before packaging. Blade and the resumed run use 47af58e3. The probe acts through game controls and can take extra time to complete the current objective. Times are simulated seconds. The idle loss is intentional unless --lose=0 is supplied.

~~~text
fumble {'seed': '1', 'lose': '0', 'miss': '0.6', 'fumble': '1', 'blade': '1', 'minutes': '3'} t=195.5 pass=True xp=10.0 grants=nothing
PROBE t=1.0 TITLE: an empty save | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | []
PROBE t=2.6 BEGINS: the hero can walk | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean north-east toward Elder Maren, 9 m
PROBE t=13.2 STEP: a1_thirty_first:offered is done; next a1_thirty_first:0 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean north-west toward Brannoc the Smith, 30 m
PROBE t=27.0 STEP: a1_thirty_first:0 is done; next a1_thirty_first:1 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean south-east toward Sister Wren, 40 m
PROBE t=41.4 STEP: a1_thirty_first:1 is done; next a1_thirty_first:2 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean west toward Elder Maren, 15 m
PROBE t=54.0 STEP: a1_thirty_first:2 is done; next oath:offered | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers gather here: Elder Maren
PROBE t=65.3 STEP: oath:offered is done; next oath:0 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers lean north toward The Ashgrave, 230 m
PROBE t=66.4 FIRST BLADE: asked for in the scroll | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | First blade   /   North road   50 m north
PROBE t=73.4 FIGHT 1 begins foes=["Field Thrall"] lvl=2 gap=0.0 tutorial=true hp=115 plan=win at=-17.8,-29.6 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1
PROBE t=84.1 FIGHT 1 win time=10.2 hits=1 lost=9% parries=0(0 perfect) execs=0 garlic+32 mastery+111 drops=[] last_hit='' xp={ "blade": 1010, "guard": 120, "vitality": 350 } | garlic=62 flasks=1 combat=4 vit=5 blade=5 guard=1
PROBE t=87.2 FIRST BLADE: fought, the trail is back on the story | garlic=62 flasks=1 combat=4 vit=5 blade=5 guard=1 | The embers lean north-east toward The Ashgrave, 185 m
PROBE t=100.8 STEP: oath:0 is done; next oath:1 | garlic=62 flasks=1 combat=4 vit=5 blade=5 guard=1 | The embers lean south toward Broken altar, 510 m
PROBE t=131.5 FIGHT 2 begins foes=["Stone Brute", "Stone Brute"] lvl=12 gap=6.0 tutorial=false hp=120 plan=win at=129.5,-53.4 | garlic=62 flasks=1 combat=4 vit=5 blade=5 guard=1
PROBE t=141.3 FIGHT 2 lose time=9.4 hits=3 lost=133% parries=1(0 perfect) execs=0 garlic+0 mastery+48 drops=[] last_hit='thrust' xp={ "blade": 290, "guard": 400, "vitality": 1740 } | garlic=62 flasks=0 combat=7 vit=10 blade=7 guard=3
PROBE t=161.9 REST: the hearth, flasks 0 to 2 | garlic=62 flasks=2 combat=7 vit=10 blade=7 guard=3 | The embers lean north-east toward Broken altar, 300 m
PROBE t=164.8 REST: the hearth, flasks 2 to 2 | garlic=62 flasks=2 combat=7 vit=10 blade=7 guard=3 | The embers lean north-east toward Broken altar, 300 m
PROBE t=178.0 FIGHT 3 begins foes=["Stone Brute", "Stone Brute"] lvl=12 gap=3.0 tutorial=false hp=145 plan=win at=129.5,-53.3 | garlic=62 flasks=2 combat=7 vit=10 blade=7 guard=3
PROBE t=193.0 FIGHT 3 win time=14.6 hits=1 lost=42% parries=4(2 perfect) execs=2 garlic+106 mastery+565 drops=["Iron ore", "Iron rivets", "Warden\'s Plate", "Iron ore", "Ember ore", "Iron rivets"] last_hit='' xp={ "blade": 7340, "guard": 1800, "vitality": 1940 } | garlic=168 flasks=2 combat=14 vit=14 blade=19 guard=10
PROBE t=195.5 TIME: the time is up | garlic=168 flasks=2 combat=14 vit=14 blade=19 guard=10 | The embers lean north toward Broken altar, 115 m

plain {'seed': '1', 'minutes': '15'} t=922.1 pass=True xp=10.0 grants=nothing
PROBE t=1.0 TITLE: an empty save | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | []
PROBE t=2.6 BEGINS: the hero can walk | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean north-east toward Elder Maren, 9 m
PROBE t=13.2 STEP: a1_thirty_first:offered is done; next a1_thirty_first:0 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean north-west toward Brannoc the Smith, 30 m
PROBE t=27.0 STEP: a1_thirty_first:0 is done; next a1_thirty_first:1 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean south-east toward Sister Wren, 40 m
PROBE t=41.4 STEP: a1_thirty_first:1 is done; next a1_thirty_first:2 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean west toward Elder Maren, 15 m
PROBE t=54.0 STEP: a1_thirty_first:2 is done; next oath:offered | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers gather here: Elder Maren
PROBE t=65.3 STEP: oath:offered is done; next oath:0 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers lean north toward The Ashgrave, 230 m
PROBE t=81.9 STEP: oath:0 is done; next oath:1 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers lean south toward Broken altar, 510 m
PROBE t=111.9 FIGHT 1 begins foes=["Stone Brute"] lvl=12 gap=0.0 tutorial=true hp=115 plan=idle at=129.7,-53.5 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1
PROBE t=147.3 FIGHT 1 lose time=35.1 hits=7 lost=76% parries=0(0 perfect) execs=0 garlic+0 mastery+0 drops=[] last_hit='heavy' xp={ "blade": 0, "guard": 0, "vitality": 1010 } | garlic=30 flasks=1 combat=3 vit=8 blade=1 guard=1
PROBE t=167.9 REST: the hearth, flasks 1 to 2 | garlic=30 flasks=2 combat=3 vit=8 blade=1 guard=1 | The embers lean north-east toward Broken altar, 300 m
PROBE t=181.2 FIGHT 2 begins foes=["Stone Brute", "Stone Brute"] lvl=12 gap=7.0 tutorial=false hp=135 plan=win at=129.5,-53.4 | garlic=30 flasks=2 combat=3 vit=8 blade=1 guard=1
PROBE t=203.0 FIGHT 2 win time=21.6 hits=0 lost=0% parries=8(2 perfect) execs=2 garlic+114 mastery+568 drops=["Iron ore", "Iron ore x2"] last_hit='' xp={ "blade": 7360, "guard": 2900, "vitality": 1450 } | garlic=144 flasks=2 combat=13 vit=11 blade=18 guard=11
PROBE t=213.7 STEP: oath:1 is done; next oath:2 | garlic=144 flasks=2 combat=13 vit=11 blade=18 guard=11 | The embers lean south toward Elder Maren, 295 m
PROBE t=246.6 STEP: oath:2 is done; next a1_hand:0 | garlic=144 flasks=2 combat=15 vit=16 blade=18 guard=11 | The embers lean north-east toward Broken altar, 290 m
PROBE t=267.7 STEP: a1_hand:0 is done; next a1_hand:1 | garlic=144 flasks=2 combat=15 vit=16 blade=18 guard=11 | The embers lean south toward Elder Maren, 295 m
PROBE t=307.0 STEP: a1_hand:1 is done; next a1_stair:offered | garlic=144 flasks=2 combat=16 vit=18 blade=18 guard=11 | The embers gather here: Elder Maren
PROBE t=318.3 STEP: a1_stair:offered is done; next a1_stair:0 | garlic=144 flasks=2 combat=16 vit=18 blade=18 guard=11 | The embers lean north toward The Ashgrave, 230 m
PROBE t=340.2 STEP: a1_stair:0 is done; next a1_stair:1 | garlic=144 flasks=2 combat=16 vit=18 blade=18 guard=11 | ["The First Stair: Defeat the Cinder Warden"]
PROBE t=343.9 FIGHT 3 begins foes=["Ash Thrall"] lvl=6 gap=0.0 tutorial=false hp=185 plan=win at=0.6,-8.5 | garlic=144 flasks=2 combat=16 vit=18 blade=18 guard=11
PROBE t=355.3 FIGHT 3 win time=10.8 hits=0 lost=0% parries=2(0 perfect) execs=0 garlic+50 mastery+190 drops=[] last_hit='' xp={ "blade": 1660, "guard": 700, "vitality": 440 } | garlic=194 flasks=2 combat=17 vit=19 blade=20 guard=12
PROBE t=375.4 STEP: a1_stair:1 is done; next a1_stair:2 | garlic=322 flasks=2 combat=19 vit=20 blade=22 guard=14 | ["The First Stair: Tell Maren what you found"]
PROBE t=424.7 STEP: a1_stair:2 is done; next a2_flood:offered | garlic=472 flasks=2 combat=20 vit=21 blade=24 guard=14 | The embers lean east toward Sister Wren, 20 m
PROBE t=440.7 STEP: a2_flood:offered is done; next a2_flood:0 | garlic=472 flasks=2 combat=20 vit=21 blade=24 guard=14 | The embers lean west toward The Ashgrave, 250 m
PROBE t=465.4 STEP: a2_flood:0 is done; next a2_flood:1 | garlic=472 flasks=2 combat=20 vit=21 blade=24 guard=14 | ["Drowned Crown: Defeat the Ashbound Duelist"]
PROBE t=507.0 STEP: a2_flood:1 is done; next a2_ending:0 | garlic=768 flasks=2 combat=22 vit=23 blade=27 guard=17 | ["No Ending: Take the Duelist\'s words to Maren", "Drowned Crown: Return to Sister Wren"]
PROBE t=591.5 STEP: a2_ending:0 is done; next a2_flood:2 | garlic=958 flasks=2 combat=24 vit=24 blade=29 guard=19 | The embers lean east toward Sister Wren, 20 m
PROBE t=607.8 STEP: a2_flood:2 is done; next a2_mark:offered | garlic=1038 flasks=2 combat=24 vit=24 blade=29 guard=19 | Ask Brannoc about The Cold Forge   /   40 m west
PROBE t=621.7 STEP: moved on: forge:0 | garlic=1038 flasks=2 combat=24 vit=24 blade=29 guard=19 | Mine copper ore (0/4)   /   115 m east
PROBE t=646.3 GATHER: copper_ore 0 to 4 in 25 s | garlic=1038 flasks=2 combat=24 vit=24 blade=29 guard=19 | Cut oak logs (0/2)   /   195 m south
PROBE t=676.7 GATHER: oak_log 0 to 2 in 30 s | garlic=1100 flasks=2 combat=25 vit=25 blade=30 guard=19 | Bring Brannoc 4 copper, 2 oak   /   80 m south-west
PROBE t=689.9 STEP: moved on: forge:done | garlic=1140 flasks=2 combat=25 vit=25 blade=30 guard=19 | Ask Brannoc about What Walks South
PROBE t=700.4 STEP: moved on: a1_bone:0 | garlic=1140 flasks=2 combat=25 vit=25 blade=30 guard=19 | Hunt Field Thralls for bones (0/2)   /   30 m north-east
PROBE t=728.2 GATHER: bone 0 to 2 in 28 s | garlic=1193 flasks=2 combat=26 vit=25 blade=31 guard=21 | Bring Brannoc 2 old bones   /   55 m south-east
PROBE t=744.1 STEP: moved on: a1_bone:done | garlic=1233 flasks=2 combat=26 vit=25 blade=31 guard=21 | Ask Brannoc about The Maker's Mark
PROBE t=758.2 STEP: a2_mark:offered is done; next a2_mark:0 | garlic=1233 flasks=2 combat=26 vit=25 blade=31 guard=21 | The embers lean north-east toward The Ashgrave, 215 m
PROBE t=781.5 STEP: a2_mark:0 is done; next a2_mark:1 | garlic=1233 flasks=2 combat=26 vit=25 blade=31 guard=21 | ["The Maker\'s Mark: Defeat the Gravemaul"]
PROBE t=801.5 FIGHT 12 begins foes=["Gravemaul"] lvl=14 gap=0.0 tutorial=false hp=220 plan=win at=-0.5,-37.5 | garlic=1343 flasks=2 combat=26 vit=25 blade=32 guard=22
PROBE t=825.9 FIGHT 12 win time=23.8 hits=1 lost=29% parries=1(1 perfect) execs=2 garlic+306 mastery+1268 drops=["Cinder shard x2", "Ember ore", "Pyre Greatsword", "Hymn Knives of the Long Rain", "Fireproof Stoker\'s Coat"] last_hit='heavy' xp={ "blade": 8550, "guard": 750, "vitality": 3430 } | garlic=1649 flasks=2 combat=28 vit=27 blade=34 guard=23
PROBE t=827.9 STEP: a2_mark:1 is done; next a2_mark:2 | garlic=1649 flasks=2 combat=28 vit=27 blade=34 guard=23 | ["The Maker\'s Mark: Bring Brannoc 3 ember ore"]
PROBE t=908.3 FIGHT 15 begins foes=["Stone Brute"] lvl=12 gap=0.0 tutorial=false hp=235 plan=win at=98.3,-19.9 | garlic=1779 flasks=2 combat=29 vit=28 blade=35 guard=23
PROBE t=919.1 FIGHT 15 win time=10.4 hits=0 lost=0% parries=2(0 perfect) execs=1 garlic+67 mastery+331 drops=["Iron ore"] last_hit='' xp={ "blade": 3860, "guard": 600, "vitality": 720 } | garlic=1846 flasks=2 combat=29 vit=28 blade=36 guard=24
PROBE t=921.7 GATHER: ember_ore 2 to 2 in 37 s | garlic=1846 flasks=2 combat=29 vit=28 blade=36 guard=24 | Hunt Stone Brutes for ember ore (2/3)   /   25 m east
PROBE t=922.1 TIME: the time is up | garlic=1846 flasks=2 combat=29 vit=28 blade=36 guard=24 | Hunt Stone Brutes for ember ore (2/3)   /   25 m north-east

blade {'seed': '1', 'blade': '1', 'minutes': '4'} t=259.2 pass=True xp=10.0 grants=nothing
PROBE t=1.0 TITLE: an empty save | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | []
PROBE t=2.6 BEGINS: the hero can walk | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean north-east toward Elder Maren, 9 m
PROBE t=13.2 STEP: a1_thirty_first:offered is done; next a1_thirty_first:0 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean north-west toward Brannoc the Smith, 30 m
PROBE t=27.0 STEP: a1_thirty_first:0 is done; next a1_thirty_first:1 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean south-east toward Sister Wren, 40 m
PROBE t=41.4 STEP: a1_thirty_first:1 is done; next a1_thirty_first:2 | garlic=0 flasks=1 combat=1 vit=1 blade=1 guard=1 | The embers lean west toward Elder Maren, 15 m
PROBE t=54.0 STEP: a1_thirty_first:2 is done; next oath:offered | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers gather here: Elder Maren
PROBE t=65.3 STEP: oath:offered is done; next oath:0 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | The embers lean north toward The Ashgrave, 230 m
PROBE t=66.4 FIRST BLADE: asked for in the scroll | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1 | First blade   /   North road   50 m north
PROBE t=73.4 FIGHT 1 begins foes=["Field Thrall"] lvl=2 gap=0.0 tutorial=true hp=115 plan=win at=-17.8,-29.6 | garlic=30 flasks=1 combat=2 vit=4 blade=1 guard=1
PROBE t=83.3 FIGHT 1 win time=9.5 hits=0 lost=0% parries=1(0 perfect) execs=0 garlic+42 mastery+111 drops=[] last_hit='' xp={ "blade": 1010, "guard": 420, "vitality": 270 } | garlic=72 flasks=1 combat=4 vit=5 blade=5 guard=3
PROBE t=86.4 FIRST BLADE: fought, the trail is back on the story | garlic=72 flasks=1 combat=4 vit=5 blade=5 guard=3 | The embers lean north-east toward The Ashgrave, 185 m
PROBE t=100.0 STEP: oath:0 is done; next oath:1 | garlic=72 flasks=1 combat=4 vit=5 blade=5 guard=3 | The embers lean south toward Broken altar, 510 m
PROBE t=130.7 FIGHT 2 begins foes=["Stone Brute", "Stone Brute"] lvl=12 gap=6.0 tutorial=false hp=120 plan=idle at=129.5,-53.4 | garlic=72 flasks=1 combat=4 vit=5 blade=5 guard=3
PROBE t=135.5 FIGHT 2 lose time=4.3 hits=2 lost=67% parries=0(0 perfect) execs=0 garlic+0 mastery+0 drops=[] last_hit='thrust' xp={ "blade": 0, "guard": 0, "vitality": 1570 } | garlic=72 flasks=1 combat=6 vit=10 blade=5 guard=3
PROBE t=156.2 REST: the hearth, flasks 1 to 2 | garlic=72 flasks=2 combat=6 vit=10 blade=5 guard=3 | The embers lean north-east toward Broken altar, 300 m
PROBE t=159.0 REST: the hearth, flasks 2 to 2 | garlic=72 flasks=2 combat=6 vit=10 blade=5 guard=3 | The embers lean north-east toward Broken altar, 300 m
PROBE t=172.3 FIGHT 3 begins foes=["Stone Brute", "Stone Brute"] lvl=12 gap=4.0 tutorial=false hp=145 plan=win at=129.5,-53.3 | garlic=72 flasks=2 combat=6 vit=10 blade=5 guard=3
PROBE t=196.1 FIGHT 3 win time=23.4 hits=1 lost=50% parries=5(2 perfect) execs=2 garlic+104 mastery+566 drops=["Iron ore x2", "Ember ore", "Iron rivets", "Iron ore x2", "Ember ore", "Iron rivets"] last_hit='' xp={ "blade": 7350, "guard": 2200, "vitality": 2040 } | garlic=176 flasks=2 combat=14 vit=14 blade=19 guard=10
PROBE t=206.9 STEP: oath:1 is done; next oath:2 | garlic=176 flasks=2 combat=14 vit=14 blade=19 guard=10 | The embers lean south toward Elder Maren, 295 m
PROBE t=238.8 STEP: oath:2 is done; next a1_hand:0 | garlic=176 flasks=2 combat=16 vit=18 blade=19 guard=10 | The embers lean north-east toward Broken altar, 290 m
PROBE t=259.2 STEP: a1_hand:0 is done; next a1_hand:1 | garlic=176 flasks=2 combat=16 vit=18 blade=19 guard=10 | The embers lean south toward Elder Maren, 295 m
PROBE t=259.2 TIME: the time is up | garlic=176 flasks=2 combat=16 vit=18 blade=19 guard=10 | The embers lean south toward Elder Maren, 295 m

next {'seed': '1', 'minutes': '12'} t=1647.5 pass=True xp=10.0 grants=nothing
PROBE t=1.0 TITLE: resumed from a save | garlic=1846 flasks=2 combat=29 vit=28 blade=36 guard=24 | Hunt Stone Brutes for ember ore (2/3)   /   1 m north-west
PROBE t=2.6 BEGINS: the hero can walk | garlic=1846 flasks=2 combat=29 vit=28 blade=36 guard=24 | Hunt Stone Brutes for ember ore (2/3)   /   1 m north-west
PROBE t=2.6 FIGHT 1 begins foes=["Stone Brute", "Delf Bonesetter"] lvl=12 gap=0.0 tutorial=false hp=235 plan=win at=99.3,-19.4 | garlic=1846 flasks=2 combat=29 vit=28 blade=36 guard=24
PROBE t=27.1 FIGHT 1 win time=25.3 hits=2 lost=25% parries=3(1 perfect) execs=0 garlic+111 mastery+739 drops=["Iron ore x2", "Broken heir blade", "Pine Splitter", "Bogroot"] last_hit='' xp={ "blade": 8300, "guard": 1350, "vitality": 1670 } | garlic=1957 flasks=2 combat=30 vit=29 blade=37 guard=24
PROBE t=33.4 FIGHT 2 begins foes=["Stone Brute", "Delf Bonesetter", "Stone Brute"] lvl=12 gap=0.0 tutorial=false hp=240 plan=win at=121.9,-56.6 | garlic=1957 flasks=2 combat=30 vit=29 blade=37 guard=24
PROBE t=57.4 FIGHT 2 win time=23.6 hits=0 lost=0% parries=9(4 perfect) execs=2 garlic+170 mastery+847 drops=["Iron ore x2", "Steaming Kelp Scythe", "Iron ore", "Iron ore", "Ember ore"] last_hit='' xp={ "blade": 10990, "guard": 3800, "vitality": 1940 } | garlic=2127 flasks=2 combat=31 vit=29 blade=39 guard=26
PROBE t=59.9 GATHER: ember_ore 2 to 3 in 57 s | garlic=2127 flasks=2 combat=31 vit=29 blade=39 guard=26 | Bring Brannoc 3 ember ore   /   195 m south
PROBE t=87.0 STEP: a2_mark:2 is done; next a2_letter:0 | garlic=2277 flasks=2 combat=31 vit=29 blade=39 guard=26 | The embers lean north-east toward The Ashgrave, 215 m
PROBE t=110.0 STEP: a2_letter:0 is done; next a2_letter:1 | garlic=2277 flasks=2 combat=31 vit=29 blade=39 guard=26 | ["Rook\'s Letter: Defeat the Keeper"]
PROBE t=113.7 FIGHT 3 begins foes=["Rook Sentry", "Rook Sentry"] lvl=18 gap=0.0 tutorial=false hp=240 plan=win at=-0.6,-8.5 | garlic=2277 flasks=2 combat=31 vit=29 blade=39 guard=26
PROBE t=126.0 FIGHT 3 win time=11.7 hits=0 lost=0% parries=4(3 perfect) execs=2 garlic+264 mastery+601 drops=["Rook feather", "Rook feather"] last_hit='' xp={ "blade": 8150, "guard": 2150, "vitality": 1460 } | garlic=2541 flasks=2 combat=32 vit=30 blade=40 guard=27
PROBE t=155.4 STEP: a2_letter:1 is done; next a2_letter:2 | garlic=3051 flasks=2 combat=33 vit=31 blade=41 guard=28 | ["Rook\'s Letter: Take the letter to Maren"]
PROBE t=274.4 STEP: a2_letter:2 is done; next a3_taken:0 | garlic=3635 flasks=2 combat=35 vit=32 blade=43 guard=29 | The embers lean west toward Old Hobb, 15 m
PROBE t=286.8 STEP: a3_taken:0 is done; next a3_taken:1 | garlic=3635 flasks=2 combat=35 vit=32 blade=43 guard=29 | The embers lean east toward Elder Maren, 10 m
PROBE t=302.4 STEP: a3_taken:1 is done; next a3_raid:0 | garlic=3715 flasks=2 combat=35 vit=32 blade=43 guard=29 | The embers lean north-west toward Ashborn Raider, 3 m
PROBE t=334.0 STEP: a3_raid:0 is done; next a3_raid:1 | garlic=4116 flasks=2 combat=36 vit=33 blade=44 guard=30 | The embers lean south-west toward Old Hobb, 7 m
PROBE t=345.8 STEP: a3_raid:1 is done; next a2_rune:offered | garlic=4416 flasks=2 combat=37 vit=33 blade=45 guard=32 | The embers lean north-east toward Keeper Oswin, 300 m
PROBE t=379.2 STEP: a2_rune:offered is done; next a2_rune:0 | garlic=4416 flasks=2 combat=37 vit=33 blade=45 guard=32 | The embers gather here: Kingsrubble
PROBE t=381.9 FIGHT 12 begins foes=["Ruin Seer", "Ruin Keeper"] lvl=18 gap=0.0 tutorial=false hp=260 plan=win at=144.6,-156.0 | garlic=4416 flasks=2 combat=37 vit=33 blade=45 guard=32
PROBE t=395.7 FIGHT 12 win time=13.6 hits=0 lost=0% parries=5(3 perfect) execs=2 garlic+161 mastery+872 drops=["Red thread", "Oathkeeper"] last_hit='' xp={ "blade": 10360, "guard": 2350, "vitality": 2210 } | garlic=4577 flasks=2 combat=38 vit=34 blade=46 guard=33
PROBE t=425.9 STEP: a2_rune:0 is done; next a2_rune:1 | garlic=4728 flasks=2 combat=38 vit=34 blade=46 guard=34 | The embers lean south-west toward Broken altar, 20 m
PROBE t=430.7 STEP: a2_rune:1 is done; next a2_rune:2 | garlic=4728 flasks=2 combat=38 vit=34 blade=46 guard=34 | The embers lean south-west toward Keeper Oswin, 15 m
PROBE t=446.3 STEP: a2_rune:2 is done; next a2_bell:offered | garlic=4848 flasks=2 combat=38 vit=34 blade=46 guard=34 | The embers lean south-east toward Sister Wren, 275 m
PROBE t=476.1 STEP: moved on: mire:0 | garlic=4848 flasks=2 combat=38 vit=34 blade=46 guard=34 | The embers gather here: Sister Wren
PROBE t=480.6 STEP: moved on: mire:1 | garlic=4848 flasks=2 combat=38 vit=34 blade=46 guard=34 | The embers gather here: Sister Wren
PROBE t=494.5 STEP: a2_bell:offered is done; next a2_bell:0 | garlic=4848 flasks=2 combat=38 vit=34 blade=46 guard=34 | The embers lean west toward The Drowned Bell, 190 m
PROBE t=528.4 STEP: moved on: mire:2 | garlic=4961 flasks=2 combat=39 vit=35 blade=47 guard=34 | The embers lean south-west toward The Drowned Bell, 10 m
PROBE t=530.3 STEP: a2_bell:0 is done; next a2_bell:1 | garlic=4961 flasks=2 combat=39 vit=35 blade=47 guard=34 | The embers gather here: The Drowned Abbess
PROBE t=534.2 FIGHT 15 begins foes=["The Drowned Abbess"] lvl=13 gap=0.0 tutorial=false hp=270 plan=win at=-105.7,155.0 | garlic=4961 flasks=2 combat=39 vit=35 blade=47 guard=34
PROBE t=548.0 FIGHT 15 win time=14.1 hits=1 lost=13% parries=3(1 perfect) execs=1 garlic+200 mastery+916 drops=["Bogroot x2", "Old bone", "Bell bronze", "Choir Needles", "Answering Gutting Pair", "Prickly Leaf Coat"] last_hit='shot' xp={ "blade": 6870, "guard": 1150, "vitality": 2660 } | garlic=5161 flasks=2 combat=39 vit=35 blade=47 guard=35
PROBE t=551.2 STEP: a2_bell:1 is done; next a2_bell:2 | garlic=5161 flasks=2 combat=39 vit=35 blade=47 guard=35 | The embers lean north-east toward Sister Wren, 195 m
PROBE t=596.4 STEP: a2_bell:2 is done; next rd_stones:offered | garlic=5501 flasks=2 combat=40 vit=35 blade=48 guard=36 | The embers lean west toward Old Hobb, 30 m
PROBE t=613.8 STEP: rd_stones:offered is done; next rd_stones:0 | garlic=5501 flasks=2 combat=40 vit=35 blade=48 guard=36 | The embers lean north-east toward Hetty Fancy, 385 m
PROBE t=649.7 STEP: rd_stones:0 is done; next rd_stones:1 | garlic=5501 flasks=2 combat=40 vit=35 blade=48 guard=36 | The embers lean west toward Butterfield, 80 m
PROBE t=666.7 STEP: rd_stones:1 is done; next rd_stones:2 | garlic=5501 flasks=2 combat=40 vit=35 blade=48 guard=36 | The embers lean north toward Old Hobb, 435 m
PROBE t=708.4 STEP: rd_stones:2 is done; next rd_roll:offered | garlic=5681 flasks=2 combat=40 vit=36 blade=48 guard=36 | The embers lean east toward Sister Wren, 30 m
PROBE t=725.4 STEP: rd_roll:offered is done; next rd_roll:0 | garlic=5681 flasks=2 combat=40 vit=36 blade=48 guard=36 | The embers lean north toward Prior Moon, 535 m
PROBE t=725.4 TIME: the time is up | garlic=5681 flasks=2 combat=40 vit=36 blade=48 guard=36 | The embers lean north toward Prior Moon, 535 m

~~~

## Attack choice replay

Run this independent SceneTree script on the extracted 12 executable with a disposable profile, headless dummy audio and offline mode. The three answers at each of the first five exchanges are clean, hit or blocked. This checks the selection function directly. The separate browser test plays the sequence through the real HUD.

~~~gdscript
extends SceneTree
func _initialize():
	var trial = load("res://scripts/moon_trial.gd").new()
	var fail = 0
	var attacks = 0
	for n in 243:
		var pattern = n
		var previous = -1
		var streak = 0
		for i in 6:
			var kind = 0 if i == 0 else pattern % 3
			if i > 0:
				pattern = int(pattern / 3)
				streak = streak + 1 if kind == 0 else 0
			var hit = trial.exchange(i,kind != 0,kind == 2)
			var wanted = 0 if i == 0 else (1 - previous if i == 1 or kind == 0 else previous)
			var expected = 1.38 if i < 2 or kind else maxf(0.86, 1.25 - streak * 0.1)
			if hit.dir != wanted or not is_equal_approx(hit.windup, expected) or hit.heavy != (i >= 2 and kind == 2) or trial.caught != (kind != 0) or (i == 1 and not trial.lie) or (i == 2 and trial.lie):
				fail += 1
			previous = hit.dir
			attacks += 1
	trial.free()
	print("MOON_PATHS attacks=",attacks," failures=",fail)
	quit(1 if fail else 0)
~~~
