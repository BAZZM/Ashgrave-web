# Questions for the owner

Each has a suggested answer. Nothing below blocks play: the build uses the suggestion.

## Decisions this slice commits to

Part one commits to bible section 10 decisions 1 (Maren is the letter's "Brother"), 2 (the blood cannot die outside the tower), 4 (the Duelist is the first heir), 5 (Maren scratched "A lie.") and 6 (the Regent is Ansel). The owner has not reviewed them. Changing 1 or 4 means rewriting `a2_letter` or `a2_ending`; changing 5 removes `side_lie`; changing 6 is two lines.

## (a) Canon problems

1. The Chandler "sells to both", yet Maren has never passed the gate and no heir came back before this one. Suggest: he trades through the gate at night. (Part two.)
2. After taking the throne, who is the player? Suggest: taking the throne starts a new bloodline (one line in `duel.gd` `take_throne`), so the Usurper is the last heir, the player is the next, and Maren counts one more; this matches bible section 8. Needs the owner: the other option is that the crowned player stays and the Usurper is a stranger.
3. Bandits are "of the blood", but the blood cannot die outside the tower. Suggest: they wake on the hearthstone (`side_isolde` says so).
4. The ember seam is "dead", but ember veins are mined everywhere. Suggest: the ore is cold since the Burning until a forge wakes it (`a2_mark`).
5. The shrine burns "one flame per heir", but the shipped shrine is one light, called a waymark in Act 1. Suggest: drop the flames.
6. Item rewards give nothing when the item is already owned, while the caption says "Received". This hits every item reward (`ward`, `pyre_greatsword`, the Warden's Brand, and the Oath Ring, forgeable at Smithing 28 though Maren calls it the first heir's). Suggest: pay gold in its place when owned.
7. Maren's idle line for `loop>=1` needs one variant per ending, which needs the ending stored. Suggest: store it in `duel.gd` `spare()`. Part one has the throne and not-throne variants only.
8. The bible says an heir who dies on the stair burns; the Keeper's shipped line says she buried them. Part one answers with graves the length of a sword. Suggest: keep.
9. The bible says marigold grows only hearthward; on the map it grows everywhere but Mirefen, the Ashlands and the Ruins. Part one says it stops where ashbloom starts. Suggest: keep.
10. Part one calls Maren "he"; Act 1 never does. The bible's "two brothers" supports it. Suggest: keep.
11. Oswin and Nan stand in the world from the first minute, including Act 1's altar scenes, and say only idle lines until `a1_stair` is done. Suggest: keep.

## (b) Facts my text invents

Suggested answer: keep all, but confirm 1 and 3 one by one, because Act 3 stands on them.

1. A sluice between the Cisterns and the pyre, which needs a hand on it from inside. Whoever turns it stays inside. The Sisters would not write that down, and the hexers left over it. This prices any flood ending at one of the blood.
2. The Duelist was Maren's own child, a daughter (`a2_ending`).
3. Every heir swore the oath at the altar in front of Oswin. The first was Maren's child; he corrected one word of hers and she swore again.
4. Maren's brother is Ansel, the Regent. Maren has not said the name since the first heir went up.
5. Maren sent a rook up before each heir; none came back and none was answered (`a2_letter`).
6. The family's mark is struck under the grip of every blade, and on the Gravemaul's plates and the Stone Brutes.
7. Ember ore is cold until a forge wakes it.
8. Wren keeps a cloak cut to the player's measure (`side_cloaks`).
9. Maren scratched "A lie." under the oath himself with a cinder shard, after the tenth heir (`side_lie`).
10. Bandits wake on the hearthstone in Hearthvale.
11. Thralls' bone can be burned or buried, and the warmth calls the burned (`side_thralls`).
12. Oswin has kept the altar for two hundred years.
13. Hearthvale leaves bread out for the heirs (`side_bread`).
14. The Keeper of the Grave Gate keeps graves the length of a sword (`a2_letter`).
15. The Drowned Crown was worn for years and never let out (`a2_flood`).
16. ~~The thirtieth wrote to Wren of a Sworn who sells on the stair, and he may hold the sluice key (`a2_flood`).~~ Withdrawn 16 Dec: the line is gone from `a2_flood`. The key went down with the Drowned Abbess when the Bell sank (`a2_bell`).
17. The Sisters dug as far as the sluice and stopped (`a2_flood`).
18. Maren sent his own child first so as not to ask it of a stranger (`a2_ending`).
19. Maren did not write the oath; he swore it (`a2_ending`).
20. Two Keepers stand over the altar and forbid a reading aloud (`a2_rune`).
21. The Trader sold the poached venison back to the vale at half price (`side_trader`).
22. The warmth once reached past the standing stones; Tam grew beans there as a boy (`side_marigold`).

## (c) What Act 3 needs decided first

1. The ending stored, so that Maren and others can speak per ending.
2. Who the player is after the throne (a2).
3. Whether Maren can leave the hearth.
4. The hearth choice per ending. If choices cannot be made conditional in the engine, this must be one quest per ending.
5. A `cinders` reward key (the quest engine pays gold, XP, items, mats and lore only).
6. A way to hide an NPC by flag.
7. The second dungeon (the dead seam), if `a3_seam` is kept. The Foundry and Court are tower tiers and exist.
8. Whether Wren's flood happens, and whose hand is on the sluice, now that `side_hexer` has set its price.
9. A new bloodline on taking the throne (a2).

## 16 Dec 2026: rulings recommended, put to the owner 16 Dec

From `ACT3_PLAN.md` section 1. They are recommendations: the owner was asked on 16 Dec and had not answered when Act 3 was written. Act 3 as built (`ACT3.md`) uses all nine, so each is marked with what changes if the owner says no.

|#|Ruling (recommended, put to the owner 16 Dec)|Answers|If the owner says no|
|---|---|---|---|
|1|Act 3 follows the lore brief: the Choir takes Kayleigh, the Ashborn raid, the Glass Fields, the rite at Crown's Ruin, the Unburied King, Jamsheed on the tower road, the Pyre Court. `a3_banner` and `a3_seam` are cut.|(c)7|The whole act|
|2|The Drowned Abbess closes Act 2 and holds the sluice key. `a2_key` and `a2_roost` are cut.|(a)1 (no longer arises: no trader deals with Maren)|`a2_bell`, one line of `a2_flood`|
|3|Four endings: `finish`, `spare`, `throne`, `flood`. The flood needs the sluice key and a hand of the blood on the sluice, and that hand stays inside: Maren's if he heard the letter and is asked, else the heir's own.|(a)7, (c)1, (c)4, (c)8|`a3_sluice`, the flood variants of `a3_court` and `a3_after`, the flood idle lines|
|4|Taking the throne starts a new bloodline: the crowned heir is the Usurper King and the next heir climbs.|(a)2, (c)2, (c)9|The `throne` variants of `a3_after` and the idle lines (all addressed to a new heir), captions T2 to T4|
|5|Kept canon: the Duelist is Maren's daughter and the first heir; the Keeper of the Grave Gate is the dead king's queen, mother of Ansel and Maren; the Unburied King is their father. (b)1 to (b)22 stand.|(b), bible decisions 1, 4, 6|`a3_rite`'s finish (Maren: "My father"), the King's death bark|
|6|No hearth menu. Consequences come from flags already written, read by `requires`, `if` variants and conditional choices.|(c)4|Nothing to rewrite; a menu would be new work|
|7|Every ending has an epilogue (`a3_after`): a walk round Ballusbag, one last line each, and the loop goes on.|REVIEW_S3 section 0|`a3_after`|
|8|(a)1 to (a)11 take their suggested answers. (a)6: an item reward already owned pays 60 garlic.|(a)|Act 3 gives no item rewards, so nothing|
|9|Maren may leave the hearth exactly once: to hold the sluice.|(c)3, (c)6|`a3_sluice`'s first choice, Hobb at the hearth|

Part (c) is answered by these: 1 by ruling 3 (the engine stores `ending`), 2 and 9 by ruling 4, 3 by ruling 9, 4 by ruling 6, 5 and 6 by the engine lane (`cinders`, `npc_show`), 7 by ruling 1, 8 by ruling 3.

## Still open after Act 3

1. The nine rulings above, until the owner answers.
2. Bible section 10, decisions 1, 2, 4, 5 and 6 are still unreviewed, and Act 3 now stands on 1, 4 and 6 as well.
3. **The climb after a flood.** The text says the pyre is drowned, the hearth is out, and the barrow gives up an heir all the same ("Nobody told the barrow"). It does not say what burns at the top of the tower on the next climb. Suggest: the water goes down and the fire relights on the next heir's blood, and somebody in the vale says so on `loop>=2`; not written.
4. **Maren after a flood he held, on later climbs.** He is hidden while `ending=flood`. If a later climb ends another way, the flag changes and he would stand at the hearth again. Suggest the engine keep him gone for good (a flag of its own); his idle entry for that state is empty.
5. **Jamsheed after `a3_ledger`.** The roaming Jamsheed should stop appearing once `jam` is written; killed or sent after the Tallymen, he is not hunting heirs. For the gameplay lead.
6. **Kayleigh as the thirty-second.** Left open on purpose by `finish`, `spare` and `throne` (Maren has dressed no stone; Hobb watches him). Both floods close it ("So it can't be me now").
7. **`cast_glowy` half done when she is taken.** If the salve is still owed, she takes it after she is home. Not wrong, a little odd.
8. **Tyler stays by the altar** whichever way `cast_hush` went (with `vale` he "got as far as the bridge and come back").
9. **Stair names.** The game now calls the tiers the Bone Gate, the Sumps, the Foundry, the Unsent Roost and the Undying Pyre. Act 3 says "the fifth stair", "the second stair", and in three captions "the Cisterns", "the roost" and "the Pyre Court" (the plan's and the bible's names). Say which the captions should use.
10. **"A Hand on the Sluice"** is 20 characters against a 16-character rule for quest names. It fits the tracker with its step line. Keep, or rename "The Sluice Hand".
11. **Bible section 8** still describes the hearth choice (bank, send Maren up, douse). Ruling 6 cuts it; the bible has not been edited.

## (d) Facts Act 3's text invents

Small and local, as the style sheet asks. Suggested answer: keep all; look at 1, 9 and 10, which carry weight.

1. Gaz was walked out past the stones at seven **by the vale**, because the dead came to his window. Maren did not order it and did not stop it, and wrote him down as lost (`a3_glass`). The brief says only "thrown out as a lit child".
2. Gaz's family had "the bottom house" in Ballusbag. Being lit, he can hold the hearth's coal in his bare hand.
3. Spared, Gaz goes on to Crown's Ruin of his own accord, holds the door, and carries Kayleigh home on his shoulders.
4. Kayleigh has been lit since she was four. Her mother and Hobb hid it, from the vale more than from the Choir.
5. The Choir leave red thread tied on the door knocker.
6. Hobb buries the three raiders in the heirs' barrows: the first bodies he has ever had.
7. Jamsheed took Ledger Dunn's chained ledger, and struck the price off the player's page himself.
8. The Unburied King calls for Ansel and Maren by name and asks for his pick. Maren: "He was in his shaft before the oath had words."
9. Maren will not hold the sluice if the letter was kept: he does not know what his brother wants. This is the story's reason for ruling 3's condition.
10. What a flood costs, shown: the first frost in two hundred years, ice on the lake, hearthbloom that will not open, bread that will not rise, the dead standing still and facing where the hill was, Kayleigh's wrists gone out, Hobb expecting that some of the vale will not see spring. With the heir's hand: Maren grows old in a night ("Look at my hands"), and the arms are found wet in the barrow with the new heir.
11. After a sparing: Kayleigh's wrists go dim, the ground stops humming, the dead stand facing the dark hill, the bread on the hearthstone is eaten for the first time, hearthbloom stops a row short.
12. After the throne: the tower sends down the arms of an heir who is not dead; the hum is pitched higher; the warm line moves out a row.
13. After a finish: the pyre "went out for the space of a breath and come back brighter"; the hum is louder.
14. The sluice is turned by a wheel. Wren told Maren how it turns; he wrote nothing down. He goes up in his good cloak, and a grey cloak is caught on the wheel afterwards.
15. Maren promised Kayleigh's mother, twice, that the child would not be sent (said only if he held the flood).
16. The Drowned Abbess taught Wren the craft, went down with the Bell with the key on its cord, and oiled it "every week of her life and, it seems, after". Wren quotes her line about buckets.
17. Two heir letters (after the throne, and after a flood the heir held) and the Regent's two lines at the flood: the caption table in `ACT3.md`.
18. Smaller still: Tyler hid in a barrel; Kayleigh bit a cantor; an Ashborn blade with no mark on it in Brannoc's doorpost; Brannoc cutting the next straps early; Wren wearing the cloak she cut for the last heir.
