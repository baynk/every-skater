"""2D and 3D keypoint models used by the tracker. All weights are openly downloadable, Apache-2.0:

  rtmw      RTMW-x-l 384x288, COCO-WholeBody 133 keypoints (2D)      download.openmmlab.com
  h26       RTMPose-x 384x288, Halpe 26 body+feet keypoints (2D)      download.openmmlab.com
  rtmw3d    RTMW3D-x 384x288, 133 keypoints with metric-ish depth     huggingface Soykaf/RTMW3D-x
  yolox     YOLOX-x human detector (HumanArt)                          download.openmmlab.com
  vitpose   ViTPose++-H wholebody expert (2D)                          huggingface usyd-community
  mediapipe Pose landmarker heavy, 33 world landmarks                  storage.googleapis.com

ONNX models run through CoreML on the GPU because this machine's CPU is shared.
"""
import os
import sys
import glob
import cv2
import numpy as np
import onnxruntime as ort

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
M = os.path.join(ROOT, "work", "models")
PATHS = {
    "rtmw": os.path.join(M, "rtmw_xl", "x", "end2end.onnx"),
    "h26": (glob.glob(os.path.join(M, "rtmpose_h26", "x", "**", "end2end.onnx"), recursive=True) or [""])[0],
    "rtmw3d": os.path.join(M, "rtmw3d", "rtmw3d-x.onnx"),
    "yolox": (glob.glob(os.path.join(M, "yolox", "x", "**", "end2end.onnx"), recursive=True) or [""])[0],
}
MEAN = np.array([123.675, 116.28, 103.53], np.float32)
STD = np.array([58.395, 57.12, 57.375], np.float32)

# left/right swaps for flip augmentation
COCO_BODY_FEET_FLIP = [0, 2, 1, 4, 3, 6, 5, 8, 7, 10, 9, 12, 11, 14, 13, 16, 15, 20, 21, 22, 17, 18, 19]
H26_FLIP = [0, 2, 1, 4, 3, 6, 5, 8, 7, 10, 9, 12, 11, 14, 13, 16, 15, 17, 18, 19, 21, 20, 23, 22, 25, 24]


def wholebody_flip():
    f = list(COCO_BODY_FEET_FLIP)                       # 0..22
    face = list(range(23, 91))
    # standard 68-point face mirror
    m = list(range(16, -1, -1)) + list(range(26, 16, -1)) + [27, 28, 29, 30] + [35, 34, 33, 32, 31] + \
        [45, 44, 43, 42, 47, 46, 39, 38, 37, 36, 41, 40] + [54, 53, 52, 51, 50, 49, 48, 59, 58, 57, 56, 55] + \
        [64, 63, 62, 61, 60, 67, 66, 65]
    f += [23 + k for k in m]
    f += list(range(112, 133)) + list(range(91, 112))    # hands swap
    return f


WB_FLIP = wholebody_flip()


def session(path, units="CPUAndGPU"):
    so = ort.SessionOptions()
    so.log_severity_level = 3
    so.intra_op_num_threads = 2
    prov = [("CoreMLExecutionProvider", {"ModelFormat": "MLProgram", "MLComputeUnits": units,
                                          "RequireStaticInputShapes": "0"}), "CPUExecutionProvider"]
    return ort.InferenceSession(path, so, providers=prov)


def affine(center, size_wh, rot, out_wh, flip=False):
    """2x3 matrix mapping image -> model input for a box centre, box size (same aspect as out), rotation in degrees."""
    s = out_wh[0] / size_wh[0]
    a = np.deg2rad(rot)
    c, n = np.cos(a), np.sin(a)
    R = np.array([[c, -n], [n, c]]) * s
    if flip:
        R = np.array([[-1, 0], [0, 1]]) @ R
    t = np.array([out_wh[0] / 2, out_wh[1] / 2]) - R @ np.asarray(center, float)
    return np.hstack([R, t[:, None]]).astype(np.float64)


def inv_affine(m):
    return cv2.invertAffineTransform(m)


def box_to_crop(box, aspect=288 / 384, pad=1.25):
    x1, y1, x2, y2 = box
    c = np.array([(x1 + x2) / 2, (y1 + y2) / 2])
    w, h = (x2 - x1) * pad, (y2 - y1) * pad
    if w > h * aspect:
        h = w / aspect
    else:
        w = h * aspect
    return c, np.array([w, h])


