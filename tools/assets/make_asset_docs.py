#!/usr/bin/env python3
"""Writes the asset research files from the manifests beside each asset, so every number in them can be rerun.

usage: make_asset_docs.py [textures] [models] [music] [sources]      (default: all four)
  research/assets_textures.md   ranked sets per slot        from assets_src/textures/*/manifest.json, _rejected.json
  research/assets_models.md     ranked models per group     from assets_src/models/*/manifest.json, work/assets/model_render/*.json, obj_picks.REJECTED
  research/music.md             ranked tracks per feel      from assets_src/music/*/manifest.json, tools/assets/music_notes.json, music_rejected.json
  research/sources_assets.md    every file, author, licence from all of the above and assets_src/hdri
"""
import glob, json, os, re, sys, datetime
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); A = ROOT + "/assets_src/"; R = ROOT + "/research/"
what = sys.argv[1:] or ["textures", "models", "music", "sources"]


def load(sub): return {os.path.basename(os.path.dirname(p)): json.load(open(p)) for p in sorted(glob.glob(f"{A}{sub}/*/manifest.json"))}
def cell(s): return re.sub(r"\s+", " ", str(s if s is not None else "")).replace("|", "/").strip()
def mb(d): return sum(os.path.getsize(os.path.join(p, f)) for p, _, fs in os.walk(d) for f in fs) / 1e6
def table(head, rows): return "| " + " | ".join(head) + " |\n|" + "---|" * len(head) + "\n" + "".join("| " + " | ".join(cell(c) for c in r) + " |\n" for r in rows)
def write(name, txt): open(R + name, "w").write(txt.rstrip() + "\n"); print("wrote", R + name, len(txt.split()), "words")


# ---------------------------------------------------------------- textures
SLOTS = [("Ground", [("brick_paving_running", "Brick paving, running bond"), ("brick_paving_herringbone", "Brick paving, herringbone"), ("hex_pavers", "Hexagonal pavers"), ("granite_slab_kerb", "Granite slab and kerb"),
                     ("concrete_trowelled", "Smooth trowelled concrete"), ("concrete_cracked_slab", "Old cracked slab"), ("asphalt_worn", "Asphalt, worn"), ("asphalt_patched", "Asphalt, patched"), ("floor_mosaic_terrazzo", "Mosaic and terrazzo floor")]),
         ("Walls", [("stone_rusticated", "Sandstone, rusticated blocks"), ("concrete_board_marked", "Board-marked concrete"), ("concrete_rough_stained", "Rough cast concrete, stained"), ("concrete_white_painted", "White-painted concrete, chipped"),
                    ("plaster_painted_brick", "Plaster and painted brick"), ("brick_wall_red", "Red-brown brick wall"), ("brick_wall_buff", "Buff brick wall"), ("tile_glazed_wall", "Glazed wall tile, cream and green")]),
         ("Metal", [("metal_painted_brown", "Painted steel, viaduct brown"), ("metal_painted_green", "Painted steel, dark green"), ("metal_painted_black", "Painted steel, black"), ("metal_painted_donor", "Recolour source"), ("metal_rusty", "Rusty steel"),
                    ("metal_galvanised", "Galvanised steel"), ("metal_riveted_plate", "Steel plate"), ("metal_diamond_plate", "Diamond plate"), ("metal_walkway_grating", "Walkway grating (alpha)"), ("metal_corrugated", "Corrugated sheet"),
                    ("metal_verdigris", "Copper and verdigris"), ("metal_wrought_iron", "Wrought iron")]),
         ("Roof, wood, fence, bark", [("roof_slate", "Slate roof"), ("wood_weathered", "Weathered planks"), ("wood_plywood", "Plywood"), ("fence_chainlink", "Chain-link (alpha)"), ("bark", "Tree bark")]),
         ("Natural ground", [("ground_gravel", "Gravel"), ("ground_mud_dry", "Dry silt, drained basin"), ("ground_grass", "Grass"), ("ground_leaf_litter", "Autumn leaf litter"), ("moss", "Moss")]),
         ("Leaves and grass with alpha", [("leaf_atlas_autumn", "Autumn leaf atlases"), ("leaf_atlas_green", "Green leaf atlases"), ("leaf_ivy", "Ivy leaves"), ("grass_blades", "Grass blades"), ("cardboard_set", "Cardboard pieces")]),
         ("Decals with alpha", [("decal_cracks", "Cracks"), ("decal_tar", "Tar lines"), ("decal_paint_chips", "Paint peel"), ("decal_rust_streaks", "Rust streaks"), ("decal_leaks", "Water leaks"), ("decal_dirt_band", "Dirt and splash bands"), ("decal_scuffs", "Scuffs"),
                               ("decal_asphalt_damage", "Asphalt damage and patches"), ("decal_manhole", "Manhole covers"), ("decal_road_paint", "Worn road paint"), ("decal_tape", "Tape"), ("decal_gum", "Gum"), ("decal_paving_edge", "Paving edge")]),
         ("Masks (grey, for wear and wetness)", [("imperfection_puddle", "Puddles"), ("imperfection_dust", "Dust"), ("imperfection_drips", "Drips"), ("imperfection_streaks", "Streaks"), ("imperfection_water_spots", "Water spots"),
                                                ("imperfection_splatter", "Splatter"), ("imperfection_scratches", "Scratches"), ("imperfection_smear", "Smears")])]
