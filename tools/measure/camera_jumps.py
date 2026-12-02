#!/usr/bin/env python3
"""Find pictures that differ from the one before far more than their neighbours do: cuts, camera jumps, flashes.

  camera_jumps.py [--ratio 2.0] [--again] [--out work/measure_games/camera_jumps.json]

Every play segment (segments.csv) of the five THPS clips is decoded at 192x108 grey. d[n] = mean absolute
difference between picture n and n-1 (kept in work/measure_games/diff_<clip>.npy; --again decodes once more). A
picture that repeats the one before has d below 0.5; the next one then covers two frames and its d is halved. A
candidate has d >= 14 and d >= ratio x the larger of the medians of the six pictures before and the six after it,
or d >= 30 (after halving) and 1.5 x. Each candidate still has to be looked at (jump_sheet.py); what it is goes
into jumps.csv by hand. Writes the candidates with their d and neighbours, and the minutes of play searched.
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

W, H = 192, 108


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ratio", type=float, default=2.0)
    ap.add_argument("--again", action="store_true")
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "camera_jumps.json"))
    a = ap.parse_args()
    out, minutes = [], {}
    seg = [l.strip().split(",") for l in open(os.path.join(HERE, "segments.csv")) if l.startswith("thps")]
    for clip in ("thps34-pc-a", "thps34-pc-b", "thps34-pc-c", "thps12-pc-a", "thps12-pc-b"):
        p = ST.pts(clip)
        n0 = max(p)
        kept = os.path.join(ROOT, "work", "measure_games", f"diff_{clip}.npy")
        if os.path.exists(kept) and not a.again:
            d = np.load(kept)
        else:
            cmd = ["nice", "-n", "8", "ffmpeg", "-v", "error", "-hwaccel", "videotoolbox", "-threads", "2", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
                   "-an", "-vf", f"scale={W}:{H}:flags=area", "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "gray", "-"]
            pr = subprocess.Popen(cmd, stdout=subprocess.PIPE)
            d = [0.0]
            prev = None
            while True:
                b = pr.stdout.read(W * H)
                if len(b) < W * H:
                    break
                g = np.frombuffer(b, np.uint8).astype(np.float32)
                if prev is not None:
                    d.append(float(np.abs(g - prev).mean()))
                prev = g
            pr.wait()
            d = np.array(d)
            np.save(kept, d)
        rep = d < 0.5
        e = d.copy()
        for k in range(1, len(d)):
            if rep[k - 1] and not rep[k]:
                e[k] = d[k] / 2.0
        print(clip, "pictures", len(d), "pts", n0 + 1, "repeats", int(rep.sum()), flush=True)
        for s in seg:
            if s[0] != clip:
                continue
            x, y = int(s[1]), min(int(s[2]), len(d) - 1)
            minutes[clip] = minutes.get(clip, 0.0) + (ST.tf(clip, y) - ST.tf(clip, x)) / 60.0
            for k in range(x + 1, y):
                if e[k] < 14 or rep[k]:
                    continue
                L = e[max(x + 1, k - 6):k][~rep[max(x + 1, k - 6):k]]
                R = e[k + 1:min(y, k + 7)][~rep[k + 1:min(y, k + 7)]]
                if len(L) < 3 or len(R) < 3:
                    continue
                m = max(np.median(L), np.median(R))
                if e[k] >= a.ratio * m or (e[k] >= 30 and e[k] >= 1.5 * m):
                    out.append(dict(clip=clip, frame=k, diff=round(float(d[k]), 1), before_is_repeat=bool(rep[k - 1]), neighbours=round(float(m), 1), ratio=round(float(e[k] / max(m, 0.1)), 2)))
    json.dump(dict(minutes=minutes, ratio=a.ratio, candidates=out), open(a.out, "w"), indent=1)
    for r in out:
        print(r, flush=True)
    print("JUMPSDONE", len(out), {k: round(v, 2) for k, v in minutes.items()}, flush=True)


if __name__ == "__main__":
    main()
