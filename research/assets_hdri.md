# HDRI skies: low, warm, autumn late afternoon

All are Poly Haven, CC0. Eight 4K Radiance files are in `assets_src/hdri/<id>/` (six candidates, two spares), each with a `manifest.json`.
44 candidates were measured at 1K first (`work/assets/hdri1k.json`); these eight were re-measured at 4K.
Sheets: `research/asset_sheets/hdri_lighting_1.jpg` (ranks 1-4) and `hdri_lighting_2.jpg` (ranks 5-8). Each shows the sky with the sun ringed, and an 18 % grey, a white, a chrome and a dark gloss ball on red-brown brick with a brick wall behind, the sun turned to come from camera left. Cycles, AgX, exposure set so a white card lying flat sits at the same level in all eight.

Rerun: `tools/assets/hdri_get.py`, `hdri_measure.py`, `bl_hdri.py` (Blender), `hdri_sheet.py`, `hdri_manifest.py`.

## Ranking

| # | id | sun elevation | sun azimuth (from left edge) | peak radiance | sun : sky | sun colour | taken | why |
|---|---|---|---|---|---|---|---|---|
| 1 | `table_mountain_1_puresky` | 12.8 deg | 229.5 | 119 240 | 7.1 | 4963 K | Jun 2016 | Pure sky, real broken cloud, clean sharp sun, no ground to hide. The horizon is ours to build. Sun is the least warm of the six, so tint the directional light (about 4300 K). |
| 2 | `lakes` | 8.4 deg | 215.9 | 67 079 | 4.7 | 3999 K | Mar 2019 | The one panorama that already looks like the place: a dam road between two lakes, bare orange trees, low hills, small clouds. Best if the far bank is to come from the sky. |
| 3 | `rolling_hills` | 9.1 deg | 216.0 | 151 138 | 6.3 | 4321 K | May 2021 | Crisp, warm, clear; gold grass and wooded hills on the horizon. Strongest "golden" brick of the set without turning orange. |
| 4 | `table_mountain_2_puresky` | 7.3 deg | 229.8 | 68 053 | 5.3 | 4487 K | Jun 2016 | Pure sky with big cumulus. Lowest sun: shadows about 8 times object height, so use it for a last-light variant. |
| 5 | `quarry_01_puresky` | 10.1 deg | 216.0 | 74 418 | 4.4 | 3857 K | Jun 2019 | Pure sky, clear, the most golden of the pure skies. Flat blue sky is dull when the camera looks up. |
| 6 | `hilly_terrain_01_puresky` | 11.4 deg | 215.9 | 25 693 | 1.2 | 4067 K | May 2019 | Pure sky, sun through thin high cloud: soft shadows. The hazy variant, not the main look. |
| spare | `autumn_hill_view` | 14.3 deg | 216.1 | 49 558 | 2.2 | 6279 K | Oct 2025 | Real October wooded hills, best backdrop for the far hills, but the sun is cool and veiled. Use as a background panorama only, lit by another sky. |
| spare | `spruit_sunrise` | 8.0 deg | 215.8 | 253 062 | 12.3 | 3658 K | May 2018 | Hardest, most orange light; a golden tree, mist and pylons. Over-warm as a base; good for a one-off filmed session. |

Peak radiance is the largest pixel luminance in the 4K file, in the file's own units. None of the eight clips at the sun: every peak is 25 000 or more against a sky of about 0.3 to 1.
Sun : sky is direct irradiance on a card facing the sun divided by sky irradiance on a level card (`E_sun_normal` / `E_sky_horizontal` in `work/assets/hdri4k.json`). Around 5 to 7 reads as clear low sun; 1 to 2 reads as thin cloud.
Sun colour is the correlated colour temperature of the pixels within the sun, with no correction for the photographer's white balance. Only compare them with each other.

## Numbers to wire it up in Godot

Panorama mapping used: `u = atan(x, -z) / 2 pi`, so the sun at azimuth `a` (degrees from the left edge) and elevation `e` is in direction `(sin a cos e, sin e, -cos a cos e)`. A `DirectionalLight3D` that matches has rotation `(-e, 180 - a, 0)`:

| id | light rotation (deg) | E_sun_normal | E_sky_horizontal | directional energy at sky energy 1 | ambient on a white card |
|---|---|---|---|---|---|
| table_mountain_1_puresky | (-12.8, -49.5, 0) | 3.73 | 0.52 | 1.19 | 0.17 |
| lakes | (-8.4, -35.9, 0) | 3.77 | 0.80 | 1.20 | 0.25 |
| rolling_hills | (-9.1, -36.0, 0) | 8.41 | 1.33 | 2.68 | 0.42 |
| table_mountain_2_puresky | (-7.3, -49.8, 0) | 3.36 | 0.63 | 1.07 | 0.20 |
| quarry_01_puresky | (-10.1, -36.0, 0) | 4.24 | 0.97 | 1.35 | 0.31 |
| hilly_terrain_01_puresky | (-11.4, -35.9, 0) | 2.48 | 2.04 | 0.79 | 0.65 |
| autumn_hill_view | (-14.3, -36.1, 0) | 4.94 | 2.22 | 1.57 | 0.71 |
| spruit_sunrise | (-8.0, -35.8, 0) | 12.42 | 1.01 | 3.95 | 0.32 |

Directional energy is `E_sun_normal / pi` (Godot lights a white card facing a light of energy 1.0 to radiance 1.0). That has not been checked in the engine: put a grey card in the scene and confirm before relying on it.

Cautions:
- The sun disc is in every file. If the panorama also feeds ambient and reflections, the sun is counted twice and the radiance map sparkles. Mask the disc (about 3 degrees around the sun) in the copy used for ambient and reflections, and let the directional light carry it.
- At 7 to 13 degrees the shadows are 4 to 8 times as long as the object is tall, so shadow distance and cascade splits matter more than usual, and the viaduct's shadow will cover much of the plaza. Choose the sun azimuth against the level plan first, then rotate the sky.
- For the three with ground (`lakes`, `rolling_hills`, `autumn_hill_view`), the camera stood about 1.5 to 2 m up. Use them only as a far horizon.

## Recommendation

Ship with `table_mountain_1_puresky` and the directional light warmed to about 4300 K, with the wooded hills built as geometry. If there is no time to build the far bank, use `lakes` turned so the dam road points away from the plaza. Keep `hilly_terrain_01_puresky` for a soft evening.