SHEETS_TEX = {"Ground": "tex_01_paving.jpg, tex_03_brick_tile_roads.jpg", "Walls": "tex_02_concrete_stone_walls.jpg, tex_03_brick_tile_roads.jpg", "Metal": "tex_04_metal.jpg", "Roof, wood, fence, bark": "tex_05_roof_wood_fence.jpg", "Natural ground": "tex_06_natural_ground.jpg",
              "Leaves and grass with alpha": "tex_07_leaves_grass_alpha.jpg", "Decals with alpha": "tex_08_decals_alpha.jpg", "Masks (grey, for wear and wetness)": "tex_09_imperfection_masks.jpg"}


def textures():
    T = load("textures"); rej = json.load(open(A + "textures/_rejected.json")); byslot = {}
    for d, m in T.items(): byslot.setdefault(m["slot"], []).append((m.get("order", 99), d, m))
    n4 = sum(m.get("res") == "4k" for m in T.values())
    o = [f"""# Textures

{len(T)} PBR sets kept in `assets_src/textures/<slot>__<asset>/` ({mb(A + 'textures') / 1000:.2f} GB; {n4} at 4K, the rest 2K or the largest size offered). Every set is CC0 1.0: {sum(m['source'] == 'Poly Haven' for m in T.values())} straight from Poly Haven, {sum(m['source'] == 'ambientCG' for m in T.values())} from ambientCG, {sum('+' in m['source'] for m in T.values())} combined from two sources.
{sum('made_by' in m for m in T.values())} of them were recoloured or cut from those scans by scripts in `tools/assets/` (`retint_paint.py`, `retint_sets.py`, `make_decals.py`); the manifest names the original.
Rank A means use it, B second choice or variation, C only for a special case. The ranking was made after looking at the sheets below and at 29 of the sets rendered in Blender under the chosen low-sun HDRI (`asset_sheets/tex_00_heroes_low_sun.jpg`).
Normal maps are OpenGL (Y up), which is what Godot wants. "Tile" is the width of one repeat in metres; a dash means the library does not publish it, so measure it against a known object.
Rebuild this file: `.venv/bin/python -I tools/assets/make_asset_docs.py textures`. Refetch any set: `tools/assets/get_textures.py`. The verdicts live in `tools/assets/tex_verdict.py`.

## Picks in one table
"""]
    rows = []
    for g, slots in SLOTS:
        for s, label in slots:
            it = sorted(byslot.get(s, []))
            if s == "metal_painted_donor" or not it: continue
            a = [d.split("__")[1] for _, d, m in it if m.get("rank") == "A"]; b = [d.split("__")[1] for _, d, m in it if m.get("rank") == "B"]
            rows.append((label, ", ".join(a) or "none", ", ".join(b)))
    o.append(table(("Slot", "A", "B"), rows))
    done = set()
    for g, slots in SLOTS:
        o.append(f"\n## {g}\n\nSheet: `research/asset_sheets/{SHEETS_TEX[g]}`\n\n")
        rows = []
        for s, label in slots:
            for k, (_, d, m) in enumerate(sorted(byslot.get(s, []))):
                done.add(d); t = m.get("tile_m")
                rows.append((label if k == 0 else "", m.get("rank"), f"`{d}`", m.get("res", ""), "" if t is None and m.get("maps", {}).get("opacity") else (t if t is not None else "-"), " ".join(sorted(m.get("maps", {}))), m.get("verdict", "")))
        o.append(table(("Slot", "Rank", "Folder", "Res", "Tile m", "Maps", "Verdict after looking"), rows))
    left = sorted(set(T) - done)
    if left: o.append("\nNot placed in a slot: " + ", ".join(left) + "\n")
    o.append("""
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

""")
    o.append(table(("Set", "Why"), [(f"{d} ({v['source']})", v["why"]) for d, v in sorted(rej.items())]))
    write("assets_textures.md", "".join(o))


