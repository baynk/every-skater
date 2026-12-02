# Models

174 models kept in `assets_src/models/<name>/` as .glb (0.82 GB), textures at 1K or 2K. Licences: 84 CC0 1.0 (Poly Haven), 90 CC BY 4.0 (80 from Objaverse 1.0, which mirrors Sketchfab uploads with their licence, and 10 props out of Amazon Lumberyard Bistro).
CC BY needs the author credited in the game and the video: the credit line for each is in `research/sources_assets.md` and in the folder's `manifest.json`. Objaverse models were scaled to metres, put on the ground at the origin, capped at 2K textures and decimated where heavy; the manifest says what was changed.
Sheets: `research/asset_sheets/models_1.jpg` to `models_5.jpg`, one Cycles thumbnail each under the chosen low-sun HDRI with triangle count, texture size, licence and size in metres. Rank A means use near the camera, B background or set dressing, C needs work first.
Rebuild this file: `.venv/bin/python -I tools/assets/make_asset_docs.py models`. Refetch: `tools/assets/get_models.py` (Poly Haven), `get_obj_models.py` and `bl_obj_process.py` (Objaverse), `bl_bistro.py` (Bistro). Verdicts live in `tools/assets/model_verdict.py`.

## Best of them

- Waterworks: `pipe_rusty_valve`, `modular_industrial_pipes_01`, `valve_handwheel_stand`, `valve_manifold_scan`, `dock_winch_scan`, `overhead_crane` with `crane_hook_scan`, `electric_motor`, `steam_engine_1912_scan`, `gauge_panel`, `hand_pump_green`, `water_manhole_cover`, `electric_cabinet_street`, `electric_boxes_wall`, `large_iron_gate`, `door_steel_double_green`, `modular_metal_gutter`, `rowboat_old`.
- Railway: `girder_kit_rusty`, `railway_lantern`, `railway_track_old`.
- Skate spot: `concrete_road_barrier`, `concrete_road_barrier_02`, `railing_rusty`, `crowd_barrier`, `modular_street_seating`, `pallet_a`, `metal_trash_can`, `cinder_block`, `brick_heap`, `wooden_broom`.
- Skaters: `camcorder_vhsc`, `boombox`, `couch_old`, `folding_chairs_rusty`, `backpack_canvas`, `plastic_crate_03`, `can_rusted` (a tin lettered for water-main jointing).
- Light: `street_lamp_iron`, `hanging_industrial_lamp`, `industrial_wall_lamp`, `caged_hanging_light`.
- Autumn: `bistro_linde_tree`, `oak_trees`, `autumn_leaves_loose`, `grass_tufts_dry`, `grass_dry_patches`, `ivy_hanging`, `shrub_02`, `dry_branches_medium_01`, `rock_moss_set_01`, `rock_moss_set_02`.

