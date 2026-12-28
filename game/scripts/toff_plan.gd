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
