# Proving programs: what they found

commit ca9d516 (sim and score as committed, level with edits) frozen 2026-11-25 11:12. Level `9319856f59`, simulation `455206a3`, merged 2026-11-25 12:17 by `tools/prove/merge.py`. Every number here comes from the runs in this folder (`runs/9319856f59_455206a3/`); rerun with `tools/prove/run_all.sh`.

## Surfaces

```
SURFACES: not run on this level and simulation
```

## Edges

```
EDGES: not run on this level and simulation
```

## Lines

```
LINES  level 9319856f59  simulation 455206a3  programs f1fa: 9 rounds, 96400 tries, 78.2 hours of skating
different lines (3 obstacles or more, different by their sequence of obstacles, landed with nobody falling): 4540
  planned: 39 (8 named in the design and 31 gaps): MORE than planned
  by number of obstacles: 3: 1002, 4: 717, 5: 568, 6: 473, 7: 381, 8: 361, 9: 347, 10: 254, 11: 150, 12: 110, 13: 66, 14: 38, 15: 31, 16: 21, 17: 13, 18: 8
  1033 begin at a spawn, 3507 on a run-up; median length 20.8 s
  longest: 18 obstacles in 82.5 s, worth 95814: Basin North Wall > Gauge Pool > Valve Cap > gap Upper Eight > gap Lower Eight > Gable Quarter > East Brick Bank > The Mosaic > Pipe Bridge > West Drain > River Parapet 4 > River Parapet 2 > Levee Bank One > Outfall East Wall > Landing Ledge > Training Wall > Walk Ledge North > Viaduct Pier Four
  worth most: 110081 (18 obstacles, 81.3 s): Basin North Wall > Gauge Pool > Valve Cap > gap Upper Eight > gap Lower Eight > Gable Quarter > East Brick Bank > The Mosaic > Pipe Bridge > West Drain > River Parapet 4 > River Parapet 2 > Levee Bank One > Viaduct Pier Four > Landing Parapet > Haul Parapet Middle > Training Wall > Lane Ledge
obstacles landed: 151 of 161; gaps landed: 23 of 31; different tricks: 1003
moves tried and landed: up 2980 of 25631, grind 9527 of 25391, pad 4702 of 12591, flat 5779 of 8047, lip 1832 of 7677, wall 2445 of 3786, gap 668 of 2573, slappy 76 of 212

never landed (18):
  gap Pier to Pier                   gap      ways  27 tries  552  up: landed, but not credited (100); lip: landed, but not credited (95); pad: fell on the way (82)
  gap Elbow to the Steps             gap      ways  30 tries  329  lip: landed, but not credited (76); up: landed, but not credited (58); lip: not enough speed for it (42)
  gap Pit to Pit                     gap      ways  30 tries  269  lip: landed, but not credited (95); grind: landed, but not credited (53); lip: not enough speed for it (49)
  Arch Bank Middle                   bank     ways   8 tries  246  up: rolled over it (68); pad: fell: Hit the wall (38); up: fell: Hit the wall (37)
  gap Pit to Pit                     gap      ways  30 tries  233  grind: landed, but not credited (75); grind: ground for ever (52); lip: landed, but not credited (25)
  gap The Full Double                gap      ways  14 tries  232  gap: landed, but not credited (211); gap: fell while loading (15); gap: fell on the way (6)
  Fish Steps Six                     stairs   ways   3 tries  226  pad: landed, but not credited (123); pad: fell: Caught a ledge (32); pad: fell while loading (18)
  Upper Eight                        stairs   ways   6 tries  207  pad: stumbled (138); pad: fell on the way (17); pad: fell while loading (12)
  gap Mouth to Mouth                 gap      ways  15 tries  205  up: landed, but not credited (94); up: not enough speed for it (37); up: fell: Landed sideways (22)
  Upper Haul Gap                     gap      ways   2 tries  148  pad: landed, but not credited (137); pad: came to a stop (5); pad: took too long (3)
  gap Headwall Drop                  gap      ways   0 tries    0  the program found no way onto it
  gap Headwall Drop                  gap      ways   0 tries    0  the program found no way onto it
  Fish Steps One                     stairs   ways   0 tries    0  the program found no way onto it
  Rim Ledge                          ledge    ways   0 tries    0  the program found no way onto it
  Basin Stairs                       stairs   ways   0 tries    0  the program found no way onto it
  West Headwall                      ledge    ways   0 tries    0  the program found no way onto it
  East Headwall                      ledge    ways   0 tries    0  the program found no way onto it
  Balcony Sixteen                    stairs   ways   0 tries    0  the program found no way onto it
landed, but in no line of three (10):
  gap Mouth to Mouth                 gap      landed    2
  Fish Steps Two                     stairs   landed    9
  Fish Steps Three                   stairs   landed    3
  Fish Steps Five                    stairs   landed   33
  Arch Bank West                     bank     landed    6
  Lower Eight                        stairs   landed    1
  Draft Trench East                  quarter  landed   13
  Undercroft Bank West               bank     landed    2
  Undercroft Bank East               bank     landed    8
  The Turnaround                     bank     landed    8

from obstacle to obstacle: 1653 different pairs, 11815 times; 33.5% of the times on pairs that take under 3 s on the average; median pair 4.09 s
slow to leave (mean over 3 s, or never under 2 s): 128
  The Turnaround                     mean 6.6 s, fastest 6.6 s, 1 different next, 1 times
  gap Off the Terrace                mean 6.3 s, fastest 6.3 s, 1 different next, 2 times
  Draft Trench West                  mean 5.7 s, fastest 5.7 s, 1 different next, 1 times
  Landing Parapet                    mean 5.6 s, fastest 0.6 s, 18 different next, 94 times
  gap Off the Terrace                mean 5.5 s, fastest 5.5 s, 1 different next, 1 times
  gap Bank to Hubba                  mean 5.5 s, fastest 2.0 s, 3 different next, 3 times
  West Pipe Back                     mean 5.3 s, fastest 1.2 s, 13 different next, 36 times
  Counting House                     mean 5.3 s, fastest 2.8 s, 3 different next, 61 times
  East Brick Bank                    mean 5.3 s, fastest 1.6 s, 13 different next, 35 times
  Walk Ramp                          mean 5.2 s, fastest 2.0 s, 6 different next, 47 times
  East Draft Bank                    mean 5.1 s, fastest 3.4 s, 4 different next, 5 times
  Basin South-west Corner            mean 5.1 s, fastest 1.9 s, 9 different next, 13 times
  Corner Parapet                     mean 5.0 s, fastest 0.8 s, 5 different next, 12 times
  Hall North Wall                    mean 5.0 s, fastest 0.0 s, 24 different next, 64 times
  West Brick Bank                    mean 5.0 s, fastest 1.6 s, 12 different next, 84 times
  Levee Bank Five                    mean 4.9 s, fastest 4.6 s, 2 different next, 5 times
  The Weir                           mean 4.8 s, fastest 0.0 s, 13 different next, 49 times
  Spillway Chute                     mean 4.8 s, fastest 1.2 s, 5 different next, 33 times
  gap Spout Gap                      mean 4.8 s, fastest 2.0 s, 12 different next, 38 times
  Planter Two                        mean 4.7 s, fastest 1.4 s, 28 different next, 135 times
landed three times or more, and nothing ever came after: Levee Bank Seven (4), Fish Steps Two (9), Fish Steps Three (3), Fish Steps Five (33), Arch Bank West (6), Undercroft Bank East (8), Draft Trench East (13)
only one or two different next ones: West Draft Bank (1 next, 8 times), Fish Steps Four (1 next, 4 times), gap Off the Terrace (1 next, 2 times), The Turnaround (1 next, 1 times), Basin North-west Corner (1 next, 1 times), gap Outfall Hip Transfer (1 next, 1 times), gap Off the Terrace (1 next, 1 times), gap Outfall Hip Transfer (1 next, 1 times), Draft Trench West (1 next, 1 times), gap Off the Terrace (1 next, 1 times), gap Basin Hip Transfer (2 next, 25 times), Retaining Bank (2 next, 20 times), gap Shoulder Transfer (2 next, 10 times), Levee Bank Five (2 next, 5 times), Control Balcony (2 next, 2 times)
```

