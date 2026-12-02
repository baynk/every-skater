# Level tools

Everything in `game/level/` except the `.gd` and `.tscn` files is written by `build.py`. Change the Python, build
again; never edit the output.

## Build and check

Run from the repository root. Up to `walls.gd` the chain takes six to eight minutes (four of them `check.py`), the rest another ten.

```
blender -b --factory-startup -P tools/level/tests/run.py          # tests of the pieces (80)
blender -b --factory-startup -P tools/level/build.py              # writes game/level and work/level/build.npz (10-25 s)
godot --headless --path game --import                             # the engine draws what it imported, not the .glb files
godot --headless --path game -s res://level/test_level.gd         # what the game loads
blender -b --factory-startup -P tools/level/check.py              # geometry; report in work/level/check.txt and .json
godot --headless --path game -s res://level/smoke.gd              # skates every named line; work/level/smoke.txt and .json
godot --headless --path game -s res://level/smoke.gd -- --roam=120    # and two minutes of random skating from every start
godot --headless --path game -s res://level/ends.gd               # grinds every edge to its end, both ways, at three speeds (--speeds=4,5,6)
godot --headless --path game -s res://level/walls.gd              # wallrides at every metre of every wall meant for it
godot --headless --path game -s res://level/getout.gd             # no place is a trap: pushes off from every square metre (5-15 minutes; after check.py)
godot --headless --path game -s res://level/gaps.gd               # flies every named gap and asks the real score what it was worth (3-8 minutes)
.venv/bin/python tools/level/plan.py                              # work/level/plan.png and plan_under.png (--level DIR --out DIR)
.venv/bin/python tools/level/plan.py --shots                      # work/level/pics/*.png and contact sheets, from inside the engine
```

`check.py`: 1 edges lie on collision and picture, 2 2.4 m of air over them, 3 ground everywhere, 4 cracks and steps, 5 facets, 6 picture against collision,
6b picture on picture, 6c nothing seen from behind, 6d no holes to look through, 6e no way out of the world, 7 reachable both ways, 7b pinches, 7c every bit of ground in a named area, 7d water, 7e no slope without a name, 8 run-outs, 9 ends
of edges, 10 the list of edges. `test_level.gd`: what is loaded hangs together (edges, groups, gaps, water, starts, spots), and it is wound one way
(corners counter-clockwise seen from outside; the simulation relies on it). `smoke.gd` also looks at what doing nothing or pushing does at every start
("Spawns"), whether every start leads somewhere ("Starts lead somewhere"), rolls out of every fish pool in all directions ("Fish pools") and down the Haul
Road at every block's end and from one parapet's grind into the next ("Haul road ends").

Parts: `build.py -- --zones plaza,hall`, `check.py -- --only edges,smooth`, `smoke.gd -- --only=Water,Hall --trace`,
`plan.py --shots hall_race,fan`, `ends.gd -- --only=Haul --trace`. Keep an old result by redirecting it to a new log; the reports themselves
are rewritten. `check.py -- --level DIR --work DIR` and `build.py -- --out DIR --work DIR` work beside the real ones, and `smoke.gd`, `ends.gd`, `walls.gd`,
`gaps.gd`, `getout.gd` (with `--floor=DIR/floor.json`) and `test_level.gd` take `--level=DIR` as well (`Level.dir`). `build.py` writes `ids.json` only when it
builds the real one: a new obstacle that is built beside it gets its number by hand.

`.venv/bin/python tools/level/compare.py OLD_DIR game/level` lists what changed in edges and obstacles between two exports. An obstacle keeps its
number as long as it keeps its zone and name (`ids.json`, written by the build; numbers are never given twice). Edge ids are only positions in the list.

`game/level/level_view.tscn` shows the level on its own (plain colours per material, a sun and a sky):
`godot --path game res://level/level_view.tscn --resolution 1600x900 -- --shots=ABS.json --out=ABS_DIR [--figures] [--edges] [--collision]`.

## Files

