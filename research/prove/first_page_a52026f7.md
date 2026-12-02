# Condition 2: every surface and every edge

> An automated test has read every surface and edge from the level itself, driven the skater at each from several angles and speeds, at 30 and 120 frames a second, and shown that none can be passed through and every edge that should grind does. (PROMPT.md, condition 2)

| | surfaces | edges |
|---|---|---|
| Read from the level | 394,728 triangles of 299 things, cut into 47,608 places of about 1 m2 (and 3,527 rims, 22,665 seams of the ground, 1,408 low ends of sides) | 258 edges (rails, ledges, kerbs, copings), 2,055 m, every 1.5 m of them a place: 1,554 |
| Driven at | 47,608 of 47,608 places (100 %); got to 34,696 of them; the others, each listed with its reason: buried: the open side is inside something 7237, buried: nothing below, it faces the ground from under it 4985, air: no room to start and air: way blocked 289, air: no room to start 103 | 258 of 258 (100 %) |
| From how many angles and speeds | each place: 5 angles (0, 45, -45, 70, -70 degrees) by 3 speeds (3, 8, 14 m/s), through the air (every third of them in the middle of an ollie) and rolled at it; rolled over it 4 ways at each speed; with hands that mash at 30 and at 120; on average 31.5 runs at each place | each place, both ways and from both sides: 5 angles (0, 5, 15, 30, 45 degrees) by 4 speeds (4, 6.5, 8.4, 9.7 m/s), falling at three speeds or in an ollie; on average 354 flights at each edge, and 469 of 469 ground the whole length both ways |
| Runs at 30 frames a second | 97,028 (hands that mash) | 45,631 flights, 45,428 locked (99.6 %) |
| Runs at 120 frames a second | 137,621 (hands that mash) | 45,793 flights, 45,563 locked (99.5 %) |
| Runs with the hands still | 857,521 (the rate cannot matter: 2073 of them again at 30 frames a second, 0 came out another way) | - |
| Passed through | **16** of 1,092,170 runs (through board 1, inside 4, below 11); 16 of them only where the program puts him: nobody in C and D had the height for it (the row below); **139** of 1,092,170 runs as drawn (through drawn body 7, through drawn board 132); in trees' tops 29, told and not judged | **0** in 91,424 flights |
| In the trees' crowns | foliage, accepted: 0 of 2 hits of a board, body or head in the trees' crowns (leaves and twigs give way: thinner than 5 cm; found: none), boughs and trunks, counted as passed through: through drawn body 2 (the thinnest 0.22 m); pictures and legs there, told: tree's top: through drawn body 32, tree's top: graze drawn board 5, tree's top: hang 4, tree's top: held up 4, tree's top: through drawn board 1 | walls and falls: in the summary |
| Caught in a tree | 9,230 runs fell where they touched a tree (nobody skates one; most of them were begun on a bough by the program). A looks at him until two ticks past the fall; how his body falls out of a tree is not looked at here (prove_crown_falls.gd) | - |
| Only where the program puts him | below 2: bounds/Boundary wall (needs 10.06 m of speed and height together, the most anybody had near there 9.26 m; could.py, 0.5 m margin: 0 of 2 could; no surface is crossed, he falls off a place nobody gets to); below 2: plaza/Gatehouse (needs 15.46 m of speed and height together, the most anybody had near there 9.16 m; could.py, 0.5 m margin: 0 of 2 could; no surface is crossed, he falls off a place nobody gets to); below 7: plaza/Gatehouse Wall (needs 15.46 m of speed and height together, the most anybody had near there 9.76 m; could.py, 0.5 m margin: 0 of 7 could; no surface is crossed, he falls off a place nobody gets to); inside 4: fell in there: Hit the wall (needs 18.26 m of speed and height together, the most anybody had near there 9.76 m; could.py, 0.5 m margin: 0 of 4 could; no surface is crossed, he falls off a place nobody gets to); through board 1: hall/Draft trench soffit (needs 11.13 m of speed and height together, the most anybody had near there 7.12 m; could.py, 0.5 m margin: 0 of 1 could; a surface IS crossed there, at a speed nobody has); through board 1: hall/Pit Two (needs 11.13 m of speed and height together, the most anybody had near there 7.12 m; could.py, 0.5 m margin: 0 of 1 could; a surface IS crossed there, at a speed nobody has) | - |
| From the ground | - | **790 of 882** (89.6 %) of tries from the ground lock: 5 m of run-up, an ollie, LOCK (the flights above begin placed in the air); 2,826 more had no room or no ground before it; what came instead: landed on outfall/Outfall and levee 43, landed on basin/Forebay basin 8, landed on terrace/Terrace and undercroft 8, landed on spillway/Spillway 7, before the pop: Hit the rail 6 |
| Edges that should grind and did not | - | **0**; 257 of 258 lock in at least nine of ten flights; less often: plaza/Gauge Pool 87 % of 789 (landed on plaza/Gauge Pool 79, rode a wall 15, bumped into something 11) |
| Taken from higher than 0.10 m | - | **0** of 4,982 locks on bars from between 0.10 and 0.12 m (at most 0.000 m), with a truck on the bar first; over bars higher than 0.12 m 0; over ledges, kerbs and copings 0 |
| The command | `zsh tools/prove/final.sh a43255d2 c3a424e0 45fea00589/d01adc01 ./work/wt/prover/work/prover2/final (stopped in D at 20:27; parts wf and the trees run by rest_r3.sh)` | the same |
| The simulation | `c3a424e0` (md5 of skater_sim.gd, world_query.gd, edge_set.gd), level `45fea00589`; commit a52026f7 (sim and score as committed, level as committed) frozen 2026-11-29 16:46 | the same |
| The final commit | `commit a43255d293 (a43255d2) key c3a424e0 level 45fea00589/d01adc01` (named; checked before the run: the sources of the copy are that commit's and the simulation's key is this one) | the same |
| The time it took | 2.3 h of one processor | 14 min of one processor |

