# Proving programs: what they found

commit 62cc236 + edits at 2026-11-25 08:48. Level `2527421243`, simulation `8866c69a`, merged 2026-11-25 09:30 by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/2527421243_8866c69a/`); rerun with `tools/prove/run_all.sh`.

## Surfaces

```
SURFACES  level 2527421243  simulation 8866c69a  226 of 226 chunks
patches 45129 of 45129: reached 32820 (72.7%), not reached 12309 (every one listed with its reason in never_reached.tsv.gz)
open borders of the mesh driven at: 3618 (1805 buried, 34 with no approach)
runs 939536, simulated 148.4 hours; of them off the map and not judged: 68022
runs by rendered frames a second: 120 fps 99306, 30 fps 78802, hands still (any fps) 761428
runs with still hands repeated at 30 fps: 1881, of them different: 0
looked straight down every 25 cm over the whole play area: 167779 places, with nothing below: 0 

check                   runs     share   by fps; worst objects (state)
through board             38      0.0%   120 fps 7, 30 fps 4, hands still (any fps) 27
                                        forecourt/Transformer Pads (AIR>RIDE) 12; terrace/The Turnaround (RIDE>AIR) 4; forecourt/Transformer Pads (RIDE>RIDE) 3; terrace/Undercroft Bank East (RIDE>RIDE) 3; doubleset/Upper Eight (RIDE>RIDE) 2; plaza/The Weighbridge (AIR>RIDE) 2; plaza/The Weighbridge (RIDE>RIDE) 2; forecourt/Retaining Bank (AIR>AIR) 2; forecourt/Retaining Bank (AIR>RIDE) 2; terrace/Undercroft Bank West (RIDE>AIR) 2
through legs              21      0.0%   120 fps 3, 30 fps 3, hands still (any fps) 15
                                        forecourt/Transformer Pads (AIR>RIDE) 12; doubleset/Upper Eight (AIR>RIDE) 2; plaza/The Weighbridge (AIR>RIDE) 2; forecourt/Transformer Pads (RIDE>RIDE) 2; fishladder/Eel Rail (AIR>RIDE) 1; doubleset/Lower Handrail (RIDE>RIDE) 1; doubleset/Upper Handrail (RIDE>RIDE) 1; terrace/Undercroft wall (RIDE>RIDE) 1; hall/Balcony Handrail (RIDE>RIDE) 1
inside                    17      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 15
                                        fell in there: Hit the wall (RIDE>BAIL) 4; terrace/Undercroft wall (RIDE>RIDE) 2; terrace/Undercroft front (AIR>AIR) 2; hall/Control Balcony (RIDE>RIDE) 2; terrace/Undercroft Bank East (RIDE>RIDE) 2; terrace/Undercroft Bank West (RIDE>RIDE) 2; hall/Control Balcony (AIR>AIR) 1; terrace/Undercroft Bank East (AIR>AIR) 1; spillway/Sluice Gates (RIDE>RIDE) 1
off the map             4619      0.5%   120 fps 533, 30 fps 407, hands still (any fps) 3679
                                        bounds/Boundary wall (AIR>AIR) 3774; plaza/Gatehouse (AIR>AIR) 625; spillway/Sluice Gates (AIR>AIR) 144; bounds/Boundary wall (RIDE>RIDE) 69; plaza/Gatehouse (RIDE>RIDE) 4; spillway/Sluice Gates (RIDE>RIDE) 2; plaza/Gatehouse (WALL>WALL) 1
stuck                      8      0.0%   120 fps 8
                                        plaza/Gatehouse (RIDE>RIDE) 4; plaza/Tree (RIDE>RIDE) 2; spillway/Flip Landing (RIDE>RIDE) 1; plaza/Gauge Pool (RIDE>RIDE) 1
lost the ground          272      0.0%   120 fps 9, 30 fps 20, hands still (any fps) 243
                                        basin/Gate Pier (RIDE>AIR) 45; basin/East Mouth (RIDE>AIR) 32; basin/West Mouth (RIDE>AIR) 28; outfall/Outfall Hip (RIDE>AIR) 24; channel/Tailrace channel (RIDE>AIR) 21; outfall/Outfall North Wall (RIDE>AIR) 20; outfall/Outfall East Wall (RIDE>AIR) 20; hall/Pit Two (RIDE>AIR) 19; basin/Basin Hip (RIDE>AIR) 18; channel/Viaduct Pier Four (RIDE>AIR) 16
