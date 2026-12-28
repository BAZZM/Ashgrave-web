extends RefCounted
## Where the largest things of the east land stand (overworld_toff.gd, which has these as its own): apart from it because the
## painted map (land_map.gd) needs them in every region, and the builder's own script takes about 0.2 MB of memory.

## [x, z, width, depth, top over FOOT]. The Cow: four ledges, 3 to 16 up. The Calf: two halves, split.
const COW := [[391.0, 143.0, 8.0, 6.4, 2.9], [399.6, 143.4, 9.2, 7.2, 6.0], [400.5, 152.0, 23.0, 10.4, 11.0], [404.6, 152.6, 13.0, 9.2, 16.0]]
const CALF := [[374.0, 136.6, 5.6, 8.6, 5.9], [379.0, 137.0, 3.7, 7.6, 5.0]]
## Toffley's rows, as Land.TERRACES ([front from, front to, depth, houses], doors to the street), with whether they are gritstone.
const ROWS := [[Vector2(297.6, 55.4), Vector2(302.6, 55.7), -5.5, 1, false], [Vector2(309.0, 56.1), Vector2(317.6, 56.6), -5.5, 2, false],
	[Vector2(351.8, 59.4), Vector2(365.0, 60.8), -5.5, 3, false], [Vector2(333.4, 56.8), Vector2(330.0, 43.2), 5.0, 3, false],
	[Vector2(324.2, 55.6), Vector2(321.2, 43.6), -5.0, 3, false], [Vector2(297.4, 65.4), Vector2(307.2, 66.0), 5.5, 2, true],
	[Vector2(336.6, 67.8), Vector2(350.0, 69.2), 5.5, 3, true], [Vector2(353.0, 69.6), Vector2(362.4, 70.6), 5.5, 2, true],
	[Vector2(309.4, 80.4), Vector2(321.0, 80.4), 5.5, 3, true], [Vector2(330.8, 77.6), Vector2(328.2, 90.4), -5.0, 3, true]]
const TEAHOUSE := Vector2(345.0, 47.6)
## The manor: a hall between two cross wings, [x, z, width, wall height, depth, rise].
const MANOR := [[303.0, 33.4, 7.4, 5.6, 7.0, 2.6], [297.0, 34.2, 4.8, 6.4, 8.6, 2.6], [309.0, 34.2, 4.8, 6.4, 8.6, 2.6]]
const BATHS := Vector2(307.6, 128.2)
## The Tarn: its middle, the way it runs, half its length and half its width.
const TARN := Vector2(290.4, 138.4)
const TARN_DIR := Vector2(0.72, -0.694)
const TARN_L := 6.8
const TARN_W := 3.5

## The cities' roofs for the painted map, [middle x, z, turn in degrees, width, depth]: Toffley's Wells Road and Brook Street
## (overworld_tcity.gd), then Saltcote (overworld_salt.gd, overworld_scity.gd). A copy of their numbers, a terrace as one roof.
const CITY := [
	[254.5, 46.3, 73, 4.3, 5.4], [256.8, 41.5, 51.4, 4.3, 5.8], [261, 38.2, 29.8, 4.3, 5.4], [275.1, 38, -29.8, 4.3, 5.8], [279, 41.6, -51.4, 4.3, 5.4],
	[281.6, 46.2, -73, 4.3, 5.6], [268, 47.8, 0, 8.4, 7.6], [285.4, 71.2, 232, 5.4, 5.6], [276.4, 76.4, 184, 6.2, 5.4], [261.5, 77.2, 0, 15.2, 9.8],
	[383.8, 50.6, 0, 19.5, 6], [400.2, 53.6, 0, 8, 6.6], [393.5, 74.2, 0, 14.2, 7.8],
	[408, -1.3, 0, 32, 10.6], [395.2, -37.1, 0, 17.6, 4.2], [416.8, -37.1, 0, 17.6, 4.2], [395.2, -44.5, 0, 17.6, 4.2], [416.8, -44.5, 0, 17.6, 4.2],
	[399.6, -51.9, 0, 8.8, 4.2], [416.8, -51.9, 0, 17.6, 4.2], [399, -30.7, 0, 5.6, 4.2], [420.4, -30.7, 0, 5.6, 4.2], [393.6, -12, 0, 7.6, 6],
	[368, -51.2, 0, 11.6, 7.6], [377.6, -42.3, 0, 8, 5], [361.7, -34, 90, 13.2, 4.2], [352.9, -36.2, 90, 13.2, 4.2], [430.4, -31.2, 90, 5.2, 3.8],
	[430.4, -46.4, 90, 6.4, 3.8], [460, -42, 90, 6.8, 4.2]]