| file | what |
| --- | --- |
| `layout.py` | heights and lines that more than one zone uses; start here when moving things |
| `geo.py` | plan paths, profiles (quarter, bank, ramp, apron), blending of profiles, triangulation |
| `kit.py` | the pieces; every piece makes its picture and its collision at once |
| `scenery.py` | trees, lamps, roofs |
| `trunk.py`, `trunk.json` | the part of the drawn tree that can be met, cut out of the art desk's model |
| `zones/*.py` | one file per zone |
| `places.py` | starts, zone areas, named gaps, rooms for the sound, title cameras |
| `edgefind.py` | finds the grind edges in the collision mesh |
| `ids.json` | the number of every obstacle there ever was |
| `export.py`, `mesh.py` | writing, welding, normals, removal of T-junctions |
| `check.py`, `plan.py`, `shots.py`, `preview.py`, `compare.py` | looking at the result |
| `tests/test_kit.py` | what every piece must be |
| `game/src/level/level.gd` | loads it all (class `Level`) |
| `game/level/lines.gd`, `smoke.gd`, `ends.gd`, `walls.gd`, `getout.gd`, `gaps.gd`, `test_level.gd` | tests in the engine |

## Conventions

- Plan space: x east, y north, z up, metres. Godot is (x, z, -y).
- A path is a list of plan points with normals `m` that point to its left; a profile is a list of (d, h): `d` metres
  towards the path's right from the lip, `h` up. `z.sweep(path, prof, lip=True)` takes the path as the LIP line with the
  deck on its left.
- `with z.spot("Name", "kind"):` everything made inside is one obstacle: one group number for its surfaces and its edges.
  `with z.named("Name"):` only a name (group 0: ground, walls, scenery). Long things are split by `parts=` into several spots.
- `z.wall(a, b, ...)`: the front is on the right of a -> b.
- Materials are the keys of `kit.MATS`: name -> (surface, colour, roughness, metallic). Collision takes its surface from it.
- UV0 is in metres (arc length on curved things), one material slot per name, smooth normals by crease angle. UV1 is free.
- Anything under 5 cm is picture only (`col=False`), except what is level with the floor.

Pieces: `sheet` (flat or sloping ground of overlapping areas with holes; the last area wins), `prism`, `box`, `ring`, `pad`, `approach` (a ramp on to one),
`planter`, `saddleback` (a wall with a pitched top: plainly not for grinding), `stairs`, `wall` (arched openings, bands, sloping top), `wall_strip`, `panel`, `sweep` (banks, quarters, bowls;
constant or changing profile, open or closed, with corners), `sweep_cap`, `zip_strip` (joins two samplings of one wall),
`loft` (pipes, waves, anything given as a grid), `lathe`, `extrude_profile` (hubbas, training walls), `extr`, `tube`, `rail`, `bar`,
`cyl`, `coping`, `coping_run`, `edge`, `curve_edge`.

Ridden curves have facets of 2.2 degrees or less (41 to the quarter circle). `geo.Blend` mixes profiles by the direction of the
surface, so a quarter pipe turns into a bank without a crease.

## What the game reads

- `col.bin`: float32 little-endian triangles (9 floats). `col.json`: `surfaces` {name: [first, count]}, `chunks`
  [{surf, group, cx, cz, start, count}] (one static body each: one surface, one obstacle, one 20 m square), `objects`
  [{name, zone, group, surf, ranges}] so that a test can name the triangle it hit.
- `edges.json`: {id, pts, kind ledge|rail|coping|kerb, surf, out, up, width, closed, group, name, zone}, and where they apply
  `outs` (curved edges: the open side at every point) and `joins` ([at the start, at the end]: [id, 0 its start | 1 its end] or
  null: the edge that carries on from here in the same direction as part of another obstacle).
- `meta.json`: `spawns`, `zones` (area, box, reverb), `volumes` (rooms), `groups` {id: {name, zone, kind}}, `spots` (one place for each
  obstacle), `gaps` [{name, from_group and/or from_box, to_group and/or to_box: either will do; group, if the gap stands for an obstacle (stairs)}],
  `water` [{name, level, area, and its box min, max}], `trees` [{pos, v, s, a}: which model stands where, how large, how turned], `sun`, `materials`, `title_cams`.
- `vis/<zone>.glb`: 20 m chunks, a material slot per name. Where a corner of one piece lies on the border of another, that border has the corner too
  (`export.seal`), in the collision as in the picture.

