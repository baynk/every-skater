#!/usr/bin/env python3
"""Skater and board masks through a segment with SAM2.1 (Apache-2.0), prompted from prompts.json.

  sam.py NAME [NAME ...]     writes masks.npz (packed bits), box.json (skater boxes), sam.jpg (check sheet)

prompts.json: [{frame, obj: skater|board, box: [x1,y1,x2,y2]} or {.., points: [[x,y]..], labels: [1/0..]}]
"""
import os
import sys
import time
os.environ["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import torch
import segio
from segs import SEGS

MODEL = os.path.join(segio.ROOT, "work", "models", os.environ.get("SAM2_DIR", "sam2"))
OBJ = {"board": 1, "skater": 2}
DT = torch.float32


def region(name, ns):
    """Crop used for SAM (frames may be large): the union of the track with a margin, per segment."""
    im = segio.load_frame(name, ns[0])
    H, W = im.shape[:2]
    if SEGS[name].get("samcrop"):
        return SEGS[name]["samcrop"]
    tr = segio.jload(segio.d(name, "track.json"), {})
    if not tr:
        return (0, 0, W, H)
    b = np.array(list(tr.values()))
    h = np.percentile(b[:, 3] - b[:, 1], 95)
    x0, y0 = b[:, 0].min() - 0.5 * h, b[:, 1].min() - 0.5 * h
    x1, y1 = b[:, 2].max() + 0.5 * h, b[:, 3].max() + 0.5 * h
    x0, y0, x1, y1 = max(0, x0), max(0, y0), min(W, x1), min(H, y1)
    return tuple(int(v) for v in (x0, y0, x1 - x0, y1 - y0))


def run(name, proc, model):
    pr = segio.jload(segio.d(name, "prompts.json"), [])
    ns = segio.cache_frames(name)
    x0, y0, w, h = region(name, ns)
    frames = [segio.load_frame(name, n)[y0:y0 + h, x0:x0 + w][:, :, ::-1].copy() for n in ns]
    idx = {n: i for i, n in enumerate(ns)}
    t = time.time()
    sess = proc.init_video_session(video=frames, inference_device="mps", video_storage_device="cpu",
                                   inference_state_device="mps", dtype=DT)
    pr = [p for p in pr if p["frame"] in idx]
    objs = sorted({p["obj"] for p in pr})
    if not objs:
        print(name, "no prompts")
        return
    by = {}
    for p in pr:
        by.setdefault(p["frame"], []).append(p)
    # every object must be prompted on the first frame we condition on
    track = {int(k): v for k, v in segio.jload(segio.d(name, "track.json"), {}).items()}
    first = next((f for f in sorted(by) if {q["obj"] for q in by[f]} >= set(objs)), None)
    if first is None:
        for f in sorted(by, key=lambda f: -max(q.get("score", 1) for q in by[f] if q["obj"] == "board") if any(q["obj"] == "board" for q in by[f]) else 9):
            if any(q["obj"] == "board" for q in by[f]) and f in track:
                by[f].append(dict(frame=f, obj="skater", box=track[f]))
                first = f
                break
    if first is None:
        print(name, "no frame with prompts for all of", objs)
        return
    for f in [first] + [g for g in sorted(by) if g != first]:
        ids = []
        for p in by[f]:
            kw = dict(inference_session=sess, frame_idx=idx[f], obj_ids=OBJ[p["obj"]])
            if "box" in p:
                b = p["box"]
                kw["input_boxes"] = [[[b[0] - x0, b[1] - y0, b[2] - x0, b[3] - y0]]]
            if "points" in p:
                kw["input_points"] = [[[[float(a - x0), float(c - y0)] for a, c in p["points"]]]]
                kw["input_labels"] = [[list(p.get("labels", [1] * len(p["points"])))]]
            proc.add_inputs_to_inference_session(**kw)
            ids.append(OBJ[p["obj"]])
        sess.obj_with_new_inputs = sorted(set(ids))
        with torch.no_grad():
            model(inference_session=sess, frame_idx=idx[f])
    f0 = min(idx[f] for f in by)
    masks = {}
    for rev in (False, True):
        if rev and f0 == 0:
            continue
        for o in model.propagate_in_video_iterator(sess, start_frame_idx=f0, reverse=rev):
            m = proc.post_process_masks([o.pred_masks], original_sizes=[[h, w]], binarize=True)[0]
            m = m[:, 0].cpu().numpy()
            masks[o.frame_idx] = {int(i): m[k] for k, i in enumerate(sess.obj_ids)}
    out = {"region": np.array([x0, y0, w, h]), "ns": np.array(ns)}
    boxes = {}
    for nm, oi in OBJ.items():
        M = np.zeros((len(ns), h, w), bool)
        for i in range(len(ns)):
            if i in masks and oi in masks[i]:
                M[i] = clean(masks[i][oi])
        out[nm] = np.packbits(M.reshape(len(ns), -1), axis=1)
        if nm == "skater":
            for i, n in enumerate(ns):
                ys, xs = np.where(M[i])
                if len(xs) > 30:
                    boxes[n] = [float(xs.min() + x0), float(ys.min() + y0), float(xs.max() + 1 + x0), float(ys.max() + 1 + y0)]
    np.savez_compressed(segio.d(name, "masks.npz"), **out)
    segio.jsave(segio.d(name, "box.json"), boxes)
    sheet(name)
    print(name, len(ns), "frames", (w, h), round(time.time() - t, 1), "s", "boxes", len(boxes), flush=True)
    del sess
    torch.mps.empty_cache()


def clean(m):
    """Keep the main blob and blobs that are not tiny."""
    n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), connectivity=8)
    if n <= 2:
        return m
    a = st[1:, cv2.CC_STAT_AREA]
    keep = [i + 1 for i in range(len(a)) if a[i] >= 0.06 * a.max()]
    return np.isin(lab, keep)