## Waterworks, power station, river (47)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `bollard_mooring` | 2,974 | 1024 | 0.33 x 0.90 x 0.40 | CC BY 4.0 | DOMNIN | twin bitts, quay edge |
| A | `chain_iron` | 11,996 | 512 | 0.14 x 0.14 x 1.60 | CC BY 4.0 | Adamant6686 | link chain |
| A | `crane_hook_scan` | 20,000 | 1024 | 0.42 x 0.17 x 0.90 | CC BY 4.0 | windowsmobile | hook block, chipped yellow paint |
| A | `dock_winch_scan` | 59,998 | 1024 | 1.80 x 0.90 x 1.03 | CC BY 4.0 | artfletch | geared winch, green paint; sluice hoist |
| A | `door_steel_double_green` | 322 | 1024 | 1.98 x 0.20 x 2.30 | CC BY 4.0 | feliperceo | green double door, 324 tris |
| A | `electric_boxes_wall` | 2,436 | 1024 | 0.15 x 2.10 x 2.16 | CC BY 4.0 | outlier_spa | nine wall boxes; separate |
| A | `electric_cabinet_street` | 1,475 | 1024 | 1.66 x 0.42 x 1.35 | CC BY 4.0 | Mathieu.Godard | grey-green two-door cabinet |
| A | `electric_motor` | 19,994 | 1024 | 0.55 x 0.70 x 0.63 | CC BY 4.0 | Scarecrow_original | pump motor, dark teal |
| A | `fire_hydrant` | 86,316 | 2048 | 0.88 x 0.32 x 0.80 | CC0 | Gonçalo Felício | two pillar hydrants, 86k tris: decimate to about 8k each |
| A | `fishing_boat_wood` | 7,244 | 1024 | 1.87 x 4.20 x 0.86 | CC BY 4.0 | Pabooklas | brown clinker skiff |
| A | `gauge_panel` | 12,975 | 1024 | 0.07 x 0.28 x 0.28 | CC BY 4.0 | klessgyzen | square panel meter, reads DEGREES |
| A | `hand_pump_green` | 3,936 | 1024 | 1.00 x 0.28 x 1.20 | CC BY 4.0 | andrea.notarstefano | yard pump |
| A | `insulator_porcelain` | 1,946 | none | 0.15 x 0.15 x 0.16 | CC BY 4.0 | matyprokopiswinner | plain white porcelain, no texture needed; stack for bushings |
| A | `large_iron_gate` | 38,140 | 1024 | 2.95 x 0.10 x 2.93 | CC0 | Josh Dean | 3 m wrought gate: station entrance |
| A | `lifebuoy` | 10,728 | 1024 | 0.78 x 0.15 x 0.84 | CC0 | Hank Kaamura | red and white, worn; faint lettering |
| A | `modular_chainlink_fence` | 89,232 | 1024 | 8.12 x 2.15 x 2.52 | CC0 | James Ray Cock, Amal Kumar | posts, gates and alpha wire panels (BLEND: switch to alpha scissor) |
| A | `modular_electric_cables` | 42,078 | 1024 | 2.08 x 0.21 x 0.76 | CC0 | Kuutti Siitonen | conduit, junction boxes, switches |
| A | `modular_fire_escape` | 11,322 | 2048 | 6.66 x 1.42 x 9.76 | CC0 | Juniix | stairs, landings, ladder |
| A | `modular_industrial_pipes_01` | 12,340 | 2048 | 1.40 x 0.31 x 1.96 | CC0 | Jorge Camacho | flanged cast pipe kit, grey-green; the main pipe kit |
| A | `modular_metal_gutter` | 16,490 | 1024 | 2.27 x 1.51 x 1.84 | CC0 | Maxim Domnin | downpipe and gutter kit |
| A | `overhead_crane` | 89,964 | 2048 | 12.49 x 4.00 x 5.13 | CC0 | Timothy3D | turbine hall crane with hoist; 12 m span, scale the bridge to the hall |
| A | `pipe_rusty_valve` | 29,994 | 1024 | 0.89 x 2.60 x 0.74 | CC BY 4.0 | SamuelLee | big pipe with gate valve, verdigris paint; penstock branch |
| A | `rowboat_old` | 5,484 | 1024 | 3.92 x 4.00 x 1.17 | CC BY 4.0 | toomanydemons | grey rowboat with oars |
| A | `steam_engine_1912_scan` | 59,999 | 1024 | 4.50 x 3.92 x 3.02 | CC BY 4.0 | 3dhdscan | horizontal engine on a plinth; behind the arched windows. White floor tiles attached: hide them |
| A | `utility_box_02` | 6,268 | 1024 | 0.92 x 0.43 x 1.12 | CC0 | James Ray Cock | green, US danger labels: suits the town |
| A | `valve_handwheel_red` | 3,736 | 1024 | 0.60 x 0.43 x 0.60 | CC BY 4.0 | mangel.jimenez | loose red handwheel |
| A | `valve_handwheel_stand` | 11,999 | 1024 | 0.38 x 0.38 x 1.05 | CC BY 4.0 | zdenkoroman | floor stand with handwheel; sluice gates |
| A | `valve_manifold_scan` | 49,998 | 1024 | 3.20 x 0.40 x 0.68 | CC BY 4.0 | craggle | blue check valves on a manifold, scan |
| A | `water_manhole_cover` | 6,301 | 1024 | 0.69 x 0.69 x 0.07 | CC0 | Raunox | cast cover lettered WATER |
| B | `bistro_electric_box` | 412 | 1024 | 0.20 x 0.22 x 0.98 | CC BY 4.0 | Amazon Lumberyard | tall narrow box |
| B | `door_steel_red` | 1,886 | 1024 | 0.26 x 1.09 x 2.10 | CC BY 4.0 | shedmon | red and white half-glazed door |
| B | `electric_locker` | 2,594 | 1024 | 0.95 x 0.42 x 1.90 | CC BY 4.0 | MrUnityCreations | pale steel locker |
| B | `factory_tank_rusted` | 11,124 | 1024 | 5.29 x 5.34 x 4.50 | CC BY 4.0 | bcfbox | settling tank; cut away its square of slabs |
| B | `gauge_pressure` | 5,620 | 1024 | 0.14 x 0.14 x 0.14 | CC BY 4.0 | takeboncog | brass gauge; dial reads Phoebus, retouch the name |
| B | `machine_winch_wood` | 24,981 | 1024 | 2.46 x 1.10 x 1.40 | CC BY 4.0 | re1monsen | timber-framed winch |
| B | `modular_electricity_poles` | 200,610 | 1024 | 13.12 x 1.96 x 7.00 | CC0 | James Ray Cock | 200k tris for the kit: take one pole and crossarm |
| B | `modular_factory_facade` | 175,014 | 2048 | 53.33 x 5.36 x 29.00 | CC0 | James Ray Cock | brick facade kit, orange: far buildings only, retint |
| B | `modular_pipes` | 94,856 | 1024 | 4.19 x 0.46 x 2.44 | CC0 | Kuutti Siitonen | small-bore kit, 95k tris for the whole set: take single pieces |
| B | `modular_wooden_pier` | 84,780 | 1024 | 3.10 x 19.03 x 7.52 | CC0 | Rico Cilliers | landing stage kit |
| B | `old_military_compressor` | 79,042 | 1024 | 0.60 x 1.68 x 1.18 | CC0 | Brian Speight | tank compressor, 79k tris: decimate |
| B | `pipe_pack_old` | 7,786 | 1024 | 5.87 x 1.18 x 0.49 | CC BY 4.0 | SLASH-RENDAR | plain galvanised run with one blue sleeve |
| B | `portable_generator` | 26,419 | 1024 | 0.82 x 0.56 x 0.58 | CC0 | James Ray Cock | modern, yellow; skaters' light supply |
| B | `power_box_01` | 21,272 | 2048 | 0.46 x 0.40 x 0.50 | CC0 | Rico Cilliers, Yann Kervran | open breaker box, modern |
| B | `rope_mooring` | 2,192 | 1024 | 1.20 x 0.83 x 0.17 | CC BY 4.0 | drobluda | coiled rope on a bitt |
| B | `switchboard` | 1,850 | 1024 | 1.10 x 1.11 x 2.20 | CC BY 4.0 | Marcin.Kwiatkowski | black, Polish danger plate; replace the plate |
| B | `utility_box_01` | 4,404 | 1024 | 0.52 x 0.43 x 1.12 | CC0 | James Ray Cock | blue, US danger labels |
| B | `worn_metal_rack` | 6,372 | 1024 | 0.92 x 0.60 x 1.90 | CC0 | Luca B | shelving |

