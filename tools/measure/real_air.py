#!/usr/bin/env python3
"""Airs of real skaters out of ramps, the way heights.py read the games': how high the feet go over where they left the lip.

  real_air.py OUT.json [id ...]        (research/real_more/airs.csv: id|film|leave|back|box at leave as shares of the picture|what)

2D pose of the rider in every picture (RTMPose-x, as for the games), his scale from the longer shin (0.43 m) and the neck to hip line (0.69 m), the median
of both over the air; the camera's motion from the background (corners of the whole picture but for the rider, similarity from picture to picture,
chained back to the picture of the leaving). Feet: the middle of the six foot points. Height = how far the feet's middle is over where it is at `leave`,
along the picture's upright, at its highest, less the line to where it is at `back` (both at the lip). `g`: 8 height / T squared with T from leave
to back: a film that is slowed down shows it (PROTOCOL.md: left out of every time when under 6.5).
Error: the man's lengths 4.5 %, the scale's spread over the air (told), the lens (wide ones: told by eye), 15 to 25 % in all.
"""
import json
import os
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
TRACK_TOOLS = os.environ.get("TRACK_TOOLS", os.path.join(ROOT, "tools", "track"))          # (a worktree has no films: the project's own)
CLIPS = os.path.join(TRACK_TOOLS, "..", "..", "refs", "clips")
sys.path.insert(0, TRACK_TOOLS)
SHIN, TORSO = 0.43, 0.69
FOOT = [20, 21, 22, 23, 24, 25]


def scale(kp, sc, thr=0.3):
    """Pixels a metre, from the longer shin and the trunk."""
    L = lambda i, j: np.linalg.norm(kp[:, i] - kp[:, j], axis=1)
    sh = np.maximum(L(13, 15), L(14, 16)) / SHIN
    tr = L(18, 19) / TORSO
    return np.maximum(sh, tr)          # (both are only ever seen too short: the longer reading is the nearer to the truth)


def chain(grays, boxes):
    """Similarities that take a point of picture i to the first picture, by the background."""
    import real_speed as S
    M = [np.eye(3)]
    for i in range(len(grays) - 1):
        h, w = grays[i].shape
        x0, y0, x1, y1 = boxes[i]
        pad = 0.15 * (y1 - y0)
        G, n = S.background(grays[i], grays[i + 1], (x0 - pad, y0 - pad, x1 + pad, y1 + pad), (0, w, 0, h))
        A = np.eye(3)
        if G is not None:
            A[:2] = G
        M.append(M[-1] @ np.linalg.inv(A))
    return M


def air(path, leave, back, box):
    import pose as PO
    from video import Video
    v = Video(path)
    sess = PO.make_session(False, 3)
    kps, scs, gr, bx, ns = [], [], [], [], []
    b = None
    for n, im in v.frames(leave, back):
        h, w = im.shape[:2]
        k = 960.0 / w
        im = cv2.resize(im, (960, int(round(h * k))), interpolation=cv2.INTER_AREA)
        h, w = im.shape[:2]
        if b is None:
            b = (box[0] * w, box[1] * h, box[2] * w, box[3] * h)
            p, s = PO.infer(sess, im, b)
            g = s > 0.35
            if g.sum() >= 8:
                b = (p[g, 0].min(), p[g, 1].min(), p[g, 0].max(), p[g, 1].max())
        p, s = PO.infer(sess, im, b, 1.35)
        g = s > 0.35
        if g.sum() >= 8:
            b = (p[g, 0].min(), p[g, 1].min(), p[g, 0].max(), p[g, 1].max())
        kps.append(p)
        scs.append(s)
        bx.append(b)
        ns.append(n)
        gr.append(cv2.cvtColor(im, cv2.COLOR_BGR2GRAY))
    kp, sc = np.array(kps), np.array(scs)
    M = chain(gr, bx)
    ft = kp[:, FOOT].mean(1)
    st = np.array([(M[i] @ np.r_[ft[i], 1.0])[:2] / (M[i] @ np.r_[ft[i], 1.0])[2] for i in range(len(ft))])
    zoom = np.array([np.linalg.norm(m[:2, 0]) for m in M])
    px = scale(kp, sc) * zoom                       # in pixels of the first picture
    s = np.array([np.median(px[max(0, i - 2):i + 3]) for i in range(len(px))])
    y = -(st[:, 1] - st[0, 1])
    y = np.array([np.median(y[max(0, i - 1):i + 2]) for i in range(len(y))])
    base = np.linspace(y[0], y[-1], len(y))
    k = int(np.argmax(y - base))
    up = (y - base)[k] / np.percentile(s, 60)
    T = v.time(ns[-1]) - v.time(ns[0])
    return dict(height=float(up), T=float(T), g=float(8 * up / T ** 2), at=int(ns[k]), px_per_m=float(np.percentile(s, 60)), px_spread=[float(np.percentile(s, 20)), float(np.percentile(s, 80))],
                back_minus_leave_m=float((y[-1] - y[0]) / np.percentile(s, 60)), sideways_m=float((st[-1, 0] - st[0, 0]) / np.percentile(s, 60)), score=float(sc.mean()), n=len(ns))


def main():
    out = sys.argv[1]
    want = sys.argv[2:]
    res = json.load(open(out)) if os.path.exists(out) else {}
    for l in open(os.path.join(ROOT, "research", "real_more", "airs.csv")):
        l = l.rstrip("\n")
        if not l or l.startswith("#") or l.startswith("id|"):
            continue
        i, film, leave, back, box, what = l.split("|")
        if want and i not in want:
            continue
        try:
            res[i] = air(os.path.join(CLIPS, film), int(leave), int(back), [float(x) for x in box.split()])
            print(i, {k: (round(x, 2) if isinstance(x, float) else x) for k, x in res[i].items()}, what, flush=True)
        except Exception as e:                         # noqa: BLE001  (told, and the others go on)
            print(i, "NOT READ", type(e).__name__, e, flush=True)
        json.dump(res, open(out, "w"), indent=1)


if __name__ == "__main__":
    main()
