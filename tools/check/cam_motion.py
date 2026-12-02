#!/usr/bin/env python3
"""How a camera moves, picture after picture: the filmer (dumps of cam_see.gd --dump) beside the games (camera solves of tools/measure/sfm.py).

  cam_motion.py DUMPDIR [--name now] [--games SOLVESDIR] [--moments 12] [--json OUT]

What the words mean (all after a smoothing of 50 ms, the same for both):
  pan            deg/s the picture turns about the upright
  quicker        deg/s2: how suddenly a turn begins and ends
  back and forth times a minute the picture turns one way (over 12 deg/s) and within 0.7 s the other: a nervous hand
  like a motor   of the time it turns quicker than 40 deg/s: at an even rate for a tenth of a second and more (a machine at its stop)
  straight on    deg/s, root mean square, while he rolls straight (his way turns less than 10 deg/s) for half a second
  swims          times a minute he goes one way in the picture (over 0.15 heights a second) and within 0.7 s the other, across and up and down
  rubber         times a minute the lens comes nearer (over 0.6 m/s) and within 0.7 s goes further, or the other way
  late           s by which the picture turns after he turns (best shift of the two rates, rolling)
"""
import argparse
import csv
import glob
import json
import os
import sys

import numpy as np

SIGMA = 0.05


def smooth(x, hz, sigma=SIGMA):
    s = sigma * hz
    n = max(int(3 * s), 1)
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / s) ** 2)
    k /= k.sum()
    if len(x) < 2 * n + 1:
        return x.copy()
    return np.convolve(np.pad(x, n, mode="edge"), k, mode="valid")


def back_and_forth(w, hz, most, within=0.7):
    """How often the rate goes over `most` one way and, within so long, over it the other way."""
    n = 0
    was, at = 0, -10 ** 9
    for i, v in enumerate(w):
        s = 1 if v > most else -1 if v < -most else 0
        if s:
            if was and s != was and i - at <= within * hz:
                n += 1
            was, at = s, i
    return n


def even(w, hz, least=40.0, acc=60.0, long=0.1):
    """Of the time it turns quicker than `least`: the share in runs of at least `long` s in which the rate does not change by more than `acc` deg/s2."""
    a = np.abs(np.gradient(w) * hz)
    fast = np.abs(w) > least
    ok = fast & (a < acc)
    n = 0
    i = 0
    while i < len(ok):
        j = i
        while j < len(ok) and ok[j]:
            j += 1
        if j - i >= long * hz:
            n += j - i
        i = max(j, i + 1)
    return n, int(fast.sum())


def lag(his, its, hz, longest=0.9):
    """Best shift of the two rates (s), and how alike they are then."""
    best, at = -2.0, 0
    for k in range(0, int(longest * hz)):
        a, b = his[: len(his) - k], its[k:]
        if len(a) < hz or a.std() < 1e-6 or b.std() < 1e-6:
            continue
        c = float(np.corrcoef(a, b)[0, 1])
        if c > best:
            best, at = c, k
    return at / hz, best


def read(path):
    with open(path) as f:
        rows = list(csv.DictReader(f))
    d = {}
    for k in rows[0]:
        d[k] = np.array([r[k] for r in rows]) if k == "state" else np.array([float(r[k]) for r in rows])
    return d


def unwrap(deg):
    return np.degrees(np.unwrap(np.radians(deg)))


def pieces(cut, least):
    """From cut to cut."""
    at = [0] + [int(i) for i in np.nonzero(cut)[0] if i > 0] + [len(cut)]
    return [(a, b) for a, b in zip(at, at[1:]) if b - a >= least]