## Railway (4)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `girder_kit_rusty` | 2,756 | 1024 | 5.12 x 0.31 x 4.45 | CC BY 4.0 | DudleyLong | plates, angles, braced panels, rivets: viaduct detail, recolour brown |
| A | `railway_lantern` | 8,545 | 1024 | 0.19 x 0.33 x 0.36 | CC BY 4.0 | aataki | hand lamp, flaking white |
| B | `railway_track_old` | 5,400 | 1024 | 4.00 x 2.81 x 0.40 | CC BY 4.0 | gav11 | 4 m of light track |
| B | `railway_track_scan` | 39,998 | 1024 | 1.71 x 4.00 x 0.31 | CC BY 4.0 | zdenkoroman | ballast chunk; top of the viaduct, seen from below |

## Street and yard (47)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `bicycle_bmx` | 59,945 | 1024 | 0.65 x 1.65 x 1.02 | CC BY 4.0 | stealth86 | 60k tris: decimate |
| A | `bicycle_vintage` | 49,483 | 1024 | 1.80 x 0.57 x 1.02 | CC BY 4.0 | vlad.neko | 49k tris: decimate |
| A | `bistro_street_pivot` | 456 | 1024 | 0.09 x 0.09 x 0.88 | CC BY 4.0 | Amazon Lumberyard | thin iron post |
| A | `bollard_concrete_scan` | 4,092 | 1024 | 0.29 x 0.30 x 0.90 | CC BY 4.0 | kaimoisch | exposed-aggregate bollard |
| A | `bollard_street_iron` | 1,504 | 1024 | 0.23 x 0.23 x 1.00 | CC BY 4.0 | FameProductions | black cast bollard |
| A | `brick_heap` | 5,146 | 1024 | 1.69 x 2.20 x 0.53 | CC BY 4.0 | fts_ltx | broken bricks |
| A | `bucket_metal` | 1,176 | 1024 | 0.33 x 0.34 x 0.32 | CC BY 4.0 | cihangurbuz | blue enamel bucket |
| A | `cinder_block` | 4,999 | 1024 | 0.40 x 0.22 x 0.19 | CC BY 4.0 | dexstrobe | mossy block scan |
| A | `concrete_pipe` | 768 | 1024 | 0.64 x 2.00 x 0.64 | CC BY 4.0 | PT34 | 2 m pipe, plain |
| A | `concrete_road_barrier` | 60,928 | 2048 | 1.54 x 0.64 x 0.83 | CC0 | Amal Kumar | jersey barrier, black and white paint worn; skateable |
| A | `concrete_road_barrier_02` | 23,822 | 2048 | 1.56 x 0.44 x 1.11 | CC0 | Amal Kumar | rough block with lifting loops |
| A | `crowd_barrier` | 1,336 | 1024 | 0.50 x 1.74 x 1.10 | CC BY 4.0 | Blender3D | steel barrier, 1.3k tris; session obstacle |
| A | `metal_trash_can` | 13,960 | 1024 | 1.85 x 0.56 x 0.91 | CC0 | GurJas Studios | two galvanised cans, one rusted |
| A | `modular_street_seating` | 25,156 | 2048 | 4.34 x 0.77 x 0.95 | CC0 | Stuart Attenborrow | wood and iron bench kit; skateable bench |
| A | `old_tyre` | 2,880 | 1024 | 0.60 x 0.17 x 0.60 | CC0 | MP | tyre |
| A | `pallet_a` | 2,160 | 1024 | 1.19 x 1.20 x 0.21 | CC BY 4.0 | maestronoov | 1.2 m pallet |
| A | `pallet_b` | 180 | 1024 | 1.08 x 1.20 x 0.11 | CC BY 4.0 | cooper | lower, paler pallet, 200 tris |
| A | `plastic_monobloc_chair_01` | 3,356 | 1024 | 0.64 x 0.63 x 0.88 | CC0 | Kuutti Siitonen | white plastic chair |
| A | `railing_rusty` | 2,320 | 1024 | 3.52 x 0.12 x 1.05 | CC BY 4.0 | tomrevill | white over rust, 3.5 m; matches the plaza railings |
| A | `telephone_poles` | 5,316 | 1024 | 8.33 x 1.54 x 9.00 | CC BY 4.0 | caboose3d | two 9 m poles with steps |
| A | `traffic_cone` | 672 | 1024 | 0.45 x 0.45 x 0.75 | CC BY 4.0 | jamiemcfarlane | clean cone |
| A | `traffic_cones_worn` | 912 | 1024 | 3.28 x 2.52 x 0.50 | CC BY 4.0 | BlackMike | five worn cones: delete the asphalt slab |
| A | `trashbag` | 4,482 | 1024 | 0.53 x 0.46 x 0.57 | CC0 | Benny Weimer | black sack |
| A | `wheelbarrow_rusty` | 4,628 | 1024 | 0.62 x 1.45 x 0.71 | CC BY 4.0 | MrM0lten | wheelbarrow |
| A | `wooden_broom` | 14,258 | 1024 | 0.49 x 0.11 x 1.45 | CC0 | Balen | broom: skaters sweep the spot |
| A | `wooden_ladder` | 8,492 | 1024 | 0.96 x 0.50 x 1.33 | CC0 | Miroslav Turura | step ladder |
| B | `bistro_chair` | 3,328 | 2048 | 0.67 x 0.62 x 0.89 | CC BY 4.0 | Amazon Lumberyard | slatted folding chair |
| B | `bistro_plant_pot` | 1,230 | 1024 | 0.54 x 0.53 x 0.40 | CC BY 4.0 | Amazon Lumberyard | cast planter |
| B | `bistro_sidewalk_barrier` | 4,176 | 2048 | 1.77 x 0.85 x 1.07 | CC BY 4.0 | Amazon Lumberyard | low iron rail with planter |
| B | `bistro_table` | 1,692 | 1024 | 1.00 x 1.00 x 0.73 | CC BY 4.0 | Amazon Lumberyard | slatted folding table |
| B | `bistro_trash_can` | 5,851 | 2048 | 0.77 x 0.90 x 1.20 | CC BY 4.0 | Amazon Lumberyard | green wheelie bin, small mark on the front |
| B | `brick_stack_scan` | 11,999 | 1024 | 1.36 x 1.36 x 0.80 | CC BY 4.0 | therendercode | stacked bricks, small skirt: sink it |
| B | `concrete_rubble_set` | 23,996 | 1024 | 1.61 x 1.75 x 0.53 | CC BY 4.0 | matousekfoto | four lumps |
| B | `dumpsters_green` | 6,030 | 1024 | 5.55 x 2.59 x 1.35 | CC BY 4.0 | bazz4r | three skips, stencil number |
| B | `fence_panel_soviet` | 1,436 | 1024 | 2.45 x 0.24 x 2.00 | CC BY 4.0 | MrUnityCreations | mesh panel with concrete posts |
| B | `folding_wooden_stool` | 6,324 | 1024 | 0.53 x 0.55 x 0.44 | CC0 | Ulan Cabanilla | small stool |
| B | `hand_truck` | 13,220 | 1024 | 0.59 x 0.69 x 1.40 | CC0 | Mutanzom3D | red sack truck |
| B | `ladder_sectioned_01` | 29,140 | 1024 | 0.66 x 0.18 x 2.13 | CC0 | MP | 29k tris: decimate |
| B | `painted_wooden_bench` | 630 | 1024 | 1.17 x 0.50 x 0.89 | CC0 | Kirill Sannikov | indoor settle |
| B | `road_signs_rusty` | 356 | 1024 | 2.75 x 7.23 x 2.40 | CC BY 4.0 | caboose3d | US signs, 400 tris |
| B | `roadworks_set` | 18,966 | 1024 | 2.31 x 3.19 x 1.60 | CC BY 4.0 | notanotherapocalypticco | cones, boards and lamps |
| B | `sewer_cover_scan` | 8,000 | 1024 | 1.40 x 1.30 x 0.06 | CC BY 4.0 | zdenkoroman | rusted cover in a slab of ground |
| B | `shopping_cart` | 2,220 | none | 0.64 x 1.03 x 1.00 | CC BY 4.0 | adrianxy | no textures, fine wire |
| B | `trash_can_galvanised` | 696 | 1024 | 0.81 x 0.67 x 0.75 | CC BY 4.0 | katykate | lighter version, 700 tris |
| C | `bistro_bollard` | 1,950 | 2048 | 0.57 x 0.57 x 0.53 | CC BY 4.0 | Amazon Lumberyard | terracotta colour: recolour to iron |
| C | `concrete_kerb_scan` | 11,999 | 1024 | 3.00 x 1.04 x 0.36 | CC BY 4.0 | 2w | ground skirt attached: trim |
| C | `dumpster_dark` | 11,193 | 1024 | 3.67 x 1.48 x 1.30 | CC BY 4.0 | YJ_ | best dumpsters but small tags: paint them out |

