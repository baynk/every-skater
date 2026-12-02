#!/usr/bin/env python3
"""Does tools/char/cloth_cpu/seen.py count what it says? Sheets of cloth are put before one another where it is known what must be seen, and what both
counts (the card's, game/tests/cloth_seen.gd, and the processor's) say of the same frames is held against each other.

  .venv/bin/python -I tools/char/tests/test_seen_cpu.py [--card CARD.json --cpu CPU.json [CPU.json ...]]

The JSONs: cloth_seen.gd --json and seen.py --json of the same moves with the same kernels. Falls cannot be compared (two ragdolls are two falls)."""
import json, os, sys
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")); sys.path.insert(0, os.path.join(ROOT, "tools/char/cloth_cpu"))
import seen
NEAR, HAVE = 6, 0.90                   # pixels a frame may differ by (or a tenth of them), and how many of the card's worst frames must agree

FOC, N, Z = 1 / np.tan(np.radians(seen.FOV) / 2), seen.SIDE, 3.0
PX = 2 * Z / (FOC * N)                 # a pixel at that distance, in metres
fails = 0


def check(ok, what):
    global fails
    print("%-4s %s" % ("ok" if ok else "FAIL", what)); fails += not ok


def sheet(name, z, x0, x1, y0, y1, hole=None, front=True, cut=1.0, fold=0.0):
    """A flat piece of a mesh facing the eye (front) or away from it, in squares of 1 cm, with a rectangular hole."""
    xs, ys = np.arange(x0, x1 + 1e-6, .01), np.arange(y0, y1 + 1e-6, .01); v = np.array([(x + .00131, y + .00077, -z) for y in ys for x in xs]); w = len(xs); f = []
    for j in range(len(ys) - 1):
        for i in range(w - 1):
            c = v[j * w + i] + [.005, .005, 0]
            if hole and hole[0] < c[0] < hole[1] and hole[2] < c[1] < hole[3]:
                continue
            a, b, p, q = j * w + i, j * w + i + 1, (j + 1) * w + i, (j + 1) * w + i + 1; f += [(a, b, q), (a, q, p)] if front else [(a, q, b), (a, p, q)]
    o = {"TshirtMesh": (1, 2, 1), "TrousersMesh": (3, 4, 13), "ArmsMesh": (5, 5, 5), "ShoesMesh": (11, 11, 11)}[name]
    q = dict(name=name, f=np.array(f, np.int64), set={}, cut=np.full(len(v), cut), out=o[0], up=o[2], ids=np.full(len(v), 8) if name == "ArmsMesh" else None, fold=np.full(len(v), fold), c=np.ones((len(v), 4)), turn=1.0)
    q["in"] = o[1]; n = np.zeros_like(v); n[:, 2] = 1 if front else -1
    return q, (v, n, np.zeros(len(v)))


def seen_of(*sheets):
    him = seen.Him.__new__(seen.Him); him.m = [s[0] for s in sheets]; R = np.zeros(16, np.int64)
    seen.seen_from(him, [s[1] for s in sheets], np.zeros(3), np.eye(3), FOC, N, R); return dict(zip(seen.KINDS, R))


def near(got, metres2, what, kind):
    want = metres2 / PX ** 2; check(abs(got[kind] - want) <= .12 * want + 8, "%s: %d px of '%s', %.0f expected" % (what, got[kind], kind, want))


shirt = sheet("TshirtMesh", Z, -.3, .3, -.3, .3)
s = seen_of(shirt, sheet("TrousersMesh", Z + .010, -.3, .3, -.3, .3)); check(all(v == 0 for v in s.values()), "jeans 10 mm behind the shirt: nothing is counted (%s)" % {k: int(v) for k, v in s.items() if v})
s = seen_of(shirt, sheet("TrousersMesh", Z - .005, -.02, .02, -.02, .02)); near(s, .04 * .04, "a patch of jeans 5 mm before the shirt", "jeans through shirt"); check(s["skin through shirt"] == 0 and s["arm through shirt"] == 0, "and of nothing else through it")
s = seen_of(shirt, sheet("TrousersMesh", Z - .005, .25, .40, -.02, .02)); check(s["jeans through shirt"] == 0, "jeans before the shirt that reach past its edge are not 'through' it (%d)" % s["jeans through shirt"])
s = seen_of(sheet("TshirtMesh", Z, -.3, .3, -.3, .3, hole=(-.02, .02, -.02, .02)), sheet("ArmsMesh", Z + .012, -.3, .3, -.3, .3)); near(s, .04 * .04, "skin behind a hole in the shirt", "skin through shirt")
s = seen_of(sheet("TshirtMesh", Z, -.3, .3, -.3, .3, hole=(-.02, .02, -.02, .02)), sheet("TshirtMesh", Z + .015, -.3, .3, -.3, .3, front=False)); near(s, .04 * .04, "the shirt's inside behind a hole in it", "hole in shirt")
s = seen_of(sheet("TrousersMesh", Z, -.3, .3, -.3, .3, cut=.5), sheet("TshirtMesh", Z - .005, -.02, .02, -.02, .02)); near(s, .04 * .04, "a patch of shirt before the trouser leg", "shirt through leg")
s = seen_of(sheet("TrousersMesh", Z, -.3, .3, -.3, .3, cut=.5), sheet("ShoesMesh", Z - .005, -.02, .02, -.02, .02)); near(s, .04 * .04, "a patch of shoe before the trouser leg", "shoe through leg")
s = seen_of(sheet("ArmsMesh", Z, -.3, .3, -.02, .02)); near(s, .6 * .04, "bare waist is counted wherever it is seen", "bare waist")
s = seen_of(shirt, sheet("TrousersMesh", Z - .030, -.06, .06, -.35, .05, cut=.9)); near(s, .12 * .35, "a belt 30 mm before the shirt", "jeans over shirt"); check(s["jeans through shirt"] == 0, "and what hangs below it is not 'through'")
s = seen_of(shirt, sheet("TrousersMesh", Z - .100, -.06, .06, -.35, .05, cut=.9)); check(s["jeans over shirt"] == 0, "a leg lifted 100 mm before the shirt is not over it (%d)" % s["jeans over shirt"])

a = sys.argv[1:]
if "--card" in a:
    card = json.load(open(a[a.index("--card") + 1]))["kinds"]; cpu = [json.load(open(f)) for f in a[a.index("--cpu") + 1:] if f.endswith(".json")]; moves = {w[1] for c in cpu for k in c["kinds"].values() for w in k["worst"]}
    for k in [k for k in seen.KINDS if k in card]:
        # (both lists hold the worst views of so many frames: a frame the card puts among its worst must be in this list too, at its worst view)
        low = max([min(w[0] for w in c["kinds"][k]["worst"]) for c in cpu if len(c["kinds"][k]["worst"]) >= 60] or [0]); best, top = {}, {}
        for c in cpu:
            for p, m, f, v in c["kinds"][k]["worst"]:
                best[(m, f)] = max(best.get((m, f), 0), p)
        for p, m, f, v in card[k]["worst"]:
            top[(m, f)] = max(top.get((m, f), 0), p)
        good = [abs(best.get(q, 0) - p) <= max(NEAR, .1 * p) for q, p in top.items() if q[0] in moves and p > max(low, 8)]
        if good:
            check(np.mean(good) >= HAVE, "%-20s %3d of the card's %3d worst frames agree within %d px or a tenth" % (k, sum(good), len(good), NEAR))
print("%d failures" % fails); sys.exit(fails > 0)
