# Textures

129 PBR sets kept in `assets_src/textures/<slot>__<asset>/` (2.05 GB; 6 at 4K, the rest 2K or the largest size offered). Every set is CC0 1.0: 48 straight from Poly Haven, 80 from ambientCG, 1 combined from two sources.
22 of them were recoloured or cut from those scans by scripts in `tools/assets/` (`retint_paint.py`, `retint_sets.py`, `make_decals.py`); the manifest names the original.
Rank A means use it, B second choice or variation, C only for a special case. The ranking was made after looking at the sheets below and at 29 of the sets rendered in Blender under the chosen low-sun HDRI (`asset_sheets/tex_00_heroes_low_sun.jpg`).
Normal maps are OpenGL (Y up), which is what Godot wants. "Tile" is the width of one repeat in metres; a dash means the library does not publish it, so measure it against a known object.
Rebuild this file: `.venv/bin/python -I tools/assets/make_asset_docs.py textures`. Refetch any set: `tools/assets/get_textures.py`. The verdicts live in `tools/assets/tex_verdict.py`.

## Picks in one table
| Slot | A | B |
|---|---|---|
| Brick paving, running bond | PavingStones152_red, PavingStones123_muted | brick_pavement_04 |
| Brick paving, herringbone | PavingStones114_muted | herringbone_brick_03 |
| Hexagonal pavers | PavingStones130_grey | hexagonal_concrete_paving |
| Granite slab and kerb | Granite002B_grey | granite_tile |
| Smooth trowelled concrete | concrete_floor_worn_001_light | brushed_concrete_grey |
| Old cracked slab | cracked_concrete_02_grey |  |
| Asphalt, worn | asphalt_02 | Asphalt031 |
| Asphalt, patched | Asphalt021 |  |
| Mosaic and terrazzo floor | Terrazzo005 | Tiles128B |
| Sandstone, rusticated blocks | large_sandstone_blocks_01_grey | medieval_blocks_03 |
| Board-marked concrete | concrete_layers_02 | Concrete031 |
| Rough cast concrete, stained | concrete_layers | concrete_wall_006 |
| White-painted concrete, chipped | peeling_painted_wall_white | PaintedPlaster006 |
| Plaster and painted brick | painted_worn_brick | whitewashed_brick |
| Red-brown brick wall | red_brick_03 | factory_brick |
| Buff brick wall | Bricks105 | Bricks093 |
| Glazed wall tile, cream and green | Tiles032, Tiles010 | long_white_tiles |
| Painted steel, viaduct brown | PaintedMetal010_brown, PaintedMetal014_brown |  |
| Painted steel, dark green | PaintedMetal010_green | green_metal_rust |
| Painted steel, black | PaintedMetal010_black | PaintedMetal014_black |
| Rusty steel | rusty_metal_05 |  |
| Galvanised steel | Metal037 | Metal062C |
| Steel plate | MetalPlates013 | metal_plate_02 |
| Diamond plate | DiamondPlate009 |  |
| Walkway grating (alpha) | MetalWalkway010 |  |
| Corrugated sheet | worn_corrugated_iron | rusty_corrugated_iron |
| Copper and verdigris | Metal058B | Metal058C |
| Wrought iron | Metal046B |  |
| Slate roof | grey_roof_tiles_02 |  |
| Weathered planks | weathered_planks | weathered_brown_planks |
| Plywood | plywood |  |
| Chain-link (alpha) | Fence006 |  |
| Tree bark | bark_willow_02 | bark_platanus |
| Gravel | gravel_floor_02 | gravel_stones |
| Dry silt, drained basin | mud_cracked_dry_riverbed_002 | dry_ground_01 |
| Grass | leafy_grass | withered_grass |
| Autumn leaf litter | leaves_forest_ground, forest_floor | ScatteredLeaves009, dry_decay_leaves |
| Moss | Moss002 |  |
| Autumn leaf atlases | LeafSet028, LeafSet030 | LeafSet027, LeafSet021, LeafSet008 |
| Green leaf atlases | LeafSet025 | LeafSet016 |
| Ivy leaves | LeafSet017 | LeafSet029 |
| Grass blades | Foliage001 | Foliage006 |
| Cardboard pieces | CardboardSet001 |  |
| Cracks | cracks_asphalt | cracks_concrete |
| Tar lines | tar_lines |  |
| Paint peel | paint_chips |  |
| Rust streaks | rust_streaks_a | rust_streaks_b |
| Water leaks | Leaking003, Leaking006 | Leaking001, Leaking010A |
| Dirt and splash bands | Leaking008 | Leaking009 |
| Scuffs | scuffs_wheel |  |
| Asphalt damage and patches | AsphaltDamageSet001, AsphaltDamageSet002 | AsphaltDamage001 |
| Manhole covers | ManholeCover008, ManholeCover009 | ManholeCover005, ManholeCover011 |
| Worn road paint | RoadLines020C, RoadLines022C | RoadLines027C |
| Tape | Tape004, Tape006 |  |
| Gum | ChewingGum001 |  |
| Paving edge | none | PavingEdge002 |
| Puddles | SurfaceImperfections008 |  |
| Dust | SurfaceImperfections014 |  |
| Drips | SurfaceImperfections010 |  |
| Streaks | SurfaceImperfections003 |  |
| Water spots | SurfaceImperfections002 |  |
| Splatter | SurfaceImperfections012 |  |
| Scratches | Scratches002 | Scratches001 |
| Smears | Smear007 |  |