## Lamps (11)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `caged_hanging_light` | 22,893 | 1024 | 1.16 x 0.32 x 0.75 | CC0 | Ulan Cabanilla | industrial strip on chains |
| A | `hanging_industrial_lamp` | 9,530 | 1024 | 0.55 x 0.55 x 1.35 | CC0 | Kuutti Siitonen | pale green pendant: turbine hall |
| A | `industrial_caged_sconce` | 26,576 | 1024 | 1.21 x 0.39 x 0.91 | CC0 | Ulan Cabanilla | caged sconce kit |
| A | `industrial_wall_lamp` | 4,446 | 1024 | 0.27 x 0.14 x 0.43 | CC0 | Kuutti Siitonen | caged bulkhead |
| A | `street_lamp_iron` | 7,810 | 1024 | 0.67 x 0.30 x 4.60 | CC BY 4.0 | bez_glaza | slim post with hanging shade; the plaza lamp |
| B | `bistro_street_light` | 10,824 | 2048 | 0.76 x 0.92 x 3.96 | CC BY 4.0 | Amazon Lumberyard | ornate Paris post |
| B | `bulkhead_lamp` | 572 | 512 | 0.26 x 0.09 x 0.14 | CC BY 4.0 | umut2010 | 600 tris |
| B | `security_light` | 4,668 | 1024 | 0.32 x 0.42 x 0.53 | CC0 | Maximilian Schuster | yard light head |
| B | `street_lamp_01` | 30,610 | 2048 | 0.70 x 0.39 x 3.87 | CC0 | Josh Dean | Victorian post, 31k tris |
| B | `street_lamp_02` | 20,338 | 1024 | 0.39 x 0.81 x 1.68 | CC0 | Josh Dean | wall bracket lantern |
| B | `street_lamp_victorian` | 5,000 | 1024 | 0.60 x 0.60 x 3.60 | CC BY 4.0 | ulikebot | copper-trimmed lantern post |

