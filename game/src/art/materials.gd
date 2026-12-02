extends RefCounted
## Slot name -> world material. Numbers are metres and linear factors; colours are sRGB hex.

const S := "res://art/shaders/world_%s.gdshader"
const T := "res://art/tex/%s.res"
const Info := preload("res://src/art/tex_info.gd")
const Look := preload("res://src/art/look.gd")

## shader, set A, set B (optional), parameters
const SLOTS := {
	"brick_paving": ["coursed_skated", "brick_pave", "", {"course": Vector3(24, 0.83, 12), "mean": "75655e", "sat": 0.74, "macro": 0.34, "stain": 0.55, "bricks": Vector4(12, 24, 0.83, 0), "brick_ph": Vector2(0.72, 0.27), "bump": 1.15, "spec": 0.24, "marks": 0.35, "tread": 0.36, "polish": 0.5, "gum": 0.8}],
	"brick_bank": ["coursed_skated", "brick_pave", "", {"course": Vector3(24, 0.83, 12), "mean": "7f6b5f", "sat": 0.80, "macro": 0.42, "stain": 0.5, "bricks": Vector4(12, 24, 0.83, 0), "brick_ph": Vector2(0.72, 0.27), "bump": 1.0, "spec": 0.25, "marks": 0.7, "tread": 0.18, "polish": 0.8}],
	"brick_wall": ["coursed", "brick_wall", "", {"course": Vector3(28, 0.146, 10), "mean": "6c4d42", "sat": 0.72, "macro": 0.22, "stain": 0.55, "spec": 0.35, "salts": 0.55, "kicks": 0.45}],
	"brick_infill": ["coursed_peel", "brick_infill", "brick_bare", {"mean": "724a42", "mean_b": "6c5c52", "sat": 0.66, "macro": 0.34, "stain": 0.75, "spec": 0.35, "salts": 0.4, "peel": 0.31, "peel_foot": 0.35, "peel_edge": 0.3, "peel_scale": 0.55}],
	"brick_sett": ["coursed_skated", "brick_sett", "", {"mean": "63554d", "macro": 0.32, "stain": 0.55, "spec": 0.24, "bump": 1.1, "marks": 0.35, "tread": 0.26, "polish": 0.4}],
	"granite": ["panel", "granite", "", {"mean": "7b7a78", "panel_size": Vector2(1.5, 0.0), "panel_axis": true, "joint_w": 0.006, "macro": 0.16, "stain": 0.35, "edge_light": 0.35, "panel_var": 0.10, "kicks": 0.35}],
	"granite_slip": ["skated_two", "granite", "granite", {"mean": "7d7c79", "mean_b": "666562", "panel_size": Vector2(1.45, 0.86), "panel_bond": 0.5, "joint_w": 0.008, "arris": 0.016, "joint_depth": 0.22, "joint_color": Color("67635a"), "panel_var": 0.24, "second_bias": 0.56, "second_soft": 0.22, "macro": 0.30, "stain": 0.55, "spec": 0.4, "edge_light": 0.35, "marks": 0.62, "polish": 1.3}],
	"granite_nosing": ["panel", "granite", "", {"mean": "6f6f6f", "panel_size": Vector2(1.2, 0.0), "panel_axis": true, "macro": 0.16, "stain": 0.35, "edge_light": 0.4}],
	"granite_ashlar": ["panel", "granite", "", {"mean": "86827b", "panel_size": Vector2(0.95, 0.46), "panel_bond": 0.5, "joint_w": 0.010, "joint_depth": 0.6, "macro": 0.2, "stain": 0.5, "panel_var": 0.16, "bump": 1.4, "moss": 0.6, "kicks": 0.5}],
	"granite_rust": ["panel", "stone_rust", "", {"mean": "8f887c", "panel_size": Vector2(1.30, 0.62), "panel_bond": 0.5, "joint_w": 0.018, "arris": 0.045, "joint_depth": 0.7, "panel_var": 0.13, "joint_color": Color("6a6256"), "macro": 0.20, "stain": 0.40, "bump": 1.0}],
	"conc_smooth": ["skated_two", "conc_smooth", "conc_cracked", {"mean": "7c7d7c", "mean_b": "72716d", "panel_size": Vector2(5.2, 0.0), "joint_w": 0.005, "joint_depth": 0.25, "panel_var": 0.16, "second_bias": 0.62, "second_soft": 0.12, "macro": 0.34, "stain": 0.45, "spec": 0.27, "marks": 0.9, "polish": 0.8, "rough_add": 0.05}],
	# the same with a coat on it: which surfaces have one is written in tools/art/coats.py
	"conc_pool": ["skated_two_coat", "conc_smooth", "conc_cracked", {"mean": "7c7d7c", "mean_b": "72716d", "panel_size": Vector2(5.2, 0.0), "joint_w": 0.005, "joint_depth": 0.25, "panel_var": 0.16, "second_bias": 0.62, "second_soft": 0.12, "macro": 0.34, "stain": 0.45, "spec": 0.27, "marks": 0.9, "polish": 0.7, "rough_add": 0.05, "coat_a": Color("5c807d"), "coat_b": Color("9da095"), "coat_l": Color("28424f"), "coat_y": Vector4(-100, 4.42, 0.10, 100), "coat_wear": 0.39, "coat_worn": Vector4(0.30, 0.35, 0.1, 0.08), "coat_rough": 0.50, "sand_y": Vector4(2.43, 2.66, 0.92, 0.0), "bake": "667c7a"}],
	"conc_bowl": ["skated_two_coat", "conc_smooth", "conc_cracked", {"mean": "8e8c86", "mean_b": "86837b", "panel_size": Vector2(5.2, 0.0), "joint_w": 0.005, "joint_depth": 0.25, "panel_var": 0.16, "second_bias": 0.62, "second_soft": 0.12, "macro": 0.34, "stain": 0.45, "spec": 0.27, "marks": 1.0, "polish": 0.8, "rough_add": 0.05, "coat_a": Color("8d9c93"), "coat_b": Color("6b2f27"), "coat_l": Color("b3ad9d"), "coat_y": Vector4(-100, 2.30, 0.05, 100), "coat_wear": 0.33, "coat_worn": Vector4(0.24, 0.35, 0.1, 0.06), "coat_rough": 0.40, "bake": "858f88"}],
	"conc_chute": ["skated_two_coat", "conc_smooth", "conc_cracked", {"mean": "7c7d7c", "mean_b": "72716d", "panel_size": Vector2(5.2, 0.0), "joint_w": 0.005, "joint_depth": 0.25, "panel_var": 0.16, "second_bias": 0.62, "second_soft": 0.12, "macro": 0.34, "stain": 0.5, "spec": 0.27, "marks": 0.9, "polish": 0.7, "rough_add": 0.05, "coat_a": Color("4f7c74"), "coat_b": Color("4f7c74"), "coat_l": Color("28424f"), "coat_y": Vector4(-100, 100, 0.05, 101), "coat_wear": 0.41, "coat_worn": Vector4(0.34, 0.35, 0.1, 0.08), "coat_rough": 0.50, "sand_y": Vector4(0.43, 0.62, 0.85, 0.0), "bake": "687c77"}],     # the chute below the gates: the basin's lining goes on down it
	"conc_deck": ["skated_two_coat", "conc_smooth", "conc_cracked", {"mean": "7c7d7c", "mean_b": "72716d", "panel_size": Vector2(5.2, 0.0), "joint_w": 0.005, "joint_depth": 0.25, "panel_var": 0.16, "second_bias": 0.62, "second_soft": 0.12, "macro": 0.34, "stain": 0.45, "spec": 0.32, "marks": 0.9, "polish": 0.8, "rough_add": 0.0, "coat_a": Color("3f5a64"), "coat_b": Color("3f5a64"), "coat_l": Color("8a7434"), "coat_y": Vector4(-100, -0.28, 0.08, -0.24), "coat_wear": 0.37, "coat_worn": Vector4(0.34, 0.3, 0.1, 0.05), "coat_rough": 0.42, "bake": "676c6e"}],     # floor paint
	"conc_lime": ["plain_coat", "conc_board", "", {"mean": "7a776f", "macro": 0.26, "stain": 0.62, "bump": 1.2, "kicks": 0.6, "coat_a": Color("24506f"), "coat_b": Color("aea791"), "coat_l": Color("1b1c1e"), "coat_y": Vector4(-100, 0.92, 0.06, 100), "coat_wear": 0.29, "coat_worn": Vector4(0, 0.42, 0.36, 0.05), "coat_rough": 0.80, "coat_thick": 0.35, "bake": "a09a8a"}],
	"conc_slab": ["skated_two", "conc_cracked", "conc_smooth", {"mean": "74726f", "mean_b": "7b7a78", "panel_size": Vector2(3.0, 3.0), "joint_w": 0.008, "joint_depth": 0.3, "panel_var": 0.13, "second_bias": 0.54, "second_soft": 0.14, "macro": 0.32, "stain": 0.45, "bump": 0.75, "spec": 0.21, "marks": 0.6, "tread": 0.22, "polish": 0.4, "gum": 0.6, "rough_add": 0.04}],
	"conc_worn": ["skated_two", "conc_cracked", "conc_smooth", {"mean": "72706d", "mean_b": "7a7977", "panel_size": Vector2(3.6, 3.6), "joint_w": 0.008, "joint_depth": 0.3, "panel_var": 0.14, "second_bias": 0.50, "second_soft": 0.14, "macro": 0.34, "stain": 0.48, "bump": 0.75, "spec": 0.21, "marks": 0.75, "tread": 0.20, "polish": 0.55, "gum": 0.4, "rough_add": 0.04}],
	"conc_pale": ["two_panel", "conc_smooth", "conc_cracked", {"mean": "9b978e", "mean_b": "8d8980", "panel_size": Vector2(2.4, 0.0), "panel_axis": true, "joint_w": 0.008, "second_bias": 0.6, "macro": 0.18, "stain": 0.35, "kicks": 0.5}],
	"conc_board": ["plain", "conc_board", "", {"mean": "7a776f", "macro": 0.2, "stain": 0.45, "bump": 1.2, "kicks": 0.6}],
	"conc_wall": ["two", "conc_rough", "conc_cracked", {"mean": "78756d", "mean_b": "716d65", "macro": 0.2, "stain": 0.45, "kicks": 0.7}],
	"conc_pour": ["panel", "conc_board", "", {"mean": "838078", "panel_size": Vector2(4.2, 1.8), "joint_w": 0.012, "arris": 0.02, "joint_depth": 0.45, "joint_color": Color("4a4740"), "panel_var": 0.30, "ties": Vector2(1.05, 0.9), "macro": 0.34, "stain": 0.66, "bump": 1.1, "kicks": 0.6, "moss": 0.35, "spec": 0.3}],     # cast in lifts between boards (tools/art/coats.py)
	"pour_teal": ["panel_coat", "conc_board", "", {"mean": "838078", "panel_size": Vector2(4.2, 1.8), "joint_w": 0.012, "arris": 0.02, "joint_depth": 0.45, "joint_color": Color("4a4740"), "panel_var": 0.30, "ties": Vector2(1.05, 0.9), "macro": 0.34, "stain": 0.66, "bump": 1.1, "kicks": 0.6, "moss": 0.35, "spec": 0.3, "coat_a": Color("4a736c"), "coat_b": Color("4a736c"), "coat_l": Color("21393f"), "coat_y": Vector4(-100, 1.90, 0.09, 1.945), "coat_wear": 0.37, "coat_worn": Vector4(0, 0.35, 0.34, 0.10), "coat_rough": 0.62, "coat_thick": 0.35, "bake": "747c75"}],     # its walls are lined up to where the water stood
	"plinth_white": ["peel", "paint_wall", "conc_rough", {"mean": "c9c6bd", "mean_b": "77746d", "macro": 0.08, "stain": 0.25, "peel": 0.30, "peel_foot": 0.55, "peel_edge": 0.5, "rough_mul": 0.8, "kicks": 0.8}],
	"steel_brown": ["painted", "paint_brown", "", {"macro": 0.12, "stain": 0.5, "spec": 0.35, "rough_add": 0.08}],
	"steel_works": ["painted", "paint_works", "", {"macro": 0.14, "stain": 0.62, "spec": 0.35, "rough_add": 0.10}],
	"steel_red": ["painted", "paint_red", "", {"macro": 0.12, "stain": 0.5, "spec": 0.4, "rough_add": 0.05}],
	"steel_yellow": ["painted", "paint_yellow", "", {"macro": 0.12, "stain": 0.5, "spec": 0.4, "rough_add": 0.05}],
	"steel_dark": ["painted", "paint_black", "", {"macro": 0.1, "stain": 0.25, "spec": 0.5}],
	"steel_rivet": ["rivet_skated", "paint_wall", "rust", {"mean": "454547", "mean_b": "6d4a36", "bake": "6a655c", "second_bias": 0.60, "second_soft": 0.09, "macro": 0.22, "stain": 0.35, "spec": 0.5, "rough_mul": 0.75, "bump": 0.6, "grain": 0.35, "marks": 0.75, "polish": 0.5, "scale_amount": 0.72}],
	"steel_coping": ["metal", "galv", "", {"macro": 0.1, "stain": 0.2, "tint": Vector3(0.7, 0.66, 0.62), "rough_mul": 0.8}],
	"steel_nosing": ["painted", "paint_black", "", {"mean": "4a4946", "macro": 0.1, "stain": 0.35}],
	"steel_gate": ["two_panel", "paint_wall", "rust", {"mean": "57312a", "mean_b": "6a4632", "bake": "58342b", "second_bias": 0.575, "second_soft": 0.10, "panel_size": Vector2(1.55, 1.10), "panel_bond": 0.0, "joint_w": 0.010, "joint_depth": 0.6, "panel_var": 0.27, "joint_color": Color("2a1c18"), "macro": 0.46, "stain": 0.75, "spec": 0.38, "rough_mul": 0.95, "bump": 0.8}],     # the sluice gates: red lead over steel plates, rusted through in places
	"iron": ["metal", "iron", "", {"macro": 0.1, "stain": 0.2}],
	"iron_strip": ["metal", "iron", "", {"mean": "59534e", "rough_mul": 0.8, "macro": 0.12, "stain": 0.45}],     # flat bars that boats, then boards came down on
	"tile_floor": ["tile_worn", "tile_floor", "", {"macro": 0.16, "stain": 0.4, "spec": 0.36, "marks": 0.5, "polish": 0.4, "worn": 0.62, "sat": 0.88}],
	"tile_cream": ["coursed", "tile_cream", "", {"macro": 0.08, "stain": 0.3, "spec": 0.55}],
	"tile_green": ["coursed", "tile_green", "", {"macro": 0.10, "stain": 0.3, "spec": 0.55}],
	"tile_pool": ["coursed", "tile_pool", "", {"macro": 0.10, "stain": 0.35, "spec": 0.5}],     # the line below the coping of a pool (tools/art/tiles.py)
	"tile_ox": ["coursed", "tile_ox", "", {"macro": 0.10, "stain": 0.35, "spec": 0.5}],
	"mosaic": ["coursed", "mosaic", "", {"macro": 0.12, "stain": 0.4}],
	"marble": ["panel", "marble", "", {"panel_size": Vector2(1.8, 0.0), "panel_axis": true, "joint_w": 0.003, "macro": 0.2, "stain": 0.55, "panel_var": 0.07, "edge_light": 0.35}],
	"plaster": ["peel", "conc_smooth", "plaster", {"mean": "b3aa94", "mean_b": "a39a84", "bake": "b3aa94", "macro": 0.26, "stain": 0.75, "peel": 0.34, "peel_foot": 0.45, "peel_edge": 0.4, "peel_scale": 0.45, "bump": 0.7}],     # smooth, and in large companies of patches the old one shows (one chipped texture all over the hall stood in rows)
	"timber": ["plain", "timber", "", {"macro": 0.16, "stain": 0.4}],
	"leaves": ["plain", "leaf_bed", "", {"mean": "5d4530", "macro": 0.15, "stain": 0.2, "bump": 1.3}],
	"gravel": ["plain", "gravel", "", {"mean": "77726a"}],
	"grass": ["plain", "grass", "", {}],
	"stone_wall": ["panel", "stone_rust", "", {"mean": "7b7569", "panel_size": Vector2(0.80, 0.335), "panel_bond": 0.5, "joint_w": 0.015, "arris": 0.05, "joint_depth": 0.8, "panel_var": 0.20, "joint_color": Color("5d5649"), "macro": 0.34, "stain": 0.48, "bump": 1.2, "moss": 0.8, "kicks": 0.35}],
	"stone_lime": ["panel_coat", "stone_rust", "", {"mean": "7b7569", "panel_size": Vector2(0.80, 0.335), "panel_bond": 0.5, "joint_w": 0.015, "arris": 0.05, "joint_depth": 0.8, "panel_var": 0.20, "joint_color": Color("5d5649"), "macro": 0.34, "stain": 0.48, "bump": 1.2, "moss": 0.8, "kicks": 0.35, "coat_a": Color("4a6354"), "coat_b": Color("bab4a5"), "coat_l": Color("1f2a26"), "coat_y": Vector4(-100, 4.75, 0.08, 8.2), "coat_wear": 0.335, "coat_worn": Vector4(0, 0.35, 0.16, 0.10), "coat_rough": 0.85, "coat_thick": 0.35, "bake": "8a8578"}],
	"slate": ["coursed", "slate", "", {"macro": 0.25, "stain": 0.45, "moss": 0.55}],
	"machine_green": ["painted", "paint_green", "", {"macro": 0.1, "stain": 0.35}],
	"copper": ["metal", "galv", "", {"tint": Vector3(0.35, 0.55, 0.48)}],
	"bark": ["plain", "timber", "", {}],
	"ivy": ["plain", "grass", "", {}],
	# pieces the art desk adds (tools/art/dress.py)
	"stone_trim": ["plain", "granite", "", {"mean": "8d8679", "part_var": 0.13, "macro": 0.22, "stain": 0.5, "bump": 1.2}],
	"brick_clay": ["plain", "conc_brushed", "", {"mean": "6a4636", "part_var": 0.30, "macro": 0.15, "stain": 0.4, "bump": 1.2}],
	"mortar": ["plain", "conc_rough", "", {"mean": "7c7264", "macro": 0.15, "stain": 0.4}],
	"slate_trim": ["plain", "conc_smooth", "", {"mean": "55585a", "macro": 0.15, "stain": 0.4}],
	"gutter": ["painted", "paint_black", "", {"macro": 0.12, "stain": 0.55, "part_var": 0.1}],
	"bronze": ["metal", "galv", "", {"tint": Vector3(0.17, 0.125, 0.08), "rough_add": 0.15, "macro": 0.2, "stain": 0.5}],
	"timber_dark": ["plain", "timber", "", {"mean": "4d4034", "part_var": 0.18, "macro": 0.18, "stain": 0.4}],
	"rail_top": ["metal", "galv", "", {"tint": Vector3(0.45, 0.43, 0.40), "rough_mul": 0.8, "macro": 0.1, "stain": 0.2}],
	"copper_bar": ["plain", "paint_wall", "", {"mean": "5a3c2c", "rough_mul": 0.6, "spec": 0.6, "macro": 0.2, "stain": 0.5}],
	"brass_dull": ["metal", "galv", "", {"tint": Vector3(0.50, 0.37, 0.17), "rough_add": 0.10, "macro": 0.15, "stain": 0.3}],
	"porcelain": ["plain", "paint_wall", "", {"mean": "4a2a1c", "rough_mul": 0.25, "spec": 0.6, "macro": 0.1, "stain": 0.3}],
	"pipe_green": ["painted", "paint_green", "", {"macro": 0.12, "stain": 0.5, "part_var": 0.08}],
	"pipe_red": ["painted", "paint_brown", "", {"macro": 0.12, "stain": 0.5, "part_var": 0.08}],
	"conduit": ["painted", "paint_black", "", {"macro": 0.1, "stain": 0.3}],
	"slate_panel": ["plain", "marble", "", {"mean": "2e3033", "rough_mul": 0.7, "macro": 0.1, "stain": 0.25}],
	"dark_gap": ["plain", "conc_smooth", "", {"mean": "0c0c0c", "macro": 0.0, "stain": 0.0, "spec": 0.1}],
	"bark_stem": ["plain", "timber", "", {"mean": "4b3f33", "macro": 0.1, "stain": 0.2}],
	"pylon": ["metal", "galv", "", {"tint": Vector3(0.50, 0.50, 0.48), "rough_add": 0.15, "macro": 0.2, "stain": 0.3}],
	"rope": ["plain", "conc_rough", "", {"mean": "2c2823", "macro": 0.1, "stain": 0.2}],
	# what skaters have left (tools/art/traces.py)
	"cloth_navy": ["plain", "conc_rough", "", {"mean": "232938", "macro": 0.12, "stain": 0.2, "rough_add": 0.15, "spec": 0.2}],
	"cloth_olive": ["plain", "conc_rough", "", {"mean": "47482f", "macro": 0.12, "stain": 0.2, "rough_add": 0.15, "spec": 0.2}],
	"cloth_rust": ["plain", "conc_rough", "", {"mean": "5c2f22", "macro": 0.12, "stain": 0.2, "rough_add": 0.15, "spec": 0.2}],
	"cloth_cream": ["plain", "conc_rough", "", {"mean": "a79d86", "macro": 0.12, "stain": 0.25, "rough_add": 0.10, "spec": 0.25}],
	"cloth_grip": ["plain", "conc_rough", "", {"mean": "1b1b1c", "macro": 0.1, "stain": 0.2, "rough_add": 0.15, "spec": 0.2}],
	"bottle": ["plain", "paint_wall", "", {"mean": "6f8a86", "rough_mul": 0.25, "spec": 0.6, "macro": 0.1, "stain": 0.2}],
	# what stands about (tools/art/things.py): sawn wood, one plank of the set to every face; castings; a window nobody has washed
	"board": ["coursed", "timber", "", {"mean": "7f7463", "sat": 0.60, "part_var": 0.24, "macro": 0.2, "stain": 0.45, "bump": 1.15, "edge_light": 0.4}],
	"board_new": ["coursed", "timber", "", {"mean": "6d5c42", "sat": 0.75, "part_var": 0.22, "macro": 0.2, "stain": 0.4, "bump": 1.1, "edge_light": 0.4}],
	"board_dark": ["coursed", "timber", "", {"mean": "473c31", "sat": 0.70, "part_var": 0.22, "macro": 0.25, "stain": 0.5, "bump": 1.2, "edge_light": 0.35}],
	"board_red": ["coursed", "timber", "", {"mean": "6a302a", "sat": 0.95, "part_var": 0.12, "macro": 0.2, "stain": 0.45, "bump": 0.9}],
	"board_green": ["coursed", "timber", "", {"mean": "34483c", "sat": 0.95, "part_var": 0.06, "macro": 0.2, "stain": 0.45, "bump": 0.8}],
	"board_cream": ["coursed", "timber", "", {"mean": "a59a80", "sat": 0.6, "part_var": 0.06, "macro": 0.2, "stain": 0.55, "bump": 0.8}],
	"sheet_red": ["painted", "paint_red", "", {"mean": "62322a", "sat": 0.9, "macro": 0.2, "stain": 0.75, "spec": 0.3, "rough_add": 0.18, "part_var": 0.10}],
	"steel_cream": ["painted", "paint_cream", "", {"macro": 0.12, "stain": 0.55, "spec": 0.4, "rough_add": 0.08}],
	"precast": ["plain", "conc_smooth", "", {"mean": "71706b", "macro": 0.22, "stain": 0.55, "edge_light": 0.4, "part_var": 0.08}],
	"prop": ["plain", "conc_smooth", "", {"mean": "6a665f", "macro": 0.22, "stain": 0.55, "edge_light": 0.4}],     # the level's own box of a thing nobody has made a model for yet
	"glass_dark": ["plain", "paint_wall", "", {"mean": "16191a", "rough_mul": 0.18, "spec": 0.7, "bump": 0.0, "macro": 0.1, "stain": 0.35}],
}