stopped                  249      0.0%   120 fps 31, 30 fps 31, hands still (any fps) 187
                                        fishladder/Fish steps landing (RIDE>RIDE) 40; fishladder/Eel Rail (AIR>BAIL) 38; fishladder/Fish steps landing (RIDE>BAIL) 15; doubleset/Upper Handrail (AIR>BAIL) 15; doubleset/Lower Handrail (AIR>BAIL) 14; forecourt/Bus Rail (AIR>BAIL) 8; hall/Number Three (AIR>BAIL) 7; channel/Tailrace channel (RIDE>BAIL) 6; penstocks/East Penstock (RIDE>AIR) 5; penstocks/West Penstock (RIDE>AIR) 5
eye jump                 945      0.1%   120 fps 215, 30 fps 159, hands still (any fps) 571
                                        hall/Window (AIR>AIR) 55; plaza/Gauge Pool (RIDE>AIR) 52; hall/Hall North Wall (AIR>WALL) 40; bounds/Boundary wall (AIR>WALL) 39; fishladder/Eel Rail (AIR>AIR) 23; hall/Window (AIR>WALL) 23; hall/Hall South Wall (AIR>WALL) 23; fishladder/Eel Rail (RIDE>AIR) 22; fishladder/Eel Rail (AIR>RIDE) 22; doubleset/Lower Eight (AIR>RIDE) 20
hard landing              53      0.0%   120 fps 4, 30 fps 8, hands still (any fps) 41
                                        plaza/Valve Cap (AIR>RIDE) 13; penstocks/East Penstock (AIR>RIDE) 7; penstocks/West Penstock (AIR>RIDE) 4; spillway/Flip Landing (AIR>RIDE) 4; hall/Hall North Wall (AIR>RIDE) 3; hall/The Headrace (AIR>RIDE) 3; fishladder/Towpath (AIR>RIDE) 2; spillway/Flip Bucket (AIR>RIDE) 2; outfall/Outfall and levee (AIR>RIDE) 2; hall/Pit One Spout (AIR>RIDE) 2
jump (note)             4410      0.5%   120 fps 839, 30 fps 560, hands still (any fps) 3011
                                        fishladder/Eel Rail (AIR>AIR) 308; plaza/Planter One (RIDE>RIDE) 228; hall/Turbine hall (AIR>AIR) 155; plaza/Headworks plaza (AIR>AIR) 149; bounds/Boundary wall (AIR>AIR) 139; hall/Hall South Wall (AIR>AIR) 133; plaza/Planter Two (RIDE>RIDE) 133; terrace/Terrace and undercroft (AIR>AIR) 125; fishladder/Eel Rail (RIDE>RIDE) 112; outfall/Outfall and levee (AIR>AIR) 108
snap (note)             6433      0.7%   120 fps 874, 30 fps 690, hands still (any fps) 4869
                                        doubleset/Lower Eight (AIR>RIDE) 242; basin/Gate Pier (AIR>RIDE) 241; hall/Pit Two (AIR>RIDE) 233; fishladder/Eel Rail (AIR>RIDE) 230; channel/Viaduct Pier Two (AIR>RIDE) 163; channel/Viaduct Pier One (AIR>RIDE) 157; channel/Viaduct Pier Four (AIR>RIDE) 157; basin/East Mouth (AIR>RIDE) 152; channel/Viaduct Pier Three (AIR>RIDE) 151; basin/West Mouth (AIR>RIDE) 144
graze board (note)       187      0.0%   120 fps 25, 30 fps 21, hands still (any fps) 141
                                        doubleset/Lower Eight (AIR>AIR) 22; fishladder/Fish Steps Four (AIR>AIR) 10; terrace/Undercroft wall (RIDE>RIDE) 10; fishladder/Fish Steps Five (AIR>AIR) 9; terrace/Terrace Ledge Four (AIR>RIDE) 9; terrace/The Turnaround (AIR>RIDE) 9; doubleset/Upper Eight (AIR>AIR) 8; hall/Marble One (AIR>RIDE) 8; hall/Marble Two (AIR>RIDE) 7; fishladder/Fish Steps Six (AIR>AIR) 7
through body               0
below                      0
hang                       0
swallowed lip              0
stall stop                 0

