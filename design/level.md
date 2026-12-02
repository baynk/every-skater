# Level design: Morrow Weir Light & Water

As built: level n14.1 (26 November 2026). Where the first plan and the level differ in kind, `tools/level/README.md` says why; numbers of a build
are in `rounds/01/n14/final_n14_1/`. Names are the names in the game; a name in **bold** is an obstacle with a number of its own (`tools/level/ids.json`;
a number never changes).

## What it was before skaters

A municipal hydro-electric station built 1926-34 for the invented river town of Morrow Weir, shut
since the 1970s. Water came in at the top (forebay), through two riveted penstock pipes into the
turbine hall, dropped through the turbines in round pits, left through draft arches under the
terrace into the tailrace channel and the river. Flood water went over the spillway beside it.
Fish went up a stepped ladder on the other side. Later a brown steel railway viaduct on white
concrete plinths was carried over the tailrace. It is autumn, about an hour before sunset, dry.
Skaters follow the water: everything runs downhill from the forebay to the tailrace, and there
are ways back up at either end and in the middle.

Materials, wear and light come from `refs/01..08.jpg` (look at all of them): red-brown brick
paving and undulating brick banks with granite nosings (01, 02, 07), rusticated granite arches and
dark red infill (01), white chipped plinths and brown painted steel with downpipes (01, 02, 07),
smooth grey polished concrete transitions with dark worn lines and coping (04), dark steel stair
nosings and long shadows (05), pipe handrails (01, 06, 07), pale concrete garden steps (06),
granite planters full of leaves (07), smooth slabs and a board-marked soffit, mosaic block (08).
No graffiti fonts, no neon, no logos, no real names or brands.

What was added for n14 was something before skaters too: the boat slip of the weed boat, the forebay's overflow sill and its trough, the guide
kerb of the trash-rake trolley and the back wall of the lean-to its racks hung on, the stoplog sill at the head of the spillway, the base of the
head screens, the barrow ramps of the pool's cleaners.

## Axes and units

Metres. Plan: x = east, y = north, z = up (Blender). Godot = (x, z, -y).
Sun comes from the south-west: azimuth 232 degrees (direction TO the sun), elevation 23.
Heights: plaza, forebay rim, crest, top of the haul road 5.0; levee path 3.2; forecourt, hall, terrace, walk 2.6; basin floor 2.4; channel,
lane, Outfall 0.4; undercroft -0.6; river -2.2.

## What the skater can do (build for it; `game/src/sim/skater_sim.gd` has the last word)

Cruise 6.0 m/s, hard push 7.4, downhill and pumping to 10-12, cap 14. Rolling costs 0.10 (smooth) to 0.26 m/s2 (brick), grinding 0.45 on steel
and 0.85 on granite. A pop from the flat: 0.41 m (tap, 0.45 s) to 0.88 m (POP held 0.30 s, 0.61 s); the body leaves with 0.71-0.80 of what the
height asks for and falls at 9.81, the legs bring the board up under it (`jump_of`, `jump_down`). Off a ramp that gives 2.2 m/s upwards or more,
all of it is the ramp's. How far a whole pop goes:

| down by | in the air | at 6.0 m/s | at 7.0 m/s | at 7.4 m/s |
| --- | --- | --- | --- | --- |
| 0 m | 0.61 s | 3.6 m | 4.3 m | 4.5 m |
| 0.8 m (a flight of the fish steps) | 0.81 s | 4.9 m | 5.7 m | 6.0 m |
| 1.2 m (one of the eights) | 0.88 s | 5.3 m | 6.2 m | 6.5 m |
| 2.2 m (terrace or forecourt to channel) | 1.04 s | 6.2 m | 7.3 m | 7.7 m |
| 2.6 m (plaza to basin) | 1.09 s | 6.6 m | 7.7 m | 8.1 m |

