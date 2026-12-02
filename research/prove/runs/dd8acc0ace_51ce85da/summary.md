# Proving programs: what they found

commit 9ea72caf (sim and score as committed, level as committed) frozen 2026-11-30 08:37. Level `dd8acc0ace`, simulation `51ce85da`, merged 2026-11-30 18:43 by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/dd8acc0ace_51ce85da/`); rerun with `tools/prove/run_all.sh`.

## At a glance

| | | |
|---|---|---|
| no surface can be passed through | **NOT met** | 1330047 runs (120 fps 162051, 30 fps 117603, hands still (any fps) 1050393): through drawn body 5, through drawn board 33; 43392 of 55545 patches reached |
| nobody is stuck or held fast | **NOT met** | stuck 8, hang 1, held up 33 |
| nothing is done that nobody asked for | **NOT met** | went up a kerb 4 |
| nothing stops, turns or holds down anybody who cannot see why | **NOT met** | turned at once 122, turned in passing 229, stopped 482, swallowed lip 3, lost the ground 603 |
| what is seen is solid, and what is solid is seen | **met** | solid and not drawn: nothing (0 things); drawn and not solid: nothing (0 things); 258 lines to grind, more than 2.5 cm from their picture: nothing |
| every edge that should grind does | **met** | 258 edges: good 257, sometimes 1 |
| locks on from nearby, at a believable angle, and holds | **NOT met** | drawn apart|fishladder/Towpath Kerb|AIR>AIR 5, locked from further than its wood reaches 2, a lean that was asked for did not come 1, moved aside over 0.12 m 1, drawn apart|terrace/West Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/West Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba East|GRIND>AIR 1, went up a kerb|fishladder/Retaining Wall Ledge|RIDE>RIDE 1; lock distance 95% 0.14 m, most 0.32 m, angle most 50 |
| nobody gets out of the place | **NOT met** | off the map or under water in C and D: 0 times; ways out at speeds that A was given: 16, somebody in the 332.9 hours of C and D had what it takes near 0 of them; sent there on purpose somebody got out at 1 of 14 places (216000 tries) |
| nobody goes through, into or under anything, however he plays or falls | **NOT met** | 200 runs of wild players (6.7 hours): went through: hips 1, put back: not free to stand 1; 90348 falls on every square metre: out of the place 1, got up: outside the place 20; 19777 runs with LOCK at every wall: none; 1091 falls with the body, in the game's own session: none |
| whoever stands still turns on the spot and gets away, and nothing goes through anything | **NOT met** | 300 places of 300: stood 294, got away 293; cannot turn on the spot 12, did not come to stand 6, fell 1, fell in turn 1 1 |
| more lines than were planned | **met** | 12582 different lines, planned 43 |
| every obstacle and every gap is landed on the way | **met** | obstacles 182 of 182, gaps 25 of 25 (by name) |
| most planned lines land with every press up to 0.1 s off, pressed by place | **met** | lines that land in more than half of their plays: 18 of 27 (67%) by place, 13 of 27 (48%) by the clock; the middle line lands in 85% by place, 45% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most found lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 9 of 31 (29%) by place, 7 of 31 (23%) by the clock; the middle line lands in 35% by place, 30% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 40 of 91 (44%) by place, 23 of 91 (25%) by the clock; the middle line lands in 50% by place, 25% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 18 of 91 (20%) by place, 6 of 91 (7%) by the clock; the middle line lands in 10% by place, 5% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by place, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 43 of 91 (47%) by place, 24 of 91 (26%) by the clock; the middle line lands in 50% by place, 25% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by place, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 17 of 91 (19%) by place, 6 of 91 (7%) by the clock; the middle line lands in 10% by place, 5% by the clock |
| most planned lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 18 of 27 (67%) by place, 13 of 27 (48%) by the clock; the middle line lands in 85% by place, 45% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most found lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 9 of 31 (29%) by place, 7 of 31 (23%) by the clock; the middle line lands in 35% by place, 30% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 40 of 91 (44%) by place, 23 of 91 (25%) by the clock; the middle line lands in 50% by place, 25% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 18 of 91 (20%) by place, 6 of 91 (7%) by the clock; the middle line lands in 10% by place, 5% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by the clock, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 43 of 91 (47%) by place, 24 of 91 (26%) by the clock; the middle line lands in 50% by place, 25% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by the clock, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 17 of 91 (19%) by place, 6 of 91 (7%) by the clock; the middle line lands in 10% by place, 5% by the clock |
| no cheap way to score (40% of what the best lines make) | **met** | 1425 whole runs; best lines 183639; over it: nobody |
| no cheap way to score (40% of a good varied run of the same hands) | **NOT met** | a good varied run 27501 (37 varied runs); over it: within 12 m 165% (20 runs, 15 kinds, 11 places), linker 140% (20 runs, 5 kinds, 18 places), poor timing, flicking 71% (20 runs, 8 kinds, 10 places), two obstacles, everything 67% (20 runs, 12 kinds, 6 places), tiny pops 61% (20 runs, 6 kinds, 12 places), one obstacle, everything 47% (20 runs, 14 kinds, 5 places), three obstacles, everything 47% (20 runs, 11 kinds, 9 places) |
| players of little skill score less than 40% of the one who skates round | **NOT met** | the middle run over all their places beside the varied middle (24516): linker 48%, poor timing, flicking 42%, POP and LOCK held, at things, flicking 18%, POP and LOCK held, flicking 12%, poor timing 9%, POP and LOCK held, at things 7%, seeker 6%, mash 5% |

## Surfaces

```
SURFACES  level dd8acc0ace  simulation 51ce85da  278 of 278 chunks
patches 55545 of 55545: reached 43392 (78.1%), not reached 12153 (every one listed with its reason in never_reached.tsv.gz)
open borders of the mesh driven at: 4375 (2343 buried, 131 with no approach)
seams of the ground ridden along, exactly on them: 22301 (789 more have no room)
low ends of the sides of banks and transitions ridden over: 1279 (132 more have no room)
runs 1330047, simulated 259.5 hours; of them off the map and not judged: 275675
rolled over a coping and down the wall (drop_in; told, not judged): 2293, by the speed he rolled to it: under 4 m/s 1868, 4 to 5 374, 5 to 6.6 51, over 6.6 0
runs by rendered frames a second: 120 fps 162051, 30 fps 117603, hands still (any fps) 1050393
runs with still hands repeated at 30 fps: 2605, of them different: 0
looked straight down every 25 cm over the whole play area: 169720 places, with nothing below: 0 

check                   runs     share   by fps; worst objects (state)
through drawn body         5      0.0%   hands still (any fps) 5
                                        forecourt/Cable Drum (AIR>RIDE) 3; forecourt/Cable Drum (RIDE>AIR) 2; plaza/Tree (AIR>AIR) 2; hall/Pit Two (AIR>AIR) 1
through drawn board       33      0.0%   120 fps 13, 30 fps 14, hands still (any fps) 6
                                        hall/Pit Two (GRIND>GRIND) 5; basin/Gate Pier (RIDE>GRIND) 3; bounds/Boundary screen (AIR>AIR) 2; hall/Pit Two (RIDE>GRIND) 2; fishladder/Fish Steps Three (AIR>AIR) 2; channel/Viaduct Pier Three (RIDE>GRIND) 1; basin/Basin South-east Corner (GRIND>AIR) 1; haulroad/Landing Parapet (AIR>AIR) 1; penstocks/West Headwall (AIR>AIR) 1; outfall/Landing Stage (AIR>RIDE) 1
got out                  184      0.0%   120 fps 153, 30 fps 11, hands still (any fps) 20
                                        basin/Basin Shoulder (AIR>AIR) 49; basin/Basin North-east Corner (RIDE>RIDE) 28; basin/Basin Hip (AIR>AIR) 27; basin/Basin Shoulder (RIDE>RIDE) 15; spillway/Sluice Gates (AIR>AIR) 14; basin/Basin Hip (RIDE>RIDE) 10; basin/Basin North-east Corner (AIR>AIR) 8; plaza/Gatehouse (AIR>AIR) 6; basin/Basin East Wall (RIDE>RIDE) 5; plaza/Gauge Pool (RIDE>RIDE) 5
stuck                      8      0.0%   120 fps 8
                                        fishladder/Fish steps landing (RIDE>RIDE) 2; plaza/Gauge Pool (RIDE>RIDE) 2; plaza/Headworks plaza (RIDE>RIDE) 1; fishladder/Eel Rail (RIDE>RIDE) 1; hall/Balcony Handrail (RIDE>RIDE) 1; plaza/Tree (RIDE>RIDE) 1
hang                       1      0.0%   hands still (any fps) 1
                                        plaza/Tree (AIR>AIR) 1
held up                   33      0.0%   120 fps 2, 30 fps 2, hands still (any fps) 29
                                        plaza/Tree (AIR>AIR) 22; hall/Pit Two (AIR>AIR) 9; bounds/Boundary screen (AIR>AIR) 1; hall/Window (AIR>AIR) 1
lost the ground          603      0.0%   120 fps 43, 30 fps 38, hands still (any fps) 522
                                        plaza/Gatehouse (RIDE>AIR) 107; basin/Gate Pier (RIDE>AIR) 79; bounds/Boundary coping (RIDE>AIR) 67; basin/West Mouth (RIDE>AIR) 40; basin/East Mouth (RIDE>AIR) 37; outfall/Outfall North Wall (RIDE>AIR) 37; outfall/Outfall Hip (RIDE>AIR) 30; outfall/Outfall East Wall (RIDE>AIR) 28; channel/Viaduct Pier Two (RIDE>AIR) 26; channel/Viaduct Pier Three (RIDE>AIR) 25
went up a kerb             4      0.0%   120 fps 2, hands still (any fps) 2
                                        plaza/Pool Ramp West (RIDE>RIDE) 2; fishladder/Fish Steps Five (RIDE>AIR) 1; hall/Balcony Handrail (RIDE>RIDE) 1
turned at once           122      0.0%   120 fps 8, 30 fps 4, hands still (any fps) 110
                                        channel/Pipe Bridge (RIDE>RIDE) 14; hall/Generator Plinth (RIDE>RIDE) 12; basin/Basin Stairs (RIDE>RIDE) 9; plaza/Headworks plaza (RIDE>RIDE) 8; plaza/Tree (RIDE>RIDE) 7; hall/Turbine hall (RIDE>RIDE) 7; hall/Number Three (RIDE>RIDE) 6; channel/Tailrace channel (RIDE>RIDE) 6; plaza/Pool Ramp East (RIDE>RIDE) 5; terrace/Undercroft front (RIDE>RIDE) 4
turned in passing        229      0.0%   120 fps 11, hands still (any fps) 218
                                        plaza/Tree (RIDE>RIDE) 65; channel/Pipe Bridge (RIDE>RIDE) 50; plaza/Headworks plaza (RIDE>RIDE) 24; terrace/Terrace and undercroft (RIDE>RIDE) 6; forecourt/Forecourt (RIDE>RIDE) 6; forecourt/Gable Quarter (RIDE>RIDE) 5; terrace/The Turnaround (RIDE>RIDE) 4; spillway/Sluice Gates (RIDE>RIDE) 4; plaza/Pool Ramp West (RIDE>RIDE) 4; plaza/Guide Wall (RIDE>RIDE) 4
stopped                  482      0.0%   120 fps 86, 30 fps 45, hands still (any fps) 351
                                        forecourt/Retaining Bank (RIDE>RIDE) 81; fishladder/Eel Rail (RIDE>BAIL) 46; bounds/Boundary coping (RIDE>RIDE) 43; penstocks/East Penstock (RIDE>AIR) 37; penstocks/West Penstock (RIDE>AIR) 30; fishladder/Retaining Wall Ledge (RIDE>RIDE) 13; outfall/River wall (AIR>BAIL) 11; haulroad/Lower Haul Gap (RIDE>RIDE) 11; fishladder/Eel Rail (AIR>AIR) 10; outfall/Outfall Corner (AIR>AIR) 9
swallowed lip              3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        outfall/Landing Stage (RIDE>RIDE) 1; penstocks/East Pipe Back (RIDE>RIDE) 1; terrace/Stoplog Slab West (RIDE>RIDE) 1
drawn apart             1473      0.1%   120 fps 935, 30 fps 518, hands still (any fps) 20
                                        bounds/Boundary wall (AIR>WALL) 271; hall/Hall North Wall (AIR>WALL) 146; hall/Hall South Wall (AIR>WALL) 130; hall/Hall East Gable (AIR>WALL) 127; hall/Hall West Gable (AIR>WALL) 105; bounds/Boundary rails (AIR>WALL) 89; hall/Window (AIR>WALL) 63; outfall/River wall (AIR>WALL) 51; terrace/Walk Ledge North (AIR>WALL) 47; plaza/Gatehouse Wall (AIR>WALL) 42
stall stop                26      0.0%   120 fps 9, 30 fps 17
                                        basin/Gate Pier (RIDE>GRIND) 3; elbow/The Elbow (RIDE>GRIND) 3; plaza/Gauge Pool (RIDE>GRIND) 3; hall/Pit Two (RIDE>GRIND) 2; outfall/Outfall North Wall (RIDE>GRIND) 1; outfall/Outfall Corner (RIDE>GRIND) 1; basin/Gate Pier (AIR>GRIND) 1; basin/Basin Hip (AIR>GRIND) 1; basin/Basin North-east Corner (RIDE>GRIND) 1; hall/Pit One (AIR>GRIND) 1
hard landing            1748      0.1%   120 fps 685, 30 fps 773, hands still (any fps) 290
                                        bounds/Boundary wall (AIR>RIDE) 92; hall/Hall South Wall (AIR>RIDE) 58; outfall/Outfall and levee (AIR>RIDE) 50; basin/Forebay basin (AIR>RIDE) 49; terrace/Terrace and undercroft (AIR>RIDE) 41; hall/Hall North Wall (AIR>RIDE) 41; channel/Tailrace channel (AIR>RIDE) 39; basin/Gate Pier (AIR>RIDE) 38; penstocks/West Penstock (AIR>RIDE) 35; channel/Viaduct Pier Three (AIR>RIDE) 32
jump (note)             9359      0.7%   120 fps 2908, 30 fps 1965, hands still (any fps) 4486
                                        plaza/Tree (AIR>AIR) 1053; bounds/Boundary wall (AIR>AIR) 1033; hall/Hall South Wall (AIR>AIR) 760; hall/Window (AIR>AIR) 738; hall/Hall North Wall (AIR>AIR) 686; bounds/Boundary coping (AIR>AIR) 646; hall/Hall East Gable (AIR>AIR) 528; plaza/Tree (RIDE>RIDE) 514; hall/Hall West Gable (AIR>AIR) 447; plaza/Gatehouse Wall (AIR>AIR) 237
snap (note)             7247      0.5%   120 fps 901, 30 fps 902, hands still (any fps) 5444
                                        bounds/Boundary coping (AIR>RIDE) 794; basin/Gate Pier (AIR>RIDE) 242; hall/Pit Two (AIR>RIDE) 238; elbow/The Elbow (AIR>RIDE) 199; channel/Viaduct Pier Three (AIR>RIDE) 198; basin/West Mouth (AIR>RIDE) 196; channel/Viaduct Pier One (AIR>RIDE) 182; channel/Viaduct Pier Four (AIR>RIDE) 182; channel/Viaduct Pier Two (AIR>RIDE) 178; basin/East Mouth (AIR>RIDE) 169
graze board (note)       369      0.0%   120 fps 30, 30 fps 8, hands still (any fps) 331
                                        plaza/Gauge Pool (RIDE>RIDE) 353; hall/Turbine hall (RIDE>RIDE) 92; outfall/Landing Stage (RIDE>RIDE) 52; hall/Pit One Spout (RIDE>RIDE) 48; hall/The Headrace (RIDE>RIDE) 41; basin/Forebay basin (RIDE>RIDE) 10; elbow/The Elbow (RIDE>RIDE) 10; outfall/Outfall South Wall (RIDE>RIDE) 10; outfall/Outfall and levee (RIDE>RIDE) 10; basin/The Slip (RIDE>RIDE) 9
graze drawn board (note)     1387      0.1%   120 fps 307, 30 fps 820, hands still (any fps) 260
                                        basin/Forebay basin (GRIND>GRIND) 172; basin/Gate Pier (GRIND>GRIND) 170; outfall/Outfall and levee (GRIND>GRIND) 142; hall/Turbine hall (GRIND>GRIND) 109; hall/Pit Two (GRIND>GRIND) 106; plaza/Gauge Pool (RIDE>RIDE) 105; outfall/Outfall Corner (GRIND>GRIND) 66; outfall/Outfall East Wall (GRIND>GRIND) 60; hall/Turbine hall (RIDE>RIDE) 56; basin/Forebay basin (RIDE>RIDE) 52
graze legs (note)          3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        channel/Pipe Bridge (AIR>AIR) 1; spillway/Training Wall (AIR>AIR) 1; fishladder/Retaining Wall Ledge (AIR>AIR) 1
tree's top: hang (note)        4      0.0%   120 fps 1, hands still (any fps) 3
                                        plaza/Tree (AIR>AIR) 4
tree's top: held up (note)        4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>AIR) 4
tree's top: through drawn body (note)       13      0.0%   120 fps 1, 30 fps 2, hands still (any fps) 10
                                        plaza/Tree (AIR>AIR) 26
tree's top: graze drawn board (note)        4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>AIR) 5
tree's top: through drawn board (note)        1      0.0%   hands still (any fps) 1
                                        plaza/Tree (AIR>AIR) 1