def warp(img, m, out_wh):
    s = np.sqrt(abs(np.linalg.det(m[:, :2])))
    # work on the part of the picture that lands in the crop only
    im = np.linalg.inv(np.vstack([m, [0, 0, 1]]))[:2]
    c = np.array([[0, 0], [out_wh[0], 0], [0, out_wh[1]], [out_wh[0], out_wh[1]]], float)
    q = c @ im[:, :2].T + im[:, 2]
    H, W = img.shape[:2]
    x0, y0 = np.maximum(np.floor(q.min(0)).astype(int) - 8, 0)
    x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 8, [W, H])
    if x1 <= x0 or y1 <= y0:
        return np.full((out_wh[1], out_wh[0], 3), 114, np.uint8)
    img = img[y0:y1, x0:x1]
    m = m.copy()
    m[:, 2] += m[:, :2] @ np.array([x0, y0], float)
    if s < 0.6:                                         # shrink with area averaging first, so fine detail does not alias
        k = max(1, int(round(0.8 / s)))
        if k > 1:
            img = cv2.resize(img, (max(1, img.shape[1] // k), max(1, img.shape[0] // k)), interpolation=cv2.INTER_AREA)
            m = m @ np.array([[k, 0, (k - 1) / 2], [0, k, (k - 1) / 2], [0, 0, 1]])
            s = s * k
    interp = cv2.INTER_CUBIC if s > 1 else cv2.INTER_LINEAR
    return cv2.warpAffine(img, m, out_wh, flags=interp, borderMode=cv2.BORDER_CONSTANT, borderValue=(114, 114, 114))


def softpeak(v, split=2.0, win=5):
    """argmax refined by a local centroid on the SimCC response. v: (K, N). returns pos (K,), peak (K,)"""
    i = v.argmax(1)
    pk = v.max(1)
    K, N = v.shape
    off = np.arange(-win, win + 1)
    idx = np.clip(i[:, None] + off[None], 0, N - 1)
    w = np.take_along_axis(v, idx, 1)
    w = np.maximum(w - 0.35 * pk[:, None], 0)
    s = w.sum(1)
    pos = np.where(s > 1e-9, (w * idx).sum(1) / np.maximum(s, 1e-9), i)
    return pos / split, pk


class Simcc:
    def __init__(self, kind, rgb=True):
        self.kind = kind
        self.sess = session(PATHS[kind])
        self.inp = self.sess.get_inputs()[0].name
        self.out_wh = (288, 384)
        self.flip_idx = H26_FLIP if kind == "h26" else WB_FLIP
        self.rgb = rgb

    def run(self, img, center, size, rot=0.0, flip=False):
        """One crop. Returns xy (K,2) in image pixels, conf (K,), z (K,) or None (metres, model convention)."""
        m = affine(center, size, rot, self.out_wh, flip)
        crop = warp(img, m, self.out_wh)
        if self.rgb:
            crop = crop[:, :, ::-1]
        x = ((crop.astype(np.float32) - MEAN) / STD).transpose(2, 0, 1)[None]
        o = self.sess.run(None, {self.inp: x})
        px, cx = softpeak(o[0][0])
        py, cy = softpeak(o[1][0])
        z = None
        conf = np.minimum(cx, cy)
        if len(o) == 3:
            pz, cz = softpeak(o[2][0])
            z = (pz / (self.out_wh[0] / 2) - 1) * 2.1744869
        if flip:
            px, py, conf = px[self.flip_idx], py[self.flip_idx], conf[self.flip_idx]
            if z is not None:
                z = z[self.flip_idx]
        im = inv_affine(m)
        xy = (im[:, :2] @ np.stack([px, py])).T + im[:, 2]
        return xy, conf, z


class Detector:
    """YOLOX person detector. Returns boxes (x1,y1,x2,y2,score)."""

    def __init__(self, size=640):
        self.sess = session(PATHS["yolox"], "CPUAndGPU")
        self.inp = self.sess.get_inputs()[0].name
        self.size = size

    def __call__(self, img, thr=0.3):
        h, w = img.shape[:2]
        r = min(self.size / h, self.size / w)
        rs = cv2.resize(img, (int(w * r), int(h * r)), interpolation=cv2.INTER_AREA if r < 1 else cv2.INTER_LINEAR)
        pad = np.full((self.size, self.size, 3), 114, np.uint8)
        pad[:rs.shape[0], :rs.shape[1]] = rs
        x = pad.astype(np.float32).transpose(2, 0, 1)[None]
        o = self.sess.run(None, {self.inp: x})
        # output of this export: dets (1,N,5) and labels (1,N)
        d = o[0][0] if o[0].ndim == 3 else o[0]
        if d.shape[-1] == 5:
            keep = d[:, 4] > thr
            b = d[keep].copy()
            b[:, :4] /= r
            return b
        # raw head output: decode
        return decode_yolox(o[0][0], self.size, r, thr)


def decode_yolox(o, size, r, thr):
    grids, strides = [], []
    for s in (8, 16, 32):
        n = size // s
        yv, xv = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
        grids.append(np.stack([xv, yv], -1).reshape(-1, 2))
        strides.append(np.full((n * n, 1), s))
    g = np.concatenate(grids)
    st = np.concatenate(strides)
    xy = (o[:, :2] + g) * st
    wh = np.exp(o[:, 2:4]) * st
    sc = o[:, 4] * o[:, 5:].max(1) if o.shape[1] > 5 else o[:, 4]
    keep = sc > thr
    b = np.hstack([xy - wh / 2, xy + wh / 2, sc[:, None]])[keep]
    b[:, :4] /= r
    if len(b) == 0:
        return b
    idx = cv2.dnn.NMSBoxes([[float(q[0]), float(q[1]), float(q[2] - q[0]), float(q[3] - q[1])] for q in b],
                           [float(q[4]) for q in b], thr, 0.45)
    return b[np.array(idx).reshape(-1)]
