#!/usr/bin/env python3
"""Measure every downloaded BVH clip and write research/mocap_index.tsv.

  .venv/bin/python -I tools/char/mocap_index.py

Columns: set, file, frames, fps, seconds, hip height at start / lowest / end and lowest head height (all as a share of the
standing hip height), metres travelled by the hips on the ground, and the collection's own description of the clip.
"""
import glob, html, os, re, sys
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools/char"))
from bvh import load, fk
MC = os.path.join(ROOT, "assets_src/mocap")


def desc_cmu():
    d = {}
    for l in open(MC + "/cmu_bvh/cmu-mocap-index-text.txt", errors="ignore"):
        m = re.match(r"\s*(\d+_\d+)\s+(.*)", l.strip())
        if m:
            d[m.group(1)] = m.group(2).strip()
    return d


def desc_koeln():
    d = {}
    p = MC + "/koeln_bvh/_listing.tsv"
    for l in open(p, encoding="utf8") if os.path.exists(p) else []:
        c = l.rstrip("\n").split("\t")
        d[c[0]] = c[1]
    return d


def desc_100():
    S = {"ID": "idle", "FW": "walk forward", "BW": "walk backward", "SW": "sidestep walk", "FR": "run forward", "BR": "run backward", "SR": "sidestep run", "TR1": "transitions"}

    def f(n):
        a, b = n.rsplit("_", 1); return f"{a} style, {S.get(b, b)}"
    return f


dc, dk, d1 = desc_cmu(), desc_koeln(), desc_100()
rows = []
for st, pat in (("CMU", "cmu_bvh"), ("100STYLE", "100style_bvh"), ("TH Koeln", "koeln_bvh"), ("ACCAD", "accad_bvh")):
    for p in sorted(glob.glob(f"{MC}/{pat}/**/*.bvh", recursive=True)):
        n = os.path.basename(p)[:-4]
        try:
            b = load(p)
        except Exception as e:
            print("skip", p, e); continue
        X, _ = fk(b, step=max(1, int(round(1 / b["dt"] / 30))))
        j = [x.lower() for x in b["names"]]
        hip = 0
        head = next((i for i, x in enumerate(j) if "head" in x), len(j) - 1)
        up = 1
        foot = [i for i, x in enumerate(j) if ("foot" in x or "ankle" in x) and "end" not in x]
        s0 = 1 if st == "CMU" and len(X) > 2 else 0                       # CMU: first frame is an added T pose
        ref = X[0, hip, up] - X[0, foot, up].min() if st == "CMU" else np.percentile(X[:, hip, up] - X[:, foot, up].min(1), 97)
        floor = np.percentile(X[s0:, foot, up].min(1), 3)
        h = (X[s0:, hip, up] - floor) / ref; hd = (X[s0:, head, up] - floor) / ref
        unit = .92 / ref                                                 # metres per file unit, from a 0.92 m hip
        path = np.linalg.norm(np.diff(X[s0::5, hip][:, [0, 2]], axis=0), axis=1).sum() * unit
        ds = dc.get(n, "") if st == "CMU" else dk.get(n, "") if st == "TH Koeln" else d1(n) if st == "100STYLE" else os.path.relpath(p, MC + "/accad_bvh")
        rows.append([st, os.path.relpath(p, MC), b["n"], round(1 / b["dt"], 1), round(b["n"] * b["dt"], 1), round(h[0], 2), round(h.min(), 2), round(h[-1], 2), round(hd.min(), 2), round(path, 1), ds])
with open(os.path.join(ROOT, "research/mocap_index.tsv"), "w") as f:
    f.write("set\tfile\tframes\tfps\tseconds\thip_start\thip_low\thip_end\thead_low\tmetres\tdescription\n")
    for r in rows:
        f.write("\t".join(map(str, r)) + "\n")
print(len(rows), "clips;", {s: sum(r[0] == s for r in rows) for s in {r[0] for r in rows}}, "total", round(sum(r[4] for r in rows) / 60, 1), "min")
