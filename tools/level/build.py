"""Build the level: blender -b --factory-startup -P tools/level/build.py -- [--zones a,b] [--no-export] [--shots set] [--out dir]

Writes game/level/{col.bin,col.json,edges.json,meta.json,vis/*.glb} and work/level/build.npz (for check.py and plan.py).
"""
import argparse
import importlib
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import numpy as np  # noqa: E402

IDS = os.path.join(HERE, "ids.json")                # the number of every obstacle that ever was, by zone and name
ZONES = ["plaza", "doubleset", "forecourt", "basin", "penstocks", "hall", "terrace", "channel", "elbow", "spillway", "haulroad", "outfall", "fishladder", "bounds", "props"]


def make(names):
    import kit
    w = kit.World(json.load(open(IDS)) if os.path.exists(IDS) else {})
    for n in names:
        fn = os.path.join(HERE, "zones", n + ".py")
        if not os.path.exists(fn):
            print("  (no zone file yet: %s)" % n)
            continue
        t = time.time()
        importlib.import_module("zones." + n).build(w)
        print("  built %-11s %.2f s" % (n, time.time() - t))
    return w


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--zones", default="")
    ap.add_argument("--no-export", action="store_true")
    ap.add_argument("--no-edges", action="store_true")
    ap.add_argument("--shots", default="")
    ap.add_argument("--out", default=os.path.join(ROOT, "game", "level"))
    ap.add_argument("--work", default=os.path.join(ROOT, "work", "level"))
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    t0 = time.time()
    names = [n for n in (a.zones.split(",") if a.zones else ZONES) if n]
    w = make(names)
    import places
    places.add(w)
    import edgefind
    import export
    data = export.collect(w)
    nvis = sum(len(p["t"]) for z in w.zones.values() for p in z.vis)
    print("collision %d triangles (%d parts), visual %d triangles" % (len(data[1]), sum(len(z.col) for z in w.zones.values()), nvis))
    es = []
    if not a.no_edges:
        log = {}
        t = time.time()
        es = edgefind.find(w, edgefind.Col(w, data), log)
        print("edges %d, %.0f m; %s (%.1f s)" % (len(es), sum(e.length() for e in es), log, time.time() - t))
    if not a.no_export:
        t = time.time()
        export.collision(w, a.out, data)
        export.edges(w, es, a.out)
        export.meta(w, a.out, es)
        flat = export.flatten(w)
        st = export.visuals(w, a.out, flat=flat)
        print("exported %d glb, %d triangles, %.1f MB (%.1f s)" % (len(st), sum(s["tris"] for s in st.values()), sum(s["bytes"] for s in st.values()) / 1e6, time.time() - t))
        os.makedirs(a.work, exist_ok=True)
        export.dump(w, data, es, os.path.join(a.work, "build.npz"), flat)
        if a.out == ap.get_default("out"):
            json.dump(dict(sorted(w.ids.items(), key=lambda q: q[1])), open(IDS, "w"), indent=0)
    if a.shots:
        import preview
        preview.run(w, es, a.shots.split(","), a.work)
    print("BUILD done in %.1f s" % (time.time() - t0))


main()
