# Proving programs: what they found

commit 750408d3 (sim and score as committed, level c7b49cd545 of ./work/world2/lv/s10) frozen 2026-11-29 22:15. Level `c7b49cd545`, simulation `c3a424e0`, merged 2026-11-30 01:15 by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/c7b49cd545_c3a424e0/`); rerun with `tools/prove/run_all.sh`.

## At a glance

| | | |
|---|---|---|
| no surface can be passed through | **NOT met** | 1318015 runs (120 fps 161043, 30 fps 116336, hands still (any fps) 1040636): through drawn body 7, through drawn board 133, below 2, inside 1; 42912 of 54692 patches reached |
| nobody is stuck or held fast | **NOT met** | stuck 8, hang 1, held up 32 |
| nothing is done that nobody asked for | **NOT met** | went up a kerb 4 |
| nothing stops, turns or holds down anybody who cannot see why | **NOT met** | turned at once 121, turned in passing 226, stopped 436, swallowed lip 3, lost the ground 422 |
| what is seen is solid, and what is solid is seen | **not run** |  |
| every edge that should grind does | **met** | 258 edges: good 257, sometimes 1 |
| locks on from nearby, at a believable angle, and holds | **NOT met** | drawn apart|fishladder/Towpath Kerb|AIR>AIR 5, locked from further than its wood reaches 2, a lean that was asked for did not come 1, moved aside over 0.12 m 1, drawn apart|terrace/West Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/West Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba East|GRIND>AIR 1, went up a kerb|fishladder/Retaining Wall Ledge|RIDE>RIDE 1; lock distance 95% 0.14 m, most 0.32 m, angle most 50 |
| nobody gets out of the place | **not run** |  |
| nobody goes through, into or under anything, however he plays or falls | **not run** |  |
| whoever stands still turns on the spot and gets away, and nothing goes through anything | **not run** |  |
| more lines than were planned | **not run** |  |
| every obstacle and every gap is landed on the way | **not run** |  |
| most planned lines land with every press up to 0.1 s off, pressed by place | **not run** |  |
| most found lines land with every press up to 0.1 s off, pressed by place | **not run** |  |
| most planned lines land with every press up to 0.1 s off, pressed by the clock | **not run** |  |
| most found lines land with every press up to 0.1 s off, pressed by the clock | **not run** |  |
| no cheap way to score (40% of what the best lines make) | **not run** |  |
| no cheap way to score (40% of a good varied run of the same hands) | **not run** |  |
| players of little skill score less than 40% of the one who skates round | **not run** |  |

## Surfaces

```
SURFACES  level c7b49cd545  simulation c3a424e0  274 of 274 chunks
patches 54692 of 54692: reached 42912 (78.5%), not reached 11780 (every one listed with its reason in never_reached.tsv.gz)
open borders of the mesh driven at: 4197 (2344 buried, 133 with no approach)
seams of the ground ridden along, exactly on them: 22307 (754 more have no room)
low ends of the sides of banks and transitions ridden over: 1282 (144 more have no room)
runs 1318015, simulated 257.4 hours; of them off the map and not judged: 270409
rolled over a coping and down the wall (drop_in; told, not judged): 2268, by the speed he rolled to it: under 4 m/s 1857, 4 to 5 360, 5 to 6.6 51, over 6.6 0
runs by rendered frames a second: 120 fps 161043, 30 fps 116336, hands still (any fps) 1040636
runs with still hands repeated at 30 fps: 2564, of them different: 0
looked straight down every 25 cm over the whole play area: 169720 places, with nothing below: 0 

check                   runs     share   by fps; worst objects (state)
through drawn body         7      0.0%   hands still (any fps) 7
                                        forecourt/Cable Drum (AIR>RIDE) 3; hall/Pit Two (AIR>AIR) 3; plaza/Tree (AIR>AIR) 2; forecourt/Cable Drum (RIDE>AIR) 2
through drawn board      133      0.0%   120 fps 32, 30 fps 27, hands still (any fps) 74
                                        hall/Generator (RIDE>RIDE) 7; doubleset/Upper Eight (RIDE>RIDE) 7; outfall/Gauge House (RIDE>RIDE) 6; plaza/Rack Wall (RIDE>RIDE) 6; fishladder/Fish Steps One (RIDE>RIDE) 5; hall/Pit Two (GRIND>GRIND) 5; doubleset/Lower Eight (RIDE>RIDE) 5; fishladder/Fish Steps Three (AIR>AIR) 3; fishladder/Fish Steps Three (RIDE>RIDE) 3; basin/Gate Pier (RIDE>GRIND) 3
below                      2      0.0%   hands still (any fps) 2
                                        bounds/Boundary wall (AIR>AIR) 2
inside                     1      0.0%   120 fps 1
                                        fell in there: Hit the wall (AIR>BAIL) 1
got out                  243      0.0%   120 fps 196, 30 fps 14, hands still (any fps) 33
                                        basin/Basin Shoulder (AIR>AIR) 49; basin/Basin North-east Corner (RIDE>RIDE) 28; basin/Basin Hip (AIR>AIR) 27; plaza/Gatehouse (AIR>AIR) 22; outfall/Outfall North Wall (AIR>AIR) 16; basin/Basin Shoulder (RIDE>RIDE) 15; spillway/Sluice Gates (AIR>AIR) 14; plaza/Gatehouse (RIDE>RIDE) 11; basin/Basin Hip (RIDE>RIDE) 10; fishladder/Pipe Stack (AIR>AIR) 8
stuck                      8      0.0%   120 fps 8
                                        fishladder/Fish steps landing (RIDE>RIDE) 2; plaza/Gauge Pool (RIDE>RIDE) 2; plaza/Headworks plaza (RIDE>RIDE) 1; hall/Balcony Handrail (RIDE>RIDE) 1; plaza/Tree (RIDE>RIDE) 1; fishladder/Eel Rail (RIDE>RIDE) 1
hang                       1      0.0%   hands still (any fps) 1
                                        plaza/Tree (AIR>AIR) 1
held up                   32      0.0%   120 fps 2, 30 fps 2, hands still (any fps) 28
                                        plaza/Tree (AIR>AIR) 22; hall/Pit Two (AIR>AIR) 9; hall/Window (AIR>AIR) 1
lost the ground          422      0.0%   120 fps 41, 30 fps 31, hands still (any fps) 350
                                        basin/Gate Pier (RIDE>AIR) 80; basin/West Mouth (RIDE>AIR) 40; basin/East Mouth (RIDE>AIR) 37; outfall/Outfall North Wall (RIDE>AIR) 37; outfall/Outfall Hip (RIDE>AIR) 30; outfall/Outfall East Wall (RIDE>AIR) 28; channel/Viaduct Pier Two (RIDE>AIR) 26; channel/Viaduct Pier Three (RIDE>AIR) 25; channel/Viaduct Pier Four (RIDE>AIR) 25; hall/Pit Two (RIDE>AIR) 24
went up a kerb             4      0.0%   120 fps 2, hands still (any fps) 2
                                        plaza/Pool Ramp West (RIDE>RIDE) 2; hall/Balcony Handrail (RIDE>RIDE) 1; fishladder/Fish Steps Five (RIDE>AIR) 1
turned at once           121      0.0%   120 fps 7, 30 fps 4, hands still (any fps) 110
                                        channel/Pipe Bridge (RIDE>RIDE) 14; hall/Generator Plinth (RIDE>RIDE) 12; basin/Basin Stairs (RIDE>RIDE) 9; plaza/Headworks plaza (RIDE>RIDE) 8; plaza/Tree (RIDE>RIDE) 7; hall/Turbine hall (RIDE>RIDE) 7; hall/Number Three (RIDE>RIDE) 6; channel/Tailrace channel (RIDE>RIDE) 6; plaza/Pool Ramp East (RIDE>RIDE) 5; hall/Balcony Handrail (RIDE>RIDE) 4
turned in passing        226      0.0%   120 fps 11, hands still (any fps) 215
                                        plaza/Tree (RIDE>RIDE) 65; channel/Pipe Bridge (RIDE>RIDE) 50; plaza/Headworks plaza (RIDE>RIDE) 23; terrace/Terrace and undercroft (RIDE>RIDE) 6; forecourt/Gable Quarter (RIDE>RIDE) 5; forecourt/Forecourt (RIDE>RIDE) 5; plaza/Guide Wall (RIDE>RIDE) 4; terrace/The Turnaround (RIDE>RIDE) 4; plaza/Pool Ramp West (RIDE>RIDE) 4; spillway/Sluice Gates (RIDE>RIDE) 4
stopped                  436      0.0%   120 fps 78, 30 fps 45, hands still (any fps) 313
                                        forecourt/Retaining Bank (RIDE>RIDE) 81; fishladder/Eel Rail (RIDE>BAIL) 46; penstocks/East Penstock (RIDE>AIR) 37; penstocks/West Penstock (RIDE>AIR) 30; fishladder/Retaining Wall Ledge (RIDE>RIDE) 13; outfall/River wall (AIR>BAIL) 11; haulroad/Lower Haul Gap (RIDE>RIDE) 11; fishladder/Eel Rail (AIR>AIR) 10; outfall/Outfall Corner (AIR>AIR) 9; channel/Viaduct Pier One (RIDE>AIR) 8
swallowed lip              3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        outfall/Landing Stage (RIDE>RIDE) 1; terrace/Stoplog Slab West (RIDE>RIDE) 1; penstocks/East Pipe Back (RIDE>RIDE) 1
drawn apart             1393      0.1%   120 fps 872, 30 fps 500, hands still (any fps) 21
                                        bounds/Boundary wall (AIR>WALL) 270; hall/Hall North Wall (AIR>WALL) 146; hall/Hall South Wall (AIR>WALL) 130; hall/Hall East Gable (AIR>WALL) 127; hall/Hall West Gable (AIR>WALL) 105; bounds/Boundary rails (AIR>WALL) 78; hall/Window (AIR>WALL) 63; outfall/River wall (AIR>WALL) 51; terrace/Walk Ledge North (AIR>WALL) 46; plaza/Gatehouse Wall (AIR>WALL) 39
stall stop                26      0.0%   120 fps 9, 30 fps 17
                                        elbow/The Elbow (RIDE>GRIND) 3; plaza/Gauge Pool (RIDE>GRIND) 3; basin/Gate Pier (RIDE>GRIND) 3; hall/Pit Two (RIDE>GRIND) 2; basin/Basin South-west Corner (RIDE>GRIND) 1; outfall/Outfall North Wall (RIDE>GRIND) 1; outfall/Outfall Corner (RIDE>GRIND) 1; hall/Pit One (RIDE>GRIND) 1; channel/Viaduct Pier One (RIDE>GRIND) 1; basin/Gate Pier (AIR>GRIND) 1
