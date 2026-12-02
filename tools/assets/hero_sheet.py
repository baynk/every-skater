#!/usr/bin/env python3
"""Compose research/asset_sheets/tex_00_heroes_low_sun.jpg from the Blender renders that bl_tex_hero.py left in work/assets/tex_render/."""
from PIL import Image, ImageDraw, ImageFont
import json, os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); R = ROOT + "/"; D = R + "work/assets/tex_render/"
ORDER = ["brick_paving_running__PavingStones152_red", "brick_paving_running__PavingStones123_muted", "brick_paving_running__brick_pavement_04", "brick_paving_running__brick_floor_02", "brick_paving_herringbone__PavingStones114_muted", "brick_paving_herringbone__herringbone_brick_03",
         "hex_pavers__PavingStones130_grey", "hex_pavers__hexagonal_concrete_paving", "granite_slab_kerb__Granite002B_grey", "granite_slab_kerb__granite_tile", "concrete_trowelled__concrete_floor_worn_001_light", "concrete_trowelled__brushed_concrete_grey", "concrete_cracked_slab__cracked_concrete_02_grey",
         "concrete_cracked_slab__damaged_concrete_floor_02", "concrete_board_marked__concrete_layers_02", "concrete_rough_stained__concrete_layers", "concrete_white_painted__peeling_painted_wall_white", "stone_rusticated__large_sandstone_blocks_01_grey", "brick_wall_red__red_brick_03", "brick_wall_red__factory_brick",
         "asphalt_worn__asphalt_02", "asphalt_patched__Asphalt021", "metal_painted_brown__PaintedMetal010_brown", "metal_painted_green__PaintedMetal010_green", "metal_painted_black__PaintedMetal014_black", "ground_leaf_litter__leaves_forest_ground", "ground_grass__leafy_grass", "ground_gravel__gravel_floor_02", "ground_mud_dry__mud_cracked_dry_riverbed_002"]
order = [o for o in ORDER if os.path.exists(D + o + ".jpg")]
W, H, C = 400, 272, 4; rows = -(-len(order) // C); F = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 13)
S = Image.new("RGB", (W * C, rows * (H + 20)), (14, 14, 14)); d = ImageDraw.Draw(S)
for i, o in enumerate(order):
    x, y = (i % C) * W, (i // C) * (H + 20); S.paste(Image.open(D + o + ".jpg").resize((W - 2, H)), (x, y + 20))
    m = json.load(open(R + "assets_src/textures/" + o + "/manifest.json")); d.text((x + 3, y + 3), f"{o.replace('__', '  ')}  [{m.get('rank')}]", fill=(255, 220, 160), font=F)
out = R + "research/asset_sheets/tex_00_heroes_low_sun.jpg"; q = 86
while True:
    S.save(out, quality=q, optimize=True)
    if os.path.getsize(out) < 690 * 1024: break
    q -= 4
print(S.size, os.path.getsize(out) // 1024, "KB q", q, len(order))
