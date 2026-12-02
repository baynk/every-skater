"""Poly Haven model picks (all CC0 1.0): id -> (group, resolution)."""
G = {
    "waterworks": "overhead_crane modular_industrial_pipes_01 modular_pipes modular_metal_gutter power_box_01 utility_box_01 utility_box_02 modular_electric_cables modular_electricity_poles water_manhole_cover fire_hydrant portable_generator old_military_compressor modular_factory_facade modular_fire_escape modular_wooden_pier large_iron_gate modular_chainlink_fence lifebuoy worn_metal_rack",
    "light": "street_lamp_01 street_lamp_02 industrial_wall_lamp industrial_caged_sconce caged_hanging_light hanging_industrial_lamp security_light",
    "street": "concrete_road_barrier concrete_road_barrier_02 modular_street_seating painted_wooden_bench metal_trash_can trashbag WetFloorSign_01 old_tyre hand_truck ladder_sectioned_01 wooden_ladder wooden_broom plastic_monobloc_chair_01 folding_wooden_stool",
    "crates": "Barrel_01 Barrel_02 barrel_03 wooden_barrels_01 wooden_crate_01 wooden_crate_02 old_military_crate plastic_crate_01 plastic_crate_02 plastic_crate_03 cardboard_box_01 metal_jerrycan oil_tin propane_tank can_rusted",
    "skaters": "boombox cassette_player portable_cassette_player Camera_01 vintage_video_camera dirty_football",
    "plants": "weed_plant_02 nettle_plant shrub_01 shrub_02 shrub_03 shrub_04 shrub_sorrel_01 fern_02 dandelion_01 periwinkle_plant grass_medium_01 grass_medium_02 grass_bermuda_01 moss_01 dry_branches_medium_01 bark_debris_01 dead_tree_trunk dead_tree_trunk_02 tree_stump_01 tree_stump_02",
    "rocks": "rock_07 rock_09 stone_01 boulder_01 rock_moss_set_01 rock_moss_set_02",
}
TWO_K = {"overhead_crane", "modular_industrial_pipes_01", "modular_factory_facade", "concrete_road_barrier", "concrete_road_barrier_02", "street_lamp_01", "modular_fire_escape", "boombox", "rock_moss_set_01", "rock_moss_set_02", "boulder_01", "jacaranda_tree", "power_box_01", "fire_hydrant", "modular_street_seating"}
PICKS = [(g, i, "2k" if i in TWO_K else "1k") for g, s in G.items() for i in s.split()]