## Placed models with textures of their own (slot p_<model>): cut-out plants, then solid things.
const LOW := Vector2(0.18, 0.55)             # what is knee-high or lies against a wall never fills the picture: it may come nearer to the lens than a bough
const PLANTS := {
	"p_grass_tufts_dry": {"height": 0.45, "tint": Vector3(0.80, 0.70, 0.46), "sat": 0.8, "lens": LOW},
	"p_grass_dry_patches": {"height": 0.45, "tint": Vector3(0.75, 0.66, 0.5), "lens": LOW},
	"p_grass_medium_02": {"height": 0.3, "tint": Vector3(0.85, 0.8, 0.6), "lens": LOW},
	"p_weed_plant_02": {"height": 0.15, "sway": 0.5, "lens": LOW},
	"p_dandelion_01": {"height": 0.15, "sway": 0.5, "lens": LOW},
	"p_nettle_plant": {"height": 0.3, "sway": 0.6, "lens": LOW},
	"p_fern_02": {"height": 0.45, "tint": Vector3(1.0, 0.85, 0.55), "lens": LOW},
	"p_shrub_02": {"height": 1.6, "sway": 0.7, "tint": Vector3(0.9, 0.75, 0.5)},
}
const PROPS := {
	"p_street_lamp_iron": {"dust": 0.2},
	"p_crane_hook_scan": {"dust": 0.3},
	"p_signs": {"dust": 0.1, "grunge_amount": 0.4},
}