every one of these in full in reproductions.jsonl (start, speed, inputs by tick); the first of each object:
  through board  bounds/Far bank  WALL>AIR  tick 67  start air pos (-50.00739, 2.365696, 37.43095) vel (-2.819078, 4.1202, -1.02606) up (0.0, 1.0, 0.0) fwd (-0.939693, 0.0, -0.34202) seed 22611, mash, inputs [[0, 1.0, -1.0, 17], [4, 1.0, -1.0, 49], [16, 1.0, -1.0, 53], [24, 1.0, -1.0, 21], [28, 1.0, -1.0, 29], [40, 1.0, 1.0, 29], [60, 1.0, 1.0, 25], [72, -0.5, 1.0, 
  through board  doubleset/Upper Eight  AIR>RIDE  tick 34  start air pos (-22.34581, 3.994839, -21.61358) vel (-2.74962, 0.41601, -0.621925) up (0.0, 1.0, 0.0) fwd (-0.975361, 0.0, -0.220613) seed 27071, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  doubleset/Upper Eight  RIDE>RIDE  tick 35  start air pos (-22.34581, 3.994839, -21.61358) vel (-2.74962, 0.41601, -0.621925) up (0.0, 1.0, 0.0) fwd (-0.975361, 0.0, -0.220613) seed 27071, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  forecourt/Retaining Bank  AIR>AIR  tick 35  start ride pos (-32.55489, 2.6, 6.755865) vel (-7.517541, 0.0, -2.736161) up (0.0, 1.0, 0.0) fwd (-0.939693, 0.0, -0.34202) seed 32913, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  forecourt/Retaining Bank  AIR>RIDE  tick 39  start ride pos (-32.55489, 2.6, 6.755865) vel (-7.517541, 0.0, -2.736161) up (0.0, 1.0, 0.0) fwd (-0.939693, 0.0, -0.34202) seed 32913, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  forecourt/Transformer Pads  AIR>RIDE  tick 40  start air pos (-27.92, 3.505, -0.92) vel (0.0, 0.27, 0.0) up (0.0, 1.0, 0.0) fwd (-0.897499, 0.0, 0.441017) seed 39186, mash, inputs [[0, 0.0, -1.0, 2], [4, 0.0, -1.0, 6], [8, 0.0, -1.0, 2], [32, -0.5, -1.0, 2], [36, -0.5, -1.0, 18], [40, 0.0, -1.0, 18], [44, 0.5, -1.0, 18], [48, 0.5, -1.0, 5
  through board  forecourt/Transformer Pads  RIDE>RIDE  tick 41  start air pos (-27.92, 3.505, -0.92) vel (0.0, 0.27, 0.0) up (0.0, 1.0, 0.0) fwd (-0.897499, 0.0, 0.441017) seed 39186, mash, inputs [[0, 0.0, -1.0, 2], [4, 0.0, -1.0, 6], [8, 0.0, -1.0, 2], [32, -0.5, -1.0, 2], [36, -0.5, -1.0, 18], [40, 0.0, -1.0, 18], [44, 0.5, -1.0, 18], [48, 0.5, -1.0, 5
  through board  hall/Bus Gallery  RIDE>RIDE  tick 63  start air pos (29.76644, 3.386066, -11.28258) vel (-5.419833, -2.739531, -11.9874) up (0.0, 1.0, 0.0) fwd (-0.411976, 0.0, -0.911195) seed 53271, mash, inputs [[0, 0.0, 1.0, 8], [2, 0.0, 0.0, 8], [3, 0.0, 0.0, 24], [7, 0.0, 0.0, 56], [8, 1.0, 0.0, 56], [9, 1.0, 0.0, 60], [10, 1.0, 1.0, 60], [11, 1.0, 1.0, 52], [12, 1.
  through board  hall/Hall North Wall  AIR>WALL  tick 22  start air pos (14.4, 8.416718, -18.4) vel (5.656854, 1.734179, -5.656854) up (0.0, 1.0, 0.0) fwd (0.707107, 0.0, -0.707107) seed 5989, mash, inputs [[0, 0.0, 1.0, 0], [1, 0.0, 1.0, 8], [2, 0.0, -1.0, 8], [7, 0.0, -1.0, 12], [8, 0.0, 1.0, 12], [9, -0.5, 1.0, 12], [14, -0.5, 1.0, 44], [16, -0.5, 1.0, 12], [19
  through board  penstocks/West Headwall  RIDE>RIDE  tick 50  start ride pos (14.46447, 2.420782, -31.35012) vel (1.983091, 1.538336, 13.77319) up (0.048246, 0.991873, -0.117729) fwd (0.141649, 0.109881, 0.9838) seed 15418, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  penstocks/West Penstock  AIR>RIDE  tick 48  start ride pos (14.46447, 2.420782, -31.35012) vel (1.983091, 1.538336, 13.77319) up (0.048246, 0.991873, -0.117729) fwd (0.141649, 0.109881, 0.9838) seed 15418, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  plaza/The Weighbridge  AIR>RIDE  tick 13  start air pos (-8.785696, 6.129949, -37.31956) vel (-8.061206, -8.908535, -5.746038) up (0.0, 1.0, 0.0) fwd (-0.814305, 0.0, -0.580438) seed 47372, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  plaza/The Weighbridge  RIDE>RIDE  tick 14  start air pos (-8.785696, 6.129949, -37.31956) vel (-8.061206, -8.908535, -5.746038) up (0.0, 1.0, 0.0) fwd (-0.814305, 0.0, -0.580438) seed 47372, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/East Wing Wall  AIR>AIR  tick 23  start air pos (48.0, 1.583385, 9.926666) vel (-5.656854, 1.734179, -5.656854) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, -0.707107) seed 3394, mash, inputs [[0, 1.0, 0.0, 32], [2, 1.0, 0.0, 40], [4, 0.5, 0.0, 40], [9, 0.5, 0.0, 42], [12, 0.5, 1.0, 42], [15, 0.5, 1.0, 106], [16, 0.0, 1.0, 106], [17, 0.0, 1.0, 98], [
  through board  terrace/The Turnaround  RIDE>AIR  tick 27  start air pos (22.85252, 0.186066, 7.470924) vel (13.1557, -1.87358, 2.746446) up (0.0, 1.0, 0.0) fwd (0.978896, 0.0, 0.204359) seed 35027, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/Undercroft Bank East  RIDE>AIR  tick 27  start air pos (32.25252, 0.186066, 2.529077) vel (13.1557, -1.87358, -2.746446) up (0.0, 1.0, 0.0) fwd (0.978896, 0.0, -0.204359) seed 51101, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/Undercroft Bank East  RIDE>RIDE  tick 40  start air pos (31.10897, 0.186066, 3.456561) vel (12.27193, -2.739531, -4.740481) up (0.0, 1.0, 0.0) fwd (0.932822, 0.0, -0.360337) seed 46208, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/Undercroft Bank West  RIDE>AIR  tick 27  start air pos (25.74748, 0.186066, 2.529077) vel (-13.1557, -1.87358, -2.746446) up (0.0, 1.0, 0.0) fwd (-0.978896, 0.0, -0.204359) seed 58444, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/Undercroft Bank West  AIR>AIR  tick 53  start air pos (25.1701, 0.349949, 5.379578) vel (-5.241497, -8.908535, -8.398019) up (0.0, 1.0, 0.0) fwd (-0.529471, 0.0, -0.848328) seed 11604, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/Undercroft Bank West  AIR>RIDE  tick 57  start air pos (25.1701, 0.349949, 5.379578) vel (-5.241497, -8.908535, -8.398019) up (0.0, 1.0, 0.0) fwd (-0.529471, 0.0, -0.848328) seed 11604, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  terrace/Undercroft front  AIR>WALL  tick 31  start air pos (32.82235, 1.882888, 10.6) vel (7.517541, 2.151189, -2.736161) up (0.0, 1.0, 0.0) fwd (0.939693, 0.0, -0.34202) seed 16548, mash, inputs [[0, 0.0, 0.0, 8], [1, 0.0, 0.0, 24], [2, 0.0, 1.0, 24], [3, 0.0, 1.0, 16], [4, 0.0, 1.0, 20], [10, 0.0, 1.0, 52], [11, 0.0, 0.0, 52], [12, 0.0, -1.0, 52], [14,
  through board  terrace/Undercroft front  WALL>WALL  tick 32  start air pos (32.82235, 1.882888, 10.6) vel (7.517541, 2.151189, -2.736161) up (0.0, 1.0, 0.0) fwd (0.939693, 0.0, -0.34202) seed 16548, mash, inputs [[0, 0.0, 0.0, 8], [1, 0.0, 0.0, 24], [2, 0.0, 1.0, 24], [3, 0.0, 1.0, 16], [4, 0.0, 1.0, 20], [10, 0.0, 1.0, 52], [11, 0.0, 0.0, 52], [12, 0.0, -1.0, 52], [14,
  through board  terrace/Undercroft wall  RIDE>RIDE  tick 8  start ride pos (30.0, -0.6, 0.5) vel (9.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (1.0, 0.0, 0.0) seed 51467, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  doubleset/Lower Handrail  RIDE>RIDE  tick 49  start air pos (-18.68014, 3.544605, -13.16154) vel (-2.211859, 1.44207, 2.026741) up (0.0, 1.0, 0.0) fwd (-0.737286, 0.0, 0.67558) seed 47655, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  doubleset/Upper Eight  AIR>RIDE  tick 34  start air pos (-22.34581, 3.994839, -21.61358) vel (-2.74962, 0.41601, -0.621925) up (0.0, 1.0, 0.0) fwd (-0.975361, 0.0, -0.220613) seed 27071, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  doubleset/Upper Handrail  RIDE>RIDE  tick 49  start air pos (-18.68015, 4.744605, -23.54156) vel (-2.211755, 1.44207, 2.026855) up (0.0, 1.0, 0.0) fwd (-0.737252, 0.0, 0.675618) seed 13920, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  fishladder/Eel Rail  AIR>RIDE  tick 7  start ride pos (-39.52597, 2.34639, 0.619462) vel (-2.911409, -7.030032, 11.7517) up (-0.923904, 0.382624, 0.0) fwd (-0.207958, -0.502145, 0.839407) seed 31178, mash, inputs [[0, -1.0, 1.0, 8], [3, -1.0, 1.0, 40], [7, 0.0, 1.0, 40]]
  through legs  forecourt/Transformer Pads  AIR>RIDE  tick 40  start air pos (-27.92, 3.505, -0.92) vel (0.0, 0.27, 0.0) up (0.0, 1.0, 0.0) fwd (-0.897499, 0.0, 0.441017) seed 39186, mash, inputs [[0, 0.0, -1.0, 2], [4, 0.0, -1.0, 6], [8, 0.0, -1.0, 2], [32, -0.5, -1.0, 2], [36, -0.5, -1.0, 18], [40, 0.0, -1.0, 18], [44, 0.5, -1.0, 18], [48, 0.5, -1.0, 5
  through legs  forecourt/Transformer Pads  RIDE>RIDE  tick 41  start air pos (-27.92, 3.655, 2.08) vel (0.0, 0.27, 0.0) up (0.0, 1.0, 0.0) fwd (0.032868, 0.0, -0.99946) seed 33455, mash, inputs [[0, 0.0, 0.0, 3], [1, 0.0, 0.0, 1], [3, 0.0, 1.0, 1], [4, 0.0, 1.0, 3], [7, 0.0, 1.0, 11], [9, 0.0, 1.0, 43], [12, 0.0, 1.0, 42], [13, 0.0, 1.0, 106], [16, -0.
  through legs  hall/Balcony Handrail  RIDE>RIDE  tick 50  start air pos (7.652029, 3.243755, -15.06986) vel (2.026751, 1.44207, 2.21185) up (0.0, 1.0, 0.0) fwd (0.675584, 0.0, 0.737283) seed 11249, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  plaza/The Weighbridge  AIR>RIDE  tick 13  start air pos (-8.785696, 6.129949, -37.31956) vel (-8.061206, -8.908535, -5.746038) up (0.0, 1.0, 0.0) fwd (-0.814305, 0.0, -0.580438) seed 47372, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  terrace/Undercroft wall  RIDE>RIDE  tick 19  start ride pos (-5.605249, -0.241707, 1.702082) vel (-10.83025, 5.088553, -7.267207) up (0.0, 0.819152, 0.573576) fwd (-0.773589, 0.363468, -0.519086) seed 45879, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  fell in there: Hit the wall  RIDE>BAIL  tick 17  start ride pos (-5.8, -0.65, 9.75) vel (-14.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 62052, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  hall/Control Balcony  AIR>AIR  tick 69  start ride pos (5.7, 2.55, -19.65) vel (-8.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 32570, mash, inputs [[0, 0.0, 0.0, 18], [24, 0.0, 0.0, 22], [28, -0.5, 0.0, 22], [36, -0.5, 0.0, 23], [40, -0.5, 0.0, 55], [48, -0.5, 0.0, 23], [56, 1.0, 0.0, 23]]
  inside  hall/Control Balcony  RIDE>RIDE  tick 114  start ride pos (5.7, 2.55, -19.65) vel (-3.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 33211, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  spillway/Sluice Gates  RIDE>RIDE  tick 114  start ride pos (48.3, 4.95, -53.20833) vel (-3.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 45348, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  terrace/Undercroft Bank East  AIR>AIR  tick 114  start ride pos (33.3, -0.65, 0.25) vel (3.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (1.0, 0.0, 0.0) seed 36124, mash, inputs [[0, 0.0, 1.0, 37], [4, 0.0, 1.0, 36], [5, 0.0, 1.0, 44], [7, 0.0, 1.0, 46], [9, 0.0, -1.0, 46], [10, -0.5, -1.0, 46], [16, -0.5, -1.0, 38], [18, -0.5, -1.0, 10
  inside  terrace/Undercroft Bank East  RIDE>RIDE  tick 114  start ride pos (33.3, -0.65, 0.25) vel (3.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (1.0, 0.0, 0.0) seed 26026, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  terrace/Undercroft Bank West  RIDE>RIDE  tick 114  start ride pos (24.7, -0.65, 0.25) vel (-3.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 33741, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  terrace/Undercroft front  AIR>AIR  tick 72  start air pos (-7.216652, 0.58819, 9.741433) vel (2.819078, 2.47212, 1.02606) up (0.0, 1.0, 0.0) fwd (0.939693, 0.0, 0.34202) seed 23660, neutral, inputs [[0, 0.0, 0.0, 0]]
  inside  terrace/Undercroft wall  RIDE>RIDE  tick 114  start ride pos (-5.8, -0.65, 9.75) vel (-3.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 5063, neutral, inputs [[0, 0.0, 0.0, 0]]
  off the map  bounds/Boundary wall  AIR>AIR  tick 72  start air pos (-51.29388, 8.246718, 31.52028) vel (-1.944053, -3.922675, -5.312312) up (0.0, 1.0, 0.0) fwd (-0.343663, 0.0, -0.939093) seed 20869, neutral, inputs [[0, 0.0, 0.0, 0]]
  off the map  bounds/Boundary wall  RIDE>RIDE  tick 86  start air pos (-51.86418, 7.425713, 30.58089) vel (-0.368025, 1.99888, 2.089152) up (0.0, 1.0, 0.0) fwd (-0.173489, 0.0, 0.984836) seed 28809, neutral, inputs [[0, 0.0, 0.0, 0]]
  off the map  plaza/Gatehouse  AIR>AIR  tick 86  start air pos (-36.89095, 11.13809, -49.44447) vel (2.12132, 4.1202, -2.12132) up (0.0, 1.0, 0.0) fwd (0.707107, 0.0, -0.707107) seed 14355, neutral, inputs [[0, 0.0, 0.0, 0]]
  off the map  plaza/Gatehouse  RIDE>RIDE  tick 79  start air pos (-31.57635, 15.34483, -49.32384) vel (-6.973531, 0.849154, -2.807719) up (0.0, 1.0, 0.0) fwd (-0.927635, 0.0, -0.373489) seed 56459, neutral, inputs [[0, 0.0, 0.0, 0]]
  off the map  plaza/Gatehouse  WALL>WALL  tick 72  start air pos (1.0, 13.22565, -49.75252) vel (-4.788282, 2.048752, -13.1557) up (0.0, 1.0, 0.0) fwd (-0.34202, 0.0, -0.939693) seed 51203, mash, inputs [[0, -1.0, 1.0, 10], [4, -1.0, 1.0, 14], [16, -0.5, 1.0, 14], [20, 1.0, 1.0, 14], [24, 1.0, 1.0, 15], [28, 1.0, 1.0, 31], [32, 1.0, -1.0, 31], [44, 1.0, -1.0, 1
  off the map  spillway/Sluice Gates  AIR>AIR  tick 86  start air pos (48.90411, 9.425713, -52.77831) vel (1.597348, 1.99888, -1.395879) up (0.0, 1.0, 0.0) fwd (0.752997, 0.0, -0.658024) seed 724, neutral, inputs [[0, 0.0, 0.0, 0]]
  off the map  spillway/Sluice Gates  RIDE>RIDE  tick 86  start air pos (53.06226, 9.425713, -52.79996) vel (1.816053, 1.99888, -1.096335) up (0.0, 1.0, 0.0) fwd (0.856096, 0.0, -0.516817) seed 35745, neutral, inputs [[0, 0.0, 0.0, 0]]
  stuck  plaza/Gatehouse  RIDE>RIDE  tick 182  start ride pos (-18.75, 15.0, -50.175) vel (0.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (0.235489, 0.0, -0.971877) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  plaza/Gauge Pool  RIDE>RIDE  tick 182  start ride pos (5.827587, 5.36, -43.35817) vel (0.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-0.99958, 0.0, -0.028981) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  plaza/Tree  RIDE>RIDE  tick 182  start ride pos (-11.54407, 9.700348, -26.40166) vel (0.0, 0.0, 0.0) up (-0.001773, 0.999938, -0.010982) fwd (-0.622321, -0.0097, -0.782702) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  spillway/Flip Landing  RIDE>RIDE  tick 182  start ride pos (59.67083, 1.170486, 0.139116) vel (0.0, 0.0, 0.0) up (0.0, 0.707107, -0.707107) fwd (-0.987227, 0.112656, 0.112656) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]

not reached, by reason:
   6737 patches   4793.1 m2  buried: the open side is inside something   e.g. bounds/Boundary wall 691, fishladder/Towpath Kerb 400, plaza/Gatehouse 396, terrace/Undercroft wall 391
   5173 patches   6007.1 m2  buried: nothing below, it faces the ground from under it   e.g. bounds/Boundary wall 2521, bounds/Far bank 679, plaza/Gatehouse 291, fishladder/Pool Wall East 181
    229 patches     11.5 m2  air: no room to start; air: way blocked   e.g. fishladder/Eel Rail 113, forecourt/Bus Rail 20, plaza/Gauge Rail 20, channel/Pipe Bridge 18
    101 patches     40.2 m2  faces another surface under 0.3 m away   e.g. hall/Hall South Wall 42, fishladder/Eel Rail 17, hall/Crane Rail 8, terrace/Undercroft wall 6
     31 patches     10.3 m2  air: no room to start; air: way blocked; roll at: no line from the floor   e.g. hall/Balcony Sixteen 7, hall/Crane Rail 5, fishladder/Fish Steps Three 4, doubleset/Lower Eight 3
     23 patches      3.2 m2  air: no room to start   e.g. fishladder/Eel Rail 12, doubleset/Lower Handrail 4, hall/Balcony Handrail 3, terrace/Terrace and undercroft 2
      6 patches      4.8 m2  air: no room to start; air: way blocked; roll on: no room   e.g. terrace/Terrace and undercroft 2, fishladder/Fish pool 2, spillway/Spillway 1, hall/Hall South Wall 1
      3 patches      1.9 m2  air: no room to start; air: way blocked; roll at: no floor to start on; roll at: no room to start   e.g. hall/Balcony Sixteen 2, bounds/Far bank 1
      2 patches      0.3 m2  air: no room to start; roll at: no line from the floor; roll on: no room   e.g. hall/Draft Trench East 1, hall/Draft Trench West 1
      2 patches      0.1 m2  air: no room to start; air: way blocked; roll at: no room to start   e.g. hall/Balcony Handrail 1, fishladder/Fish Steps Six 1
      1 patches      0.6 m2  air: no room to start; air: way blocked; buried: nothing below, it faces the ground from under it; roll on: no room   e.g. spillway/Sluice Gates 1
      1 patches      0.1 m2  air: no room to start; roll at: no floor in front, or too high to touch; roll on: no room   e.g. hall/Draft Trench East 1
```

## Edges

```
EDGES  level 2527421243  simulation 8866c69a  439 of 439 edges, 2319 m, 1862 points, 0 of them more than 3 cm from any collision
flights onto them: 73654 clear (and 26894 skipped because something was in the way); locked 72701 (98.7%), on another edge in the same place 0
edges: good 422, sometimes 17, rarely 0, never 0, untried 0   (good: 90% of clear flights lock or more; rarely: under 50%)

  along           6657 flights  locked  99.8%
  angle 0         6657 flights  locked  99.8%
  angle 15       16447 flights  locked  98.7%
  angle 30       17217 flights  locked  98.5%
  angle 45       17616 flights  locked  98.1%
  angle 5        15717 flights  locked  99.1%
  behind         27255 flights  locked  97.2%
  fall 1.6       19088 flights  locked  97.6%
  fall 2.3       26260 flights  locked  98.9%
  fall 3.2       28306 flights  locked  99.2%
  fps 120        36989 flights  locked  98.7%
  fps 30         36665 flights  locked  98.8%
  left            1548 flights  locked  99.5%
  open           36690 flights  locked  99.5%
  right           1504 flights  locked  99.7%
  sideways        6530 flights  locked  99.2%
  speed 4.0      25114 flights  locked  99.1%
  speed 6.5      24480 flights  locked  98.8%
  speed 9.0      24060 flights  locked  98.2%
  by kind: rail 8 edges 99.7%; ledge 246 edges 98.7%; coping 31 edges 99.1%; kerb 154 edges 97.9%
lock distance: median 0.02 m, 95% 0.07 m, most 0.100 m; angle 95% 50, most 50.0; sideways help 95% 0.14 m, most 0.321 m
held: held 59568, end 24060, slow 703
whole length: 633 rides, 633 to the end or until the speed was gone; {'end': 534, 'slow': 79, 'held': 20}
from the ground (5 m run-up, ollie, LOCK): 849 tries, locked 784 (92.3%)
coping from the ramp with LOCK held: 1545 tries, locked 1383 (89.5%)

why clear flights did not lock:
     108  landed on terrace/Walk Ledge North   e.g. terrace/Walk Ledge North 108
      93  landed on fishladder/Pool Wall East   e.g. fishladder/Pool Wall East 92, fishladder/Fish Pool Wall 2 1
      44  landed on fishladder/Pool Wall West   e.g. fishladder/Pool Wall West 42, fishladder/Fish Pool Wall 3 1, fishladder/Fish Pool Wall 5 1
      43  landed on haulroad/Haul Parapet Bottom   e.g. haulroad/Haul Parapet Bottom 43
      36  fell: Landed sideways   e.g. plaza/Gauge Pool 13, terrace/Terrace Ledge One 4, basin/Basin Stairs 3, spillway/Flip Bucket 2
      33  fell: Hung up   e.g. hall/Balcony Handrail 4, fishladder/Fish Steps One 4, fishladder/Fish Steps Six 4, fishladder/Fish Steps Two 3
      33  landed on doubleset/East Hubba   e.g. doubleset/East Hubba 33
      27  landed on basin/Forebay basin   e.g. basin/East Mouth 11, basin/West Mouth 7, basin/Basin Hip 3, basin/Basin South-west Corner 2
      25  landed on hall/Turbine hall   e.g. hall/Pit Two 20, hall/Pit One Spout 3, hall/The Headrace 2
      25  landed on doubleset/West Hubba   e.g. doubleset/West Hubba 24, doubleset/Lower Eight 1
      23  landed on channel/The Weir   e.g. channel/The Weir 23
      21  bumped into something   e.g. penstocks/West Headwall 3, penstocks/East Headwall 3, fishladder/Fish Steps Three 3, plaza/Gatehouse Sills 2
faults:
     168  the stated help did not come   e.g. basin/Basin Stairs 16, hall/Balcony Sixteen 11, fishladder/Pool Wall West 10, fishladder/Pool Wall East 10
      24  eye jump|fishladder/Retaining Wall Ledge|GRIND>AIR   e.g. fishladder/Retaining Wall Ledge 24
      12  eye jump|fishladder/Eel Rail|AIR>RIDE   e.g. fishladder/Eel Rail 12
      10  eye jump|fishladder/Retaining Wall Ledge|AIR>WALL   e.g. fishladder/Retaining Wall Ledge 10
       8  pulled up or down in flight   e.g. fishladder/Fish Steps Five 3, fishladder/Fish Steps Four 2, fishladder/Fish Steps Two 1, fishladder/Fish Steps Three 1
       5  eye jump|fishladder/Pool Wall East|AIR>WALL   e.g. fishladder/Pool Wall East 5
       4  pulled in from a distance   e.g. doubleset/Upper Handrail 2, doubleset/Lower Handrail 2
       3  eye jump|terrace/Walk Ledge North|AIR>WALL   e.g. terrace/Walk Ledge North 3
       2  eye jump|basin/Basin Hubba South|AIR>RIDE   e.g. basin/Basin Hubba South 2
       2  eye jump|basin/Basin Hubba North|AIR>RIDE   e.g. basin/Basin Hubba North 2
       2  eye jump|hall/Balcony Hubba|AIR>RIDE   e.g. hall/Balcony Hubba 2
       2  eye jump|hall/Balcony Wall Hubba|AIR>RIDE   e.g. hall/Balcony Wall Hubba 2
       1  eye jump|forecourt/Gable Quarter|AIR>WALL   e.g. forecourt/Gable Quarter 1
       1  eye jump|basin/Basin Shoulder|AIR>WALL   e.g. basin/Basin Shoulder 1
       1  eye jump|basin/Basin Hip|AIR>WALL   e.g. basin/Basin Hip 1
       1  eye jump|basin/Basin North Wall|AIR>WALL   e.g. basin/Basin North Wall 1
       1  eye jump|basin/Basin North-east Corner|AIR>WALL   e.g. basin/Basin North-east Corner 1
       1  eye jump|basin/Basin East Wall|AIR>WALL   e.g. basin/Basin East Wall 1
       1  eye jump|basin/Intake Nose|AIR>WALL   e.g. basin/Intake Nose 1
       1  eye jump|basin/Gate Pier|AIR>WALL   e.g. basin/Gate Pier 1
       1  eye jump|elbow/The Elbow|AIR>WALL   e.g. elbow/The Elbow 1
       1  eye jump|outfall/Outfall North Wall|AIR>WALL   e.g. outfall/Outfall North Wall 1
       1  eye jump|outfall/Outfall East Wall|AIR>WALL   e.g. outfall/Outfall East Wall 1
       1  eye jump|outfall/Outfall Corner|AIR>WALL   e.g. outfall/Outfall Corner 1
       1  eye jump|penstocks/West Headwall|AIR>RIDE   e.g. penstocks/West Headwall 1
beside the edge (late: LOCK 0.15 s before; held: from the start of the flight):
  held 0.25    1610 flights  locked 71.7%
  held 0.40    1709 flights  locked 0.4%
  held 0.60    1843 flights  locked 0.0%
  late 0.25    1610 flights  locked 0.1%
  late 0.40    1709 flights  locked 0.2%
  late 0.60    1843 flights  locked 0.0%
where locking stops (12 degrees, 6.5 m/s):
  held 0.00 98.4%  held 0.05 99.0%  held 0.10 95.8%  held 0.15 94.7%  held 0.20 69.7%  held 0.25 65.4%  held 0.30 63.6%  held 0.35 0.0%  held 0.40 0.0%  held 0.50 0.0%  held 0.60 0.0%  held 0.80 0.0%  late 0.00 98.6%  late 0.05 99.4%  late 0.10 96.0%  late 0.15 68.7%  late 0.20 0.2%  late 0.25 0.0%  late 0.30 0.0%  late 0.35 0.0%  late 0.40 0.0%  late 0.50 0.0%  late 0.60 0.0%  late 0.80 0.0%
```

## Lines

```
LINES: not run on this level and simulation
```

## Jitter

```
JITTER: not run on this level and simulation
```

## Bots

```
BOTS: not run on this level and simulation
```