A pop pressed after the edge is only what is left of it. Ledges 0.36-0.55 m high are comfortable, 0.75 is the most. A kerb of 5-19 cm is hopped
only with POP held (slower than 2.5 m/s without). Climbing height h needs v > sqrt(2*9.81*h): 2.2 m needs 6.6 m/s, 2.6 m 7.1.
Pushing works on slopes up to 15 degrees. Into the ground at more than 11.5 m/s is a fall (a 6.7 m drop to flat).
Obstacles that follow one another should be 8-14 m apart (1.2-2 s). Give every ledge and rail at least 6 m of
clear run-up and 5 m of clear run-out in both directions wherever possible. Aim assist leans a
jump up to 0.5 m sideways onto an edge. Transitions: radius 1.6-3.4 m. Use at least 40 segments
per 90 degrees in collision so wheels do not feel facets; meet flat tangentially.
A named gap is cleared by at least 0.4 m with a well-timed whole pop at the speed a skater has there, and can be missed with a tap.

## The places

Fourteen areas (their ids in brackets) with 182 numbered obstacles. What is written after "For:" is what the place has to give a player.

1. **Headworks plaza** x -36..10, y 22..50, z 5.0 (id `plaza`; the first start stands here). Red brick paving, granite kerbs.
   *For: the first ten seconds. Straight on and holding forward there is a manual pad, a rim and a storey's drop; one step left or right of that line
   a ledge, a wall to ride or a kerb of sixteen metres.*
   On the line from the start at (-34, 37), west to east: **Planter One** (y 33.8..36.2, 0.45, granite); **Rack Wall** (x -28.6..-21.2, face y 39.9, 2.7 m
   high, to ride) and before it **Rake Kerb** (x -24.6..-15.95, y 38.2..38.7, 0.42, steel angle, ramps at both ends); **The Weighbridge** (x -15.6..-8.4,
   y 33.4..37.4, 0.18, ramps at both ends); **Guide Wall** (from (-8, 38.35) to the stairs' wall at (9, 37.75), 0.42, steel on both edges, runs on into
   Basin Hubba South: one grind of 22 m, down into the basin); **Planter Two** (x -2.5..3.5, y 32.8..34.8, 0.50).
   North: **The Wave**, an undulating brick bank x -32..-4, y 46.2..50, crest 0.9-1.9 m, with the **Gatehouse Wall**'s chipped plinth over it (to ride) and
   the gatehouse on its arcade behind (10 m); **Gauge Rail** (x -25.1..-16.9, y 43.5, round, 0.36); **Valve Cap**, a brick pyramid 5.6 m square, 0.75 high;
   **Gauge Pool** (centre (3, 44), kerb 0.36, 0.35 deep inside) between **Pool Ramp West** (18 degrees) and **East** (12.7).
   South: **West Bench** and **East Bench** (0.42), **West** and **East Tree Planter** (0.45), **Corner Parapet** (0.45).
2. **Double set** x -36..-4, y 11.2..24 (`doubleset`). **Upper Eight** and **Lower Eight** (0.15 by 0.34), 9 m wide, with 8 m of landing between (z 3.8);
   **Upper** and **Lower Handrail** (x -19), **West** and **East Hubba** (31 m of edge each, over both flights), **West** and **East Brick Bank** (28 degrees,
   half a metre of apron, 2.5 m of radius at the foot). *For: the way down to the forecourt in two jumps or one long hubba; the banks are the main way up.*
3. **Forecourt** x -37..-4, y -8..11.2, z 2.6, smooth slabs (`forecourt`). **The Mosaic** (3.2 by 3.2, 0.5), **Transformer Pads** (telescoped, 0.28/0.45/0.60),
   **Bus Rail** (x -30.6, 0.4), **Retaining Bank** (x -36..-33.9, 45 degrees, 1.6 m), **Gable Quarter** (1.8 m, against the hall), **Wing Wall** (runs down into
   the channel), **Pallets**. *For: flat ground with a choice, between stairs, hall, channel and fish ladder. Its south edge is a drop of 2.2 m
   ("Off the Forecourt") or two brick banks.*
