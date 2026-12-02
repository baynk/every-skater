# Characters: what is free, what looks real, what to build

Licences and links for every file are in `research/sources_characters.md`. Pictures are in `research/char_renders/`.
Every render was looked at before it was judged. Look target: `refs/05.jpg`, `refs/07.jpg`.

## Answer

No free character is good enough as it comes. Build our own people out of four honest parts:

1. **Head** from Microsoft Rocketbox (MIT): photographed faces, the most convincing free ones there are.
2. **Body** from MakeHuman/MPFB (CC0): only arms, hands and collar are ever seen; the rest is the form the clothes hang on.
3. **Clothes** sewn from drafted patterns and draped with our own cloth simulator, in several poses, so folds are where cloth
   would put them, with corrective shapes for straight and bent legs, a lap, raised and hanging arms.
4. **Hats and shoes** from real scans (CC BY), reduced and baked, makers' marks removed.

The first skater made this way is in `assets_src/characters/hero/hero.glb`. At 2 to 5 m, in Godot, in the five pictured poses (rest, standing
about, skate stance, deep crouch, arms up), he reads as a person in worn clothes, not a mannequin (`hero_godot_realtime.jpg`, `hero_poses.jpg`,
`hero_close.jpg`). Since 25 Nov his clothes move (compute shaders on the GPU), his hands and face are alive; what is still wrong is under "Not good yet".

## What was judged

Each was rendered in Cycles under an autumn sky (Poly Haven, CC0), 35 to 50 mm, close and from 4 m, standing, squatting to about
120 degrees at the knee, and with arms up.

| Candidate | Licence | Got it? | Triangles / bones / maps | Verdict |
|---|---|---|---|---|
| **Microsoft Rocketbox** | MIT | yes, 8 avatars | 6,434 to 8,774 triangles, 80 bones, 2048 colour, normal, specular (`research/rocketbox_stats.tsv`) | **faces excellent; use the heads.** Clothes are folds painted on a blocky body, fitted not baggy, hair cards stripy and shiny. Squat is acceptable, no collapse, but elbows and knees are thin. As whole people: background only |
| **MPFB 2.0.18 / MakeHuman** | output and data CC0, code GPL-3 | yes, runs headless in Blender 5.3 | our test character 43,456 triangles with clothes; about 160 bones available, 4096 skins shrink to about 300 px on a face | hands, proportions and deformation good. Face plain and smooth, clothes skin-tight with skin coming through: **mannequin; rejected as it comes.** Use the body |
| **Garment scans from Objaverse/Sketchfab** | CC BY 4.0 each | yes, 23 tried, 10 kept | 4,000 to 1.3 M triangles | beanies, shoes, caps superb. Worn garments are either tight or frozen in one pose, so no good on legs that bend. Hats and shoes only |
| Meta MHR (Momentum Human Rig) | Apache-2.0 | no | 7 detail levels, full rig | no textures, no clothes; a better MakeHuman body, worth a look for muscles later. https://github.com/facebookresearch/MHR |
| NVIDIA SOMA-X | Apache-2.0 | no | | body model only. https://huggingface.co/nvidia/SOMA-X |
| Naver Anny | code Apache-2.0, data CC0 | no | | MakeHuman shapes in PyTorch; nothing new to look at |
| CharMorph (Antonia, Reom CC BY; Vitruvian CC0; MB-Lab AGPL) | mixed | no | | same class as MakeHuman; MB-Lab base is AGPL, avoid. https://github.com/Upliner/CharMorph |
| Blender Studio Human Base Meshes 1.4.1 | CC0 | no | | fine anatomy, no rig, no skin maps. https://www.blender.org/download/demo/asset-bundles/human-base-meshes/ |
| Google Scanned Objects | CC BY 4.0 | no | | shoes are all branded |
| Head scans (Lee Perry-Smith CC BY 3.0, Tojek) | CC BY | looked | | likeness of a real, named person: avoid |

### Rocketbox avatars, one by one