hard landing            1731      0.1%   120 fps 686, 30 fps 765, hands still (any fps) 280
                                        bounds/Boundary wall (AIR>RIDE) 103; hall/Hall South Wall (AIR>RIDE) 56; outfall/Outfall and levee (AIR>RIDE) 50; basin/Forebay basin (AIR>RIDE) 49; hall/Hall North Wall (AIR>RIDE) 45; terrace/Terrace and undercroft (AIR>RIDE) 41; channel/Tailrace channel (AIR>RIDE) 39; basin/Gate Pier (AIR>RIDE) 38; penstocks/West Penstock (AIR>RIDE) 35; penstocks/East Penstock (AIR>RIDE) 32
jump (note)             9064      0.7%   120 fps 2789, 30 fps 1920, hands still (any fps) 4355
                                        plaza/Tree (AIR>AIR) 1053; bounds/Boundary wall (AIR>AIR) 1032; hall/Hall South Wall (AIR>AIR) 759; hall/Window (AIR>AIR) 737; hall/Hall North Wall (AIR>AIR) 687; hall/Hall East Gable (AIR>AIR) 523; plaza/Tree (RIDE>RIDE) 516; hall/Hall West Gable (AIR>AIR) 442; bounds/Boundary rails (AIR>AIR) 228; plaza/Gatehouse Wall (AIR>AIR) 226
snap (note)             6349      0.5%   120 fps 827, 30 fps 811, hands still (any fps) 4711
                                        basin/Gate Pier (AIR>RIDE) 242; hall/Pit Two (AIR>RIDE) 238; elbow/The Elbow (AIR>RIDE) 199; channel/Viaduct Pier Three (AIR>RIDE) 198; basin/West Mouth (AIR>RIDE) 196; channel/Viaduct Pier Four (AIR>RIDE) 182; channel/Viaduct Pier One (AIR>RIDE) 182; channel/Viaduct Pier Two (AIR>RIDE) 178; basin/East Mouth (AIR>RIDE) 169; basin/Basin Hip (AIR>RIDE) 152
graze board (note)       373      0.0%   120 fps 30, 30 fps 9, hands still (any fps) 334
                                        plaza/Gauge Pool (RIDE>RIDE) 353; hall/Turbine hall (RIDE>RIDE) 92; outfall/Landing Stage (RIDE>RIDE) 52; hall/Pit One Spout (RIDE>RIDE) 48; hall/The Headrace (RIDE>RIDE) 41; plaza/Gatehouse (RIDE>RIDE) 14; basin/Forebay basin (RIDE>RIDE) 10; basin/The Slip (RIDE>RIDE) 10; elbow/The Elbow (RIDE>RIDE) 10; outfall/Outfall South Wall (RIDE>RIDE) 10
graze drawn board (note)     1569      0.1%   120 fps 342, 30 fps 850, hands still (any fps) 377
                                        basin/Forebay basin (GRIND>GRIND) 172; basin/Gate Pier (GRIND>GRIND) 170; outfall/Outfall and levee (GRIND>GRIND) 142; hall/Turbine hall (GRIND>GRIND) 109; plaza/Gauge Pool (RIDE>RIDE) 108; hall/Pit Two (GRIND>GRIND) 106; outfall/Outfall Corner (GRIND>GRIND) 67; hall/Turbine hall (RIDE>RIDE) 64; outfall/Outfall East Wall (GRIND>GRIND) 60; basin/Forebay basin (RIDE>RIDE) 54
tree's top: through drawn body (note)       16      0.0%   120 fps 1, 30 fps 3, hands still (any fps) 12
                                        plaza/Tree (AIR>AIR) 32
tree's top: held up (note)        4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>AIR) 4
tree's top: hang (note)        4      0.0%   120 fps 1, hands still (any fps) 3
                                        plaza/Tree (AIR>AIR) 4
tree's top: graze drawn board (note)        4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>AIR) 5
graze legs (note)          3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        channel/Pipe Bridge (AIR>AIR) 1; spillway/Training Wall (AIR>AIR) 1; fishladder/Retaining Wall Ledge (AIR>AIR) 1
tree's top: through drawn board (note)        1      0.0%   hands still (any fps) 1
                                        plaza/Tree (AIR>AIR) 1
through body               0
through board              0
through legs               0
sunk                       0
under water                0
off the map                0
lock unasked               0
eye jump                   0