4. **Forebay basin** x 10..40, y 29..51, drained: rim 5.0, floor 2.4 (`basin`). *For: speed. A storey down The Slip (9.5 m/s at its foot), across, and
   1.4 s of air out of the sill on the other side without a button.*
   West: **The Slip** (rim x 7.6, foot x 15.84, 25 degrees, y 32.5..37.5; granite), **Basin Stairs** (seventeen) between **Basin Hubba South** and **North**
   (both end in a nose on the floor). North: **Basin North-west Corner**, **Basin Shoulder**, **Basin Hip**, **Basin North Wall**, **Basin North-east Corner**
   (quarter 2.6 m, 84 degrees, steel coping). East: **Basin East Wall**, 1.8 m, and behind its lip the **Overflow Sill** (a trough of 1.2 m and a ramp of 12
   degrees up to the deck, round both corners). South: **Basin South-east Corner**, **East Mouth**, **Intake Nose**, **West Mouth**, **Basin South-west Corner**.
   In the middle **Gate Pier**, a boat-shaped island 1.7 m high with a skirt round it. **Timber Stack** on the north deck.
5. **Penstocks** (`penstocks`): two riveted pipes of 1.5 m radius at x 17 and x 29, y 20..27, from the basin into the hall (**West**, **East Penstock**); their
   backs are roll-overs in the deck above (**West**, **East Pipe Back**, 0.65), and the walls over their mouths ledges with a drop of 2.6 m behind (**West**,
   **East Headwall**). *For: a room one rolls into by accident and out of into another.*
6. **Turbine hall** x -4..44, y -4..20, floor 2.6, eaves 13, ridge 17.3 (`hall`). *For: the indoors; two bowls, marble, a balcony; low sun in shafts.*
   **The Headrace** (24 degrees, from the west pipe down into Pit One), **Pit One** (centre (17, 9), radius 4.8, 1.55 deep) with **Pit One Spout** (38 degrees,
   throws towards the middle portal; the Spout Gap wants 1.2 m of floor beyond its rim), **Pit Two** (centre (29, 9), 2.2 deep, open to the **Draft Trench** and through it to the undercroft;
   **Draft Trench West** and **East**), **Number Three** (round plinth, (23, 2.6), radius 2.2, 0.48), **Marble One** and **Two** (0.42), **Crane Rail** (flat bar,
   x 18.5..26, y -1.5, 0.32), **Bus Gallery** (0.70, banks at both ends), **Control Balcony** (z 5.0, x -3.4..4, y 12..19.4) with **Balcony Sixteen**, **Balcony
   Handrail**, **Balcony Hubba**, **Balcony Wall Hubba** and the **Roll-in** (50 degrees); **Generator Plinth**, **Crates**. Doors: west gable (y -1.2..4.8), east
   gable the same, three portals south (x 5, 17, 29). Four walls to ride.
7. **Terrace and undercroft** (`terrace`). Terrace x -8..47, y -10..-4, z 2.6; at its east end the walk x 44..47 goes north along the hall and, by **Walk Ramp**
   (10 degrees, y 7..22), up to the basin's rim. South edge: **Terrace Ledge One** to **Four** (0.45) between **West**, **Middle** and **East Draft Bank** (30 degrees, 6 m
   wide, each between two hubbas that run down into the channel). **Walk Ledge South** and **Walk Ledge North** (steel, 43 m, falling 2.4 m).
   **East Wing Wall**. *For: the middle of the map, six metres wide: drops of 2.2 m into the channel all along it, and three easy ways down.*
   Undercroft x -7.5..43.5, y -9.5..-0.5, z -0.6, under the terrace: board-marked soffit, square columns, arches to the channel (**Undercroft Dip One** to
   **Four**, **Arch Bank West**, **Middle**, **East**), **Undercroft Bank West** and **East**, **The Turnaround**, **Undercroft Ledge West** and **East**, **Stoplog Slab West**
   and **East**, **Stoplogs**; by the **Undercroft Passage** to the lane. *For: the surprise behind Pit Two; low, dark, loud.*