Sheets: `rocketbox_male04_male16.jpg`, `rocketbox_male20_female12.jpg`, `rocketbox_male17_male18.jpg`, `rocketbox_delivery01_female08.jpg`.
All: 15 finger bones a hand, one toe bone a foot, no twist bones, 24 face bones, 176 face shapes in a second file, 2048 maps.

| Avatar | Triangles | Notes |
|---|---|---|
| Male_Adult_04 | 8,684 | strong face, good skin, curly hair cards poor. **Hero's head** (hair under a beanie) |
| Male_Adult_16 | 7,064 | the most convincing face of all. **Next playable** |
| Female_Adult_12 | 8,774 | good face; alpha fault in the fringe, piercing, logo on headphones. **Next playable**, hat or hair redone |
| Female_Adult_08 | 8,276 | good face; skull print on tee, heeled boots |
| Delivery_Male_01 | 6,800 | black beanie, beard, plaid, cuffed jeans: already looks like a skater. Bystander |
| Male_Adult_17 | 7,084 | cap, good face; a name is printed on the hoodie, repaint. Bystander |
| Male_Adult_18 | 6,434 | hood, grey sweater, no logos. Bystander |
| Male_Adult_20 | 7,120 | good hoodie. Bystander |

### MPFB packs

Ran in Blender 5.3 headless from a project-local add-on folder (`work/blender_user`). Asset packs: shirts01, pants01, shoes01, hats01,
eyebrows01, eyelashes01, skins02 and the system assets are CC0; pants02, shirts02, shirts03, shoes02, hair02, hair03, hats03 are CC BY with
the author in each file. Clothes are modelled, not draped; jeans and cargos are tight; shoes are generic. Sheet: `mpfb_male_female.jpg`.

## The hero, measured

`tools/char/tests/test_hero_glb.py` reads the file; numbers below are its output.

| | |
|---|---|
| File | `assets_src/characters/hero/hero.glb`, 24.8 MB, 40,236 triangles; installed as `game/char/hero/hero.glb` (final since 25 Nov 14:55) |
| Trousers / tee / head / arms and hands / beanie / tab / lashes / shoes | 10,240 / 8,489 / 2,907 / 10,128 / 2,600 / 224 / 448 / 5,200 |
| Textures | albedo, normal, occlusion-roughness; 2048 for trousers, tee, head and skin; 1024 for beanie, shoes and tab; lashes albedo with alpha |
| Bones | Root + 52 bones of Godot's SkeletonProfileHumanoid by name + Jaw, LeftEye, RightEye; T pose at rest; forearm twist is done in `hero.gd` |
| Rest pose against Godot's profile | all bones found, worst rest rotation error 0.0 degrees (checked inside Godot) |
| Shapes of the clothes, left and right of each | trousers Crouch, Straight (knee); tee ArmsUp, Down (arm), Bend, Lap, Hang (hip), Back (chest facing the sky) |
| Shapes of the face | 13: BlinkLeft, BlinkRight, LookUp, LookDown, Squint, Wide, BrowUp, BrowDown, JawOpen, Press, Smile, Sneer, Stretch; the lashes follow the first six |
| Hidden body | removed; skin left: face and neck, arms from inside the sleeve, a strip at collar, waist and ankle |
| Height | 1.79 m |

The shapes matter. Plain skinning is wrong by an average of 36 mm for the trousers in a deep crouch, 32 mm with straight legs,
84 mm for the tee with arms up; with the shapes 2.6, 1.7 and 2.6 mm (compose log).

Build tests, all in `tools/char/tests/`; the build stops if one of the first three fails:

- `test_hero_glb.py`: 103 checks on the file. All pass. (An open eye must show over 15 % of eyeball in the middle of the lids' opening, a shut one under 2 %:
  he shows 25 % open and 0.5 to 0.6 % shut.)
- `test_layers.py`: 48 checks of the clothes in nine still poses. All pass.
- `test_normals.py`: shading normals right in the still poses. All pass.
- `test_layers.py hero --motion`: 51 of 65 pass, 14 do not, limits not moved (see git history of this file for the list). These are the
  *targets* of the clothes; what is drawn since is the moving cloth, measured below.
- `test_cloth.py`: the simulator the garments were draped with. All pass.

## Cloth that moves