## Ground

Sheet: `research/asset_sheets/tex_01_paving.jpg, tex_03_brick_tile_roads.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Brick paving, running bond | A | `brick_paving_running__PavingStones152_red` | 4k | 1.3 | albedo ao height normal roughness | main plaza brick: red-brown running bond, sandy joints, worn arrises; closest to refs 01, 02, 07 |
|  | A | `brick_paving_running__PavingStones123_muted` | 4k | 2.0 | albedo ao height normal roughness | older, less even brick for banks and edges; tile size not published, 2 m looks right |
|  | B | `brick_paving_running__brick_pavement_04` | 2k | 2.0 | albedo ao height normal roughness | dark purple-brown; shade, wet ground, gutters |
|  | C | `brick_paving_running__brick_floor_02` | 2k | 1.87 | albedo ao height normal roughness | dark brown, flat; indoor floor of the turbine hall |
| Brick paving, herringbone | A | `brick_paving_herringbone__PavingStones114_muted` | 4k | 1.6 | albedo ao height normal roughness | worn herringbone in the same muted red-brown |
|  | B | `brick_paving_herringbone__herringbone_brick_03` | 2k | 1.98 | albedo ao height normal roughness | crisper, warmer |
| Hexagonal pavers | A | `hex_pavers__PavingStones130_grey` | 2k | 2.3 | albedo ao height normal roughness | grey-buff hexes as in ref 01 |
|  | B | `hex_pavers__hexagonal_concrete_paving` | 2k | 1.6 | albedo ao height normal roughness | bigger weathered concrete hexes |
| Granite slab and kerb | A | `granite_slab_kerb__Granite002B_grey` | 2k | 1.0 | albedo height normal roughness | flamed mid-grey with no joints (procedural source, reads true at kerb size); cut the joints in the mesh |
|  | B | `granite_slab_kerb__granite_tile` | 2k | 2.3 | albedo ao height normal roughness | scan, dark, nearly slate; darker steps and plinth caps |
| Smooth trowelled concrete | A | `concrete_trowelled__concrete_floor_worn_001_light` | 4k | 3.0 | albedo ao height normal roughness | scuffed smooth floor at skatepark grey (refs 04, 08) |
|  | B | `concrete_trowelled__brushed_concrete_grey` | 4k | 2.5 | albedo ao height normal roughness | trowel swirls; set normal strength about 0.5 |
| Old cracked slab | A | `concrete_cracked_slab__cracked_concrete_02_grey` | 4k | 2.23 | albedo ao height normal roughness | old slab with hairline cracks |
|  | C | `concrete_cracked_slab__damaged_concrete_floor_02` | 2k | 3.5 | albedo ao height normal roughness | pitted; reads brown as mud in low sun, desaturate before use |
| Asphalt, worn | A | `asphalt_worn__asphalt_02` | 2k | 3.0 | albedo ao height normal roughness | grey, long natural cracks |
|  | B | `asphalt_worn__Asphalt031` | 2k | - | albedo ao height normal roughness | pale worn aggregate |
| Asphalt, patched | A | `asphalt_patched__Asphalt021` | 2k | 1.85 | albedo ao height normal roughness | alligator cracking; lay AsphaltDamage decals and tar_lines over asphalt_02 for patches |
| Mosaic and terrazzo floor | A | `floor_mosaic_terrazzo__Terrazzo005` | 2k | 1.0 | albedo height normal roughness | grey-white terrazzo |
|  | B | `floor_mosaic_terrazzo__Tiles128B` | 2k | - | albedo ao height normal roughness | white hexagon mosaic, 1930s entrance |

## Walls

Sheet: `research/asset_sheets/tex_02_concrete_stone_walls.jpg, tex_03_brick_tile_roads.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Sandstone, rusticated blocks | A | `stone_rusticated__large_sandstone_blocks_01_grey` | 2k | 3.0 | albedo ao height normal roughness | grey-buff ashlar with deep joints, ref 01's arches |
|  | B | `stone_rusticated__medieval_blocks_03` | 2k | 2.0 | albedo ao height normal roughness | rough pitch-faced blocks, warmer; river wall, old footing |
| Board-marked concrete | A | `concrete_board_marked__concrete_layers_02` | 2k | 2.0 | albedo ao height normal roughness | true shutter-board relief; holds up in raking sun |
|  | B | `concrete_board_marked__Concrete031` | 2k | - | albedo ao height normal roughness | procedural planks, cleaner |
| Rough cast concrete, stained | A | `concrete_rough_stained__concrete_layers` | 2k | 1.55 | albedo ao height normal roughness | pour lines and drips |
|  | B | `concrete_rough_stained__concrete_wall_006` | 2k | 2.0 | albedo ao height normal roughness | rust streaks from tie holes |
| White-painted concrete, chipped | A | `concrete_white_painted__peeling_painted_wall_white` | 2k | 1.8 | albedo ao height normal roughness | dirty white paint chipped to grey concrete: the viaduct plinths of ref 02 |
|  | B | `concrete_white_painted__PaintedPlaster006` | 2k | - | albedo ao height normal roughness | white paint off plaster; indoor walls |
| Plaster and painted brick | A | `plaster_painted_brick__painted_worn_brick` | 2k | 1.8 | albedo ao height normal roughness | cream paint wearing off brick; yellow in low sun, take saturation down about 30 percent |
|  | B | `plaster_painted_brick__whitewashed_brick` | 2k | 2.0 | albedo ao height normal roughness | thin whitewash |
|  | C | `plaster_painted_brick__damaged_plaster` | 2k | 1.85 | albedo ao height normal roughness | plaster fallen off brick; patches only, repeats badly |
| Red-brown brick wall | A | `brick_wall_red__red_brick_03` | 2k | 1.0 | albedo ao height normal roughness | dark red, old mortar; turbine hall. 1 m tile: break it up with a second layer |
|  | B | `brick_wall_red__factory_brick` | 2k | 1.5 | albedo ao height normal roughness | reads buff-orange in low sun; pull saturation down about 25 percent |
| Buff brick wall | A | `brick_wall_buff__Bricks105` | 2k | 2.4 | albedo ao height normal roughness | buff, 2.4 m wide |
|  | B | `brick_wall_buff__Bricks093` | 2k | 2.1 | albedo ao height normal roughness | paler |
| Glazed wall tile, cream and green | A | `tile_glazed_wall__Tiles032` | 2k | - | albedo height normal roughness | bottle green glaze |
|  | A | `tile_glazed_wall__Tiles010` | 2k | 0.6 | albedo ao height normal roughness | cream running bond; shows too large by default, tile at about 0.6 m and tint cream |
|  | B | `tile_glazed_wall__long_white_tiles` | 2k | 1.27 | albedo ao height normal roughness | long white tiles |
|  | C | `tile_glazed_wall__Tiles133C` | 2k | - | albedo ao height normal roughness | white, broken: the damaged patches |

