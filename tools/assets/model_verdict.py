#!/usr/bin/env python3
"""Verdict on every kept model after looking at the sheets.  usage: model_verdict.py apply | list
A = use near the camera, B = background, variation or set dressing, C = needs work first.  `apply` writes rank/verdict into each manifest."""
import json, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); M = ROOT + "/assets_src/models/"
V = {
 # waterworks, power station, river
 "overhead_crane": ("A", "turbine hall crane with hoist; 12 m span, scale the bridge to the hall"), "crane_hook_scan": ("A", "hook block, chipped yellow paint"), "dock_winch_scan": ("A", "geared winch, green paint; sluice hoist"),
 "machine_winch_wood": ("B", "timber-framed winch"), "steam_engine_1912_scan": ("A", "horizontal engine on a plinth; behind the arched windows. White floor tiles attached: hide them"), "electric_motor": ("A", "pump motor, dark teal"),
 "old_military_compressor": ("B", "tank compressor, 79k tris: decimate"), "portable_generator": ("B", "modern, yellow; skaters' light supply"), "factory_tank_rusted": ("B", "settling tank; cut away its square of slabs"),
 "pipe_rusty_valve": ("A", "big pipe with gate valve, verdigris paint; penstock branch"), "modular_industrial_pipes_01": ("A", "flanged cast pipe kit, grey-green; the main pipe kit"), "modular_pipes": ("B", "small-bore kit, 95k tris for the whole set: take single pieces"),
 "pipe_pack_old": ("B", "plain galvanised run with one blue sleeve"), "valve_manifold_scan": ("A", "blue check valves on a manifold, scan"), "valve_handwheel_stand": ("A", "floor stand with handwheel; sluice gates"), "valve_handwheel_red": ("A", "loose red handwheel"),
 "gauge_panel": ("A", "square panel meter, reads DEGREES"), "gauge_pressure": ("B", "brass gauge; dial reads Phoebus, retouch the name"), "hand_pump_green": ("A", "yard pump"), "fire_hydrant": ("A", "two pillar hydrants, 86k tris: decimate to about 8k each"),
 "water_manhole_cover": ("A", "cast cover lettered WATER"), "electric_cabinet_street": ("A", "grey-green two-door cabinet"), "electric_boxes_wall": ("A", "nine wall boxes; separate"), "electric_locker": ("B", "pale steel locker"), "switchboard": ("B", "black, Polish danger plate; replace the plate"),
 "power_box_01": ("B", "open breaker box, modern"), "utility_box_01": ("B", "blue, US danger labels"), "utility_box_02": ("A", "green, US danger labels: suits the town"), "bistro_electric_box": ("B", "tall narrow box"), "insulator_porcelain": ("A", "plain white porcelain, no texture needed; stack for bushings"),
 "modular_electricity_poles": ("B", "200k tris for the kit: take one pole and crossarm"), "modular_electric_cables": ("A", "conduit, junction boxes, switches"), "chain_iron": ("A", "link chain"), "rope_mooring": ("B", "coiled rope on a bitt"),
 "bollard_mooring": ("A", "twin bitts, quay edge"), "fishing_boat_wood": ("A", "brown clinker skiff"), "rowboat_old": ("A", "grey rowboat with oars"), "lifebuoy": ("A", "red and white, worn; faint lettering"), "modular_wooden_pier": ("B", "landing stage kit"),
 "modular_metal_gutter": ("A", "downpipe and gutter kit"), "modular_fire_escape": ("A", "stairs, landings, ladder"), "modular_chainlink_fence": ("A", "posts, gates and alpha wire panels (BLEND: switch to alpha scissor)"), "large_iron_gate": ("A", "3 m wrought gate: station entrance"),
 "door_steel_double_green": ("A", "green double door, 324 tris"), "door_steel_red": ("B", "red and white half-glazed door"), "modular_factory_facade": ("B", "brick facade kit, orange: far buildings only, retint"), "worn_metal_rack": ("B", "shelving"),
 # railway
 "girder_kit_rusty": ("A", "plates, angles, braced panels, rivets: viaduct detail, recolour brown"), "railway_lantern": ("A", "hand lamp, flaking white"), "railway_track_old": ("B", "4 m of light track"), "railway_track_scan": ("B", "ballast chunk; top of the viaduct, seen from below"),
 # street
 "bicycle_bmx": ("A", "60k tris: decimate"), "bicycle_vintage": ("A", "49k tris: decimate"), "shopping_cart": ("B", "no textures, fine wire"), "concrete_road_barrier": ("A", "jersey barrier, black and white paint worn; skateable"), "concrete_road_barrier_02": ("A", "rough block with lifting loops"),
 "concrete_pipe": ("A", "2 m pipe, plain"), "concrete_kerb_scan": ("C", "ground skirt attached: trim"), "cinder_block": ("A", "mossy block scan"), "concrete_rubble_set": ("B", "four lumps"), "brick_heap": ("A", "broken bricks"), "brick_stack_scan": ("B", "stacked bricks, small skirt: sink it"),
 "crowd_barrier": ("A", "steel barrier, 1.3k tris; session obstacle"), "railing_rusty": ("A", "white over rust, 3.5 m; matches the plaza railings"), "fence_panel_soviet": ("B", "mesh panel with concrete posts"), "bistro_sidewalk_barrier": ("B", "low iron rail with planter"),
 "bollard_street_iron": ("A", "black cast bollard"), "bollard_concrete_scan": ("A", "exposed-aggregate bollard"), "bistro_bollard": ("C", "terracotta colour: recolour to iron"), "bistro_street_pivot": ("A", "thin iron post"), "bistro_plant_pot": ("B", "cast planter"),
 "bistro_chair": ("B", "slatted folding chair"), "bistro_table": ("B", "slatted folding table"), "modular_street_seating": ("A", "wood and iron bench kit; skateable bench"), "painted_wooden_bench": ("B", "indoor settle"), "folding_wooden_stool": ("B", "small stool"), "plastic_monobloc_chair_01": ("A", "white plastic chair"),
 "pallet_a": ("A", "1.2 m pallet"), "pallet_b": ("A", "lower, paler pallet, 200 tris"), "metal_trash_can": ("A", "two galvanised cans, one rusted"), "trash_can_galvanised": ("B", "lighter version, 700 tris"), "bistro_trash_can": ("B", "green wheelie bin, small mark on the front"),
 "dumpster_dark": ("C", "best dumpsters but small tags: paint them out"), "dumpsters_green": ("B", "three skips, stencil number"), "trashbag": ("A", "black sack"), "traffic_cone": ("A", "clean cone"), "traffic_cones_worn": ("A", "five worn cones: delete the asphalt slab"), "roadworks_set": ("B", "cones, boards and lamps"),
 "road_signs_rusty": ("B", "US signs, 400 tris"), "telephone_poles": ("A", "two 9 m poles with steps"), "sewer_cover_scan": ("B", "rusted cover in a slab of ground"), "old_tyre": ("A", "tyre"), "hand_truck": ("B", "red sack truck"), "wheelbarrow_rusty": ("A", "wheelbarrow"), "bucket_metal": ("A", "blue enamel bucket"),
 "ladder_sectioned_01": ("B", "29k tris: decimate"), "wooden_ladder": ("A", "step ladder"), "wooden_broom": ("A", "broom: skaters sweep the spot"),
 # light
 "street_lamp_iron": ("A", "slim post with hanging shade; the plaza lamp"), "street_lamp_01": ("B", "Victorian post, 31k tris"), "street_lamp_02": ("B", "wall bracket lantern"), "street_lamp_victorian": ("B", "copper-trimmed lantern post"), "bistro_street_light": ("B", "ornate Paris post"),
 "caged_hanging_light": ("A", "industrial strip on chains"), "hanging_industrial_lamp": ("A", "pale green pendant: turbine hall"), "industrial_wall_lamp": ("A", "caged bulkhead"), "industrial_caged_sconce": ("A", "caged sconce kit"), "bulkhead_lamp": ("B", "600 tris"), "security_light": ("B", "yard light head"),
 # crates
 "Barrel_01": ("B", "red drum, hazard triangle"), "Barrel_02": ("B", "blue plastic drum"), "barrel_03": ("A", "blue steel drum"), "can_rusted": ("A", "old tin lettered for water-main jointing: made for this place"), "oil_tin": ("A", "black tin, flaked"), "metal_jerrycan": ("B", "red can, 20k tris"), "propane_tank": ("B", "mark on the side"),
 "cardboard_box_01": ("A", "taped box"), "plastic_crate_01": ("C", "brand moulded in: retouch"), "plastic_crate_02": ("A", "yellow crate"), "plastic_crate_03": ("A", "faded red milk crate"), "old_military_crate": ("B", "two wooden cases"), "wooden_crate_01": ("A", "rope-handled box"), "wooden_crate_02": ("B", "carved letters WTEC"), "wooden_barrels_01": ("B", "barrels and staves"),
 # skaters
 "vintage_video_camera": ("A", "three-lens cine camera"), "camcorder_vhsc": ("A", "black VHS-C camcorder: the filmer's"), "Camera_01": ("A", "rangefinder on a strap"), "boombox": ("A", "black, aerial up"), "boombox_silver": ("A", "silver"), "cassette_player": ("B", "upright recorder"), "portable_cassette_player": ("A", "green walkman with tape"),
 "backpack_canvas": ("A", "olive canvas"), "backpack_dark": ("B", "1.7k tris"), "couch_old": ("A", "torn leather couch"), "folding_chairs_rusty": ("A", "one open, a pile folded"), "milk_crate": ("B", "white, no textures"), "toolbox_old": ("A", "red toolbox"), "dirty_football": ("B", "leather ball, 20k tris"),
 # litter
 "beer_can": ("A", "made-up brand"), "glass_bottle": ("A", "swing-top bottle"), "glass_bottles_old": ("B", "flagons and bottles, one printed label"),
 # trees and plants
 "bistro_linde_tree": ("A", "golden lime tree, 45k tris: the hero tree"), "oak_trees": ("A", "thin yellowing trees, 14k tris: saplings and middle distance"), "oak_tree_full": ("B", "green, 107k tris: retint leaves to ochre and decimate"), "poplar_tree": ("B", "yellow-green column, 6k tris: far bank"),
 "autumn_leaves_loose": ("A", "eleven single leaves, 112 tris: particles and scatter"), "autumn_leaf_pile_scan": ("B", "raked pile on a disc of grass: sink it"), "ivy_hanging": ("A", "2 m hanging ivy sheet, 1k tris; use scissor instead of BLEND"),
 "grass_tufts_dry": ("A", "tall pale tufts"), "grass_dry_patches": ("A", "ochre patches"), "grass_medium_02": ("A", "five thin tufts"), "grass_medium_01": ("B", "sparse tufts, 25k tris"), "weed_plant_02": ("A", "flat weeds for cracks"), "dandelion_01": ("B", "small rosettes, 55k tris: decimate"),
 "nettle_plant": ("A", "nettles, 0.2 m, 31k tris for the row: decimate"), "shrub_01": ("B", "156k tris: decimate hard"), "shrub_02": ("A", "bare autumn shrubs, 2.5 m"), "shrub_03": ("B", "seed heads"), "shrub_04": ("A", "small grey-green sprigs, 0.2 m tall, 27k tris: decimate"), "shrub_sorrel_01": ("B", "clover-like, flowers: spring look"), "periwinkle_plant": ("C", "pink flowers: wrong season"), "fern_02": ("A", "broad fern clumps"),
 "dead_tree_trunk": ("B", "102k tris: decimate; driftwood"), "dead_tree_trunk_02": ("B", "83k tris: decimate; driftwood"), "dry_branches_medium_01": ("A", "fallen branches"), "tree_stump_01": ("B", "mossy stump in litter"), "tree_stump_02": ("B", "stump in litter"),
 # rocks
 "boulder_01": ("B", "pale boulder, 66k tris"), "rock_moss_set_01": ("A", "six mossy brown rocks: river edge"), "rock_moss_set_02": ("A", "eight grey rocks: spillway"), "rock_07": ("C", "wet purple stone, hand size"), "rock_09": ("B", "slate flake, hand size"), "stone_01": ("B", "red pebble, 53k tris: decimate"),
 # backdrop
 "industrial_building": ("B", "three-bay brick works, 67k tris: across the river"),
}


def main():
    have = {d for d in os.listdir(M) if os.path.exists(M + d + "/manifest.json")}
    print("kept", len(have), "no verdict", sorted(have - set(V)), "no model", sorted(set(V) - have))
    if sys.argv[1:] != ["apply"]: return
    for n in sorted(have & set(V)):
        p = M + n + "/manifest.json"; m = json.load(open(p)); m.update(rank=V[n][0], verdict=V[n][1]); json.dump(m, open(p, "w"), indent=1)


main()
