#!/usr/bin/env python3
"""Overview of every comparison moment: every 30th picture (about 0.5 s), one row block per moment.

  moment_sheets.py [--only M04,M11] [--out work/measure_games/sheets/moments]

Writes OUT_1.jpg ... with three moments each, to check by eye that no menu, pause or cut is inside.
"""
import argparse
import os
import subprocess
import sys
import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import stats as ST  # noqa: E402

W, H, COLS = 274, 154, 7


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only")
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "sheets", "moments"))
    a = ap.parse_args()
    blocks = []
    for l in open(os.path.join(HERE, "moments.csv")):
        if l.startswith("#") or not l.strip():
            continue
        i, clip, x, y = l.split("|")[:4]
        if a.only and i not in a.only.split(","):
            continue
        x, y = int(x), int(y)
        p = ST.pts(clip)
        step = max(1, round((y - x) / 20))
        r = subprocess.run(["nice", "-n", "8", "ffmpeg", "-v", "error", "-hwaccel", "videotoolbox", "-threads", "2", "-ss", f"{p[x] - 0.004:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
                            "-frames:v", str(y - x + 1), "-vf", f"scale={W}:{H}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True)
        f = np.frombuffer(r.stdout, np.uint8).reshape(-1, H, W, 3)
        T = []
        for k in range(0, len(f), step):
            t = f[k].copy()
            cv2.rectangle(t, (0, 0), (92, 15), (0, 0, 0), -1)
            cv2.putText(t, f"{i} {x + k}", (3, 11), cv2.FONT_HERSHEY_SIMPLEX, 0.38, (255, 255, 255), 1, cv2.LINE_AA)
            T.append(t)
        T = T[:21]
        while len(T) < 21:
            T.append(np.zeros_like(T[0]))
        blocks.append(np.vstack([np.hstack(T[j:j + COLS]) for j in range(0, 21, COLS)]))
        print(i, len(f), flush=True)
    for j in range(0, len(blocks), 3):
        cv2.imwrite(f"{a.out}_{j // 3 + 1}.jpg", np.vstack(blocks[j:j + 3]), [cv2.IMWRITE_JPEG_QUALITY, 82])
    print("MOMENTSDONE", flush=True)


if __name__ == "__main__":
    main()