## Metal

Sheet: `research/asset_sheets/tex_04_metal.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Painted steel, viaduct brown | A | `metal_painted_brown__PaintedMetal010_brown` | 2k | 1.0 | albedo ao height metalness normal roughness | viaduct brown, few chips; keep the tile near 1 m or the chips look huge |
|  | A | `metal_painted_brown__PaintedMetal014_brown` | 2k | - | albedo ao height metalness normal roughness | same brown, heavy chipping; blend the two |
|  | C | `metal_painted_brown__Metal064` | 2k | - | albedo height metalness normal roughness | red oxide flaking to blue steel; strong orange in sun |
|  | C | `metal_painted_brown__rusty_metal_04` | 2k | 2.0 | albedo ao height metalness normal roughness | brown-red, mostly rust |
| Painted steel, dark green | A | `metal_painted_green__PaintedMetal010_green` | 2k | - | albedo ao height metalness normal roughness | dark municipal green |
|  | B | `metal_painted_green__green_metal_rust` | 2k | 1.0 | albedo ao height normal roughness | green over rust, brighter |
| Painted steel, black | A | `metal_painted_black__PaintedMetal010_black` | 2k | - | albedo ao height metalness normal roughness | railings, few chips |
|  | B | `metal_painted_black__PaintedMetal014_black` | 2k | - | albedo ao height metalness normal roughness | heavy chipping |
| Recolour source | C | `metal_painted_donor__PaintedMetal010` | 2k | - | albedo ao height metalness normal roughness | source of the recolours; run retint_paint.py for any other colour |
|  | C | `metal_painted_donor__PaintedMetal014` | 2k | - | albedo ao height metalness normal roughness | source of the recolours |
| Rusty steel | A | `metal_rusty__rusty_metal_05` | 2k | 1.25 | albedo ao height normal roughness | even brown rust; penstocks |
| Galvanised steel | A | `metal_galvanised__Metal037` | 2k | - | albedo height metalness normal roughness | dull zinc with spangle |
|  | B | `metal_galvanised__Metal062C` | 2k | - | albedo height metalness normal roughness | worn grey steel with rust specks; skate rails |
| Steel plate | A | `metal_riveted_plate__MetalPlates013` | 2k | 1.6 | albedo ao height metalness normal roughness | lapped plates, blue-grey and rust; the rivet heads are not visible, model them |
|  | B | `metal_riveted_plate__metal_plate_02` | 2k | 2.0 | albedo ao height metalness normal roughness | brown plain plate |
| Diamond plate | A | `metal_diamond_plate__DiamondPlate009` | 2k | - | albedo ao height metalness normal roughness | worn diamond plate |
| Walkway grating (alpha) | A | `metal_walkway_grating__MetalWalkway010` | 2k |  | albedo height metalness normal opacity roughness | grid walkway with opacity |
| Corrugated sheet | A | `metal_corrugated__worn_corrugated_iron` | 2k | 1.8 | albedo ao height normal roughness | worn sheet |
|  | B | `metal_corrugated__rusty_corrugated_iron` | 2k | 2.0 | albedo ao height normal roughness | rusted |
| Copper and verdigris | A | `metal_verdigris__Metal058B` | 2k | - | albedo height metalness normal roughness | copper turning green |
|  | B | `metal_verdigris__Metal058C` | 2k | - | albedo height metalness normal roughness | full patina |
| Wrought iron | A | `metal_wrought_iron__Metal046B` | 2k | - | albedo height metalness normal roughness | blackened iron |

## Roof, wood, fence, bark

Sheet: `research/asset_sheets/tex_05_roof_wood_fence.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Slate roof | A | `roof_slate__grey_roof_tiles_02` | 2k | 1.5 | albedo ao height normal roughness | slate |
|  | C | `roof_slate__roof_slates_02` | 2k | 3.0 | albedo ao height normal roughness | reads as weathered wood shingle |
| Weathered planks | A | `wood_weathered__weathered_planks` | 2k | 2.0 | albedo ao height normal roughness | dark weathered planks with nail heads |
|  | B | `wood_weathered__weathered_brown_planks` | 2k | 1.8 | albedo ao height normal roughness | brown planks |
| Plywood | A | `wood_plywood__plywood` | 2k | 0.5 | albedo ao height normal roughness | clean; add scuffs_wheel and dirt, rotate every sheet |
| Chain-link (alpha) | A | `fence_chainlink__Fence006` | 2k |  | albedo height metalness normal opacity roughness | chain-link with opacity; the wire is 3 to 4 px wide, so it needs alpha-to-coverage or it breaks into dots far away |
|  | C | `fence_chainlink__Fence003` | 2k |  | albedo height metalness normal opacity roughness | second mesh, thinner still |
| Tree bark | A | `bark__bark_willow_02` | 2k | 2.15 | albedo ao height normal roughness | deep ridges as in ref 07 |
|  | B | `bark__bark_platanus` | 2k | 1.5 | albedo ao height normal roughness | plane tree plates |