def load_masks(name):
    z = np.load(segio.d(name, "masks.npz"))
    if "region" not in z.files:                         # quick.py marks a segment as done without masks
        raise FileNotFoundError(name)
    x0, y0, w, h = z["region"]
    T = len(z["ns"])
    out = {"ns": z["ns"].tolist(), "region": (int(x0), int(y0), int(w), int(h))}
    for k in OBJ:
        out[k] = np.unpackbits(z[k], axis=1)[:, :w * h].reshape(T, h, w).astype(bool)
    return out


def sheet(name, n=40, cols=10):
    m = load_masks(name)
    ns = m["ns"]
    x0, y0, w, h = m["region"]
    tiles = []
    for i in np.unique(np.linspace(0, len(ns) - 1, n).astype(int)):
        im = segio.load_frame(name, ns[i])[y0:y0 + h, x0:x0 + w].copy()
        s, b = m["skater"][i], m["board"][i]
        im[s] = (0.6 * im[s] + 0.4 * np.array([0, 255, 0])).astype(np.uint8)
        im[b] = (0.4 * im[b] + 0.6 * np.array([0, 0, 255])).astype(np.uint8)
        u = s | b
        ys, xs = np.where(u)
        if len(xs):
            cx, cy = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
            r = max(xs.max() - xs.min(), ys.max() - ys.min()) * 0.62 + 4
        else:
            cx, cy, r = w / 2, h / 2, min(w, h) / 2
        k = 90 / r
        t = cv2.warpAffine(im, np.array([[k, 0, 90 - cx * k], [0, k, 90 - cy * k]]), (180, 180), flags=cv2.INTER_AREA)
        cv2.putText(t, str(ns[i]), (2, 12), 0, 0.4, (0, 255, 255), 1, cv2.LINE_AA)
        tiles.append(t)
    while len(tiles) % cols:
        tiles.append(np.zeros_like(tiles[0]))
    cv2.imwrite(segio.d(name, "sam.jpg"), np.vstack([np.hstack(tiles[i:i + cols]) for i in range(0, len(tiles), cols)]),
                [cv2.IMWRITE_JPEG_QUALITY, 80])


def main(names):
    from transformers import Sam2VideoModel, Sam2VideoProcessor
    proc = Sam2VideoProcessor.from_pretrained(MODEL, local_files_only=True)
    model = Sam2VideoModel.from_pretrained(MODEL, local_files_only=True, dtype=DT).to("mps").eval()
    for name in names:
        if os.path.exists(segio.d(name, "masks.npz")) and "--force" not in names:
            continue
        if not os.path.exists(segio.d(name, "prompts.json")):
            print("no prompts", name)
            continue
        try:
            run(name, proc, model)
        except Exception as e:
            print("FAILED", name, repr(e)[:400], flush=True)


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if not a.startswith("--") or a == "--force"] or list(SEGS))
