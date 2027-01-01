# Playtest 11: the north road

Pictures and logs: project files, `playtest-11/road/` (`*_before.png`, `*_after.png`).

## Changed

- **Boundary.** A red gate stands over the road at (0, -40), 14 m outside the wall. The town's paving runs out to it and stops there, two stone guardians flank the way, and a broken field fence runs off both sides. The fence blocks nothing, like the game's other fences. From the street the gate stands between the two towers with the Ashgrave behind it. Files: `overworld_spots.gd` (`GATES`, `GATE_FENCE`, `WAYSIDE`), `ground_ink.gd` (`TOWN_END`), `overworld_cel_town.gd`.
- **Phone.** A plain gate of four blocks in `overworld_places.gd` `TOWN_BLOCKS`, in materials the town already uses. No paving or fence there.
- **Snags.** A hero who walks into something round (Maren, the hearth, a trunk) now slips round it unless met square on (`overworld_terrain.gd` `slide`). The ember trail goes round people, hearths and stations, and passes beside Ballusbag's hearth, where its roads used to meet in the fire (`overworld_guide.gd`).

No foe, encounter, save key, font size, shader or material was added.

## With and without First Blade

`play_probe.py route`, seeds 1 to 5, 10x XP, game seconds from launch:

| | First fight, before | First fight, after | Snags a run, before | Snags, after | First fight |
|---|---|---|---|---|---|
| Without | 76 to 85 | 73 to 74 | 2 to 5 | 0 in 5 runs | level 22 Pyre Guard at the tower; lost |
| With | 39 to 45 | 37 to 44 | 0 to 2 | 0 in 5 runs | level 2 Field Thrall by the wall; won in under 10 s, no hits |

The robot stands idle in the first fight without First Blade, so that loss is by design. What counts is that it followed the road all the way to the tower and met nobody: the first foe it then sought was 20 levels too strong. Every run went on to the next objective.

## Checks

- Pass: smoke, load, gather, hints, agility, agility-real, view, elflamps, board, hall-find, map, cleanse. Town and north field: no cut-off patch or stuck drop in 80.
- **`pin-scenes` fails, and the pins were not touched.** The north gate's ground is loaded in two pinned scenes. Hearthvale: two new meshes and one more guardian, `mesh_objects` 254 to 256, `nodes` 824 to 827. Greywood: one new mesh and one guardian, `mesh_objects` 235 to 237, `nodes` 776 to 778. The tower hall is identical.
- Download (gzip MB): core 2.7131 to 2.7134 of 2.75, desktop add-on 3.7752 to 3.7754, east and land unchanged. Memory was not measured.

## Still wrong

- Beyond the gate the desktop road is hard to tell from the field. That is the ground shader, which every region shares.
- At walking distance the Thrall's dark body sinks into the dark ground; its hat and red eyes carry it. In the duel it and its tell read well.
- The elflamp at (4, -32) overlaps the gate's right end when seen from the threshold.
- A Field Thrall can stand about (-28, -20), at the keep's corner tower. The trail cannot reach it and turns back and forth inside the wall. This was so before.
- In one run of an earlier build of this lane, pressing E by Sister Wren did not move her errand on and the robot went astray. Probably a passing villager took the talk; not proven, and not seen in the final ten runs.
- `tools/region_plan.py` was run and its result thrown away: on unchanged code it already moves existing farms and the mill. Nothing was added to `regions.json`.
