#!/usr/bin/env python3
"""2D keypoints for the skater in every frame of a segment.

  pose2d.py NAME [NAME ...]

Reads work/track/seg/NAME/box.json {frame: [x1,y1,x2,y2]} (from sam.py or boxes.py).
For each frame runs RTMPose-Halpe26 and RTMW (plain and mirrored, two crop scales) and RTMW3D: 5 votes a joint.
POSE_FULL=1 runs every model plain and mirrored at two crop scales, plus ViTPose-H if its weights are there: 14 votes.
Writes work/track/seg/NAME/pose_raw.npz: votes (T, M, J, 3), z votes (T, 4, J) from RTMW3D.
"""
import os
import sys
import time
os.environ["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import pose_models as pm
import segio
from segs import SEGS

J = ["nose", "leye", "reye", "lear", "rear", "lsho", "rsho", "lelb", "relb", "lwri", "rwri", "lhip", "rhip",
     "lkne", "rkne", "lank", "rank", "headtop", "neck", "lbt", "lst", "lheel", "rbt", "rst", "rheel",
     "lhand", "rhand", "pelvis"]
JI = {n: i for i, n in enumerate(J)}
H26 = {"headtop": 17, "neck": 18, "pelvis": 19, "lbt": 20, "rbt": 21, "lst": 22, "rst": 23, "lheel": 24, "rheel": 25}
WB = {"lbt": 17, "lst": 18, "lheel": 19, "rbt": 20, "rst": 21, "rheel": 22, "lhand": 100, "rhand": 121}


def to_j(xy, cf, kind, scale=1.0):
    o = np.zeros((len(J), 3), np.float32)
    o[:17, :2] = xy[:17]
    o[:17, 2] = cf[:17] * scale
    for n, i in (H26 if kind == "h26" else WB if kind in ("rtmw", "rtmw3d") else {}).items():
        o[JI[n], :2] = xy[i]
        o[JI[n], 2] = cf[i] * scale
    return o


class Vit:
    def __init__(self):
        import torch
        from transformers import VitPoseForPoseEstimation
        self.torch = torch
        p = os.path.join(segio.ROOT, "work", "models", "vitpose_h")
        self.m = VitPoseForPoseEstimation.from_pretrained(p, local_files_only=True, dtype=torch.float32).to("mps").eval()
        self.flip = [0, 2, 1, 4, 3, 6, 5, 8, 7, 10, 9, 12, 11, 14, 13, 16, 15]

    def run(self, img, c, s, rot=0.0, flip=False):
        torch = self.torch
        wh = (192, 256)
        s = np.array([s[1] * 0.75, s[1]])
        m = pm.affine(c, s, rot, wh, flip)
        crop = pm.warp(img, m, wh)[:, :, ::-1]
        x = torch.from_numpy(((crop.astype(np.float32) - pm.MEAN) / pm.STD).transpose(2, 0, 1)[None].copy()).to("mps")
        with torch.no_grad():
            h = self.m(x, dataset_index=torch.tensor([0], device="mps")).heatmaps[0].cpu().numpy()
        K, Hh, Wh = h.shape
        pts = np.zeros((K, 2))
        cf = np.zeros(K)
        for k in range(K):
            a = cv2.GaussianBlur(h[k], (0, 0), 1.0)
            i = int(a.argmax())
            y, xx = divmod(i, Wh)
            cf[k] = h[k].max()
            y0, y1, x0, x1 = max(0, y - 2), min(Hh, y + 3), max(0, xx - 2), min(Wh, xx + 3)
            w = np.maximum(a[y0:y1, x0:x1], 0) ** 2
            yy, xg = np.mgrid[y0:y1, x0:x1]
            pts[k] = [(w * xg).sum() / w.sum(), (w * yy).sum() / w.sum()]
        pts = (pts + 0.5) * 4 - 0.5
        if flip:
            pts, cf = pts[self.flip], cf[self.flip]
        im = pm.inv_affine(m)
        return (im[:, :2] @ pts.T).T + im[:, 2], cf, None


_models = {}


def models(vit=True):
    if not _models:
        for k in ("h26", "rtmw", "rtmw3d"):
            _models[k] = pm.Simcc(k)
    if vit and "vit" not in _models:
        try:
            _models["vit"] = Vit()
        except Exception as e:
            print("no vitpose:", e)
    return _models


def votes(img, box, ms, rots=(0.0,), scales=(1.2, 1.4)):
    """All votes for one frame. Returns (M,J,3), (Z,J), best rotation."""
    best, br = -1, 0.0
    if len(rots) > 1:
        for r in rots:
            c, s = pm.box_to_crop(box, pad=1.3)
            if abs(r) in (90.0,):
                c, s = pm.box_to_crop([c[0] - (box[3] - box[1]) / 2, c[1] - (box[2] - box[0]) / 2,
                                       c[0] + (box[3] - box[1]) / 2, c[1] + (box[2] - box[0]) / 2], pad=1.3)
            xy, cf, _ = ms["h26"].run(img, c, s, r)
            sc = cf[:17].mean() + (0.02 if r == 0 else 0)
            if sc > best:
                best, br = sc, r
    b = np.array(box, float)
    if abs(br) == 90.0:
        c = [(b[0] + b[2]) / 2, (b[1] + b[3]) / 2]
        w, h = b[3] - b[1], b[2] - b[0]
        b = np.array([c[0] - w / 2, c[1] - h / 2, c[0] + w / 2, c[1] + h / 2])
    V, Z = [], []
    full = os.environ.get("POSE_FULL") == "1"          # every model at two crop sizes, plain and mirrored: slow, little gained
    runs = [(k, p, fl) for p in scales for fl in (False, True) for k in ("h26", "rtmw", "rtmw3d")] if full else \
        [("h26", 1.25, False), ("h26", 1.35, True), ("rtmw", 1.25, False), ("rtmw", 1.35, True), ("rtmw3d", 1.25, False)]
    for k, p, fl in runs:
        c, s = pm.box_to_crop(b, pad=p)
        xy, cf, z = ms[k].run(img, c, s, br, fl)
        V.append(to_j(xy, cf, k, 1 / 6.0 if k == "rtmw" else 1.0))
        if z is not None:
            zj = np.full(len(J), np.nan, np.float32)
            zj[:17] = z[:17]
            for n, i in WB.items():
                zj[JI[n]] = z[i]
            Z.append(zj)
    if "vit" in ms:
        c, s = pm.box_to_crop(b, pad=1.25)
        for fl in (False, True) if full else (False,):
            xy, cf, _ = ms["vit"].run(img, c, s, br, fl)
            V.append(to_j(xy, cf, "vit"))
    return np.stack(V), np.stack(Z), br


def main(names):
    ms = models(vit="--novit" not in names and os.environ.get("NOVIT") != "1")
    for name in [n for n in names if not n.startswith("--")]:
        out = segio.d(name, "pose_raw.npz")
        bp = segio.d(name, "box.json")
        if os.path.exists(out) or not os.path.exists(bp):
            print("skip", name)
            continue
        boxes = {int(k): v for k, v in segio.jload(bp).items()}
        ns = [n for n in segio.frame_numbers(name) if n in boxes]
        rots = SEGS[name].get("rots", (0.0,))
        t = time.time()
        V, Z, R = [], [], []
        for n in ns:
            im = segio.load_frame(name, n)
            v, z, r = votes(im, boxes[n], ms, rots)
            V.append(v)
            Z.append(z)
            R.append(r)
        np.savez_compressed(out, ns=ns, V=np.stack(V), Z=np.stack(Z), rot=R, box=np.array([boxes[n] for n in ns]))
        print(name, len(ns), "frames", round(time.time() - t, 1), "s", flush=True)


if __name__ == "__main__":
    main(sys.argv[1:] or list(SEGS))