`game/src/anim/cloth_sim.gd`, `cloth_kernels.gd` (compute shaders as text), `cloth.gdshader`; data `game/char/hero/cloth.bin` made by
`tools/char/hero/cloth_data.py` from the installed file (called by `install_hero.sh`; it must be run again whenever hero.glb changes).

How: bones and shapes give each of 8,976 particles its target on the GPU. In steps of about 1/240 s (4 in a frame at 60 fps) the cloth is
carried on by its momentum, pushed by the air, drawn to its target, kept from stretching and bending (2 Jacobi passes), within its leash, off the body
(its 14 nearest points of what is under it), off the limbs' cores and under the arms. 1,076 hem points follow. Places and normals
go into two textures which the vertex shader reads by VERTEX_ID; the frame before is kept beside them, so motion vectors are true (looked at:
`cloth_motion_vectors.jpg`). Gravity is left out, because the targets are cloth at rest under gravity: in free fall the targets fall, the cloth stays behind.
The air: pressed on in front, drawn off at the sides, less behind, with travelling gusts; force by the cloth's real weight (180 g/m2), then scaled by 0.36.
The leash: 0 at collar and belt, 44 mm in the middle of the tee, 88 mm at its hem, 60 mm at the sleeve, 75 mm at the trouser hem.
A cut (the skeleton 0.6 m from where it was going, or a frame over 0.3 s) puts it back on its target. Without a rendering device (headless) or with
another GLB it is off and Hero skins as before; `tests/run_tests.gd`, 135 tests, 0 failed with this hero (headless).

Two things in the drawing, not in the physics: the tee is drawn up to 16 mm, the trousers 9 mm (over the shoes 24 mm) nearer to the camera than they are
(`lift`, `lift_low`: depth only, facing sides only, not in shadows), which hides where cloth lies a little inside what is under it; and single points out of line
are drawn back once a frame (`mend`). A finger laid flat on the tee, less than 16 mm thick, would be hidden by it.

Measured on 25 Nov with `game/tests/cloth_audit.gd` (window needed), run r6, logs `work/cloth/*_r6*`:

| Check | Limit | Result |
|---|---|---|
| 88 plays (84 scripted moves and goofy ones): not a number; past the leash | 0; 30 mm | 0; 29.0 mm (grab mute). Pass |
| 5 ragdoll falls | same | 0; 25.0 mm. Pass |
| At rest 2 s after a run, a spin, a drop: same place; motion a frame | 2 mm; 0.3 mm | 0.41, 0.57, 0.16 mm; 0.0019 mm. Pass |
| 30, 60, 120 drawn fps: mean swing of the hem | a few mm | 33.9, 34.8, 35.2 mm. Pass |
| Targets against skinning on the CPU (`test_cloth_skin.py`) | 0.1 mm | mean 0.002, most 0.077 mm. Pass |
| 4 s of pause in a push, going on | look | `work/cloth/films/pause.jpg`. Good |
| `--write-movie`, 17 s of a tape with a fall | look | `cloth_movie_jump.jpg`, `cloth_movie_fall.jpg`. Good |
| Release build (a pack of today in the app of round 00) | look | `work/cloth/films/app.jpg`. Good |
| GPU and CPU time | 0.6 and 0.2 ms | **not measured**: one-minute load 80 to 240 all day. `game/tests/cloth_cost.gd` does it. (Under load 137 the CPU part took 0.063 ms, 95 % under 0.078: no evidence) |

Mean and most distance from the target, mm: chest 5.6/54, middle 23/95, hem 34/114, sleeves 18/61, seat and thigh 4/27, knee 13/46, shin 24/79.

What is inside what (`test_cloth_motion.py`, every 24th frame of all plays, 730 frames; share of frames over the limit of the still poses,
in brackets the same with skinning only). **The still-pose limits are not met in motion**; the cloth is better than skinning alone in every row:

