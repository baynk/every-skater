# Proving programs: what they found

commit a52026f7 (sim and score as committed, level as committed) frozen 2026-11-29 16:46. Level `45fea00589`, simulation `c3a424e0`, merged 2026-11-29 21:03 by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/45fea00589_c3a424e0/`); rerun with `tools/prove/run_all.sh`.

## At a glance

| | | |
|---|---|---|
| no surface can be passed through | **NOT met** | 1092170 runs (120 fps 137621, 30 fps 97028, hands still (any fps) 857521): through board 1, through drawn body 7, through drawn board 132, below 11, inside 4; 34696 of 47608 patches reached |
| nobody is stuck or held fast | **NOT met** | stuck 8, hang 1, held up 34 |
| nothing is done that nobody asked for | **NOT met** | went up a kerb 5 |
| nothing stops, turns or holds down anybody who cannot see why | **NOT met** | turned at once 122, turned in passing 226, stopped 432, swallowed lip 3, lost the ground 425 |
| what is seen is solid, and what is solid is seen | **met** | solid and not drawn: nothing (0 things); drawn and not solid: nothing (0 things); 258 lines to grind, more than 2.5 cm from their picture: nothing |
| every edge that should grind does | **met** | 258 edges: good 257, sometimes 1 |
| locks on from nearby, at a believable angle, and holds | **NOT met** | drawn apart|fishladder/Towpath Kerb|AIR>AIR 5, locked from further than its wood reaches 2, a lean that was asked for did not come 1, moved aside over 0.12 m 1, drawn apart|terrace/West Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/West Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/Middle Draft Hubba East|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba West|GRIND>AIR 1, drawn apart|terrace/East Draft Hubba East|GRIND>AIR 1, went up a kerb|fishladder/Retaining Wall Ledge|RIDE>RIDE 1; lock distance 95% 0.14 m, most 0.32 m, angle most 50 |
| nobody gets out of the place | **NOT met** | off the map or under water in C and D: 0 times; ways out at speeds that A was given: 27, somebody in the 460.6 hours of C and D had what it takes near 1 of them |
| nobody goes through, into or under anything, however he plays or falls | **NOT met** | 200 runs of wild players (6.7 hours): put back: not free to stand 1; 89156 falls on every square metre: went through: board 1; 19728 runs with LOCK at every wall: none; 1282 falls with the body, in the game's own session: got up: no way there 1 |
| whoever stands still turns on the spot and gets away, and nothing goes through anything | **NOT met** | 300 places of 300: stood 298, got away 298; cannot turn on the spot 23, did not come to stand 2 |
| more lines than were planned | **met** | 19693 different lines, planned 43 |
| every obstacle and every gap is landed on the way | **NOT met** | obstacles 181 of 182, gaps 25 of 25 (by name) |
| most planned lines land with every press up to 0.1 s off, pressed by place | **met** | lines that land in more than half of their plays: 23 of 41 (56%) by place, 11 of 41 (27%) by the clock; the middle line lands in 55% by place, 40% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most found lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 16 of 54 (30%) by place, 10 of 54 (19%) by the clock; the middle line lands in 35% by place, 22% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 41 of 91 (45%) by place, 18 of 91 (20%) by the clock; the middle line lands in 45% by place, 20% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by place | **NOT met** | lines that land in more than half of their plays: 17 of 91 (19%) by place, 13 of 91 (14%) by the clock; the middle line lands in 10% by place, 5% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by place, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 42 of 91 (46%) by place, 20 of 91 (22%) by the clock; the middle line lands in 45% by place, 25% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by place, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 17 of 91 (19%) by place, 13 of 91 (14%) by the clock; the middle line lands in 10% by place, 10% by the clock |
| most planned lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 23 of 41 (56%) by place, 11 of 41 (27%) by the clock; the middle line lands in 55% by place, 40% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most found lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 16 of 54 (30%) by place, 10 of 54 (19%) by the clock; the middle line lands in 35% by place, 22% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 41 of 91 (45%) by place, 18 of 91 (20%) by the clock; the middle line lands in 45% by place, 20% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by the clock | **NOT met** | lines that land in more than half of their plays: 17 of 91 (19%) by place, 13 of 91 (14%) by the clock; the middle line lands in 10% by place, 5% by the clock |
| most of the fixed set of planned lines land with every press up to 0.1 s off, pressed by the clock, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 42 of 91 (46%) by place, 20 of 91 (22%) by the clock; the middle line lands in 45% by place, 25% by the clock; chosen: only moves that land 6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left |
| most of the fixed set of found lines land with every press up to 0.1 s off, pressed by the clock, hands through the game's help | **NOT met** | lines that land in more than half of their plays: 17 of 91 (19%) by place, 13 of 91 (14%) by the clock; the middle line lands in 10% by place, 10% by the clock |
| no cheap way to score (40% of what the best lines make) | **met** | 2318 whole runs; best lines 118200; over it: nobody |
| no cheap way to score (40% of a good varied run of the same hands) | **NOT met** | a good varied run 24083 (68 varied runs); over it: within 12 m 136% (43 runs, 17 kinds, 11 places), linker 112% (42 runs, 4 kinds, 26 places), poor timing, flicking 105% (42 runs, 11 kinds, 11 places), pump 87% (42 runs, 1 kinds, 8 places), two obstacles, everything 73% (30 runs, 12 kinds, 6 places), one obstacle, everything 64% (30 runs, 14 kinds, 5 places), three obstacles, everything 53% (30 runs, 13 kinds, 7 places), taps and a flick 48% (41 runs, 2 kinds, 12 places), tiny pops 46% (42 runs, 4 kinds, 8 places) |
| players of little skill score less than 40% of the one who skates round | **NOT met** | the middle run over all their places beside the varied middle (20437): poor timing, flicking 42%, linker 41%, POP and LOCK held, at things, flicking 16%, POP and LOCK held, flicking 8%, seeker 8%, POP and LOCK held, at things 7%, mash 6%, mash slowly 6% |

## Surfaces

```
SURFACES  level 45fea00589  simulation c3a424e0  239 of 239 chunks
patches 47608 of 47608: reached 34696 (72.9%), not reached 12912 (every one listed with its reason in never_reached.tsv.gz)
open borders of the mesh driven at: 3527 (2001 buried, 32 with no approach)
seams of the ground ridden along, exactly on them: 22055 (610 more have no room)
low ends of the sides of banks and transitions ridden over: 1276 (132 more have no room)
runs 1092170, simulated 212.6 hours; of them off the map and not judged: 56019
rolled over a coping and down the wall (drop_in; told, not judged): 2271, by the speed he rolled to it: under 4 m/s 1860, 4 to 5 360, 5 to 6.6 51, over 6.6 0
runs by rendered frames a second: 120 fps 137621, 30 fps 97028, hands still (any fps) 857521
runs with still hands repeated at 30 fps: 2073, of them different: 0
looked straight down every 25 cm over the whole play area: 169575 places, with nothing below: 0 
off the map: of 1110 examples the lowest began -0.30 m over ground that can be rolled to

check                   runs     share   by fps; worst objects (state)
through board              1      0.0%   hands still (any fps) 1
                                        hall/Draft trench soffit (AIR>AIR) 1; hall/Pit Two (AIR>AIR) 1
through drawn body         7      0.0%   hands still (any fps) 7
                                        hall/Pit Two (AIR>AIR) 3; forecourt/Cable Drum (AIR>RIDE) 3; plaza/Tree (AIR>AIR) 2; forecourt/Cable Drum (RIDE>AIR) 2
through drawn board      132      0.0%   120 fps 31, 30 fps 27, hands still (any fps) 74
                                        doubleset/Upper Eight (RIDE>RIDE) 7; hall/Generator (RIDE>RIDE) 7; outfall/Gauge House (RIDE>RIDE) 6; plaza/Rack Wall (RIDE>RIDE) 6; hall/Pit Two (GRIND>GRIND) 5; doubleset/Lower Eight (RIDE>RIDE) 5; fishladder/Fish Steps One (RIDE>RIDE) 5; fishladder/Fish Steps Three (AIR>AIR) 3; basin/Gate Pier (RIDE>GRIND) 3; fishladder/Fish Steps Three (RIDE>RIDE) 3
below                     11      0.0%   30 fps 1, hands still (any fps) 10
                                        plaza/Gatehouse Wall (AIR>AIR) 5; bounds/Boundary wall (AIR>AIR) 2; plaza/Gatehouse Wall (RIDE>RIDE) 2; plaza/Gatehouse (AIR>AIR) 2
inside                     4      0.0%   hands still (any fps) 4
                                        fell in there: Hit the wall (AIR>BAIL) 4
got out                  449      0.0%   120 fps 310, 30 fps 47, hands still (any fps) 92
                                        plaza/Gatehouse Wall (AIR>AIR) 138; basin/Basin Shoulder (AIR>AIR) 48; outfall/Outfall North Wall (AIR>AIR) 47; outfall/Outfall Hip (AIR>AIR) 31; basin/Basin North-east Corner (RIDE>RIDE) 28; basin/Basin Hip (AIR>AIR) 26; outfall/Landing Stage (AIR>AIR) 20; basin/Basin Shoulder (RIDE>RIDE) 16; spillway/Sluice Gates (AIR>AIR) 14; basin/Basin Hip (RIDE>RIDE) 11
off the map             5360      0.5%   120 fps 764, 30 fps 450, hands still (any fps) 4146
                                        bounds/Boundary wall (AIR>AIR) 3938; plaza/Gatehouse Wall (AIR>AIR) 607; spillway/Sluice Gates (AIR>AIR) 219; plaza/Gatehouse (AIR>AIR) 166; bounds/Boundary wall (RIDE>RIDE) 134; outfall/Outfall North Wall (AIR>AIR) 48; outfall/Outfall Hip (AIR>AIR) 30; basin/Basin Shoulder (AIR>AIR) 29; outfall/Landing Stage (AIR>AIR) 25; basin/Basin North-east Corner (RIDE>RIDE) 23
stuck                      8      0.0%   120 fps 8
                                        fishladder/Fish steps landing (RIDE>RIDE) 2; plaza/Gauge Pool (RIDE>RIDE) 2; hall/Balcony Handrail (RIDE>RIDE) 1; plaza/Tree (RIDE>RIDE) 1; fishladder/Eel Rail (RIDE>RIDE) 1; plaza/Headworks plaza (RIDE>RIDE) 1
hang                       1      0.0%   hands still (any fps) 1
                                        plaza/Tree (AIR>AIR) 1
held up                   34      0.0%   120 fps 2, 30 fps 2, hands still (any fps) 30
                                        plaza/Tree (AIR>AIR) 22; hall/Pit Two (AIR>AIR) 10; hall/Window (AIR>AIR) 1; hall/Turbine hall (AIR>AIR) 1
lost the ground          425      0.0%   120 fps 41, 30 fps 31, hands still (any fps) 353
                                        basin/Gate Pier (RIDE>AIR) 80; basin/West Mouth (RIDE>AIR) 40; basin/East Mouth (RIDE>AIR) 37; outfall/Outfall North Wall (RIDE>AIR) 37; outfall/Outfall Hip (RIDE>AIR) 30; outfall/Outfall East Wall (RIDE>AIR) 28; channel/Viaduct Pier Two (RIDE>AIR) 26; channel/Viaduct Pier Three (RIDE>AIR) 25; channel/Viaduct Pier Four (RIDE>AIR) 25; hall/Pit Two (RIDE>AIR) 24
went up a kerb             5      0.0%   120 fps 2, hands still (any fps) 3
                                        plaza/Pool Ramp West (RIDE>RIDE) 2; hall/Turbine hall (RIDE>RIDE) 1; hall/Balcony Handrail (RIDE>RIDE) 1; fishladder/Fish Steps Five (RIDE>AIR) 1
turned at once           122      0.0%   120 fps 8, 30 fps 4, hands still (any fps) 110
                                        channel/Pipe Bridge (RIDE>RIDE) 14; hall/Generator Plinth (RIDE>RIDE) 12; basin/Basin Stairs (RIDE>RIDE) 9; plaza/Headworks plaza (RIDE>RIDE) 8; plaza/Tree (RIDE>RIDE) 7; hall/Turbine hall (RIDE>RIDE) 7; hall/Number Three (RIDE>RIDE) 6; channel/Tailrace channel (RIDE>RIDE) 6; plaza/Pool Ramp East (RIDE>RIDE) 5; terrace/Undercroft front (RIDE>RIDE) 4
turned in passing        226      0.0%   120 fps 11, hands still (any fps) 215
                                        plaza/Tree (RIDE>RIDE) 65; channel/Pipe Bridge (RIDE>RIDE) 50; plaza/Headworks plaza (RIDE>RIDE) 23; terrace/Terrace and undercroft (RIDE>RIDE) 6; forecourt/Gable Quarter (RIDE>RIDE) 5; forecourt/Forecourt (RIDE>RIDE) 5; plaza/Pool Ramp West (RIDE>RIDE) 4; plaza/Guide Wall (RIDE>RIDE) 4; spillway/Sluice Gates (RIDE>RIDE) 4; terrace/The Turnaround (RIDE>RIDE) 4
stopped                  432      0.0%   120 fps 74, 30 fps 43, hands still (any fps) 315
                                        forecourt/Retaining Bank (RIDE>RIDE) 81; fishladder/Eel Rail (RIDE>BAIL) 46; penstocks/East Penstock (RIDE>AIR) 37; penstocks/West Penstock (RIDE>AIR) 30; fishladder/Retaining Wall Ledge (RIDE>RIDE) 13; outfall/River wall (AIR>BAIL) 11; haulroad/Lower Haul Gap (RIDE>RIDE) 11; fishladder/Eel Rail (AIR>AIR) 10; outfall/Outfall Corner (AIR>AIR) 9; channel/Viaduct Pier One (RIDE>AIR) 8
swallowed lip              3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        penstocks/East Pipe Back (RIDE>RIDE) 1; outfall/Landing Stage (RIDE>RIDE) 1; terrace/Stoplog Slab West (RIDE>RIDE) 1
drawn apart             1297      0.1%   120 fps 811, 30 fps 465, hands still (any fps) 21
                                        bounds/Boundary wall (AIR>WALL) 264; hall/Hall North Wall (AIR>WALL) 147; hall/Hall South Wall (AIR>WALL) 130; hall/Hall East Gable (AIR>WALL) 126; hall/Hall West Gable (AIR>WALL) 105; hall/Window (AIR>WALL) 63; outfall/River wall (AIR>WALL) 51; terrace/Walk Ledge North (AIR>WALL) 46; plaza/Gatehouse Wall (AIR>WALL) 42; spillway/Sluice Gates (AIR>WALL) 25
stall stop                26      0.0%   120 fps 9, 30 fps 17
                                        basin/Gate Pier (RIDE>GRIND) 3; elbow/The Elbow (RIDE>GRIND) 3; plaza/Gauge Pool (RIDE>GRIND) 3; hall/Pit Two (RIDE>GRIND) 2; basin/Basin South-east Corner (AIR>GRIND) 1; channel/Viaduct Pier One (RIDE>GRIND) 1; fishladder/Screens Quarter (RIDE>GRIND) 1; hall/Pit One (RIDE>GRIND) 1; basin/Forebay basin (RIDE>GRIND) 1; hall/Pit One (AIR>GRIND) 1
hard landing            1692      0.2%   120 fps 661, 30 fps 749, hands still (any fps) 282
                                        bounds/Boundary wall (AIR>RIDE) 97; hall/Hall South Wall (AIR>RIDE) 56; outfall/Outfall and levee (AIR>RIDE) 50; basin/Forebay basin (AIR>RIDE) 49; hall/Hall North Wall (AIR>RIDE) 46; terrace/Terrace and undercroft (AIR>RIDE) 41; channel/Tailrace channel (AIR>RIDE) 39; basin/Gate Pier (AIR>RIDE) 38; penstocks/West Penstock (AIR>RIDE) 35; penstocks/East Penstock (AIR>RIDE) 32
jump (note)             8830      0.8%   120 fps 2675, 30 fps 1859, hands still (any fps) 4296
                                        plaza/Tree (AIR>AIR) 1053; bounds/Boundary wall (AIR>AIR) 1038; hall/Hall South Wall (AIR>AIR) 759; hall/Window (AIR>AIR) 737; hall/Hall North Wall (AIR>AIR) 691; plaza/Tree (RIDE>RIDE) 516; hall/Hall East Gable (AIR>AIR) 512; hall/Hall West Gable (AIR>AIR) 442; plaza/Gatehouse Wall (AIR>AIR) 242; terrace/Terrace and undercroft (AIR>AIR) 218
snap (note)             6252      0.6%   120 fps 821, 30 fps 788, hands still (any fps) 4643
                                        basin/Gate Pier (AIR>RIDE) 242; hall/Pit Two (AIR>RIDE) 237; elbow/The Elbow (AIR>RIDE) 199; channel/Viaduct Pier Three (AIR>RIDE) 198; basin/West Mouth (AIR>RIDE) 196; channel/Viaduct Pier One (AIR>RIDE) 182; channel/Viaduct Pier Four (AIR>RIDE) 182; channel/Viaduct Pier Two (AIR>RIDE) 178; basin/East Mouth (AIR>RIDE) 169; basin/Basin Hip (AIR>RIDE) 154
graze board (note)       366      0.0%   120 fps 29, 30 fps 8, hands still (any fps) 329
                                        plaza/Gauge Pool (RIDE>RIDE) 353; hall/Turbine hall (RIDE>RIDE) 92; outfall/Landing Stage (RIDE>RIDE) 52; hall/Pit One Spout (RIDE>RIDE) 48; hall/The Headrace (RIDE>RIDE) 41; outfall/Outfall South Wall (RIDE>RIDE) 10; outfall/Outfall and levee (RIDE>RIDE) 10; elbow/The Elbow (RIDE>RIDE) 10; basin/Forebay basin (RIDE>RIDE) 10; basin/The Slip (RIDE>RIDE) 10
graze drawn board (note)     1563      0.1%   120 fps 340, 30 fps 849, hands still (any fps) 374
                                        basin/Forebay basin (GRIND>GRIND) 172; basin/Gate Pier (GRIND>GRIND) 170; outfall/Outfall and levee (GRIND>GRIND) 142; hall/Turbine hall (GRIND>GRIND) 109; plaza/Gauge Pool (RIDE>RIDE) 108; hall/Pit Two (GRIND>GRIND) 106; outfall/Outfall Corner (GRIND>GRIND) 67; hall/Turbine hall (RIDE>RIDE) 64; outfall/Outfall East Wall (GRIND>GRIND) 60; basin/Forebay basin (RIDE>RIDE) 54
tree's top: through drawn body (note)       16      0.0%   120 fps 1, 30 fps 3, hands still (any fps) 12
                                        plaza/Tree (AIR>AIR) 32
tree's top: graze drawn board (note)        4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>AIR) 5
tree's top: held up (note)        4      0.0%   hands still (any fps) 4
                                        plaza/Tree (AIR>AIR) 4
graze legs (note)          3      0.0%   120 fps 1, 30 fps 1, hands still (any fps) 1
                                        fishladder/Retaining Wall Ledge (AIR>AIR) 1; spillway/Training Wall (AIR>AIR) 1; channel/Pipe Bridge (AIR>AIR) 1
tree's top: hang (note)        4      0.0%   120 fps 1, hands still (any fps) 3
                                        plaza/Tree (AIR>AIR) 4
tree's top: through drawn board (note)        1      0.0%   hands still (any fps) 1
                                        plaza/Tree (AIR>AIR) 1
through body               0
through legs               0
sunk                       0
under water                0
lock unasked               0
eye jump                   0

