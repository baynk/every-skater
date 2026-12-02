#!/usr/bin/env python3
"""Numbers read from the 2D pose at the moments listed in events.csv.

  bodystats.py [--out work/measure_games/bodystats.json]

 1. Landing depth: hip height over the feet (picture rows, hip centre minus mean of the six foot
    points), divided by the longer shin of the same frame so camera distance cancels, divided by the
    same ratio when the skater stands upright and rolls (reference frames below). 1.0 = upright
    rolling hip height. Lowest value in touchdown .. touchdown+22 frames, median of 3 frames.
 2. Biggest one-frame pose change near a touchdown: mean movement of shoulders, elbows, hips and knees
    relative to the feet from one frame to the next, as a share of body height (1.80 m), and the same for
    the frames around it (a pop shows as one frame far above its neighbours).
    A quick but smooth compression moves the body a lot in several frames in a row (iso near 1); a pose that is replaced
    in one frame stands alone (iso 1.6 or more). A repeated picture just before would double the step and is flagged.
 3. Skater height in the picture (highest to lowest body point) as a share of frame height, by state.
"""
import argparse
import json
import os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
POSE = os.path.join(ROOT, "work", "measure_games", "pose")
FOOT = [20, 21, 22, 23, 24, 25]
# frames where the skater rolls upright on flat ground (reference for hip height)
UPRIGHT = {"thps34-pc-b": [(6658, 6668)], "thps34-pc-a": [(1122, 1140)], "thps34-pc-c": None,
           "thps12-pc-a": [(3600, 3720)], "thps12-pc-b": [(700, 770)]}
H = 720.0


def events():
    ev = []
    for l in open(os.path.join(HERE, "events.csv")):
        l = l.strip()
        if not l or l.startswith("#") or l.startswith("id|"):
            continue
        p = l.split("|")
        ev.append(dict(id=p[0], clip=p[1], kind=p[2], label=p[3], marks={k: float(v) for k, v in (m.split("=") for m in p[4].split())}))
    return ev


def med3(x):
    y = x.copy()
    for i in range(1, len(x) - 1):
        y[i] = np.median(x[i - 1:i + 2])
    return y


def shin(kp):
    L = lambda i, j: np.linalg.norm(kp[:, i] - kp[:, j], axis=1)
    return np.maximum(L(13, 15), L(14, 16))


def hip_ratio(kp):
    return (kp[:, FOOT, 1].mean(1) - kp[:, 19, 1]) / shin(kp)


