#!/usr/bin/env python3
"""Is the picture just before a one-frame pose jump a repeat of the one before it?

  landing_repeats.py [--out work/measure_games/landing_repeats.json]

A repeated picture (a dropped frame in the recording, or the game holding a frame) makes the next pose step
cover two frames of time, so it must not be read as a pose that is replaced in one frame. For every landing in
bodystats.json the pictures from five before to four after the jump are cut from the film (480x270, grey) and the mean
absolute difference of neighbours is measured on the whole picture without the HUD rows. A picture counts as
a repeat when its difference from the one before is below 30 % of the median of the other differences in the window.
"""
import argparse
import json
import os
import subprocess
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import stats as ST  # noqa: E402


# other one-frame changes cited in the report
EXTRA = [("X1", "thps34-pc-b", 3104), ("X2", "thps34-pc-b", 3118), ("X3", "thps34-pc-a", 1361), ("X4", "thps34-pc-a", 3784), ("X5", "thps34-pc-a", 4320), ("X6", "thps12-pc-a", 2282)]


def small(clip, a, b, w=480, h=270):
    p = ST.pts(clip)
    cmd = ["nice", "-n", "5", "ffmpeg", "-v", "error", "-threads", "2", "-ss", f"{p[a] - 0.004:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
           "-frames:v", str(b - a + 1), "-vf", f"scale={w}:{h}", "-f", "rawvideo", "-pix_fmt", "gray", "-"]
    r = subprocess.run(cmd, capture_output=True)
    return np.frombuffer(r.stdout, np.uint8).reshape(-1, h, w).astype(np.float32)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "landing_repeats.json"))
    a = ap.parse_args()
    B = ST.jl("bodystats.json")
    out = []
    items = [dict(id=q["id"], clip=q["clip"], frame_from=q["frame_from"], frame_to=q["frame_to"], step=q["step"], iso=q["iso"]) for q in B["pops"]]
    for e in ST.events():              # frames in which the board is put on a rail
        if e["kind"] == "grind" and "snap" in e["m"] and e["clip"].startswith("thps") and e["clip"] != "thps2-ps1":
            k = int(np.floor(e["m"]["snap"]))
            items.append(dict(id=e["id"], clip=e["clip"], frame_from=k, frame_to=k + 1, step=float("nan"), iso=float("nan")))
    for i, clip, k in EXTRA:
        items.append(dict(id=i, clip=clip, frame_from=k, frame_to=k + 1, step=float("nan"), iso=float("nan")))
    for q in items:
        lo, hi = q["frame_from"] - 5, q["frame_to"] + 4
        f = small(q["clip"], lo, hi)
        if len(f) != hi - lo + 1:
            print(q["id"], "short read", len(f))
            continue
        d = np.abs(np.diff(f[:, 30:150], axis=0)).mean((1, 2))       # rows 30-150 of 270: above the score text, below the timer
        n = np.arange(lo + 1, hi + 1)
        rep = []
        for i in range(len(d)):
            m = np.median(np.delete(d, i))
            if m > 0.6 and d[i] < 0.30 * m:
                rep.append(int(n[i]))
        r = dict(id=q["id"], clip=q["clip"], frame_from=q["frame_from"], frame_to=q["frame_to"], step=q["step"], iso=q["iso"], repeats=rep, from_is_repeat=q["frame_from"] in rep, diffs={int(k): round(float(v), 2) for k, v in zip(n, d)})
        out.append(r)
        print(q["id"], q["clip"], f"{q['frame_from']}->{q['frame_to']}", "step %.3f iso %.1f" % (q["step"], q["iso"]), "repeats", rep, "diffs", [round(float(v), 1) for v in d], flush=True)
    json.dump(out, open(a.out, "w"), indent=1)
    print("REPEATSDONE", flush=True)


if __name__ == "__main__":
    main()
