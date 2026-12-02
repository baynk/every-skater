#!/usr/bin/env python3
"""How a film moves, from its pictures alone: the same for a film of the game, the games' clips and a filmer's.

  film_motion.py NAME=FILM[@FROM-TO] ...  [--json OUT]        FROM, TO in seconds

30 pictures a second (a film with fewer is taken as it is), 320 wide, dense optical flow. What the words mean:
  streams by     heights of the picture a second that what is in it moves by: in the lower right corner (the ground beside him; words stand in the left one), in all of it but the
                 middle (where he is). Medians over the place, then the middle and the fastest tenth of the pictures.
  goes by        heights a second the whole picture moves to a side and up and down (the pan and the tilt): middle, fastest tenth
  hand           root mean square of that, in three bands: slower than 1 a second (meant), 1 to 3 (swims), 3 to 8 (shakes)
  back and forth times a minute the picture goes one way (over 0.12 heights a second) and within 0.7 s the other
"""
import argparse
import json
import subprocess

import cv2
import numpy as np

W = 320


def frames(path, a=None, b=None):
    info = json.loads(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height,avg_frame_rate", "-of", "json", path], capture_output=True, text=True).stdout)["streams"][0]
    n, d = info["avg_frame_rate"].split("/")
    fps = float(n) / max(float(d), 1)
    hz = 30.0 if fps > 29 else fps
    h = int(round(W * info["height"] / info["width"] / 2) * 2)
    cmd = ["ffmpeg", "-v", "error"] + (["-ss", str(a)] if a is not None else []) + (["-t", str(b - a)] if b is not None else []) + ["-i", path, "-vf", "fps=%.4f,scale=%d:%d:flags=area,format=gray" % (hz, W, h), "-f", "rawvideo", "-"]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    out = []
    while True:
        r = p.stdout.read(W * h)
        if len(r) < W * h:
            break
        out.append(np.frombuffer(r, np.uint8).reshape(h, W))
    p.wait()
    return np.array(out), hz, h


def flows(F, hz, h):
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    yy, xx = np.mgrid[0:h, 0:W].astype(np.float32)
    nx, ny = xx / W, yy / h
    mid = (nx > 0.30) & (nx < 0.70) & (ny > 0.20) & (ny < 0.92)
    edge = (ny < 0.05) | (ny > 0.97)
    out = ~mid & ~edge
    low = (ny > 0.70) & (ny < 0.97) & (nx > 0.70)
    sub = np.zeros_like(out)
    sub[::6, ::6] = True
    grid = out & sub & (ny < 0.80)
    A = np.stack([np.ones(grid.sum()), (xx[grid] - W / 2) / h, (yy[grid] - h / 2) / h], 1)
    rows, prev = [], None
    for f in F:
        if prev is None:
            prev = f
            rows.append(None)
            continue
        fl = dis.calc(prev, f, None)
        diff = float(np.abs(f.astype(np.int16) - prev).mean())
        prev = f
        s = np.hypot(fl[..., 0], fl[..., 1]) / h * hz
        u = np.stack([fl[..., 0][grid], fl[..., 1][grid]], 1) / h * hz
        w = np.ones(len(u))
        for _ in range(6):                      # a picture that moves as one, what differs counts less
            m = np.linalg.lstsq(A * w[:, None], u * w[:, None], rcond=None)[0]
            e = np.linalg.norm(u - A @ m, axis=1)
            w = 1.0 / (1.0 + (e / max(np.median(e), 0.01)) ** 2)
        rows.append((m[0, 0], m[0, 1], 0.5 * (m[1, 0] + m[2, 1]), np.median(s[low]), np.median(s[out]), diff))
    return rows


def band(x, hz, lo, hi):
    X = np.fft.rfft(x - x.mean())
    f = np.fft.rfftfreq(len(x), 1 / hz)
    X[(f < lo) | (f >= hi)] = 0
    return np.fft.irfft(X, len(x))


def back_and_forth(w, hz, most, within=0.7):
    n, was, at = 0, 0, -10 ** 9
    for i, v in enumerate(w):
        s = 1 if v > most else -1 if v < -most else 0
        if s:
            if was and s != was and i - at <= within * hz:
                n += 1
            was, at = s, i
    return n


def measure(F, hz, h):
    rows = flows(F, hz, h)
    d = np.array([r[5] if r else 0.0 for r in rows])
    med = np.median(d[1:])
    cut = np.array([r is None or r[5] > max(5 * med, 28) for r in rows])
    segs, i = [], 0
    while i < len(rows):
        j = i
        while j < len(rows) and not cut[j]:
            j += 1
        if j - i > hz * 1.0:
            segs.append(np.array([rows[k][:5] for k in range(i, j)]))
        i = max(j, i + 1)
    if not segs:
        return {}
    allr = np.concatenate(segs)
    r = {"seconds": len(allr) / hz, "pictures/s": hz,
         "streams by, corner p50": np.percentile(allr[:, 3], 50), "streams by, corner p90": np.percentile(allr[:, 3], 90),
         "streams by, all p50": np.percentile(allr[:, 4], 50), "streams by, all p90": np.percentile(allr[:, 4], 90),
         "goes by, across p50": np.percentile(np.abs(allr[:, 0]), 50), "goes by, across p90": np.percentile(np.abs(allr[:, 0]), 90),
         "goes by, up/down p90": np.percentile(np.abs(allr[:, 1]), 90), "comes nearer p90 1/s": np.percentile(np.abs(allr[:, 2]), 90)}
    long = [s for s in segs if len(s) > 2.5 * hz]
    for nm, lo, hi in [("<1 Hz", 0, 1), ("1-3 Hz", 1, 3), ("3-8 Hz", 3, 8)]:
        for ax, c in [("across", 0), ("up/down", 1)]:
            x = np.concatenate([band(s[:, c], hz, lo, hi) for s in long]) if long else np.zeros(1)
            r["hand %s %s" % (ax, nm)] = float(np.sqrt((x ** 2).mean()))
    k = np.exp(-0.5 * (np.arange(-5, 6) / (0.05 * hz)) ** 2)
    k /= k.sum()
    bf = sum(back_and_forth(np.convolve(s[:, 0], k, "same"), hz, 0.12) for s in segs)
    bfy = sum(back_and_forth(np.convolve(s[:, 1], k, "same"), hz, 0.12) for s in segs)
    r["back and forth /min"] = bf / r["seconds"] * 60
    r["up and down /min"] = bfy / r["seconds"] * 60
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("films", nargs="+")
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    cols = {}
    for s in a.films:
        nm, p = s.split("=", 1)
        t0 = t1 = None
        if "@" in p:
            p, t = p.rsplit("@", 1)
            t0, t1 = (float(x) for x in t.split("-"))
        F, hz, h = frames(p, t0, t1)
        cols[nm] = measure(F, hz, h)
    keys = list(next(iter(cols.values())))
    print("%-26s" % "" + "".join("%10s" % c[:9] for c in cols))
    for k in keys:
        print("%-26s" % k + "".join("%10s" % ("%.3f" % c[k] if k in c else "-") for c in cols.values()))
    if a.json:
        json.dump(cols, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
