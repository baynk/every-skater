# Condition 2: every surface and every edge

> An automated test has read every surface and edge from the level itself, driven the skater at each from several angles and speeds, at 30 and 120 frames a second, and shown that none can be passed through and every edge that should grind does. (PROMPT.md, condition 2)

| | surfaces | edges |
|---|---|---|
| Read from the level | 402,837 triangles of 310 things, cut into 55,545 places of about 1 m2 (and 4,375 rims, 23,090 seams of the ground, 1,411 low ends of sides) | 258 edges (rails, ledges, kerbs, copings), 2,055 m, every 1.5 m of them a place: 1,554 |
| Driven at | 55,545 of 55,545 places (100 %); got to 43,392 of them; the others, each listed with its reason: buried: the open side is inside something 8895, buried: nothing below, it faces the ground from under it 2495, air: no room to start and air: way blocked 293, air: no room to start 104 | 258 of 258 (100 %) |
| From how many angles and speeds | each place: 5 angles (0, 45, -45, 70, -70 degrees) by 3 speeds (3, 8, 14 m/s), through the air (every third of them in the middle of an ollie) and rolled at it; rolled over it 4 ways at each speed; with hands that mash at 30 and at 120; on average 30.7 runs at each place | each place, both ways and from both sides: 5 angles (0, 5, 15, 30, 45 degrees) by 4 speeds (4, 6.5, 8.4, 9.7 m/s), falling at three speeds or in an ollie; on average 354 flights at each edge, and 469 of 469 ground the whole length both ways |
| Runs at 30 frames a second | 117,603 (hands that mash) | 45,635 flights, 45,432 locked (99.6 %) |
| Runs at 120 frames a second | 162,051 (hands that mash) | 45,795 flights, 45,565 locked (99.5 %) |
| Runs with the hands still | 1,050,393 (the rate cannot matter: 2605 of them again at 30 frames a second, 0 came out another way) | - |
| Passed through | **0** of 1,330,047 runs (body, board, legs, all that is simulated); **38** of 1,330,047 runs as drawn (through drawn body 5, through drawn board 33); in trees' tops 26, told and not judged | **0** in 91,430 flights |
| In the trees' crowns | foliage, accepted: 0 of 2 hits of a board, body or head in the trees' crowns (leaves and twigs give way: thinner than 5 cm; found: none), boughs and trunks, counted as passed through: through drawn body 2 (the thinnest 0.22 m); pictures and legs there, told: tree's top: hang 4, tree's top: through drawn body 26, tree's top: held up 4, tree's top: graze drawn board 5, tree's top: through drawn board 1 | walls and falls: in the summary |
| Caught in a tree | 9,257 runs fell where they touched a tree (nobody skates one; most of them were begun on a bough by the program). A looks at him until two ticks past the fall; how his body falls out of a tree is not looked at here (prove_crown_falls.gd) | - |
| From the ground | - | **790 of 882** (89.6 %) of tries from the ground lock: 5 m of run-up, an ollie, LOCK (the flights above begin placed in the air); 2,826 more had no room or no ground before it; what came instead: landed on outfall/Outfall and levee 43, landed on basin/Forebay basin 8, landed on terrace/Terrace and undercroft 8, landed on spillway/Spillway 7, before the pop: Hit the rail 6 |
| Edges that should grind and did not | - | **0**; 257 of 258 lock in at least nine of ten flights; less often: plaza/Gauge Pool 87 % of 789 (landed on plaza/Gauge Pool 79, rode a wall 15, bumped into something 11) |
| Taken from higher than 0.10 m | - | **0** of 4,982 locks on bars from between 0.10 and 0.12 m (at most 0.000 m), with a truck on the bar first; over bars higher than 0.12 m 0; over ledges, kerbs and copings 0 |
| The command | `zsh tools/prove/final.sh 9ea72caf 51ce85da dd8acc0ace/78517709 ./work/wt/prover/work/prover2/final5` | the same |
| The simulation | `51ce85da` (md5 of skater_sim.gd, world_query.gd, edge_set.gd), level `dd8acc0ace`; commit 9ea72caf (sim and score as committed, level as committed) frozen 2026-11-30 08:37 | the same |
| The final commit | `commit 9ea72caf97 (9ea72caf) key 51ce85da level dd8acc0ace/78517709` (named; checked before the run: the sources of the copy are that commit's and the simulation's key is this one) | the same |
| The time it took | 3.9 h of one processor | 20 min of one processor |

What was passed through, one by one (the full list with the hands: `tools/prove/fails.py`):

