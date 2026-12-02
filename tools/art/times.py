"""Frame times of the places in views.json, with the machine's load beside them.
   .venv/bin/python tools/art/times.py NAME [--only 01,14] [--modes 5k,5k1440,qhd]
   .venv/bin/python tools/art/times.py NAME --table                 (the table again, from work/art/log/times_NAME.json)
Each row is bench_ab.gd run once: the quarter-fastest frame of each place, vsync off, hero and HUD not in it. Other sessions load this machine,
so a time taken above a load of 4 is an upper bound and no evidence (AGENTS.md)."""
import argparse
import json
import os
import subprocess
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
LOG = os.path.join(ROOT, "work", "art", "log")
MODES = {
    "5k": ("5120x2880 screen, as set up (TAA, MetalFX spatial)", ["--sub", "5120x2880"]),
    "5k1440": ("5120x2880 screen, 1440 lines inside (TAA, MetalFX spatial)", ["--sub", "5120x2880", "--scale", "0.5"]),
    "qhd": ("2560x1440 window, as set up (MetalFX temporal)", ["--sub", "2560x1440"]),
}
VIEWS = "01_plaza_in,04_planter,09_basin,13_hall_pit,14_hall_windows,16_undercroft,20_outfall,24_levee"


def run(name, only, modes):
    rows = []
    for m in modes:
        out = os.path.join(LOG, "times_%s_%s.json" % (name, m))
        before = os.getloadavg()[0]
        cmd = ["godot", "--path", os.path.join(ROOT, "game"), "--resolution", "640x360", "--disable-vsync", "-s", "res://src/art/bench_ab.gd", "--",
               "--out", out, "--views", os.path.join(HERE, "views.json"), "--only", only, "--parts", "shadow"] + MODES[m][1]
        with open(os.path.join(LOG, "times_%s_%s.log" % (name, m)), "w") as f:
            subprocess.run(cmd, stdout=f, stderr=subprocess.STDOUT, timeout=900)
        rows.append(dict(mode=m, at=time.strftime("%d %b %H:%M"), load=[round(before, 1), round(os.getloadavg()[0], 1)], views=json.load(open(out))))
        json.dump(rows, open(os.path.join(LOG, "times_%s.json" % name), "w"), indent=1)


def table(name):
    rows = json.load(open(os.path.join(LOG, "times_%s.json" % name)))
    names = [v["name"] for v in rows[0]["views"]]
    print("| ms per frame (median) | " + " | ".join(n[:2] + n[2:].replace("_", " ") for n in names) + " | load before, after |")
    print("|---|" + "---|" * (len(names) + 1))
    for r in rows:
        by = {v["name"]: v for v in r["views"]}
        print("| %s, %s | " % (MODES[r["mode"]][0], r["at"]) + " | ".join("%.1f (%.1f)" % (by[n]["all"], by[n]["all_median"]) if n in by else "" for n in names) + " | %.0f, %.0f |" % tuple(r["load"]))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("name")
    ap.add_argument("--only", default=VIEWS)
    ap.add_argument("--modes", default="5k,5k1440,qhd")
    ap.add_argument("--table", action="store_true")
    a = ap.parse_args()
    if not a.table:
        run(a.name, a.only, a.modes.split(","))
    table(a.name)
