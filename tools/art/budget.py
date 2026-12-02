#!/usr/bin/env python3
"""Triangles of the picture, seen and cast, at many places where people ride (tools/art/gd/budget.gd): are there too many anywhere, and of what?

    budget.py points OUT.json                  the starts, and where most was ridden (a/out/traffic.png), six metres apart
    budget.py run OUT.json GAME [--points F]   (wants a turn: tools/heavy.py run --short -- ...; takes the card's turn itself)
    budget.py show OUT.json [OUT2.json]        a table; two: what one has less than the other

He himself is not in it: 77 thousand seen and 67 cast come on top (gpuparts.py --count, hero, at most; 183 cast before his shadow had coarse meshes of its own). The rule of Nov 27 (taken under load): ms at 3024x1964 = 9 + 1.7 a million."""
import json
import math
import os
import subprocess
import sys

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WORK = os.environ.get("ART_WORK", os.path.join(ROOT, "work", "world2", "a"))
HIM = (77, 67)


def rule(seen, cast):
    return 9.0 + 1.7 * (seen + cast) / 1e6


def points(out):
    import cv2
    P = []
    for s in json.load(open(os.path.join(ROOT, "game", "level", "meta.json")))["spawns"]:
        y = math.degrees(math.atan2(s["dir"][0], -s["dir"][2]))
        P.append(dict(name="s_" + s["id"], pos=s["pos"], yaws=[round(y + k, 1) for k in (0, 90, 180, 270)]))
    T = np.fromfile(os.path.join(ROOT, "game", "level", "col.bin"), "<f4").reshape(-1, 3, 3).astype(float)
    m = json.load(open(os.path.join(WORK, "out", "traffic.json")))
    im = cv2.imread(os.path.join(WORK, "out", "traffic.png"), cv2.IMREAD_UNCHANGED).astype(float)
    im = im if im.ndim == 2 else im.max(-1)
    im = cv2.GaussianBlur(im, (0, 0), 6)
    h, w = im.shape
    taken = [np.array([p["pos"][0], p["pos"][2]]) for p in P]
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    d = (b[:, 0] - a[:, 0]) * (c[:, 2] - a[:, 2]) - (b[:, 2] - a[:, 2]) * (c[:, 0] - a[:, 0])
    for k in np.argsort(-im.ravel()):
        if len(P) >= 70 or im.ravel()[k] < 2:
            break
        q = np.array([m["x"] + (k % w + 0.5) / w * m["sx"], m["z"] + (k // w + 0.5) / h * m["sz"]])
        if min(np.hypot(*(q - t)) for t in taken) < 6.0:
            continue
        with np.errstate(all="ignore"):
            u = ((q[0] - a[:, 0]) * (c[:, 2] - a[:, 2]) - (q[1] - a[:, 2]) * (c[:, 0] - a[:, 0])) / d
            v = ((b[:, 0] - a[:, 0]) * (q[1] - a[:, 2]) - (b[:, 2] - a[:, 2]) * (q[0] - a[:, 0])) / d
            y = a[:, 1] + u * (b[:, 1] - a[:, 1]) + v * (c[:, 1] - a[:, 1])
        y = y[(u >= 0) & (v >= 0) & (u + v <= 1) & (np.abs(d) > 1e-9) & (y < 6.5)]
        taken.append(q)
        if len(y):
            P.append(dict(name="t_%d_%d" % tuple(q.round()), pos=[float(q[0]), float(y.max()), float(q[1])]))
    json.dump(P, open(out, "w"), indent=1)
    print(len(P), "places")


def run(a):
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    out, game = os.path.abspath(a[0]), os.path.abspath(a[1])
    pts = a[a.index("--points") + 1] if "--points" in a else os.path.join(ROOT, "tools", "art", "budget_points.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    c = [sys.executable, os.path.join(ROOT, "tools", "gpu.py"), "run", "--wait", os.environ.get("GPU_WAIT", "60"), "--what", "world: triangles counted", "--", "timeout", "85", "godot", "--embedded", "-d", "--ignore-error-breaks",
         "--audio-driver", "Dummy", "--path", game, "--resolution", "1280x720", "-s", os.path.join(ROOT, "tools", "art", "gd", "budget.gd"), "--", "--points=" + os.path.abspath(pts), "--out=" + out]
    p = subprocess.run(c, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, cwd=ROOT)
    for l in p.stdout.split("\n"):
        if "SCRIPT" in l or "gpu:" in l or "SHADER ERROR" in l:
            print(l)
    show([out])


def show(fs):
    R = json.load(open(fs[0]))
    t = np.array([rule(r["seen"] + HIM[0] * 1e3, r["cast"] + HIM[1] * 1e3) for r in R])
    print("%d views of %d places; by the rule, him with it: median %.2f, 95 in 100 below %.2f, worst %.2f; more than 12.2: %d" % (len(R), len({r["name"].split(" ")[0] for r in R}), np.median(t), np.quantile(t, 0.95), t.max(), (t > 12.2).sum()))
    for k in np.argsort(-t)[:14]:
        print("  %-30s seen %5d + cast %5d thousand, draws %4d + %4d: %.2f" % (R[k]["name"], R[k]["seen"] // 1000, R[k]["cast"] // 1000, R[k]["draws"], R[k]["cast_draws"], t[k]))
    W = [r for r in R if r.get("kinds")]
    ks = sorted({k for r in W for k in r["kinds"]}, key=lambda k: -max(sum(r["kinds"].get(k, [0, 0])[:2]) for r in W))
    print("%-26s" % "thousand seen + cast" + "".join("%18s" % r["name"][:17] for r in W))
    for k in ks[:34]:
        print("%-26s" % k + "".join("%18s" % ("%d + %d" % (r["kinds"].get(k, [0, 0])[0] // 1000, r["kinds"].get(k, [0, 0])[1] // 1000)) for r in W))
    if len(fs) > 1:
        Q = {r["name"]: r for r in json.load(open(fs[1]))}
        d = [(Q[r["name"]]["seen"] + Q[r["name"]]["cast"] - r["seen"] - r["cast"]) / 1e3 for r in R if r["name"] in Q]
        print("beside %s: %d thousand less in the middle, %d at most, %d at least" % (os.path.basename(fs[1]), np.median(d), max(d), min(d)))


if __name__ == "__main__":
    a = sys.argv[2:]
    {"points": lambda: points(a[0]), "run": lambda: run(a), "show": lambda: show(a)}[sys.argv[1]]()
