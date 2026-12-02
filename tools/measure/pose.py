#!/usr/bin/env python3
"""2D pose of the (single, roughly centred) skater over a range of dumped frames.

  pose.py CLIPDIR OUT.npz --from 696 --to 760 [--step 1] [--box x0,y0,x1,y1] [--coreml]
  pose.py CLIPDIR OUT.npz --ranges 696-760,4880-4940 ...

Model: RTMPose-x, Halpe-26 keypoints (head top, heels and toes included), run with
onnxruntime from work/models (fetched by the tracking work, see SOURCES.md).
The search box starts at --box (fractions) and then follows the last pose, so no
person detector is needed. OUT has: frames, kp (n,26,2) in pixels, score (n,26).

Halpe-26 order: 0 nose 1 leye 2 reye 3 lear 4 rear 5 lsho 6 rsho 7 lelb 8 relb
9 lwri 10 rwri 11 lhip 12 rhip 13 lkne 14 rkne 15 lank 16 rank 17 headtop 18 neck
19 hip 20 lbigtoe 21 rbigtoe 22 lsmalltoe 23 rsmalltoe 24 lheel 25 rheel
"""
import argparse
import glob
import os
import sys
import time
import cv2
import numpy as np
import onnxruntime as ort

W, H = 288, 384
MEAN = np.array([123.675, 116.28, 103.53], np.float32)
STD = np.array([58.395, 57.12, 57.375], np.float32)


def find_model():
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.join(here, "..", "..", "work", "models", "rtmpose_h26")
    c = glob.glob(os.path.join(root, "**", "*.onnx"), recursive=True)
    if not c:
        sys.exit("no rtmpose_h26 onnx under work/models")
    return c[0]


def make_session(coreml=False, threads=3):
    so = ort.SessionOptions()
    so.intra_op_num_threads = threads
    so.inter_op_num_threads = 1
    prov = ["CoreMLExecutionProvider", "CPUExecutionProvider"] if coreml else ["CPUExecutionProvider"]
    return ort.InferenceSession(find_model(), so, providers=prov)


def affine(center, scale):
    """box (center, (w,h)) -> 288x384 input, keeping aspect ratio."""
    w, h = scale
    ar = W / H
    if w > h * ar:
        h = w / ar
    else:
        w = h * ar
    sx = W / w
    M = np.array([[sx, 0, W / 2 - sx * center[0]], [0, sx, H / 2 - sx * center[1]]], np.float32)
    return M


def infer(sess, im, box, pad=1.25):
    x0, y0, x1, y1 = box
    c = ((x0 + x1) / 2, (y0 + y1) / 2)
    s = ((x1 - x0) * pad, (y1 - y0) * pad)
    M = affine(c, s)
    crop = cv2.warpAffine(im, M, (W, H), flags=cv2.INTER_LINEAR)
    x = (cv2.cvtColor(crop, cv2.COLOR_BGR2RGB).astype(np.float32) - MEAN) / STD
    x = x.transpose(2, 0, 1)[None]
    sxo, syo = sess.run(None, {sess.get_inputs()[0].name: x})
    ix = sxo[0].argmax(1)
    iy = syo[0].argmax(1)
    sc = np.minimum(sxo[0].max(1), syo[0].max(1))

    def sub(arr, i):  # parabolic sub-bin refinement
        out = i.astype(float)
        for k in range(len(i)):
            j = i[k]
            if 0 < j < arr.shape[1] - 1:
                a, b, d = arr[k, j - 1], arr[k, j], arr[k, j + 1]
                den = a - 2 * b + d
                if abs(den) > 1e-9:
                    out[k] = j + 0.5 * (a - d) / den
        return out

    kx = sub(sxo[0], ix) / 2.0
    ky = sub(syo[0], iy) / 2.0
    Mi = cv2.invertAffineTransform(M)
    p = np.stack([kx, ky], 1) @ Mi[:, :2].T + Mi[:, 2]
    return p, sc


def run(d, frames, box0, sess, verbose=True, reset_every=None, thr=0.35):
    kps, scs, used = [], [], []
    box = None
    t0 = time.time()
    for n in frames:
        im = cv2.imread(os.path.join(d, f"{n:06d}.jpg"))
        if im is None:
            continue
        h, w = im.shape[:2]
        if box is None:
            box = (box0[0] * w, box0[1] * h, box0[2] * w, box0[3] * h)
            p, s = infer(sess, im, box)
            g = s > thr
            if g.sum() >= 8:
                box = (p[g, 0].min(), p[g, 1].min(), p[g, 0].max(), p[g, 1].max())
        p, s = infer(sess, im, box, 1.35)
        g = s > thr
        if g.sum() >= 10:
            nb = np.array([p[g, 0].min(), p[g, 1].min(), p[g, 0].max(), p[g, 1].max()])
            # keep the box from collapsing
            cw, ch = nb[2] - nb[0], nb[3] - nb[1]
            if ch > 0.08 * h:
                box = tuple(nb)
            else:
                box = None
        else:
            box = None
        kps.append(p)
        scs.append(s)
        used.append(n)
    if verbose:
        print(f"{os.path.basename(d)} {frames[0]}-{frames[-1]}: {len(used)} frames, {time.time() - t0:.1f}s, mean score {np.mean(scs):.2f}", flush=True)
    return np.array(used), np.array(kps), np.array(scs)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("out")
    ap.add_argument("--from", dest="a", type=int)
    ap.add_argument("--to", dest="b", type=int)
    ap.add_argument("--ranges")
    ap.add_argument("--step", type=int, default=1)
    ap.add_argument("--box", default="0.38,0.3,0.62,0.88")
    ap.add_argument("--coreml", action="store_true")
    ap.add_argument("--threads", type=int, default=3)
    a = ap.parse_args()
    cv2.setNumThreads(1)
    sess = make_session(a.coreml, a.threads)
    box = [float(v) for v in a.box.split(",")]
    R = [tuple(int(v) for v in r.split("-")) for r in a.ranges.split(",")] if a.ranges else [(a.a, a.b)]
    F, K, S = [], [], []
    for x, y in R:
        f, k, s = run(a.dir, list(range(x, y + 1, a.step)), box, sess)
        F.append(f)
        K.append(k)
        S.append(s)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    np.savez(a.out, frames=np.concatenate(F), kp=np.concatenate(K), score=np.concatenate(S))
    print("saved", a.out)


if __name__ == "__main__":
    main()