- through drawn body 1 x: hall/Pit Two at (28.7, 1.4, -4.1), begun at 14.0 m/s
- through drawn body 2 x: plaza/Tree at (-30.6, 7.8, -41.4), begun at 3.0 m/s
- through drawn body 5 x: forecourt/Cable Drum at (-34.9, 2.8, 7.9), begun at 3.0 m/s
- through drawn board 2 x: bounds/Boundary screen at (-51.5, 9.9, 22.0), begun at 8.3 m/s
- through drawn board 2 x: penstocks/West Headwall at (16.5, 5.9, -27.0), begun at 14.0 m/s
- through drawn board 1 x: channel/Viaduct Pier Three at (21.6, 1.9, 21.9), begun at 7.4 m/s
- through drawn board 1 x: haulroad/Haul Parapet Middle at (60.0, 4.9, -39.8), begun at 8.0 m/s
- through drawn board 7 x: hall/Pit Two at (25.9, 2.6, -5.4), begun at 12.6 m/s
- through drawn board 2 x: plaza/Gatehouse Wall at (-19.0, 7.3, -50.0), begun at 13.7 m/s
- through drawn board 1 x: basin/West Mouth at (19.7, 5.0, -28.8), begun at 11.5 m/s
- through drawn board 1 x: outfall/Outfall Hip at (60.5, 3.2, 17.5), begun at 13.8 m/s
- through drawn board 4 x: basin/Gate Pier at (24.6, 4.1, -39.8), begun at 8.0 m/s
- through drawn board 1 x: fishladder/Eel Rail at (-39.5, 1.8, 3.5), begun at 3.4 m/s
- through drawn board 1 x: basin/Basin South-east Corner at (35.2, 5.0, -29.2), begun at 12.6 m/s
- through drawn board 1 x: haulroad/Landing Parapet at (60.0, 0.9, 9.4), begun at 14.0 m/s
- through drawn board 1 x: basin/Basin North Wall at (32.3, 5.0, -51.0), begun at 12.6 m/s
- through drawn board 1 x: fishladder/Screens Quarter at (-43.4, 6.5, -37.0), begun at 14.0 m/s
- through drawn board 1 x: doubleset/Lower Eight at (-19.2, 3.8, -13.7), begun at 14.1 m/s
- through drawn board 1 x: channel/Viaduct Pier One at (-24.0, 1.9, 22.0), begun at 8.0 m/s
- through drawn board 2 x: hall/The Headrace at (20.1, 2.6, -12.6), begun at 13.2 m/s
- through drawn board 1 x: fishladder/Plaza Parapet at (-36.0, 4.2, -21.7), begun at 14.0 m/s
- through drawn board 1 x: outfall/Landing Stage at (-49.8, 1.7, 28.9), begun at 14.0 m/s
- through drawn board 1 x: terrace/Walk Ledge North at (47.0, 0.7, -17.6), begun at 13.4 m/s
- through drawn board 2 x: fishladder/Fish Steps Three at (-39.8, 3.1, -14.7), begun at 14.2 m/s
- through drawn board 1 x: terrace/West Draft Hubba East at (8.1, 1.9, 12.5), begun at 14.0 m/s
- through drawn board 1 x: penstocks/East Headwall at (28.5, 5.9, -27.0), begun at 14.0 m/s

# Condition 5: the lines with hands that are off

> Shift them by up to a tenth of a second, as hands would, and check that most lines still land. (PROMPT.md, condition 5)

| the fixed set of lines | pressed by | lines that land in more than half of their plays, pressed where he gets to the place | of all plays | ... pressed by the clock | of all plays |
|---|---|---|---|---|---|
| planned (set 9ea72caf) | hands alone | **40 of 91** (NOT most) | 49 % | **23 of 91** (NOT most) | 30 % |
| found (set 9ea72caf) | hands alone | **18 of 91** (NOT most) | 22 % | **6 of 91** (NOT most) | 15 % |

Every press and release by itself up to 0.1 s early or late (20 plays a line); the two rows of a set are the same lines, the same shifts and the same rule. The windows of single presses: research/prove/windows.

## Which of these numbers are the same by identity, and which need this run

- Read from the level, nothing is driven: the same as long as the level's key `dd8acc0ace` (md5 of col.bin, edges.json, meta.json) is: triangles, things, places, rims, seams, low ends of sides; edges, metres, places on them; how thick the wood of the trees is. What is seen against what is solid (F) needs the same picture as well.
- Driven on the simulation: the same by identity as long as the simulation's key `51ce85da` and the level's are (the programs are deterministic: the same seed is the same run, on this engine and this Mac): places got to, every run of A, every flight of B, the walls, standing, the wild players, each play of a fixed line, each run of a bot by its number. On another key they need the run: this page is of this key only.
- Stopped by the clock, so another number each time however the keys are: how many lines C finds and tries, how many runs D plays and breeds. What they are judged by is told with that number.
- The body's, not the simulation's: the falls on every square metre and the game's own session (they need the session's files of the same commit, tools/prove/sim_files.py).

Made by `tools/prove/first_page.py` on 2026-11-30 16:40 from the rows in `out`. Nothing in it is typed by hand.
