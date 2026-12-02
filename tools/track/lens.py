#!/usr/bin/env python3
"""A very wide lens made straight, so that the rest of the tracking can treat the picture as an ordinary one.

Equidistant lens: a thing at an angle a from the axis is f * a pixels from the middle of the picture (an ordinary lens: f * tan a).
A segment filmed with one says so in segs.py: fisheye=(f, f of the straight picture, (width, height) of it).

  lens.py FILE FRAME [FRAME ...]     focal length from straight edges (seams of a pavement, ledges, buildings) -> research/track/lens.json
"""
import functools
import json
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RECORD = os.path.join(ROOT, "research", "track", "lens.json")
FS = np.arange(420.0, 781.0, 10.0)           # focal lengths tried
TOL = np.sin(np.radians(1.0))                # how far off its vanishing point a seam may point


@functools.lru_cache(maxsize=4)
def straight_map(size, f, out_f, out_size):
    (w, h), (W, H) = size, out_size
    x, y = np.meshgrid(np.arange(W) - (W - 1) / 2, np.arange(H) - (H - 1) / 2)
    r = np.hypot(x, y)
    s = np.where(r > 1e-6, f * np.arctan(r / out_f) / np.maximum(r, 1e-9), f / out_f)
    return np.float32(x * s + (w - 1) / 2), np.float32(y * s + (h - 1) / 2)


def straighten(im, f, out_f, out_size):
    mx, my = straight_map((im.shape[1], im.shape[0]), f, out_f, tuple(out_size))
    return cv2.remap(im, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT)


def to_straight(p, size, f, out_f, out_size):
    """Places (N,2) in the film's picture -> in the straight one."""
    (w, h), (W, H) = size, out_size
    q = np.asarray(p, float) - [(w - 1) / 2, (h - 1) / 2]
    r = np.linalg.norm(q, axis=1)
    s = np.where(r > 1e-6, out_f * np.tan(r / f) / np.maximum(r, 1e-9), out_f / f)
    return q * s[:, None] + [(W - 1) / 2, (H - 1) / 2]


def lines(im, least=28.0):
    """Straight bits of edge (M,4) in a picture, short enough that a bowed seam is many of them."""
    g = cv2.GaussianBlur(cv2.cvtColor(im, cv2.COLOR_BGR2GRAY), (0, 0), 1.0)
    L = cv2.createLineSegmentDetector().detect(g)[0]
    L = np.zeros((0, 4)) if L is None else L.reshape(-1, 4).astype(float)
    return L[np.hypot(L[:, 2] - L[:, 0], L[:, 3] - L[:, 1]) > least]


def planes(L, size, f, wide=True):
    """Each bit of edge spans a plane with the camera: its normal (M,3), and how long the bit is as an angle."""
    def ray(p):
        q = p - [(size[0] - 1) / 2, (size[1] - 1) / 2]
        r = np.linalg.norm(q, axis=1)
        a = r / f if wide else np.arctan(r / f)
        return np.column_stack([q * (np.sin(a) / np.maximum(r, 1e-9))[:, None], np.cos(a)])
    n = np.cross(ray(L[:, :2]), ray(L[:, 2:]))
    s = np.linalg.norm(n, axis=1)
    return n / np.maximum(s, 1e-12)[:, None], s


def two_directions(n, w, rng, tries=600):
    """(share of the edges, by length, that run to the two best vanishing points; the two directions)."""
    left = np.ones(len(n), bool)
    tot, dirs = 0.0, []
    for _ in range(2):
        idx = np.flatnonzero(left)
        if len(idx) < 4:
            break
        i, j = rng.choice(idx, (2, tries))
        x = np.cross(n[i], n[j])
        q = np.linalg.norm(x, axis=1)
        x = x[q > .15] / q[q > .15][:, None]
        if not len(x):
            break
        e = np.abs(n[idx] @ x.T)
        s = w[idx] @ np.maximum(0, 1 - (e / TOL) ** 2)
        tot += s.max()
        v = x[int(s.argmax())]
        for _ in range(5):
            m = left & (np.abs(n @ v) < 1.5 * TOL)
            if m.sum() < 3:
                break
            v = np.linalg.svd(n[m] * w[m][:, None])[2][-1]
        dirs.append(v)
        left &= ~(np.abs(n @ v) < 2 * TOL)
    return tot / w.sum(), dirs


def focal_from_lines(Ls, size):
    """Focal length of an equidistant lens from straight edges: an array (M,4), or a list of them for several pictures."""
    Ls = [Ls] if isinstance(Ls, np.ndarray) else Ls
    curve = np.zeros(len(FS))
    for k, f in enumerate(FS):
        for L in Ls:
            curve[k] += two_directions(*planes(L, size, f), np.random.default_rng(0))[0] / len(Ls)
    pin = max(np.mean([two_directions(*planes(L, size, f, wide=False), np.random.default_rng(0))[0] for L in Ls]) for f in np.arange(400.0, 1001.0, 100.0))
    soft = np.convolve(np.pad(curve, 1, mode="edge"), [.25, .5, .25], mode="valid")
    k = int(np.clip(soft.argmax(), 1, len(FS) - 2))
    a, b, c = soft[k - 1:k + 2]
    f = FS[k] + 10.0 * (0.5 * (a - c) / (a - 2 * b + c) if a - 2 * b + c < 0 else 0.0)
    ang = []
    for L in Ls:
        d = two_directions(*planes(L, size, f), np.random.default_rng(0))[1]
        if len(d) == 2:
            ang.append(np.degrees(np.arccos(min(1.0, abs(d[0] @ d[1])))))
    near = FS[soft > .9 * soft.max()]
    return dict(f=round(float(f), 1), lo=float(near.min()), hi=float(near.max()), score=round(float(curve.max()), 3), score_pinhole=round(float(pin), 3), angle=round(float(np.median(ang)), 1) if ang else None)


def measured(file):
    """What lens.py found on this film."""
    return json.load(open(RECORD))[file]


def main(file, frames):
    import segio
    from video import Video
    v = Video(os.path.join(segio.CLIPS, file))
    got = {}
    Ls = []
    for n in frames:
        L = lines(v.frame(n))
        Ls.append(L)
        got[n] = focal_from_lines(L, (v.w, v.h))
        print(n, len(L), got[n], flush=True)
    r = focal_from_lines(Ls, (v.w, v.h))
    r.update(frames={str(n): q for n, q in got.items()}, size=[v.w, v.h],
             note="equidistant lens; f in pixels of the film; lo and hi: where the share of edges that run to two vanishing points is above 0.9 of its best")
    rec = json.load(open(RECORD)) if os.path.exists(RECORD) else {}
    rec[file] = r
    with open(RECORD, "w") as fh:
        json.dump(rec, fh, indent=1)
        fh.write("\n")
    print(file, r)


if __name__ == "__main__":
    main(sys.argv[1], [int(a) for a in sys.argv[2:]])
