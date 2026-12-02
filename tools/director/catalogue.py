#!/usr/bin/env python3
"""The catalogue: the best moments of every kind (moments.py --out) put into a folder of their own, with a strip of each from the game's own camera.

    catalogue.py MOMENTS.json OUT_DIR [--top 1] [--only KIND,KIND] [--strips] [--plain] [--game DIR] [--port 7967] [--why WHY.json]

OUT_DIR/<kind>_<n>.json    the tape (plays with --tape=), as it was found
OUT_DIR/<kind>_<n>.jpg     six pictures a second of it (--strips)
OUT_DIR/catalogue.json     for every moment: kind, tape, at, secs, tricks, points, why
OUT_DIR/catalogue.txt      the same to read
WHY.json: {"<kind>_<n>": "why it is good, in words, by somebody who has looked at it"}; what nobody has looked at says so.
"""
import argparse, json, os, shutil, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
ap.add_argument("moments")
ap.add_argument("out")
ap.add_argument("--top", type=int, default=1)
ap.add_argument("--only", default="")
ap.add_argument("--strips", action="store_true")
ap.add_argument("--plain", action="store_true")
ap.add_argument("--game", default="")
ap.add_argument("--port", default="7967")
ap.add_argument("--why", default="")
ap.add_argument("--secs", type=float, default=10.0)
a = ap.parse_args()
best = json.load(open(a.moments))
why = json.load(open(a.why)) if a.why else {}
os.makedirs(a.out, exist_ok=True)
rows = []
for kind, list_ in best.items():
    if a.only and kind not in a.only.split(","):
        continue
    for n, m in enumerate(list_[: a.top]):
        key = "%s_%d" % (kind, n)
        tape = os.path.join(a.out, key + ".json")
        shutil.copy(m["tape"], tape)
        run = json.load(open(tape))
        rows.append({"key": key, "kind": kind, "tape": os.path.relpath(tape, os.path.join(here, "..", "..")), "found_as": os.path.basename(m["tape"]), "at": m["t"], "secs": a.secs, "rating": m["rating"],
                     "points": sum(t[4] for t in m["tricks"]), "run_total": run["total"], "start": run["at"].get("name", ""), "tricks": [[round(t[0] - m["t"], 2), round(t[1] - m["t"], 2), t[2], t[3], t[4]] for t in m["tricks"]], "why": why.get(key, "")})
        if a.strips and not os.path.exists(os.path.join(a.out, key + ".jpg")):
            cmd = [sys.executable, os.path.join(here, "strip.py"), tape, os.path.join(a.out, key), "%.2f,%.1f,6" % (m["t"], a.secs), "--cols", "10", "--width", "320", "--port", a.port]
            cmd += ["--plain"] if a.plain else []
            cmd += ["--game", a.game] if a.game else []
            r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            made = os.path.join(a.out, "%s_%s.jpg" % (key, ("%.1f" % m["t"]).replace(".", "p")))
            if os.path.exists(made):
                os.rename(made, os.path.join(a.out, key + ".jpg"))
            else:
                print("no strip of %s: %s" % (key, r.stdout[-300:]))
json.dump(rows, open(os.path.join(a.out, "catalogue.json"), "w"), indent=1)
with open(os.path.join(a.out, "catalogue.txt"), "w") as f:
    for r in rows:
        f.write("%s  (%s)  %s at %.2f s of %s\n   %s\n" % (r["key"], r["start"], r["tape"], r["at"], r["found_as"], r["why"] or "(nobody has looked at it yet)"))
        for t in r["tricks"]:
            f.write("      %6.2f-%6.2f  %-44s %4d  %s\n" % (t[0], t[1], t[2], t[4], t[3]))
print("%d moments" % len(rows))