# ---------------------------------------------------------------- models
GROUPS = [("waterworks", "Waterworks, power station, river"), ("railway", "Railway"), ("street", "Street and yard"), ("light", "Lamps"), ("crates", "Barrels, crates, cans"), ("skaters", "What the skaters left"), ("litter", "Litter"), ("trees", "Trees"), ("plants", "Plants, grass, leaves, dead wood"), ("rocks", "Rocks"), ("backdrop", "Backdrop")]


def lic(s): return "CC0" if "CC0" in s else s


def models():
    M = load("models"); J = {}
    for d in M:
        p = f"{ROOT}/work/assets/model_render/{d}.json"; m = M[d]
        s = json.load(open(p)) if os.path.exists(p) else {}
        dims = s.get("dims") or m.get("dims_m") or [x / 1000 for x in m.get("dims_mm", [])]
        J[d] = dict(tris=s.get("tris") or m.get("tris") or m.get("tris_placed") or 0, tex=s.get("tex_max", m.get("tex_max", 0)), dims=dims)
        if not m.get("render") and s: m["render"] = dict(tris=s["tris"], tex_max=s["tex_max"], dims_m=s["dims"]); json.dump(m, open(f"{A}models/{d}/manifest.json", "w"), indent=1)
        elif m.get("render") and not s: J[d] = dict(tris=m["render"]["tris"], tex=m["render"]["tex_max"], dims=m["render"]["dims_m"])
    cc0 = sum("CC0" in m["licence"] for m in M.values())
    o = [f"""# Models

{len(M)} models kept in `assets_src/models/<name>/` as .glb ({mb(A + 'models') / 1000:.2f} GB), textures at 1K or 2K. Licences: {cc0} CC0 1.0 (Poly Haven), {len(M) - cc0} CC BY 4.0 ({sum('Objaverse' in m['source'] for m in M.values())} from Objaverse 1.0, which mirrors Sketchfab uploads with their licence, and {sum('Bistro' in m['source'] for m in M.values())} props out of Amazon Lumberyard Bistro).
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

"""]
    for g, label in GROUPS:
        it = sorted(((M[d].get("rank", "?"), d) for d in M if M[d].get("group") == g))
        if not it: continue
        o.append(f"## {label} ({len(it)})\n\n")
        rows = []
        for rk, d in it:
            m, j = M[d], J[d]
            rows.append((rk, f"`{d}`", f"{j['tris']:,}", j["tex"] or "none", " x ".join(f"{x:.2f}" for x in j["dims"]), lic(m["licence"]), m.get("author", ""), m.get("verdict", "")))
        o.append(table(("Rank", "Name", "Triangles", "Texture px", "Size m", "Licence", "Author", "Verdict after looking"), rows) + "\n")
    sys.path.insert(0, ROOT + "/tools/assets"); ns = {}
    try:
        src = open(ROOT + "/tools/assets/obj_picks.py").read(); exec(compile(src, "obj_picks.py", "exec"), ns)      # own file: holds the REJECTED notes
    except Exception as e: print("obj_picks:", e)
    o.append("""## What is missing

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

""")
    rj = [(k, v) for k, v in ns.get("REJECTED", {}).items()]
    rj += [("grass_bermuda_01", "Poly Haven; the blades are exported opaque with no alpha and render as dark lumps")]
    o.append(table(("Model", "Why"), sorted((k, v if isinstance(v, str) else json.dumps(v)) for k, v in rj)))
    write("assets_models.md", "".join(o))