def measure(segs, hz):
    """segs: list of dicts with pan (deg), tilt (deg), and optionally cx, cy, far, heading (deg), sp, rides."""
    o = {"pan": [], "acc": [], "tilt": []}
    n = {"pan_bf": 0, "tilt_bf": 0, "swim_x": 0, "swim_y": 0, "rubber": 0, "even": 0, "fast": 0, "t": 0.0}
    st = []
    lags = []
    for s in segs:
        w = smooth(np.gradient(s["pan"]) * hz, hz)
        v = smooth(np.gradient(s["tilt"]) * hz, hz)
        a = np.gradient(w) * hz
        o["pan"].append(np.abs(w))
        o["tilt"].append(np.abs(v))
        o["acc"].append(np.abs(a))
        n["t"] += len(w) / hz
        n["pan_bf"] += back_and_forth(w, hz, 12.0)
        n["tilt_bf"] += back_and_forth(v, hz, 12.0)
        e, f = even(w, hz)
        n["even"] += e
        n["fast"] += f
        if "cx" in s:
            n["swim_x"] += back_and_forth(smooth(np.gradient(s["cx"]) * hz, hz), hz, 0.15)
            n["swim_y"] += back_and_forth(smooth(np.gradient(s["cy"]) * hz, hz), hz, 0.15)
            n["rubber"] += back_and_forth(smooth(np.gradient(s["far"]) * hz, hz), hz, 0.6)
            hw = smooth(np.gradient(s["heading"]) * hz, hz)
            ok = s["rides"] & (s["sp"] > 3.0)
            straight = ok & (np.abs(hw) < 10.0)
            i = 0
            while i < len(straight):
                j = i
                while j < len(straight) and straight[j]:
                    j += 1
                if j - i > 0.8 * hz:
                    st.append(w[i + int(0.5 * hz):j])
                i = max(j, i + 1)
            i = 0
            while i < len(ok):
                j = i
                while j < len(ok) and ok[j]:
                    j += 1
                if j - i > 1.5 * hz and np.abs(hw[i:j]).max() < 400 and np.percentile(np.abs(hw[i:j]), 90) > 25:
                    t, c = lag(hw[i:j], w[i:j], hz)
                    if c > 0.7:
                        lags.append(t)
                i = max(j, i + 1)
    for k in o:
        o[k] = np.concatenate(o[k]) if o[k] else np.zeros(1)
    m = max(n["t"] / 60.0, 1e-9)
    r = {
        "minutes": m,
        "pan p50 deg/s": np.percentile(o["pan"], 50), "pan p90": np.percentile(o["pan"], 90), "pan p99": np.percentile(o["pan"], 99),
        "pan quicker p90 deg/s2": np.percentile(o["acc"], 90), "pan quicker p99": np.percentile(o["acc"], 99),
        "pan back and forth /min": n["pan_bf"] / m,
        "like a motor %": 100.0 * n["even"] / max(n["fast"], 1),
        "tilt p90 deg/s": np.percentile(o["tilt"], 90), "tilt p99": np.percentile(o["tilt"], 99),
        "tilt back and forth /min": n["tilt_bf"] / m,
    }
    if segs and "cx" in segs[0]:
        r.update({
            "he moves across p90": float(np.percentile(np.concatenate([np.abs(smooth(np.gradient(q["cx"]) * hz, hz)) for q in segs]), 90)),
            "he moves up/down p90": float(np.percentile(np.concatenate([np.abs(smooth(np.gradient(q["cy"]) * hz, hz)) for q in segs]), 90)),
            "straight on rms deg/s": float(np.sqrt(np.mean(np.concatenate(st) ** 2))) if st else 0.0,
            "swims across /min": n["swim_x"] / m, "swims up and down /min": n["swim_y"] / m, "rubber /min": n["rubber"] / m,
            "late s": float(np.median(lags)) if lags else float("nan"), "late n": len(lags),
        })
    return r


def ours(d, name):
    segs = []
    for p in sorted(glob.glob(os.path.join(d, name + "__*.csv"))):
        x = read(p)
        for a, b in pieces(x["cut"], 60):
            h = unwrap(np.degrees(np.arctan2(x["vx"][a:b], x["vz"][a:b])))
            segs.append({"pan": unwrap(x["yaw"][a:b]), "tilt": x["pitch"][a:b], "cx": x["cx"][a:b], "cy": x["cy"][a:b], "far": x["far"][a:b],
                         "heading": h, "sp": np.hypot(x["vx"][a:b], x["vz"][a:b]), "rides": (x["state"][a:b] == "RIDE") & (x["upy"][a:b] > 0.8),
                         "play": os.path.basename(p)[len(name) + 2:-4], "from": a, "x": {k: v[a:b] for k, v in x.items()}})
    return segs


def games(d, hz=30.0, part="thps34"):
    """Pan and tilt from the solved turns, the camera looking 9 degrees down (research/measure_games.md, 3.9). Windows solved twice count once."""
    segs = []
    taken = {}
    for p in sorted(glob.glob(os.path.join(d, part + "*_f.npz"))) + sorted(glob.glob(os.path.join(d, part + "*_s1.npz"))):
        z = np.load(p, allow_pickle=True)
        fr = z["frames"].astype(int)
        clip = os.path.basename(p).rsplit("_", 2)[0]
        if any(a <= fr[0] + 10 and fr[-1] - 10 <= b for a, b in taken.get(clip, [])) or float(z["rms"]) > 0.8:
            continue
        taken.setdefault(clip, []).append((fr[0], fr[-1]))
        R = z["R"]
        up = np.array([0.0, -np.cos(np.radians(9.0)), np.sin(np.radians(9.0)) * -1.0])
        pan, tilt = [0.0], [0.0]
        for A, B in zip(R, R[1:]):
            D = B @ A.T                          # how the things seen turn, in the picture's own axes (x right, y down, z ahead)
            t = np.arccos(np.clip((np.trace(D) - 1) / 2, -1, 1))
            w = np.array([D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1]])
            w = w / np.linalg.norm(w) * t if np.linalg.norm(w) > 1e-12 else w * 0
            pan.append(pan[-1] + np.degrees(-w @ up))
            tilt.append(tilt[-1] + np.degrees(-w[0]))
        step = fr[1] - fr[0]
        t0 = (fr - fr[0]) / 60.0
        t1 = np.arange(0, t0[-1], 1 / hz)
        segs.append({"pan": np.interp(t1, t0, pan), "tilt": np.interp(t1, t0, tilt), "play": os.path.basename(p)})
    return segs