| | Moves | Falls (60 frames) |
|---|---|---|
| Shirt inside trousers (over 1.5 % of points) | 4.5 % (13.0) | 18.3 % (36.7) |
| Shirt inside legs (over 0.5 % of area) | 11.1 % (14.2) | 23.3 % (38.3) |
| Shirt inside skin (over 1.5 %) | 1.8 % (3.4) | 13.3 % (13.3) |
| Arm out of its sleeve (any point) | 1.8 % (6.8) | 0 % (3.3) |
| Sock out of the trouser leg (over 1.5 %) | 13.6 % (34.9) | 1.7 % (0) |
| Trouser leg inside the shoe (over 1.5 %) | 48.6 % (87.5) | 56.7 % (76.7) |

(That is the cloth as simulated. Of the shirt points inside the trousers half are less than 7.5 mm in and a quarter over 11.6 (`measure_depth.py`, 105 frames, `work/cloth/depth_r6.log`):
the drawing's `lift` of 16 mm covers 81 % of them, from in front.)

Most of what is left are poses in which a thigh is through the chest (grabs) or an arm through the trunk (ledge slides): no cloth can be right there.

How it looks, frame by frame, beside `refs/clips/open/tokyo-burst-nishiya-5` (white tee, loose light denim): `cloth_push_game.jpg`, `cloth_cruise_game.jpg` (push and cruise in the
game), `cloth_9ms.jpg` (the back of the tee at 9 m/s, every second frame), `cloth_hems.jpg`; more in `work/cloth/films/` (not in git). The first version stood off like a bell when he pushed (45 mm mean at
the hem); the real tee stays closer. Hem now stiffer, shorter and with less suction behind (34 mm), which also let less of it into the trousers.

Not good yet: trouser legs do not touch each other; the ground is not felt in falls; the fine folds in the tee's normal map are fixed and do not
change with the cloth; the hem of the tee stays round, as if a little stiff, when the rest flutters.

## Hands

`hero.gd` (`_find_fingers`, `_hands`): curl per finger, thumb against the side, left and right a little different, opener as the arm goes out,
wrist that drops and lags, closing round the deck in a grab. `game/tests/test_hands.gd` (headless, log `work/cloth/hands_test3.log`, 25 Nov 19:06): 88 plays,
**one failure**: in grab crail (goofy) the palm faces 179.8 degrees away, because the elbow's pole is wrong for that grab (animator; a forearm turns a quarter either way, no more).
Fingers of a hanging arm are bent 30.6 degrees on average, of one held out 16.7; the two hands differ by 4.9; in 205 grips the palm is 38.3 degrees off the edge on
average, crail included.

## Face

`face_life.gd` (headless test `game/tests/test_face.gd`: 0 failures, log `work/cloth/face_test2.log`): blinks at natural intervals (235 in ten minutes), eyes that jump and hold
(moving in 9.4 % of frames, longest hold 4.6 s), down at the board before a flick (63 of 72 frames), jaw and brows under effort, a wince in a fall (3 of 3). Lashes are
cards on the upper lid. Looked at 1.5 m: `face_shapes.jpg` (every shape), `face_kickflip.jpg` (before, in and after a kickflip), `face_beanie_nape_label.jpg`. A still face would not be better.

## Twist

Forearms are twisted at run time (`hero.gd`), so the wrist does not collapse. Upper arm and thigh: `tools/char/tests/measure_twist.py` on run r6 (642 frames of 88 plays, the first
half second of each left out): the sleeve's ring at the shoulder against its rest size p1 0.74 (left) and 0.76 (right), p5 0.81 and 0.80, median 0.95 and 0.96; under 0.8 in 3.6 and
5.0 % of frames, smallest 0.63 (nose stall); further down the sleeve p5 0.86 or more; thigh near the hip p5 0.80 and 0.83, under 0.8 in 7.6 and 1.4 % of frames, mostly deep bending.
An upper arm is turned over 90 degrees about its own axis in 1.9 % (left: ledge slides, nose stall, carve) and 0.2 % of frames (right: mute). The loose clothes hide it in
the pictures: no bones were added for upper arm and thigh.

## Tab, nape, beanie, collar, crouch

The blanked label is under a cotton tab with the word TAILRACE (our own mesh and texture, DINish). The nape fades, the beanie sits closer (5/50/95 % of its cuff
-1.3/2.9/5.2 mm off the head; before it was 8.5 mm on average, most 16.8) and presses the ear tops, colours no longer bleed over the neck seam. The collar's edge is
polygonal only at 0.7 m with a narrow lens; left as it is. In a crouch the moving tee drapes over the lap by itself (`work/cloth/crouch0.jpg`): the lap rule only
gives its target.

### What he looks like, honestly

Good: face and beanie at 1 m; denim wash, seams, knee panels, stacked hems; the tee hangs, lags, flutters and settles like cotton jersey; hands;
silhouette baggy without being blobby; nothing pokes through in the still test poses.

Not good yet:

- **Poses that put a thigh through the chest or a forearm through the trunk** (mute, melon, method, indy; ledge noseslide and boardslide) show it.
- In the first 20 frames of every play the left upper arm is rolled right round (-176 degrees at frame 8, 150 at 12, 111 at 16, 9 at 28): the sleeve is wrung and the
  palm turned out for a third of a second (`arm_roll_at_start.jpg`). The animator's start; a respawn may do the same.
- When the shirt rides up (arms up, lying on his back) a black boxer band and skin at the waist show. A person has that too.
- Hair: only the fade under the beanie. The Rocketbox hair cards are not good enough to show without a hat.
- Face is 2,907 triangles: fine at 1 m, soft below.

## How he is built (one command)

`tools/char/fetch_hero_sources.sh` then `tools/char/build_hero.sh hero OUT.glb` (18 stages), then `tools/char/install_hero.sh` (copies the file into the game,
imports it, makes `cloth.bin`; **the rider is out of everybody's game for about two minutes each time**).

| Stage | Script in `tools/char/hero/` | What it does |
|---|---|---|
| 1 | `body.py` (Blender + MPFB) | body from sliders in `presets.py`, skeleton, weights |
| 2 | `fit_shoes.py` | scanned shoe on each foot |
| 3 to 5 | `rbhead.py`, `rb_face.py`, `head.py` | cut the head off a Rocketbox avatar, take its face shapes from the facial file, scale it, ease its neck on to our body |
| 6, 7 | `drape.py` trousers, tshirt (`cloth.py`, `patterns.py`) | flat pattern pieces are sewn round the body, dropped, rumpled, and carried through bind, crouch and arms-up poses with friction and self-collision |
| 8 to 11 | `scan_decimate.py`, `shoes.py`, `hatfit.py`, `hat_bake.py` | light beanie and shoes with the scans baked on |
| 12 | `compose.py` | game meshes, weights, corrective shapes, hems with thickness; layers kept apart in nine poses and two frames of real motion |
| 13, 14 | `paint.py`, `skinpaint.py` | denim and jersey weave, wash, seams, wear, occlusion; skin, shoes, beanie drawn in, tab |
| 15 | `glb.py` | humanoid rig and file |
| 16 to 18 | tests | must pass or the build stops |

An earlier full rebuild into another folder gave a file identical byte for byte, so the build is repeatable. It has not been proved again for the last version.

Then `tools/char/godot/run_check.sh hero HERO.glb` checks it inside Godot and takes pictures, and `render_hero.py` makes the Cycles sheets.

## Next, in order

1. **Time it on a quiet machine**: `godot --path game --resolution 1920x1080 --disable-vsync -s res://tests/cloth_cost.gd` with the one-minute load under 4.
2. **Poses that go through the body** (animator): list in the report of 25 Nov.
3. **Second and third playable**: same script with a new preset: Male_Adult_16 (heavier, hoodie and cargos), Female_Adult_12 (slim, cropped tee and wide
   trousers). Needs a hoodie pattern (hood, kangaroo pocket, rib) and a cargo pocket; body, head, shoes, hats are presets.
4. Trouser legs that touch each other; the ground in falls; a wrinkle-map pair (stretched, compressed) blended by how far the cloth is from its target.
5. **Bystanders**: Delivery_Male_01, Male_Adult_17, 18, 20 and Female_Adult_08 as they are, logos repainted, Rocketbox idles, never nearer than 4 m; better, our clothes on them.
6. Colour variants of tee, denim, shoes and beanie come from `presets.py` alone.