What was passed through, one by one (the full list with the hands: `tools/prove/fails.py`):

- through drawn body 3 x: hall/Pit Two at (29.6, 1.4, -4.0), begun at 14.0 m/s
- through drawn body 5 x: forecourt/Cable Drum at (-34.9, 2.8, 7.9), begun at 3.0 m/s
- through drawn body 2 x: plaza/Tree at (-30.6, 7.8, -41.4), begun at 3.0 m/s
- through drawn board 6 x: terrace/Walk Ledge North at (47.0, 0.7, -17.6), begun at 13.4 m/s
- through drawn board 3 x: haulroad/Landing Parapet at (61.0, 0.9, 6.6), begun at 14.0 m/s
- through drawn board 6 x: plaza/Rack Wall at (-23.4, 7.7, -40.1), begun at 13.5 m/s
- through drawn board 2 x: terrace/West Draft Hubba East at (8.1, 1.9, 12.5), begun at 14.0 m/s
- through drawn board 1 x: fishladder/Towpath Kerb at (-51.1, 5.1, -30.6), begun at 8.0 m/s
- through drawn board 1 x: outfall/Outfall Hip at (60.5, 3.2, 17.5), begun at 13.8 m/s
- through drawn board 6 x: fishladder/Fish Steps Three at (-38.5, 3.2, -15.1), begun at 13.4 m/s
- through drawn board 2 x: hall/The Headrace at (20.1, 2.6, -12.6), begun at 13.2 m/s
- through drawn board 2 x: penstocks/West Headwall at (15.7, 4.5, -26.9), begun at 14.0 m/s
- through drawn board 1 x: spillway/Landing Ledge at (52.0, 1.2, 4.6), begun at 14.1 m/s
- through drawn board 8 x: hall/Pit Two at (32.1, 2.6, -5.3), begun at 8.0 m/s
- through drawn board 1 x: haulroad/Road Barriers at (64.9, 1.2, 7.4), begun at 12.6 m/s
- through drawn board 1 x: basin/The Slip at (9.9, 5.0, -33.0), begun at 8.0 m/s
- through drawn board 1 x: basin/Basin South-east Corner at (35.2, 5.0, -29.2), begun at 12.6 m/s
- through drawn board 2 x: fishladder/Fish Steps Two at (-41.5, 4.0, -23.9), begun at 14.1 m/s
- through drawn board 2 x: basin/Basin Hubba North at (13.5, 3.8, -41.1), begun at 14.0 m/s
- through drawn board 1 x: fishladder/Fish Steps Four at (-38.5, 2.6, -6.6), begun at 13.3 m/s
- through drawn board 9 x: doubleset/Upper Eight at (-18.8, 4.8, -23.7), begun at 4.4 m/s
- through drawn board 1 x: basin/Basin North Wall at (32.3, 5.0, -51.0), begun at 12.6 m/s
- through drawn board 2 x: hall/Balcony Sixteen at (5.3, 4.4, -13.8), begun at 8.8 m/s
- through drawn board 8 x: doubleset/Lower Eight at (-19.2, 3.8, -13.7), begun at 14.1 m/s
- through drawn board 1 x: channel/The Weir at (10.8, 0.8, 22.5), begun at 13.8 m/s
- through drawn board 1 x: doubleset/East Hubba at (-14.5, 3.2, -11.6), begun at 14.1 m/s
- through drawn board 2 x: channel/Viaduct Pier Three at (21.6, 1.9, 21.9), begun at 7.4 m/s
- through drawn board 1 x: hall/Balcony Hubba at (5.8, 4.6, -13.0), begun at 14.0 m/s
- through drawn board 1 x: channel/Viaduct Pier Two at (-2.4, 1.9, 21.8), begun at 5.0 m/s
- through drawn board 4 x: basin/Basin Stairs at (14.1, 3.0, -40.1), begun at 14.0 m/s
- through drawn board 2 x: bounds/Boundary wall at (-51.5, 9.6, -49.4), begun at 3.0 m/s
- through drawn board 2 x: fishladder/Plaza Parapet at (-36.4, 3.1, -13.0), begun at 11.7 m/s
- through drawn board 3 x: fishladder/Fish Steps Five at (-39.1, 1.9, 2.2), begun at 13.4 m/s
- through drawn board 3 x: basin/Basin Hubba South at (14.0, 3.5, -38.0), begun at 13.4 m/s
- through drawn board 4 x: basin/Gate Pier at (24.6, 4.1, -39.8), begun at 8.0 m/s
- through drawn board 8 x: hall/Generator at (37.9, 5.0, -14.7), begun at 8.2 m/s
- through drawn board 2 x: fishladder/Fish Pool Weirs at (-46.5, 3.6, -12.8), begun at 13.1 m/s
- through drawn board 1 x: fishladder/Pool Wall East at (-42.2, 0.9, 19.9), begun at 3.0 m/s
- through drawn board 1 x: outfall/River Parapet 4 at (0.0, 3.7, 36.6), begun at 14.0 m/s
- through drawn board 2 x: plaza/Gatehouse Wall at (-19.0, 7.3, -50.0), begun at 13.7 m/s
- through drawn board 5 x: fishladder/Fish Steps One at (-37.2, 5.0, -33.0), begun at 14.1 m/s
- through drawn board 1 x: fishladder/Counting House at (-41.5, 5.3, -40.6), begun at 14.0 m/s
- through drawn board 1 x: spillway/Training Wall at (52.0, 3.1, -38.9), begun at 14.0 m/s
- through drawn board 2 x: fishladder/Fish Steps Six at (-39.3, 1.0, 11.3), begun at 8.2 m/s
- through drawn board 2 x: hall/Roll-in at (1.0, 2.9, -9.8), begun at 3.1 m/s
- through drawn board 6 x: outfall/Gauge House at (62.4, 3.4, 27.5), begun at 13.4 m/s
- through drawn board 1 x: fishladder/Pool Wall West at (-46.8, 3.5, -11.3), begun at 12.2 m/s
- through drawn board 1 x: fishladder/Screens Quarter at (-43.4, 6.5, -37.0), begun at 14.0 m/s
- through drawn board 1 x: hall/Hall South Wall at (44.0, 12.9, 3.9), begun at 6.0 m/s
- through drawn board 1 x: basin/West Mouth at (19.7, 5.0, -28.8), begun at 11.5 m/s
- through drawn board 1 x: outfall/River Parapet 1 at (48.0, 3.7, 36.6), begun at 14.0 m/s
- through drawn board 1 x: basin/Basin North-east Corner at (39.3, 4.7, -47.5), begun at 14.1 m/s
- through drawn board 1 x: plaza/Guide Wall at (9.0, 5.4, -37.5), begun at 14.0 m/s
- through drawn board 1 x: hall/Marble Two at (35.2, 3.0, -1.2), begun at 3.0 m/s
- through drawn board 1 x: forecourt/Yard Drums at (-5.2, 3.5, -5.0), begun at 3.0 m/s
- through drawn board 2 x: hall/Pit One at (12.8, 2.6, -6.6), begun at 13.8 m/s
- through drawn board 1 x: hall/Number Three at (22.2, 3.1, -4.6), begun at 12.6 m/s
- through drawn board 1 x: forecourt/Wing Wall at (-8.0, 0.8, 14.6), begun at 3.0 m/s
- through drawn board 1 x: channel/Baffle 5 at (34.1, 0.9, 22.0), begun at 14.0 m/s
- through drawn board 1 x: hall/Bus Gallery at (21.3, 3.2, -17.2), begun at 12.6 m/s
- through drawn board 1 x: hall/Switch Cabinet at (34.6, 4.1, -18.9), begun at 14.0 m/s
- through drawn board 1 x: channel/Viaduct Pier One at (-24.0, 1.9, 22.0), begun at 8.0 m/s
- through drawn board 1 x: hall/Hall West Gable at (-3.4, 13.7, -17.6), begun at 5.1 m/s
- through drawn board 1 x: outfall/Outfall Corner at (58.2, 3.2, 30.8), begun at 14.0 m/s
- through drawn board 1 x: hall/Hall North Wall at (-4.0, 12.9, -19.9), begun at 6.0 m/s
- through drawn board 1 x: outfall/Landing Stage at (-49.8, 1.7, 28.9), begun at 14.0 m/s
- through drawn board 1 x: penstocks/East Headwall at (28.5, 5.9, -27.0), begun at 14.0 m/s
- through drawn board 1 x: outfall/River Parapet 3 at (24.0, 3.7, 36.6), begun at 14.0 m/s