## Barrels, crates, cans (15)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `barrel_03` | 1,473 | 1024 | 0.63 x 0.64 x 0.93 | CC0 | Serhii Khromov | blue steel drum |
| A | `can_rusted` | 3,520 | 1024 | 0.12 x 0.12 x 0.15 | CC0 | Rahul Chaudhary | old tin lettered for water-main jointing: made for this place |
| A | `cardboard_box_01` | 16,952 | 1024 | 0.39 x 0.52 x 0.34 | CC0 | Rahul Chaudhary | taped box |
| A | `oil_tin` | 2,834 | 1024 | 0.12 x 0.15 x 0.20 | CC0 | Niklas | black tin, flaked |
| A | `plastic_crate_02` | 5,840 | 1024 | 0.51 x 0.41 x 0.25 | CC0 | Fabi_G | yellow crate |
| A | `plastic_crate_03` | 21,740 | 1024 | 0.48 x 0.27 x 0.27 | CC0 | Pacific Penguin | faded red milk crate |
| A | `wooden_crate_01` | 6,576 | 1024 | 0.82 x 0.41 x 0.35 | CC0 | James Ray Cock | rope-handled box |
| B | `Barrel_01` | 2,682 | 1024 | 0.56 x 0.56 x 0.88 | CC0 | Jorge Camacho | red drum, hazard triangle |
| B | `Barrel_02` | 2,688 | 1024 | 0.49 x 0.48 x 0.88 | CC0 | Jorge Camacho | blue plastic drum |
| B | `metal_jerrycan` | 20,022 | 1024 | 0.35 x 0.17 x 0.46 | CC0 | Sean Buckley | red can, 20k tris |
| B | `old_military_crate` | 20,952 | 1024 | 1.81 x 0.98 x 0.30 | CC0 | Jack Mava | two wooden cases |
| B | `propane_tank` | 5,238 | 1024 | 0.34 x 0.34 x 0.55 | CC0 | Slinc | mark on the side |
| B | `wooden_barrels_01` | 33,142 | 1024 | 4.44 x 3.35 x 0.96 | CC0 | James Ray Cock | barrels and staves |
| B | `wooden_crate_02` | 5,176 | 1024 | 0.53 x 1.17 x 0.46 | CC0 | James Ray Cock, Jurita Burger | carved letters WTEC |
| C | `plastic_crate_01` | 18,320 | 1024 | 0.30 x 0.41 x 0.26 | CC0 | PierreB3D | brand moulded in: retouch |