every one of these in full in reproductions.jsonl (start, speed, inputs by tick); the first of each object:
  through drawn body  forecourt/Cable Drum  AIR>RIDE  tick 63  start ride pos (-34.76667, 4.388471, 7.017054) vel (-0.189348, -0.293469, 2.979601) up (0.0, 0.995185, 0.098018) fwd (-0.063116, -0.097823, 0.9932) seed 59095, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  forecourt/Cable Drum  RIDE>AIR  tick 64  start ride pos (-34.76667, 4.388471, 7.017054) vel (-0.189348, -0.293469, 2.979601) up (0.0, 0.995185, 0.098018) fwd (-0.063116, -0.097823, 0.9932) seed 59095, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  hall/Pit Two  AIR>AIR  tick 60  start ride pos (33.32703, 1.609005, -7.797835) vel (-3.832503, 0.0, 13.46521) up (-0.832377, 0.50102, -0.236913) fwd (-0.27375, 0.0, 0.961801) seed 6665, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  plaza/Tree  AIR>AIR  tick 68  start ride pos (-29.14219, 9.277406, -41.70682) vel (-1.735863, 0.0, 2.44679) up (-0.729478, 0.447246, -0.517525) fwd (-0.578621, 0.0, 0.815597) seed 3099, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba North  AIR>AIR  tick 13  start air pos (14.505, 3.466935, -42.1) vel (-9.899495, 0.99096, 9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, 0.707107) seed 42959, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba South  RIDE>RIDE  tick 33  start ride pos (16.56621, 2.4, -41.71803) vel (-2.450556, 0.0, 13.78386) up (0.0, 1.0, 0.0) fwd (-0.17504, 0.0, 0.984561) seed 1260, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba South  AIR>AIR  tick 183  start air pos (27.06021, 3.379515, -50.15728) vel (-11.56144, -2.877697, 6.169547) up (0.0, 1.0, 0.0) fwd (-0.882244, 0.0, 0.470793) seed 58508, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin North Wall  GRIND>AIR  tick 41  start ride pos (33.74887, 2.512689, -48.90535) vel (-3.613188, 3.214014, -11.63508) up (-0.016398, 0.962452, 0.270955) fwd (-0.286761, 0.25508, -0.923419) seed 7172, mash, inputs [[0, -1.0, 1.0, 11], [16, -1.0, 1.0, 27], [20, -1.0, 1.0, 11], [24, 0.5, 1.0, 11], [28, 0.5, 0.0, 11], [40, 0.5, 0.0, 10], [44, 0.5, 0.0, 8], [48, 0.5, 0.0, 0],
  through drawn board  basin/Basin North-east Corner  RIDE>RIDE  tick 13  start air pos (37.8933, 4.814085, -47.9047) vel (13.31081, -2.641699, 3.892682) up (0.0, 1.0, 0.0) fwd (0.959799, 0.0, 0.280689) seed 11075, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin South-east Corner  GRIND>AIR  tick 37  start ride pos (35.54869, 2.611627, -31.27035) vel (0.86828, 4.387662, 11.77941) up (-0.160205, 0.928802, -0.334157) fwd (0.068911, 0.348227, 0.934874) seed 17249, mash, inputs [[0, 1.0, 0.0, 76], [4, 1.0, -1.0, 76], [12, 1.0, 0.0, 76], [20, 1.0, 0.0, 77], [24, -1.0, 0.0, 77], [36, -1.0, 0.0, 76], [40, -1.0, -1.0, 76], [68, -1.0, 0.0, 
  through drawn board  basin/Basin Stairs  AIR>RIDE  tick 193  start ride pos (32.81005, 2.44572, -38.00895) vel (-13.04977, 2.653385, -4.320065) up (0.129651, 0.970283, 0.204308) fwd (-0.932127, 0.189527, -0.308576) seed 28288, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Stairs  RIDE>RIDE  tick 17  start air pos (15.48, 2.601322, -38.73333) vel (-9.899495, 0.99096, -9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, -0.707107) seed 61967, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Gate Pier  RIDE>GRIND  tick 15  start ride pos (24.82756, 3.636252, -38.97314) vel (-5.469906, 2.393326, -5.324671) up (-0.664021, 0.123178, 0.737498) fwd (-0.683738, 0.299166, -0.665584) seed 25742, mash, inputs [[0, 0.0, 1.0, 57], [1, 0.0, 1.0, 121], [3, 0.0, -1.0, 121], [6, 0.0, -1.0, 89], [9, 0.0, -1.0, 88], [13, 0.0, -1.0, 92], [14, 0.0, 1.0, 92], [17, 0.0, 1.0, 28]
  through drawn board  basin/Gate Pier  AIR>AIR  tick 62  start ride pos (22.89221, 2.400002, -38.84812) vel (6.632192, 0.0, -4.473704) up (0.0, 1.0, 0.0) fwd (0.829024, 0.0, -0.559213) seed 42438, mash, inputs [[0, 1.0, 0.0, 3], [4, 0.5, 0.0, 3], [8, 0.5, 0.0, 19], [12, 0.5, 0.0, 17], [16, 0.5, 0.0, 1], [20, 0.5, 0.0, 9], [24, 0.5, -1.0, 9], [32, 0.5, 1.0, 9], [44, 0.
  through drawn board  basin/The Slip  AIR>RIDE  tick 16  start air pos (9.838048, 4.807881, -34.04549) vel (0.390522, 0.587317, 7.963102) up (0.0, 1.0, 0.0) fwd (0.048983, 0.0, 0.9988) seed 22514, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/West Mouth  AIR>AIR  tick 10  start ride pos (20.00309, 4.656562, -28.99279) vel (-3.224408, 10.60197, 3.186683) up (-0.255091, 0.206353, -0.944641) fwd (-0.27964, 0.919468, 0.276369) seed 24422, mash, inputs [[0, -1.0, 1.0, 13], [8, -1.0, 1.0, 12], [16, 0.0, 1.0, 12], [20, 0.0, 1.0, 8], [24, 1.0, 1.0, 8], [28, 1.0, 1.0, 40], [32, 1.0, 1.0, 44], [40, 1.0, 1.0, 40], [
  through drawn board  bounds/Boundary wall  RIDE>RIDE  tick 53  start air pos (11.4264, 8.405814, -54.56905) vel (2.819078, 5.579353, -1.02606) up (0.0, 1.0, 0.0) fwd (0.939693, 0.0, -0.34202) seed 64195, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  bounds/Boundary wall  AIR>RIDE  tick 60  start ride pos (-50.20833, 9.6, -50.35) vel (-2.388196, 0.0, 1.815632) up (0.0, 1.0, 0.0) fwd (-0.796065, 0.0, 0.605211) seed 55486, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Baffle 5  AIR>AIR  tick 133  start ride pos (47.80193, 0.544232, 18.01378) vel (-12.80833, 2.367967, 5.132199) up (0.0, 0.908009, -0.41895) fwd (-0.914881, 0.169141, 0.366586) seed 57318, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/The Weir  AIR>RIDE  tick 195  start air pos (-4.897478, 0.632284, 23.07585) vel (13.1557, -0.084873, -4.286641) up (0.0, 1.0, 0.0) fwd (0.950799, 0.0, -0.309808) seed 56512, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Viaduct Pier One  AIR>AIR  tick 10  start ride pos (-23.61855, 1.612007, 21.98394) vel (-4.406961, 6.634017, 0.753995) up (0.543081, 0.270417, 0.794945) fwd (-0.55087, 0.829252, 0.094249) seed 23049, mash, inputs [[0, 1.0, 1.0, 25], [2, 1.0, 1.0, 9], [3, 1.0, 1.0, 11], [4, 1.0, 0.0, 11], [8, 1.0, 0.0, 10], [9, -0.5, 0.0, 10], [11, -1.0, 0.0, 10], [12, 0.5, 0.0, 10], [15,
  through drawn board  channel/Viaduct Pier Three  AIR>RIDE  tick 43  start air pos (20.91183, 1.720915, 22.62387) vel (2.036362, 4.012042, -2.121948) up (0.0, 1.0, 0.0) fwd (0.692407, 0.0, -0.721508) seed 3475, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Viaduct Pier Three  RIDE>GRIND  tick 60  start air pos (23.61638, 0.58552, 23.15103) vel (-5.656854, -1.855218, -4.372211) up (0.0, 1.0, 0.0) fwd (-0.791217, 0.0, -0.611536) seed 45299, mash, inputs [[0, 1.0, 0.0, 29], [12, 1.0, -1.0, 29], [20, 1.0, -1.0, 61], [48, 1.0, -1.0, 45], [68, 1.0, -1.0, 109]]
  through drawn board  channel/Viaduct Pier Two  AIR>RIDE  tick 43  start air pos (-3.353524, 1.720909, 22.26654) vel (2.614924, 4.01206, -1.345968) up (0.0, 1.0, 0.0) fwd (0.889129, 0.0, -0.457657) seed 8847, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/East Hubba  AIR>AIR  tick 27  start air pos (-15.5, 2.871276, -8.775574) vel (4.788282, 2.048752, -13.1557) up (0.0, 1.0, 0.0) fwd (0.34202, 0.0, -0.939693) seed 53237, mash, inputs [[0, 0.0, 1.0, 65], [2, 0.0, 1.0, 1], [4, 0.0, -1.0, 1], [5, 0.0, -1.0, 17], [6, -0.5, -1.0, 17], [7, -0.5, 1.0, 17], [10, -0.5, 1.0, 81], [14, -0.5, 1.0, 113],
  through drawn board  doubleset/Lower Eight  AIR>AIR  tick 37  start air pos (-19.52531, 2.937474, -10.28147) vel (5.357075, -0.726145, -12.93452) up (0.0, 1.0, 0.0) fwd (0.382648, 0.0, -0.923894) seed 52272, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Lower Eight  RIDE>RIDE  tick 18  start air pos (-17.0, 3.513699, -12.28) vel (9.899495, 0.99096, -9.899495) up (0.0, 1.0, 0.0) fwd (0.707107, 0.0, -0.707107) seed 54149, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Lower Eight  AIR>RIDE  tick 15  start ride pos (-19.0066, 3.303696, -11.32515) vel (-12.62147, -3.547965, -4.910249) up (-0.382689, 0.845272, 0.372914) fwd (-0.901533, -0.253426, -0.350732) seed 32715, mash, inputs [[0, 0.0, -1.0, 4], [2, -0.5, -1.0, 4], [5, 0.5, -1.0, 4], [7, 0.5, -1.0, 20], [8, 0.5, -1.0, 22], [9, -1.0, -1.0, 22], [10, -1.0, 0.0, 22], [11, -1.0, 0.0, 20]
  through drawn board  doubleset/Upper Eight  RIDE>RIDE  tick 28  start air pos (-18.95058, 5.387494, -21.42257) vel (8.741387, -2.164933, -9.831608) up (0.0, 1.0, 0.0) fwd (0.664456, 0.0, -0.747327) seed 49776, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Upper Eight  AIR>AIR  tick 32  start air pos (-18.43859, 4.106133, -20.67205) vel (-5.357626, 1.830041, -12.93429) up (0.0, 1.0, 0.0) fwd (-0.382688, 0.0, -0.923878) seed 44881, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Upper Eight  AIR>RIDE  tick 61  start air pos (-18.612, 4.305597, -22.27932) vel (-1.148156, 3.27, -2.771595) up (0.0, 1.0, 0.0) fwd (-0.382719, 0.0, -0.923865) seed 4230, mash, inputs [[0, 0.0, 0.0, 17], [4, 0.0, 0.0, 1], [8, -1.0, 0.0, 1], [12, -1.0, -1.0, 1], [24, -1.0, -1.0, 65], [32, -1.0, -1.0, 81], [64, -1.0, -1.0, 89], [68, -1.0, 1.0, 
  through drawn board  fishladder/Counting House  RIDE>RIDE  tick 13  start air pos (-40.5197, 6.088206, -40.87659) vel (-9.464252, -9.855514, 2.903091) up (0.0, 1.0, 0.0) fwd (-0.956034, 0.0, 0.293256) seed 62478, mash, inputs [[0, 0.0, 0.0, 9], [16, 0.0, 1.0, 9], [28, 1.0, 1.0, 9], [32, 1.0, 1.0, 13], [48, -1.0, 1.0, 13], [64, -1.0, -1.0, 13], [72, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Pool Weirs  RIDE>RIDE  tick 255  start ride pos (-34.74205, 2.942391, 3.5) vel (-7.228344, 6.962708, -8.421494) up (0.693749, 0.720217, 0.0) fwd (-0.551718, 0.531443, -0.642788) seed 24779, over, inputs [[0, 0.0, 0.0, 1], [18, 0.0, 1.0, 1], [29, 0.0, 1.0, 0]]
  through drawn board  fishladder/Fish Steps Five  RIDE>RIDE  tick 28  start air pos (-38.95252, 2.506066, 5.214361) vel (-0.626363, -2.739531, -13.14078) up (0.0, 1.0, 0.0) fwd (-0.047612, 0.0, -0.998866) seed 5679, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Five  AIR>AIR  tick 9  start air pos (-40.8, 1.226224, 3.747478) vel (-4.788282, 3.497858, -13.1557) up (0.0, 1.0, 0.0) fwd (-0.34202, 0.0, -0.939693) seed 56519, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Four  RIDE>RIDE  tick 28  start air pos (-40.31426, 3.28049, -4.221348) vel (7.889138, -1.87996, -10.52777) up (0.0, 1.0, 0.0) fwd (0.599675, 0.0, -0.800244) seed 39104, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps One  RIDE>RIDE  tick 44  start air pos (-41.43382, 4.986066, -27.66759) vel (-1.713509, -2.739531, -13.04363) up (0.0, 1.0, 0.0) fwd (-0.130248, 0.0, -0.991481) seed 31317, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Six  RIDE>RIDE  tick 28  start air pos (-40.23271, 1.332733, 14.90386) vel (-4.472048, -2.739531, -12.37227) up (0.0, 1.0, 0.0) fwd (-0.339932, 0.0, -0.94045) seed 29055, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Three  AIR>AIR  tick 9  start air pos (-40.08434, 2.663407, -13.86458) vel (4.423905, 3.061383, -13.1557) up (0.0, 1.0, 0.0) fwd (0.318734, 0.0, -0.947844) seed 46928, mash, inputs [[0, 1.0, 1.0, 16], [4, 1.0, 1.0, 80], [8, 1.0, 1.0, 64], [12, 0.0, 1.0, 64]]
  through drawn board  fishladder/Fish Steps Three  RIDE>RIDE  tick 79  start ride pos (-37.92376, 3.4, -15.74053) vel (-2.77162, 0.0, 1.148096) up (0.0, 1.0, 0.0) fwd (-0.923873, 0.0, 0.382699) seed 22663, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Two  RIDE>RIDE  tick 28  start air pos (-40.47074, 4.346066, -20.86781) vel (8.638403, -2.739531, -9.922215) up (0.0, 1.0, 0.0) fwd (0.656628, 0.0, -0.754214) seed 21402, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Plaza Parapet  RIDE>RIDE  tick 295  start ride pos (-36.5, 2.875005, 9.262945) vel (3.993005, 4.809233, -9.860391) up (0.0, 0.898794, 0.438371) fwd (0.34202, 0.411934, -0.84459) seed 12052, mash, inputs [[0, -1.0, 0.0, 104], [20, -1.0, 0.0, 108], [24, -1.0, 0.0, 109], [32, -1.0, 0.0, 108], [36, -1.0, 0.0, 44], [52, -1.0, 0.0, 46], [68, -1.0, 0.0, 14], [72, 1.0,
  through drawn board  fishladder/Plaza Parapet  AIR>RIDE  tick 90  start ride pos (-34.33333, 2.6, -12.10589) vel (-5.615703, 0.0, -12.82435) up (0.0, 1.0, 0.0) fwd (-0.401122, 0.0, -0.916025) seed 59967, mash, inputs [[0, 1.0, 0.0, 0], [1, 1.0, 0.0, 1], [2, 1.0, 0.0, 3], [3, 0.5, 0.0, 3], [5, 0.5, 1.0, 3], [8, 0.5, 1.0, 1], [9, 0.5, -1.0, 1], [10, 0.5, -1.0, 33], [14, 0.5, -
  through drawn board  fishladder/Pool Wall East  AIR>RIDE  tick 62  start ride pos (-43.66667, 0.4, 20.15) vel (2.991282, 0.0, -0.228551) up (0.0, 1.0, 0.0) fwd (0.997094, 0.0, -0.076184) seed 42076, mash, inputs [[0, -1.0, -1.0, 26], [12, -1.0, -1.0, 58], [28, -1.0, -1.0, 42], [32, -1.0, 1.0, 42], [40, -0.5, 1.0, 42], [56, -0.5, -1.0, 42]]
  through drawn board  fishladder/Pool Wall West  RIDE>RIDE  tick 226  start ride pos (-35.86995, 4.069945, 3.25) vel (-6.622063, 6.622066, -7.858178) up (0.707107, 0.707107, 0.0) fwd (-0.541675, 0.541675, -0.642788) seed 16787, over, inputs [[0, 0.0, 1.0, 1], [10, 0.0, 1.0, 0]]
  through drawn board  fishladder/Screens Quarter  AIR>AIR  tick 71  start ride pos (-37.59177, 5.0, -40.5) vel (-12.52685, 0.0, 6.251234) up (0.0, 1.0, 0.0) fwd (-0.894775, 0.0, 0.446517) seed 23985, mash, inputs [[0, 0.0, -1.0, 67], [2, 0.0, 0.0, 67], [4, 0.0, 0.0, 71], [5, 0.0, 0.0, 79], [7, 0.0, 0.0, 77], [17, 1.0, 0.0, 77], [18, 1.0, 1.0, 77], [22, 1.0, -1.0, 77], [2
  through drawn board  fishladder/Towpath Kerb  RIDE>RIDE  tick 9  start air pos (-50.5, 4.953062, -30.59896) vel (-8.0, 0.656203, 0.0) up (0.0, 1.0, 0.0) fwd (-1.0, 0.0, 0.0) seed 63774, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  forecourt/Wing Wall  AIR>AIR  tick 70  start ride pos (-7.244135, 0.022176, 13.24082) vel (-1.053559, 0.678491, 2.72574) up (0.0, 0.970389, -0.241549) fwd (-0.351186, 0.226164, 0.90858) seed 58175, mash, inputs [[0, 0.0, 1.0, 74], [1, 0.0, 1.0, 90], [4, 0.0, 1.0, 122], [5, 0.5, 1.0, 122], [6, 0.5, 1.0, 120], [9, -0.5, 1.0, 120], [10, -0.5, 1.0, 124], [11, 0.0, 1.0, 124
  through drawn board  forecourt/Yard Drums  AIR>AIR  tick 50  start ride pos (-5.015795, 4.276142, -5.991666) vel (-0.398762, -2.45365, 1.679461) up (-0.98705, 0.160413, 0.0) fwd (-0.132921, -0.817883, 0.55982) seed 40264, mash, inputs [[0, -1.0, 0.0, 2], [1, -1.0, -1.0, 2], [3, -1.0, 0.0, 2], [5, -1.0, 0.0, 18], [6, 0.5, 0.0, 18], [7, 0.5, 0.0, 82], [8, -0.5, 0.0, 82], [9, -0.5, 0.0, 90], [12
  through drawn board  hall/Balcony Hubba  AIR>AIR  tick 13  start air pos (6.814583, 4.300249, -14.0) vel (-9.899495, 0.99096, 9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, 0.707107) seed 17465, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Balcony Sixteen  AIR>RIDE  tick 117  start air pos (11.09052, 2.649025, -11.6) vel (-7.517541, 3.585315, -2.736161) up (0.0, 1.0, 0.0) fwd (-0.939693, 0.0, -0.34202) seed 35465, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Balcony Sixteen  RIDE>RIDE  tick 15  start air pos (7.787927, 3.359329, -15.95753) vel (-10.32221, 1.229251, 9.457907) up (0.0, 1.0, 0.0) fwd (-0.737301, 0.0, 0.675565) seed 1897, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Bus Gallery  AIR>AIR  tick 263  start ride pos (21.25715, 1.533359, -8.49865) vel (8.986523, 8.221187, -3.227153) up (-0.689062, 0.719638, -0.085523) fwd (0.713216, 0.652475, -0.256123) seed 42403, mash, inputs [[0, -1.0, -1.0, 0], [16, -0.5, -1.0, 0], [20, -0.5, 1.0, 0], [24, -0.5, 1.0, 2], [28, -0.5, 0.0, 2], [32, -0.5, 1.0, 2], [36, 1.0, 1.0, 2], [40, 1.0, 1.0, 3], 
  through drawn board  hall/Generator  AIR>AIR  tick 2  start air pos (37.79137, 4.846719, -14.7001) vel (7.931538, 1.734179, 1.044368) up (0.0, 1.0, 0.0) fwd (0.991442, 0.0, 0.130546) seed 58160, mash, inputs [[0, -1.0, 1.0, 82], [2, -1.0, 1.0, 66], [3, -1.0, 0.0, 66], [4, -0.5, 0.0, 66], [5, -0.5, 0.0, 82]]
  through drawn board  hall/Generator  RIDE>RIDE  tick 6  start air pos (40.08937, 5.123517, -16.83838) vel (-2.100731, -9.743515, 8.750395) up (0.0, 1.0, 0.0) fwd (-0.23344, 0.0, 0.972371) seed 27476, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Hall North Wall  AIR>AIR  tick 61  start ride pos (-3.862137, 13.98802, -16.7806) vel (-0.295112, -2.114967, -5.607122) up (0.0, 0.935653, -0.352922) fwd (-0.049185, -0.352494, -0.93452) seed 31638, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Hall South Wall  AIR>AIR  tick 61  start ride pos (43.86214, 13.98802, 0.780605) vel (0.295111, -2.114967, 5.607122) up (0.0, 0.935653, 0.352922) fwd (0.049185, -0.352494, 0.93452) seed 5072, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Hall West Gable  RIDE>RIDE  tick 58  start air pos (-2.511857, 12.58977, -18.65214) vel (-2.12132, 4.1072, 2.12132) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, 0.707107) seed 33444, mash, inputs [[0, -1.0, 0.0, 9], [1, -1.0, 0.0, 8], [4, -1.0, 0.0, 40], [6, -0.5, 0.0, 40], [8, -0.5, 0.0, 8], [10, -0.5, 0.0, 40], [11, -0.5, 0.0, 42], [15, -0.5, 0.0, 106]
  through drawn board  hall/Marble Two  RIDE>RIDE  tick 60  start ride pos (35.6359, 2.6, -2.606496) vel (-1.048955, 0.0, 2.810639) up (0.0, 1.0, 0.0) fwd (-0.349652, 0.0, 0.93688) seed 54888, mash, inputs [[0, 1.0, 1.0, 2], [1, -0.5, 1.0, 2], [3, -0.5, 1.0, 10], [4, -0.5, 1.0, 2], [5, -0.5, 1.0, 6], [10, -0.5, 1.0, 4], [12, -1.0, 1.0, 4], [13, 1.0, 1.0, 4], [14, 
  through drawn board  hall/Number Three  AIR>AIR  tick 314  start ride pos (20.56407, 1.234296, -10.50577) vel (11.3771, 5.411201, -0.201114) up (-0.419853, 0.889455, 0.180534) fwd (0.902945, 0.42946, -0.015961) seed 26574, mash, inputs [[0, -1.0, 1.0, 0], [24, -1.0, 1.0, 1], [40, -1.0, 0.0, 1], [48, -1.0, 0.0, 33], [76, -1.0, -1.0, 33], [80, -1.0, 1.0, 33], [88, -1.0, 0.0, 33], [92, 0.0, 0.0, 

furthest drawn apart from where he is (the board's place moves at once, the picture is eased after it), place by place:
  0.452 m  hall/Hall North Wall  AIR>WALL (plant, 0.00 m apart before) at (28.28, 9.221, -19.698), 89 degrees to the wall (90: straight at it), 3.1 m/s; start air pos (28.27967, 8.701657, -18.4) vel (0.0, 3.27, -3.0) fwd (0.0, 0.0, -1.0) seed 23772, mash, inputs [[0, 0.0, 1.0, 37], [1, 0.5, 1.0, 37], [2, 0.5, 1.0, 101], [3, 0.0, 1.0, 101], [5, -0.5, 1.0, 101], [9, -0.5, 1.0, 69], [10, 0.5, 1.0, 69], [11, 0.0, 1.0, 69], 
  0.416 m  bounds/Boundary rails  AIR>WALL (ride, 0.25 m apart before) at (66.998, 7.254, 30.397), -2 degrees to the wall (90: straight at it), 13.6 m/s; start air pos (66.0, 7.63315, 23.16919) vel (4.788282, 2.048752, 13.1557) fwd (0.34202, 0.0, 0.939693) seed 20503, mash, inputs [[0, 0.0, 1.0, 68], [1, 0.0, -1.0, 68], [3, 0.0, -1.0, 64], [6, 0.0, -1.0, 66], [7, 0.0, -1.0, 98], [9, 0.0, -1.0, 34], [10, 0.0, -1.0, 38], [11, 0.0, -1.0, 102
  0.408 m  hall/Hall North Wall  AIR>WALL (ride, 0.24 m apart before) at (27.345, 6.927, -20.002), -3 degrees to the wall (90: straight at it), 7.6 m/s; start air pos (23.60073, 6.515586, -21.0) vel (7.517541, 5.106009, 2.736161) fwd (0.939693, 0.0, 0.34202) seed 23667, mash, inputs [[0, -1.0, -1.0, 16], [2, -1.0, 0.0, 16], [3, -1.0, -1.0, 16], [5, -1.0, -1.0, 80], [7, 1.0, -1.0, 80], [11, 1.0, -1.0, 84], [20, 1.0, -1.0, 20], [21, 1.0, 1.0,
  0.405 m  hall/Hall East Gable  AIR>WALL (ride, 0.22 m apart before) at (43.398, 10.617, -0.95), -2 degrees to the wall (90: straight at it), 13.4 m/s; start air pos (42.64823, 10.4581, -5.320159) vel (4.788282, 1.5402, 13.1557) fwd (0.34202, 0.0, 0.939693) seed 29906, mash, inputs [[0, -1.0, -1.0, 21], [8, -1.0, -1.0, 85], [12, 0.5, -1.0, 85], [16, 0.0, -1.0, 85], [32, -1.0, -1.0, 85], [36, -1.0, -1.0, 93], [48, -1.0, -1.0, 77], [52, -1.0
  0.400 m  bounds/Boundary wall  AIR>WALL (ride, 0.23 m apart before) at (66.998, 8.544, -44.876), -2 degrees to the wall (90: straight at it), 13.2 m/s; start air pos (66.0, 8.872952, -39.96502) vel (4.788282, 0.619768, -13.1557) fwd (0.34202, 0.0, -0.939693) seed 47875, mash, inputs [[0, 1.0, -1.0, 36], [4, 1.0, -1.0, 38], [24, 1.0, -1.0, 54], [28, 1.0, -1.0, 55], [32, 0.0, -1.0, 55], [40, 0.0, -1.0, 63], [44, 0.0, -1.0, 59], [48, 0.0, -1.0
  0.398 m  haulroad/Upper Haul mortar  AIR>WALL (ride, 0.22 m apart before) at (59.998, 3.685, -39.557), -12 degrees to the wall (90: straight at it), 8.0 m/s; start air pos (59.38696, 3.985509, -42.59348) vel (2.800178, 1.199154, 7.433211) fwd (0.352527, 0.0, 0.935802) seed 56710, mash, inputs [[0, 1.0, 1.0, 48], [1, 1.0, -1.0, 48], [11, 1.0, -1.0, 112], [12, 1.0, -1.0, 114], [15, 1.0, -1.0, 115], [20, 1.0, 1.0, 115], [25, 1.0, 1.0, 119], [29, 0.5, 1.
  0.397 m  bounds/Boundary rails  AIR>WALL (ride, 0.22 m apart before) at (-51.498, 9.126, -12.785), -1 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (-50.5, 9.0769, -7.731689) vel (-4.788282, 2.048752, -13.1557) fwd (-0.34202, 0.0, -0.939693) seed 33318, mash, inputs [[0, 0.0, -1.0, 8], [1, 0.0, -1.0, 24], [2, 0.5, -1.0, 24], [4, 0.5, -1.0, 28], [9, 0.5, -1.0, 30], [10, 0.5, 0.0, 30], [11, 0.5, 0.0, 26], [13, 0.5, 1.0, 26], 
  0.395 m  hall/Hall East Gable  AIR>WALL (ride, 0.21 m apart before) at (43.398, 13.426, -4.934), -3 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (42.40001, 13.36331, 0.001242) vel (4.788282, 2.048752, -13.1557) fwd (0.34202, 0.0, -0.939693) seed 32289, mash, inputs [[0, 0.0, 1.0, 21], [12, -0.5, 1.0, 21], [24, -0.5, 0.0, 21], [36, -0.5, 1.0, 21], [40, -0.5, 1.0, 29], [56, -0.5, 1.0, 21]]
  0.394 m  hall/Hall North Wall  AIR>WALL (ride, 0.23 m apart before) at (17.881, 5.937, -19.398), -3 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (23.44748, 5.969399, -18.4) vel (-13.1557, 2.048752, -4.788282) fwd (-0.939693, 0.0, -0.34202) seed 22923, mash, inputs [[0, 1.0, 1.0, 6], [5, 1.0, -1.0, 6], [7, 1.0, 1.0, 6], [8, 1.0, 1.0, 22], [9, 0.5, 1.0, 22], [11, 0.5, 1.0, 18], [12, 0.5, 1.0, 16], [14, 0.5, 1.0, 18], [19, 0
  0.394 m  bounds/Boundary wall  AIR>WALL (ride, 0.23 m apart before) at (-51.498, 7.145, -20.763), -4 degrees to the wall (90: straight at it), 13.4 m/s; start air pos (-50.5, 7.160233, -15.27336) vel (-4.788282, 2.048752, -13.1557) fwd (-0.34202, 0.0, -0.939693) seed 41789, mash, inputs [[0, -1.0, 1.0, 0], [2, -1.0, 1.0, 64], [3, -1.0, 1.0, 0], [5, 1.0, 1.0, 0], [7, 1.0, 1.0, 2], [9, 1.0, 1.0, 34], [10, 1.0, 1.0, 98], [15, 1.0, -1.0, 98], [18, 

driven at: 230 obstacles and other things; nothing judged wrong at 22 of them (every one by angle in by_obstacle_and_angle.tsv)
by angle, all of them together (degrees off straight on; runs, and what was found, notes left out):
  air -45                         69521   through drawn board 13, held up 1, lost the ground 3, turned at once 4, stopped 8, drawn apart 112, hard landing 131
  air -70                         67084   through drawn board 13, held up 2, lost the ground 6, turned at once 4, stopped 24, drawn apart 291, stall stop 1, hard landing 204
  air 0                           74716   through drawn board 6, held up 2, stopped 3, drawn apart 32, hard landing 27
  air 45                          68824   through drawn board 4, below 1, hang 1, held up 2, lost the ground 6, turned at once 2, stopped 4, drawn apart 90, stall stop 2, hard landing 120
  air 70                          67376   through drawn board 11, below 1, held up 7, lost the ground 19, turned at once 4, stopped 21, drawn apart 290, hard landing 187
  border air -50                    817   drawn apart 3
  border air 0                     1226   hard landing 1
  border air 50                    3825   through drawn board 8
  border ride 0                    3308   nothing
  border ride 44                    114   stopped 1
  border ride 45                   2153   stopped 1
  border ride 89                      7   nothing
  border ride 90                    383   lost the ground 2
  crest down -35                    385   lost the ground 1
  crest down 0                     1756   stopped 46
  crest down 35                     382   stopped 13
  crest up -25                      736   stopped 7
  crest up -45                      732   nothing
  crest up 0                       4434   stopped 7
  crest up 25                       734   nothing
  crest up 45                       730   stopped 2
  ollie -45                       34393   through drawn board 4, inside 1, held up 1, lost the ground 5, turned at once 1, stopped 6, drawn apart 55, hard landing 74
  ollie -70                       30278   through drawn board 6, held up 3, lost the ground 4, turned at once 3, stopped 15, drawn apart 137, hard landing 98
  ollie 0                         37415   through drawn board 3, held up 1, went up a kerb 1, stopped 16, drawn apart 59, hard landing 74
  ollie 45                        33970   through drawn board 3, lost the ground 2, turned at once 4, stopped 12, drawn apart 52, stall stop 1, hard landing 70
  ollie 70                        30595   through drawn board 6, held up 2, lost the ground 9, turned at once 3, stopped 16, drawn apart 143, stall stop 1, hard landing 91
  out                             57467   through drawn board 22, got out 243, lost the ground 3, turned at once 6, turned in passing 2, stopped 65, swallowed lip 2, drawn apart 26, stall stop 2, hard landing 171
  roll at -45                     16620   through drawn board 2, turned at once 4, turned in passing 10, stopped 17, drawn apart 6, hard landing 3
  roll at -70                     14836   through drawn board 1, turned at once 8, turned in passing 23, stopped 5, drawn apart 13, hard landing 11
  roll at 0                       17057   through drawn board 2, turned at once 2, turned in passing 4, stopped 5, drawn apart 9, hard landing 6
  roll at 45                      16625   through drawn board 1, turned at once 4, turned in passing 7, stopped 27, drawn apart 13, hard landing 10
  roll at 70                      14840   through drawn board 3, turned at once 10, turned in passing 26, stopped 8, drawn apart 17, hard landing 13
  roll on 0                       58902   lost the ground 2, went up a kerb 1, turned at once 1, turned in passing 4, stopped 17, drawn apart 1, hard landing 6
  roll on 180                     58902   through drawn body 1, through drawn board 2, held up 3, lost the ground 1, turned at once 9, turned in passing 1, stopped 24, hard landing 4
  roll on 270                     58995   through drawn body 4, through drawn board 1, held up 3, lost the ground 88, went up a kerb 1, turned at once 12, turned in passing 10, stopped 10, drawn apart 5, hard landing 15
  roll on 90                      58995   through drawn body 2, through drawn board 3, lost the ground 94, turned at once 8, turned in passing 1, stopped 14, drawn apart 4, hard landing 15
  roll on along an edge of it     37526   through drawn board 2, held up 1, lost the ground 107, turned in passing 12, stopped 5, swallowed lip 1
  roll on any                     39351   through drawn board 17, held up 4, lost the ground 45, turned at once 2, stopped 20, drawn apart 34, stall stop 18, hard landing 398
  seam 0                          22030   lost the ground 14, turned at once 1, turned in passing 15, hard landing 1
  side -35                         2774   turned in passing 19, stall stop 1
  side -50 down                    1798   turned at once 1, turned in passing 10, stopped 5
  side -60                         2640   lost the ground 1, turned at once 10, turned in passing 20, stopped 2, hard landing 1
  side 0                           2790   lost the ground 1, turned at once 1, turned in passing 8, stopped 1
  side 0 down                      1968   lost the ground 4, turned at once 5, turned in passing 1
  side 35                          2818   turned in passing 15, stopped 1
  side 50 down                     1819   turned in passing 8, stopped 4
  side 60                          2750   turned at once 11, turned in passing 20
  stuck                           20209   stuck 8, lost the ground 5, went up a kerb 1, turned at once 1, turned in passing 10, stopped 4, drawn apart 1
the worst of them, by what was found and from which angles:
  forecourt/Cable Drum         through drawn body 3 of 690 (roll on 180: 1 of 24, roll on 270: 1 of 24, roll on 90: 1 of 24); hard landing 3 of 690 (air -45: 1 of 35, ollie 0: 1 of 24, out: 1 of 49)
  58 Pit Two                   through drawn body 2 of 10260 (roll on 270: 1 of 780, roll on 90: 1 of 780); through drawn board 4 of 10260 (roll on any: 2 of 520, out: 2 of 1522); held up 9 of 10260 (air 70: 7 of 465, ollie 70: 2 of 214); lost the ground 23 of 10260 (roll on along an edge of it: 7 of 520, roll on 270: 4 of 780, roll on 90: 4 of 780, air 45: 2 of 578); turned at once 3 of 10260 (ollie -45: 1 of 252, roll on 270: 1 of 780, roll on 90: 1 of 780); stopped 2 of 10260 (air 70: 1 of 465, ollie -70: 1 of 192); drawn apart 2 of 10260 (air 70: 1 of 465, out: 1 of 1522); stall stop 2 of 10260 (roll on any: 2 of 520); hard landing 23 of 10260 (roll on any: 7 of 520, air -45: 2 of 503, air 45: 2 of 578, ollie -45: 2 of 252)
  59 Draft Trench East         through drawn body 1 of 3369 (roll on 270: 1 of 249); through drawn board 2 of 3369 (roll on any: 1 of 161, out: 1 of 501); lost the ground 1 of 3369 (air -70: 1 of 146); stopped 1 of 3369 (ollie 70: 1 of 40); hard landing 16 of 3369 (air -45: 4 of 155, roll on any: 4 of 161, air 0: 2 of 182, ollie -45: 2 of 69)
  plaza/Tree                   through drawn body 1 of 46562 (roll on 270: 1 of 1950); stuck 1 of 46562 (stuck: 1 of 188); hang 1 of 46562 (air 45: 1 of 3281); held up 22 of 46562 (roll on any: 4 of 1260, roll on 180: 3 of 1830, roll on 270: 3 of 1950, air -70: 2 of 3397); lost the ground 2 of 46562 (roll on 180: 1 of 1830, side -60: 1 of 924); turned at once 7 of 46562 (side 0 down: 5 of 599, side -50 down: 1 of 515, side 0: 1 of 926); turned in passing 65 of 46562 (side -35: 16 of 922, side 35: 10 of 950, side 0: 8 of 926, side 60: 7 of 950); stopped 8 of 46562 (roll on 270: 3 of 1950, roll at 45: 2 of 682, side -60: 1 of 924, side 50 down: 1 of 523); drawn apart 15 of 46562 (roll on 270: 4 of 1950, roll on 90: 3 of 1950, air 45: 2 of 3281, ollie 0: 2 of 1797); hard landing 30 of 46562 (roll on any: 17 of 1260, ollie -70: 3 of 1682, air 0: 2 of 3651, air 70: 2 of 3274)
  hall/Generator               through drawn board 8 of 2290 (border air 50: 7 of 27, air -45: 1 of 154); drawn apart 5 of 2290 (air -45: 1 of 154, air 0: 1 of 198, air 45: 1 of 147, air 70: 1 of 162); hard landing 2 of 2290 (air -45: 1 of 154, ollie 45: 1 of 81)
  152 Eel Rail                 through drawn board 6 of 13488 (air -70: 2 of 664, air 0: 1 of 730, air 70: 1 of 664, roll at -45: 1 of 893); stuck 1 of 13488 (stuck: 1 of 256); turned at once 2 of 13488 (air -45: 2 of 706); stopped 60 of 13488 (roll at 45: 24 of 903, roll at -45: 17 of 893, ollie 0: 8 of 401, roll at 0: 4 of 903); drawn apart 3 of 13488 (roll at 0: 1 of 903, roll on any: 1 of 496, stuck: 1 of 256); hard landing 8 of 13488 (roll on any: 7 of 496, roll on 90: 1 of 744)
  43 Gate Pier                 through drawn board 6 of 10729 (roll on any: 2 of 524, roll at 70: 2 of 171, out: 1 of 1330, roll at -45: 1 of 168); lost the ground 52 of 10729 (roll on along an edge of it: 21 of 524, roll on any: 10 of 524, roll on 90: 9 of 786, roll on 270: 8 of 786); stopped 3 of 10729 (roll on any: 1 of 524, roll at -70: 1 of 176, roll at 70: 1 of 171); drawn apart 3 of 10729 (roll at 45: 2 of 166, roll on any: 1 of 524); stall stop 4 of 10729 (roll on any: 2 of 524, air 45: 1 of 515, ollie 70: 1 of 244); hard landing 38 of 10729 (roll on any: 10 of 524, ollie 0: 6 of 325, air -45: 4 of 471, ollie -70: 3 of 261)
  16 Upper Eight               through drawn board 5 of 1433 (air -45: 1 of 120, air -70: 1 of 69, air 70: 1 of 96, ollie -70: 1 of 35); turned at once 1 of 1433 (air -70: 1 of 69); hard landing 4 of 1433 (air -45: 3 of 120, air 45: 1 of 105)
  17 Lower Eight               through drawn board 5 of 1168 (air -45: 2 of 91, air -70: 2 of 54, air 70: 1 of 65)
  outfall/Outfall and levee    through drawn board 5 of 30431 (air -70: 2 of 1516, air 70: 1 of 1560, ollie 70: 1 of 634, roll on 180: 1 of 1998); lost the ground 5 of 30431 (stuck: 3 of 699, roll on along an edge of it: 2 of 1254); drawn apart 1 of 30431 (ollie -70: 1 of 645); hard landing 50 of 30431 (roll on any: 27 of 1344, air 70: 6 of 1560, air -70: 5 of 1516, air -45: 3 of 1649)
  95 Viaduct Pier Two          through drawn board 4 of 9482 (out: 2 of 886, air -70: 1 of 602, ollie 0: 1 of 327); lost the ground 17 of 9482 (roll on 90: 8 of 585, roll on 270: 6 of 585, roll on any: 2 of 390, roll on along an edge of it: 1 of 388); turned in passing 1 of 9482 (stuck: 1 of 156); stopped 2 of 9482 (air -70: 1 of 602, roll on any: 1 of 390); drawn apart 1 of 9482 (ollie 0: 1 of 327); hard landing 31 of 9482 (ollie 0: 5 of 327, roll on any: 5 of 390, air -70: 4 of 602, air 70: 4 of 537)
  185 Rack Wall                through drawn board 3 of 2558 (air 0: 3 of 212); lost the ground 7 of 2558 (roll on along an edge of it: 4 of 46, ollie -45: 2 of 100, ollie -70: 1 of 104); stopped 3 of 2558 (air 0: 3 of 212); drawn apart 7 of 2558 (air -70: 2 of 215, ollie -70: 2 of 104, air -45: 1 of 206, ollie -45: 1 of 100); hard landing 6 of 2558 (roll on any: 4 of 46, air -70: 2 of 215)
  20 Upper Handrail            through drawn board 3 of 1947 (air 0: 1 of 125, ollie -45: 1 of 58, ollie 45: 1 of 43); turned at once 1 of 1947 (roll on 270: 1 of 114); stopped 2 of 1947 (ollie -70: 1 of 53, ollie 45: 1 of 43); drawn apart 1 of 1947 (roll at 0: 1 of 94)
  21 Lower Handrail            through drawn board 3 of 1989 (air 0: 1 of 117, ollie -45: 1 of 52, roll on any: 1 of 68); turned at once 1 of 1989 (roll on 270: 1 of 102); stopped 1 of 1989 (ollie 0: 1 of 60); drawn apart 2 of 1989 (air 70: 1 of 116, ollie 70: 1 of 46); hard landing 1 of 1989 (roll on any: 1 of 68)
  28 West Mouth                through drawn board 3 of 6274 (out: 2 of 924, roll at 0: 1 of 54); lost the ground 35 of 6274 (roll on 90: 14 of 450, roll on any: 9 of 300, roll on 270: 6 of 450, air 70: 3 of 319); stopped 2 of 6274 (out: 2 of 924); stall stop 1 of 6274 (roll on any: 1 of 300); hard landing 11 of 6274 (roll on any: 4 of 300, air -70: 2 of 370, ollie 0: 2 of 199, air 45: 1 of 356)
  40 Basin Stairs              through drawn board 3 of 612 (air -45: 3 of 56); turned at once 9 of 612 (roll at 45: 4 of 25, roll at -45: 4 of 20, air 70: 1 of 29); hard landing 1 of 612 (air 70: 1 of 29)
  96 Viaduct Pier Three        through drawn board 3 of 9533 (air 45: 1 of 594, ollie 0: 1 of 324, out: 1 of 886); lost the ground 20 of 9533 (roll on 270: 7 of 588, roll on 90: 7 of 588, roll on along an edge of it: 2 of 392, air -70: 1 of 599); turned at once 1 of 9533 (stuck: 1 of 155); stopped 5 of 9533 (air 70: 1 of 552, ollie -45: 1 of 258, ollie 45: 1 of 291, ollie 70: 1 of 251); drawn apart 1 of 9533 (out: 1 of 886); hard landing 32 of 9533 (out: 6 of 886, roll on any: 5 of 392, air -70: 4 of 599, ollie 0: 3 of 324)
  bounds/Boundary wall         through drawn board 3 of 30638 (ollie -70: 1 of 1388, ollie 0: 1 of 1699, roll on 90: 1 of 378); below 2 of 30638 (air 45: 1 of 3017, air 70: 1 of 2990); drawn apart 273 of 30638 (air -70: 68 of 3059, air 70: 58 of 2990, ollie -70: 37 of 1388, ollie 70: 35 of 1406); hard landing 103 of 30638 (air -70: 22 of 3059, air 70: 22 of 2990, roll on any: 17 of 251, ollie -70: 15 of 1388)
  hall/Turbine hall            through drawn board 3 of 30916 (roll on 180: 1 of 2472, roll on 90: 1 of 2454, roll on any: 1 of 1645); lost the ground 1 of 30916 (ollie 45: 1 of 1041); turned at once 7 of 30916 (roll on 180: 2 of 2472, air -45: 1 of 2140, air -70: 1 of 2015, ollie -70: 1 of 816); stopped 1 of 30916 (air -70: 1 of 2015); drawn apart 8 of 30916 (roll on any: 4 of 1645, air 70: 2 of 2044, air -70: 1 of 2015, air 45: 1 of 2104); hard landing 25 of 30916 (roll on any: 6 of 1645, air -70: 4 of 2015, air 45: 4 of 2104, air 70: 3 of 2044)
  125 Outfall North Wall       through drawn board 2 of 3183 (air -45: 1 of 142, roll on any: 1 of 152); got out 19 of 3183 (out: 19 of 605); lost the ground 17 of 3183 (roll on along an edge of it: 15 of 146, roll on 270: 2 of 222); stopped 1 of 3183 (roll on any: 1 of 152); drawn apart 1 of 3183 (out: 1 of 605); stall stop 1 of 3183 (roll on any: 1 of 152); hard landing 10 of 3183 (ollie 0: 3 of 83, air -70: 2 of 144, out: 2 of 605, ollie -45: 1 of 71)
  148 Fish Steps Three         through drawn board 2 of 513 (air -45: 1 of 45, air 70: 1 of 25); hard landing 2 of 513 (air -70: 1 of 25, ollie 70: 1 of 13)
  162 Pool Wall East           through drawn board 2 of 6487 (ollie -70: 2 of 178); turned in passing 1 of 6487 (stuck: 1 of 165); stopped 1 of 6487 (roll on 0: 1 of 333); drawn apart 6 of 6487 (air 0: 1 of 421, ollie 0: 1 of 198, roll at 0: 1 of 382, roll at 45: 1 of 340); hard landing 3 of 6487 (air 45: 1 of 312, roll at 0: 1 of 382, roll on any: 1 of 222)
  165 Plaza Parapet            through drawn board 2 of 1895 (air 70: 2 of 106); stopped 1 of 1895 (air 70: 1 of 106); drawn apart 2 of 1895 (air 70: 1 of 106, ollie -70: 1 of 44); hard landing 5 of 1895 (roll at -70: 3 of 137, ollie 0: 1 of 55, roll on any: 1 of 44)
  166 Retaining Wall Ledge     through drawn board 2 of 2436 (ollie 70: 1 of 81, out: 1 of 28); turned in passing 2 of 2436 (roll at 70: 1 of 128, side -60: 1 of 21); stopped 12 of 2436 (roll on 180: 3 of 60, stuck: 2 of 38, ollie 70: 1 of 81, air -70: 1 of 172); drawn apart 13 of 2436 (air -70: 4 of 172, air 70: 3 of 168, ollie -70: 3 of 82, air -45: 2 of 162); hard landing 5 of 2436 (air 70: 1 of 168, ollie 45: 1 of 76, roll on 180: 1 of 60, roll on 270: 1 of 60)
  22 Retaining Bank            through drawn board 2 of 4280 (out: 2 of 378); turned at once 1 of 4280 (out: 1 of 378); turned in passing 2 of 4280 (side 50 down: 2 of 28); stopped 81 of 4280 (crest down 0: 46 of 92, crest down 35: 13 of 23, crest up -25: 7 of 23, crest up 0: 7 of 138); hard landing 22 of 4280 (out: 8 of 378, air -70: 3 of 187, air 0: 2 of 208, ollie -70: 2 of 90)
  35 Basin North-east Corner   through drawn board 2 of 4961 (ollie -45: 1 of 122, out: 1 of 770); got out 36 of 4961 (out: 36 of 770); lost the ground 1 of 4961 (roll on 270: 1 of 384); stall stop 1 of 4961 (roll on any: 1 of 256); hard landing 13 of 4961 (air -45: 3 of 242, out: 3 of 770, roll on any: 2 of 256, air 45: 1 of 297)
  38 East Mouth                through drawn board 2 of 6261 (out: 1 of 924, roll at 0: 1 of 53); lost the ground 32 of 6261 (roll on 270: 14 of 450, roll on 90: 10 of 450, roll on any: 5 of 300, air 70: 2 of 310); drawn apart 1 of 6261 (roll on any: 1 of 300); hard landing 19 of 6261 (out: 4 of 924, air -45: 3 of 323, air -70: 2 of 357, air 45: 2 of 368)
  42 Basin Hubba North         through drawn board 2 of 1210 (air -45: 2 of 52); turned at once 1 of 1210 (side 60: 1 of 33); turned in passing 1 of 1210 (roll at -45: 1 of 44); stopped 1 of 1210 (air -70: 1 of 52); drawn apart 1 of 1210 (roll at 0: 1 of 63); hard landing 3 of 1210 (roll on any: 2 of 32, out: 1 of 76)
  52 Hall West Gable           through drawn board 2 of 12067 (ollie 45: 1 of 658, roll on along an edge of it: 1 of 70); turned in passing 2 of 12067 (roll at 70: 2 of 239); stopped 4 of 12067 (air -45: 1 of 1400, air -70: 1 of 1356, air 70: 1 of 1334, ollie -45: 1 of 708); drawn apart 108 of 12067 (air -70: 27 of 1356, air 70: 25 of 1334, ollie 70: 16 of 631, ollie -70: 9 of 624); hard landing 26 of 12067 (air -70: 8 of 1356, air 70: 8 of 1334, ollie -70: 5 of 624, ollie 45: 2 of 658)
  55 Pit One                   through drawn board 2 of 8198 (out: 2 of 955); lost the ground 4 of 8198 (roll on along an edge of it: 2 of 430, air 70: 1 of 366, roll on any: 1 of 430); drawn apart 1 of 8198 (out: 1 of 955); stall stop 2 of 8198 (roll on any: 2 of 430); hard landing 24 of 8198 (roll on any: 12 of 430, ollie 0: 3 of 266, air 45: 2 of 430, air -70: 2 of 294)
  69 Balcony Hubba             through drawn board 2 of 746 (air -45: 1 of 42, air 70: 1 of 41)
  97 Viaduct Pier Four         through drawn board 2 of 9469 (roll at -70: 1 of 170, out: 1 of 886); lost the ground 18 of 9469 (roll on 270: 7 of 585, roll on 90: 7 of 585, roll on along an edge of it: 2 of 388, air 45: 1 of 562); stopped 3 of 9469 (ollie 45: 1 of 281, roll on along an edge of it: 1 of 388, roll on any: 1 of 390); drawn apart 3 of 9469 (air -70: 1 of 599, air 45: 1 of 562, air 70: 1 of 545); hard landing 21 of 9469 (air -70: 4 of 599, roll on any: 4 of 390, air 70: 3 of 545, ollie 0: 2 of 317)
  basin/Forebay basin          through drawn board 2 of 38003 (roll on 90: 1 of 2925, roll on any: 1 of 1946); lost the ground 4 of 38003 (air 70: 1 of 2419, ollie 45: 1 of 1196, roll on 0: 1 of 2922, roll on along an edge of it: 1 of 1932); turned at once 3 of 38003 (roll on 0: 1 of 2922, roll on 270: 1 of 2925, roll on 90: 1 of 2925); turned in passing 1 of 38003 (roll on 270: 1 of 2925); stopped 3 of 38003 (air 70: 1 of 2419, roll on 0: 1 of 2922, roll on 270: 1 of 2925); drawn apart 8 of 38003 (roll on any: 2 of 1946, air -70: 1 of 2349, air 45: 1 of 2459, air 70: 1 of 2419); stall stop 1 of 38003 (roll on any: 1 of 1946); hard landing 49 of 38003 (roll on any: 23 of 1946, air 70: 9 of 2419, air -70: 4 of 2349, ollie -70: 4 of 1019)
  channel/Tailrace channel     through drawn board 2 of 59280 (roll on 270: 1 of 4746, roll on any: 1 of 3161); lost the ground 1 of 59280 (roll on any: 1 of 3161); turned at once 6 of 59280 (roll on 180: 3 of 4764, roll on 270: 2 of 4746, ollie 70: 1 of 1672); drawn apart 1 of 59280 (roll on any: 1 of 3161); hard landing 39 of 59280 (roll on any: 16 of 3161, air 70: 7 of 3948, ollie 70: 5 of 1672, air -70: 3 of 3971)
  fishladder/Fish ladder       through drawn board 2 of 8557 (roll on any: 1 of 423, ollie 45: 1 of 261); turned at once 2 of 8557 (roll on any: 1 of 423, out: 1 of 744); turned in passing 2 of 8557 (out: 2 of 744); stopped 1 of 8557 (air -45: 1 of 554); drawn apart 2 of 8557 (roll on any: 1 of 423, air -45: 1 of 554); hard landing 3 of 8557 (roll on any: 1 of 423, air -70: 1 of 511, air 70: 1 of 508)
  111 Flip Bucket              through drawn board 1 of 2691 (out: 1 of 236); stopped 1 of 2691 (air 45: 1 of 151); drawn apart 2 of 2691 (roll at -70: 1 of 55, out: 1 of 236); hard landing 5 of 2691 (ollie 45: 2 of 68, ollie 70: 1 of 54, roll on any: 1 of 109, out: 1 of 236)
  122 Upper Haul Gap           through drawn board 1 of 608 (roll on any: 1 of 17); lost the ground 3 of 608 (border ride 90: 2 of 8, side 0: 1 of 15); stopped 6 of 608 (roll on 180: 4 of 24, side 35: 1 of 15, roll on 0: 1 of 24); drawn apart 3 of 608 (air -70: 1 of 30, ollie 45: 1 of 15, border air -50: 1 of 9); hard landing 5 of 608 (air -70: 1 of 30, air 70: 1 of 29, ollie -45: 1 of 13, air -45: 1 of 19)
  147 Fish Steps Two           through drawn board 1 of 483 (air -70: 1 of 28)
  149 Fish Steps Four          through drawn board 1 of 313 (ollie 70: 1 of 6); stopped 1 of 313 (ollie -45: 1 of 15)
  150 Fish Steps Five          through drawn board 1 of 427 (air -70: 1 of 25); went up a kerb 1 of 427 (roll on 0: 1 of 24); hard landing 1 of 427 (air 45: 1 of 28)
  ... and 168 more

not reached, by reason:
   8559 patches   6451.0 m2  buried: the open side is inside something   e.g. bounds/Boundary wall 1388, plaza/Gatehouse Wall 538, plaza/Gatehouse back 401, fishladder/Towpath Kerb 400
   2454 patches   2191.2 m2  buried: nothing below, it faces the ground from under it   e.g. bounds/Boundary wall 484, fishladder/Pool Wall East 181, fishladder/Pool Wall West 163, bounds/Far bank 129
    303 patches    142.9 m2  faces another surface under 0.3 m away   e.g. plaza/Tree 75, hall/Hall South Wall 42, plaza/Gatehouse 40, fishladder/Pipe Stack 32
    293 patches     57.3 m2  air: no room to start; air: way blocked   e.g. fishladder/Eel Rail 120, outfall/River wall 41, plaza/Gauge Rail 20, forecourt/Bus Rail 20
    104 patches    341.8 m2  air: no room to start   e.g. outfall/River wall 73, bounds/Far bank 18, fishladder/Eel Rail 5, doubleset/Lower Handrail 3
     26 patches      8.2 m2  air: no room to start; air: way blocked; roll at: no line from the floor   e.g. hall/Balcony Sixteen 4, fishladder/Fish Steps Two 4, plaza/Tree 3, fishladder/Fish Steps Three 3
     10 patches     20.1 m2  air: no room to start; air: way blocked; roll on: no room   e.g. fishladder/Fish pool 4, bounds/Ground outside 2, bounds/River bed 1, hall/Hall South Wall 1
      7 patches      1.9 m2  air: no room to start; air: way blocked; roll at: no floor to start on; roll at: no room to start   e.g. bounds/Far bank 3, hall/Balcony Sixteen 2, doubleset/Lower Eight 1, hall/Hall North Wall 1
      4 patches      0.9 m2  air: no room to start; air: start inside something; air: way blocked; roll on: no room   e.g. bounds/Ground outside 4
      3 patches      0.9 m2  air: no room to start; roll on: no room   e.g. bounds/Ground outside 3
      3 patches      0.1 m2  air: way blocked; roll at: no line from the floor   e.g. plaza/Tree 3
      2 patches      2.3 m2  air: no room to start; air: start inside something; air: way blocked; roll at: no floor in front, or too high to touch   e.g. spillway/Sluice Gates 2
      2 patches     11.8 m2  air: no room to start; air: start inside something; roll on: no room   e.g. bounds/Ground outside 2
      2 patches      0.2 m2  air: no room to start; air: way blocked; roll at: no room to start   e.g. fishladder/Fish Steps Four 1, hall/Balcony Handrail 1
```

## Edges

```
EDGES  level c7b49cd545  simulation c3a424e0  258 of 258 edges, 2055 m, 1554 points, 0 of them more than 3 cm from any collision
flights onto them: 91430 clear (and 20458 skipped because something was in the way); locked 90997 (99.5%), on another edge in the same place 0
edges: good 257, sometimes 1, rarely 0, never 0, untried 0   (good: 90% of clear flights lock or more; rarely: under 50%)

  along           8458 flights  locked  99.6%
  angle 0         8458 flights  locked  99.6%
  angle 15       20688 flights  locked  99.8%
  angle 30       21329 flights  locked  99.7%
  angle 45       21305 flights  locked  99.2%
  angle 5        19650 flights  locked  99.4%
  behind         35247 flights  locked  99.1%
  fall 1.6       16467 flights  locked  99.2%
  fall 2.3       22164 flights  locked  99.7%
  fall 3.2       22863 flights  locked  99.8%
  fps 120        45795 flights  locked  99.5%
  fps 30         45635 flights  locked  99.6%
  left            2027 flights  locked  99.9%
  ollie          29936 flights  locked  99.4%
  open           43693 flights  locked  99.8%
  right           2005 flights  locked  99.9%
  sideways        7608 flights  locked  99.5%
  speed 4.0      22411 flights  locked  99.8%
  speed 6.5      23186 flights  locked  99.4%
  speed 8.4      23156 flights  locked  99.6%
  speed 9.7      22677 flights  locked  99.4%
  by kind: ledge 196 edges 99.6%; rail 8 edges 99.9%; coping 33 edges 98.8%; kerb 21 edges 99.5%
lock distance: median 0.04 m, 95% 0.14 m, most 0.323 m; angle 95% 50, most 49.9; sideways help 95% 0.04 m, most 0.382 m
moved to the side in all, beyond its own flight, most: 0.136 m, drawn 0.114 m (0.12 m is the limit); locks with the board's middle over 0.10 m from the edge (told): 10729; left by himself where the ground beside has come up, at most 0.00 m before the edge's end
taken from between 0.10 and 0.12 m over a bar (a truck on it first; told, not judged): 0 of 4982 locks on bars, at most 0.000 m
held: held 77923, end 26928, end: on to what it runs into 511, slow 141
whole length: 469 rides, 469 to the end or until the speed was gone; {'end': 360, 'slow': 75, 'held': 31, 'end: on to what it runs into': 3}
from the ground (5 m run-up, ollie, LOCK): 882 tries, locked 790 (89.6%)
coping from the ramp with LOCK held: 1652 tries, locked 1636 (99.0%)
on to them with no finger on LOCK: 2609 flights, locked 0

why clear flights did not lock:
      82  landed on plaza/Gauge Pool   e.g. plaza/Gauge Pool 82
      81  clipped something   e.g. terrace/East Draft Hubba East 10, terrace/West Draft Hubba East 9, terrace/East Draft Hubba West 8, terrace/East Wing Wall 6
      30  rode a wall   e.g. plaza/Gauge Pool 15, basin/Basin East Wall 6, outfall/Landing Stage 3, basin/Basin South-east Corner 2
      18  bumped into something   e.g. plaza/Gauge Pool 11, hall/Generator Plinth 1, channel/Pipe Bridge 1, haulroad/Haul Parapet Bottom 1
      17  landed on fishladder/Retaining Wall Ledge   e.g. fishladder/Retaining Wall Ledge 17
      10  landed on terrace/Walk Ledge North   e.g. terrace/Walk Ledge North 10
      10  landed on fishladder/Plaza Parapet   e.g. fishladder/Plaza Parapet 10
       9  landed on terrace/East Draft Hubba West   e.g. terrace/East Draft Hubba West 9
       9  landed on terrace/East Wing Wall   e.g. terrace/East Wing Wall 9
       9  landed on fishladder/Pool Wall West   e.g. fishladder/Pool Wall West 9
       8  landed on forecourt/Wing Wall   e.g. forecourt/Wing Wall 8
       8  landed on terrace/West Draft Hubba East   e.g. terrace/West Draft Hubba East 8
faults:
       5  drawn apart|fishladder/Towpath Kerb|AIR>AIR   e.g. fishladder/Towpath Kerb 5
       2  locked from further than its wood reaches   e.g. plaza/Gauge Rail 2
       1  a lean that was asked for did not come   e.g. plaza/Gauge Pool 1
       1  moved aside over 0.12 m   e.g. hall/Generator Plinth 1
       1  drawn apart|terrace/West Draft Hubba West|GRIND>AIR   e.g. terrace/West Draft Hubba West 1
       1  drawn apart|terrace/West Draft Hubba East|GRIND>AIR   e.g. terrace/West Draft Hubba East 1
       1  drawn apart|terrace/Middle Draft Hubba West|GRIND>AIR   e.g. terrace/Middle Draft Hubba West 1
       1  drawn apart|terrace/Middle Draft Hubba East|GRIND>AIR   e.g. terrace/Middle Draft Hubba East 1
       1  drawn apart|terrace/East Draft Hubba West|GRIND>AIR   e.g. terrace/East Draft Hubba West 1
       1  drawn apart|terrace/East Draft Hubba East|GRIND>AIR   e.g. terrace/East Draft Hubba East 1
       1  went up a kerb|fishladder/Retaining Wall Ledge|RIDE>RIDE   e.g. fishladder/Retaining Wall Ledge 1
beside the edge (late: LOCK 0.15 s before; held: from the start of the flight):
  held 0.25    1529 flights  locked 31.5%
  held 0.40    1546 flights  locked 14.0%
  held 0.60    1583 flights  locked 0.4%
  held stick 0.25   1528 flights  locked 83.6%
  held stick 0.40   1542 flights  locked 71.7%
  held stick 0.60   1583 flights  locked 21.4%
  late 0.25    1529 flights  locked 22.8%
  late 0.40    1546 flights  locked 0.9%
  late 0.60    1583 flights  locked 0.0%
  late stick 0.25   1528 flights  locked 56.7%
  late stick 0.40   1542 flights  locked 2.9%
  late stick 0.60   1583 flights  locked 0.0%
beside it on the ground, riding along it, a jump (pop: LOCK goes down with the jump; late: 0.2 s after it), so many metres to the side:
  pop  0.15 m 0.0%  0.25 m 0.0%  0.30 m 0.0%  0.45 m 2.8%  0.60 m 0.0%  0.75 m 0.0%  0.90 m 0.0%  stick m 100.0%  stick m 100.0%  stick m 100.0%  stick m 99.1%  stick m 13.2%  stick m 24.3%  stick m 24.8%
  late 0.15 m 0.0%  0.25 m 0.0%  0.30 m 0.0%  0.45 m 2.8%  0.60 m 0.0%  0.75 m 0.0%  0.90 m 0.0%  stick m 100.0%  stick m 92.9%  stick m 0.0%  stick m 3.8%  stick m 1.8%  stick m 1.4%  stick m 0.0%
  pulled in from further than a jump or a lean goes: 0; the help that is promised did not come: 0 of 123; not tried: {'not between 10 and 70 cm over the ground': 272, 'run-up is not clear': 245, 'too near the end': 193, 'no level ground beside it': 167, 'the edge slopes': 131}
where locking stops (12 degrees, 6.5 m/s):
  held 0.00 100.0%  held 0.05 99.3%  held 0.10 99.8%  held 0.15 99.3%  held 0.20 65.3%  held 0.25 10.1%  held 0.30 5.7%  held 0.35 0.9%  held 0.40 0.0%  held 0.50 0.0%  held 0.60 0.0%  held 0.80 0.0%  late 0.00 100.0%  late 0.05 99.3%  late 0.10 100.0%  late 0.15 76.0%  late 0.20 12.2%  late 0.25 2.6%  late 0.30 2.0%  late 0.35 0.7%  late 0.40 0.0%  late 0.50 0.0%  late 0.60 0.0%  late 0.80 0.0%
```

## Lines

```
LINES: not run on this level and simulation
```

## Jitter

```
JITTER: not run on this level and simulation
```

## Lines as a person plans them

```
LINES AS A PERSON PLANS THEM: not run on this level and simulation
```

## Jitter of lines as a person plans them

```
JITTER OF LINES AS A PERSON PLANS THEM: not run on this level and simulation
```

## Bots

```
BOTS: not run on this level and simulation
```

## Outs

```
OFF THE MAP, UNDER WATER  in the skating of C and D: never, or C and D have not been run
```

## Ways out

```
WAYS OUT  level c7b49cd545: at the highest speed that could be had anywhere (pumped in the pipes, pumped elsewhere, pushed on the highest ground, less friction on the straight way) somebody got out at 21 places
somebody in the 0.0 hours of skating of C and D had what it takes within 7 m of where it begins: 0 of 21 places  (needs, most: speed and height together, as metres)
  not had at (67.6, 10.8, 16.6) from (64.6, 0.6, 15.7): needs 8.66 m (12.6 m/s there), the most anybody had: nobody was ever near  x26 mash
  not had at (47.7, 9.8, -53.8) from (46.7, 9.8, -52.8): needs 9.85 m (1.0 m/s there), the most anybody had: nobody was ever near; begins 4.8 m over ground that can be rolled to  x16 neutral
  not had at (-49.9, 10.6, -50.6) from (-50.0, 5.7, -44.6): needs 10.23 m (9.4 m/s there), the most anybody had: nobody was ever near  x8 mash
  not had at (18.3, 11.3, -55.7) from (18.1, 3.2, -45.2): needs 10.30 m (11.8 m/s there), the most anybody had: nobody was ever near  x45 over
  not had at (28.9, 11.5, -55.7) from (22.7, 3.9, -49.1): needs 10.35 m (11.2 m/s there), the most anybody had: nobody was ever near  x44 over
  not had at (-52.2, 9.9, 28.4) from (-43.5, 0.5, 27.9): needs 10.47 m (14.0 m/s there), the most anybody had: nobody was ever near  x1 over
  not had at (23.1, 11.1, -55.7) from (22.1, 4.3, -47.3): needs 10.53 m (11.1 m/s there), the most anybody had: nobody was ever near  x16 over
  not had at (43.9, 9.9, -55.7) from (46.7, 9.8, -52.8): needs 10.57 m (3.9 m/s there), the most anybody had: nobody was ever near; begins 4.8 m over ground that can be rolled to  x3 over
  not had at (34.2, 11.0, -55.6) from (39.0, 3.1, -46.1): needs 10.96 m (12.4 m/s there), the most anybody had: nobody was ever near  x20 over
  not had at (14.2, 10.7, -55.6) from (17.7, 3.8, -45.7): needs 11.17 m (12.0 m/s there), the most anybody had: nobody was ever near  x12 over
  not had at (56.8, 9.4, -52.9) from (60.8, 5.6, -46.8): needs 11.85 m (11.1 m/s there), the most anybody had: nobody was ever near  x1 over
  not had at (67.6, 9.6, -46.8) from (60.2, 5.6, -46.8): needs 11.87 m (11.1 m/s there), the most anybody had: nobody was ever near  x4 neutral
  not had at (38.6, 10.6, -55.7) from (39.5, 3.2, -44.1): needs 11.90 m (13.0 m/s there), the most anybody had: nobody was ever near  x8 over
  not had at (1.6, 9.6, -55.7) from (0.8, 4.9, -45.3): needs 12.56 m (12.2 m/s there), the most anybody had: nobody was ever near  x11 over
  not had at (7.1, 9.6, -55.7) from (19.0, 2.8, -45.0): needs 12.82 m (14.0 m/s there), the most anybody had: nobody was ever near  x1 over
  not had at (1.0, 14.4, -55.7) from (0.3, 15.2, -54.6): needs 15.29 m (1.0 m/s there), the most anybody had: nobody was ever near; begins 99.0 m over ground that can be rolled to  x11 neutral
  not had at (-38.1, 12.8, -50.6) from (-35.1, 15.5, -50.0): needs 15.55 m (1.1 m/s there), the most anybody had: nobody was ever near; begins 10.5 m over ground that can be rolled to  x7 neutral
  not had at (-0.6, 15.9, -52.3) from (0.3, 15.2, -52.3): needs 15.70 m (3.0 m/s there), the most anybody had: nobody was ever near; begins 99.0 m over ground that can be rolled to  x2 over
  not had at (-35.1, 16.1, -51.0) from (-35.1, 15.5, -50.0): needs 15.90 m (2.9 m/s there), the most anybody had: nobody was ever near; begins 10.5 m over ground that can be rolled to  x3 over
  not had at (-23.6, 16.3, -51.0) from (-23.6, 15.5, -50.1): needs 15.98 m (3.0 m/s there), the most anybody had: nobody was ever near; begins 8.0 m over ground that can be rolled to  x3 over
  not had at (-15.8, 16.7, -51.0) from (-15.8, 15.7, -50.3): needs 16.07 m (2.6 m/s there), the most anybody had: nobody was ever near; begins 8.2 m over ground that can be rolled to  x1 over
```

## Wild

```
WILD: not run on this level and simulation
```