# Condition 5: the lines with hands that are off

> Shift them by up to a tenth of a second, as hands would, and check that most lines still land. (PROMPT.md, condition 5)

| the fixed set of lines | pressed by | lines that land in more than half of their plays, pressed where he gets to the place | of all plays | ... pressed by the clock | of all plays |
|---|---|---|---|---|---|
| planned (set a52026f7) | hands alone | **41 of 91** (NOT most) | 47 % | **18 of 91** (NOT most) | 30 % |
| planned (set a52026f7) | through the game's help | **42 of 91** (NOT most) | 48 % | **20 of 91** (NOT most) | 31 % |
| found (set a52026f7) | hands alone | **17 of 91** (NOT most) | 24 % | **13 of 91** (NOT most) | 20 % |
| found (set a52026f7) | through the game's help | **17 of 91** (NOT most) | 25 % | **13 of 91** (NOT most) | 20 % |

Every press and release by itself up to 0.1 s early or late (20 plays a line); the two rows of a set are the same lines, the same shifts and the same rule. The windows of single presses: research/prove/windows.

## Which of these numbers are the same by identity, and which need this run

- Read from the level, nothing is driven: the same as long as the level's key `45fea00589` (md5 of col.bin, edges.json, meta.json) is: triangles, things, places, rims, seams, low ends of sides; edges, metres, places on them; how thick the wood of the trees is. What is seen against what is solid (F) needs the same picture as well.
- Driven on the simulation: the same by identity as long as the simulation's key `c3a424e0` and the level's are (the programs are deterministic: the same seed is the same run, on this engine and this Mac): places got to, every run of A, every flight of B, the walls, standing, the wild players, each play of a fixed line, each run of a bot by its number. On another key they need the run: this page is of this key only.
- Stopped by the clock, so another number each time however the keys are: how many lines C finds and tries, how many runs D plays and breeds. What they are judged by is told with that number.
- The body's, not the simulation's: the falls on every square metre and the game's own session (they need the session's files of the same commit, tools/prove/sim_files.py).

Made by `tools/prove/first_page.py` on 2026-11-29 21:03 from the rows in `out`. Nothing in it is typed by hand.