## What the skaters left (14)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `Camera_01` | 26,987 | 1024 | 0.21 x 0.26 x 0.08 | CC0 | Rajil Jose Macatangay | rangefinder on a strap |
| A | `backpack_canvas` | 15,938 | 1024 | 0.39 x 0.41 x 0.50 | CC BY 4.0 | twilightfox | olive canvas |
| A | `boombox` | 10,168 | 2048 | 0.72 x 0.19 x 0.47 | CC0 | Thomas Paul Mouilleron | black, aerial up |
| A | `boombox_silver` | 8,450 | 1024 | 0.62 x 0.17 x 0.29 | CC BY 4.0 | Geug | silver |
| A | `camcorder_vhsc` | 11,717 | 1024 | 0.12 x 0.30 x 0.14 | CC BY 4.0 | ArthurVanneste | black VHS-C camcorder: the filmer's |
| A | `couch_old` | 936 | 1024 | 2.10 x 0.90 x 0.80 | CC BY 4.0 | OliverTriplett | torn leather couch |
| A | `folding_chairs_rusty` | 6,370 | 1024 | 1.70 x 1.24 x 0.80 | CC BY 4.0 | OliverTriplett | one open, a pile folded |
| A | `portable_cassette_player` | 13,307 | 1024 | 0.17 x 0.04 x 0.13 | CC0 | Mateusz Sadek | green walkman with tape |
| A | `toolbox_old` | 904 | 1024 | 0.45 x 0.18 x 0.16 | CC BY 4.0 | Mark-kon | red toolbox |
| A | `vintage_video_camera` | 18,682 | 1024 | 0.07 x 0.13 x 0.14 | CC0 | James Ray Cock, Jenelle van Heerden | three-lens cine camera |
| B | `backpack_dark` | 1,664 | 1024 | 0.43 x 0.29 x 0.48 | CC BY 4.0 | shedmon | 1.7k tris |
| B | `cassette_player` | 4,830 | 1024 | 0.13 x 0.05 x 0.24 | CC0 | Oday Abuzaeed | upright recorder |
| B | `dirty_football` | 19,998 | 1024 | 0.22 x 0.22 x 0.22 | CC0 | Rohit Seervi | leather ball, 20k tris |
| B | `milk_crate` | 8,726 | none | 0.32 x 0.31 x 0.28 | CC BY 4.0 | Fairyflosslord7 | white, no textures |

## Litter (3)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `beer_can` | 900 | 512 | 0.06 x 0.06 x 0.12 | CC BY 4.0 | illusive_skarwing | made-up brand |
| A | `glass_bottle` | 4,000 | 1024 | 0.08 x 0.08 x 0.33 | CC BY 4.0 | topfrank2013 | swing-top bottle |
| B | `glass_bottles_old` | 17,004 | 1024 | 0.87 x 1.05 x 0.38 | CC BY 4.0 | FrodoUndead | flagons and bottles, one printed label |

