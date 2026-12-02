#!/usr/bin/env python3
"""The skater at the film's own resolution, for a look at the modelling, cloth, hands, shading and shadow.

  native_crops.py            writes research/measure_games_evidence_6.jpg (THPS 3+4) and _7.jpg (THPS 1+2)

Crop: 24 % of the width and 42 % of the height around the skater (x 0.38, y 0.40), native pixels, shown at 500 px wide.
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
SHEETS = {6: ["B34:5030", "B34:6280", "C34:7200", "A34:7990", "C34:5600", "A34:6450", "B34:530", "C34:1300"],
          7: ["A12:640", "A12:3630", "A12:7720", "A12:8860", "B12:470", "B12:720", "B12:5860", "A12:660"]}
CROP, NC, TW = (0.38, 0.40, 0.24, 0.42), 4, 500


def main():
    for k, L in SHEETS.items():
        tiles = []
        for a in L:
            c, n = a.split(":")
            clip, n = M[c], int(n)
            W, H = (2560, 1440) if clip.startswith("thps34") else (1920, 1080)
            X, Y, CW, CH = (int(v) // 2 * 2 for v in (CROP[0] * W, CROP[1] * H, CROP[2] * W, CROP[3] * H))
            t0 = ST.pts(clip)[n] - 0.004
            r = subprocess.run(["nice", "-n", "8", "ffmpeg", "-v", "error", "-threads", "2", "-ss", f"{t0:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
                                "-frames:v", "1", "-vf", f"crop={CW}:{CH}:{X}:{Y}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True)
            f = np.frombuffer(r.stdout, np.uint8).reshape(CH, CW, 3)
            t = cv2.resize(f, (TW, int(CH * TW / CW)), interpolation=cv2.INTER_AREA if CW > TW else cv2.INTER_CUBIC)
            cv2.rectangle(t, (0, 0), (110, 18), (0, 0, 0), -1)
            cv2.putText(t, a.replace(":", " "), (3, 13), 0, 0.45, (255, 255, 255), 1, cv2.LINE_AA)
            tiles.append(t)
        cv2.imwrite(os.path.join(ROOT, "research", f"measure_games_evidence_{k}.jpg"), np.vstack([np.hstack(tiles[i:i + NC]) for i in range(0, len(tiles), NC)]), [cv2.IMWRITE_JPEG_QUALITY, 88])
        print("NATIVEDONE", k, flush=True)


if __name__ == "__main__":
    main()
