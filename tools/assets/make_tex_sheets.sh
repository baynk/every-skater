#!/bin/zsh
# Rebuild every texture contact sheet in research/asset_sheets (needs assets_src/textures from get_textures.py)
cd "$(dirname "$0")/../.." || exit 1
P=(.venv/bin/python -I tools/assets/tex_sheet.py)
O=research/asset_sheets
$P $O/tex_01_paving.jpg brick_paving hex_pavers granite_slab concrete_trowelled concrete_cracked --cols 5
$P $O/tex_02_concrete_stone_walls.jpg concrete_board concrete_rough concrete_white plaster_painted stone_rusticated --cols 5
$P $O/tex_03_brick_tile_roads.jpg brick_wall tile_glazed floor_mosaic asphalt --cols 5
$P $O/tex_04_metal.jpg metal_ --cols 5
$P $O/tex_05_roof_wood_fence.jpg roof_ wood_ fence_ bark --cols 5
$P $O/tex_06_natural_ground.jpg ground_ moss --cols 5
$P $O/tex_07_leaves_grass_alpha.jpg leaf_ grass_blades cardboard --alpha --cols 5 --tw 320 --th 320
$P $O/tex_08_decals_alpha.jpg decal_ --alpha --cols 6 --tw 280 --th 280
$P $O/tex_09_imperfection_masks.jpg imperfection --alpha --cols 5 --tw 300 --th 300