8. **Tailrace channel** x -51.5..60, y -28..-10, z 0.4 (`channel`, `elbow`). *For: the long straight: 110 m of smooth floor with things in it, banks on both sides.*
   **Viaduct Pier One** to **Four** (x -25, -1, 23, 47 at y -20.5: plinth 3 by 3, 1.5 m, skirt all round), **The Weir** (x 11, 0.45, with a notch in the south),
   **Baffle 1** to **6** (x 32.8..37.7, 0.5), **Pipe Bridge** (x -14, y -26.2..-16.8, round, 0.45). West end: **The Elbow** (quarter 2.2 m, 90 degrees round, then
   **Forecourt Bank West** and **East**, 30 degrees) with the **Elbow Deck** on its top.
9. **Outfall and levee** (`outfall`): **Outfall North Wall**, **Outfall Hip**, **Outfall East Wall**, **Outfall Corner**, **Outfall South Wall** (2.8 m, radius 2.7) turn into
   **Levee Bank One** to **Five** (34 degrees, up to the levee path z 3.2) with two hips, **East** and **West Drain** (48 degrees); **Landing Stage** (a quarter of 1.3 m with
   a deck) in the west. **River Parapet 1** to **6** (0.5 high, 104 m long) along the river; **Gauge House** pad. *For: the bowl at the end of every way down, and
   77 m of bank to go back along.*
10. **Spillway** x 47..60, y -6..52 (`spillway`). *For: the fastest line: 4.6 m down, a kicker at the foot.* Crest at z 5.0 (y 47..52) with the **Sluice Gates**
   behind it (20 m of wall to ride) and **Hoist Plinth**; **Crest Sill** (y 43.2: a drop on to the chute, 1.8 m rolled, 3.2 m with a pop); **Spillway Chute** (18
   degrees); **Training Wall** (from the crest down the chute: 31 m in one piece) and **Lane Ledge**; **Flip Bucket** (lip 1.5 m, 30 degrees, steel lip), a gap (5 m from
   lip to landing, its floor level with the lane), **Flip Landing** (26 degrees) and **Landing Ledge**. West of it the lane passes by, and **The Fan** (a round brick bank) leads up to the walk.
11. **Haul road** x 61..67, y -9..46.4, 8.5 percent (`haulroad`). **Haul Kerb** (48 m), **Haul Parapet Middle** and **Bottom**, **Landing Parapet** (0.5, west side) with
   **Upper Haul Gap** (y 41.6..43.2) and **Lower Haul Gap** (13..17) between them, **Road Barriers** at the foot. *For: the way back up in the east, and drops on to the spillway
   through the gaps on the way down.*
