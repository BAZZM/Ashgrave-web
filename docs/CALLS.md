# What is heard from where it is (F3-16, 2 Jan 2027)

`game/land/play_calls.gd`, desktop tier. Places call from where they stand, so that one can be found by ear: louder as the hero nears,
and from its own side. Claude's designs; the sounds are made from numbers and nobody has listened to them yet.

| what | sound | carries | how often |
| --- | --- | --- | --- |
| the leaning pagodas | a low bronze bell | 170 m | every half minute |
| teahouses | the bamboo that fills, tips and knocks | 48 m | 11 to 16 s |
| farms, and fainter and higher the fox shrines | a glass wind bell | 34 m, 16 m | 8 to 18 s |
| lodges, by day | an axe, six strokes and a breather | 60 m | |
| watermills | the wheel's creak and slap | 42 m | each turn |
| the giant's sword, the stone giants | wind across them | 90 m, 60 m | 9 to 21 s |
| the tall banners | cloth | 26 m | 3 to 6 s |
| a hideout of the Quiet Lot nobody has got into | somebody humming, through a wall | 24 m | 7 to 11 s; never again once it is found |

- At most three sound at once. They follow the effects level and mute, and stop while a duel is open.
- Every number is a row of `CALLS`. None in Hearthvale or Greywood (`QUIET`) until the owner has answered on those two scenes.
- The files are `audio/fx/land_*.ogg` (`python3 tools/audio/land_sfx.py`), in no pack: `game/land/far_sound.gd` fetches one the first time it is
  in earshot. The roof creatures' voices (`high_*.ogg`) lie there too since, which freed some 70 KB of the land's pack.
- Check `play-calls`; `--live=calls` switches it on for any other robot.
