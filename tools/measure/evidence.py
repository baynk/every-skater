#!/usr/bin/env python3
"""Evidence sheets: a few frames per claim, cut straight from the films.

  evidence.py [--out research/measure_games_evidence] [--rows 6]

Rows are in evidence.csv. Pictures are taken by time from pts.csv (frame N is the Nth picture), scaled to
1280x720 and cropped. Writes OUT_1.jpg, OUT_2.jpg ... with six rows each.
"""
import argparse
import os
import subprocess
import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
import sys  # noqa: E402
sys.path.insert(0, HERE)
import stats as ST  # noqa: E402


def grab(clip, a, b):
    p = ST.pts(clip)
    cmd = ["nice", "-n", "5", "ffmpeg", "-v", "error", "-threads", "2", "-ss", f"{p[a] - 0.004:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
           "-frames:v", str(b - a + 1), "-vf", "scale=1280:720", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"]
    r = subprocess.run(cmd, capture_output=True)
    f = np.frombuffer(r.stdout, np.uint8).reshape(-1, 720, 1280, 3)
    return {a + i: f[i] for i in range(len(f))}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "research", "measure_games_evidence"))
    ap.add_argument("--rows", type=int, default=6)
    ap.add_argument("--only")
    a = ap.parse_args()
    rows = []
    for l in open(os.path.join(HERE, "evidence.csv")):
        l = l.strip()
        if not l or l.startswith("#"):
            continue
        i, clip, fr, crop, cap = l.split("|")
        if a.only and i not in a.only.split(","):
            continue
        fr = [int(v) for v in fr.split(",")]
        x, y, w, h = [int(v) for v in crop.split(",")]
        ims = {}
        s = sorted(fr)
        k = 0
        while k < len(s):            # frames far apart are fetched separately
            j = k
            while j + 1 < len(s) and s[j + 1] - s[j] <= 40:
                j += 1
            ims.update(grab(clip, s[k], s[j]))
            k = j + 1
        tiles = []
        for n in fr:
            t = cv2.resize(ims[n][y:y + h, x:x + w], (int(round(300 * w / h)), 300), interpolation=cv2.INTER_AREA)
            cv2.rectangle(t, (0, 0), (74, 22), (0, 0, 0), -1)
            cv2.putText(t, str(n), (5, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 1, cv2.LINE_AA)
            tiles.append(t)
        row = np.hstack(tiles)
        bar = np.zeros((28, row.shape[1], 3), np.uint8)
        cv2.putText(bar, f"{i} {clip}: {cap}", (6, 19), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1, cv2.LINE_AA)
        rows.append(np.vstack([bar, row]))
        print(i, "done", flush=True)
    for p in range(0, len(rows), a.rows):
        block = rows[p:p + a.rows]
        w = max(r.shape[1] for r in block)
        block = [np.pad(r, ((0, 0), (0, w - r.shape[1]), (0, 0))) for r in block]
        cv2.imwrite(f"{a.out}_{p // a.rows + 1}.jpg", np.vstack(block), [cv2.IMWRITE_JPEG_QUALITY, 82])
    print("EVIDENCEDONE", flush=True)


if __name__ == "__main__":
    main()
