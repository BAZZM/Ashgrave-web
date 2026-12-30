# The two cities: Toffley and Saltcote grow

Owner, 28 Dec 2026: "keep going and expand the cities and develop all quests". The reading taken: the east's two
towns grow into cities (new quarters, more people, more to do), and every quest line of the east gets more to it,
with the cities as the place those lines come home to. The design below is Claude's; the owner has not read it.

Theme: Medieval Ninja Magic told in a dry northern voice. Ink, indigo, slate, paper, pine, one red and one brass
accent. Not colourful, not boxy: eaves that curl, lantern posts, cloth that hangs, roofs of different heights.

## The one story both cities share

Each town wants to be called a CITY. The King's old rule says a city needs four things: a bell, a school, a market
and a hall. Toffley has the money and none of the graft; Saltcote has the graft and Titus Brass. There is one
charter. The quests of both places build towards who gets it (`city_charter`, the last quest: Toffley, Saltcote,
or tear it in half so both may write "CIT" and "Y" over their gates).

A second thread runs under it: Saltcote's dye turns the Wharr blue and Toffley's spa water comes out of the pump
indigo. Ada blames Silas. Silas blames the river.

## Ground (already in `land.gd`: `Land.PADS`, level ground)

| Quarter | Town | Middle | Radius | What it is |
|---|---|---|---|---|
| Wells Road (`Land.WELLS`) | Toffley, west | (268, 58) | 20 | The spa quarter: the Pump Pagoda, a crescent of tall houses, the dojo and its yard |
| Brook Street (`Land.BROOK`) | Toffley, east | (386, 60) | 20 | The market quarter: a lantern-hung arcade of shops, the guildhall, a forge |
| Chapel Rise (`Land.CHAPEL`) | Saltcote, west | (368, -40) | 16 | The chapel with its bell frame, the ragged school, two short rows |
| Tenter Fields (`Land.TENTER`) | Saltcote, east | (442, -38) | 16 | Lines of tenter frames hung with dyed cloth, the market cross, dyers' sheds |

The ground is level inside the radius less 6 m and eases out over 16 m. Scatter (trees, rocks, foes) is kept off a
pad and 6 m round it; a quarter plants its own trees. Roads that are there already: Ballusbag to Toffley runs through
Wells Road ((250,56) to (296,60)); Toffley to the Cow and Calf clips Brook Street's south-west ((366,66) to (388,96));
Toffley to Saltcote runs along Chapel Rise's south edge ((352,-24) to (380,-22)); Saltcote to Malhollow runs up Tenter
Fields' west side ((436,-22) to (440,-60)). Keep buildings 3.6 m off every road line. The Wharr is well clear of all four.

Brook Street has a road of its own, a spur off the Cow and Calf road's bend: (366,66), (376,61), (401,61). Both Toffley quarters are
walked by `--autoplay=gather --delf-test --tcity-test` (`tcity_bot.gd`: "TCITY done: N ok, 0 FAIL") and photographed by
`--tcity-shot=0..24`.

## Places and people (rows already in `land.gd` PLACES and `quests.json` npcs; a builder may move a `pos` inside its own quarter)

| id | type | Where | Who or what |
|---|---|---|---|
| `pump` | spot | Wells Road | The Pump Pagoda: a three-tier pagoda over the spa pump. The water runs faintly blue. |
| `ada` | npc | Wells Road | Ada Pumphrey, Keeper of the Waters. Starched, furious, charges by the sip. |
| `dojo` | spot | Wells Road | Toffley Dojo: a walled yard, straw posts, a low hall. |
| `sensei` | npc | Wells Road | Sensei Ackroyd, a retired shinobi in a flat cap who teaches the Seven Silent Ways of Minding Your Own Business. |
| `toff_fire` | brazier | Wells Road | Wells Road Hearth: a rest fire (fast travel). |
| `brook_store` | store | Brook Street | Brook Street Arcade: a shop. |
| `brook_anvil` | station (smithing) | Brook Street | Arcade Forge. |
| `winnie` | npc | Brook Street | Winnie Tatters, queen of the market, knows everything and sells half of it. |
| `guildhall` | spot | Brook Street | Toffley Guildhall: the hall a city needs. Half built. The scaffolding is the oldest part. |
| `gideon` | npc | Brook Street | Alderman Proud (Gideon), who has already ordered the CITY OF TOFFLEY signs. |
| `chapel` | spot | Chapel Rise | Chapel of the Quiet Shuttle: a plain hall, a bell frame beside it with no bell in it. |
| `enoch` | npc | Chapel Rise | Brother Enoch, lay preacher and loom-tuner. Believes God is a weaver and is behind on the order. |
| `school` | spot | Chapel Rise | The Ragged School: one room, a yard, a slate by the door. |
| `pegg` | npc | Chapel Rise | Miss Pegg, schoolmistress. Teaches letters, sums and how to fall off a roof quietly. |
| `tenter` | spot | Tenter Fields | The Tenter Fields: rows of frames, cloth in indigo, slate and one red length. |
| `silas` | npc | Tenter Fields | Silas Tenterhook, master of the fields. The origin of the phrase, he says. |
| `salt_cross` | spot | Tenter Fields | Saltcote Market Cross: a stone cross on steps, stalls round it. |
| `ottoline` | npc | Tenter Fields | Ottoline Brass, Titus's daughter. Wants a city so it can have a theatre so she can be in it. |

