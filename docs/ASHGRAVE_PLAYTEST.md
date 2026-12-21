# Ashgrave field test

Preserve existing saves and try a fresh heir in Full, with the cel look and modular figures. Give the clothes and sword a moment to stream in. In a Windows preview, extract the whole folder and launch BonsaiBadmen44.exe. For an offline test, run `BonsaiBadmen44.exe -- --offline --figures=mod`. On the web, try `?quality=full&figures=mod` and repeat on `?quality=safe&figures=mod`.

## The first walk

1. Start at Ballusbag. Press H or tap Moves. Close the card, walk toward the quest marker and use E at a villager. Check the labels against the paving and the tower silhouette.
2. Fight a Field Thrall. Read the arrow and match it on white. Hold Space against a normal cut, then try a sidestep against a slam. Look for the diamonds to refill. Break posture and drag while the opening lasts. A guard break, a parry and a miss should read differently.
3. Try the Gibbet Wood Poacher to deflect a shot, then Gravemaul for the blade lock. Heavy attacks still punish passive guarding.
4. Check I for gear and K for skills. At the smith inspect the next weapon, move between stock pages, and try a garlic hone. A combine consumes a spare and needs Smithing. Check what the smith will buy before selling anything.
5. Check the anvil with a recipe missing a material. Follow the source hint and return after gathering. A newly crafted weapon above the heir's Blade level belongs in the bag until the skill gate opens.
6. Compare the Warden's Brand route with the Pyre Greatsword at Blade 8. Check whether the new ingredient drops encourage a trip into dangerous country. Record travel, failures and repeat fights separately.

## Earning the first hone

Start a fresh heir without screenshot flags. A new heir has zero garlic. The screenshot fixture gives spending money and materials, so it cannot establish how fast a player earns an upgrade.

1. Visit Brannoc in Ballusbag and try the 150 garlic hone. Check the shortfall and select **Find work**, or press **T** at the smith. The existing ember trail and map should point to the Tally Post south of the square.
2. Take a job at the post. Check the target, count and reward. Follow the embers toward its region. Once the trail locates a nearby target it shows the foe's name and distance. Check the map again.
3. Tap the hunt line or press **T** to return to the story. Repeat to pick the job back up. Switching routes should keep both the job and story progress intact.
4. After three qualifying kills, follow the trail back for payment. Claim it once. The active job route should now lead to the smith. Try the hone again. Record the actual total including combat earnings, any spending and the job payout.

The job is saved. The temporary route applies only in this land session. Toggling it off restores the previous story trail setting. The tower and War maps have no land job button.

## Inspecting equipment

Open the bag with I or the Bag button. In the cel look, drag the heir sideways to turn the outfit. The pose holds when you let go. Try this at the smith with a counter between the camera and your boots, then check the back of the cloak and the off hand. Hone or equip an owned item. The portrait uses the live figure, so watch for the changed gear to finish loading.

Close the menu and check that you face the same way in town. Repeat in the tower and in Safe. Full uses a sun disc behind the heir. Safe uses a plain backdrop. Switching tabs should keep your chosen angle, and reopening the bag should bring the idle movement back.

## Reproducible comparisons

Run `python3 tools/forge_path.py 3dcfdee` for the old and new ingredient chains. Starting-node counts express XP thresholds at the testing rate. Travel, better tools and failed attempts change real time. The encounter averages are expectations. They do not guarantee a drop on a particular kill.

The first Jamsheed win still awards 500 garlic with a 1% Ballad-Breaker roll. The last encounter retains its guaranteed reward. No skill IDs, equipment IDs, save keys, network messages, level gap rules or XP multiplier changed. Confirm that an existing heir with a Pyre Greatsword can keep using it and check the new gate after unequipping.

Run `python3 tools/build.py --check`, `python3 tools/content_lint.py`, `python3 tools/members.py`, `node tools/check.js --quick`, `node tools/check.js gather loot` and `node tools/check.js budget` from the repository root. Render comparison scenes with `node tools/shots.js --regions --quality=full --scale=1 out`. The modular capture waits for the heir and animation clips. The scene regression tests use their established fixed figure set.

## Decisions for playtesting

Watch how often players can improve their blade before unlocking the next tier. Compare the price of a hone against the effort of finding a spare. Check readability on a physical phone, especially when several foes attack together. Keep the existing War changes on hold while melee reach and ranged matchups are investigated separately.

## Reading a duel and earning a keepsake

Use the cel look, modular figures and attack assistance. In the tower, look for the Cinder Warden on stair one and Gravemaul on stair three. In the land, try a Poacher, then a quest boss such as the Drowned Abbess. Play a second time with attack assistance off. PvP and the classic presentation keep their existing combat prompts.

- Major foes show one counter and the Hollow Assassin keepsake available for that encounter. A shared trophy already earned on another route says **Claimed**. The boss portraits are existing story illustrations. The duel uses the live modular figures.
- A count beside the parry or dodge instruction gives the current swing and total swings. The last attack can still be a feint. Wait for the timing cue. The first warning has a lower tone for a dodge or a heavy blow and a higher one for an incoming shot. A perfect deflection returns the shot.
- After a completed chain, look for **Open / Strike**. Drag to cut before the gold line runs out. A posture break still has its own execution prompt. A guard crush, a missed thrust or a failed deflection can now change the advice on the result screen.
- On a first victory, compare the seal in the recap to the one on the opening card. Open Gear with **I**, choose **Lineage**, then **Hollow Assassin**. A mark is worn automatically. **My Look** clears a temporary preview. Level milestones are 1, 10, 25, 45, 70 and 90 in the combined combat level.
- Repeat a floor or beat the alternate foe. Check for **Claimed** and no second reward chime for that trophy. Sparing Gaz still counts. Existing cutscenes, mercy choices, ending text, loot and combat timing are preserved.

For a disposable automated Windows encounter use `BonsaiBadmen44.exe -- --offline --figures=mod --autoplay=x --kind=guardian --floor=3 --skills=20 --cutscene=card`. This simulates a tower fight and quits at the result. Use a regular game to inspect the recap. A test jump can mark earlier tower floors as cleared. Only the fought guardian's newly earned keepsake belongs on its recap.
