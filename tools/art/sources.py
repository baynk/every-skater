"""research/sources_art.md: every borrowed thing that ships in game/art, where it came from, its licence and what was done to it.
Facts come from what the build recorded (work/art/tex/tex.json) and from the assets desk's list. .venv/bin/python tools/art/sources.py"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world import OUT, ROOT, WORK

CHANGED = {"CC0": "recoloured, flattened, repacked", "CC BY": "reduced, recoloured, levels of detail made, textures repacked"}
MODELS = {"bistro_linde_tree": "trunk slimmed and lifted, leaves re-coloured for autumn, leaf cards re-drawn as clumps for distance, impostors drawn",
          "oak_trees": "used only to draw the far trees' cards", "oak_tree_full": "used only to draw the far trees' cards", "poplar_tree": "used only to draw the far trees' cards"}
OWN = [("world meshes, trims, letters, trusses, switchboard, generator, crane, pipes, lamps, gratings", "tools/art/geometry.py, dress.py, hallfit.py, lamps.py, meshkit.py"),
       ("ivy (layout and stems), spruces (needle by needle), river, land, far bank, ridges, pylons", "tools/art/ivy.py, spruce.py, land.py"),
       ("the dams beyond the walls, their light and dirt, falling water, mist; pavement lights", "tools/art/dam.py, lamps.py, game/art/shaders/{dam,mist,vault}.gdshader"),
       ("marble, mosaic, checker layout, grunge, wheel marks, wax and scratches, waves, stains' layout", "tools/art/textures.py, decals.py"),
       ("painted letters and figures (set in DINish), stripes, runs of rust and green, coats of paint, drifts of leaves, wet patches and what they mirror", "tools/art/letters.py, paintwork.py, coats.py, drifts.py, puddles.py, gd/mirror.gd"),
       ("signs, enamel plates, gauges, frieze, gable and gate lettering, mottoes, set in DINish (SIL OFL 1.1, game/fonts)", "tools/art/signs.py, plates.py, paintwork.py, bl_text.py"),
       ("tie plates, hooks, swan-neck lamps, pool tiles and the tiles of the hall's bowl", "tools/art/plates.py, tiles.py"),
       ("what stands about: hut, trailer, timber, barriers, pallets, pipes, crates, stop logs", "tools/art/things.py"),
       ("lightmap, masks, irradiance volume, light shafts, height map, traffic map", "tools/art/bl_bake.py, light.py, masks.py, probes.py, shafts.py, air.py, traffic.py"),
       ("the hamlet over the water with its boathouse, barge and smoke; the rectifier behind its bars (drawn from what such bulbs looked like, no borrowed picture)", "tools/art/hamlet.py, cuts.py, game/src/art/rectifier.gd, game/art/shaders/{cell,bulb,arc}.gdshader"),
       ("who stands and works in the hall and on the crest: people of the figure the game has, their clothes", "tools/art/people.py"),
       ("shaders", "game/art/shaders")]


def sky_names():
    s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "sky.py")).read()
    return re.findall(r'name="([a-z0-9_]+)"', s) or re.findall(r'"name": "([a-z0-9_]+)"', s)


def rows():
    tex = json.load(open(os.path.join(WORK, "tex", "tex.json")))
    ship = {f[:-4] for f in os.listdir(os.path.join(OUT, "tex")) if f.endswith(".res")}
    by, missing = {}, []
    for f in sorted(ship):
        n = re.sub(r"_[an]$", "", f)
        t = tex.get(n) or tex.get(f)
        if t is None or not t.get("from"):
            if n not in ("marble", "mosaic", "grunge", "marks", "wear_edge", "waves", "dam_light"):
                missing.append(f)
            continue
        for q in t["from"]:
            if q.get("author") == "this project":
                continue
            k = (q["id"], q["author"], q["licence"], q.get("page", ""))
            by.setdefault(k, set()).add("tex/%s.res" % f)
    return by, missing


def main():
    by, missing = rows()
    src = open(os.path.join(ROOT, "research", "sources_assets.md")).read()
    out = ["# Sources: what ships in game/art", "", "Written by `tools/art/sources.py`; do not edit by hand. Facts come from the build's record (`work/art/tex/tex.json`) and `research/sources_assets.md`.", "",
           "CC BY 4.0 asks for credit and a note that the work was changed: both are in this table. Nothing here is share-alike or non-commercial.", "",
           'Credit for the tree: "Amazon Lumberyard Bistro, Open Research Content Archive (ORCA)", July 2017, CC BY 4.0 (https://developer.nvidia.com/orca/amazon-lumberyard-bistro).', "",
           "| Source | Author | Licence | URL | What was done | Ships in game/art |", "|---|---|---|---|---|---|"]
    for (i, a, l, p), fs in sorted(by.items(), key=lambda x: (not x[0][2].startswith("CC BY"), x[0][0].lower())):
        did = MODELS.get(i) or CHANGED["CC BY" if l.startswith("CC BY") else "CC0"]
        also = ", props/props.res" if any("/p_" in f for f in fs) or i == "bistro_linde_tree" else ""
        out.append("| %s | %s | %s | %s | %s | %s%s |" % (i, a, l, p, did, ", ".join(sorted(fs)), also))
    for n in sky_names():
        m = re.search(r"^\| hdri/%s[^|]*\|[^|]*\|([^|]*)\|([^|]*)\|([^|]*)\|" % n, src, re.M)
        a, l, u = (x.strip() for x in m.groups()) if m else ("Poly Haven", "CC0 1.0", "https://polyhaven.com/a/" + n)
        out.append("| %s | %s | %s | %s | turned and warped so that its sun matches ours, sun disc removed, land and sky joined | sky/sky.res, sky/strip.res, light/*.res |" % (n, a, l, u))
    out += ["", "## Made here", ""] + ["- %s (`%s`)" % x for x in OWN]
    if missing:
        out += ["", "## No record (to be found)", ""] + ["- tex/%s.res" % f for f in missing]
    open(os.path.join(ROOT, "research", "sources_art.md"), "w").write("\n".join(out) + "\n")
    lic = {}
    for k in by:
        lic[k[2]] = lic.get(k[2], 0) + 1
    print(len(by), "sources", lic, "without a record:", missing)


if __name__ == "__main__":
    main()