## Trees (4)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `bistro_linde_tree` | 45,540 | 2048 | 10.53 x 13.81 x 11.74 | CC BY 4.0 | Amazon Lumberyard | golden lime tree, 45k tris: the hero tree |
| A | `oak_trees` | 14,475 | 1024 | 8.68 x 9.15 x 9.00 | CC BY 4.0 | bumstrum | thin yellowing trees, 14k tris: saplings and middle distance |
| B | `oak_tree_full` | 106,832 | 1024 | 6.98 x 8.09 x 11.00 | CC BY 4.0 | BazukaliKartal | green, 107k tris: retint leaves to ochre and decimate |
| B | `poplar_tree` | 5,762 | 1024 | 3.78 x 4.25 x 15.00 | CC BY 4.0 | evseevdaniil0011 | yellow-green column, 6k tris: far bank |

## Plants, grass, leaves, dead wood (22)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `autumn_leaves_loose` | 112 | 1024 | 0.49 x 0.70 x 0.03 | CC BY 4.0 | RBG_illustrations | eleven single leaves, 112 tris: particles and scatter |
| A | `dry_branches_medium_01` | 16,803 | 1024 | 1.06 x 1.30 x 0.34 | CC0 | Rico Cilliers | fallen branches |
| A | `fern_02` | 6,232 | 1024 | 1.97 x 1.72 x 0.43 | CC0 | Rob Tuytel, Rico Cilliers | broad fern clumps |
| A | `grass_dry_patches` | 1,910 | 1024 | 1.96 x 2.02 x 0.50 | CC BY 4.0 | bumstrum | ochre patches |
| A | `grass_medium_02` | 7,842 | 1024 | 1.31 x 0.43 x 0.41 | CC0 | Rico Cilliers | five thin tufts |
| A | `grass_tufts_dry` | 472 | 1024 | 0.93 x 1.06 x 0.60 | CC BY 4.0 | marblesstudio | tall pale tufts |
| A | `ivy_hanging` | 1,044 | 1024 | 1.70 x 0.58 x 2.00 | CC BY 4.0 | dangry | 2 m hanging ivy sheet, 1k tris; use scissor instead of BLEND |
| A | `nettle_plant` | 31,304 | 1024 | 1.08 x 0.10 x 0.22 | CC0 | Rob Tuytel, Rico Cilliers | nettles, 0.2 m, 31k tris for the row: decimate |
| A | `shrub_02` | 27,254 | 1024 | 6.57 x 2.54 x 2.55 | CC0 | Rico Cilliers | bare autumn shrubs, 2.5 m |
| A | `shrub_04` | 27,327 | 1024 | 0.58 x 0.15 x 0.22 | CC0 | Rico Cilliers | small grey-green sprigs, 0.2 m tall, 27k tris: decimate |
| A | `weed_plant_02` | 11,116 | 1024 | 2.12 x 0.29 x 0.07 | CC0 | Rob Tuytel, Rico Cilliers | flat weeds for cracks |
| B | `autumn_leaf_pile_scan` | 29,996 | 1024 | 2.59 x 2.60 x 0.38 | CC BY 4.0 | crazy4creativity | raked pile on a disc of grass: sink it |
| B | `dandelion_01` | 54,764 | 1024 | 4.21 x 0.26 x 0.17 | CC0 | Rob Tuytel, Rico Cilliers | small rosettes, 55k tris: decimate |
| B | `dead_tree_trunk` | 101,802 | 1024 | 3.05 x 0.28 x 0.29 | CC0 | Rob Tuytel | 102k tris: decimate; driftwood |
| B | `dead_tree_trunk_02` | 83,128 | 1024 | 4.05 x 1.06 x 1.05 | CC0 | Jenelle van Heerden, Rico Cilliers | 83k tris: decimate; driftwood |
| B | `grass_medium_01` | 24,730 | 1024 | 5.61 x 0.33 x 0.34 | CC0 | Rob Tuytel, Rico Cilliers | sparse tufts, 25k tris |
| B | `shrub_01` | 156,012 | 1024 | 2.59 x 0.22 x 0.40 | CC0 | Rico Cilliers | 156k tris: decimate hard |
| B | `shrub_03` | 8,287 | 1024 | 1.37 x 0.15 x 0.40 | CC0 | Rico Cilliers | seed heads |
| B | `shrub_sorrel_01` | 3,319 | 1024 | 0.35 x 0.15 x 0.06 | CC0 | Rico Cilliers | clover-like, flowers: spring look |
| B | `tree_stump_01` | 41,046 | 1024 | 1.43 x 1.59 x 0.57 | CC0 | Rob Tuytel | mossy stump in litter |
| B | `tree_stump_02` | 62,345 | 1024 | 1.52 x 1.39 x 0.52 | CC0 | Rob Tuytel | stump in litter |
| C | `periwinkle_plant` | 34,350 | 1024 | 1.24 x 0.32 x 0.41 | CC0 | Amal Kumar | pink flowers: wrong season |