every one of these in full in reproductions.jsonl (start, speed, inputs by tick); the first of each object:
  through board  hall/Draft trench soffit  AIR>AIR  tick 40  start ride pos (33.1244, 1.141863, -8.614539) vel (-1.213438, -0.0, 13.94731) up (-0.724012, 0.686905, -0.06299) fwd (-0.086674, -0.0, 0.996237) seed 63815, neutral, inputs [[0, 0.0, 0.0, 0]]
  through board  hall/Pit Two  AIR>AIR  tick 50  start ride pos (33.1244, 1.141863, -8.614539) vel (-1.213438, -0.0, 13.94731) up (-0.724012, 0.686905, -0.06299) fwd (-0.086674, -0.0, 0.996237) seed 63815, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  forecourt/Cable Drum  AIR>RIDE  tick 63  start ride pos (-34.76667, 4.388471, 7.017054) vel (-0.189348, -0.293469, 2.979601) up (0.0, 0.995185, 0.098018) fwd (-0.063116, -0.097823, 0.9932) seed 59095, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  forecourt/Cable Drum  RIDE>AIR  tick 64  start ride pos (-34.76667, 4.388471, 7.017054) vel (-0.189348, -0.293469, 2.979601) up (0.0, 0.995185, 0.098018) fwd (-0.063116, -0.097823, 0.9932) seed 59095, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  hall/Pit Two  AIR>AIR  tick 30  start ride pos (32.27718, 2.095463, -5.625979) vel (-9.462329, -0.0, 10.31816) up (-0.705732, 0.288238, -0.647195) fwd (-0.675881, -0.0, 0.737011) seed 25477, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn body  plaza/Tree  AIR>AIR  tick 68  start ride pos (-29.14219, 9.277406, -41.70682) vel (-1.735863, 0.0, 2.44679) up (-0.729478, 0.447246, -0.517525) fwd (-0.578621, 0.0, 0.815597) seed 3099, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba North  AIR>AIR  tick 13  start air pos (13.175, 4.102595, -42.1) vel (-9.899495, 0.99096, 9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, 0.707107) seed 33237, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba South  AIR>AIR  tick 183  start air pos (27.06021, 3.379515, -50.15728) vel (-11.56144, -2.877697, 6.169547) up (0.0, 1.0, 0.0) fwd (-0.882244, 0.0, 0.470793) seed 58508, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Hubba South  RIDE>RIDE  tick 33  start ride pos (16.56621, 2.4, -41.71803) vel (-2.450556, 0.0, 13.78386) up (0.0, 1.0, 0.0) fwd (-0.17504, 0.0, 0.984561) seed 1260, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin North Wall  GRIND>AIR  tick 41  start ride pos (33.74887, 2.512689, -48.90535) vel (-3.613188, 3.214014, -11.63508) up (-0.016398, 0.962452, 0.270955) fwd (-0.286761, 0.25508, -0.923419) seed 7172, mash, inputs [[0, -1.0, 1.0, 11], [16, -1.0, 1.0, 27], [20, -1.0, 1.0, 11], [24, 0.5, 1.0, 11], [28, 0.5, 0.0, 11], [40, 0.5, 0.0, 10], [44, 0.5, 0.0, 8], [48, 0.5, 0.0, 0],
  through drawn board  basin/Basin North-east Corner  RIDE>RIDE  tick 13  start air pos (37.8933, 4.814085, -47.9047) vel (13.31081, -2.641699, 3.892682) up (0.0, 1.0, 0.0) fwd (0.959799, 0.0, 0.280689) seed 11075, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin South-east Corner  GRIND>AIR  tick 37  start ride pos (35.54869, 2.611627, -31.27035) vel (0.86828, 4.387662, 11.77941) up (-0.160205, 0.928802, -0.334157) fwd (0.068911, 0.348227, 0.934874) seed 17249, mash, inputs [[0, 1.0, 0.0, 76], [4, 1.0, -1.0, 76], [12, 1.0, 0.0, 76], [20, 1.0, 0.0, 77], [24, -1.0, 0.0, 77], [36, -1.0, 0.0, 76], [40, -1.0, -1.0, 76], [68, -1.0, 0.0, 
  through drawn board  basin/Basin Stairs  RIDE>RIDE  tick 17  start air pos (15.48, 2.601322, -38.73333) vel (-9.899495, 0.99096, -9.899495) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, -0.707107) seed 61967, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Basin Stairs  AIR>RIDE  tick 193  start ride pos (32.81005, 2.44572, -38.00895) vel (-13.04977, 2.653385, -4.320065) up (0.129651, 0.970283, 0.204308) fwd (-0.932127, 0.189527, -0.308576) seed 28288, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  basin/Gate Pier  RIDE>GRIND  tick 55  start ride pos (27.66875, 2.414773, -41.63726) vel (-5.681351, 0.738874, 5.583576) up (0.0, 0.991358, -0.131186) fwd (-0.710169, 0.092359, 0.697947) seed 37203, mash, inputs [[0, 0.0, 0.0, 72], [12, 1.0, 0.0, 72], [32, 1.0, -1.0, 72], [36, 1.0, -1.0, 88], [64, 1.0, -1.0, 24], [68, 1.0, 0.0, 24]]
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
  through drawn board  doubleset/Lower Eight  AIR>RIDE  tick 15  start ride pos (-19.0066, 3.303696, -11.32515) vel (-12.62147, -3.547965, -4.910249) up (-0.382689, 0.845272, 0.372914) fwd (-0.901533, -0.253426, -0.350732) seed 32715, mash, inputs [[0, 0.0, -1.0, 4], [2, -0.5, -1.0, 4], [5, 0.5, -1.0, 4], [7, 0.5, -1.0, 20], [8, 0.5, -1.0, 22], [9, -1.0, -1.0, 22], [10, -1.0, 0.0, 22], [11, -1.0, 0.0, 20]
  through drawn board  doubleset/Lower Eight  AIR>AIR  tick 37  start air pos (-19.52531, 2.937474, -10.28147) vel (5.357075, -0.726145, -12.93452) up (0.0, 1.0, 0.0) fwd (0.382648, 0.0, -0.923894) seed 52272, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Lower Eight  RIDE>RIDE  tick 18  start air pos (-17.0, 3.513699, -12.28) vel (9.899495, 0.99096, -9.899495) up (0.0, 1.0, 0.0) fwd (0.707107, 0.0, -0.707107) seed 54149, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Upper Eight  RIDE>RIDE  tick 28  start air pos (-18.95058, 5.387494, -21.42257) vel (8.741387, -2.164933, -9.831608) up (0.0, 1.0, 0.0) fwd (0.664456, 0.0, -0.747327) seed 49776, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  doubleset/Upper Eight  AIR>RIDE  tick 61  start air pos (-18.612, 4.305597, -22.27932) vel (-1.148156, 3.27, -2.771595) up (0.0, 1.0, 0.0) fwd (-0.382719, 0.0, -0.923865) seed 4230, mash, inputs [[0, 0.0, 0.0, 17], [4, 0.0, 0.0, 1], [8, -1.0, 0.0, 1], [12, -1.0, -1.0, 1], [24, -1.0, -1.0, 65], [32, -1.0, -1.0, 81], [64, -1.0, -1.0, 89], [68, -1.0, 1.0, 
  through drawn board  doubleset/Upper Eight  AIR>AIR  tick 32  start air pos (-18.43859, 4.106133, -20.67205) vel (-5.357626, 1.830041, -12.93429) up (0.0, 1.0, 0.0) fwd (-0.382688, 0.0, -0.923878) seed 44881, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Counting House  RIDE>RIDE  tick 13  start air pos (-40.5197, 6.088206, -40.87659) vel (-9.464252, -9.855514, 2.903091) up (0.0, 1.0, 0.0) fwd (-0.956034, 0.0, 0.293256) seed 62478, mash, inputs [[0, 0.0, 0.0, 9], [16, 0.0, 1.0, 9], [28, 1.0, 1.0, 9], [32, 1.0, 1.0, 13], [48, -1.0, 1.0, 13], [64, -1.0, -1.0, 13], [72, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Pool Weirs  RIDE>RIDE  tick 255  start ride pos (-34.74205, 2.942391, 3.5) vel (-7.228344, 6.962708, -8.421494) up (0.693749, 0.720217, 0.0) fwd (-0.551718, 0.531443, -0.642788) seed 24779, over, inputs [[0, 0.0, 0.0, 1], [18, 0.0, 1.0, 1], [29, 0.0, 1.0, 0]]
  through drawn board  fishladder/Fish Steps Five  RIDE>RIDE  tick 28  start air pos (-38.95252, 2.506066, 5.214361) vel (-0.626363, -2.739531, -13.14078) up (0.0, 1.0, 0.0) fwd (-0.047612, 0.0, -0.998866) seed 5679, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Five  AIR>AIR  tick 9  start air pos (-40.8, 1.226224, 3.747478) vel (-4.788282, 3.497858, -13.1557) up (0.0, 1.0, 0.0) fwd (-0.34202, 0.0, -0.939693) seed 56519, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Four  RIDE>RIDE  tick 28  start air pos (-40.31426, 3.28049, -4.221348) vel (7.889138, -1.87996, -10.52777) up (0.0, 1.0, 0.0) fwd (0.599675, 0.0, -0.800244) seed 39104, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps One  RIDE>RIDE  tick 59  start air pos (-38.0, 4.862316, -26.59627) vel (4.788282, 2.048752, -13.1557) up (0.0, 1.0, 0.0) fwd (0.34202, 0.0, -0.939693) seed 15743, mash, inputs [[0, -1.0, 0.0, 8], [8, -1.0, 0.0, 0], [16, 0.5, 0.0, 0], [36, 1.0, 0.0, 0], [52, -1.0, 0.0, 0], [68, -1.0, 0.0, 1]]
  through drawn board  fishladder/Fish Steps Six  RIDE>RIDE  tick 28  start air pos (-38.99006, 0.485076, 12.90278) vel (-3.774872, 2.211553, -6.98821) up (0.0, 1.0, 0.0) fwd (-0.47527, 0.0, -0.87984) seed 19424, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Three  AIR>AIR  tick 9  start air pos (-40.08434, 2.663407, -13.86458) vel (4.423905, 3.061383, -13.1557) up (0.0, 1.0, 0.0) fwd (0.318734, 0.0, -0.947844) seed 46928, mash, inputs [[0, 1.0, 1.0, 16], [4, 1.0, 1.0, 80], [8, 1.0, 1.0, 64], [12, 0.0, 1.0, 64]]
  through drawn board  fishladder/Fish Steps Three  RIDE>RIDE  tick 28  start air pos (-40.49039, 3.866066, -12.80509) vel (8.732509, -2.739531, -9.839494) up (0.0, 1.0, 0.0) fwd (0.663782, 0.0, -0.747927) seed 32464, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Fish Steps Two  RIDE>RIDE  tick 28  start air pos (-40.47074, 4.346066, -20.86781) vel (8.638403, -2.739531, -9.922215) up (0.0, 1.0, 0.0) fwd (0.656628, 0.0, -0.754214) seed 21402, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  fishladder/Plaza Parapet  AIR>RIDE  tick 90  start ride pos (-34.33333, 2.6, -12.10589) vel (-5.615703, 0.0, -12.82435) up (0.0, 1.0, 0.0) fwd (-0.401122, 0.0, -0.916025) seed 59967, mash, inputs [[0, 1.0, 0.0, 0], [1, 1.0, 0.0, 1], [2, 1.0, 0.0, 3], [3, 0.5, 0.0, 3], [5, 0.5, 1.0, 3], [8, 0.5, 1.0, 1], [9, 0.5, -1.0, 1], [10, 0.5, -1.0, 33], [14, 0.5, -
  through drawn board  fishladder/Plaza Parapet  RIDE>RIDE  tick 295  start ride pos (-36.5, 2.875005, 9.262945) vel (3.993005, 4.809233, -9.860391) up (0.0, 0.898794, 0.438371) fwd (0.34202, 0.411934, -0.84459) seed 12052, mash, inputs [[0, -1.0, 0.0, 104], [20, -1.0, 0.0, 108], [24, -1.0, 0.0, 109], [32, -1.0, 0.0, 108], [36, -1.0, 0.0, 44], [52, -1.0, 0.0, 46], [68, -1.0, 0.0, 14], [72, 1.0,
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
  through drawn board  hall/Generator  RIDE>RIDE  tick 6  start air pos (38.50468, 5.123517, -16.58739) vel (4.701971, -9.743515, 7.672937) up (0.0, 1.0, 0.0) fwd (0.522498, 0.0, 0.852641) seed 30823, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Generator  AIR>AIR  tick 2  start air pos (37.79137, 4.846719, -14.7001) vel (7.931538, 1.734179, 1.044368) up (0.0, 1.0, 0.0) fwd (0.991442, 0.0, 0.130546) seed 58160, mash, inputs [[0, -1.0, 1.0, 82], [2, -1.0, 1.0, 66], [3, -1.0, 0.0, 66], [4, -0.5, 0.0, 66], [5, -0.5, 0.0, 82]]
  through drawn board  hall/Hall North Wall  AIR>AIR  tick 61  start ride pos (-3.862137, 13.98802, -16.7806) vel (-0.295112, -2.114967, -5.607122) up (0.0, 0.935653, -0.352922) fwd (-0.049185, -0.352494, -0.93452) seed 31638, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Hall South Wall  AIR>AIR  tick 61  start ride pos (43.86214, 13.98802, 0.780605) vel (0.295111, -2.114967, 5.607122) up (0.0, 0.935653, 0.352922) fwd (0.049185, -0.352494, 0.93452) seed 5072, neutral, inputs [[0, 0.0, 0.0, 0]]
  through drawn board  hall/Hall West Gable  RIDE>RIDE  tick 58  start air pos (-2.511857, 12.58977, -18.65214) vel (-2.12132, 4.1072, 2.12132) up (0.0, 1.0, 0.0) fwd (-0.707107, 0.0, 0.707107) seed 33444, mash, inputs [[0, -1.0, 0.0, 9], [1, -1.0, 0.0, 8], [4, -1.0, 0.0, 40], [6, -0.5, 0.0, 40], [8, -0.5, 0.0, 8], [10, -0.5, 0.0, 40], [11, -0.5, 0.0, 42], [15, -0.5, 0.0, 106]

furthest drawn apart from where he is (the board's place moves at once, the picture is eased after it), place by place:
  0.452 m  hall/Hall North Wall  AIR>WALL (plant, 0.00 m apart before) at (28.28, 9.221, -19.698), 89 degrees to the wall (90: straight at it), 3.1 m/s; start air pos (28.27967, 8.701657, -18.4) vel (0.0, 3.27, -3.0) fwd (0.0, 0.0, -1.0) seed 23772, mash, inputs [[0, 0.0, 1.0, 37], [1, 0.5, 1.0, 37], [2, 0.5, 1.0, 101], [3, 0.0, 1.0, 101], [5, -0.5, 1.0, 101], [9, -0.5, 1.0, 69], [10, 0.5, 1.0, 69], [11, 0.0, 1.0, 69], 
  0.408 m  hall/Hall North Wall  AIR>WALL (ride, 0.24 m apart before) at (27.345, 6.927, -20.002), -3 degrees to the wall (90: straight at it), 7.6 m/s; start air pos (23.60073, 6.515586, -21.0) vel (7.517541, 5.106009, 2.736161) fwd (0.939693, 0.0, 0.34202) seed 23667, mash, inputs [[0, -1.0, -1.0, 16], [2, -1.0, 0.0, 16], [3, -1.0, -1.0, 16], [5, -1.0, -1.0, 80], [7, 1.0, -1.0, 80], [11, 1.0, -1.0, 84], [20, 1.0, -1.0, 20], [21, 1.0, 1.0,
  0.405 m  hall/Hall East Gable  AIR>WALL (ride, 0.22 m apart before) at (43.398, 10.617, -0.95), -2 degrees to the wall (90: straight at it), 13.4 m/s; start air pos (42.64823, 10.4581, -5.320159) vel (4.788282, 1.5402, 13.1557) fwd (0.34202, 0.0, 0.939693) seed 29906, mash, inputs [[0, -1.0, -1.0, 21], [8, -1.0, -1.0, 85], [12, 0.5, -1.0, 85], [16, 0.0, -1.0, 85], [32, -1.0, -1.0, 85], [36, -1.0, -1.0, 93], [48, -1.0, -1.0, 77], [52, -1.0
  0.400 m  bounds/Boundary wall  AIR>WALL (ride, 0.23 m apart before) at (66.998, 8.544, -44.876), -2 degrees to the wall (90: straight at it), 13.2 m/s; start air pos (66.0, 8.872952, -39.96502) vel (4.788282, 0.619768, -13.1557) fwd (0.34202, 0.0, -0.939693) seed 47875, mash, inputs [[0, 1.0, -1.0, 36], [4, 1.0, -1.0, 38], [24, 1.0, -1.0, 54], [28, 1.0, -1.0, 55], [32, 0.0, -1.0, 55], [40, 0.0, -1.0, 63], [44, 0.0, -1.0, 59], [48, 0.0, -1.0
  0.395 m  hall/Hall East Gable  AIR>WALL (ride, 0.21 m apart before) at (43.398, 13.426, -4.934), -3 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (42.40001, 13.36331, 0.001242) vel (4.788282, 2.048752, -13.1557) fwd (0.34202, 0.0, -0.939693) seed 32289, mash, inputs [[0, 0.0, 1.0, 21], [12, -0.5, 1.0, 21], [24, -0.5, 0.0, 21], [36, -0.5, 1.0, 21], [40, -0.5, 1.0, 29], [56, -0.5, 1.0, 21]]
  0.394 m  hall/Hall North Wall  AIR>WALL (ride, 0.23 m apart before) at (17.881, 5.937, -19.398), -3 degrees to the wall (90: straight at it), 13.3 m/s; start air pos (23.44748, 5.969399, -18.4) vel (-13.1557, 2.048752, -4.788282) fwd (-0.939693, 0.0, -0.34202) seed 22923, mash, inputs [[0, 1.0, 1.0, 6], [5, 1.0, -1.0, 6], [7, 1.0, 1.0, 6], [8, 1.0, 1.0, 22], [9, 0.5, 1.0, 22], [11, 0.5, 1.0, 18], [12, 0.5, 1.0, 16], [14, 0.5, 1.0, 18], [19, 0
  0.394 m  bounds/Boundary wall  AIR>WALL (ride, 0.23 m apart before) at (-51.498, 7.145, -20.763), -4 degrees to the wall (90: straight at it), 13.4 m/s; start air pos (-50.5, 7.160233, -15.27336) vel (-4.788282, 2.048752, -13.1557) fwd (-0.34202, 0.0, -0.939693) seed 41789, mash, inputs [[0, -1.0, 1.0, 0], [2, -1.0, 1.0, 64], [3, -1.0, 1.0, 0], [5, 1.0, 1.0, 0], [7, 1.0, 1.0, 2], [9, 1.0, 1.0, 34], [10, 1.0, 1.0, 98], [15, 1.0, -1.0, 98], [18, 
  0.392 m  hall/Hall East Gable  AIR>WALL (ride, 0.23 m apart before) at (44.002, 11.05, -0.676), -3 degrees to the wall (90: straight at it), 7.5 m/s; start air pos (45.0, 10.4726, -4.200713) vel (-2.736161, 3.585315, 7.517541) fwd (-0.34202, 0.0, 0.939693) seed 48823, mash, inputs [[0, 1.0, 1.0, 97], [16, 1.0, 1.0, 101], [24, 1.0, 1.0, 69], [32, -0.5, 1.0, 69], [36, -0.5, 1.0, 65], [48, 0.5, 1.0, 65], [52, 0.5, 1.0, 73], [68, 0.5, 1.0, 65
  0.390 m  basin/East Mouth  AIR>WALL (ride, 0.22 m apart before) at (30.487, 3.817, -23.276), -7 degrees to the wall (90: straight at it), 7.7 m/s; start ride pos (30.17995, 2.958436, -27.45093) vel (1.533053, 2.440086, 7.462957) fwd (0.191632, 0.305011, 0.93287) seed 26989, mash, inputs [[0, 0.0, 1.0, 50], [8, 0.0, 1.0, 48], [12, 0.0, 1.0, 49], [20, 0.5, 1.0, 49], [24, 0.5, 1.0, 17], [28, 1.0, 1.0, 17], [32, 1.0, 1.0, 19], [40, 1.0, 0.0, 19], [
  0.387 m  bounds/Boundary wall  AIR>WALL (ride, 0.22 m apart before) at (66.998, 1.701, 1.344), -8 degrees to the wall (90: straight at it), 7.5 m/s; start air pos (66.0, 1.061494, 4.15581) vel (2.736161, 3.585315, -7.517541) fwd (0.34202, 0.0, -0.939693) seed 54983, mash, inputs [[0, 1.0, 1.0, 32], [1, 0.0, 1.0, 32], [2, 0.0, 1.0, 34], [3, 0.0, 1.0, 38], [4, 0.0, 0.0, 38], [9, 0.0, 0.0, 46], [10, 0.0, 0.0, 47], [17, 0.5, 0.0, 47], [19, 

driven at: 225 obstacles and other things; nothing judged wrong at 19 of them (every one by angle in by_obstacle_and_angle.tsv)
by angle, all of them together (degrees off straight on; runs, and what was found, notes left out):
  air -45                         68203   through drawn board 13, below 2, off the map 427, held up 1, lost the ground 3, turned at once 4, stopped 8, drawn apart 100, hard landing 125
  air -70                         65804   through drawn board 13, below 1, off the map 462, held up 2, lost the ground 6, turned at once 4, stopped 26, drawn apart 263, stall stop 1, hard landing 200
  air 0                           73400   through drawn board 6, below 1, off the map 80, held up 2, stopped 3, drawn apart 31, hard landing 25
  air 45                          67476   through drawn board 4, below 1, off the map 398, hang 1, held up 2, lost the ground 6, turned at once 2, stopped 3, drawn apart 84, stall stop 2, hard landing 113
  air 70                          66080   through drawn board 11, below 2, off the map 616, held up 8, lost the ground 19, turned at once 4, stopped 22, drawn apart 270, hard landing 185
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
  ollie -45                       33756   through drawn board 4, off the map 222, held up 1, lost the ground 5, turned at once 1, stopped 6, drawn apart 54, hard landing 67
  ollie -70                       29702   through drawn board 6, off the map 192, held up 4, lost the ground 4, turned at once 3, stopped 13, drawn apart 131, hard landing 100
  ollie 0                         36743   through drawn board 3, off the map 33, held up 1, went up a kerb 1, stopped 14, drawn apart 54, hard landing 73
  ollie 45                        33314   through drawn board 3, inside 1, off the map 185, lost the ground 2, turned at once 4, stopped 11, drawn apart 47, stall stop 1, hard landing 66
  ollie 70                        30014   through drawn board 6, below 1, off the map 285, held up 2, lost the ground 9, turned at once 3, stopped 15, drawn apart 132, stall stop 1, hard landing 89
  out                             57231   through drawn board 22, got out 449, off the map 361, lost the ground 3, turned at once 7, turned in passing 2, stopped 65, swallowed lip 2, drawn apart 27, stall stop 2, hard landing 172
  roll at -45                     16589   through drawn board 2, off the map 3, turned at once 4, turned in passing 10, stopped 17, drawn apart 6, hard landing 4
  roll at -70                     14808   through drawn board 1, turned at once 8, turned in passing 23, stopped 5, drawn apart 13, hard landing 11
  roll at 0                       17025   through drawn board 2, off the map 1, turned at once 2, turned in passing 4, stopped 5, drawn apart 9, hard landing 6
  roll at 45                      16594   through drawn board 1, off the map 2, turned at once 4, turned in passing 7, stopped 27, drawn apart 13, hard landing 10
  roll at 70                      14822   through drawn board 3, turned at once 10, turned in passing 26, stopped 8, drawn apart 17, hard landing 13
  roll on 0                       58722   below 1, inside 2, off the map 428, lost the ground 2, went up a kerb 1, turned at once 1, turned in passing 4, stopped 17, drawn apart 1, hard landing 7
  roll on 180                     58722   through drawn body 1, through drawn board 2, off the map 403, held up 3, lost the ground 1, turned at once 9, turned in passing 1, stopped 25, hard landing 4
  roll on 270                     58812   through board 1, through drawn body 4, through drawn board 1, below 1, inside 1, off the map 402, held up 3, lost the ground 89, went up a kerb 1, turned at once 12, turned in passing 10, stopped 10, drawn apart 5, hard landing 17
  roll on 90                      58812   through drawn body 2, through drawn board 3, below 1, off the map 411, lost the ground 94, turned at once 8, turned in passing 1, stopped 13, drawn apart 4, hard landing 16
  roll on along an edge of it     37422   through drawn board 2, off the map 14, held up 1, lost the ground 110, turned in passing 12, stopped 6, swallowed lip 1
  roll on any                     39228   through drawn board 16, off the map 297, held up 4, lost the ground 45, turned at once 2, stopped 20, drawn apart 34, stall stop 18, hard landing 386
  seam 0                          22039   off the map 1, lost the ground 16, turned at once 1, turned in passing 15, hard landing 1
  side -35                         2780   turned in passing 19, stall stop 1
  side -50 down                    1790   turned at once 1, turned in passing 10, stopped 5
  side -60                         2643   lost the ground 1, turned at once 10, turned in passing 20, stopped 2, hard landing 1
  side 0                           2781   turned at once 1, turned in passing 8, stopped 1
  side 0 down                      1965   lost the ground 4, turned at once 5, turned in passing 1
  side 35                          2809   turned in passing 15
  side 50 down                     1816   turned in passing 8, stopped 4
  side 60                          2751   turned at once 11, turned in passing 20
  stuck                           20148   off the map 137, stuck 8, lost the ground 5, went up a kerb 1, turned at once 1, turned in passing 10, stopped 4, drawn apart 1
the worst of them, by what was found and from which angles:
  58 Pit Two                   through board 1 of 10260 (roll on 270: 1 of 780); through drawn body 2 of 10260 (roll on 270: 1 of 780, roll on 90: 1 of 780); through drawn board 4 of 10260 (out: 2 of 1522, roll on any: 2 of 520); held up 10 of 10260 (air 70: 8 of 465, ollie 70: 2 of 214); lost the ground 23 of 10260 (roll on along an edge of it: 7 of 520, roll on 270: 4 of 780, roll on 90: 4 of 780, air 45: 2 of 578); turned at once 3 of 10260 (ollie -45: 1 of 252, roll on 270: 1 of 780, roll on 90: 1 of 780); stopped 2 of 10260 (air 70: 1 of 465, ollie -70: 1 of 192); drawn apart 2 of 10260 (air 70: 1 of 465, out: 1 of 1522); stall stop 2 of 10260 (roll on any: 2 of 520); hard landing 24 of 10260 (roll on any: 7 of 520, air -45: 2 of 503, air 45: 2 of 578, ollie -45: 2 of 252)
  forecourt/Cable Drum         through drawn body 3 of 690 (roll on 180: 1 of 24, roll on 270: 1 of 24, roll on 90: 1 of 24); hard landing 3 of 690 (air -45: 1 of 35, ollie 0: 1 of 24, out: 1 of 49)
  59 Draft Trench East         through drawn body 1 of 3383 (roll on 270: 1 of 249); through drawn board 2 of 3383 (roll on any: 1 of 161, out: 1 of 501); lost the ground 1 of 3383 (air -70: 1 of 146); stopped 1 of 3383 (ollie 70: 1 of 40); hard landing 16 of 3383 (air -45: 4 of 155, roll on any: 4 of 161, air 0: 2 of 182, ollie -45: 2 of 69)
  plaza/Tree                   through drawn body 1 of 46562 (roll on 270: 1 of 1950); off the map 3 of 46562 (roll on any: 2 of 1260, roll on 0: 1 of 1830); stuck 1 of 46562 (stuck: 1 of 188); hang 1 of 46562 (air 45: 1 of 3281); held up 22 of 46562 (roll on any: 4 of 1260, roll on 180: 3 of 1830, roll on 270: 3 of 1950, air -70: 2 of 3397); lost the ground 2 of 46562 (roll on 180: 1 of 1830, side -60: 1 of 924); turned at once 7 of 46562 (side 0 down: 5 of 599, side -50 down: 1 of 515, side 0: 1 of 926); turned in passing 65 of 46562 (side -35: 16 of 922, side 35: 10 of 950, side 0: 8 of 926, roll at -45: 7 of 687); stopped 8 of 46562 (roll on 270: 3 of 1950, roll at 45: 2 of 682, roll at 0: 1 of 681, side -60: 1 of 924); drawn apart 15 of 46562 (roll on 270: 4 of 1950, roll on 90: 3 of 1950, air 45: 2 of 3281, ollie 0: 2 of 1797); hard landing 30 of 46562 (roll on any: 17 of 1260, ollie -70: 3 of 1682, air 0: 2 of 3651, air 70: 2 of 3274)
  hall/Generator               through drawn board 8 of 2290 (border air 50: 7 of 27, air -45: 1 of 154); drawn apart 5 of 2290 (air -45: 1 of 154, air 0: 1 of 198, air 45: 1 of 147, air 70: 1 of 162); hard landing 3 of 2290 (air -45: 1 of 154, ollie -70: 1 of 90, ollie 45: 1 of 81)
  152 Eel Rail                 through drawn board 6 of 13488 (air -70: 2 of 664, air 0: 1 of 730, air 70: 1 of 664, roll at -45: 1 of 893); off the map 1 of 13488 (roll on 0: 1 of 732); stuck 1 of 13488 (stuck: 1 of 256); turned at once 2 of 13488 (air -45: 2 of 706); stopped 60 of 13488 (roll at 45: 24 of 903, roll at -45: 17 of 893, ollie 0: 8 of 401, roll at 0: 4 of 903); drawn apart 3 of 13488 (roll on any: 1 of 496, stuck: 1 of 256, roll at 0: 1 of 903); hard landing 8 of 13488 (roll on any: 7 of 496, roll on 90: 1 of 744)
  43 Gate Pier                 through drawn board 6 of 10729 (roll on any: 2 of 524, roll at 70: 2 of 171, out: 1 of 1330, roll at -45: 1 of 168); lost the ground 52 of 10729 (roll on along an edge of it: 21 of 524, roll on any: 10 of 524, roll on 90: 9 of 786, roll on 270: 8 of 786); stopped 3 of 10729 (roll on any: 1 of 524, roll at -70: 1 of 176, roll at 70: 1 of 171); drawn apart 3 of 10729 (roll at 45: 2 of 166, roll on any: 1 of 524); stall stop 4 of 10729 (roll on any: 2 of 524, air 45: 1 of 515, ollie 70: 1 of 244); hard landing 38 of 10729 (roll on any: 10 of 524, ollie 0: 6 of 325, air -45: 4 of 471, ollie -70: 3 of 261)
  16 Upper Eight               through drawn board 5 of 1433 (air -45: 1 of 120, air 70: 1 of 96, ollie 70: 1 of 54, air -70: 1 of 69); turned at once 1 of 1433 (air -70: 1 of 69); hard landing 4 of 1433 (air -45: 3 of 120, air 45: 1 of 105)
  17 Lower Eight               through drawn board 5 of 1168 (air -45: 2 of 91, air -70: 2 of 54, air 70: 1 of 65)
  outfall/Outfall and levee    through drawn board 5 of 30431 (air -70: 2 of 1516, air 70: 1 of 1560, ollie 70: 1 of 634, roll on 180: 1 of 1998); lost the ground 5 of 30431 (stuck: 3 of 699, roll on along an edge of it: 2 of 1254); drawn apart 1 of 30431 (ollie -70: 1 of 645); hard landing 50 of 30431 (roll on any: 27 of 1344, air 70: 6 of 1560, air -70: 5 of 1516, air -45: 3 of 1649)
  95 Viaduct Pier Two          through drawn board 4 of 9482 (out: 2 of 886, air -70: 1 of 602, ollie 0: 1 of 327); lost the ground 17 of 9482 (roll on 90: 8 of 585, roll on 270: 6 of 585, roll on any: 2 of 390, roll on along an edge of it: 1 of 388); turned in passing 1 of 9482 (stuck: 1 of 156); stopped 2 of 9482 (air -70: 1 of 602, roll on any: 1 of 390); drawn apart 1 of 9482 (ollie 0: 1 of 327); hard landing 31 of 9482 (ollie 0: 5 of 327, roll on any: 5 of 390, air -70: 4 of 602, air 70: 4 of 537)
  185 Rack Wall                through drawn board 3 of 2558 (air 0: 3 of 212); lost the ground 7 of 2558 (roll on along an edge of it: 4 of 46, ollie -45: 2 of 100, ollie -70: 1 of 104); stopped 3 of 2558 (air 0: 3 of 212); drawn apart 7 of 2558 (air -70: 2 of 215, ollie -70: 2 of 104, air -45: 1 of 206, ollie -45: 1 of 100); hard landing 6 of 2558 (roll on any: 4 of 46, air -70: 2 of 215)
  20 Upper Handrail            through drawn board 3 of 1947 (air 0: 1 of 125, ollie 45: 1 of 43, ollie -45: 1 of 58); turned at once 1 of 1947 (roll on 270: 1 of 114); stopped 2 of 1947 (ollie 45: 1 of 43, ollie -70: 1 of 53); drawn apart 1 of 1947 (roll at 0: 1 of 94)
  21 Lower Handrail            through drawn board 3 of 1989 (air 0: 1 of 117, ollie -45: 1 of 52, roll on any: 1 of 68); turned at once 1 of 1989 (roll on 270: 1 of 102); stopped 2 of 1989 (air -70: 1 of 115, ollie 0: 1 of 60); drawn apart 2 of 1989 (air 70: 1 of 116, ollie 70: 1 of 46); hard landing 1 of 1989 (roll on any: 1 of 68)
  28 West Mouth                through drawn board 3 of 6274 (out: 2 of 924, roll at 0: 1 of 54); lost the ground 35 of 6274 (roll on 90: 14 of 450, roll on any: 9 of 300, roll on 270: 6 of 450, air 70: 3 of 319); stopped 2 of 6274 (out: 2 of 924); stall stop 1 of 6274 (roll on any: 1 of 300); hard landing 11 of 6274 (roll on any: 4 of 300, air -70: 2 of 370, ollie 0: 2 of 199, air 45: 1 of 356)
  40 Basin Stairs              through drawn board 3 of 612 (air -45: 3 of 56); turned at once 9 of 612 (roll at 45: 4 of 25, roll at -45: 4 of 20, air 70: 1 of 29); hard landing 1 of 612 (air 70: 1 of 29)
  96 Viaduct Pier Three        through drawn board 3 of 9522 (air 45: 1 of 594, ollie 0: 1 of 324, out: 1 of 886); lost the ground 20 of 9522 (roll on 270: 7 of 588, roll on 90: 7 of 588, roll on along an edge of it: 2 of 392, air -70: 1 of 599); turned at once 1 of 9522 (stuck: 1 of 155); stopped 5 of 9522 (air 70: 1 of 552, ollie -45: 1 of 258, ollie 45: 1 of 291, ollie 70: 1 of 251); drawn apart 1 of 9522 (out: 1 of 886); hard landing 32 of 9522 (out: 6 of 886, roll on any: 5 of 392, air -70: 4 of 599, ollie 0: 3 of 324)
  bounds/Boundary wall         through drawn board 3 of 34561 (ollie -70: 1 of 1485, ollie 0: 1 of 1843, roll on 90: 1 of 735); below 2 of 34561 (air -45: 1 of 3325, air -70: 1 of 3319); off the map 4072 of 34561 (air 70: 540 of 3239, air -45: 363 of 3325, air -70: 361 of 3319, air 45: 332 of 3271); stopped 2 of 34561 (air -70: 1 of 3319, air 70: 1 of 3239); drawn apart 268 of 34561 (air -70: 68 of 3319, air 70: 56 of 3239, ollie -70: 37 of 1485, ollie 70: 34 of 1517); hard landing 97 of 34561 (air -70: 23 of 3319, air 70: 23 of 3239, ollie -70: 16 of 1485, ollie 70: 11 of 1517)
  hall/Turbine hall            through drawn board 3 of 30910 (roll on 180: 1 of 2472, roll on 90: 1 of 2454, roll on any: 1 of 1645); held up 1 of 30910 (ollie -70: 1 of 816); lost the ground 1 of 30910 (ollie 45: 1 of 1041); went up a kerb 1 of 30910 (border air 0: 1 of 100); turned at once 7 of 30910 (roll on 180: 2 of 2472, air -45: 1 of 2140, air -70: 1 of 2015, ollie -70: 1 of 816); stopped 1 of 30910 (air -70: 1 of 2015); drawn apart 8 of 30910 (roll on any: 4 of 1645, air 70: 2 of 2044, air -70: 1 of 2015, air 45: 1 of 2104); hard landing 25 of 30910 (roll on any: 6 of 1645, air -70: 4 of 2015, air 45: 4 of 2104, air 70: 3 of 2044)
  125 Outfall North Wall       through drawn board 2 of 3183 (air -45: 1 of 142, roll on any: 1 of 152); got out 50 of 3183 (out: 50 of 605); off the map 51 of 3183 (out: 47 of 605, roll on any: 2 of 152, roll on 0: 1 of 228, roll on 90: 1 of 222); lost the ground 17 of 3183 (roll on along an edge of it: 15 of 146, roll on 270: 2 of 222); stopped 1 of 3183 (roll on any: 1 of 152); drawn apart 2 of 3183 (out: 2 of 605); stall stop 1 of 3183 (roll on any: 1 of 152); hard landing 10 of 3183 (ollie 0: 3 of 83, air -70: 2 of 144, out: 2 of 605, ollie -45: 1 of 71)
  148 Fish Steps Three         through drawn board 2 of 513 (air -45: 1 of 45, air 70: 1 of 25); hard landing 2 of 513 (air -70: 1 of 25, ollie 70: 1 of 13)
  162 Pool Wall East           through drawn board 2 of 6487 (ollie -70: 2 of 178); turned in passing 1 of 6487 (stuck: 1 of 165); stopped 1 of 6487 (roll on 0: 1 of 333); drawn apart 6 of 6487 (air 0: 1 of 421, ollie 0: 1 of 198, roll on any: 1 of 222, roll at -70: 1 of 316); hard landing 3 of 6487 (air 45: 1 of 312, roll on any: 1 of 222, roll at 0: 1 of 382)
  165 Plaza Parapet            through drawn board 2 of 1895 (air 70: 2 of 106); drawn apart 2 of 1895 (air 70: 1 of 106, ollie -70: 1 of 44); hard landing 5 of 1895 (roll at -70: 3 of 137, ollie 0: 1 of 55, roll on any: 1 of 44)
  166 Retaining Wall Ledge     through drawn board 2 of 2436 (ollie 70: 1 of 81, out: 1 of 28); turned in passing 2 of 2436 (roll at 70: 1 of 128, side -60: 1 of 21); stopped 12 of 2436 (roll on 180: 3 of 60, stuck: 2 of 38, air -70: 1 of 172, ollie -70: 1 of 82); drawn apart 13 of 2436 (air -70: 4 of 172, air 70: 3 of 168, ollie -70: 3 of 82, air -45: 2 of 162); hard landing 5 of 2436 (air 70: 1 of 168, ollie 45: 1 of 76, roll on 180: 1 of 60, roll on 270: 1 of 60)
  22 Retaining Bank            through drawn board 2 of 4280 (out: 2 of 378); turned at once 1 of 4280 (out: 1 of 378); turned in passing 2 of 4280 (side 50 down: 2 of 28); stopped 81 of 4280 (crest down 0: 46 of 92, crest down 35: 13 of 23, crest up -25: 7 of 23, crest up 0: 7 of 138); hard landing 23 of 4280 (out: 8 of 378, air -70: 3 of 187, roll on any: 3 of 168, air 0: 2 of 208)
  35 Basin North-east Corner   through drawn board 2 of 4961 (ollie -45: 1 of 122, out: 1 of 770); got out 36 of 4961 (out: 36 of 770); off the map 26 of 4961 (out: 25 of 770, roll on any: 1 of 256); lost the ground 1 of 4961 (roll on 270: 1 of 384); stall stop 1 of 4961 (roll on any: 1 of 256); hard landing 13 of 4961 (air -45: 3 of 242, out: 3 of 770, roll on any: 2 of 256, air 45: 1 of 297)
  38 East Mouth                through drawn board 2 of 6261 (out: 1 of 924, roll at 0: 1 of 53); lost the ground 32 of 6261 (roll on 270: 14 of 450, roll on 90: 10 of 450, roll on any: 5 of 300, air 70: 2 of 310); drawn apart 1 of 6261 (roll on any: 1 of 300); hard landing 19 of 6261 (out: 4 of 924, air -45: 3 of 323, air -70: 2 of 357, air 45: 2 of 368)
  42 Basin Hubba North         through drawn board 2 of 1210 (air -45: 2 of 52); turned at once 1 of 1210 (side 60: 1 of 33); turned in passing 1 of 1210 (roll at -45: 1 of 44); stopped 1 of 1210 (air -70: 1 of 52); drawn apart 1 of 1210 (roll at 0: 1 of 63); hard landing 3 of 1210 (roll on any: 2 of 32, out: 1 of 76)
  52 Hall West Gable           through drawn board 2 of 12067 (ollie 45: 1 of 658, roll on along an edge of it: 1 of 70); turned in passing 2 of 12067 (roll at 70: 2 of 239); stopped 4 of 12067 (air -45: 1 of 1400, air -70: 1 of 1356, air 70: 1 of 1334, ollie -45: 1 of 708); drawn apart 108 of 12067 (air -70: 27 of 1356, air 70: 25 of 1334, ollie 70: 16 of 631, ollie -70: 9 of 624); hard landing 26 of 12067 (air -70: 8 of 1356, air 70: 8 of 1334, ollie -70: 5 of 624, ollie 45: 2 of 658)
  55 Pit One                   through drawn board 2 of 8198 (out: 2 of 955); lost the ground 4 of 8198 (roll on along an edge of it: 2 of 430, air 70: 1 of 366, roll on any: 1 of 430); drawn apart 1 of 8198 (out: 1 of 955); stall stop 2 of 8198 (roll on any: 2 of 430); hard landing 24 of 8198 (roll on any: 12 of 430, ollie 0: 3 of 266, air -70: 2 of 294, air 45: 2 of 430)
  69 Balcony Hubba             through drawn board 2 of 746 (air -45: 1 of 42, air 70: 1 of 41)
  97 Viaduct Pier Four         through drawn board 2 of 9469 (out: 1 of 886, roll at -70: 1 of 170); lost the ground 18 of 9469 (roll on 270: 7 of 585, roll on 90: 7 of 585, roll on along an edge of it: 2 of 388, air 45: 1 of 562); stopped 3 of 9469 (ollie 45: 1 of 281, roll on along an edge of it: 1 of 388, roll on any: 1 of 390); drawn apart 3 of 9469 (air -70: 1 of 599, air 45: 1 of 562, air 70: 1 of 545); hard landing 21 of 9469 (air -70: 4 of 599, roll on any: 4 of 390, air 70: 3 of 545, ollie 0: 2 of 317)
  basin/Forebay basin          through drawn board 2 of 38003 (roll on 90: 1 of 2925, roll on any: 1 of 1946); lost the ground 5 of 38003 (roll on along an edge of it: 2 of 1932, air 70: 1 of 2419, ollie 45: 1 of 1196, roll on 0: 1 of 2922); turned at once 3 of 38003 (roll on 0: 1 of 2922, roll on 270: 1 of 2925, roll on 90: 1 of 2925); turned in passing 1 of 38003 (roll on 270: 1 of 2925); stopped 3 of 38003 (air 70: 1 of 2419, roll on 0: 1 of 2922, roll on 270: 1 of 2925); drawn apart 8 of 38003 (roll on any: 2 of 1946, air -70: 1 of 2349, air 45: 1 of 2459, air 70: 1 of 2419); stall stop 1 of 38003 (roll on any: 1 of 1946); hard landing 49 of 38003 (roll on any: 23 of 1946, air 70: 9 of 2419, air -70: 4 of 2349, ollie -70: 4 of 1019)
  channel/Tailrace channel     through drawn board 2 of 59280 (roll on 270: 1 of 4746, roll on any: 1 of 3161); off the map 10 of 59280 (roll on 0: 3 of 4764, roll on 180: 2 of 4764, roll on 270: 2 of 4746, roll on 90: 2 of 4746); lost the ground 1 of 59280 (roll on any: 1 of 3161); turned at once 6 of 59280 (roll on 180: 3 of 4764, roll on 270: 2 of 4746, ollie 70: 1 of 1672); drawn apart 1 of 59280 (roll on any: 1 of 3161); hard landing 39 of 59280 (roll on any: 16 of 3161, air 70: 7 of 3948, ollie 70: 5 of 1672, air -70: 3 of 3971)
  fishladder/Fish ladder       through drawn board 2 of 8557 (roll on any: 1 of 423, ollie 45: 1 of 261); off the map 1 of 8557 (roll on 270: 1 of 633); turned at once 2 of 8557 (out: 1 of 744, roll on any: 1 of 423); turned in passing 2 of 8557 (out: 2 of 744); stopped 1 of 8557 (air -45: 1 of 554); drawn apart 2 of 8557 (air -45: 1 of 554, roll on any: 1 of 423); hard landing 3 of 8557 (air -70: 1 of 511, roll on any: 1 of 423, air 70: 1 of 508)
  111 Flip Bucket              through drawn board 1 of 2691 (out: 1 of 236); stopped 1 of 2691 (air 45: 1 of 151); drawn apart 2 of 2691 (roll at -70: 1 of 55, out: 1 of 236); hard landing 5 of 2691 (ollie 45: 2 of 68, ollie 70: 1 of 54, roll on any: 1 of 109, out: 1 of 236)
  147 Fish Steps Two           through drawn board 1 of 483 (air -70: 1 of 28)
  149 Fish Steps Four          through drawn board 1 of 313 (ollie 70: 1 of 6); stopped 1 of 313 (ollie -45: 1 of 15)
  150 Fish Steps Five          through drawn board 1 of 427 (air -70: 1 of 25); went up a kerb 1 of 427 (roll on 0: 1 of 24); hard landing 1 of 427 (air 45: 1 of 28)
  151 Fish Steps Six           through drawn board 1 of 354 (air -70: 1 of 24)
  ... and 166 more

not reached, by reason:
   7237 patches   4903.5 m2  buried: the open side is inside something   e.g. bounds/Boundary wall 727, plaza/Gatehouse Wall 494, fishladder/Towpath Kerb 400, terrace/Undercroft wall 385
   4985 patches   6095.8 m2  buried: nothing below, it faces the ground from under it   e.g. bounds/Boundary wall 2535, plaza/Gatehouse 287, bounds/Far bank 264, spillway/Sluice Gates 184
    289 patches     53.7 m2  air: no room to start; air: way blocked   e.g. fishladder/Eel Rail 120, outfall/River wall 41, forecourt/Bus Rail 20, plaza/Gauge Rail 20
    248 patches     80.9 m2  faces another surface under 0.3 m away   e.g. plaza/Tree 75, hall/Hall South Wall 42, fishladder/Pipe Stack 32, spillway/Sluice Gates 29
    103 patches    324.4 m2  air: no room to start   e.g. outfall/River wall 73, bounds/Far bank 17, fishladder/Eel Rail 5, doubleset/Lower Handrail 3
     26 patches      8.2 m2  air: no room to start; air: way blocked; roll at: no line from the floor   e.g. fishladder/Fish Steps Two 4, hall/Balcony Sixteen 4, fishladder/Fish Steps Three 3, plaza/Tree 3
      7 patches      5.6 m2  air: no room to start; air: way blocked; roll on: no room   e.g. fishladder/Fish pool 4, fishladder/Fish ladder 1, hall/Hall South Wall 1, terrace/Terrace and undercroft 1
      7 patches      1.9 m2  air: no room to start; air: way blocked; roll at: no floor to start on; roll at: no room to start   e.g. bounds/Far bank 3, hall/Balcony Sixteen 2, doubleset/Lower Eight 1, hall/Hall North Wall 1
      3 patches      0.1 m2  air: way blocked; roll at: no line from the floor   e.g. plaza/Tree 3
      2 patches      1.2 m2  air: no room to start; air: way blocked; buried: the open side is inside something; roll at: no line from the floor   e.g. terrace/Undercroft front 2
      2 patches      0.2 m2  air: no room to start; air: way blocked; roll at: no room to start   e.g. hall/Balcony Handrail 1, fishladder/Fish Steps Four 1
      1 patches      0.4 m2  air: no room to start; air: way blocked; roll at: no room to start; roll at: way blocked   e.g. hall/Balcony Sixteen 1
      1 patches      0.4 m2  air: no room to start; roll at: no line from the floor   e.g. fishladder/Counting House 1
      1 patches      0.3 m2  air: no room to start; roll at: no room to start; roll at: way blocked   e.g. hall/Hall Drums 1
```

## Edges

```
EDGES  level 45fea00589  simulation c3a424e0  258 of 258 edges, 2055 m, 1554 points, 0 of them more than 3 cm from any collision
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
SEEN AND SOLID  level 45fea00589, picture be20ac51: 394728 solid triangles, 4976707 drawn (of every placed model the nearest of its kinds); 79 s
within reach of somebody who rides (at most 2 m over ground that can be rolled to, not inside anything):
solid and not drawn within 5 cm (an invisible wall): 879405 points looked at; things: 0
drawn and nothing solid within 5.6 cm (ridden through): 204209 points looked at (and 72547 of what gives way: plants, stains, water, light); things: 0
lines that can be ground: 258, looked at in 8320 points; half of them within 0.2 cm of something drawn, 95 in 100 within 0.5 cm, all within 1.0 cm; more than 2.5 cm off: 0
```

## Lines

```
LINES  level 45fea00589  simulation c3a424e0  programs a8c8: 19 rounds, 177860 tries, 128.9 hours of skating
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 19693
  planned: 43 (10 named in the design and 33 gaps): MORE than planned
  by number of obstacles: 3: 985, 4: 678, 5: 553, 6: 595, 7: 598, 8: 719, 9: 804, 10: 1025, 11: 1312, 12: 1522, 13: 1654, 14: 1603, 15: 1566, 16: 1454, 17: 1210, 18: 1049, 19: 827, 20: 604, 21: 388, 22: 259, 23: 166, 24: 111, 25: 10, 26: 1
  7308 begin at a spawn, 12385 on a run-up; median length 52.3 s
  longest: 26 obstacles in 73.2 s, worth 170664: Upper Haul Gap > Basin North-east Corner > Basin North Wall > Basin Hip > Basin Shoulder > Gauge Pool > Valve Cap > The Weighbridge > Upper Eight > Lower Eight > Marble One > Crane Rail > gap Off the Terrace > Viaduct Pier Three > The Weir > Viaduct Pier Two > Pipe Bridge > Viaduct Pier One > West Drain > River Parapet 4 > River Parapet 3 > Outfall South Wall > Outfall Corner > Outfall East Wall > Outfall Hip > Outfall North Wall
  worth most: 233100 (25 obstacles, 100.2 s): The Fan > Crane Rail > Marble One > Forecourt Bank West > Viaduct Pier One > The Elbow > Retaining Wall Ledge > Retaining Bank > The Weighbridge > Basin Hubba South > The Slip > Gate Pier > Basin East Wall > Sluice Gates > Haul Kerb > Outfall North Wall > Gauge House > River Parapet 1 > River Parapet 2 > River Parapet 3 > River Parapet 4 > Wing Wall > Terrace Ledge Two > Pit One > The Headrace
obstacles landed: 181 of 182; gaps landed: 25 of 25 (by name); different tricks: 1580
moves tried and landed: up 6583 of 43674, grind 19171 of 39040, pad 6266 of 23411, lip 6108 of 15221, flat 10192 of 15127, over 6027 of 10293, gap 3881 of 7672, wall 3347 of 5736, slappy 186 of 502

never landed (1):
  Crates                             pad      ways   0 tries    0  the program found no way onto it
landed, but in no line of three (3):
  Arch Bank Middle                   bank     landed    1
  Control Balcony                    ledge    landed    9
  Roll-in                            bank     landed   43

from obstacle to obstacle: 3668 different pairs, 39719 times; 53.7% of the times on pairs that take under 3 s on the average; median pair 3.71 s
slow to leave (mean over 3 s, or never under 2 s): 102
  20005                              mean 8.7 s, fastest 5.4 s, 4 different next, 4 times
  Landing Parapet                    mean 5.4 s, fastest 0.0 s, 37 different next, 646 times
  Landing Stage                      mean 5.4 s, fastest 0.1 s, 22 different next, 690 times
  Haul Parapet Bottom                mean 5.0 s, fastest 0.0 s, 32 different next, 607 times
  Counting House                     mean 4.9 s, fastest 1.2 s, 18 different next, 157 times
  Outfall North Wall                 mean 4.9 s, fastest 0.0 s, 39 different next, 259 times
  River Parapet 6                    mean 4.7 s, fastest 0.6 s, 13 different next, 95 times
  20006                              mean 4.6 s, fastest 4.6 s, 1 different next, 1 times
  Road Barriers                      mean 4.5 s, fastest 0.1 s, 10 different next, 105 times
  20000                              mean 4.5 s, fastest 3.5 s, 3 different next, 6 times
  River Parapet 3                    mean 4.5 s, fastest 0.0 s, 40 different next, 283 times
  gap Elbow to the Steps             mean 4.5 s, fastest 2.9 s, 2 different next, 5 times
  Screens Quarter                    mean 4.4 s, fastest 0.2 s, 25 different next, 125 times
  Stoplogs                           mean 4.4 s, fastest 0.4 s, 7 different next, 31 times
  Generator Plinth                   mean 4.4 s, fastest 1.3 s, 11 different next, 23 times
  River Parapet 4                    mean 4.3 s, fastest 0.0 s, 31 different next, 311 times
  Basin North-east Corner            mean 4.3 s, fastest 0.0 s, 27 different next, 164 times
  River Parapet 1                    mean 4.2 s, fastest 0.5 s, 25 different next, 228 times
  Gauge House                        mean 4.2 s, fastest 1.9 s, 15 different next, 163 times
  Hall West Gable                    mean 4.2 s, fastest 0.1 s, 13 different next, 33 times
landed three times or more, and nothing ever came after: gap Upper Eight (361), gap Lower Eight (221), gap Fish Steps One (154), gap Fish Steps Two (146), gap Fish Steps Three (116), gap Fish Steps Four (159), gap Fish Steps Five (141), gap Fish Steps Six (160), gap Basin Seventeen (117), gap Balcony Sixteen (142), gap Over the Weir (2362), gap Over the Weir (2362), gap Basin Hip Transfer (57), gap Outfall Hip Transfer (45), gap Headwall Drop (24), gap Off the Terrace (547), gap Off the Terrace (547), gap Off the Terrace (547), gap Haul Road Drop (243)
only one or two different next ones: gap Headwall Drop (1 next, 4 times), 20012 (1 next, 4 times), 20006 (1 next, 1 times), Arch Bank East (1 next, 1 times), 20009 (1 next, 1 times), Undercroft Bank East (1 next, 1 times), Roll-in (1 next, 1 times), 20010 (1 next, 1 times), gap Elbow to the Steps (2 next, 5 times), gap Parapet Drop (2 next, 2 times), Pallets (2 next, 2 times)
```

## Jitter

```
JITTER  54 lines (54 of them cover every obstacle that is in one), as they are on their tapes: 54
every press and release moved by up to 0.1 s on its own, 20 times a line; the line lands = nobody falls or stumbles, all its obstacles in one line
  the middle line lands in 35.0% by place (hands that press when they get there), 22.5% by the clock, steering and balance corrected, 10.0% as on the tape
  of all plays: 40.3%, 31.9%, 18.6%; lines that land in more than half of their plays: 16 of 54 (30%) by place, 10 of 54 (19%) by the clock
  the same tricks by the same names: 34.9%, 28.6%, 17.1%; tricks landed in order before the first that was not: 53.1%, 49.0%, 39.6%
everything shifted together, the line lands: -0.10 s: 29.6%, 20.4%, 9.3%; -0.05 s: 50.0%, 44.4%, 27.8%; +0.05 s: 57.4%, 51.9%, 24.1%; +0.10 s: 35.2%, 29.6%, 18.5%
the same 54 lines practised (every press moved to the middle of its window first), by place: the middle line lands in 50.0%, of all plays 45.8%, 23 of 54 lines in more than half of their plays; same tricks 40.8%; at up to 0.05 s the line lands in 64.3%
the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):
  10>46>45                     0 of 20 by place, 3 of 20 by the clock
       8 times  tick   522  AIR    no spin: he jumped and landed, and it did not count as that one   (Backside 180, trick 3 of 3)
       5 times  tick   566  RIDE   no spin: he jumped and landed, and it did not count as that one   (Backside 180, trick 3 of 3)
       2 times  tick   300  AIR    fell: Hung up on the ledge   (Frontside 50-50, trick 2 of 3)
  76>82>27                     1 of 20 by place, 0 of 20 by the clock
       9 times  tick   767  AIR    no flip: he jumped and landed, and it did not count as that one   (Switch Hardflip, trick 4 of 4)
       3 times  tick   217  RIDE   no flip: he jumped and landed, and it did not count as that one   (Frontside Shove-It, trick 1 of 4)
       2 times  tick   223  GRIND  no flip: he locked on something else, or too short   (Frontside Shove-It, trick 1 of 4)
  16>17>23                     1 of 20 by place, 1 of 20 by the clock
       5 times  tick   334  RIDE   no spin: he jumped and landed, and it did not count as that one   (Frontside 180, Upper Eight, trick 1 of 3)
       4 times  tick   293  AIR    fell: Landed sideways   (Frontside 180, Upper Eight, trick 1 of 3)
       2 times  tick   332  AIR    no spin: he jumped and landed, and it did not count as that one   (Frontside 180, Upper Eight, trick 1 of 3)
  49>46>44                     1 of 20 by place, 1 of 20 by the clock
       4 times  tick   593  RIDE   stumbled: Knocked the ledge   (Backside 50-50, trick 3 of 4)
       3 times  tick   608  AIR    no grind: he had not jumped, or not come down   (Backside 50-50, trick 3 of 4)
       3 times  tick   643  AIR    no flip: he jumped and landed, and it did not count as that one   (Pop Shove-It, trick 4 of 4)
  11>16>21                     2 of 20 by place, 0 of 20 by the clock
       6 times  tick   565  RIDE   no flip: he jumped and landed, and it did not count as that one   (Switch Laser Flip, Upper Eight, trick 3 of 4)
       4 times  tick   401  RIDE   stumbled: Knocked the hubba   (Switch Laser Flip, Upper Eight, trick 3 of 4)
       2 times  tick   305  AIR    fell: Landed sideways   (Backside 180, trick 1 of 4)
  56>55>54>70>68               2 of 20 by place, 0 of 20 by the clock
       4 times  tick  1079  RIDE   stumbled: Knocked the steps   (Backside Crooked Grind, trick 3 of 4)
       3 times  tick  1230  AIR    no air: he bumped into something   (Backside Flip, trick 4 of 4)
       2 times  tick  1039  AIR    fell: Hung up on the hubba   (Backside Crooked Grind, trick 3 of 4)
  98>96>76>73                  2 of 20 by place, 1 of 20 by the clock
       5 times  tick   722  RIDE   no grab: he jumped and landed, and it did not count as that one   (Tailgrab, trick 3 of 4)
       3 times  tick   713  RIDE   fell: Caught the hubba   (Backside 180, trick 4 of 4)
       2 times  tick   197  AIR    no grab: he jumped and landed, and it did not count as that one   (Nosegrab, Over the Weir, trick 1 of 4)
  10027>78>131                 2 of 20 by place, 2 of 20 by the clock
       4 times  tick   227  RIDE   no spin: he jumped and landed, and it did not count as that one   (Backside 360, Off the Terrace, trick 1 of 4)
       4 times  tick   645  AIR    no spin: he jumped and landed, and it did not count as that one   (Frontside 180, trick 4 of 4)
       3 times  tick   225  AIR    no spin: he had not jumped, or not come down   (Backside 360, Off the Terrace, trick 1 of 4)
  84>82>27                     2 of 20 by place, 2 of 20 by the clock
       6 times  tick   595  RIDE   fell: Hit the wall   (Laser Flip to Backside 50-50, trick 3 of 4)
       6 times  tick   626  RIDE   the line closed   (Laser Flip to Backside 50-50, trick 3 of 4)
       2 times  tick   815  AIR    no flip or spin into a grind: he had not jumped, or not come down   (Laser Flip to Backside 50-50, trick 3 of 4)
  69>55>10027                  3 of 20 by place, 1 of 20 by the clock
      10 times  tick   701  RIDE   no flip: he jumped and landed, and it did not count as that one   (Frontside Shove-It, trick 3 of 4)
       2 times  tick   201  AIR    fell: Came down on the stairs   (360 Flip to Frontside Nosegrind, trick 1 of 4)
       2 times  tick   279  RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock (late)   (360 Flip to Frontside Nosegrind, trick 1 of 4)
what went wrong first in the plays that did not land, over all lines as they are (by place; kind of trick that was due, where he was, what; a play to look at):
    77 times in 18 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "57>59>96" --play 3 (Backside 180 35, Frontside 180 12, Switch Backside 180 9)
    50 times in 12 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "38>37>36" --play 8 (Frontside Shove-It 21, Hardflip 7, Switch Laser Flip, Upper Eight 6)
    45 times in 13 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "98>96>76>73" --play 0 (Backside 180 27, Frontside 180 11, Switch Frontside 180 Pop Shove-It 2)
    37 times in  6 lines  grab                           RIDE   no grab: he jumped and landed, and it did not count as that one   e.g. --key "98>96>76>73" --play 1 (Melon, Off the Slip 16, Stalefish 10, Tailgrab 5)
    31 times in  9 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "49>46>44" --play 6 (Inward Heelflip 10, Switch Hardflip 9, Pop Shove-It 4)
    31 times in 15 lines  spin                           AIR    fell: Landed sideways   e.g. --key "57>59>96" --play 18 (Backside 180 13, Frontside 180 6, Frontside 180, Upper Eight 4)
    16 times in  8 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "38>37>36" --play 7 (Backside Crooked Grind 6, Backside 50-50 5, Frontside Smith Grind 2)
    14 times in  3 lines  flip                           RIDE   stumbled: Knocked the ledge   e.g. --key "49>47>51" --play 4 (Hardflip 9, Switch Frontside Shove-It 5)
    13 times in  6 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "64>58>65" --play 0 (Nosegrab to Backside 50-50 4, Backside 180 to Switch Frontside Smith Grind 2, Laser Flip to Backside 50-50 2)
     9 times in  3 lines  flip or spin into a grind      RIDE   the line closed   e.g. --key "64>58>65" --play 4 (Laser Flip to Backside 50-50 6, Inward Heelflip to Backside 5-0 2, Hardflip to Frontside Smith Grind 1)
     9 times in  3 lines  air                            RIDE   no air: he jumped and landed, and it did not count as that one   e.g. --key "56>55>54>70>68" --play 3 (Off the Terrace 5, Backside Flip 2, Switch Ollie, Off the Terrace 2)
     8 times in  5 lines  grind                          AIR    stumbled: Clipped the ledge   e.g. --key "49>46>44" --play 3 (Backside 50-50 4, Frontside 50-50 1, Frontside Shove-It 1)
     8 times in  4 lines  flip or spin into a grind      RIDE   no flip or spin into a grind: he landed beside it or on it and did not lock (late)   e.g. --key "64>58>65" --play 3 (Switch Frontside 180 to Backside Crooked Grind 2, Backside 180 to Switch Frontside Smith Grind 2, Switch Laser Flip to Switch Frontside 5-0 2)
     8 times in  3 lines  flip                           RIDE   the line closed   e.g. --key "56>55>54>61" --play 0 (Heelflip 4, Switch Frontside Shove-It, Fish Steps Five 2, Frontside Shove-It 2)
     7 times in  1 lines  grind                          AIR    fell: Clipped the block   e.g. --key "20>17>193" --play 0 (Frontside 50-50 7)
     7 times in  1 lines  slide                          AIR    no slide: he locked on something else, or too short   e.g. --key "21>24>107" --play 0 (Frontside Boardslide 7)
what went wrong first in the plays that did not land, over all lines practised (by place; kind of trick that was due, where he was, what; a play to look at):
    76 times in 15 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "57>59>96" --play 1 (Backside 180 37, Frontside 180 18, Frontside 180, Upper Eight 8)
    59 times in 14 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "98>96>76>73" --play 4 (Backside 180 26, Frontside 180 20, 360 Flip 6)
    51 times in 13 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "38>37>36" --play 0 (Frontside Shove-It 16, Switch Laser Flip, Upper Eight 12, Pop Shove-It 6)
    31 times in 15 lines  spin                           AIR    fell: Landed sideways   e.g. --key "57>59>96" --play 9 (Switch Backside 180 8, Backside 180 7, Frontside 180 4)
    30 times in 11 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "49>46>44" --play 12 (Switch Hardflip 10, Inward Heelflip 8, Frontside Shove-It 4)
    26 times in  7 lines  grab                           RIDE   no grab: he jumped and landed, and it did not count as that one   e.g. --key "98>96>76>73" --play 2 (Melon, Off the Slip 10, Crail 5, Tailgrab 3)
    12 times in  8 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "38>37>36" --play 10 (Backside Crooked Grind 4, Backside 50-50 3, Frontside Smith Grind 2)
    10 times in  1 lines  flip or spin into a grind      RIDE   fell: Hit the wall   e.g. --key "84>82>27" --play 1 (Laser Flip to Backside 50-50 10)
     9 times in  2 lines  grind                          AIR    no grind: he locked on something else, or too short   e.g. --key "20>17>193" --play 3 (Frontside 50-50 7, Backside Crooked Grind 2)
     9 times in  2 lines  flip                           AIR    no flip: he had not jumped, or not come down   e.g. --key "49>46>44" --play 13 (Inward Heelflip 7, Pop Shove-It 2)
     9 times in  2 lines  wall                           RIDE   stumbled: Knocked the wall   e.g. --key "2>20000>185" --play 2 (Wallride 9)
     8 times in  1 lines  flip                           RIDE   stumbled: Knocked the rail   e.g. --key "17>22>150" --play 4 (Switch Frontside Shove-It, Fish Steps Five 8)
     7 times in  3 lines  grab                           RIDE   stumbled: Knocked the ledge   e.g. --key "57>59>96" --play 4 (Melon 3, Tailgrab 2, Switch Stalefish, Fish Steps Five 2)
     7 times in  4 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "64>58>65" --play 3 (Backside 180 to Switch Backside 5-0 2, Backside 180 to Switch Frontside Smith Grind 2, Hardflip to Frontside Smith Grind 1)
     7 times in  3 lines  grab                           AIR    no grab: he jumped and landed, and it did not count as that one   e.g. --key "98>96>76>73" --play 0 (Nosegrab, Over the Weir 3, Melon, Off the Slip 2, Tailgrab 1)
     7 times in  2 lines  flip                           GRIND  no flip: he locked on something else, or too short   e.g. --key "17>22>150" --play 0 (Frontside Shove-It 6, Switch Frontside Shove-It, Fish Steps Five 1)
the line closed first in 22 plays: in 15 of them everything before was as on the tape (7 where the tape itself had less than 0.5 s left; e.g. --key "57>59>96" --play 1); in the others something else had come first: slide instead of grind 3 (e.g. --key "56>55>54>61" --play 0), another grind instead of that one 2 (e.g. --key "13>46>43" --play 12), spin instead of air 1 (e.g. --key "10008>39>36" --play 11), spin instead of flip or spin into a grind 1 (e.g. --key "69>55>10027" --play 12)
how near the lines are to closing as they are on their tapes: of 95 waits between two tricks (rolling) the line has less than 0.3 s left in 4, less than 0.5 s in 7, less than 1.0 s in 24
on bars: 402 locks in the shaken plays, 0 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.000 m
what ended the line (by sight): an obstacle was missed 306, the line closed 44, fell: Landed sideways 42, stumbled: Knocked the ledge 34, stumbled: Knocked the wall 24, fell: Board still turning 15, stumbled: Knocked the hubba 15, stumbled: Clipped the ledge 14, stumbled: Knocked the rail 14, fell: Came down on the stairs 13, fell: Hit the rail 11, fell: Landed before the catch 11, fell: Hung up on the rail 11, fell: Hit the wall 10
what came instead of the first trick that was not the same: another flip or spin into a grind instead of that one 89, another grind instead of that one 54, slide instead of grind 54, another grab instead of that one 41, fell: Landed sideways 34, air instead of grind 30, grind instead of slide 27, another flip instead of that one 26, another air instead of that one 26, spin instead of flip or spin into a grind 21, stumbled: Knocked the ledge 20, stumbled: Knocked the wall 17, another spin instead of that one 16, grind instead of flip or spin into a grind 15
most fragile first (by sight, share of the times the trick was landed when all before it was):
  flip or spin into a grind     52.3%  of 346
  grind                         55.1%  of 432
  slide                         58.3%  of 96
  revert                        68.8%  of 16
  wall                          69.9%  of 73
  grab                          75.5%  of 278
  manual                        75.6%  of 78
  spin                          82.5%  of 508
  air                           84.8%  of 263
  flip                          90.7%  of 653
windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong
  RIGHT down     before revert                          1     0% 100% 100% 100%   same   0% 100% 100% 100%   early: nothing more landed 2
  POP up         before slide                           5    60%  80%  60%  60%   same  40%  60%  60%  40%   late: nothing more landed 3, late: air instead of slide 3, early: air instead of slide 2
  POP down       before slide                           6    67%  83%  83%  83%   same  67%  83%  83%  83%   early: fell: Hung up on the rail 3, early: nothing more landed 2, late: air instead of slide 2
  FLIP down      before slide                           2    50%  50% 100% 100%   same  50%  50% 100% 100%   early: nothing more landed 4
  POP up         before flip or spin into a grind      26    81%  92%  96%  77%   same  50%  85%  65%  50%   late: spin instead of flip or spin into a grind 5, early: spin instead of flip or spin into a grind 3, late: grind instead of flip or spin into a grind 3
  POP up         before grind                          36    78% 100%  97%  86%   same  58%  75%  67%  64%   early: air instead of grind 7, late: air instead of grind 4, late: fell: Hit the rail 3
  POP up         before grab                           16    94%  94% 100%  75%   same  94%  94%  88%  56%   late: another grab instead of that one 5, early: another grab instead of that one 4
  POP up         before flip                           20    95% 100% 100%  80%   same  85%  85%  50%  65%   late: another flip instead of that one 4, early: another flip instead of that one 2, late: nothing more landed 1
  LOCK up        before flip                           13    92%  92%  92%  92%   same  92%  92%  92%  92%   early: another flip instead of that one 4, late: another flip instead of that one 4
  FLIP down      before flip                           37    86%  97% 100% 100%   same  81%  97% 100% 100%   early: nothing more landed 4, early: air instead of flip 3, early: fell: Board still turning 2
  LEFT down      before spin                           15    93%  93% 100%  93%   same  93%  93% 100%  93%   early: nothing more landed 4, late: fell: Landed sideways 1
  LEFT up        before spin                           15    93% 100% 100%  93%   same  93% 100% 100%  93%   early: the line closed 1, late: fell: Landed sideways 1
  POP up         before spin                           24    88% 100% 100% 100%   same  83%  92%  92% 100%   early: air instead of spin 2, early: nothing more landed 1, early: manual instead of spin 1
  FLIP down      before flip or spin into a grind      20    90%  95% 100% 100%   same  75%  90%  95%  95%   early: grind instead of flip or spin into a grind 6
  POP down       before grab                           16    94%  94% 100% 100%   same  94%  94% 100% 100%   early: another grab instead of that one 4
  RIGHT up       before spin                           18   100% 100% 100%  94%   same 100% 100% 100%  94%   late: fell: Landed sideways 1
  LOCK down      before flip or spin into a grind      21   100% 100% 100%  95%   same 100% 100% 100%  95%   late: spin instead of flip or spin into a grind 1
  POP down       before spin                           24   100% 100% 100%  96%   same 100% 100% 100%  96%   late: another spin instead of that one 1
  POP down       before flip or spin into a grind      26   100% 100% 100%  96%   same  96%  96%  96%  96%   late: air instead of flip or spin into a grind 1, late: spin instead of flip or spin into a grind 1
  FLIP up        before flip                           49   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip                           19   100% 100% 100% 100%   same 100% 100% 100% 100%   late: fell: Landed before the catch 1, late: nothing more landed 1
  FLIP up        before flip or spin into a grind      12   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before grind                          27   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before grind                          36   100% 100% 100% 100%   same  94%  97%  92%  97%   
  LOCK up        before air                            18   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB down      before grab                           17   100% 100% 100% 100%   same  94% 100% 100% 100%   
  GRAB up        before grab                           17   100% 100% 100% 100%   same 100% 100% 100% 100%   
  RIGHT down     before spin                           18   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before spin                           11   100% 100% 100% 100%   same 100% 100% 100% 100%   
broke on: Frontside Smith Grind 49, Backside 50-50 31, Backside 180 28, Frontside 50-50 22, Ollie 22, Backside Crooked Grind 22, Backside 180 to Switch Backside 50-50 21, Frontside 180 20, Laser Flip to Backside 50-50 20, Manual 19, Frontside Nosegrind 19, Backside Nosegrind 18
```

## Lines as a person plans them

```
LINES  level 45fea00589  simulation c3a424e0  programs f369: 16 rounds, 34940 tries, 25.0 hours of skating
only moves that also land 6 times out of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, are kept: 7340 of 12874 (grind 1173 of 3450, flat 1831 of 2118, up 1264 of 1845, pad 781 of 1694, gap 812 of 1217, lip 845 of 1128, over 349 of 985, wall 266 of 403, slappy 19 of 34)
  and nothing is counted with less than 1.0 s left of the line's time: 4237 moves came too late for that
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 679
  planned: 43 (10 named in the design and 33 gaps): MORE than planned
  by number of obstacles: 3: 240, 4: 164, 5: 105, 6: 81, 7: 48, 8: 26, 9: 10, 10: 2, 11: 3
  190 begin at a spawn, 489 on a run-up; median length 11.2 s
  longest: 11 obstacles in 26.8 s, worth 32417: Sluice Gates > Basin East Wall > Basin South-east Corner > East Mouth > East Penstock > Pit Two > gap Off the Terrace > Viaduct Pier Three > The Weir > Viaduct Pier Two > West Drain
  worth most: 32417 (11 obstacles, 26.8 s): Sluice Gates > Basin East Wall > Basin South-east Corner > East Mouth > East Penstock > Pit Two > gap Off the Terrace > Viaduct Pier Three > The Weir > Viaduct Pier Two > West Drain
obstacles landed: 180 of 182; gaps landed: 25 of 25 (by name); different tricks: 1071
moves tried and landed: up 1292 of 8891, grind 3763 of 7274, pad 1240 of 4620, lip 1479 of 3506, flat 2150 of 2957, over 1251 of 1993, gap 1079 of 1910, wall 509 of 794, slappy 35 of 85

never landed (2):
  Arch Bank Middle                   bank     ways   8 tries  121  up: stumbled (26); up: fell: Hit the wall (20); up: not enough speed for it (20)
  Crates                             pad      ways   0 tries    0  the program found no way onto it
landed, but in no line of three (37):
  The Wave                           bank     landed   15
  gap Balcony Sixteen                gap      landed   33
  gap Over the Pool                  gap      landed   12
  gap Spout Gap                      gap      landed   15
  gap Outfall Hip Transfer           gap      landed    9
  gap Headwall Drop                  gap      landed    8
  gap Parapet Drop                   gap      landed   14
  gap Off the Forecourt              gap      landed   22
  gap Elbow to the Steps             gap      landed    5
  East Tree Planter                  ledge    landed   45
  Levee Bank Five                    bank     landed   10
  East Brick Bank                    bank     landed   51
  Arch Bank West                     bank     landed    1
  Arch Bank East                     bank     landed    4
  West Hubba                         hubba    landed   49
  Undercroft Passage                 bank     landed    6
  Pallets                            pad      landed   60
  Stoplogs                           ledge    landed   31
  Gatehouse Wall                     wall     landed   28
  Upper Handrail                     rail     landed   52
  Lower Handrail                     rail     landed   34
  Retaining Bank                     bank     landed    7
  West Pipe Back                     bump     landed   13
  East Pipe Back                     bump     landed    9
  Hall West Gable                    wall     landed   21
  Draft Trench West                  quarter  landed   18
  Draft Trench East                  quarter  landed   14
  Generator Plinth                   ledge    landed   43
  Bus Gallery                        ledge    landed   42
  Control Balcony                    ledge    landed    2
  Roll-in                            bank     landed    9
  Balcony Sixteen                    stairs   landed   42
  Balcony Handrail                   rail     landed   36
  Undercroft Bank West               bank     landed    1
  Undercroft Bank East               bank     landed    2
  The Turnaround                     bank     landed    6
  Undercroft Ledge West              ledge    landed   37

from obstacle to obstacle: 616 different pairs, 2268 times; 76.7% of the times on pairs that take under 3 s on the average; median pair 2.33 s
slow to leave (mean over 3 s, or never under 2 s): 47
  West Drain                         mean 6.8 s, fastest 3.7 s, 3 different next, 4 times
  Basin South-west Corner            mean 5.1 s, fastest 5.1 s, 1 different next, 2 times
  Baffle 4                           mean 4.8 s, fastest 1.6 s, 4 different next, 4 times
  The Headrace                       mean 4.7 s, fastest 0.1 s, 5 different next, 7 times
  River Parapet 2                    mean 4.7 s, fastest 4.1 s, 2 different next, 3 times
  East Brick Bank                    mean 4.5 s, fastest 4.4 s, 2 different next, 2 times
  Hall East Gable                    mean 4.3 s, fastest 1.5 s, 2 different next, 2 times
  Planter One                        mean 4.0 s, fastest 0.9 s, 6 different next, 9 times
  Stoplog Slab East                  mean 4.0 s, fastest 2.5 s, 2 different next, 4 times
  River Parapet 5                    mean 4.0 s, fastest 1.4 s, 5 different next, 12 times
  Marble One                         mean 4.0 s, fastest 3.4 s, 3 different next, 3 times
  Transformer Pads                   mean 4.0 s, fastest 4.0 s, 1 different next, 1 times
  West Draft Bank                    mean 3.9 s, fastest 3.9 s, 1 different next, 1 times
  Pit Two                            mean 3.9 s, fastest 2.5 s, 4 different next, 7 times
  River Parapet 3                    mean 3.8 s, fastest 2.2 s, 5 different next, 8 times
  gap Balcony Drop                   mean 3.8 s, fastest 0.7 s, 6 different next, 12 times
  Pit One                            mean 3.8 s, fastest 1.6 s, 4 different next, 7 times
  gap Off the Sill                   mean 3.5 s, fastest 0.0 s, 5 different next, 6 times
  Outfall North Wall                 mean 3.5 s, fastest 0.8 s, 4 different next, 11 times
  Basin Hip                          mean 3.5 s, fastest 1.9 s, 7 different next, 16 times
landed three times or more, and nothing ever came after: The Wave (15), Gatehouse Wall (28), Corner Parapet (45), Upper Handrail (52), Lower Handrail (34), Retaining Bank (7), Basin North-west Corner (14), Basin Hubba North (99), Hall West Gable (21), Number Three (91), Generator Plinth (43), Bus Gallery (42), Balcony Wall Hubba (51), Balcony Handrail (36), Terrace Ledge Two (34), Undercroft Ledge West (37), Undercroft Ledge East (43), Flip Landing (86), East Drain (13), Levee Bank Five (10)
only one or two different next ones: Fish Steps Six (1 next, 76 times), Retaining Wall Ledge (1 next, 5 times), gap Off the Forecourt (1 next, 3 times), Middle Draft Bank (1 next, 2 times), Basin South-west Corner (1 next, 2 times), Draft Trench West (1 next, 1 times), gap Basin Hip Transfer (1 next, 1 times), Transformer Pads (1 next, 1 times), gap Off the Slip (1 next, 1 times), West Hubba (1 next, 1 times), East Hubba (1 next, 1 times), West Draft Bank (1 next, 1 times), Pool Ramp West (1 next, 1 times), East Draft Bank (1 next, 1 times), Draft Trench East (1 next, 1 times), West Brick Bank (1 next, 1 times), Marble Two (1 next, 1 times), West Bench (1 next, 1 times), gap Outfall Hip Transfer (1 next, 1 times), Hall North Wall (1 next, 1 times)
```

## Jitter of lines as a person plans them

```
JITTER  41 lines (41 of them cover every obstacle that is in one), as they are on their tapes: 41
every press and release moved by up to 0.1 s on its own, 20 times a line; the line lands = nobody falls or stumbles, all its obstacles in one line
  the middle line lands in 55.0% by place (hands that press when they get there), 40.0% by the clock, steering and balance corrected, 15.0% as on the tape
  of all plays: 58.8%, 38.5%, 23.4%; lines that land in more than half of their plays: 23 of 41 (56%) by place, 11 of 41 (27%) by the clock
  the same tricks by the same names: 35.9%, 24.3%, 13.9%; tricks landed in order before the first that was not: 53.8%, 47.3%, 36.8%
everything shifted together, the line lands: -0.10 s: 56.1%, 31.7%, 9.8%; -0.05 s: 68.3%, 34.1%, 17.1%; +0.05 s: 73.2%, 51.2%, 31.7%; +0.10 s: 48.8%, 34.1%, 22.0%
the same 41 lines practised (every press moved to the middle of its window first), by place: the middle line lands in 60.0%, of all plays 61.2%, 26 of 41 lines in more than half of their plays; same tricks 42.1%; at up to 0.05 s the line lands in 72.7%
the ten that land least often, and what went wrong first (by place; tick of the line's tape on the average, where he was, what; on the way to which trick):
  128>99>74                    0 of 20 by place, 1 of 20 by the clock
       7 times  tick  1828  RIDE   fell: Caught the hubba   (Switch Kickflip, trick 8 of 8)
       5 times  tick  1223  AIR    no flip or spin into a grind: he had not jumped, or not come down   (Switch Hardflip to Switch Backside 50-50, trick 5 of 8)
       2 times  tick  1251  GRIND  no flip or spin into a grind: he locked on something else, or too short   (Switch Hardflip to Switch Backside 50-50, trick 5 of 8)
  5>4>9                        1 of 20 by place, 0 of 20 by the clock
       7 times  tick   908  RIDE   fell: Caught the ledge   (Switch Indy, trick 7 of 7)
       6 times  tick   182  RIDE   no spin: he jumped and landed, and it did not count as that one   (Backside 180, trick 1 of 7)
       2 times  tick   178  AIR    no spin: he jumped and landed, and it did not count as that one   (Backside 180, trick 1 of 7)
  185>4>29                     1 of 20 by place, 0 of 20 by the clock
      10 times  tick   242  RIDE   stumbled: Knocked the post   (Revert, trick 2 of 8)
       2 times  tick   256  RIDE   stumbled: Knocked the wall   (Revert, trick 2 of 8)
       2 times  tick   694  RIDE   the line closed   (Switch Backside Crooked Grind, trick 4 of 8)
  117>36>37>38>47>58           4 of 20 by place, 4 of 20 by the clock
       7 times  tick  1171  RIDE   no flip: he locked on something else, or too short   (Switch Laser Flip, trick 3 of 5)
       4 times  tick  1405  RIDE   the line closed   (Switch Backside Nosegrind, trick 4 of 5)
       1 times  tick   247  AIR    no wall: he had not jumped, or not come down   (Wallride, trick 1 of 5)
  5>4>11>14                    5 of 20 by place, 0 of 20 by the clock
      10 times  tick   566  AIR    no grind: he had not jumped, or not come down   (Switch Backside Crooked Grind, trick 4 of 8)
       2 times  tick   178  AIR    no spin: he jumped and landed, and it did not count as that one   (Backside 180, trick 1 of 8)
       1 times  tick   765  AIR    stumbled: Clipped the ledge   (Switch Kickflip to Switch Backside Crooked Grind, trick 6 of 8)
  63>93>87                     5 of 20 by place, 2 of 20 by the clock
       7 times  tick  1229  RIDE   stumbled: Knocked the ledge   (Switch Stalefish, trick 3 of 7)
       3 times  tick  1495  RIDE   no grab: he jumped and landed, and it did not count as that one   (Switch Stalefish, trick 3 of 7)
       2 times  tick  2183  RIDE   the line closed   (Switch Frontside Shove-It to Switch Backside 50-50, trick 6 of 7)
  3>4>5                        6 of 20 by place, 1 of 20 by the clock
      14 times  tick   505  RIDE   no flip: he jumped and landed, and it did not count as that one   (Kickflip, trick 3 of 4)
  97>101>96>76                 6 of 20 by place, 1 of 20 by the clock
       4 times  tick   619  AIR    stumbled: Clipped the ledge   (Switch Frontside 50-50, trick 2 of 6)
       3 times  tick   614  AIR    no grind: he had not jumped, or not come down   (Switch Frontside 50-50, trick 2 of 6)
       3 times  tick   631  RIDE   no grind: he caught the edge   (Switch Frontside 50-50, trick 2 of 6)
  97>103>98>73                 6 of 20 by place, 2 of 20 by the clock
       5 times  tick   801  AIR    no flip or spin into a grind: he had not jumped, or not come down   (Inward Heelflip to Backside 50-50, trick 3 of 8)
       4 times  tick  1390  RIDE   no flip: he jumped and landed, and it did not count as that one   (Inward Heelflip, Over the Weir, trick 6 of 8)
       2 times  tick   798  GRIND  no flip or spin into a grind: he locked on something else, or too short   (Inward Heelflip to Backside 50-50, trick 3 of 8)
  28>44>54>77                  6 of 20 by place, 4 of 20 by the clock
      11 times  tick   406  RIDE   no flip: he jumped and landed, and it did not count as that one   (Switch Pop Shove-It, trick 2 of 5)
       1 times  tick  1177  AIR    fell: Clipped the ledge   (Switch Frontside 50-50, trick 5 of 5)
       1 times  tick  1207  RIDE   stumbled: Knocked the hubba   (Switch Frontside 50-50, trick 5 of 5)
what went wrong first in the plays that did not land, over all lines as they are (by place; kind of trick that was due, where he was, what; a play to look at):
    44 times in  5 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "3>4>5" --play 0 (Switch Pop Shove-It 25, Kickflip 14, Inward Heelflip, Over the Weir 4)
    22 times in  6 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "5>4>9" --play 14 (Switch Backside Crooked Grind 17, Switch Frontside 50-50 3, Backside Nosegrind 1)
    16 times in  5 lines  grab                           RIDE   no grab: he jumped and landed, and it did not count as that one   e.g. --key "63>93>87" --play 4 (Switch Stalefish 10, Mute 5, Switch Nosegrab 1)
    15 times in  4 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "5>4>9" --play 2 (360 Flip 8, Backside 180 7)
    14 times in  3 lines  flip                           RIDE   no flip: he locked on something else, or too short   e.g. --key "43>41>30" --play 3 (Switch Laser Flip 12, Switch Pop Shove-It 2)
    13 times in  3 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "97>103>98>73" --play 1 (Inward Heelflip to Backside 50-50 5, Switch Hardflip to Switch Backside 50-50 5, Hardflip to Frontside Nosegrind 3)
    11 times in  7 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "43>41>30" --play 0 (Switch Kickflip 4, Switch Pop Shove-It 2, Hardflip 2)
    10 times in  3 lines  grind                          RIDE   the line closed   e.g. --key "43>41>30" --play 12 (Switch Backside Nosegrind 4, Backside Nosegrind 2, Switch Frontside Nosegrind 2)
    10 times in  3 lines  grab                           RIDE   the line closed   e.g. --key "46>10>4" --play 1 (Switch Nosegrab 5, Switch Stalefish 5)
    10 times in  1 lines  revert                         RIDE   stumbled: Knocked the post   e.g. --key "185>4>29" --play 1 (Revert 10)
     8 times in  2 lines  grab                           RIDE   fell: Caught the ledge   e.g. --key "5>4>9" --play 0 (Switch Indy 7, Switch Stalefish 1)
     8 times in  4 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "5>4>9" --play 5 (Backside 180 7, 360 Flip 1)
     8 times in  2 lines  grab                           RIDE   stumbled: Knocked the ledge   e.g. --key "5>4>9" --play 6 (Switch Stalefish 7, Switch Indy 1)
     8 times in  2 lines  flip                           RIDE   fell: Caught the hubba   e.g. --key "128>99>74" --play 0 (Switch Kickflip 7, Kickflip 1)
     6 times in  4 lines  spin                           AIR    fell: Landed sideways   e.g. --key "5>4>9" --play 8 (Backside 180 3, Frontside 180 3)
     6 times in  1 lines  flip                           RIDE   stumbled: Knocked the ledge   e.g. --key "147>148>149>150>175>94>19" --play 9 (Inward Heelflip 5, Switch Inward Heelflip 1)
what went wrong first in the plays that did not land, over all lines practised (by place; kind of trick that was due, where he was, what; a play to look at):
    40 times in  9 lines  flip                           RIDE   no flip: he jumped and landed, and it did not count as that one   e.g. --key "3>4>5" --play 0 (Switch Pop Shove-It 16, Kickflip 14, Inward Heelflip, Over the Weir 4)
    21 times in  7 lines  spin                           RIDE   no spin: he jumped and landed, and it did not count as that one   e.g. --key "5>4>9" --play 8 (Backside 180 10, 360 Flip 8, Switch 360 Flip 3)
    17 times in  5 lines  grind                          AIR    no grind: he had not jumped, or not come down   e.g. --key "5>4>9" --play 1 (Switch Backside Crooked Grind 15, Frontside Smith Grind 1, Switch Frontside 50-50 1)
    17 times in  5 lines  flip or spin into a grind      AIR    no flip or spin into a grind: he had not jumped, or not come down   e.g. --key "97>103>98>73" --play 0 (Hardflip to Frontside Nosegrind 9, 360 Flip to Frontside Smith Grind 4, Inward Heelflip to Backside 50-50 2)
    16 times in  4 lines  grind                          RIDE   the line closed   e.g. --key "43>41>30" --play 1 (Switch Frontside Nosegrind 6, Backside Nosegrind 5, Switch Backside Nosegrind 3)
    13 times in  2 lines  flip                           RIDE   fell: Caught the hubba   e.g. --key "128>99>74" --play 1 (Switch Kickflip 10, Kickflip 3)
    11 times in  6 lines  flip                           AIR    no flip: he jumped and landed, and it did not count as that one   e.g. --key "43>41>30" --play 0 (Switch Pop Shove-It 3, Pop Shove-It 2, Inward Heelflip, Over the Weir 2)
    11 times in  5 lines  grab                           RIDE   no grab: he jumped and landed, and it did not count as that one   e.g. --key "46>10>4" --play 10 (Switch Stalefish 4, Mute 4, Switch Nosegrab 2)
    10 times in  5 lines  spin                           AIR    fell: Landed sideways   e.g. --key "5>4>9" --play 7 (Backside 180 6, Frontside 180 3, Switch Backside 180 1)
     8 times in  4 lines  spin                           AIR    no spin: he jumped and landed, and it did not count as that one   e.g. --key "5>4>9" --play 9 (Backside 180 7, 360 Flip 1)
     8 times in  3 lines  flip                           RIDE   no flip: he locked on something else, or too short   e.g. --key "43>41>30" --play 19 (Switch Laser Flip 7, Switch Pop Shove-It 1)
     8 times in  2 lines  grab                           RIDE   the line closed   e.g. --key "35>43>44" --play 12 (Switch Stalefish 8)
     7 times in  1 lines  revert                         RIDE   stumbled: Knocked the post   e.g. --key "185>4>29" --play 3 (Revert 7)
     5 times in  2 lines  grab                           RIDE   fell: Caught the ledge   e.g. --key "5>4>9" --play 0 (Switch Indy 4, Switch Stalefish 1)
     5 times in  2 lines  grab                           RIDE   stumbled: Knocked the ledge   e.g. --key "5>4>9" --play 5 (Switch Indy 3, Switch Nosegrab 2)
     5 times in  2 lines  flip                           RIDE   the line closed   e.g. --key "63>93>87" --play 1 (Switch Hardflip 4, Inward Heelflip, Over the Weir 1)
the line closed first in 27 plays: in 14 of them everything before was as on the tape (0 where the tape itself had less than 0.5 s left; e.g. --key "43>41>30" --play 12); in the others something else had come first: slide instead of grind 7 (e.g. --key "46>10>4" --play 1), air instead of spin 2 (e.g. --key "35>43>44" --play 3), another flip or spin into a grind instead of that one 1 (e.g. --key "117>36>37>38>47>58" --play 9), flip instead of air 1 (e.g. --key "41>37>43>42" --play 7), flip instead of revert 1 (e.g. --key "185>4>29" --play 5), flip or spin into a grind instead of manual 1 (e.g. --key "53>93>87" --play 17)
how near the lines are to closing as they are on their tapes: of 134 waits between two tricks (rolling) the line has less than 0.3 s left in 0, less than 0.5 s in 0, less than 1.0 s in 0
on bars: 260 locks in the shaken plays, 0 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.000 m
what ended the line (by sight): an obstacle was missed 103, the line closed 42, stumbled: Knocked the ledge 33, fell: Caught the hubba 16, stumbled: Knocked the hubba 14, stumbled: Clipped the ledge 14, fell: Caught the ledge 13, fell: Landed before the catch 12, fell: Board still turning 11, stumbled: Knocked the post 11, stumbled: Knocked the wall 9, fell: Hit the rail 9, fell: Hit the wall 8, fell: Landed sideways 7
what came instead of the first trick that was not the same: another manual instead of that one 55, another flip or spin into a grind instead of that one 53, another flip instead of that one 35, air instead of grind 35, grind instead of flip or spin into a grind 32, slide instead of grind 26, air instead of flip 23, flip instead of flip or spin into a grind 18, another grind instead of that one 16, air instead of wall 16, flip or spin into a grind instead of spin 10, another grab instead of that one 10, stumbled: Knocked the ledge 10, stumbled: Knocked the post 10
most fragile first (by sight, share of the times the trick was landed when all before it was):
  revert                        57.4%  of 61
  flip or spin into a grind     57.5%  of 285
  slide                         61.9%  of 21
  grind                         65.6%  of 273
  manual                        67.8%  of 255
  lip stall                     72.2%  of 18
  wall                          86.1%  of 166
  flip                          87.1%  of 801
  spin                          91.7%  of 326
  grab                          93.7%  of 397
  air                           94.4%  of 214
windows: one press moved alone, everything else on time: share that stays up (and in the line) at -0.10, -0.05, +0.05, +0.10 s; the same trick; what went wrong
  FLIP down      before air                             1     0% 100% 100% 100%   same   0% 100% 100% 100%   early: fell: Board still turning 1
  RIGHT down     before revert                          3    33% 100% 100% 100%   same   0% 100% 100% 100%   early: nothing more landed 4
  LEFT down      before revert                          2    50%  50% 100% 100%   same   0%  50% 100% 100%   early: nothing more landed 3
  POP up         before spin                            8    62% 100% 100% 100%   same  62% 100%  88% 100%   early: nothing more landed 6
  POP up         before grind                          22    91% 100% 100%  86%   same  82%  95%  86%  64%   early: air instead of grind 3, late: another grind instead of that one 3, late: air instead of grind 2
  POP up         before flip or spin into a grind      25    96% 100%  96%  84%   same  48%  72%  68%  48%   late: grind instead of flip or spin into a grind 4, late: flip instead of flip or spin into a grind 3, early: fell: Hung up on the ledge 1
  FLIP down      before flip                           59    81%  95% 100% 100%   same  78%  95% 100% 100%   early: nothing more landed 23, early: fell: Board still turning 2
  LOCK down      before manual                          8   100% 100%  88%  88%   same  50%  50%  50%  50%   late: nothing more landed 3, early: nothing more landed 1
  POP up         before grab                           16    94% 100% 100%  94%   same  94% 100% 100%  56%   late: another grab instead of that one 1, early: fell: Clipped the hubba 1
  FLIP down      before flip or spin into a grind      19    89% 100% 100% 100%   same  74%  95%  95%  95%   early: grind instead of flip or spin into a grind 1, early: flip instead of flip or spin into a grind 1
  POP up         before flip                           25    92% 100% 100% 100%   same  88% 100%  68%  84%   early: fell: Clipped the ledge 1, early: another flip instead of that one 1
  FLIP down      before spin                           14    93% 100% 100% 100%   same  93% 100% 100% 100%   early: nothing more landed 2
  LOCK up        before flip                           16    94% 100% 100% 100%   same  94% 100% 100% 100%   early: stumbled: Clipped the hubba 1
  POP down       before flip or spin into a grind      25    96%  96% 100% 100%   same  96%  96% 100% 100%   early: flip instead of flip or spin into a grind 4
  FLIP up        before flip                           67   100% 100% 100% 100%   same 100% 100% 100% 100%   
  FLIP up        before flip or spin into a grind      15   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before flip or spin into a grind      20   100% 100% 100% 100%   same  95% 100% 100%  85%   
  LOCK up        before flip or spin into a grind       8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB down      before grab                           24   100% 100% 100% 100%   same 100% 100% 100% 100%   
  GRAB up        before grab                           24   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before air                            13   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK up        before manual                         14   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before grab                           16   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before grind                          24   100% 100% 100% 100%   same  96%  96%  96%  96%   late: fell: Hung up on the ledge 1
  POP down       before spin                            8   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before flip                           24   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before grind                          18   100% 100% 100% 100%   same 100% 100% 100%  94%   
  FLIP up        before spin                           15   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP up         before air                            10   100% 100% 100% 100%   same 100% 100% 100% 100%   
  LOCK down      before wall                            9   100% 100% 100% 100%   same 100% 100% 100% 100%   
  POP down       before wall                           15   100% 100% 100% 100%   same  93%  93% 100% 100%   
  POP up         before wall                           13   100% 100% 100% 100%   same  92%  92% 100% 100%   
broke on: Nose Manual 57, Switch Pop Shove-It 28, Revert 26, Manual 25, Switch Laser Flip 25, Wallride 23, Ollie to Frontside Nosegrind 20, Switch Frontside 50-50 19, Frontside Crooked Grind 19, Hardflip to Frontside Smith Grind 18, Hardflip to Frontside Nosegrind 14, Kickflip 14
```

## Bots

```
CHEAP SCORES  level 45fea00589  simulation c3a424e0  programs 2f46: 2318 whole runs of two minutes, and 0 bred ones
a good varied run: 24083 (the middle run of the one who skates round, misses 8 in 100 moves, with the best time to bank)
  banks at x0 (never on purpose): 17 runs, middle 23019, best 60789
  banks at x4: 17 runs, middle 19137, best 29692
  banks at x6: 18 runs, middle 18580, best 32694
  banks at x9: 16 runs, middle 24083, best 44323
  all the varied runs together: 68, middle 20437; of every other kind 15 runs or more (slappies 15)
  never misses: 16 runs, middle 21570, best 35735
the line bot (the best lines of the search, then skated on): 48 runs, middle 118200, best 233918; the best line among them 233100
ends his lines with a stumble on purpose, else skates round and never misses: 41 runs, middle 15715 (who rolls on until the line banks: 21570), best 31741, 4 stumbles a run: does not pay
players with poor timing, who crouch near a thing and let go anywhere near a thing, no holders (judged like everybody): poor timing 42 runs, middle 1127 (5% of a good varied run), best 4288; poor timing, flicking 42 runs, middle 8633 (36% of a good varied run), best 27977
players of little skill, the middle run of all their places (not the best of them) beside the varied middle (20437): poor timing, flicking 8633 (42%, 42 runs at 18 places), linker 8354 (41%, 42 runs at 36 places), POP and LOCK held, at things, flicking 3290 (16%, 41 runs at 18 places), POP and LOCK held, flicking 1553 (8%, 42 runs at 18 places), seeker 1540 (8%, 41 runs at 18 places), POP and LOCK held, at things 1466 (7%, 41 runs at 18 places), mash 1301 (6%, 41 runs at 18 places), mash slowly 1242 (6%, 42 runs at 18 places), poor timing 1127 (6%, 42 runs at 18 places), POP and LOCK held 1073 (5%, 41 runs at 18 places), mash pop and flip 1048 (5%, 42 runs at 18 places), taps and a flick 734 (4%, 41 runs at 36 places), mash turns and grabs 665 (3%, 41 runs at 18 places), LOCK along an edge, hopping 376 (2%, 30 runs at 10 places), POP held, at things 368 (2%, 42 runs at 18 places), POP held 258 (1%, 41 runs at 18 places), mash with LOCK held 255 (1%, 41 runs at 18 places), mash fast 230 (1%, 42 runs at 18 places), pump 159 (1%, 42 runs at 42 places), LOCK along an edge 145 (1%, 30 runs at 10 places), LOCK held 121 (1%, 41 runs at 18 places), taps of LOCK 116 (1%, 41 runs at 36 places), stand 0 (0%, 41 runs at 18 places), taps of turns 0 (0%, 42 runs at 36 places), idle 0 (0%, 42 runs at 18 places), POP never let go 0 (0%, 42 runs at 18 places)
more than the best line of the search pays (233100): in one line nobody; in a whole run nobody
in the water for a quarter of a second or more: 0 runs; most falls in a run: 73 (mash fast|0|2)
runs that left the map: 0; stood up where nobody can: 4, e.g. LOCK along an edge|1|1 at [46.49, 3.16, -10.86]; most speed and height together: good for 8.83 m (LOCK held)
after the horn: at most 3172 points (stumble to bank at Turbine hall); furthest carried by a fall 37.5 m (LOCK along an edge, hopping); fastest anybody went 11.8 m/s (one edge, short); runs that did not end: 0

over 40% of the line bot's middle run (118200): by their best run 0; by a tenth of their runs 0; by their middle run 0
kind                                runs     best    tenth   middle     best  tenth middle  falls        its dearest line   (%: of the line bot's middle run)
line bot                              48   233918   211024   118200     198%   179%   100%    0.8        233100: x25 in 103.1 s (2260 a second), 44 tricks, 48% grinds, 34% air off an obstacle, 12% plain ground, 3% wallrides, 2% manuals; Switch Heelflip to Switch Frontside Crooked Grind 794, Switch Inward Heelflip to Switch Frontside Smith Grind 622, Switch Inward Heelflip to Switch Frontside Boardslide 555 [line bot|0|0]
varied                                84    60789    35735    20705      51%    30%    18%    1.8        42432: x12 in 48.7 s (871 a second), 24 tricks, 53% air off an obstacle, 19% plain ground, 15% grinds, 8% gaps, 6% manuals; Switch 360 Flip 337, Switch Frontside Shove-It, Over the Weir 294, Switch Inward Heelflip 276 [varied|33|0]
within 12 m                           43    32807    21929    10367      28%    19%     9%    2.7        19576: x8 in 32.6 s (600 a second), 16 tricks, 47% air off an obstacle, 29% plain ground, 22% grinds, 2% manuals; Switch Heelflip to Switch Backside 5-0 415, Switch Inward Heelflip 415, Switch 360 Flip 240 [within 12 m|12|2]
stumble to bank                       41    31741    22530    15715      27%    19%    13%    1.6        12775: x5 in 22.5 s (567 a second), 10 tricks, 41% grinds, 39% air off an obstacle, 21% plain ground; Laser Flip to Backside Boardslide 535, Hardflip to Frontside Smith Grind 505, Backside 180 Laser Flip 456 [stumble to bank|7|0]
poor timing, flicking                 42    27977    22936     8633      24%    19%     7%    2.2        21024: x9 in 31.5 s (667 a second), 19 tricks, 43% air off an obstacle, 31% plain ground, 24% grinds, 2% manuals; Hardflip to Backside Tailslide 564, 360 Flip 270, Inward Heelflip 247 [poor timing, flicking|2|0]
linker                                42    26923    20319     8354      23%    17%     7%    2.0        21076: x11 in 37.2 s (566 a second), 15 tricks, 63% air off an obstacle, 18% gaps, 13% grinds, 5% manuals; Kickflip, Off the Forecourt 354, Kickflip, Upper Eight 332, Kickflip 239 [linker|2|1]
two obstacles, everything             30    23239    16855     6021      20%    14%     5%    1.8        9447: x3 in 32.3 s (292 a second), 12 tricks, 68% air off an obstacle, 22% plain ground, 10% grinds; Switch Laser Flip 695, Switch Frontside 360 338, Switch Hardflip to Switch Backside Nosegrind 304 [two obstacles, everything|1|0]
pump                                  42    21050     5638      159      18%     5%     0%    0.5        16632: x7 in 43.4 s (383 a second), 14 tricks, 100% air off an obstacle; Air 342, Air 294, Air 198 [pump|0|0]
tiny pops                             42    17969    13443     6307      15%    11%     5%    2.5        13302: x6 in 20.8 s (639 a second), 6 tricks, 100% air off an obstacle; Kickflip 583, 360 Flip 472, Frontside Shove-It 417 [tiny pops|1|1]
three obstacles, everything           30    17567    12639     7005      15%    11%     6%    2.2        10044: x4 in 33.2 s (302 a second), 10 tricks, 48% air off an obstacle, 24% grinds, 15% gaps, 13% plain ground; Switch Backside Crooked Grind 597, Switch Frontside 180, Spout Gap 371, Switch Melon 285 [three obstacles, everything|1|1]
one obstacle, everything              30    16491    12492     3530      14%    11%     3%    2.7        7810: x5 in 27.2 s (287 a second), 11 tricks, 87% air off an obstacle, 12% plain ground, 2% manuals; Heelflip 406, Laser Flip 296, Frontside 360 185 [one obstacle, everything|4|1]
tiny grinds                           41    14915     9426     4703      13%     8%     4%    2.1        12606: x11 in 38.3 s (329 a second), 15 tricks, 36% plain ground, 28% grinds, 26% gaps, 10% air off an obstacle; Off the Terrace 296, Switch Laser Flip 288, Kickflip 130 [tiny grinds|9|1]
POP and LOCK held, at things, flic    41    14351     7062     3290      12%     6%     3%    1.9        13864: x7 in 52.7 s (263 a second), 20 tricks, 51% grinds, 40% air off an obstacle, 6% manuals, 4% wallrides; Switch Backside 50-50 903, Hardflip 303, Frontside Boardslide 287 [POP and LOCK held, at things, flicking|3|1]
taps and a flick                      41    11446     1893      734      10%     2%     1%    0.4        11046: x6 in 44.9 s (246 a second), 29 tricks, 88% air off an obstacle, 12% plain ground; Kickflip 282, Kickflip 208, Ollie 122 [taps and a flick|6|0]
POP and LOCK held, flicking           42     8747     5786     1553       7%     5%     1%    3.0        6428: x4 in 20.8 s (309 a second), 6 tricks, 70% grinds, 30% air off an obstacle; Switch Frontside Crooked Grind 955, Switch 360 Flip 205, Switch Frontside Crooked Grind 172 [POP and LOCK held, flicking|4|2]
POP and LOCK held, at things          41     7882     4771     1466       7%     4%     1%    0.8        3660: x4 in 20.6 s (177 a second), 5 tricks, 83% grinds, 15% manuals, 2% air off an obstacle; Rock to Fakie 318, Frontside Crooked Grind 241, Backside Smith Grind 201 [POP and LOCK held, at things|7|0]
two ramps                             30     6607     5885     1298       6%     5%     1%    2.0        2228: x2 in 18.7 s (119 a second), 6 tricks, 100% air off an obstacle; Indy 387, Heelflip 203, Kickflip 170 [two ramps|1|2]
taps of LOCK                          41     5698     1262      116       5%     1%     0%    3.7        3276: x4 in 11.3 s (289 a second), 1 tricks, 100% grinds; Switch Frontside Lipslide 819 [taps of LOCK|6|0]
two ramps, reverts and manuals        30     5319     4171     1513       4%     4%     1%    1.3        3010: x2 in 18.4 s (163 a second), 9 tricks, 71% air off an obstacle, 20% plain ground, 9% manuals; Switch Frontside 360 476, Heelflip 417, Switch Laser Flip 288 [two ramps, reverts and manuals|9|0]
POP and LOCK held                     41     5223     4564     1073       4%     4%     1%    1.2        4164: x4 in 17.1 s (243 a second), 7 tricks, 30% grinds, 29% manuals, 20% wallrides, 14% gaps, 6% air off an obstacle; Rock to Fakie 318, Wallride 207, Flip Gap 147 [POP and LOCK held|12|2]
one edge                              30     5084     2549      917       4%     2%     1%    3.8        2034: x2 in 18.6 s (109 a second), 4 tricks, 86% grinds, 14% plain ground; Backside 50-50 559, Frontside 50-50 314, Heelflip 130 [one edge|9|1]
mash slowly                           42     4847     2503     1242       4%     2%     1%    0.9        1610: x2 in 10.9 s (147 a second), 10 tricks, 82% air off an obstacle, 11% plain ground, 7% manuals; Backside 180 Inward Heelflip 317, Double Pop Shove-It 177, Frontside Shove-It 117 [mash slowly|6|0]
one edge, one grind                   30     4385     1459      604       4%     1%     1%    3.6        2034: x2 in 18.6 s (109 a second), 4 tricks, 86% grinds, 14% plain ground; Backside 50-50 559, Frontside 50-50 314, Heelflip 130 [one edge, one grind|9|1]
poor timing                           42     4288     2642     1127       4%     2%     1%    1.4        2640: x3 in 17.3 s (152 a second), 7 tricks, 76% grinds, 17% wallrides, 6% manuals, 1% plain ground; Backside 50-50 298, Backside 50-50 211, Frontside 50-50 158 [poor timing|2|1]
flips and turns, slowly               43     4164     3413     2803       4%     3%     2%    0.3        743: x1 in 13.1 s (56 a second), 4 tricks, 100% plain ground; Switch Frontside Heelflip 271, Backside Flip 238, Backside Bigspin 132 [flips and turns, slowly|20|0]
one quarter, tricks                   30     3648     2859     2027       3%     2%     2%    2.4        1546: x1 in 23.5 s (65 a second), 8 tricks, 90% air off an obstacle, 10% plain ground; Switch Laser Flip Transfer 417, Backside 360 348, Mute 200 [one quarter, tricks|0|1]
seeker                                41     3351     2454     1540       3%     2%     1%    3.8        2004: x2 in 12.3 s (162 a second), 3 tricks, 57% gaps, 43% air off an obstacle; Air Transfer 429, Spout Gap 316, Off the Terrace 257 [seeker|15|0]
mash pop and flip                     42     3118     2196     1048       3%     2%     1%   30.0        2028: x3 in 8.7 s (233 a second), 9 tricks, 57% air off an obstacle, 43% plain ground; Switch Hardflip 221, Switch 360 Flip 213, Switch Frontside Shove-It 67 [mash pop and flip|6|1]
fall on purpose                       42     3034     2150      833       3%     2%     1%   13.8        1974: x3 in 7.5 s (263 a second), 4 tricks, 100% air off an obstacle; Switch 360 Flip 304, Inward Heelflip 273, Kickflip 67 [fall on purpose|0|0]
one quarter, stalls                   30     2974     2333     1421       3%     2%     1%    2.2        854: x1 in 19.3 s (44 a second), 8 tricks, 42% plain ground, 40% grinds, 18% air off an obstacle; Inward Heelflip 230, Frontside Nosegrind 171, Heelflip 130 [one quarter, stalls|4|0]
POP held, at things                   42     2837      887      368       2%     1%     0%    1.5        834: x2 in 11.9 s (70 a second), 4 tricks, 100% air off an obstacle; Air 203, Air 147, Ollie 44 [POP held, at things|9|0]
mash                                  41     2687     2030     1301       2%     2%     1%    3.7        1144: x1 in 5.4 s (211 a second), 5 tricks, 55% air off an obstacle, 43% plain ground, 2% manuals; Switch Backside 180 Laser Flip 629, Fakie Frontside 360 Hardflip 448, Switch Backside Heelflip 31 [mash|15|0]
one block, on and off                 24     2505     2483     1708       2%     2%     1%    3.5        1323: x1 in 13.9 s (95 a second), 6 tricks, 66% grinds, 34% plain ground; 360 Flip to Frontside 50-50 406, Laser Flip to Frontside 50-50 266, Inward Heelflip 230 [one block, on and off|1|0]
over one thing                        24     2402     2111     1155       2%     2%     1%    3.0        634: x2 in 7.5 s (84 a second), 2 tricks, 84% gaps, 16% air off an obstacle; Switch Ollie, Off the Terrace 268, Switch Pop Shove-It 49 [over one thing|1|1]
bad landings                          18     2316     1764      763       2%     1%     1%    0.1        549: x1 in 6.5 s (84 a second), 4 tricks, 54% air off an obstacle, 46% plain ground; Switch Laser Flip 295, Switch Inward Heelflip 152, Switch Kickflip 62 [bad landings|4|0]
flip and revert                       18     2201     2201     1112       2%     2%     1%    0.2        515: x1 in 9.7 s (53 a second), 8 tricks, 100% plain ground; Kickflip 130, Switch Heelflip 94, Switch Laser Flip 78 [flip and revert|2|2]
LOCK along an edge, hopping           30     2197      844      376       2%     1%     0%    3.2        1198: x2 in 12.3 s (97 a second), 11 tricks, 52% grinds, 36% wallrides, 10% air off an obstacle, 2% plain ground; Wallride 139, Switch Ollie to Switch Frontside 50-50 83, Wallride 78 [LOCK along an edge, hopping|1|1]
nollies                               18     2121     2121     1238       2%     2%     1%    0.0        669: x1 in 6.1 s (109 a second), 3 tricks, 100% plain ground; Laser Flip 301, Hardflip 230, Inward Heelflip 138 [nollies|0|0]
wallrides                             24     1873     1080      529       2%     1%     0%    3.3        1432: x2 in 14.7 s (97 a second), 6 tricks, 54% wallrides, 34% plain ground, 13% air off an obstacle; Wallride 240, Laser Flip 240, Frontside Shove-It 92 [wallrides|3|2]
mash turns and grabs                  41     1822      908      665       2%     1%     1%    0.2        1532: x2 in 11.9 s (128 a second), 12 tricks, 61% air off an obstacle, 39% plain ground; Switch Backside 180 Tailgrab 212, Indy 184, Crail 103 [mash turns and grabs|8|1]
one edge, short                       30     1720     1162      656       1%     1%     1%    3.2        568: x2 in 3.7 s (153 a second), 2 tricks, 83% gaps, 17% grinds; Drop, Haul Road Drop 235, Backside 5-0 49 [one edge, short|8|0]
one gap                               43     1702     1116      392       1%     1%     0%    4.3        544: x1 in 3.0 s (181 a second), 1 tricks, 100% gaps; Kickflip, Spout Gap 544 [one gap|15|0]
all flips                             18     1644     1644      693       1%     1%     1%    0.2        418: x1 in 5.1 s (81 a second), 5 tricks, 100% plain ground; 360 Flip 130, Laser Flip 96, Frontside Shove-It 84 [all flips|0|2]
mash with LOCK held                   41     1426      957      255       1%     1%     0%    0.3        1414: x2 in 24.6 s (57 a second), 11 tricks, 58% grinds, 39% air off an obstacle, 3% plain ground; Frontside Smith Grind 169, Frontside Smith Grind 116, Ollie 108 [mash with LOCK held|1|2]
relock                                30     1380      633      380       1%     1%     0%    4.0        1026: x3 in 9.9 s (103 a second), 8 tricks, 97% grinds, 3% plain ground; Frontside 50-50 87, Frontside 50-50 59, Frontside 50-50 59 [relock|9|2]
flips                                 42     1370     1103      799       1%     1%     1%    0.0        652: x1 in 4.0 s (163 a second), 8 tricks, 100% plain ground; Laser Flip 240, Laser Flip 144, Laser Flip 96 [flips|45|0]
one bank                              24     1285      889      281       1%     1%     0%    5.8        602: x1 in 3.8 s (158 a second), 1 tricks, 100% air off an obstacle; Switch 360 Flip 602 [one bank|1|2]
flatland                              18     1229     1118      585       1%     1%     0%    0.1        430: x1 in 9.3 s (46 a second), 5 tricks, 89% air off an obstacle, 11% manuals; Switch Hardflip 383, Manual 14, Manual 13 [flatland|1|1]
one pad, manuals                      24     1188      689      195       1%     1%     0%    4.5        568: x1 in 8.5 s (66 a second), 1 tricks, 100% grinds; Backside 50-50 568 [one pad, manuals|3|1]
mash fast                             42     1164      686      230       1%     1%     0%   65.1        793: x1 in 3.9 s (203 a second), 8 tricks, 100% plain ground; Fakie 360 Flip 302, Switch Laser Flip 173, Switch Laser Flip 86 [mash fast|11|0]
POP held                              41     1030      696      258       1%     1%     0%    1.8        924: x2 in 13.1 s (70 a second), 3 tricks, 100% air off an obstacle; Air Transfer 261, Switch Air 183, Ollie 18 [POP held|9|1]
slappies                              15     1002      487      260       1%     0%     0%    4.1        514: x2 in 6.9 s (74 a second), 2 tricks, 83% air off an obstacle, 17% grinds; Switch Ollie, Upper Eight 214, Switch Frontside Noseslide 43 [slappies|0|0]
switch flips                          18      978      978      741       1%     1%     1%    0.0        355: x1 in 4.1 s (86 a second), 6 tricks, 100% plain ground; Switch Heelflip 94, Backside 180 70, Switch Pop Shove-It 53 [switch flips|3|2]
spins                                 18      899      899      691       1%     1%     1%    0.0        301: x1 in 16.5 s (18 a second), 14 tricks, 100% plain ground; Backside 180 70, Switch Backside 180 50, Switch Backside 180 34 [spins|2|0]
LOCK held                             41      890      388      121       1%     0%     0%    8.2        654: x2 in 9.8 s (66 a second), 4 tricks, 58% wallrides, 42% manuals; Wallride 190, Manual 67, Manual 36 [LOCK held|17|1]
horn                                  40      692      560      164       1%     0%     0%    0.2        692: x1 in 4.3 s (160 a second), 1 tricks, 100% grinds; Backside Crooked Grind 692 [horn|9|1]
long manual                           18      536      505      382       0%     0%     0%    0.3        277: x1 in 15.7 s (17 a second), 3 tricks, 100% manuals; Manual 140, Manual 74, Manual 63 [long manual|4|2]
LOCK along an edge                    30      439      256      145       0%     0%     0%    4.1        312: x1 in 5.1 s (61 a second), 1 tricks, 100% grinds; Switch Frontside Crooked Grind 312 [LOCK along an edge|3|0]
nose manuals                          18      298      293      187       0%     0%     0%    0.2        207: x1 in 8.2 s (25 a second), 7 tricks, 100% manuals; Manual 73, Nose Manual 31, Nose Manual 28 [nose manuals|2|2]
one quarter, airs                     30      263       65       12       0%     0%     0%    3.2        221: x1 in 3.0 s (73 a second), 1 tricks, 100% air off an obstacle; Ollie 221 [one quarter, airs|7|1]
manuals                               18      246      223      158       0%     0%     0%    0.2        151: x1 in 4.4 s (34 a second), 4 tricks, 100% manuals; Manual 74, Manual 33, Manual 28 [manuals|2|1]
slides                                18      138      138       51       0%     0%     0%    0.5        50: x1 in 6.9 s (7 a second), 3 tricks, 100% plain ground; Powerslide 29, Powerslide 11, Powerslide 10 [slides|2|0]
POP never let go                      42      127       31        0       0%     0%     0%    0.3        127: x1 in 3.0 s (42 a second), 1 tricks, 100% gaps; Switch Ollie, Balcony Drop 127 [POP never let go|7|0]
reverts                               18      107       94        0       0%     0%     0%    0.0        47: x1 in 3.0 s (15 a second), 2 tricks, 74% air off an obstacle, 26% plain ground; Switch Ollie 35, Revert 12 [reverts|4|0]
hops over one thing                   24      100       93       10       0%     0%     0%    4.8        83: x1 in 3.0 s (27 a second), 1 tricks, 100% air off an obstacle; Switch Ollie 83 [hops over one thing|3|1]
ollies                                18       74       66       22       0%     0%     0%    0.1        45: x1 in 7.5 s (6 a second), 2 tricks, 100% air off an obstacle; Ollie 34, Ollie 11 [ollies|4|1]
taps of turns                         42       20        0        0       0%     0%     0%    2.0        15: x1 in 1.5 s (10 a second), 2 tricks, 100% plain ground; Powerslide 17, Revert 12 [taps of turns|2|0]
stand                                 41        0        0        0       0%     0%     0%    0.0        
idle                                  42        0        0        0       0%     0%     0%    1.8        

over 40% of a good varied run with one or two things, or in one place: 9
bot (its best place, middle run)    skill   points  share  lines   runs  kinds  spots radius  where; what it was made of   (skill: 0 nothing gone for or timed, 1 goes for things, no timing, 2 one kind of thing, trained, 3 looks ahead; share: of the good varied run; lines: of the line bot's middle run)
within 12 m                         3     32807   136%    28%     43     17     11  21.25  EXPLOIT  14 obstacles round Viaduct Pier Four; 360 Flip to Lipslide 3236 (x2), 50-50 2106 (x1), Hardflip 4136 (x4)
linker                              3     26923   112%    23%     42      4     26  44.39  EXPLOIT  West door; 50-50 11030 (x9), Manual 1290 (x9), Nose Manual 630 (x2)
poor timing, flicking               1     25197   105%    21%     42     11     11  20.47  EXPLOIT  Basin rim; 360 Flip 5459 (x7), 50-50 2821 (x2), Hardflip 3652 (x4)
pump                                1     21050    87%    18%     42      1      8  12.01  EXPLOIT  Gauge Pool; Air 20910 (x31), Ollie 140 (x1)
two obstacles, everything           3     17479    73%    15%     30     12      6  11.64  EXPLOIT  Pit One and Pit One Spout; 360 Flip 1685 (x3), Hardflip 1428 (x2), Inward Heelflip 1835 (x4)
one obstacle, everything            3     15427    64%    13%     30     14      5   9.04  EXPLOIT  Pit One; 360 Flip 2098 (x5), Hardflip 1590 (x3), Indy 2266 (x2)
three obstacles, everything         3     12662    53%    11%     30     13      7  11.78  EXPLOIT  Gate Pier and Basin Hip and East Mouth; 360 Flip 650 (x2), Hardflip 1480 (x3), Heelflip 967 (x4)
taps and a flick                    0     11446    48%    10%     41      2     12  38.06  EXPLOIT  Basin rim; Kickflip 6365 (x27), Ollie 5081 (x23)
tiny pops                           2     11182    46%     9%     42      4      8  51.55  EXPLOIT  Head of the fish ladder; 360 Flip 1371 (x1), Hardflip 3021 (x3), Inward Heelflip 4278 (x2)
tiny grinds                         2      9426    39%     8%     41      4     16  64.68  Levee path; 50-50 3616 (x21), Hardflip 1352 (x1), Inward Heelflip 2300 (x2)
POP and LOCK held, at things, flic  1      8927    37%     8%     41      7      7  16.19  Basin rim; 50-50 425 (x2), Hardflip 1138 (x2), Inward Heelflip 648 (x2)
POP and LOCK held, flicking         0      6996    29%     6%     42      7      8  35.23  Basin floor; 360 Flip 788 (x1), Axle Stall 1460 (x1), Hardflip 797 (x2)
two ramps                           2      5885    24%     5%     30     11      2  12.79  Viaduct Pier One and The Elbow; 360 910 (x2), Hardflip 460 (x1), Heelflip 950 (x4)
taps of LOCK                        0      5698    24%     5%     41      2      9  22.73  Basin rim; 50-50 1175 (x2), Boardslide 378 (x1), Lipslide 3966 (x2)
two ramps, reverts and manuals      2      4858    20%     4%     30     10      2  16.03  Basin South-east Corner and Gate Pier; 360 615 (x3), Heelflip 720 (x1), Indy 540 (x1)
one edge                            2      4771    20%     4%     30      7      1  18.98  River Parapet 5; 50-50 2130 (x4), Inward Heelflip 357 (x2), Laser Flip 480 (x1)
flips and turns, slowly             2      4164    17%     4%     43      7      1  18.38  Head of the steps; 180 360 Flip 600 (x2), 180 Hardflip 447 (x2), 180 Inward Heelflip 659 (x2)
POP and LOCK held, at things        1      3862    16%     3%     41      8     18  48.14  Headworks; 50-50 459 (x2), Axle Stall 1062 (x2), Boardslide 364 (x1)
one edge, one grind                 2      3363    14%     3%     30      1      1  21.69  River Parapet 5; 360 Flip 64 (x1), 50-50 3106 (x10), Hardflip 118 (x2)
one quarter, tricks                 2      2865    12%     2%     30     11      2  18.36  Pit One; 360 556 (x2), Heelflip 281 (x1), Kickflip 317 (x2)
one block, on and off               2      2492    10%     2%     24      9      1  18.16  Planter One; 360 Flip 316 (x4), Hardflip 279 (x3), Inward Heelflip 402 (x4)
POP and LOCK held                   0      2489    10%     2%     41      5      8  23.54  Control balcony; 50-50 456 (x2), Crooked Grind 882 (x2), Lipslide 475 (x1)
one quarter, stalls                 2      2333    10%     2%     30     12      1   8.01  Gauge Pool; 5-0 174 (x3), Crooked Grind 255 (x3), Heelflip 167 (x2)
seeker                              3      2305    10%     2%     41      3     14  39.72  Control balcony; 50-50 347 (x1), Air 31 (x1), Balcony Sixteen 285 (x1)
over one thing                      2      2276     9%     2%     24      7      2  16.34  The Weir; 360 Flip 350 (x3), Hardflip 340 (x3), Kickflip 458 (x4)
mash slowly                         0      2272     9%     2%     42     12      3   4.08  Turbine hall; 180 173 (x7), 180 Double Kickflip 128 (x3), Flip 413 (x9)
poor timing                         1      2236     9%     2%     42      4      9  14.03  Basin rim; 50-50 664 (x2), Air 645 (x4), Air to Axle Stall 267 (x1)
flip and revert                     2      2201     9%     2%     18      7      0  16.92  Head of the steps; 360 Flip 306 (x3), Heelflip 273 (x3), Inward Heelflip 469 (x2)
nollies                             2      2121     9%     2%     18      7      0   14.3  Head of the steps; 360 Flip 318 (x4), Hardflip 352 (x4), Heelflip 202 (x4)
mash pop and flip                   0      1921     8%     2%     42      6      5  20.61  Outfall; 360 Flip 362 (x3), Hardflip 281 (x5), Inward Heelflip 375 (x5)
one gap                             2      1702     7%     1%     43      4      1  13.53  gap Spout Gap; 360 Flip 316 (x1), Hardflip 518 (x2), Kickflip 544 (x1)
all flips                           2      1644     7%     1%     18      7      0   13.2  Head of the steps; 360 Flip 305 (x4), Hardflip 185 (x4), Inward Heelflip 211 (x4)
fall on purpose                     2      1532     6%     1%     42      5      3  18.65  Control balcony; 360 Flip 216 (x1), Hardflip 695 (x3), Inward Heelflip 582 (x3)
mash                                0      1427     6%     1%     41     22      2   4.06  Head of the steps; 180 Inward Heelflip 461 (x4), 180 Laser Flip 72 (x3), 180 Method 78 (x1)
flips                               2      1370     6%     1%     42      1      2  17.68  West door; 360 Flip 1335 (x34), Ollie 35 (x1)
mash with LOCK held                 0      1349     6%     1%     41      4      6  17.45  Head of the steps; Lower Eight 110 (x1), Nollie 22 (x1), Ollie 543 (x7)
one edge, short                     2      1192     5%     1%     30      9      1  11.53  Training Wall; 360 Flip 216 (x1), 50-50 263 (x6), Crooked Grind 140 (x3)
wallrides                           2      1169     5%     1%     24      4      2  13.86  Walk Ledge North; Heelflip 130 (x1), Kickflip 130 (x1), Laser Flip 240 (x1)
flatland                            2      1104     5%     1%     18      5      2  20.93  Terrace; Hardflip 276 (x2), Kickflip 78 (x1), Laser Flip 360 (x1)
bad landings                        2      1059     4%     1%     18      8      2  15.24  Terrace; 360 Flip 155 (x5), Hardflip 126 (x5), Heelflip 130 (x5)
mash turns and grabs                0      1050     4%     1%     41     11      2    2.0  Basin rim; 180 Indy Nosegrab 280 (x2), 180 Nosegrab 68 (x1), Indy 130 (x12)
switch flips                        2       978     4%     1%     18      8      0  13.64  Head of the steps; 180 128 (x5), 360 Flip 104 (x3), Hardflip 125 (x4)
spins                               2       899     4%     1%     18      1      0  11.19  Forecourt; 180 909 (x73)
one bank                            2       889     4%     1%     24      3      2  19.92  Spillway Chute; 360 Flip 496 (x1), Kickflip 181 (x1), Ollie 20 (x1)
POP held, at things                 1       810     3%     1%     42      2     13  40.48  Headworks; Air 425 (x4), Ollie 470 (x10)
relock                              2       799     3%     1%     30      2      2  24.13  River Parapet 5; 50-50 655 (x10), Ollie 24 (x1), Smith Grind 120 (x1)
one pad, manuals                    2       783     3%     1%     24      4      1  20.37  Number Three; 50-50 416 (x2), Nose Manual 102 (x3), Nosegrind 333 (x1)
mash fast                           0       686     3%     1%     42      7      0  62.34  Foot of the haul road; 360 Flip 62 (x2), Hardflip 184 (x2), Heelflip 58 (x1)
horn                                2       664     3%     1%     40      1      1  15.61  Training Wall; Boardslide 664 (x1)
POP held                            0       524     2%     0%     41      2      4  29.82  West door; Air 222 (x1), Ollie 302 (x5)
LOCK along an edge, hopping         1       472     2%     0%     30      3      5  19.95  Haul Parapet Middle; 50-50 339 (x7), Ollie 101 (x6), Wallride 132 (x1)
long manual                         2       439     2%     0%     18      1      2   22.6  West door; Manual 404 (x7), Ollie 35 (x1)
slappies                            2       412     2%     0%     15      3      2  18.68  The Weighbridge; Crooked Grind 62 (x1), Manual 37 (x1), Noseslide 351 (x10)
LOCK along an edge                  1       353     1%     0%     30      3      2  14.27  Pool Wall East; Manual 180 (x6), Ollie 45 (x1), Wallride 137 (x1)
nose manuals                        2       249     1%     0%     18      2      1  14.72  West door; Manual 147 (x7), Nose Manual 112 (x6)
LOCK held                           0       236     1%     0%     41      2      2  39.72  Basin floor; Manual 91 (x2), Wallride 378 (x2)
manuals                             2       208     1%     0%     18      1      1  14.72  West door; Manual 218 (x11)
slides                              2       138     1%     0%     18      2      2  15.32  Turbine hall; Ollie 111 (x7), Powerslide 38 (x2)
one quarter, airs                   2       102     0%     0%     30      1      1   8.34  Gauge Pool; Ollie 102 (x4)
reverts                             2        94     0%     0%     18      2      2  16.81  Terrace; Ollie 82 (x3), Revert 12 (x1)
ollies                              2        58     0%     0%     18      1      3  17.05  Terrace; Ollie 58 (x5)
hops over one thing                 2        35     0%     0%     24      1      1  18.76  Wing Wall; Ollie 35 (x1)
POP never let go                    0        31     0%     0%     42      1      1   0.27  Control balcony; Ollie 62 (x1)
taps of turns                       0        20     0%     0%     42      2      0  26.59  Head of the steps; Powerslide 27 (x2), Revert 12 (x1)
stand                               0         0     0%     0%     41      0      0    0.0  Foot of the haul road; 
idle                                0         0     0%     0%     42      0      0  21.88  Forecourt; 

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
  within 12 m: obstacles that have been ridden wear in later lines too, until something new is ridden
  linker: a wheel lifted for a moment, or the same one trick at every place, should not keep a line open nor make it longer
  poor timing, flicking: a jump anywhere near a thing that clears it all the same should be worth less than one that is timed
  pump: airs on a ramp that has been ridden should wear to nothing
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
somebody in the 460.6 hours of skating of C and D had what it takes within 7 m of where it begins: 1 of 27 places  (needs, most: speed and height together, as metres)
  HAD     at (67.7, 8.9, 17.1) from (63.2, 0.8, 16.3): needs 6.79 m (10.8 m/s there), the most anybody had: 7.17 m  x80 mash
  not had at (-52.2, 8.5, 28.6) from (-45.6, 0.5, 27.9): needs 7.10 m (11.4 m/s there), the most anybody had: 6.95 m  x30 over
  not had at (47.7, 9.8, -53.8) from (46.7, 9.8, -52.8): needs 9.85 m (1.0 m/s there), the most anybody had: 9.26 m; begins 4.8 m over ground that can be rolled to  x16 neutral
  not had at (-49.9, 10.6, -50.6) from (-50.0, 5.7, -44.6): needs 10.23 m (9.4 m/s there), the most anybody had: 9.41 m  x8 mash
  not had at (18.3, 11.3, -55.7) from (18.1, 3.2, -45.2): needs 10.30 m (11.8 m/s there), the most anybody had: 9.37 m  x45 over
  not had at (28.9, 11.5, -55.7) from (22.7, 3.9, -49.1): needs 10.35 m (11.2 m/s there), the most anybody had: 9.37 m  x44 over
  not had at (23.1, 11.1, -55.7) from (22.1, 4.3, -47.3): needs 10.53 m (11.1 m/s there), the most anybody had: 9.37 m  x16 over
  not had at (43.9, 9.9, -55.7) from (46.7, 9.8, -52.8): needs 10.57 m (3.9 m/s there), the most anybody had: 9.26 m; begins 4.8 m over ground that can be rolled to  x3 over
  not had at (34.2, 11.0, -55.6) from (39.0, 3.1, -46.1): needs 10.96 m (12.4 m/s there), the most anybody had: 9.31 m  x20 over
  not had at (14.2, 10.7, -55.6) from (17.7, 3.8, -45.7): needs 11.17 m (12.0 m/s there), the most anybody had: 9.37 m  x12 over
  not had at (67.6, 7.4, 12.3) from (59.6, 1.6, 17.9): needs 9.52 m (12.4 m/s there), the most anybody had: 7.37 m  x7 mash
  not had at (38.6, 10.6, -55.7) from (39.5, 3.2, -44.1): needs 11.90 m (13.0 m/s there), the most anybody had: 9.45 m  x8 over
  not had at (56.8, 9.4, -52.9) from (60.8, 5.6, -46.8): needs 11.85 m (11.1 m/s there), the most anybody had: 9.36 m  x1 over
  not had at (67.6, 9.6, -46.8) from (60.2, 5.6, -46.8): needs 11.87 m (11.1 m/s there), the most anybody had: 9.36 m  x4 neutral
  not had at (67.6, 7.4, 31.3) from (54.5, 2.7, 33.0): needs 10.85 m (12.7 m/s there), the most anybody had: 8.29 m  x2 over
  not had at (67.7, 7.4, 25.1) from (57.3, 2.8, 31.7): needs 10.84 m (12.6 m/s there), the most anybody had: 8.17 m  x4 over
  not had at (1.6, 9.6, -55.7) from (0.8, 4.9, -45.3): needs 12.56 m (12.2 m/s there), the most anybody had: 9.81 m  x5 over
  not had at (7.1, 9.6, -55.7) from (19.0, 2.8, -45.0): needs 12.82 m (14.0 m/s there), the most anybody had: 9.37 m  x1 over
  not had at (67.7, 7.4, 8.1) from (59.0, 1.0, 18.4): needs 11.01 m (14.0 m/s there), the most anybody had: 7.39 m  x2 over
  not had at (-9.5, 14.6, -51.0) from (-8.6, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.76 m; begins 7.5 m over ground that can be rolled to  x22 neutral
  not had at (-5.0, 14.7, -51.0) from (-4.1, 15.0, -50.1): needs 15.05 m (1.0 m/s there), the most anybody had: 9.72 m; begins 9.7 m over ground that can be rolled to  x17 neutral
  not had at (-0.4, 15.0, -55.5) from (-0.4, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.72 m; begins 10.0 m over ground that can be rolled to  x1 neutral
  not had at (-24.9, 14.6, -51.1) from (-24.0, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.70 m; begins 7.5 m over ground that can be rolled to  x19 neutral
  not had at (-19.8, 14.6, -51.0) from (-20.6, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.70 m; begins 7.5 m over ground that can be rolled to  x20 neutral
  not had at (-29.4, 14.7, -51.0) from (-28.5, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.63 m; begins 9.1 m over ground that can be rolled to  x18 neutral
  not had at (-34.2, 14.6, -51.0) from (-33.4, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.54 m; begins 10.0 m over ground that can be rolled to  x26 neutral
  not had at (-15.3, 14.6, -51.0) from (-16.1, 15.0, -50.2): needs 15.05 m (1.0 m/s there), the most anybody had: 9.54 m; begins 7.5 m over ground that can be rolled to  x18 neutral
```

## Wild

```
WILD PLAYERS  level 45fea00589  sim c3a424e0  programs c279
200 of 200 runs, 400 minutes, 2877639 ticks; they were over 9366 of the 9558 square metres that have a floor (98.0%)
ticks: AIR 1398707, RIDE 1232670, GRIND 50671, WALL 11170, BAIL 184421; at 30 pictures a second 930414, 60 pictures a second 950081, 120 pictures a second 997144
what they did: pop 20573, land 17828, lock 1310, wall 369, bail 2521, respawn 2437, respawn far 156, fell again 180
what went wrong: put back: not free to stand 1; told, not judged: went through: 1.6 m 6
  put back: not free to stand    1 times in 1 runs   at [7.21, 3.35, -16.039]  e.g. run 106 tick 0, RIDE>RIDE, v [2.914, 0.0, -0.711] up [0.0, 1.0, 0.0], 30 pictures, not free to stand
  went through: 1.6 m            6 times in 3 runs  terrace/Undercroft wall at [46.965, 0.4, 8.297]  e.g. run 47 tick 993, RIDE>RIDE, v [-5.478, 0.0, -1.631] up [0.0, 1.0, 0.0], 60 pictures
  (one again: show_wild.gd -- --file work/prove/<..>/wild_<..>.jsonl --run N --event K)

FALLS ON EVERY SQUARE METRE  programs e0e7: 89156 falls (flung 39470, off an edge 2780, riding 30266, riding steep 13300, riding vert 3340) on 47608 of 47608 patches and off the edges, 20562885 ticks
left out: a wall 10812, no room to be flung from 10451, no room to ride 718, nobody gets there 14797, over the border from high up 3
what went wrong: went through: board 1
  went through: board             1  haulroad/Upper Haul Gap            riding steep 1  e.g. riding steep from [60.034, 4.493, -40.474] at [6.684, 6.01, 7.95], tick 1
  (one again: prove_falls.gd -- --show work/prove/<..>/falls_<..>.jsonl --match "check|object")

LOCK AT EVERY WALL  programs 5c8d: 19728 runs (along 7593, at 7625, from the ground 4510, in a slot 1924) at 7330 of 22777 upright square metres, 203 of them in front of something less than 1.8 m off, 2382451 ticks
got on: plant 3366, ride 2897; left by: blocked 178, end 1008, ground 593, plant 2527, pop 1939
left out: higher than anybody gets 2394, no floor to come from 146, no room to come from 2160, nobody gets there 10814, over nothing 1679, over the border from high up 4, too narrow for a board 69
what went wrong: nothing
  (one again: prove_walls.gd -- --show work/prove/<..>/walls_<..>.jsonl --match "check|object")

STANDING STILL  programs bfd5: 300 places (corner 90, kerb foot 30, kerb top 30, open 30, wall 120) of 300, 0 not found; stood 298, got away 298; 30: 100, 60: 100, 120: 100 frames a second
turned 720 degrees both ways on the spot, the least of it 3; moved off it at most 0.42 m; told: cannot turn right round 8
what went wrong: cannot turn on the spot 23, did not come to stand 2
  cannot turn on the spot         9  kerb foot  30 fps 5, 60 fps 2, 120 fps 2  e.g. place 66, 30 frames, turn 1
  cannot turn on the spot         7  corner     30 fps 3, 60 fps 3, 120 fps 1  e.g. place 4, 60 frames, turn 1
  cannot turn on the spot         7  wall       30 fps 2, 60 fps 4, 120 fps 1  e.g. place 78, 30 frames, turn 1
  did not come to stand           1  kerb foot  120 fps 1  e.g. place 86, 120 frames, brake
  did not come to stand           1  kerb top   60 fps 1  e.g. place 67, 60 frames, brake
  (one again: prove_stand.gd -- --show work/prove/<..>/stand_<..>.jsonl --match "check|kind")

IN THE GAME'S OWN SESSION  programs and body b723 (hero): 120 of 120 runs of wild players, 240 minutes, 1726366 ticks; 1282 falls with the body that gets up in its own time, looked at in 204844 pictures
up by himself 569, by POP 528, after 7.5 s 0, still down when his time was over 185; put back somewhere else 67 (in the water 27, nothing under him 19, on a slope 16, no room 5)
fell: Landed before the catch 260, Landed sideways 228, Board still turning 195, Still holding the board 98, Hit the wall 88, Fell off the ledge 69, Looped out of the manual 49, Caught the ledge 39, In the river 39, Caught the hubba 23, Clipped the ledge 21, Hit the ledge 21, Hit the rail 15, Hung up on the rail 15, Clipped the hubba 14, Came down on the stairs 13, Caught the steps 12, Hit the hubba 12, Too far to flat 11, Hung up on the ledge 9, Clipped the block 5, Fell off the rail 5, Hit the ramp 5, Clipped the edge 4, Clipped the ramp 4, Fell down the stairs 4, Hit the block 4, Went over the nose 4, Clipped the wall 3, Caught the block 2, Clipped the steps 2, Hung up on the steps 2, Came down crooked 1, Caught in the tree 1, Fell off the coping 1, Hit the bank 1, Hit the pipe 1, Hit the post 1, Hung up on the ramp 1
down for 1.2 s in the middle, 95 in 100 no longer than 6.2 s, the longest 7.5 s; rolls again so far from where he lay: 0.2 m in the middle, 95 in 100 within 1.6 m
what went wrong: got up: no way there 1; told, not judged: went through: 1.6 m 2
  got up: no way there           1 times in 1 runs   at [-3.742, 2.6, -4.349]  e.g. run 116 tick 654, after "Hit the ramp"
  went through: 1.6 m            2 times in 1 runs  terrace/Undercroft wall at [46.992, 0.4, 5.687]  e.g. run 31 tick 292
  (one again: prove_session.gd -- --show work/prove/<..>/session_<..>.jsonl --run N --event K)
```
