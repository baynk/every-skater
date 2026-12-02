#!/usr/bin/env python3
"""Person and skateboard boxes on every frame of a segment (RT-DETRv2-R101, Apache-2.0).

  detect.py NAME [NAME ...]      writes work/track/seg/NAME/det.json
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

MODEL = os.path.join(segio.ROOT, "work", "models", "rtdetr")


def main(names):
    from transformers import RTDetrV2ForObjectDetection, RTDetrImageProcessor
    proc = RTDetrImageProcessor.from_pretrained(MODEL, local_files_only=True)
    model = RTDetrV2ForObjectDetection.from_pretrained(MODEL, local_files_only=True).to("mps").eval()
    lab = model.config.id2label
    keep = {i: n for i, n in lab.items() if n in ("person", "skateboard")}
    for name in names:
        out = segio.d(name, "det.json")
        if os.path.exists(out):
            continue
        t = time.time()
        ns = segio.cache_frames(name)
        res = {}
        for i, n in enumerate(ns):
            im = segio.load_frame(name, n)
            h, w = im.shape[:2]
            # two scales: whole frame, plus four overlapping quarters for small boards in big frames
            tiles = [(0, 0, w, h)]
            if w > 1300 and i % 6 == 0:      # tiles only now and then: they exist to find small boards for prompts
                tw, th = int(w * 0.6), int(h * 0.6)
                tiles += [(x, y, tw, th) for x in (0, w - tw) for y in (0, h - th)]
            b = []
            for x, y, tw, th in tiles:
                crop = im[y:y + th, x:x + tw][:, :, ::-1]
                inp = proc(images=crop.copy(), return_tensors="pt").to("mps")
                with torch.no_grad():
                    o = model(**inp)
                r = proc.post_process_object_detection(o, target_sizes=torch.tensor([[th, tw]]), threshold=0.25)[0]
                for s, l, bx in zip(r["scores"].cpu().tolist(), r["labels"].cpu().tolist(), r["boxes"].cpu().tolist()):
                    if l in keep:
                        b.append([keep[l], round(s, 3)] + [round(bx[0] + x, 1), round(bx[1] + y, 1),
                                                          round(bx[2] + x, 1), round(bx[3] + y, 1)])
            res[n] = nms(b)
        segio.jsave(out, res)
        print(name, len(ns), "frames", round(time.time() - t, 1), "s", flush=True)


def nms(b):
    out = []
    for cls in ("person", "skateboard"):
        q = sorted([x for x in b if x[0] == cls], key=lambda x: -x[1])
        while q:
            a = q.pop(0)
            out.append(a)
            q = [x for x in q if iou(a[2:], x[2:]) < 0.5 and cover(a[2:], x[2:]) < 0.8]
    return out


def inter(a, b):
    return max(0, min(a[2], b[2]) - max(a[0], b[0])) * max(0, min(a[3], b[3]) - max(a[1], b[1]))


def area(a):
    return max(1e-6, (a[2] - a[0]) * (a[3] - a[1]))


def iou(a, b):
    i = inter(a, b)
    return i / (area(a) + area(b) - i)


def cover(a, b):
    return inter(a, b) / min(area(a), area(b))


if __name__ == "__main__":
    main(sys.argv[1:] or list(SEGS))