## Rocks (6)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| A | `rock_moss_set_01` | 63,127 | 2048 | 8.01 x 6.95 x 1.77 | CC0 | Kless Gyzen | six mossy brown rocks: river edge |
| A | `rock_moss_set_02` | 57,647 | 2048 | 8.28 x 3.41 x 1.37 | CC0 | Kless Gyzen | eight grey rocks: spillway |
| B | `boulder_01` | 66,122 | 2048 | 1.27 x 1.83 x 1.00 | CC0 | Rico Cilliers | pale boulder, 66k tris |
| B | `rock_09` | 12,416 | 1024 | 0.07 x 0.14 x 0.03 | CC0 | Jenelle van Heerden | slate flake, hand size |
| B | `stone_01` | 53,520 | 1024 | 0.15 x 0.09 x 0.07 | CC0 | Dario Barresi, Rico Cilliers | red pebble, 53k tris: decimate |
| C | `rock_07` | 14,844 | 1024 | 0.17 x 0.32 x 0.14 | CC0 | Jenelle van Heerden | wet purple stone, hand size |

## Backdrop (1)

| Rank | Name | Triangles | Texture px | Size m | Licence | Author | Verdict after looking |
|---|---|---|---|---|---|---|---|
| B | `industrial_building` | 67,127 | 1024 | 8.42 x 25.02 x 11.00 | CC BY 4.0 | gazdahrco | three-bay brick works, 67k tris: across the river |

## What is missing

- Trees are thin: one convincing autumn tree (`bistro_linde_tree`), one sparse turning oak group, one green oak that needs an ochre retint, one poplar. No bare or half-bare maple, birch or plane, no true saplings. Leaf atlases and bark are in `assets_src/textures`, so more can be grown in Blender from those.
- The station's own machinery is only partly there: no turbine casing or alternator, no sluice gate and rack, no control desk. They have to be modelled, dressed with the valves, gauges, handwheels and pipes above.
- No railway signal, buffer stop or bridge bearing; the viaduct itself has to be modelled, with `girder_kit_rusty` for the detail.
- Street drain grates: only round covers (`water_manhole_cover`, `sewer_cover_scan`, plus manhole decals). Flat grates are better made from `MetalWalkway010`.
- Insulators: one plain pin type.
- Wild plants in cracks are Poly Haven plants only; most are spring green, so shift their hue.

## Watch out for

- Heavy ones must be decimated before use: `modular_electricity_poles` 200k, `modular_factory_facade` 175k, `shrub_01` 156k, `oak_tree_full` 107k, `dead_tree_trunk` 102k, `modular_pipes` 95k, `modular_chainlink_fence` 89k, `fire_hydrant` 86k. Most of these are kits: take single pieces.
- Transparent materials arrive as BLEND in `modular_chainlink_fence`, `fence_panel_soviet`, `grass_tufts_dry`, `grass_dry_patches`, `grass_medium_01`, `ivy_hanging` and `poplar_tree`. Set them to alpha scissor or hash in Godot, or they will sort wrongly and skip the depth prepass.
- Marks to paint out: small tags on `dumpster_dark`, the name on `gauge_pressure`, the brand on `plastic_crate_01`, the mark on `propane_tank`, the Polish plate on `switchboard`, the label on one flagon in `glass_bottles_old`, the letters on `lifebuoy`.
- Ground attached: `concrete_kerb_scan`, `brick_stack_scan`, `sewer_cover_scan`, `traffic_cones_worn`, `factory_tank_rusted`, `steam_engine_1912_scan`, `autumn_leaf_pile_scan`, both tree stumps.
- No texture at all: `insulator_porcelain`, `milk_crate`, `shopping_cart`.

## Looked at and rejected

| Model | Why |
|---|---|
| WetFloorSign_01 | indoor sign |
| bark_debris_01 | 193k triangles for four bark pieces |
| birch_tree | stylised |
| birch_trees_set | low-resolution, saturated green cards |
| bistro_hedge_ball | clipped topiary ball |
| concrete_block_scan | scanned ground skirt attached |
| fusebox_a | marker-pen tag on the door |
| gas_meter_scan | wall chunk fused to it |
| grass_bermuda_01 | Poly Haven; the blades are exported opaque with no alpha and render as dark lumps |
| ivy_patch | leaf cards lost their alpha |
| jersey_barrier_chipped | carries a police mark |
| machinery_old | grain-mill machine, wrong trade |
| maple_tree | leaf cards lost their alpha |
| mill_sluice_gear_scan | two ragged ground slabs |
| moss_01 | dark shards without alpha at game size |
| planter_concrete_scan | ragged ground skirt |
| weeds_and_grass | sparse plain blades |