12. **Fish ladder** x -51.5..-36, y -20.8..50 (`fishladder`). **Fish Steps One** to **Six** (flights of 0.8-0.7 m with landings of 7 m), **Eel Rail** (51 m, kinked, x -39.5),
   eight pools between **Pool Wall West** and **East** with the **Fish Pool Weirs** across (notches at alternating ends: one rolls out of every pool downstream), the towpath
   (8.7 percent) with **Towpath Kerb** (54 m), **Counting House**, **Screens Quarter** (1.5 m, turns round whoever comes west over the plaza: 0.9 m of air),
   **Plaza Parapet** (0.5, with the plaza's opening y 33.5..47), **Retaining Wall Ledge**. *For: the second long way down, in steps or on a rail; the towpath is the way up in the west.*
13. **Boundaries** (`bounds`): buildings, retaining walls at least 3.5 m high, iron railings with ivy backed by stone, the river (falling in is a fall), a steep
   wooded slope behind a stone wall. No invisible walls anywhere.

Things that stand about (`tools/level/zones/props.py`: 16, some of several pieces; pallets, drums, pipes, barriers, crates, a van, a hut) are solid as boxes; four of them
have edges to grind (Pallets, Timber Stack, Road Barriers, Stoplogs).

## Where one starts

Eighteen starts. Doing nothing or only pushing, nobody bumps into anything in 3 s or falls in 6, and the first thing comes within 5 s (`smoke.gd`, "Spawns" and
"Starts lead somewhere"). What each one meets: `rounds/01/n14/tour_n14_2.md`.

## Lines it must support (`game/level/lines.gd`; 78, skated by `smoke.gd`)

- Without a button from the first start: Weighbridge, The Slip (6 s), air out of the sill (10 s), back, Screens Quarter (24 s), the sill again (37 s): a loop of 27 s.
- Headworks: Planter One, Weighbridge, Planter Two, into the basin; Rack Wall on to Rake Kerb; Guide Wall and down the stairs' wall; over the Valve Cap and over the pool.
- Water: basin, penstock, Pit One, portal, over the terrace, draft bank, channel. Under: basin, east penstock, Pit Two, Draft Trench, undercroft, arch, channel.
- Double set: rail or hubba, landing, second set, Mosaic, forecourt bank, channel.
- Hall: west door, Marble One, Number Three, Marble Two, east door, The Fan. Roll-in, portal. Bus Gallery. Pit to pit.
- Spillway: crest (sill or roll), chute, Flip Bucket, landing, Outfall, west along the channel; Training Wall; the lane; Lane Ledge.
- Channel: baffle, weir, pier skirts, Elbow, forecourt.
- Eel: plaza west, Eel Rail, fish steps, channel. The steps. The pools.
- Walk Ledge North from the crest: 41 m, 7 s. River Parapet. Haul Kerb and Towpath Kerb down. From parapet to parapet on the haul road.
- Ways back up: haul road, towpath, the two brick banks at the double set, Elbow, draft banks, Slip (rolled), Fan and Walk Ramp, passage and arches out of the undercroft.

## Named gaps (33 places, 25 names; `meta.json`, flown and paid by `gaps.gd`)

Stairs: Upper Eight, Lower Eight, Fish Steps One to Six, Basin Seventeen, Balcony Sixteen. Drops: Off the Slip, Balcony Drop, Headwall Drop (2), Parapet Drop, Off the
Forecourt, Elbow to the Steps, Off the Terrace (4), Haul Road Drop (2), Off the Sill. Over something: Over the Pool, Flip Gap, Spout Gap, Over the Weir (both ways).
Transfers: Basin Hip (both ways), Outfall Hip (both ways). How one gets to each: `rounds/01/n14/tour_n14_2.md`; the words the game has for it: `game/src/game/atlas.gd`.

## Files

- `tools/level/` Python: `kit.py` (pieces), `zones/*.py` (one file per zone), `places.py` (starts, areas, gaps, title cameras), `build.py` (run inside
  Blender headless), `check.py` (validation), `plan.py` (top-down picture), `tests/` (what every piece must be). `tools/level/README.md` has the conventions, the formats and the limits.
- Output in `game/level/`: `vis/*.glb` (visual meshes by zone and chunk, named material slots, UV0 in metres,
  UV1 reserved for lightmap), `col.bin` + `col.json` (collision triangles by surface), `edges.json`,
  `meta.json` (spawns, zones, spots/groups with display names, gaps, water planes, sun, things that stand about).
- Surfaces: smooth concrete asphalt brick granite tile wood steel gravel grass leaves rough.
- `edges.json`: list of {pts:[[x,y,z] in Godot space], kind: ledge|rail|coping|kerb, surf, out:[x,y,z]
  (horizontal unit vector pointing away from the solid; [0,0,0] for free rails), up:[x,y,z], width, closed,
  group: int, name}.
- Every visible hard thing within 4 m of rideable ground has collision that matches it within 2 cm, every triangle of it is wound one way, and
  every convex edge a board could sit on is in `edges.json`.