static var _cache := {}


static func tex(n: String) -> Texture2D:
	if n == "":
		return null
	if not _cache.has(n):
		_cache[n] = load(T % n)
	return _cache[n]


static func make(slot: String) -> ShaderMaterial:
	if slot == "pane":
		var p := ShaderMaterial.new()
		p.shader = load("res://art/shaders/pane.gdshader")
		p.set_shader_parameter("grunge", tex("grunge"))
		return p
	if slot == "wear":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/wear.gdshader")
		r.set_shader_parameter("tex", tex("wear_edge"))
		r.set_shader_parameter("grunge", tex("grunge"))
		return r
	if slot == "land":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/land.gdshader")
		r.set_shader_parameter("litter_a", tex("leaf_bed_a"))
		r.set_shader_parameter("litter_n", tex("leaf_bed_n"))
		r.set_shader_parameter("grass_a", tex("grass_a"))
		r.set_shader_parameter("gravel_a", tex("gravel_a"))
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("litter_tint", toward("leaf_bed", "4a3826"))
		r.set_shader_parameter("grass_tint", toward("grass", "5c5a34"))
		r.set_shader_parameter("gravel_tint", toward("gravel", "5f564a"))
		return r
	if slot == "water" or slot == "weirwater":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/%s.gdshader" % slot)
		r.set_shader_parameter("waves", tex("waves_n"))
		r.set_shader_parameter("grunge", tex("grunge"))
		return r
	if slot == "x_dam":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/dam.gdshader")
		r.set_shader_parameter("stone_a", tex("stone_rust_a"))
		r.set_shader_parameter("stone_n", tex("stone_rust_n"))
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("light", tex("dam_light"))
		r.set_shader_parameter("tile", tile_of("stone_rust"))
		r.set_shader_parameter("stone_tint", toward("stone_rust", "857d70"))
		r.set_shader_parameter("sun_col", Look.SUN_COLOR * Look.SUN_ENERGY)
		return r
	if slot == "x_mist" or slot == "x_ridge":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/%s.gdshader" % slot.substr(2))
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("sun_col", Look.SUN_COLOR * Look.SUN_ENERGY)
		return r
	if slot == "x_flow":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/flow.gdshader")
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("waves", tex("waves_n"))
		return r
	if slot == "vault":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/vault.gdshader")
		r.set_shader_parameter("grunge", tex("grunge"))
		return r
	if slot == "glow":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/glow.gdshader")
		return r
	if slot == "wire":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/wire.gdshader")
		return r
	if slot == "treeshade":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/treeshade.gdshader")
		r.set_shader_parameter("tex", tex("trees_far_a"))
		return r
	if slot == "treecard":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/treecard.gdshader")
		r.set_shader_parameter("tex", tex("trees_far_a"))
		r.set_shader_parameter("tex_n", tex("trees_far_n"))
		return r
	if slot == "x_spruce":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/leaf.gdshader")
		r.set_shader_parameter("tex", tex("spruce"))
		r.set_shader_parameter("tint", Vector3(0.25, 0.25, 0.25))
		r.set_shader_parameter("cut", 0.40)
		r.set_shader_parameter("through", 0.22)
		r.set_shader_parameter("flutter", 0.3)
		r.set_shader_parameter("lean", 0.0)
		r.set_shader_parameter("open_to", 1.0)
		return r
	if slot == "x_ivy":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/ivy.gdshader")
		r.set_shader_parameter("tex", tex("ivy"))
		r.set_shader_parameter("lens", LOW)
		return r
	if slot == "x_stain" or slot == "x_crack":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/mulskin.gdshader")
		r.set_shader_parameter("tex", tex("stains" if slot == "x_stain" else "cracks"))
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("patchy", 0.6 if slot == "x_stain" else 0.35)
		return r
	if slot == "x_mark":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/mark.gdshader")
		r.set_shader_parameter("tex", tex("letters"))
		r.set_shader_parameter("grunge", tex("grunge"))
		return r
	if slot == "x_wet":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/wet.gdshader")
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("waves", tex("waves_n"))
		if ResourceLoader.exists("res://art/light/wet.res"):
			r.set_shader_parameter("mirror", load("res://art/light/wet.res").array())
		return r
	if slot == "x_litter":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/litter.gdshader")
		r.set_shader_parameter("tex_a", tex("leaf_dry_a"))
		r.set_shader_parameter("tex_n", tex("leaf_dry_n"))
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("tile", tile_of("leaf_dry"))
		r.set_shader_parameter("mean", (load("res://src/art/tex_info.gd") as GDScript).TEX["leaf_dry"][1])
		r.set_shader_parameter("tint_a", Color("6f4a2a"))
		r.set_shader_parameter("tint_b", Color("85592a"))
		return r
	if slot.begins_with("x_paint_"):
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/paint.gdshader")
		r.set_shader_parameter("tex", tex("decal_" + slot.substr(8)))
		r.set_shader_parameter("wall_a", tex("brick_wall_a"))
		r.set_shader_parameter("wall_n", tex("brick_wall_n"))
		r.set_shader_parameter("grunge", tex("grunge"))
		r.set_shader_parameter("tile", tile_of("brick_wall"))
		r.set_shader_parameter("course", SLOTS["brick_wall"][3]["course"])
		return r
	if slot == "p_covers":
		var r := ShaderMaterial.new()
		r.shader = load("res://art/shaders/cover.gdshader")
		r.set_shader_parameter("tex_a", tex("p_covers_a"))
		r.set_shader_parameter("tex_n", tex("p_covers_n"))
		r.set_shader_parameter("grunge", tex("grunge"))
		return r
	if slot.begins_with("p_"):
		var t := ShaderMaterial.new()
		var cut: bool = PLANTS.has(slot)
		t.shader = load("res://art/shaders/plant.gdshader" if cut else "res://art/shaders/prop.gdshader")
		if cut:
			t.set_shader_parameter("tex", tex(slot + "_a"))
			for k in PLANTS[slot]:
				t.set_shader_parameter(k, PLANTS[slot][k])
		else:
			t.set_shader_parameter("tex_a", tex(slot + "_a"))
			t.set_shader_parameter("tex_n", tex(slot + "_n"))
			t.set_shader_parameter("grunge", tex("grunge"))
			for k in PROPS.get(slot, {}):
				t.set_shader_parameter(k, PROPS[slot][k])
		return t
	if slot == "tree_leaf" or slot == "tree_cluster":
		var q := ShaderMaterial.new()
		q.shader = load("res://art/shaders/leaf.gdshader")
		q.set_shader_parameter("tex", tex("leaf_lime" if slot == "tree_leaf" else "leaf_cluster"))
		q.set_shader_parameter("turned", 1.0)
		q.set_shader_parameter("tint", Vector3.ONE * 1.8)
		if slot == "tree_cluster":
			q.set_shader_parameter("flutter", 0.6)
			q.set_shader_parameter("lean", 1.5)
		return q
	if slot == "tree_bark":
		var q := ShaderMaterial.new()
		q.shader = load("res://art/shaders/bark.gdshader")
		q.set_shader_parameter("tint", Vector3(0.50, 0.48, 0.46))
		q.set_shader_parameter("tex_a", tex("bark_a"))
		q.set_shader_parameter("tex_n", tex("bark_n"))
		return q
	if not SLOTS.has(slot):
		push_warning("art: no material for slot " + slot)
		slot = "conc_wall"
	var d: Array = SLOTS[slot]
	var m := ShaderMaterial.new()
	m.shader = load(S % d[0])
	m.set_shader_parameter("tex_a", tex(d[1] + "_a"))
	m.set_shader_parameter("tex_n", tex(d[1] + "_n"))
	m.set_shader_parameter("tile_a", tile_of(d[1]))
	if d[2] != "":
		m.set_shader_parameter("tex_b", tex(d[2] + "_a"))
		m.set_shader_parameter("tex_bn", tex(d[2] + "_n"))
		m.set_shader_parameter("tile_b", tile_of(d[2]))
	m.set_shader_parameter("grunge", tex("grunge"))
	if d[3].has("moss"):
		m.set_shader_parameter("moss_a", tex("moss_a"))
	if d[0].contains("skated") or d[0] == "tile_worn" or d[3].has("kicks"):
		m.set_shader_parameter("marks_tex", tex("marks"))
	if (d[0].contains("skated") or d[0] == "tile_worn") and ResourceLoader.exists("res://art/light/traffic.res"):
		var tf: Texture2D = load("res://art/light/traffic.res")
		m.set_shader_parameter("traffic", tf)
		m.set_shader_parameter("traffic_box", tf.get_meta("box"))
	for k in d[3]:
		if k == "bake":
			continue                                 # what light bounces off, where the shader adds much of its own (tools/art/export.py)
		elif k == "mean":
			m.set_shader_parameter("tint", toward(d[1], d[3][k]))
		elif k == "mean_b":
			m.set_shader_parameter("tint_b", toward(d[2], d[3][k]))
		else:
			m.set_shader_parameter(k, d[3][k])
	return m


static func tile_of(n: String) -> float:
	return float(Info.TEX[n][0]) if Info.TEX.has(n) else 2.0


## Factor that moves a set's mean colour to an sRGB hex.
static func toward(n: String, hex: String) -> Vector3:
	var c := Color(hex).srgb_to_linear()
	var m: Vector3 = Info.TEX[n][1] if Info.TEX.has(n) else Vector3(0.5, 0.5, 0.5)
	return Vector3(c.r / maxf(m.x, 0.004), c.g / maxf(m.y, 0.004), c.b / maxf(m.z, 0.004))


static func clear() -> void:
	_cache.clear()