def poses(d, part="thps34", H=720.0):
    """Where he is in the games' pictures (2D poses of tools/measure/pose.py, 60 a second, 720 high): does he swim in it?"""
    n = {"x": 0, "y": 0, "t": 0.0, "sp": [], "sx": [], "sy": []}
    for p in sorted(glob.glob(os.path.join(d, part + "*.npz"))):
        z = np.load(p)
        k, s, fr = z["kp"], z["score"], z["frames"]
        if k.dtype.kind != "f" or np.isnan(k).mean() > 0.9:
            continue
        ok = (s[:, 18] > 0.55) & (s[:, 11] > 0.55) & (s[:, 12] > 0.55) & ~np.isnan(k[:, 18, 0])
        step = np.r_[0, np.hypot(np.diff(k[:, 18, 0]), np.diff(k[:, 18, 1]))]
        ok &= (np.r_[1, np.diff(fr)] == 1) & (step < 0.06 * H)
        i = 0
        while i < len(ok):
            j = i
            while j < len(ok) and ok[j]:
                j += 1
            if j - i >= 60:
                # (the neck: about where our chest is)
                x, y = smooth(np.gradient(k[i:j, 18, 0] / H) * 60, 60), smooth(np.gradient(k[i:j, 18, 1] / H) * 60, 60)
                n["x"] += back_and_forth(x, 60, 0.15)
                n["y"] += back_and_forth(y, 60, 0.15)
                n["t"] += (j - i) / 60
                n["sx"].append(np.abs(x))
                n["sy"].append(np.abs(y))
            i = max(j, i + 1)
    if not n["t"]:
        return {}
    sx, sy = np.concatenate(n["sx"]), np.concatenate(n["sy"])
    return {"swims across /min": n["x"] / n["t"] * 60, "swims up and down /min": n["y"] / n["t"] * 60, "his minutes": n["t"] / 60,
            "he moves across p90": float(np.percentile(sx, 90)), "he moves up/down p90": float(np.percentile(sy, 90))}


def moments(segs, k):
    """Where it turns fastest, where he lands hardest, over a lip, where he falls: pictures to look at."""
    out = []
    for kind, f in {"turns fastest": lambda s: np.abs(smooth(np.gradient(s["pan"]) * 60, 60)),
                    "tilts fastest": lambda s: np.abs(smooth(np.gradient(s["tilt"]) * 60, 60)),
                    "comes or goes fastest": lambda s: np.abs(smooth(np.gradient(s["far"]) * 60, 60)),
                    "he moves fastest in it": lambda s: smooth(np.hypot(np.gradient(s["cx"]), np.gradient(s["cy"])) * 60, 60)}.items():
        at = []
        for s in segs:
            v = f(s).copy()
            for _ in range(3):
                i = int(v.argmax())
                at.append((float(v[i]), s["play"], s["from"] + i))
                v[max(0, i - 120):i + 120] = 0
        at.sort(reverse=True)
        out += [(kind,) + a for a in at[:k // 4]]
    for s in segs:
        x = s["x"]
        st = x["state"]
        air = st == "AIR"
        for i in np.nonzero(~air[1:] & air[:-1])[0]:
            j = i
            while j > 0 and air[j]:
                j -= 1
            out.append(("lands" if not x["vert"][i] else "comes down over a lip", (i - j) / 60.0, s["play"], s["from"] + int(i)))
        dn = x["down"] > 0
        for i in np.nonzero(dn[1:] & ~dn[:-1])[0]:
            out.append(("falls", 0.0, s["play"], s["from"] + int(i)))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dumps")
    ap.add_argument("--name", default="now")
    ap.add_argument("--games", default="")
    ap.add_argument("--moments", type=int, default=0)
    ap.add_argument("--only", default="")
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    cols = {}
    for nm in a.name.split(","):
        segs = ours(a.dumps, nm)
        if a.only:
            segs = [s for s in segs if a.only in s["play"]]
        if not segs:
            sys.exit("no dumps of " + nm)
        cols[nm] = measure(segs, 60.0)
        if a.moments:
            for kind, v, play, f in moments(segs, a.moments):
                print("%-24s %8.2f  %s %d" % (kind, v, play, f))
    if a.games:
        for part in ["thps34", "thps12"]:
            g = games(a.games, part=part)
            cols[part] = measure(g, 30.0)
            if os.path.isdir(os.path.join(os.path.dirname(a.games.rstrip("/")), "pose")):
                cols[part].update(poses(os.path.join(os.path.dirname(a.games.rstrip("/")), "pose"), part))
    keys = []
    for c in cols.values():
        keys += [k for k in c if k not in keys]
    print("%-28s" % "" + "".join("%10s" % c[:9] for c in cols))
    for k in keys:
        print("%-28s" % k + "".join("%10s" % ("%.2f" % cols[c][k] if k in cols[c] else "-") for c in cols))
    if a.json:
        json.dump(cols, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
