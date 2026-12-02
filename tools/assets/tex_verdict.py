#!/usr/bin/env python3
"""What was decided after looking at the sheets and the low-sun renders.  usage: tex_verdict.py apply | list
KEEP: slot -> ordered [(id, rank, tile metres, verdict)]  (A = use, B = second choice or variation, C = only for a special case)
REJECT: folder -> why.  `apply` deletes rejected folders (get_textures.py fetches them again), and writes rank/verdict/tile_m into each manifest."""
import json, os, shutil, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); T = ROOT + "/assets_src/textures/"
KEEP = {
 "brick_paving_running": [("PavingStones152_red", "A", 1.3, "main plaza brick: red-brown running bond, sandy joints, worn arrises; closest to refs 01, 02, 07"),
                          ("PavingStones123_muted", "A", 2.0, "older, less even brick for banks and edges; tile size not published, 2 m looks right"),
                          ("brick_pavement_04", "B", 2.0, "dark purple-brown; shade, wet ground, gutters"),
                          ("brick_floor_02", "C", 1.87, "dark brown, flat; indoor floor of the turbine hall")],
 "brick_paving_herringbone": [("PavingStones114_muted", "A", 1.6, "worn herringbone in the same muted red-brown"), ("herringbone_brick_03", "B", 1.98, "crisper, warmer")],
 "hex_pavers": [("PavingStones130_grey", "A", 2.3, "grey-buff hexes as in ref 01"), ("hexagonal_concrete_paving", "B", 1.6, "bigger weathered concrete hexes")],
 "granite_slab_kerb": [("Granite002B_grey", "A", 1.0, "flamed mid-grey with no joints (procedural source, reads true at kerb size); cut the joints in the mesh"), ("granite_tile", "B", 2.3, "scan, dark, nearly slate; darker steps and plinth caps")],
 "stone_rusticated": [("large_sandstone_blocks_01_grey", "A", 3.0, "grey-buff ashlar with deep joints, ref 01's arches"), ("medieval_blocks_03", "B", 2.0, "rough pitch-faced blocks, warmer; river wall, old footing")],
 "concrete_trowelled": [("concrete_floor_worn_001_light", "A", 3.0, "scuffed smooth floor at skatepark grey (refs 04, 08)"), ("brushed_concrete_grey", "B", 2.5, "trowel swirls; set normal strength about 0.5")],
 "concrete_cracked_slab": [("cracked_concrete_02_grey", "A", 2.23, "old slab with hairline cracks"), ("damaged_concrete_floor_02", "C", 3.5, "pitted; reads brown as mud in low sun, desaturate before use")],
 "concrete_board_marked": [("concrete_layers_02", "A", 2.0, "true shutter-board relief; holds up in raking sun"), ("Concrete031", "B", None, "procedural planks, cleaner")],
 "concrete_rough_stained": [("concrete_layers", "A", 1.55, "pour lines and drips"), ("concrete_wall_006", "B", 2.0, "rust streaks from tie holes")],
 "concrete_white_painted": [("peeling_painted_wall_white", "A", 1.8, "dirty white paint chipped to grey concrete: the viaduct plinths of ref 02"), ("PaintedPlaster006", "B", None, "white paint off plaster; indoor walls")],
 "plaster_painted_brick": [("painted_worn_brick", "A", 1.8, "cream paint wearing off brick; yellow in low sun, take saturation down about 30 percent"), ("whitewashed_brick", "B", 2.0, "thin whitewash"), ("damaged_plaster", "C", 1.85, "plaster fallen off brick; patches only, repeats badly")],
 "brick_wall_red": [("red_brick_03", "A", 1.0, "dark red, old mortar; turbine hall. 1 m tile: break it up with a second layer"), ("factory_brick", "B", 1.5, "reads buff-orange in low sun; pull saturation down about 25 percent")],
 "brick_wall_buff": [("Bricks105", "A", 2.4, "buff, 2.4 m wide"), ("Bricks093", "B", 2.1, "paler")],
 "tile_glazed_wall": [("Tiles032", "A", None, "bottle green glaze"), ("Tiles010", "A", 0.6, "cream running bond; shows too large by default, tile at about 0.6 m and tint cream"), ("long_white_tiles", "B", 1.27, "long white tiles"), ("Tiles133C", "C", None, "white, broken: the damaged patches")],
 "floor_mosaic_terrazzo": [("Terrazzo005", "A", 1.0, "grey-white terrazzo"), ("Tiles128B", "B", None, "white hexagon mosaic, 1930s entrance")],
 "asphalt_worn": [("asphalt_02", "A", 3.0, "grey, long natural cracks"), ("Asphalt031", "B", None, "pale worn aggregate")],
 "asphalt_patched": [("Asphalt021", "A", 1.85, "alligator cracking; lay AsphaltDamage decals and tar_lines over asphalt_02 for patches")],
 "metal_painted_brown": [("PaintedMetal010_brown", "A", 1.0, "viaduct brown, few chips; keep the tile near 1 m or the chips look huge"), ("PaintedMetal014_brown", "A", None, "same brown, heavy chipping; blend the two"), ("Metal064", "C", None, "red oxide flaking to blue steel; strong orange in sun"), ("rusty_metal_04", "C", 2.0, "brown-red, mostly rust")],
 "metal_painted_green": [("PaintedMetal010_green", "A", None, "dark municipal green"), ("green_metal_rust", "B", 1.0, "green over rust, brighter")],
 "metal_painted_black": [("PaintedMetal010_black", "A", None, "railings, few chips"), ("PaintedMetal014_black", "B", None, "heavy chipping")],
 "metal_painted_donor": [("PaintedMetal010", "C", None, "source of the recolours; run retint_paint.py for any other colour"), ("PaintedMetal014", "C", None, "source of the recolours")],
 "metal_rusty": [("rusty_metal_05", "A", 1.25, "even brown rust; penstocks")],
 "metal_galvanised": [("Metal037", "A", None, "dull zinc with spangle"), ("Metal062C", "B", None, "worn grey steel with rust specks; skate rails")],
 "metal_riveted_plate": [("MetalPlates013", "A", 1.6, "lapped plates, blue-grey and rust; the rivet heads are not visible, model them"), ("metal_plate_02", "B", 2.0, "brown plain plate")],
 "metal_diamond_plate": [("DiamondPlate009", "A", None, "worn diamond plate")],
 "metal_walkway_grating": [("MetalWalkway010", "A", None, "grid walkway with opacity")],
 "metal_corrugated": [("worn_corrugated_iron", "A", 1.8, "worn sheet"), ("rusty_corrugated_iron", "B", 2.0, "rusted")],
 "metal_verdigris": [("Metal058B", "A", None, "copper turning green"), ("Metal058C", "B", None, "full patina")],
 "metal_wrought_iron": [("Metal046B", "A", None, "blackened iron")],
 "roof_slate": [("grey_roof_tiles_02", "A", 1.5, "slate"), ("roof_slates_02", "C", 3.0, "reads as weathered wood shingle")],
 "wood_weathered": [("weathered_planks", "A", 2.0, "dark weathered planks with nail heads"), ("weathered_brown_planks", "B", 1.8, "brown planks")],
 "wood_plywood": [("plywood", "A", 0.5, "clean; add scuffs_wheel and dirt, rotate every sheet")],
 "fence_chainlink": [("Fence006", "A", None, "chain-link with opacity; the wire is 3 to 4 px wide, so it needs alpha-to-coverage or it breaks into dots far away"), ("Fence003", "C", None, "second mesh, thinner still")],
 "ground_gravel": [("gravel_floor_02", "A", 2.0, "pale gravel"), ("gravel_stones", "B", 2.0, "dark stones; track ballast")],
 "ground_mud_dry": [("mud_cracked_dry_riverbed_002", "A", 2.0, "cracked silt of the drained basin"), ("dry_ground_01", "B", 4.0, "paler, finer, less repeat")],
 "ground_grass": [("leafy_grass", "A", 2.0, "rough grass with leaves"), ("withered_grass", "B", 2.0, "dry, sandy")],
 "ground_leaf_litter": [("leaves_forest_ground", "A", 1.26, "orange and yellow litter"), ("forest_floor", "A", 2.14, "bare soil with scattered leaves; blend from grass to litter"), ("ScatteredLeaves009", "B", 1.7, "brown-orange cover"), ("dry_decay_leaves", "B", 2.0, "decayed brown; gutters, corners")],
 "moss": [("Moss002", "A", 0.4, "even moss (procedural); tile at about 0.4 m and take the saturation down")],
 "bark": [("bark_willow_02", "A", 2.15, "deep ridges as in ref 07"), ("bark_platanus", "B", 1.5, "plane tree plates")],
 "leaf_atlas_autumn": [("LeafSet028", "A", None, "maple, orange to brown"), ("LeafSet030", "A", None, "oak, brown"), ("LeafSet027", "B", None, "maple turning"), ("LeafSet021", "B", None, "small yellow-brown"), ("LeafSet008", "B", None, "brown and yellow elm-like leaves; ground scatter"), ("LeafSet015", "C", None, "copper beech; a few accents")],
 "leaf_atlas_green": [("LeafSet025", "A", None, "cranesbill leaf: weeds in joints"), ("LeafSet016", "B", None, "oak, green")],
 "leaf_ivy": [("LeafSet017", "A", None, "dark ivy with pale veins"), ("LeafSet029", "B", None, "bright ivy, two turning leaves; darken")],
 "grass_blades": [("Foliage001", "A", None, "blades"), ("Foliage006", "B", None, "seeded blades")],
 "cardboard_set": [("CardboardSet001", "A", None, "torn pieces with alpha")],
 "decal_cracks": [("cracks_asphalt", "A", 3.0, "real crack network with alpha, scan normals"), ("cracks_concrete", "B", 2.2, "thin, sparse")],
 "decal_tar": [("tar_lines", "A", 3.0, "poured sealant following those cracks")],
 "decal_paint_chips": [("paint_chips", "A", 1.8, "holes in paint; any painted wall")],
 "decal_rust_streaks": [("rust_streaks_a", "A", None, "wide run-down"), ("rust_streaks_b", "B", None, "single run-down, ragged sides; keep it small")],
 "decal_scuffs": [("scuffs_wheel", "A", 1.5, "wheel and board scuffs")],
 "decal_leaks": [("Leaking003", "A", None, "dirt run-down"), ("Leaking006", "A", None, "brown leak, photo, 512 px source; small only"), ("Leaking001", "B", None, "run-down"), ("Leaking010A", "B", None, "one thin streak")],
 "decal_dirt_band": [("Leaking008", "A", None, "splash band, wall feet"), ("Leaking009", "B", None, "second band")],
 "decal_asphalt_damage": [("AsphaltDamageSet001", "A", None, "crack patches"), ("AsphaltDamageSet002", "A", None, "potholes"), ("AsphaltDamage001", "B", None, "square repair patch")],
 "decal_manhole": [("ManholeCover008", "A", 0.9, "round"), ("ManholeCover009", "A", None, "round"), ("ManholeCover005", "B", 0.8, "perforated round"), ("ManholeCover011", "B", 0.9, "square in frame")],
 "decal_road_paint": [("RoadLines020C", "A", None, "worn stripes; yellow, desaturate for white"), ("RoadLines022C", "A", None, "worn hatching"), ("RoadLines027C", "B", None, "lane lines")],
 "decal_tape": [("Tape004", "A", None, "brown tape"), ("Tape006", "A", None, "grey tape")],
 "decal_gum": [("ChewingGum001", "A", None, "gum spots")],
 "decal_paving_edge": [("PavingEdge002", "B", None, "stone edge strip")],
 "imperfection_dust": [("SurfaceImperfections014", "A", None, "dust and grime: window panes, roughness breakup")],
 "imperfection_water_spots": [("SurfaceImperfections002", "A", None, "water spots: window panes")],
 "imperfection_streaks": [("SurfaceImperfections003", "A", None, "vertical streaks")],
 "imperfection_drips": [("SurfaceImperfections010", "A", None, "drips")],
 "imperfection_puddle": [("SurfaceImperfections008", "A", None, "cloud mask: puddle and damp blend")],
 "imperfection_scratches": [("Scratches002", "A", None, "curved: decks, ledges"), ("Scratches001", "B", None, "straight: coping")],
 "imperfection_smear": [("Smear007", "A", None, "wax and paint smear")],
 "imperfection_splatter": [("SurfaceImperfections012", "A", None, "splatter, droppings")],
}
REJECT = {
 "brick_paving_running__PavingStones152": "replaced by PavingStones152_red (buff bricks too pale)", "brick_paving_running__PavingStones123": "replaced by PavingStones123_muted (too orange)",
 "brick_paving_herringbone__PavingStones114": "replaced by PavingStones114_muted (too orange)", "brick_paving_running__PavingStones129": "white joints read as a wall", "brick_paving_running__PavingStones092": "pink-grey",
 "brick_paving_running__short_bricks_floor": "even, new-looking", "brick_wall_red__Bricks101": "too orange", "concrete_cracked_slab__cracked_concrete_02": "replaced by the _grey version (too dark and brown)",
 "concrete_cracked_slab__concrete_floor_damaged_01": "weaker than damaged_concrete_floor_02", "concrete_rough_stained__dirty_concrete": "flat and brown in low sun", "concrete_trowelled__brushed_concrete": "replaced by the _grey version",
 "concrete_trowelled__concrete_floor_worn_001": "replaced by the _light version", "concrete_trowelled__Concrete034": "pale, small tile", "concrete_white_painted__cracked_concrete_wall": "1 m repeat too obvious",
 "concrete_white_painted__PaintedPlaster017": "too clean", "concrete_white_painted__peeling_painted_wall": "replaced by the _white version (red paint)", "concrete_white_painted__worn_plaster_wall": "weaker",
 "decal_leaks__Leaking012B": "no alpha, mask only", "decal_manhole__ManholeCover010": "brick ring does not match", "decal_road_paint__RoadLines030C": "arrow not needed", "decal_tire_tracks__TireTracks001": "mud tracks, no use here",
 "floor_mosaic_terrazzo__terrazzo_tiles": "warm domestic slabs", "granite_slab_kerb__granite_tile_03": "reddish", "granite_slab_kerb__granite_tile_04": "does not read as granite", "granite_slab_kerb__granular_concrete": "does not read as granite",
 "granite_slab_kerb__Granite002B": "replaced by the _grey version (too light)", "granite_slab_kerb__Granite005B": "weaker than Granite002B_grey", "hex_pavers__PavingStones130": "replaced by the _grey version (pink)",
 "metal_painted_green__PaintedMetal006": "too green", "metal_rusty__rust_coarse_01": "weaker", "metal_diamond_plate__metal_plate": "weaker", "moss__Moss001": "weaker, 0.45 m repeat",
 "stone_rusticated__old_sandstone_02": "too orange", "stone_rusticated__large_sandstone_blocks_01": "replaced by the _grey version (too orange)", "asphalt_patched__Road008C": "yellow dashes baked in",
}


def main():
    have = {d for d in os.listdir(T) if os.path.isdir(T + d)}
    keep = {f"{s}__{i}": (s, i, r, t, v, k) for s, L in KEEP.items() for k, (i, r, t, v) in enumerate(L, 1)}
    print("kept", len(keep), "missing", sorted(set(keep) - have), "undecided", sorted(have - set(keep) - set(REJECT)))
    rec = T + "_rejected.json"; R = json.load(open(rec)) if os.path.exists(rec) else {}
    if sys.argv[1:] != ["apply"]: return
    for d, why in REJECT.items():
        if d not in have: continue
        m = json.load(open(T + d + "/manifest.json"))
        R[d] = {k: m.get(k) for k in ("source", "page", "author", "licence", "res", "size_m")}; R[d]["why"] = why
        shutil.rmtree(T + d)
    json.dump(R, open(rec, "w"), indent=1)
    for d, (s, i, r, t, v, k) in keep.items():
        p = T + d + "/manifest.json"; m = json.load(open(p))
        m.update(rank=r, order=k, tile_m=t, verdict=v); json.dump(m, open(p, "w"), indent=1)
    print("rejected on record:", len(R))


main()