`Level` gives every body the metas `surf` and `group`, every edge `zone`, `outs`, `joins`, and has `spawn()`, `zone_at()`, `place_at()`,
`group_name()`, `group_kind()`, `object_at()`.

Edges: a convex edge between a top (normal z > 0.7) and something at least 20 degrees steeper, at least 9 cm above what is in front,
under 45 degrees, a metre long or more, with room for a board and for a body on it, at least 16 cm of ground behind it. Rails, copings and
round ledges are given explicitly. Edges turn corners of up to 36 degrees (the simulation lets go at 38).

Ends: beyond the end of an edge there is either 1.5 m of room straight on for board and body (`edgefind.CLEAR`, 1.9 m with the board's nose),
or the end of another edge within 6 cm and 38 degrees (the simulation goes on there), or the edge is cut back until that is so. An edge of which
less than a metre would be left is none. What crosses at least 3 cm lower than the edge does not cut it. Steps are no edges: nobody grinds a
nosing with a riser in front of the board. Where an edge had to go altogether the shape says so: saddlebacks, 45 degree sills, round weirs, a pillar.

## What was changed from design/level.md, and why

Everywhere: coordinates moved so that one thing leads into the next; the list below is what differs in kind.

- **Channel floor z 0.4, not 0** (2.2 m below the terrace, 2.8 below the levee): a hard push (7.4 m/s) climbs 2.2 m, not 2.6, so the
  banks and the Elbow are ways up and not only down. The undercroft floor is at -0.6 so that 2.4 m of air is left over its ledges;
  dips of 14 degrees lead to it (steeper cannot be pushed up).
- **Straight water line**: basin mouths, penstocks, pits, portals and draft banks share x 17 and x 29. The hall is x -4..44 for that.
- **The Headrace**: from the pipe's end the floor dips at 24 degrees into Pit One. Without it the pit's rim is a 1.55 m blind drop 6 m out of a pipe.
  Its opposite lip, **Pit One Spout**, is 38 degrees and has no coping: at 8-9 m/s it throws you 3.9 m towards the portal
  and leaves 4.9 m/s; at 44 degrees (first try) too little speed was left for the terrace.
- **Pit Two** is 2.2 m deep and opens into the **Draft Trench**, which goes under the floor into the undercroft (the turbine's draft tube).
  Its walls cannot be climbed by pushing; the trench is the way out.
- **Number Three** stands at (23, 2.6), between the two marble ledges: between the pits there are only 2.4 m.
- **Basin**: stairs of 17 (10 steps would be 26 cm high), a bank (The Slip) is the whole west side south of them; the south side has the two mouths with
  the Intake Nose between them. Pipe backs break through the deck behind as roll-overs.
- **Banks at the double set** start with half a metre of 4.5 degree apron and have 2.5 m of radius at the foot: they are the main way up.
  Landing 8 m (was 6): a person needs 1.1 s between the flights.
- **The Mosaic** lies 10 m from the foot of the stairs; nearer, whoever jumps the second flight lands too close to it.
- **The Weighbridge is 0.18 high** (was 0.22; n14: y 33.4..37.4) and has a ramp of 12 degrees at either end: it lies straight on from the first start, and nobody's wheels go up
  a kerb of 5 to 19 cm without POP held (n13; before, they did).
- **First start** at the west end of the plaza, three quarters of a metre beside Planter One: doing nothing or holding forward leads over the Weighbridge
  (after 4 to 5 s) and over the rim down The Slip. A step to the right, a tap and LOCK grinds the planter.
- **Every start leads somewhere.** Doing nothing or only pushing, nobody bumps into anything in the first 3 s or falls in the first 6 s
  (`smoke.gd`, line "Spawns"), and whoever only pushes meets the first thing within 5 s and does not fall in the first 10 ("Starts lead
  somewhere", n14.1: nine of the eighteen led along a flat floor into a wall and were moved and turned): the balcony's goes down the roll-in, out by the
  west portal and down the draft bank; the crest's over the flip bucket; the head of the steps' down both flights and the bank; the west door's and the
  turbine hall's over the rim of Pit One and from wall to wall; the terrace's down the middle draft bank, up the levee bank and back into the hall; the
  undercroft's and the levee path's to the piers and over them; the channel's, the outfall's and the towpath's up the levee bank; the haul road's over the
  Outfall Hip. A level floor takes whoever only pushes to a wall in ten seconds: where they stand now was found by 3,500 runs
  from round about (`work/n14/w/starts_sweep.gd`; `rounds/01/n14/tour/`).
- **Planter One** is a metre further south for that, **Planter Two** 3.6 m, so that the three stand staggered and each leads to the next.
- **Benches** stand north to south (their ends were 4 m from the parapet): the west one leads into The Slip.
- **Spillway**: crest level with the plaza (5.0) so that the crest bridge is level; chute 18 degrees; the flip bucket takes the east
  7.6 m, a lane passes it on the west. The gap behind it is level with the lane (was a pit at -0.4): a short jump rolls out instead
  of ending. Landing top 1.9 m like the lip: 9 m/s reaches the top, 10 the slope.
- **The Fan**: a round brick bank from the walk beside the hall down to the lane, through a gap in the walk's ledge.
- **Viaduct piers** on y -20.5 (was -19) so that there is floor to ride on both sides: 3 m to the draft banks, 4.5 m to the levee bank.
  The weir starts at y -17.2 for the same reason.
- **East Wing Wall** runs down into the channel floor with a radius, so that a grind ends rolling and not at a block in front of Pier Four.
- **Outfall** 2.8 m high, radius 2.7; it turns into the levee bank over 10 m. Two drains make hips in the bank (34 to 48 degrees).
- **Haul road** 8.5 % and **towpath** 8.7 %, both with kerbs to grind all the way down.
- **Ends of edges** (asked for by the simulation): the fish pools' cross walls are round-crested weirs and the long walls beside them go through in one
  piece; the steps have no edges, so nothing is ground across the Eel Rail at knee height; the plaza parapet stops at a pillar instead of at the
  gatehouse (n14: at y 33.5, and the way to the fish ladder's platform is open as far as the pillar); the retaining wall's top runs down at 26 degrees on to the Elbow's deck and carries on in its edge; the transformer
  pads are telescoped so that each one's side edges end in front of nothing; the terrace's corner beside the wing wall is cut off along its slope;
  the parapets end in saddlebacks 7 m before the boundary walls (river) and 2.4 m before the hall (Corner Parapet); the gatehouse's sills slope at
  45 degrees; the haul road's gaps are round kerbs that are jumped, not ground; copings stop where the wall has sunk to 36 degrees (was 45) so that a
  bowl's coping goes round as far as it can; the outfall's north lip bends away at its end; the flip bucket's steel lip goes on across the haul road's
  parapet, so a lip grind drops on to the road; the baffles stand further apart.
- **The sluice gates** are flush with their piers (1.5 cm): a wall of 20 m to ride. They stood 0.8 m back, and nobody could get on.
- **Arch Banks**: where the front of the undercroft is closed, the apron turns up into a bank that dies away towards the arch. Before, whoever stopped there
  stood at the foot of 14 degrees with a wall behind him and could not push his way out straight. The arches are as wide as the bays between the draft
  hubbas (5.2 m, were 4.6): half a metre of wall beside an arch was the same trap.
- **Headwalls** over the penstocks' mouths: their tops run down from 0.9 to 0.40 m at both sides, so that one can get on to them from the deck (the proving
  programs never did when they were 0.9 m high all along).
- **Landing Stage**: the last 15 m of the levee bank in the west, where nobody could do anything, are a quarter pipe of 1.3 m with a deck and a bank of 34
  degrees behind it. It grows out of the bank.
- **Small pads** where nothing came after something else: Gauge House (after the river parapet), Hoist Plinth (at the top of the haul road), Stoplog Slab
  West and East (in the undercroft, the east one in front of the trench's mouth). 16 to 18 cm, to be popped on to; those that lie on a way are rolled on to by
  ramps: Hoist Plinth from the road's side, Stoplog Slab East at both ends (it stands 0.8 m further north than before, so that its ramps end before the line of
  the undercroft's start).
- **The Draft Trench opens out** towards the undercroft (foot radius 2.4 to 0.15 m over 4.4 m). Its curve met the wall there at a right angle, and the skater
  could stick in the corner.
- **Fish pools**: their cross walls are benched upstream (18 degrees, 0.28 m high, a metre of radius at the foot) and lowered to the floor's level at
  alternating ends. One rolls out of every pool downstream without a jump, from anywhere (`smoke.gd`, "Fish pools": 168 of 168 ways, 83 before).
- **Haul road**: the upper gap reaches from y 41.6 to the crest's sill (n14: 43.2); above that there is only a pitched pier. The piece of parapet there was 2 m long. Every end that faces
  up the road is a ramp of 24 degrees (n13): whoever came off one parapet's grind rolled 1.5 m further into the end wall of the next. The lower one begins in
  the gap (2.9 m from edge to edge since n14, 3.2 before, 5 at first), so that an ollie from 5 m/s on leads from one grind into the next. On the side of the
  spillway these ramps draw in by 16 cm towards their foot (n14): twelve grinds up that edge came down crooked on the round edge of the gap's kerb, now none does.
- **Dips, passage, trench and weirs have names** (n13): 191 m2 of slopes belonged to no obstacle. Only pitched caps, which nobody rides, have none.
- **Pads bound in steel** are drawn as concrete with an angle let into the edge (n13): their sides were steel all the way down and black in the shade.
- **Trees** (n13) are solid where they are drawn, trunk and great boughs to 4 m; the plaza's six stand in `meta.json` (`trees`), the art desk sets its models
  there. The three in planters are turned so that no bough hangs over a planter's edge.
- **Gaps** are those a skater lands at the speed he has there (`gaps.gd` flies each one some hundred times and lets the real score decide). Dropped, because they
  want more speed than there is, or leave from a lip that brings him back down its own face: The Full Double, Pit to Pit, Pier to Pier, Mouth to Mouth, Bank to
  Hubba, Shoulder Transfer. Stairs have a gap each, with `group`: the obstacle the jump stands for.
- **The Weir** stops 2.7 m before the levee bank (that is the notch of the design). It ran into the bank, and grinds off its end were stopped dead there.
- **Groups**: long things are several spots (the basin's wall is twelve, the levee bank seven with its drains, the river parapet six).
- Banks and kickers meet the floor with 0.8-2.5 m radius (the Flip Bucket 6 m). There is no concave crease over 5 degrees
  between ridden surfaces but for 2.7 m where the Landing Stage's deck fades out (below).

## n14: size and length (26 November 2026)

A blind judge of round 1 preferred other games because our airs, drops, gaps and grinds were small and short. `work/design14/SPEC.md` is the specification;
here is what stands. Flown with the jump's new law (a pop from the flat takes 0.71-0.80 of the time it took; `SkaterSim.jump_of` and what is round it) by the
programs above; reports: `rounds/01/n14/final_n14_1/` (n14.1) and `final/` (n14). Plan metres, heights from the ground there.

| piece | where | flown |
| --- | --- | --- |
| The Slip (was Basin Brick Bank; number kept) | rim x 7.6, foot x 15.84, 2.6 m down at 25 degrees, crest 7 m and foot 5 m round; full width y 36.4..37.5, out of the corner's quarter from y 32.5 | rolled in at 6.7 m/s: 9.5 at the foot; full pop at the rim 1.07 s, 7.6 m, 2.5 m down |
| Overflow Sill, and Basin East Wall 0.8 m lower in front of it | x 40, y 35.5..44.5; behind it a trough of 1.2 m and a ramp of 12 degrees, round the corners as well | no button, from the slip: 1.43 s, 1.3 m over the lip, impact 4.8 |
| Guide Wall | (-8.0, 38.35) to the stairs' wall (9.0, 37.75), 0.42 high, 0.5 wide, steel on both edges | 22.1 m in one grind with the Basin Hubba South |
| Rack Wall, Rake Kerb | x -28.6..-21.2, y 39.9, 2.7 high; x -24.6..-15.95, y 38.2..38.7, 0.42 high, ramps at both ends | 30 of 30 places ridden, 0.58 s; from the wall on to the kerb 5.6 m |
| Crest Sill | y 43.2, x 54.4..59.3, over the chute | rolled 0.55 s, 3.7 m, 1.8 m down; full pop 1.13 s, 8.4 m, 3.2 m down, impact 5.9 |
| Training Wall, Lane Ledge (numbers kept) | from the crest (y 46.7) down the chute, bent off the lane at y 26; the ledge's nose | 22.8 m of 30.8 in one grind |
| Haul gaps and noses | upper gap y 41.6..43.2, lower 13..17 (2.9 m from edge to edge); up-road ends drawn in by 16 cm on the drop's side | from parapet to parapet at 5.0-7.5 m/s; no grind up them comes down crooked (264 of 264 at 22 speeds) |
| Screens Quarter, opening in the Plaza Parapet | x -43.4, y 35.6..40, 1.5 m, 84 degrees; parapet open y 33.5..47 | turned round by it with no button: 1.02-1.07 s |
| Pool Ramp West and East | against the gauge pool's kerb, 18 and 12.7 degrees | over the pool (4.7 m kerb to kerb at y 45.4) 1.07 s, 5.9-7.0 m, impact 4; needs 7 m/s |
| Walk Ledge North | steel all the way | 41.0 m, 7 s |
| things that stand about (`zones/props.py`) | 16 things of 23 pieces, listed in `meta.json` under `props`; the art leaves out the faces in the slot `prop` and puts models there | Pallets, Timber Stack, Road Barriers, Stoplogs, Crates have numbers (193-197) |
| gaps | Off the Slip, Over the Pool, Off the Sill, Off the Forecourt | 33 of 33 pass |

Forward only from the first start: the slip at 6 s, an air of 1.43 s out of the sill at 10.0 s, the screens' air of 1.07 s at 24.5 s, the sill again at 36.7 s: a
loop of 27 s without a button (`smoke.gd`, "Water: the first minute").

- **Walls whose foot or height changes on the way** are mixed by width, not by weight (`geo.Blend.at_width`): by weight the width runs away where the angles get
  small, and the slip's contours bent with a radius of 0.3 m in the last tenth. Now 1.1 m and more; a kit test holds it there. Mixed over y 32.5..36.4.
- **The crest of the slip** is deck (no number) as long as it is flatter than 5.9 degrees (`basin.rim_of_slip`): a jump from an obstacle on to the same obstacle
  is no gap, and the best jumps down the slip leave from there.
- **Wallride walls have no coping that stands out** (`work/n14/w/overhang.gd` looks for what does, from every square metre of floor).
- **Drums that touch** are drawn one by one and are solid as if a band went round them all: no wheel gets between two.
- **What stands in the ground** (lamp feet, trees) has no faces wholly under the floor (`scenery.unburied`).
- **Left out**: the Winch Kerb of the specification (3.2 m of run-out behind it; 5 are asked). That the Guide Wall wants POP and LOCK is said by the coach
  (`game/src/ui/coach.gd`, `PLACES`: it goes by the obstacle's name).

## Set 16: nobody falls out of the world (29 November 2026)

The prover's program A, put on places nobody has the height for, fell out of the world behind the walls (11 runs), lay in the Gatehouse's open shell (4), and one run and one fall found a hole
in something. What is ridden stays (`same.py OLD NEW`: every old triangle is there, `edges.json` is the same bytes); new things are solid only and are drawn by `tools/art/outside.py`.

- **Ground outside** (`outside.py`, `outside.json`): the art's land as it is drawn, out to 70 m, and the strip between it and the walls in the north. Run `outside.py` again when the land or a wall changes.
  **Boundary foot** (and blocks of 2 mm less than the wall under the side walls by the river, down under its bed: the wall's bottom lay free in the 2 cm beside the foot, s10, patch 28355): on the outer side of the walls, down into that ground (they begin 5 cm under the plaza; the land is half a metre lower). The ground ends at the walls' outer faces: under a wall lies nothing.
- **Gatehouse**: its hip roof (37 degrees) is solid, it has a back, a floor and no slit under the eaves.
  Its solid roof is only as wide as its walls (eaves' panels 15.0 to 15.478, the planes from there): the overhang had an underside that the prover's program A came down through (s10, patch 53604).
- **Boundary rails**: the side walls are 7.4 m high by the levee, their piers and coping were drawn at 9.6 from the beginning; what is between is solid to 9.6 as thick as the wall, drawn as six pipes.
- **On the walls** (s13, Nov 30; `ON_WALLS` in `zones/bounds.py`: one line a stretch, `CLOSED` says which are built). A pop on a curve and a ride on the wall are worth up to 2.9 m more than the keys' "needs", and the
  prover's searches came over two places: the west end of the Outfall (283 of 36,000, 10.32 m up; down the fish ladder at 11.8 m/s, a ride on the end wall, on to the wall's top at 9.6, off it outwards) and the
  north-west corner (342 of 14,400 on the simulation with one wall ride and one pop off a wall). **Boundary screen**: pipes and posts over the rails at both Outfall ends, 9.6 to 11.8 at the inner face, the top
  leaning back to 12.6. **Boundary coping**: the wall's own stone leans back from its inner edge, to 11.0 (0.6 m back) on the west wall and to 11.8 (1.4 m back, 57 degrees: it hangs over the outer side) in the corner.
  Steeper than 45 degrees and falling to the inside: nobody stands on it. Nothing on the basin's north wall (14,400 tries, nobody within 2.1 m of its top).
- **Upper Haul mortar**: a sliver of the gap's round edge, 0 to 5 cm wide, lay beside the ramp's side.
- **Draft trench slab**: two layers inside the slab over the trench's mouth. `SkaterSim._meet` looks down from 0.22 m over a board that met a wall, for the top of something low; inside the slab it saw the soffit from behind.
- **Crates** are 0.43 m high (were 0.90: nobody ever landed on them).
- `edges_left_out.json`: why the convex edges that `tools/prove/edges_missing.py` finds and that are in no list are none.

`game/tests/cases/t165_outside.gd` asks for all of it. 402,837 triangles of collision (394,728).
- **What is new comes after everything else** (`kit.Zone.after_all`): `col.bin` begins with the old bytes, the old bodies are the same in the same order, the new are six bodies behind them. Put in between (149 bodies,
  some old chunks with new triangles in them) 59 of 485 kept tapes made another run though no triangle they meet had moved: the engine answers a ray that meets two bodies at once by the order of its tree. Now it is 5: two meet the
  Crates, one the trench's slab, two are such ties.

## Known limits

Numbers of build n14.1 (26 November 2026; `rounds/01/n14/final_n14_1/`); in brackets n13, where they differ. A build from `work/n14.patch` on a clean copy of
the repository gives the same bytes (18 files; `sha256.txt` there). n14.1 is n14 (`final/`) with the Rake Kerb 10 cm further north, the Road Barriers and the Works
Van a metre and a half or nothing from the boundary wall, and nine starts moved.

- 394,728 (367,597) triangles of collision; about 350,000 were asked for. 22,000 are the Landing Stage, the benching of the fish pools and the flare of the
  Draft Trench at facets of less than 2.5 degrees, 42,000 the Slip and the
  Overflow Sill with their corners (n13: the brick bank and the corners 19,000). Coarser ones were tried on The Wave, the basin's
  mouths and the trench: each made creases of 2.6 to 5 degrees. Picture 439,642 (409,410). 520 parts (474), 258 edges of 2055 m (248, 1967), 182 obstacles (169).
- Banks, the Bus Gallery, the Screens Quarter and the haul road's noses end in upright side faces; walking a line exactly along them the height jumps 12-56 mm
  at 12 (8) places (`check.txt` 4b).
- Lips that fade out into flat floor have up to 11.6 degrees between facets over their last decimetres (64 edges, 7.0 m in all). The Landing Stage's deck
  fades out in the bank over 2.7 m in a hollow crease of up to 33.8 degrees, where it is less than 20 cm wide.
- 72 (61) ends of ledges have less than 7 m of run-out (list in `check.txt` 8). 36 of them are 6 m or more. New short ones: Planter One 1.8 m to the Rake Kerb's
  foot, Crest Sill 2.0 m to the Training Wall, Stoplogs 2.4 and 3.2 m to the undercroft's walls, Haul Parapet Bottom uphill 2.8 m to the Middle's end (its grind
  carries on there), Planter Two 3.0 and 3.4 m to the Guide Wall, Road Barriers 3.8 m, Haul Parapet Middle uphill 4.0 m. Old ones: going uphill on the draft hubbas
  4.6 m to the hall, Landing Ledge uphill 2.6 m (it leaves over the gap behind the bucket), East Wing Wall 4.0 m to the skirt of Pier Four (its grind rolls
  out on the floor), Control Balcony 4.2 m, Basin Hubba North uphill 4.8 m and Counting House 4.8 m, Walk Ledge North uphill 5.0 m to the sluice gates, The
  Mosaic 5.2 m (going west), West Tree Planter 5.8 m to Planter One. Terrace Ledge Four runs flush into the East Wing
  Wall. Of the small pads: Gauge House and Hoist Plinth eastwards 1.8 and 2.8 m to the boundary wall (their ways are north to south and east to west), Stoplog
  Slab East 3.4 m to the undercroft's front.
- 24 ends of edges stop 40-50 cm short of one that would carry on: where the terrace's parapet meets the draft hubbas flush (there is no edge there), the sides
  of the telescoped transformer pads, Flip Bucket to Lane Ledge, East Wing Wall to Walk Ledge South. 45 (26) ends cannot be seen (the crease goes straight on): the
  basin's mouths, the Landing Stage, the wing walls' feet, Lane Ledge, Outfall North Wall, Retaining Wall Ledge, the ramps of the Weighbridge, of the east
  stoplog slab, of the Rake Kerb and of the Hoist Plinth, the Haul Road's noses, the hubbas' noses, the ends of the Training Wall, Crest Sill and Guide Wall.
- `ends.gd` at 3.5, 6 and 9 m/s: none of 1494 grinds meets something in the end or within 1.5 m of it; at 23 speeds (3-10 m/s) none of 11,454 (14 of 10,948).
  (An edge ends where 1.9 m of room are left. With the Rake Kerb exactly 1.9 m behind Planter One the edge finder cut 10 cm off the planter's east edge, and the
  deck came down on what was left at 5.4-5.5 m/s; letting the edge go on to the corner was worse, `rounds/01/n14/edge_tie_tried/`. The kerb stands 2.0 m away now.)
- Upper Haul Road Drop: 80 of 216 flights pay (n13 under the new law 133): straight west at 6-7 m/s he meets the Training Wall as it is cut now, 7.6 m away; at
  5 m/s or south-west it is made. Parapet Drop: 8 of 166 (n13: none, under either law): only straight on at 4-6 m/s, popped 1.0-1.5 m before the wall.
- Over the Pool and Off the Forecourt want 7 m/s: at 6.5 the pool's far kerb is landed on, the forecourt's far border is not reached.
- Exactly along a seam of floor triangles (to a tenth of a millimetre) the simulation's plain rays find no ground and he is "Hung up": `sim.reset` at
  (-44, 0.4, 24) heading +x at 4.6 m/s; 0.2 mm to the side all is well. A coping's grind line lies 3 mm on the deck's side of the lip for that reason
  (`kit.COPING_IN`): on the lip itself, 7 grinds of n11's 11,270 ended "Hung up" 5 cm past the coping's end, now none.
- The slip (2.6 m) is rolled up and over at 7 m/s; slower it needs a pump. The basin's stairs can be left but not climbed when slow.
- The gauge pool (0.7 m deep) is left with an ollie, at a notch or at speed, not by pushing straight on (`getout.txt`).
- Nothing solid stands between rider and river but a parapet of half a metre: over it is a fall (meta `water`).
- Trunks and great boughs of the trees are solid as they are drawn up to 4 m over the ground (`trunk.py`); thin branches and crowns are not, nor is
  anything higher up.
- A lamp post is solid as a square foot of 34 cm, half a metre high, and drawn as a round one of 21 cm (`scenery.lamp`): up to 17 cm of solid air at its
  corners (2.7 m2 at four posts in `prove_drawn`).
- Roof edges, trusses and cornices (7 m up and more) and the viaduct's deck have no collision or not an exact one.
- Places that can be left but not got to by rolling or an ollie: window sills, wall tops, the gate pillar's, the generator's and the sluice gates' tops (they
  explain the 96.2 % of the hall, the 97.9 % of the plaza and the 98.8 % of the fish ladder: wall tops, and the roofs of hut and van); about 40 cells of the
  undercroft are the insides of columns.