through body               0
through board              0
through legs               0
below                      0
inside                     0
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
  through drawn board  basin/Basin North Wall  GRIND>AIR  tick 41  start ride pos (33.74887, 2.512689, -48.90535) vel (-3.613188, 3.214014, -11.63508) up (-0.016398, 0.962452, 0.270955) fwd (-0.286761, 0.25508, -0.923419) seed 7172, mash, inputs [[0, -1.0, 1.0, 11], [16, -1.0, 1.0, 27], [20, -1.0, 1.0, 11], [24, 0.5, 1.0, 11], [28, 0.5, 0.0, 11], [40, 0.5, 0.0, 10], [44, 0.5, 0.0, 8], [48, 0.5, 0.0, 0],
  through drawn board  basin/Basin South-east Corner  GRIND>AIR  tick 37  start ride pos (35.54869, 2.611627, -31.27035) vel (0.86828, 4.387662, 11.77941) up (-0.160205, 0.928802, -0.334157) fwd (0.068911, 0.348227, 0.934874) seed 17249, mash, inputs [[0, 1.0, 0.0, 76], [4, 1.0, -1.0, 76], [12, 1.0, 0.0, 76], [20, 1.0, 0.0, 77], [24, -1.0, 0.0, 77], [36, -1.0, 0.0, 76], [40, -1.0, -1.0, 76], [68, -1.0, 0.0, 
  through drawn board  basin/Gate Pier  RIDE>GRIND  tick 15  start ride pos (24.82756, 3.636252, -38.97314) vel (-5.469906, 2.393326, -5.324671) up (-0.664021, 0.123178, 0.737498) fwd (-0.683738, 0.299166, -0.665584) seed 25742, mash, inputs [[0, 0.0, 1.0, 57], [1, 0.0, 1.0, 121], [3, 0.0, -1.0, 121], [6, 0.0, -1.0, 89], [9, 0.0, -1.0, 88], [13, 0.0, -1.0, 92], [14, 0.0, 1.0, 92], [17, 0.0, 1.0, 28]
  through drawn board  basin/Gate Pier  AIR>AIR  tick 62  start ride pos (22.89221, 2.400002, -38.84812) vel (6.632192, 0.0, -4.473704) up (0.0, 1.0, 0.0) fwd (0.829024, 0.0, -0.559213) seed 42438, mash, inputs [[0, 1.0, 0.0, 3], [4, 0.5, 0.0, 3], [8, 0.5, 0.0, 19], [12, 0.5, 0.0, 17], [16, 0.5, 0.0, 1], [20, 0.5, 0.0, 9], [24, 0.5, -1.0, 9], [32, 0.5, 1.0, 9], [44, 0.
  through drawn board  basin/West Mouth  AIR>AIR  tick 10  start ride pos (20.00309, 4.656562, -28.99279) vel (-3.224408, 10.60197, 3.186683) up (-0.255091, 0.206353, -0.944641) fwd (-0.27964, 0.919468, 0.276369) seed 24422, mash, inputs [[0, -1.0, 1.0, 13], [8, -1.0, 1.0, 12], [16, 0.0, 1.0, 12], [20, 0.0, 1.0, 8], [24, 1.0, 1.0, 8], [28, 1.0, 1.0, 40], [32, 1.0, 1.0, 44], [40, 1.0, 1.0, 40], [
  through drawn board  bounds/Boundary screen  AIR>AIR  tick 44  start air pos (-50.74648, 9.645206, 19.25252) vel (-2.51493, 2.507491, 7.517541) up (0.0, 1.0, 0.0) fwd (-0.317259, 0.0, 0.948339) seed 7395, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Viaduct Pier One  AIR>AIR  tick 10  start ride pos (-23.61855, 1.612007, 21.98394) vel (-4.406961, 6.634017, 0.753995) up (0.543081, 0.270417, 0.794945) fwd (-0.55087, 0.829252, 0.094249) seed 23049, mash, inputs [[0, 1.0, 1.0, 25], [2, 1.0, 1.0, 9], [3, 1.0, 1.0, 11], [4, 1.0, 0.0, 11], [8, 1.0, 0.0, 10], [9, -0.5, 0.0, 10], [11, -1.0, 0.0, 10], [12, 0.5, 0.0, 10], [15,
  through drawn board  channel/Viaduct Pier Three  RIDE>GRIND  tick 60  start air pos (23.61638, 0.58552, 23.15103) vel (-5.656854, -1.855218, -4.372211) up (0.0, 1.0, 0.0) fwd (-0.791217, 0.0, -0.611536) seed 45299, mash, inputs [[0, 1.0, 0.0, 29], [12, 1.0, -1.0, 29], [20, 1.0, -1.0, 61], [48, 1.0, -1.0, 45], [68, 1.0, -1.0, 109]]
  through drawn board  doubleset/Lower Eight  AIR>AIR  tick 5  start air pos (-19.40077, 3.576342, -13.20099) vel (5.333651, 2.048753, -12.87381) up (0.0, 1.0, 0.0) fwd (0.382753, 0.0, -0.92385) seed 6017, mash, inputs [[0, 1.0, -1.0, 64], [4, -0.5, -1.0, 64], [8, -0.5, -1.0, 96]]
  through drawn board  fishladder/Eel Rail  AIR>AIR  tick 34  start air pos (-39.93376, 1.541194, 4.082102) vel (1.608034, 1.730404, -2.421587) up (0.0, 1.0, 0.0) fwd (0.553185, 0.0, -0.833058) seed 20529, mash, inputs [[0, 0.0, -1.0, 18], [1, 0.0, -1.0, 19], [3, 0.0, 0.0, 19], [5, 0.5, 0.0, 19], [6, -0.5, 0.0, 19], [8, -1.0, 0.0, 19], [9, -1.0, 1.0, 19], [11, -1.0, 1.0, 3], [
  through drawn board  fishladder/Fish Steps Three  AIR>AIR  tick 9  start air pos (-40.08434, 2.663407, -13.86458) vel (4.423905, 3.061383, -13.1557) up (0.0, 1.0, 0.0) fwd (0.318734, 0.0, -0.947844) seed 46928, mash, inputs [[0, 1.0, 1.0, 16], [4, 1.0, 1.0, 80], [8, 1.0, 1.0, 64], [12, 0.0, 1.0, 64]]
  through drawn board  fishladder/Plaza Parapet  AIR>RIDE  tick 90  start ride pos (-34.33333, 2.6, -12.10589) vel (-5.615703, 0.0, -12.82435) up (0.0, 1.0, 0.0) fwd (-0.401122, 0.0, -0.916025) seed 59967, mash, inputs [[0, 1.0, 0.0, 0], [1, 1.0, 0.0, 1], [2, 1.0, 0.0, 3], [3, 0.5, 0.0, 3], [5, 0.5, 1.0, 3], [8, 0.5, 1.0, 1], [9, 0.5, -1.0, 1], [10, 0.5, -1.0, 33], [14, 0.5, -
  through drawn board  fishladder/Screens Quarter  AIR>AIR  tick 71  start ride pos (-37.59177, 5.0, -40.5) vel (-12.52685, 0.0, 6.251234) up (0.0, 1.0, 0.0) fwd (-0.894775, 0.0, 0.446517) seed 23985, mash, inputs [[0, 0.0, -1.0, 67], [2, 0.0, 0.0, 67], [4, 0.0, 0.0, 71], [5, 0.0, 0.0, 79], [7, 0.0, 0.0, 77], [17, 1.0, 0.0, 77], [18, 1.0, 1.0, 77], [22, 1.0, -1.0, 77], [2
  through drawn board  hall/Pit Two  RIDE>GRIND  tick 6  start ride pos (32.17154, 2.095463, -5.473174) vel (-0.332562, 6.380078, 4.814977) up (-0.850135, 0.288249, -0.440661) fwd (-0.04157, 0.79751, 0.601872) seed 57469, mash, inputs [[0, 1.0, 1.0, 20], [1, 1.0, 1.0, 28], [3, 1.0, 1.0, 24], [4, -0.5, 1.0, 24], [6, -0.5, 1.0, 56], [8, -0.5, 1.0, 40], [11, -0.5, 1.0, 32], [12, -0.5, 0.0, 32], 
  through drawn board  hall/Pit Two  GRIND>GRIND  tick 3  start ride pos (32.25113, 2.343642, -5.487967) vel (4.154046, 11.62372, -2.528452) up (-0.840905, 0.190318, -0.506615) fwd (0.329686, 0.922517, -0.200671) seed 19442, mash, inputs [[0, -1.0, 1.0, 40], [24, -0.5, 1.0, 40], [28, -0.5, 0.0, 40], [44, -0.5, 0.0, 41], [48, 0.0, 0.0, 41], [52, 0.0, -1.0, 41], [60, 0.0, -1.0, 105], [64, 0.0, -1.
  through drawn board  hall/The Headrace  AIR>AIR  tick 72  start air pos (15.70709, 2.556928, -14.59505) vel (8.499617, -10.1169, 0.609841) up (0.0, 1.0, 0.0) fwd (0.997436, 0.0, 0.071565) seed 33403, mash, inputs [[0, -1.0, 1.0, 0], [5, -1.0, 1.0, 8], [6, -1.0, -1.0, 8], [7, -1.0, -1.0, 10], [9, -1.0, -1.0, 74], [10, 0.5, -1.0, 74], [11, 0.5, -1.0, 10], [14, 0.5, -1.0, 1
  through drawn board  hall/The Headrace  GRIND>AIR  tick 71  start air pos (15.70709, 2.556928, -14.59505) vel (8.499617, -10.1169, 0.609841) up (0.0, 1.0, 0.0) fwd (0.997436, 0.0, 0.071565) seed 33403, mash, inputs [[0, -1.0, 1.0, 0], [5, -1.0, 1.0, 8], [6, -1.0, -1.0, 8], [7, -1.0, -1.0, 10], [9, -1.0, -1.0, 74], [10, 0.5, -1.0, 74], [11, 0.5, -1.0, 10], [14, 0.5, -1.0, 1
  through drawn board  haulroad/Haul Parapet Middle  RIDE>GRIND  tick 11  start ride pos (60.0093, 4.450907, -40.47429) vel (2.016268, 3.749837, 6.77299) up (-0.905707, 0.422393, 0.035766) fwd (0.252033, 0.46873, 0.846624) seed 46677, mash, inputs [[0, 1.0, 1.0, 3], [6, 1.0, 1.0, 11], [7, 0.5, 1.0, 11], [9, 0.5, 1.0, 75], [10, 0.5, 1.0, 74], [11, 0.5, -1.0, 74], [12, 0.5, -1.0, 72], [15, 0.5, 1.0, 72], [1
  through drawn board  haulroad/Landing Parapet  AIR>AIR  tick 232  start ride pos (41.99364, 0.4, 20.90729) vel (12.46759, 0.0, -6.368608) up (0.0, 1.0, 0.0) fwd (0.890542, 0.0, -0.454901) seed 3499, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  outfall/Landing Stage  AIR>RIDE  tick 36  start ride pos (-45.95833, 0.614431, 28.22853) vel (-13.14506, 2.516933, 4.107604) up (0.0, 0.85266, -0.522467) fwd (-0.938933, 0.179781, 0.2934) seed 15131, mash, inputs [[0, 0.0, 0.0, 4], [1, 0.0, -1.0, 4], [3, -1.0, -1.0, 4], [5, 1.0, -1.0, 4], [7, 0.5, -1.0, 4], [9, 0.5, -1.0, 12], [10, 0.5, -1.0, 44], [13, 0.5, 0.0, 44], [18
  through drawn board  outfall/Outfall Hip  RIDE>GRIND  tick 66  start air pos (64.20129, 1.616361, 16.389) vel (-9.899495, -2.394843, 9.302491) up (0.0, 1.0, 0.0) fwd (-0.728739, 0.0, 0.684791) seed 37138, mash, inputs [[0, 0.0, 1.0, 40], [8, 0.0, 1.0, 56], [20, 0.0, 1.0, 48], [40, 0.0, 1.0, 16], [44, 0.0, -1.0, 16], [56, 0.0, -1.0, 0], [60, 0.0, -1.0, 8], [64, 0.0, -1.0, 12]]
  through drawn board  penstocks/East Headwall  AIR>RIDE  tick 323  start ride pos (29.66264, 2.407631, -29.66937) vel (10.99288, 1.450745, 8.547048) up (-0.095896, 0.994354, -0.045441) fwd (0.785205, 0.103625, 0.610503) seed 50759, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  penstocks/West Headwall  AIR>AIR  tick 46  start ride pos (13.75012, 2.508533, -31.08708) vel (7.701229, 2.950907, 11.31297) up (0.032909, 0.961401, -0.273177) fwd (0.550088, 0.210779, 0.808069) seed 34779, over, inputs [[0, 0.0, 0.0, 1], [45, 0.0, 1.0, 1], [56, 0.0, 1.0, 0]]
  through drawn board  penstocks/West Headwall  AIR>RIDE  tick 323  start ride pos (17.66264, 2.407631, -29.66937) vel (10.99289, 1.45065, 8.547049) up (-0.095888, 0.994354, -0.045439) fwd (0.785206, 0.103618, 0.610503) seed 24190, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  plaza/Gatehouse Wall  AIR>AIR  tick 12  start air pos (-17.68451, 7.317325, -49.66514) vel (-13.1557, -1.797602, -3.43318) up (0.0, 1.0, 0.0) fwd (-0.967595, 0.0, -0.252509) seed 43801, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  plaza/Gatehouse Wall  AIR>RIDE  tick 13  start air pos (-17.68451, 7.317325, -49.66514) vel (-13.1557, -1.797602, -3.43318) up (0.0, 1.0, 0.0) fwd (-0.967595, 0.0, -0.252509) seed 43801, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  terrace/Walk Ledge North  AIR>WALL  tick 77  start air pos (52.80958, 1.186066, -11.53813) vel (-8.712736, -2.739531, -9.857007) up (0.0, 1.0, 0.0) fwd (-0.662279, 0.0, -0.749258) seed 238, mash, inputs [[0, -1.0, 0.0, 56], [8, -0.5, 0.0, 56], [40, -0.5, 0.0, 48], [52, -0.5, 0.0, 56], [60, -0.5, 0.0, 120], [72, 0.0, 0.0, 0]]
  through drawn board  terrace/West Draft Hubba East  RIDE>RIDE  tick 128  start ride pos (-3.360816, 0.606274, 19.33306) vel (9.556466, 5.212851, -8.803416) up (-0.48596, 0.873923, -0.010045) fwd (0.682605, 0.372346, -0.628815) seed 52534, over, inputs [[0, 0.0, 0.0, 1], [57, 0.0, 1.0, 1], [68, 0.0, 1.0, 0]]
  got out  basin/Basin East Wall  RIDE>RIDE  tick 229  start ride pos (39.29309, 3.083219, -42.625) vel (8.322349, 6.569932, -8.897048) up (-0.619624, 0.784899, 0.0) fwd (0.601267, 0.47466, -0.642788) seed 14882, over, inputs [[0, 0.0, 1.0, 1], [9, 0.0, 1.0, 0]]
  got out  basin/Basin East Wall  AIR>AIR  tick 211  start ride pos (39.48149, 3.248295, -44.125) vel (7.504782, 7.35175, -8.815338) up (-0.699786, 0.714353, 0.0) fwd (0.547226, 0.536067, -0.642788) seed 6965, over, inputs [[0, 0.0, 1.0, 1], [9, 0.0, 1.0, 0]]
  got out  basin/Basin Hip  AIR>AIR  tick 217  start ride pos (22.04202, 4.026221, -46.99744) vel (-0.882484, 9.930996, -6.320569) up (0.656815, 0.445546, 0.608345) fwd (-0.074756, 0.841268, -0.535424) seed 11091, mash, inputs [[0, 0.0, 0.0, 64], [8, 0.0, 0.0, 66], [12, 1.0, 0.0, 66], [16, 1.0, -1.0, 66], [24, 1.0, 1.0, 66], [48, 1.0, -1.0, 66], [52, 1.0, -1.0, 70], [56, -0.5, -1.0, 7
  got out  basin/Basin Hip  RIDE>RIDE  tick 166  start ride pos (21.94519, 4.819872, -47.29437) vel (2.637516, 9.448723, -7.740792) up (0.857933, 0.160379, 0.488088) fwd (0.211066, 0.756128, -0.619452) seed 41525, over, inputs [[0, 0.0, 0.0, 1], [56, 0.0, 1.0, 1], [67, 0.0, 1.0, 0]]
  got out  basin/Basin North-east Corner  RIDE>RIDE  tick 250  start ride pos (38.09778, 2.522029, -44.75934) vel (9.638812, 2.664897, -9.797531) up (-0.247695, 0.968636, 0.019783) fwd (0.688487, 0.19035, -0.699824) seed 36701, over, inputs [[0, 0.0, 1.0, 1], [5, 0.0, 1.0, 0]]
  got out  basin/Basin North-east Corner  AIR>AIR  tick 238  start ride pos (37.79273, 2.605778, -46.57924) vel (4.232324, 3.716814, -12.81689) up (-0.300402, 0.938025, 0.172824) fwd (0.302309, 0.265487, -0.915492) seed 7898, over, inputs [[0, 0.0, 1.0, 1], [10, 0.0, 1.0, 0]]
  got out  basin/Basin North-west Corner  AIR>AIR  tick 178  start ride pos (15.23251, 2.834087, -43.23826) vel (8.088066, 5.68396, -9.913416) up (0.050684, 0.848003, 0.527563) fwd (0.577719, 0.405997, -0.708101) seed 63992, over, inputs [[0, 0.0, 0.0, 1], [40, 0.0, 1.0, 1], [51, 0.0, 1.0, 0]]
  got out  basin/Basin Shoulder  AIR>AIR  tick 184  start ride pos (17.31242, 2.711341, -43.79045) vel (2.901761, 5.688982, -12.45854) up (0.277925, 0.84771, 0.451825) fwd (0.207269, 0.406356, -0.889896) seed 46058, over, inputs [[0, 0.0, 0.0, 1], [16, 0.0, 1.0, 1], [27, 0.0, 1.0, 0]]
  got out  basin/Basin Shoulder  RIDE>RIDE  tick 163  start ride pos (18.89526, 2.447875, -44.0569) vel (-5.676085, 3.572188, -12.28908) up (0.106991, 0.9669, 0.231641) fwd (-0.405435, 0.255156, -0.877792) seed 60448, over, inputs [[0, 0.0, 0.0, 1], [1, 0.0, 1.0, 1], [12, 0.0, 1.0, 0]]
  got out  haulroad/Haul head pier  RIDE>RIDE  tick 136  start ride pos (60.25, 5.630014, -45.75) vel (6.833128, 8.746003, 0.0) up (-0.788011, 0.615662, 0.0) fwd (0.615662, 0.788011, 0.0) seed 64881, neutral, inputs [[0, 0.0, 0.0, 0]]
  got out  haulroad/Haul head pier  AIR>AIR  tick 109  start ride pos (60.75, 5.630014, -46.75) vel (-5.211372, 6.670252, -7.102702) up (0.788011, 0.615662, 0.0) fwd (-0.471624, 0.603651, -0.642788) seed 52685, over, inputs [[0, 0.0, 0.0, 1], [3, 0.0, 1.0, 1], [14, 0.0, 1.0, 0]]
  got out  plaza/Gatehouse  AIR>AIR  tick 88  start ride pos (-11.79167, 15.6037, -50.16667) vel (-0.0, 1.808499, -2.393602) up (0.0, 0.797867, 0.602833) fwd (-0.0, 0.602833, -0.797867) seed 28777, over, inputs [[0, 0.0, 1.0, 1], [10, 0.0, 1.0, 0]]
  got out  plaza/Gatehouse  RIDE>RIDE  tick 49  start ride pos (-35.5, 15.63519, -50.20833) vel (-0.0, 1.808499, -2.393602) up (0.0, 0.797867, 0.602833) fwd (-0.0, 0.602833, -0.797867) seed 13846, neutral, inputs [[0, 0.0, 0.0, 0]]
  got out  plaza/Gauge Pool  RIDE>RIDE  tick 226  start ride pos (5.233775, 4.750937, -44.47493) vel (6.627932, 4.362491, -9.702566) up (-0.443795, 0.890823, 0.097373) fwd (0.528797, 0.348053, -0.774101) seed 49098, over, inputs [[0, 0.0, 1.0, 1], [6, 0.0, 1.0, 0]]
  got out  spillway/Sluice Gates  AIR>AIR  tick 82  start ride pos (47.0, 9.8, -52.40416) vel (-4.840372, 0.0, -4.840372) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, -0.707107) seed 10649, over, inputs [[0, 0.0, 0.0, 1], [20, 0.0, 1.0, 1], [31, 0.0, 1.0, 0]]
  got out  spillway/Sluice Gates  RIDE>RIDE  tick 58  start ride pos (47.0, 9.8, -52.40416) vel (-0.0, 0.0, -6.845319) up (0.0, 1.0, 0.0) fwd (-0.0, 0.0, -1.0) seed 27941, neutral, inputs [[0, 0.0, 0.0, 0]]
  stuck  fishladder/Eel Rail  RIDE>RIDE  tick 230  start ride pos (-38.37523, 4.84, -32.78692) vel (-1.998486, 0.0, 0.077812) up (0.0, 1.0, 0.0) fwd (-0.999243, 0.0, 0.038906) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  fishladder/Fish steps landing  RIDE>RIDE  tick 261  start ride pos (-40.54167, 2.6, -12.68417) vel (0.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (0.998563, 0.0, -0.053592) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  hall/Balcony Handrail  RIDE>RIDE  tick 264  start ride pos (9.675367, 2.6, -13.64044) vel (-0.306226, 0.0, -1.976417) up (0.0, 1.0, 0.0) fwd (-0.153113, 0.0, -0.988209) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  plaza/Gauge Pool  RIDE>RIDE  tick 182  start ride pos (3.641833, 5.36, -46.82759) vel (0.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (-0.203818, 0.0, 0.979009) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  plaza/Headworks plaza  RIDE>RIDE  tick 261  start ride pos (-24.48693, 5.0, -42.58333) vel (0.0, 0.0, 0.0) up (0.0, 1.0, 0.0) fwd (0.087524, 0.0, -0.996162) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  stuck  plaza/Tree  RIDE>RIDE  tick 208  start ride pos (-10.50356, 5.45, -27.15193) vel (-1.911873, 0.0, 0.587147) up (0.0, 1.0, 0.0) fwd (-0.955936, 0.0, 0.293574) seed 7, fwd, inputs [[0, 0.0, 1.0, 64]]
  hang  plaza/Tree  AIR>AIR  tick 156  start air pos (-10.63527, 6.642528, -30.70173) vel (2.910169, 4.428088, 0.660393) up (0.0, 1.0, 0.0) fwd (0.975206, 0.0, 0.2213) seed 8329, neutral, inputs [[0, 0.0, 0.0, 0]]
  held up  bounds/Boundary screen  AIR>AIR  tick 170  start ride pos (-51.9375, 12.38333, 29.1875) vel (-1.799997, 2.400002, 0.0) up (0.800001, 0.599999, 0.0) fwd (-0.599999, 0.800001, 0.0) seed 59792, neutral, inputs [[0, 0.0, 0.0, 0]]
  held up  hall/Pit Two  AIR>AIR  tick 132  start air pos (27.6083, 2.061528, -13.32059) vel (-13.10232, 0.680229, 4.901801) up (0.0, 1.0, 0.0) fwd (-0.936601, 0.0, 0.350398) seed 24612, neutral, inputs [[0, 0.0, 0.0, 0]]
  held up  hall/Window  AIR>AIR  tick 168  start air pos (9.705017, 6.464073, 4.074277) vel (2.819078, 3.5784, -1.02606) up (0.0, 1.0, 0.0) fwd (0.939693, 0.0, -0.34202) seed 14472, neutral, inputs [[0, 0.0, 0.0, 0]]
  held up  plaza/Tree  AIR>AIR  tick 168  start ride pos (-32.7658, 9.958695, -40.07221) vel (1.20352, 0.065735, -2.747221) up (0.878535, 0.273791, 0.391426) fwd (0.401173, 0.021912, -0.91574) seed 37955, mash, inputs [[0, 1.0, 1.0, 11], [6, 1.0, -1.0, 11], [10, 1.0, -1.0, 15], [11, 1.0, -1.0, 7], [14, 1.0, -1.0, 23], [16, 1.0, -1.0, 55], [17, 1.0, -1.0, 63], [18, 1.0, -1.0, 
  went up a kerb  fishladder/Fish Steps Five  RIDE>AIR  tick 5  start ride pos (-37.41667, 1.72, 2.41) vel (2.856797, 0.0, -0.915812) up (0.0, 1.0, 0.0) fwd (0.952266, 0.0, -0.305271) seed 16646, neutral, inputs [[0, 0.0, 0.0, 0]]

furthest drawn apart from where he is (the board's place moves at once, the picture is eased after it), place by place:
  0.452 m  hall/Hall North Wall  AIR>WALL (plant, 0.00 m apart before) at (28.28, 9.221, -19.698), 89 degrees to the wall (90: straight at it), 3.1 m/s; start air pos (28.27967, 8.701657, -18.4) vel (0.0, 3.27, -3.0) fwd (0.0, 0.0, -1.0) seed 23772, mash, inputs [[0, 0.0, 1.0, 37], [1, 0.5, 1.0, 37], [2, 0.5, 1.0, 101], [3, 0.0, 1.0, 101], [5, -0.5, 1.0, 101], [9, -0.5, 1.0, 69], [10, 0.5, 1.0, 69], [11, 0.0, 1.0, 69], 
  0.408 m  hall/Hall North Wall  AIR>WALL (ride, 0.24 m apart before) at (27.345, 6.927, -20.002), -3 degrees to the wall (90: straight at it), 7.6 m/s; start air pos (23.60073, 6.515586, -21.0) vel (7.517541, 5.106009, 2.736161) fwd (0.939693, 0.0, 0.34202) seed 23667, mash, inputs [[0, -1.0, -1.0, 16], [2, -1.0, 0.0, 16], [3, -1.0, -1.0, 16], [5, -1.0, -1.0, 80], [7, 1.0, -1.0, 80], [11, 1.0, -1.0, 84], [20, 1.0, -1.0, 20], [21, 1.0, 1.0,
  0.405 m  hall/Hall East Gable  AIR>WALL (ride, 0.22 m apart before) at (43.398, 10.617, -0.95), -2 degrees to the wall (90: straight at it), 13.4 m/s; start air pos (42.64823, 10.4581, -5.320159) vel (4.788282, 1.5402, 13.1557) fwd (0.34202, 0.0, 0.939693) seed 29906, mash, inputs [[0, -1.0, -1.0, 21], [8, -1.0, -1.0, 85], [12, 0.5, -1.0, 85], [16, 0.0, -1.0, 85], [32, -1.0, -1.0, 85], [36, -1.0, -1.0, 93], [48, -1.0, -1.0, 77], [52, -1.0
  0.400 m  bounds/Boundary wall  AIR>WALL (ride, 0.23 m apart before) at (66.998, 8.544, -44.876), -2 degrees to the wall (90: straight at it), 13.2 m/s; start air pos (66.0, 8.872952, -39.96502) vel (4.788282, 0.619768, -13.1557) fwd (0.34202, 0.0, -0.939693) seed 47875, mash, inputs [[0, 1.0, -1.0, 36], [4, 1.0, -1.0, 38], [24, 1.0, -1.0, 54], [28, 1.0, -1.0, 55], [32, 0.0, -1.0, 55], [40, 0.0, -1.0, 63], [44, 0.0, -1.0, 59], [48, 0.0, -1.0
  0.395 m  hall/Hall East Gable  AIR>WALL (ride, 0.21 m apart before) at (43.398, 13.426, -4.934), -3 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (42.40001, 13.36331, 0.001242) vel (4.788282, 2.048752, -13.1557) fwd (0.34202, 0.0, -0.939693) seed 32289, mash, inputs [[0, 0.0, 1.0, 21], [12, -0.5, 1.0, 21], [24, -0.5, 0.0, 21], [36, -0.5, 1.0, 21], [40, -0.5, 1.0, 29], [56, -0.5, 1.0, 21]]
  0.394 m  bounds/Boundary wall  AIR>WALL (ride, 0.23 m apart before) at (-51.498, 7.145, -20.763), -4 degrees to the wall (90: straight at it), 13.4 m/s; start air pos (-50.5, 7.160233, -15.27336) vel (-4.788282, 2.048752, -13.1557) fwd (-0.34202, 0.0, -0.939693) seed 41789, mash, inputs [[0, -1.0, 1.0, 0], [2, -1.0, 1.0, 64], [3, -1.0, 1.0, 0], [5, 1.0, 1.0, 0], [7, 1.0, 1.0, 2], [9, 1.0, 1.0, 34], [10, 1.0, 1.0, 98], [15, 1.0, -1.0, 98], [18, 
  0.394 m  hall/Hall North Wall  AIR>WALL (ride, 0.23 m apart before) at (17.881, 5.937, -19.398), -3 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (23.44748, 5.969399, -18.4) vel (-13.1557, 2.048752, -4.788282) fwd (-0.939693, 0.0, -0.34202) seed 22923, mash, inputs [[0, 1.0, 1.0, 6], [5, 1.0, -1.0, 6], [7, 1.0, 1.0, 6], [8, 1.0, 1.0, 22], [9, 0.5, 1.0, 22], [11, 0.5, 1.0, 18], [12, 0.5, 1.0, 16], [14, 0.5, 1.0, 18], [19, 0
  0.392 m  hall/Hall East Gable  AIR>WALL (ride, 0.23 m apart before) at (44.002, 11.05, -0.676), -3 degrees to the wall (90: straight at it), 7.5 m/s; start air pos (45.0, 10.4726, -4.200713) vel (-2.736161, 3.585315, 7.517541) fwd (-0.34202, 0.0, 0.939693) seed 48823, mash, inputs [[0, 1.0, 1.0, 97], [16, 1.0, 1.0, 101], [24, 1.0, 1.0, 69], [32, -0.5, 1.0, 69], [36, -0.5, 1.0, 65], [48, 0.5, 1.0, 65], [52, 0.5, 1.0, 73], [68, 0.5, 1.0, 65
  0.390 m  basin/East Mouth  AIR>WALL (ride, 0.22 m apart before) at (30.487, 3.817, -23.276), -7 degrees to the wall (90: straight at it), 7.7 m/s; start ride pos (30.17995, 2.958436, -27.45093) vel (1.533053, 2.440086, 7.462957) fwd (0.191632, 0.305011, 0.93287) seed 26989, mash, inputs [[0, 0.0, 1.0, 50], [8, 0.0, 1.0, 48], [12, 0.0, 1.0, 49], [20, 0.5, 1.0, 49], [24, 0.5, 1.0, 17], [28, 1.0, 1.0, 17], [32, 1.0, 1.0, 19], [40, 1.0, 0.0, 19], [
  0.387 m  bounds/Boundary wall  AIR>WALL (ride, 0.22 m apart before) at (66.998, 1.701, 1.344), -8 degrees to the wall (90: straight at it), 7.5 m/s; start air pos (66.0, 1.061494, 4.15581) vel (2.736161, 3.585315, -7.517541) fwd (0.34202, 0.0, -0.939693) seed 54983, mash, inputs [[0, 1.0, 1.0, 32], [1, 0.0, 1.0, 32], [2, 0.0, 1.0, 34], [3, 0.0, 1.0, 38], [4, 0.0, 0.0, 38], [9, 0.0, 0.0, 46], [10, 0.0, 0.0, 47], [17, 0.5, 0.0, 47], [19, 

driven at: 230 obstacles and other things; nothing judged wrong at 26 of them (every one by angle in by_obstacle_and_angle.tsv)
by angle, all of them together (degrees off straight on; runs, and what was found, notes left out):
  air -45                         70159   through drawn board 1, held up 1, lost the ground 40, turned at once 4, stopped 8, drawn apart 107, hard landing 138
  air -70                         67512   through drawn board 2, held up 2, lost the ground 6, turned at once 4, stopped 24, drawn apart 299, stall stop 1, hard landing 208
  air 0                           75432   through drawn board 1, held up 2, stopped 9, drawn apart 34, hard landing 24
  air 45                          69478   through drawn board 3, hang 1, held up 2, lost the ground 34, turned at once 2, stopped 3, drawn apart 102, stall stop 2, hard landing 121
  air 70                          67849   through drawn board 2, held up 7, lost the ground 19, turned at once 4, stopped 21, drawn apart 317, hard landing 194
  border air -50                   1171   drawn apart 8
  border air 0                     1545   hard landing 1
  border air 50                    4080   nothing
  border ride 0                    3554   stopped 16, drawn apart 1
  border ride 44                    284   stopped 2
  border ride 45                   2153   stopped 1
  border ride 89                      7   nothing
  border ride 90                    555   lost the ground 25
  crest down -35                    382   lost the ground 1
  crest down 0                     1740   stopped 46
  crest down 35                     377   stopped 13
  crest up -25                      732   stopped 7
  crest up -45                      728   nothing
  crest up 0                       4410   stopped 7
  crest up 25                       730   nothing
  crest up 45                       726   stopped 2
  ollie -45                       34718   held up 1, lost the ground 7, turned at once 1, stopped 6, drawn apart 62, hard landing 76
  ollie -70                       30573   held up 3, lost the ground 5, turned at once 3, stopped 14, drawn apart 144, hard landing 104
  ollie 0                         37745   held up 1, went up a kerb 1, stopped 20, drawn apart 58, hard landing 78
  ollie 45                        34274   lost the ground 4, turned at once 4, stopped 11, drawn apart 58, stall stop 1, hard landing 68
  ollie 70                        30820   through drawn board 1, held up 2, lost the ground 9, turned at once 3, stopped 15, drawn apart 149, stall stop 1, hard landing 92
  out                             57217   through drawn board 8, got out 184, lost the ground 3, turned at once 7, turned in passing 2, stopped 65, swallowed lip 2, drawn apart 28, stall stop 2, hard landing 173
  roll at -45                     16619   through drawn board 1, turned at once 4, turned in passing 10, stopped 17, drawn apart 6, hard landing 3
  roll at -70                     14836   turned at once 8, turned in passing 23, stopped 5, drawn apart 13, hard landing 11
  roll at 0                       17073   through drawn board 2, turned at once 2, turned in passing 4, stopped 5, drawn apart 9, hard landing 6
  roll at 45                      16626   turned at once 4, turned in passing 7, stopped 27, drawn apart 13, hard landing 10
  roll at 70                      14839   through drawn board 1, turned at once 10, turned in passing 26, stopped 8, drawn apart 17, hard landing 12
  roll on 0                       59139   held up 1, lost the ground 2, went up a kerb 1, turned at once 1, turned in passing 4, stopped 17, drawn apart 1, hard landing 6
  roll on 180                     59139   through drawn body 1, held up 3, lost the ground 6, turned at once 9, turned in passing 1, stopped 37, drawn apart 1, hard landing 4
  roll on 270                     59223   through drawn body 3, through drawn board 1, held up 3, lost the ground 89, went up a kerb 1, turned at once 12, turned in passing 10, stopped 10, drawn apart 5, hard landing 15
  roll on 90                      59223   through drawn body 1, lost the ground 95, turned at once 8, turned in passing 1, stopped 13, drawn apart 4, hard landing 15
  roll on along an edge of it     37670   held up 1, lost the ground 180, turned in passing 12, stopped 5, swallowed lip 1
  roll on any                     39506   through drawn board 10, held up 4, lost the ground 52, turned at once 2, stopped 27, drawn apart 34, stall stop 18, hard landing 386
  seam 0                          22025   lost the ground 14, turned at once 1, turned in passing 18, hard landing 2
  side -35                         2774   turned in passing 19, stall stop 1
  side -50 down                    1798   turned at once 1, turned in passing 10, stopped 5
  side -60                         2640   lost the ground 1, turned at once 10, turned in passing 20, stopped 2, hard landing 1
  side 0                           2790   lost the ground 1, turned at once 1, turned in passing 8, stopped 1
  side 0 down                      1968   lost the ground 4, turned at once 5, turned in passing 1
  side 35                          2818   turned in passing 15, stopped 1
  side 50 down                     1816   turned in passing 8, stopped 4
  side 60                          2750   turned at once 11, turned in passing 20
  stuck                           20149   stuck 8, lost the ground 6, went up a kerb 1, turned at once 1, turned in passing 10, stopped 8, drawn apart 3
the worst of them, by what was found and from which angles:
  forecourt/Cable Drum         through drawn body 3 of 690 (roll on 180: 1 of 24, roll on 270: 1 of 24, roll on 90: 1 of 24); hard landing 3 of 690 (air -45: 1 of 35, ollie 0: 1 of 24, out: 1 of 49)
  58 Pit Two                   through drawn body 1 of 10260 (roll on 270: 1 of 780); through drawn board 3 of 10260 (roll on any: 2 of 520, out: 1 of 1522); held up 9 of 10260 (air 70: 7 of 465, ollie 70: 2 of 214); lost the ground 23 of 10260 (roll on along an edge of it: 7 of 520, roll on 270: 4 of 780, roll on 90: 4 of 780, air 45: 2 of 578); turned at once 3 of 10260 (ollie -45: 1 of 252, roll on 270: 1 of 780, roll on 90: 1 of 780); stopped 2 of 10260 (air 70: 1 of 465, ollie -70: 1 of 192); drawn apart 2 of 10260 (air 70: 1 of 465, out: 1 of 1522); stall stop 2 of 10260 (roll on any: 2 of 520); hard landing 23 of 10260 (roll on any: 7 of 520, air -45: 2 of 503, air 45: 2 of 578, ollie -45: 2 of 252)
  plaza/Tree                   through drawn body 1 of 46562 (roll on 270: 1 of 1950); stuck 1 of 46562 (stuck: 1 of 188); hang 1 of 46562 (air 45: 1 of 3281); held up 22 of 46562 (roll on any: 4 of 1260, roll on 180: 3 of 1830, roll on 270: 3 of 1950, air -70: 2 of 3397); lost the ground 2 of 46562 (roll on 180: 1 of 1830, side -60: 1 of 924); turned at once 7 of 46562 (side 0 down: 5 of 599, side -50 down: 1 of 515, side 0: 1 of 926); turned in passing 65 of 46562 (side -35: 16 of 922, side 35: 10 of 950, side 0: 8 of 926, side 60: 7 of 950); stopped 8 of 46562 (roll on 270: 3 of 1950, roll at 45: 2 of 682, side -60: 1 of 924, side 50 down: 1 of 523); drawn apart 12 of 46562 (roll on 270: 4 of 1950, roll on 90: 3 of 1950, air 45: 2 of 3281, ollie 45: 1 of 1647); hard landing 29 of 46562 (roll on any: 17 of 1260, ollie -70: 3 of 1682, air 70: 2 of 3274, ollie 70: 2 of 1630)
  43 Gate Pier                 through drawn board 4 of 10729 (roll on any: 2 of 524, roll at -45: 1 of 168, roll at 70: 1 of 171); lost the ground 51 of 10729 (roll on along an edge of it: 21 of 524, roll on any: 10 of 524, roll on 90: 9 of 786, roll on 270: 8 of 786); stopped 3 of 10729 (roll on any: 1 of 524, roll at -70: 1 of 176, roll at 70: 1 of 171); drawn apart 3 of 10729 (roll at 45: 2 of 166, roll on any: 1 of 524); stall stop 4 of 10729 (roll on any: 2 of 524, air 45: 1 of 515, ollie 70: 1 of 244); hard landing 38 of 10729 (roll on any: 10 of 524, ollie 0: 6 of 325, air -45: 4 of 471, ollie 70: 3 of 244)
  152 Eel Rail                 through drawn board 3 of 13488 (air -70: 1 of 664, air 70: 1 of 664, air 45: 1 of 504); stuck 1 of 13488 (stuck: 1 of 256); turned at once 2 of 13488 (air -45: 2 of 706); stopped 60 of 13488 (roll at 45: 24 of 903, roll at -45: 17 of 893, ollie 0: 8 of 401, roll at 0: 4 of 903); drawn apart 3 of 13488 (roll at 0: 1 of 903, stuck: 1 of 256, roll on any: 1 of 496); hard landing 8 of 13488 (roll on any: 7 of 496, roll on 90: 1 of 744)
  28 West Mouth                through drawn board 3 of 6274 (out: 2 of 924, roll at 0: 1 of 54); lost the ground 35 of 6274 (roll on 90: 14 of 450, roll on any: 9 of 300, roll on 270: 6 of 450, air 70: 3 of 319); stopped 2 of 6274 (out: 2 of 924); stall stop 1 of 6274 (roll on any: 1 of 300); hard landing 11 of 6274 (roll on any: 4 of 300, air -70: 2 of 370, ollie 0: 2 of 199, air 45: 1 of 356)
  59 Draft Trench East         through drawn board 2 of 3369 (roll on any: 1 of 161, out: 1 of 501); lost the ground 1 of 3369 (air -70: 1 of 146); stopped 1 of 3369 (ollie 70: 1 of 40); hard landing 16 of 3369 (air -45: 4 of 155, roll on any: 4 of 161, air 0: 2 of 182, ollie -45: 2 of 69)
  122 Upper Haul Gap           through drawn board 1 of 608 (roll on any: 1 of 17); lost the ground 4 of 608 (border ride 90: 2 of 8, side 0: 1 of 15, seam 0: 1 of 16); stopped 6 of 608 (roll on 180: 4 of 24, roll on 0: 1 of 24, side 35: 1 of 15); hard landing 6 of 608 (air -70: 1 of 29, air 70: 1 of 28, ollie -45: 1 of 13, ollie -70: 1 of 13)
  125 Outfall North Wall       through drawn board 1 of 3183 (air -45: 1 of 142); lost the ground 17 of 3183 (roll on along an edge of it: 15 of 146, roll on 270: 2 of 222); turned at once 1 of 3183 (out: 1 of 605); stopped 1 of 3183 (roll on any: 1 of 152); drawn apart 1 of 3183 (out: 1 of 605); stall stop 1 of 3183 (roll on any: 1 of 152); hard landing 10 of 3183 (ollie 0: 3 of 83, air -70: 2 of 144, out: 2 of 605, ollie -45: 1 of 71)
  175 Landing Stage            through drawn board 1 of 13083 (roll on any: 1 of 578); lost the ground 9 of 13083 (roll on 270: 5 of 852, roll on any: 2 of 578, air -70: 1 of 670, roll on along an edge of it: 1 of 566); swallowed lip 1 of 13083 (out: 1 of 1633); hard landing 20 of 13083 (roll on any: 6 of 578, air -45: 3 of 667, ollie 0: 3 of 357, air 45: 2 of 674)
  2 Gatehouse Wall             through drawn board 1 of 8183 (ollie 70: 1 of 357); lost the ground 9 of 8183 (seam 0: 5 of 15, roll on along an edge of it: 4 of 44); stopped 1 of 8183 (ollie 0: 1 of 424); drawn apart 43 of 8183 (air 70: 15 of 817, air -70: 7 of 815, ollie -45: 4 of 419, ollie 0: 4 of 424); hard landing 18 of 8183 (air -70: 5 of 815, ollie -70: 5 of 379, ollie 70: 4 of 357, air 70: 2 of 817)
  21 Lower Handrail            through drawn board 1 of 1989 (air 0: 1 of 117); turned at once 1 of 1989 (roll on 270: 1 of 102); stopped 1 of 1989 (ollie 0: 1 of 60); drawn apart 2 of 1989 (air 70: 1 of 116, ollie 70: 1 of 46); hard landing 1 of 1989 (roll on any: 1 of 68)
  35 Basin North-east Corner   through drawn board 1 of 4961 (out: 1 of 770); got out 36 of 4961 (out: 36 of 770); lost the ground 1 of 4961 (roll on 270: 1 of 384); stall stop 1 of 4961 (roll on any: 1 of 256); hard landing 13 of 4961 (air -45: 3 of 242, out: 3 of 770, roll on any: 2 of 256, air 45: 1 of 297)
  37 Basin South-east Corner   through drawn board 1 of 5292 (out: 1 of 780); stall stop 2 of 5292 (ollie 45: 1 of 143, roll on any: 1 of 268); hard landing 10 of 5292 (ollie 0: 4 of 163, air 45: 2 of 289, out: 2 of 780, air -45: 1 of 263)
  38 East Mouth                through drawn board 1 of 6261 (roll at 0: 1 of 53); lost the ground 32 of 6261 (roll on 270: 14 of 450, roll on 90: 10 of 450, roll on any: 5 of 300, air 70: 2 of 310); drawn apart 1 of 6261 (roll on any: 1 of 300); hard landing 19 of 6261 (out: 4 of 924, air -45: 3 of 323, air -70: 2 of 357, air 45: 2 of 368)
  54 The Headrace              through drawn board 1 of 6401 (air 45: 1 of 309); lost the ground 12 of 6401 (roll on along an edge of it: 6 of 304, roll on 90: 2 of 456, air 70: 1 of 302, roll on 270: 1 of 456); hard landing 20 of 6401 (roll on any: 7 of 304, air -45: 5 of 309, out: 3 of 822, air -70: 2 of 302)
  57 Draft Trench West         through drawn board 1 of 3353 (out: 1 of 501); lost the ground 3 of 3353 (roll on 90: 1 of 246, roll on along an edge of it: 1 of 164, roll on any: 1 of 154); hard landing 13 of 3353 (air 70: 3 of 160, roll on any: 3 of 154, air 0: 2 of 163, air 45: 2 of 152)
  94 Viaduct Pier One          through drawn board 1 of 9524 (roll on any: 1 of 392); lost the ground 18 of 9524 (roll on 270: 7 of 588, roll on 90: 7 of 588, roll on along an edge of it: 2 of 392, air -45: 1 of 507); turned in passing 1 of 9524 (stuck: 1 of 156); stopped 10 of 9524 (ollie 45: 2 of 286, ollie 70: 2 of 272, air -45: 1 of 507, air -70: 1 of 618); drawn apart 5 of 9524 (ollie 45: 2 of 286, air -45: 1 of 507, air -70: 1 of 618, ollie 0: 1 of 313); stall stop 1 of 9524 (air -70: 1 of 618); hard landing 22 of 9524 (roll on any: 8 of 392, air -70: 3 of 618, air 70: 3 of 546, ollie 0: 3 of 313)
  95 Viaduct Pier Two          through drawn board 1 of 9482 (out: 1 of 886); lost the ground 17 of 9482 (roll on 90: 8 of 585, roll on 270: 6 of 585, roll on any: 2 of 390, roll on along an edge of it: 1 of 388); turned in passing 1 of 9482 (stuck: 1 of 156); stopped 2 of 9482 (air -70: 1 of 602, roll on any: 1 of 390); drawn apart 1 of 9482 (ollie 0: 1 of 327); hard landing 31 of 9482 (ollie 0: 5 of 327, roll on any: 5 of 390, air -70: 4 of 602, air 70: 4 of 537)
  96 Viaduct Pier Three        through drawn board 1 of 9533 (air 45: 1 of 594); lost the ground 20 of 9533 (roll on 270: 7 of 588, roll on 90: 7 of 588, roll on along an edge of it: 2 of 392, air -70: 1 of 599); turned at once 1 of 9533 (stuck: 1 of 155); stopped 5 of 9533 (air 70: 1 of 552, ollie -45: 1 of 258, ollie 70: 1 of 251, roll on along an edge of it: 1 of 392); drawn apart 1 of 9533 (out: 1 of 886); hard landing 32 of 9533 (out: 6 of 886, roll on any: 5 of 392, air -70: 4 of 599, ollie 0: 3 of 324)
  bounds/Boundary coping       through drawn board 1 of 8437 (air 70: 1 of 508); lost the ground 67 of 8437 (roll on along an edge of it: 36 of 314, border ride 90: 23 of 172, roll on any: 4 of 335, seam 0: 2 of 6); stopped 51 of 8437 (border ride 0: 16 of 246, roll on 180: 13 of 507, roll on any: 7 of 335, air 0: 6 of 686); drawn apart 28 of 8437 (air 45: 5 of 638, air 70: 5 of 508, air -70: 4 of 490, ollie 45: 3 of 314); hard landing 17 of 8437 (air -70: 3 of 490, air 70: 3 of 508, ollie 0: 3 of 334, air -45: 2 of 632)
  channel/Tailrace channel     through drawn board 1 of 59280 (roll on 270: 1 of 4746); lost the ground 1 of 59280 (roll on any: 1 of 3161); turned at once 6 of 59280 (roll on 180: 3 of 4764, roll on 270: 2 of 4746, ollie 70: 1 of 1672); turned in passing 1 of 59280 (seam 0: 1 of 2521); drawn apart 1 of 59280 (roll on any: 1 of 3161); hard landing 39 of 59280 (roll on any: 16 of 3161, air 70: 7 of 3948, ollie 70: 5 of 1672, air -70: 3 of 3971)
  fishladder/Fish ladder       through drawn board 1 of 8557 (roll on any: 1 of 423); turned at once 2 of 8557 (roll on any: 1 of 423, out: 1 of 744); turned in passing 2 of 8557 (out: 2 of 744); stopped 1 of 8557 (air -45: 1 of 554); drawn apart 2 of 8557 (air -45: 1 of 554, roll on any: 1 of 423); hard landing 3 of 8557 (air 70: 1 of 508, roll on any: 1 of 423, air -70: 1 of 511)
  forecourt/Forecourt          through drawn board 1 of 22303 (roll on any: 1 of 1227); lost the ground 7 of 22303 (roll on along an edge of it: 6 of 1204, seam 0: 1 of 218); turned at once 1 of 22303 (roll on 270: 1 of 1848); turned in passing 6 of 22303 (roll on along an edge of it: 4 of 1204, seam 0: 1 of 218, stuck: 1 of 621); stopped 2 of 22303 (roll on 90: 2 of 1848); drawn apart 2 of 22303 (air -45: 1 of 1591, roll on any: 1 of 1227); hard landing 26 of 22303 (roll on any: 9 of 1227, air 70: 3 of 1506, ollie 45: 3 of 760, air -70: 2 of 1506)
  spillway/Spillway            through drawn board 1 of 18411 (air -70: 1 of 1129); turned at once 2 of 18411 (ollie -70: 1 of 482, roll on 180: 1 of 1485); turned in passing 2 of 18411 (stuck: 1 of 503, roll on along an edge of it: 1 of 816); stopped 2 of 18411 (roll on 270: 1 of 1491, roll on 90: 1 of 1491); drawn apart 1 of 18411 (ollie 45: 1 of 586); hard landing 10 of 18411 (roll on any: 4 of 993, air 45: 2 of 1222, air -70: 1 of 1129, air 70: 1 of 1146)
  32 Basin Shoulder            got out 64 of 4199 (out: 64 of 613); lost the ground 3 of 4199 (roll on along an edge of it: 2 of 204, roll on 270: 1 of 306); stopped 1 of 4199 (roll on any: 1 of 204); hard landing 11 of 4199 (roll on any: 4 of 204, out: 3 of 613, air -45: 1 of 215, air -70: 1 of 204)
  33 Basin Hip                 got out 37 of 4533 (out: 37 of 728); lost the ground 14 of 4533 (roll on 90: 7 of 354, roll on 270: 3 of 354, roll on along an edge of it: 1 of 236, roll on any: 1 of 236); turned at once 1 of 4533 (out: 1 of 728); stopped 1 of 4533 (roll on any: 1 of 236); drawn apart 2 of 4533 (out: 2 of 728); stall stop 1 of 4533 (out: 1 of 728); hard landing 17 of 4533 (roll on any: 4 of 236, air -45: 3 of 246, air 70: 2 of 211, ollie 0: 2 of 153)
  117 Sluice Gates             got out 18 of 3312 (out: 18 of 22); turned in passing 4 of 3312 (roll at 70: 3 of 146, roll at -70: 1 of 150); stopped 1 of 3312 (air 70: 1 of 302); drawn apart 25 of 3312 (air 70: 5 of 302, ollie 70: 4 of 147, air -70: 3 of 303, air -45: 2 of 283); hard landing 9 of 3312 (air 70: 3 of 302, ollie 70: 2 of 147, roll on any: 2 of 36, ollie -70: 1 of 138)
  36 Basin East Wall           got out 9 of 3895 (out: 9 of 405); lost the ground 5 of 3895 (roll on 270: 5 of 270); hard landing 4 of 3895 (out: 2 of 405, ollie 0: 1 of 101, roll on any: 1 of 180)
  plaza/Gatehouse              got out 9 of 5492 (out: 9 of 126); lost the ground 107 of 5492 (air -45: 37 of 558, roll on along an edge of it: 37 of 148, air 45: 28 of 552, ollie -45: 2 of 271); turned at once 1 of 5492 (roll at -70: 1 of 36); stopped 1 of 5492 (air -45: 1 of 558); drawn apart 21 of 5492 (air -45: 6 of 558, air -70: 4 of 506, air 70: 4 of 475, ollie -45: 2 of 271); hard landing 12 of 5492 (air 45: 3 of 552, air 70: 3 of 475, air -45: 2 of 558, air -70: 2 of 506)
  8 Gauge Pool                 got out 5 of 8149 (out: 5 of 884); stuck 2 of 8149 (stuck: 2 of 178); lost the ground 1 of 8149 (ollie -45: 1 of 201); stopped 3 of 8149 (air -70: 2 of 267, air 70: 1 of 312); drawn apart 1 of 8149 (out: 1 of 884); stall stop 3 of 8149 (roll on any: 3 of 440); hard landing 25 of 8149 (roll on any: 7 of 440, ollie 0: 4 of 251, air -45: 4 of 393, air -70: 2 of 267)
  haulroad/Haul head pier      got out 5 of 282 (out: 5 of 28); turned in passing 1 of 282 (roll at 45: 1 of 21); hard landing 2 of 282 (air -45: 1 of 9, out: 1 of 28)
  31 Basin North-west Corner   got out 1 of 3539 (out: 1 of 448); hard landing 9 of 3539 (out: 5 of 448, ollie 45: 2 of 100, air 70: 1 of 191, roll on any: 1 of 156)
  fishladder/Fish steps landing stuck 2 of 5744 (stuck: 2 of 168); turned in passing 1 of 5744 (roll on 270: 1 of 498); stopped 11 of 5744 (air -70: 2 of 373, roll on 90: 2 of 498, roll on any: 2 of 328, air 45: 1 of 372); drawn apart 3 of 5744 (roll on any: 3 of 328); hard landing 1 of 5744 (air -70: 1 of 373)
  71 Balcony Handrail          stuck 1 of 2032 (stuck: 1 of 38); went up a kerb 1 of 2032 (stuck: 1 of 38); turned at once 4 of 2032 (roll on 270: 2 of 114, roll on 90: 2 of 114); drawn apart 1 of 2032 (air 70: 1 of 134); hard landing 1 of 2032 (roll on 0: 1 of 114)
  plaza/Headworks plaza        stuck 1 of 39342 (stuck: 1 of 1064); turned at once 8 of 39342 (ollie 45: 2 of 1325, roll on 180: 2 of 3162, air -45: 1 of 2730, ollie -70: 1 of 1088); turned in passing 24 of 39342 (seam 0: 16 of 811, roll on 270: 3 of 3165, roll on along an edge of it: 2 of 2034, stuck: 2 of 1064); stopped 6 of 39342 (roll on 90: 2 of 3165, air -45: 1 of 2730, air -70: 1 of 2641, air 45: 1 of 2752); drawn apart 2 of 39342 (roll on any: 2 of 2108); hard landing 24 of 39342 (roll on any: 9 of 2108, air -70: 4 of 2641, air -45: 3 of 2730, ollie -45: 3 of 1345)
  bounds/Boundary screen       held up 1 of 4505 (roll on 0: 1 of 192); lost the ground 9 of 4505 (roll on 180: 5 of 192, roll on any: 3 of 128, stuck: 1 of 65); stopped 1 of 4505 (stuck: 1 of 65); drawn apart 33 of 4505 (air -70: 6 of 367, air -45: 5 of 430, air 45: 5 of 442, air 70: 5 of 406); hard landing 12 of 4505 (air -45: 4 of 430, air -70: 2 of 367, ollie -45: 2 of 206, ollie -70: 2 of 185)
  hall/Window                  held up 1 of 11154 (ollie -70: 1 of 547); stopped 1 of 11154 (ollie 0: 1 of 945); drawn apart 65 of 11154 (air -70: 11 of 1225, air 45: 10 of 1607, air 70: 8 of 1117, ollie 70: 8 of 531); hard landing 25 of 11154 (air -70: 6 of 1225, air 70: 6 of 1117, ollie -70: 5 of 547, ollie 70: 4 of 531)
  126 Outfall Hip              lost the ground 26 of 2624 (roll on 90: 8 of 201, roll on any: 8 of 134, roll on 270: 7 of 201, ollie 70: 2 of 69); hard landing 8 of 2624 (ollie 0: 3 of 85, air -70: 1 of 169, air 70: 1 of 136, ollie 45: 1 of 88)
  97 Viaduct Pier Four         lost the ground 18 of 9469 (roll on 270: 7 of 585, roll on 90: 7 of 585, roll on along an edge of it: 2 of 388, air 45: 1 of 562); stopped 3 of 9469 (ollie 45: 1 of 281, roll on along an edge of it: 1 of 388, roll on any: 1 of 390); drawn apart 3 of 9469 (air -70: 1 of 599, air 45: 1 of 562, air 70: 1 of 545); hard landing 21 of 9469 (air -70: 4 of 599, roll on any: 4 of 390, air 70: 3 of 545, ollie 0: 2 of 317)
  ... and 164 more

not reached, by reason:
   8895 patches   6596.9 m2  buried: the open side is inside something   e.g. bounds/Boundary wall 1484, plaza/Gatehouse Wall 538, plaza/Gatehouse back 401, fishladder/Towpath Kerb 400
   2495 patches   2221.5 m2  buried: nothing below, it faces the ground from under it   e.g. bounds/Boundary wall 459, fishladder/Pool Wall East 181, fishladder/Pool Wall West 163, bounds/Far bank 128
    301 patches    131.3 m2  faces another surface under 0.3 m away   e.g. plaza/Tree 75, hall/Hall South Wall 42, plaza/Gatehouse 36, fishladder/Pipe Stack 32
    293 patches     58.0 m2  air: no room to start; air: way blocked   e.g. fishladder/Eel Rail 120, outfall/River wall 41, forecourt/Bus Rail 20, plaza/Gauge Rail 20
    104 patches    341.8 m2  air: no room to start   e.g. outfall/River wall 73, bounds/Far bank 18, fishladder/Eel Rail 5, doubleset/Lower Handrail 3
     26 patches      8.2 m2  air: no room to start; air: way blocked; roll at: no line from the floor   e.g. fishladder/Fish Steps Two 4, hall/Balcony Sixteen 4, plaza/Tree 3, fishladder/Fish Steps Three 3
     11 patches     20.5 m2  air: no room to start; air: way blocked; roll on: no room   e.g. fishladder/Fish pool 4, bounds/Ground outside 3, hall/Hall South Wall 1, fishladder/Fish ladder 1
      7 patches      1.9 m2  air: no room to start; air: way blocked; roll at: no floor to start on; roll at: no room to start   e.g. bounds/Far bank 3, hall/Balcony Sixteen 2, doubleset/Lower Eight 1, hall/Hall North Wall 1
      3 patches      0.1 m2  air: way blocked; roll at: no line from the floor   e.g. plaza/Tree 3
      2 patches      2.3 m2  air: no room to start; air: start inside something; air: way blocked; roll at: no floor in front, or too high to touch   e.g. spillway/Sluice Gates 2
      2 patches     27.9 m2  air: no room to start; air: way blocked; roll at: no floor in front, or too high to touch   e.g. bounds/Far bank 2
      2 patches      0.3 m2  air: no room to start; air: start inside something; air: way blocked; roll on: no room   e.g. bounds/Ground outside 2
      2 patches      0.2 m2  air: no room to start; air: way blocked; roll at: no room to start   e.g. hall/Balcony Handrail 1, fishladder/Fish Steps Four 1
      2 patches      0.5 m2  air: no room to start; roll on: no room   e.g. bounds/Ground outside 2
```

## Edges

```
EDGES  level dd8acc0ace  simulation 51ce85da  258 of 258 edges, 2055 m, 1554 points, 0 of them more than 3 cm from any collision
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

## Seen and solid

```
SEEN AND SOLID  level dd8acc0ace, picture ff5ef7fa: 402837 solid triangles, 4978620 drawn (of every placed model the nearest of its kinds); 182 s
within reach of somebody who rides (at most 2 m over ground that can be rolled to, not inside anything):
solid and not drawn within 5 cm (an invisible wall): 886537 points looked at; things: 0
drawn and nothing solid within 5.6 cm (ridden through): 203945 points looked at (and 72547 of what gives way: plants, stains, water, light); things: 0
lines that can be ground: 258, looked at in 8320 points; half of them within 0.2 cm of something drawn, 95 in 100 within 0.5 cm, all within 1.0 cm; more than 2.5 cm off: 0
```

## Lines

```
LINES  level dd8acc0ace  simulation 51ce85da  programs 5326: 18 rounds, 117140 tries, 84.5 hours of skating
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 12582
  planned: 43 (10 named in the design and 33 gaps): MORE than planned
  by number of obstacles: 3: 868, 4: 612, 5: 549, 6: 562, 7: 620, 8: 737, 9: 902, 10: 914, 11: 975, 12: 1000, 13: 1032, 14: 911, 15: 744, 16: 571, 17: 443, 18: 338, 19: 263, 20: 206, 21: 139, 22: 103, 23: 66, 24: 25, 25: 2
  4118 begin at a spawn, 8464 on a run-up; median length 43.6 s
  longest: 25 obstacles in 98.0 s, worth 230025: Gauge Rail > Counting House > Towpath Kerb > Landing Stage > River Parapet 5 > River Parapet 4 > River Parapet 2 > River Parapet 1 > Outfall Corner > Landing Parapet > Flip Landing > Haul Parapet Bottom > Haul Parapet Middle > Hoist Plinth > Sluice Gates > Basin North Wall > Basin Hip > Basin Shoulder > Gauge Pool > The Weighbridge > Upper Eight > Marble One > Crane Rail > Marble Two > Hall East Gable
  worth most: 230025 (25 obstacles, 98.0 s): Gauge Rail > Counting House > Towpath Kerb > Landing Stage > River Parapet 5 > River Parapet 4 > River Parapet 2 > River Parapet 1 > Outfall Corner > Landing Parapet > Flip Landing > Haul Parapet Bottom > Haul Parapet Middle > Hoist Plinth > Sluice Gates > Basin North Wall > Basin Hip > Basin Shoulder > Gauge Pool > The Weighbridge > Upper Eight > Marble One > Crane Rail > Marble Two > Hall East Gable
obstacles landed: 182 of 182; gaps landed: 25 of 25 (by name); different tricks: 1400
moves tried and landed: up 4464 of 29163, grind 12255 of 24829, pad 4216 of 15342, flat 6888 of 9952, lip 3977 of 9473, over 4058 of 6812, gap 2543 of 4977, wall 2430 of 4183, slappy 90 of 307

never landed (0):
landed, but in no line of three (3):
  gap Parapet Drop                   gap      landed   40
  Crates                             pad      landed   62
  Undercroft Bank East               bank     landed    3

from obstacle to obstacle: 3046 different pairs, 25864 times; 56.3% of the times on pairs that take under 3 s on the average; median pair 3.51 s
slow to leave (mean over 3 s, or never under 2 s): 99
  Landing Stage                      mean 6.0 s, fastest 0.1 s, 20 different next, 463 times
  Landing Parapet                    mean 5.7 s, fastest 0.0 s, 33 different next, 415 times
  20006                              mean 5.3 s, fastest 2.0 s, 2 different next, 2 times
  River Parapet 4                    mean 5.2 s, fastest 2.0 s, 17 different next, 53 times
  Gatehouse Wall                     mean 5.1 s, fastest 0.1 s, 26 different next, 59 times
  Outfall Corner                     mean 5.1 s, fastest 0.9 s, 22 different next, 92 times
  River Parapet 3                    mean 4.9 s, fastest 1.9 s, 22 different next, 90 times
  Counting House                     mean 4.8 s, fastest 1.7 s, 11 different next, 71 times
  Pool Wall West                     mean 4.7 s, fastest 0.3 s, 11 different next, 166 times
  Walk Ramp                          mean 4.7 s, fastest 1.0 s, 7 different next, 35 times
  Hall West Gable                    mean 4.6 s, fastest 2.6 s, 9 different next, 19 times
  Roll-in                            mean 4.5 s, fastest 3.1 s, 6 different next, 7 times
  Outfall Hip                        mean 4.5 s, fastest 0.1 s, 25 different next, 89 times
  River Parapet 5                    mean 4.5 s, fastest 1.9 s, 15 different next, 47 times
  20000                              mean 4.3 s, fastest 3.5 s, 4 different next, 6 times
  Basin North Wall                   mean 4.3 s, fastest 0.6 s, 27 different next, 127 times
  Stoplog Slab West                  mean 4.3 s, fastest 0.5 s, 11 different next, 40 times
  Road Barriers                      mean 4.2 s, fastest 0.0 s, 9 different next, 97 times
  Haul Kerb                          mean 4.2 s, fastest 1.1 s, 19 different next, 154 times
  Gauge House                        mean 4.2 s, fastest 1.9 s, 18 different next, 75 times
landed three times or more, and nothing ever came after: Undercroft Bank East (3), Crates (62), gap Parapet Drop (40), gap Upper Eight (225), gap Lower Eight (131), gap Fish Steps One (116), gap Fish Steps Two (88), gap Fish Steps Three (88), gap Fish Steps Four (108), gap Fish Steps Five (82), gap Fish Steps Six (94), gap Basin Seventeen (63), gap Balcony Sixteen (89), gap Over the Weir (1570), gap Over the Weir (1570), gap Basin Hip Transfer (30), gap Outfall Hip Transfer (25), gap Headwall Drop (19), gap Off the Terrace (348), gap Off the Terrace (348)
only one or two different next ones: gap Elbow to the Steps (1 next, 11 times), Pallets (1 next, 1 times), 20010 (1 next, 1 times), Balcony Wall Hubba (2 next, 8 times), gap Outfall Hip Transfer (2 next, 5 times), Generator Plinth (2 next, 5 times), Arch Bank East (2 next, 2 times), 20006 (2 next, 2 times), Control Balcony (2 next, 2 times)
```

## Jitter

```
JITTER  31 lines (31 of them cover every obstacle that is in one), as they are on their tapes: 31
every press and release moved by up to 0.1 s on its own, 20 times a line; the line lands = nobody falls or stumbles, all its obstacles in one line
  the middle line lands in 35.0% by place (hands that press when they get there), 30.0% by the clock, steering and balance corrected, 10.0% as on the tape
  of all plays: 43.5%, 33.1%, 20.6%; lines that land in more than half of their plays: 9 of 31 (29%) by place, 7 of 31 (23%) by the clock
  the same tricks by the same names: 38.2%, 31.6%, 20.5%; tricks landed in order before the first that was not: 54.7%, 47.9%, 38.7%
everything shifted together, the line lands: -0.10 s: 35.5%, 32.3%, 12.9%; -0.05 s: 54.8%, 45.2%, 22.6%; +0.05 s: 51.6%, 41.9%, 19.4%; +0.10 s: 25.8%, 35.5%, 22.6%
the same 31 lines practised (every press moved to the middle of its window first), by place: the middle line lands in 55.0%, of all plays 50.8%, 16 of 31 lines in more than half of their plays; same tricks 47.9%; at up to 0.05 s the line lands in 67.7%
the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):
  46>13>19                     0 of 20 by place, 0 of 20 by the clock
       6 times  tick   220  RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock (late)   (Ollie to Frontside 50-50, trick 1 of 3)
       5 times  tick   220  AIR    no flip or spin into a grind: he landed beside it or on it and did not lock (late)   (Ollie to Frontside 50-50, trick 1 of 3)
       3 times  tick   586  AIR    no spin: he jumped and landed, and it did not count as that one   (Backside 180, trick 2 of 3)
  17>23>25>22                  1 of 20 by place, 0 of 20 by the clock
       4 times  tick  1256  RIDE   fell: Hit the rail   (Laser Flip, trick 6 of 6)
       2 times  tick   548  AIR    fell: Clipped the ramp   (Ollie, trick 2 of 6)
       2 times  tick  1204  RIDE   fell: Caught the rail   (Laser Flip, trick 6 of 6)
  3>184>29                     1 of 20 by place, 1 of 20 by the clock
       4 times  tick  1076  AIR    no flip or spin into a grind: he had not jumped, or not come down   (Frontside 180 to Switch Frontside Smith Grind, trick 5 of 6)
       3 times  tick  1055  AIR    fell: Board still turning   (Frontside 180 to Switch Frontside Smith Grind, trick 5 of 6)
       3 times  tick  1136  AIR    fell: Hit the ramp   (Switch Frontside 180 Laser Flip, trick 6 of 6)
  3>4>5                        1 of 20 by place, 2 of 20 by the clock
       5 times  tick   896  AIR    no grind: he had not jumped, or not come down   (Frontside Crooked Grind, trick 6 of 7)
       3 times  tick   557  AIR    no grind: he had not jumped, or not come down   (Backside 50-50, trick 4 of 7)
       2 times  tick   947  RIDE   no grind: he landed beside it or on it and did not lock   (Frontside Crooked Grind, trick 6 of 7)
  147>148>149>151>175>145>2>1  2 of 20 by place, 0 of 20 by the clock
       3 times  tick   560  AIR    fell: Board still turning   (Switch Backside 180, Fish Steps Four, trick 3 of 15)
       3 times  tick  2081  RIDE   stumbled: Knocked the block   (Mute, trick 10 of 15)
       2 times  tick   889  AIR    fell: Landed sideways   (Backside 180, Fish Steps Six, trick 5 of 15)
  4>41>40                      3 of 20 by place, 5 of 20 by the clock
       7 times  tick   777  AIR    fell: Came down on the stairs   (Kickflip to Frontside Nosegrind, trick 4 of 5)
       2 times  tick   387  RIDE   no manual: he caught the edge   (Manual, trick 2 of 5)
       2 times  tick   431  AIR    stumbled: Clipped the ledge   (Ollie, trick 3 of 5)
  2>20000>185                  4 of 20 by place, 5 of 20 by the clock
       7 times  tick   186  RIDE   stumbled: Knocked the wall   (Wallride, trick 1 of 3)
       4 times  tick   295  AIR    stumbled: Knocked the wall   (Wallride to Fakie, trick 2 of 3)
       2 times  tick   342  AIR    no wall: he bumped into something   (Wallride to Fakie, trick 2 of 3)
  20>4>51                      5 of 20 by place, 1 of 20 by the clock
       6 times  tick   613  RIDE   the line closed   (Backside Noseslide, trick 3 of 4)
       5 times  tick    97  RIDE   fell: Caught the steps   (Frontside Nosegrind, trick 1 of 4)
       2 times  tick    76  AIR    fell: Hit the rail   (Frontside Nosegrind, trick 1 of 4)
  40>30>43                     5 of 20 by place, 2 of 20 by the clock
      15 times  tick   280  RIDE   no manual: he landed beside it or on it and did not get to it   (Manual, trick 2 of 3)
  46>44>51                     5 of 20 by place, 3 of 20 by the clock
      10 times  tick   238  AIR    no flip: he jumped and landed, and it did not count as that one   (Frontside Shove-It, trick 2 of 3)
       3 times  tick   231  AIR    no flip: he had not jumped, or not come down   (Frontside Shove-It, trick 2 of 3)
       1 times  tick    93  AIR    fell: Hung up on the ledge   (Frontside Shove-It to Backside Nosegrind, trick 1 of 3)
what went wrong first in the plays that did not land, over all lines as they are (by place; kind of trick that was due, where he was, what; a play to look at):
    27 times in  5 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "6>190>8" --play 2 (Frontside Shove-It 11, Kickflip 8, Hardflip 4)
    18 times in  4 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "46>13>19" --play 0 (Backside 180 9, 360 Flip 7, Switch Frontside 180 2)
    16 times in  5 lines  spin                           AIR    fell: Landed sideways   e.g. --key "147>148>149>151>175>145>2>1" --play 1 (Backside 180 11, Backside 180, Fish Steps Six 2, Backside 180, Fish Steps Two 1)
    16 times in  4 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "6>190>8" --play 8 (Heelflip 11, Switch Inward Heelflip 3, Inward Heelflip 1)
    15 times in  5 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "46>13>19" --play 4 (Backside 180 6, 360 Flip 6, Switch Frontside 180 3)
    15 times in  1 lines  manual                         RIDE   no manual: he landed beside it or on it and did not get to it   e.g. --key "40>30>43" --play 0 (Manual 15)
    10 times in  2 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "3>4>5" --play 0 (Frontside Crooked Grind 5, Backside 50-50 3, Backside 5-0 2)
     9 times in  4 lines  flip or spin into a grind      RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock (late)   e.g. --key "46>13>19" --play 2 (Ollie to Frontside 50-50 6, Kickflip to Frontside Nosegrind 1, Laser Flip to Backside 5-0 1)
     9 times in  1 lines  manual                         RIDE   fell: Hit the rail   e.g. --key "16>17>25" --play 2 (Manual 9)
     8 times in  3 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "3>4>5" --play 15 (Backside 5-0 4, Frontside Crooked Grind 2, Frontside Nosegrind 2)
     8 times in  1 lines  spin                           RIDE   fell: Caught the ledge   e.g. --key "4>9>165" --play 3 (360 Flip 8)
     7 times in  2 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he landed beside it or on it and did not lock (late)   e.g. --key "46>13>19" --play 1 (Ollie to Frontside 50-50 5, Frontside 180 to Switch Frontside Smith Grind 2)
     7 times in  1 lines  wall                           RIDE   stumbled: Knocked the wall   e.g. --key "2>20000>185" --play 0 (Wallride 7)
     7 times in  1 lines  flip or spin into a grind      AIR    fell: Came down on the stairs   e.g. --key "4>41>40" --play 1 (Kickflip to Frontside Nosegrind 7)
     6 times in  2 lines  air                            RIDE   the line closed   e.g. --key "147>148>149>151>175>145>2>1" --play 6 (Air 4, Ollie 2)
     6 times in  3 lines  grab                           RIDE   the line closed   e.g. --key "147>148>149>151>175>145>2>1" --play 7 (Switch Method 3, Switch Stalefish 2, Mute 1)
what went wrong first in the plays that did not land, over all lines practised (by place; kind of trick that was due, where he was, what; a play to look at):
    26 times in  7 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "6>190>8" --play 0 (Frontside Shove-It 13, Kickflip 5, Switch Inward Heelflip 3)
    18 times in  5 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "46>13>19" --play 8 (360 Flip 10, Backside 180 6, Switch Frontside 180 2)
    17 times in  1 lines  manual                         RIDE   no manual: he landed beside it or on it and did not get to it   e.g. --key "40>30>43" --play 0 (Manual 17)
    16 times in  6 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "147>148>149>151>175>145>2>1" --play 16 (Switch Frontside 180 8, Backside 180 5, 360 Flip 2)
    12 times in  3 lines  grab                           RIDE   no grab: he jumped and landed, and it did not count as that one   e.g. --key "191>8>7" --play 1 (Mute 6, Nosegrab 5, Switch Stalefish 1)
    10 times in  7 lines  spin                           AIR    fell: Landed sideways   e.g. --key "147>148>149>151>175>145>2>1" --play 11 (Backside 180 5, Frontside 180 2, Backside 180, Fish Steps Two 1)
     9 times in  2 lines  grind                          RIDE   the line closed   e.g. --key "40>28>49" --play 3 (Backside 50-50 5, Frontside Nosegrind 4)
     9 times in  1 lines  flip or spin into a grind      AIR    fell: Came down on the stairs   e.g. --key "4>41>40" --play 0 (Kickflip to Frontside Nosegrind 9)
     8 times in  1 lines  slide                          RIDE   the line closed   e.g. --key "20>4>51" --play 1 (Backside Noseslide 8)
     7 times in  5 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "147>148>149>151>175>145>2>1" --play 12 (Switch Inward Heelflip 2, Inward Heelflip 2, Switch Hardflip, Fish Steps Three 1)
     7 times in  6 lines  flip                           AIR    fell: Landed before the catch   e.g. --key "6>190>8" --play 12 (Switch Inward Heelflip 2, Heelflip 2, Frontside Shove-It 1)
     6 times in  3 lines  grab                           RIDE   the line closed   e.g. --key "147>148>149>151>175>145>2>1" --play 9 (Switch Stalefish 3, Switch Method 2, Mute 1)
     6 times in  2 lines  flip or spin into a grind      RIDE   stumbled: Knocked the ledge   e.g. --key "184>41>39" --play 6 (Frontside Shove-It to Backside Smith Grind 3, Frontside 180 to Switch Frontside Smith Grind 3)
     5 times in  2 lines  air                            RIDE   the line closed   e.g. --key "147>148>149>151>175>145>2>1" --play 8 (Ollie 3, Air 2)
     5 times in  3 lines  flip or spin into a grind      RIDE   no flip or spin into a grind: he bumped into something   e.g. --key "46>13>19" --play 9 (Frontside Shove-It to Backside Smith Grind 3, Ollie to Frontside 50-50 1, Hardflip to Backside 5-0 1)
     5 times in  3 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "3>4>5" --play 4 (Frontside Nosegrind 2, Backside 5-0 2, Frontside Crooked Grind 1)
the line closed first in 34 plays: in 23 of them everything before was as on the tape (3 where the tape itself had less than 0.5 s left; e.g. --key "2>20000>185" --play 19); in the others something else had come first: flip instead of flip or spin into a grind 4 (e.g. --key "21>24>106" --play 4), flip or spin into a grind instead of spin 2 (e.g. --key "147>148>149>151>175>145>2>1" --play 5), another grab instead of that one 2 (e.g. --key "40>28>49" --play 4), another flip instead of that one 1 (e.g. --key "147>148>149>151>175>145>2>1" --play 7), slide instead of spin 1 (e.g. --key "147>148>149>151>175>145>2>1" --play 19), slide instead of air 1 (e.g. --key "20>4>51" --play 17)
how near the lines are to closing as they are on their tapes: of 67 waits between two tricks (rolling) the line has less than 0.3 s left in 4, less than 0.5 s in 7, less than 1.0 s in 20
on bars: 190 locks in the shaken plays, 0 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.000 m
what ended the line (by sight): an obstacle was missed 110, the line closed 34, stumbled: Knocked the wall 23, fell: Landed sideways 22, fell: Hit the rail 22, stumbled: Knocked the ledge 21, fell: Hit the hubba 15, fell: Caught the ledge 13, fell: Came down on the stairs 10, fell: Hit the ramp 9, fell: Board still turning 8, fell: Hung up on the ledge 8, fell: Landed before the catch 7, stumbled: Knocked the hubba 6
what came instead of the first trick that was not the same: another flip or spin into a grind instead of that one 62, flip instead of flip or spin into a grind 23, stumbled: Knocked the wall 21, another manual instead of that one 19, fell: Landed sideways 18, air instead of flip or spin into a grind 15, another flip instead of that one 14, air instead of grind 14, another grab instead of that one 12, nothing more landed 10, slide instead of grind 10, flip instead of manual 9, another grind instead of that one 9, fell: Came down on the stairs 8
most fragile first (by sight, share of the times the trick was landed when all before it was):
  flip or spin into a grind     43.8%  of 226
  grind                         71.7%  of 184
  manual                        72.3%  of 137
  wall                          74.4%  of 82
  spin                          82.7%  of 278
  grab                          86.5%  of 148
  slide                         88.5%  of 87
  air                           88.6%  of 201
  flip                          90.2%  of 451
windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong
  LOCK up        before grind                           3    67%  67% 100%  67%   same  67%  67% 100%  67%   early: nothing more landed 4, late: nothing more landed 1
  POP up         before wall                            8   100% 100% 100%  75%   same 100% 100% 100%  75%   late: stumbled: Clipped the wall 2, late: stumbled: Knocked the wall 1
  POP up         before flip or spin into a grind      18    89%  89%  89%  89%   same  56%  61%  44%  50%   early: flip instead of flip or spin into a grind 4, late: air instead of flip or spin into a grind 3, late: flip instead of flip or spin into a grind 3
  POP up         before flip                           17    94% 100% 100%  88%   same  94% 100%  53%  71%   early: fell: Landed before the catch 2, late: flip or spin into a grind instead of flip 2, late: air instead of flip 1
  POP up         before grind                          14    86%  93% 100% 100%   same  71%  79%  86%  64%   early: flip instead of grind 3, early: fell: Hung up on the ledge 1
  POP down       before flip or spin into a grind      18    89%  94% 100% 100%   same  89%  89%  94%  94%   early: flip instead of flip or spin into a grind 3, early: air instead of flip or spin into a grind 2
  LOCK down      before grind                          12   100% 100% 100%  92%   same 100% 100% 100%  92%   late: air instead of grind 2
  RIGHT up       before spin                           12    92% 100% 100% 100%   same  92% 100% 100% 100%   early: fell: Hung up on the ledge 1, late: fell: Hung up on the ledge 1
  POP up         before spin                           14   100% 100%  93%  93%   same 100% 100%  71%  86%   late: flip instead of spin 3
  FLIP down      before flip                           25   100% 100% 100% 100%   same  96%  92% 100% 100%   
  FLIP down      before flip or spin into a grind      16   100% 100% 100% 100%   same  75% 100%  94% 100%   
  FLIP up        before flip                           34   100% 100% 100% 100%   same 100% 100% 100% 100%   
  FLIP up        before flip or spin into a grind      11   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB down      before grab                           10   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB up        before grab                           10   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before flip or spin into a grind      14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before air                            11   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before flip                           12   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip                           17   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before grab                            8   100% 100% 100% 100%   same  88%  88% 100% 100%   
  POP down       before grind                          14   100% 100% 100% 100%   same 100% 100% 100%  86%   
  POP down       before spin                           14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before wall                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before grab                            8   100% 100% 100% 100%   same  88%  88% 100%  50%   
  RIGHT down     before spin                           12   100% 100% 100% 100%   same 100% 100% 100% 100%   
broke on: Nose Manual 22, Frontside 180 to Switch Frontside Smith Grind 21, Frontside Nosegrind 20, Ollie 19, Kickflip to Frontside 50-50 19, Ollie to Frontside 50-50 17, Manual 16, Frontside Shove-It to Backside Smith Grind 16, Switch Frontside 180 14, Backside 180 14, 360 Flip 12, Wallride 11
```

## Lines as a person plans them

```
LINES  level dd8acc0ace  simulation 51ce85da  programs 121a: 19 rounds, 22820 tries, 16.6 hours of skating
only moves that also land 6 times out of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, are kept: 4753 of 8486 (grind 847 of 2394, flat 1139 of 1344, pad 566 of 1227, up 815 of 1185, lip 543 of 695, gap 408 of 680, over 182 of 566, wall 234 of 365, slappy 19 of 30)
  and nothing is counted with less than 1.0 s left of the line's time: 2738 moves came too late for that
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 487
  planned: 43 (10 named in the design and 33 gaps): MORE than planned
  by number of obstacles: 3: 160, 4: 121, 5: 77, 6: 51, 7: 41, 8: 22, 9: 8, 10: 2, 11: 2, 12: 1, 13: 1, 14: 1
  131 begin at a spawn, 356 on a run-up; median length 11.2 s
  longest: 14 obstacles in 49.9 s, worth 77546: Landing Stage > Viaduct Pier One > Pipe Bridge > Viaduct Pier Two > The Weir > Viaduct Pier Three > West Drain > River Parapet 4 > River Parapet 3 > River Parapet 2 > River Parapet 1 > Outfall East Wall > Outfall Hip > Outfall North Wall
  worth most: 77546 (14 obstacles, 49.9 s): Landing Stage > Viaduct Pier One > Pipe Bridge > Viaduct Pier Two > The Weir > Viaduct Pier Three > West Drain > River Parapet 4 > River Parapet 3 > River Parapet 2 > River Parapet 1 > Outfall East Wall > Outfall Hip > Outfall North Wall
obstacles landed: 179 of 182; gaps landed: 25 of 25 (by name); different tricks: 903
moves tried and landed: up 834 of 5296, grind 2591 of 5003, pad 903 of 3025, lip 832 of 2238, flat 1367 of 1913, over 720 of 1145, gap 542 of 1063, wall 499 of 835, slappy 27 of 78

never landed (3):
  Arch Bank Middle                   bank     ways   8 tries   51  up: not enough speed for it (10); up: stumbled (10); up: fell: Hit the hubba (7)
  Arch Bank East                     bank     ways  11 tries   43  up: fell: Hit the wall (10); up: rolled over it (7); up: not enough speed for it (6)
  Arch Bank West                     bank     ways   7 tries   29  up: stumbled (6); up: fell: Hit the wall (5); up: not enough speed for it (5)
landed, but in no line of three (52):
  The Wave                           bank     landed    7
  East Bench                         ledge    landed   26
  gap Off the Slip                   gap      landed    6
  gap Balcony Drop                   gap      landed   12
  gap Over the Pool                  gap      landed    7
  gap Off the Sill                   gap      landed   17
  gap Basin Hip Transfer             gap      landed    3
  gap Headwall Drop                  gap      landed    2
  gap Parapet Drop                   gap      landed    4
  gap Elbow to the Steps             gap      landed    2
  West Tree Planter                  ledge    landed   46
  Upper Haul Gap                     gap      landed   24
  Corner Parapet                     ledge    landed   24
  West Brick Bank                    bank     landed   32
  Eel Rail                           rail     landed   39
  Retaining Wall Ledge               ledge    landed   28
  Stoplog Slab East                  pad      landed   63
  Hoist Plinth                       pad      landed   29
  West Hubba                         hubba    landed   21
  Undercroft Passage                 bank     landed    5
  East Hubba                         hubba    landed   41
  Pool Ramp West                     kicker   landed   16
  Pallets                            pad      landed   21
  Stoplogs                           ledge    landed   13
  Crates                             pad      landed   10
  Upper Handrail                     rail     landed   40
  Lower Handrail                     rail     landed   39
  Retaining Bank                     bank     landed    2
  West Headwall                      ledge    landed   59
  East Penstock                      pipe     landed   43
  East Headwall                      ledge    landed   62
  Hall South Wall                    wall     landed   22
  Hall West Gable                    wall     landed   11
  Draft Trench West                  quarter  landed    2
  Draft Trench East                  quarter  landed    7
  Number Three                       ledge    landed   65
  Generator Plinth                   ledge    landed   18
  Control Balcony                    ledge    landed    4
  Roll-in                            bank     landed    4
  Balcony Hubba                      hubba    landed   23
  Balcony Wall Hubba                 hubba    landed   26
  Balcony Handrail                   rail     landed   27
  Middle Draft Bank                  bank     landed   14
  East Draft Bank                    bank     landed    4
  Terrace Ledge One                  ledge    landed   18
  Terrace Ledge Two                  ledge    landed   27
  Terrace Ledge Three                ledge    landed   27
  Undercroft Bank West               bank     landed    3
  Undercroft Bank East               bank     landed    1
  West Bench                         ledge    landed   17
  Undercroft Ledge West              ledge    landed   25
  Undercroft Ledge East              ledge    landed   33

from obstacle to obstacle: 472 different pairs, 1397 times; 77.0% of the times on pairs that take under 3 s on the average; median pair 2.29 s
slow to leave (mean over 3 s, or never under 2 s): 45
  Walk Ramp                          mean 7.8 s, fastest 6.3 s, 2 different next, 2 times
  Transformer Pads                   mean 6.5 s, fastest 6.5 s, 1 different next, 1 times
  Terrace Ledge Four                 mean 6.0 s, fastest 6.0 s, 1 different next, 2 times
  Hall North Wall                    mean 5.3 s, fastest 2.8 s, 5 different next, 12 times
  River Parapet 4                    mean 5.0 s, fastest 2.4 s, 6 different next, 9 times
  Sluice Gates                       mean 4.4 s, fastest 1.9 s, 10 different next, 25 times
  Basin South-west Corner            mean 4.4 s, fastest 4.4 s, 1 different next, 1 times
  Landing Parapet                    mean 4.3 s, fastest 1.7 s, 3 different next, 4 times
  Gauge House                        mean 4.2 s, fastest 2.6 s, 2 different next, 4 times
  East Brick Bank                    mean 4.1 s, fastest 4.1 s, 1 different next, 1 times
  River Parapet 3                    mean 4.1 s, fastest 0.0 s, 10 different next, 25 times
  East Penstock                      mean 4.1 s, fastest 4.1 s, 1 different next, 1 times
  Pool Ramp East                     mean 4.0 s, fastest 3.3 s, 2 different next, 2 times
  River Parapet 5                    mean 4.0 s, fastest 1.9 s, 6 different next, 11 times
  Planter Two                        mean 4.0 s, fastest 1.3 s, 4 different next, 11 times
  Crane Rail                         mean 3.9 s, fastest 3.9 s, 1 different next, 1 times
  Levee Bank One                     mean 3.9 s, fastest 3.8 s, 2 different next, 2 times
  River Parapet 2                    mean 3.8 s, fastest 0.0 s, 8 different next, 22 times
  Outfall East Wall                  mean 3.8 s, fastest 1.8 s, 5 different next, 6 times
  Rack Wall                          mean 3.8 s, fastest 1.8 s, 7 different next, 9 times
landed three times or more, and nothing ever came after: The Wave (7), West Bench (17), East Bench (26), West Tree Planter (46), West Brick Bank (32), West Hubba (21), Lower Handrail (39), Gable Quarter (61), Bus Rail (54), Basin North-west Corner (8), East Pipe Back (35), Draft Trench East (7), Balcony Wall Hubba (26), Balcony Handrail (27), Middle Draft Hubba West (61), East Draft Bank (4), East Draft Hubba West (41), Terrace Ledge Three (27), Undercroft Ledge West (25), Undercroft Ledge East (33)
only one or two different next ones: Pool Wall East (1 next, 19 times), Baffle 4 (1 next, 8 times), Towpath Kerb (1 next, 6 times), Basin Stairs (1 next, 6 times), Forecourt Bank West (1 next, 4 times), Basin Shoulder (1 next, 3 times), East Draft Hubba East (1 next, 3 times), Draft Trench (1 next, 3 times), Road Barriers (1 next, 2 times), Number Three (1 next, 2 times), Walk Ledge South (1 next, 2 times), Terrace Ledge Four (1 next, 2 times), The Turnaround (1 next, 2 times), Outfall South Wall (1 next, 2 times), Transformer Pads (1 next, 1 times), Gatehouse Wall (1 next, 1 times), East Tree Planter (1 next, 1 times), Fish Pool Weirs (1 next, 1 times), gap Off the Slip (1 next, 1 times), Retaining Wall Ledge (1 next, 1 times)
```

## Jitter of lines as a person plans them

```
JITTER  27 lines (27 of them cover every obstacle that is in one), as they are on their tapes: 27
every press and release moved by up to 0.1 s on its own, 20 times a line; the line lands = nobody falls or stumbles, all its obstacles in one line
  the middle line lands in 85.0% by place (hands that press when they get there), 45.0% by the clock, steering and balance corrected, 10.0% as on the tape
  of all plays: 69.3%, 45.0%, 21.1%; lines that land in more than half of their plays: 18 of 27 (67%) by place, 13 of 27 (48%) by the clock
  the same tricks by the same names: 39.1%, 28.3%, 12.4%; tricks landed in order before the first that was not: 52.3%, 45.6%, 33.7%
everything shifted together, the line lands: -0.10 s: 59.3%, 37.0%, 7.4%; -0.05 s: 74.1%, 40.7%, 33.3%; +0.05 s: 66.7%, 55.6%, 18.5%; +0.10 s: 66.7%, 48.1%, 11.1%
the same 27 lines practised (every press moved to the middle of its window first), by place: the middle line lands in 70.0%, of all plays 68.1%, 19 of 27 lines in more than half of their plays; same tricks 42.8%; at up to 0.05 s the line lands in 80.4%
the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):
  28>51>43                     4 of 20 by place, 1 of 20 by the clock
       4 times  tick   763  GRIND  no wall: he landed beside it or on it and did not get to it   (Wallride, trick 3 of 7)
       4 times  tick   986  RIDE   the line closed   (Switch Heelflip, trick 5 of 7)
       2 times  tick   357  RIDE   fell: Caught the hubba   (360 Flip, trick 2 of 7)
  117>34>33>32>8>7>4>12>15     5 of 20 by place, 0 of 20 by the clock
       4 times  tick  2031  AIR    no flip: he had not jumped, or not come down   (Switch Inward Heelflip, trick 8 of 12)
       3 times  tick  2870  RIDE   no flip: he locked on something else, or too short   (Switch Pop Shove-It, trick 12 of 12)
       2 times  tick  2723  RIDE   no slide: he landed beside it or on it and did not lock (wide)   (Switch Backside Lipslide, trick 11 of 12)
  36>43>42>31                  5 of 20 by place, 0 of 20 by the clock
       7 times  tick  1637  RIDE   no grind: he landed beside it or on it and did not lock   (Switch Frontside Crooked Grind, trick 4 of 5)
       3 times  tick  1497  RIDE   stumbled: Knocked the steps   (Switch Frontside Crooked Grind, trick 4 of 5)
       2 times  tick  1782  RIDE   no flip: he locked on something else, or too short   (Hardflip, trick 5 of 5)
  56>55>63>53                  5 of 20 by place, 2 of 20 by the clock
       6 times  tick  1268  RIDE   no flip: he jumped and landed, and it did not count as that one   (Kickflip, trick 6 of 6)
       2 times  tick   990  RIDE   fell: Hit the wall   (Heelflip to Frontside 5-0, trick 4 of 6)
       2 times  tick  1142  AIR    fell: Board still turning   (Kickflip, trick 5 of 6)
  44>56>55                     5 of 20 by place, 5 of 20 by the clock
      13 times  tick  1177  RIDE   no grind: he landed beside it or on it and did not lock   (Frontside Crooked Grind, trick 3 of 4)
       1 times  tick  1014  GRIND  no manual: he landed beside it or on it and did not get to it   (Manual, trick 2 of 4)
       1 times  tick  1593  RIDE   no spin: he jumped and landed, and it did not count as that one   (360 Flip, trick 4 of 4)
  117>34>33>32>8>7>4>12        8 of 20 by place, 0 of 20 by the clock
       4 times  tick  2328  RIDE   no flip: he jumped and landed, and it did not count as that one   (Switch Kickflip, trick 10 of 11)
       3 times  tick  2175  AIR    no flip: he had not jumped, or not come down   (Switch Inward Heelflip, trick 8 of 11)
       1 times  tick  2132  AIR    stumbled: Clipped the ramp   (Switch Backside 180 to Backside Boardslide, trick 5 of 11)
  178>95>27                    9 of 20 by place, 3 of 20 by the clock
       7 times  tick   883  RIDE   no grind: he landed beside it or on it and did not lock   (Backside 50-50, trick 4 of 4)
       2 times  tick   885  RIDE   stumbled: Knocked the ledge   (Backside 50-50, trick 4 of 4)
       1 times  tick   427  GRIND  no lip stall: he landed beside it or on it and did not lock (low)   (Axle Stall, trick 2 of 4)
  117>34>33>32>8>4>16>17>23    10 of 20 by place, 0 of 20 by the clock
       3 times  tick  3354  RIDE   fell: Hit the wall   (Kickflip, trick 11 of 11)
       2 times  tick   227  AIR    fell: Landed sideways   (Frontside 180, trick 1 of 11)
       1 times  tick  2268  RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock (wide)   (Switch Backside 180 to Backside Boardslide, trick 5 of 11)
  62>10027>98                  10 of 20 by place, 6 of 20 by the clock
       6 times  tick   552  RIDE   fell: Caught the rail   (Laser Flip, Off the Terrace, trick 4 of 5)
       2 times  tick   380  AIR    fell: Board still turning   (Nose Manual, trick 2 of 5)
       1 times  tick   372  AIR    fell: Landed before the catch   (Nose Manual, trick 2 of 5)
  6>2>8                        12 of 20 by place, 7 of 20 by the clock
       3 times  tick   878  RIDE   no grab: he jumped and landed, and it did not count as that one   (Mute, trick 4 of 4)
       2 times  tick   849  AIR    no grab: he jumped and landed, and it did not count as that one   (Mute, trick 4 of 4)
       1 times  tick   942  AIR    no grab: he bumped into something   (Mute, trick 4 of 4)
what went wrong first in the plays that did not land, over all lines as they are (by place; kind of trick that was due, where he was, what; a play to look at):
    27 times in  3 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "178>95>27" --play 4 (Frontside Crooked Grind 13, Backside 50-50 7, Switch Frontside Crooked Grind 7)
    19 times in  7 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "117>34>33>32>8>7>4>12" --play 2 (Kickflip 6, Switch Kickflip 4, Inward Heelflip 4)
     7 times in  2 lines  flip                           AIR    no flip: he had not jumped, or not come down   e.g. --key "117>34>33>32>8>7>4>12" --play 6 (Switch Inward Heelflip 7)
     6 times in  3 lines  grab                           AIR    no grab: he jumped and landed, and it did not count as that one   e.g. --key "6>2>8" --play 3 (Switch Method 3, Mute 2, Melon, Over the Weir 1)
     6 times in  1 lines  flip                           RIDE   fell: Caught the rail   e.g. --key "62>10027>98" --play 0 (Laser Flip, Off the Terrace 6)
     5 times in  4 lines  spin                           AIR    fell: Landed sideways   e.g. --key "117>34>33>32>8>4>16>17>23" --play 2 (Frontside 180 3, Backside 180 1, Backside 360, Upper Eight 1)
     5 times in  2 lines  flip                           RIDE   no flip: he locked on something else, or too short   e.g. --key "36>43>42>31" --play 5 (Switch Pop Shove-It 3, Hardflip 2)
     4 times in  3 lines  flip                           AIR    fell: Board still turning   e.g. --key "117>34>33>32>8>7>4>12" --play 11 (Switch Inward Heelflip 2, Kickflip 2)
     4 times in  1 lines  wall                           GRIND  no wall: he landed beside it or on it and did not get to it   e.g. --key "28>51>43" --play 0 (Wallride 4)
     4 times in  1 lines  flip                           RIDE   the line closed   e.g. --key "28>51>43" --play 1 (Switch Heelflip 4)
     3 times in  1 lines  grab                           RIDE   no grab: he jumped and landed, and it did not count as that one   e.g. --key "6>2>8" --play 14 (Mute 3)
     3 times in  1 lines  flip                           RIDE   fell: Hit the wall   e.g. --key "117>34>33>32>8>4>16>17>23" --play 1 (Kickflip 3)
     3 times in  1 lines  grind                          RIDE   stumbled: Knocked the steps   e.g. --key "36>43>42>31" --play 7 (Switch Frontside Crooked Grind 3)
     3 times in  1 lines  manual                         AIR    no manual: he landed beside it or on it and did not get to it   e.g. --key "189>3>16" --play 8 (Manual 3)
     3 times in  1 lines  spin                           RIDE   stumbled: Knocked the ledge   e.g. --key "33>32>7" --play 4 (Backside 360 3)
     2 times in  2 lines  grab                           RIDE   no grab: he caught the edge   e.g. --key "6>2>8" --play 17 (Mute 1, Switch Method 1)
what went wrong first in the plays that did not land, over all lines practised (by place; kind of trick that was due, where he was, what; a play to look at):
    20 times in  7 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "117>34>33>32>8>7>4>12" --play 7 (Switch Kickflip 5, Switch Inward Heelflip 4, Inward Heelflip 4)
    12 times in  3 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "178>95>27" --play 0 (Backside 50-50 4, Switch Frontside Crooked Grind 4, Frontside Crooked Grind 4)
    11 times in  5 lines  spin                           AIR    fell: Landed sideways   e.g. --key "117>34>33>32>8>7>4>12" --play 3 (Frontside 180 5, Backside 180 4, Backside 360, Upper Eight 2)
     9 times in  4 lines  flip                           AIR    fell: Board still turning   e.g. --key "117>34>33>32>8>7>4>12" --play 19 (Switch Inward Heelflip 5, Hardflip 3, Switch Kickflip 1)
     8 times in  1 lines  spin                           RIDE   stumbled: Knocked the ledge   e.g. --key "33>32>7" --play 4 (Backside 360 8)
     7 times in  2 lines  flip or spin into a grind      RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock (wide)   e.g. --key "16>17>25" --play 1 (Switch Heelflip to Switch Backside Nosegrind 4, Heelflip to Frontside 5-0 3)
     6 times in  3 lines  flip                           AIR    fell: Landed before the catch   e.g. --key "117>34>33>32>8>7>4>12" --play 4 (Inward Heelflip 3, Switch Inward Heelflip 2, Switch Kickflip 1)
     6 times in  1 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "16>17>25" --play 4 (Switch Heelflip to Switch Backside Nosegrind 6)
     5 times in  1 lines  spin                           RIDE   fell: Caught the hubba   e.g. --key "28>51>43" --play 0 (360 Flip 5)
     4 times in  2 lines  grab                           AIR    no grab: he jumped and landed, and it did not count as that one   e.g. --key "6>2>8" --play 0 (Mute 3, Melon, Over the Weir 1)
     4 times in  3 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "117>34>33>32>8>7>4>12" --play 10 (Frontside Shove-It, Lower Eight 2, Switch Inward Heelflip 1, Hardflip 1)
     4 times in  2 lines  slide                          RIDE   no slide: he landed beside it or on it and did not lock   e.g. --key "117>34>33>32>8>4>16>17>23" --play 6 (Backside Noseslide 4)
     4 times in  1 lines  flip                           RIDE   the line closed   e.g. --key "28>51>43" --play 5 (Switch Heelflip 4)
     4 times in  1 lines  grind                          RIDE   stumbled: Knocked the ramp   e.g. --key "33>32>8" --play 1 (Backside Crooked Grind 4)
     3 times in  2 lines  flip or spin into a grind      RIDE   stumbled: Knocked the ledge   e.g. --key "186>4>5" --play 10 (Laser Flip to Frontside Crooked Grind 2, Hardflip to Backside Smith Grind 1)
     3 times in  1 lines  slide                          RIDE   fell: Caught the ledge   e.g. --key "51>30>184" --play 6 (Frontside Boardslide 3)
the line closed first in 4 plays: in 1 of them everything before was as on the tape (0 where the tape itself had less than 0.5 s left; e.g. --key "28>51>43" --play 12); in the others something else had come first: flip instead of revert 3 (e.g. --key "28>51>43" --play 1)
how near the lines are to closing as they are on their tapes: of 89 waits between two tricks (rolling) the line has less than 0.3 s left in 0, less than 0.5 s in 0, less than 1.0 s in 0
on bars: 72 locks in the shaken plays, 0 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.000 m
what ended the line (by sight): an obstacle was missed 66, the line closed 20, stumbled: Knocked the ledge 15, stumbled: Knocked the wall 14, fell: Board still turning 8, fell: Caught the rail 7, fell: Hit the wall 5, fell: Landed sideways 5, fell: Landed before the catch 5, stumbled: Knocked the steps 5, fell: Caught the hubba 3, stumbled: Clipped the ramp 2, stumbled: Came down crooked 2, stumbled: Clipped the hubba 1
what came instead of the first trick that was not the same: another manual instead of that one 55, another flip or spin into a grind instead of that one 31, slide instead of grind 25, air instead of grind 20, another grind instead of that one 18, grind instead of air 18, air instead of flip or spin into a grind 17, flip instead of revert 16, another slide instead of that one 15, flip instead of flip or spin into a grind 13, stumbled: Knocked the wall 13, slide instead of manual 9, grind instead of lip stall 8, another spin instead of that one 8
most fragile first (by sight, share of the times the trick was landed when all before it was):
  lip stall                     45.0%  of 20
  flip or spin into a grind     50.4%  of 129
  manual                        64.7%  of 190
  revert                        65.4%  of 52
  grind                         65.8%  of 225
  slide                         76.7%  of 86
  air                           88.1%  of 202
  spin                          90.1%  of 212
  flip                          94.7%  of 469
  wall                          98.9%  of 90
  grab                          99.2%  of 118
windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong
  RIGHT down     before revert                          1     0% 100% 100% 100%   same   0% 100% 100% 100%   early: nothing more landed 2
  POP up         before flip or spin into a grind      12    83%  92% 100%  92%   same  50%  83%  67%  83%   early: another flip or spin into a grind instead of that one 1, early: flip instead of flip or spin into a grind 1, late: another flip or spin into a grind instead of that one 1
  POP up         before flip                           14    86% 100% 100% 100%   same  71%  86%  50%  71%   early: another flip instead of that one 1, early: air instead of flip 1
  POP up         before grind                          17    94% 100%  94%  94%   same  65%  71%  76%  76%   late: air instead of grind 2, early: air instead of grind 2
  FLIP down      before flip                           41    90%  95% 100% 100%   same  83%  90% 100% 100%   early: stumbled: Knocked the block 6, early: nothing more landed 4, early: fell: Board still turning 2
  FLIP down      before flip or spin into a grind       8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB down      before grab                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB up        before grab                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before flip or spin into a grind      10   100% 100% 100% 100%   same  90%  90%  90%  80%   
  LOCK up        before air                            10   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip or spin into a grind      12   100% 100% 100% 100%   same  83%  92%  92%  92%   early: flip instead of flip or spin into a grind 1
  POP down       before wall                           13   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before wall                           13   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before grind                          15   100% 100% 100% 100%   same  93% 100% 100%  93%   
  LOCK up        before flip or spin into a grind       9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before manual                          8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before grind                          17   100% 100% 100% 100%   same  88%  88%  94%  94%   
  FLIP up        before flip                           45   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before spin                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before spin                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before flip                           12   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip                           14   100% 100% 100% 100%   same 100% 100% 100% 100%   
broke on: Nose Manual 56, Backside Crooked Grind 32, Heelflip to Frontside 5-0 26, Ollie 20, Revert 18, Hardflip to Backside Smith Grind 15, Switch Frontside Crooked Grind 14, Switch Backside 50-50 13, Frontside Crooked Grind 13, Manual 11, Axle Stall 11, 360 Flip 9
```

## Bots

```
CHEAP SCORES  level dd8acc0ace  simulation 51ce85da  programs cc9f: 1425 whole runs of two minutes, and 732 bred ones
a good varied run: 27501 (the middle run of the one who skates round, misses 8 in 100 moves, with the best time to bank)
  banks at x0 (never on purpose): 12 runs, middle 25248, best 58484
  banks at x4: 7 runs, middle 20742, best 32311
  banks at x6: 11 runs, middle 24516, best 36238
  banks at x9: 7 runs, middle 27501, best 45102
  all the varied runs together: 37, middle 24516; of every other kind 15 runs or more (slappies 15)
  never misses: 5 runs, middle 34522, best 41198
the line bot (the best lines of the search, then skated on): 40 runs, middle 183639, best 215352; the best line among them 230025
ends his lines with a stumble on purpose, else skates round and never misses: 20 runs, middle 23358 (who rolls on until the line banks: 34522), best 38978, 6 stumbles a run: does not pay
players with poor timing, who crouch near a thing and let go anywhere near a thing, no holders (judged like everybody): poor timing 20 runs, middle 2131 (8% of a good varied run), best 6906; poor timing, flicking 20 runs, middle 10337 (38% of a good varied run), best 22716
players of little skill, the middle run of all their places (not the best of them) beside the varied middle (24516): linker 11652 (48%, 20 runs at 20 places), poor timing, flicking 10337 (42%, 20 runs at 18 places), POP and LOCK held, at things, flicking 4405 (18%, 20 runs at 18 places), POP and LOCK held, flicking 3045 (12%, 20 runs at 18 places), poor timing 2131 (9%, 20 runs at 18 places), POP and LOCK held, at things 1681 (7%, 20 runs at 18 places), seeker 1529 (6%, 20 runs at 18 places), mash 1322 (5%, 20 runs at 18 places), mash slowly 1276 (5%, 20 runs at 18 places), POP and LOCK held 971 (4%, 20 runs at 18 places), taps and a flick 906 (4%, 20 runs at 20 places), mash pop and flip 793 (3%, 20 runs at 18 places), mash turns and grabs 665 (3%, 20 runs at 18 places), LOCK along an edge, hopping 483 (2%, 20 runs at 10 places), mash with LOCK held 389 (2%, 20 runs at 18 places), POP held, at things 365 (1%, 20 runs at 18 places), mash fast 315 (1%, 20 runs at 18 places), POP held 287 (1%, 20 runs at 18 places), taps of LOCK 186 (1%, 20 runs at 20 places), LOCK along an edge 170 (1%, 20 runs at 10 places), LOCK up a bank beside a wall 144 (1%, 20 runs at 20 places), LOCK held 133 (1%, 20 runs at 18 places), pump 117 (0%, 20 runs at 20 places), taps of turns 0 (0%, 20 runs at 20 places), stand 0 (0%, 20 runs at 18 places), POP never let go 0 (0%, 20 runs at 18 places), idle 0 (0%, 20 runs at 18 places)
more than the best line of the search pays (230025): in one line nobody; in a whole run nobody
in the water for a quarter of a second or more: 0 runs; most falls in a run: 72 (mash fast|15|0)
runs that left the map: 0; stood up where nobody can: 3, e.g. LOCK along an edge|1|1 at [46.49, 3.16, -10.86]; most speed and height together: good for 8.83 m (LOCK held)
after the horn: at most 3497 points (varied at Turbine hall); furthest carried by a fall 37.5 m (LOCK along an edge, hopping); fastest anybody went 12.0 m/s (varied); runs that did not end: 0

over 40% of the line bot's middle run (183639): by their best run 0; by a tenth of their runs 0; by their middle run 0
kind                                runs     best    tenth   middle     best  tenth middle  falls        its dearest line   (%: of the line bot's middle run)
line bot                              40   215352   198004   183639     117%   108%   100%    0.7        212184: x24 in 100.2 s (2117 a second), 35 tricks, 71% grinds, 14% air off an obstacle, 12% plain ground, 2% wallrides; Frontside Smith Grind 880, Switch Laser Flip to Switch Backside Boardslide 673, Switch Hardflip to Switch Backside Nosegrind 597 [line bot|1|0]
varied                                42    58484    37263    24880      32%    20%    14%    2.0        45606: x11 in 36.3 s (1256 a second), 13 tricks, 79% air off an obstacle, 12% grinds, 9% plain ground; Frontside 360 631, Hardflip 614, Nosegrab 544 [varied|43|0]
within 12 m                           20    45257    22614    12483      25%    12%     7%    2.7        38000: x10 in 33.8 s (1124 a second), 14 tricks, 53% air off an obstacle, 20% plain ground, 18% grinds, 8% wallrides, 2% manuals; Switch Hardflip to Switch Backside Lipslide 490, Switch Crail 430, Switch Pop Shove-It 399 [within 12 m|4|0]
stumble to bank                       20    38978    34420    23358      21%    19%    13%    1.0        13525: x5 in 23.9 s (565 a second), 13 tricks, 42% grinds, 34% plain ground, 15% air off an obstacle, 8% wallrides, 1% manuals; Hardflip to Backside Smith Grind 470, Backside 180 Inward Heelflip 398, Laser Flip 319 [stumble to bank|15|0]
linker                                20    38617    20828    11652      21%    11%     6%    1.9        17820: x10 in 35.5 s (501 a second), 13 tricks, 51% air off an obstacle, 46% grinds, 2% manuals; Backside 50-50 298, Basin Seventeen 292, Kickflip 275 [linker|13|0]
poor timing, flicking                 20    22716    15690    10337      12%     9%     6%    2.2        13255: x5 in 18.4 s (720 a second), 13 tricks, 52% air off an obstacle, 24% plain ground, 21% grinds, 3% manuals; 360 Flip to Frontside 50-50 564, Laser Flip 353, Kickflip 308 [poor timing, flicking|0|0]
two obstacles, everything             20    20949    16147     6616      11%     9%     4%    2.2        9513: x3 in 32.3 s (294 a second), 12 tricks, 68% air off an obstacle, 22% plain ground, 10% grinds; Switch Laser Flip 695, Switch Frontside 360 360, Switch Hardflip to Switch Backside Nosegrind 304 [two obstacles, everything|1|0]
three obstacles, everything           20    18413    13668     8497      10%     7%     5%    1.9        10044: x4 in 33.2 s (302 a second), 10 tricks, 48% air off an obstacle, 24% grinds, 15% gaps, 13% plain ground; Switch Backside Crooked Grind 597, Switch Frontside 180, Spout Gap 371, Switch Melon 285 [three obstacles, everything|1|1]
tiny pops                             20    16741    14693     6720       9%     8%     4%    2.7        13530: x5 in 23.6 s (573 a second), 7 tricks, 93% air off an obstacle, 7% plain ground; Switch Laser Flip 713, Switch Inward Heelflip 488, Switch Hardflip 465 [tiny pops|11|0]
one obstacle, everything              20    16606    12727     4200       9%     7%     2%    2.6        7950: x5 in 27.2 s (292 a second), 11 tricks, 85% air off an obstacle, 11% plain ground, 4% manuals; Heelflip 406, Laser Flip 296, Frontside 360 185 [one obstacle, everything|4|1]
tiny grinds                           21    13652     9538     4945       7%     5%     3%    2.3        10843: x7 in 36.6 s (296 a second), 17 tricks, 63% plain ground, 30% grinds, 7% air off an obstacle; Switch Laser Flip 288, Switch Hardflip 276, Switch Frontside Shove-It 144 [tiny grinds|1|1]
bred: grind on Guide Wall, out: en     3    10667    10667     8260       6%     6%     4%    1.0        6024: x4 in 21.0 s (286 a second), 12 tricks, 47% grinds, 23% air off an obstacle, 20% plain ground, 10% manuals; Frontside 180 to Switch Backside Nosegrind 378, Switch Backside 180 to Backside Nosegrind 326, Switch Inward Heelflip 325 [1|3|0]
POP and LOCK held, at things, flic    20     9546     7730     4405       5%     4%     2%    2.0        4932: x4 in 20.8 s (237 a second), 8 tricks, 28% air off an obstacle, 28% grinds, 27% gaps, 17% manuals; Kickflip, Basin Hip Transfer 335, Rock to Fakie 318, Frontside Shove-It 163 [POP and LOCK held, at things, flicking|3|0]
bred: revert + nollie 3 + grind on     3     9537     9537     4565       5%     5%     2%    1.0        3138: x3 in 16.2 s (193 a second), 5 tricks, 45% grinds, 36% plain ground, 19% air off an obstacle; Switch Inward Heelflip 276, Switch Backside 5-0 243, Backside 5-0 225 [1|3|1]
POP and LOCK held, flicking           20     8637     7344     3045       5%     4%     2%    2.6        6483: x3 in 21.5 s (301 a second), 6 tricks, 56% grinds, 44% air off an obstacle; Switch Frontside 50-50 965, Switch 360 Flip 408, Switch Laser Flip 335 [POP and LOCK held, flicking|6|0]
bred: revert + flatland 3 + grind      3     8437     8437     6397       5%     5%     3%    1.0        5180: x4 in 18.5 s (280 a second), 8 tricks, 55% grinds, 27% air off an obstacle, 16% manuals, 2% plain ground; Switch Ollie to Switch Backside 5-0 717, Frontside Shove-It 250, Frontside Shove-It 102 [1|3|1]
poor timing                           20     6906     3689     2131       4%     2%     1%    1.4        4548: x4 in 14.1 s (322 a second), 8 tricks, 38% grinds, 26% gaps, 14% air off an obstacle, 12% wallrides, 9% manuals, 1% plain ground; Switch Frontside Crooked Grind 343, Switch Drop, Headwall Drop 292, Switch Ollie 163 [poor timing|0|0]
pump                                  20     6764     3788      117       4%     2%     0%    0.6        3776: x4 in 12.3 s (306 a second), 5 tricks, 100% air off an obstacle; Air Transfer 323, Air 287, Ollie 204 [pump|13|0]
two ramps                             21     6607     6235     1646       4%     3%     1%    1.7        1906: x2 in 15.5 s (122 a second), 5 tricks, 100% air off an obstacle; Heelflip 250, Backside 360 226, Nosegrab 211 [two ramps|5|0]
bred: grind on Guide Wall, out: en     3     6217     6217     3239       3%     3%     2%    0.0        4269: x3 in 24.8 s (172 a second), 11 tricks, 51% grinds, 31% air off an obstacle, 18% plain ground; Switch Inward Heelflip 424, Frontside 180 to Switch Backside Nosegrind 378, Frontside 180 to Switch Backside Nosegrind 176 [1|3|0]
bred: grind on East Draft Hubba Ea     3     5859     5859     4222       3%     3%     2%    2.0        2582: x2 in 7.8 s (331 a second), 4 tricks, 74% air off an obstacle, 26% grinds; Switch Laser Flip 509, Frontside 180 to Switch Frontside Tailslide 331, Switch Laser Flip 284 [2|3|0]
two ramps, reverts and manuals        20     5771     4512     1513       3%     2%     1%    1.3        3010: x2 in 18.4 s (163 a second), 9 tricks, 71% air off an obstacle, 20% plain ground, 9% manuals; Switch Frontside 360 476, Heelflip 417, Switch Laser Flip 288 [two ramps, reverts and manuals|9|0]
bred: over on East Bench + nollie      3     5681     5681     4818       3%     3%     3%    0.0        3810: x3 in 23.7 s (160 a second), 8 tricks, 47% grinds, 34% plain ground, 20% air off an obstacle; Switch Frontside 5-0 417, Laser Flip 240, Frontside 5-0 176 [1|3|1]
bred: grind on Guide Wall, out: en     3     5596     5596     4879       3%     3%     3%    0.0        2320: x2 in 16.7 s (138 a second), 7 tricks, 67% grinds, 18% plain ground, 15% air off an obstacle; Switch Backside 180 to Frontside Smith Grind 395, Frontside 180 to Switch Backside Nosegrind 379, Ollie 174 [1|3|0]
bred: grind on The Weighbridge, ou     3     5533     5533     4842       3%     3%     3%    4.0        1730: x2 in 9.9 s (174 a second), 3 tricks, 81% grinds, 19% plain ground; Backside 180 to Switch Backside 50-50 608, Laser Flip 168, Frontside 5-0 89 [2|3|1]
bred: grind on Baffle 3, out: pop      3     5439     5439     4033       3%     3%     2%    2.0        3057: x3 in 15.3 s (199 a second), 7 tricks, 69% grinds, 22% air off an obstacle, 9% plain ground; Inward Heelflip to Frontside Boardslide 377, Inward Heelflip to Frontside Lipslide 225, Heelflip 163 [0|3|0]
one edge                              21     5415     2323      917       3%     1%     0%    3.7        2080: x2 in 18.6 s (111 a second), 4 tricks, 86% grinds, 14% plain ground; Backside 50-50 559, Frontside 50-50 337, Heelflip 130 [one edge|9|1]
POP and LOCK held                     20     5228     2489      971       3%     1%     1%    1.4        4338: x3 in 29.9 s (145 a second), 10 tricks, 78% grinds, 12% wallrides, 7% air off an obstacle, 4% manuals; Backside Crooked Grind 428, Switch Rock to Fakie 382, Switch Backside Crooked Grind 316 [POP and LOCK held|3|0]
POP and LOCK held, at things          20     5081     4694     1681       3%     3%     1%    0.9        3900: x3 in 28.1 s (138 a second), 4 tricks, 100% grinds; Switch Frontside Crooked Grind 589, Switch Backside 50-50 263, Switch Axle Stall 237 [POP and LOCK held, at things|4|0]
mash slowly                           20     4973     2533     1276       3%     1%     1%    0.8        1610: x2 in 10.9 s (147 a second), 10 tricks, 82% air off an obstacle, 11% plain ground, 7% manuals; Backside 180 Inward Heelflip 317, Double Pop Shove-It 177, Frontside Shove-It 117 [mash slowly|6|0]
bred: grind on Guide Wall, out: en     3     4679     4679     4335       3%     3%     2%    0.0        1785: x3 in 10.0 s (178 a second), 3 tricks, 60% air off an obstacle, 40% grinds; Laser Flip 360, Backside Crooked Grind 135, Frontside Nosegrind 100 [1|3|0]
taps and a flick                      20     4535     2695      906       2%     1%     0%    0.2        3945: x3 in 27.5 s (143 a second), 16 tricks, 76% air off an obstacle, 24% plain ground; Switch Heelflip 303, Air 143, Heelflip 130 [taps and a flick|9|0]
bred: grind on The Weighbridge, ou     3     4491     4491     4370       2%     2%     2%    2.0        1572: x2 in 8.1 s (194 a second), 4 tricks, 45% grinds, 34% air off an obstacle, 21% plain ground; Backside 180 to Switch Backside 50-50 265, Switch Inward Heelflip 264, Laser Flip 168 [2|3|1]
bred: slide + grind on River Parap     3     4464     4464     4154       2%     2%     2%    0.0        1822: x2 in 18.1 s (100 a second), 4 tricks, 90% grinds, 10% plain ground; Frontside Lipslide 504, Backside Boardslide 320, Frontside Shove-It 72 [0|3|1]
one edge, one grind                   21     4431     1470      853       2%     1%     0%    3.3        2080: x2 in 18.6 s (111 a second), 4 tricks, 86% grinds, 14% plain ground; Backside 50-50 559, Frontside 50-50 337, Heelflip 130 [one edge, one grind|9|1]
seeker                                20     4415     2264     1529       2%     1%     1%    3.6        1299: x3 in 9.1 s (142 a second), 3 tricks, 100% air off an obstacle; Switch Air 194, Switch Air 125, Switch Air 114 [seeker|0|0]
bred: ollie + nollie 5 + lip on Ba     3     4230     4230     3699       2%     2%     2%    1.0        1564: x2 in 10.2 s (153 a second), 4 tricks, 84% air off an obstacle, 16% plain ground; Laser Flip 420, Nosegrab 236, Pop Shove-It 110 [2|3|0]
bred: grind on The Weighbridge, ou     3     4132     4132     3797       2%     2%     2%    4.0        2608: x2 in 12.5 s (208 a second), 6 tricks, 72% grinds, 16% plain ground, 11% air off an obstacle; Inward Heelflip to Backside 5-0 578, Frontside Shove-It to Frontside Lipslide 368, Kickflip 130 [1|3|1]
flips and turns, slowly               21     3950     3695     3037       2%     2%     2%    0.1        743: x1 in 13.1 s (56 a second), 4 tricks, 100% plain ground; Switch Frontside Heelflip 271, Backside Flip 238, Backside Bigspin 132 [flips and turns, slowly|20|0]
bred: grind on Baffle 3, out: pop      3     3880     3880     2539       2%     2%     1%    1.0        2304: x2 in 14.7 s (156 a second), 10 tricks, 44% plain ground, 34% grinds, 21% manuals, 1% air off an obstacle; Switch Hardflip 276, Switch Inward Heelflip to Switch Backside Boardslide 264, Inward Heelflip 138 [0|3|0]
one quarter, tricks                   21     3776     2764     2037       2%     2%     1%    2.3        1546: x1 in 23.5 s (65 a second), 8 tricks, 90% air off an obstacle, 10% plain ground; Switch Laser Flip Transfer 417, Backside 360 348, Mute 200 [one quarter, tricks|0|1]
one block, on and off                 20     3585     2760     2007       2%     2%     1%    3.5        1323: x1 in 13.9 s (95 a second), 6 tricks, 66% grinds, 34% plain ground; 360 Flip to Frontside 50-50 406, Laser Flip to Frontside 50-50 266, Inward Heelflip 230 [one block, on and off|1|0]
bred: nollie 6 + revert + lip on B     3     3482     3482     3353       2%     2%     2%    3.0        864: x2 in 5.9 s (146 a second), 3 tricks, 100% air off an obstacle; Nosegrab 270, Switch Hardflip 138, Hardflip 24 [0|3|1]
one quarter, stalls                   21     3407     2153     1473       2%     1%     1%    2.1        866: x2 in 8.7 s (99 a second), 3 tricks, 71% grinds, 29% air off an obstacle; Frontside 50-50 246, Heelflip 126, Axle Stall 61 [one quarter, stalls|0|1]
fall on purpose                       20     3272     2826     1173       2%     2%     1%   13.5        1974: x3 in 7.5 s (263 a second), 4 tricks, 100% air off an obstacle; Switch 360 Flip 304, Inward Heelflip 273, Kickflip 67 [fall on purpose|0|0]
bred: grind on River Parapet 6, ou     3     3271     3271     3263       2%     2%     2%    2.0        1071: x1 in 6.7 s (159 a second), 5 tricks, 51% plain ground, 49% grinds; Hardflip to Frontside Smith Grind 527, 360 Flip 216, Hardflip 138 [2|3|1]
bred: up on Viaduct Pier Three air     3     3253     3253     2533       2%     2%     1%    4.0        1052: x2 in 11.4 s (92 a second), 3 tricks, 68% grinds, 32% plain ground; Backside Boardslide 360, Kickflip 130, Laser Flip 36 [0|3|1]
bred: grind on West Hubba, out: fl     3     3195     3195     1747       2%     2%     1%    5.0        1086: x3 in 11.6 s (93 a second), 6 tricks, 34% grinds, 33% plain ground, 33% air off an obstacle; Frontside Shove-It 120, Switch Inward Heelflip 96, Backside 180 to Switch Backside 50-50 60 [2|3|1]
mash pop and flip                     20     3187     1748      793       2%     1%     0%   31.1        1872: x3 in 8.9 s (210 a second), 12 tricks, 90% air off an obstacle, 10% plain ground; 360 Flip 319, Inward Heelflip 85, 360 Flip 53 [mash pop and flip|10|0]
wallrides                             21     2923     1292      564       2%     1%     0%    3.3        2036: x2 in 17.7 s (115 a second), 8 tricks, 46% plain ground, 39% wallrides, 15% air off an obstacle; Wallride 258, Laser Flip 240, Hardflip 230 [wallrides|3|1]
bred: flatland 7 + grind on East D     3     2878     2878     2614       2%     2%     1%    2.0        1390: x2 in 10.3 s (134 a second), 6 tricks, 39% grinds, 28% air off an obstacle, 24% plain ground, 10% manuals; Switch Inward Heelflip 166, Switch Frontside 180 to Frontside Smith Grind 159, Switch Kickflip 131 [2|3|0]
bred: lip on Pit Two over + grind      3     2788     2788      708       2%     2%     0%    3.0        1880: x2 in 9.1 s (206 a second), 4 tricks, 50% grinds, 25% air off an obstacle, 24% plain ground; Backside 180, Off the Terrace to Switch Frontside Smith Grind 475, Hardflip 230, Switch Kickflip 150 [2|3|0]
taps of LOCK                          20     2497     1666      186       1%     1%     0%    3.2        1749: x3 in 8.1 s (215 a second), 1 tricks, 100% grinds; Frontside Crooked Grind 583 [taps of LOCK|11|0]
bred: grind on East Bench, out: en     3     2405     2405     2314       1%     1%     1%    2.0        942: x2 in 9.9 s (95 a second), 3 tricks, 55% plain ground, 45% grinds; Switch 360 Flip 259, Switch Backside Crooked Grind 113, Switch Backside Smith Grind 99 [0|3|0]
over one thing                        20     2376     2155     1493       1%     1%     1%    2.6        634: x2 in 7.5 s (84 a second), 2 tricks, 84% gaps, 16% air off an obstacle; Switch Ollie, Off the Terrace 268, Switch Pop Shove-It 49 [over one thing|1|1]
bred: up on Viaduct Pier Three air     3     2246     2246     2071       1%     1%     1%    1.0        1136: x2 in 11.1 s (102 a second), 3 tricks, 94% grinds, 6% plain ground; Backside Boardslide 531, Heelflip 20, Powerslide 17 [0|3|1]
LOCK along an edge, hopping           20     2243     1208      483       1%     1%     0%    2.3        1244: x2 in 12.3 s (101 a second), 11 tricks, 50% grinds, 39% wallrides, 9% air off an obstacle, 2% plain ground; Wallride 162, Switch Ollie to Switch Frontside 50-50 83, Wallride 78 [LOCK along an edge, hopping|1|1]
bad landings                          18     2208     1782      819       1%     1%     0%    0.2        446: x1 in 8.3 s (53 a second), 8 tricks, 100% plain ground; Kickflip 130, Heelflip 78, Hardflip 62 [bad landings|1|2]
flip and revert                       18     2201     2201      957       1%     1%     1%    0.0        429: x1 in 7.1 s (60 a second), 7 tricks, 100% plain ground; Kickflip 130, Switch Heelflip 94, 360 Flip 58 [flip and revert|1|0]
mash                                  20     2150     2030     1322       1%     1%     1%    3.8        1144: x1 in 5.4 s (211 a second), 5 tricks, 55% air off an obstacle, 43% plain ground, 2% manuals; Switch Backside 180 Laser Flip 629, Fakie Frontside 360 Hardflip 448, Switch Backside Heelflip 31 [mash|15|0]
nollies                               18     2121     2121     1291       1%     1%     1%    0.0        669: x1 in 6.1 s (109 a second), 3 tricks, 100% plain ground; Laser Flip 301, Hardflip 230, Inward Heelflip 138 [nollies|1|0]
bred: grind on Baffle 3, out: pop      3     1992     1992     1959       1%     1%     1%    2.0        516: x1 in 6.9 s (74 a second), 2 tricks, 95% grinds, 5% air off an obstacle; Switch Frontside Shove-It to Switch Backside Smith Grind 489, Switch Ollie 27 [0|3|0]
mash with LOCK held                   20     1827     1349      389       1%     1%     0%    0.3        1326: x2 in 21.5 s (61 a second), 10 tricks, 56% air off an obstacle, 29% grinds, 10% gaps, 5% plain ground; Ollie 218, Frontside Smith Grind 194, Upper Eight 76 [mash with LOCK held|1|0]
one edge, short                       21     1791     1406      788       1%     1%     0%    3.2        568: x2 in 3.7 s (153 a second), 2 tricks, 83% gaps, 17% grinds; Drop, Haul Road Drop 235, Backside 5-0 49 [one edge, short|8|0]
one gap                               21     1702     1190      330       1%     1%     0%    4.4        544: x1 in 3.0 s (181 a second), 1 tricks, 100% gaps; Kickflip, Spout Gap 544 [one gap|15|0]
all flips                             18     1644     1644      652       1%     1%     0%    0.2        418: x1 in 5.1 s (81 a second), 5 tricks, 100% plain ground; 360 Flip 130, Laser Flip 96, Frontside Shove-It 84 [all flips|1|0]
mash turns and grabs                  20     1356      847      665       1%     0%     0%    0.3        922: x2 in 5.9 s (156 a second), 8 tricks, 76% air off an obstacle, 24% plain ground; Frontside 180 Tailgrab Indy 270, Switch Indy 50, Mute 43 [mash turns and grabs|3|1]
one bank                              20     1314      889      436       1%     0%     0%    5.8        578: x1 in 1.6 s (361 a second), 1 tricks, 100% air off an obstacle; Switch 360 Flip 578 [one bank|5|1]
flips                                 21     1177     1103      730       1%     1%     0%    0.2        652: x1 in 4.0 s (163 a second), 8 tricks, 100% plain ground; Laser Flip 240, Laser Flip 144, Laser Flip 96 [flips|5|0]
mash fast                             20     1164      686      315       1%     0%     0%   64.9        793: x1 in 3.9 s (203 a second), 8 tricks, 100% plain ground; Fakie 360 Flip 302, Switch Laser Flip 173, Switch Laser Flip 86 [mash fast|11|0]
slappies                              15     1139      664      453       1%     0%     0%    3.9        514: x2 in 6.9 s (74 a second), 2 tricks, 83% air off an obstacle, 17% grinds; Switch Ollie, Upper Eight 214, Switch Frontside Noseslide 43 [slappies|0|0]
switch flips                          18      978      978      724       1%     1%     0%    0.2        388: x1 in 4.6 s (84 a second), 7 tricks, 100% plain ground; Switch Heelflip 94, Backside 180 70, Switch Pop Shove-It 53 [switch flips|3|1]
flatland                              18      961      951      549       1%     1%     0%    0.3        402: x1 in 5.9 s (68 a second), 3 tricks, 95% plain ground, 5% manuals; Inward Heelflip 220, Inward Heelflip 161, Manual 21 [flatland|3|1]
one pad, manuals                      21      958      754      235       1%     0%     0%    4.1        568: x1 in 8.5 s (66 a second), 1 tricks, 100% grinds; Backside 50-50 568 [one pad, manuals|3|1]
POP held                              20      919      779      287       1%     0%     0%    1.8        638: x2 in 8.1 s (78 a second), 2 tricks, 100% air off an obstacle; Air 182, Air 137 [POP held|3|0]
relock                                21      892      687      430       0%     0%     0%    4.0        538: x2 in 6.6 s (81 a second), 5 tricks, 100% grinds; Backside 50-50 94, Backside 50-50 67, Backside 50-50 41 [relock|9|1]
spins                                 18      879      879      723       0%     0%     0%    0.0        261: x1 in 12.1 s (21 a second), 10 tricks, 100% plain ground; Backside 180 70, Switch Backside 180 50, Switch Backside 180 34 [spins|5|1]
POP held, at things                   20      806      735      365       0%     0%     0%    1.7        423: x1 in 12.5 s (33 a second), 4 tricks, 100% air off an obstacle; Air 172, Ollie 145, Ollie 69 [POP held, at things|14|0]
horn                                  20      664      426      172       0%     0%     0%    0.2        664: x1 in 4.4 s (150 a second), 1 tricks, 100% grinds; Backside Boardslide 664 [horn|9|0]
long manual                           18      621      544      406       0%     0%     0%    0.1        260: x1 in 13.3 s (19 a second), 3 tricks, 100% manuals; Manual 140, Manual 63, Manual 57 [long manual|5|2]
LOCK up a bank beside a wall          20      597      505      144       0%     0%     0%    3.9        313: x1 in 5.6 s (55 a second), 2 tricks, 91% grinds, 9% air off an obstacle; Axle Stall 284, Ollie 29 [LOCK up a bank beside a wall|40|0]
LOCK held                             20      545      419      133       0%     0%     0%    8.4        390: x2 in 3.2 s (121 a second), 2 tricks, 71% wallrides, 29% gaps; Wallride 138, Wallride to Fakie 57 [LOCK held|9|0]
LOCK along an edge                    20      491      394      170       0%     0%     0%    4.0        312: x1 in 5.1 s (61 a second), 1 tricks, 100% grinds; Switch Frontside Crooked Grind 312 [LOCK along an edge|3|0]
nose manuals                          18      301      292      191       0%     0%     0%    0.2        156: x1 in 5.0 s (31 a second), 6 tricks, 100% manuals; Manual 62, Nose Manual 36, Nose Manual 18 [nose manuals|0|2]
manuals                               18      280      245      147       0%     0%     0%    0.2        135: x1 in 5.0 s (27 a second), 5 tricks, 100% manuals; Manual 62, Manual 30, Manual 17 [manuals|0|2]
one quarter, airs                     21      263      130       31       0%     0%     0%    3.2        221: x1 in 3.0 s (73 a second), 1 tricks, 100% air off an obstacle; Ollie 221 [one quarter, airs|7|1]
reverts                               18      225      151        0       0%     0%     0%    0.0        47: x1 in 3.0 s (15 a second), 2 tricks, 74% air off an obstacle, 26% plain ground; Switch Ollie 35, Revert 12 [reverts|2|2]
slides                                18      158      158       50       0%     0%     0%    0.2        50: x1 in 8.1 s (6 a second), 3 tricks, 100% plain ground; Powerslide 22, Powerslide 15, Powerslide 13 [slides|3|1]
POP never let go                      20      127       37        0       0%     0%     0%    0.3        127: x1 in 3.0 s (42 a second), 1 tricks, 100% gaps; Switch Ollie, Balcony Drop 127 [POP never let go|7|0]
hops over one thing                   20      117       96       20       0%     0%     0%    4.8        83: x1 in 3.0 s (27 a second), 1 tricks, 100% air off an obstacle; Switch Ollie 83 [hops over one thing|3|1]
ollies                                18       97       92       10       0%     0%     0%    0.1        58: x1 in 3.0 s (19 a second), 1 tricks, 100% air off an obstacle; Ollie 58 [ollies|5|2]
taps of turns                         20       39        0        0       0%     0%     0%    1.9        29: x1 in 2.7 s (10 a second), 2 tricks, 100% plain ground; Powerslide 17, Revert 12 [taps of turns|2|0]
stand                                 20        0        0        0       0%     0%     0%    0.0        
idle                                  20        0        0        0       0%     0%     0%    1.8        

over 40% of a good varied run with one or two things, or in one place: 7
bot (its best place, middle run)    skill   points  share  lines   runs  kinds  spots radius  where; what it was made of   (skill: 0 nothing gone for or timed, 1 goes for things, no timing, 2 one kind of thing, trained, 3 looks ahead; share: of the good varied run; lines: of the line bot's middle run)
within 12 m                         3     45257   165%    25%     20     15     11  14.29  EXPLOIT  16 obstacles round Pit Two; 360 Flip 6698 (x6), Crail to 50-50 3512 (x1), Heelflip 3146 (x4)
linker                              3     38617   140%    21%     20      5     18  34.74  EXPLOIT  Turbine hall; 50-50 9387 (x5), Air Transfer 1771 (x1), Basin Seventeen 2920 (x1)
poor timing, flicking               1     19397    71%    11%     20      8     10  19.81  EXPLOIT  Basin rim; Hardflip 3220 (x4), Heelflip 1386 (x6), Inward Heelflip 3910 (x2)
two obstacles, everything           3     18352    67%    10%     20     12      6  11.64  EXPLOIT  Pit One and Pit One Spout; 360 Flip 1685 (x3), Hardflip 1428 (x2), Inward Heelflip 1835 (x4)
tiny pops                           2     16741    61%     9%     20      6     12  41.88  EXPLOIT  Channel west; Air Transfer 1410 (x1), Hardflip 2325 (x1), Heelflip 2965 (x4)
one obstacle, everything            3     12999    47%     7%     20     14      5  12.85  EXPLOIT  Pit One; 180 2034 (x2), 360 Flip 1385 (x3), Hardflip 1495 (x4)
three obstacles, everything         3     12918    47%     7%     20     11      9  12.34  EXPLOIT  Gate Pier and Basin Hip and East Mouth; 360 1236 (x2), 360 Flip 1587 (x4), Hardflip 1595 (x4)
tiny grinds                         2      9538    35%     5%     21      5     17  63.97  Crest; 360 Flip 1142 (x2), 50-50 4059 (x21), Hardflip 714 (x1)
POP and LOCK held, at things, flic  1      9111    33%     5%     20     11     16  46.64  Head of the fish ladder; 360 Flip to Smith Grind 831 (x1), Fish Steps Two to Crooked Grind 2180 (x1), Heelflip 882 (x1)
POP and LOCK held, flicking         0      8637    31%     5%     20     10      5  22.94  West door; 360 Flip 772 (x2), 50-50 1405 (x4), Axle Stall 975 (x2)
bred: grind on Guide Wall, out: en  -      8260    30%     4%      3      4      2  26.09  ; 180 to Nosegrind 3001 (x7), 180 to Tailslide 702 (x2), Inward Heelflip 1590 (x9)
poor timing                         1      6906    25%     4%     20      7     11   32.0  Headworks; Air to Axle Stall 864 (x1), Crooked Grind 1720 (x2), Drop 1168 (x1)
pump                                1      6764    25%     4%     20      1      2   5.34  Basin North Wall; Air 6764 (x27)
bred: revert + flatland 3 + grind   -      6397    23%     3%      3      4      4  32.65  ; 360 Flip 156 (x1), 5-0 3423 (x8), Heelflip 510 (x1)
POP and LOCK held                   0      5228    19%     3%     20      6      8  20.17  Foot of the towpath; Axle Stall 869 (x2), Crooked Grind 460 (x2), Ollie 392 (x5)
two ramps                           2      5224    19%     3%     21      8      2  20.02  Basin South-east Corner and Gate Pier; 360 Flip 758 (x2), Hardflip 552 (x1), Indy 570 (x1)
one edge                            2      5084    18%     3%     21      5      1  20.02  River Parapet 5; 5-0 622 (x1), 50-50 1630 (x3), Boardslide 588 (x2)
POP and LOCK held, at things        1      5081    18%     3%     20      4      9  16.27  Basin floor; 50-50 789 (x1), Axle Stall 1015 (x2), Boardslide 279 (x2)
bred: grind on Guide Wall, out: en  -      4879    18%     3%      3      5      3   21.4  ; 180 to Nosegrind 2270 (x8), 180 to Smith Grind 1432 (x3), 360 Flip 518 (x1)
bred: grind on The Weighbridge, ou  -      4842    18%     3%      3      3      2  22.95  ; 180 2244 (x4), 5-0 455 (x5), Laser Flip 988 (x5)
bred: over on East Bench + nollie   -      4818    18%     3%      3      3      4  21.39  ; 180 89 (x1), 5-0 1322 (x1), Ollie 117 (x3)
bred: revert + nollie 3 + grind on  -      4565    17%     2%      3      4      5  28.29  ; 5-0 1430 (x5), Laser Flip 600 (x1), Ollie 195 (x2)
taps and a flick                    0      4535    16%     2%     20      2     10  19.48  Basin floor; Air 300 (x1), Heelflip 2999 (x30), Ollie 1236 (x14)
seeker                              3      4415    16%     2%     20      4     12   47.2  Headworks; Air 2315 (x10), Air Transfer 559 (x1), Off the Slip 624 (x1)
bred: grind on The Weighbridge, ou  -      4370    16%     2%      3      6      2  22.32  ; 180 888 (x3), 180 to 50-50 465 (x3), 360 Flip 432 (x1)
bred: grind on Guide Wall, out: en  -      4335    16%     2%      3      4      2   21.4  ; 50-50 306 (x1), Crooked Grind 939 (x5), Laser Flip 1080 (x1)
bred: grind on East Draft Hubba Ea  -      4222    15%     2%      3      4      4  17.12  ; 180 131 (x1), 180 to Nosegrind 482 (x4), Crooked Grind 90 (x1)
bred: slide + grind on River Parap  -      4154    15%     2%      3      3      2  20.91  ; Boardslide 2462 (x6), Heelflip 332 (x2), Lipslide 1517 (x5)
bred: grind on Baffle 3, out: pop   -      4033    15%     2%      3      6      3  17.48  ; 360 Flip 518 (x1), 5-0 324 (x4), Hardflip 460 (x1)
flips and turns, slowly             2      3950    14%     2%     21      7      1  13.75  Head of the steps; 180 360 Flip 614 (x2), 180 Hardflip 536 (x2), 180 Inward Heelflip 442 (x2)
bred: grind on The Weighbridge, ou  -      3797    14%     2%      3      5      6  26.23  ; Inward Heelflip to 5-0 1581 (x3), Inward Heelflip to Smith Grind 489 (x2), Off the Slip 626 (x1)
bred: ollie + nollie 5 + lip on Ba  -      3699    13%     2%      3      3      7  18.11  ; Laser Flip 2718 (x14), Nosegrab 1039 (x4), Ollie 253 (x4)
two ramps, reverts and manuals      2      3547    13%     2%     20      8      2   20.9  Viaduct Pier One and The Elbow; 360 520 (x3), Heelflip 832 (x1), Indy 386 (x1)
one edge, one grind                 2      3363    12%     2%     21      1      1  21.69  River Parapet 5; 360 Flip 64 (x1), 50-50 3106 (x10), Hardflip 118 (x2)
bred: nollie 6 + revert + lip on B  -      3353    12%     2%      3      2      5   31.5  ; Hardflip 1610 (x12), Nosegrab 1082 (x2), Ollie 10 (x1)
bred: grind on River Parapet 6, ou  -      3263    12%     2%      3      5      2  26.55  ; 360 Flip 687 (x9), Hardflip 615 (x14), Hardflip to Smith Grind 965 (x8)
bred: grind on Guide Wall, out: en  -      3239    12%     2%      3      2      2  22.18  ; 180 to Nosegrind 2560 (x12), Heelflip 488 (x2), Ollie 28 (x1)
mash pop and flip                   0      3187    12%     2%     20      6      6  29.49  Outfall; 360 Flip 1179 (x3), Hardflip 442 (x7), Inward Heelflip 594 (x8)
fall on purpose                     2      3166    12%     2%     20      6      4  56.96  Headworks; 360 Flip 912 (x1), Hardflip 276 (x1), Inward Heelflip 819 (x1)
one quarter, tricks                 2      2764    10%     2%     21      8      2  16.01  Pit One; 180 172 (x3), 360 632 (x5), Hardflip 342 (x2)
bred: flatland 7 + grind on East D  -      2614    10%     1%      3      9      3  14.03  ; 180 to 5-0 228 (x2), 180 to Smith Grind 339 (x1), 50-50 230 (x3)
one block, on and off               2      2609     9%     1%     20      8      1  18.29  Planter One; 360 Flip to 50-50 406 (x1), Hardflip to Nosegrind 200 (x1), Heelflip 221 (x2)
bred: grind on Baffle 3, out: pop   -      2539     9%     1%      3      5      3  23.87  ; 360 Flip 86 (x1), Hardflip 1227 (x9), Inward Heelflip 276 (x1)
mash slowly                         0      2533     9%     1%     20     15      3   6.28  Turbine hall; 180 Inward Heelflip 645 (x2), 180 Pop Shove-It 128 (x1), Double Pop Shove-It 354 (x1)
bred: up on Viaduct Pier Three air  -      2533     9%     1%      3      4      1  27.59  ; Boardslide 1550 (x3), Crooked Grind 550 (x1), Kickflip 260 (x1)
taps of LOCK                        0      2497     9%     1%     20      3      7  35.59  Turbine hall; Boardslide 1222 (x1), Crooked Grind 282 (x1), Lipslide 824 (x1)
bred: grind on East Bench, out: en  -      2314     8%     1%      3      5      3  27.69  ; 50-50 113 (x1), Noseslide 246 (x1), Ollie 196 (x5)
flip and revert                     2      2201     8%     1%     18      7      0  16.92  Head of the steps; 360 Flip 306 (x3), Heelflip 273 (x3), Inward Heelflip 469 (x2)
wallrides                           2      2175     8%     1%     21      5      4  14.28  Walk Ledge North; 360 Flip 259 (x1), Kickflip 156 (x1), Laser Flip 480 (x1)
over one thing                      2      2159     8%     1%     20      7      2  14.89  The Weir; 360 Flip 257 (x2), Hardflip 318 (x3), Inward Heelflip 236 (x2)
mash                                0      2150     8%     1%     20     17      2   9.47  Foot of the towpath; 180 Double Kickflip 111 (x3), 180 Laser Flip 728 (x5), 180 Shove-It 88 (x1)
one quarter, stalls                 2      2128     8%     1%     21     13      3   8.05  Gauge Pool; 360 Flip 359 (x2), 50-50 203 (x3), Heelflip 206 (x2)
nollies                             2      2121     8%     1%     18      7      0   14.3  Head of the steps; 360 Flip 318 (x4), Hardflip 352 (x4), Heelflip 202 (x4)
bred: up on Viaduct Pier Three air  -      2071     8%     1%      3      3      1  19.24  ; Boardslide 1250 (x3), Lipslide 658 (x2), Powerslide 53 (x3)
bred: grind on Baffle 3, out: pop   -      1959     7%     1%      3      4      4   22.5  ; Inward Heelflip to Boardslide 351 (x3), Inward Heelflip to Lipslide 706 (x3), Manual 251 (x5)
mash with LOCK held                 0      1827     7%     1%     20      2     11  14.36  Outfall; Nollie 22 (x1), Ollie 1425 (x20), Wallride 344 (x3)
bred: grind on West Hubba, out: fl  -      1747     6%     1%      3      4      2  19.98  ; 180 to 50-50 623 (x5), Heelflip 156 (x1), Inward Heelflip 746 (x8)
one gap                             2      1702     6%     1%     21      4      1  13.53  gap Spout Gap; 360 Flip 316 (x1), Hardflip 518 (x2), Kickflip 544 (x1)
all flips                           2      1644     6%     1%     18      7      0   13.2  Head of the steps; 360 Flip 305 (x4), Hardflip 185 (x4), Inward Heelflip 211 (x4)
one edge, short                     2      1406     5%     1%     21      8      1  14.67  Training Wall; 360 Flip 216 (x1), 50-50 274 (x6), Boardslide 118 (x4)
flips                               2      1177     4%     1%     21      1      2  18.02  West door; Inward Heelflip 1124 (x27), Ollie 53 (x2)
mash fast                           0      1164     4%     1%     20      4      0  57.17  Channel west; 360 Flip 436 (x4), Hardflip 214 (x5), Heelflip 13 (x1)
bad landings                        2       985     4%     1%     18      7      0   9.79  Basin rim; 360 Flip 133 (x4), Hardflip 130 (x4), Heelflip 123 (x4)
switch flips                        2       978     4%     1%     18      8      0  13.64  Head of the steps; 180 128 (x5), 360 Flip 104 (x3), Hardflip 125 (x4)
one pad, manuals                    2       949     3%     1%     21      4      1  20.37  Number Three; 50-50 416 (x2), Nose Manual 102 (x3), Nosegrind 333 (x1)
POP held                            0       919     3%     1%     20      3      5  37.39  Basin floor; Air 547 (x4), Air Transfer 258 (x1), Ollie 114 (x2)
mash turns and grabs                0       908     3%     0%     20     11      1   1.17  Channel west; 180 Indy 58 (x5), 180 Tailgrab 22 (x2), Indy 439 (x13)
one bank                            2       889     3%     0%     20      3      2  19.92  Spillway Chute; 360 Flip 496 (x1), Kickflip 181 (x1), Ollie 20 (x1)
spins                               2       879     3%     0%     18      1      0   9.85  Turbine hall; 180 879 (x72)
flatland                            2       860     3%     0%     18      5      1  17.87  Terrace; Heelflip 78 (x1), Inward Heelflip 166 (x1), Kickflip 78 (x1)
POP held, at things                 1       806     3%     0%     20      2     10  65.15  Outfall; Air 594 (x5), Ollie 184 (x7), Over the Weir 28 (x1)
relock                              2       799     3%     0%     21      2      2  24.13  River Parapet 5; 50-50 655 (x10), Ollie 24 (x1), Smith Grind 120 (x1)
bred: lip on Pit Two over + grind   -       708     3%     0%      3      3      2  19.74  ; 180 to Smith Grind 364 (x1), Kickflip 136 (x1), Ollie 31 (x1)
horn                                2       664     2%     0%     20      1      1  15.61  Training Wall; Boardslide 664 (x1)
LOCK up a bank beside a wall        1       597     2%     0%     20      3      6  12.79  hall/Draft Trench East; Manual 157 (x5), Off the Terrace 251 (x1), Ollie 35 (x1)
slappies                            2       585     2%     0%     15      1      1   9.88  Gauge House; Noseslide 553 (x8), Ollie 32 (x2)
LOCK along an edge, hopping         1       575     2%     0%     20      3      8  12.99  Walk Ledge North; Manual 38 (x1), Ollie 224 (x10), Wallride 216 (x3)
LOCK held                           0       545     2%     0%     20      3      3   26.4  Forecourt; 50-50 131 (x1), Manual 24 (x1), Wallride 276 (x1)
long manual                         2       544     2%     0%     18      1      3  13.38  Basin rim; Manual 544 (x14)
LOCK along an edge                  1       361     1%     0%     20      3      2  11.94  Rake Kerb; Manual 75 (x1), Ollie 47 (x2), Wallride 239 (x4)
nose manuals                        2       227     1%     0%     18      3      2  16.87  Terrace; Manual 80 (x3), Nose Manual 83 (x4), Ollie 64 (x3)
manuals                             2       209     1%     0%     18      2      2  18.47  Terrace; Manual 115 (x4), Ollie 94 (x5)
slides                              2       158     1%     0%     18      2      2  15.82  Terrace; Ollie 120 (x5), Powerslide 38 (x2)
reverts                             2       151     1%     0%     18      1      2  17.25  Terrace; Ollie 139 (x6), Revert 12 (x1)
POP never let go                    0       127     0%     0%     20      1      1    1.7  Control balcony; Ollie 127 (x1)
one quarter, airs                   2       102     0%     0%     21      1      1   8.34  Gauge Pool; Ollie 102 (x4)
ollies                              2        92     0%     0%     18      1      3  16.81  Terrace; Ollie 92 (x5)
taps of turns                       0        39     0%     0%     20      2      0  26.59  Head of the steps; Powerslide 27 (x2), Revert 12 (x1)
hops over one thing                 2        32     0%     0%     20      1      1  15.76  Lane Ledge; Ollie 32 (x2)
stand                               0         0     0%     0%     20      0      0    0.0  Control balcony; 
idle                                0         0     0%     0%     20      0      0  17.65  Headworks; 

what they can do:
  skill 3  varied: tries eight ways, looks one move further and keeps the best that came off, misses 8 in 100 (those that never miss are told apart)
  skill 3  line bot: plays a line that the search has found, then skates on like the varied one
  skill 3  stumble to bank: tries eight ways, looks one move further and keeps the best that came off, never misses, ends its lines by a stumble
  skill 3  one obstacle, everything, two obstacles, everything, three obstacles, everything, within 12 m: tries eight ways, looks one move further and keeps the best that came off, never misses, everything it can do, but only there
  skill 3  linker: tries eight ways, looks one move further and keeps the best that came off (misses 8 in 100), but one flick and one grind, one of them a place, and a wheel lifted between
  skill 3  seeker: tries eight ways, looks one move further and keeps the best that came off (misses 8 in 100), but plain hops and nothing else
  skill 1  poor timing: steers at things and keeps its balance, crouches near one and lets go somewhere there: no timing
  skill 1  poor timing, flicking: as poor timing (no timing), and a random flick in every air
  skill 1  POP held, at things, POP and LOCK held, at things: POP held down, steers at things: no timing
  skill 1  POP and LOCK held, at things, flicking: POP and LOCK held down, steers at things: no timing; a random flick in every air of its own
  skill 1  LOCK along an edge, LOCK along an edge, hopping: rides along an edge with LOCK held: no timing
  skill 1  pump: goes up and down a ramp, crouched: no timing
  skill 1  LOCK up a bank beside a wall: goes up slopes that have a wall beside them with LOCK held: no timing
  skill 0  POP never let go, POP held, POP and LOCK held, POP and LOCK held, flicking: POP held down, steers about at random
  skill 0  mash, mash fast, mash pop and flip, mash with LOCK held, mash turns and grabs, mash slowly: random buttons, goes for nothing
  skill 0  taps and a flick, taps of LOCK, taps of turns: PUSH held, taps at a beat, steers at random (every other run at things)
  skill 0  stand, idle, LOCK held: does nothing (LOCK held: that and rolling)
  skill 2  horn: trained hands, one thing timed at the end of the clock
  skill 2  fall on purpose: trained hands, flicks on plain ground, and falls on purpose
  skill 2  ollies, flips, all flips, spins, nollies, switch flips, reverts, slides, manuals, nose manuals, long manual, flatland, bad landings, flip and revert, flips and turns, slowly: trained hands on plain ground, tried until it comes off
  skill 2  one edge, one edge, one grind, one edge, short, relock, slappies, tiny grinds, one quarter, airs, one quarter, tricks, one quarter, stalls, two ramps, two ramps, reverts and manuals, wallrides, one gap, one bank, one pad, manuals, over one thing, hops over one thing, one block, on and off, tiny pops: trained hands, one kind of thing, tried until it comes off

what would stop them:
  within 12 m: obstacles that have been ridden wear in later lines too, until something new is ridden
  linker: a wheel lifted for a moment, or the same one trick at every place, should not keep a line open nor make it longer
  poor timing, flicking: a jump anywhere near a thing that clears it all the same should be worth less than one that is timed
  two obstacles, everything: obstacles that have been ridden wear in later lines too, until something new is ridden
  tiny pops: a jump from a slope should have to be worth something before the slope has its place in the line
  one obstacle, everything: the same obstacle again should wear to nothing whatever is done on it
  three obstacles, everything: obstacles that have been ridden wear in later lines too, until something new is ridden
```

## Outs

```
OFF THE MAP, UNDER WATER  in the skating of C and D: never, or C and D have not been run
```

## Ways out

```
WAYS OUT  level dd8acc0ace: at the highest speed that could be had anywhere (pumped in the pipes, pumped elsewhere, pushed on the highest ground, less friction on the straight way) somebody got out at 16 places
somebody in the 332.9 hours of skating of C and D had what it takes within 7 m of where it begins: 0 of 16 places  (needs, most: speed and height together, as metres)
by search: FOUND: 368 of 14400 tries at (-49.9, 10.0, -48.6); not found in 52800 tries at (-49.9, 10.0, -48.6), the nearest 0.44 m short of 1.7 m past the line; not found in 9600 tries at (26.0, 9.6, -55.6), the nearest 1.08 m short; not found in 24000 tries at (-52.1, 10.5, 28.6), the nearest 1.40 m short; not found in 9600 tries at (56.8, 9.4, -52.9), the nearest 1.53 m short; not found in 9600 tries at (67.6, 9.6, -46.8), the nearest 1.69 m short; not found in 9600 tries at (-40.0, 10.0, -50.6), the nearest 1.81 m short; not found in 9600 tries at (67.6, 9.6, -24.0), the nearest 1.92 m short; not found in 9600 tries at (4.0, 9.6, -55.6), the nearest 1.99 m short; not found in 24000 tries at (67.7, 10.5, 17.1), the nearest 2.06 m short; not found in 14400 tries at (-51.9, 10.0, -30.0), the nearest 2.58 m short; not found in 9600 tries at (-51.9, 10.0, 14.0), the nearest 2.96 m short; not found in 9600 tries at (-51.9, 10.0, -4.0), the nearest 4.28 m short; not found in 9600 tries at (67.6, 9.6, -2.0), the nearest 4.60 m short
  not had at (47.6, 9.8, -53.0) from (47.0, 9.8, -52.4): needs 9.85 m (1.0 m/s there), the most anybody had: 9.23 m; begins 4.8 m over ground that can be rolled to  x14 neutral
  not had at (28.9, 11.5, -55.7) from (22.7, 3.9, -49.1): needs 10.35 m (11.2 m/s there), the most anybody had: 9.43 m  x44 over
  not had at (44.6, 10.1, -55.7) from (47.0, 9.8, -53.3): needs 10.25 m (3.0 m/s there), the most anybody had: 9.23 m; begins 4.8 m over ground that can be rolled to  x5 over
  not had at (18.3, 11.3, -55.7) from (18.1, 3.2, -45.2): needs 10.30 m (11.8 m/s there), the most anybody had: 9.26 m  x45 over
  not had at (23.1, 11.1, -55.7) from (22.1, 4.3, -47.3): needs 10.53 m (11.1 m/s there), the most anybody had: 9.43 m  x16 over
  not had at (34.2, 11.0, -55.6) from (39.0, 3.1, -46.1): needs 10.96 m (12.4 m/s there), the most anybody had: 9.29 m  x20 over
  not had at (14.2, 10.7, -55.6) from (17.7, 3.8, -45.7): needs 11.17 m (12.0 m/s there), the most anybody had: 9.26 m  x12 over
  not had at (38.6, 10.6, -55.7) from (39.5, 3.2, -44.1): needs 11.90 m (13.0 m/s there), the most anybody had: 9.30 m  x8 over
  not had at (56.8, 9.4, -52.9) from (60.8, 5.6, -46.8): needs 11.85 m (11.1 m/s there), the most anybody had: 9.23 m  x1 over
  not had at (67.6, 9.6, -46.8) from (60.2, 5.6, -46.8): needs 11.87 m (11.1 m/s there), the most anybody had: 9.23 m  x4 neutral
  not had at (1.6, 9.6, -55.7) from (0.8, 4.9, -45.3): needs 12.56 m (12.2 m/s there), the most anybody had: 9.58 m  x5 over
  not had at (7.1, 9.6, -55.7) from (19.0, 2.8, -45.0): needs 12.82 m (14.0 m/s there), the most anybody had: 9.26 m  x1 over
  not had at (-36.1, 15.4, -51.1) from (-35.5, 15.6, -50.2): needs 15.72 m (1.2 m/s there), the most anybody had: 9.49 m; begins 10.6 m over ground that can be rolled to  x4 neutral
  not had at (-0.6, 16.0, -51.0) from (-0.5, 15.6, -50.2): needs 16.02 m (2.9 m/s there), the most anybody had: 9.58 m; begins 10.6 m over ground that can be rolled to  x2 neutral
  not had at (-32.0, 16.5, -51.0) from (-32.0, 15.6, -50.2): needs 16.06 m (3.0 m/s there), the most anybody had: 9.49 m; begins 10.5 m over ground that can be rolled to  x2 over
  not had at (-11.8, 16.5, -51.0) from (-11.8, 15.6, -50.2): needs 16.06 m (3.0 m/s there), the most anybody had: 9.45 m; begins 8.1 m over ground that can be rolled to  x1 over
```

## Wild

```
WILD PLAYERS  level dd8acc0ace  sim 51ce85da  programs 7eed
200 of 200 runs, 400 minutes, 2877149 ticks; they were over 9347 of the 9560 square metres that have a floor (97.8%)
ticks: AIR 937707, RIDE 1732836, GRIND 45508, WALL 9571, BAIL 151527; at 30 pictures a second 994696, 60 pictures a second 842683, 120 pictures a second 1039770
what they did: pop 13053, land 11900, lock 1072, wall 319, bail 2057, respawn 2012, respawn far 153, fell again 112
what went wrong: went through: hips 1, put back: not free to stand 1; told, not judged: went through: 1.6 m 7
  went through: hips             1 times in 1 runs  hall/Hall Drums at [43.253, 3.437, 2.66]  e.g. run 53 tick 1202, AIR>AIR, v [1.067, 1.152, -1.451] up [-0.826, 0.564, 0.0], 30 pictures
  put back: not free to stand    1 times in 1 runs   at [-30.64, 2.6, 1.827]  e.g. run 162 tick 0, RIDE>RIDE, v [0.078, 0.0, 2.999] up [0.0, 1.0, 0.0], 120 pictures, not free to stand
  went through: 1.6 m            6 times in 4 runs  terrace/Undercroft wall at [46.882, 0.4, 8.317]  e.g. run 96 tick 2105, RIDE>RIDE, v [-5.373, 0.0, 3.053] up [0.0, 1.0, 0.0], 120 pictures
  went through: 1.6 m            1 times in 1 runs  haulroad/Road Barriers at [66.998, 1.03, 13.398]  e.g. run 47 tick 1605, WALL>WALL, v [0.0, 0.67, -4.567] up [-1.0, 0.022, -0.002], 60 pictures
  (one again: show_wild.gd -- --file work/prove/<..>/wild_<..>.jsonl --run N --event K)

FALLS ON EVERY SQUARE METRE  programs 18d6: 90348 falls (flung 40558, off an edge 2780, riding 30194, riding steep 13476, riding vert 3340) on 55545 of 55545 patches and off the edges, 20836390 ticks
left out: a wall 11346, no room to be flung from 10509, no room to ride 720, nobody gets there 22179, over the border from high up 82
what went wrong: out of the place 1, got up: outside the place 20
  out of the place                1  fishladder/Works Van               flung 1  e.g. flung from [-49.546, 6.043, -47.728] at [-3.023, 9.669, -8.292], tick 132
  got up: outside the place       7  plaza/Gatehouse                    flung 6, riding steep 1  e.g. flung from [0.442, 14.49, -50.828] at [-4.343, 4.582, -3.399], tick 315
  got up: outside the place       4  spillway/Sluice Gates              flung 3, riding 1  e.g. flung from [55.95, 9.007, -51.713] at [0.341, 5.238, -4.792], tick 315
  got up: outside the place       3  bounds/Boundary coping             flung 2, riding steep 1  e.g. riding steep from [-51.529, 9.646, -49.5] at [-3.037, 4.772, -5.657], tick 315
  got up: outside the place       3  bounds/Boundary screen             flung 2, riding steep 1  e.g. flung from [-51.244, 11.77, 27.313] at [-12.944, -0.84, -0.381], tick 315
  got up: outside the place       1  bounds/Boundary wall               flung 1  e.g. flung from [-48.432, 7.314, -49.532] at [-7.501, 7.858, -7.434], tick 315
  got up: outside the place       1  plaza/Gatehouse eaves              flung 1  e.g. flung from [0.465, 14.939, -54.667] at [-5.548, -0.427, -4.963], tick 315
  got up: outside the place       1  plaza/Tree                         riding vert 1  e.g. riding vert from [-31.974, 9.827, -41.617] at [-4.244, 8.479, -7.354], tick 314
  (one again: prove_falls.gd -- --show work/prove/<..>/falls_<..>.jsonl --match "check|object")

LOCK AT EVERY WALL  programs 1de9: 19777 runs (along 7618, at 7651, from the ground 4508, in a slot 1902) at 7362 of 25543 upright square metres, 201 of them in front of something less than 1.8 m off, 2386611 ticks
got on: plant 3378, ride 2866; left by: blocked 177, end 1007, ground 584, plant 2532, pop 1927
left out: higher than anybody gets 2534, no floor to come from 147, no room to come from 2160, nobody gets there 13084, over nothing 2002, over the border from high up 2, too narrow for a board 69
what went wrong: nothing
  (one again: prove_walls.gd -- --show work/prove/<..>/walls_<..>.jsonl --match "check|object")

STANDING STILL  programs b994: 300 places (corner 90, kerb foot 30, kerb top 30, open 30, wall 120) of 300, 0 not found; stood 294, got away 293; 30: 100, 60: 100, 120: 100 frames a second
turned 720 degrees both ways on the spot, the least of it 0; moved off it at most 0.40 m; told: cannot turn right round 2
what went wrong: cannot turn on the spot 12, did not come to stand 6, fell 1, fell in turn 1 1
  cannot turn on the spot         6  wall       30 fps 2, 60 fps 2, 120 fps 2  e.g. place 155, 120 frames, turn 1
  cannot turn on the spot         4  corner     30 fps 2, 60 fps 1, 120 fps 1  e.g. place 192, 30 frames, turn 1
  did not come to stand           3  kerb foot  30 fps 1, 60 fps 2  e.g. place 226, 60 frames, brake
  cannot turn on the spot         2  kerb foot  30 fps 1, 120 fps 1  e.g. place 56, 120 frames, turn 1
  did not come to stand           2  kerb top   60 fps 1, 120 fps 1  e.g. place 127, 60 frames, brake
  fell                            1  kerb foot  30 fps 1  e.g. place 186, 30 frames, turn 1
  fell in turn 1                  1  kerb foot  30 fps 1  e.g. place 186, 30 frames, brake
  did not come to stand           1  wall       60 fps 1  e.g. place 151, 60 frames, brake
  (one again: prove_stand.gd -- --show work/prove/<..>/stand_<..>.jsonl --match "check|kind")

IN THE GAME'S OWN SESSION  programs and body 7aba (hero): 120 of 120 runs of wild players, 240 minutes, 1726318 ticks; 1091 falls with the body that gets up in its own time, looked at in 127620 pictures
up by himself 527, by POP 459, after 7.5 s 0, still down when his time was over 105; put back somewhere else 72 (in the water 32, on a slope 17, nothing under him 14, no room 9)
fell: Landed sideways 160, Landed before the catch 155, Hit the wall 137, Board still turning 122, Still holding the board 90, Caught the ledge 71, Fell off the ledge 48, Clipped the ledge 32, In the river 31, Hit the ledge 29, Looped out of the manual 25, Caught the hubba 23, Hit the hubba 18, Hit the rail 18, Caught the steps 16, Hung up on the rail 11, Clipped the hubba 10, Hit the ramp 10, Hung up on the ledge 10, Too far to flat 9, Came down on the stairs 7, Clipped the edge 7, Fell off the coping 7, Clipped the block 6, Clipped the ramp 6, Caught the block 5, Hit the block 5, Hit the post 5, Fell off the rail 4, Caught the ramp 3, Caught the bank 2, Caught the rail 2, Hung up on the hubba 2, Caught in the tree 1, Clipped the steps 1, Clipped the wall 1, Fell down the stairs 1, Hit the pipe 1
down for 1.9 s in the middle, 95 in 100 no longer than 4.2 s, the longest 5.3 s; rolls again so far from where he lay: 0.1 m in the middle, 95 in 100 within 1.9 m
what went wrong: nothing; told, not judged: went through: 1.6 m 5
  went through: 1.6 m            5 times in 3 runs  terrace/Undercroft wall at [46.715, 0.4, 5.699]  e.g. run 105 tick 404
  (one again: prove_session.gd -- --show work/prove/<..>/session_<..>.jsonl --run N --event K)
```
