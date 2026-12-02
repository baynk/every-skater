#!/usr/bin/env python3
"""Draw a pose file over its frames: overlay.py CLIPDIR POSE.npz OUT.jpg --frames 1,2,3 [--crop x,y,w,h] [--cols 6] [--width 320]"""
import argparse, os
import cv2, numpy as np
E = [(17,18),(18,5),(18,6),(5,7),(7,9),(6,8),(8,10),(18,19),(19,11),(19,12),(11,13),(13,15),(12,14),(14,16),(15,24),(15,20),(16,25),(16,21)]
ap = argparse.ArgumentParser()
ap.add_argument("dir"); ap.add_argument("pose"); ap.add_argument("out")
ap.add_argument("--frames"); ap.add_argument("--from", dest="a", type=int); ap.add_argument("--to", dest="b", type=int); ap.add_argument("--step", type=int, default=1)
ap.add_argument("--crop", default="0,0,1,1"); ap.add_argument("--cols", type=int, default=6); ap.add_argument("--width", type=int, default=320)
a = ap.parse_args()
d = np.load(a.pose); idx = {int(f): i for i, f in enumerate(d["frames"])}
fr = [int(x) for x in a.frames.split(",")] if a.frames else list(range(a.a, a.b + 1, a.step))
tiles = []
for n in fr:
    im = cv2.imread(os.path.join(a.dir, f"{n:06d}.jpg"))
    if im is None or n not in idx: continue
    k, s = d["kp"][idx[n]], d["score"][idx[n]]
    for i, j in E:
        if s[i] > .3 and s[j] > .3:
            col = (0, 255, 0) if i in (5,7,11,13,15) else (0, 128, 255) if i in (6,8,12,14,16) else (255, 255, 0)
            cv2.line(im, tuple(int(v) for v in k[i]), tuple(int(v) for v in k[j]), col, 1, cv2.LINE_AA)
    for i in range(26):
        if s[i] > .3: cv2.circle(im, tuple(int(v) for v in k[i]), 2, (0, 0, 255), -1)
    h, w = im.shape[:2]
    x, y, cw, ch = [float(v) for v in a.crop.split(",")]
    im = im[int(y*h):int((y+ch)*h), int(x*w):int((x+cw)*w)]
    r = a.width / im.shape[1]
    im = cv2.resize(im, (a.width, int(im.shape[0]*r)), interpolation=cv2.INTER_CUBIC if r > 1 else cv2.INTER_AREA)
    cv2.putText(im, f"{n} {s.mean():.2f}", (4, 14), cv2.FONT_HERSHEY_SIMPLEX, .45, (0,0,0), 3); cv2.putText(im, f"{n} {s.mean():.2f}", (4, 14), cv2.FONT_HERSHEY_SIMPLEX, .45, (255,255,255), 1)
    tiles.append(im)
rows = (len(tiles) + a.cols - 1)//a.cols; th, tw = tiles[0].shape[:2]
S = np.zeros((rows*th, a.cols*tw, 3), np.uint8)
for i, t in enumerate(tiles): S[(i//a.cols)*th:(i//a.cols)*th+th, (i%a.cols)*tw:(i%a.cols)*tw+tw] = t
cv2.imwrite(a.out, S, [cv2.IMWRITE_JPEG_QUALITY, 88]); print(a.out, S.shape)