# ---------------------------------------------------------------- music
def music():
    p = ROOT + "/tools/assets/music_notes.json"
    if not os.path.exists(p): print("no music notes yet"); return
    N = json.load(open(p)); MU = load("music")
    rows = sorted(MU.items(), key=lambda kv: kv[1].get("order", 99))
    by = ", ".join(str(m["order"]) for _, m in rows if m["licence_short"].startswith("BY ")); bysa = ", ".join(str(m["order"]) for _, m in rows if m["licence_short"].startswith("BY-SA"))
    o = [N["intro"].format(n=len(rows), gb=mb(A + "music") / 1000, by=by, bysa=bysa, ai=sum(1 for _, m in rows if m.get("source_says_ai_generated") == "No"), noai=sum(1 for _, m in rows if not m.get("source_says_ai_generated"))) + "\n\n## Shortlist, ranked\n\n"]
    def f(m, k, n=1): v = m.get("analysis", {}).get(k); return "-" if v is None else f"{v:.{n}f}"
    o.append(table(("#", "Feel", "Artist", "Title", "Length", "Tempo", "LUFS-I", "Loudness range", "Peak to loudness", "Voice", "Licence", "Licence check", "Gain to -16 LUFS"),
                   [(m.get("order"), m["feel"], m["artist"], m["title"], "%d:%02d" % divmod(round(m["analysis"]["dur"]), 60), f(m, "tempo", 0), f(m, "lufs"), f(m, "lra"), f(m, "plr"), m.get("voice", ""), m["licence_short"], m.get("licence_grade", ""), "%+.1f dB" % (-16 - m["analysis"]["lufs"])) for _, m in rows]))
    o.append("\n" + N["how_measured"] + "\n\n## Track by track\n\n")
    for d, m in rows:
        a = m["analysis"]
        o.append(f"### {m['order']}. {m['artist']}, \"{m['title']}\" ({m['feel']})\n\n{m['verdict']}\n\n"
                 f"- File: `assets_src/music/{d}/{m['file']}` ({m['format']}, {m['mb']} MB), from {m['original']}\n- Licence: {m['licence']} ({m['licence_url']}), check grade {m.get('licence_grade')}\n- Pages read: {m['checked']}\n- Source says: genres {m.get('source_genres') or 'not listed'}, released {m.get('source_released') or m['year']}, AI generated: {m.get('source_says_ai_generated') or 'not stated'}; Free Music Archive plays {m.get('fma_plays') or 'not listed'}, downloads {m.get('fma_downloads') or 'not listed'}\n- Who plays: {m.get('players')}\n- Voice: {m.get('voice_note') or m.get('voice')}\n"
                 f"- Measured: {'%d:%02d' % divmod(round(a['dur']), 60)}, tempo estimate {f(m, 'tempo', 0)} BPM, {f(m, 'lufs')} LUFS integrated, loudness range {f(m, 'lra')} LU, peak to loudness {f(m, 'plr')} dB, true peak {f(m, 'true_peak')} dBTP, clipped samples {a.get('clip_ppm', 0)} per million, 99.95% of the energy below {a.get('rolloff_hz', 0) / 1000:.1f} kHz, left and right correlate {m['stereo']['lr_corr']:.3f} (1.000 is mono)\n- Edit notes: {m.get('edit', '')}\n- Credit line: {m['credit']}\n" + (f"- Caution: {m['caution']}\n" if m.get("caution") else "") + "\n")
    o.append(N["outro"])
    rp = ROOT + "/tools/assets/music_rejected.json"
    if os.path.exists(rp):
        o.append("\n\n## Looked at and not used\n\n" + table(("Track", "Why"), sorted(json.load(open(rp)).items())))
    write("music.md", "".join(o))


# ---------------------------------------------------------------- sources
def sources():
    rows = []
    for d, m in load("textures").items(): rows.append(("textures/" + d, f"PBR set, {m['slot'].replace('_', ' ')}" + (f", changed by {os.path.basename(m['made_by'])}" if m.get("made_by") else ""), m.get("author"), m["licence"], m["page"], m["date"]))
    for d, m in load("hdri").items(): rows.append(("hdri/" + d, "HDRI " + m["id"], m["author"], m["licence"], m["page"], m["date"]))
    for d, m in load("models").items(): rows.append(("models/" + d, "Model: " + m["name"] + (f" ({m['changes']})" if m.get("changes") else ""), m.get("author"), m["licence"], m["page"], m["date"]))
    for d, m in load("music").items(): rows.append(("music/" + d, f"Music: {m['artist']} - {m['title']} ({m.get('album', '')})", m["artist"], m["licence"] + " " + m["licence_url"], m["page"], m["date"]))
    cc = {}
    for r in rows: cc[r[3].split(" http")[0]] = cc.get(r[3].split(" http")[0], 0) + 1
    o = ["# Sources: borrowed assets\n\nWritten by `tools/assets/make_asset_docs.py` from the manifests. One row per asset; `File` is the folder under `assets_src/`. Dates are the day it was downloaded.\n\nBy licence: " + ", ".join(f"{k} {v}" for k, v in sorted(cc.items())) + ".\n\n"
         "CC BY and CC BY-SA require credit: use the Author column and the URL. CC BY-SA also asks that adaptations are shared alike, and for music its text counts setting the track to moving pictures as an adaptation (3.0 and 4.0 both say so), so a video cut to a BY-SA track must itself be BY-SA: see `research/music.md`.\n\n"
         "Amazon Lumberyard Bistro credit: \"Amazon Lumberyard Bistro, Open Research Content Archive (ORCA)\", July 2017, CC BY 4.0 (https://developer.nvidia.com/orca/amazon-lumberyard-bistro); the original licence text is in `assets_src/models/_bistro/`.\n\n"]
    o.append(table(("File", "What", "Author", "Licence", "URL", "Date"), rows))
    write("sources_assets.md", "".join(o))


for w in what: globals()[w]()