## Natural ground

Sheet: `research/asset_sheets/tex_06_natural_ground.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Gravel | A | `ground_gravel__gravel_floor_02` | 2k | 2.0 | albedo ao height normal roughness | pale gravel |
|  | B | `ground_gravel__gravel_stones` | 2k | 2.0 | albedo ao height normal roughness | dark stones; track ballast |
| Dry silt, drained basin | A | `ground_mud_dry__mud_cracked_dry_riverbed_002` | 2k | 2.0 | albedo ao height normal roughness | cracked silt of the drained basin |
|  | B | `ground_mud_dry__dry_ground_01` | 2k | 4.0 | albedo ao height normal roughness | paler, finer, less repeat |
| Grass | A | `ground_grass__leafy_grass` | 2k | 2.0 | albedo ao height normal opacity roughness | rough grass with leaves |
|  | B | `ground_grass__withered_grass` | 2k | 2.0 | albedo ao height normal roughness | dry, sandy |
| Autumn leaf litter | A | `ground_leaf_litter__leaves_forest_ground` | 2k | 1.26 | albedo ao height normal roughness | orange and yellow litter |
|  | A | `ground_leaf_litter__forest_floor` | 2k | 2.14 | albedo ao height normal roughness | bare soil with scattered leaves; blend from grass to litter |
|  | B | `ground_leaf_litter__ScatteredLeaves009` | 2k | 1.7 | albedo ao height normal roughness | brown-orange cover |
|  | B | `ground_leaf_litter__dry_decay_leaves` | 2k | 2.0 | albedo ao height normal roughness | decayed brown; gutters, corners |
| Moss | A | `moss__Moss002` | 2k | 0.4 | albedo ao height normal roughness | even moss (procedural); tile at about 0.4 m and take the saturation down |

## Leaves and grass with alpha

Sheet: `research/asset_sheets/tex_07_leaves_grass_alpha.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Autumn leaf atlases | A | `leaf_atlas_autumn__LeafSet028` | 2k |  | albedo height normal opacity roughness scattering | maple, orange to brown |
|  | A | `leaf_atlas_autumn__LeafSet030` | 2k |  | albedo height normal opacity roughness scattering | oak, brown |
|  | B | `leaf_atlas_autumn__LeafSet027` | 2k |  | albedo height normal opacity roughness scattering | maple turning |
|  | B | `leaf_atlas_autumn__LeafSet021` | 2k |  | albedo height normal opacity roughness | small yellow-brown |
|  | B | `leaf_atlas_autumn__LeafSet008` | 2k |  | albedo height normal opacity roughness | brown and yellow elm-like leaves; ground scatter |
|  | C | `leaf_atlas_autumn__LeafSet015` | 2k |  | albedo height normal opacity roughness | copper beech; a few accents |
| Green leaf atlases | A | `leaf_atlas_green__LeafSet025` | 2k |  | albedo height normal opacity roughness scattering | cranesbill leaf: weeds in joints |
|  | B | `leaf_atlas_green__LeafSet016` | 2k |  | albedo height normal opacity roughness | oak, green |
| Ivy leaves | A | `leaf_ivy__LeafSet017` | 2k |  | albedo height normal opacity roughness | dark ivy with pale veins |
|  | B | `leaf_ivy__LeafSet029` | 2k |  | albedo height normal opacity roughness scattering | bright ivy, two turning leaves; darken |
| Grass blades | A | `grass_blades__Foliage001` | 2k |  | albedo height normal opacity roughness | blades |
|  | B | `grass_blades__Foliage006` | 2k |  | albedo height normal opacity roughness | seeded blades |
| Cardboard pieces | A | `cardboard_set__CardboardSet001` | 2k |  | albedo ao height normal opacity roughness | torn pieces with alpha |

