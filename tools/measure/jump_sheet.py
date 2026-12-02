#!/usr/bin/env python3
"""Contact sheets of the candidates of camera_jumps.py: the picture before and the picture itself.

  jump_sheet.py [--out work/measure_games/sheets/jumps]
"""
import argparse
import json
import os
import subprocess
import sys
import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import stats as ST  # noqa: E402

W, H, PER_ROW, ROWS = 192, 108, 5, 9
SHORT = {"thps34-pc-a": "A34", "thps34-pc-b": "B34", "thps34-pc-c": "C34", "thps12-pc-a": "A12", "thps12-pc-b": "B12"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "sheets", "jumps"))
    a = ap.parse_args()
    J = json.load(open(os.path.join(ROOT, "work", "measure_games", "camera_jumps.json")))
    T = []
    for r in J["candidates"]:
        c, n = r["clip"], r["frame"]
        p = ST.pts(c)
        q = subprocess.run(["nice", "-n", "8", "ffmpeg", "-v", "error", "-threads", "2", "-ss", f"{p[n - 1] - 0.004:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", c + ".mp4"),
                            "-frames:v", "2", "-vf", f"scale={W}:{H}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True)
        f = np.frombuffer(q.stdout, np.uint8).reshape(-1, H, W, 3)
        t = np.hstack([f[0], f[1]]).copy()
        cv2.rectangle(t, (0, 0), (80, 14), (0, 0, 0), -1)
        cv2.putText(t, f"{SHORT[c]} {n}", (3, 11), cv2.FONT_HERSHEY_SIMPLEX, 0.38, (255, 255, 255), 1, cv2.LINE_AA)
        cv2.rectangle(t, (0, 0), (2 * W - 1, H - 1), (0, 0, 0), 1)
        T.append(t)
        print(SHORT[c], n, flush=True)
    k = PER_ROW * ROWS
    for j in range(0, len(T), k):
        B = T[j:j + k]
        while len(B) % PER_ROW:
            B.append(np.zeros_like(B[0]))
        cv2.imwrite(f"{a.out}_{j // k + 1}.jpg", np.vstack([np.hstack(B[i:i + PER_ROW]) for i in range(0, len(B), PER_ROW)]), [cv2.IMWRITE_JPEG_QUALITY, 84])
    print("JUMPSHEETDONE", len(T), flush=True)


if __name__ == "__main__":
    main()
