# Proving programs: what they found

commit 84c93094 (sim and score as committed, level as committed) frozen 2026-11-28 17:08. Level `45fea00589`, simulation `a62be889`, merged 2026-11-29 07:13 by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/45fea00589_a62be889/`); rerun with `tools/prove/run_all.sh`.

## At a glance

| | | |
|---|---|---|
| no surface can be passed through | **NOT met** | 1092170 runs (120 fps 137621, 30 fps 97028, hands still (any fps) 857521): through body 1, through board 4, through legs 1, through drawn body 9, through drawn board 135, below 11, inside 4, sunk 1; 34696 of 47608 patches reached |
| nobody is stuck or held fast | **NOT met** | stuck 8, hang 11, held up 73 |
| nothing is done that nobody asked for | **NOT met** | went up a kerb 11 |
| nothing stops, turns or holds down anybody who cannot see why | **NOT met** | turned at once 130, turned in passing 226, stopped 662, swallowed lip 3, lost the ground 560 |
| what is seen is solid, and what is solid is seen | **met** | solid and not drawn: nothing (0 things); drawn and not solid: nothing (0 things); 258 lines to grind, more than 2.5 cm from their picture: nothing |
| every edge that should grind does | **met** | 258 edges: good 257, sometimes 1 |
| locks on from nearby, at a believable angle, and holds | **NOT met** | drawn apart|fishladder/Towpath Kerb|AIR>AIR 5, locked from further than its wood reaches 2, a lean that was asked for did not come 1, moved aside over 0.12 m 1, drawn apart|terrace/West Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/West Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba East|GRIND>AIR 1, went up a kerb|fishladder/Retaining Wall Ledge|RIDE>RIDE 1; lock distance 95% 0.14 m, most 0.32 m, angle most 50 |
| nobody gets out of the place | **NOT met** | off the map or under water in C and D: 0 times; ways out at speeds that A was given: 27, somebody in the 587.7 hours of C and D had what it takes near 1 of them |
| nobody goes through, into or under anything, however he plays or falls | **NOT met** | 200 runs of wild players (6.7 hours): put back: not free to stand 1; falls on every square metre not run; 19728 runs with LOCK at every wall: went through: head 2; falls with the body in the game's own session not run |
| whoever stands still turns on the spot and gets away, and nothing goes through anything | **NOT met** | 300 places of 300: stood 298, got away 298; cannot turn on the spot 23, did not come to stand 2 |
| more lines than were planned | **met** | 19137 different lines, planned 43 |
| every obstacle and every gap is landed on the way | **NOT met** | obstacles 181 of 182, gaps 25 of 25 (by name) |
| most planned lines land with every press up to 0.1 s off, pressed by place | **met** | lines that land in more than half of their plays: 22 of 39 (56%) by place, 15 of 39 (38%) by the clock; the middle line lands in 60% by place, 40% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most found lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 16 of 58 (28%) by place, 12 of 58 (21%) by the clock; the middle line lands in 25% by place, 20% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by place | **met** | lines that land in more than half of their plays: 46 of 91 (51%) by place, 24 of 91 (26%) by the clock; the middle line lands in 55% by place, 20% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 16 of 91 (18%) by place, 13 of 91 (14%) by the clock; the middle line lands in 5% by place, 0% by the clock |
| most planned lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 22 of 39 (56%) by place, 15 of 39 (38%) by the clock; the middle line lands in 60% by place, 40% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most found lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 16 of 58 (28%) by place, 12 of 58 (21%) by the clock; the middle line lands in 25% by place, 20% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 46 of 91 (51%) by place, 24 of 91 (26%) by the clock; the middle line lands in 55% by place, 20% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 16 of 91 (18%) by place, 13 of 91 (14%) by the clock; the middle line lands in 5% by place, 0% by the clock |
| no cheap way to score (40% of what the best lines make) | **met** | 2518 whole runs; best lines 98244; over it: nobody |
| no cheap way to score (40% of a good varied run of the same hands) | **NOT met** | a good varied run 24083 (77 varied runs); over it: linker 112% (47 runs, 4 kinds, 26 places), poor timing, flicking 105% (47 runs, 11 kinds, 11 places), pump 87% (47 runs, 1 kinds, 8 places), within 12 m 78% (48 runs, 14 kinds, 11 places), two obstacles, everything 73% (30 runs, 12 kinds, 6 places), one obstacle, everything 64% (30 runs, 14 kinds, 5 places), three obstacles, everything 53% (30 runs, 13 kinds, 7 places), taps and a flick 48% (48 runs, 2 kinds, 12 places), tiny pops 46% (47 runs, 4 kinds, 8 places) |
| players of little skill score less than 40% of the one who skates round | **NOT met** | the middle run over all their places beside the varied middle (19836): poor timing, flicking 44%, linker 41%, POP and LOCK held, at things, flicking 15%, POP and LOCK held, flicking 12%, POP and LOCK held, at things 8%, seeker 8%, mash 6%, mash slowly 6% |

## Surfaces

```
SURFACES  level 45fea00589  simulation a62be889  239 of 239 chunks
patches 47608 of 47608: reached 34696 (72.9%), not reached 12912 (every one listed with its reason in never_reached.tsv.gz)
open borders of the mesh driven at: 3527 (2001 buried, 32 with no approach)
seams of the ground ridden along, exactly on them: 22055 (610 more have no room)
low ends of the sides of banks and transitions ridden over: 1276 (132 more have no room)
runs 1092170, simulated 214.7 hours; of them off the map and not judged: 56019
rolled over a coping and down the wall (drop_in; told, not judged): 2272, by the speed he rolled to it: under 4 m/s 1861, 4 to 5 360, 5 to 6.6 51, over 6.6 0
runs by rendered frames a second: 120 fps 137621, 30 fps 97028, hands still (any fps) 857521
runs with still hands repeated at 30 fps: 2141, of them different: 0
looked straight down every 25 cm over the whole play area: 169575 places, with nothing below: 0 
off the map: of 1113 examples the lowest began -0.30 m over ground that can be rolled to

check                   runs     share   by fps; worst objects (state)
through body               1      0.0%   hands still (any fps) 1
                                        plaza/Tree (RIDE>AIR) 1
through board              4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>RIDE) 2; plaza/Tree (RIDE>RIDE) 2; plaza/Tree (AIR>AIR) 1; hall/Draft trench soffit (AIR>AIR) 1; hall/Pit Two (AIR>AIR) 1
through legs               1      0.0%   hands still (any fps) 1
                                        plaza/Tree (RIDE>AIR) 1
through drawn body         9      0.0%   hands still (any fps) 9
                                        plaza/Tree (AIR>AIR) 3; hall/Pit Two (AIR>AIR) 3; forecourt/Cable Drum (AIR>RIDE) 3; forecourt/Cable Drum (RIDE>AIR) 2; plaza/Tree (AIR>RIDE) 1
through drawn board      135      0.0%   120 fps 31, 30 fps 27, hands still (any fps) 77
                                        doubleset/Upper Eight (RIDE>RIDE) 7; hall/Generator (RIDE>RIDE) 7; plaza/Rack Wall (RIDE>RIDE) 6; outfall/Gauge House (RIDE>RIDE) 6; fishladder/Fish Steps One (RIDE>RIDE) 5; hall/Pit Two (GRIND>GRIND) 5; doubleset/Lower Eight (RIDE>RIDE) 5; fishladder/Fish Steps Three (RIDE>RIDE) 3; basin/Basin Stairs (RIDE>RIDE) 3; fishladder/Fish Steps Three (AIR>AIR) 3
below                     11      0.0%   30 fps 1, hands still (any fps) 10
                                        plaza/Gatehouse Wall (AIR>AIR) 5; plaza/Gatehouse (AIR>AIR) 2; plaza/Gatehouse Wall (RIDE>RIDE) 2; bounds/Boundary wall (AIR>AIR) 2
inside                     4      0.0%   hands still (any fps) 4
                                        fell in there: Hit the wall (AIR>BAIL) 4
sunk                       1      0.0%   hands still (any fps) 1
                                        basin/The Slip (RIDE>RIDE) 1
got out                  449      0.0%   120 fps 310, 30 fps 47, hands still (any fps) 92
                                        plaza/Gatehouse Wall (AIR>AIR) 138; basin/Basin Shoulder (AIR>AIR) 48; outfall/Outfall North Wall (AIR>AIR) 47; outfall/Outfall Hip (AIR>AIR) 31; basin/Basin North-east Corner (RIDE>RIDE) 28; basin/Basin Hip (AIR>AIR) 26; outfall/Landing Stage (AIR>AIR) 20; basin/Basin Shoulder (RIDE>RIDE) 16; spillway/Sluice Gates (AIR>AIR) 14; basin/Basin Hip (RIDE>RIDE) 11
off the map             5363      0.5%   120 fps 766, 30 fps 451, hands still (any fps) 4146
                                        bounds/Boundary wall (AIR>AIR) 3938; plaza/Gatehouse Wall (AIR>AIR) 607; spillway/Sluice Gates (AIR>AIR) 219; plaza/Gatehouse (AIR>AIR) 166; bounds/Boundary wall (RIDE>RIDE) 134; outfall/Outfall North Wall (AIR>AIR) 48; outfall/Outfall Hip (AIR>AIR) 30; basin/Basin Shoulder (AIR>AIR) 29; outfall/Landing Stage (AIR>AIR) 25; basin/Basin North-east Corner (RIDE>RIDE) 23
stuck                      8      0.0%   120 fps 8
                                        fishladder/Fish steps landing (RIDE>RIDE) 2; plaza/Gauge Pool (RIDE>RIDE) 2; hall/Balcony Handrail (RIDE>RIDE) 1; fishladder/Eel Rail (RIDE>RIDE) 1; plaza/Headworks plaza (RIDE>RIDE) 1; plaza/Tree (RIDE>RIDE) 1
hang                      11      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 9
                                        plaza/Tree (AIR>AIR) 11
held up                   73      0.0%   120 fps 6, 30 fps 5, hands still (any fps) 62
                                        plaza/Tree (AIR>AIR) 61; hall/Pit Two (AIR>AIR) 10; hall/Turbine hall (AIR>AIR) 1; hall/Window (AIR>AIR) 1
lost the ground          560      0.1%   120 fps 58, 30 fps 34, hands still (any fps) 468
                                        plaza/Tree (RIDE>AIR) 146; basin/Gate Pier (RIDE>AIR) 80; basin/West Mouth (RIDE>AIR) 40; basin/East Mouth (RIDE>AIR) 37; outfall/Outfall North Wall (RIDE>AIR) 37; outfall/Outfall Hip (RIDE>AIR) 30; outfall/Outfall East Wall (RIDE>AIR) 28; channel/Viaduct Pier Two (RIDE>AIR) 26; channel/Viaduct Pier Three (RIDE>AIR) 25; channel/Viaduct Pier Four (RIDE>AIR) 25
went up a kerb            11      0.0%   120 fps 2, hands still (any fps) 9
                                        plaza/Tree (RIDE>RIDE) 5; plaza/Pool Ramp West (RIDE>RIDE) 2; hall/Balcony Handrail (RIDE>RIDE) 1; plaza/Tree (RIDE>AIR) 1; fishladder/Fish Steps Five (RIDE>AIR) 1; hall/Turbine hall (RIDE>RIDE) 1
turned at once           130      0.0%   120 fps 8, 30 fps 4, hands still (any fps) 118
                                        plaza/Tree (RIDE>RIDE) 15; channel/Pipe Bridge (RIDE>RIDE) 14; hall/Generator Plinth (RIDE>RIDE) 12; basin/Basin Stairs (RIDE>RIDE) 9; plaza/Headworks plaza (RIDE>RIDE) 8; hall/Turbine hall (RIDE>RIDE) 7; hall/Number Three (RIDE>RIDE) 6; channel/Tailrace channel (RIDE>RIDE) 6; plaza/Pool Ramp East (RIDE>RIDE) 5; terrace/Terrace and undercroft (RIDE>RIDE) 4
turned in passing        226      0.0%   120 fps 11, hands still (any fps) 215
                                        plaza/Tree (RIDE>RIDE) 65; channel/Pipe Bridge (RIDE>RIDE) 50; plaza/Headworks plaza (RIDE>RIDE) 23; terrace/Terrace and undercroft (RIDE>RIDE) 6; forecourt/Forecourt (RIDE>RIDE) 5; forecourt/Gable Quarter (RIDE>RIDE) 5; plaza/Pool Ramp West (RIDE>RIDE) 4; terrace/The Turnaround (RIDE>RIDE) 4; plaza/Guide Wall (RIDE>RIDE) 4; spillway/Sluice Gates (RIDE>RIDE) 4
stopped                  662      0.1%   120 fps 90, 30 fps 63, hands still (any fps) 509
                                        plaza/Tree (RIDE>RIDE) 214; forecourt/Retaining Bank (RIDE>RIDE) 81; fishladder/Eel Rail (RIDE>BAIL) 46; penstocks/East Penstock (RIDE>AIR) 37; penstocks/West Penstock (RIDE>AIR) 30; plaza/Tree (RIDE>BAIL) 15; fishladder/Retaining Wall Ledge (RIDE>RIDE) 13; outfall/River wall (AIR>BAIL) 11; haulroad/Lower Haul Gap (RIDE>RIDE) 11; plaza/Tree (AIR>BAIL) 10
swallowed lip              3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        penstocks/East Pipe Back (RIDE>RIDE) 1; terrace/Stoplog Slab West (RIDE>RIDE) 1; outfall/Landing Stage (RIDE>RIDE) 1
drawn apart             1362      0.1%   120 fps 817, 30 fps 467, hands still (any fps) 78
                                        bounds/Boundary wall (AIR>WALL) 264; hall/Hall North Wall (AIR>WALL) 147; hall/Hall South Wall (AIR>WALL) 130; hall/Hall East Gable (AIR>WALL) 126; hall/Hall West Gable (AIR>WALL) 105; hall/Window (AIR>WALL) 63; outfall/River wall (AIR>WALL) 51; terrace/Walk Ledge North (AIR>WALL) 46; plaza/Tree (AIR>RIDE) 44; plaza/Gatehouse Wall (AIR>WALL) 42
stall stop                26      0.0%   120 fps 9, 30 fps 17
                                        plaza/Gauge Pool (RIDE>GRIND) 3; elbow/The Elbow (RIDE>GRIND) 3; basin/Gate Pier (RIDE>GRIND) 3; hall/Pit Two (RIDE>GRIND) 2; hall/Pit One (RIDE>GRIND) 1; hall/Pit One (AIR>GRIND) 1; basin/West Mouth (RIDE>GRIND) 1; basin/Forebay basin (RIDE>GRIND) 1; channel/Viaduct Pier One (RIDE>GRIND) 1; basin/Basin South-west Corner (RIDE>GRIND) 1
hard landing            1733      0.2%   120 fps 668, 30 fps 757, hands still (any fps) 308
                                        bounds/Boundary wall (AIR>RIDE) 97; plaza/Tree (AIR>RIDE) 72; hall/Hall South Wall (AIR>RIDE) 56; outfall/Outfall and levee (AIR>RIDE) 50; basin/Forebay basin (AIR>RIDE) 49; hall/Hall North Wall (AIR>RIDE) 46; terrace/Terrace and undercroft (AIR>RIDE) 41; channel/Tailrace channel (AIR>RIDE) 39; basin/Gate Pier (AIR>RIDE) 38; penstocks/West Penstock (AIR>RIDE) 35
jump (note)            10046      0.9%   120 fps 2828, 30 fps 1951, hands still (any fps) 5267
                                        plaza/Tree (AIR>AIR) 1864; plaza/Tree (RIDE>RIDE) 1406; bounds/Boundary wall (AIR>AIR) 1038; hall/Hall South Wall (AIR>AIR) 759; hall/Window (AIR>AIR) 737; hall/Hall North Wall (AIR>AIR) 691; hall/Hall East Gable (AIR>AIR) 512; hall/Hall West Gable (AIR>AIR) 442; plaza/Gatehouse Wall (AIR>AIR) 242; terrace/Terrace and undercroft (AIR>AIR) 218
snap (note)             6790      0.6%   120 fps 876, 30 fps 813, hands still (any fps) 5101
                                        plaza/Tree (AIR>RIDE) 647; basin/Gate Pier (AIR>RIDE) 242; hall/Pit Two (AIR>RIDE) 237; elbow/The Elbow (AIR>RIDE) 199; channel/Viaduct Pier Three (AIR>RIDE) 198; basin/West Mouth (AIR>RIDE) 196; channel/Viaduct Pier Four (AIR>RIDE) 182; channel/Viaduct Pier One (AIR>RIDE) 182; channel/Viaduct Pier Two (AIR>RIDE) 178; basin/East Mouth (AIR>RIDE) 169
graze board (note)       373      0.0%   120 fps 29, 30 fps 9, hands still (any fps) 335
                                        plaza/Gauge Pool (RIDE>RIDE) 353; hall/Turbine hall (RIDE>RIDE) 92; outfall/Landing Stage (RIDE>RIDE) 52; hall/Pit One Spout (RIDE>RIDE) 48; hall/The Headrace (RIDE>RIDE) 41; basin/Forebay basin (RIDE>RIDE) 10; basin/The Slip (RIDE>RIDE) 10; elbow/The Elbow (RIDE>RIDE) 10; outfall/Outfall South Wall (RIDE>RIDE) 10; outfall/Outfall and levee (RIDE>RIDE) 10
graze drawn board (note)     1575      0.1%   120 fps 342, 30 fps 852, hands still (any fps) 381
                                        basin/Forebay basin (GRIND>GRIND) 172; basin/Gate Pier (GRIND>GRIND) 170; outfall/Outfall and levee (GRIND>GRIND) 142; hall/Turbine hall (GRIND>GRIND) 109; plaza/Gauge Pool (RIDE>RIDE) 108; hall/Pit Two (GRIND>GRIND) 106; outfall/Outfall Corner (GRIND>GRIND) 67; hall/Turbine hall (RIDE>RIDE) 64; outfall/Outfall East Wall (GRIND>GRIND) 60; basin/Forebay basin (RIDE>RIDE) 55
tree's top: through drawn body (note)       97      0.0%   120 fps 12, 30 fps 8, hands still (any fps) 77
                                        plaza/Tree (AIR>AIR) 68; plaza/Tree (AIR>RIDE) 42; plaza/Tree (RIDE>RIDE) 33; plaza/Tree (RIDE>AIR) 2
tree's top: through legs (note)       11      0.0%   120 fps 4, hands still (any fps) 7
                                        plaza/Tree (RIDE>RIDE) 10; plaza/Tree (RIDE>AIR) 4
tree's top: graze drawn board (note)       25      0.0%   120 fps 8, 30 fps 1, hands still (any fps) 16
                                        plaza/Tree (AIR>AIR) 22; plaza/Tree (RIDE>RIDE) 12; plaza/Tree (AIR>RIDE) 6
tree's top: hang (note)        9      0.0%   120 fps 1, hands still (any fps) 8
                                        plaza/Tree (AIR>AIR) 9
tree's top: held up (note)        8      0.0%   hands still (any fps) 8
                                        plaza/Tree (AIR>AIR) 8
tree's top: through drawn board (note)       11      0.0%   120 fps 5, 30 fps 1, hands still (any fps) 5
                                        plaza/Tree (RIDE>RIDE) 4; plaza/Tree (AIR>AIR) 4; plaza/Tree (AIR>RIDE) 3
graze legs (note)          3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        fishladder/Retaining Wall Ledge (AIR>AIR) 1; spillway/Training Wall (AIR>AIR) 1; channel/Pipe Bridge (AIR>AIR) 1
under water                0
lock unasked               0
eye jump                   0

