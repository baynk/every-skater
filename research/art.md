# Art desk notes (cold restart)

Owner folders: `tools/art/**`, `game/src/art/**`, `game/art/**`, `work/art/**` (scratch, not in git), this file, `research/sources_art.md` (written by `tools/art/sources.py`, not by hand).

## One command

`tools/art/build.sh all` (zsh; `QUALITY=hi` for the final bake). Groups: `snapshot tex plants sky geo bake light game`; every step can be run alone, see the case list in the script.
In the background: `tools/art/run.sh NAME steps...` (log `work/art/log/NAME.log`, mark `NAME.end` when finished). build.sh is read while it runs: do not edit it during a chain.

| What changed | Run |
|---|---|
| the level | `run.sh x snapshot geometry windows land foliage traffic dress place bake light game` |
| a material, colour, spec | nothing: edit `game/src/art/materials.gd` (bounce colours follow at the next `albedo` + bake) |
| light levels, exposure, lamps' strength (`tools/art/look.json`) | `run.sh x lights volume export look gd_light` |
| masks only | `run.sh x masks gd_light` |
| a texture | `.venv/bin/python -I tools/art/iso.py textures.py NAME`, then `godot --headless --path game -s $PWD/tools/art/gd/build.gd -- tex --only NAME` |
| dressing | `run.sh x dress casters export gd_mesh` (and the bake when it blocks light) |
| trees, spruces | `run.sh x spruce foliage impostor land foliage export gd_mesh` + `gd_tex` |
| the sky | `run.sh x resky` |

Low quality takes 6 to 10 minutes, high see the numbers below.

What each step does:

1. `textures.py decals.py signs.py leaves.py atlas foliage.py bl_text.py spruce.py impostor.py props_read.py bl_decimate.py`: downloaded sets (read with `python -I`) -> packed PNGs and `tex.json` in `work/art/tex`; own signs and letters in DINish; the lime tree, its leaf clumps for distance and card impostors; spruces drawn needle by needle; letters as solids; models reduced.
2. `sky.py`: two CC0 HDRIs warped so the sun matches, sun disc painted out, horizon strip at twice the resolution. 8K originals are fetched once by hand: `https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/8k/<name>_8k.hdr` (table_mountain_1_puresky, autumn_hill_view) into `work/art/hdri8k/<name>/`; the 4K copies in assets_src do otherwise.
3. `geometry.py`: GLBs of `work/art/level/vis` (a snapshot of `game/level/vis`). `refit.py` mends UV0: `fit` lays folded courses again (round corners of brick banks: courses in bands), `tubes` measures the penstocks' girth anew from the middle of the floor (cut along the crown), `unroll` lays squeezed or drawn-out sheets of anything else in their own metres (as rigid as possible; whole columns of the sheet or closed squares, never along diagonals, and what keeps its place is the longest straight side, so that seams are straight), `heal` moves slivers narrower than a lightmap texel up to the surface they run into. Stand-ins go (trees, panes, lamp posts, plain roof bars). `doubled.py`: triangles that lie wholly in the plane of others go, those that do so partly are sunk 2 mm; `zfight.leftover` then finds what is left (more than 4 cm2) in another way and sinks the smaller of every two. Bevels only along an edge, not across the short ends of a strip (dark teeth on round lips). Then UV2 charts, tangents, `charts.families` (what was cast in one go has one tone however many charts it takes; a stone has its own) -> `work/art/geo/world.npz`.
4. `windows.py land.py wear.py dress.py ivy.py props.py` (+ `hallfit.py`, `lamps.py` called by dress): everything the art desk adds. `extra_*.npz` = solids (game + bake occluders), `skin_*.npz` = thin overlays and far land (game only). `zfight.py --settle` (end of the `dress` step) moves added faces that are flush with the level 2 mm behind it and films of wear 1.5 mm off it. `survey.py` finds walls, arches and floors by rule; nothing is tied to coordinates except by slot, zone and rule. Lamps that burn: undercroft and draft trench (`volumes` with reverb "tunnel"), penstocks ("pipe"), pendants in the hall.
5. `bl_bake.py` (Cycles on Metal): A sky with bounces, B bounce of the sun only, L the lit lamps (geo/lamps.json), V back-face share, M masks; PA PB PL PV the same at probe points. V and PV are baked ALL: what a face that shines of itself sends at the first hit counts as *direct* light in Cycles, so an INDIRECT bake measured nothing and the texels inside hollow solids passed for lit ones (coloured rings at the foot of the undercroft pillars). Sheets with no inside (`LOOSE`: leaves, glass, water, the one-sided slate roof) do not shine. Pages are kept in half floats.
6. `light.py masks.py probes.py shafts.py`: combine `A*sky + B*sun + L*lamps`, shade dodge (`lift`), fill, denoise (OIDN with a grey guide per chart), `stitch` (border texels take the mean of what lies beside them in the world, in any chart or page; tiny charts take all their light so), `inside`, `covered` and `unlit` (texels in or under something are nobody's light, and none may be black among lit ones); masks; L1 volume (`vol_r/g/b`, plus `vol_l` luminance for reliefs); sun maps for the shafts.
7. `leaves.py scatter` (leaves drift where the air is still; `buried` drops those under something), `air.py` (top height map), `traffic.py` (where people ride, from edges.json and meta.json), `casters.py` (what the sun must see), `export.py`, `gd/build.gd`: flat binaries -> `.res` in `game/art`.

## Game side

`game/src/art/art_director.gd`:

- `await ArtDirector.dress(stage)`: the whole place (already called by `level_stage.gd`).
- `ArtDirector.setup_viewport(get_tree().root)` after dress and whenever the window changes size: MSAA off. Windows up to 2560x1600 get MetalFX temporal; bigger ones TAA at 1296 lines inside + MetalFX spatial (the temporal upscaler costs 0.6 ms per million pixels it puts out: 9 ms on the 5K screen). It also sets `set_mip()`: **Metal ignores the viewport's texture_mipmap_bias**, so every shader here reads its textures with `art_mip` itself.
- `ArtDirector.current.follow(session)` once after `session.setup`: shade of hips, chest and feet on the ground, leaves stirred by the board, dust by event. `rider(p, v, up, fwd, hips, chest)` is what it calls each frame.
- `ArtDirector.bind_ambient(material)` for anything that moves; recipe at the top of `game/art/shaders/ambient.gdshaderinc` (`IRRADIANCE`, and in rooms `RADIANCE = art_reflect(...)`, because no reflection probe stands in the rooms any more: 1.3 ms saved).
- The eye adapts: exposure follows the baked light round the camera (`adapt_now()` after a cut): (0.32 / e) ^ 0.6, from 0.92 up.
- `world_rivet_skated` (RIVET in `world.gdshaderinc`) is the inside of the penstocks: rings of plates, laps, heads that are flush where wheels run, rust out of the seams, lime scale below the old water line. `"bake"` in a spec of `materials.gd` is the colour the bake uses where the shader adds much of its own.
- `world_coursed_peel` (the gatehouse's bricked-up arches): two sets of one wall, painted and bare, and the flaking is done by the shader (`peel_*`), so no patch comes twice; the same peel field tears the plinth's paint.
- `leaf.gdshader`: cards seen from their edge go (smears), leaves of a clump lean each its own way by its tint in the sheet (`lean`), leaves deep in the crown get less sky and less sun (`inner`, `inner_sun`, `open_to`). Wood trees: 2300, 1700, 900 clumps at 0, 26, 50 m, cards from 78 m (fewer and bigger clumps made leaves half a metre long); 360 for shadows and the bake.
- Materials by slot in `materials.gd`; leaves on the ground `leaf_ground.gdshader` (stirred only inside `trail_box`); shafts are 16 steps with the floor as their end; smoke, dust `fx.gd`.

## Looking and measuring

- Renders: `godot --path game --resolution 1920x1080 -s res://src/art/shots.gd -- --out DIR --views $PWD/tools/art/views.json [--only a,b] [--hide nodes] [--no ssao,sun,...] [--set ang=0,blur=1.6,q=3,con=1.3,sc=0.36,sl=0.25]`; sheets with `tools/art/sheet.py DIR OUT.jpg NAMES`, crops with `tools/art/crops.py`. Latest full set: `work/art/shots/16` (hi bake, denser trees), sheets `work/art/look/s161.jpg` to `s165.jpg`; contact sheets of the older rounds `work/art/look/round_*.jpg`. Rounds kept in `work/art/shots/NN` (c* close-ups, ov* overviews, sp* spawns, g* the real game, t_* throwaway).
- The real game with every hook in place: `src/art/ingame.gd` (drives `tools/play.py`), pictures at all 18 spawns: `tools/art/ingame_shots.py OUTDIR`.
- Does the rider read? `ingame.gd --pairs=DIR` and `ingame_shots.py DIR --spots tools/art/dark_spots.json --pairs` take every place with him, without his shadow and without him; `tools/art/reads.py DIR` compares him with what lies behind him along his outline.
  (The pairs are taken without anything written over the picture: the coach line has a dark band that lies across his feet.)
- A window that is covered is not drawn by macOS, so pictures and times are false: `painter.gd` forces drawing in all of these scripts.
- Frame times: `src/art/bench.gd`, and better `src/art/bench_ab.gd`: parts of the picture are switched off in turn, round and round, in one process, so the machine's load matters little (`--parts ssao,shadow,...,slot:NAME,cut:BLOCK,inc:FILE`, `--sub 5120x2880` draws what the full screen would without taking it). `cut:` blocks are the `//[name ... //name]` marks in `world.gdshaderinc`.
- Frame times with the load beside them: `tools/art/times.py NAME` (`--table` prints it again).
- Moving camera: `src/art/sweep.gd` then `tools/art/shimmer.py DIR...`. Dust and stirred leaves: `src/art/fxshots.gd`.
- Flicker and black texels: `tools/art/zfight.py` lists faces that look the same way within 1.8 mm of one another (level as drawn, `--only added` for what was put on it, `--raw` for the level as it comes) and lightmap texels below 1 % of what lies round them.
- What stands proud where people ride without collision: `tools/art/proud.py`. A pixel of a render back to slot, chart, texel: `tools/art/probe_px.py VIEWS.json VIEW x y ...`.
- Tests: `.venv/bin/python -W ignore -m unittest tools/art/test_art.py`.

## Facts measured here (25 Nov)

- `IRRADIANCE = vec4(e, 1.0)` in a spatial shader replaces ambient; result is ALBEDO * e (no 1/pi). `RADIANCE = vec4(rgb, a)` replaces the sky's specular. Sun energy 1 facing a card gives ALBEDO * 1. So lightmap texel = Cycles DIFFUSE bake without colour; Cycles sun strength = pi * energy.
- `Image.compress(COMPRESS_ASTC, .., ASTC_FORMAT_4x4)` on RGBH gives ASTC_4x4_HDR, works on M1 Max Metal. RGBE9995 works too.
- The headless renderer cannot save Texture2DArray or 3D textures, so layers are Images in `art_images.gd` and become textures at load.
- Blender's libOpenImageDenoise has no RTLightmap weights; RT filter with normal + per-chart colour guides works (`oidn.py`, CPU).
- UV0 is continuous in about 2,100 pieces: those are the lightmap charts. 21.5 texels/m on four 2048 pages (baked at 1024 in lo). `UV2.x = page + u`. Pieces without a chart have UV2 = (-1,-1) and take their light from the probe volume.
- Vertex COLOR: r bevel, g grind edge, b block axis / 255, a random per family of charts.
- The probe volume holds L0 and L1 per channel. The straight line through them is black or negative on the far side of a lamp in 2 to 7 % of the faces measured in rooms (a skater beside a lamp was black on one side); `art_sh` goes over to the Geomerics fit where the light is one-sided (k = |L1| / (2 L0) from 0.3 to 0.5). Error against the six measured faces, rms / L0: open 0.113 (line 0.121), hall 0.164 (0.203), undercroft 0.251 (0.312), draft trench 0.224 (0.291), penstocks 0.168 (0.250). `probes.sh` is the same in Python, tests `Probes`.
- Masks RGBA: R openness 0.45 m, G convex edges, B nearness to the wall's top (floors: openness 2 m), A nearness to the wall's foot (floors: nearness to things standing on them). Wall means |normal.y| < 0.6; the shader fades wall effects out between 0.40 and 0.58, so nothing is cut across a transition.
- `viewport_get_measured_render_time_gpu` is 0.0 on Metal: frame times with vsync off are all there is.
- AgX white and contrast are `tonemap_agx_white`, `tonemap_agx_contrast`. A 3D LUT made at load is the grade (`ArtDirector.grade`).
- PCSS (`light_angular_distance` > 0) lets light through in the undercroft and costs about 2.5 ms at 1440p: off, shadow_blur 1.6 instead.
- SSAO costs 1.7 to 2.2 ms at 1440p for nothing that can be seen beside the bake: off.
- Specular at grazing angles: Godot's F90 = min(50 * F0, 1), so SPECULAR 0.2 (F0 0.0064) keeps dusty concrete from blowing out against a low sun.
- The engine scales reflections by about min(8 * ambient luminance, 1).
- DEBUG_DRAW_LIGHTING replaces all materials by a white one (hides custom IRRADIANCE).
- Temporal stability (48 frames at 5 m/s, view 01, `shimmer.py`, thousandths of full scale that come and go within a frame): TAA native 5.4 to 5.6, MetalFX temporal at 0.75 5.3, FSR2 at 0.75 7.9; with textures read 1.25 levels finer TAA 6.1, MetalFX temporal 0.75 6.1, at 1.0 6.7.
- Merged shadow casters cut the shadow pass from 1500-2200 draws / 2.2-3.8 M triangles to 170-410 draws / 0.5-1.1 M.

## Frame times

`bench_ab.gd`, quarter-fastest frame (median in brackets), M1 Max, vsync off, hero and HUD not in it. The one-minute load was 70 to 174 (other sessions), far above the 4 of AGENTS.md: upper bounds, no evidence that 60 frames a second are met. Parts switched off in turn within one process say what each costs, whatever the load. Run again with `tools/art/times.py NAME` when the machine is quiet.

| ms per frame (median) | 01 plaza in | 04 planter | 09 basin | 13 hall pit | 14 hall windows | 16 undercroft | 20 outfall | 24 levee | load before, after |
|---|---|---|---|---|---|---|---|---|---|
| 5120x2880 screen, as set up (TAA, MetalFX spatial), 25 Nov 19:09 | 13.8 (15.3) | 13.2 (15.2) | 12.5 (12.6) | 13.5 (13.5) | 14.2 (14.3) | 12.1 (12.3) | 11.9 (12.1) | 13.5 (13.6) | 174, 134 |
| 5120x2880 screen, 1440 lines inside (TAA, MetalFX spatial), 25 Nov 19:10 | 14.6 (16.6) | 16.6 (16.7) | 14.8 (16.2) | 15.2 (15.3) | 16.0 (16.0) | 13.6 (13.7) | 13.2 (13.2) | 14.9 (15.0) | 134, 107 |
| 2560x1440 window, as set up (MetalFX temporal), 25 Nov 19:11 | 12.6 (13.0) | 12.4 (12.7) | 12.4 (12.6) | 12.8 (12.9) | 14.4 (14.9) | 12.5 (13.0) | 12.7 (12.9) | 14.6 (14.8) | 107, 73 |

In view with the trees of `lod1`: plaza (01) 702 draws, 1.23 M triangles; planter (04) 651, 1.22 M; hall (14) 679, 0.88 M; levee (24) 683, 0.97 M. Shadow pass 272 to 396 draws, 0.82 to 0.95 M triangles (measured before `lod1`).

Earlier the same day at 1296 lines on the 5K screen (load 120 to 176, thinner trees): 01 12.2, 09 11.6, 13 12.9, 14 13.8, 16 11.7, 24 12.9.

What things cost (view 14 unless said, 2560x1440 without AA 11.9 ms): all world materials against a flat one 5.7; of which the shader's tiling and wear 4.9, reflections (`art_reflect`) 3.6, albedo and normal reads 3.2 (they overlap). Sun's shadow 0.9 to 1.6, blending its splits 0.3 to 0.4, glow 0.7, shafts 0.3 to 1.4, aerial haze 0.14 to 0.31. A frame is about 3.75 to 4.0 ms fixed + 1.47 (01) or 2.14 (14) ms per million pixels inside. Upscalers on the 5K screen at 1440 lines (01 / 14): MetalFX temporal 20.6 / 23.0, TAA + MetalFX spatial 13.4 / 15.3, bilinear without AA 11.4 / 13.4; the temporal one at 2560x1440 costs 12.4 / 15.6 at scale 1.0 and 9.8 / 11.7 at 0.75.

## Bakes

| | lo | hi |
|---|---|---|
| lightmap | 4 x 1024, 96 samples | 4 x 2048, 384 samples |
| probes | 192 samples | 512 |
| snapshot to place | 1:48 to 3:10 | 7:05 |
| Cycles (A, B, L, V, M, PA, PB, PL, PV) | 3:05 to 5:03 | 30:44 (A 10:12, B 7:21, L 5:32, V 2:05, M 1:38, PA 1:11, PB 0:57, PL 1:11, PV 0:37) |
| light to look | 1:12 to 2:23 | 7:34 |

(lo: chains n12a to n12d; hi: hi1. Each chain's log in `work/art/log` has the times; with the dress step's settle of 25 Nov add up to 3 minutes while the machine is loaded.)

Measured on 25 Nov with the GPU shared and a load of 85 to 140. `QUALITY=hi` raw arrays (half floats) take 0.46 GB in `work/art/bake/hi`, and with them `run.sh x lights volume export look gd_light` retunes the light in 3 to 5 minutes.

## Doubled faces, black texels

The black patch of the first outside player's run (rounds/00, frame 16994, lowest pool) was two floors in one plane: the pool's and the channel's, both at y 0.40, one of them baked black because the other lies on it. That build was exported at 11:16, before `doubled.py` was in a chain. `doubled.py` and `zfight.leftover` sink the smaller face of every such pair (raw n12: 112 pairs, 8.98 m2; as drawn: 0). `zfight.py --settle` does the same for what the art desk adds (1.4 m2 of brick faces flush with walls and 3 m2 of wear films were within 0.1 mm). Black texels: `light.unlit` (texels no light reaches beside lit ones of their chart, and islands of them among hidden ones) and `grow_fill` by chart; scan of the hi bake: 49 of 11.4 million texels below 1 % of their neighbours, all in one hidden corner at (-51.5, 0.7, 9.2).

## Rules kept

- Anything within 4 m of rideable ground stands at most 5 cm proud unless the level gives it collision (`dress.py FLAT`). Soft plants against walls up to 12 cm.
- Nothing from a downloaded file is run; scripts that open them go through `python -I tools/art/iso.py`.
- One Blender bake at a time.
- `.gitignore` has `game/art/`: it hides the hand-written `game/art/shaders/` too (wanted: `game/art/*` and `!game/art/shaders/`).