## The notice boards

`toff_board` (Brook Street, east end by the guildhall) and `salt_board` (the market square's north side), place type `board`, prompt READ. One script,
`overworld_board.gd` in the east's pack, draws both (`put`, called by the two builders) and is the sheet they open: every quest on offer from a giver in the
east, with their name and town, then every quest in hand with its next step. A row sends the ember trail there (`overworld_guide.gd` `follow`); picked again,
or once the main line moves a step, the trail is the story's again. Nothing is saved. Check: `board` (`board_bot.gd`; `--board-shot=0..8` for pictures).

## The odd things standing about (`gag_*`)

Fourteen props drawn in Blender for these quests (`tools/parts/gags/*.glb`, packed by `tools/land_parts.py` into `game/land/gag_parts.bin`), put up by
`game/land/gags.gd`: both are in the land pack, so the desktop tier alone has them and a phone keeps the plain straw post and the bare frame. One table there,
`ROWS`, says where each stands, on which condition and what of it stops a body; they come and go as the quests move. `overworld_strid.gd`, `overworld_tcity.gd`
and `overworld_scity.gd` each call `place` once.

| When | What |
|---|---|
| until `city_bell` is done | the cracked bell and its novice, in the grass south-west of the Priory's bell house |
| `city_bell` done | the riveted bell on the chapel's hook (the striking log hangs 0.55 m further out for it) |
| `city_stage` done | the all-blue horse, south-west of the Market Cross |
| `city_market` done | the stamp and Hetty's shortbread, on Winnie's stall |
| `city_home_cove` done | the frog in its flask, on the rim of the pump's basin |
| the Charter torn (`flag:city_charter=torn`) | CIT before the Brook Street gate, Y at the fork to the Market Cross |
| always | the Bishop and two plain sheep (the Three Crosses), the Professor of Being Hit (a straw post of the dojo), RIVER (between the Tenter Fields' vats), the goldfish (going round the pump), the owl slate (the school door), the heron (the weir) |

`--gags=all` shows every one. Pictures: `node tools/check.js --probe "--autoplay=gather --delf-test --gags=all --gag-shot=0,6 --booky=2 --quality=full"
--viewport=1280x720 --shots=DIR` (`gag_bot.gd`; numbers are rows of `ROWS`). Whether each comes and goes: `--gag-test` in place of `--gag-shot`.

## Who builds what

- **Fable (lead)**: `land.gd` pads and rows, `overworld_terrain.gd` steps (`STEP_TCITY` 33, `STEP_SCITY` 34), quest
  plumbing (`quests.gd` `EAST`), this file, the merge, the checks, the pull request.
- **Lane A**: `game/scripts/overworld_tcity.gd` (Wells Road and Brook Street) and its reach robot `tcity_bot.gd`.
- **Lane B**: `game/scripts/overworld_scity.gd` (Chapel Rise and Tenter Fields) and its reach robot `scity_bot.gd`.
- **Lane C**: `game/data/quests_city.json` (the quests below) and its walk in `toffq_bot.gd` `SETS` (`city`).
- **Lane D**: clothes for the eight new people (`tools/tailor_import.py`, `game/scripts/overworld_places.gd` `NPC_LOOKS`).

## Lane B as built (Saltcote)

`overworld_scity.gd`: every position is in the tables at its top; the shapes are `overworld_toff.gd`'s and `overworld_salt.gd`'s.
Two short roads in `land.gd`: Chapel Rise's lane (368,-22.86) to (368,-42.4), and (436,-22) to (443.5,-31) into the market square.
The one red thing is a length on the tall frame at the fields' far end, the one brass thing the shuttle on the chapel's ridge.
A run of tenter frames stops a body from crossing it; the lanes between, the gap across the middle and the tall frame do not.
Reach: `node tools/check.js --probe "--autoplay=gather --delf-test --scity-test" --timeout=240` (all lines `ok`; also with
`--quality=safe`). Pictures: `--scity-shot=N` in its place, with `--booky=2 --quality=full`, `--viewport=1280x720 --shots=DIR`: 0 chapel,
1 Chapel Rise, 2 bell frame, 3 school, 4 rows, 5 the fields, 6 between the cloth, 7 market, 8 sheds, 9 and 10 from above, 11 the tall frame.

## The quests (`quests_city.json`, ids `city_*`, all `act` 2, all behind `quest:a1_stair`)

City lines (9):

| id | Giver | What |
|---|---|---|
| `city_waters` | ada | The pump runs blue. Reach the pump, then the Tenter Fields, talk to Silas; choose whose fault it is. |
| `city_ways` | sensei | The Silent Ways: reach four places in Toffley unseen (plain reach steps), each with a line of his teaching. |
| `city_market` | winnie | A market needs a charter stamp, and the stamp is in Olicana Manor (`manor`). Fetch, talk, choose. |
| `city_hall` | gideon | Count Toffley for the charter: reach `pump`, `dojo`, `guildhall`, `teahouse`. He has rounded up. |
| `city_bell` | enoch | Saltcote needs a bell. The Priory has a cracked one (`priory`, talk to `prior`), the Mill Forge can mend it. |
| `city_school` | pegg | Three of her class are on the mill roof again: reach `mill`, `weir`, `salt_cross`; a choice at the end. |
| `city_tenter` | silas | Cloth goes missing off the frames at night: kill foes (ones the land already has near Saltcote), then talk. |
| `city_stage` | ottoline | A theatre for Saltcote: she needs a cast. Talk to `baz`, `nell`, `winnie`; choose the play. |
| `city_charter` | gideon | Needs any three of the Toffley four and any three of the Saltcote four. Talk to `titus`; choose Toffley, Saltcote, or tear it. |

Homecomings (7): one short quest for each older east line, open after that line's last quest, that brings its
ending into a city. Each is two to four steps of talk, reach or choose, and none needs a fight.

| id | After | Idea |
|---|---|---|
| `city_home_toff` | Toffley and the moor (`quests_toff.json`) | Rombald's Missus wants a market pitch on Brook Street. |
| `city_home_strid` | the Strid (`quests_strid.json`) | Sister Agnes sends the Priory's seed bread to the Ragged School. |
| `city_home_salt` | Saltcote (`quests_salt.json`) | Baz's brew gets a stall at the Market Cross, or Titus hears of it. |
| `city_home_brim` | Brimstone (`quests_brim.json`) | Brother Scrawl's rock rubbings for the Guildhall's bare wall. |
| `city_home_cove` | Malhollow (`quests_cove.json`) | Jenny's Foss water against Ada's pump water: a blind tasting. |
| `city_home_edge` | Howarth Edge (`quests_edge.json`) | The parsonage sisters' play for Ottoline's theatre. |
| `city_home_nab` | the Three Nabs (`quests_nab.json`) | Tick wants a Toffley to Saltcote road race; Sensei Ackroyd objects to the noise. |

Rules for the words: lines under about 185 letters (the talk box holds five rows), journal text about three rows,
northern voice, swearing as the other east files use it, no new items unless `items.json` already has a fitting one,
rewards in garlic (`gold`), xp and mats that exist. `order` 960 and up for the city lines; the homecomings 1200 and up, after every older east quest.

As built: `city_hall` counts the crosses, not the tea house (a reach step needs a `spot`); `city_tenter`'s thieves are Brimstone's
Crag Rats and Crow Lads (Wharrdale has no foes of its own); the charter's "any three of four" is six either-or pairs a town.
The robot walks the homecomings (both picks) and the charter's third choice: `node tools/check.js home-quests`.

## Round three: Hawton and Howarth (28 Dec, the coordinator's order; ground agreed with the map thread)

One new quarter beside each of the two south villages, built in `overworld_hcity.gd` (east pack, `STEP_HCITY` 35). Nothing in
`overworld_nab.gd`, `overworld_edge.gd`, `nab_race.gd`, `edge_walk.gd` or their quest files changes.

**Hawton: the Tup Mart**, west of the Clocking Inn, about (497, 296), radius about 12. A round auction ring under a wide curled
roof, prize pens, a weighing gallows, bunting of dyed fleece. Ground to keep clear (the races): the green x 510-540, z 286-314;
the Long Round's road west from (516,308) to (490,320); bogs at (566,244), (584,286), (556,300).

| id | type | Who or what |
|---|---|---|
| `mart` | spot | Hawton Tup Mart: the auction ring. |
| `eddie` | npc | Fast Eddie Gavel, auctioneer. Nobody has understood a word since he was nine. Sells things by accident. |
| `pens` | spot | The Prize Pens: the champion tup's pen, with a red rosette and a guard rope. |
| `tupp` | npc | Marigold Tupp, breeder. Trains her sheep in the Way of the Unseen Flock; three have gone missing on purpose. |

**Howarth: Inkpen Yard**, west of the street, about (272, 290), radius about 12. A print works with a great screw press under an
open roof, sheets hung to dry on lines, type cases; and Bran's studio, a lean-to with a tall easel. Keep clear: the street
(x 300, z 262-318) and everything north-east of its top (the lantern way, the parsonage (298.5,254.5), (303,259)).

| id | type | Who or what |
|---|---|---|
| `press` | spot | The Moor Press: prints the parsonage sisters' books, under other names, without telling them. |
| `inkpen` | npc | Mrs Inkpen, printer. Ink to the elbows. Pays authors in exposure. |
| `easel` | spot | Bran's Studio: a portrait of three sisters and a pillar where he painted himself out. |
| `bran` | npc | Our Bran, the brother. Painter, poet, regular at every inn. Certain he is the talented one. |

As built: the pads are `Land.SOUTH_PADS` (`MART` (495.5, 296) at 13.5 high, `INKPEN` (271, 289) at 7.9, both radius 13: level to
11.5 m, eased out by 20.5). Two spur roads: (300,300), (288.5,300), (280.5,295.5) off Howarth's street between the last cottage and the
Black Bull; (500,315.4), (500.5,305.5) off the rim road. The ground within 45 m of the mart (26 m before the sheep trial) counts as the Nabs' region (`Land.biome`), so
the Wuthering's mist and its hounds stop short of it. The benches can be walked up from either end. Red is the champion's rosette and the
seal on the bill by the yard; brass is the tup on the mart's roof and the knob of the press's bar.
Reach: `node tools/check.js --probe "--autoplay=gather --delf-test --hcity-test" --timeout=300 --until="HCITY done"` ("HCITY done: 21 ok,
0 FAIL"). Pictures: `--hcity-shot=N`, with `--booky=2 --quality=full`: 0 mart, 1 ring, 2 pens, 3 scale, 4 from above, 5 the van, 6 yard,
7 press, 8 studio, 9 the easel, 10 from above, 11 the yard from the west, 12 bales, 13 the mart from the road.

Quests (`quests_city.json`): `city_haw_lot` (eddie: you bought a tup by scratching your nose; take it to the pens, talk Marigold
round), `city_haw_flock` (tupp: find three sheep hiding at Hawton's landmarks, reach steps), `city_haw_bid` (eddie, after
both: an auction where the choice is what you bid on), `city_how_proof` (inkpen: carry proofs to the parsonage, the sisters find
out; choose who you tell), `city_how_pillar` (bran: he wants putting back in the painting; reach the easel, talk Currer, choose),
`city_how_edition` (inkpen, after both: the pirated edition; choose burn, sell or sign).

Round three's quests as built (`order` 1100 to 1150): every choice is the quest's last step and pays differently (the step's own
`pay`: `{choice: {gold, mats, say}}`, since round five; the gold is mirrored in `toffq_bot.gd` `CHOICE_GOLD`). The pirate edition's `sign` is walked as `--questbot=sign --pick=2`.
The walk's ways round Hawton's inn and Howarth's west row are `toffq_bot.gd` `TOWNS_ROUND`: recheck them against the built quarters.
Robot: `node tools/check.js towns-quests`.

## The three fights (28 Dec)

One boss for the two cities together and one kind of foe for each, for their quests alone: a row in `foes.json` with a `place`, `at` and
`when: ["active:<quest>"]` stands its foe there only while the quest asks; none is in a region's own table.

| Quest | Giver, `order` | Opens after | Foe (level) | Place, and where the foe stands |
|---|---|---|---|---|
| `city_chair` Taking the Waters, By Force | ada, 1160 | `city_waters` | 2 `chair_bandit` (20) | `chair_rank` (294, 79), on a ring of 6.5 |
| `city_knock` Three in the Morning | pegg, 1170 | `city_school` | `knocker_up` (22) | `knock_rest` (457, -59), at (451.5, -63.5) |
| `city_mayor` The Mayor of Both | gideon, 1180 | `city_charter`, any way | `mayor_both` (24), boss | `mayoring` (408, 104), at (413, 98.5) |

The Mayor is one level over Rombald (23), the hardest of the older bosses round the cities; Brimstone's Bear (25) stays above him.
A foe stands outside its place's radius, or the place takes the talk prompt. Gideon's offer and last words go by `flag:city_charter`;
`flag:city_mayor` is `pond` or `broom`, and neither pays, so the reward is the same: garlic, xp and the `hook_and_chain`.
The set pieces are code: the parked chair, the platform and the ballot box in `overworld_tcity.gd`, the rack of poles in
`overworld_scity.gd`. The barks are in `quests_city.json` (`story.gd` `bark` reads it).
All three places lie west of x 460, so the `brim` check does not count them.
Robot: `node tools/check.js city-fights` (three picks: both offices, and the Charter each of its three ways). Pictures:
`--autoplay=gather --delf-test --questfoe=mayor_both,chair_bandit,knocker_up --fight-shot=N` (`fight_shot_bot.gd` lists the views).

## Round five: the river quarters (28 Dec, Claude's design on the owner's "progress ... without my input")

The Wharr runs between the two cities, so each gets a third quarter on its own bank, and the two can see each other.
Ground (land.gd `LIDO`, `DYEWHARF`, rows 4 and 5 of `PADS`, radius 11, level 0.8):

- **Toffley, Lido Bank** at (303, 24) (built at (286, 22): see below), west of the bridge road (x 322), on the bank nearest Toffley. An open-air
  bathing place nobody asked for: a plunge pool fed by the river behind a timber screen, changing huts in a row with curled roofs,
  a diving stage that is a small torii over the water, a bandstand-pagoda. Keep 8 m off the manor spot (306, 40) and off the road.
- **Saltcote, Dye Wharf** at (430, 3), east of the mill (406, 0): dye vats in three colours that run into the river in three
  stripes, a crane, a moored cloth barge, a counting house on stilts. Spur road from (436, -22).

Each quarter: two people, a rest or trade station if it fits, three quests in `quests_city.json` (`order` 1210-1260 so the
older city lines come first), dry and funny, one of the three a small shared line between the two banks (the Lido's bathers
come out striped). Built inside the existing builders (`overworld_tcity.gd` for row 4, `overworld_scity.gd` for row 5).

### Lido Bank as built (Toffley)

**The pad moved 17 m west**, to `Land.LIDO` (286, 22): at (303, 24) it lay under Olicana Manor's hall and its north earth bank (z 27), with
7 m of ground left to the river, which passes on the north side. Radius and level are as planned (11, 0.8).
All of it is in `overworld_tcity.gd` under "Lido Bank", in a frame of its own (`_bank(u, v)`: u down the river, v away from it); the
places of the pieces are the tables at the top (`POOL_AT`, `HUTS`, `SCREENS`, `CHAIRS`, `WATCH`, `STAND_AT`).

- The plunge pool, oval, its kerb a step high and its water to the shins (the first quest's joke, and true). A wheel in the river lifts a trough
  over the timber screen; what it brings lies on the pool in three stripes (`STRIPES`), always, not only while the quest asks.
- The diving stage: stairs, a deck and a board through a red torii that stands in the water. It can be climbed and jumped off.
- Five changing huts numbered in brush strokes, the lifeguard's high chair, two striped deckchairs, and the bandstand: an eight-sided pagoda one
  can walk into, with the drum and the tuba and nobody to play them.
- The way in: `Land.ROADS`' last row, off the bridge road at (322, 30), between the bridge's parapet, the manor's bank and the water. That gap
  leaves 1.7 m from the road's line to the parapet's end; everything of the Lido's own keeps 2 m.

| id | type | Who or what |
|---|---|---|
| `lido` | spot | The Lido Plunge: the pool's south side, before the huts. |
| `olive` | npc | Olive Plunkett, lifeguard, ninth dan in the Art of Saving Lives. Cannot swim. Has never been in. |
| `horace` | npc | Horace Parkin, bandmaster of a band of one with a tune of one, 'Slow March for a Drowned Pig'. |

Quests (`order` 1215, 1220, 1230; 1210 and 1212 are the homecomings'): `city_lido_deep` The Deep End (olive: her whistle is in the deep end, which
is shin-deep; `shins` 200 garlic or `abyss` two tonics), `city_lido_tune` The Other Tune (horace: listen to the pump, ask the Sensei; `pump` 250 garlic or
`silence` an ember glass), `city_lido_stripes` A Stick of Rock (olive, after the first: striped bathers, the weir, Nell; `flag:city_lido_stripes` is
`complain`, two cinderfish, or `spa`, 350 garlic). The last names the Dye Wharf and none of its people.

What a choice pays is now data, in the `choose` step's `pay` (`quests.gd` `act` reads it): the core pack had 0.3 KB left and a `match` case a choice
filled it. The south villages' thirteen cases moved there with their amounts and words unchanged; a new city quest should pay the same way.

Robot: `node tools/check.js lido-quests`. Reach: `--tcity-test` ("TCITY done: 34 ok, 0 FAIL"). Pictures: `--tcity-shot=17..24`: from the manor's
bank, from the eyes, the stage, the huts, the bandstand, from above, over the river, the way in. A figure takes half a minute to dress: wait for it.

### The Dye Wharf as built (Saltcote)

The pad moved 12 m east and grew: `DYEWHARF` (442, 4), radius 14, level 0.8 (at (430, 3) it lay under the mill's chimney). The road: (436,-22),
(434.8,-16), (438,-7), (440,0), bent round the elflamp by the fork. All of it is in `overworld_scity.gd`, "the Dye Wharf", in a frame turned to
the river (`_wharf_frame`: x downstream, z out over the water; the water begins 6.2 m from its middle line). Three vats, each with a gutter over the
quay and a stripe in the river (`GREAT_VATS`); a crane with a tread wheel; the counting house on stilts, its stair and balcony walkable; the barge, which can
be boarded by its plank, with a pine grown through it; two drying racks. The Lido is UPstream: a thin red stripe (`TURNCOAT`) goes that way, and the quests
say so. The one red thing is the pennant on the jib.

| id | type | Who or what |
|---|---|---|
| `wharf_vats` | spot | The Dye Wharf: by the weld vat. |
| `mordant` | npc | Dolly Mordant, master dyer: madder hands, indigo frock, weld kerchief. Has three vats and two arms. |
| `bywater` | npc | Walt Bywater, bargee. Has been waiting eleven years for the tide, on a river. |

Quests: `city_wharf_tide` (bywater, 1240), `city_wharf_third` (mordant, 1250), and after both `city_wharf_stripes` (mordant, 1260): Alderman Proud has been in the
Lido; `flag:city_wharf_stripes` is `move` (the outfall) or `charge` (Toffley). It needs nobody at the Lido.
What a choice pays now stands in the quest itself: the choose step's `pay`, `{value: {gold, mats, say}}` (`quests.gd` `act`), the `city_haw_*` and
`city_how_*` ones moved there too, which keeps the words out of the core pack. `toffq_bot.gd` `CHOICE_GOLD` still mirrors the garlic.
Reach: `--scity-test` ("SCITY done: 29 of 29 ok"). Pictures: `--scity-shot=16..27`. Robot: `node tools/check.js wharf-quests`.

## Round six: the feud (28 Dec, the lead's design): as built

Three quests in `quests_city.json` that walk all four towns: no new people, places or buildings. Each needs the one before.

| id | `order` | Giver | What |
|---|---|---|---|
| `city_feud_word` | 1270 | gideon | Alderman Proud's insult about Saltcote goes to Ottoline; bring her reply back `exact` (150 garlic) or `soft` (a tonic). He mishears either. |
| `city_feud_lot` | 1280 | eddie | Eddie has sold the insult to Hawton. Ask Marigold, have Mrs Inkpen print it. |
| `city_feud_peace` | 1290 | inkpen | The broadside says FOUR WHINING TOWNS for SHINING. Marks from Eddie, Ottoline, Gideon; print `treaty` (2 ember glass), `insult` (400 garlic) or `both` (3 cinderfish). |

Gideon, Ottoline, Eddie and Mrs Inkpen say something new once the treaty quest is done. A bare `flag:x` condition means "x is not set", so those lines
ask `quest:city_feud_peace`, or a flag with its value. Robot: `node tools/check.js feud-quests` (all three choices; `FEUD_ROUND`).
The routes it walks by run into the mill between Saltcote and Brook Street and recover by the fallback ways.

## Round seven: the trail and the small things (29 Dec 2026)

**The trail.** The ember trail keeps a body's width (`overworld_guide.gd` `ROOM`) from houses and walls and goes round one wall's corner
(`_round`) rather than back to the road. The quest robot's "TOFFQ held near" lines say where a walk sticks; the nine city lines went
from 292 jumps to 29.

**Lido Bank** (`overworld_tcity.gd` `BITS`, drawn from `_lido`): a drying line of bathing costumes, a ninja suit and headbands; a
shaved-ice handcart; a stone kappa spouting into a rinsing basin; a lifebelt post whose belt is a straw hat; a picture board (no
smoke bombs, no throwing stars); water-spider shoes and cork floats on the fence; geta at the hut doors, one pair far too big.
Robot view `lido_line`.

**Dye Wharf** (`overworld_scity.gd`, from `_wharf`; desktop tier only, solids too): a pyramid of stained barrels, a roofed rack of
cloth bolts, three ninja jackets dyed the wrong colours, a mordant trough, a heron weathervane with a red fish, a board of a blue
fish and a red one, a bollard with its rope, and three trails of dyed footprints, the yellow ones a bird's. Robot views
`wharf_bolts`, `wharf_drip`, `wharf_trough`, `wharf_heron`, `wharf_prints`.

No words on any board: letter sheets cost the phone tier memory. Pictures: `/mnt/project-files/cities/props/`.

## The Unseen Flock: Marigold's sheep trial (29 Dec 2026)

A game by Hawton's Tup Mart: herd five ninja sheep into a pen against the clock. `game/scripts/flock.gd` (east pack), a node
`overworld_hcity.gd` `build` adds to the land once; the meshes stand only while the hero is within 75 m. Save key `flock`: `{best, paid}`.

- **Ground**: the level field north of the mart, `FIELD` x 479-511, z 259-278; the pen (`PEN`) on its south line, back to the Prize Pens; the
  brass bell (`BELL`) at (506, 280.4). The scatter keeps off x 477-513, z 257-284 (`open` in `overworld_edge.gd` and `overworld_nab.gd`), and the Nabs'
  region reaches 45 m from the mart (`Land.biome`), so the Wuthering's mist stops short of the field.
- **Play**: E at the bell begins it and gives it up. The hero carries a crook and goes at the Long Round's slower pace (meta "laden"), since a keyboard has no
  walk; foes leave the hero be (meta "racing"); the clock and count are "race_lines". Further than 18 m from the field, a duel or a journey ends it.
- **The sheep**: pushed by distance and the hero's pace, kept together, scattered by a sprint within 3.6 m, stopped by hurdles and the white stones. Mildred (red headband)
  crouches and vanishes up to three times, never near the pen or with the hero within 2.6 m; Gladys (the big one) goes only when come at from behind. A lantern
  over the pen lights for each one in. With no trial on they stand about in disguises and shuffle when the hero is not looking.
- **Prizes**, once each: inside 120 s 80 garlic, 75 s 160, 45 s 350. The robot takes 30 to 45 s at its best and 35 to 70 s as a clumsy keyboard player.
- **Quests** (`quests_city.json`, giver `tupp`): `city_flock_pen` 1300, `city_flock_first` 1310 (Mildred in first; while it asks, the others stop at the opening till she is in: `_hers`), `city_flock_show` 1320 (inside 75 s, then `flock`,
  `dog` or `wall`). Feats: `flock_pen`, `flock_first`, `flock_show`.

Check: `node tools/check.js flock` (`flock_bot.gd`). Times for tuning: `--autoplay=gather --delf-test --hcity-flock=tune:8` (`tune:8:first` for that quest). Pictures:
`--hcity-flock=N,N` (0 the bell, 1 from the north, 2-6 each disguise, 7 from above, 8 the bell, 9 from inside the pen, 10 the pen), `play:N` for one with a trial on, with `--booky=2 --quality=full`.

## The paper round: The Midnight Edition (29 Dec)

A small game down Howarth's street, begun at Mrs Inkpen's news stand at the mouth of Inkpen Yard (`STACK` (286.4, 303.2), prompt DELIVER). Nine
doors of `overworld_edge.gd` `HOUSES`, thirteen rolled papers, a clock. The use button throws the next paper the way the hero faces, at
once, wherever they are; a pale ring shows where it will come down, and takes hold of a wanted door within 9.5 m and 38 degrees (exact
within 15, looser towards the edge). It counts on the mat or against the door. First bounce on the mat is a clean one: the longest row of them
is tipped, and a whole round of them pays the clean sheet once.

- Files: `game/scripts/paper_round.gd` (east pack; one node on the land, added by `overworld_hcity.gd` `build()`), its robot `paper_round_bot.gd`.
  All numbers are at the head of the first: `MEDALS` (60 s, 32 s, 20 s, each paid once), `LIMIT` 100 s, `PAPERS`, the aim's `REACH`, `CONE`, `TRUE`.
- The marks: a red arrow over a door that still wants its paper, and red dots on both maps (`race_marks`); its floor lantern lights when it has it.
- A miss lies in the street and is picked up by walking over it. A lit window swallows one. Fewer papers than doors left loses the round.
- Semicolon, the cat, sits on one wanted mat and bats back what lands there. She strolls on after 14 s; run at her and she goes at once.
- The prompt is one entry of `chunk.ents` that goes where the hero goes while the round is on, and lies far under the land when it is not. At the
  stand it steps aside for HAND BACK. The round also ends by leaving the street (60 m), a duel or leaving the land.
- Save: `paper` = `{best, paid, rounds, sheet}`; feats `paper_round`, `paper_brass`, `paper_cat`, `paper_ten`.
- Quests from `inkpen`, after `city_how_edition`: `city_paper_round` (1330), `city_paper_cat` (1340), `city_paper_ten` (1350: number ten,
  the top cottage of the west side, joins the round while this asks; a choice at the end, each with its `pay`).
- The doors stand to the left on the desktop tier's cottages and in the middle on the phone tier's plain ones (`door_z`): so do the mats.

Check: `node tools/check.js paper`. The robot runs a round in about 10 s, or 26 s when it stops 0.8 s before each throw. Pictures:
`--autoplay=gather --delf-test --paper-shot=N` (0 the stand, 1 a throw, 2 the cat, 3 down the street, 4 as played, 5 a paper in flight, 6 a shop's door),
with `--quality=full --booky=2`.

## Round eight: the small things at the mart and the yard (29 Dec 2026)

`game/scripts/overworld_hcity_bits.gd` (east pack), loaded by `overworld_hcity.gd` `_dressing` on the desktop tier alone, solids too: a phone never reads it.
A first version was built on 29 Dec and lost before it was pushed; this one was made again from its pictures. `SPOTS` says where each stands.

- **Tup Mart**: shepherds' crooks at the inn's wall, one of them a sickle on a chain; a tea urn, six mugs and a pie guarded by a throwing star; the
  sheep dip used as a bath, with a folded cloth on the bather's head and masked ducks; a chalk tally of eight sheep on the ring's planks and the ninth walking
  off it; Marigold's boots and two pairs of straw sandals on a rail under her van's window.
- **Inkpen Yard**: an ink barrel with a brush taller than a body, and paw prints from its puddle over the yard and up the front of the house; bales of
  paper with Comma on them (Semicolon's understudy); the printers' brazier and kettle with three type blocks for stools, I, N and K cut backwards; the
  rival editor as a scarecrow in a top hat and a mask, his last review pinned to him.

Pictures: `--hcity-shot=18..28` (views `bits_*`), with `--booky=2 --quality=full`; a view is held about ten seconds.

## The Water-Spider Crossing: Olive's game at Lido Bank (30 Dec 2026)

Olive Plunkett wants to know whether anybody can cross the Wharr dry, so that she need never. `game/scripts/crossing.gd` (east pack), one node
`overworld_tcity.gd` `build` adds to the land; its meshes stand only while the hero is within 75 m. Save key `cross`: `{best, paid}`, as the flock's.

- **Ground**: Lido Bank's own reach of the river, from the wheel to 3 m short of the bridge, in a frame of the river's (`at(along, across)`). The gong is by the
  bandstand, the flag on the far bank by the bridge's end. All of it lies in one chunk.
- **Play**: E at the gong begins it and gives it up. A line of floats comes up; over on them to the flag, that line goes under, and a harder one comes up for the way
  home. The hero wears a cork belt: the meta "laden", so that every jump is short (a plain sprint jump would clear the river). A pale ring is round the next float.
- **The floats** (`KINDS`, `LINES`; five out, four home, and the bath on both): a straw ring holds 2 s; a tea tray 0.9 s; a barrel rolls its rider on, then goes; the bath, with somebody in it who minds, drifts
  and never sinks. Each rocks and bubbles before it goes, takes 0.45 s to go under and is back about 3 s later.
- **Falling in** costs time only: back to the line's own bank, or to the bath once it has been reached on that line. Dry land between the two ends does not count.
- **How it stands**: each float is a solid (`solids.gd`) in the chunk, moved and lowered in place; the mover does the rest. Its own rule that water stops
  a body on foot means nobody walks off a float, only jumps. With no run on, every top is at -INF: there is nothing there.
- **Reach**, Agility 1, belt on: a jump at a run 4.3 m, from standing 1.9 m; with the second jump 7.4 m and 3.4 m. The gaps between edges are 1.8 to 3.1 m.
- **Prizes**, once each: inside 180 s 80 garlic, 50 s 160, 28 s 350. The robot takes 18 s.
- **Quests** (`quests_city.json`): `city_cross_over` 1400 (olive), `city_cross_tuba` 1410 (horace: with his tuba on the back, and one fall ends it), `city_cross_cert` 1420 (olive: inside 50 s, then
  `frame`, `truth` or `float`). Feats: `cross_over`, `cross_tuba`, `cross_duck`.

Check: `node tools/check.js crossing` (`crossing_bot.gd`; both tiers). `--autoplay=gather --delf-test` with `--crossing-tune=N` for times as three sorts of player, `--crossing-gaps` for jumps against
gaps, `--crossing-shot=N,N` for pictures (0 the gong, 1 the way out, 2 from above, 3 the way home, 4 the bath, 5 the barrel, 6 a ring going, 7 the tuba, 8 as played, 9 the flag).

## The Dye Rush: three vats, two arms (30 Dec 2026)

A small game at Saltcote's Dye Wharf: six white jackets, dyed the colours asked for and hung on the line before nightfall. `game/scripts/dye_rush.gd`
(east pack), a node `overworld_scity.gd` `build` adds to the land once; the meshes stand only while the hero is within 75 m. Everything in it is in the
wharf's own frame (`_wharf_frame`). Save key `dye`: `{best, paid, clean}`. All numbers are at the head of the script.

- **Where**: the knocker (`BOARD`, prompt DYE, GIVE UP while a rush is on) by the road's end, the basket of whites (`BASKET`) beside it, a marked lantern at each vat,
  and the line (`LINE_Z`, `PEGS`) from a bamboo of its own to the end posts of the two drying racks. Only the knocker and the bamboo are solid.
  Dolly stands in the lane between two vats: while a rush is on, somebody who runs straight into her is let round (`_round_her`).
- **Play**: one use button for all of it (`_what`): TAKE, DIP, PULL OUT, HANG, BIN IT, SWAP. It is one entry of `chunk.ents` that goes where the hero goes, as the paper
  round's is, so nobody's TALK gets in the way. The jacket is carried on a bamboo over the back, where its colour shows from behind.
- **Colours**: weld yellow, madder red, woad blue; two make orange, green or purple, all three black. The marks (sun, flame, waves) stand on the vats' lanterns, on the
  jackets and on each order's paper lantern, so that an order is also its recipe and nobody has to tell colours apart. "race_lines" says it in words.
- **The dip**: a ring closes on a band over the hero's head; the band turns gold while a pull is good. Good from 0.60 to 1.15 s in the weld, 0.75 to 1.35 in the madder, 0.95 to
  1.60 in the woad (`VATS`). Sooner is pale (dip again), later or walked away from is ruined, and a white has to be fetched again.
- **Orders**: always two of one dip, the three of two and one black, shuffled, three showing at a time. A jacket nobody wants goes in the river (BIN IT at the line, SWAP at the basket).
- **The crow**: comes after the second jacket is hung and again near the end; six seconds after it lands it has the jacket, unless somebody comes within 2.8 m of it.
- **Prizes**, once each: inside 120 s 80 garlic, 70 s 160, 45 s 350; the first rush with no jacket spoilt 150. More than 24 m off, a duel or a journey ends it.
- **Quests** (`quests_city.json`, giver `mordant`): `city_dye_rush` 1430, `city_dye_black` 1440 (while it asks, a rush is four black jackets, with no times or prizes),
  `city_dye_wrong` 1450 (inside 70 s, then `wrong`, `right` or `arms`). Feats: `dye_rush`, `dye_black`, `dye_brass`.

Check: `node tools/check.js dye-rush` (`dye_rush_bot.gd`, both tiers, about ten minutes). Times for tuning: `--autoplay=gather --delf-test --dye-tune=5` (a perfect
hand, a practised one and somebody new). What stops a body there: `--dye-map`. Pictures: `--dye-shot=N,N` (0 idle, 1 the orders, 2 a dip, 3 the crow, 4 as played, 5 a full
line, 6 the river, 7 a dip as played, 8 the marks), with `--booky=2 --quality=full`.

## Whose time is it: the two games' boards and the sheep's voices (30 Dec 2026)

`game/scripts/south_board.gd` (east pack): a board of best times by the bell at Hawton and one by the news stand at Howarth. Each lists the locals' times,
the hero's in red (the save's `flock.best` or `paper.best`) and other players', heard through the relays and kept in `<game>.heard`. `online.gd` `post_times`
sends both with the fell races' and the archery ground's in the one kept message (`f`, `p`); an older build sends none and is left out. Nothing checks a
stranger's time but `least` and `most`. Another game against the clock joins with a row in `BOARDS`, `wood`, `put`, `solid` and `tick`, and its save key in the
two lists in `online.gd`.

The sheep bleat (`flock.gd` `_baa`): when frightened, when they go in, and now and then from behind a disguise that is being looked at. One at a time, quieter
further off; Gladys has her own, lower. Files `audio/fx/baa*.ogg` from `tools/audio/more_sfx.py`, in no pack. Nobody has listened to them yet.

Check: `south-board` (two players, one after the other); `flock` counts the bleats. Picture: `--autoplay=gather --delf-test --hcity-board=show:flock` or `show:paper`.