def extent(kp, sc):
    out = np.full(len(kp), np.nan)
    for i in range(len(kp)):
        g = sc[i] > 0.3
        if g.sum() >= 10:
            out[i] = kp[i][g, 1].max() - kp[i][g, 1].min()
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "bodystats.json"))
    a = ap.parse_args()
    P = {}
    for c in UPRIGHT:
        f = os.path.join(POSE, c + ".npz")
        if os.path.exists(f):
            d = np.load(f)
            P[c] = dict(frames=d["frames"], kp=d["kp"], sc=d["score"])
    ref = {}
    for c, R in UPRIGHT.items():
        if c in P and R:
            m = np.zeros(len(P[c]["frames"]), bool)
            for x, y in R:
                m |= (P[c]["frames"] >= x) & (P[c]["frames"] <= y)
            ref[c] = float(np.median(hip_ratio(P[c]["kp"][m])))
    g34 = [ref[c] for c in ref if c.startswith("thps34")]
    for c in P:
        if c not in ref and c.startswith("thps34") and g34:
            ref[c] = float(np.mean(g34))
    print("upright hip/shin ratio", {k: round(v, 2) for k, v in ref.items()})
    res = {"ref": ref, "landing": [], "state": {}, "pops": []}

    def span(c, x, y):
        f = P[c]["frames"]
        m = (f >= x) & (f <= y)
        return f[m], P[c]["kp"][m], P[c]["sc"][m]

    st = {}
    for e in events():
        c, mk = e["clip"], e["marks"]
        if c not in P:
            continue
        game = c[:6]
        if "td" in mk:
            f, kp, sc = span(c, mk["td"] - 6, mk["td"] + 24)
            if len(f) > 20:
                r = med3(hip_ratio(kp)) / ref[c]
                ok = f >= mk["td"] - 0.5
                k = np.argmin(r[ok])
                before = float(np.median(r[(f < mk["td"] - 0.5) & (f > mk["td"] - 5)]))
                res["landing"].append(dict(id=e["id"], clip=c, kind=e["kind"], low=float(r[ok][k]), low_frame=int(f[ok][k]), before=before, score=float(sc.mean())))
                # one-frame changes
                foot = kp[:, FOOT].mean(1, keepdims=True)
                rel = (kp[:, [5, 6, 7, 8, 11, 12, 13, 14]] - foot) / (np.median(shin(kp)) * 1.80 / 0.43)
                step = np.linalg.norm(np.diff(rel, axis=0), axis=2).mean(1)
                j = int(np.argmax(step[2:14])) + 2
                others = np.delete(step, [j])
                nb = max(step[j - 1], step[j + 1])
                res["pops"].append(dict(id=e["id"], clip=c, frame_from=int(f[j]), frame_to=int(f[j + 1]), step=float(step[j]), median=float(np.median(others)), ratio=float(step[j] / max(np.median(others), 1e-6)),
                                        iso=float(step[j] / max(nb, 1e-6)), prev=float(step[j - 1]), next=float(step[j + 1]), after_repeat=bool(step[j - 1] < 0.25 * np.median(others))))
        if e["kind"] in ("ollie", "flip") and "leave" in mk and "td" in mk:
            mid = mk.get("level", 0.5 * (mk["leave"] + mk["td"]))
            _, kp, sc = span(c, mid - 3, mid + 3)
            st.setdefault((game, "street air, middle"), []).append((e["id"], float(np.nanmedian(extent(kp, sc))) / H))
        if e["kind"] == "vert" and "td" in mk:
            mid = 0.5 * (mk["leave"] + mk["td"])
            _, kp, sc = span(c, mid - 5, mid + 5)
            st.setdefault((game, "vert air, middle"), []).append((e["id"], float(np.nanmedian(extent(kp, sc))) / H))
        if "settled" in mk and e["kind"] in ("grind", "manual"):
            _, kp, sc = span(c, mk["settled"], mk["settled"] + 10)
            st.setdefault((game, e["kind"] + ", settled"), []).append((e["id"], float(np.nanmedian(extent(kp, sc))) / H))
        if "man" in mk:
            _, kp, sc = span(c, mk["man"], mk["man"] + 8)
            st.setdefault((game, "manual, settled"), []).append((e["id"], float(np.nanmedian(extent(kp, sc))) / H))
    for c, R in UPRIGHT.items():
        if c in P and R:
            for x, y in R:
                _, kp, sc = span(c, x, y)
                st.setdefault((c[:6], "rolling upright"), []).append((f"{c} {x}-{y}", float(np.nanmedian(extent(kp, sc))) / H))
    # rolling tuck windows on flat ground, read from overview sheets
    for c, x, y in (("thps34-pc-b", 6690, 6730), ("thps34-pc-b", 5004, 5048), ("thps34-pc-b", 6294, 6330), ("thps34-pc-a", 6440, 6500), ("thps34-pc-a", 7330, 7400), ("thps34-pc-a", 7980, 8050),
                    ("thps12-pc-a", 600, 690), ("thps12-pc-a", 7690, 7780), ("thps12-pc-a", 8830, 8900), ("thps12-pc-b", 330, 390), ("thps12-pc-b", 5830, 5900)):
        if c in P:
            _, kp, sc = span(c, x, y)
            st.setdefault((c[:6], "rolling"), []).append((f"{c} {x}-{y}", float(np.nanmedian(extent(kp, sc))) / H))
    for (gm, s), v in sorted(st.items()):
        z = np.array([q for _, q in v])
        res["state"][f"{gm} {s}"] = dict(mean=float(z.mean()), min=float(z.min()), max=float(z.max()), n=len(z), samples=v)
        print(f"{gm} {s:22s} mean {100 * z.mean():.1f} %  {100 * z.min():.1f}-{100 * z.max():.1f}  n={len(z)}")
    for gm in ("thps34", "thps12"):
        for kinds, nm in ((("ollie", "flip"), "flat ollies and flips"), (("vert",), "vert")):
            z = np.array([q["low"] for q in res["landing"] if q["clip"].startswith(gm) and q["kind"] in kinds and q["score"] > 0.5])
            if len(z):
                print(f"{gm} landing depth ({nm}): lowest hip height / upright rolling hip height mean {z.mean():.2f}  {z.min():.2f}-{z.max():.2f} n={len(z)}")
    print("biggest one-frame pose changes around touchdown (share of body height; ratio to the median step)")
    for q in sorted(res["pops"], key=lambda q: -q["ratio"]):
        print(f"  {q['id']:4s} {q['clip']} {q['frame_from']}->{q['frame_to']}  {q['step']:.3f}  median {q['median']:.3f}  x{q['ratio']:.1f}  neighbours {q['prev']:.3f} {q['next']:.3f}  x{q['iso']:.1f} of them{'  (after a repeated picture)' if q['after_repeat'] else ''}")
    json.dump(res, open(a.out, "w"), indent=1)


if __name__ == "__main__":
    main()
