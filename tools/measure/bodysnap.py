#!/usr/bin/env python3
"""How far the body axis turns between two pictures (bodysnap.csv), from the same 2D pose as pose.py.

  bodysnap.py [--out work/measure_games/bodysnap.json]

Axis = line from the middle of the ankles to the neck; 0 deg = upright in the picture, + = leaning right. For
each row the pictures from-2 to to+2 are read straight from the film, so the usual picture-to-picture change is
known too. Also writes an overlay strip (sheets/bodysnap.jpg) to check the pose by eye. +-6 deg.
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
import pose as PO   # noqa: E402

W, H = 1280, 720
BONES = [(18, 19), (19, 11), (19, 12), (11, 13), (13, 15), (12, 14), (14, 16), (18, 5), (18, 6), (5, 7), (7, 9), (6, 8), (8, 10), (17, 18)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "work", "measure_games", "bodysnap.json"))
    a = ap.parse_args()
    cv2.setNumThreads(1)
    sess = PO.make_session(False, 3)
    out, rows = [], []
    for l in open(os.path.join(HERE, "bodysnap.csv")):
        l = l.strip()
        if not l or l.startswith("#"):
            continue
        i, clip, x, y, box, what = l.split("|")
        x, y = int(x), int(y)
        p = ST.pts(clip)
        n0, n1 = x - 2, y + 2
        r = subprocess.run(["nice", "-n", "8", "ffmpeg", "-v", "error", "-threads", "2", "-ss", f"{p[n0] - 0.004:.4f}", "-i", os.path.join(ROOT, "refs", "clips", "games", clip + ".mp4"),
                            "-frames:v", str(n1 - n0 + 1), "-vf", f"scale={W}:{H}", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True)
        f = np.frombuffer(r.stdout, np.uint8).reshape(-1, H, W, 3)
        b = [float(v) for v in box.split(",")]
        b0 = (b[0] * W, b[1] * H, b[2] * W, b[3] * H)
        ang, kps, scs, tiles = [], [], [], []
        for k in range(len(f)):
            q, s = PO.infer(sess, f[k], b0)
            g = s > 0.35
            if g.sum() >= 8:
                q, s = PO.infer(sess, f[k], (q[g, 0].min(), q[g, 1].min(), q[g, 0].max(), q[g, 1].max()), 1.35)
            an, nk = (q[15] + q[16]) / 2, q[18]
            v = nk - an
            ang.append(float(np.degrees(np.arctan2(v[0], -v[1]))))
            kps.append(q)
            scs.append(float(np.mean(s[[5, 6, 11, 12, 15, 16, 18]])))
            t = f[k].copy()
            for u, w in BONES:
                cv2.line(t, tuple(int(c) for c in q[u]), tuple(int(c) for c in q[w]), (0, 255, 255), 3, cv2.LINE_AA)
            t = cv2.resize(t[100:660, 280:1000], (360, 280), interpolation=cv2.INTER_AREA)
            cv2.putText(t, f"{i} {n0 + k}  {ang[-1]:+.0f}", (5, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1, cv2.LINE_AA)
            tiles.append(t)
        while len(tiles) < 6:
            tiles.append(np.zeros_like(tiles[0]))
        rows.append(np.hstack(tiles[:6]))
        d = [((ang[k + 1] - ang[k] + 180) % 360) - 180 for k in range(len(ang) - 1)]
        j = x - n0
        usual = float(np.median([abs(v) for k, v in enumerate(d) if k != j]))
        dp = os.path.join(ROOT, "work", "measure_games", f"diff_{clip}.npy")    # from camera_jumps.py; below 0.5 = the picture repeats the one before
        rep = bool(np.load(dp)[x] < 0.5) if os.path.exists(dp) else None
        out.append(dict(id=i, clip=clip, frames=[x, y], what=what, from_is_repeat=rep, axis_before=round(ang[j], 1), axis_after=round(ang[j + 1], 1), turn_deg=round(d[j], 1), usual_step_deg=round(usual, 1), score=round(min(scs), 2), all_axes=[round(v, 1) for v in ang]))
        print(out[-1], flush=True)
    json.dump(out, open(a.out, "w"), indent=1)
    cv2.imwrite(os.path.join(ROOT, "work", "measure_games", "sheets", "bodysnap.jpg"), np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 84])
    print("BODYSNAPDONE", flush=True)


if __name__ == "__main__":
    main()