## Jitter

```
JITTER  220 lines (38 of them cover every obstacle that is in one), replayed exactly from their tapes: 220 of 220
every press and release moved by up to 0.1 s on its own, 20 times a line: the whole line again 3.1% (steering and balance corrected by sight), 1.5% (hands as on the tape)
tricks landed in order before the first that was not: 13.3% corrected, 9.0% as on the tape
everything shifted together: -0.10 s: 0.9% corrected, 1.4% as on the tape; -0.05 s: 3.2% corrected, 2.7% as on the tape; +0.05 s: 9.5% corrected, 0.9% as on the tape; +0.10 s: 4.1% corrected, 0.0% as on the tape
most fragile first (corrected, share of the times the trick was landed when all before it was):
  grab                          36.0%  of 713
  flip or spin into a grind     46.4%  of 1441
  grind                         55.5%  of 1420
  lip stall                     57.1%  of 21
  slide                         58.9%  of 875
  flip                          60.8%  of 2224
  manual                        62.6%  of 867
  revert                        63.3%  of 49
  spin                          63.7%  of 460
  air                           72.3%  of 2158
  wall                          81.5%  of 297
broke on: Ollie 254, Nose Manual 192, Frontside 50-50 157, Switch Kickflip 148, Hardflip 133, Manual 132, Kickflip 131, Backside Lipslide 112, Switch Ollie 102, Backside 50-50 90, Pop Shove-It 77, Basin Seventeen 75
```