## Decals with alpha

Sheet: `research/asset_sheets/tex_08_decals_alpha.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Cracks | A | `decal_cracks__cracks_asphalt` | 2k | 3.0 | albedo normal opacity roughness | real crack network with alpha, scan normals |
|  | B | `decal_cracks__cracks_concrete` | 2k | 2.2 | albedo normal opacity roughness | thin, sparse |
| Tar lines | A | `decal_tar__tar_lines` | 2k | 3.0 | albedo normal opacity roughness | poured sealant following those cracks |
| Paint peel | A | `decal_paint_chips__paint_chips` | 2k | 1.8 | albedo normal opacity roughness | holes in paint; any painted wall |
| Rust streaks | A | `decal_rust_streaks__rust_streaks_a` | 2k |  | albedo opacity roughness | wide run-down |
|  | B | `decal_rust_streaks__rust_streaks_b` | 2k |  | albedo opacity roughness | single run-down, ragged sides; keep it small |
| Water leaks | A | `decal_leaks__Leaking003` | 2k |  | albedo height normal opacity roughness | dirt run-down |
|  | A | `decal_leaks__Leaking006` | 2k |  | albedo height normal opacity roughness | brown leak, photo, 512 px source; small only |
|  | B | `decal_leaks__Leaking001` | 2k |  | albedo height normal opacity roughness | run-down |
|  | B | `decal_leaks__Leaking010A` | 2k |  | albedo ao height normal opacity roughness | one thin streak |
| Dirt and splash bands | A | `decal_dirt_band__Leaking008` | 2k |  | albedo height normal opacity roughness | splash band, wall feet |
|  | B | `decal_dirt_band__Leaking009` | 2k |  | albedo height normal opacity roughness | second band |
| Scuffs | A | `decal_scuffs__scuffs_wheel` | 2k | 1.5 | albedo opacity roughness | wheel and board scuffs |
| Asphalt damage and patches | A | `decal_asphalt_damage__AsphaltDamageSet001` | 2k |  | albedo height normal opacity roughness | crack patches |
|  | A | `decal_asphalt_damage__AsphaltDamageSet002` | 2k |  | albedo ao height normal opacity roughness | potholes |
|  | B | `decal_asphalt_damage__AsphaltDamage001` | 2k |  | albedo height normal opacity roughness | square repair patch |
| Manhole covers | A | `decal_manhole__ManholeCover008` | 2k | 0.9 | albedo ao height metalness normal opacity roughness | round |
|  | A | `decal_manhole__ManholeCover009` | 2k |  | albedo ao height metalness normal opacity roughness | round |
|  | B | `decal_manhole__ManholeCover005` | 2k | 0.8 | albedo ao height metalness normal opacity roughness | perforated round |
|  | B | `decal_manhole__ManholeCover011` | 2k | 0.9 | albedo ao height metalness normal opacity roughness | square in frame |
| Worn road paint | A | `decal_road_paint__RoadLines020C` | 2k |  | albedo ao height normal opacity roughness | worn stripes; yellow, desaturate for white |
|  | A | `decal_road_paint__RoadLines022C` | 2k |  | albedo ao height normal opacity roughness | worn hatching |
|  | B | `decal_road_paint__RoadLines027C` | 2k |  | albedo ao height normal opacity roughness | lane lines |
| Tape | A | `decal_tape__Tape004` | 2k |  | albedo height normal opacity roughness | brown tape |
|  | A | `decal_tape__Tape006` | 2k |  | albedo height normal opacity roughness | grey tape |
| Gum | A | `decal_gum__ChewingGum001` | 2k |  | albedo ao height normal opacity roughness | gum spots |
| Paving edge | B | `decal_paving_edge__PavingEdge002` | 2k |  | albedo height normal opacity roughness | stone edge strip |

## Masks (grey, for wear and wetness)

Sheet: `research/asset_sheets/tex_09_imperfection_masks.jpg`

| Slot | Rank | Folder | Res | Tile m | Maps | Verdict after looking |
|---|---|---|---|---|---|---|
| Puddles | A | `imperfection_puddle__SurfaceImperfections008` | 2k |  | albedo normal opacity | cloud mask: puddle and damp blend |
| Dust | A | `imperfection_dust__SurfaceImperfections014` | 2k |  | albedo height normal opacity roughness | dust and grime: window panes, roughness breakup |
| Drips | A | `imperfection_drips__SurfaceImperfections010` | 2k |  | albedo normal opacity | drips |
| Streaks | A | `imperfection_streaks__SurfaceImperfections003` | 2k |  | albedo normal opacity | vertical streaks |
| Water spots | A | `imperfection_water_spots__SurfaceImperfections002` | 2k |  | albedo normal opacity | water spots: window panes |
| Splatter | A | `imperfection_splatter__SurfaceImperfections012` | 2k |  | albedo normal opacity | splatter, droppings |
| Scratches | A | `imperfection_scratches__Scratches002` | 2k |  | albedo normal opacity | curved: decks, ledges |
|  | B | `imperfection_scratches__Scratches001` | 2k |  | albedo normal opacity | straight: coping |
| Smears | A | `imperfection_smear__Smear007` | 2k |  | albedo normal opacity | wax and paint smear |

## What is missing

- Dusty old window glass: no CC0 scan found. Use plain glass with `imperfection_dust`, `imperfection_water_spots` and `imperfection_streaks` in roughness and opacity.
- Riveted plate with visible rivet heads: `MetalPlates013` shows the laps only. Model the rivets or use `girder_kit_rusty` from the models.
- Asphalt patches as one base set: use `asphalt_02` with `AsphaltDamageSet001/002`, `tar_lines` and `cracks_asphalt` as decals.
- White road paint: the three road-line sets are yellow. Take the saturation to zero for white.
- Plane-tree leaf atlas: none. Maple and oak atlases are there, and `bark_platanus` for the trunk.
- Mosaic with a 1930s pattern: only a plain hexagon mosaic (`Tiles128B`) and terrazzo.
- Flamed granite with joints: `Granite002B_grey` is procedural and has none; cut them in the mesh.
- Chain-link: the wire is 3 to 4 pixels wide in the 2K map, so it needs alpha-to-coverage, or the modelled fence.

## Looked at and rejected

| Set | Why |
|---|---|
| asphalt_patched__Road008C (ambientCG) | yellow dashes baked in |
| brick_paving_herringbone__PavingStones114 (ambientCG) | replaced by PavingStones114_muted (too orange) |
| brick_paving_running__PavingStones092 (ambientCG) | pink-grey |
| brick_paving_running__PavingStones123 (ambientCG) | replaced by PavingStones123_muted (too orange) |
| brick_paving_running__PavingStones129 (ambientCG) | white joints read as a wall |
| brick_paving_running__PavingStones152 (ambientCG) | replaced by PavingStones152_red (buff bricks too pale) |
| brick_paving_running__short_bricks_floor (Poly Haven) | even, new-looking |
| brick_wall_red__Bricks101 (ambientCG) | too orange |
| concrete_cracked_slab__concrete_floor_damaged_01 (Poly Haven) | weaker than damaged_concrete_floor_02 |
| concrete_cracked_slab__cracked_concrete_02 (Poly Haven) | replaced by the _grey version (too dark and brown) |
| concrete_rough_stained__dirty_concrete (Poly Haven) | flat and brown in low sun |
| concrete_trowelled__Concrete034 (ambientCG) | pale, small tile |
| concrete_trowelled__brushed_concrete (Poly Haven) | replaced by the _grey version |
| concrete_trowelled__concrete_floor_worn_001 (Poly Haven) | replaced by the _light version |
| concrete_white_painted__PaintedPlaster017 (ambientCG) | too clean |
| concrete_white_painted__cracked_concrete_wall (Poly Haven) | 1 m repeat too obvious |
| concrete_white_painted__peeling_painted_wall (Poly Haven) | replaced by the _white version (red paint) |
| concrete_white_painted__worn_plaster_wall (Poly Haven) | weaker |
| decal_leaks__Leaking012B (ambientCG) | no alpha, mask only |
| decal_manhole__ManholeCover010 (ambientCG) | brick ring does not match |
| decal_road_paint__RoadLines030C (ambientCG) | arrow not needed |
| decal_tire_tracks__TireTracks001 (ambientCG) | mud tracks, no use here |
| floor_mosaic_terrazzo__terrazzo_tiles (Poly Haven) | warm domestic slabs |
| granite_slab_kerb__Granite002B (ambientCG) | replaced by the _grey version (too light) |
| granite_slab_kerb__Granite005B (ambientCG) | weaker than Granite002B_grey |
| granite_slab_kerb__granite_tile_03 (Poly Haven) | reddish |
| granite_slab_kerb__granite_tile_04 (Poly Haven) | does not read as granite |
| granite_slab_kerb__granular_concrete (Poly Haven) | does not read as granite |
| hex_pavers__PavingStones130 (ambientCG) | replaced by the _grey version (pink) |
| metal_diamond_plate__metal_plate (Poly Haven) | weaker |
| metal_painted_green__PaintedMetal006 (ambientCG) | too green |
| metal_rusty__rust_coarse_01 (Poly Haven) | weaker |
| moss__Moss001 (ambientCG) | weaker, 0.45 m repeat |
| stone_rusticated__large_sandstone_blocks_01 (Poly Haven) | replaced by the _grey version (too orange) |
| stone_rusticated__old_sandstone_02 (Poly Haven) | too orange |
