#!/usr/bin/env python3
"""How the balance of a grind and of a manual runs in the games of refs/clips: where the needle is, picture by picture.

  .venv/bin/python tools/measure/balance.py [--json OUT] [--clips thps34-pc-a,...]

Crops the two balance arcs (tools/measure/hud_rects.csv has where they are), finds the needle by its colour, and writes for every grind and manual
of 0.4 s or more: how long it was, how far the needle went (1 = the end of the arc), how fast it went at most (arcs a second, over 0.1 s), and
how long it took from 0.25 to 0.5 and from 0.5 to 0.75 of the way where it did so in one go. Players of these clips are good ones: it is what they
let happen, not what would happen with no hand on it.
"""
import argparse
import json
import subprocess

import numpy as np

CLIPS = {"thps34-pc-a": "34", "thps34-pc-b": "34", "thps34-pc-c": "34", "thps12-pc-a": "12", "thps12-pc-b": "12"}
# x, y, w, h of the arc's picture; which way the needle runs; the middle of it and half of the way, in pixels of the crop
ARCS = {
    "34": {"grind": (1040, 396, 484, 164, "x", 242, 232), "manual": (864, 540, 168, 492, "y", 246, 232)},
    "12": {"grind": (772, 309, 375, 117, "x", 187, 176), "manual": (668, 417, 98, 348, "y", 174, 166)},
}
STEP, HALF = 2, 2            # every second picture, at half size
FPS = 60000 / 1001 / STEP


def needle(img, game):
    r, g, b = (img[..., i].astype(np.int16) for i in range(3))
    if game == "34":
        m = (r > 225) & (g > 140) & (g < 225) & (b < 70)
    else:
        m = (r < 110) & (g > 150) & (b > 160)
    # the arc itself has to be there (purple in 3+4, orange to red in 1+2)
    if game == "34":
        a = (b > 130) & (r > 70) & (r < 150) & (g < 90)
    else:
        a = (r > 200) & (g > 40) & (g < 170) & (b < 60)
    return m, int(a.sum())


def track(clip, game):
    """One pass over the clip: where the needle of each arc is, picture by picture (None: not there)."""
    q = ARCS[game]
    x0 = min(v[0] for v in q.values())
    y0 = min(v[1] for v in q.values())
    x1 = max(v[0] + v[2] for v in q.values())
    y1 = max(v[1] + v[3] for v in q.values())
    W, H = (x1 - x0) // HALF // 2 * 2, (y1 - y0) // HALF // 2 * 2
    vf = "select='not(mod(n\\,%d))',crop=%d:%d:%d:%d,scale=%d:%d" % (STEP, W * HALF, H * HALF, x0, y0, W, H)
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-hwaccel", "videotoolbox", "-i", "refs/clips/games/%s.mp4" % clip, "-vf", vf, "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE)
    out = {k: [] for k in q}
    n = W * H * 3
    while True:
        buf = p.stdout.read(n)
        if len(buf) < n:
            break
        img = np.frombuffer(buf, np.uint8).reshape(H, W, 3)
        for k, (x, y, w, h, ax, mid, half) in q.items():
            c = img[(y - y0) // HALF:(y - y0 + h) // HALF, (x - x0) // HALF:(x - x0 + w) // HALF]
            m, arc = needle(c, game)
            cnt = int(m.sum())
            area = c.shape[0] * c.shape[1]
            pos = None
            if arc > area * 0.03 and 14 < cnt < area * 0.06:
                z = np.nonzero(m)[1 if ax == "x" else 0]
                if z.std() < 0.09 * (c.shape[1] if ax == "x" else c.shape[0]):
                    pos = float((np.median(z) * HALF - mid) / half)
            out[k].append(pos)
    return out


def runs(s):
    """Stretches in which the needle is seen (gaps of up to 4 pictures are bridged)."""
    out, cur, gap = [], [], 0
    for i, v in enumerate(s):
        if v is None:
            gap += 1
            if cur and gap > 4:
                out.append(cur)
                cur = []
            continue
        gap = 0
        cur.append((i, v))
    if cur:
        out.append(cur)
    return [r for r in out if r[-1][0] - r[0][0] >= 0.4 * FPS]


def numbers(r):
    t = np.array([i / FPS for i, _ in r])
    v = np.array([x for _, x in r])
    tt = np.arange(t[0], t[-1], 1 / FPS)
    u = np.interp(tt, t, v)
    k = np.ones(3) / 3
    u = np.convolve(np.pad(u, 1, "edge"), k, "valid")
    w = int(0.1 * FPS)
    sp = np.abs(u[w:] - u[:-w]) / (w / FPS) if len(u) > w else np.array([0.0])
    d = {"t0": round(float(t[0]), 2), "dur": round(float(t[-1] - t[0]), 2), "far": round(float(np.abs(u).max()), 2), "fast": round(float(sp.max()), 2),
         "mid_speed": round(float(np.median(sp)), 2), "first_0.5s": round(float(np.abs(u[: int(0.5 * FPS)]).max()), 2)}
    a = np.abs(u)
    for lo, hi in ((0.1, 0.25), (0.25, 0.5), (0.5, 0.75)):
        best = None
        for i in range(1, len(a)):
            if a[i - 1] < hi <= a[i]:
                j = i
                while j > 0 and a[j] > lo:
                    j -= 1
                if a[j] <= lo:
                    q = (i - j) / FPS
                    best = q if best is None else min(best, q)
        d["%.2f-%.2f" % (lo, hi)] = None if best is None else round(best, 2)
    # how often it was turned round (a hand on it)
    du = np.diff(u)
    sgn = [x for x in np.sign(np.where(np.abs(du) < 0.002, 0, du)) if x]
    d["turns"] = int(sum(1 for i in range(1, len(sgn)) if sgn[i] != sgn[i - 1]))
    return d


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--clips", default="")
    a = ap.parse_args()
    all_ = {}
    for clip, game in CLIPS.items():
        if a.clips and clip not in a.clips.split(","):
            continue
        for kind, s in track(clip, game).items():
            for r in runs(s):
                d = numbers(r)
                d["clip"] = clip
                all_.setdefault("%s %s" % (game, kind), []).append(d)
        print(clip, {k: len(v) for k, v in all_.items()}, flush=True)
    for k, v in sorted(all_.items()):
        print("THPS %s: %d of 0.4 s and more" % (k, len(v)))
        for d in v:
            print("   ", d)
        for q in ("dur", "far", "fast", "mid_speed", "first_0.5s", "0.10-0.25", "0.25-0.50", "0.50-0.75"):
            x = [d[q] for d in v if d[q] is not None]
            if x:
                print("    %-10s median %.2f  (%.2f to %.2f), n=%d" % (q, float(np.median(x)), min(x), max(x), len(x)))
    if a.json:
        json.dump(all_, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