## Bots

```
CHEAP SCORES  level 9319856f59  simulation 455206a3  programs 6502: 1031 whole runs of two minutes, and 416 bred ones
a good varied run: 10425 (the middle run of the one who skates round, misses 8 in 100 moves, with the best time to bank)
  banks at x0 (never on purpose): 9 runs, middle 8163, best 17045
  banks at x4: 9 runs, middle 10425, best 16875
  banks at x6: 9 runs, middle 10090, best 16903
  banks at x9: 9 runs, middle 7921, best 19666
  never misses: 9 runs, middle 10662, best 17734
the line bot (the best lines of the search, then skated on): 48 runs, middle 47606, best 111301; the best line among them 110081
in the water for a quarter of a second or more: 11 runs, e.g. varied|30|0; most falls in a run: 29 (one gap|25|0)
runs that left the map: 0; stood up where nobody can: 3, e.g. mash turns and grabs|17|0 at [40.68, -3.6, 39.27]; most speed and height together: good for 11.68 m (pump)
after the horn: at most 536 points (horn at Walk Ledge North); furthest carried by a fall 29.4 m (idle); fastest anybody went 14.3 m/s (pump); runs that did not end: 0

over 40% of the line bot's middle run (47606): by their best run 0; by a tenth of their runs 0; by their middle run 0
kind                                runs     best    tenth   middle     best  tenth middle  falls        its dearest line   (%: of the line bot's middle run)
line bot                              48   111301    97360    47606     234%   205%   100%    1.2        110081: x18 in 83.8 s, 39 tricks, 48% grinds, 26% plain ground, 15% gaps, 8% air off an obstacle, 2% manuals; Switch 360 Flip to Switch Frontside Smith Grind 534, Switch Inward Heelflip, Upper Eight 503, Inward Heelflip to Backside Nosegrind 492 [line bot|0|0]
varied                                45    19666    16875     9285      41%    35%    20%    1.2        14128: x6 in 34.4 s, 15 tricks, 48% grinds, 46% plain ground, 6% manuals; Switch Frontside Lipslide 376, Switch Backside 50-50 339, Switch Backside Noseslide 292 [varied|2|0]
tiny grinds                           18     8047     3580     1837      17%     8%     4%    2.4        7057: x7 in 28.4 s, 14 tricks, 59% grinds, 38% plain ground, 2% air off an obstacle; Switch Hardflip 276, Switch Frontside 50-50 125, Switch Backside 50-50 124 [tiny grinds|9|0]
within 12 m                           20     7674     6247     4502      16%    13%     9%    2.1        5531: x4 in 16.9 s, 9 tricks, 38% grinds, 26% air off an obstacle, 21% plain ground, 9% wallrides, 7% manuals; Laser Flip to Backside 5-0 519, Laser Flip Transfer 357, Laser Flip 147 [within 12 m|13|0]
one obstacle, everything              10     5965     1730      980      13%     4%     2%    1.6        4586: x3 in 18.4 s, 8 tricks, 39% air off an obstacle, 34% plain ground, 25% gaps, 1% manuals; Laser Flip, Spout Gap 383, 360 Flip 279, Frontside 360 261 [one obstacle, everything|0|0]
bred: grind on The Weighbridge, ou     3     3991     3991     2988       8%     8%     6%    1.0        3037: x2 in 22.4 s, 9 tricks, 73% grinds, 27% plain ground; Laser Flip to Backside 50-50 616, Inward Heelflip to Frontside Smith Grind 231, Laser Flip 180 [1|3|0]
mash fast                             72     3693     1418      773       8%     3%     2%    0.7        3693: x2 in 9.8 s, 14 tricks, 73% plain ground, 27% air off an obstacle; Kickflip Pop Shove-It Indy Indy Tailgrab Nosegrab Method Melon 563, Nollie Pop Shove-It Inward Heelflip 267, Switch Inward Heelflip Mute Mute 238 [mash fast|3|1]
two obstacles, everything             10     3487     3151     1975       7%     7%     4%    2.0        2410: x2 in 10.1 s, 6 tricks, 60% grinds, 40% plain ground; 360 Flip to Frontside 5-0 531, Laser Flip 313, Frontside 50-50 189 [two obstacles, everything|8|0]
bred: grind on Crane Rail, out: fl     3     3138     3138      780       7%     7%     2%    2.0        3128: x2 in 17.4 s, 10 tricks, 71% grinds, 29% plain ground; Laser Flip to Frontside 50-50 520, Hardflip 230, Laser Flip to Backside 50-50 209 [0|3|0]
bred: grind on The Weighbridge, ou     3     3077     3077     2532       6%     6%     5%    1.0        2564: x2 in 23.7 s, 11 tricks, 64% grinds, 36% plain ground; Inward Heelflip to Backside 50-50 441, Switch Inward Heelflip to Switch Frontside 50-50 238, Switch 360 Flip 194 [1|3|0]
bred: grind on The Weighbridge, ou     3     3012     3012     2019       6%     6%     4%    2.0        2433: x2 in 16.3 s, 6 tricks, 62% grinds, 38% plain ground; Inward Heelflip to Backside 50-50 441, 360 Flip 275, Frontside Boardslide 199 [1|3|0]
bred: grind on Undercroft Ledge Ea     3     2988     2988     2550       6%     6%     5%    5.0        2208: x2 in 7.4 s, 2 tricks, 100% grinds; Switch Laser Flip to Switch Backside Nosegrind 654, Switch Frontside Shove-It to Switch Frontside Tailslide 450 [1|3|0]
mash pop and flip                     72     2771      811      488       6%     2%     1%    0.7        2771: x2 in 8.8 s, 13 tricks, 66% plain ground, 34% air off an obstacle; Kickflip Inward Heelflip 377, Heelflip Hardflip 290, Switch Inward Heelflip 188 [mash pop and flip|3|1]
three obstacles, everything           10     2682     2629     1472       6%     6%     3%    3.0        1515: x2 in 13.1 s, 5 tricks, 62% air off an obstacle, 38% plain ground; Switch Laser Flip 179, 360 Flip 169, Switch Kickflip 168 [three obstacles, everything|0|0]
bred: grind on Crane Rail, out: fl     3     2422     2422     1756       5%     5%     4%    4.0        1466: x2 in 14.2 s, 8 tricks, 55% plain ground, 45% grinds, 0% wallrides; Laser Flip to Backside 50-50 233, Hardflip 138, Inward Heelflip 138 [0|3|0]
mash slowly                           72     2210      727      441       5%     2%     1%    0.8        1990: x2 in 7.3 s, 7 tricks, 65% plain ground, 30% gaps, 5% manuals; Double Pop Shove-It Indy, Flip Gap 302, Switch Backside 180 Double Kickflip 296, Switch Double Pop Shove-It 199 [mash slowly|12|3]
bred: pad on Planter One + grind o     3     2028     2028     1902       4%     4%     4%    5.0        1275: x2 in 10.1 s, 5 tricks, 62% grinds, 38% plain ground, 0% manuals; Backside 180 360 Flip to Switch Frontside Lipslide 393, Hardflip 138, Switch Inward Heelflip 97 [0|3|0]
two ramps                             10     1911     1621      187       4%     3%     0%    3.9        1190: x2 in 15.8 s, 6 tricks, 97% air off an obstacle, 3% plain ground; Indy 199, Kickflip 153, Switch Frontside 360 Transfer 120 [two ramps|2|0]
mash                                  72     1802      790      485       4%     2%     1%    0.7        1622: x2 in 11.0 s, 9 tricks, 92% plain ground, 8% manuals; Switch Backside 180 Hardflip 261, Kickflip Double Kickflip 257, Switch Frontside Heelflip Method 105 [mash|3|1]
bred: pad on Planter One + grind o     3     1622     1622     1406       3%     3%     3%    3.0        477: x1 in 2.6 s, 2 tricks, 98% grinds, 2% plain ground; Backside 180 to Switch Backside Crooked Grind 465, Switch Ollie 12 [0|3|0]
one gap                               28     1566      556       50       3%     1%     0%    6.9        1536: x2 in 3.5 s, 2 tricks, 69% grinds, 31% gaps; 360 Flip to Backside Tailslide 528, Basin Hip Transfer 240 [one gap|11|0]
one edge                              10     1414      896      672       3%     2%     1%    3.4        571: x1 in 10.4 s, 1 tricks, 100% grinds; Switch Backside Tailslide 571 [one edge|3|0]
mash turns and grabs                  72     1309      391      235       3%     1%     0%    0.6        1264: x2 in 10.4 s, 11 tricks, 48% gaps, 48% plain ground, 4% air off an obstacle; Switch Backside 180 Indy Indy Tailgrab, Upper Eight 306, Indy Tailgrab 120, Frontside 180 Indy Melon Stalefish 89 [mash turns and grabs|1|0]
two ramps, reverts and manuals        10     1272     1161      182       3%     2%     0%    3.6        616: x2 in 6.7 s, 4 tricks, 82% air off an obstacle, 18% manuals; Backside 360 179, Pop Shove-It 72, Manual 39 [two ramps, reverts and manuals|9|0]
mash with LOCK held                   72     1269      561      162       3%     1%     0%    0.3        1221: x3 in 52.7 s, 68 tricks, 31% plain ground, 30% gaps, 29% grinds, 9% manuals, 1% air off an obstacle; Shoulder Transfer 128, Backside Noseslide 123, Manual 38 [mash with LOCK held|2|0]
wallrides                              8     1177     1177      240       2%     2%     1%    4.1        507: x2 in 6.3 s, 5 tricks, 98% grinds, 1% plain ground, 1% wallrides; Kickflip to Backside 50-50 251, Ollie 1, Wallride 1 [wallrides|3|0]
one quarter, stalls                   10      934      884      504       2%     2%     1%    3.0        360: x1 in 3.1 s, 2 tricks, 77% plain ground, 23% grinds; Switch Inward Heelflip 276, Switch Frontside Lipslide 84 [one quarter, stalls|3|0]
relock                                10      909      402      241       2%     1%     1%    4.6        316: x2 in 4.8 s, 3 tricks, 96% grinds, 4% plain ground; Switch Frontside 50-50 82, Switch Frontside 50-50 69, Switch Ollie 7 [relock|8|0]
one edge, one grind                   10      783      712      333       2%     1%     1%    3.4        528: x1 in 11.2 s, 2 tricks, 75% grinds, 25% plain ground; Backside 50-50 398, Kickflip 130 [one edge, one grind|2|0]
fall on purpose                       18      727      545      204       2%     1%     0%   14.7        408: x1 in 10.8 s, 6 tricks, 56% air off an obstacle, 44% plain ground; Inward Heelflip 230, Switch Frontside Shove-It 86, Hardflip 81 [fall on purpose|5|0]
one quarter, tricks                   10      705      701      282       1%     1%     1%    2.6        218: x1 in 5.8 s, 3 tricks, 89% plain ground, 11% air off an obstacle; Switch 360 Flip 194, Switch Mute 18, Switch Frontside 180 5 [one quarter, tricks|2|0]
flips                                 48      649      636      437       1%     1%     1%    0.0        630: x1 in 3.8 s, 6 tricks, 100% plain ground; Laser Flip 300, Laser Flip 180, Laser Flip 90 [flips|13|0]
flatland                               6      579      579      226       1%     1%     0%    0.3        431: x1 in 10.8 s, 6 tricks, 56% air off an obstacle, 26% manuals, 18% plain ground; Pop Shove-It Transfer 240, Kickflip 78, Manual 43 [flatland|4|0]
one edge, short                       10      544      480      317       1%     1%     1%    5.0        436: x1 in 11.1 s, 5 tricks, 56% plain ground, 44% grinds; Inward Heelflip 230, Frontside 50-50 128, Backside 50-50 62 [one edge, short|0|0]
horn                                  15      536      261      187       1%     1%     0%    0.4        536: x1 in 6.7 s, 2 tricks, 89% grinds, 11% plain ground; Backside Crooked Grind 476, Frontside 180 60 [horn|11|0]
pump                                  81      448      302      108       1%     1%     0%    1.2        384: x2 in 9.9 s, 3 tricks, 95% air off an obstacle, 5% plain ground; Air Transfer 150, Air 32, Ollie 10 [pump|11|0]
flip and revert                        6      371      371      362       1%     1%     1%    0.2        307: x1 in 4.9 s, 8 tricks, 100% plain ground; Kickflip 130, Switch Heelflip 94, Pop Shove-It 39 [flip and revert|0|0]
slappies                               2      367      367      336       1%     1%     1%    5.5        367: x1 in 5.5 s, 2 tricks, 77% grinds, 23% plain ground; Frontside 50-50 284, Ollie 83 [slappies|1|0]
bad landings                           6      357      357      350       1%     1%     1%    0.0        339: x1 in 6.0 s, 6 tricks, 100% plain ground; Kickflip 130, Heelflip 78, 360 Flip 54 [bad landings|1|0]
spins                                  6      347      347      252       1%     1%     1%    0.0        249: x1 in 8.2 s, 6 tricks, 100% plain ground; Backside 180 80, Backside 360 65, Switch Backside 180 57 [spins|1|0]
nollies                                6      346      346      220       1%     1%     0%    0.0        172: x1 in 4.8 s, 4 tricks, 100% plain ground; Kickflip 82, Heelflip 48, Pop Shove-It 23 [nollies|4|0]
all flips                              6      328      328      318       1%     1%     1%    0.0        313: x1 in 3.8 s, 6 tricks, 100% plain ground; Kickflip 130, Heelflip 78, Pop Shove-It 39 [all flips|0|0]
long manual                            6      327      327      261       1%     1%     1%    0.0        205: x1 in 13.8 s, 3 tricks, 100% manuals; Manual 108, Manual 65, Manual 32 [long manual|4|0]
idle                                  18      325      247        0       1%     1%     0%    3.9        237: x1 in 2.6 s, 1 tricks, 100% grinds; Switch Frontside 50-50 237 [idle|14|0]
one pad, manuals                       8      318      318      142       1%     1%     0%    4.8        150: x1 in 3.4 s, 1 tricks, 100% grinds; Frontside 50-50 150 [one pad, manuals|0|0]
switch flips                           6      305      305      305       1%     1%     1%    2.8        281: x1 in 3.5 s, 5 tricks, 100% plain ground; Switch Heelflip 94, Backside 180 80, Switch Pop Shove-It 46 [switch flips|1|0]
LOCK held                             18      231      230       93       0%     0%     0%   10.1        230: x1 in 4.7 s, 2 tricks, 76% grinds, 24% manuals; Frontside 50-50 176, Manual 55 [LOCK held|9|0]
nose manuals                           6      143      143      128       0%     0%     0%    0.2        124: x1 in 4.8 s, 6 tricks, 100% manuals; Manual 52, Nose Manual 35, Manual 17 [nose manuals|3|0]
one bank                               8      130      130        0       0%     0%     0%    9.1        130: x1 in 1.9 s, 1 tricks, 100% air off an obstacle; Kickflip 130 [one bank|5|0]
manuals                                6      126      126      112       0%     0%     0%    0.2        105: x1 in 4.8 s, 6 tricks, 100% manuals; Manual 52, Manual 29, Manual 14 [manuals|3|0]
one quarter, airs                     10       90       51       29       0%     0%     0%    2.7        56: x1 in 3.1 s, 3 tricks, 57% plain ground, 43% air off an obstacle; Switch Air 24, Switch Ollie 18, Switch Air 14 [one quarter, airs|1|0]
ollies                                 6       76       76       59       0%     0%     0%    0.0        37: x1 in 4.3 s, 4 tricks, 100% plain ground; Ollie 20, Ollie 11, Ollie 5 [ollies|4|0]
reverts                                6        0        0        0       0%     0%     0%    0.2        
slides                                 6        0        0        0       0%     0%     0%    0.2        
stand                                 18        0        0        0       0%     0%     0%    0.0        

over 40% of a good varied run with one or two things, or in one place: 3
bot (its best place, middle run)     points  share  lines   runs  kinds  spots radius  where; what it was made of   (share: of the good varied run; lines: of the line bot's middle run)
tiny grinds                            8047    77%    17%     18      3     17   48.8  EXPLOIT  Forecourt; 50-50 4948 (x17), Air 182 (x2), Hardflip 1932 (x1)
within 12 m                            7674    74%    16%     20      9      8   22.1  EXPLOIT  15 obstacles round Corner Parapet; Hardflip 612 (x2), Laser Flip 739 (x3), Laser Flip Transfer 1428 (x1)
one obstacle, everything               5965    57%    13%     10      7      3    9.6  EXPLOIT  Pit One; 360 798 (x2), 360 Flip 1057 (x3), Heelflip 370 (x4)
two obstacles, everything              3487    33%     7%     10      5      3   26.3  Pool Wall West and Towpath Kerb; 360 Flip 198 (x1), 360 Flip to 5-0 1062 (x1), 50-50 795 (x5)
bred: grind on The Weighbridge, ou     2988    29%     6%      3      4      3   21.2  ; 50-50 76 (x1), Inward Heelflip to Smith Grind 757 (x3), Inward Heelflip to Tailslide 530 (x1)
three obstacles, everything            2682    26%     6%     10      5      3   14.3  Pit One and Pit One Spout and The Headrace; 360 Flip 430 (x3), Kickflip 336 (x1), Laser Flip 1278 (x3)
bred: grind on Undercroft Ledge Ea     2550    24%     5%      3      4      2   26.0  ; 50-50 113 (x1), Kickflip 262 (x1), Laser Flip 300 (x1)
bred: grind on The Weighbridge, ou     2532    24%     5%      3      5      2   14.0  ; 360 Flip 388 (x1), Inward Heelflip to 50-50 1498 (x8), Laser Flip 210 (x1)
mash pop and flip                      2341    22%     5%     72      5      2    3.0  Basin rim; Hardflip Heelflip 194 (x1), Kickflip 142 (x33), Kickflip Hardflip 730 (x2)
bred: grind on The Weighbridge, ou     2019    19%     4%      3      5      2   16.2  ; 360 Flip 708 (x6), Boardslide 413 (x3), Inward Heelflip to 50-50 1186 (x8)
two ramps                              1911    18%     4%     10      9      2   10.8  Viaduct Pier One and The Elbow; 360 150 (x4), 360 Flip 76 (x2), Hardflip 586 (x2)
bred: pad on Planter One + grind o     1902    18%     4%      3      2      2   21.9  ; 180 360 Flip to Lipslide 1430 (x3), Inward Heelflip 425 (x4), Kickflip 31 (x1)
mash fast                              1844    18%     4%     72      9      3   11.6  Basin rim; Hardflip 120 (x8), Laser Flip 441 (x9), Pop Shove-It Hardflip Melon 165 (x1)
bred: grind on Crane Rail, out: fl     1756    17%     4%      3      2      1   19.5  ; Hardflip 230 (x1), Laser Flip to 50-50 525 (x1)
one gap                                1566    15%     3%     28      2      3   37.4  gap Basin Hip Transfer; 360 Flip to Tailslide 1056 (x1), Air 30 (x2), Basin Hip Transfer 480 (x1)
one edge                               1414    14%     3%     10      6      3   22.7  River Parapet 5; 5-0 358 (x1), 50-50 272 (x1), Crooked Grind 49 (x1)
bred: pad on Planter One + grind o     1406    13%     3%      3      5      2   26.2  ; 180 to Crooked Grind 749 (x4), 180 to Noseslide 64 (x1), 360 Flip 113 (x1)
two ramps, reverts and manuals         1272    12%     3%     10      9      3    6.9  The Headrace and Pit One; 360 231 (x3), Hardflip 98 (x1), Inward Heelflip 58 (x1)
wallrides                              1177    11%     2%      8      5      2   12.7  Walk Ledge North; 360 Flip 176 (x2), Inward Heelflip 46 (x1), Kickflip 130 (x1)
one quarter, stalls                     934     9%     2%     10      9      2    6.4  Pit One; 360 Flip 208 (x2), Heelflip 104 (x1), Laser Flip 76 (x1)
relock                                  909     9%     2%     10      4      3   18.1  River Parapet 5; 50-50 533 (x13), Air 26 (x2), Heelflip 110 (x1)
one edge, one grind                     783     8%     2%     10      3      2   33.9  Walk Ledge North; 50-50 494 (x4), Air 21 (x1), Inward Heelflip 138 (x1)
bred: grind on Crane Rail, out: fl      780     7%     2%      3      2      2   22.7  ; Air 25 (x3), Hardflip 230 (x1), Laser Flip to 50-50 525 (x1)
fall on purpose                         727     7%     2%     18      5      3   47.6  West door; 360 Flip 162 (x1), Air 65 (x1), Hardflip 81 (x1)
one quarter, tricks                     705     7%     1%     10     13      2    7.5  Pit One; 360 71 (x4), Air 65 (x3), Heelflip 44 (x2)
mash                                    656     6%     1%     72      5      0    3.9  Crest; Double 360 Flip 165 (x4), Double Kickflip 21 (x5), Hardflip Heelflip 52 (x1)
flips                                   649     6%     1%     48      2      1   14.7  Head of the steps; 50-50 149 (x1), Inward Heelflip 489 (x85), Ollie 12 (x1)
flatland                                579     6%     1%      6      4      2   18.7  Turbine hall; 360 Flip 126 (x2), Kickflip 78 (x1), Manual 136 (x17)
one edge, short                         544     5%     1%     10      3      1   22.0  The Weighbridge; 50-50 217 (x6), Crooked Grind 51 (x1), Inward Heelflip 230 (x1)
mash slowly                             541     5%     1%     72      4      0    5.8  Foot of the haul road; 180 Double Heelflip 168 (x2), Double Kickflip 21 (x11), Flip 83 (x7)
horn                                    536     5%     1%     15      2      1   13.0  Walk Ledge North; 180 60 (x1), Crooked Grind 476 (x1)
pump                                    448     4%     1%     81      3      2    6.0  Basin South-west Corner; Air 64 (x1), Air Transfer 300 (x1), Ollie 84 (x58)
mash with LOCK held                     429     4%     1%     72      3      5   25.4  Crest; 50-50 174 (x2), Nollie 65 (x4), Nose Manual 4 (x1)
flip and revert                         371     4%     1%      6      6      0   10.5  Head of the steps; 360 Flip 27 (x7), Heelflip 94 (x7), Kickflip 130 (x7)
slappies                                367     4%     1%      2      2      1   19.5  Transformer Pads; 50-50 284 (x1), Ollie 83 (x1)
bad landings                            357     3%     1%      6      5      0    9.1  Basin rim; 360 Flip 54 (x4), Hardflip 23 (x3), Heelflip 81 (x4)
spins                                   347     3%     1%      6      3      1   10.8  Basin rim; 180 142 (x16), 360 101 (x14), 50-50 101 (x1)
nollies                                 346     3%     1%      6      5      1   11.2  Basin rim; 360 Flip 14 (x6), 50-50 128 (x1), Heelflip 48 (x6)
all flips                               328     3%     1%      6      5      0   14.3  Head of the steps; 360 Flip 27 (x9), Heelflip 78 (x9), Kickflip 130 (x10)
long manual                             327     3%     1%      6      2      1   12.6  Basin rim; 50-50 101 (x1), Manual 218 (x13), Ollie 10 (x1)
idle                                    325     3%     1%     18      1      1   41.3  Head of the fish ladder; 50-50 325 (x2)
one pad, manuals                        318     3%     1%      8      3      1   14.2  Planter Two; 50-50 216 (x3), Manual 11 (x5), Nose Manual 26 (x7)
switch flips                            305     3%     1%      6      5      0   14.2  West door; 180 80 (x11), 360 Flip 32 (x11), Heelflip 94 (x10)
mash turns and grabs                    301     3%     1%     72      4      0    1.2  Control balcony; 180 24 (x6), 360 Indy Nosegrab Indy 218 (x1), Indy 27 (x29)
LOCK held                               231     2%     0%     18      2      1   25.5  Control balcony; Air 44 (x1), Manual 186 (x3)
nose manuals                            143     1%     0%      6      2      1    7.4  Levee path; Manual 77 (x22), Nose Manual 66 (x25)
one bank                                130     1%     0%      8      1      1   14.4  Spillway Chute; Kickflip 130 (x1)
manuals                                 126     1%     0%      6      1      1    7.4  Levee path; Manual 126 (x47)
one quarter, airs                        90     1%     0%     10      2      3   16.8  Gauge Pool; Air 72 (x5), Ollie 18 (x1)
ollies                                   76     1%     0%      6      1      0   10.6  Turbine hall; Ollie 100 (x67)
reverts                                   0     0%     0%      6      0      0   18.1  Head of the steps; 
slides                                    0     0%     0%      6      0      0   35.7  Headworks; 
stand                                     0     0%     0%     18      0      0    0.0  Head of the steps; 

what would stop them:
  tiny grinds: the multiplier should ask for a grind of some length (or a trick worth something) on each obstacle
  within 12 m: obstacles that have been ridden wear in later lines too, until something new is ridden
  one obstacle, everything: the same obstacle again should wear to nothing whatever is done on it
```

## Outs

```
OFF THE MAP, UNDER WATER  in the skating of C and D (moves that were tried and taken back too): 4 times at 2 places; the hands of one each are in outs.json
  hangs there     3 times at [-36.99, 3.39, -13.2]  v [0.0, -1.87, 0.0]  AIR, 49.4 s into mash with LOCK held|9|0
  under water     1 times at [40.68, -3.6, 39.27]  v [0.0, 0.0, 0.0]  RIDE, 3.1 s into mash turns and grabs|17|0
```
