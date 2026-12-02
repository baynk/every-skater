#!/usr/bin/env python3
"""How long a forearm is in front of chest or face in airs of a second and more with nothing in the hand (folders of tape_airs.gd).

    airs_parked.py DIR [--list] [--tape NAME --t0 T]

In the body: the wrist (or the middle of the forearm) is before the chest, less than IN from the middle plane of the trunk, and between the belly and the crown. On the picture: the middle of the
forearm, or the wrist, is nearer to the lens than the chest (head) and covers it (less than COVER from the line lens to chest or head).
"""
import glob, json, os, sys
import numpy as np

IN = 0.12
COVER = 0.15


def n(v):
    return v / max(np.linalg.norm(v), 1e-6)


def row(r):
    P = {k: np.array(r[k]) for k in ("CHEST", "HEAD", "HIPS", "LUA", "RUA", "LLA", "RLA", "LH", "RH")}
    right = n(P["LUA"] - P["RUA"])       # (from his right to his left)
    mid = (P["LUA"] + P["RUA"]) / 2
    up = mid - P["HIPS"]
    up = n(up - right * np.dot(up, right))
    cf = n(np.cross(right, up))
    cam = np.array(r["cam"][0])
    out = []
    for s, sg in (("L", 1.0), ("R", -1.0)):
        w, e, u = P[s + "H"], P[s + "LA"], P[s + "UA"]
        body = pic = False
        for q in (w, (w + e) / 2):
            d = q - mid
            lat = np.dot(d, right) * sg
            fwd = np.dot(d, cf)
            hi = np.dot(d, up)
            if lat < IN and fwd > 0.08 and -0.32 < hi < 0.36:
                body = True
            for b in (P["CHEST"] * 0.5 + mid * 0.5, P["HEAD"] + 0.08 * up):
                v = b - cam
                L = np.linalg.norm(v)
                t = np.dot(q - cam, v / L)
                if t < L - 0.08 and np.linalg.norm((q - cam) - v / L * t) < COVER * t / L:
                    pic = True
        out.append((body, pic))
    return out


def longest(m, dt=1 / 60.0):
    b = c = 0
    for x in m:
        c = c + 1 if x else 0
        b = max(b, c)
    return b * dt


def main():
    d = sys.argv[1]
    T = []
    for f in sorted(glob.glob(os.path.join(d, "*.json"))):
        for a in json.load(open(f))["airs"]:
            if a["T"] < 1.0 or not a["va"] or a["grab"] != "" or abs(a["spin"]) > 210.0:
                continue
            fr = [r for r in a["frames"] if a["t0"] + 0.20 < r["t"] < a["t0"] + a["T"] - 0.04]
            if len(fr) < 20:
                continue
            R = [row(r) for r in fr]
            o = {"tape": os.path.basename(f)[:-5], "t0": a["t0"], "T": a["T"], "flip": a["flip"]}
            o["body"] = sum(any(x[0] for x in r) for r in R) / 60.0
            o["pic"] = sum(any(x[1] for x in r) for r in R) / 60.0
            o["bl"] = max(longest([r[i][0] for r in R]) for i in (0, 1))
            o["pl"] = max(longest([r[i][1] for r in R]) for i in (0, 1))
            T.append(o)
            if "--tape" in sys.argv and o["tape"] == sys.argv[sys.argv.index("--tape") + 1] and abs(o["t0"] - float(sys.argv[sys.argv.index("--t0") + 1])) < 0.1:
                for r, x in zip(fr, R):
                    print("%.2f  L %s%s  R %s%s" % (r["t"] - a["t0"], "b" if x[0][0] else ".", "p" if x[0][1] else ".", "b" if x[1][0] else ".", "p" if x[1][1] else "."))
    if "--list" in sys.argv:
        for o in T:
            print("%-24s %6.2f T %.2f %-8s before the body %.2f (longest %.2f)  on the picture %.2f (longest %.2f)" % (o["tape"], o["t0"], o["T"], o["flip"], o["body"], o["bl"], o["pic"], o["pl"]))
    print("%s: %d airs; before the body %.1f s (longest stretch mean %.2f worst %.2f), over 0.25 s: %d; on the picture %.1f s (longest mean %.2f worst %.2f), over 0.25 s: %d" % (
        d, len(T), sum(o["body"] for o in T), np.mean([o["bl"] for o in T]), max(o["bl"] for o in T), sum(o["bl"] > 0.25 for o in T), sum(o["pic"] for o in T), np.mean([o["pl"] for o in T]), max(o["pl"] for o in T), sum(o["pl"] > 0.25 for o in T)))


main()