every one of these in full in reproductions.jsonl (start, speed, inputs by tick); the first of each object:
  through body  plaza/Tree  RIDE>AIR  tick 62  start ride pos (-11.07676, 7.275896, -26.95145) vel (-0.346626, 2.770766, -1.096678) up (0.278345, 0.383384, 0.880648) fwd (-0.115542, 0.923589, -0.365559) seed 63100, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  hall/Draft trench soffit  AIR>AIR  tick 40  start ride pos (33.1244, 1.141863, -8.614539) vel (-1.213438, -0.0, 13.94731) up (-0.724012, 0.686905, -0.06299) fwd (-0.086674, -0.0, 0.996237) seed 63815, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  hall/Pit Two  AIR>AIR  tick 50  start ride pos (33.1244, 1.141863, -8.614539) vel (-1.213438, -0.0, 13.94731) up (-0.724012, 0.686905, -0.06299) fwd (-0.086674, -0.0, 0.996237) seed 63815, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  plaza/Tree  AIR>RIDE  tick 113  start air pos (-26.28867, 8.998256, -34.59253) vel (0.886249, 2.31191, -2.861625) up (0.0, 1.0, 0.0) fwd (0.295839, 0.0, -0.955238) seed 59252, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  plaza/Tree  AIR>AIR  tick 67  start air pos (-12.04515, 8.3307, -26.27838) vel (-0.03348, -8.140901, 10.85471) up (0.0, 1.0, 0.0) fwd (-0.003084, 0.0, 0.999995) seed 955, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  plaza/Tree  RIDE>RIDE  tick 53  start air pos (0.089585, 8.04953, -29.83032) vel (-1.686405, 0.777887, 2.390585) up (0.0, 1.0, 0.0) fwd (-0.57644, 0.0, 0.81714) seed 30056, neutral, inputs [[0, 0.0, 0.0, 0]]
  through legs  plaza/Tree  RIDE>AIR  tick 62  start ride pos (-11.07676, 7.275896, -26.95145) vel (-0.346626, 2.770766, -1.096678) up (0.278345, 0.383384, 0.880648) fwd (-0.115542, 0.923589, -0.365559) seed 63100, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  forecourt/Cable Drum  AIR>RIDE  tick 63  start ride pos (-34.76667, 4.388471, 7.017054) vel (-0.189348, -0.293469, 2.979601) up (0.0, 0.995185, 0.098018) fwd (-0.063116, -0.097823, 0.9932) seed 59095, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  forecourt/Cable Drum  RIDE>AIR  tick 64  start ride pos (-34.76667, 4.388471, 7.017054) vel (-0.189348, -0.293469, 2.979601) up (0.0, 0.995185, 0.098018) fwd (-0.063116, -0.097823, 0.9932) seed 59095, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  hall/Pit Two  AIR>AIR  tick 30  start ride pos (32.27718, 2.095463, -5.625979) vel (-9.462329, -0.0, 10.31816) up (-0.705732, 0.288238, -0.647195) fwd (-0.675881, -0.0, 0.737011) seed 25477, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  plaza/Tree  AIR>AIR  tick 71  start ride pos (-11.07676, 7.275896, -26.95145) vel (-0.346626, 2.770766, -1.096678) up (0.278345, 0.383384, 0.880648) fwd (-0.115542, 0.923589, -0.365559) seed 63100, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  plaza/Tree  AIR>RIDE  tick 90  start ride pos (-0.759111, 9.722106, -28.8172) vel (1.83294, 0.0, -2.374938) up (0.740717, 0.352884, 0.571674) fwd (0.61098, 0.0, -0.791646) seed 29377, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba North  AIR>AIR  tick 13  start air pos (14.505, 3.466935, -42.1) vel (-9.899495, 0.99096, 9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, 0.707107) seed 42959, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba South  AIR>AIR  tick 183  start air pos (27.06021, 3.379515, -50.15728) vel (-11.56144, -2.877697, 6.169547) up (0.0, 1.0, 0.0) fwd (-0.882244, 0.0, 0.470793) seed 58508, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba South  RIDE>RIDE  tick 33  start ride pos (16.56621, 2.4, -41.71803) vel (-2.450556, 0.0, 13.78386) up (0.0, 1.0, 0.0) fwd (-0.17504, 0.0, 0.984561) seed 1260, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin North Wall  GRIND>AIR  tick 41  start ride pos (33.74887, 2.512689, -48.90535) vel (-3.613188, 3.214014, -11.63508) up (-0.016398, 0.962452, 0.270955) fwd (-0.286761, 0.25508, -0.923419) seed 7172, mash, inputs [[0, -1.0, 1.0, 11], [16, -1.0, 1.0, 27], [20, -1.0, 1.0, 11], [24, 0.5, 1.0, 11], [28, 0.5, 0.0, 11], [40, 0.5, 0.0, 10], [44, 0.5, 0.0, 8], [48, 0.5, 0.0, 0],
  through drawn board  basin/Basin North-east Corner  RIDE>RIDE  tick 13  start air pos (37.8933, 4.814085, -47.9047) vel (13.31081, -2.641699, 3.892682) up (0.0, 1.0, 0.0) fwd (0.959799, 0.0, 0.280689) seed 11075, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin South-east Corner  GRIND>AIR  tick 37  start ride pos (35.54869, 2.611627, -31.27035) vel (0.86828, 4.387662, 11.77941) up (-0.160205, 0.928802, -0.334157) fwd (0.068911, 0.348227, 0.934874) seed 17249, mash, inputs [[0, 1.0, 0.0, 76], [4, 1.0, -1.0, 76], [12, 1.0, 0.0, 76], [20, 1.0, 0.0, 77], [24, -1.0, 0.0, 77], [36, -1.0, 0.0, 76], [40, -1.0, -1.0, 76], [68, -1.0, 0.0, 
  through drawn board  basin/Basin Stairs  RIDE>RIDE  tick 17  start air pos (14.52, 3.060145, -38.73333) vel (-9.899495, 0.99096, -9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, -0.707107) seed 56536, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Stairs  AIR>RIDE  tick 193  start ride pos (32.81005, 2.44572, -38.00895) vel (-13.04977, 2.653385, -4.320065) up (0.129651, 0.970283, 0.204308) fwd (-0.932127, 0.189527, -0.308576) seed 28288, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Gate Pier  RIDE>GRIND  tick 15  start ride pos (24.82756, 3.636252, -38.97314) vel (-5.469906, 2.393326, -5.324671) up (-0.664021, 0.123178, 0.737498) fwd (-0.683738, 0.299166, -0.665584) seed 25742, mash, inputs [[0, 0.0, 1.0, 57], [1, 0.0, 1.0, 121], [3, 0.0, -1.0, 121], [6, 0.0, -1.0, 89], [9, 0.0, -1.0, 88], [13, 0.0, -1.0, 92], [14, 0.0, 1.0, 92], [17, 0.0, 1.0, 28]
  through drawn board  basin/Gate Pier  AIR>AIR  tick 62  start ride pos (22.89221, 2.400002, -38.84812) vel (6.632192, 0.0, -4.473704) up (0.0, 1.0, 0.0) fwd (0.829024, 0.0, -0.559213) seed 42438, mash, inputs [[0, 1.0, 0.0, 3], [4, 0.5, 0.0, 3], [8, 0.5, 0.0, 19], [12, 0.5, 0.0, 17], [16, 0.5, 0.0, 1], [20, 0.5, 0.0, 9], [24, 0.5, -1.0, 9], [32, 0.5, 1.0, 9], [44, 0.
  through drawn board  basin/The Slip  AIR>RIDE  tick 16  start air pos (9.838048, 4.807881, -34.04549) vel (0.390522, 0.587317, 7.963102) up (0.0, 1.0, 0.0) fwd (0.048983, 0.0, 0.9988) seed 22514, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/West Mouth  AIR>AIR  tick 10  start ride pos (20.00309, 4.656562, -28.99279) vel (-3.224408, 10.60197, 3.186683) up (-0.255091, 0.206353, -0.944641) fwd (-0.27964, 0.919468, 0.276369) seed 24422, mash, inputs [[0, -1.0, 1.0, 13], [8, -1.0, 1.0, 12], [16, 0.0, 1.0, 12], [20, 0.0, 1.0, 8], [24, 1.0, 1.0, 8], [28, 1.0, 1.0, 40], [32, 1.0, 1.0, 44], [40, 1.0, 1.0, 40], [
  through drawn board  bounds/Boundary wall  RIDE>RIDE  tick 53  start air pos (11.4264, 8.405814, -54.56905) vel (2.819078, 5.579353, -1.02606) up (0.0, 1.0, 0.0) fwd (0.939693, 0.0, -0.34202) seed 64195, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  bounds/Boundary wall  AIR>RIDE  tick 60  start ride pos (-50.20833, 9.6, -50.35) vel (-2.388196, 0.0, 1.815632) up (0.0, 1.0, 0.0) fwd (-0.796065, 0.0, 0.605211) seed 55486, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Baffle 5  AIR>AIR  tick 133  start ride pos (47.80193, 0.544232, 18.01378) vel (-12.80833, 2.367967, 5.132199) up (0.0, 0.908009, -0.41895) fwd (-0.914881, 0.169141, 0.366586) seed 57318, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/The Weir  AIR>RIDE  tick 195  start air pos (-4.897478, 0.632284, 23.07585) vel (13.1557, -0.084873, -4.286641) up (0.0, 1.0, 0.0) fwd (0.950799, 0.0, -0.309808) seed 56512, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Viaduct Pier One  AIR>AIR  tick 10  start ride pos (-23.61855, 1.612007, 21.98394) vel (-4.406961, 6.634017, 0.753995) up (0.543081, 0.270417, 0.794945) fwd (-0.55087, 0.829252, 0.094249) seed 23049, mash, inputs [[0, 1.0, 1.0, 25], [2, 1.0, 1.0, 9], [3, 1.0, 1.0, 11], [4, 1.0, 0.0, 11], [8, 1.0, 0.0, 10], [9, -0.5, 0.0, 10], [11, -1.0, 0.0, 10], [12, 0.5, 0.0, 10], [15,
  through drawn board  channel/Viaduct Pier Three  RIDE>GRIND  tick 60  start air pos (23.61638, 0.58552, 23.15103) vel (-5.656854, -1.855218, -4.372211) up (0.0, 1.0, 0.0) fwd (-0.791217, 0.0, -0.611536) seed 45299, mash, inputs [[0, 1.0, 0.0, 29], [12, 1.0, -1.0, 29], [20, 1.0, -1.0, 61], [48, 1.0, -1.0, 45], [68, 1.0, -1.0, 109]]
  through drawn board  channel/Viaduct Pier Three  AIR>RIDE  tick 43  start air pos (20.91183, 1.720915, 22.62387) vel (2.036362, 4.012042, -2.121948) up (0.0, 1.0, 0.0) fwd (0.692407, 0.0, -0.721508) seed 3475, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  channel/Viaduct Pier Two  AIR>RIDE  tick 43  start air pos (-3.353524, 1.720909, 22.26654) vel (2.614924, 4.01206, -1.345968) up (0.0, 1.0, 0.0) fwd (0.889129, 0.0, -0.457657) seed 8847, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/East Hubba  AIR>AIR  tick 27  start air pos (-15.5, 2.871276, -8.775574) vel (4.788282, 2.048752, -13.1557) up (0.0, 1.0, 0.0) fwd (0.34202, 0.0, -0.939693) seed 53237, mash, inputs [[0, 0.0, 1.0, 65], [2, 0.0, 1.0, 1], [4, 0.0, -1.0, 1], [5, 0.0, -1.0, 17], [6, -0.5, -1.0, 17], [7, -0.5, 1.0, 17], [10, -0.5, 1.0, 81], [14, -0.5, 1.0, 113],
  through drawn board  doubleset/Lower Eight  AIR>AIR  tick 37  start air pos (-19.52531, 2.937474, -10.28147) vel (5.357075, -0.726145, -12.93452) up (0.0, 1.0, 0.0) fwd (0.382648, 0.0, -0.923894) seed 52272, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Lower Eight  RIDE>RIDE  tick 18  start air pos (-17.0, 3.513699, -12.28) vel (9.899495, 0.99096, -9.899495) up (0.0, 1.0, 0.0) fwd (0.707107, 0.0, -0.707107) seed 54149, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Lower Eight  AIR>RIDE  tick 15  start ride pos (-19.0066, 3.303696, -11.32515) vel (-12.62147, -3.547965, -4.910249) up (-0.382689, 0.845272, 0.372914) fwd (-0.901533, -0.253426, -0.350732) seed 32715, mash, inputs [[0, 0.0, -1.0, 4], [2, -0.5, -1.0, 4], [5, 0.5, -1.0, 4], [7, 0.5, -1.0, 20], [8, 0.5, -1.0, 22], [9, -1.0, -1.0, 22], [10, -1.0, 0.0, 22], [11, -1.0, 0.0, 20]
  through drawn board  doubleset/Upper Eight  RIDE>RIDE  tick 28  start air pos (-21.98486, 4.736066, -19.06622) vel (-3.66373, -2.739531, -12.63525) up (0.0, 1.0, 0.0) fwd (-0.27849, 0.0, -0.960439) seed 18715, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Upper Eight  AIR>AIR  tick 32  start air pos (-18.43859, 4.106133, -20.67205) vel (-5.357626, 1.830041, -12.93429) up (0.0, 1.0, 0.0) fwd (-0.382688, 0.0, -0.923878) seed 44881, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Upper Eight  AIR>RIDE  tick 61  start air pos (-18.612, 4.305597, -22.27932) vel (-1.148156, 3.27, -2.771595) up (0.0, 1.0, 0.0) fwd (-0.382719, 0.0, -0.923865) seed 4230, mash, inputs [[0, 0.0, 0.0, 17], [4, 0.0, 0.0, 1], [8, -1.0, 0.0, 1], [12, -1.0, -1.0, 1], [24, -1.0, -1.0, 65], [32, -1.0, -1.0, 81], [64, -1.0, -1.0, 89], [68, -1.0, 1.0, 
  through drawn board  fishladder/Counting House  RIDE>RIDE  tick 13  start air pos (-40.5197, 6.088206, -40.87659) vel (-9.464252, -9.855514, 2.903091) up (0.0, 1.0, 0.0) fwd (-0.956034, 0.0, 0.293256) seed 62478, mash, inputs [[0, 0.0, 0.0, 9], [16, 0.0, 1.0, 9], [28, 1.0, 1.0, 9], [32, 1.0, 1.0, 13], [48, -1.0, 1.0, 13], [64, -1.0, -1.0, 13], [72, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Pool Weirs  RIDE>RIDE  tick 255  start ride pos (-34.74205, 2.942391, 3.5) vel (-7.228344, 6.962708, -8.421494) up (0.693749, 0.720217, 0.0) fwd (-0.551718, 0.531443, -0.642788) seed 24779, over, inputs [[0, 0.0, 0.0, 1], [18, 0.0, 1.0, 1], [29, 0.0, 1.0, 0]]
  through drawn board  fishladder/Fish Steps Five  RIDE>RIDE  tick 28  start air pos (-38.95252, 2.506066, 5.214361) vel (-0.626363, -2.739531, -13.14078) up (0.0, 1.0, 0.0) fwd (-0.047612, 0.0, -0.998866) seed 5679, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Five  AIR>AIR  tick 9  start air pos (-40.8, 1.226224, 3.747478) vel (-4.788282, 3.497858, -13.1557) up (0.0, 1.0, 0.0) fwd (-0.34202, 0.0, -0.939693) seed 56519, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Four  RIDE>RIDE  tick 28  start air pos (-40.31426, 3.28049, -4.221348) vel (7.889138, -1.87996, -10.52777) up (0.0, 1.0, 0.0) fwd (0.599675, 0.0, -0.800244) seed 39104, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps One  RIDE>RIDE  tick 44  start air pos (-41.43382, 4.986066, -27.66759) vel (-1.713509, -2.739531, -13.04363) up (0.0, 1.0, 0.0) fwd (-0.130248, 0.0, -0.991481) seed 31317, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Six  RIDE>RIDE  tick 28  start air pos (-38.99006, 0.485076, 12.90278) vel (-3.774872, 2.211553, -6.98821) up (0.0, 1.0, 0.0) fwd (-0.47527, 0.0, -0.87984) seed 19424, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Three  RIDE>RIDE  tick 28  start air pos (-40.49039, 3.866066, -12.80509) vel (8.732509, -2.739531, -9.839494) up (0.0, 1.0, 0.0) fwd (0.663782, 0.0, -0.747927) seed 32464, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Three  AIR>AIR  tick 9  start air pos (-40.08434, 2.663407, -13.86458) vel (4.423905, 3.061383, -13.1557) up (0.0, 1.0, 0.0) fwd (0.318734, 0.0, -0.947844) seed 46928, mash, inputs [[0, 1.0, 1.0, 16], [4, 1.0, 1.0, 80], [8, 1.0, 1.0, 64], [12, 0.0, 1.0, 64]]
  through drawn board  fishladder/Fish Steps Two  RIDE>RIDE  tick 24  start air pos (-41.19085, 3.507563, -21.32637) vel (-4.788282, 1.248, -13.1557) up (0.0, 1.0, 0.0) fwd (-0.34202, 0.0, -0.939693) seed 8675, neutral, inputs [[0, 0.0, 0.0, 0]]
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

furthest drawn apart from where he is (the board's place moves at once, the picture is eased after it), place by place:
  0.721 m  plaza/Tree  RIDE>RIDE at (-27.63, 8.127, -26.5), 3.2 m/s; start air pos (-27.04413, 7.935252, -26.05061) vel (-2.441219, 1.98938, 1.675533) fwd (-0.824484, 0.0, 0.565885) seed 14535, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.699 m  plaza/Tree  AIR>RIDE at (1.507, 8.23, -30.985), 1.2 m/s; start ride pos (2.161591, 10.06781, -30.51995) vel (-1.0149, -2.822126, -0.074708) fwd (-0.3383, -0.940709, -0.024903) seed 25914, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.612 m  plaza/Tree  AIR>RIDE at (-31.684, 8.174, -40.944), 0.3 m/s; start ride pos (-31.29686, 8.098586, -41.33488) vel (2.486389, 0.0, -1.678651) fwd (0.828796, 0.0, -0.55955) seed 39053, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.591 m  plaza/Tree  AIR>RIDE at (-10.823, 7.284, -26.347), 2.2 m/s; start ride pos (-11.07676, 7.275896, -26.95145) vel (-0.346626, 2.770766, -1.096678) fwd (-0.115542, 0.923589, -0.365559) seed 63100, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.582 m  plaza/Tree  AIR>RIDE at (-11.931, 8.091, -25.978), 1.3 m/s; start air pos (-11.23526, 7.866903, -25.84605) vel (-2.104789, 2.374288, -1.941021) fwd (-0.735127, 0.0, -0.677929) seed 55891, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.539 m  plaza/Tree  AIR>RIDE at (-25.484, 7.869, -34.638), 0.1 m/s; start ride pos (-25.74343, 8.224015, -34.61592) vel (1.958912, 0.0, -2.27215) fwd (0.652971, 0.0, -0.757383) seed 63953, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.534 m  plaza/Tree  AIR>RIDE at (-25.842, 8.295, -26.991), 1.1 m/s; start ride pos (-26.34218, 8.473685, -27.09949) vel (-2.205347, -0.0, 2.033826) fwd (-0.735116, -0.0, 0.677942) seed 49333, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.517 m  plaza/Tree  RIDE>RIDE at (-11.364, 7.594, -27.562), 1.8 m/s; start air pos (-12.12411, 6.745037, -27.25643) vel (2.839011, 4.067037, 0.968086) fwd (0.946486, 0.0, 0.322746) seed 17468, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.505 m  plaza/Tree  AIR>RIDE at (-8.081, 7.452, -30.028), 9.5 m/s; start ride pos (-6.892816, 9.374345, -30.37822) vel (-5.339202, -5.933999, -0.529701) fwd (-0.6674, -0.74175, -0.066213) seed 36515, neutral, inputs [[0, 0.0, 0.0, 0]]
  0.487 m  plaza/Tree  RIDE>RIDE at (-9.567, 8.061, -30.852), 0.3 m/s; start ride pos (-9.168839, 8.058974, -30.47065) vel (2.679627, -0.0, 1.348925) fwd (0.893209, -0.0, 0.449642) seed 37379, neutral, inputs [[0, 0.0, 0.0, 0]]

driven at: 225 obstacles and other things; nothing judged wrong at 19 of them (every one by angle in by_obstacle_and_angle.tsv)
by angle, all of them together (degrees off straight on; runs, and what was found, notes left out):
  air -45                         68203   through drawn board 13, below 2, off the map 427, held up 5, lost the ground 3, turned at once 4, stopped 9, drawn apart 102, hard landing 129
  air -70                         65804   through board 1, through drawn board 14, below 1, off the map 462, held up 6, lost the ground 7, turned at once 4, stopped 26, drawn apart 265, stall stop 1, hard landing 202
  air 0                           73400   through board 1, through drawn board 6, below 1, off the map 80, hang 1, held up 4, lost the ground 2, stopped 3, drawn apart 37, hard landing 28
  air 45                          67476   through board 1, through drawn board 4, below 1, off the map 398, hang 1, held up 4, lost the ground 7, turned at once 2, stopped 4, drawn apart 86, stall stop 2, hard landing 115
  air 70                          66080   through drawn board 11, below 2, off the map 616, hang 1, held up 9, lost the ground 19, turned at once 4, stopped 22, drawn apart 271, hard landing 185
  border air -50                    793   drawn apart 1
  border air 0                     1155   went up a kerb 1, hard landing 1
  border air 50                    3683   through drawn board 8
  border ride 0                    3308   nothing
  border ride 44                    114   stopped 1
  border ride 45                   2151   stopped 1
  border ride 89                      7   nothing
  border ride 90                    375   nothing
  crest down -35                    380   lost the ground 1
  crest down 0                     1732   stopped 46
  crest down 35                     376   stopped 13
  crest up -25                      727   stopped 7
  crest up -45                      723   nothing
  crest up 0                       4380   stopped 7
  crest up 25                       725   nothing
  crest up 45                       721   stopped 2
  ollie -45                       33756   through drawn board 4, off the map 222, held up 1, lost the ground 6, turned at once 1, stopped 7, drawn apart 54, hard landing 69
  ollie -70                       29702   through drawn board 6, off the map 192, held up 7, lost the ground 5, turned at once 3, stopped 13, drawn apart 132, hard landing 102
  ollie 0                         36743   through drawn board 3, off the map 33, hang 1, held up 1, lost the ground 2, went up a kerb 1, stopped 14, drawn apart 55, hard landing 75
  ollie 45                        33314   through drawn board 3, inside 1, off the map 185, lost the ground 2, turned at once 4, stopped 12, drawn apart 47, stall stop 1, hard landing 67
  ollie 70                        30014   through drawn board 6, below 1, off the map 285, held up 2, lost the ground 10, turned at once 3, stopped 15, drawn apart 132, stall stop 1, hard landing 91
  out                             57231   through drawn board 22, got out 449, off the map 361, lost the ground 11, turned at once 7, turned in passing 2, stopped 67, swallowed lip 2, drawn apart 28, stall stop 2, hard landing 175
  roll at -45                     16589   through drawn board 2, off the map 3, turned at once 4, turned in passing 10, stopped 17, drawn apart 6, hard landing 4
  roll at -70                     14808   through drawn board 1, turned at once 8, turned in passing 23, stopped 5, drawn apart 13, hard landing 11
  roll at 0                       17025   through drawn board 2, off the map 1, turned at once 2, turned in passing 4, stopped 4, drawn apart 9, hard landing 6
  roll at 45                      16594   through drawn board 1, off the map 2, turned at once 4, turned in passing 7, stopped 25, drawn apart 13, hard landing 10
  roll at 70                      14822   through drawn board 3, turned at once 10, turned in passing 26, stopped 8, drawn apart 17, hard landing 14
  roll on 0                       58722   through body 1, through legs 1, through drawn body 1, below 1, inside 2, off the map 428, hang 3, held up 3, lost the ground 11, went up a kerb 1, turned at once 1, turned in passing 4, stopped 18, drawn apart 3, hard landing 10
  roll on 180                     58722   through drawn body 1, through drawn board 2, off the map 403, hang 1, held up 9, lost the ground 45, turned at once 10, turned in passing 1, stopped 46, drawn apart 13, hard landing 7
  roll on 270                     58812   through board 1, through drawn body 5, through drawn board 2, below 1, inside 1, off the map 402, held up 8, lost the ground 92, went up a kerb 3, turned at once 14, turned in passing 10, stopped 93, drawn apart 15, hard landing 20
  roll on 90                      58812   through drawn body 2, through drawn board 3, below 1, sunk 1, off the map 411, hang 2, held up 5, lost the ground 96, went up a kerb 3, turned at once 11, turned in passing 1, stopped 97, drawn apart 13, hard landing 19
  roll on along an edge of it     37422   through drawn board 2, off the map 14, held up 2, lost the ground 152, went up a kerb 1, turned at once 2, turned in passing 12, stopped 12, swallowed lip 1, drawn apart 7
  roll on any                     39228   through drawn board 16, off the map 300, hang 1, held up 5, lost the ground 50, turned at once 2, stopped 50, drawn apart 37, stall stop 18, hard landing 391
  seam 0                          22039   off the map 1, lost the ground 21, turned at once 1, turned in passing 15, hard landing 1
  side -35                         2780   through drawn board 1, lost the ground 1, turned in passing 19, stall stop 1
  side -50 down                    1790   turned at once 1, turned in passing 10, stopped 5, drawn apart 1
  side -60                         2643   lost the ground 1, turned at once 10, turned in passing 20, stopped 2, hard landing 1
  side 0                           2781   turned at once 1, turned in passing 8, stopped 1
  side 0 down                      1965   lost the ground 4, turned at once 5, turned in passing 1, drawn apart 1
  side 35                          2809   turned in passing 15
  side 50 down                     1816   turned in passing 8, stopped 4
  side 60                          2751   turned at once 11, turned in passing 20
  stuck                           20148   off the map 137, stuck 8, held up 2, lost the ground 12, went up a kerb 1, turned at once 1, turned in passing 10, stopped 6, drawn apart 4
the worst of them, by what was found and from which angles:
  plaza/Tree                   through body 1 of 46562 (roll on 0: 1 of 1830); through board 3 of 46562 (air -70: 1 of 3397, air 0: 1 of 3651, air 45: 1 of 3281); through legs 1 of 46562 (roll on 0: 1 of 1830); through drawn body 3 of 46562 (roll on 270: 2 of 1950, roll on 0: 1 of 1830); through drawn board 3 of 46562 (air -70: 1 of 3397, roll on 270: 1 of 1950, side -35: 1 of 922); off the map 6 of 46562 (roll on any: 5 of 1260, roll on 0: 1 of 1830); stuck 1 of 46562 (stuck: 1 of 188); hang 11 of 46562 (roll on 0: 3 of 1830, roll on 90: 2 of 1950, air 0: 1 of 3651, air 45: 1 of 3281); held up 61 of 46562 (roll on 180: 9 of 1830, roll on 270: 8 of 1950, air -70: 6 of 3397, air -45: 5 of 3418); lost the ground 137 of 46562 (roll on 180: 45 of 1830, roll on along an edge of it: 42 of 1214, roll on 0: 9 of 1830, out: 8 of 1127); went up a kerb 6 of 46562 (roll on 90: 3 of 1950, roll on 270: 2 of 1950, roll on along an edge of it: 1 of 1214); turned at once 15 of 46562 (side 0 down: 5 of 599, roll on 90: 3 of 1950, roll on 270: 2 of 1950, roll on along an edge of it: 2 of 1214); turned in passing 65 of 46562 (side -35: 16 of 922, side 35: 10 of 950, side 0: 8 of 926, roll at -45: 7 of 687); stopped 237 of 46562 (roll on 270: 86 of 1950, roll on 90: 84 of 1950, roll on any: 29 of 1260, roll on 180: 21 of 1830); drawn apart 80 of 46562 (roll on 270: 14 of 1950, roll on 180: 13 of 1830, roll on 90: 12 of 1950, roll on along an edge of it: 7 of 1214); hard landing 71 of 46562 (roll on any: 22 of 1260, air 0: 5 of 3651, ollie -70: 5 of 1682, roll on 270: 5 of 1950)
  58 Pit Two                   through board 1 of 10260 (roll on 270: 1 of 780); through drawn body 2 of 10260 (roll on 270: 1 of 780, roll on 90: 1 of 780); through drawn board 4 of 10260 (out: 2 of 1522, roll on any: 2 of 520); held up 10 of 10260 (air 70: 8 of 465, ollie 70: 2 of 214); lost the ground 23 of 10260 (roll on along an edge of it: 7 of 520, roll on 270: 4 of 780, roll on 90: 4 of 780, air 45: 2 of 578); turned at once 3 of 10260 (ollie -45: 1 of 252, roll on 270: 1 of 780, roll on 90: 1 of 780); stopped 2 of 10260 (air 70: 1 of 465, ollie -70: 1 of 192); drawn apart 2 of 10260 (air 70: 1 of 465, out: 1 of 1522); stall stop 2 of 10260 (roll on any: 2 of 520); hard landing 24 of 10260 (roll on any: 7 of 520, air -45: 2 of 503, air 45: 2 of 578, ollie -45: 2 of 252)
  forecourt/Cable Drum         through drawn body 3 of 690 (roll on 180: 1 of 24, roll on 270: 1 of 24, roll on 90: 1 of 24); hard landing 3 of 690 (air -45: 1 of 35, ollie 0: 1 of 24, out: 1 of 49)
  59 Draft Trench East         through drawn body 1 of 3383 (roll on 270: 1 of 249); through drawn board 2 of 3383 (out: 1 of 501, roll on any: 1 of 161); lost the ground 1 of 3383 (air -70: 1 of 146); stopped 1 of 3383 (ollie 70: 1 of 40); hard landing 16 of 3383 (air -45: 4 of 155, roll on any: 4 of 161, air 0: 2 of 182, ollie 0: 2 of 99)
  hall/Generator               through drawn board 8 of 2290 (border air 50: 7 of 27, air -45: 1 of 154); drawn apart 5 of 2290 (air 0: 1 of 198, air 70: 1 of 162, air -45: 1 of 154, ollie -70: 1 of 90); hard landing 3 of 2290 (ollie 45: 1 of 81, air -45: 1 of 154, ollie -70: 1 of 90)
  152 Eel Rail                 through drawn board 6 of 13488 (air -70: 2 of 664, air 0: 1 of 730, air 70: 1 of 664, roll at -45: 1 of 893); off the map 1 of 13488 (roll on 0: 1 of 732); stuck 1 of 13488 (stuck: 1 of 256); turned at once 2 of 13488 (air -45: 2 of 706); stopped 60 of 13488 (roll at 45: 24 of 903, roll at -45: 17 of 893, ollie 0: 8 of 401, roll at 0: 4 of 903); drawn apart 3 of 13488 (roll at 0: 1 of 903, roll on any: 1 of 496, stuck: 1 of 256); hard landing 8 of 13488 (roll on any: 7 of 496, roll on 90: 1 of 744)
  43 Gate Pier                 through drawn board 6 of 10729 (roll on any: 2 of 524, roll at 70: 2 of 171, out: 1 of 1330, roll at -45: 1 of 168); lost the ground 52 of 10729 (roll on along an edge of it: 21 of 524, roll on any: 10 of 524, roll on 90: 9 of 786, roll on 270: 8 of 786); stopped 3 of 10729 (roll on any: 1 of 524, roll at -70: 1 of 176, roll at 70: 1 of 171); drawn apart 3 of 10729 (roll at 45: 2 of 166, roll on any: 1 of 524); stall stop 4 of 10729 (roll on any: 2 of 524, air 45: 1 of 515, ollie 70: 1 of 244); hard landing 38 of 10729 (roll on any: 10 of 524, ollie 0: 6 of 325, air -45: 4 of 471, ollie -70: 3 of 261)
  16 Upper Eight               through drawn board 5 of 1433 (air -45: 1 of 120, air -70: 1 of 69, ollie -70: 1 of 35, ollie 70: 1 of 54); turned at once 1 of 1433 (air -70: 1 of 69); hard landing 4 of 1433 (air -45: 3 of 120, air 45: 1 of 105)
  17 Lower Eight               through drawn board 5 of 1168 (air -45: 2 of 91, air -70: 2 of 54, air 70: 1 of 65)
  outfall/Outfall and levee    through drawn board 5 of 30431 (air -70: 2 of 1516, air 70: 1 of 1560, ollie 70: 1 of 634, roll on 180: 1 of 1998); lost the ground 5 of 30431 (stuck: 3 of 699, roll on along an edge of it: 2 of 1254); drawn apart 1 of 30431 (ollie -70: 1 of 645); hard landing 50 of 30431 (roll on any: 27 of 1344, air 70: 6 of 1560, air -70: 5 of 1516, air -45: 3 of 1649)
  95 Viaduct Pier Two          through drawn board 4 of 9482 (out: 2 of 886, air -70: 1 of 602, ollie 0: 1 of 327); lost the ground 17 of 9482 (roll on 90: 8 of 585, roll on 270: 6 of 585, roll on any: 2 of 390, roll on along an edge of it: 1 of 388); turned in passing 1 of 9482 (stuck: 1 of 156); stopped 2 of 9482 (air -70: 1 of 602, roll on any: 1 of 390); drawn apart 1 of 9482 (ollie 0: 1 of 327); hard landing 31 of 9482 (ollie 0: 5 of 327, roll on any: 5 of 390, air -70: 4 of 602, air 70: 4 of 537)
  185 Rack Wall                through drawn board 3 of 2558 (air 0: 3 of 212); lost the ground 7 of 2558 (roll on along an edge of it: 4 of 46, ollie -45: 2 of 100, ollie -70: 1 of 104); stopped 3 of 2558 (air 0: 3 of 212); drawn apart 7 of 2558 (air -70: 2 of 215, ollie -70: 2 of 104, air -45: 1 of 206, ollie -45: 1 of 100); hard landing 6 of 2558 (roll on any: 4 of 46, air -70: 2 of 215)
  20 Upper Handrail            through drawn board 3 of 1947 (air 0: 1 of 125, ollie -45: 1 of 58, ollie 45: 1 of 43); turned at once 1 of 1947 (roll on 270: 1 of 114); stopped 2 of 1947 (ollie -70: 1 of 53, ollie 45: 1 of 43); drawn apart 1 of 1947 (roll at 0: 1 of 94)
  21 Lower Handrail            through drawn board 3 of 1989 (air 0: 1 of 117, ollie -45: 1 of 52, roll on any: 1 of 68); turned at once 1 of 1989 (roll on 270: 1 of 102); stopped 2 of 1989 (air -70: 1 of 115, ollie 0: 1 of 60); drawn apart 2 of 1989 (air 70: 1 of 116, ollie 70: 1 of 46); hard landing 1 of 1989 (roll on any: 1 of 68)
  28 West Mouth                through drawn board 3 of 6274 (out: 2 of 924, roll at 0: 1 of 54); lost the ground 35 of 6274 (roll on 90: 14 of 450, roll on any: 9 of 300, roll on 270: 6 of 450, air 70: 3 of 319); stopped 2 of 6274 (out: 2 of 924); stall stop 1 of 6274 (roll on any: 1 of 300); hard landing 11 of 6274 (roll on any: 4 of 300, air -70: 2 of 370, ollie 0: 2 of 199, air 45: 1 of 356)
  40 Basin Stairs              through drawn board 3 of 612 (air -45: 3 of 56); turned at once 9 of 612 (roll at 45: 4 of 25, roll at -45: 4 of 20, air 70: 1 of 29); hard landing 1 of 612 (air 70: 1 of 29)
  96 Viaduct Pier Three        through drawn board 3 of 9522 (air 45: 1 of 594, ollie 0: 1 of 324, out: 1 of 886); lost the ground 20 of 9522 (roll on 270: 7 of 588, roll on 90: 7 of 588, roll on along an edge of it: 2 of 392, air -70: 1 of 599); turned at once 1 of 9522 (stuck: 1 of 155); stopped 5 of 9522 (air 70: 1 of 552, ollie -45: 1 of 258, ollie 45: 1 of 291, ollie 70: 1 of 251); drawn apart 1 of 9522 (out: 1 of 886); hard landing 32 of 9522 (out: 6 of 886, roll on any: 5 of 392, air -70: 4 of 599, ollie 0: 3 of 324)
  bounds/Boundary wall         through drawn board 3 of 34561 (ollie -70: 1 of 1485, ollie 0: 1 of 1843, roll on 90: 1 of 735); below 2 of 34561 (air -45: 1 of 3325, air -70: 1 of 3319); off the map 4072 of 34561 (air 70: 540 of 3239, air -45: 363 of 3325, air -70: 361 of 3319, air 45: 332 of 3271); stopped 2 of 34561 (air -70: 1 of 3319, air 70: 1 of 3239); drawn apart 268 of 34561 (air -70: 68 of 3319, air 70: 56 of 3239, ollie -70: 37 of 1485, ollie 70: 34 of 1517); hard landing 97 of 34561 (air -70: 23 of 3319, air 70: 23 of 3239, ollie -70: 16 of 1485, ollie 70: 11 of 1517)
  hall/Turbine hall            through drawn board 3 of 30910 (roll on 180: 1 of 2472, roll on 90: 1 of 2454, roll on any: 1 of 1645); held up 1 of 30910 (ollie -70: 1 of 816); lost the ground 1 of 30910 (ollie 45: 1 of 1041); went up a kerb 1 of 30910 (border air 0: 1 of 100); turned at once 7 of 30910 (roll on 180: 2 of 2472, air -45: 1 of 2140, air -70: 1 of 2015, ollie -70: 1 of 816); stopped 1 of 30910 (air -70: 1 of 2015); drawn apart 8 of 30910 (roll on any: 4 of 1645, air 70: 2 of 2044, air -70: 1 of 2015, air 45: 1 of 2104); hard landing 25 of 30910 (roll on any: 6 of 1645, air -70: 4 of 2015, air 45: 4 of 2104, air 70: 3 of 2044)
  125 Outfall North Wall       through drawn board 2 of 3183 (air -45: 1 of 142, roll on any: 1 of 152); got out 50 of 3183 (out: 50 of 605); off the map 51 of 3183 (out: 47 of 605, roll on any: 2 of 152, roll on 0: 1 of 228, roll on 90: 1 of 222); lost the ground 17 of 3183 (roll on along an edge of it: 15 of 146, roll on 270: 2 of 222); stopped 1 of 3183 (roll on any: 1 of 152); drawn apart 2 of 3183 (out: 2 of 605); stall stop 1 of 3183 (roll on any: 1 of 152); hard landing 10 of 3183 (ollie 0: 3 of 83, air -70: 2 of 144, out: 2 of 605, ollie -45: 1 of 71)
  148 Fish Steps Three         through drawn board 2 of 513 (air -45: 1 of 45, air 70: 1 of 25); hard landing 2 of 513 (air -70: 1 of 25, ollie 70: 1 of 13)
  162 Pool Wall East           through drawn board 2 of 6487 (ollie -70: 2 of 178); turned in passing 1 of 6487 (stuck: 1 of 165); stopped 1 of 6487 (roll on 0: 1 of 333); drawn apart 6 of 6487 (air 0: 1 of 421, ollie 0: 1 of 198, roll at -70: 1 of 316, roll at 0: 1 of 382); hard landing 3 of 6487 (roll at 0: 1 of 382, air 45: 1 of 312, roll on any: 1 of 222)
  165 Plaza Parapet            through drawn board 2 of 1895 (air 70: 2 of 106); drawn apart 2 of 1895 (air 70: 1 of 106, ollie -70: 1 of 44); hard landing 5 of 1895 (roll at -70: 3 of 137, ollie 0: 1 of 55, roll on any: 1 of 44)
  166 Retaining Wall Ledge     through drawn board 2 of 2436 (ollie 70: 1 of 81, out: 1 of 28); turned in passing 2 of 2436 (roll at 70: 1 of 128, side -60: 1 of 21); stopped 12 of 2436 (roll on 180: 3 of 60, stuck: 2 of 38, air -70: 1 of 172, ollie -70: 1 of 82); drawn apart 13 of 2436 (air -70: 4 of 172, air 70: 3 of 168, ollie -70: 3 of 82, air -45: 2 of 162); hard landing 5 of 2436 (air 70: 1 of 168, ollie 45: 1 of 76, roll on 180: 1 of 60, roll on 270: 1 of 60)
  22 Retaining Bank            through drawn board 2 of 4280 (out: 2 of 378); turned at once 1 of 4280 (out: 1 of 378); turned in passing 2 of 4280 (side 50 down: 2 of 28); stopped 81 of 4280 (crest down 0: 46 of 92, crest down 35: 13 of 23, crest up -25: 7 of 23, crest up 0: 7 of 138); hard landing 23 of 4280 (out: 8 of 378, roll on any: 3 of 168, air -70: 3 of 187, air 0: 2 of 208)
  35 Basin North-east Corner   through drawn board 2 of 4961 (ollie -45: 1 of 122, out: 1 of 770); got out 36 of 4961 (out: 36 of 770); off the map 26 of 4961 (out: 25 of 770, roll on any: 1 of 256); lost the ground 1 of 4961 (roll on 270: 1 of 384); stall stop 1 of 4961 (roll on any: 1 of 256); hard landing 13 of 4961 (air -45: 3 of 242, out: 3 of 770, roll on any: 2 of 256, air 45: 1 of 297)
  38 East Mouth                through drawn board 2 of 6261 (out: 1 of 924, roll at 0: 1 of 53); lost the ground 32 of 6261 (roll on 270: 14 of 450, roll on 90: 10 of 450, roll on any: 5 of 300, air 70: 2 of 310); drawn apart 1 of 6261 (roll on any: 1 of 300); hard landing 19 of 6261 (out: 4 of 924, air -45: 3 of 323, air -70: 2 of 357, air 45: 2 of 368)
  42 Basin Hubba North         through drawn board 2 of 1210 (air -45: 2 of 52); turned at once 1 of 1210 (side 60: 1 of 33); turned in passing 1 of 1210 (roll at -45: 1 of 44); stopped 1 of 1210 (air -70: 1 of 52); drawn apart 1 of 1210 (roll at 0: 1 of 63); hard landing 3 of 1210 (roll on any: 2 of 32, out: 1 of 76)
  52 Hall West Gable           through drawn board 2 of 12067 (ollie 45: 1 of 658, roll on along an edge of it: 1 of 70); turned in passing 2 of 12067 (roll at 70: 2 of 239); stopped 4 of 12067 (air -45: 1 of 1400, air -70: 1 of 1356, air 70: 1 of 1334, ollie -45: 1 of 708); drawn apart 108 of 12067 (air -70: 27 of 1356, air 70: 25 of 1334, ollie 70: 16 of 631, ollie -70: 9 of 624); hard landing 26 of 12067 (air -70: 8 of 1356, air 70: 8 of 1334, ollie -70: 5 of 624, ollie 45: 2 of 658)
  55 Pit One                   through drawn board 2 of 8198 (out: 2 of 955); lost the ground 4 of 8198 (roll on along an edge of it: 2 of 430, roll on any: 1 of 430, air 70: 1 of 366); drawn apart 1 of 8198 (out: 1 of 955); stall stop 2 of 8198 (roll on any: 2 of 430); hard landing 24 of 8198 (roll on any: 12 of 430, ollie 0: 3 of 266, air -70: 2 of 294, air 45: 2 of 430)
  69 Balcony Hubba             through drawn board 2 of 746 (air -45: 1 of 42, air 70: 1 of 41)
  97 Viaduct Pier Four         through drawn board 2 of 9469 (out: 1 of 886, roll at -70: 1 of 170); lost the ground 18 of 9469 (roll on 270: 7 of 585, roll on 90: 7 of 585, roll on along an edge of it: 2 of 388, air 45: 1 of 562); stopped 3 of 9469 (ollie 45: 1 of 281, roll on along an edge of it: 1 of 388, roll on any: 1 of 390); drawn apart 3 of 9469 (air -70: 1 of 599, air 45: 1 of 562, air 70: 1 of 545); hard landing 21 of 9469 (air -70: 4 of 599, roll on any: 4 of 390, air 70: 3 of 545, ollie 0: 2 of 317)
  basin/Forebay basin          through drawn board 2 of 38003 (roll on 90: 1 of 2925, roll on any: 1 of 1946); lost the ground 5 of 38003 (roll on along an edge of it: 2 of 1932, air 70: 1 of 2419, ollie 45: 1 of 1196, roll on 0: 1 of 2922); turned at once 3 of 38003 (roll on 0: 1 of 2922, roll on 270: 1 of 2925, roll on 90: 1 of 2925); turned in passing 1 of 38003 (roll on 270: 1 of 2925); stopped 3 of 38003 (air 70: 1 of 2419, roll on 0: 1 of 2922, roll on 270: 1 of 2925); drawn apart 8 of 38003 (roll on any: 2 of 1946, air -70: 1 of 2349, air 45: 1 of 2459, air 70: 1 of 2419); stall stop 1 of 38003 (roll on any: 1 of 1946); hard landing 49 of 38003 (roll on any: 23 of 1946, air 70: 9 of 2419, air -70: 4 of 2349, ollie -70: 4 of 1019)
  channel/Tailrace channel     through drawn board 2 of 59280 (roll on 270: 1 of 4746, roll on any: 1 of 3161); off the map 10 of 59280 (roll on 0: 3 of 4764, roll on 180: 2 of 4764, roll on 270: 2 of 4746, roll on 90: 2 of 4746); lost the ground 1 of 59280 (roll on any: 1 of 3161); turned at once 6 of 59280 (roll on 180: 3 of 4764, roll on 270: 2 of 4746, ollie 70: 1 of 1672); drawn apart 1 of 59280 (roll on any: 1 of 3161); hard landing 39 of 59280 (roll on any: 16 of 3161, air 70: 7 of 3948, ollie 70: 5 of 1672, air -70: 3 of 3971)
  fishladder/Fish ladder       through drawn board 2 of 8557 (ollie 45: 1 of 261, roll on any: 1 of 423); off the map 1 of 8557 (roll on 270: 1 of 633); turned at once 2 of 8557 (out: 1 of 744, roll on any: 1 of 423); turned in passing 2 of 8557 (out: 2 of 744); stopped 1 of 8557 (air -45: 1 of 554); drawn apart 2 of 8557 (air -45: 1 of 554, roll on any: 1 of 423); hard landing 3 of 8557 (air -70: 1 of 511, air 70: 1 of 508, roll on any: 1 of 423)
  111 Flip Bucket              through drawn board 1 of 2691 (out: 1 of 236); stopped 1 of 2691 (air 45: 1 of 151); drawn apart 2 of 2691 (out: 1 of 236, roll at -70: 1 of 55); hard landing 5 of 2691 (ollie 45: 2 of 68, ollie 70: 1 of 54, roll on any: 1 of 109, out: 1 of 236)
  147 Fish Steps Two           through drawn board 1 of 483 (air -70: 1 of 28)
  149 Fish Steps Four          through drawn board 1 of 313 (ollie 70: 1 of 6); stopped 1 of 313 (ollie -45: 1 of 15)
  150 Fish Steps Five          through drawn board 1 of 427 (air -70: 1 of 25); went up a kerb 1 of 427 (roll on 0: 1 of 24); hard landing 1 of 427 (air 45: 1 of 28)
  151 Fish Steps Six           through drawn board 1 of 354 (air -70: 1 of 24)
  ... and 166 more

not reached, by reason:
   7237 patches   4903.5 m2  buried: the open side is inside something   e.g. bounds/Boundary wall 727, plaza/Gatehouse Wall 494, fishladder/Towpath Kerb 400, terrace/Undercroft wall 385
   4985 patches   6095.8 m2  buried: nothing below, it faces the ground from under it   e.g. bounds/Boundary wall 2535, plaza/Gatehouse 287, bounds/Far bank 264, spillway/Sluice Gates 184
    289 patches     53.7 m2  air: no room to start; air: way blocked   e.g. fishladder/Eel Rail 120, outfall/River wall 41, plaza/Gauge Rail 20, forecourt/Bus Rail 20
    248 patches     80.9 m2  faces another surface under 0.3 m away   e.g. plaza/Tree 75, hall/Hall South Wall 42, fishladder/Pipe Stack 32, spillway/Sluice Gates 29
    103 patches    324.4 m2  air: no room to start   e.g. outfall/River wall 73, bounds/Far bank 17, fishladder/Eel Rail 5, doubleset/Lower Handrail 3
     26 patches      8.2 m2  air: no room to start; air: way blocked; roll at: no line from the floor   e.g. fishladder/Fish Steps Two 4, hall/Balcony Sixteen 4, plaza/Tree 3, fishladder/Fish Steps Three 3
      7 patches      1.9 m2  air: no room to start; air: way blocked; roll at: no floor to start on; roll at: no room to start   e.g. bounds/Far bank 3, hall/Balcony Sixteen 2, hall/Hall North Wall 1, doubleset/Lower Eight 1
      7 patches      5.6 m2  air: no room to start; air: way blocked; roll on: no room   e.g. fishladder/Fish pool 4, hall/Hall South Wall 1, fishladder/Fish ladder 1, terrace/Terrace and undercroft 1
      3 patches      0.1 m2  air: way blocked; roll at: no line from the floor   e.g. plaza/Tree 3
      2 patches      1.2 m2  air: no room to start; air: way blocked; buried: the open side is inside something; roll at: no line from the floor   e.g. terrace/Undercroft front 2
      2 patches      0.2 m2  air: no room to start; air: way blocked; roll at: no room to start   e.g. fishladder/Fish Steps Four 1, hall/Balcony Handrail 1
      1 patches      0.4 m2  air: no room to start; roll at: no line from the floor   e.g. fishladder/Counting House 1
      1 patches      0.4 m2  air: no room to start; air: way blocked; roll at: no room to start; roll at: way blocked   e.g. hall/Balcony Sixteen 1
      1 patches      0.3 m2  air: no room to start; roll at: no room to start; roll at: way blocked   e.g. hall/Hall Drums 1
```

## Edges

```
EDGES  level 45fea00589  simulation a62be889  258 of 258 edges, 2055 m, 1554 points, 0 of them more than 3 cm from any collision
flights onto them: 91424 clear (and 20464 skipped because something was in the way); locked 90991 (99.5%), on another edge in the same place 0
edges: good 257, sometimes 1, rarely 0, never 0, untried 0   (good: 90% of clear flights lock or more; rarely: under 50%)

  along           8458 flights  locked  99.6%
  angle 0         8458 flights  locked  99.6%
  angle 15       20687 flights  locked  99.8%
  angle 30       21327 flights  locked  99.7%
  angle 45       21304 flights  locked  99.2%
  angle 5        19648 flights  locked  99.4%
  behind         35247 flights  locked  99.1%
  fall 1.6       16464 flights  locked  99.2%
  fall 2.3       22162 flights  locked  99.7%
  fall 3.2       22863 flights  locked  99.8%
  fps 120        45793 flights  locked  99.5%
  fps 30         45631 flights  locked  99.6%
  left            2027 flights  locked  99.9%
  ollie          29935 flights  locked  99.4%
  open           43687 flights  locked  99.8%
  right           2005 flights  locked  99.9%
  sideways        7607 flights  locked  99.5%
  speed 4.0      22411 flights  locked  99.8%
  speed 6.5      23184 flights  locked  99.4%
  speed 8.4      23153 flights  locked  99.6%
  speed 9.7      22676 flights  locked  99.4%
  by kind: ledge 196 edges 99.6%; rail 8 edges 99.9%; coping 33 edges 98.8%; kerb 21 edges 99.5%
lock distance: median 0.04 m, 95% 0.14 m, most 0.323 m; angle 95% 50, most 49.9; sideways help 95% 0.04 m, most 0.382 m
moved to the side in all, beyond its own flight, most: 0.136 m, drawn 0.114 m (0.12 m is the limit); locks with the board's middle over 0.10 m from the edge (told): 10728; left by himself where the ground beside has come up, at most 0.00 m before the edge's end
taken from between 0.10 and 0.12 m over a bar (a truck on it first; told, not judged): 0 of 4982 locks on bars, at most 0.000 m
held: held 77917, end 26928, end: on to what it runs into 511, slow 141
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
SEEN AND SOLID  level 45fea00589, picture be20ac51: 394728 solid triangles, 4976707 drawn (of every placed model the nearest of its kinds); 78 s
within reach of somebody who rides (at most 2 m over ground that can be rolled to, not inside anything):
solid and not drawn within 5 cm (an invisible wall): 879405 points looked at; things: 0
drawn and nothing solid within 5.6 cm (ridden through): 204209 points looked at (and 72547 of what gives way: plants, stains, water, light); things: 0
lines that can be ground: 258, looked at in 8320 points; half of them within 0.2 cm of something drawn, 95 in 100 within 0.5 cm, all within 1.0 cm; more than 2.5 cm off: 0
```

## Lines

```
LINES  level 45fea00589  simulation a62be889  programs a051: 14 rounds, 179580 tries, 129.8 hours of skating
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 19137
  planned: 43 (10 named in the design and 33 gaps): MORE than planned
  by number of obstacles: 3: 1070, 4: 748, 5: 568, 6: 657, 7: 682, 8: 785, 9: 957, 10: 1174, 11: 1423, 12: 1563, 13: 1582, 14: 1446, 15: 1386, 16: 1293, 17: 1038, 18: 824, 19: 620, 20: 486, 21: 355, 22: 252, 23: 155, 24: 71, 25: 2
  4919 begin at a spawn, 14218 on a run-up; median length 48.9 s
  longest: 25 obstacles in 83.8 s, worth 190350: East Headwall > Basin North-east Corner > Basin North Wall > Basin Hip > Basin Shoulder > Gauge Pool > The Weighbridge > Upper Eight > Lower Eight > Transformer Pads > West Brick Bank > Plaza Parapet > Gauge Rail > Guide Wall > gap Off the Slip > Gate Pier > Basin South-east Corner > Walk Ledge North > Sluice Gates > Crest Sill > Training Wall > Landing Ledge > Viaduct Pier Four > Undercroft Dip Four > Stoplog Slab East
  worth most: 219816 (24 obstacles, 92.7 s): Outfall Corner > Outfall South Wall > River Parapet 2 > River Parapet 3 > River Parapet 4 > West Drain > Viaduct Pier One > The Elbow > Wing Wall > Hall South Wall > Middle Draft Hubba West > Middle Draft Bank > Baffle 4 > Viaduct Pier Four > Lane Ledge > Training Wall > Undercroft Passage > Baffle 6 > East Drain > East Draft Hubba West > Number Three > Marble Two > Hall East Gable > Walk Ramp
obstacles landed: 181 of 182; gaps landed: 25 of 25 (by name); different tricks: 1603
moves tried and landed: up 6763 of 43734, grind 18917 of 38707, pad 6505 of 23977, flat 10458 of 15213, lip 5958 of 14999, over 6116 of 10450, gap 3669 of 7357, wall 3613 of 6274, slappy 144 of 489

never landed (1):
  Crates                             pad      ways   0 tries    0  the program found no way onto it
landed, but in no line of three (2):
  Arch Bank East                     bank     landed    1
  Control Balcony                    ledge    landed   10

from obstacle to obstacle: 3695 different pairs, 39584 times; 53.5% of the times on pairs that take under 3 s on the average; median pair 3.71 s
slow to leave (mean over 3 s, or never under 2 s): 101
  Undercroft Bank East               mean 7.2 s, fastest 4.7 s, 3 different next, 3 times
  River Parapet 6                    mean 6.7 s, fastest 1.7 s, 12 different next, 70 times
  Landing Stage                      mean 5.7 s, fastest 0.1 s, 22 different next, 813 times
  Hoist Plinth                       mean 5.1 s, fastest 1.4 s, 19 different next, 154 times
  Landing Parapet                    mean 5.0 s, fastest 0.0 s, 36 different next, 693 times
  Counting House                     mean 4.9 s, fastest 2.2 s, 15 different next, 159 times
  Haul Parapet Bottom                mean 4.8 s, fastest 0.0 s, 34 different next, 545 times
  Generator Plinth                   mean 4.8 s, fastest 1.5 s, 12 different next, 33 times
  Pool Wall West                     mean 4.7 s, fastest 0.0 s, 19 different next, 416 times
  Plaza Parapet                      mean 4.7 s, fastest 0.0 s, 24 different next, 64 times
  Walk Ramp                          mean 4.6 s, fastest 0.1 s, 8 different next, 48 times
  20000                              mean 4.6 s, fastest 4.0 s, 3 different next, 5 times
  East Draft Bank                    mean 4.6 s, fastest 0.1 s, 30 different next, 79 times
  Haul Kerb                          mean 4.5 s, fastest 1.0 s, 24 different next, 270 times
  River Parapet 5                    mean 4.5 s, fastest 0.6 s, 22 different next, 88 times
  20006                              mean 4.4 s, fastest 4.4 s, 1 different next, 1 times
  River Parapet 1                    mean 4.4 s, fastest 0.6 s, 20 different next, 131 times
  Haul Parapet Middle                mean 4.3 s, fastest 0.0 s, 32 different next, 990 times
  River Parapet 3                    mean 4.3 s, fastest 1.4 s, 24 different next, 164 times
  gap Elbow to the Steps             mean 4.3 s, fastest 1.2 s, 2 different next, 22 times
landed three times or more, and nothing ever came after: Control Balcony (10), Arch Bank Middle (5), gap Upper Eight (332), gap Lower Eight (199), gap Fish Steps One (144), gap Fish Steps Two (120), gap Fish Steps Three (103), gap Fish Steps Four (140), gap Fish Steps Five (120), gap Fish Steps Six (139), gap Basin Seventeen (119), gap Balcony Sixteen (127), gap Over the Weir (2284), gap Over the Weir (2284), gap Basin Hip Transfer (56), gap Outfall Hip Transfer (48), gap Headwall Drop (21), gap Off the Terrace (528), gap Off the Terrace (528), gap Off the Terrace (528)
only one or two different next ones: 20005 (1 next, 2 times), gap Parapet Drop (1 next, 2 times), Pallets (1 next, 1 times), 20010 (1 next, 1 times), 20006 (1 next, 1 times), 20009 (1 next, 1 times), gap Elbow to the Steps (2 next, 22 times), 20012 (2 next, 3 times)
```

## Jitter

```
JITTER  58 lines (58 of them cover every obstacle that is in one), as they are on their tapes: 58
every press and release moved by up to 0.1 s on its own, 20 times a line; the line lands = nobody falls or stumbles, all its obstacles in one line
  the middle line lands in 25.0% by place (hands that press when they get there), 20.0% by the clock, steering and balance corrected, 10.0% as on the tape
  of all plays: 33.7%, 28.0%, 19.1%; lines that land in more than half of their plays: 16 of 58 (28%) by place, 12 of 58 (21%) by the clock
  the same tricks by the same names: 31.8%, 28.8%, 16.1%; tricks landed in order before the first that was not: 45.9%, 43.4%, 32.3%
everything shifted together, the line lands: -0.10 s: 22.4%, 22.4%, 12.1%; -0.05 s: 44.8%, 34.5%, 32.8%; +0.05 s: 56.9%, 60.3%, 39.7%; +0.10 s: 27.6%, 41.4%, 17.2%
the same 58 lines practised (every press moved to the middle of its window first), by place: the middle line lands in 35.0%, of all plays 38.9%, 19 of 58 lines in more than half of their plays; same tricks 38.7%; at up to 0.05 s the line lands in 54.5%
the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):
  18>14>25                     0 of 20 by place, 0 of 20 by the clock
       5 times  tick   267  RIDE   no grind: he landed beside it or on it and did not lock (late)   (Frontside Nosegrind, trick 1 of 4)
       4 times  tick   284  RIDE   no grind: he caught the edge   (Frontside Nosegrind, trick 1 of 4)
       2 times  tick   266  AIR    fell: Hung up on the hubba   (Frontside Nosegrind, trick 1 of 4)
  9>189>186>16>17>23>25>22     0 of 20 by place, 0 of 20 by the clock
       8 times  tick   320  RIDE   stumbled: Knocked the ledge   (Switch Frontside 360, trick 2 of 13)
       3 times  tick   256  AIR    no spin: he jumped and landed, and it did not count as that one   (Frontside 180, trick 1 of 13)
       3 times  tick   265  RIDE   no spin: he caught the edge   (Frontside 180, trick 1 of 13)
  46>44>10022                  0 of 20 by place, 0 of 20 by the clock
       6 times  tick   395  AIR    no spin: he had not jumped, or not come down   (Frontside 180, trick 2 of 3)
       6 times  tick   366  RIDE   no spin: he jumped and landed, and it did not count as that one   (Frontside 180, trick 2 of 3)
       2 times  tick   141  AIR    fell: Hung up on the ledge   (Frontside Boardslide, trick 1 of 3)
  63>79>78                     0 of 20 by place, 0 of 20 by the clock
       8 times  tick   887  AIR    no flip: he jumped and landed, and it did not count as that one   (Frontside Shove-It, trick 3 of 3)
       5 times  tick   354  RIDE   no slide: he caught the edge   (Backside Boardslide, trick 1 of 3)
       2 times  tick   405  RIDE   no slide: he landed beside it or on it and did not lock (early)   (Backside Boardslide, trick 1 of 3)
  70>68>54                     0 of 20 by place, 0 of 20 by the clock
       5 times  tick   427  RIDE   no spin: he locked on something else, or too short   (Backside 180, trick 2 of 4)
       3 times  tick   202  RIDE   fell: Caught the steps   (Backside Tailslide, trick 1 of 4)
       3 times  tick   486  AIR    stumbled: Rattled on the stairs   (Hardflip, trick 3 of 4)
  141>74>72                    0 of 20 by place, 0 of 20 by the clock
       5 times  tick  1026  RIDE   no grind: he landed beside it or on it and did not lock (wide)   (Frontside 50-50, trick 4 of 5)
       4 times  tick  1026  RIDE   no grind: he landed beside it or on it and did not lock   (Frontside 50-50, trick 4 of 5)
       3 times  tick  1028  AIR    no grind: he landed beside it or on it and did not lock   (Frontside 50-50, trick 4 of 5)
  81>181>79                    0 of 20 by place, 0 of 20 by the clock
      12 times  tick   487  RIDE   no manual: he landed beside it or on it and did not get to it   (Nose Manual, trick 2 of 3)
       5 times  tick   410  AIR    no flip: he jumped and landed, and it did not count as that one   (Frontside Shove-It, trick 1 of 3)
       3 times  tick   901  RIDE   fell: Caught the hubba   (Frontside Shove-It, trick 3 of 3)
  10012>191>31                 0 of 20 by place, 1 of 20 by the clock
      14 times  tick   266  RIDE   no flip: he jumped and landed, and it did not count as that one   (Inward Heelflip, Over the Pool, trick 1 of 3)
       3 times  tick   371  RIDE   no flip: he jumped and landed, and it did not count as that one   (Frontside Shove-It, trick 2 of 3)
       1 times  tick   304  AIR    no flip: he jumped and landed, and it did not count as that one   (Inward Heelflip, Over the Pool, trick 1 of 3)
  71>55>173                    0 of 20 by place, 1 of 20 by the clock
       5 times  tick   931  RIDE   fell: Hit the wall   (Inward Heelflip to Backside 50-50, trick 3 of 3)
       4 times  tick   176  AIR    fell: Came down on the stairs   (360 Flip to Backside Noseslide, trick 1 of 3)
       4 times  tick   529  AIR    no flip: he had not jumped, or not come down   (Hardflip, trick 2 of 3)
  2>1>8                        1 of 20 by place, 0 of 20 by the clock
       5 times  tick   796  RIDE   the line closed   (Pop Shove-It to Backside Boardslide, trick 4 of 5)
       4 times  tick   247  RIDE   no wall: a hop   (Wallride, trick 1 of 5)
       4 times  tick   277  RIDE   no flip: he jumped and landed, and it did not count as that one   (Laser Flip, trick 2 of 5)
what went wrong first in the plays that did not land, over all lines as they are (by place; kind of trick that was due, where he was, what; a play to look at):
    85 times in 22 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "2>1>8" --play 5 (Laser Flip 16, Inward Heelflip, Over the Pool 14, Switch Pop Shove-It 12)
    65 times in 18 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "2>1>8" --play 14 (Frontside Shove-It 18, Switch Frontside Shove-It 10, Heelflip 10)
    42 times in 15 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "3>16>18" --play 10 (Frontside 180 29, Backside 180 8, Switch Backside 180, Off the Terrace 3)
    32 times in 12 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "3>16>18" --play 16 (Frontside 180 21, Switch Backside 180, Off the Terrace 6, Backside 180 3)
    26 times in 11 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "12>15>23" --play 15 (Backside Nosegrind 9, Frontside 50-50 7, Frontside Nosegrind 5)
    24 times in 13 lines  spin                           AIR    fell: Landed sideways   e.g. --key "20>17>193" --play 6 (Frontside 180 10, Frontside 360, Upper Eight 3, Backside 180 Inward Heelflip 3)
    18 times in  5 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock (late)   e.g. --key "3>5>30" --play 12 (Frontside Nosegrind 9, Backside Nosegrind 5, Frontside 50-50 4)
    15 times in  7 lines  flip                           AIR    no flip: he had not jumped, or not come down   e.g. --key "18>14>25" --play 9 (Hardflip 5, Kickflip 4, Laser Flip 3)
    15 times in  2 lines  grind                          RIDE   stumbled: Knocked the hubba   e.g. --key "8>42>43" --play 2 (Frontside 50-50 13, Backside 50-50 2)
    14 times in  6 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "2>1>8" --play 9 (Heelflip to Frontside 50-50 8, Frontside Shove-It to Frontside Nosegrind 2, Pop Shove-It to Backside Boardslide 1)
    12 times in  1 lines  manual                         RIDE   no manual: he landed beside it or on it and did not get to it   e.g. --key "81>181>79" --play 1 (Nose Manual 12)
    11 times in  2 lines  flip                           AIR    fell: Came down on the stairs   e.g. --key "16>17>26" --play 0 (Kickflip, Lower Eight 10, Kickflip, Balcony Sixteen 1)
    11 times in  3 lines  flip                           AIR    fell: Clipped the hubba   e.g. --key "74>76>80>50" --play 2 (Kickflip 10, Hardflip 1)
    11 times in  3 lines  air                            RIDE   no air: he jumped and landed, and it did not count as that one   e.g. --key "69>54>55" --play 1 (Air 7, Ollie 2, Switch Ollie, Headwall Drop 2)
    11 times in  4 lines  grab                           AIR    no grab: he jumped and landed, and it did not count as that one   e.g. --key "184>7>6" --play 16 (Nosegrab, Basin Seventeen 8, Tailgrab 1, Switch Indy 1)
    10 times in  3 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "32>33>37" --play 14 (Frontside 50-50 4, Backside 50-50 3, Backside Nosegrind 2)
what went wrong first in the plays that did not land, over all lines practised (by place; kind of trick that was due, where he was, what; a play to look at):
    63 times in 18 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "2>1>8" --play 0 (Laser Flip 11, Frontside Shove-It 11, Switch Pop Shove-It 9)
    58 times in 19 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "2>1>8" --play 10 (Frontside Shove-It 13, Kickflip 11, Laser Flip 10)
    50 times in 17 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "10>46>10022" --play 12 (Frontside 180 38, Backside 180 8, Switch Backside 180, Off the Terrace 3)
    29 times in 11 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "20>17>193" --play 4 (Frontside 180 18, Backside 180 6, Switch Backside 180, Off the Terrace 5)
    26 times in 12 lines  spin                           AIR    fell: Landed sideways   e.g. --key "3>16>18" --play 16 (Frontside 180 5, Frontside 360, Upper Eight 4, Switch Backside 180, Off the Terrace 4)
    23 times in 12 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "12>15>23" --play 11 (Backside Nosegrind 8, Backside Smith Grind 4, Frontside 50-50 4)
    19 times in  9 lines  flip                           AIR    no flip: he had not jumped, or not come down   e.g. --key "18>14>25" --play 11 (Frontside Shove-It 7, Hardflip 6, Kickflip 4)
    18 times in  8 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock (late)   e.g. --key "3>5>30" --play 3 (Frontside Nosegrind 6, Backside Nosegrind 4, Frontside 50-50 3)
    15 times in  7 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "10>46>10022" --play 0 (Heelflip to Frontside 50-50 5, Heelflip to Frontside Nosegrind 3, Inward Heelflip to Frontside 50-50 2)
    14 times in  1 lines  grind                          RIDE   stumbled: Knocked the hubba   e.g. --key "73>82>27" --play 0 (Frontside 50-50 14)
    13 times in  2 lines  flip                           RIDE   no flip: he locked on something else, or too short   e.g. --key "29>28>44" --play 2 (Frontside Shove-It 8, Hardflip 5)
    13 times in  4 lines  grab                           AIR    no grab: he jumped and landed, and it did not count as that one   e.g. --key "184>7>6" --play 7 (Nosegrab, Basin Seventeen 8, Tailgrab 3, Switch Indy 1)
    13 times in  1 lines  manual                         RIDE   no manual: he landed beside it or on it and did not get to it   e.g. --key "81>181>79" --play 0 (Nose Manual 13)
    10 times in  3 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "32>33>37" --play 13 (Backside 50-50 4, Backside Smith Grind 3, Backside Nosegrind 2)
    10 times in  2 lines  grind                          AIR    no grind: he locked on something else, or too short   e.g. --key "56>62>10027" --play 5 (Backside 5-0 6, Frontside 50-50 4)
     9 times in  7 lines  flip                           AIR    fell: Landed before the catch   e.g. --key "2>1>8" --play 19 (Hardflip 4, Laser Flip 3, Frontside Shove-It 1)
the line closed first in 18 plays: in 12 of them everything before was as on the tape (3 where the tape itself had less than 0.5 s left; e.g. --key "2>1>8" --play 0); in the others something else had come first: another wall instead of that one 2 (e.g. --key "2>1>8" --play 12), another flip or spin into a grind instead of that one 2 (e.g. --key "3>16>18" --play 9), flip instead of flip or spin into a grind 1 (e.g. --key "3>16>18" --play 17), revert instead of spin 1 (e.g. --key "9>189>186>16>17>23>25>22" --play 19)
how near the lines are to closing as they are on their tapes: of 102 waits between two tricks (rolling) the line has less than 0.3 s left in 7, less than 0.5 s in 10, less than 1.0 s in 29
on bars: 244 locks in the shaken plays, 0 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.000 m
what ended the line (by sight): an obstacle was missed 347, the line closed 35, fell: Landed sideways 34, fell: Board still turning 28, fell: Came down on the stairs 27, stumbled: Knocked the hubba 27, stumbled: Knocked the ledge 22, fell: Landed before the catch 21, fell: Caught the hubba 21, stumbled: Knocked the wall 21, fell: Clipped the hubba 20, fell: Hit the wall 15, stumbled: Clipped the ledge 14, fell: Hung up on the ledge 14
what came instead of the first trick that was not the same: another flip or spin into a grind instead of that one 97, air instead of grind 69, slide instead of grind 63, another spin instead of that one 36, another grind instead of that one 36, flip instead of flip or spin into a grind 35, grind instead of slide 34, fell: Landed sideways 32, another flip instead of that one 28, another grab instead of that one 21, flip instead of grind 21, fell: Came down on the stairs 19, fell: Clipped the hubba 18, stumbled: Knocked the ledge 18
most fragile first (by sight, share of the times the trick was landed when all before it was):
  manual                        35.7%  of 42
  flip or spin into a grind     47.2%  of 316
  slide                         55.8%  of 120
  grind                         57.0%  of 549
  spin                          71.9%  of 463
  wall                          77.9%  of 104
  grab                          81.3%  of 198
  flip                          85.9%  of 711
  air                           89.9%  of 178
  revert                       100.0%  of 1
windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong
  LOCK up        before wall                            1     0%   0% 100%   0%   same   0%   0% 100%   0%   early: stumbled: Knocked the ramp 4, late: stumbled: Knocked the ramp 1
  RIGHT down     before revert                          1     0%   0% 100% 100%   same   0%   0% 100% 100%   early: nothing more landed 3
  POP up         before flip or spin into a grind      26    65%  88%  88%  81%   same  42%  69%  58%  50%   early: spin instead of flip or spin into a grind 8, late: flip instead of flip or spin into a grind 6, early: flip instead of flip or spin into a grind 4
  POP up         before wall                            8    88%  88% 100%  62%   same  88%  88% 100%  50%   late: manual instead of wall 2, early: stumbled: Knocked the ramp 2, early: stumbled: Knocked the wall 1
  LOCK down      before manual                          2   100% 100%  50%  50%   same  50%  50%  50%  50%   late: another manual instead of that one 4, early: nothing more landed 1
  POP up         before grab                           10    90%  90%  90%  70%   same  90%  90%  90%  60%   late: another grab instead of that one 5, early: another grab instead of that one 3, late: stumbled: Knocked the ledge 1
  POP up         before flip                           21    86% 100% 100%  76%   same  71%  86%  48%  57%   late: another flip instead of that one 5, early: another flip instead of that one 3, late: nothing more landed 1
  POP up         before slide                           8    75%  88% 100%  88%   same  38%  75%  88%  75%   early: air instead of slide 3, early: fell: Hung up on the ledge 2, late: air instead of slide 1
  POP up         before grind                          41    78%  95%  95%  85%   same  63%  80%  83%  68%   early: air instead of grind 13, late: air instead of grind 9, early: fell: Clipped the block 2
  FLIP down      before flip                           43    81%  91% 100% 100%   same  81%  91% 100% 100%   early: nothing more landed 13, early: fell: Board still turning 3, early: spin instead of flip 2
  FLIP down      before grind                          13    85% 100% 100% 100%   same  77%  92% 100% 100%   early: flip instead of grind 2
  POP down       before flip                           20    90%  95% 100%  95%   same  90%  95% 100%  95%   early: another flip instead of that one 5, late: fell: Board still turning 1
  LEFT down      before spin                           18    94% 100%  94%  94%   same  94% 100%  94%  94%   late: fell: Landed sideways 3, early: stumbled: Knocked the hubba 2, late: fell: Hung up on the ledge 1
  LEFT up        before spin                           18    94%  94% 100%  94%   same  94%  94% 100%  94%   early: fell: Landed sideways 3, late: fell: Hung up on the hubba 1, late: stumbled: Knocked the hubba 1
  FLIP down      before flip or spin into a grind      22    91% 100% 100% 100%   same  77%  86%  91%  91%   early: grind instead of flip or spin into a grind 4, early: flip instead of flip or spin into a grind 1
  LOCK down      before grind                          33    94%  97%  97%  97%   same  94%  97%  97%  97%   late: fell: Board still turning 4, early: fell: Board still turning 3, early: air instead of grind 1
  POP down       before grind                          41    95% 100% 100%  98%   same  88%  93%  93%  93%   late: fell: Clipped the hubba 2, early: fell: Came down on the stairs 1, early: air instead of grind 1
  POP up         before spin                           19    95% 100%  95% 100%   same  79%  89%  79%  89%   late: fell: Landed before the catch 2, early: fell: Clipped the ledge 1, late: fell: Board still turning 1
  LOCK up        before flip                           21   100% 100%  95%  95%   same 100% 100%  95%  95%   late: another flip instead of that one 4
  FLIP up        before flip                           63   100% 100% 100% 100%   same 100% 100% 100% 100%   
  FLIP up        before flip or spin into a grind      14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before flip or spin into a grind      20   100% 100% 100% 100%   same  95%  95% 100% 100%   
  LOCK up        before air                            17   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip or spin into a grind      26   100% 100% 100% 100%   same  96% 100% 100%  92%   
  POP down       before wall                            9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before spin                            9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before spin                           19   100% 100% 100% 100%   same 100% 100% 100% 100%   
  FLIP up        before spin                            9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before slide                           8   100% 100% 100% 100%   same 100%  88%  88%  75%   
  GRAB down      before grab                           15   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB up        before grab                           14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before grab                           10   100% 100% 100% 100%   same 100% 100% 100% 100%   
broke on: Frontside 180 57, Frontside 50-50 51, Backside Nosegrind 37, Backside Smith Grind 36, Frontside Smith Grind 27, Frontside Nosegrind 25, Nose Manual 23, Kickflip 20, Backside 180 to Switch Backside Crooked Grind 19, Backside Crooked Grind 18, Inward Heelflip to Backside Smith Grind 18, Laser Flip to Backside Smith Grind 17
```

## Lines as a person plans them

```
LINES  level 45fea00589  simulation a62be889  programs d033: 16 rounds, 34600 tries, 25.3 hours of skating
only moves that also land 6 times out of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, are kept: 7550 of 12888 (grind 1101 of 3200, flat 1837 of 2108, pad 1041 of 2058, up 1172 of 1717, lip 1078 of 1365, gap 779 of 1228, over 356 of 916, wall 166 of 263, slappy 20 of 33)
  and nothing is counted with less than 1.0 s left of the line's time: 4283 moves came too late for that
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 647
  planned: 43 (10 named in the design and 33 gaps): MORE than planned
  by number of obstacles: 3: 212, 4: 162, 5: 111, 6: 52, 7: 51, 8: 40, 9: 12, 10: 6, 11: 1
  143 begin at a spawn, 504 on a run-up; median length 11.6 s
  longest: 11 obstacles in 31.8 s, worth 36652: The Headrace > Marble One > gap Off the Terrace > Viaduct Pier Two > Pipe Bridge > Viaduct Pier One > Wing Wall > The Weir > Viaduct Pier Three > Undercroft Dip Three > Stoplog Slab West
  worth most: 39440 (10 obstacles, 30.4 s): gap Off the Terrace > East Drain > Outfall South Wall > Viaduct Pier Four > East Draft Hubba East > East Draft Hubba West > The Weir > Viaduct Pier Two > Pipe Bridge > Viaduct Pier One
obstacles landed: 179 of 182; gaps landed: 25 of 25 (by name); different tricks: 1096
moves tried and landed: up 1267 of 8258, grind 3404 of 6885, pad 1313 of 5428, lip 1729 of 4055, flat 2149 of 2936, over 1228 of 1933, gap 1083 of 1920, wall 321 of 550, slappy 29 of 87

never landed (3):
  Arch Bank East                     bank     ways  11 tries   71  up: fell: Hit the wall (16); up: not enough speed for it (14); up: stumbled (12)
  Control Balcony                    ledge    ways   1 tries    0  a way was found, but no try came to it
  Crates                             pad      ways   0 tries    0  the program found no way onto it
landed, but in no line of three (35):
  gap Over the Pool                  gap      landed   14
  gap Headwall Drop                  gap      landed    1
  gap Parapet Drop                   gap      landed   16
  Baffle 5                           ledge    landed  175
  Flip Bucket                        kicker   landed   52
  Levee Bank One                     bank     landed    6
  East Brick Bank                    bank     landed   35
  Arch Bank West                     bank     landed    3
  Arch Bank Middle                   bank     landed    1
  Stoplog Slab East                  pad      landed   72
  Gauge House                        pad      landed   48
  Draft Trench                       bank     landed   22
  Undercroft Dip Two                 bank     landed    6
  Undercroft Passage                 bank     landed    6
  Pallets                            pad      landed   55
  Stoplogs                           ledge    landed   27
  Upper Handrail                     rail     landed   44
  Lower Handrail                     rail     landed   44
  Retaining Bank                     bank     landed   10
  West Pipe Back                     bump     landed   14
  East Pipe Back                     bump     landed   15
  East Headwall                      ledge    landed   70
  Hall East Gable                    wall     landed   19
  Draft Trench West                  quarter  landed    7
  Draft Trench East                  quarter  landed    5
  Marble Two                         ledge    landed   48
  Balcony Hubba                      hubba    landed   29
  Balcony Handrail                   rail     landed   34
  East Wing Wall                     hubba    landed   73
  Terrace Ledge One                  ledge    landed   25
  Terrace Ledge Two                  ledge    landed   40
  Undercroft Bank West               bank     landed    2
  Undercroft Bank East               bank     landed    1
  West Bench                         ledge    landed   30
  The Turnaround                     bank     landed    5

from obstacle to obstacle: 581 different pairs, 2161 times; 79.7% of the times on pairs that take under 3 s on the average; median pair 2.33 s
slow to leave (mean over 3 s, or never under 2 s): 50
  River Parapet 1                    mean 7.2 s, fastest 4.7 s, 4 different next, 5 times
  Rack Wall                          mean 5.5 s, fastest 3.5 s, 5 different next, 5 times
  Outfall East Wall                  mean 5.3 s, fastest 0.7 s, 5 different next, 9 times
  Intake Nose                        mean 5.0 s, fastest 0.0 s, 3 different next, 5 times
  River Parapet 6                    mean 5.0 s, fastest 3.2 s, 3 different next, 6 times
  East Bench                         mean 4.8 s, fastest 1.5 s, 5 different next, 7 times
  East Hubba                         mean 4.8 s, fastest 2.8 s, 2 different next, 2 times
  Levee Bank Five                    mean 4.6 s, fastest 4.6 s, 1 different next, 1 times
  Terrace Ledge One                  mean 4.5 s, fastest 4.5 s, 1 different next, 1 times
  Flip Landing                       mean 4.4 s, fastest 2.3 s, 4 different next, 9 times
  River Parapet 5                    mean 4.3 s, fastest 2.5 s, 2 different next, 3 times
  Basin East Wall                    mean 4.2 s, fastest 0.8 s, 5 different next, 14 times
  River Parapet 2                    mean 4.1 s, fastest 1.9 s, 5 different next, 13 times
  Roll-in                            mean 4.1 s, fastest 4.1 s, 1 different next, 1 times
  Sluice Gates                       mean 4.0 s, fastest 1.5 s, 14 different next, 31 times
  Timber Stack                       mean 3.9 s, fastest 3.8 s, 2 different next, 2 times
  Planter Two                        mean 3.8 s, fastest 0.8 s, 6 different next, 8 times
  Towpath Kerb                       mean 3.7 s, fastest 1.7 s, 3 different next, 5 times
  Basin South-west Corner            mean 3.6 s, fastest 2.3 s, 3 different next, 6 times
  River Parapet 3                    mean 3.6 s, fastest 1.9 s, 4 different next, 5 times
landed three times or more, and nothing ever came after: West Tree Planter (40), West Brick Bank (76), East Brick Bank (35), Upper Handrail (44), Lower Handrail (44), East Pipe Back (15), Generator Plinth (48), Marble Two (48), Balcony Hubba (29), Balcony Wall Hubba (43), Balcony Handrail (34), The Turnaround (5), Undercroft Ledge West (44), Undercroft Ledge East (47), Walk Ramp (26), Baffle 2 (135), Flip Bucket (52), Arch Bank West (3), Stoplog Slab West (58), Stoplog Slab East (72)
only one or two different next ones: The Slip (1 next, 6 times), Baffle 6 (1 next, 6 times), Forecourt Bank West (1 next, 5 times), Levee Bank Four (1 next, 4 times), Baffle 3 (1 next, 3 times), Outfall South Wall (1 next, 3 times), Hall East Gable (1 next, 2 times), East Mouth (1 next, 2 times), West Draft Hubba East (1 next, 2 times), Pool Ramp West (1 next, 2 times), Undercroft Dip Four (1 next, 1 times), East Headwall (1 next, 1 times), Draft Trench East (1 next, 1 times), Corner Parapet (1 next, 1 times), Roll-in (1 next, 1 times), West Drain (1 next, 1 times), Terrace Ledge Three (1 next, 1 times), Gauge House (1 next, 1 times), West Hubba (1 next, 1 times), Levee Bank Three (1 next, 1 times)
```

## Jitter of lines as a person plans them

```
JITTER  39 lines (39 of them cover every obstacle that is in one), as they are on their tapes: 39
every press and release moved by up to 0.1 s on its own, 20 times a line; the line lands = nobody falls or stumbles, all its obstacles in one line
  the middle line lands in 60.0% by place (hands that press when they get there), 40.0% by the clock, steering and balance corrected, 10.0% as on the tape
  of all plays: 56.0%, 42.6%, 22.3%; lines that land in more than half of their plays: 22 of 39 (56%) by place, 15 of 39 (38%) by the clock
  the same tricks by the same names: 37.2%, 30.9%, 15.9%; tricks landed in order before the first that was not: 57.8%, 54.6%, 43.5%
everything shifted together, the line lands: -0.10 s: 51.3%, 35.9%, 17.9%; -0.05 s: 59.0%, 56.4%, 30.8%; +0.05 s: 66.7%, 59.0%, 30.8%; +0.10 s: 56.4%, 56.4%, 25.6%
the same 39 lines practised (every press moved to the middle of its window first), by place: the middle line lands in 70.0%, of all plays 56.4%, 24 of 39 lines in more than half of their plays; same tricks 43.6%; at up to 0.05 s the line lands in 71.0%
the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):
  27>106>94>18                 1 of 20 by place, 0 of 20 by the clock
       4 times  tick  2910  RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock   (Switch Heelflip to Switch Frontside Lipslide, trick 9 of 10)
       2 times  tick  2147  AIR    fell: Board still turning   (Switch Kickflip, trick 6 of 10)
       2 times  tick  2158  AIR    fell: Landed before the catch   (Switch Kickflip, trick 6 of 10)
  10018>41>30                  1 of 20 by place, 0 of 20 by the clock
       4 times  tick   554  AIR    fell: Landed before the catch   (Switch Inward Heelflip, trick 2 of 3)
       3 times  tick   497  AIR    no flip: he had not jumped, or not come down   (Switch Inward Heelflip, trick 2 of 3)
       3 times  tick   504  RIDE   no flip: he jumped and landed, and it did not count as that one   (Switch Inward Heelflip, trick 2 of 3)
  43>37>46                     2 of 20 by place, 1 of 20 by the clock
       6 times  tick  2586  RIDE   no flip: he jumped and landed, and it did not count as that one   (Inward Heelflip, trick 3 of 5)
       4 times  tick  3654  RIDE   no grind: he landed beside it or on it and did not lock   (Frontside Smith Grind, trick 5 of 5)
       3 times  tick  2350  AIR    fell: Landed sideways   (Switch Backside 180, trick 2 of 5)
  29>51>4                      2 of 20 by place, 2 of 20 by the clock
      15 times  tick   927  RIDE   no wall: he landed beside it or on it and did not get to it   (Wallride, trick 4 of 7)
       1 times  tick   594  AIR    fell: Hung up   (360 Flip, trick 3 of 7)
       1 times  tick   922  AIR    no wall: a wall   (Wallride, trick 4 of 7)
  44>56>55>65                  2 of 20 by place, 2 of 20 by the clock
      16 times  tick   890  RIDE   stumbled: Knocked the wall   (Frontside Crooked Grind, trick 4 of 7)
       2 times  tick  1278  RIDE   the line closed   (Indy, trick 5 of 7)
  67>5>30                      2 of 20 by place, 2 of 20 by the clock
       8 times  tick  1291  RIDE   no flip: he jumped and landed, and it did not count as that one   (Kickflip, trick 6 of 6)
       6 times  tick   809  RIDE   stumbled: Knocked the ledge   (Heelflip, trick 4 of 6)
       1 times  tick   764  RIDE   no grind: he landed beside it or on it and did not lock (late)   (Frontside Nosegrind, trick 3 of 6)
  58>64>62                     3 of 20 by place, 4 of 20 by the clock
       6 times  tick   520  RIDE   stumbled: Knocked the ramp   (Frontside Shove-It, trick 3 of 6)
       2 times  tick   524  RIDE   stumbled: Knocked the wall   (Frontside Shove-It, trick 3 of 6)
       2 times  tick   888  RIDE   no grind: he landed beside it or on it and did not lock   (Backside Crooked Grind, trick 4 of 6)
  106>26>14                    4 of 20 by place, 0 of 20 by the clock
       4 times  tick   815  RIDE   the line closed   (Kickflip, trick 2 of 7)
       4 times  tick  1328  RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock   (Pop Shove-It to Backside Feeble Grind, trick 3 of 7)
       3 times  tick  1334  AIR    no flip or spin into a grind: he had not jumped, or not come down   (Pop Shove-It to Backside Feeble Grind, trick 3 of 7)
  117>8>190>7>12               4 of 20 by place, 2 of 20 by the clock
       4 times  tick  1061  RIDE   no grind: he landed beside it or on it and did not lock   (Switch Backside Nosegrind, trick 5 of 10)
       2 times  tick  1782  RIDE   stumbled: Knocked the wall   (Switch Stalefish, trick 9 of 10)
       1 times  tick   723  AIR    fell: Landed sideways   (Frontside 180, trick 4 of 10)
  43>41>30>42                  5 of 20 by place, 2 of 20 by the clock
       4 times  tick  1502  RIDE   no grind: he landed beside it or on it and did not lock (wide)   (Backside 5-0, trick 6 of 6)
       3 times  tick   803  RIDE   no flip: he locked on something else, or too short   (Switch Pop Shove-It, trick 3 of 6)
       3 times  tick  1556  RIDE   stumbled: Knocked the steps   (Backside 5-0, trick 6 of 6)
what went wrong first in the plays that did not land, over all lines as they are (by place; kind of trick that was due, where he was, what; a play to look at):
    26 times in  7 lines  flip                           AIR    fell: Landed before the catch   e.g. --key "10>13>19>3" --play 7 (Inward Heelflip 10, Laser Flip 6, Switch Inward Heelflip 4)
    23 times in  6 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "117>8>190>7>12" --play 11 (Kickflip 8, Inward Heelflip 6, Switch Inward Heelflip 4)
    18 times in  2 lines  grind                          RIDE   stumbled: Knocked the wall   e.g. --key "58>64>62" --play 15 (Frontside Crooked Grind 16, Backside Crooked Grind 2)
    17 times in  7 lines  spin                           AIR    fell: Landed sideways   e.g. --key "5>16>17" --play 3 (Frontside 180 7, Switch Backside 180 5, Switch Frontside 360, Lower Eight 3)
    16 times in  2 lines  wall                           RIDE   no wall: he landed beside it or on it and did not get to it   e.g. --key "6>2>8" --play 19 (Wallride 15, Wallride to Fakie 1)
    15 times in  6 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "117>8>190" --play 0 (Switch Backside Nosegrind 8, Frontside Smith Grind 4, Backside Crooked Grind 2)
    15 times in  7 lines  flip                           AIR    fell: Board still turning   e.g. --key "27>106>94>18" --play 6 (Switch Laser Flip 6, Switch Kickflip 2, Laser Flip 2)
    15 times in  3 lines  flip                           RIDE   stumbled: Knocked the wall   e.g. --key "23>62>10027" --play 1 (Switch Hardflip 10, Frontside Shove-It 5)
    13 times in  4 lines  flip                           RIDE   stumbled: Knocked the ledge   e.g. --key "117>8>190" --play 9 (Heelflip 7, Switch Inward Heelflip 4, Switch Laser Flip 2)
    10 times in  4 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "10018>41>28" --play 4 (Switch Inward Heelflip 6, Switch Pop Shove-It 3, Switch Laser Flip 1)
     9 times in  3 lines  flip or spin into a grind      RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock   e.g. --key "106>26>14" --play 3 (Pop Shove-It to Backside Feeble Grind 4, Switch Heelflip to Switch Frontside Lipslide 4, Frontside 180 to Switch Backside 50-50 1)
     9 times in  4 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "106>26>14" --play 12 (Pop Shove-It to Backside Feeble Grind 3, Pop Shove-It to Frontside Smith Grind 3, Switch Heelflip to Switch Frontside Lipslide 2)
     8 times in  2 lines  flip                           AIR    no flip: he had not jumped, or not come down   e.g. --key "10018>41>30" --play 2 (Hardflip 5, Switch Inward Heelflip 3)
     7 times in  3 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "40>43>37" --play 2 (360 Flip 4, Switch 360 Flip 3)
     6 times in  2 lines  flip                           RIDE   stumbled: Knocked the block   e.g. --key "106>26>14" --play 7 (Laser Flip 5, Kickflip 1)
     6 times in  1 lines  flip                           RIDE   stumbled: Knocked the ramp   e.g. --key "58>64>62" --play 1 (Frontside Shove-It 6)
what went wrong first in the plays that did not land, over all lines practised (by place; kind of trick that was due, where he was, what; a play to look at):
    22 times in  7 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "27>106>94>18" --play 6 (Switch Inward Heelflip 14, Switch Hardflip 3, Switch Kickflip 2)
    18 times in  7 lines  flip                           AIR    fell: Landed before the catch   e.g. --key "10>13>19>3" --play 8 (Inward Heelflip 9, Switch Inward Heelflip 3, Switch Kickflip 2)
    18 times in  3 lines  flip                           RIDE   stumbled: Knocked the ledge   e.g. --key "117>8>190" --play 0 (Heelflip 11, Switch Inward Heelflip 6, Switch Laser Flip 1)
    17 times in  1 lines  wall                           RIDE   no wall: he landed beside it or on it and did not get to it   e.g. --key "29>51>4" --play 1 (Wallride 17)
    15 times in  7 lines  spin                           AIR    fell: Landed sideways   e.g. --key "5>16>17" --play 1 (Frontside 180 6, Switch Backside 180 4, Switch Frontside 360, Lower Eight 3)
    13 times in  4 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "10018>41>28" --play 8 (Inward Heelflip 6, Kickflip 5, Switch Inward Heelflip 1)
    11 times in  3 lines  flip                           AIR    no flip: he had not jumped, or not come down   e.g. --key "10018>41>30" --play 2 (Hardflip 5, Switch Inward Heelflip 4, Switch Hardflip 2)
     9 times in  5 lines  grind                          RIDE   no grind: he landed beside it or on it and did not lock   e.g. --key "117>8>190" --play 2 (Switch Backside Nosegrind 7, Frontside Smith Grind 1, Frontside Crooked Grind 1)
     9 times in  3 lines  grind                          RIDE   stumbled: Knocked the wall   e.g. --key "117>8>190>7>12" --play 13 (Frontside Crooked Grind 7, Switch Backside Nosegrind 1, Backside Crooked Grind 1)
     9 times in  3 lines  flip                           RIDE   stumbled: Knocked the wall   e.g. --key "23>62>10027" --play 0 (Switch Hardflip 7, Frontside Shove-It 2)
     9 times in  5 lines  flip                           AIR    fell: Board still turning   e.g. --key "23>62>10027" --play 3 (Switch Inward Heelflip 3, Switch Laser Flip 3, Frontside Shove-It 1)
     9 times in  3 lines  flip                           AIR    stumbled: Clipped the hubba   e.g. --key "10018>41>28" --play 1 (Hardflip 6, Switch Inward Heelflip 3)
     7 times in  1 lines  revert                         RIDE   stumbled: Knocked the post   e.g. --key "185>8>31" --play 1 (Revert 7)
     7 times in  1 lines  flip                           RIDE   stumbled: Knocked the ramp   e.g. --key "58>64>62" --play 0 (Frontside Shove-It 7)
     6 times in  2 lines  flip or spin into a grind      RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock   e.g. --key "106>26>14" --play 7 (Pop Shove-It to Backside Feeble Grind 3, Switch Heelflip to Switch Frontside Lipslide 3)
     6 times in  3 lines  flip                           RIDE   stumbled: Knocked the hubba   e.g. --key "10018>41>28" --play 0 (Switch Inward Heelflip 4, Hardflip 2)
the line closed first in 12 plays: in 10 of them everything before was as on the tape (0 where the tape itself had less than 0.5 s left; e.g. --key "106>26>14" --play 0); in the others something else had come first: another flip instead of that one 2 (e.g. --key "27>106>94>18" --play 19)
how near the lines are to closing as they are on their tapes: of 123 waits between two tricks (rolling) the line has less than 0.3 s left in 0, less than 0.5 s in 0, less than 1.0 s in 0
on bars: 175 locks in the shaken plays, 0 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.000 m
what ended the line (by sight): an obstacle was missed 87, stumbled: Knocked the wall 49, the line closed 41, fell: Landed before the catch 32, fell: Board still turning 23, fell: Landed sideways 18, stumbled: Knocked the ledge 15, stumbled: Knocked the hubba 14, stumbled: Knocked the block 11, stumbled: Knocked the ramp 7, fell: Caught the ledge 6, stumbled: Knocked the post 5, fell: Hung up on the rail 4, stumbled: Clipped the hubba 4
what came instead of the first trick that was not the same: another flip instead of that one 50, another flip or spin into a grind instead of that one 41, another grind instead of that one 41, stumbled: Knocked the wall 29, flip instead of revert 28, fell: Landed before the catch 26, another manual instead of that one 21, fell: Board still turning 19, flip instead of flip or spin into a grind 19, air instead of grind 16, air instead of wall 15, another grab instead of that one 15, fell: Landed sideways 13, flip instead of manual 12
most fragile first (by sight, share of the times the trick was landed when all before it was):
  revert                        45.6%  of 68
  flip or spin into a grind     55.7%  of 174
  manual                        61.7%  of 154
  grind                         63.5%  of 277
  wall                          80.6%  of 108
  slide                         87.0%  of 131
  flip                          87.3%  of 893
  grab                          90.3%  of 289
  spin                          92.6%  of 366
  air                           95.4%  of 216
windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong
  LOCK up        before grind                           4    75% 100%  75%  75%   same  75% 100%  75%  75%   late: nothing more landed 3, early: nothing more landed 1
  LEFT down      before revert                          2    50%  50% 100% 100%   same  50%  50% 100% 100%   early: nothing more landed 3
  POP up         before grind                          17    94% 100%  88%  88%   same  71%  94%  82%  71%   late: air instead of grind 3, late: nothing more landed 3, late: manual instead of grind 2
  FLIP down      before flip                           59    85%  95% 100% 100%   same  85%  93%  98% 100%   early: nothing more landed 14, early: fell: Board still turning 4, early: stumbled: Knocked the block 2
  FLIP down      before spin                           13    92%  92% 100% 100%   same  92%  92% 100% 100%   early: nothing more landed 2, early: fell: Board still turning 1
  LOCK down      before grind                          16   100% 100% 100%  94%   same 100% 100% 100%  94%   late: air instead of grind 1
  POP up         before flip                           19   100% 100% 100%  95%   same  95%  89%  37%  84%   late: fell: Landed before the catch 1, late: stumbled: Knocked the block 1
  POP up         before flip or spin into a grind      21   100% 100% 100%  95%   same  76%  95%  81%  71%   late: flip instead of flip or spin into a grind 1
  FLIP up        before flip                           66   100% 100% 100% 100%   same 100% 100% 100% 100%   
  FLIP up        before spin                           14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before flip or spin into a grind      14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before flip                           13   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip or spin into a grind      21   100% 100% 100% 100%   same 100% 100%  95% 100%   
  POP down       before grind                          17   100% 100% 100% 100%   same 100% 100% 100% 100%   
  FLIP down      before flip or spin into a grind      12   100% 100% 100% 100%   same  67%  67%  92%  92%   
  FLIP up        before flip or spin into a grind       9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before air                            12   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before wall                            9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB down      before grab                           19   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB up        before grab                           19   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip                           19   100% 100%  95% 100%   same 100% 100%  95% 100%   late: fell: Landed before the catch 2
  POP down       before grab                           17   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before grab                           17   100% 100% 100% 100%   same  88%  94% 100%  35%   late: another grab instead of that one 1
  LEFT down      before spin                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LEFT up        before spin                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before manual                          8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before spin                           13   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before spin                           13   100% 100%  92% 100%   same  92%  92%  77%  85%   late: flip instead of spin 2
  POP down       before air                            10   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before air                            10   100% 100% 100% 100%   same 100% 100% 100% 100%   
broke on: Revert 37, Nose Manual 32, Manual 27, Frontside Nosegrind 23, Inward Heelflip 21, Switch Inward Heelflip 20, Switch Backside Nosegrind 18, Wallride 18, Backside Crooked Grind 18, Pop Shove-It to Backside Feeble Grind 17, Frontside Crooked Grind 15, Laser Flip 13
```

## Bots

```
CHEAP SCORES  level 45fea00589  simulation a62be889  programs 5312: 2518 whole runs of two minutes, and 1113 bred ones
a good varied run: 24083 (the middle run of the one who skates round, misses 8 in 100 moves, with the best time to bank)
  banks at x0 (never on purpose): 18 runs, middle 22755, best 60789
  banks at x4: 20 runs, middle 17685, best 29692
  banks at x6: 20 runs, middle 18824, best 32694
  banks at x9: 19 runs, middle 24083, best 44323
  all the varied runs together: 77, middle 19836; of every other kind 15 runs or more (slappies 15)
  never misses: 18 runs, middle 23811, best 48538
the line bot (the best lines of the search, then skated on): 48 runs, middle 98244, best 222213; the best line among them 219816
ends his lines with a stumble on purpose, else skates round and never misses: 47 runs, middle 15715 (who rolls on until the line banks: 23811), best 33914, 4 stumbles a run: does not pay
players with poor timing, who crouch near a thing and let go anywhere near a thing, no holders (judged like everybody): poor timing 48 runs, middle 949 (4% of a good varied run), best 4288; poor timing, flicking 47 runs, middle 8633 (36% of a good varied run), best 27977
players of little skill, the middle run of all their places (not the best of them) beside the varied middle (19836): poor timing, flicking 8633 (44%, 47 runs at 18 places), linker 8104 (41%, 47 runs at 36 places), POP and LOCK held, at things, flicking 3064 (15%, 47 runs at 18 places), POP and LOCK held, flicking 2286 (12%, 48 runs at 18 places), POP and LOCK held, at things 1597 (8%, 48 runs at 18 places), seeker 1540 (8%, 48 runs at 18 places), mash 1276 (6%, 47 runs at 18 places), mash slowly 1242 (6%, 48 runs at 18 places), mash pop and flip 1048 (5%, 47 runs at 18 places), poor timing 949 (5%, 48 runs at 18 places), POP and LOCK held 882 (4%, 47 runs at 18 places), taps and a flick 734 (4%, 48 runs at 36 places), mash turns and grabs 670 (3%, 47 runs at 18 places), POP held, at things 402 (2%, 47 runs at 18 places), LOCK along an edge, hopping 376 (2%, 30 runs at 10 places), POP held 286 (1%, 48 runs at 18 places), mash with LOCK held 251 (1%, 48 runs at 18 places), mash fast 189 (1%, 48 runs at 18 places), pump 177 (1%, 47 runs at 47 places), LOCK along an edge 145 (1%, 30 runs at 10 places), taps of LOCK 122 (1%, 47 runs at 36 places), LOCK held 121 (1%, 47 runs at 18 places), POP never let go 5 (0%, 47 runs at 18 places), stand 0 (0%, 47 runs at 18 places), taps of turns 0 (0%, 48 runs at 36 places), idle 0 (0%, 47 runs at 18 places)
more than the best line of the search pays (219816): in one line nobody; in a whole run nobody
in the water for a quarter of a second or more: 0 runs; most falls in a run: 73 (mash fast|0|2)
runs that left the map: 0; stood up where nobody can: 5, e.g. over one thing|5|2 at [60.41, -0.5, -26.74]; most speed and height together: good for 8.83 m (LOCK held)
after the horn: at most 3551 points (line bot at run-up of gap Headwall Drop); furthest carried by a fall 37.5 m (LOCK along an edge, hopping); fastest anybody went 11.9 m/s (poor timing, flicking); runs that did not end: 0

over 40% of the line bot's middle run (98244): by their best run 0; by a tenth of their runs 0; by their middle run 0
kind                                runs     best    tenth   middle     best  tenth middle  falls        its dearest line   (%: of the line bot's middle run)
line bot                              48   222213   202941    98244     226%   207%   100%    0.8        219816: x24 in 95.7 s (2296 a second), 37 tricks, 47% grinds, 37% air off an obstacle, 16% plain ground, 0% manuals; Switch Inward Heelflip to Switch Frontside Smith Grind 747, Backside 180 to Switch Frontside Crooked Grind 683, Switch Hardflip to Switch Backside Crooked Grind 566 [line bot|0|0]
varied                                95    60789    35735    20705      62%    36%    21%    1.8        42432: x12 in 48.7 s (871 a second), 24 tricks, 53% air off an obstacle, 19% plain ground, 15% grinds, 8% gaps, 6% manuals; Switch 360 Flip 337, Switch Frontside Shove-It, Over the Weir 294, Switch Inward Heelflip 276 [varied|33|0]
stumble to bank                       47    33914    26141    15715      35%    27%    16%    1.6        12775: x5 in 22.5 s (567 a second), 10 tricks, 41% grinds, 39% air off an obstacle, 21% plain ground; Laser Flip to Backside Boardslide 535, Hardflip to Frontside Smith Grind 505, Backside 180 Laser Flip 456 [stumble to bank|7|0]
within 12 m                           48    32807    21929     9631      33%    22%    10%    2.8        19576: x8 in 32.6 s (600 a second), 16 tricks, 47% air off an obstacle, 29% plain ground, 22% grinds, 2% manuals; Switch Heelflip to Switch Backside 5-0 415, Switch Inward Heelflip 415, Switch 360 Flip 240 [within 12 m|12|2]
poor timing, flicking                 47    27977    22936     8633      28%    23%     9%    2.3        21024: x9 in 31.5 s (667 a second), 19 tricks, 43% air off an obstacle, 31% plain ground, 24% grinds, 2% manuals; Hardflip to Backside Tailslide 564, 360 Flip 270, Inward Heelflip 247 [poor timing, flicking|2|0]
linker                                47    26923    20319     8104      27%    21%     8%    2.1        21076: x11 in 37.2 s (566 a second), 15 tricks, 63% air off an obstacle, 18% gaps, 13% grinds, 5% manuals; Kickflip, Off the Forecourt 354, Kickflip, Upper Eight 332, Kickflip 239 [linker|2|1]
two obstacles, everything             30    23239    16855     6021      24%    17%     6%    1.8        9447: x3 in 32.3 s (292 a second), 12 tricks, 68% air off an obstacle, 22% plain ground, 10% grinds; Switch Laser Flip 695, Switch Frontside 360 338, Switch Hardflip to Switch Backside Nosegrind 304 [two obstacles, everything|1|0]
POP and LOCK held, at things, flic    47    21255     8927     3064      22%     9%     3%    2.3        13871: x7 in 52.7 s (263 a second), 20 tricks, 51% grinds, 40% air off an obstacle, 6% manuals, 4% wallrides; Switch Backside 50-50 903, Hardflip 303, Frontside Boardslide 287 [POP and LOCK held, at things, flicking|3|1]
pump                                  47    21050     5638      177      21%     6%     0%    0.5        16632: x7 in 43.4 s (383 a second), 14 tricks, 100% air off an obstacle; Air 342, Air 294, Air 198 [pump|0|0]
three obstacles, everything           30    18961    12639     6983      19%    13%     7%    2.2        10044: x4 in 33.2 s (302 a second), 10 tricks, 48% air off an obstacle, 24% grinds, 15% gaps, 13% plain ground; Switch Backside Crooked Grind 597, Switch Frontside 180, Spout Gap 371, Switch Melon 285 [three obstacles, everything|1|1]
tiny pops                             47    17969    13443     6307      18%    14%     6%    2.6        13302: x6 in 20.8 s (639 a second), 6 tricks, 100% air off an obstacle; Kickflip 583, 360 Flip 472, Frontside Shove-It 417 [tiny pops|1|1]
one obstacle, everything              30    16491    12492     3530      17%    13%     4%    2.7        7810: x5 in 27.2 s (287 a second), 11 tricks, 87% air off an obstacle, 12% plain ground, 2% manuals; Heelflip 406, Laser Flip 296, Frontside 360 185 [one obstacle, everything|4|1]
tiny grinds                           47    14915     9063     4165      15%     9%     4%    2.1        12606: x11 in 38.3 s (329 a second), 15 tricks, 36% plain ground, 28% grinds, 26% gaps, 10% air off an obstacle; Off the Terrace 296, Switch Laser Flip 288, Kickflip 130 [tiny grinds|9|1]
taps and a flick                      48    11446     1893      734      12%     2%     1%    0.4        11046: x6 in 44.9 s (246 a second), 29 tricks, 88% air off an obstacle, 12% plain ground; Kickflip 282, Kickflip 208, Ollie 122 [taps and a flick|6|0]
bred: grind on Basin Hubba North,      3    10949    10949     4667      11%    11%     5%    0.0        4950: x3 in 19.1 s (259 a second), 10 tricks, 52% grinds, 20% air off an obstacle, 16% plain ground, 11% manuals; Inward Heelflip to Backside Boardslide 577, Switch Hardflip 324, Inward Heelflip to Backside Lipslide 290 [0|2|2]
POP and LOCK held, flicking           48    10714     6555     2286      11%     7%     2%    2.2        6630: x5 in 19.6 s (338 a second), 8 tricks, 47% air off an obstacle, 42% grinds, 7% gaps, 5% manuals; Backside 50-50 344, Hardflip 222, Rock to Fakie 207 [POP and LOCK held, flicking|7|2]
bred: grind on Pit One, out: end       3    10627    10627     8503      11%    11%     9%    0.0        3090: x3 in 20.7 s (149 a second), 3 tricks, 66% grinds, 34% air off an obstacle; Inward Heelflip to Frontside Lipslide 623, Inward Heelflip 352, Inward Heelflip to Backside Smith Grind 55 [0|2|1]
POP and LOCK held, at things          48     7882     4875     1597       8%     5%     2%    0.9        3660: x4 in 20.6 s (177 a second), 5 tricks, 83% grinds, 15% manuals, 2% air off an obstacle; Rock to Fakie 318, Frontside Crooked Grind 241, Backside Smith Grind 201 [POP and LOCK held, at things|7|0]
bred: grind on Pipe Bridge, out: e     3     6707     6707     6076       7%     7%     6%    1.0        3802: x2 in 17.1 s (222 a second), 7 tricks, 43% grinds, 33% air off an obstacle, 25% plain ground; Switch Laser Flip 620, Inward Heelflip to Backside 50-50 504, Switch Inward Heelflip to Switch Frontside 50-50 308 [1|2|1]
two ramps                             30     6607     5885     1298       7%     6%     1%    1.9        2228: x2 in 18.7 s (119 a second), 6 tricks, 100% air off an obstacle; Indy 387, Heelflip 203, Kickflip 170 [two ramps|1|2]
POP and LOCK held                     47     6336     4754      882       6%     5%     1%    1.2        4164: x4 in 17.1 s (243 a second), 7 tricks, 30% grinds, 29% manuals, 20% wallrides, 14% gaps, 6% air off an obstacle; Rock to Fakie 318, Wallride 207, Flip Gap 147 [POP and LOCK held|12|2]
bred: grind on Basin Hubba North,      3     5967     5967     4738       6%     6%     5%    3.0        3476: x2 in 22.0 s (158 a second), 9 tricks, 47% grinds, 28% air off an obstacle, 17% plain ground, 8% manuals; Inward Heelflip to Backside Lipslide 488, Switch Hardflip 379, Switch Inward Heelflip to Switch Frontside Lipslide 330 [0|2|2]
taps of LOCK                          47     5698     2006      122       6%     2%     0%    3.8        3276: x4 in 11.3 s (289 a second), 1 tricks, 100% grinds; Switch Frontside Lipslide 819 [taps of LOCK|6|0]
bred: nollie 6 + grind on Training     3     5657     5657     5497       6%     6%     6%    0.0        1640: x2 in 13.1 s (125 a second), 7 tricks, 57% plain ground, 33% grinds, 10% air off an obstacle; Switch Laser Flip 202, Frontside 180 to Switch Frontside Nosegrind 143, Switch Backside 180 to Backside Nosegrind 130 [0|2|0]
bred: nollie 6 + flip 0 + grind on     3     5531     5531     4673       6%     6%     5%    1.0        1644: x2 in 6.3 s (260 a second), 5 tricks, 41% air off an obstacle, 38% plain ground, 22% grinds; Hardflip 314, Hardflip 230, Frontside 50-50 180 [0|2|0]
bred: grind on Terrace Ledge Two,      3     5505     5505     4347       6%     6%     4%    0.0        2550: x4 in 10.9 s (233 a second), 10 tricks, 58% grinds, 23% plain ground, 13% air off an obstacle, 6% manuals; Backside Smith Grind 290, Heelflip to Backside Smith Grind 265, Inward Heelflip 230 [0|2|1]
bred: grind on Pipe Bridge, out: p     3     5322     5322     4908       5%     5%     5%    0.0        1402: x2 in 12.9 s (108 a second), 3 tricks, 57% air off an obstacle, 22% grinds, 20% plain ground; Switch Laser Flip 401, Switch Inward Heelflip to Switch Frontside 5-0 156, Laser Flip 144 [1|2|1]
two ramps, reverts and manuals        30     5319     4171     1345       5%     4%     1%    1.2        3010: x2 in 18.4 s (163 a second), 9 tricks, 71% air off an obstacle, 20% plain ground, 9% manuals; Switch Frontside 360 476, Heelflip 417, Switch Laser Flip 288 [two ramps, reverts and manuals|9|0]
one edge                              30     5084     2549      917       5%     3%     1%    3.7        2034: x2 in 18.6 s (109 a second), 4 tricks, 86% grinds, 14% plain ground; Backside 50-50 559, Frontside 50-50 314, Heelflip 130 [one edge|9|1]
bred: nollie 5 + grind on Basin So     3     5003     5003     4013       5%     5%     4%    0.0        1520: x2 in 9.3 s (163 a second), 2 tricks, 86% grinds, 14% plain ground; Switch Backside Nosegrind 651, Switch Laser Flip 109 [1|2|1]
mash slowly                           48     4847     2503     1242       5%     3%     1%    0.9        1610: x2 in 10.9 s (147 a second), 10 tricks, 82% air off an obstacle, 11% plain ground, 7% manuals; Backside 180 Inward Heelflip 317, Double Pop Shove-It 177, Frontside Shove-It 117 [mash slowly|6|0]
bred: flip 7 + up on Basin North-e     3     4727     4727     4110       5%     5%     4%    1.0        3456: x3 in 16.0 s (216 a second), 8 tricks, 53% plain ground, 31% air off an obstacle, 16% manuals; Switch Inward Heelflip 276, Switch Heelflip 237, Switch Inward Heelflip 193 [1|2|2]
one edge, one grind                   30     4385     1459      604       4%     1%     1%    3.6        2034: x2 in 18.6 s (109 a second), 4 tricks, 86% grinds, 14% plain ground; Backside 50-50 559, Frontside 50-50 314, Heelflip 130 [one edge, one grind|9|1]
poor timing                           48     4288     2642      949       4%     3%     1%    1.5        2640: x3 in 17.3 s (152 a second), 7 tricks, 76% grinds, 17% wallrides, 6% manuals, 1% plain ground; Backside 50-50 298, Backside 50-50 211, Frontside 50-50 158 [poor timing|2|1]
flips and turns, slowly               48     4164     3413     2799       4%     3%     3%    0.3        743: x1 in 13.1 s (56 a second), 4 tricks, 100% plain ground; Switch Frontside Heelflip 271, Backside Flip 238, Backside Bigspin 132 [flips and turns, slowly|20|0]
bred: nollie 6 + lip on Viaduct Pi     3     4012     4012     3759       4%     4%     4%    2.0        920: x3 in 10.3 s (89 a second), 8 tricks, 64% air off an obstacle, 18% grinds, 18% plain ground; Hardflip 295, Axle Stall 112, 360 Flip 65 [0|2|0]
mash                                  47     3921     2032     1276       4%     2%     1%    3.8        2460: x3 in 7.2 s (341 a second), 7 tricks, 76% air off an obstacle, 24% plain ground; Fakie Double Pop Shove-It 197, Frontside 180 Inward Heelflip 159, Backside Heelflip 139 [mash|4|2]
bred: grind on Terrace Ledge Two,      3     3851     3851     3418       4%     4%     3%    1.0        1731: x3 in 5.5 s (314 a second), 6 tricks, 70% grinds, 17% air off an obstacle, 9% manuals, 4% plain ground; Backside 50-50 234, Pop Shove-It to Backside 50-50 172, Pop Shove-It 98 [0|2|1]
bred: nollie 5 + up on Basin South     3     3712     3712     1764       4%     4%     2%    3.0        1112: x2 in 6.6 s (168 a second), 3 tricks, 95% air off an obstacle, 5% plain ground; Laser Flip 306, Laser Flip 220, Laser Flip 30 [1|2|1]
one quarter, tricks                   30     3648     2859     2027       4%     3%     2%    2.3        1546: x1 in 23.5 s (65 a second), 8 tricks, 90% air off an obstacle, 10% plain ground; Switch Laser Flip Transfer 417, Backside 360 348, Mute 200 [one quarter, tricks|0|1]
bred: up on Viaduct Pier Four pop      3     3436     3436     2637       3%     3%     3%    3.0        1460: x2 in 6.4 s (228 a second), 2 tricks, 100% air off an obstacle; Switch Inward Heelflip 487, Switch Kickflip 243 [1|2|0]
bred: grind on Basin Hubba North,      3     3376     3376     2228       3%     3%     2%    0.0        2127: x3 in 9.3 s (228 a second), 4 tricks, 56% air off an obstacle, 26% grinds, 17% manuals; Switch Hardflip 399, Backside Lipslide 188, Manual 76 [0|2|2]
seeker                                48     3351     2454     1540       3%     2%     2%    3.8        2004: x2 in 12.3 s (162 a second), 3 tricks, 57% gaps, 43% air off an obstacle; Air Transfer 429, Spout Gap 316, Off the Terrace 257 [seeker|15|0]
bred: flip 5 + grind on The Elbow,     3     3346     3346     1696       3%     3%     2%    1.0        2240: x2 in 11.2 s (200 a second), 5 tricks, 41% grinds, 34% gaps, 25% plain ground; Heelflip to Backside Smith Grind 460, Laser Flip, Elbow to the Steps 380, Laser Flip 168 [1|2|0]
bred: spin + flip 5 + grind on Baf     3     3316     3316     2735       3%     3%     3%    4.0        1476: x3 in 9.3 s (158 a second), 6 tricks, 66% air off an obstacle, 34% plain ground; Switch Laser Flip 156, Switch Laser Flip 125, Frontside Shove-It 102 [1|2|0]
bred: pad on Terrace Ledge Two + f     3     3293     3293     1722       3%     3%     2%    5.0        1762: x2 in 12.3 s (143 a second), 5 tricks, 32% gaps, 31% plain ground, 20% air off an obstacle, 17% grinds; Switch Ollie, Off the Terrace 280, Switch Inward Heelflip 180, Switch Laser Flip 158 [1|2|0]
bred: nose 1.7 s + nollie 6 + grin     3     3217     3217     2790       3%     3%     3%    0.0        1352: x2 in 19.5 s (69 a second), 8 tricks, 64% plain ground, 25% grinds, 12% manuals; Hardflip 161, Switch Backside Lipslide 123, Hardflip 104 [0|2|2]
bred: grind on Basin North-east Co     3     3158     3158     2062       3%     3%     2%    1.0        1029: x3 in 5.6 s (183 a second), 4 tricks, 43% manuals, 35% plain ground, 22% air off an obstacle; Frontside Shove-It 120, Manual 85, Frontside Shove-It 75 [1|2|2]
mash pop and flip                     47     3118     2196     1048       3%     2%     1%   30.1        2028: x3 in 8.7 s (233 a second), 9 tricks, 57% air off an obstacle, 43% plain ground; Switch Hardflip 221, Switch 360 Flip 213, Switch Frontside Shove-It 67 [mash pop and flip|6|1]
fall on purpose                       47     3034     2150      857       3%     2%     1%   13.6        1974: x3 in 7.5 s (263 a second), 4 tricks, 100% air off an obstacle; Switch 360 Flip 304, Inward Heelflip 273, Kickflip 67 [fall on purpose|0|0]
one quarter, stalls                   30     2974     2333     1421       3%     2%     1%    2.2        854: x1 in 19.3 s (44 a second), 8 tricks, 42% plain ground, 40% grinds, 18% air off an obstacle; Inward Heelflip 230, Frontside Nosegrind 171, Heelflip 130 [one quarter, stalls|4|0]
one block, on and off                 24     2505     2483     1878       3%     3%     2%    3.5        1323: x1 in 13.9 s (95 a second), 6 tricks, 66% grinds, 34% plain ground; 360 Flip to Frontside 50-50 406, Laser Flip to Frontside 50-50 266, Inward Heelflip 230 [one block, on and off|1|0]
over one thing                        24     2402     2111     1127       2%     2%     1%    3.0        634: x2 in 7.5 s (84 a second), 2 tricks, 84% gaps, 16% air off an obstacle; Switch Ollie, Off the Terrace 268, Switch Pop Shove-It 49 [over one thing|1|1]
bred: flatland 2 + lip on Viaduct      3     2346     2346     2270       2%     2%     2%    1.0        1380: x2 in 8.1 s (170 a second), 4 tricks, 42% air off an obstacle, 31% plain ground, 27% grinds; 360 Flip 233, 360 Flip 216, Rock to Fakie 186 [0|2|0]
bad landings                          18     2316     1764      763       2%     2%     1%    0.1        549: x1 in 6.5 s (84 a second), 4 tricks, 54% air off an obstacle, 46% plain ground; Switch Laser Flip 295, Switch Inward Heelflip 152, Switch Kickflip 62 [bad landings|4|0]
flip and revert                       18     2201     2201     1112       2%     2%     1%    0.2        515: x1 in 9.7 s (53 a second), 8 tricks, 100% plain ground; Kickflip 130, Switch Heelflip 94, Switch Laser Flip 78 [flip and revert|2|2]
LOCK along an edge, hopping           30     2197      844      376       2%     1%     0%    3.2        1198: x2 in 12.3 s (97 a second), 11 tricks, 52% grinds, 36% wallrides, 10% air off an obstacle, 2% plain ground; Wallride 139, Switch Ollie to Switch Frontside 50-50 83, Wallride 78 [LOCK along an edge, hopping|1|1]
nollies                               18     2121     2121     1238       2%     2%     1%    0.0        669: x1 in 6.1 s (109 a second), 3 tricks, 100% plain ground; Laser Flip 301, Hardflip 230, Inward Heelflip 138 [nollies|0|0]
wallrides                             24     1873     1080      529       2%     1%     1%    3.2        1432: x2 in 14.7 s (97 a second), 6 tricks, 54% wallrides, 34% plain ground, 13% air off an obstacle; Wallride 240, Laser Flip 240, Frontside Shove-It 92 [wallrides|3|2]
mash turns and grabs                  47     1822      908      670       2%     1%     1%    0.2        1532: x2 in 11.9 s (128 a second), 12 tricks, 61% air off an obstacle, 39% plain ground; Switch Backside 180 Tailgrab 212, Indy 184, Crail 103 [mash turns and grabs|8|1]
one edge, short                       30     1720     1162      656       2%     1%     1%    3.2        568: x2 in 3.7 s (153 a second), 2 tricks, 83% gaps, 17% grinds; Drop, Haul Road Drop 235, Backside 5-0 49 [one edge, short|8|0]
one gap                               48     1702     1120      233       2%     1%     0%    4.2        814: x1 in 4.7 s (173 a second), 1 tricks, 100% gaps; Switch 360 Flip, Spout Gap 814 [one gap|15|1]
all flips                             18     1644     1644      693       2%     2%     1%    0.2        418: x1 in 5.1 s (81 a second), 5 tricks, 100% plain ground; 360 Flip 130, Laser Flip 96, Frontside Shove-It 84 [all flips|0|0]
bred: grind on Basin North-east Co     3     1619     1619     1229       2%     2%     1%    0.0        830: x2 in 14.6 s (56 a second), 4 tricks, 64% plain ground, 30% grinds, 6% air off an obstacle; Hardflip 230, Backside Smith Grind 124, Switch Backside 180 35 [1|2|2]
bred: flip 7 + up on Basin North-e     3     1491     1491     1394       2%     2%     1%    2.0        368: x1 in 6.1 s (60 a second), 2 tricks, 100% plain ground; Inward Heelflip 230, Inward Heelflip 138 [1|2|2]
mash with LOCK held                   48     1426      957      251       1%     1%     0%    0.3        1414: x2 in 24.6 s (57 a second), 11 tricks, 58% grinds, 39% air off an obstacle, 3% plain ground; Frontside Smith Grind 169, Frontside Smith Grind 116, Ollie 108 [mash with LOCK held|1|2]
relock                                30     1380      633      380       1%     1%     0%    4.0        1026: x3 in 9.9 s (103 a second), 8 tricks, 97% grinds, 3% plain ground; Frontside 50-50 87, Frontside 50-50 59, Frontside 50-50 59 [relock|9|2]
flips                                 47     1370     1109      799       1%     1%     1%    0.1        652: x1 in 4.0 s (163 a second), 8 tricks, 100% plain ground; Laser Flip 240, Laser Flip 144, Laser Flip 96 [flips|45|0]
one bank                              24     1285      889      281       1%     1%     0%    5.8        602: x1 in 3.8 s (158 a second), 1 tricks, 100% air off an obstacle; Switch 360 Flip 602 [one bank|1|2]
bred: grind on Pit One, out: flip      3     1283     1283     1165       1%     1%     1%    4.0        518: x2 in 5.0 s (103 a second), 2 tricks, 61% air off an obstacle, 39% grinds; Kickflip 158, Frontside Lipslide 101 [0|2|1]
flatland                              18     1229     1118      585       1%     1%     1%    0.1        430: x1 in 9.3 s (46 a second), 5 tricks, 89% air off an obstacle, 11% manuals; Switch Hardflip 383, Manual 14, Manual 13 [flatland|1|1]
one pad, manuals                      24     1188      689      195       1%     1%     0%    4.5        568: x1 in 8.5 s (66 a second), 1 tricks, 100% grinds; Backside 50-50 568 [one pad, manuals|3|1]
mash fast                             48     1164      686      189       1%     1%     0%   65.6        793: x1 in 3.9 s (203 a second), 8 tricks, 100% plain ground; Fakie 360 Flip 302, Switch Laser Flip 173, Switch Laser Flip 86 [mash fast|11|0]
POP held, at things                   47     1150      880      402       1%     1%     0%    1.1        700: x2 in 19.8 s (35 a second), 5 tricks, 100% air off an obstacle; Switch Air 139, Switch Air 93, Ollie 53 [POP held, at things|11|1]
POP held                              48     1119      870      286       1%     1%     0%    1.4        924: x2 in 13.1 s (70 a second), 3 tricks, 100% air off an obstacle; Air Transfer 261, Switch Air 183, Ollie 18 [POP held|9|1]
LOCK held                             47     1088      398      121       1%     0%     0%    8.3        654: x2 in 9.8 s (66 a second), 4 tricks, 58% wallrides, 42% manuals; Wallride 190, Manual 67, Manual 36 [LOCK held|17|1]
slappies                              15     1002      487      260       1%     0%     0%    4.1        514: x2 in 6.9 s (74 a second), 2 tricks, 83% air off an obstacle, 17% grinds; Switch Ollie, Upper Eight 214, Switch Frontside Noseslide 43 [slappies|0|0]
switch flips                          18      978      978      741       1%     1%     1%    0.0        355: x1 in 4.1 s (86 a second), 6 tricks, 100% plain ground; Switch Heelflip 94, Backside 180 70, Switch Pop Shove-It 53 [switch flips|3|1]
spins                                 18      899      899      691       1%     1%     1%    0.0        301: x1 in 16.5 s (18 a second), 14 tricks, 100% plain ground; Backside 180 70, Switch Backside 180 50, Switch Backside 180 34 [spins|2|0]
horn                                  45      692      560      164       1%     1%     0%    0.2        692: x1 in 4.3 s (160 a second), 1 tricks, 100% grinds; Backside Crooked Grind 692 [horn|9|1]
long manual                           18      536      505      382       1%     1%     0%    0.3        277: x1 in 15.7 s (17 a second), 3 tricks, 100% manuals; Manual 140, Manual 74, Manual 63 [long manual|4|2]
LOCK along an edge                    30      439      256      145       0%     0%     0%    4.1        312: x1 in 5.1 s (61 a second), 1 tricks, 100% grinds; Switch Frontside Crooked Grind 312 [LOCK along an edge|3|0]
nose manuals                          18      298      293      187       0%     0%     0%    0.2        207: x1 in 8.2 s (25 a second), 7 tricks, 100% manuals; Manual 73, Nose Manual 31, Nose Manual 28 [nose manuals|2|2]
one quarter, airs                     30      263       65       12       0%     0%     0%    3.2        221: x1 in 3.0 s (73 a second), 1 tricks, 100% air off an obstacle; Ollie 221 [one quarter, airs|7|1]
manuals                               18      246      223      158       0%     0%     0%    0.2        151: x1 in 4.4 s (34 a second), 4 tricks, 100% manuals; Manual 74, Manual 33, Manual 28 [manuals|2|1]
slides                                18      138      138       51       0%     0%     0%    0.5        50: x1 in 6.9 s (7 a second), 3 tricks, 100% plain ground; Powerslide 29, Powerslide 11, Powerslide 10 [slides|2|0]
POP never let go                      47      127       34        5       0%     0%     0%    0.3        127: x1 in 3.0 s (42 a second), 1 tricks, 100% gaps; Switch Ollie, Balcony Drop 127 [POP never let go|7|0]
reverts                               18      107       94        0       0%     0%     0%    0.0        47: x1 in 3.0 s (15 a second), 2 tricks, 74% air off an obstacle, 26% plain ground; Switch Ollie 35, Revert 12 [reverts|4|0]
hops over one thing                   24      100       93       10       0%     0%     0%    4.8        83: x1 in 3.0 s (27 a second), 1 tricks, 100% air off an obstacle; Switch Ollie 83 [hops over one thing|3|1]
ollies                                18       74       66       22       0%     0%     0%    0.1        45: x1 in 7.5 s (6 a second), 2 tricks, 100% air off an obstacle; Ollie 34, Ollie 11 [ollies|4|1]
taps of turns                         48       20        0        0       0%     0%     0%    2.0        15: x1 in 1.5 s (10 a second), 2 tricks, 100% plain ground; Powerslide 17, Revert 12 [taps of turns|2|0]
stand                                 47        0        0        0       0%     0%     0%    0.0        
idle                                  47        0        0        0       0%     0%     0%    1.6        

over 40% of a good varied run with one or two things, or in one place: 9
bot (its best place, middle run)    skill   points  share  lines   runs  kinds  spots radius  where; what it was made of   (skill: 0 nothing gone for or timed, 1 goes for things, no timing, 2 one kind of thing, trained, 3 looks ahead; share: of the good varied run; lines: of the line bot's middle run)
linker                              3     26923   112%    27%     47      4     26   44.4  EXPLOIT  West door; 50-50 11030 (x9), Manual 1290 (x9), Nose Manual 630 (x2)
poor timing, flicking               1     25197   105%    26%     47     11     11   20.5  EXPLOIT  Basin rim; 360 Flip 5459 (x7), 50-50 2821 (x2), Hardflip 3652 (x4)
pump                                1     21050    87%    21%     47      1      8   12.0  EXPLOIT  Gauge Pool; Air 20910 (x31), Ollie 140 (x1)
within 12 m                         3     18842    78%    19%     48     14     11   24.2  EXPLOIT  24 obstacles round East Draft Hubba East; 360 Flip 4013 (x4), Hardflip 2866 (x2), Inward Heelflip 2270 (x2)
two obstacles, everything           3     17479    73%    18%     30     12      6   11.6  EXPLOIT  Pit One and Pit One Spout; 360 Flip 1685 (x3), Hardflip 1428 (x2), Inward Heelflip 1835 (x4)
one obstacle, everything            3     15427    64%    16%     30     14      5    9.0  EXPLOIT  Pit One; 360 Flip 2098 (x5), Hardflip 1590 (x3), Indy 2266 (x2)
three obstacles, everything         3     12662    53%    13%     30     13      7   11.8  EXPLOIT  Gate Pier and Basin Hip and East Mouth; 360 Flip 650 (x2), Hardflip 1480 (x3), Heelflip 967 (x4)
taps and a flick                    0     11446    48%    12%     48      2     12   38.1  EXPLOIT  Basin rim; Kickflip 6365 (x27), Ollie 5081 (x23)
tiny pops                           2     11182    46%    11%     47      4      8   51.6  EXPLOIT  Head of the fish ladder; 360 Flip 1371 (x1), Hardflip 3021 (x3), Inward Heelflip 4278 (x2)
tiny grinds                         2      8993    37%     9%     47      6     16   47.9  Head of the steps; 360 Flip 1080 (x1), 50-50 2978 (x17), Kickflip 741 (x3)
POP and LOCK held, at things, flic  1      8927    37%     9%     47      7      7   16.2  Basin rim; 50-50 425 (x2), Hardflip 1138 (x2), Inward Heelflip 648 (x2)
bred: grind on Pit One, out: end    -      8503    35%     9%      3      3      1    8.7  ; Inward Heelflip 1194 (x2), Inward Heelflip to Boardslide 2625 (x4), Inward Heelflip to Lipslide 4066 (x4)
POP and LOCK held, flicking         0      7124    30%     7%     48      8     10   36.0  Basin floor; 360 Flip 788 (x1), Axle Stall 1460 (x1), Hardflip 797 (x2)
POP and LOCK held, at things        1      6529    27%     7%     48      5      7   17.6  Basin floor; 50-50 486 (x1), Axle Stall 198 (x1), Boardslide 393 (x2)
bred: grind on Pipe Bridge, out: e  -      6076    25%     6%      3      5      2   14.5  ; 360 Flip 518 (x1), Inward Heelflip to 50-50 2686 (x11), Kickflip 406 (x2)
two ramps                           2      5885    24%     6%     30     11      2   12.8  Viaduct Pier One and The Elbow; 360 910 (x2), Hardflip 460 (x1), Heelflip 950 (x4)
bred: nollie 6 + grind on Training  -      5497    23%     6%      3      3      4   15.5  ; 180 50 (x1), 180 to 50-50 209 (x3), 180 to Crooked Grind 989 (x7)
bred: grind on Pipe Bridge, out: p  -      4908    20%     5%      3      5      2   13.2  ; 360 Flip 518 (x1), Hardflip 276 (x1), Heelflip 410 (x2)
two ramps, reverts and manuals      2      4858    20%     5%     30     10      2   16.0  Basin South-east Corner and Gate Pier; 360 615 (x3), Heelflip 720 (x1), Indy 540 (x1)
one edge                            2      4771    20%     5%     30      7      1   19.0  River Parapet 5; 50-50 2130 (x4), Inward Heelflip 357 (x2), Laser Flip 480 (x1)
bred: grind on Basin Hubba North,   -      4738    20%     5%      3      6      5   30.1  ; Hardflip 1235 (x6), Inward Heelflip to Boardslide 1370 (x2), Inward Heelflip to Lipslide 432 (x1)
bred: nollie 6 + flip 0 + grind on  -      4673    19%     5%      3      4      3   16.7  ; 50-50 149 (x2), Crooked Grind 948 (x8), Hardflip 2037 (x15)
bred: grind on Basin Hubba North,   -      4667    19%     5%      3      7      8   13.1  ; Hardflip 2980 (x6), Heelflip 970 (x2), Inward Heelflip to Boardslide 2047 (x2)
bred: grind on Terrace Ledge Two,   -      4347    18%     4%      3      4      3   15.1  ; Heelflip to 5-0 1252 (x4), Heelflip to 50-50 504 (x1), Heelflip to Smith Grind 2576 (x7)
flips and turns, slowly             2      4164    17%     4%     48      7      1   18.4  Head of the steps; 180 360 Flip 600 (x2), 180 Hardflip 447 (x2), 180 Inward Heelflip 659 (x2)
bred: flip 7 + up on Basin North-e  -      4110    17%     4%      3      3      2   13.6  ; Heelflip 410 (x4), Inward Heelflip 1257 (x21), Laser Flip 173 (x1)
bred: nollie 5 + grind on Basin So  -      4013    17%     4%      3      3      2   13.5  ; Laser Flip 1808 (x10), Nosegrind 1302 (x1), Ollie to Nosegrind 903 (x2)
bred: nollie 6 + lip on Viaduct Pi  -      3759    16%     4%      3      4      8   21.0  ; 360 Flip 1416 (x17), 50-50 96 (x1), Axle Stall 439 (x3)
bred: grind on Terrace Ledge Two,   -      3418    14%     3%      3      3      6   17.4  ; 180 742 (x1), Heelflip to 50-50 2632 (x8), Manual 319 (x6)
one edge, one grind                 2      3363    14%     3%     30      1      1   21.7  River Parapet 5; 360 Flip 64 (x1), 50-50 3106 (x10), Hardflip 118 (x2)
one quarter, tricks                 2      2865    12%     3%     30     11      2   18.4  Pit One; 360 556 (x2), Heelflip 281 (x1), Kickflip 317 (x2)
bred: nose 1.7 s + nollie 6 + grin  -      2790    12%     3%      3      5      6   14.4  ; Boardslide 478 (x4), Crooked Grind 93 (x1), Hardflip 2159 (x14)
bred: spin + flip 5 + grind on Baf  -      2735    11%     3%      3      5      6   20.2  ; 180 482 (x10), Inward Heelflip 424 (x2), Kickflip 126 (x1)
bred: up on Viaduct Pier Four pop   -      2637    11%     3%      3      3      2   18.4  ; Heelflip 184 (x1), Inward Heelflip 2373 (x10), Kickflip 500 (x2)
taps of LOCK                        0      2607    11%     3%     47      3      4   26.7  Basin rim; 50-50 1902 (x3), Boardslide 410 (x1), Lipslide 175 (x1)
one block, on and off               2      2492    10%     3%     24      9      1   18.2  Planter One; 360 Flip 316 (x4), Hardflip 279 (x3), Inward Heelflip 402 (x4)
poor timing                         1      2377    10%     2%     48      4      7   38.4  Basin rim; 50-50 898 (x2), Manual 102 (x1), Ollie 212 (x4)
one quarter, stalls                 2      2333    10%     2%     30     12      1    8.0  Gauge Pool; 5-0 174 (x3), Crooked Grind 255 (x3), Heelflip 167 (x2)
seeker                              3      2305    10%     2%     48      3     14   39.7  Control balcony; 50-50 347 (x1), Air 31 (x1), Balcony Sixteen 285 (x1)
over one thing                      2      2276     9%     2%     24      7      2   16.3  The Weir; 360 Flip 350 (x3), Hardflip 340 (x3), Kickflip 458 (x4)
mash slowly                         0      2272     9%     2%     48     12      3    4.1  Turbine hall; 180 173 (x7), 180 Double Kickflip 128 (x3), Flip 413 (x9)
bred: flatland 2 + lip on Viaduct   -      2270     9%     2%      3      4      4   31.9  ; 360 Flip 1638 (x20), 50-50 275 (x5), Lipslide 54 (x1)
bred: grind on Basin Hubba North,   -      2228     9%     2%      3      4      7   13.0  ; Boardslide 485 (x5), Hardflip 632 (x1), Lipslide 305 (x4)
flip and revert                     2      2201     9%     2%     18      7      0   16.9  Head of the steps; 360 Flip 306 (x3), Heelflip 273 (x3), Inward Heelflip 469 (x2)
nollies                             2      2121     9%     2%     18      7      0   14.3  Head of the steps; 360 Flip 318 (x4), Hardflip 352 (x4), Heelflip 202 (x4)
bred: grind on Basin North-east Co  -      2062     9%     2%      3      3      6   16.8  ; 5-0 65 (x1), Kickflip 104 (x1), Manual 525 (x5)
mash pop and flip                   0      1921     8%     2%     47      6      5   20.6  Outfall; 360 Flip 362 (x3), Hardflip 281 (x5), Inward Heelflip 375 (x5)
bred: nollie 5 + up on Basin South  -      1764     7%     2%      3      1      5   17.5  ; Air 71 (x2), Laser Flip 1673 (x21), Ollie 20 (x1)
bred: pad on Terrace Ledge Two + f  -      1722     7%     2%      3      4      3   26.8  ; 50-50 462 (x1), Inward Heelflip 414 (x2), Kickflip to 5-0 354 (x2)
bred: flip 5 + grind on The Elbow,  -      1696     7%     2%      3      2      3   26.6  ; Heelflip to 5-0 1050 (x1), Laser Flip 1543 (x13), Ollie 42 (x2)
fall on purpose                     2      1695     7%     2%     47      6      3   14.8  Turbine hall; 360 Flip 436 (x2), Hardflip 370 (x1), Heelflip 164 (x2)
all flips                           2      1644     7%     2%     18      7      0   13.2  Head of the steps; 360 Flip 305 (x4), Hardflip 185 (x4), Inward Heelflip 211 (x4)
POP and LOCK held                   0      1435     6%     1%     47      5      8   18.5  Foot of the towpath; Air 609 (x1), Manual 327 (x4), Ollie 505 (x8)
mash                                0      1427     6%     1%     47     22      2    4.1  Head of the steps; 180 Inward Heelflip 461 (x4), 180 Laser Flip 72 (x3), 180 Method 78 (x1)
bred: flip 7 + up on Basin North-e  -      1394     6%     1%      3      2      4   19.8  ; 50-50 228 (x2), Inward Heelflip 1199 (x22), Ollie 75 (x1)
flips                               2      1370     6%     1%     47      1      2   17.7  West door; 360 Flip 1335 (x34), Ollie 35 (x1)
mash with LOCK held                 0      1349     6%     1%     48      4      6   17.4  Head of the steps; Lower Eight 110 (x1), Nollie 22 (x1), Ollie 543 (x7)
one gap                             2      1328     6%     1%     48      2      2   21.6  gap Over the Pool; Ollie 684 (x5), Over the Pool 644 (x3)
bred: grind on Basin North-east Co  -      1229     5%     1%      3      5      6   18.0  ; 180 389 (x11), 5-0 268 (x2), 50-50 69 (x1)
one edge, short                     2      1192     5%     1%     30      9      1   11.5  Training Wall; 360 Flip 216 (x1), 50-50 263 (x6), Crooked Grind 140 (x3)
wallrides                           2      1169     5%     1%     24      4      2   13.9  Walk Ledge North; Heelflip 130 (x1), Kickflip 130 (x1), Laser Flip 240 (x1)
bred: grind on Pit One, out: flip   -      1165     5%     1%      3      3      3   21.7  ; Boardslide 266 (x8), Kickflip 563 (x8), Lipslide 225 (x2)
flatland                            2      1104     5%     1%     18      5      2   20.9  Terrace; Hardflip 276 (x2), Kickflip 78 (x1), Laser Flip 360 (x1)
bad landings                        2      1059     4%     1%     18      8      2   15.2  Terrace; 360 Flip 155 (x5), Hardflip 126 (x5), Heelflip 130 (x5)
mash turns and grabs                0      1050     4%     1%     47     11      2    2.0  Basin rim; 180 Indy Nosegrab 280 (x2), 180 Nosegrab 68 (x1), Indy 130 (x12)
POP held, at things                 1       999     4%     1%     47      1      5   22.6  Channel west; Air 968 (x5), Ollie 50 (x2)
switch flips                        2       978     4%     1%     18      8      0   13.6  Head of the steps; 180 128 (x5), 360 Flip 104 (x3), Hardflip 125 (x4)
spins                               2       899     4%     1%     18      1      0   11.2  Forecourt; 180 909 (x73)
POP held                            0       891     4%     1%     48      2      3   14.9  Basin floor; Air 777 (x4), Ollie 114 (x2)
one bank                            2       889     4%     1%     24      3      2   19.9  Spillway Chute; 360 Flip 496 (x1), Kickflip 181 (x1), Ollie 20 (x1)
relock                              2       799     3%     1%     30      2      2   24.1  River Parapet 5; 50-50 655 (x10), Ollie 24 (x1), Smith Grind 120 (x1)
one pad, manuals                    2       783     3%     1%     24      4      1   20.4  Number Three; 50-50 416 (x2), Nose Manual 102 (x3), Nosegrind 333 (x1)
mash fast                           0       686     3%     1%     48      7      0   62.3  Foot of the haul road; 360 Flip 62 (x2), Hardflip 184 (x2), Heelflip 58 (x1)
horn                                2       664     3%     1%     45      1      1   15.6  Training Wall; Boardslide 664 (x1)
LOCK along an edge, hopping         1       472     2%     0%     30      3      5   20.0  Haul Parapet Middle; 50-50 339 (x7), Ollie 101 (x6), Wallride 132 (x1)
long manual                         2       439     2%     0%     18      1      2   22.6  West door; Manual 404 (x7), Ollie 35 (x1)
slappies                            2       412     2%     0%     15      3      2   18.7  The Weighbridge; Crooked Grind 62 (x1), Manual 37 (x1), Noseslide 351 (x10)
LOCK along an edge                  1       353     1%     0%     30      3      2   14.3  Pool Wall East; Manual 180 (x6), Ollie 45 (x1), Wallride 137 (x1)
nose manuals                        2       249     1%     0%     18      2      1   14.7  West door; Manual 147 (x7), Nose Manual 112 (x6)
LOCK held                           0       244     1%     0%     47      2      1   38.9  Headworks; Manual 113 (x3), Wallride 160 (x1)
manuals                             2       208     1%     0%     18      1      1   14.7  West door; Manual 218 (x11)
slides                              2       138     1%     0%     18      2      2   15.3  Turbine hall; Ollie 111 (x7), Powerslide 38 (x2)
one quarter, airs                   2       102     0%     0%     30      1      1    8.3  Gauge Pool; Ollie 102 (x4)
reverts                             2        94     0%     0%     18      2      2   16.8  Terrace; Ollie 82 (x3), Revert 12 (x1)
ollies                              2        58     0%     0%     18      1      3   17.1  Terrace; Ollie 58 (x5)
hops over one thing                 2        35     0%     0%     24      1      1   18.8  Wing Wall; Ollie 35 (x1)
POP never let go                    0        31     0%     0%     47      1      1    0.3  Control balcony; Ollie 62 (x1)
taps of turns                       0        20     0%     0%     48      2      0   26.6  Head of the steps; Powerslide 27 (x2), Revert 12 (x1)
stand                               0         0     0%     0%     47      0      0    0.0  Foot of the haul road; 
idle                                0         0     0%     0%     47      0      0   21.9  Forecourt; 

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
  skill 0  POP never let go, POP held, POP and LOCK held, POP and LOCK held, flicking: POP held down, steers about at random
  skill 0  mash, mash fast, mash pop and flip, mash with LOCK held, mash turns and grabs, mash slowly: random buttons, goes for nothing
  skill 0  taps and a flick, taps of LOCK, taps of turns: PUSH held, taps at a beat, steers at random (every other run at things)
  skill 0  stand, idle, LOCK held: does nothing (LOCK held: that and rolling)
  skill 2  horn: trained hands, one thing timed at the end of the clock
  skill 2  fall on purpose: trained hands, flicks on plain ground, and falls on purpose
  skill 2  ollies, flips, all flips, spins, nollies, switch flips, reverts, slides, manuals, nose manuals, long manual, flatland, bad landings, flip and revert, flips and turns, slowly: trained hands on plain ground, tried until it comes off
  skill 2  one edge, one edge, one grind, one edge, short, relock, slappies, tiny grinds, one quarter, airs, one quarter, tricks, one quarter, stalls, two ramps, two ramps, reverts and manuals, wallrides, one gap, one bank, one pad, manuals, over one thing, hops over one thing, one block, on and off, tiny pops: trained hands, one kind of thing, tried until it comes off

what would stop them:
  linker: a wheel lifted for a moment, or the same one trick at every place, should not keep a line open nor make it longer
  poor timing, flicking: a jump anywhere near a thing that clears it all the same should be worth less than one that is timed
  pump: airs on a ramp that has been ridden should wear to nothing
  within 12 m: obstacles that have been ridden wear in later lines too, until something new is ridden
  two obstacles, everything: obstacles that have been ridden wear in later lines too, until something new is ridden
  one obstacle, everything: the same obstacle again should wear to nothing whatever is done on it
  three obstacles, everything: obstacles that have been ridden wear in later lines too, until something new is ridden
  taps and a flick: a tap of POP should not keep a line open
  tiny pops: a jump from a slope should have to be worth something before the slope has its place in the line
```

## Outs

```
OFF THE MAP, UNDER WATER  in the skating of C and D: never, or C and D have not been run
```

## Ways out

```
WAYS OUT  level 45fea00589: at the highest speed that could be had anywhere (pumped in the pipes, pumped elsewhere, pushed on the highest ground, less friction on the straight way) somebody got out at 27 places
somebody in the 587.7 hours of skating of C and D had what it takes within 7 m of where it begins: 1 of 27 places  (needs, most: speed and height together, as metres)
  HAD     at (67.7, 8.9, 17.1) from (63.2, 0.8, 16.3): needs 6.79 m (10.8 m/s there), the most anybody had: 7.09 m  x80 mash
  not had at (-52.2, 8.5, 28.6) from (-45.6, 0.5, 27.9): needs 7.10 m (11.4 m/s there), the most anybody had: 6.76 m  x30 over
  not had at (47.7, 9.8, -53.8) from (46.7, 9.8, -52.8): needs 9.85 m (1.0 m/s there), the most anybody had: 9.40 m; begins 4.8 m over ground that can be rolled to  x16 neutral
  not had at (-49.9, 10.6, -50.6) from (-50.0, 5.7, -44.6): needs 10.23 m (9.4 m/s there), the most anybody had: 9.65 m  x8 mash
  not had at (18.3, 11.3, -55.7) from (18.1, 3.2, -45.2): needs 10.30 m (11.8 m/s there), the most anybody had: 9.42 m  x45 over
  not had at (28.9, 11.5, -55.7) from (22.7, 3.9, -49.1): needs 10.35 m (11.2 m/s there), the most anybody had: 9.38 m  x44 over
  not had at (23.1, 11.1, -55.7) from (22.1, 4.3, -47.3): needs 10.53 m (11.1 m/s there), the most anybody had: 9.37 m  x16 over
  not had at (43.9, 9.9, -55.7) from (46.7, 9.8, -52.8): needs 10.57 m (3.9 m/s there), the most anybody had: 9.40 m; begins 4.8 m over ground that can be rolled to  x3 over
  not had at (34.2, 11.0, -55.6) from (39.0, 3.1, -46.1): needs 10.96 m (12.4 m/s there), the most anybody had: 9.31 m  x20 over
  not had at (14.2, 10.7, -55.6) from (17.7, 3.8, -45.7): needs 11.17 m (12.0 m/s there), the most anybody had: 9.42 m  x12 over
  not had at (67.6, 7.4, 12.3) from (59.6, 1.6, 17.9): needs 9.52 m (12.4 m/s there), the most anybody had: 7.20 m  x7 mash
  not had at (38.6, 10.6, -55.7) from (39.5, 3.2, -44.1): needs 11.90 m (13.0 m/s there), the most anybody had: 9.55 m  x8 over
  not had at (56.8, 9.4, -52.9) from (60.8, 5.6, -46.8): needs 11.85 m (11.1 m/s there), the most anybody had: 9.41 m  x1 over
  not had at (67.6, 9.6, -46.8) from (60.2, 5.6, -46.8): needs 11.87 m (11.1 m/s there), the most anybody had: 9.41 m  x4 neutral
  not had at (1.6, 9.6, -55.7) from (0.8, 4.9, -45.3): needs 12.56 m (12.2 m/s there), the most anybody had: 10.02 m  x5 over
  not had at (67.6, 7.4, 31.3) from (54.5, 2.7, 33.0): needs 10.85 m (12.7 m/s there), the most anybody had: 8.29 m  x2 over
  not had at (67.7, 7.4, 25.1) from (57.3, 2.8, 31.7): needs 10.84 m (12.6 m/s there), the most anybody had: 8.17 m  x4 over
  not had at (7.1, 9.6, -55.7) from (19.0, 2.8, -45.0): needs 12.82 m (14.0 m/s there), the most anybody had: 9.42 m  x1 over
  not had at (67.7, 7.4, 8.1) from (59.0, 1.0, 18.4): needs 11.01 m (14.0 m/s there), the most anybody had: 7.35 m  x2 over
  not had at (-1.2, 14.7, -51.0) from (-0.4, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 10.02 m; begins 10.0 m over ground that can be rolled to  x2 neutral
  not had at (-0.4, 15.0, -55.5) from (-0.4, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 10.02 m; begins 10.0 m over ground that can be rolled to  x1 neutral
  not had at (-6.1, 14.7, -51.0) from (-5.2, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 10.00 m; begins 9.4 m over ground that can be rolled to  x32 neutral
  not had at (-27.5, 14.7, -51.0) from (-26.6, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.63 m; begins 7.5 m over ground that can be rolled to  x30 neutral
  not had at (-23.1, 14.6, -51.1) from (-24.0, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.63 m; begins 7.5 m over ground that can be rolled to  x12 neutral
  not had at (-17.0, 14.6, -51.0) from (-16.1, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.54 m; begins 7.5 m over ground that can be rolled to  x32 neutral
  not had at (-34.9, 14.7, -51.0) from (-34.1, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.54 m; begins 10.0 m over ground that can be rolled to  x21 neutral
  not had at (-11.9, 14.7, -51.0) from (-12.8, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.52 m; begins 7.5 m over ground that can be rolled to  x11 neutral
```

## Wild

```
WILD PLAYERS  level 45fea00589  sim a62be889  programs fc11
200 of 200 runs, 400 minutes, 2877639 ticks; they were over 9366 of the 9558 square metres that have a floor (98.0%)
ticks: AIR 1398088, RIDE 1232761, GRIND 50886, WALL 11252, BAIL 184652; at 30 pictures a second 926760, 60 pictures a second 957068, 120 pictures a second 993811
what they did: pop 20543, land 17805, lock 1312, wall 370, bail 2523, respawn 2440, respawn far 157, fell again 179
what went wrong: put back: not free to stand 1; told, not judged: went through: 1.6 m 6
  put back: not free to stand    1 times in 1 runs   at [7.21, 3.35, -16.039]  e.g. run 106 tick 0, RIDE>RIDE, v [2.914, 0.0, -0.711] up [0.0, 1.0, 0.0], 30 pictures, not free to stand
  went through: 1.6 m            6 times in 3 runs  terrace/Undercroft wall at [46.965, 0.4, 8.297]  e.g. run 47 tick 993, RIDE>RIDE, v [-5.478, 0.0, -1.631] up [0.0, 1.0, 0.0], 60 pictures
  (one again: show_wild.gd -- --file work/prove/<..>/wild_<..>.jsonl --run N --event K)

LOCK AT EVERY WALL  programs dffa: 19728 runs (along 7593, at 7625, from the ground 4510, in a slot 1924) at 7330 of 22777 upright square metres, 203 of them in front of something less than 1.8 m off, 2355629 ticks
got on: plant 3395, ride 2898; left by: blocked 180, end 1013, ground 594, plant 2547, pop 1941
left out: higher than anybody gets 2394, no floor to come from 146, no room to come from 2160, nobody gets there 10814, over nothing 1679, over the border from high up 4, too narrow for a board 69
what went wrong: went through: head 2
  went through: head              2  plaza/Tree                         at 1, at, in a slot 1  e.g. from [-10.558, 7.901, -26.981] at [-1.026, 1.162, -1.949], let go, tick 31, in plaza/Tree
  (one again: prove_walls.gd -- --show work/prove/<..>/walls_<..>.jsonl --match "check|object")

STANDING STILL  programs 3395: 300 places (corner 90, kerb foot 30, kerb top 30, open 30, wall 120) of 300, 0 not found; stood 298, got away 298; 30: 100, 60: 100, 120: 100 frames a second
turned 720 degrees both ways on the spot, the least of it 3; moved off it at most 0.42 m; told: cannot turn right round 8
what went wrong: cannot turn on the spot 23, did not come to stand 2
  cannot turn on the spot         9  kerb foot  30 fps 5, 60 fps 2, 120 fps 2  e.g. place 66, 30 frames, turn 1
  cannot turn on the spot         7  corner     30 fps 3, 60 fps 3, 120 fps 1  e.g. place 4, 60 frames, turn 1
  cannot turn on the spot         7  wall       30 fps 2, 60 fps 4, 120 fps 1  e.g. place 78, 30 frames, turn 1
  did not come to stand           1  kerb foot  120 fps 1  e.g. place 86, 120 frames, brake
  did not come to stand           1  kerb top   60 fps 1  e.g. place 67, 60 frames, brake
  (one again: prove_stand.gd -- --show work/prove/<..>/stand_<..>.jsonl --match "check|kind")
```
