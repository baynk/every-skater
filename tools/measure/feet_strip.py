#!/usr/bin/env python3
"""Feet and board cut at the film's own resolution, to see whether the feet move on the deck (foot slides) around a landing.

  feet_strip.py OUT.jpg CLIP:FIRST:LAST:STEP[:x,y,w,h] ...      (crop in fractions of the picture; default 0.40,0.60,0.20,0.26)

One row of up to 8 tiles per argument, each tile labelled with the frame number.
"""
import os
import subprocess
import sys
import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import stats as ST  # noqa: E402

M = {"A34": "thps34-pc-a", "B34": "thps34-pc-b", "C34": "thps34-pc-c", "A12": "thps12-pc-a", "B12": "thps12-pc-b"}
TW, NT = 300, 8


def main():
    out, rows = sys.argv[1], []
    for a in sys.argv[2:]:
        q = a.split(":")
        clip, x, y, st = M[q[0]], int(q[1]), int(q[2]), int(q[3])
        c = [float(v) for v in (q[4] if len(q) > 4 else "0.40,0.60,0.20,0.26").split(",")]
        W, H = (2560, 1440) if clip.startswith("thps34") else (1920, 1080)
        X, Y, CW, CH = int(c[0] * W), int(c[1] * H), int(c[2] * W) // 2 * 2, int(c[3] * H) // 2 * 2
        p = ST.pts(clip)
        r = subprocess.run(["nice", "-n", "8", "ffmpeg", "-v", "error", "-threads", "2", "-ss", f"{p[x] - 0.004:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
                            "-frames:v", str(y - x + 1), "-vf", f"crop={CW}:{CH}:{X}:{Y}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True)
        f = np.frombuffer(r.stdout, np.uint8).reshape(-1, CH, CW, 3)
        TH = int(round(CH * TW / CW))
        T = []
        for k in range(0, len(f), st):
            t = cv2.resize(f[k], (TW, TH), interpolation=cv2.INTER_AREA if CW > TW else cv2.INTER_CUBIC)
            cv2.rectangle(t, (0, 0), (86, 15), (0, 0, 0), -1)
            cv2.putText(t, f"{q[0]} {x + k}", (3, 11), 0, 0.4, (255, 255, 255), 1, cv2.LINE_AA)
            T.append(t)
        T = T[:NT]
        while len(T) < NT:
            T.append(np.zeros_like(T[0]))
        rows.append(np.hstack(T))
        print(a, len(f), flush=True)
    cv2.imwrite(out, np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 86])
    print("FEETDONE", out, flush=True)


if __name__ == "__main__":
    main()
